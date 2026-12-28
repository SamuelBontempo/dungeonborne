--!strict
-- Corrida: Shift alterna entre andar e correr. A velocidade em si fica no módulo Velocidade.
-- O Shift Lock do Roblox usa a mesma tecla e por isso está desligado no default.project.json.

local TECLAS = { [Enum.KeyCode.LeftShift] = true, [Enum.KeyCode.RightShift] = true }
local SEGURAR = false -- true = corre só enquanto segura a tecla

local UserInputService = game:GetService("UserInputService")

local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local Velocidade = require(script.Parent:WaitForChild("Velocidade")) :: any

UserInputService.InputBegan:Connect(function(input)
	if TECLAS[input.KeyCode] and MenuInicial.teclasLivres() then
		Velocidade.correr(SEGURAR or not Velocidade.correndo())
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if SEGURAR and TECLAS[input.KeyCode] then
		Velocidade.correr(false)
	end
end)
