--!strict
-- Corrida: Shift alterna entre andar e correr. A velocidade em si fica no módulo Velocidade.
-- Correr gasta SP (VigorService); quando ele acaba o personagem volta a andar.
-- O Shift Lock do Roblox usa a mesma tecla e por isso está desligado no default.project.json.

local TECLAS = { [Enum.KeyCode.LeftShift] = true, [Enum.KeyCode.RightShift] = true }
local SEGURAR = false -- true = corre só enquanto segura a tecla

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local Velocidade = require(script.Parent:WaitForChild("Velocidade")) :: any
local Vigor = require(script.Parent:WaitForChild("Vigor")) :: any
local CustosVigor = require(ReplicatedStorage:WaitForChild("CustosVigor")) :: any
local jogador = Players.LocalPlayer

UserInputService.InputBegan:Connect(function(input)
	if TECLAS[input.KeyCode] and MenuInicial.teclasLivres() then
		local quer = SEGURAR or not Velocidade.correndo()
		Velocidade.correr(quer and Vigor.tem(CustosVigor.MINIMO_CORRER))
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if SEGURAR and TECLAS[input.KeyCode] then
		Velocidade.correr(false)
	end
end)

jogador:GetAttributeChangedSignal("SP"):Connect(function()
	local sp = jogador:GetAttribute("SP") :: number?
	if sp and sp < CustosVigor.MINIMO then
		Velocidade.correr(false)
	end
end)
