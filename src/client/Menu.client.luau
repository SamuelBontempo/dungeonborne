--!strict
-- Menu: apertar M abre e fecha o menu do jogo (MenuJogo). O personagem continua andando com ele
-- aberto.

local TECLA = Enum.KeyCode.M

local UserInputService = game:GetService("UserInputService")

local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode ~= TECLA or not MenuInicial.teclasLivres() then
		return
	end
	if MenuJogo.aberto() then
		MenuJogo.fechar()
	else
		MenuJogo.abrir()
	end
end)
