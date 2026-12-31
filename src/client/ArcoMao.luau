--!strict
-- ArcoMao: o que é próprio de quem luta com o arco, em qualquer personagem: ele nas costas ou na mão esquerda, a flecha que sai
-- da aljava, a corda, e o corpo de quem mira. O próprio jogador mira e solta na hora (Arqueiro); os outros seguem o
-- Attribute "Mirando" e o aviso do servidor. O Animacoes chama aplicar(), maos() e posicionar() a cada quadro; a guarda,
-- os passos e os golpes de perto são do Saque com o PosesArco.
-- Como o escudo e a espada, nada disso existe no servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Articulacoes = require(ReplicatedStorage:WaitForChild("Articulacoes")) :: any
local Regras = require(ReplicatedStorage:WaitForChild("Arco")) :: any
local Conjuro = require(script.Parent:WaitForChild("Conjuro")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Ofegante = require(script.Parent:WaitForChild("Ofegante")) :: any
local Passo = require(script.Parent:WaitForChild("Passo")) :: any
local Porte = require(script.Parent:WaitForChild("Porte")) :: any
local Poses = require(script.Parent:WaitForChild("PosesArco")) :: any
local Quadros = require(script.Parent:WaitForChild("Quadros")) :: any
local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any

local ArcoMao = {}

local TEMPO_PEGAR, TEMPO_MAGIA = 0.45, 0.32 -- segundos entre as costas e a mão; o segundo quando a mão vai lançar magia
local NAS_COSTAS, SOLTA_COSTAS = 0.34, 0.85 -- parte do caminho em que a mão o alcança, e em que ele já é todo dela
local VOLTA = Vector3.new(-0.5, 0.1, 0.5) -- studs para fora do corpo no meio dessa volta
local TEMPO_DEITA, TEMPO_LEVANTA = 0.12, 0.45 -- segundos para o arco deitar no rolamento e voltar
local VOLTA_ROLANDO = 0.68 -- instante do rolamento em que ele começa a voltar: as costas já saíram do chão
local MEDIR = 0.1 -- segundos depois de a roupa mudar para medir as costas: a troca inteira já terminou
local ERGUE = 0.18 -- segundos para o corpo entrar na mira, ou sair dela
local FIO = 0.66 -- da mão do arco à corda em repouso
local PONTA_FIO = 2.28 -- do punho a onde a corda se prende
local ENCAIXE = Regras.BUSCA + Regras.ENCAIXA -- instante em que a flecha está na corda
local PEGOU = Regras.BUSCA * 0.6 -- e em que ela sai da aljava
local BRACO = 0.42 -- do punho a onde cada braço dele começa, e dobra
local VERGA = 11 -- graus que cada braço do arco dobra, ao todo, com a corda no rosto
local CARGA_CORDA, CARGA_ARCO = Vector3.new(0.06, 0, 0.2), Vector3.new(0, 0, -0.06) -- e o que o tiro carregado puxa a mais
local INCLINA = -2 -- graus que o arco tomba para a direita ao mirar
-- Onde as mãos ficam, a partir do pescoço e na direção da mira: { com a flecha na corda, com a corda no rosto }
local MAO_ARCO = { Vector3.new(0.35, -0.35, -2.1), Vector3.new(0.72, -0.2, -2.85) }
local MAO_CORDA = { Vector3.new(0.45, -0.1, -0.75), Vector3.new(0.86, 0.06, 0.02) }
local DEPOIS = Vector3.new(0.22, -0.04, 0.3) -- para onde a mão da corda vai quando solta
local SOBE = Vector3.new(-0.7, 0.1, -0.7) -- a mão do arco sobe por fora, para a corda não cortar o corpo no caminho
local DESCANSO = Vector3.new(0.17, 0.27, 0) -- a flecha passa aqui, ao lado do punho

type Pose = { [string]: number }
type Dobra = { solda: Weld, base: CFrame, pivo: CFrame, parte: number }
type Estado = {
	id: string?,
	arco: Model?, junta: Motor6D?,
	flecha: Model?, juntaFlecha: Motor6D?,
	aljava: Model?, juntaAljava: Motor6D?,
	fios: { Beam }, no: Attachment?, dobras: { Dobra },
	saque: number, -- 0 = nas costas, 1 = na mão
	encostos: any, -- onde ele e a aljava encostam nas costas (Porte)
	mudouEm: number?, -- quando a roupa mudou, se as costas ainda não foram medidas de novo
	abre: number, deita: number,
	pedido: boolean?, -- mira do próprio jogador, sem esperar o servidor
	mira: number, -- 0 a 1: quanto o corpo está na mira
	mirando: boolean,
	inclina: number, -- graus que a mira está para cima
	inclinaAlvo: number, -- e para onde ela vai: nos outros jogadores só se sabe a cada flecha
	t: number, -- segundos do tiro: negativo logo depois de soltar, 0 = a mão vai à aljava (ver Regras)
	parado: number,
	fio: number, -- 0 = corda em repouso, 1 = presa à mão direita
	soltoHa: number, -- segundos desde a última flecha
	desviou: number, -- studs que a corda tinha vindo
	pedidoCarga: boolean?, -- como "pedido"
	carga: number, -- segundos puxando além do rosto, até Regras.CARGA
	forca: number, -- da última flecha: 1, ou mais no tiro carregado
	rolando: number,
	corpo: Pose?, -- o que está nas mãos, no quadro
	dobrado: number,
	ponta: CFrame?, -- a flecha no espaço do personagem
}

local estados: { [Model]: Estado } = setmetatable({}, { __mode = "k" }) :: any

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function suave(a: number, b: number, x: number): number
	return Quadros.suave(a, b, x)
end

local function estadoDe(personagem: Model): Estado
	local atual: Estado? = estados[personagem]
	if atual then
		return atual
	end
	local novo: Estado = {
		fios = {}, dobras = {}, saque = 0, encostos = Porte.ENCOSTO_NU, mudouEm = 0, abre = 0, deita = 0, mira = 0, mirando = false, inclina = 0, inclinaAlvo = 0,
		t = 0, parado = 1, fio = 0, soltoHa = 9, desviou = 0, dobrado = 0,
		carga = 0, forca = 1, rolando = 0,
	}
	estados[personagem] = novo
	local function roupa(solda: Instance)
		if solda:IsA("Weld") and (not solda.Part0 or solda.Part0.Name == "Torso" or solda.Part0.Name == "Head") then
			novo.mudouEm = os.clock()
		end
	end
	personagem.DescendantAdded:Connect(roupa)
	personagem.DescendantRemoving:Connect(roupa)
	return novo
end

--------------------------------------------------------------------------------
-- As peças
--------------------------------------------------------------------------------

local function descartar(estado: Estado)
	for _, modelo in { estado.arco, estado.flecha, estado.aljava } :: { any } do
		modelo:Destroy()
	end
	estado.arco, estado.flecha, estado.aljava = nil, nil, nil
	estado.junta, estado.juntaFlecha, estado.juntaAljava, estado.no = nil, nil, nil, nil
	estado.fios, estado.dobras, estado.dobrado = {}, {}, 0
end

local function prender(tronco: BasePart, peca: BasePart, nome: string): Motor6D
	local junta = Instance.new("Motor6D")
	junta.Name = nome
	junta.Part0 = tronco
	junta.Part1 = peca
	junta.C0 = CFrame.identity
	junta.C1 = peca.CFrame:Inverse() -- a origem do modelo, não o centro da peça
	junta.Parent = peca
	return junta
end

local function vestir(personagem: Model, estado: Estado, item: any, id: string?)
	descartar(estado)
	estado.id = id
	local tronco = personagem:FindFirstChild("Torso") :: BasePart?
	if not item or not tronco then
		return
	end
	local arco, cabo = Porte.copiar(item.modelo, "Cabo")
	local flecha, haste = Porte.copiar(item.arco.flecha, "Haste")
	local aljava, corpo = Porte.copiar(item.arco.aljava, "Corpo")
	if not arco or not cabo or not flecha or not haste or not aljava or not corpo then
		return
	end
	arco.Name, flecha.Name, aljava.Name = Porte.NomeArco, Porte.NomeFlecha, Porte.NomeAljava
	estado.arco, estado.junta = arco, prender(tronco, cabo, "PunhoArco")
	estado.flecha, estado.juntaFlecha = flecha, prender(tronco, haste, "PunhoFlecha")
	estado.aljava, estado.juntaAljava = aljava, prender(tronco, corpo, "PunhoAljava")

	-- A corda do modelo é só para o menu: aqui são duas fitas até a mão, e os braços do arco vergam com ela
	local no = Instance.new("Attachment")
	no.Name = "Corda"
	no.Position = Vector3.new(0, 0, FIO)
	no.Parent = cabo
	estado.no = no
	for _, peca in arco:GetChildren() do
		local solda = peca:FindFirstChildOfClass("Weld")
		local lado = string.match(peca.Name, "^(%a+)_%d")
		if not peca:IsA("BasePart") or not solda then
			continue
		elseif lado == "Corda" then
			peca:Destroy()
		elseif lado == "Cima" or lado == "Baixo" then
			local sinal = if lado == "Cima" then 1 else -1
			local altura = math.abs(solda.C0.Position.Y)
			table.insert(estado.dobras, {
				solda = solda, base = solda.C0, pivo = CFrame.new(0, sinal * BRACO, 0),
				parte = sinal * math.clamp((altura - BRACO) / 1.86, 0.1, 1),
			})
		end
	end
	for _, sinal in { 1, -1 } do
		local ponta = Instance.new("Attachment")
		ponta.Name = if sinal > 0 then "PontaCima" else "PontaBaixo"
		ponta.Position = Vector3.new(0, sinal * PONTA_FIO, FIO)
		ponta.Parent = cabo
		local fio = Instance.new("Beam")
		fio.Attachment0, fio.Attachment1 = ponta, no
		fio.Width0, fio.Width1 = 0.045, 0.045
		fio.FaceCamera = true
		fio.Segments = 1
		fio.Color = ColorSequence.new(Color3.fromHex("9C9078"))
		fio.LightInfluence = 1
		fio.Transparency = NumberSequence.new(0)
		fio.Parent = cabo
		table.insert(estado.fios, fio)
	end
	aljava.Parent = personagem
	arco.Parent = personagem
end

-- Verga os braços com a corda e leva as pontas dela junto
local function vergar(estado: Estado, cabo: BasePart, quanto: number)
	if math.abs(quanto - estado.dobrado) < 0.004 then
		return
	end
	estado.dobrado = quanto
	for _, dobra in estado.dobras do
		local giro = CFrame.Angles(math.rad(VERGA * quanto * dobra.parte), 0, 0)
		dobra.solda.C0 = dobra.pivo * giro * dobra.pivo:Inverse() * dobra.base
	end
	for nome, sinal in { PontaCima = 1, PontaBaixo = -1 } do
		local ponta = cabo:FindFirstChild(nome) :: Attachment?
		if ponta then
			local pivo = CFrame.new(0, sinal * BRACO, 0)
			ponta.Position = pivo * CFrame.Angles(math.rad(VERGA * quanto * sinal), 0, 0) * Vector3.new(0, sinal * (PONTA_FIO - BRACO), FIO)
		end
	end
end

--------------------------------------------------------------------------------
-- Para o Arqueiro
--------------------------------------------------------------------------------

-- O próprio jogador entrou na mira ou saiu dela; nil = vale o que o servidor disser
function ArcoMao.pedir(personagem: Model, sim: boolean?)
	estadoDe(personagem).pedido = sim
end

function ArcoMao.mirando(personagem: Model): boolean
	local estado = estados[personagem]
	if estado and estado.pedido ~= nil then
		return estado.pedido :: boolean
	end
	return personagem:GetAttribute(Regras.ATRIBUTO) == true
end

function ArcoMao.inclinar(personagem: Model, graus: number)
	estadoDe(personagem).inclinaAlvo = math.clamp(graus, -60, 60)
end

-- Quanto a mira manda no corpo, de 0 a 1
function ArcoMao.peso(personagem: Model): number
	local estado = estados[personagem]
	return if estado then suave(0, 1, estado.mira) else 0
end

-- Quanto a corda já veio, de 0 a 1; em 1 a flecha pode sair
function ArcoMao.puxada(personagem: Model): number
	local estado = estados[personagem]
	if not estado or not estado.mirando or estado.mira < 0.95 then
		return 0
	end
	-- Pela conta, o arredondamento pode parar um triz antes de 1
	return if estado.t >= Regras.PRONTA then 1 else math.clamp((estado.t - ENCAIXE) / Regras.PUXA, 0, 1)
end

-- O tiro carregado, igual a "pedir"
function ArcoMao.pedirCarga(personagem: Model, sim: boolean?)
	estadoDe(personagem).pedidoCarga = sim
end

function ArcoMao.carregando(personagem: Model): boolean
	local estado = estados[personagem]
	if not estado or ArcoMao.puxada(personagem) < 1 then
		return false
	elseif estado.pedidoCarga ~= nil then
		return estado.pedidoCarga :: boolean
	end
	return personagem:GetAttribute(Regras.ATRIBUTO_CARGA) == true
end

-- De 0 a 1: em 1 o tiro sai com a força toda
function ArcoMao.carga(personagem: Model): number
	local estado = estados[personagem]
	return if estado then estado.carga / Regras.CARGA else 0
end

-- A flecha sai: devolve de onde (o meio dela), no espaço do personagem
function ArcoMao.soltar(personagem: Model, forte: boolean?): Vector3?
	local estado = estadoDe(personagem)
	local ponta = estado.ponta
	estado.t, estado.soltoHa, estado.forca = -Regras.SOLTA, 0, if forte then 1.9 else 1
	return if ponta then ponta * Vector3.new(0, 0, -1.5) else nil
end

-- A ponta da flecha, no espaço do personagem
function ArcoMao.ponta(personagem: Model): Vector3?
	local estado = estados[personagem]
	return if estado and estado.ponta then estado.ponta * Vector3.new(0, 0, -3) else nil
end

--------------------------------------------------------------------------------
-- A cada quadro
--------------------------------------------------------------------------------

local function misturar(pose: Pose, alvo: Pose, peso: number)
	for campo, valor in alvo do
		pose[campo] = lerp(pose[campo], valor, peso)
	end
end

-- Muda a pose de quem está com o arco. "rolando" e "ocupado" (sentado, escalando) vão de 0 a 1
function ArcoMao.aplicar(personagem: Model, pose: Pose, andando: number, noAr: number, rolando: number, ocupado: number, dt: number)
	local item = Regras.naMao(personagem)
	local estado: Estado? = estados[personagem]
	if not estado then
		if not item then
			return
		end
		estado = estadoDe(personagem)
	end
	local atual = estado :: Estado
	local id = if item then personagem:GetAttribute(Saque.AtributoArma) :: string? else nil
	if atual.id ~= id or (atual.arco and (atual.arco :: Model).Parent ~= personagem) then
		vestir(personagem, atual, item, id)
	end
	if not atual.arco then
		atual.mira, atual.mirando = 0, false
		return
	end
	if atual.saque < 1 and atual.mudouEm and os.clock() - atual.mudouEm > MEDIR then
		atual.mudouEm, atual.encostos = nil, Porte.encostos(personagem)
	end

	-- Costas e mão
	local magia = Conjuro.ocupado(personagem)
	local sobe = Saque.sacada(personagem) and Saque.comArco(personagem) and ocupado < 0.5 and not magia
	local antes = atual.saque
	atual.saque = math.clamp(antes + (if sobe then dt / TEMPO_PEGAR else -dt / (if magia then TEMPO_MAGIA else TEMPO_PEGAR)), 0, 1)
	local k = atual.saque
	atual.abre += (andando * 5 + 4 * noAr - atual.abre) * (1 - math.exp(-9 * dt))

	-- Deita rápido no mergulho e volta devagar enquanto o corpo levanta, senão dá um tranco com ele já em pé.
	-- Sentado também deita nas costas: a ponta de baixo entraria no banco
	local rola = Rolamento.instante(personagem)
	local deitado = if rola and rola < VOLTA_ROLANDO then 1 else 0
	local sobeAte, desceAte = dt / TEMPO_DEITA, dt / TEMPO_LEVANTA
	atual.rolando = math.clamp(deitado, atual.rolando - desceAte, atual.rolando + sobeAte)
	atual.deita = math.clamp(math.max(deitado, ocupado * 0.5), atual.deita - desceAte, atual.deita + sobeAte)

	-- Mira
	local golpe = Golpe.peso(personagem)
	local livre = Golpe.atual(personagem) == nil and not Golpe.preso(personagem) and not Passo.instante(personagem) and not Rolamento.instante(personagem)
		and not Saque.bloqueando(personagem) and noAr < 0.5
	atual.mirando = sobe and k >= SOLTA_COSTAS and livre and ArcoMao.mirando(personagem)
	atual.mira = math.clamp(atual.mira + (if atual.mirando then dt else -dt) / ERGUE, 0, 1)
	local mira = suave(0, 1, atual.mira) * (1 - rolando) * (1 - ocupado)
	atual.inclina += (atual.inclinaAlvo - atual.inclina) * (1 - math.exp(-30 * dt))

	-- O relógio do tiro: a flecha sai da aljava sempre que falta uma; a corda só vem com o corpo na mira
	atual.soltoHa += dt
	if k < 0.5 then
		atual.t = if sobe then -0.12 else math.min(atual.t, 0)
	else
		local ate = if atual.mirando and atual.mira > 0.55 then Regras.PRONTA else ENCAIXE
		atual.t = if atual.t > ate then ate else math.min(atual.t + dt, ate)
	end
	local t = atual.t
	if golpe > 0 then
		local _, agora = Golpe.atual(personagem)
		if agora and agora.arco and agora.punho == "Right Forearm" then
			t = math.max(t, ENCAIXE) -- o golpe é com a flecha: ela tem que estar na mão
			atual.t = t
		end
	end

	-- O tiro carregado segue puxando; solto ou desistido, a corda volta logo
	atual.carga = if ArcoMao.carregando(personagem) then math.min(atual.carga + dt, Regras.CARGA) else math.max(atual.carga - dt * 6, 0)

	-- O corpo: abre para o lado conforme a corda vem
	if mira > 0.001 then
		local puxa = if t < 0 then 1 else math.max(1 - suave(0, 0.24, t), suave(ENCAIXE - 0.06, Regras.PRONTA, t))
		local parado = 1 - andando
		atual.parado = puxa
		local alvo = table.clone(Poses.MIRA) :: Pose
		misturar(alvo, Poses.ENCAIXE, 1 - puxa)
		local carga = suave(0, Regras.CARGA, atual.carga)
		for campo, valor in Poses.CARGA do
			alvo[campo] += valor * carga
		end
		for _, campo in Poses.PERNAS do
			alvo[campo] = lerp(pose[campo], alvo[campo], parado)
		end
		-- Andando o quadril fica com os passos e quem vira é o peito
		local yaw = lerp(Poses.YAW_ANDANDO, alvo.yaw, parado)
		alvo.chestY += alvo.yaw - yaw
		alvo.yaw = yaw
		local cima = atual.inclina
		alvo.chestZ -= cima * 0.32 * puxa
		alvo.chestX += cima * 0.1
		misturar(pose, alvo, mira)
		-- A cabeça olha para o alvo, qualquer que seja o giro do tronco
		local tronco = CFrame.fromEulerAnglesYXZ(math.rad(pose.pitch), math.rad(pose.yaw), math.rad(pose.roll))
			* CFrame.fromEulerAnglesYXZ(math.rad(pose.chestX), math.rad(pose.chestY), math.rad(pose.chestZ))
		local x, y, z = (tronco:Inverse() * CFrame.fromEulerAnglesYXZ(math.rad(cima * 0.8), math.rad(-7), math.rad(-3))):ToEulerAnglesYXZ()
		pose.headX = lerp(pose.headX, math.deg(x), mira)
		pose.headY = lerp(pose.headY, math.deg(y), mira)
		pose.headZ = lerp(pose.headZ, math.deg(z), mira)
	end

	-- A mão direita vai à aljava, mirando ou não
	local daMao = (1 - golpe) * (1 - rolando) * (1 - ocupado) * (if magia then 0 else 1) * (1 - 0.6 * noAr)
	local busca = suave(0, PEGOU, t) * (1 - suave(PEGOU, ENCAIXE + 0.02, t)) * suave(0.4, 0.8, k)
	if busca > 0.001 then
		misturar(pose, Poses.ALJAVA, busca * daMao)
	end
	-- E a esquerda às costas, para tirar ou devolver o arco
	if k < 1 and k > 0 and not magia then
		misturar(pose, Poses.PEGAR, suave(0, NAS_COSTAS, k) * (1 - suave(NAS_COSTAS, 1, k)) * (1 - rolando) * (1 - ocupado))
	end

	-- Corda: presa à mão a partir do encaixe, e solta de uma vez
	local presa = if atual.mirando then suave(ENCAIXE - 0.08, ENCAIXE, t) else 0
	atual.fio = if t < 0 then 0 elseif presa >= atual.fio then presa else math.max(atual.fio - dt * 9, presa)
	atual.corpo = Saque.corpo(personagem) or atual.corpo
end

-- Onde as mãos ficam na mira: uma função do peito, para o Esqueleto (solvePose)
function ArcoMao.maos(personagem: Model): any
	local estado = estados[personagem]
	local mira = if estado then suave(0, 1, estado.mira) else 0
	if not estado or mira <= 0.001 then
		return nil
	end
	local t, puxa = estado.t, estado.parado
	local solta = if t < 0 then suave(-Regras.SOLTA, -Regras.SOLTA * 0.3, t) else 1 - suave(0, 0.14, t)
	-- A mão da corda sai da linha para ir à aljava e volta a ela com a flecha
	local naLinha = if t < 0 then 1 else math.max(1 - suave(0, 0.13, t), suave(PEGOU, ENCAIXE, t))
	-- Segurando a corda no rosto, o braço treme de leve
	local carga = suave(0, Regras.CARGA, estado.carga)
	local treme = if t >= Regras.PRONTA then 1 + 1.6 * carga else 0
	local tempo = os.clock()
	local tremor = Vector3.new(math.sin(tempo * 9), math.sin(tempo * 13 + 1), 0) * 0.008 * treme
	-- O tranco da corda solta passa para a mão do arco
	local tranco = math.exp(-estado.soltoHa * 14) * math.sin(math.min(estado.soltoHa * 30, 9)) * 0.1 * estado.forca
	return function(peito: CFrame): any
		local base = peito * Vector3.new(0, 1, 0)
		local giro = CFrame.new(base) * CFrame.Angles(math.rad(estado.inclina), 0, 0)
		local arco = MAO_ARCO[1]:Lerp(MAO_ARCO[2], puxa) + Vector3.new(0, 0, -tranco) + tremor + CARGA_ARCO * carga
			+ SOBE * math.sin(math.pi * mira)
		local corda = MAO_CORDA[1]:Lerp(MAO_CORDA[2], puxa) + tremor + CARGA_CORDA * carga + DEPOIS * (if t < 0.14 then solta else 0)
		return { [1] = { alvo = giro * corda, peso = mira * naLinha }, [-1] = { alvo = giro * arco, peso = mira } }
	end
end

-- Encaixa tudo. "esquerdo" e "direito" (antebraços) e "tronco" = posições no espaço do personagem, com a pose do quadro
function ArcoMao.posicionar(personagem: Model, esquerdo: CFrame, direito: CFrame, tronco: CFrame)
	local estado = estados[personagem]
	if not estado or not estado.junta or not estado.juntaFlecha or not estado.juntaAljava then
		return
	end
	local dentro = tronco:Inverse()
	estado.juntaAljava.Transform = Porte.aljavaNasCostas(estado.encostos.aljava)
	local k, t = estado.saque, estado.t
	local cabo = estado.junta.Part1 :: BasePart
	local costas = Porte.arcoNasCostas(estado.encostos.arco, estado.abre, suave(0, 1, estado.deita)) + Vector3.new(0, 0, 0.25 * suave(0, NAS_COSTAS, k))
	local corpo = estado.corpo or Poses.GUARDA
	local maoE, maoD = (esquerdo * Articulacoes.MAO).Position, (direito * Articulacoes.MAO).Position
	local mira = suave(0, 1, estado.mira)

	-- O arco: a direção da pose, a da mira, ou pendendo de quem está sem fôlego
	local giro = CFrame.Angles(0, math.rad(corpo.arcoY), 0) * CFrame.Angles(math.rad(corpo.arcoX), 0, 0)
		* CFrame.Angles(0, 0, math.rad(corpo.arcoZ)) * CFrame.Angles(0, math.rad(corpo.arcoG), 0)
	giro = giro:Lerp(CFrame.Angles(math.rad(-58), 0, 0), Ofegante.respiro(personagem))
	local linha = CFrame.Angles(math.rad(estado.inclina), 0, 0)
	giro = giro:Lerp(linha * CFrame.Angles(0, 0, math.rad(INCLINA)), mira)
	-- Rolando ele deita na largura do corpo, no eixo do giro, para não fincar no chão. Golpe e mira não esperam ele voltar
	local rolando = suave(0, 1, estado.rolando) * (1 - mira) * (1 - Golpe.peso(personagem))
	giro = giro:Lerp(CFrame.Angles(0, 0, math.rad(90)), rolando)
	local arco = CFrame.new(maoE) * giro
	if k < SOLTA_COSTAS then
		local passou = suave(NAS_COSTAS, SOLTA_COSTAS, k)
		arco = tronco * CFrame.new(VOLTA * math.sin(math.pi * passou)) * costas:Lerp(dentro * arco, passou)
	end
	estado.junta.Transform = dentro * arco

	-- A flecha: deitada na mão, de ponta para baixo saindo da aljava, ou na corda apontada para o alvo
	local tem = k > 0.5 and t >= PEGOU and Saque.comArco(personagem) and not Conjuro.ocupado(personagem)
	local flecha = estado.flecha :: Model
	local pai = if tem then personagem else nil
	if flecha.Parent ~= pai then
		flecha.Parent = pai
	end
	local naMao = CFrame.fromEulerAnglesYXZ(math.rad(corpo.flechaX), math.rad(corpo.flechaY), 0)
	local pega = corpo.flechaP
	local saindo = 1 - suave(PEGOU, ENCAIXE, t)
	naMao = naMao:Lerp(CFrame.Angles(math.rad(-80), 0, 0), saindo)
	pega = lerp(pega, 0.2, saindo)
	local naCorda = mira * suave(PEGOU + 0.05, ENCAIXE, t)
	local apoio = arco * DESCANSO
	if naCorda > 0 and (apoio - maoD).Magnitude > 0.1 then
		naMao = naMao:Lerp(CFrame.lookAt(Vector3.zero, apoio - maoD), naCorda)
		pega = lerp(pega, 0, naCorda)
	end
	naMao = naMao:Lerp(CFrame.Angles(0, math.rad(90), 0), rolando)
	pega = lerp(pega, 1.5, rolando)
	local ponta = CFrame.new(maoD) * naMao * CFrame.new(0, 0, pega)
	estado.ponta = ponta
	estado.juntaFlecha.Transform = dentro * ponta

	-- A corda segue a mão; solta, treme em volta do lugar dela
	local no = estado.no :: Attachment
	local repouso = Vector3.new(0, 0, FIO)
	local treme = math.exp(-estado.soltoHa * 11) * math.cos(estado.soltoHa * 95) * 0.13 * estado.forca
	local daMao = arco:Inverse() * maoD
	local onde = repouso:Lerp(daMao, estado.fio) + Vector3.new(0, 0, if estado.fio <= 0 and estado.soltoHa < 0.6 then treme else 0)
	-- "no" é filho do Cabo, que está na origem do modelo
	no.Position = onde
	vergar(estado, cabo, math.clamp((onde.Z - FIO) / 2.1, -0.1, 1.25))
end

return ArcoMao
