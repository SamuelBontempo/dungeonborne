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

-- Quem faz sombra é sempre a mesma luz, longe ou perto: escolher as mais próximas trocava a luz da vila inteira a cada
-- volta da câmera. O que segura o peso é o MapaDetalhes, que só monta as luzes em volta do jogador.
local LUZ = "LuzComSombra"

local avancada, reflexos = false, false

local function acertarSombra(luz: Instance)
	if luz:IsA("Light") then
		luz.Shadows = avancada
	end
end
CollectionService:GetInstanceAddedSignal(LUZ):Connect(acertarSombra)

--------------------------------------------------------------------------------
-- FORÇA DAS LUZES, ÁGUA E POEIRA
--------------------------------------------------------------------------------

local MAIS_FORTE = 1.35 -- na iluminação avançada as paredes seguram a luz: cada uma precisa render mais
local AGUA_ESPELHO = { Material = Enum.Material.Glass, Reflectance = 0.18, Transparency = 0.35, Color = Color3.fromHex("4A93A6") }
local POEIRA = { Poucas = 0, Normais = 7, Muitas = 16 } -- grãos por segundo em volta da câmera

local aguas: { [BasePart]: { [string]: any } } = {} -- como cada uma veio do mapa
local luzes: { [Light]: number } = {} -- brilho com que cada uma veio do mapa

local function acertarLuz(luz: Light)
	luz.Brightness = luzes[luz] * (if avancada then MAIS_FORTE else 1)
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
	elseif item:IsA("Light") and not luzes[item] and not item:FindFirstAncestor("VilaFogo") then
		-- As dos fogos são do VilaViva, que as faz respirar
		luzes[item] = item.Brightness
		acertarLuz(item)
	end
end
detalhes.DescendantAdded:Connect(chegou)
detalhes.DescendantRemoving:Connect(function(item)
	aguas[item :: any] = nil
	luzes[item :: any] = nil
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
		acertarSombra(luz)
	end
	for luz in luzes do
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
