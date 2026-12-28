--!strict
-- Golpe: qual ataque cada personagem está fazendo e em que instante. O Ataque decide e move, o
-- Saque veste a pose, o Animacoes dá a volta do corpo; todos leem daqui.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Quadros = require(script.Parent:WaitForChild("Quadros")) :: any
local PosesGolpe = require(script.Parent:WaitForChild("PosesGolpe")) :: any
local Golpes = require(ReplicatedStorage:WaitForChild("Golpes")) :: any

local Golpe = {}

local FREIO = 0.2 -- segundos em que o corpo gasta a velocidade que trazia ao começar o golpe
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
	frente: number, -- para onde o golpe anda, visto pelo personagem: 1 = frente, -1 = trás
	lado: number, -- 1 = direita, -1 = esquerda
}

local ativos: { [Model]: Dados } = setmetatable({}, { __mode = "k" }) :: any

-- Chamada quando o golpe de alguém acaba, por qualquer motivo
Golpe.aoTerminar = nil :: ((personagem: Model) -> ())?

function Golpe.iniciar(personagem: Model, id: string, frente: number?, lado: number?)
	local golpe = Golpes[id]
	if golpe then
		ativos[personagem] = { id = id, golpe = golpe, inicio = os.clock(), congeladoAte = 0,
			frente = frente or 1, lado = lado or 0 }
	end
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
	return agora - dados.inicio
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

-- Velocidade do corpo no instante t. "entrada" é a que ele já trazia: vira parte do golpe em vez
-- de parar de uma vez. O impulso arranca e freia dentro do trecho
function Golpe.velocidade(golpe: any, t: number, entrada: number, forca: number): number
	local a, b, velocidade = golpe.avanco[1], golpe.avanco[2], golpe.avanco[3]
	local impulso = 0
	if t >= a and t < b then
		local u = (t - a) / (b - a)
		impulso = velocidade * forca * (if a <= 0 then 1 else math.min(1, u * 6 + 0.4)) * (1 - u * u * u)
	end
	local embalo = entrada * (1 - Quadros.suave(0, golpe.freio or FREIO, t))
	return if embalo > math.abs(impulso) then embalo else impulso
end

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

-- Pose do momento. "partida" é o corpo do quadro anterior: o golpe nasce dele
function Golpe.pose(personagem: Model, partida: Pose): Pose
	local dados = ativos[personagem]
	local quadros = dados.quadros
	if not quadros then
		local lista = PosesGolpe[dados.id]
		local primeira = lista[1].pose
		local inicio: Pose = {}
		for campo in primeira do
			inicio[campo] = partida[campo] or 0
		end
		-- A mesma direção se escreve de dois jeitos: por baixo ou por cima da cabeça
		local porBaixo = perto(inicio.laminaY, primeira.laminaY, 360)
		local porCima = perto(inicio.laminaY + 180, primeira.laminaY, 360)
		local xCima = 180 - inicio.laminaX
		if math.abs(porCima - primeira.laminaY) + math.abs(xCima - primeira.laminaX)
			< math.abs(porBaixo - primeira.laminaY) + math.abs(inicio.laminaX - primeira.laminaX) then
			inicio.laminaX, inicio.laminaY = xCima, porCima
		else
			inicio.laminaY = porBaixo
		end
		inicio.laminaZ = perto(inicio.laminaZ, primeira.laminaZ, 180) -- os dois fios são iguais
		quadros = { { t = 0, pose = inicio } }
		for _, quadro in lista do
			table.insert(quadros, quadro)
		end
		dados.quadros = quadros
	end
	local k = math.clamp(instante(dados) / dados.golpe.duracao, 0, 1)
	local pose: Pose = {}
	for campo in quadros[1].pose do
		pose[campo] = Quadros.valor(quadros, k, campo)
	end
	direcionar(pose, dados, k)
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
