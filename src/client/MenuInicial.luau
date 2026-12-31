--!strict
-- MenuInicial: diz se o menu inicial (MainMenuGui) ainda está na tela e se o jogador está digitando. Quem lê teclas
-- pergunta aqui.

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local jogador = Players.LocalPlayer

local MenuInicial = {}

function MenuInicial.aberto(): boolean
	local playerGui = jogador:FindFirstChildOfClass("PlayerGui")
	return playerGui ~= nil and playerGui:FindFirstChild("MainMenuGui") ~= nil
end

-- Digitando no chat ou num campo do jogo. A caixa do chat é do Roblox e o GetFocusedTextBox não a enxerga:
-- quem diz é o IsFocused dela
function MenuInicial.digitando(): boolean
	local chat = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	return (chat ~= nil and chat.IsFocused) or UserInputService:GetFocusedTextBox() ~= nil
end

-- As teclas do jogo valem: fora do menu inicial e sem estar digitando
function MenuInicial.teclasLivres(): boolean
	return not MenuInicial.digitando() and not MenuInicial.aberto()
end

return MenuInicial
