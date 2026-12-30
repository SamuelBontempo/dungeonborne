--!strict
-- MontarMapa: transforma em blocos os números que o gerador do mapa (pasta mapa/ do repositório) escreve.
-- O servidor monta o que colide (MapaHandler); cada cliente monta o resto em volta de si (MapaDetalhes).

type Extra = {
	transparencia: number?, nome: string?, tag: string?, escala: number?, angulo: number?,
	luz: { any }?, dentroDe: string?, trancada: boolean?,
}
export type Dados = {
	cores: { string }, materiais: { string }, giros: string, extras: { [number]: Extra }, pecas: string,
}

local NAO_COLIDE, SEM_SOMBRA, CUNHA = 1, 2, 4

local MontarMapa = {}

-- Devolve uma função: cada chamada monta mais um bloco dentro de "pai" e responde false quando acabou
function MontarMapa.abrir(dados: Dados, pai: Instance): () -> boolean
	local cores, materiais, giros = {}, {}, {}
	for i, cor in dados.cores do
		cores[i] = Color3.fromHex(cor)
	end
	for i, material in dados.materiais do
		materiais[i] = (Enum.Material :: any)[material]
	end
	for x, y, z, w in string.gmatch(dados.giros, "(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+)") do
		table.insert(giros, { tonumber(x) :: number / 1e5, tonumber(y) :: number / 1e5, tonumber(z) :: number / 1e5, tonumber(w) :: number / 1e5 })
	end

	local dentro: { [string]: Model } = {}
	local proxima = string.gmatch(dados.pecas, "[^;\n]+")
	local i = 0
	return function(): boolean
		local linha = proxima()
		if not linha then
			return false
		end
		i += 1
		local n = string.split(linha, ",") :: { any }
		local f = tonumber(n[10]) :: number
		local parte = Instance.new(if bit32.btest(f, CUNHA) then "WedgePart" else "Part") :: BasePart
		parte.Name = "Bloco"
		parte.Anchored = true
		parte.TopSurface = Enum.SurfaceType.Smooth
		parte.BottomSurface = Enum.SurfaceType.Smooth
		parte.CanTouch = false
		if bit32.btest(f, NAO_COLIDE) then
			parte.CanCollide = false
			parte.CanQuery = false
		end
		if bit32.btest(f, SEM_SOMBRA) then
			parte.CastShadow = false
		end
		parte.Size = Vector3.new(n[1] / 1000, n[2] / 1000, n[3] / 1000)
		local giro = giros[tonumber(n[7]) :: number]
		parte.CFrame = if giro
			then CFrame.new(n[4] / 1000, n[5] / 1000, n[6] / 1000, giro[1], giro[2], giro[3], giro[4])
			else CFrame.new(n[4] / 1000, n[5] / 1000, n[6] / 1000)
		parte.Color = cores[tonumber(n[8]) :: number]
		parte.Material = materiais[tonumber(n[9]) :: number]

		local onde = pai
		local extra = dados.extras[i]
		if extra then
			parte.Transparency = extra.transparencia or 0
			parte.Name = extra.nome or parte.Name
			if extra.luz then
				local luz = Instance.new("PointLight")
				luz.Color = Color3.fromHex(extra.luz[1])
				luz.Brightness = extra.luz[2]
				luz.Range = extra.luz[3]
				if extra.luz[4] then
					luz:AddTag("LuzComSombra") -- quem liga a sombra é o Graficos
				end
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
					sub.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
					-- "Porta1", "Porta2"... = VilaPorta
					sub:AddTag("Vila" .. string.gsub(extra.dentroDe, "%d+$", ""))
					sub.Parent = pai
					dentro[extra.dentroDe] = sub
				end
				if extra.angulo then
					parte:SetAttribute("Angulo", extra.angulo)
				end
				if extra.trancada then
					sub:SetAttribute("Trancada", true)
				end
				onde = sub
			end
		end
		parte.Parent = onde
		return true
	end
end

return MontarMapa
