--!strict
-- MapaHandler: monta a vila e a planície quando o servidor abre, a partir dos números em Mapa/<Grupo>/<Obra>.
-- São uns 15 mil blocos: pelo Rojo, como instâncias, eles travam o Studio; como números, chegam na hora.
-- Para mudar o mapa: editar o gerador (pasta mapa/ do repositório) e rodar gera.py.

local FUNDO = -6 -- o Baseplate do place desce até aqui, para caber o leito do riacho

type Extra = {
	transparencia: number?, nome: string?, tag: string?, escala: number?,
	luz: { any }?, dentroDe: string?,
}
type Obra = {
	cores: { string }, materiais: { string }, giros: string, sempre: boolean,
	extras: { [number]: Extra }, pecas: string,
}

local function montar(nome: string, obra: Obra): Model
	local modelo = Instance.new("Model")
	modelo.Name = nome
	modelo.ModelStreamingMode = if obra.sempre then Enum.ModelStreamingMode.Persistent else Enum.ModelStreamingMode.Default

	local cores, materiais, giros = {}, {}, {}
	for i, cor in obra.cores do
		cores[i] = Color3.fromHex(cor)
	end
	for i, material in obra.materiais do
		materiais[i] = (Enum.Material :: any)[material]
	end
	for x, y, z, w in string.gmatch(obra.giros, "(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+)") do
		table.insert(giros, { tonumber(x) :: number / 1e5, tonumber(y) :: number / 1e5, tonumber(z) :: number / 1e5, tonumber(w) :: number / 1e5 })
	end

	local dentro: { [string]: Model } = {}
	local i = 0
	for linha in string.gmatch(obra.pecas, "[^;\n]+") do
		i += 1
		local n = string.split(linha, ",") :: { any }
		local f = tonumber(n[10]) :: number
		local parte = Instance.new(if bit32.btest(f, 4) then "WedgePart" else "Part") :: BasePart
		parte.Name = "Bloco"
		parte.Anchored = true
		parte.TopSurface = Enum.SurfaceType.Smooth
		parte.BottomSurface = Enum.SurfaceType.Smooth
		parte.CanTouch = false
		if bit32.btest(f, 1) then
			parte.CanCollide = false
			parte.CanQuery = false
		end
		if bit32.btest(f, 2) then
			parte.CastShadow = false
		end
		parte.Size = Vector3.new(n[1] / 1000, n[2] / 1000, n[3] / 1000)
		local giro = giros[tonumber(n[7]) :: number]
		parte.CFrame = if giro
			then CFrame.new(n[4] / 1000, n[5] / 1000, n[6] / 1000, giro[1], giro[2], giro[3], giro[4])
			else CFrame.new(n[4] / 1000, n[5] / 1000, n[6] / 1000)
		parte.Color = cores[tonumber(n[8]) :: number]
		parte.Material = materiais[tonumber(n[9]) :: number]

		local pai = modelo
		local extra = obra.extras[i]
		if extra then
			parte.Transparency = extra.transparencia or 0
			parte.Name = extra.nome or parte.Name
			if extra.luz then
				local luz = Instance.new("PointLight")
				luz.Color = Color3.fromHex(extra.luz[1])
				luz.Brightness = extra.luz[2]
				luz.Range = extra.luz[3]
				luz.Parent = parte
			end
			if extra.tag then
				parte:SetAttribute("Escala", extra.escala)
				parte:AddTag(extra.tag)
			end
			if extra.dentroDe then
				local sub = dentro[extra.dentroDe]
				if not sub then
					sub = Instance.new("Model")
					sub.Name = extra.dentroDe
					sub:AddTag("Vila" .. extra.dentroDe)
					sub.Parent = modelo
					dentro[extra.dentroDe] = sub
				end
				pai = sub
			end
		end
		parte.Parent = pai
	end
	return modelo
end

local mapa = Instance.new("Folder")
mapa.Name = "Mapa"
for _, grupo in script.Parent:WaitForChild("Mapa"):GetChildren() do
	local pasta = Instance.new("Folder")
	pasta.Name = grupo.Name
	for _, modulo in grupo:GetChildren() do
		if modulo:IsA("ModuleScript") then
			montar(modulo.Name, (require :: any)(modulo)).Parent = pasta
		end
	end
	pasta.Parent = mapa
end

local base = workspace:FindFirstChild("Baseplate")
if base and base:IsA("BasePart") then
	base.CFrame = CFrame.new(base.Position.X, FUNDO - base.Size.Y / 2, base.Position.Z)
end
mapa.Parent = workspace
