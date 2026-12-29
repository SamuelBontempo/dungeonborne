--!strict
-- DashHandler: avisa os outros jogadores que alguém rolou ou deu um passo com a espada, para a animação aparecer para todos.
-- O movimento em si é do cliente de quem rolou.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Andamentos = require(script.Parent:WaitForChild("Andamentos")) :: any
local VigorService = require(script.Parent:WaitForChild("VigorService")) :: any

local INTERVALO_MINIMO = 0.4 -- menor que o passo + recarga, com folga para o ping

local evento = Instance.new("RemoteEvent")
evento.Name = "DashEvent"
evento.Parent = ReplicatedStorage

local ultimo: { [Player]: number } = {}

-- Componente de uma direção: número de -1 a 1
local function componente(valor: any): number?
	return if type(valor) == "number" and valor >= -1.01 and valor <= 1.01 then valor else nil
end

-- Sem frente e lado é o rolamento; com os dois é o passo
evento.OnServerEvent:Connect(function(jogador: Player, frente: any, lado: any)
	local devolver = Andamentos.cancelar(jogador) -- o dash corta o golpe
	if devolver > 0 then
		VigorService.devolver(jogador, devolver)
	end
	local agora = os.clock()
	if agora - (ultimo[jogador] or 0) < INTERVALO_MINIMO then
		return
	end
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if not personagem or not humanoid or humanoid.Health <= 0 or not VigorService.pode(jogador) then
		return
	end
	ultimo[jogador] = agora
	VigorService.dash(jogador, componente(frente) ~= nil and componente(lado) ~= nil)
	for _, outro in Players:GetPlayers() do
		if outro ~= jogador then
			evento:FireClient(outro, personagem, componente(frente), componente(lado))
		end
	end
end)

Players.PlayerRemoving:Connect(function(jogador)
	ultimo[jogador] = nil
end)
