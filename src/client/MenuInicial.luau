--!strict
-- MenuInicial: diz se o menu inicial (MainMenuGui) ainda está na tela. Quem lê teclas pergunta aqui.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local jogador = Players.LocalPlayer

local MenuInicial = {}

function MenuInicial.aberto(): boolean
	local playerGui = jogador:FindFirstChildOfClass("PlayerGui")
	return playerGui ~= nil and playerGui:FindFirstChild("MainMenuGui") ~= nil
end

-- As teclas do jogo valem: fora do menu inicial e sem estar digitando no chat
function MenuInicial.teclasLivres(): boolean
	return not UserInputService:GetFocusedTextBox() and not MenuInicial.aberto()
end

return MenuInicial
