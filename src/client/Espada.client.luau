--!strict
-- Espada: a tecla de sacar (R) saca a espada; apertar de novo guarda. Sem arma equipada, levanta e
-- baixa os punhos (combate desarmado). A animação fica no Saque + Animacoes.

local RECARGA = 0.2 -- segundos entre dois apertos

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any
local Conjuro = require(script.Parent:WaitForChild("Conjuro")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Vigor = require(script.Parent:WaitForChild("Vigor")) :: any
local jogador = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("EspadaEvent") :: RemoteEvent

local liberadoEm = 0

Teclas.aoApertar("Sacar", function()
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if not personagem or not humanoid or humanoid.Health <= 0 or os.clock() < liberadoEm then
		return
	end
	if Golpe.atual(personagem) or Conjuro.ocupado(personagem) or Vigor.ofegante() then
		return
	end
	if humanoid.Sit or humanoid:GetState() == Enum.HumanoidStateType.Climbing then
		return
	end
	liberadoEm = os.clock() + RECARGA
	local sacada = not Saque.sacada(personagem)
	Saque.pedir(personagem, sacada)
	evento:FireServer("Sacar", sacada)
end)
