--!strict
-- AtaqueHandler: recebe os golpes de espada. O cliente de quem ataca avisa quando começa e em
-- quem a lâmina encostou; aqui se confere se era possível, dá o dano (Combate) e avisa todos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combate = require(script.Parent:WaitForChild("Combate")) :: any
local Golpes = require(ReplicatedStorage:WaitForChild("Golpes")) :: any

local ALCANCE = 5.2 -- do centro do corpo à ponta da espada
local FOLGA = 5 -- studs a mais, pelo atraso da rede com os dois em movimento
local DEFASAGEM = 0.3 -- segundos: num golpe com impulso, a posição que o servidor vê está atrasada
local ATRASO = 0.4 -- segundos a mais para o aviso do acerto chegar

local evento = Instance.new("RemoteEvent")
evento.Name = "AtaqueEvent"
evento.Parent = ReplicatedStorage

type Andamento = { golpe: any, inicio: number, atingidos: { [Model]: boolean } }
local andamentos: { [Player]: Andamento } = {}

local function avisarOutros(jogador: Player, ...: any)
	for _, outro in Players:GetPlayers() do
		if outro ~= jogador then
			evento:FireClient(outro, ...)
		end
	end
end

-- Componente de uma direção: número de -1 a 1
local function componente(valor: any): number?
	return if type(valor) == "number" and valor >= -1.01 and valor <= 1.01 then valor else nil
end

local function comecar(jogador: Player, personagem: Model, id: any, frente: any, lado: any)
	local golpe = if type(id) == "string" then Golpes[id] else nil
	if not golpe or golpe.dano <= 0 or golpe.reservado or personagem:GetAttribute("EspadaSacada") ~= true
		or personagem:GetAttribute("Atordoado") == true then
		return
	end
	local anterior, agora = andamentos[jogador], os.clock()
	-- O anterior só pode ser cortado depois que a lâmina passou, ou bem no começo por um golpe do passo
	local decorrido = if anterior then agora - anterior.inicio else 0
	local noComeco = golpe.dePasso and anterior and next(anterior.atingidos) == nil
		and decorrido < anterior.golpe.impacto[1] + 0.1
	if anterior and not noComeco and decorrido < anterior.golpe.impacto[2] - 0.08 then
		return
	end
	andamentos[jogador] = { golpe = golpe, inicio = agora, atingidos = {} }
	personagem:SetAttribute("Bloqueando", false)
	avisarOutros(jogador, "Golpe", personagem, id, componente(frente), componente(lado))
end

local function acertar(jogador: Player, personagem: Model, tocado: any, ponto: any)
	local andamento = andamentos[jogador]
	local root = personagem:FindFirstChild("HumanoidRootPart")
	if not andamento or not root or not root:IsA("BasePart") or personagem:GetAttribute("Atordoado") == true then
		return
	end
	if typeof(tocado) ~= "Instance" then
		return
	end
	local alvo = tocado :: Instance
	if not alvo:IsA("Model") or alvo == personagem or not alvo:IsDescendantOf(workspace) then
		return
	end
	local golpe = andamento.golpe
	local t = os.clock() - andamento.inicio
	if t < golpe.impacto[1] - 0.1 or t > golpe.impacto[2] + ATRASO or andamento.atingidos[alvo] then
		return
	end
	local rootAlvo = alvo:FindFirstChild("HumanoidRootPart")
	if not rootAlvo or not rootAlvo:IsA("BasePart") then
		return
	end
	local ate = rootAlvo.Position - root.Position
	local plano = ate * Vector3.new(1, 0, 1)
	local limite = ALCANCE + FOLGA + (golpe.alcance or 0) + math.abs(golpe.avanco[3]) * DEFASAGEM
	if plano.Magnitude > limite or math.abs(ate.Y) > ALCANCE + FOLGA then
		return
	end
	if plano.Magnitude > 3 and plano.Unit:Dot(root.CFrame.LookVector) < math.cos(math.rad(golpe.abertura)) then
		return
	end

	andamento.atingidos[alvo] = true
	local dano, resultado = Combate.causarDano(alvo, golpe.dano, root.Position, golpe.pesado)
	if resultado == "Nada" then
		return
	end
	-- O ponto só serve para as faíscas: longe do alvo, usa o centro dele
	local onde = rootAlvo.Position
	if typeof(ponto) == "Vector3" and (ponto - onde).Magnitude < 6 then
		onde = ponto
	end
	evento:FireAllClients("Acertou", personagem, alvo, onde, resultado, golpe.pesado == true, dano)
end

evento.OnServerEvent:Connect(function(jogador: Player, acao: any, a: any, b: any, c: any)
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if not personagem or not humanoid or humanoid.Health <= 0 then
		return
	end
	if acao == "Golpe" then
		comecar(jogador, personagem, a, b, c)
	elseif acao == "Acertou" then
		acertar(jogador, personagem, a, b)
	elseif acao == "Fim" then
		avisarOutros(jogador, "Fim", personagem)
	end
end)

Players.PlayerRemoving:Connect(function(jogador)
	andamentos[jogador] = nil
end)
