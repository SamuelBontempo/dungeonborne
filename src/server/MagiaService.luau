--!strict
-- MagiaService: as regras das magias. O cliente de quem lança anima e mira na hora; aqui se confere mana, recarga e
-- alcance e se dá o dano. Abaixo, o caminho da bola; o do pilar está na seção dele. A ordem é: Conjurar (a magia nasce na mão), Soltar (o braço vai), Lancar (sai da
-- mão, gasta a mana e começa a recarga) e Estourar. Quem diz onde a bola bateu é o cliente que a viu bater, dentro do que
-- a trajetória permite: assim ela não atravessa quem ele acertou na tela. Também devolve a mana com o tempo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Magias = require(ReplicatedStorage:WaitForChild("Magias")) :: any
local MiraChao = require(ReplicatedStorage:WaitForChild("MiraChao")) :: any
local Andamentos = require(script.Parent:WaitForChild("Andamentos")) :: any
local Combate = require(script.Parent:WaitForChild("Combate")) :: any
local Recompensas = require(script.Parent:WaitForChild("Recompensas")) :: any
local StatusService = require(script.Parent:WaitForChild("RPG"):WaitForChild("StatusService")) :: any
local VidaService = require(script.Parent:WaitForChild("VidaService")) :: any

local FOLGA = 0.12 -- segundos que se perdoa pela rede
local DA_MAO = 8 -- studs: o mais longe do corpo que a bola pode nascer
local DESVIO, SOBRA = 4, 3 -- studs que o ponto da batida pode sair da linha e passar do fim dela
local ATRASO = 0.4 -- segundos: quanto a bola do cliente pode estar adiantada em relação à daqui
local LARGURA = 1.2 -- do centro do corpo à beira dele: a explosão pega o corpo, não o centro
local DIRETO = 3.5 -- studs: a esta distância a explosão foi em cima do alvo, e o golpe vem de quem lançou
local ERRO_CHAO = 4 -- studs que o círculo pedido pode estar longe de onde daria para pôr
local ALTURA = 16 -- studs acima do chão em que o pilar pega
local ENTRE_QUEIMAS = 0.1
local PLANO = Vector3.new(1, 0, 1)
local VOLTA = 0.04 -- parte da mana máxima que volta por segundo
local PASSO = 0.5 -- segundos entre duas contas da mana

type Conjuro = { magia: any, personagem: Model, inicio: number, golpes: number }
type Circulo = { magia: any, personagem: Model, golpes: number }
type Voo = { n: number, magia: any, personagem: Model, origem: Vector3, direcao: Vector3, ate: number, inicio: number }

local MagiaService = {}

local conjuros: { [Player]: Conjuro } = {}
local circulos: { [Player]: Circulo } = {}
local voos: { [Player]: { [number]: Voo } } = {}
local prontaEm: { [Player]: { [string]: number } } = {}

local evento = Instance.new("RemoteEvent")
evento.Name = "MagiaEvent"
evento.Parent = ReplicatedStorage
MagiaService.evento = evento

local function avisarOutros(jogador: Player, ...: any)
	for _, outro in Players:GetPlayers() do
		if outro ~= jogador then
			evento:FireClient(outro, ...)
		end
	end
end

local function corpoDe(jogador: Player): (Model?, BasePart?)
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local root = personagem and personagem:FindFirstChild("HumanoidRootPart")
	if not personagem or not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") or jogador:GetAttribute("NoMenu") then
		return nil, nil
	end
	return personagem, root
end

local function golpesLevados(personagem: Model): number
	return (personagem:GetAttribute("Atingido") :: number?) or 0
end

--------------------------------------------------------------------------------
-- LANÇAR
--------------------------------------------------------------------------------

function MagiaService.cancelar(jogador: Player)
	local preso = conjuros[jogador] or circulos[jogador]
	if preso then
		conjuros[jogador], circulos[jogador] = nil, nil
		avisarOutros(jogador, "Cancelou", preso.personagem)
	end
end

-- "equipadas" = as casas dele: só sai o que está em uma delas
function MagiaService.conjurar(jogador: Player, equipadas: any, id: any)
	local magia = Magias.obter(id)
	local personagem = corpoDe(jogador)
	if not magia or not personagem or not Magias.casaDe(equipadas, magia.id) or Andamentos.trancado(jogador) or circulos[jogador]
		or personagem:GetAttribute("Ofegante") == true or personagem:GetAttribute("Atordoado") == true
		or os.clock() < ((prontaEm[jogador] or {})[magia.id] or 0) - FOLGA
		or (StatusService.GetStat(jogador, "MP") or 0) < magia.mana then
		return
	end
	personagem:SetAttribute("Bloqueando", false)
	conjuros[jogador] = { magia = magia, personagem = personagem, inicio = os.clock(), golpes = golpesLevados(personagem) }
	avisarOutros(jogador, "Conjurou", personagem, magia.id)
end

-- O conjuro em andamento, se ele ainda vale: um golpe recebido o desfaz
local function conjuroDe(jogador: Player): Conjuro?
	local conjuro = conjuros[jogador]
	if not conjuro then
		return nil
	end
	local personagem = corpoDe(jogador)
	if personagem ~= conjuro.personagem or golpesLevados(conjuro.personagem) ~= conjuro.golpes then
		MagiaService.cancelar(jogador)
		return nil
	end
	return conjuro
end

function MagiaService.soltar(jogador: Player)
	local conjuro = conjuroDe(jogador)
	if conjuro then
		avisarOutros(jogador, "Soltou", conjuro.personagem)
	end
end

local function finito(v: any): boolean
	return typeof(v) == "Vector3" and v.Magnitude < 1e6 -- NaN também falha aqui
end

-- Gasta a mana e começa a recarga; false = não podia lançar agora
local function pagar(jogador: Player, magia: any, inicio: number): boolean
	local agora = os.clock()
	local mana = StatusService.GetStat(jogador, "MP") or 0
	if mana < magia.mana or agora - inicio < magia.formar + Magias.SOLTA - FOLGA * 2 then
		return false
	end
	StatusService.Set(jogador, "MP", mana - magia.mana)
	local prontas = prontaEm[jogador] or {}
	prontas[magia.id] = agora + magia.recarga
	prontaEm[jogador] = prontas
	return true
end

function MagiaService.lancar(jogador: Player, n: any, origem: any, mira: any)
	local conjuro = conjuroDe(jogador)
	if not conjuro then
		return
	elseif conjuro.magia.forma == "pilar" then
		MagiaService.riscar(jogador, conjuro, n)
		return
	end
	conjuros[jogador] = nil
	local personagem, magia = conjuro.personagem, conjuro.magia
	local _, root = corpoDe(jogador)
	local agora = os.clock()
	if not root or type(n) ~= "number" or n ~= n or not finito(origem) or not finito(mira) or (mira - origem).Magnitude < 0.1
		or (origem - root.Position).Magnitude > DA_MAO or not pagar(jogador, magia, conjuro.inicio) then
		avisarOutros(jogador, "Cancelou", personagem)
		return
	end

	local direcao = (mira - origem).Unit
	-- Encostado na parede a mão pode já estar do outro lado: a linha começa no peito
	local toque = MiraChao.parede(root.Position, origem - root.Position, { personagem }) or MiraChao.parede(origem, direcao * magia.alcance, { personagem })
	local ate = if toque then math.max((toque.Position - origem):Dot(direcao), 0) else magia.alcance
	local voo: Voo = { n = n, magia = magia, personagem = personagem, origem = origem, direcao = direcao, ate = ate, inicio = agora }
	local dele = voos[jogador] or {}
	voos[jogador] = dele
	dele[n] = voo
	avisarOutros(jogador, "Lancou", personagem, magia.id, n, origem, direcao)
	-- Sem aviso do cliente (caiu, ou não quis dizer), ela explode sozinha no fim da linha
	task.delay(ate / magia.velocidade + ATRASO * 2, function()
		if dele[n] == voo then
			MagiaService.estourar(jogador, n, origem + direcao * ate)
		end
	end)
end

--------------------------------------------------------------------------------
-- EXPLOSÃO
--------------------------------------------------------------------------------

-- Fere cada um que as peças mostram, uma vez só. "parteDe" = quanto do dano chega a quem está ali
local function queimar(jogador: Player, magia: any, personagem: Model, ponto: Vector3, origem: Vector3, pecas: { BasePart },
	vistos: { [Model]: boolean }, parteDe: (Vector3) -> number)
	local acertos = {}
	local bruto = Magias.dano(jogador, magia)
	for _, peca in pecas do
		local alvo = peca:FindFirstAncestorOfClass("Model")
		while alvo and not alvo:FindFirstChildOfClass("Humanoid") do
			alvo = alvo:FindFirstAncestorOfClass("Model")
		end
		local root = alvo and alvo:FindFirstChild("HumanoidRootPart")
		if not alvo or vistos[alvo] or not root or not root:IsA("BasePart") then
			continue
		end
		local ate = root.Position - ponto
		local parte = parteDe(ate)
		-- Atrás de uma parede o fogo não chega
		if parte <= 0 or MiraChao.parede(ponto, ate, { personagem }) then
			continue
		end
		vistos[alvo] = true
		-- Em cima do alvo não há "lado" da explosão: para o bloqueio e o empurrão, o golpe vem de quem lançou
		local de = if (ate * PLANO).Magnitude < DIRETO then origem else ponto
		local dano, resultado = Combate.causarDano(alvo, math.round(bruto * parte * 10) / 10, de, magia.pesado, magia.tranco, jogador, magia.repele)
		if resultado ~= "Nada" then
			VidaService.lutou(jogador)
			Recompensas.acertou(alvo, jogador, dano)
			table.insert(acertos, { alvo = alvo, dano = dano, resultado = resultado })
		end
	end
	if #acertos > 0 then
		evento:FireAllClients("Queimou", personagem, ponto, acertos)
	end
end

local function semEle(personagem: Model): OverlapParams
	local filtro = OverlapParams.new()
	filtro.FilterType = Enum.RaycastFilterType.Exclude
	filtro.FilterDescendantsInstances = { personagem }
	return filtro
end

function MagiaService.estourar(jogador: Player, n: any, ponto: any)
	local voo = if type(n) == "number" and voos[jogador] then voos[jogador][n] else nil
	if not voo or not finito(ponto) then
		return
	end
	voos[jogador][n] = nil
	-- Longe demais da linha, além da parede ou cedo demais: explode onde a bola pode estar
	local andou = (ponto - voo.origem):Dot(voo.direcao)
	local podia = math.min(voo.ate, (os.clock() - voo.inicio + ATRASO) * voo.magia.velocidade)
	local certo = voo.origem + voo.direcao * math.clamp(andou, 0, podia)
	if andou > podia + SOBRA or (ponto - certo).Magnitude > DESVIO then
		ponto = certo
	end
	avisarOutros(jogador, "Estourou", voo.personagem, voo.n, ponto)
	local magia = voo.magia
	local raio = Magias.raio(jogador, magia)
	queimar(jogador, magia, voo.personagem, ponto, voo.origem, workspace:GetPartBoundsInRadius(ponto, raio + LARGURA, semEle(voo.personagem)), {}, function(ate)
		return Magias.parte(magia, math.max(ate.Magnitude - LARGURA, 0), raio)
	end)
end

--------------------------------------------------------------------------------
-- PILAR
-- O "Lancar" dele é a mão tocando o chão: a mana sai, e o círculo aparece para todos ("Riscou"). Quem lançou fica preso
-- ali até o fogo sair ("Brotou"); um golpe recebido, o Q ou a morte apagam o círculo antes disso.
--------------------------------------------------------------------------------

local function brotar(jogador: Player, circulo: Circulo, ponto: Vector3)
	local magia, personagem = circulo.magia, circulo.personagem
	local _, root = corpoDe(jogador)
	if not root or jogador.Character ~= personagem or golpesLevados(personagem) ~= circulo.golpes then
		MagiaService.cancelar(jogador)
		return
	end
	circulos[jogador] = nil
	avisarOutros(jogador, "Brotou", personagem)
	local origem, raio = root.Position, Magias.raio(jogador, magia)
	local centro = ponto + Vector3.yAxis * 1.5 -- um pouco acima, para um degrau não contar como parede
	local caixa, tamanho = CFrame.new(ponto + Vector3.yAxis * ALTURA / 2), Vector3.new(raio * 2, ALTURA, raio * 2)
	local filtro, vistos = semEle(personagem), {}
	-- Quem entrar enquanto ele arde também se queima, uma vez só
	for i = 0, math.floor(magia.queima / ENTRE_QUEIMAS) do
		if i > 0 then
			task.wait(ENTRE_QUEIMAS)
			if not jogador.Parent then
				return
			end
		end
		queimar(jogador, magia, personagem, centro, origem, workspace:GetPartBoundsInBox(caixa, tamanho, filtro), vistos, function(ate)
			return Magias.parte(magia, math.max((ate * PLANO).Magnitude - LARGURA, 0), raio)
		end)
	end
end

function MagiaService.riscar(jogador: Player, conjuro: Conjuro, pedido: any)
	local personagem, magia = conjuro.personagem, conjuro.magia
	local _, root = corpoDe(jogador)
	conjuros[jogador] = nil
	local ponto = if root and finito(pedido) then MiraChao.ponto(root.Position, pedido, magia.alcance, { personagem }) else nil
	if not ponto or not pagar(jogador, magia, conjuro.inicio) then
		avisarOutros(jogador, "Cancelou", personagem)
		return
	end
	-- O servidor vê quem lança um pouco atrasado: um desvio pequeno é da rede
	if (pedido - ponto).Magnitude < ERRO_CHAO then
		ponto = pedido
	end
	local circulo: Circulo = { magia = magia, personagem = personagem, golpes = conjuro.golpes }
	circulos[jogador] = circulo
	avisarOutros(jogador, "Riscou", personagem, magia.id, ponto)
	task.delay(magia.brota, function()
		if circulos[jogador] == circulo then
			brotar(jogador, circulo, ponto)
		end
	end)
end

--------------------------------------------------------------------------------
-- MANA
--------------------------------------------------------------------------------

local acumulado = 0
RunService.Heartbeat:Connect(function(dt)
	acumulado += dt
	if acumulado < PASSO then
		return
	end
	local passou = math.min(acumulado, PASSO * 2)
	acumulado = 0
	for _, jogador in Players:GetPlayers() do
		local mana, maximo = StatusService.GetStat(jogador, "MP"), StatusService.GetStat(jogador, "MaxMP")
		if mana and maximo and mana < maximo then
			StatusService.Set(jogador, "MP", math.min(mana + maximo * VOLTA * passou, maximo))
		end
	end
end)

function MagiaService.esquecer(jogador: Player)
	conjuros[jogador], circulos[jogador], voos[jogador], prontaEm[jogador] = nil, nil, nil, nil
end

-- Corpo novo, nada na mão
function MagiaService.renasceu(jogador: Player)
	MagiaService.cancelar(jogador)
end

return MagiaService
