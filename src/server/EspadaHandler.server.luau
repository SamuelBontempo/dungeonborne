--!strict
-- EspadaHandler: guarda no personagem se a espada está em punho (Attribute "EspadaSacada") e se
-- ele está bloqueando ("Bloqueando"). Os outros jogadores leem esses atributos para ver a
-- animação, e o Combate para calcular o dano.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Andamentos = require(script.Parent:WaitForChild("Andamentos")) :: any

local evento = Instance.new("RemoteEvent")
evento.Name = "EspadaEvent"
evento.Parent = ReplicatedStorage

local pedidos: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- conta os pedidos de bloqueio

-- No meio de um golpe o bloqueio espera ele soltar o corpo, se o jogador ainda estiver segurando
local function bloquear(jogador: Player, personagem: Model, ligado: boolean)
	local este = (pedidos[personagem] or 0) + 1
	pedidos[personagem] = este
	while ligado and Andamentos.falta(jogador) > 0 do
		task.wait(Andamentos.falta(jogador))
		if pedidos[personagem] ~= este or jogador.Character ~= personagem then
			return
		end
	end
	personagem:SetAttribute("Bloqueando", ligado
		and personagem:GetAttribute("EspadaSacada") == true
		and personagem:GetAttribute("Atordoado") ~= true
		and personagem:GetAttribute("Ofegante") ~= true)
end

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
			bloquear(jogador, personagem, false)
		end
	elseif acao == "Bloquear" then
		bloquear(jogador, personagem, ligado)
	end
end)
