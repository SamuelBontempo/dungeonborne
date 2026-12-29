--!strict
-- Som: os volumes das configurações. Todo Sound do jogo entra num grupo: Musica ou Efeitos, os dois
-- dentro do Geral. Quem não disser nada vira efeito; música é o Sound com o Attribute "Musica" = true
-- (posto antes de ele entrar no jogo) ou guardado no SoundService.

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any

local function grupo(nome: string, pai: Instance): SoundGroup
	local novo = Instance.new("SoundGroup")
	novo.Name = nome
	novo.Parent = pai
	return novo
end

local geral = grupo("Geral", SoundService)
local musica, efeitos = grupo("Musica", geral), grupo("Efeitos", geral)
local naJanela = true

local function volumes()
	local mudo = not naJanela and Ajustes.ligado("SilenciarFora")
	geral.Volume = if mudo then 0 else Ajustes.valor("VolumeGeral") / 100
	musica.Volume = Ajustes.valor("VolumeMusica") / 100
	efeitos.Volume = Ajustes.valor("VolumeEfeitos") / 100
end

local function agrupar(som: Instance)
	if som:IsA("Sound") and not som.SoundGroup then
		local ehMusica = som:GetAttribute("Musica") == true or som:IsDescendantOf(SoundService)
		som.SoundGroup = if ehMusica then musica else efeitos
	end
end

for _, lugar in { workspace, SoundService, Players.LocalPlayer:WaitForChild("PlayerGui") } :: { Instance } do
	lugar.DescendantAdded:Connect(agrupar)
	for _, som in lugar:GetDescendants() do
		agrupar(som)
	end
end

Ajustes.acompanhar(volumes)
UserInputService.WindowFocusReleased:Connect(function()
	naJanela = false
	volumes()
end)
UserInputService.WindowFocused:Connect(function()
	naJanela = true
	volumes()
end)
