--!strict
-- PosesPunhos: poses do combate desarmado. Só números; quem mistura é o Saque.
-- Mesma convenção do PosesEspada, mais puxaR e puxaL: studs que o braço inteiro recua (ou avança, se
-- negativo) no próprio eixo. Recuado, o ombro sai pelas costas, e o Samuel não gostou: usar pouco e
-- quase sempre negativo. Abrir o braço para fora (armY) também leva o ombro para trás.
-- armY gira o braço em volta do tronco: positivo = para a esquerda, nos dois braços.

local PosesEspada = require(script.Parent:WaitForChild("PosesEspada")) :: any

type Pose = { [string]: number }
type Lista = { { t: number, pose: Pose } }

local PosesPunhos = {}

-- Em guarda: perna esquerda na frente, de perfil, punhos na altura do queixo, o direito mais atrás
local GUARDA: Pose = {
	x = 0, hop = 0, crouch = 0.07, plan = 0, bodyY = 0,
	pitch = -7, yaw = -16, roll = 0,
	chestX = -5, chestY = -12, chestZ = 0,
	headX = 9, headY = 26, headZ = 0,
	legXR = -22, legXL = 20, legZR = 8, legZL = 6, liftR = 0, liftL = 0, footR = 0, footL = 0,
	armXR = 120, armYR = 32, armZR = 0, elbowR = 112, cotR = 10, puxaR = -0.08,
	armXL = 114, armYL = 8, armZL = 0, elbowL = 96, cotL = 8, puxaL = -0.02,
	laminaX = 0, laminaY = 0, laminaZ = 0, -- não há lâmina; o Golpe espera os campos
}
PosesPunhos.GUARDA = GUARDA

-- Bloqueio: braços cruzados na frente do rosto, o direito por cima, corpo encolhido atrás deles.
-- Precisa ser bem diferente da guarda: é assim que se vê, de longe e de costas, que ele bloqueou
PosesPunhos.BLOQUEIO_CIMA = {
	chestX = -10, chestY = 0, chestZ = 0, headZ = 0,
	armXR = 146, armYR = 50, armZR = 0, elbowR = 100, cotR = 12, puxaR = -0.16,
	armXL = 130, armYL = -48, armZL = 0, elbowL = 96, cotL = 12, puxaL = -0.16,
} :: Pose
PosesPunhos.BLOQUEIO_BASE = {
	hop = 0, crouch = 0.19, pitch = -8, yaw = -4, roll = 0,
	legXR = -31, legXL = 27, legZR = 10, legZL = 8,
} :: Pose

local function guardaCom(mudancas: Pose): Pose
	local pose = table.clone(GUARDA)
	for campo, valor in mudancas do
		pose[campo] = valor
	end
	return pose
end

local function q(t: number, mudancas: Pose): { t: number, pose: Pose }
	return { t = t, pose = guardaCom(mudancas) }
end

--------------------------------------------------------------------------------
-- Passos (Q): as pernas e o tronco são os da espada, os braços são de quem luta com os punhos
--------------------------------------------------------------------------------

local BRACOS = { "armXR", "armYR", "armZR", "armXL", "armYL", "armZL", "elbowR", "cotR", "elbowL", "cotL", "laminaX", "laminaY" }

-- "bracos": o que muda na guarda em cada quadro do meio (saída, ar, chegada)
local function passo(lista: Lista, bracos: { Pose }): Lista
	local novo: Lista = {}
	for i, quadro in lista do
		if i == #lista then
			table.insert(novo, { t = 1, pose = GUARDA })
			break
		end
		local pose = guardaCom(quadro.pose)
		for _, campo in BRACOS do
			pose[campo] = GUARDA[campo]
		end
		for campo, valor in bracos[i - 1] or {} do
			pose[campo] = valor
		end
		table.insert(novo, { t = quadro.t, pose = pose })
	end
	return novo
end

PosesPunhos.PASSO_TRAS = passo(PosesEspada.PASSO_TRAS, {
	{ armXL = 100, puxaL = -0.1, armXR = 122, puxaR = 0 }, -- a mão da frente mantém a distância
	{ armXL = 104, puxaL = -0.08, armXR = 124, puxaR = 0 },
	{ armXL = 112, armZL = 10, puxaL = -0.03, armXR = 116, armZR = 8 },
})
PosesPunhos.PASSO_FRENTE = passo(PosesEspada.PASSO_FRENTE, {
	{ armXL = 132, puxaL = 0, armXR = 136, puxaR = 0.03 }, -- entra encolhido, atrás dos punhos
	{ armXL = 134, puxaL = 0, armXR = 138, puxaR = 0.03 },
	{ armXL = 120, armXR = 126 },
})
PosesPunhos.PASSO_DIREITA = passo(PosesEspada.PASSO_DIREITA, {
	{ armXL = 118, armZL = 6, armXR = 116, armZR = 16, puxaR = -0.01 },
	{ armXL = 122, armXR = 124, armZR = 8 },
	{ armXL = 116, armZL = 8, armXR = 122 },
})
PosesPunhos.PASSO_ESQUERDA = passo(PosesEspada.PASSO_ESQUERDA, {
	{ armXL = 108, armZL = 16, puxaL = -0.06, armXR = 124, armZR = 6 },
	{ armXL = 116, armZL = 8, armXR = 130 },
	{ armXL = 120, armXR = 122, armZR = 8 },
})

--------------------------------------------------------------------------------
-- Golpes: mesmas regras do PosesGolpe (sem quadro em t = 0: partem de onde o corpo estiver)
--------------------------------------------------------------------------------

local GOLPES: { [string]: Lista } = {}
PosesPunhos.GOLPES = GOLPES

-- Jab de esquerda: curto e reto, o pé da frente avança com a mão
GOLPES.Soco1 = {
	q(0.12, {
		elbowR = 112, cotR = 10, elbowL = 102, cotL = 8,
		pitch = -8, chestX = -5, chestY = -4, headY = 19, crouch = 0.12,
		legXL = 24, legXR = -20, liftL = 0.08,
		armXL = 116, armYL = 8, puxaL = 0.02,
	}),
	q(0.29, { -- ombro, braço e pé chegam juntos
		elbowR = 114, cotR = 10, elbowL = 4, cotL = 8,
		pitch = -12, yaw = -20, chestX = -7, chestY = -20, headX = 14, headY = 36, crouch = 0.12,
		legXL = 34, legXR = -32,
		armXL = 111, armYL = 33, puxaL = -0.17, armXR = 132, armYR = 46, puxaR = 0.01,
	}),
	q(0.4, {
		elbowR = 114, cotR = 10, elbowL = 12, cotL = 8,
		pitch = -12, yaw = -20, chestX = -7, chestY = -21, headX = 14, headY = 37, crouch = 0.13,
		legXL = 33, legXR = -31,
		armXL = 110, armYL = 34, puxaL = -0.15, armXR = 132, armYR = 46, puxaR = 0.01,
	}),
	q(1, {}),
}

-- Direto de direita: o quadril vira e o pé de trás empurra
GOLPES.Soco2 = {
	q(0.14, {
		elbowR = 110, cotR = 12, elbowL = 72, cotL = 8,
		pitch = -8, yaw = -18, chestX = -4, chestY = -24, headX = 10, headY = 39, crouch = 0.14,
		legXL = 28, legXR = -24,
		armXR = 116, armYR = 40, puxaR = 0.04, armXL = 122, armYL = 22, puxaL = -0.1,
	}),
	q(0.31, {
		elbowR = 4, cotR = 8, elbowL = 110, cotL = 8,
		pitch = -15, yaw = 8, chestX = -8, chestY = 27, headX = 18, headY = -31, crouch = 0.14,
		legXL = 36, legXR = -40, legZR = 4,
		armXR = 114, armYR = -22, puxaR = -0.17, armXL = 134, armYL = -34, puxaL = 0,
	}),
	q(0.44, {
		elbowR = 12, cotR = 8, elbowL = 110, cotL = 8,
		pitch = -15, yaw = 9, chestX = -8, chestY = 28, headX = 18, headY = -33, crouch = 0.15,
		legXL = 35, legXR = -39, legZR = 4,
		armXR = 113, armYR = -23, puxaR = -0.15, armXL = 134, armYL = -36, puxaL = 0,
	}),
	q(1, {}),
}

-- Gancho de esquerda: o corpo já está torcido pelo direto e desenrola para o outro lado
GOLPES.Soco3 = {
	q(0.18, { -- cotovelo aberto, peso na perna da frente
		elbowR = 112, cotR = 10, elbowL = 82, cotL = 60,
		pitch = -11, yaw = 10, chestX = -7, chestY = 30, chestZ = 4, headX = 15, headY = -36, crouch = 0.19,
		legXL = 26, legXR = -30,
		armXL = 96, armYL = 28, armZL = 6, puxaL = -0.12, armXR = 132, armYR = 8, puxaR = 0.01,
	}),
	q(0.33, { -- cruza na frente do alvo
		elbowR = 112, cotR = 10, elbowL = 74, cotL = 68,
		pitch = -10, yaw = -6, chestX = -5, chestY = -8, headX = 13, headY = 12, crouch = 0.12,
		legXL = 28, legXR = -28, legZL = 9,
		armXL = 101, armYL = 8, armZL = 4, puxaL = -0.12, armXR = 132, armYR = 36, puxaR = 0.01,
	}),
	q(0.46, {
		elbowR = 112, cotR = 10, elbowL = 80, cotL = 64,
		pitch = -9, yaw = -20, chestX = -4, chestY = -38, chestZ = -4, headX = 11, headY = 52, crouch = 0.13,
		legXL = 24, legXR = -26, legZL = 11,
		armXL = 102, armYL = -8, armZL = 2, puxaL = -0.04, armXR = 132, armYR = 46, puxaR = 0.01,
	}),
	q(0.6, {
		elbowR = 112, cotR = 10, elbowL = 90, cotL = 56,
		pitch = -9, yaw = -21, chestX = -4, chestY = -40, chestZ = -4, headX = 11, headY = 55, crouch = 0.13,
		legXL = 23, legXR = -25, legZL = 10,
		armXL = 102, armYL = -14, armZL = 2, puxaL = -0.03, armXR = 132, armYR = 46, puxaR = 0.01,
	}),
	q(1, {}),
}

-- Fecha o combo: afunda e sobe com o punho direito, a perna direita entrando
GOLPES.Soco4 = {
	q(0.17, { -- desce, a mão cai ao lado do quadril
		elbowR = 88, cotR = 12, elbowL = 110, cotL = 8,
		pitch = -17, yaw = -18, chestX = -10, chestY = -28, chestZ = -5, headX = 22, headY = 42, crouch = 0.26,
		legXL = 28, legXR = -26,
		armXR = 26, armYR = 14, armZR = 10, puxaR = 0, armXL = 134, armYL = 26, puxaL = -0.01,
	}),
	q(0.26, { -- segura um instante, já virando o quadril
		elbowR = 94, cotR = 12, elbowL = 110, cotL = 8,
		pitch = -18, yaw = -14, chestX = -11, chestY = -26, chestZ = -5, headX = 24, headY = 36, crouch = 0.28,
		legXL = 24, legXR = -18,
		armXR = 16, armYR = 10, armZR = 10, puxaR = 0.01, armXL = 134, armYL = 22, puxaL = -0.01,
	}),
	q(0.36, { -- as pernas esticam e o punho sobe pela frente
		elbowR = 76, cotR = 10, elbowL = 94, cotL = 8,
		pitch = -9, yaw = 0, chestX = -3, chestY = 8, headX = 10, headY = -6, crouch = 0.1,
		legXL = -4, legXR = 16, liftR = 0.14,
		armXR = 96, armYR = 6, puxaR = -0.06, armXL = 118, armYL = -10, puxaL = 0,
	}),
	q(0.47, { -- esticado, na ponta do pé
		elbowR = 38, cotR = 8, elbowL = 70, cotL = 10,
		pitch = 1, yaw = 10, chestX = 7, chestY = 30, headX = -3, headY = -34, crouch = 0, hop = 0.12,
		legXL = -30, legXR = 26,
		armXR = 146, armYR = 2, puxaR = -0.1, armXL = 78, armYL = -10, armZL = 12, puxaL = 0,
	}),
	q(0.62, {
		elbowR = 50, cotR = 8, elbowL = 70, cotL = 10,
		pitch = 0, yaw = 11, chestX = 6, chestY = 32, headX = -2, headY = -37, crouch = 0.05, hop = 0.05,
		legXL = -29, legXR = 26,
		armXR = 150, armYR = 2, puxaR = -0.06, armXL = 80, armYL = -10, armZL = 12, puxaL = 0,
	}),
	q(1, {}),
}

-- Pesado: arma o braço inteiro atrás da cabeça e joga o corpo todo no soco
GOLPES.SocoPesado = {
	q(0.2, { -- torce para a direita; a mão esquerda mede a distância
		elbowR = 106, cotR = 30, elbowL = 20, cotL = 8,
		pitch = -5, yaw = -22, chestX = 0, chestY = -30, headX = 5, headY = 47, crouch = 0.16,
		legXL = 32, legXR = -28,
		armXR = 104, armYR = -8, armZR = 6, puxaR = -0.08, armXL = 104, armYL = 38, puxaL = -0.14,
	}),
	q(0.36, { -- segura o peso, ainda carregando
		elbowR = 114, cotR = 34, elbowL = 14, cotL = 8,
		pitch = -3, yaw = -26, chestX = 3, chestY = -35, headX = 1, headY = 55, crouch = 0.21,
		legXL = 34, legXR = -30,
		armXR = 102, armYR = -20, armZR = 8, puxaR = -0.1, armXL = 104, armYL = 44, puxaL = -0.16,
	}),
	q(0.45, { -- a perna direita passa e o quadril puxa o ombro
		elbowR = 62, cotR = 20, elbowL = 48, cotL = 12,
		pitch = -14, yaw = -2, chestX = -7, chestY = 2, headX = 18, headY = 0, crouch = 0.1,
		legXL = 4, legXR = 16, liftR = 0.18,
		armXR = 108, armYR = 2, armZR = 6, puxaR = -0.03, armXL = 82, armYL = 6, armZL = 12, puxaL = -0.02,
	}),
	q(0.53, { -- braço esticado, corpo jogado atrás dele
		elbowR = 4, cotR = 8, elbowL = 50, cotL = 12,
		pitch = -22, yaw = 14, chestX = -11, chestY = 32, headX = 28, headY = -41, crouch = 0.22,
		legXL = -42, legXR = 42,
		armXR = 124, armYR = -34, puxaR = -0.18, armXL = 36, armYL = 0, armZL = 20, puxaL = -0.03,
	}),
	q(0.72, {
		elbowR = 14, cotR = 8, elbowL = 52, cotL = 12,
		pitch = -20, yaw = 15, chestX = -10, chestY = 34, headX = 26, headY = -44, crouch = 0.21,
		legXL = -40, legXR = 40,
		armXR = 110, armYR = -34, puxaR = -0.16, armXL = 32, armYL = 0, armZL = 20, puxaL = -0.03,
	}),
	q(1, {}),
}

-- Levou um golpe: a guarda abre de um lado e o corpo dobra; logo os punhos voltam para o rosto
GOLPES.TrancoR = {
	q(0.22, {
		elbowR = 86, cotR = 14, elbowL = 80, cotL = 14,
		pitch = 3, yaw = -12, chestX = 5, chestY = -20, headX = 6, headY = 14, headZ = -6, crouch = 0.12,
		legXL = 22, legXR = -28, liftL = 0.05,
		armXR = 74, armYR = -12, armZR = 20, armXL = 92, armYL = 16, armZL = 14,
	}),
	q(0.55, {
		elbowR = 100, cotR = 12, elbowL = 94, cotL = 12,
		pitch = -8, yaw = -10, chestX = -8, chestY = -12, headX = 10, headY = 14, headZ = -2, crouch = 0.18,
		legXL = 24, legXR = -28,
		armXR = 104, armYR = 4, armZR = 10, armXL = 108, armYL = 10, armZL = 8,
	}),
	q(1, {}),
}

GOLPES.TrancoL = {
	q(0.22, {
		elbowR = 90, cotR = 14, elbowL = 70, cotL = 14,
		pitch = 2, yaw = 4, chestX = 3, chestY = 20, headX = 8, headY = -16, headZ = 6, crouch = 0.12,
		legXL = 18, legXR = -30, liftL = 0.05,
		armXR = 96, armYR = 14, armZR = 10, armXL = 62, armYL = -8, armZL = 24,
	}),
	q(0.55, {
		elbowR = 100, cotR = 12, elbowL = 90, cotL = 12,
		pitch = -8, yaw = -4, chestX = -8, chestY = 8, headX = 10, headY = -4, headZ = 2, crouch = 0.18,
		legXL = 22, legXR = -28,
		armXR = 110, armYR = 12, armZR = 8, armXL = 96, armYL = 0, armZL = 12,
	}),
	q(1, {}),
}

return PosesPunhos
