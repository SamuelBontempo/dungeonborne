--!strict
-- VilaViva: o que se mexe na vila. O moinho gira, as chamas tremem e a fumaça sai das chaminés.
-- O mapa (montado pelo MapaHandler) só marca os lugares com tags; os cubinhos existem apenas aqui
-- no cliente, e só perto da câmera.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any

local GIRO_MOINHO = math.rad(11) -- por segundo
local CHAMA_CLARA, CHAMA_ESCURA = Color3.fromHex("FFAE42"), Color3.fromHex("E2431B")
local FUMACA_CLARA, FUMACA_ESCURA = Color3.fromHex("D8D5D2"), Color3.fromHex("8F8B8A")
local TIPOS = {
	VilaFogo = { cubos = 6, longe = 130 },
	VilaFumaca = { cubos = 7, longe = 380 },
}
-- Opção "Partículas": quantos cubinhos em relação aos de TIPOS, e quantas fagulhas soltas por fogo
local QUANTOS = { Poucas = 0.6, Normais = 1, Muitas = 1.7 }
local FAGULHAS = { Poucas = 0, Normais = 4, Muitas = 9 }
local FAGULHA_CLARA, FAGULHA_ESCURA = Color3.fromHex("FFD27A"), Color3.fromHex("FF5A1F")
local FOLGA = 20 -- studs a mais para apagar, para não ficar ligando e desligando na beirada
local OLHADA = 0.4 -- segundos entre uma conferida e outra de quem está perto
local MOINHO_LONGE = 700

type Foco = { parte: BasePart, tipo: string, escala: number, fase: number, cubos: { Part }, fagulhas: { Part }, luz: PointLight?, lugarLuz: Attachment?, brilho: number }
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
	for _, fagulha in foco.fagulhas do
		fagulha:Destroy()
	end
	table.clear(foco.cubos)
	table.clear(foco.fagulhas)
end

local function acender(foco: Foco)
	local particulas = Ajustes.valor("Particulas")
	local cubos = math.round(TIPOS[foco.tipo].cubos * QUANTOS[particulas])
	local fagulhas = if foco.tipo == "VilaFogo" then FAGULHAS[particulas] else 0
	for i = 1, cubos + fagulhas do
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
		table.insert(if i <= cubos then foco.cubos else foco.fagulhas, cubo)
	end
end

local avancada = false -- iluminação avançada: ver MAIS_FORTE no Graficos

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
	-- Fagulhas: sobem bem acima da chama, balançando, e se apagam
	for i, fagulha in foco.fagulhas do
		local vida = t * (0.32 + 0.05 * (i % 3)) + i * 0.381 + foco.fase
		local fase, volta = vida % 1, math.floor(vida)
		local sorte = math.noise(volta * 0.73, i * 3.1) * 6
		fagulha.Size = Vector3.one * math.max(0.02, 0.11 * e * (1 - fase))
		fagulha.CFrame = CFrame.new(base + Vector3.new(
			math.cos(sorte * 3) * 0.3 * e + math.sin(t * 2.3 + i) * 0.5 * e * fase,
			(1 + fase * 4.5) * e,
			math.sin(sorte * 3) * 0.3 * e + math.cos(t * 1.9 + i * 2) * 0.5 * e * fase
		))
		fagulha.Color = FAGULHA_CLARA:Lerp(FAGULHA_ESCURA, fase)
	end
	-- A luz respira e se mexe um pouco com a chama: é o que faz as sombras em volta dançarem
	local luz, lugar = foco.luz, foco.lugarLuz
	if luz and lugar then
		local semente = foco.fase * 40
		luz.Brightness = foco.brilho * (if avancada then 1.35 else 1) * (1 + 0.3 * math.noise(t * 3, semente) + 0.12 * math.noise(t * 11, semente))
		lugar.Position = Vector3.new(math.noise(t * 2.1, semente, 1), 1 + 0.6 * math.noise(t * 2.7, semente, 5), math.noise(t * 2.1, semente, 9)) * 0.45 * e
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
		local lugarLuz: Attachment? = nil
		if luz then
			local lugar = Instance.new("Attachment")
			lugar.Parent = item
			luz.Parent = lugar
			lugarLuz = lugar
		end
		focos[item] = {
			parte = item, tipo = tipo, escala = item:GetAttribute("Escala") :: number? or 1,
			fase = (p.X * 0.137 + p.Z * 0.071) % 1, cubos = {}, fagulhas = {}, luz = luz, lugarLuz = lugarLuz, brilho = if luz then luz.Brightness else 0,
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

local particulas = ""
Ajustes.acompanhar(function()
	avancada = Ajustes.ligado("LuzAvancada")
	if Ajustes.valor("Particulas") ~= particulas then
		particulas = Ajustes.valor("Particulas")
		for _, foco in focos do
			apagar(foco) -- quem está perto reacende já com a quantidade nova
		end
	end
end)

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
