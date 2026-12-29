--!strict
-- Passo: o dash de quem está com a espada na mão ou os punhos erguidos, e o dash para trás com a trava de mira ligada,
-- com ou sem espada. Passo rápido para trás, para os lados ou para
-- a frente, sem tirar os olhos do adversário. Mesmo papel do Rolamento: o Dash cuida do
-- movimento, o Saque do corpo (sem espada, o Animacoes), e todos leem o instante (0 a 1) daqui.

local Quadros = require(script.Parent:WaitForChild("Quadros")) :: any
local PosesEspada = require(script.Parent:WaitForChild("PosesEspada")) :: any
local PosesPunhos = require(script.Parent:WaitForChild("PosesPunhos")) :: any

local Passo = {}

Passo.Duracao = 0.44 -- segundos

local VELOCIDADE = 29 -- studs/s no impulso

type Pose = { [string]: number }
type Dados = { inicio: number, frente: number, lado: number }

-- Passo para trás de mãos vazias: corpo de frente, braços soltos equilibrando
local function solto(mudancas: Pose): Pose
	local pose: Pose = {
		x = 0, hop = 0.05, crouch = 0.04, plan = 0, bodyY = 0,
		pitch = -4, yaw = 0, roll = 0, chestX = -2, chestY = 0, chestZ = 0,
		headX = 5, headY = 0, headZ = 0,
		legXR = -8, legXL = 8, legZR = 4, legZL = 4, liftR = 0, liftL = 0, footR = 0, footL = 0,
		armXR = 10, armYR = 0, armZR = 10, armXL = 10, armYL = 0, armZL = 10,
	}
	for campo, valor in mudancas do
		pose[campo] = valor
	end
	return pose
end

local TRAS_LIVRE = {
	{ t = 0, pose = solto({ crouch = 0.12, pitch = -10, headX = 9, armXR = -8, armXL = -8 }) },
	{ t = 0.2, pose = solto({ -- a perna da frente empurra e os braços ficam na frente, no embalo
		hop = 0.3, crouch = 0, pitch = 4, chestX = -7, headX = 3,
		legXL = 36, legXR = -38, liftR = 0.12,
		armXR = 48, armZR = 16, armXL = 38, armZL = 18,
	}) },
	{ t = 0.46, pose = solto({ -- no ar, recolhendo a perna da frente
		hop = 0.34, crouch = 0.02, pitch = 1, chestX = -7, headX = 6,
		legXL = 14, legXR = -26, liftL = 0.3,
		armXR = 38, armZR = 26, armXL = 34, armZL = 28,
	}) },
	{ t = 0.72, pose = solto({ -- aterrissa na perna de trás e afunda, braços abertos
		crouch = 0.2, pitch = -15, chestX = -6, headX = 18,
		legXL = 24, legXR = -32, legZR = 9, legZL = 7,
		armXR = 14, armZR = 30, armXL = 20, armZL = 32,
	}) },
	{ t = 1, pose = solto({}) },
}

local passos: { [Model]: Dados } = setmetatable({}, { __mode = "k" }) :: any

-- frente e lado: direção vista pelo personagem (frente 1 = para a frente, lado 1 = direita)
function Passo.iniciar(personagem: Model, frente: number, lado: number)
	passos[personagem] = { inicio = os.clock(), frente = frente, lado = lado }
end

-- Instante atual (0 a 1), ou nil se o personagem não está no meio de um passo
function Passo.instante(personagem: Model): number?
	local dados = passos[personagem]
	if not dados then
		return nil
	end
	local k = (os.clock() - dados.inicio) / Passo.Duracao
	if k >= 1 then
		passos[personagem] = nil
		return nil
	end
	return k
end

-- Chamada quando um golpe corta o passo no meio; o Dash devolve a velocidade
Passo.aoEncerrar = nil :: ((personagem: Model) -> ())?

-- Pede um golpe para sair de dentro do passo; quem preenche é o Ataque
Passo.pedirGolpe = nil :: (() -> ())?

function Passo.encerrar(personagem: Model)
	if passos[personagem] then
		passos[personagem] = nil
		if Passo.aoEncerrar then
			Passo.aoEncerrar(personagem)
		end
	end
end

-- Direção do passo em andamento (frente 1 = para a frente, -1 = para trás)
function Passo.frente(personagem: Model): number
	local dados = passos[personagem]
	return if dados then dados.frente else 0
end

-- 1 = para a direita, -1 = para a esquerda
function Passo.lado(personagem: Model): number
	local dados = passos[personagem]
	return if dados then dados.lado else 0
end

-- Quanto o passo manda no corpo. A entrada leva 0.1 s: menos que isso e as pernas de quem vinha
-- correndo ou golpeando trocam de lugar em um quadro só
function Passo.peso(k: number): number
	return Quadros.suave(0, 0.24, k) * (1 - Quadros.suave(0.78, 1, k))
end

-- Arranca de uma vez e freia até "final" quando o pé pega o chão. Para trás o corpo ganha
-- velocidade um pouco mais devagar: é o que deixa o corte do Recuo alcançar quem está perto
function Passo.velocidade(k: number, final: number, personagem: Model?): number
	local paraTras = if personagem then math.clamp(-Passo.frente(personagem), 0, 1) else 0
	local arranque = 0.6 - 0.2 * paraTras
	local impulso = VELOCIDADE * (arranque + (1 - arranque) * Quadros.suave(0, 0.12 + 0.18 * paraTras, k))
	return impulso + (final - impulso) * Quadros.suave(0.38, 0.85, k)
end

-- Pose do instante k. Na diagonal mistura o passo da frente (ou de trás) com o do lado
function Passo.pose(personagem: Model, k: number, desarmado: boolean?): Pose
	local poses = if desarmado then PosesPunhos else PosesEspada
	local dados = passos[personagem]
	local frente, lado = dados.frente, dados.lado
	local total = math.max(frente * frente + lado * lado, 0.001)
	local pesoLado = lado * lado / total
	local reto = if frente >= 0 then poses.PASSO_FRENTE else poses.PASSO_TRAS
	local deLado = if lado >= 0 then poses.PASSO_DIREITA else poses.PASSO_ESQUERDA
	local pose: Pose = {}
	for campo in poses.GUARDA do
		pose[campo] = Quadros.valor(reto, k, campo) * (1 - pesoLado) + Quadros.valor(deLado, k, campo) * pesoLado
	end
	return pose
end

-- Pose de quem não tem espada na mão. Na diagonal o corpo deita um pouco para o lado
function Passo.poseLivre(personagem: Model, k: number): Pose
	local lado = passos[personagem].lado
	local pose: Pose = {}
	for campo in TRAS_LIVRE[1].pose do
		pose[campo] = Quadros.valor(TRAS_LIVRE, k, campo)
	end
	local deita = lado * (1 - Quadros.suave(0.45, 0.8, k))
	pose.roll -= 9 * deita
	pose.headZ += 6 * deita
	pose.legZR += 14 * math.abs(deita)
	pose.legZL += 14 * math.abs(deita)
	return pose
end

return Passo
