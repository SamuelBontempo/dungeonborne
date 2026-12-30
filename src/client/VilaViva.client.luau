--!strict
-- VilaViva: o que se mexe na vila. O moinho gira, as chamas tremem e a fumaça sai das chaminés.
-- O mapa (src/mapa, feito pelo gerador em mapa/) só marca os lugares com tags; os cubinhos existem apenas aqui
-- no cliente, e só perto da câmera.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local GIRO_MOINHO = math.rad(11) -- por segundo
local CHAMA_CLARA, CHAMA_ESCURA = Color3.fromHex("FFAE42"), Color3.fromHex("E2431B")
local FUMACA_CLARA, FUMACA_ESCURA = Color3.fromHex("D8D5D2"), Color3.fromHex("8F8B8A")
local TIPOS = {
	VilaFogo = { cubos = 6, longe = 130 },
	VilaFumaca = { cubos = 7, longe = 380 },
}
local FOLGA = 20 -- studs a mais para apagar, para não ficar ligando e desligando na beirada
local OLHADA = 0.4 -- segundos entre uma conferida e outra de quem está perto
local MOINHO_LONGE = 700

type Foco = { parte: BasePart, tipo: string, escala: number, fase: number, cubos: { Part }, luz: PointLight?, brilho: number }
type Pas = { eixo: CFrame, partes: { BasePart }, lugares: { CFrame } }

local focos: { [Instance]: Foco } = {}
local moinhos: { [Instance]: Pas } = {}
local pasta = Instance.new("Folder")
pasta.Name = "VilaViva"
pasta.Parent = workspace

local function apagar(foco: Foco)
	for _, cubo in foco.cubos do
		cubo:Destroy()
	end
	table.clear(foco.cubos)
end

local function acender(foco: Foco)
	for _ = 1, TIPOS[foco.tipo].cubos do
		local cubo = Instance.new("Part")
		cubo.Anchored = true
		cubo.CanCollide = false
		cubo.CanTouch = false
		cubo.CanQuery = false
		cubo.CastShadow = false
		cubo.TopSurface = Enum.SurfaceType.Smooth
		cubo.BottomSurface = Enum.SurfaceType.Smooth
		cubo.Material = if foco.tipo == "VilaFogo" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		cubo.Size = Vector3.one * 0.05
		cubo.Parent = pasta
		table.insert(foco.cubos, cubo)
	end
end

local function chama(foco: Foco, t: number)
	local e, base = foco.escala, foco.parte.Position
	for i, cubo in foco.cubos do
		local fase = (t * 0.8 + i / #foco.cubos + foco.fase) % 1
		local giro = i * 2.4 + foco.fase * 6
		local raio = 0.45 * e * (1 - fase)
		cubo.Size = Vector3.one * math.max(0.05, (1 - fase) * 0.95 * e)
		cubo.CFrame = CFrame.new(base + Vector3.new(math.cos(giro) * raio, fase * 2.4 * e, math.sin(giro) * raio))
		cubo.Color = CHAMA_CLARA:Lerp(CHAMA_ESCURA, fase)
	end
	if foco.luz then
		foco.luz.Brightness = foco.brilho * (0.9 + 0.25 * math.noise(t * 3, foco.fase * 40))
	end
end

local function fumaca(foco: Foco, t: number)
	local e, base = foco.escala, foco.parte.Position
	for i, cubo in foco.cubos do
		local fase = (t * 0.09 + i / #foco.cubos + foco.fase) % 1
		local vento = fase * fase * 7
		cubo.Size = Vector3.one * (0.7 + fase * 2) * e
		cubo.CFrame = CFrame.new(base + Vector3.new(vento + math.sin(t * 0.7 + i) * 0.4 * fase, fase * 13, vento * 0.35))
			* CFrame.Angles(fase * 2 + i, i * 1.7 + fase, 0)
		cubo.Color = FUMACA_ESCURA:Lerp(FUMACA_CLARA, fase)
		-- nasce e some aos poucos
		cubo.Transparency = 1 - 0.6 * math.min(1, fase * 8) * (1 - fase)
	end
end

local function esquecer(item: Instance)
	local foco = focos[item]
	if foco then
		apagar(foco)
		focos[item] = nil
	end
	moinhos[item] = nil
end

for tipo in TIPOS do
	local function lembrar(item: Instance)
		if not item:IsA("BasePart") or focos[item] then
			return
		end
		local p = item.Position
		local luz = item:FindFirstChildOfClass("PointLight")
		focos[item] = {
			parte = item, tipo = tipo, escala = item:GetAttribute("Escala") :: number? or 1,
			fase = (p.X * 0.137 + p.Z * 0.071) % 1, cubos = {}, luz = luz, brilho = if luz then luz.Brightness else 0,
		}
	end
	CollectionService:GetInstanceAddedSignal(tipo):Connect(lembrar)
	CollectionService:GetInstanceRemovedSignal(tipo):Connect(esquecer)
	for _, item in CollectionService:GetTagged(tipo) do
		lembrar(item)
	end
end

-- As pás podem chegar aos poucos (streaming): relê o Model sempre que entra peça
local function lembrarPas(modelo: Instance)
	local pas: Pas = { eixo = CFrame.identity, partes = {}, lugares = {} }
	local pronto = false
	local function pegar(parte: Instance)
		if parte:IsA("BasePart") and not table.find(pas.partes, parte) then
			table.insert(pas.partes, parte)
			table.insert(pas.lugares, parte.CFrame)
			if parte.Name == "Eixo" then
				pas.eixo, pronto = parte.CFrame, true
			end
		end
		if pronto then
			moinhos[modelo] = pas
		end
	end
	modelo.ChildAdded:Connect(pegar)
	for _, parte in modelo:GetChildren() do
		pegar(parte)
	end
end
CollectionService:GetInstanceAddedSignal("VilaPas"):Connect(lembrarPas)
CollectionService:GetInstanceRemovedSignal("VilaPas"):Connect(esquecer)
for _, modelo in CollectionService:GetTagged("VilaPas") do
	lembrarPas(modelo)
end

local ateOlhar = 0
RunService.PreRender:Connect(function(dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local olho, t = camera.CFrame.Position, workspace:GetServerTimeNow() % 86400
	ateOlhar -= dt
	if ateOlhar <= 0 then
		ateOlhar = OLHADA
		for _, foco in focos do
			local distancia = (foco.parte.Position - olho).Magnitude
			local longe = TIPOS[foco.tipo].longe
			if #foco.cubos == 0 and distancia < longe then
				acender(foco)
			elseif #foco.cubos > 0 and distancia > longe + FOLGA then
				apagar(foco)
			end
		end
	end
	for _, foco in focos do
		if #foco.cubos > 0 then
			if foco.tipo == "VilaFogo" then
				chama(foco, t)
			else
				fumaca(foco, t)
			end
		end
	end
	for _, pas in moinhos do
		if (pas.eixo.Position - olho).Magnitude < MOINHO_LONGE then
			local giro = pas.eixo * CFrame.Angles(0, 0, t * GIRO_MOINHO % (math.pi * 2)) * pas.eixo:Inverse()
			local novos = table.create(#pas.partes)
			for i, lugar in pas.lugares do
				novos[i] = giro * lugar
			end
			workspace:BulkMoveTo(pas.partes, novos, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end)
