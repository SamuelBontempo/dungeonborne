--!strict
-- AvisoSave: uma linha no alto da tela quando os dados do jogador não carregaram (Attribute "SemSave" do Player, posto
-- pelo servidor). Ele joga com o padrão e nada é salvo: sem o aviso, só descobriria na próxima vez que entrasse.

local Players = game:GetService("Players")

local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any

local SEM_SAVE = "SemSave" -- o mesmo do JogadorStore
local TEXTO = "Seus dados não carregaram e esta partida não será salva. Saia e entre de novo."

local jogador = Players.LocalPlayer
local mostrado = false

local function mostrar()
	if mostrado or not jogador:GetAttribute(SEM_SAVE) then
		return
	end
	mostrado = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "AvisoSaveGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50 -- por cima do menu inicial também
	local texto = EstiloMenu.escrever(gui, "Aviso", TEXTO, 20, UDim2.new(0.5, 0, 0, 8), UDim2.new(0.9, 0, 0, 48), Enum.TextXAlignment.Center)
	texto.AnchorPoint = Vector2.new(0.5, 0)
	texto.TextColor3 = EstiloMenu.RUIM
	texto.TextWrapped = true
	texto.TextYAlignment = Enum.TextYAlignment.Top
	texto.TextStrokeTransparency = 0.3
	gui.Parent = jogador:WaitForChild("PlayerGui")
end

jogador:GetAttributeChangedSignal(SEM_SAVE):Connect(mostrar)
mostrar()
