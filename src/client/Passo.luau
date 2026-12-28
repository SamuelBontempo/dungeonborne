--!strict
-- Passo: o dash de quem está com a espada na mão. Passo rápido para trás, para os lados ou para
-- a frente, sem tirar os olhos do adversário. Mesmo papel do Rolamento: o Dash cuida do
-- movimento, o Saque do corpo, e os dois leem o instante (0 a 1) daqui.

local Quadros = require(script.Parent:WaitForChild("Quadros")) :: any
local PosesEspada = require(script.Parent:WaitForChild("PosesEspada")) :: any

local Passo = {}

Passo.Duracao = 0.44 -- segundos

local VELOCIDADE = 29 -- studs/s no impulso

type Pose = { [string]: number }
type Dados = { inicio: number, frente: number, lado: number }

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

-- Quanto o passo manda no corpo
function Passo.peso(k: number): number
	return Quadros.suave(0, 0.12, k) * (1 - Quadros.suave(0.78, 1, k))
end

-- Arranca de uma vez e freia até "final" quando o pé pega o chão
function Passo.velocidade(k: number, final: number): number
	local impulso = VELOCIDADE * (0.6 + 0.4 * Quadros.suave(0, 0.12, k))
	return impulso + (final - impulso) * Quadros.suave(0.38, 0.85, k)
end

-- Pose do instante k. Na diagonal mistura o passo da frente (ou de trás) com o do lado
function Passo.pose(personagem: Model, k: number): Pose
	local dados = passos[personagem]
	local frente, lado = dados.frente, dados.lado
	local total = math.max(frente * frente + lado * lado, 0.001)
	local pesoLado = lado * lado / total
	local reto = if frente >= 0 then PosesEspada.PASSO_FRENTE else PosesEspada.PASSO_TRAS
	local deLado = if lado >= 0 then PosesEspada.PASSO_DIREITA else PosesEspada.PASSO_ESQUERDA
	local pose: Pose = {}
	for campo in PosesEspada.GUARDA do
		pose[campo] = Quadros.valor(reto, k, campo) * (1 - pesoLado) + Quadros.valor(deLado, k, campo) * pesoLado
	end
	return pose
end

-- Vira o personagem para "olhar" (horizontal). Usado também pelo bloqueio; precisa de AutoRotate desligado
function Passo.virar(root: BasePart, olhar: Vector3, rapidez: number, dt: number)
	local alvo = CFrame.lookAlong(root.Position, olhar)
	root.CFrame = root.CFrame:Lerp(alvo, 1 - math.exp(-rapidez * dt))
end

return Passo
