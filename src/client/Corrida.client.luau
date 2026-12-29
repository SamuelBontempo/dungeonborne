--!strict
-- Corrida: Shift alterna entre andar e correr, ou corre enquanto segura (configuração "ModoCorrer"). A velocidade em si fica no módulo Velocidade.
-- Correr gasta SP (VigorService); quando ele acaba o personagem volta a andar.
-- O Shift Lock do Roblox usa a mesma tecla e por isso está desligado no default.project.json.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any
local Velocidade = require(script.Parent:WaitForChild("Velocidade")) :: any
local Vigor = require(script.Parent:WaitForChild("Vigor")) :: any
local CustosVigor = require(ReplicatedStorage:WaitForChild("CustosVigor")) :: any
local jogador = Players.LocalPlayer

local function segurar(): boolean
	return Ajustes.valor("ModoCorrer") == "Segurar"
end

Teclas.aoApertar("Correr", function()
	local quer = segurar() or not Velocidade.correndo()
	Velocidade.correr(quer and Vigor.tem(CustosVigor.MINIMO_CORRER))
end)

Teclas.aoSoltar("Correr", function()
	if segurar() then
		Velocidade.correr(false)
	end
end)

jogador:GetAttributeChangedSignal("SP"):Connect(function()
	local sp = jogador:GetAttribute("SP") :: number?
	if sp and sp < CustosVigor.MINIMO then
		Velocidade.correr(false)
	end
end)
