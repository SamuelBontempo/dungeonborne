--!strict
-- EspadaHandler: guarda no personagem se a espada está em punho (Attribute "EspadaSacada") e se
-- ele está bloqueando ("Bloqueando"). Os outros jogadores leem esses atributos para ver a
-- animação, e o Combate para calcular o dano.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local evento = Instance.new("RemoteEvent")
evento.Name = "EspadaEvent"
evento.Parent = ReplicatedStorage

evento.OnServerEvent:Connect(function(jogador: Player, acao: any, ligado: any)
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if type(ligado) ~= "boolean" or not personagem or not humanoid or humanoid.Health <= 0 then
		return
	end
	if acao == "Sacar" then
		-- "Arma" vem do InventarioService: sem arma equipada não há o que sacar
		if ligado and not personagem:GetAttribute("Arma") then
			return
		end
		personagem:SetAttribute("EspadaSacada", ligado)
		if not ligado then
			personagem:SetAttribute("Bloqueando", false)
		end
	elseif acao == "Bloquear" then
		personagem:SetAttribute("Bloqueando", ligado
			and personagem:GetAttribute("EspadaSacada") == true
			and personagem:GetAttribute("Atordoado") ~= true)
	end
end)
