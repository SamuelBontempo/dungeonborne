--!strict
-- AtaqueHandler: recebe os golpes de espada e os socos. O cliente de quem ataca avisa quando começa e em
-- quem a lâmina (ou o punho) encostou; aqui se confere se era possível, dá o dano (Combate) e avisa todos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Andamentos = require(script.Parent:WaitForChild("Andamentos")) :: any
local Combate = require(script.Parent:WaitForChild("Combate")) :: any
local VigorService = require(script.Parent:WaitForChild("VigorService")) :: any
local Cadencia = require(ReplicatedStorage:WaitForChild("Cadencia")) :: any
local Golpes = require(ReplicatedStorage:WaitForChild("Golpes")) :: any

local ALCANCE = 5.2 -- do centro do corpo à ponta da espada
local ALCANCE_PUNHO = 3.4 -- e ao punho esticado
local FOLGA = 5 -- studs a mais, pelo atraso da rede com os dois em movimento
local RECUO_ABERTURA = 3 -- studs: o cone do acerto nasce atrás do corpo, pelo mesmo atraso
local DEFASAGEM = 0.3 -- segundos: num golpe com impulso, a posição que o servidor vê está atrasada
local FOLGA_CADENCIA = 0.15 -- segundos que a pausa entre golpes perdoa pela rede
local TROCA = 0.3 -- segundos: quem acertou antes de saber que tinha apanhado ainda acerta, os dois se cortam
local ATRASO = 0.4 -- segundos a mais para o aviso do acerto chegar

local evento = Instance.new("RemoteEvent")
evento.Name = "AtaqueEvent"
evento.Parent = ReplicatedStorage

local folegos: { [Player]: any } = {}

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
		or personagem:GetAttribute("Atordoado") == true or Andamentos.trancado(jogador)
		or (golpe.punho ~= nil) ~= (personagem:GetAttribute("Arma") == nil) then -- soco só sem arma
		return
	end
	local anterior, agora = Andamentos.de(jogador), os.clock()
	-- O anterior só pode ser cortado depois que a lâmina passou, ou bem no começo por um golpe do passo
	local decorrido = if anterior then agora - anterior.inicio else 0
	local noComeco = golpe.dePasso and anterior and next(anterior.atingidos) == nil
		and decorrido < anterior.golpe.impacto[1] + 0.1
	-- O que o dash já cortou não segura o próximo
	if anterior and not anterior.cancelado and not noComeco and decorrido < anterior.golpe.impacto[2] - 0.08 then
		return
	end
	local folego = folegos[jogador] or Cadencia.novo()
	folegos[jogador] = folego
	if noComeco or (anterior and anterior.desfeito) then
		Cadencia.desfazer(folego)
		VigorService.devolver(jogador, anterior.vigor)
		anterior.vigor = 0
	end
	if not Cadencia.pode(folego, golpe.pesado == true, FOLGA_CADENCIA) or not VigorService.pode(jogador) then
		return
	end
	Cadencia.registrar(folego, golpe)
	Andamentos.iniciar(jogador, golpe, (VigorService.gastar(jogador, golpe.vigor)))
	personagem:SetAttribute("Bloqueando", false)
	avisarOutros(jogador, "Golpe", personagem, id, componente(frente), componente(lado))
end

-- O tempo de carga é medido aqui: o cliente só diz quando segurou e quando soltou
local function carregar(jogador: Player, personagem: Model)
	local andamento = Andamentos.de(jogador)
	local carga = andamento and andamento.golpe.carga
	if not carga or andamento.carregaDesde then
		return
	end
	local agora = os.clock()
	local decorrido = agora - andamento.inicio
	if decorrido < carga[1] - 0.12 or decorrido > andamento.golpe.impacto[1] + 0.15 then
		return
	end
	andamento.carregaDesde = agora
	avisarOutros(jogador, "Carregar", personagem)
end

local function soltar(jogador: Player, personagem: Model)
	local andamento = Andamentos.de(jogador)
	local desde = andamento and andamento.carregaDesde
	if not desde or andamento.carga > 0 then
		return
	end
	local golpe, agora = andamento.golpe, os.clock()
	-- 0.06 s de tolerância, para a carga cheia na tela valer cheia aqui
	andamento.carga = math.clamp((agora - desde + 0.06) / golpe.carga[2], 0.01, 1)
	andamento.inicio = agora - golpe.carga[1]
	Cadencia.esticar(folegos[jogador], golpe.duracao - golpe.carga[1])
	avisarOutros(jogador, "Soltar", personagem)
end

local function acertar(jogador: Player, personagem: Model, tocado: any, ponto: any)
	local andamento = Andamentos.de(jogador)
	local root = personagem:FindFirstChild("HumanoidRootPart")
	-- O golpe interrompido só vale para o que já vinha pela rede
	local cortado = andamento and andamento.cancelado
		and not (andamento.interrompidoEm and os.clock() - andamento.interrompidoEm < TROCA)
	if not andamento or cortado or not root or not root:IsA("BasePart") or personagem:GetAttribute("Atordoado") == true then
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
	local alcance = if golpe.punho then ALCANCE_PUNHO else ALCANCE
	local limite = alcance + FOLGA + (golpe.alcance or 0) + math.abs(golpe.avanco[3]) * DEFASAGEM
	if plano.Magnitude > limite or math.abs(ate.Y) > ALCANCE + FOLGA then
		return
	end
	-- Quem avança passa do alvo no servidor antes ou depois do que viu na tela: medido do próprio corpo,
	-- um corte certeiro de perto pareceria dado de costas
	local olhar = root.CFrame.LookVector
	local desde = plano + olhar * (RECUO_ABERTURA + math.abs(golpe.avanco[3]) * DEFASAGEM)
	if plano.Magnitude > 3 and desde.Unit:Dot(olhar) < math.cos(math.rad(golpe.abertura)) then
		return
	end

	andamento.atingidos[alvo] = true
	local vezes = 1 + ((golpe.cargaDano or 1) - 1) * andamento.carga
	local dano, resultado = Combate.causarDano(alvo, math.round(golpe.dano * vezes), root.Position, golpe.pesado, golpe.tranco)
	if resultado == "Nada" then
		return
	end
	local vitima = Players:GetPlayerFromCharacter(alvo)
	if vitima and folegos[vitima] and resultado == "Normal" then
		Cadencia.interromper(folegos[vitima])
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
	elseif acao == "Carregar" then
		carregar(jogador, personagem)
	elseif acao == "Soltar" then
		soltar(jogador, personagem)
	elseif acao == "Fim" then
		avisarOutros(jogador, "Fim", personagem)
	end
end)

Players.PlayerRemoving:Connect(function(jogador)
	folegos[jogador] = nil
end)
