--!strict
-- Graficos: leva as opções de gráficos para a cena. A luz geral é do Iluminacao; aqui ficam as sombras das tochas e
-- lampiões, os reflexos da água e das janelas e a poeira no ar. As distâncias são do MapaDetalhes e o fogo e a fumaça,
-- do VilaViva: cada um lê a sua opção.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Iluminacao = require(ReplicatedStorage:WaitForChild("Iluminacao")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any

--------------------------------------------------------------------------------
-- SOMBRAS DAS LUZES
--------------------------------------------------------------------------------

local LUZ = "LuzComSombra" -- tag das luzes que podem fazer sombra
local QUANTAS = 6 -- cada uma refaz a sombra em volta dela: só as mais perto da câmera
local ALCANCE = 70
local OLHADA = 0.3

local avancada, reflexos = false, false

local function escolherLuzes()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local olho = camera.CFrame.Position
	local perto: { { luz: Light, distancia: number } } = {}
	for _, luz in CollectionService:GetTagged(LUZ) do
		local dono = luz.Parent
		if not luz:IsA("Light") or not dono then
			continue
		end
		local onde = if dono:IsA("Attachment") then dono.WorldPosition elseif dono:IsA("BasePart") then dono.Position else nil
		-- A que já faz sombra ganha uma folga, para duas quase à mesma distância não ficarem se revezando
		local distancia = if onde then (onde - olho).Magnitude - (if luz.Shadows then 5 else 0) else math.huge
		if avancada and distancia < ALCANCE then
			table.insert(perto, { luz = luz, distancia = distancia })
		elseif luz.Shadows then
			luz.Shadows = false
		end
	end
	table.sort(perto, function(a, b)
		return a.distancia < b.distancia
	end)
	for i, uma in perto do
		uma.luz.Shadows = i <= QUANTAS
	end
end

--------------------------------------------------------------------------------
-- FORÇA DAS LUZES, ÁGUA E POEIRA
--------------------------------------------------------------------------------

local MAIS_FORTE = 1.35 -- na iluminação avançada as paredes seguram a luz: cada uma precisa render mais
local AGUA_ESPELHO = { Material = Enum.Material.Glass, Reflectance = 0.18, Transparency = 0.35, Color = Color3.fromHex("4A93A6") }
local POEIRA = { Poucas = 0, Normais = 7, Muitas = 16 } -- grãos por segundo em volta da câmera

local aguas: { [BasePart]: { [string]: any } } = {} -- como cada uma veio do mapa

-- As dos fogos do mapa são do VilaViva, que as faz tremer
local function acertarLuz(luz: Instance)
	if luz:IsA("Light") and luz:IsDescendantOf(workspace:FindFirstChild("MapaDetalhes") :: Instance) and luz.Parent and not luz.Parent:HasTag("VilaFogo") then
		local base = luz:GetAttribute("Base") :: number? or luz.Brightness
		luz:SetAttribute("Base", base)
		luz.Brightness = base * (if avancada then MAIS_FORTE else 1)
	end
end

local function acertarAgua(agua: BasePart)
	for nome, valor in (if reflexos then AGUA_ESPELHO else aguas[agua]) :: any do
		(agua :: any)[nome] = valor
	end
end

local detalhes = workspace:WaitForChild("MapaDetalhes")
local function chegou(item: Instance)
	if item.Name == "Agua" and item:IsA("BasePart") then
		local original: { [string]: any } = {}
		for nome in AGUA_ESPELHO do
			original[nome] = (item :: any)[nome]
		end
		aguas[item] = original
		acertarAgua(item)
	elseif item:IsA("Light") then
		acertarLuz(item)
	end
end
detalhes.DescendantAdded:Connect(chegou)
detalhes.DescendantRemoving:Connect(function(item)
	aguas[item :: any] = nil
end)
for _, item in detalhes:GetDescendants() do
	chegou(item)
end

-- Um só emissor que anda com a câmera. Os grãos recebem a luz do lugar: brilham no sol e somem na sombra
local ar = Instance.new("Part")
ar.Name = "Poeira"
ar.Anchored = true
ar.CanCollide = false
ar.CanTouch = false
ar.CanQuery = false
ar.CastShadow = false
ar.Transparency = 1
ar.Size = Vector3.new(36, 14, 36)
local poeira = Instance.new("ParticleEmitter")
poeira.Rate = 0
poeira.Texture = "rbxasset://textures/whiteCircle.png"
poeira.Color = ColorSequence.new(Color3.fromHex("FFE9BE"))
poeira.LightInfluence = 1
poeira.LightEmission = 0.4
poeira.Lifetime = NumberRange.new(5, 9)
poeira.Speed = NumberRange.new(0.2, 0.7)
poeira.SpreadAngle = Vector2.new(180, 180)
poeira.Size = NumberSequence.new(0.035)
poeira.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.35),
	NumberSequenceKeypoint.new(0.7, 0.35), NumberSequenceKeypoint.new(1, 1),
})
poeira.Parent = ar
ar.Parent = workspace
RunService.PreRender:Connect(function()
	local camera = workspace.CurrentCamera
	-- No menu inicial não: o cenário dele já tem os seus vagalumes
	poeira.Enabled = not MenuInicial.aberto()
	if poeira.Enabled and poeira.Rate > 0 and camera then
		ar.CFrame = CFrame.new(camera.CFrame * Vector3.new(0, 0, -14))
	end
end)

--------------------------------------------------------------------------------
-- OPÇÕES
--------------------------------------------------------------------------------

Ajustes.acompanhar(function()
	avancada, reflexos = Ajustes.ligado("LuzAvancada"), Ajustes.ligado("Reflexos")
	poeira.Rate = POEIRA[Ajustes.valor("Particulas")]
	for agua in aguas do
		acertarAgua(agua)
	end
	for _, luz in CollectionService:GetTagged(LUZ) do
		acertarLuz(luz)
	end
	Iluminacao.configurar({
		avancada = avancada,
		sombras = Ajustes.ligado("Sombras"),
		reflexos = reflexos,
		brilho = Ajustes.ligado("BrilhoLuz"),
		ceu = Ajustes.ligado("CeuNeblina"),
		desfoque = Ajustes.ligado("Desfoque"),
	})
end)

local ateOlhar = 0
RunService.Heartbeat:Connect(function(dt)
	ateOlhar -= dt
	if ateOlhar <= 0 then
		ateOlhar = OLHADA
		escolherLuzes()
	end
end)
