--!strict
-- PosesFoice: poses e golpes de quem luta com a foice, nas duas mãos. Só números; quem mistura é o Saque.
-- Convenção do PosesEspada, com três diferenças:
--   * a mão direita se escreve em "mao": onde ela fica em relação ao tronco (x = direita, y = altura a partir do meio dele,
--     z negativo = para a frente). O braço sai da conta; o alcance é curto, uns 1.2 studs do ombro;
--   * a esquerda corre pelo cabo (Saque.maos): "pega" = studs da direita até ela, positivo para o lado da lâmina; "segura" =
--     0 a 1, se ela está nele. Os braços são curtos: ela só alcança o cabo atravessado na frente do peito, uns 50 a 100
--     graus para um lado ("pega" positivo com a lâmina à esquerda do peito, negativo à direita). Fora disso solta sozinha,
--     e vale o armXL da pose. Por isso o tronco sempre vai na frente da lâmina;
--   * "desliza" = quantos studs a mão direita desceu pelo cabo: no meio do corte ela vai para o pé dele, a lâmina chega
--     mais longe e sobra pouco cabo atrás da mão, que senão atravessaria o tronco;
--   * a foice tem um fio só: laminaZ 0 = lâmina para baixo, 90 = para a direita, -90 = para a esquerda, 180 = para cima, sempre
--     para onde ela vai. Pode passar de 360: o Golpe acha a volta mais curta.

local PosesEspada = require(script.Parent:WaitForChild("PosesEspada")) :: any
local PosesGolpe = require(script.Parent:WaitForChild("PosesGolpe")) :: any

type Pose = { [string]: number }
type Lista = { { t: number, pose: Pose } }

local PosesFoice = {}

-- Do ombro ao cotovelo e do cotovelo ao meio da mão; a junta do ombro fica na lateral do braço (Esqueleto)
local BRACO, ANTEBRACO, LADO = 0.65, 0.57, 0.5
local OMBRO = Vector3.new(1, 0.5, 0)
local ESTICA = 0.15 -- quanto o braço inteiro pode avançar pelo ombro (puxaR)

-- Ângulos do braço direito que levam a mão até este ponto do tronco
local function mao(x: number, y: number, z: number): Pose
	local ate = Vector3.new(x, y, z) - OMBRO
	local armX, armY, distancia = 0, 0, 1
	for _ = 1, 8 do
		-- A lateral do ombro gira com o braço
		local fora = CFrame.fromEulerAnglesYXZ(math.rad(armX), math.rad(armY), 0) * Vector3.new(LADO, 0, 0)
		local linha = ate - fora
		distancia = math.max(linha.Magnitude, 0.2)
		local rumo = linha / distancia
		armX = math.deg(math.acos(math.clamp(-rumo.Y, -1, 1)))
		if rumo.Z > 0.15 then
			armX, armY = -armX, math.deg(math.atan2(rumo.X, rumo.Z)) -- para trás do corpo
		else
			armY = math.deg(math.atan2(-rumo.X, -rumo.Z))
		end
	end
	local reto = BRACO + ANTEBRACO - 0.004
	local puxa = -math.clamp(distancia - reto, 0, ESTICA)
	local d = math.min(distancia, reto)
	local dobra = math.acos(math.clamp((d * d - BRACO * BRACO - ANTEBRACO * ANTEBRACO) / (2 * BRACO * ANTEBRACO), -1, 1))
	return { armXR = armX, armYR = armY, armZR = 0, elbowR = math.deg(dobra), puxaR = puxa }
end

-- "mudancas" pode ter o campo "mao"
local function com(base: Pose, mudancas: any): Pose
	local pose = table.clone(base)
	for campo, valor in mudancas do
		if campo == "mao" then
			for nome, angulo in mao(valor[1], valor[2], valor[3]) do
				pose[nome] = angulo
			end
		else
			pose[campo] = valor
		end
	end
	return pose
end

-- Em guarda: o cabo atravessado na frente do corpo, a mão direita no quadril e a lâmina no alto, por cima do ombro
-- esquerdo, já apontada para o adversário
local GUARDA: Pose = com(PosesEspada.GUARDA, {
	crouch = 0.08, pitch = -5, yaw = -16, chestX = -4, chestY = -12, headX = 7, headY = 26,
	legXR = -24, legXL = 22, legZR = 8, legZL = 6,
	mao = { 0.62, -0.32, -0.85 }, cotR = 26,
	armXL = 70, armYL = -10, armZL = 6, elbowL = 50, cotL = 22,
	laminaX = 42, laminaY = 55, laminaZ = 42, pega = 1.5, segura = 1, desliza = 0,
})
PosesFoice.GUARDA = GUARDA

-- Andando: em pé na frente do braço direito, inclinada para fora, com a lâmina por cima da cabeça. Correndo a mão vai para
-- trás e ela arrasta, virada para fora. Só o que muda nos braços
PosesFoice.ANDANDO = com({}, {
	mao = { 1.5, -0.2, -1 }, cotR = 12, laminaX = 74, laminaY = -60, laminaZ = -78, pega = 1.2, segura = 0, desliza = 0,
})
PosesFoice.CORRENDO = com({}, {
	mao = { 1.72, -0.52, 0.34 }, cotR = 12, laminaX = -14, laminaY = -166, laminaZ = -96, pega = -0.9, segura = 0, desliza = 0,
})
-- No meio do caminho entre as duas ela passa por fora do braço: graus para a direita e studs que a mão desce no cabo
PosesFoice.POR_FORA = { graus = 28, desliza = 0.9 }

-- Bloqueio: o cabo deitado na frente do rosto, nas duas mãos, com a lâmina protegendo o lado esquerdo
PosesFoice.BLOQUEIO_CIMA = com({
	chestX = -6, chestY = 0, chestZ = 0, headZ = 0, armXL = 100, armYL = -8, armZL = 0, elbowL = 40, cotL = 24,
}, {
	mao = { 0.95, 0.32, -1.05 }, cotR = 26, laminaX = 12, laminaY = 88, laminaZ = 8, pega = 1.75, segura = 1, desliza = 0,
})
PosesFoice.BLOQUEIO_BASE = {
	hop = 0, crouch = 0.16, pitch = -7, yaw = -4, roll = 0,
	legXR = -31, legXL = 28, legZR = 10, legZL = 8,
} :: Pose

--------------------------------------------------------------------------------
-- Passos (Q): as pernas e o tronco são os da espada
--------------------------------------------------------------------------------

local BRACOS = {
	"armXR", "armYR", "armZR", "elbowR", "cotR", "puxaR", "armXL", "armYL", "armZL", "elbowL", "cotL", "puxaL",
	"laminaX", "laminaY", "laminaZ", "pega", "segura", "desliza",
}

-- Os quadros de outro estilo com os braços e a foice daqui; "bracos" = o que muda na guarda em cada um
local function vestir(lista: Lista, bracos: { any }): Lista
	local novo: Lista = {}
	for i, quadro in lista do
		local pose = table.clone(quadro.pose)
		for _, campo in BRACOS do
			pose[campo] = GUARDA[campo]
		end
		table.insert(novo, { t = quadro.t, pose = if i == #lista then GUARDA else com(pose, bracos[i] or {}) })
	end
	return novo
end

PosesFoice.PASSO_TRAS = vestir(PosesEspada.PASSO_TRAS, {
	{},
	{ mao = { 0.7, -0.15, -1 }, laminaX = 26, laminaY = 48 }, -- a foice fica na frente, segurando a distância
	{ mao = { 0.66, -0.22, -0.95 }, laminaX = 32, laminaY = 50 },
	{ mao = { 0.62, -0.4, -0.8 }, laminaX = 36, laminaY = 58 },
})
-- Para a frente ela fica para trás, à direita: é de onde sai o corte do passo (FoiceInvestida)
PosesFoice.PASSO_FRENTE = vestir(PosesEspada.PASSO_FRENTE, {
	{ chestY = -26, headY = 38, mao = { 1.35, -0.3, -0.85 }, laminaX = 8, laminaY = -100, laminaZ = -70, segura = 0, desliza = 0.9, armXL = 40, armYL = 0, armZL = 20, elbowL = 50 },
	{ mao = { 1.45, -0.36, -0.85 }, laminaX = -10, laminaY = -138, laminaZ = -92, segura = 0, desliza = 1, armXL = 46, armYL = 0, armZL = 22, elbowL = 56, chestY = -34, headY = 46 },
	{ mao = { 1.45, -0.36, -0.85 }, laminaX = -10, laminaY = -134, laminaZ = -90, segura = 0, desliza = 1, armXL = 46, armYL = 0, armZL = 22, elbowL = 56, chestY = -34, headY = 46 },
	{ mao = { 1.1, -0.36, -0.8 }, chestY = -20, headY = 34, laminaX = 26, laminaY = -40, laminaZ = -50, segura = 0, desliza = 0.8, armXL = 60, armYL = -6, armZL = 12, elbowL = 52 },
})
PosesFoice.PASSO_DIREITA = vestir(PosesEspada.PASSO_DIREITA, {
	{},
	{ laminaX = 50, laminaY = 66 },
	{ laminaX = 47, laminaY = 62 },
	{ laminaX = 34, laminaY = 48 },
})
PosesFoice.PASSO_ESQUERDA = vestir(PosesEspada.PASSO_ESQUERDA, {
	{},
	{ laminaX = 34, laminaY = 46 },
	{ laminaX = 38, laminaY = 50 },
	{ laminaX = 48, laminaY = 62 },
})

--------------------------------------------------------------------------------
-- Golpes: mesmas regras do PosesGolpe (sem quadro em t = 0)
--------------------------------------------------------------------------------

local GOLPES: { [string]: Lista } = {}
PosesFoice.GOLPES = GOLPES

local function q(t: number, mudancas: any): { t: number, pose: Pose }
	return { t = t, pose = com(GUARDA, mudancas) }
end

-- 1: a lâmina que já está no alto desce abrindo, da esquerda para a direita. A mão esquerda empurra e solta
GOLPES.Foice1 = {
	q(0.17, { -- o tronco fecha para a esquerda e leva a lâmina para trás do ombro
		pitch = -5, yaw = 4, chestX = -1, chestY = 32, headX = 6, headY = -34, crouch = 0.12,
		legXL = 16, legXR = -24,
		mao = { 0.45, 0.2, -1.1 }, laminaX = 34, laminaY = 122, laminaZ = 74, desliza = 0.2, pega = 1.7,
	}),
	q(0.31, { -- a perna direita passa e a lâmina cruza a frente
		pitch = -10, yaw = -2, chestX = -6, chestY = -6, headX = 14, headY = 6, crouch = 0.1,
		legXL = 4, legXR = 10, liftR = 0.16,
		mao = { 0.6, 0.08, -1.3 }, cotR = 14, laminaX = 8, laminaY = 34, laminaZ = 70, desliza = 1, pega = 1.5, segura = 0.7,
		armXL = 60, armYL = 0, armZL = 14, elbowL = 40,
	}),
	q(0.42, { -- termina aberta, baixa, à direita
		pitch = -11, yaw = -16, chestX = -6, chestY = -42, headX = 14, headY = 54, crouch = 0.17,
		legXL = 32, legXR = -30,
		mao = { 1.45, -0.1, -1.05 }, cotR = 10, laminaX = -13, laminaY = -64, laminaZ = 64, desliza = 0.9, segura = 0,
		armXL = 34, armYL = 0, armZL = 34, elbowL = 36,
	}),
	q(0.6, {
		pitch = -10, yaw = -17, chestX = -5, chestY = -46, headX = 13, headY = 58, crouch = 0.16,
		legXL = 31, legXR = -29,
		mao = { 1.45, -0.2, -0.95 }, cotR = 12, laminaX = -14, laminaY = -78, laminaZ = 66, desliza = 0.5, segura = 0, pega = 1,
		armXL = 40, armYL = 0, armZL = 26, elbowL = 48,
	}),
	q(1, {}),
}

-- 2: o cabo gira nas mãos (a lâmina vira por cima) e volta subindo, da direita para a esquerda
GOLPES.Foice2 = {
	q(0.1, {
		pitch = -9, yaw = -18, chestX = -5, chestY = -45, headX = 12, headY = 57, crouch = 0.18,
		legXL = 30, legXR = -28,
		mao = { 1.3, 0.1, -1.2 }, cotR = 16, laminaX = 50, laminaY = -112, laminaZ = 170, desliza = 1.1, segura = 0, pega = -1.1,
		armXL = 54, armYL = -20, armZL = 10, elbowL = 50,
	}),
	q(0.2, {
		pitch = -9, yaw = -16, chestX = -5, chestY = -44, headX = 12, headY = 54, crouch = 0.2,
		legXL = 30, legXR = -28,
		mao = { 0.95, -0.2, -0.9 }, cotR = 20, laminaX = -13, laminaY = -150, laminaZ = 276, pega = -1.25,
		armXL = 60, armYL = -30, armZL = 0, elbowL = 50,
	}),
	q(0.32, {
		pitch = -9, yaw = -2, chestX = -4, chestY = 2, headX = 11, headY = 0, crouch = 0.1,
		legXL = 8, legXR = 6, liftR = 0.18,
		mao = { 0.62, 0, -1.3 }, cotR = 14, laminaX = 4, laminaY = -40, laminaZ = 256, desliza = 0.9, pega = -1.1, segura = 0.8,
		armXL = 40, armYL = -10, armZL = 16, elbowL = 50,
	}),
	q(0.42, {
		pitch = -5, yaw = 10, chestX = 3, chestY = 34, headX = 2, headY = -40, crouch = 0.08,
		legXL = -30, legXR = 30,
		mao = { 0.5, 0.45, -1.3 }, cotR = 12, laminaX = 26, laminaY = 58, laminaZ = 252, desliza = 0.9, pega = 1, segura = 0,
		armXL = 0, armYL = 0, armZL = 34, elbowL = 36,
	}),
	q(0.6, { -- a lâmina segue no embalo por trás do ombro esquerdo: é de onde a volta sai
		pitch = -4, yaw = 12, chestX = 4, chestY = 38, headX = 0, headY = -46, crouch = 0.09,
		legXL = -28, legXR = 29,
		mao = { 0.35, 0.4, -1.15 }, laminaX = 30, laminaY = 104, laminaZ = 262, desliza = 0.2, pega = 1.6, segura = 0.4,
		armXL = 40, armYL = 0, armZL = 20, elbowL = 50,
	}),
	q(1, {}),
}

-- 3: a lâmina vira no alto e passa deitada na altura da cintura, com a passada mais funda do combo
GOLPES.Foice3 = {
	q(0.09, {
		pitch = -5, yaw = 11, chestX = 0, chestY = 38, headX = 4, headY = -46, crouch = 0.12,
		legXL = -26, legXR = 28,
		mao = { 0.4, 0.3, -1.1 }, laminaX = 32, laminaY = 116, laminaZ = 172, pega = 1.6, segura = 0.7,
		armXL = 40, armYL = 0, armZL = 20, elbowL = 50,
	}),
	q(0.19, { -- o peso desce antes de a lâmina sair
		pitch = -9, yaw = 6, chestX = -4, chestY = 33, headX = 11, headY = -36, crouch = 0.22,
		legXL = -8, legXR = 14, liftL = 0.14,
		mao = { 0.45, 0, -1.1 }, laminaX = 12, laminaY = 114, laminaZ = 98, pega = 1.65,
	}),
	q(0.3, {
		pitch = -13, yaw = -2, chestX = -7, chestY = -4, headX = 18, headY = 4, crouch = 0.2,
		legXL = 26, legXR = -20,
		mao = { 0.68, -0.05, -1.3 }, cotR = 14, laminaX = 1, laminaY = 24, laminaZ = 90, pega = 1.5, segura = 0.6, desliza = 1,
		armXL = 56, armYL = 0, armZL = 18, elbowL = 44,
	}),
	q(0.4, {
		pitch = -14, yaw = -16, chestX = -7, chestY = -42, headX = 19, headY = 54, crouch = 0.27,
		legXL = 42, legXR = -40,
		mao = { 1.45, -0.08, -1.05 }, cotR = 10, laminaX = -3, laminaY = -64, laminaZ = 88, segura = 0, desliza = 1,
		armXL = 20, armYL = 0, armZL = 40, elbowL = 34,
	}),
	q(0.58, {
		pitch = -12, yaw = -17, chestX = -6, chestY = -46, headX = 17, headY = 58, crouch = 0.24,
		legXL = 40, legXR = -37,
		mao = { 1.45, -0.05, -1 }, cotR = 12, laminaX = 0, laminaY = -80, laminaZ = 80, segura = 0, pega = 1, desliza = 0.6,
		armXL = 34, armYL = 0, armZL = 30, elbowL = 46,
	}),
	q(1, {}),
}

-- 4: por cima do ombro direito, desce atravessando a frente até o lado esquerdo. Um movimento só: nada volta atrás
GOLPES.Foice4 = {
	q(0.12, { -- sobe no embalo da volta
		pitch = -4, yaw = -17, chestX = 0, chestY = -46, headX = 6, headY = 58, crouch = 0.14,
		legXL = 32, legXR = -30,
		mao = { 1.3, 0.4, -0.95 }, cotR = 18, laminaX = 46, laminaY = -108, laminaZ = 20, segura = 0, pega = -1, desliza = 1.1,
		armXL = 60, armYL = -10, armZL = 16, elbowL = 56,
	}),
	q(0.25, { -- no alto, o peso na perna de trás
		pitch = 3, yaw = -19, chestX = 6, chestY = -46, headX = -5, headY = 60, crouch = 0.12,
		legXL = 26, legXR = -26, liftR = 0.06,
		mao = { 1.05, 0.95, -0.85 }, cotR = 24, laminaX = 58, laminaY = -138, laminaZ = -36, segura = 0.5, pega = -0.8, desliza = 0.9,
		armXL = 100, armYL = -34, armZL = 0, elbowL = 60, cotL = 22,
	}),
	q(0.335, {
		pitch = -10, yaw = -4, chestX = -6, chestY = -2, headX = 15, headY = 6, crouch = 0.12,
		legXL = 4, legXR = 12, liftR = 0.22,
		mao = { 0.7, 0.4, -1.3 }, cotR = 14, laminaX = 26, laminaY = -46, laminaZ = -62, segura = 0.3, pega = -0.6, desliza = 1,
		armXL = 50, armYL = -10, armZL = 16, elbowL = 50,
	}),
	q(0.42, {
		pitch = -18, yaw = 13, chestX = -11, chestY = 38, headX = 25, headY = -46, crouch = 0.28,
		legXL = -46, legXR = 46,
		mao = { 0.5, -0.08, -1.35 }, cotR = 10, laminaX = -3, laminaY = 58, laminaZ = -74, segura = 0, pega = 1, desliza = 1,
		armXL = -24, armYL = 0, armZL = 38, elbowL = 34,
	}),
	q(0.62, { -- a lâmina ainda corre um pouco e o corpo assenta
		pitch = -15, yaw = 15, chestX = -9, chestY = 43, headX = 21, headY = -52, crouch = 0.27,
		legXL = -44, legXR = 44,
		mao = { 0.38, 0, -1.2 }, laminaX = 3, laminaY = 96, laminaZ = -80, segura = 0.3, pega = 1.6, desliza = 0.4,
		armXL = 0, armYL = 0, armZL = 30, elbowL = 42,
	}),
	q(1, {}),
}

-- A espera pela queda é logo depois do primeiro quadro (Golpe)
GOLPES.FoiceAereo = {
	q(0.14, { -- o corpo arqueia e a foice vai inteira para trás das costas
		pitch = 7, yaw = -8, chestX = 11, chestY = -24, headX = -16, headY = 26, crouch = 0,
		legXL = -34, legXR = 50, liftR = 0.45, liftL = 0.12,
		mao = { 0.8, 1.25, -0.5 }, cotR = 28, laminaX = 128, laminaY = 14, laminaZ = 0, pega = -1,
		armXL = 134, armYL = -30, armZL = 0, elbowL = 76, cotL = 26,
	}),
	q(0.23, {
		pitch = -12, yaw = -2, chestX = -10, chestY = 6, headX = 16, headY = 0, crouch = 0.06,
		legXL = -36, legXR = 44, liftR = 0.2,
		mao = { 0.6, 0.55, -1.25 }, cotR = 16, laminaX = 48, laminaY = -14, laminaZ = 0, desliza = 0.5, pega = -1,
		armXL = 80, armYL = -30, armZL = 0, elbowL = 60,
	}),
	q(0.32, { -- toca o chão e a ponta crava junto
		pitch = -21, yaw = 4, chestX = -15, chestY = 28, headX = 30, headY = -28, crouch = 0.27,
		legXL = -42, legXR = 42,
		mao = { 0.45, -0.1, -1.35 }, cotR = 12, laminaX = 22, laminaY = -8, laminaZ = 0, desliza = 0.9, pega = -0.9, segura = 0.3,
		armXL = 30, armYL = -20, armZL = 8, elbowL = 60,
	}),
	q(0.56, { -- apoiado no cabo, até conseguir arrancar a lâmina
		pitch = -19, yaw = 5, chestX = -13, chestY = 27, headX = 27, headY = -28, crouch = 0.28,
		legXL = -40, legXR = 40,
		mao = { 0.5, -0.12, -1.25 }, cotR = 14, laminaX = 21, laminaY = -10, laminaZ = 0, desliza = 0.8, pega = -0.9, segura = 0.7,
		armXL = 30, armYL = -20, armZL = 8, elbowL = 64,
	}),
	q(1, {}),
}

-- Saindo do passo para a frente: a foice, que ficou para trás, passa rente ao chão e sobe cortando para a esquerda
GOLPES.FoiceInvestida = {
	q(0.08, {
		pitch = -16, yaw = -18, chestX = -8, chestY = -43, headX = 21, headY = 56, crouch = 0.24,
		legXL = 40, legXR = -38,
		mao = { 1.42, -0.36, -0.8 }, cotR = 14, laminaX = -11, laminaY = -132, laminaZ = -92, segura = 0, pega = -1, desliza = 1.1,
		armXL = 46, armYL = 0, armZL = 22, elbowL = 56,
	}),
	q(0.22, {
		pitch = -15, yaw = -2, chestX = -7, chestY = 0, headX = 20, headY = 2, crouch = 0.17,
		legXL = 6, legXR = 12, liftR = 0.24,
		mao = { 0.78, -0.12, -1.3 }, cotR = 12, laminaX = -5, laminaY = -34, laminaZ = -102, segura = 0, pega = -1, desliza = 1.1,
		armXL = 20, armYL = 0, armZL = 30, elbowL = 46,
	}),
	q(0.35, {
		pitch = -9, yaw = 13, chestX = 0, chestY = 38, headX = 8, headY = -46, crouch = 0.14,
		legXL = -44, legXR = 44,
		mao = { 0.5, 0.4, -1.3 }, cotR = 12, laminaX = 22, laminaY = 60, laminaZ = -106, segura = 0, pega = 1, desliza = 0.9,
		armXL = -18, armYL = 0, armZL = 36, elbowL = 34,
	}),
	q(0.56, {
		pitch = -8, yaw = 14, chestX = 1, chestY = 41, headX = 6, headY = -50, crouch = 0.15,
		legXL = -40, legXR = 41,
		mao = { 0.35, 0.36, -1.15 }, laminaX = 27, laminaY = 100, laminaZ = -98, segura = 0.4, pega = 1.6, desliza = 0.2,
		armXL = 16, armYL = 0, armZL = 26, elbowL = 48,
	}),
	q(1, {}),
}

-- O corpo já está indo embora: a lâmina varre da esquerda para a direita o espaço que ele deixa
GOLPES.FoiceRecuo = {
	q(0.13, {
		pitch = -4, yaw = 0, chestX = -3, chestY = 22, headX = 8, headY = -20, crouch = 0.06, hop = 0.14,
		legXL = 34, legXR = -36,
		mao = { 0.5, 0.05, -1.1 }, laminaX = 12, laminaY = 98, laminaZ = 84, pega = 1.6,
	}),
	q(0.23, {
		pitch = -12, yaw = -4, chestX = -8, chestY = -6, headX = 18, headY = 8, crouch = 0.1, hop = 0.06,
		legXL = 40, legXR = -38,
		mao = { 0.7, 0.05, -1.35 }, cotR = 12, laminaX = 0, laminaY = 18, laminaZ = 88, desliza = 0.9, pega = 1.4, segura = 0.5,
		armXL = 50, armYL = 0, armZL = 24, elbowL = 40,
	}),
	q(0.36, {
		pitch = -12, yaw = -14, chestX = -7, chestY = -42, headX = 17, headY = 54, crouch = 0.18,
		legXL = 38, legXR = -36, legZR = 9,
		mao = { 1.45, -0.05, -1.05 }, cotR = 10, laminaX = -6, laminaY = -62, laminaZ = 88, desliza = 0.9, segura = 0, pega = 1,
		armXL = 26, armYL = 0, armZL = 38, elbowL = 36,
	}),
	q(0.56, {
		pitch = -10, yaw = -14, chestX = -5, chestY = -42, headX = 14, headY = 54, crouch = 0.17,
		legXL = 31, legXR = -31, legZR = 9,
		mao = { 1.35, -0.15, -0.95 }, cotR = 12, laminaX = 0, laminaY = -72, laminaZ = 80, desliza = 0.5, segura = 0, pega = 1.2,
		armXL = 40, armYL = 0, armZL = 26, elbowL = 48,
	}),
	q(1, {}),
}

-- A foice que vinha arrastada atrás passa rente ao chão, da direita para a esquerda
GOLPES.FoiceCorrida = {
	q(0.13, {
		pitch = -16, yaw = -16, chestX = -9, chestY = -40, headX = 22, headY = 52, crouch = 0.16,
		legXL = 40, legXR = -38,
		mao = { 1.45, -0.45, -0.55 }, cotR = 14, laminaX = -9, laminaY = -146, laminaZ = -86, desliza = 0.6, pega = -1.2, segura = 0.4,
		armXL = 56, armYL = -14, armZL = 6, elbowL = 60,
	}),
	q(0.26, {
		pitch = -18, yaw = -2, chestX = -9, chestY = 2, headX = 24, headY = 0, crouch = 0.14,
		legXL = 2, legXR = 14, liftR = 0.28,
		mao = { 0.95, 0, -1.25 }, cotR = 12, laminaX = -4, laminaY = -38, laminaZ = -90, desliza = 1.1, pega = -1.1, segura = 0.4,
		armXL = 30, armYL = 0, armZL = 28, elbowL = 50,
	}),
	q(0.38, {
		pitch = -16, yaw = 12, chestX = -5, chestY = 36, headX = 19, headY = -44, crouch = 0.18,
		legXL = -46, legXR = 46,
		mao = { 0.5, 0.1, -1.3 }, cotR = 12, laminaX = 4, laminaY = 66, laminaZ = -92, desliza = 0.9, segura = 0, pega = 1,
		armXL = -20, armYL = 0, armZL = 36, elbowL = 34,
	}),
	q(0.6, {
		pitch = -12, yaw = 13, chestX = -4, chestY = 38, headX = 14, headY = -46, crouch = 0.21,
		legXL = -42, legXR = 44,
		mao = { 0.35, 0.15, -1.15 }, laminaX = 14, laminaY = 106, laminaZ = -82, desliza = 0.2, segura = 0.3, pega = 1.6,
		armXL = 10, armYL = 0, armZL = 28, elbowL = 46,
	}),
	q(1, {}),
}

-- A ceifa: a foice passa por cima da cabeça até as costas, o corpo se enrola nela e desenrola de uma vez
GOLPES.FoicePesado = {
	q(0.2, {
		pitch = -8, yaw = -22, chestX = -4, chestY = -42, headX = 11, headY = 56, crouch = 0.2,
		legXL = 32, legXR = -28,
		mao = { 1.05, -0.1, -0.8 }, cotR = 20, laminaX = 4, laminaY = -160, laminaZ = -84, pega = -1.25,
		armXL = 66, armYL = -36, armZL = 0, elbowL = 40,
	}),
	q(0.36, { -- segura o peso um instante, ainda se enrolando
		pitch = -8, yaw = -25, chestX = -3, chestY = -48, headX = 10, headY = 62, crouch = 0.25,
		legXL = 34, legXR = -30,
		mao = { 1.05, -0.12, -0.75 }, cotR = 20, laminaX = 0, laminaY = -178, laminaZ = -88, pega = -1.25,
		armXL = 66, armYL = -36, armZL = 0, elbowL = 40,
	}),
	q(0.47, { -- o quadril puxa, a lâmina vem atrasada
		pitch = -15, yaw = -2, chestX = -8, chestY = 2, headX = 20, headY = 0, crouch = 0.14,
		legXL = 6, legXR = 14, liftR = 0.22,
		mao = { 0.65, 0, -1.3 }, cotR = 14, laminaX = -2, laminaY = -48, laminaZ = -90, desliza = 0.7, pega = -1.1,
		armXL = 40, armYL = -10, armZL = 16, elbowL = 50,
	}),
	q(0.56, {
		pitch = -16, yaw = 14, chestX = -8, chestY = 40, headX = 20, headY = -48, crouch = 0.23,
		legXL = -42, legXR = 42,
		mao = { 0.5, 0.1, -1.35 }, cotR = 10, laminaX = -5, laminaY = 74, laminaZ = -90, desliza = 1.1, segura = 0, pega = 1,
		armXL = -24, armYL = 0, armZL = 38, elbowL = 34,
	}),
	q(0.74, {
		pitch = -13, yaw = 16, chestX = -6, chestY = 44, headX = 17, headY = -52, crouch = 0.22,
		legXL = -40, legXR = 40,
		mao = { 0.35, 0.1, -1.2 }, laminaX = 0, laminaY = 122, laminaZ = -88, desliza = 0.3, segura = 0.3, pega = 1.6,
		armXL = -10, armYL = 0, armZL = 32, elbowL = 40,
	}),
	q(1, {}),
}

-- Moinho: planta o pé, e a corrida vira uma volta com a foice toda aberta
GOLPES.FoiceMoinho = {
	q(0.11, {
		pitch = -14, yaw = -16, chestX = -6, chestY = -34, headX = 18, headY = 46, crouch = 0.14,
		legXL = 38, legXR = -36,
		mao = { 1.2, -0.2, -0.75 }, cotR = 16, laminaX = 0, laminaY = -146, laminaZ = -86, pega = -1.25, segura = 0.7,
		armXL = 60, armYL = -30, armZL = 0, elbowL = 46,
	}),
	q(0.25, {
		pitch = -10, yaw = -22, chestX = -5, chestY = -44, headX = 14, headY = 58, crouch = 0.24,
		legXL = 36, legXR = -32,
		mao = { 1.05, -0.15, -0.75 }, cotR = 18, laminaX = 0, laminaY = -168, laminaZ = -88, pega = -1.25,
		armXL = 66, armYL = -36, armZL = 0, elbowL = 40,
	}),
	q(0.42, { -- o corpo já rodou meia volta e a lâmina vem atrás dele
		pitch = 1, yaw = 0, roll = 5, chestX = 3, chestY = -10, headX = -3, headY = 24, crouch = 0.06, hop = 0.12,
		legXL = 12, legXR = -16, liftR = 0.3, legZR = 14,
		mao = { 1.1, 0, -1.25 }, cotR = 10, laminaX = 0, laminaY = -84, laminaZ = -90, desliza = 0.6, pega = -1.3,
		armXL = 40, armYL = -20, armZL = 20, elbowL = 40,
	}),
	q(0.6, {
		pitch = -12, yaw = 6, chestX = -6, chestY = 26, headX = 15, headY = -26, crouch = 0.2,
		legXL = -34, legXR = 36,
		mao = { 0.7, 0, -1.35 }, cotR = 10, laminaX = -4, laminaY = 6, laminaZ = -90, desliza = 1.1, segura = 0.2, pega = -1,
		armXL = 0, armYL = 0, armZL = 40, elbowL = 34,
	}),
	q(0.76, {
		pitch = -12, yaw = 13, chestX = -6, chestY = 40, headX = 16, headY = -46, crouch = 0.22,
		legXL = -36, legXR = 38,
		mao = { 0.4, 0.08, -1.2 }, laminaX = 0, laminaY = 96, laminaZ = -88, desliza = 0.9, segura = 0.2, pega = 1.6,
		armXL = -14, armYL = 0, armZL = 34, elbowL = 40,
	}),
	q(1, {}),
}

-- A volta à guarda pelo giro mais curto: cada golpe escreve a lâmina do jeito dele, às vezes com voltas a mais
for _, lista in GOLPES do
	local fim, antes = lista[#lista], lista[#lista - 1].pose
	fim.pose = com(fim.pose, {
		laminaY = GUARDA.laminaY + math.round((antes.laminaY - GUARDA.laminaY) / 360) * 360,
		laminaZ = GUARDA.laminaZ + math.round((antes.laminaZ - GUARDA.laminaZ) / 360) * 360,
	})
end

-- Quem apanhou ou teve a defesa quebrada: o corpo é o da espada, e as mãos continuam no cabo
GOLPES.TrancoR = vestir(PosesGolpe.TrancoR, {
	{ mao = { 0.95, -0.35, -0.7 }, laminaX = 30, laminaY = 34, laminaZ = 30 },
	{ mao = { 0.75, -0.38, -0.78 }, laminaX = 34, laminaY = 44 },
})
GOLPES.TrancoL = vestir(PosesGolpe.TrancoL, {
	{ mao = { 0.5, -0.2, -0.95 }, laminaX = 52, laminaY = 92, laminaZ = 50 },
	{ mao = { 0.55, -0.3, -0.88 }, laminaX = 46, laminaY = 72 },
})
GOLPES.Quebrada = vestir(PosesGolpe.Quebrada, {
	{ mao = { 1.3, 0.75, -0.85 }, laminaX = 74, laminaY = 20, laminaZ = 30, segura = 0, armXL = 104, armYL = 40, armZL = 16, elbowL = 32 },
	{ mao = { 1.5, 0.1, -0.8 }, laminaX = 50, laminaY = 10, laminaZ = 30, segura = 0, armXL = 66, armYL = 30, armZL = 34, elbowL = 46 },
	{ mao = { 0.9, -0.4, -0.7 }, laminaX = 30, laminaY = 36, laminaZ = 30, segura = 0.6 },
})

return PosesFoice
