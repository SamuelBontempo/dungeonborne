--!strict
-- EspadaHandler: guarda no personagem (Attribute "EspadaSacada") se a espada está em punho.
-- Os outros jogadores leem esse atributo para ver a espada, e o combate vai poder confiar nele.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local evento = Instance.new("RemoteEvent")
evento.Name = "EspadaEvent"
evento.Parent = ReplicatedStorage

evento.OnServerEvent:Connect(function(jogador: Player, sacada: any)
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if type(sacada) ~= "boolean" or not personagem or not humanoid or humanoid.Health <= 0 then
		return
	end
	personagem:SetAttribute("EspadaSacada", sacada)
end)
