--!strict
-- PoucaVida: com pouca vida, as bordas da tela do próprio jogador ficam vermelhas e pulsam devagar, como um
-- coração. O limite e o corpo ferido ficam no Ferido.

local MINIMO, MAXIMO = 0.3, 0.5 -- opacidade na beirada: ao entrar no limite e quase sem vida
local LARGURA, ALTURA = 0.16, 0.2 -- partes da tela
local BATIDA = { 1.15, 0.8 } -- segundos entre batidas, nos mesmos dois momentos

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local BordasTela = require(script.Parent:WaitForChild("BordasTela")) :: any
local Ferido = require(script.Parent:WaitForChild("Ferido")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any

local jogador = Players.LocalPlayer
local pintar = BordasTela.novo("PoucaVidaGui", Color3.fromHex("B3201A"), -1, LARGURA, ALTURA) -- atrás do cansaço e do HUD
local batida = 0

RunService.PreRender:Connect(function(dt)
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local peso = if personagem and humanoid and humanoid.Health > 0 then Ferido.peso(personagem) else 0
	if peso <= 0 or not humanoid or MenuInicial.aberto() then
		batida = 0
		pintar(0)
		return
	end
	local grave = 1 - math.min(Ferido.vida(humanoid) / Ferido.VIDA, 1)
	batida = (batida + dt / (BATIDA[1] + (BATIDA[2] - BATIDA[1]) * grave)) % 1
	-- Acende rápido e apaga devagar
	local pulso = math.min(batida / 0.12, 1) * (1 - batida) ^ 1.5
	pintar((MINIMO + (MAXIMO - MINIMO) * grave) * peso * (0.8 + 0.25 * pulso))
end)
