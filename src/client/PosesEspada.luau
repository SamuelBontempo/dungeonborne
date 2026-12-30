--!strict
-- PosesEspada: poses do personagem com a espada na mão. Só números; quem mistura é o Saque.
-- Mesma convenção das poses do Animacoes (graus e studs). A lâmina é medida no espaço do
-- personagem: laminaX = ponta para cima, laminaY = ponta para a esquerda.

type Pose = { [string]: number }
type Lista = { { t: number, pose: Pose } }

local PosesEspada = {}

-- Em guarda: perna esquerda na frente, corpo de perfil, olhar e ponta da espada no adversário
local GUARDA: Pose = {
	x = 0, hop = 0, crouch = 0.05, plan = 0, bodyY = 0,
	pitch = -5, yaw = -14, roll = 0,
	chestX = -3, chestY = -10, chestZ = 0,
	headX = 6, headY = 22, headZ = 0,
	legXR = -20, legXL = 20, legZR = 7, legZL = 5, liftR = 0, liftL = 0, footR = 0, footL = 0,
	armXR = 38, armYR = 10, armZR = 10,
	armXL = 42, armYL = -22, armZL = 14,
	elbowR = 78, cotR = 14, elbowL = 82, cotL = 16, -- cotovelos
	laminaX = 42, laminaY = 14,
	puxaR = 0, puxaL = 0, -- braço recuado pelo ombro: só o combate desarmado usa (PosesPunhos)
}
PosesEspada.GUARDA = GUARDA

-- Bloqueio: lâmina deitada na frente do peito, mão esquerda apoiando por trás dela
PosesEspada.BLOQUEIO_CIMA = {
	chestX = -4, chestY = -2, chestZ = 0, headZ = 0,
	armXR = 84, armYR = 18, armZR = 0,
	armXL = 90, armYL = -20, armZL = 0,
	elbowR = 58, cotR = 24, elbowL = 52, cotL = 20,
	laminaX = 12, laminaY = 66,
} :: Pose
-- Só parado: andando, as pernas continuam no passo
PosesEspada.BLOQUEIO_BASE = {
	hop = 0, crouch = 0.12, pitch = -7, yaw = -6, roll = 0,
	legXR = -27, legXL = 25, legZR = 9, legZL = 7,
} :: Pose

-- Pose da guarda trocando só os campos citados
local function guardaCom(mudancas: Pose): Pose
	local pose = table.clone(GUARDA)
	for campo, valor in mudancas do
		pose[campo] = valor
	end
	return pose
end

PosesEspada.PASSO_TRAS = {
	{ t = 0, pose = guardaCom({ crouch = 0.12, pitch = -9 }) },
	{ t = 0.2, pose = guardaCom({ -- a perna da frente empurra, a de trás busca o chão
		hop = 0.3, crouch = 0, pitch = 5, chestX = -7, headX = 4,
		legXL = 36, legXR = -40, liftR = 0.12, legZR = 6, legZL = 4,
		armXR = 60, armYR = 8, elbowR = 52, armXL = 72, armYL = -12, armZL = 8, elbowL = 36, laminaX = 26, laminaY = 8,
	}) },
	{ t = 0.46, pose = guardaCom({ -- no ar, recolhendo a perna da frente
		hop = 0.34, crouch = 0.02, pitch = 2, chestX = -7, headX = 6,
		legXL = 14, legXR = -26, liftL = 0.3,
		armXR = 54, elbowR = 60, armXL = 58, armZL = 18, elbowL = 48, laminaX = 32, laminaY = 11,
	}) },
	{ t = 0.72, pose = guardaCom({ -- aterrissa na perna de trás e afunda
		crouch = 0.2, pitch = -15, chestX = -6, headX = 17,
		legXL = 24, legXR = -33, legZR = 10, legZL = 7,
		armXR = 28, armZR = 16, armXL = 24, armZL = 34, armYL = -10, elbowL = 52, laminaX = 30, laminaY = 16,
	}) },
	{ t = 1, pose = GUARDA },
} :: Lista

PosesEspada.PASSO_FRENTE = {
	{ t = 0, pose = guardaCom({ crouch = 0.15, pitch = -13, headX = 14 }) },
	{ t = 0.2, pose = guardaCom({ -- perna de trás empurra, a da frente é lançada
		hop = 0.16, crouch = 0.02, pitch = -17, chestX = -6, headX = 19, chestY = -16, headY = 27,
		legXL = 42, legXR = -44, liftL = 0.28,
		armXR = 8, armYR = 0, armZR = 16, elbowR = 84, armXL = 58, armYL = -14, armZL = 10, elbowL = 56, laminaX = 12, laminaY = 6,
	}) },
	{ t = 0.46, pose = guardaCom({ -- desliza baixo e comprido
		hop = 0.1, crouch = 0.05, pitch = -16, chestX = -6, headX = 18, chestY = -14, headY = 26,
		legXL = 46, legXR = -42, liftL = 0.12,
		armXR = 12, armYR = 2, armZR = 15, elbowR = 82, armXL = 48, armYL = -14, armZL = 16, laminaX = 16, laminaY = 8,
	}) },
	{ t = 0.72, pose = guardaCom({ -- planta o pé da frente e a espada volta a subir
		crouch = 0.19, pitch = -13, chestX = -5, headX = 15,
		legXL = 32, legXR = -26, liftR = 0.05,
		armXR = 34, armXL = 26, armZL = 28, laminaX = 34, laminaY = 12,
	}) },
	{ t = 1, pose = GUARDA },
} :: Lista

-- s = 1 para a direita, -1 para a esquerda. "Guia" é a perna do lado para onde vai
local function passoLado(s: number): Lista
	local guia, outra = if s == 1 then "R" else "L", if s == 1 then "L" else "R"
	return {
		{ t = 0, pose = guardaCom({ crouch = 0.14, roll = -4 * s, headZ = 3 * s }) },
		{ t = 0.2, pose = guardaCom({ -- a perna de fora empurra, a guia abre
			hop = 0.24, crouch = 0.02, roll = -13 * s, chestZ = 4 * s, headZ = 8 * s,
			legXR = -9, legXL = 9, ["legZ" .. outra] = 34, ["legZ" .. guia] = 20, ["lift" .. guia] = 0.3,
			armXR = 46, armZR = 14, armXL = 40, armZL = 26, laminaX = 36, laminaY = 14 + 12 * s,
		}) },
		{ t = 0.46, pose = guardaCom({ -- as pernas se juntam no ar
			hop = 0.26, crouch = 0.04, roll = -6 * s, chestZ = 3 * s, headZ = 3 * s,
			legXR = -12, legXL = 12, ["legZ" .. outra] = 6, ["legZ" .. guia] = 14, ["lift" .. outra] = 0.22,
			armXR = 44, armZR = 13, armXL = 38, armZL = 24, laminaX = 38, laminaY = 14 + 9 * s,
		}) },
		{ t = 0.72, pose = guardaCom({ -- a guia segura o peso e o tronco passa um pouco do ponto
			crouch = 0.2, pitch = -10, headX = 11, roll = 6 * s, chestZ = -2 * s, headZ = -4 * s,
			legXR = -17, legXL = 17, ["legZ" .. outra] = 6, ["legZ" .. guia] = 22,
			armXR = 34, armZR = 14, armXL = 32, armZL = 26, laminaX = 36, laminaY = 14 - 7 * s,
		}) },
		{ t = 1, pose = GUARDA },
	}
end
PosesEspada.PASSO_DIREITA = passoLado(1)
PosesEspada.PASSO_ESQUERDA = passoLado(-1)

return PosesEspada
