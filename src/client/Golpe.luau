--!strict
-- Golpe: qual ataque cada personagem está fazendo e em que instante. O Ataque decide e move, o
-- Saque veste a pose, o Animacoes dá a volta do corpo; todos leem daqui.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Quadros = require(script.Parent:WaitForChild("Quadros")) :: any
local PosesGolpe = require(script.Parent:WaitForChild("PosesGolpe")) :: any
local PosesArco = require(script.Parent:WaitForChild("PosesArco")) :: any
local PosesFoice = require(script.Parent:WaitForChild("PosesFoice")) :: any
local PosesPunhos = require(script.Parent:WaitForChild("PosesPunhos")) :: any
local PosesEscudo = require(script.Parent:WaitForChild("PosesEscudo")) :: any
local Golpes = require(ReplicatedStorage:WaitForChild("Golpes")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local Impulso = require(ReplicatedStorage:WaitForChild("Impulso")) :: any

local Golpe = {}

local CEDE = 0.03 -- segundos de pose que ainda correm quando o golpe para para carregar
local EMBALO = 90 -- graus: o máximo que o movimento de antes empurra o começo do golpe
local SAIDA = 0.17 -- segundos para o corpo voltar ao andar, à guarda ou ao bloqueio

type Pose = { [string]: number }
type Dados = {
	id: string,
	golpe: any,
	inicio: number,
	congelado: number?, -- instante em que a cena parou no acerto
	congeladoAte: number,
	fim: number?, -- quando terminou ou foi interrompido; dali em diante a pose só se desfaz
	quadros: any?,
	braco: any?, -- quadros do braço do escudo
	parouEm: number?, -- instante do golpe em que começou a carregar
	carregaDesde: number?, -- os.clock() disso; nil quando não está carregando
	soltoEm: number?, -- os.clock() de quando soltou
	torcao: number?, -- quanto o corpo tinha se recolhido ao soltar
	saiuEm: number?, -- os.clock() da piscada: o golpe vai sair
	frente: number, -- para onde o golpe anda, visto pelo personagem: 1 = frente, -1 = trás
	lado: number, -- 1 = direita, -1 = esquerda
	lista: any?, -- quadros, quando não são os do id
}

local ativos: { [Model]: Dados } = setmetatable({}, { __mode = "k" }) :: any

-- Quem levou um golpe não ataca até este os.clock()
local presoAte: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Chamada quando o golpe de alguém acaba, por qualquer motivo
Golpe.aoTerminar = nil :: ((personagem: Model) -> ())?

function Golpe.iniciar(personagem: Model, id: string, frente: number?, lado: number?)
	local golpe = Golpes[id]
	if golpe then
		ativos[personagem] = { id = id, golpe = golpe, inicio = os.clock(), congeladoAte = 0,
			frente = frente or 1, lado = lado or 0 }
	end
end

-- Levou um golpe: o que ele fazia acaba e o corpo cambaleia, partindo de onde estava. "defesa" é quando já dá
-- para esquivar ou bloquear; frente e lado, para onde ele é empurrado. Sem "corpo" (no meio de um passo ou
-- rolamento) a animação dele segue, só o ataque fica preso
function Golpe.trancar(personagem: Model, tempo: number, defesa: number, frente: number, lado: number, punhos: boolean, corpo: boolean, torcido: number, arco: boolean?)
	presoAte[personagem] = os.clock() + tempo
	if not corpo then
		return
	end
	local golpe = table.clone(Golpes.Tranco)
	golpe.duracao, golpe.encadeia = tempo, tempo
	golpe.solta, golpe.impacto = defesa, { defesa, defesa }
	golpe.empurra = { frente, lado }
	golpe.avanco = Impulso.empurrao(personagem:GetAttribute("Empurrao")).avanco
	-- Alterna o lado, para dois golpes seguidos não parecerem o mesmo tranco. Cortado no meio de um golpe, com
	-- o peito já torcido ("torcido", em graus), segue para o lado em que estava em vez de chicotear
	local vezes = (personagem:GetAttribute("Atingido") :: number?) or 0
	local esquerda = if math.abs(torcido) > 14 then torcido > 0 else vezes % 2 == 0
	local nome = if esquerda then "TrancoL" else "TrancoR"
	ativos[personagem] = { id = "Tranco", golpe = golpe, inicio = os.clock(), congeladoAte = 0, frente = 1, lado = 0,
		lista = if arco then PosesArco.GOLPES[nome] elseif Itens.comFoice(personagem) then PosesFoice.GOLPES[nome] elseif punhos then PosesPunhos.GOLPES[nome] else PosesGolpe[nome] }
end

function Golpe.preso(personagem: Model): boolean
	return os.clock() < (presoAte[personagem] or 0)
end

function Golpe.encerrar(personagem: Model)
	local dados = ativos[personagem]
	if dados and not dados.fim then
		dados.fim = os.clock()
		if Golpe.aoTerminar then
			Golpe.aoTerminar(personagem)
		end
	end
end

local function instante(dados: Dados): number
	local agora = os.clock()
	local congelado = dados.congelado
	if congelado then
		if agora < dados.congeladoAte then
			return congelado
		end
		dados.inicio = dados.congeladoAte - congelado
		dados.congelado = nil
	end
	local desde = dados.carregaDesde
	if desde then
		-- Freia em vez de travar de uma vez
		return (dados.parouEm :: number) + CEDE * (1 - math.exp(-(agora - desde) / CEDE))
	end
	return agora - dados.inicio
end

-- Quanto o corpo se recolhe por causa da carga, de 0 a 1
local function recolher(dados: Dados): number
	local agora = os.clock()
	local desde, solto = dados.carregaDesde, dados.soltoEm
	if desde then
		return 1 - math.exp(-(agora - desde) * 5)
	elseif solto then
		return (dados.torcao or 0) * (1 - Quadros.suave(0, 0.1, agora - solto))
	end
	return 0
end

-- Segura o golpe no alto: o pesado carregando ou o aéreo à espera da queda. Quem decide a hora de soltar é o Ataque
function Golpe.carregar(personagem: Model)
	local dados = ativos[personagem]
	if dados and not dados.fim and dados.golpe.carga and not dados.carregaDesde and not dados.soltoEm then
		dados.parouEm = instante(dados)
		dados.carregaDesde = os.clock()
	end
end

function Golpe.soltarCarga(personagem: Model)
	local dados = ativos[personagem]
	if dados and dados.carregaDesde then
		local agora = os.clock()
		dados.torcao = recolher(dados)
		dados.inicio = agora - instante(dados)
		dados.carregaDesde, dados.soltoEm = nil, agora
	end
end

-- Segundos carregando (ou esperando a queda), ou nil
function Golpe.carregando(personagem: Model): number?
	local dados = ativos[personagem]
	return if dados and not dados.fim and dados.carregaDesde then os.clock() - dados.carregaDesde else nil
end

-- O que a espada mostra num pesado: se é pesado, carga de 0 a 1, segundos desde a carga máxima e
-- segundos desde que o golpe começou a sair
function Golpe.sinais(personagem: Model): (boolean, number, number?, number?)
	local dados = ativos[personagem]
	if not dados or dados.fim or not dados.golpe.aviso then
		return false, 0, nil, nil
	end
	local agora = os.clock()
	if dados.carregaDesde then
		local cheia = dados.golpe.carga[2]
		local tempo = agora - dados.carregaDesde
		return true, math.min(tempo / cheia, 1), if tempo >= cheia then tempo - cheia else nil, nil
	end
	if not dados.saiuEm and instante(dados) >= dados.golpe.aviso then
		dados.saiuEm = agora
	end
	return true, 0, nil, if dados.saiuEm then agora - dados.saiuEm else nil
end

-- Segundos desde o começo, os números do golpe e o nome dele; nil se não há golpe em andamento
function Golpe.atual(personagem: Model): (number?, any, string?)
	local dados = ativos[personagem]
	if not dados or dados.fim then
		return nil, nil, nil
	end
	local t = instante(dados)
	if t >= dados.golpe.duracao then
		Golpe.encerrar(personagem)
		return nil, nil, nil
	end
	return t, dados.golpe, dados.id
end

-- Segura a pose por um instante: é o que dá peso ao acerto
function Golpe.congelar(personagem: Model, segundos: number)
	local dados = ativos[personagem]
	if dados and not dados.fim and not dados.congelado then
		dados.congelado = instante(dados)
		dados.congeladoAte = os.clock() + segundos
	end
end

function Golpe.congelado(personagem: Model): boolean
	local dados = ativos[personagem]
	return dados ~= nil and dados.congelado ~= nil
end

function Golpe.cortando(personagem: Model): boolean
	local t, golpe = Golpe.atual(personagem)
	return t ~= nil and t >= golpe.impacto[1] and t <= golpe.impacto[2]
end

-- Studs a mais do corte que está saindo agora
function Golpe.alcance(personagem: Model): number
	local dados = ativos[personagem]
	return if dados then dados.golpe.alcance or 0 else 0
end

Golpe.velocidade = Impulso.golpe

-- Quanto o golpe manda no corpo, de 0 a 1
function Golpe.peso(personagem: Model): number
	local dados = ativos[personagem]
	if not dados then
		return 0
	end
	Golpe.atual(personagem) -- encerra sozinho no fim da duração
	if not dados.fim then
		return 1
	end
	local peso = 1 - Quadros.suave(0, SAIDA, os.clock() - dados.fim)
	if peso <= 0 then
		ativos[personagem] = nil
	end
	return peso
end

-- Volta mais curta até "alvo", contando de "passo" em "passo" graus
local function perto(valor: number, alvo: number, passo: number): number
	return valor + math.round((alvo - valor) / passo) * passo
end

-- Escreve a direção da lâmina de "pose" do jeito mais perto de "alvo": a mesma se escreve por baixo ou por cima da
-- cabeça, e com voltas inteiras a mais. "vel" acompanha. "fios" = de quantos em quantos graus o giro da lâmina se repete
-- (180 na espada, que tem dois fios iguais; 360 na foice)
function Golpe.aproximar(pose: Pose, alvo: Pose, fios: number, vel: Pose?)
	local porBaixo, porCima = perto(pose.laminaY, alvo.laminaY, 360), perto(pose.laminaY + 180, alvo.laminaY, 360)
	local xCima = 180 - pose.laminaX
	if math.abs(porCima - alvo.laminaY) + math.abs(xCima - alvo.laminaX)
		< math.abs(porBaixo - alvo.laminaY) + math.abs(pose.laminaX - alvo.laminaX) then
		pose.laminaX, pose.laminaY, pose.laminaZ = xCima, porCima, pose.laminaZ + 180
		if vel then
			vel.laminaX = -vel.laminaX
		end
	else
		pose.laminaY = porBaixo
	end
	pose.laminaZ = perto(pose.laminaZ, alvo.laminaZ, fios)
end

-- Os quadros são de um passo para a frente. Para trás a troca de pernas é a mesma, só que quem sai
-- do chão é a outra; de lado as pernas abrem e fecham em vez de cruzar
local function direcionar(pose: Pose, dados: Dados, k: number)
	local lado = dados.lado
	local vale = Quadros.suave(0, 0.12, k) * (1 - Quadros.suave(0.6, 1, k))
	local tras = if dados.golpe.dePasso then 0 else math.clamp(-dados.frente, 0, 1) * vale
	if tras > 0 then
		pose.liftR, pose.liftL = pose.liftR + (pose.liftL - pose.liftR) * tras, pose.liftL + (pose.liftR - pose.liftL) * tras
		pose.pitch += 6 * tras
		pose.headX -= 5 * tras
	end
	if math.abs(lado) > 0.05 then
		local forca = math.abs(lado)
		local abre = Quadros.suave(0, 0.2, k) * (1 - Quadros.suave(0.25, 0.5, k)) * forca
		local segue = Quadros.suave(0.05, 0.3, k) * (1 - Quadros.suave(0.4, 0.7, k)) * forca
		local guia, outra = if lado > 0 then "legZR" else "legZL", if lado > 0 then "legZL" else "legZR"
		pose[guia] += 22 * abre
		pose[outra] += 20 * segue
		pose.legXR *= 1 - 0.45 * forca * vale
		pose.legXL *= 1 - 0.45 * forca * vale
		pose.roll -= 6 * lado * segue
		pose.headZ += 4 * lado * segue
	end
end

-- Quadros de "lista" saindo de "inicio" com a velocidade "vel" (graus por duração do golpe)
local function emendar(inicio: Pose, vel: Pose, lista: any): any
	local trecho = lista[1].t
	for campo, valor in vel do
		vel[campo] = math.clamp(valor, -EMBALO / trecho, EMBALO / trecho)
	end
	local quadros: any = { { t = 0, pose = inicio, vel = vel } }
	for i, quadro in lista do
		table.insert(quadros, if i == #lista then { t = quadro.t, pose = quadro.pose, para = true } else quadro)
	end
	return quadros
end

-- Pose do momento. "partida" é o corpo do quadro anterior: o golpe nasce dele. "anterior" é o de um quadro antes
-- ("dt" segundos): o golpe continua o movimento em que o corpo estava, em vez de parar e arrancar de novo
function Golpe.pose(personagem: Model, partida: Pose, anterior: Pose?, dt: number): Pose
	local dados = ativos[personagem]
	local quadros = dados.quadros
	if not quadros then
		local foice = Itens.comFoice(personagem)
		local lista = dados.lista or (foice and PosesFoice.GOLPES[dados.id]) or PosesGolpe[dados.id] or PosesPunhos.GOLPES[dados.id] or PosesArco.GOLPES[dados.id] or PosesEscudo.GOLPES[dados.id]
		local primeira = lista[1].pose
		local inicio: Pose, vel: Pose = {}, {}
		for campo in primeira do
			inicio[campo] = partida[campo] or 0
			vel[campo] = if anterior then (inicio[campo] - (anterior[campo] or inicio[campo])) / dt * dados.golpe.duracao else 0
		end
		Golpe.aproximar(inicio, primeira, if foice then 360 else 180, vel)
		quadros = emendar(inicio, vel, lista)
		dados.quadros = quadros
		-- "partida" já foi vista: começar nela de novo seria um quadro parado
		dados.inicio = math.min(dados.inicio, os.clock() - dt)
	end
	local k = math.clamp(instante(dados) / dados.golpe.duracao, 0, 1)
	local pose: Pose = {}
	for campo in quadros[1].pose do
		pose[campo] = Quadros.valor(quadros, k, campo)
	end
	direcionar(pose, dados, k)
	local recolhe = recolher(dados)
	if recolhe > 0.001 and dados.golpe.aereo then
		-- Esperando a queda: a lâmina continua indo para trás e o peito abre, para o corpo não congelar no ar
		pose.laminaX += 22 * recolhe
		pose.armXR += 6 * recolhe
		pose.chestX += 4 * recolhe
		pose.headX -= 5 * recolhe
		pose.armXL += 8 * recolhe
		pose.elbowR += 12 * recolhe
	elseif recolhe > 0.001 then
		-- Carregando: planta os pés, afunda e torce mais; perto do máximo o corpo treme de força
		pose.hop *= 1 - recolhe
		pose.liftR *= 1 - recolhe
		pose.liftL *= 1 - recolhe
		pose.crouch += 0.07 * recolhe
		pose.chestY -= 7 * recolhe
		pose.headY += 7 * recolhe
		pose.laminaY -= 8 * recolhe
		pose.elbowR += 10 * recolhe
		local desde = dados.carregaDesde
		if desde then
			local tempo = os.clock() - desde
			local treme = Quadros.suave(0.4, 1, tempo / dados.golpe.carga[2])
			pose.armXR += math.sin(tempo * 61) * 0.9 * treme
			pose.laminaX += math.sin(tempo * 61 - 0.8) * 1.4 * treme
			pose.chestX += math.sin(tempo * 47) * 0.4 * treme
		end
	end
	return pose
end

-- Braço esquerdo e escudo nos golpes que são dele, ou nil. Saem de "partida", como em Golpe.pose
function Golpe.escudo(personagem: Model, partida: Pose, anterior: Pose, dt: number): Pose?
	local dados = ativos[personagem]
	local lista = dados and not dados.fim and PosesEscudo.BRACO[dados.id]
	if not lista then
		return nil
	end
	local k = math.clamp(instante(dados) / dados.golpe.duracao, 0, 1)
	local quadros = dados.braco
	if not quadros then
		local inicio: Pose, vel: Pose = table.clone(partida), {}
		for campo, valor in partida do
			vel[campo] = (valor - anterior[campo]) / dt * dados.golpe.duracao
		end
		quadros = emendar(inicio, vel, lista)
		dados.braco = quadros
	end
	local pose: Pose = {}
	for campo in lista[1].pose do
		pose[campo] = Quadros.valor(quadros, k, campo)
	end
	-- Lutando só com ele, a espera também está neste braço: no ar ele sobe mais, na carga recolhe e treme
	local recolhe = if dados.golpe.semArma then recolher(dados) else 0
	if recolhe > 0.001 and dados.golpe.aereo then
		pose.armXL += 8 * recolhe
		pose.escudoX += 12 * recolhe
	elseif recolhe > 0.001 then
		pose.elbowL += 8 * recolhe
		pose.escudoY += 6 * recolhe
		if dados.carregaDesde then
			local tempo = os.clock() - dados.carregaDesde
			local treme = Quadros.suave(0.4, 1, tempo / dados.golpe.carga[2])
			pose.armXL += math.sin(tempo * 61) * 0.9 * treme
			pose.escudoX += math.sin(tempo * 61 - 0.8) * 1.2 * treme
		end
	end
	return pose
end

-- Graus que o corpo inteiro girou no golpe com volta completa
function Golpe.giro(personagem: Model): number
	local dados = ativos[personagem]
	local giro = dados and dados.golpe.giro
	if not giro then
		return 0
	end
	local u = math.clamp((instante(dados) - giro[1]) / (giro[2] - giro[1]), 0, 1)
	local graus = 360 * (u + (Quadros.suave(0, 1, u) - u) * 0.7)
	-- Interrompido no fim da volta, completa o que falta em vez de voltar
	return (if graus > 180 then graus - 360 else graus) * Golpe.peso(personagem)
end

return Golpe
