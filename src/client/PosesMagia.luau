--!strict
-- PosesMagia: quadros de quem lança magia. Só números; quem toca é o Conjuro. Mesma convenção do PosesEspada.
-- A magia sai sempre da mão esquerda: a direita fica com a arma, e o escudo vai para as costas enquanto isso.
-- laminaX e laminaY dizem para onde a espada aponta, se houver uma em punho.

type Pose = { [string]: number }
export type Lista = { { t: number, pose: Pose, para: boolean? } }

local PosesMagia = {}

-- Mirando: de lado, pé direito à frente, a mão esquerda erguida atrás com o fogo na palma e a direita apontando o alvo
local MIRA: Pose = {
	x = 0, hop = 0, crouch = 0.13, plan = 0, bodyY = 0,
	pitch = 1, yaw = 20, roll = 0,
	chestX = 3, chestY = 24, chestZ = 0,
	headX = -3, headY = -40, headZ = 0,
	legXR = 27, legXL = -27, legZR = 6, legZL = 9, liftR = 0, liftL = 0, footR = 0, footL = 0,
	armXL = 112, armYL = 44, armZL = 12, elbowL = 66, cotL = 20, puxaL = 0,
	armXR = 80, armYR = -30, armZR = 0, elbowR = 22, cotR = 14, puxaR = 0,
	laminaX = 6, laminaY = -2,
}
PosesMagia.MIRA = MIRA

local function q(t: number, mudancas: Pose, para: boolean?): { t: number, pose: Pose, para: boolean? }
	local pose = table.clone(MIRA)
	for campo, valor in mudancas do
		pose[campo] = valor
	end
	return { t = t, pose = pose, para = para }
end

-- O fogo nasce entre as mãos, na frente do corpo, e a esquerda o leva para trás e para cima
PosesMagia.CONJURA = {
	q(0, {
		crouch = 0.2, pitch = -9, yaw = 4, chestX = -9, chestY = -6, headX = 8, headY = 2,
		legXR = 14, legXL = -16,
		armXL = 52, armYL = -26, armZL = 4, elbowL = 88, cotL = 30,
		armXR = 46, armYR = 14, armZR = 8, elbowR = 84, cotR = 24, laminaX = 26, laminaY = 24,
	}),
	q(0.34, {
		crouch = 0.21, pitch = -8, yaw = 9, chestX = -7, chestY = 6, headX = 7, headY = -12,
		legXR = 19, legXL = -20,
		armXL = 60, armYL = -10, armZL = 8, elbowL = 92, cotL = 32,
		armXR = 52, armYR = 6, armZR = 8, elbowR = 76, cotR = 22, laminaX = 20, laminaY = 14,
	}),
	q(0.72, {
		crouch = 0.15, pitch = -1, yaw = 18, chestX = 1, chestY = 24, headX = 0, headY = -38,
		legXR = 26, legXL = -26,
		armXL = 98, armYL = 40, armZL = 14, elbowL = 78, cotL = 24,
		armXR = 74, armYR = -20, elbowR = 36, laminaX = 9, laminaY = 2,
	}),
	q(1, {}, true),
} :: Lista

-- Arremesso por cima do ombro: o corpo todo gira atrás da mão, com um passo da perna esquerda. Parte de onde ele estiver
PosesMagia.LANCA_DURACAO = 0.74
PosesMagia.LANCA = {
	q(0.085, { -- arma mais um pouco
		pitch = 5, yaw = 25, chestX = 7, chestY = 31, headX = -7, headY = -50, crouch = 0.17,
		legXR = 25, legXL = -29,
		armXL = 126, armYL = 50, armZL = 14, elbowL = 84,
		armXR = 74, armYR = -32, elbowR = 28,
	}),
	q(0.22, { -- solta com o braço esticado na frente
		pitch = -12, yaw = -6, chestX = -9, chestY = -10, headX = 14, headY = 14, crouch = 0.1,
		legXR = 4, legXL = 8, liftL = 0.14,
		armXL = 104, armYL = 2, armZL = 0, elbowL = 12, cotL = 10,
		armXR = 28, armYR = 2, armZR = 16, elbowR = 58, laminaX = 2, laminaY = -12,
	}),
	q(0.36, { -- o embalo leva a mão para baixo, do outro lado
		pitch = -19, yaw = -17, chestX = -15, chestY = -27, headX = 25, headY = 38, crouch = 0.19,
		legXR = -28, legXL = 30,
		armXL = 52, armYL = -40, armZL = 0, elbowL = 22, cotL = 10,
		armXR = -10, armYR = 0, armZR = 26, elbowR = 46, laminaX = -20, laminaY = -26,
	}),
	q(0.56, {
		pitch = -15, yaw = -17, chestX = -12, chestY = -24, headX = 20, headY = 35, crouch = 0.17,
		legXR = -27, legXL = 28,
		armXL = 34, armYL = -34, armZL = 2, elbowL = 34, cotL = 12,
		armXR = 6, armYR = 0, armZR = 20, elbowR = 56, laminaX = -6, laminaY = -14,
	}),
	q(1, {
		pitch = -5, yaw = -12, chestX = -4, chestY = -10, headX = 7, headY = 20, crouch = 0.07,
		legXR = -20, legXL = 20, legZL = 5,
		armXL = 34, armYL = -16, armZL = 10, elbowL = 62, cotL = 14,
		armXR = 34, armYR = 6, armZR = 11, elbowR = 72, laminaX = 30, laminaY = 8,
	}, true),
} :: Lista

return PosesMagia
