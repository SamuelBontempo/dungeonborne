--!strict
-- PortasHandler: abre e fecha as portas a pedido de quem está perto. A porta aberta não colide.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Portas = require(ReplicatedStorage:WaitForChild("Portas")) :: any

local FOLGA = 5 -- studs a mais no alcance: o servidor vê o jogador um pouco atrasado

local evento = Instance.new("RemoteEvent")
evento.Name = Portas.EVENTO
evento.Parent = ReplicatedStorage

local folhas: { [Instance]: any } = {}
local ultimo: { [Instance]: number } = {}

CollectionService:GetInstanceRemovedSignal(Portas.TAG):Connect(function(porta)
	folhas[porta], ultimo[porta] = nil, nil
end)

-- "abrir" = o que o jogador viu e quis: dois pedidos ao mesmo tempo não se desfazem
evento.OnServerEvent:Connect(function(jogador: Player, porta: any, abrir: any)
	if typeof(porta) ~= "Instance" or type(abrir) ~= "boolean" or not CollectionService:HasTag(porta, Portas.TAG) then
		return
	end
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local corpo = personagem and personagem:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not corpo or not corpo:IsA("BasePart") then
		return
	end
	local folha = folhas[porta] or Portas.ler(porta)
	folhas[porta] = folha
	if not folha or (corpo.Position - folha.centro.Position).Magnitude > Portas.ALCANCE + FOLGA then
		return
	end
	local agora = os.clock()
	if (porta:GetAttribute("Aberta") == true) == abrir or agora - (ultimo[porta] or 0) < Portas.ESPERA * 0.7 then
		return
	end
	if abrir and porta:GetAttribute("Trancada") == true or not abrir and not Portas.livre(folha) then
		return
	end
	ultimo[porta] = agora
	Portas.colidir(folha, not abrir)
	porta:SetAttribute("Aberta", abrir)
end)
