--!strict
-- Espada: apertar R saca a espada; apertar de novo guarda. A animação fica no Saque + Animacoes.

local TECLA = Enum.KeyCode.R
local RECARGA = 0.2 -- segundos entre dois apertos

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Vigor = require(script.Parent:WaitForChild("Vigor")) :: any
local jogador = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("EspadaEvent") :: RemoteEvent

local liberadoEm = 0

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode ~= TECLA or not MenuInicial.teclasLivres() then
		return
	end
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if not personagem or not humanoid or humanoid.Health <= 0 or os.clock() < liberadoEm then
		return
	end
	if Golpe.atual(personagem) or Vigor.ofegante() then
		return
	end
	if humanoid.Sit or humanoid:GetState() == Enum.HumanoidStateType.Climbing then
		return
	end
	if not personagem:GetAttribute(Saque.AtributoArma) then
		return -- nada equipado na mão direita
	end
	liberadoEm = os.clock() + RECARGA
	local sacada = not Saque.sacada(personagem)
	Saque.pedir(personagem, sacada)
	evento:FireServer("Sacar", sacada)
end)
