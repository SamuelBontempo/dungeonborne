--!strict
-- DashHandler: avisa os outros jogadores que alguém rolou, para a animação aparecer para todos.
-- O movimento em si é do cliente de quem rolou.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local INTERVALO_MINIMO = 0.6 -- menor que o rolamento + recarga, com folga para o ping

local evento = Instance.new("RemoteEvent")
evento.Name = "DashEvent"
evento.Parent = ReplicatedStorage

local ultimo: { [Player]: number } = {}

evento.OnServerEvent:Connect(function(jogador: Player)
	local agora = os.clock()
	if agora - (ultimo[jogador] or 0) < INTERVALO_MINIMO then
		return
	end
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if not personagem or not humanoid or humanoid.Health <= 0 then
		return
	end
	ultimo[jogador] = agora
	for _, outro in Players:GetPlayers() do
		if outro ~= jogador then
			evento:FireClient(outro, personagem)
		end
	end
end)

Players.PlayerRemoving:Connect(function(jogador)
	ultimo[jogador] = nil
end)
