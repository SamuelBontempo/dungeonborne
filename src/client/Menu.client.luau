--!strict
-- Menu: apertar M abre e fecha o menu do jogo (MenuJogo). O personagem continua andando com ele
-- aberto.

local TECLA = Enum.KeyCode.M

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode ~= TECLA or UserInputService:GetFocusedTextBox() then
		return
	end
	if MenuJogo.aberto() then
		MenuJogo.fechar()
	elseif not playerGui:FindFirstChild("MainMenuGui") then -- no menu inicial, não
		MenuJogo.abrir()
	end
end)
