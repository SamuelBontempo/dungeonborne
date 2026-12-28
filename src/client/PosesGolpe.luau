--!strict
-- PosesGolpe: quadros de cada golpe com a espada. Só números; os tempos ficam em Golpes e quem
-- toca é o módulo Golpe. "t" vai de 0 a 1 dentro da duração. Não existe quadro em t = 0: o golpe
-- parte da pose em que o corpo estiver, por isso um emenda no outro.
-- Convenção em PosesEspada. laminaZ gira o fio: 0 = corte na vertical, 90 = na horizontal.

local PosesEspada = require(script.Parent:WaitForChild("PosesEspada")) :: any

type Pose = { [string]: number }
export type Lista = { { t: number, pose: Pose } }

local GUARDA: Pose = table.clone(PosesEspada.GUARDA)
GUARDA.laminaZ = 0

local function q(t: number, mudancas: Pose): { t: number, pose: Pose }
	local pose = table.clone(GUARDA)
	for campo, valor in mudancas do
		pose[campo] = valor
	end
	return { t = t, pose = pose }
end

local PosesGolpe: { [string]: Lista } = {}

PosesGolpe.Leve1 = {
	q(0.16, { -- arma por cima do ombro direito
		pitch = -2, yaw = -18, chestX = 4, chestY = -30, headX = 1, headY = 42, crouch = 0.05,
		legXL = 26, legXR = -24,
		armXR = 142, armYR = -16, armZR = 8, armXL = 66, armYL = -6, armZL = 10,
		laminaX = 112, laminaY = -34, laminaZ = -30,
	}),
	q(0.29, { -- lâmina passando na frente, perna direita entrando
		pitch = -11, yaw = -4, chestX = -7, chestY = 2, headX = 14, headY = 2, crouch = 0.08,
		legXL = 4, legXR = 12, liftR = 0.22,
		armXR = 88, armYR = 8, armZR = 4, armXL = 30, armYL = 0, armZL = 24,
		laminaX = 26, laminaY = 10, laminaZ = -34,
	}),
	q(0.41, { -- termina embaixo, do lado esquerdo
		pitch = -14, yaw = 9, chestX = -9, chestY = 28, headX = 19, headY = -31, crouch = 0.17,
		legXL = -34, legXR = 34,
		armXR = 50, armYR = 46, armZR = 0, armXL = -16, armYL = 0, armZL = 30,
		laminaX = -17, laminaY = 66, laminaZ = -40,
	}),
	q(0.6, { -- o embalo ainda leva um pouco
		pitch = -12, yaw = 10, chestX = -8, chestY = 33, headX = 17, headY = -36, crouch = 0.16,
		legXL = -32, legXR = 32,
		armXR = 50, armYR = 52, armZR = 0, armXL = -20, armYL = 0, armZL = 26,
		laminaX = -19, laminaY = 84, laminaZ = -44,
	}),
	q(1, {}),
}

PosesGolpe.Leve2 = {
	q(0.16, { -- enrola para a esquerda, espada ao lado do quadril
		pitch = -9, yaw = 10, chestX = -6, chestY = 38, headX = 13, headY = -40, crouch = 0.15,
		legXL = -26, legXR = 28,
		armXR = 58, armYR = 56, armZR = 0, armXL = -22, armYL = 0, armZL = 22,
		laminaX = -18, laminaY = 116, laminaZ = -62,
	}),
	q(0.29, { -- desenrola, perna esquerda entrando
		pitch = -9, yaw = 0, chestX = -3, chestY = 4, headX = 10, headY = -2, crouch = 0.08,
		legXL = 10, legXR = 4, liftL = 0.22,
		armXR = 80, armYR = 14, armZR = 2, armXL = 6, armYL = 0, armZL = 30,
		laminaX = 6, laminaY = 24, laminaZ = -68,
	}),
	q(0.41, { -- termina alto, do lado direito
		pitch = -8, yaw = -14, chestX = 2, chestY = -30, headX = 6, headY = 38, crouch = 0.14,
		legXL = 36, legXR = -32,
		armXR = 98, armYR = -34, armZR = 6, armXL = 34, armYL = 0, armZL = 34,
		laminaX = 20, laminaY = -72, laminaZ = -72,
	}),
	q(0.6, {
		pitch = -7, yaw = -16, chestX = 3, chestY = -35, headX = 5, headY = 44, crouch = 0.13,
		legXL = 34, legXR = -30,
		armXR = 100, armYR = -40, armZR = 8, armXL = 38, armYL = 0, armZL = 30,
		laminaX = 24, laminaY = -92, laminaZ = -72,
	}),
	q(1, {}),
}

PosesGolpe.Leve3 = {
	q(0.19, { -- recolhe a mão ao lado do corpo, ponta já no alvo
		pitch = -4, yaw = -12, chestX = -2, chestY = -22, headX = 6, headY = 32, crouch = 0.15,
		legXL = 28, legXR = -30,
		armXR = 8, armYR = 0, armZR = 33, armXL = 74, armYL = -4, armZL = 6,
		laminaX = 6, laminaY = -9, laminaZ = -90,
	}),
	q(0.33, { -- dispara: o braço esquerdo puxa para trás
		pitch = -17, yaw = 6, chestX = -8, chestY = 24, headX = 21, headY = -24, crouch = 0.11,
		legXL = -40, legXR = 42, liftR = 0.08,
		armXR = 92, armYR = -18, armZR = 0, armXL = -24, armYL = 0, armZL = 26,
		laminaX = 2, laminaY = 2, laminaZ = -90,
	}),
	q(0.48, {
		pitch = -18, yaw = 8, chestX = -9, chestY = 28, headX = 23, headY = -30, crouch = 0.18,
		legXL = -42, legXR = 40,
		armXR = 92, armYR = -22, armZR = 0, armXL = -30, armYL = 0, armZL = 24,
		laminaX = 0, laminaY = 1, laminaZ = -90,
	}),
	q(1, {}),
}

-- A volta em si é o "giro" do Golpe: aqui o corpo está sempre visto de frente para si mesmo
PosesGolpe.Leve4 = {
	q(0.14, { -- abre a espada para a direita e agacha
		pitch = -6, yaw = -10, chestX = -4, chestY = -30, headX = 8, headY = 20, crouch = 0.17,
		legXL = 18, legXR = -20,
		armXR = 84, armYR = -40, armZR = 4, armXL = 52, armYL = -10, armZL = 14,
		laminaX = -2, laminaY = -112, laminaZ = -90,
	}),
	q(0.34, { -- no meio da volta, na ponta do pé
		pitch = -5, yaw = 0, chestX = -3, chestY = -8, headX = 6, headY = 26, crouch = 0.04, hop = 0.12,
		legXL = 12, legXR = -14, liftR = 0.26, legZR = 12,
		armXR = 88, armYR = -44, armZR = 0, armXL = 30, armYL = 10, armZL = 40,
		laminaX = 2, laminaY = -78, laminaZ = -90,
	}),
	q(0.55, { -- fecha a volta e trava as pernas
		pitch = -12, yaw = 4, chestX = -6, chestY = 18, headX = 15, headY = -16, crouch = 0.17,
		legXL = -30, legXR = 32,
		armXR = 84, armYR = -4, armZR = 0, armXL = -10, armYL = 0, armZL = 34,
		laminaX = -6, laminaY = 10, laminaZ = -90,
	}),
	q(0.7, {
		pitch = -11, yaw = 8, chestX = -6, chestY = 28, headX = 15, headY = -30, crouch = 0.17,
		legXL = -30, legXR = 32,
		armXR = 74, armYR = 30, armZR = 0, armXL = -18, armYL = 0, armZL = 28,
		laminaX = -10, laminaY = 62, laminaZ = -80,
	}),
	q(1, {}),
}

PosesGolpe.Leve5 = {
	q(0.17, { -- agacha e junta as duas mãos
		pitch = -8, yaw = -6, chestX = -8, chestY = -8, headX = 14, headY = 13, crouch = 0.24,
		legXL = 20, legXR = -22,
		armXR = 74, armYR = 14, armZR = 0, armXL = 74, armYL = -24, armZL = 0,
		laminaX = 62, laminaY = 6,
	}),
	q(0.32, { -- no alto, corpo arqueado para trás
		pitch = 5, yaw = -6, chestX = 11, chestY = -6, headX = -8, headY = 10, crouch = 0, hop = 1,
		legXL = 34, legXR = -36, liftL = 0.3, liftR = 0.1,
		armXR = 166, armYR = 14, armZR = 0, armXL = 160, armYL = -22, armZL = 0,
		laminaX = 142, laminaY = 2,
	}),
	q(0.42, { -- desce inteiro
		pitch = -13, yaw = -2, chestX = -12, chestY = 0, headX = 20, headY = 2, crouch = 0.04, hop = 0.42,
		legXL = 36, legXR = -34, liftL = 0.14,
		armXR = 98, armYR = 18, armZR = 0, armXL = 96, armYL = -22, armZL = 0,
		laminaX = 34, laminaY = 2,
	}),
	q(0.5, { -- crava
		pitch = -20, yaw = 0, chestX = -16, chestY = 2, headX = 30, headY = 0, crouch = 0.23, hop = 0.05,
		legXL = 42, legXR = -40,
		armXR = 64, armYR = 20, armZR = 0, armXL = 62, armYL = -24, armZL = 0,
		laminaX = -9, laminaY = 2,
	}),
	q(0.7, {
		pitch = -18, yaw = 0, chestX = -14, chestY = 0, headX = 28, headY = 0, crouch = 0.22, hop = 0.05,
		legXL = 40, legXR = -38,
		armXR = 60, armYR = 20, armZR = 0, armXL = 57, armYL = -22, armZL = 2,
		laminaX = -9, laminaY = 3,
	}),
	q(1, {}),
}

PosesGolpe.Corrida = {
	q(0.12, { -- a espada já vem atrás: só torce o tronco
		pitch = -15, yaw = -14, chestX = -8, chestY = -36, headX = 20, headY = 46, crouch = 0.1,
		legXL = 40, legXR = -38,
		armXR = 14, armYR = -30, armZR = 26, armXL = 60, armYL = -10, armZL = 10,
		laminaX = -14, laminaY = -128, laminaZ = 50,
	}),
	q(0.25, { -- varre subindo, perna direita passando
		pitch = -17, yaw = 0, chestX = -7, chestY = 2, headX = 21, headY = 0, crouch = 0.05,
		legXL = 2, legXR = 14, liftR = 0.28,
		armXR = 72, armYR = 0, armZR = 6, armXL = 20, armYL = 0, armZL = 30,
		laminaX = 2, laminaY = -14, laminaZ = 62,
	}),
	q(0.37, { -- abre tudo para a esquerda, deslizando
		pitch = -17, yaw = 12, chestX = -4, chestY = 34, headX = 18, headY = -42, crouch = 0.16,
		legXL = -46, legXR = 46,
		armXR = 104, armYR = 44, armZR = 0, armXL = -30, armYL = 0, armZL = 34,
		laminaX = 28, laminaY = 84, laminaZ = 66,
	}),
	q(0.58, {
		pitch = -13, yaw = 12, chestX = -4, chestY = 38, headX = 15, headY = -44, crouch = 0.22,
		legXL = -42, legXR = 44,
		armXR = 94, armYR = 48, armZR = 0, armXL = -26, armYL = 0, armZL = 30,
		laminaX = 22, laminaY = 102, laminaZ = 66,
	}),
	q(1, {}),
}

PosesGolpe.Pesado = {
	q(0.2, { -- torce para a direita, mão esquerda vem junto no cabo
		pitch = -5, yaw = -22, chestX = -2, chestY = -40, headX = 7, headY = 54, crouch = 0.16,
		legXL = 30, legXR = -26,
		armXR = 92, armYR = -24, armZR = 4, armXL = 86, armYL = -50, armZL = 0,
		laminaX = 46, laminaY = -112, laminaZ = -70,
	}),
	q(0.37, { -- segura o peso um instante, ainda carregando
		pitch = -3, yaw = -25, chestX = 1, chestY = -48, headX = 3, headY = 64, crouch = 0.2,
		legXL = 32, legXR = -28,
		armXR = 96, armYR = -30, armZR = 6, armXL = 90, armYL = -54, armZL = 0,
		laminaX = 40, laminaY = -142, laminaZ = -78,
	}),
	q(0.46, { -- o quadril puxa, a espada vem inteira
		pitch = -14, yaw = -2, chestX = -7, chestY = -4, headX = 18, headY = 6, crouch = 0.1,
		legXL = 6, legXR = 14, liftR = 0.24,
		armXR = 88, armYR = 2, armZR = 2, armXL = 86, armYL = -34, armZL = 0,
		laminaX = 6, laminaY = -16, laminaZ = -86,
	}),
	q(0.55, { -- fim do arco, bem aberto
		pitch = -16, yaw = 14, chestX = -9, chestY = 38, headX = 21, headY = -46, crouch = 0.22,
		legXL = -42, legXR = 42,
		armXR = 76, armYR = 44, armZR = 0, armXL = 66, armYL = 8, armZL = 4,
		laminaX = -10, laminaY = 92, laminaZ = -90,
	}),
	q(0.74, {
		pitch = -14, yaw = 15, chestX = -8, chestY = 42, headX = 19, headY = -50, crouch = 0.21,
		legXL = -40, legXR = 40,
		armXR = 72, armYR = 50, armZR = 0, armXL = 50, armYL = 12, armZL = 8,
		laminaX = -14, laminaY = 110, laminaZ = -90,
	}),
	q(1, {}),
}

PosesGolpe.PesadoCorrida = {
	q(0.1, { -- impulso; a espada que vinha atrás sobe por cima do ombro
		pitch = -14, yaw = -8, chestX = -8, chestY = -12, headX = 20, headY = 18, crouch = 0.2,
		legXL = 36, legXR = -36,
		armXR = 72, armYR = -14, armZR = 26, armXL = 66, armYL = -14, armZL = 4,
		laminaX = 168, laminaY = 4,
	}),
	q(0.29, { -- topo do salto, joelhos recolhidos e espada atrás da cabeça
		pitch = 4, yaw = -8, chestX = 14, chestY = -8, headX = -8, headY = 13, crouch = 0, hop = 2,
		legXL = 52, legXR = -30, liftL = 0.4, liftR = 0.2,
		armXR = 170, armYR = 14, armZR = 0, armXL = 164, armYL = -22, armZL = 0,
		laminaX = 156, laminaY = 2,
	}),
	q(0.42, { -- descendo
		pitch = -15, yaw = -2, chestX = -12, chestY = 0, headX = 21, headY = 2, crouch = 0.02, hop = 0.85,
		legXL = 46, legXR = -40, liftL = 0.2,
		armXR = 104, armYR = 18, armZR = 0, armXL = 102, armYL = -22, armZL = 0,
		laminaX = 40, laminaY = 2,
	}),
	q(0.51, { -- crava com o peso todo
		pitch = -23, yaw = 0, chestX = -17, chestY = 2, headX = 33, headY = 0, crouch = 0.24, hop = 0.05,
		legXL = 46, legXR = -44,
		armXR = 70, armYR = 20, armZR = 0, armXL = 68, armYL = -24, armZL = 0,
		laminaX = 2, laminaY = 2,
	}),
	q(0.74, {
		pitch = -20, yaw = 0, chestX = -15, chestY = 0, headX = 30, headY = 0, crouch = 0.23, hop = 0.05,
		legXL = 44, legXR = -42,
		armXR = 64, armYR = 20, armZR = 0, armXL = 60, armYL = -22, armZL = 2,
		laminaX = 0, laminaY = 3,
	}),
	q(1, {}),
}

PosesGolpe.Quebrada = {
	q(0.1, { -- os braços são jogados para cima e para fora
		pitch = 10, yaw = -10, chestX = 14, chestY = -14, headX = -12, headY = 16, crouch = 0.03, hop = 0.05,
		legXL = 32, legXR = -30, liftL = 0.1,
		armXR = 118, armYR = -40, armZR = 16, armXL = 104, armYL = 40, armZL = 16,
		laminaX = 66, laminaY = -74,
	}),
	q(0.32, { -- procura o equilíbrio na perna de trás
		pitch = 7, yaw = -14, chestX = 9, chestY = -18, headX = -4, headY = 22, crouch = 0.14,
		legXL = 26, legXR = -36,
		armXR = 84, armYR = -40, armZR = 26, armXL = 66, armYL = 30, armZL = 34,
		laminaX = 30, laminaY = -84,
	}),
	q(0.62, { -- curvado, espada baixa
		pitch = -14, yaw = -8, chestX = -13, chestY = -8, headX = 12, headY = 8, crouch = 0.2,
		legXL = 26, legXR = -28,
		armXR = 26, armYR = 0, armZR = 16, armXL = 20, armYL = 0, armZL = 18,
		laminaX = -20, laminaY = -16,
	}),
	q(1, {}),
}

return PosesGolpe
