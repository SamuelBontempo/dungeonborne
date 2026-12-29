--!strict
-- StatusHandler: os pedidos da aba Status do menu, pelo RemoteEvent "StatusEvent": ("Distribuir", { STR = 2 }) e
-- ("Redistribuir"). As regras ficam no StatusService. Responde ("EmLuta") quando não dá para redistribuir.
-- No Studio, o comando de chat "/nivel 20" muda o nível, para testar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local StatusService = require(script.Parent:WaitForChild("RPG"):WaitForChild("StatusService")) :: any
local VidaService = require(script.Parent:WaitForChild("VidaService")) :: any

local INTERVALO = 0.2 -- segundos entre dois pedidos do mesmo jogador

local evento = Instance.new("RemoteEvent")
evento.Name = "StatusEvent"
evento.Parent = ReplicatedStorage

local ultimo: { [Player]: number } = {}

evento.OnServerEvent:Connect(function(jogador: Player, acao: any, pontos: any)
	local agora = os.clock()
	if agora - (ultimo[jogador] or 0) < INTERVALO then
		return
	end
	ultimo[jogador] = agora
	if acao == "Distribuir" then
		StatusService.Distribuir(jogador, pontos)
	elseif acao == "Redistribuir" then
		if VidaService.emCombate(jogador) then
			evento:FireClient(jogador, "EmLuta")
		else
			StatusService.Redistribuir(jogador)
		end
	end
end)

Players.PlayerRemoving:Connect(function(jogador)
	ultimo[jogador] = nil
end)

if RunService:IsStudio() then
	local comando = Instance.new("TextChatCommand")
	comando.Name = "NivelTeste"
	comando.PrimaryAlias = "/nivel"
	comando.Triggered:Connect(function(origem: TextSource, texto: string)
		local jogador = Players:GetPlayerByUserId(origem.UserId)
		local nivel = tonumber(string.match(texto, "%d+"))
		if jogador and nivel then
			StatusService.Set(jogador, "EXP", 0)
			StatusService.Set(jogador, "LVL", math.clamp(nivel, 1, 100))
			StatusService.Redistribuir(jogador)
		end
	end)
	comando.Parent = TextChatService
end
