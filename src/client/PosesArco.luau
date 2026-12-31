--!strict
-- PosesArco: poses de quem luta com o arco. Só números; quem mistura é o Saque, e o arco, a flecha e a corda são do ArcoMao.
-- Mesma convenção do PosesPunhos, mais o que está nas mãos, em graus e visto pelo personagem:
--   * arcoX e arcoY = para onde a ponta de cima vai: X negativo a deita para a frente, Y a leva para a esquerda;
--     arcoZ a tomba para a direita se negativo; arcoG gira o arco no próprio eixo;
--   * flechaX e flechaY = para onde a ponta da flecha aponta (X para cima, Y para a esquerda); flechaP = studs do fim
--     dela até a mão.

local PosesPunhos = require(script.Parent:WaitForChild("PosesPunhos")) :: any

type Pose = { [string]: number }
type Lista = { { t: number, pose: Pose } }

local PosesArco = {}

local function com(base: Pose, mudancas: Pose): Pose
	local pose = table.clone(base)
	for campo, valor in mudancas do
		pose[campo] = valor
	end
	return pose
end

-- Em guarda: o arco baixo na frente, a flecha já na outra mão, pronta para subir
local GUARDA: Pose = com(PosesPunhos.GUARDA, {
	crouch = 0.07, pitch = -5, yaw = -20, chestX = -4, chestY = -12, headX = 7, headY = 30,
	legXR = -21, legXL = 20, legZR = 8, legZL = 6,
	armXL = 50, armYL = 6, armZL = 8, elbowL = 34, cotL = 16, puxaL = 0,
	armXR = 36, armYR = 14, armZR = 10, elbowR = 74, cotR = 20, puxaR = 0,
	arcoX = -24, arcoY = 8, arcoZ = -24, arcoG = 0,
	flechaX = -22, flechaY = 30, flechaP = 0.7,
})
PosesArco.GUARDA = GUARDA

-- Andando e correndo: o que muda dos braços soltos. Correndo o arco vai baixo, ao lado do corpo
PosesArco.ANDANDO = {
	armXL = 26, armYL = 0, armZL = 17, elbowL = 40, cotL = 14,
	armXR = 22, armYR = 4, armZR = 9, elbowR = 62, cotR = 16,
	arcoX = -38, arcoY = -2, arcoZ = -4, arcoG = 0, flechaX = -26, flechaY = 16, flechaP = 0.7,
} :: Pose
PosesArco.CORRENDO = {
	armXL = 4, armYL = 0, armZL = 24, elbowL = 40, cotL = 16,
	armXR = 6, armYR = 4, armZR = 9, elbowR = 80, cotR = 14,
	arcoX = -66, arcoY = -7, arcoZ = 6, arcoG = 0, flechaX = -12, flechaY = 10, flechaP = 0.9,
} :: Pose

-- Bloqueio: o arco atravessado na frente do rosto, seguro pelas duas mãos
PosesArco.BLOQUEIO_CIMA = {
	chestX = -9, chestY = 0, chestZ = 0, headZ = 0,
	armXL = 112, armYL = -14, armZL = 4, elbowL = 62, cotL = 16, puxaL = -0.1,
	armXR = 104, armYR = 12, armZR = 4, elbowR = 74, cotR = 18, puxaR = -0.1,
	arcoX = -10, arcoY = 0, arcoZ = -58, arcoG = 0,
	flechaX = 24, flechaY = 60, flechaP = 0.9,
} :: Pose
PosesArco.BLOQUEIO_BASE = PosesPunhos.BLOQUEIO_BASE

--------------------------------------------------------------------------------
-- Passos (Q): pernas e tronco são os dos punhos; os braços abrem com o arco e a flecha
--------------------------------------------------------------------------------

local MAOS = {
	"armXR", "armYR", "armZR", "elbowR", "cotR", "puxaR", "armXL", "armYL", "armZL", "elbowL", "cotL", "puxaL",
	"arcoX", "arcoY", "arcoZ", "arcoG", "flechaX", "flechaY", "flechaP",
}

local function passo(lista: Lista, bracos: { Pose }): Lista
	local novo: Lista = {}
	for i, quadro in lista do
		if i == #lista then
			table.insert(novo, { t = 1, pose = GUARDA })
			break
		end
		local pose = table.clone(quadro.pose)
		for _, campo in MAOS do
			pose[campo] = GUARDA[campo]
		end
		table.insert(novo, { t = quadro.t, pose = com(pose, bracos[i - 1] or {}) })
	end
	return novo
end

PosesArco.PASSO_TRAS = passo(PosesPunhos.PASSO_TRAS, {
	{ armXL = 66, elbowL = 22, armXR = 44, armZR = 18, arcoX = -14 },
	{ armXL = 62, elbowL = 26, armXR = 40, armZR = 20, arcoX = -16 },
	{ armXL = 52, armZL = 14, armXR = 32, armZR = 16 },
})
PosesArco.PASSO_FRENTE = passo(PosesPunhos.PASSO_FRENTE, {
	{ armXL = 38, armXR = 14, armZR = 14, arcoX = -44 },
	{ armXL = 42, armXR = 18, armZR = 14, arcoX = -40 },
	{ armXL = 48, armXR = 30 },
})
PosesArco.PASSO_DIREITA = passo(PosesPunhos.PASSO_DIREITA, {
	{ armXL = 54, armZL = 4, armXR = 36, armZR = 24 },
	{ armXL = 54, armZL = 6, armXR = 38, armZR = 18 },
	{ armXL = 52, armXR = 36, armZR = 12 },
})
PosesArco.PASSO_ESQUERDA = passo(PosesPunhos.PASSO_ESQUERDA, {
	{ armXL = 48, armZL = 22, armXR = 42, armZR = 6 },
	{ armXL = 50, armZL = 18, armXR = 42, armZR = 6 },
	{ armXL = 50, armZL = 12, armXR = 38 },
})

--------------------------------------------------------------------------------
-- Tiro. O braço chega à corda e ao rosto por conta (ArcoMao.maos); aqui fica o corpo, e o braço de quem ainda não chegou
--------------------------------------------------------------------------------

-- Com a corda no rosto: de lado, a mão do arco esticada para o alvo. As pernas só valem parado
PosesArco.MIRA = {
	crouch = 0.05, pitch = -1, yaw = -28, roll = 0, chestX = 0, chestY = -54, chestZ = 0,
	legXR = -20, legXL = 13, legZR = 9, legZL = 10,
	armXL = 98, armYL = 62, armZL = 0, elbowL = 14, cotL = 12, puxaL = 0,
	armXR = 100, armYR = 60, armZR = 0, elbowR = 110, cotR = 46, puxaR = 0,
} :: Pose
-- Pondo a flecha: menos de lado, as mãos perto uma da outra
PosesArco.ENCAIXE = { yaw = -24, chestY = -22, chestX = -3 } :: Pose
PosesArco.PERNAS = { "crouch", "legXR", "legXL", "legZR", "legZL" }
PosesArco.YAW_ANDANDO = -14 -- o quadril de quem mira andando; o resto do giro vai para o peito

-- A mão da corda atrás do ombro, na boca da aljava
PosesArco.ALJAVA = { armXR = 176, armYR = 8, armZR = 4, elbowR = 122, cotR = 22, puxaR = 0 } :: Pose
-- A mão esquerda indo buscar o arco nas costas
PosesArco.PEGAR = { armXL = -40, armYL = 0, armZL = 27, elbowL = 52, cotL = 10, puxaL = 0 } :: Pose

--------------------------------------------------------------------------------
-- Golpes de perto: mesmas regras do PosesPunhos (sem quadro em t = 0)
--------------------------------------------------------------------------------

local function q(t: number, mudancas: Pose): { t: number, pose: Pose }
	return { t = t, pose = com(GUARDA, mudancas) }
end

local GOLPES: { [string]: Lista } = {}
PosesArco.GOLPES = GOLPES

-- As costas do arco varrem da direita para a esquerda, com a ponta de cima na frente
GOLPES.Arco1 = {
	q(0.17, { -- recolhe no ombro direito
		crouch = 0.13, pitch = -7, yaw = -20, chestX = -4, chestY = -30, headX = 9, headY = 47,
		legXL = 26, legXR = -24,
		armXL = 96, armYL = -46, armZL = 0, elbowL = 68, cotL = 26, puxaL = -0.06,
		armXR = 24, armZR = 14, elbowR = 80,
		arcoX = -52, arcoY = -74, arcoZ = 0, arcoG = 60, flechaX = -30, flechaY = 20,
	}),
	q(0.32, { -- passa na frente
		crouch = 0.13, pitch = -11, yaw = -8, chestX = -6, chestY = 4, headX = 15, headY = 4,
		legXL = 36, legXR = -34, liftL = 0.05,
		armXL = 90, armYL = -6, armZL = 0, elbowL = 18, cotL = 10, puxaL = -0.14,
		armXR = 10, armZR = 20, elbowR = 72,
		arcoX = -82, arcoY = -8, arcoZ = 0, arcoG = 90, flechaX = -30, flechaY = 10,
	}),
	q(0.45, {
		crouch = 0.14, pitch = -10, yaw = 2, chestX = -5, chestY = 26, headX = 14, headY = -26,
		legXL = 35, legXR = -33,
		armXL = 88, armYL = 30, armZL = 4, elbowL = 14, cotL = 10, puxaL = -0.12,
		armXR = 14, armZR = 18, elbowR = 76,
		arcoX = -80, arcoY = 62, arcoZ = 0, arcoG = 90, flechaX = -30, flechaY = 10,
	}),
	q(0.62, { -- o tronco segue torcido: é de onde a volta sai
		crouch = 0.13, pitch = -8, yaw = 2, chestX = -4, chestY = 24, headX = 11, headY = -24,
		legXL = 30, legXR = -28,
		armXL = 90, armYL = 28, armZL = 8, elbowL = 30, cotL = 14, puxaL = -0.06,
		armXR = 24, armZR = 14, elbowR = 80,
		arcoX = -66, arcoY = 66, arcoZ = 0, arcoG = 56,
	}),
	q(1, {}),
}

-- E volta: sobe no lado esquerdo e desce cruzando para a direita
GOLPES.Arco2 = {
	q(0.19, {
		crouch = 0.1, pitch = -3, yaw = 6, chestX = 3, chestY = 30, headX = 1, headY = -34,
		legXL = 22, legXR = -26,
		armXL = 134, armYL = 26, armZL = 8, elbowL = 62, cotL = 18, puxaL = -0.04,
		armXR = 40, armYR = 10, elbowR = 80,
		arcoX = -14, arcoY = 46, arcoZ = 0, arcoG = -40,
	}),
	q(0.34, {
		crouch = 0.14, pitch = -14, yaw = -6, chestX = -8, chestY = -4, headX = 20, headY = 9,
		legXL = 38, legXR = -36, liftL = 0.06,
		armXL = 100, armYL = -2, armZL = 0, elbowL = 14, cotL = 10, puxaL = -0.14,
		armXR = 24, armZR = 16, elbowR = 74,
		arcoX = -76, arcoY = 6, arcoZ = 0, arcoG = -90,
	}),
	q(0.47, {
		crouch = 0.18, pitch = -16, yaw = -18, chestX = -10, chestY = -30, headX = 23, headY = 46,
		legXL = 37, legXR = -35,
		armXL = 66, armYL = -30, armZL = 0, elbowL = 16, cotL = 10, puxaL = -0.1,
		armXR = 12, armZR = 22, elbowR = 70,
		arcoX = -102, arcoY = -44, arcoZ = 0, arcoG = -90,
	}),
	q(0.64, { -- a mão da flecha já vem armando
		crouch = 0.16, pitch = -11, yaw = -20, chestX = -7, chestY = -32, headX = 16, headY = 50,
		legXL = 30, legXR = -28,
		armXL = 86, armYL = -14, armZL = 6, elbowL = 40, cotL = 14, puxaL = -0.04,
		armXR = 44, armYR = -4, armZR = 12, elbowR = 100, cotR = 24,
		arcoX = -40, arcoY = -20, arcoZ = -4, arcoG = -40, flechaX = -8, flechaY = 14, flechaP = 1.3,
	}),
	q(1, {}),
}

-- A flecha como um punhal: o braço direito inteiro atrás da ponta, o arco recolhido no quadril
GOLPES.Arco3 = {
	q(0.17, {
		crouch = 0.16, pitch = -7, yaw = -22, chestX = -4, chestY = -34, headX = 10, headY = 53,
		legXL = 26, legXR = -24,
		armXR = 70, armYR = -8, armZR = 8, elbowR = 116, cotR = 30, puxaR = -0.04,
		armXL = 84, armYL = 16, armZL = 14, elbowL = 30, cotL = 14,
		arcoX = -16, arcoY = 24, arcoZ = 0, arcoG = 0, flechaX = 0, flechaY = 4, flechaP = 1.5,
	}),
	q(0.33, {
		crouch = 0.14, pitch = -16, yaw = 6, chestX = -8, chestY = 28, headX = 20, headY = -30,
		legXL = 40, legXR = -40, legZR = 4, liftL = 0.05,
		armXR = 104, armYR = -22, armZR = 0, elbowR = 6, cotR = 8, puxaR = -0.17,
		armXL = 44, armYL = 6, armZL = 34, elbowL = 50, cotL = 18,
		arcoX = -2, arcoY = 40, arcoZ = 24, arcoG = 0, flechaX = -4, flechaY = -4, flechaP = 1.5,
	}),
	q(0.46, {
		crouch = 0.15, pitch = -16, yaw = 7, chestX = -8, chestY = 30, headX = 20, headY = -33,
		legXL = 39, legXR = -39, legZR = 4,
		armXR = 103, armYR = -24, armZR = 0, elbowR = 10, cotR = 8, puxaR = -0.15,
		armXL = 42, armYL = 6, armZL = 36, elbowL = 50, cotL = 18,
		arcoX = 0, arcoY = 42, arcoZ = 26, arcoG = 0, flechaX = -6, flechaY = -4, flechaP = 1.5,
	}),
	q(0.66, { -- arranca e já recolhe a perna de trás
		crouch = 0.14, pitch = -8, yaw = 4, chestX = -5, chestY = 14, headX = 12, headY = -15,
		legXL = 24, legXR = -22,
		armXR = 66, armYR = -4, armZR = 8, elbowR = 84, cotR = 18, puxaR = -0.03,
		armXL = 44, armYL = 6, armZL = 18, elbowL = 44, cotL = 16,
		arcoX = -20, arcoY = 24, arcoZ = 0, arcoG = 0, flechaX = -10, flechaY = 12, flechaP = 1.1,
	}),
	q(1, {}),
}

-- Fecha: a sola no peito, o arco aberto para trás fazendo o contrapeso
GOLPES.Arco4 = {
	q(0.17, {
		crouch = 0.06, pitch = 4, yaw = 6, chestX = -10, chestY = -10, headX = 7, headY = 3,
		legXL = -2, legXR = 62, legZR = 2, liftR = 0.62,
		armXL = 52, armYL = 4, armZL = 18, elbowL = 48, cotL = 16,
		armXR = 50, armYR = 6, armZR = 16, elbowR = 96,
		arcoX = -16, arcoY = 24, arcoZ = 6,
	}),
	q(0.31, {
		crouch = 0, pitch = 19, yaw = 36, chestX = -9, chestY = -10, headX = -8, headY = -24,
		legXL = -8, legXR = 101, legZR = -14, liftR = 0.1,
		armXL = 34, armYL = 0, armZL = 44, elbowL = 34, cotL = 14,
		armXR = 14, armYR = 0, armZR = 34, elbowR = 60,
		arcoX = -4, arcoY = 44, arcoZ = 18,
	}),
	q(0.41, {
		crouch = 0.01, pitch = 17, yaw = 38, chestX = -10, chestY = -10, headX = -5, headY = -26,
		legXL = -9, legXR = 97, legZR = -15, liftR = 0.1,
		armXL = 34, armYL = 0, armZL = 44, elbowL = 34, cotL = 14,
		armXR = 12, armYR = 0, armZR = 34, elbowR = 60,
		arcoX = -4, arcoY = 46, arcoZ = 18,
	}),
	q(0.64, { -- o pé volta para trás, e não para a frente: ele sai da luta de lado, pronto para mirar
		crouch = 0.12, pitch = -5, yaw = -6, chestX = -3, chestY = -8, headX = 7, headY = 13,
		legXL = 16, legXR = -14, liftR = 0.14,
		armXL = 50, armYL = 4, armZL = 18, elbowL = 38, cotL = 16,
		armXR = 34, armYR = 8, armZR = 14, elbowR = 76,
		arcoX = -20, arcoY = 18, arcoZ = -10,
	}),
	q(1, {}),
}

-- Levou um golpe: o corpo é o dos punhos, e as mãos abrem com o que seguram
local function tranco(lista: Lista, maos: { Pose }): Lista
	local novo: Lista = {}
	for i, quadro in lista do
		local pose = table.clone(quadro.pose)
		for _, campo in MAOS do
			pose[campo] = GUARDA[campo]
		end
		table.insert(novo, { t = quadro.t, pose = if maos[i] then com(pose, maos[i]) else GUARDA })
	end
	return novo
end
GOLPES.TrancoR = tranco(PosesPunhos.GOLPES.TrancoR, {
	{ armXL = 62, armZL = 14, armXR = 22, armYR = -8, armZR = 30, elbowR = 58, arcoX = -8, arcoZ = -34 },
	{ armXL = 54, armZL = 10, armXR = 30, armZR = 16, arcoX = -18 },
})
GOLPES.TrancoL = tranco(PosesPunhos.GOLPES.TrancoL, {
	{ armXL = 34, armYL = 0, armZL = 34, elbowL = 44, armXR = 46, armZR = 12, arcoX = -10, arcoY = 24, arcoZ = 4 },
	{ armXL = 46, armZL = 16, armXR = 40, arcoX = -18, arcoY = 14, arcoZ = -12 },
})

return PosesArco
