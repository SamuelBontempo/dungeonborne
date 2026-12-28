--!strict
-- Rolamento: tempos, curvas e pose do dash. O Dash (movimento) e o Animacoes (corpo)
-- usam este mesmo módulo, então os dois andam sempre no mesmo instante do rolamento.
-- Instantes vão de 0 (apertou o Q) a 1 (de pé de novo).

local Rolamento = {}

Rolamento.Duracao = 0.78 -- segundos
Rolamento.Centro = Vector3.new(0, -0.35, -0.5) -- em torno de onde o corpo encolhido gira

local GIRO_INICIO, GIRO_FIM = 0.06, 0.74
-- Levemente torto: rola por cima do ombro, não de cabeça como uma cambalhota
local EIXO = Vector3.new(1, 0.2, -0.14).Unit

type Pose = { [string]: number }

-- Mesma convenção das poses do Animacoes (graus e studs)
local QUADROS: { { t: number, pose: Pose } } = {
	{ t = 0.00, pose = { -- encolhe para pegar impulso
		pitch = -24, chestX = -12, headX = 16, yaw = 8, legXR = -14, legXL = 24, liftR = 0.3, liftL = 0.45,
		armXR = 40, armXL = 25, armZR = 12, armZL = 14,
	} },
	{ t = 0.15, pose = { -- mergulha com as mãos na frente, perna de trás empurrando
		pitch = -42, chestX = -16, headX = 8, yaw = 12, legXR = -46, legXL = 14, liftR = 0, liftL = 0.35,
		armXR = 122, armXL = 104, armZR = 6, armZL = 10,
	} },
	{ t = 0.31, pose = { -- ombro no chão, recolhendo as pernas
		pitch = -20, chestX = -14, headX = -42, yaw = 6, legXR = 48, legXL = 88, liftR = 0.45, liftL = 0.6,
		armXR = 96, armXL = 84, armZR = 4, armZL = 6, armYR = 14, armYL = -14,
	} },
	{ t = 0.45, pose = { -- bola
		pitch = -10, chestX = -12, headX = -48, legXR = 108, legXL = 118, liftR = 0.7, liftL = 0.75,
		armXR = 66, armXL = 62, armZR = 3, armZL = 3, armYR = 24, armYL = -24,
	} },
	{ t = 0.60, pose = { -- começa a abrir para achar o chão com os pés
		pitch = -18, chestX = -12, headX = -26, legXR = 100, legXL = 112, liftR = 0.95, liftL = 0.95,
		armXR = 60, armXL = 52, armZR = 8, armZL = 12, armYR = 14, armYL = -14,
	} },
	{ t = 0.75, pose = { -- agachado, mão direita quase no chão
		pitch = -30, chestX = -14, headX = 26, yaw = -8, legXR = 12, legXL = 66, liftR = 1.1, liftL = 1.1,
		armXR = 52, armXL = -18, armZR = 14, armZL = 30,
	} },
	{ t = 0.89, pose = { -- sobe empurrando com a perna da frente
		pitch = -15, chestX = -8, headX = 14, yaw = -4, legXR = -20, legXL = 28, liftR = 0.4, liftL = 0.55,
		armXR = 14, armXL = -10, armZR = 12, armZL = 18,
	} },
	{ t = 1.00, pose = { pitch = -4, chestX = -3, headX = 4, legXR = -6, legXL = 8, armZR = 7, armZL = 8 } },
}

local inicios: { [Model]: number } = {}

local function suave(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

function Rolamento.iniciar(personagem: Model)
	inicios[personagem] = os.clock()
end

-- Instante atual do rolamento (0 a 1), ou nil se o personagem não está rolando
function Rolamento.instante(personagem: Model): number?
	local inicio = inicios[personagem]
	if not inicio then
		return nil
	end
	local k = (os.clock() - inicio) / Rolamento.Duracao
	if k >= 1 then
		inicios[personagem] = nil
		return nil
	end
	return k
end

-- Quanto o rolamento manda no corpo: entra rápido e devolve para o andar/correr no fim
function Rolamento.peso(k: number): number
	return suave(0, 0.13, k) * (1 - suave(0.84, 1, k))
end

function Rolamento.giro(k: number): CFrame
	local t = math.clamp((k - GIRO_INICIO) / (GIRO_FIM - GIRO_INICIO), 0, 1)
	t += (suave(0, 1, t) - t) * 0.6
	return CFrame.fromAxisAngle(EIXO, -2 * math.pi * t)
end

-- Altura do pulinho do mergulho, em studs
function Rolamento.salto(k: number): number
	return 0.45 * suave(0.04, 0.16, k) * (1 - suave(0.16, 0.32, k))
end

-- Velocidade horizontal: explode no mergulho e freia até "final" quando os pés pegam o chão
function Rolamento.velocidade(k: number, final: number): number
	local impulso = 17 + (26 - 17) * suave(0, 0.12, k)
	return impulso + (final - impulso) * suave(0.45, 0.95, k)
end

-- Escreve em "alvo" a pose do instante k (curva que passa por todos os quadros sem parar neles)
function Rolamento.pose(alvo: Pose, k: number)
	local i = 1
	while i < #QUADROS - 1 and k > QUADROS[i + 1].t do
		i += 1
	end
	local a, b = QUADROS[i], QUADROS[i + 1]
	local antes, depois = QUADROS[i - 1] or a, QUADROS[i + 2] or b
	local trecho = b.t - a.t
	local u = math.clamp((k - a.t) / trecho, 0, 1)
	local u2, u3 = u * u, u * u * u
	for campo in alvo do
		local va, vb = a.pose[campo] or 0, b.pose[campo] or 0
		local ma = (vb - (antes.pose[campo] or 0)) / (b.t - antes.t) * trecho
		local mb = ((depois.pose[campo] or 0) - va) / (depois.t - a.t) * trecho
		alvo[campo] = (2 * u3 - 3 * u2 + 1) * va + (u3 - 2 * u2 + u) * ma + (3 * u2 - 2 * u3) * vb + (u3 - u2) * mb
	end
end

return Rolamento
