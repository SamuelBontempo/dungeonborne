--!strict
-- PosesMagia: quadros de quem lança magia. Só números; quem toca é o Conjuro. Mesma convenção do PosesEspada.
-- Um grupo por forma de magia (campo "forma" em Magias): MIRA (segurando), CONJURA (a magia nasce), LANCA (depois de soltar).
-- A magia sai sempre da mão esquerda: a direita fica com a arma, e o escudo vai para as costas enquanto isso.
-- laminaX e laminaY dizem para onde a espada aponta, se houver uma em punho.

type Pose = { [string]: number }
export type Lista = { { t: number, pose: Pose, para: boolean? } }

export type Grupo = { MIRA: Pose, CONJURA: Lista, LANCA: Lista, LANCA_DURACAO: number, inclina: number }

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Magias = require(ReplicatedStorage:WaitForChild("Magias")) :: any

local PosesMagia = {}

--------------------------------------------------------------------------------
-- BOLA
--------------------------------------------------------------------------------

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

local function mudar(de: Pose, t: number, mudancas: Pose, para: boolean?): { t: number, pose: Pose, para: boolean? }
	local pose = table.clone(de)
	for campo, valor in mudancas do
		pose[campo] = valor
	end
	return { t = t, pose = pose, para = para }
end

local function q(t: number, mudancas: Pose, para: boolean?)
	return mudar(MIRA, t, mudancas, para)
end

-- O fogo nasce entre as mãos, na frente do corpo, e a esquerda o leva para trás e para cima
local CONJURA = {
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
local LANCA = {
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

-- "inclina" = quanto o corpo acompanha a mira para cima e para baixo
PosesMagia.bola = { MIRA = MIRA, CONJURA = CONJURA, LANCA = LANCA, LANCA_DURACAO = 0.74, inclina = 1 } :: Grupo

--------------------------------------------------------------------------------
-- PILAR
--------------------------------------------------------------------------------

-- Mirando: um joelho quase no chão, a mão com o fogo erguida ao lado da cabeça, o olhar no alvo
local ESPERA: Pose = {
	x = 0, hop = 0, crouch = 0.33, plan = 0, bodyY = 0,
	pitch = -8, yaw = 14, roll = 0,
	chestX = -6, chestY = 16, chestZ = 0,
	headX = 12, headY = -26, headZ = 0,
	legXR = 18, legXL = -30, legZR = 5, legZL = 6, liftR = 0, liftL = 0, footR = 0, footL = 0,
	armXL = 100, armYL = 22, armZL = 16, elbowL = 82, cotL = 24, puxaL = 0,
	armXR = 30, armYR = 0, armZR = 14, elbowR = 58, cotR = 20, puxaR = 0,
	laminaX = 2, laminaY = -26,
}

local function p(t: number, mudancas: Pose, para: boolean?)
	return mudar(ESPERA, t, mudancas, para)
end

-- Desce enquanto o fogo se junta na mão
local DESCE = {
	p(0, {
		crouch = 0.16, pitch = -6, yaw = 2, chestX = -10, chestY = -8, headX = 10, headY = 6,
		legXR = 14, legXL = -18,
		armXL = 48, armYL = -20, armZL = 6, elbowL = 86, armXR = 34, elbowR = 70, laminaX = 14, laminaY = 6,
	}),
	p(0.4, {
		crouch = 0.27, pitch = -9, yaw = 8, chestX = -10, chestY = 4, headX = 13, headY = -12,
		legXR = 20, legXL = -25,
		armXL = 66, armYL = 2, armZL = 10, elbowL = 94, armXR = 32, elbowR = 64, laminaX = 4, laminaY = -8,
	}),
	p(1, {}, true),
} :: Lista

-- A mão bate no chão e fica ali enquanto o círculo gira; quando o fogo sai, o corpo se ergue com ele
local CHAO: Pose = {
	crouch = 0.42, pitch = -30, yaw = -10, chestX = -30, chestY = -20, chestZ = 0,
	headX = 48, headY = 24, legXR = 6, legXL = -30,
	armXL = 52, armYL = 0, armZL = 6, elbowL = 8, cotL = 14,
	armXR = 4, armZR = 24, elbowR = 62, laminaX = 0, laminaY = -34,
}
local function chao(mudancas: Pose): Pose
	local pose = table.clone(CHAO)
	for campo, valor in mudancas do
		pose[campo] = valor
	end
	return pose
end

local BATE, SOBE = Magias.SOLTA, 0
for _, magia in Magias.LISTA do
	if magia.forma == "pilar" then
		SOBE = BATE + magia.brota -- quando o fogo sai
	end
end
local FIM = SOBE + 0.62
local ESMAGA = {
	p(0.06 / FIM, { -- a mão sobe mais um pouco
		crouch = 0.35, pitch = -3, chestX = 2, chestY = 22, headX = 4, headY = -32, armXL = 122, armYL = 26, elbowL = 74,
	}),
	p(BATE / FIM, CHAO, true),
	p((BATE + 0.12) / FIM, chao({ crouch = 0.445, chestX = -33, headX = 48, elbowL = 18 })),
	p((BATE + 0.32) / FIM, CHAO, true),
	p((SOBE - 0.22) / FIM, chao({ crouch = 0.445, chestX = -33, chestY = -24, headX = 52, elbowL = 17 }), true), -- junta força
	p((SOBE + 0.1) / FIM, { -- o fogo sai, e a mão puxa ele para cima
		crouch = 0.3, pitch = -4, yaw = 2, chestX = 6, chestY = 8, headX = 12, headY = -8,
		legXR = 22, legXL = -27, armXL = 112, armYL = 8, armZL = 14, elbowL = 34, cotL = 14,
		armXR = 16, armZR = 24, elbowR = 50, laminaX = 0, laminaY = -26,
	}),
	p((SOBE + 0.3) / FIM, {
		crouch = 0.12, pitch = -1, yaw = 4, chestX = 4, chestY = 6, headX = 8, headY = -8,
		legXR = 16, legXL = -20, armXL = 98, armYL = 8, armZL = 14, elbowL = 48, cotL = 14,
		armXR = 24, armZR = 16, elbowR = 60, laminaX = 8, laminaY = -8,
	}),
	p(1, {
		crouch = 0.06, pitch = -2, yaw = 0, chestX = -2, chestY = 0, headX = 4, headY = 0,
		legXR = 9, legXL = -9, armXL = 40, armYL = -8, armZL = 10, elbowL = 60, cotL = 14,
		armXR = 34, armYR = 6, armZR = 11, elbowR = 70, laminaX = 30, laminaY = 8,
	}, true),
} :: Lista

PosesMagia.pilar = { MIRA = ESPERA, CONJURA = DESCE, LANCA = ESMAGA, LANCA_DURACAO = FIM, inclina = 0 } :: Grupo

return PosesMagia
