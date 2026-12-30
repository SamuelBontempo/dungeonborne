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

-- Combo de uma mão, com os cortes comuns da esgrima: diagonal para baixo à esquerda, diagonal de volta para baixo à
-- direita, horizontal e de cima para baixo. Cada corte entra com um passo e o seguinte nasce de onde ele parou.
-- O braço esquerdo nunca vai ao cabo: protege o peito e faz o contrapeso.
PosesGolpe.Leve1 = {
	q(0.19, { -- arma ao lado da cabeça
		elbowR = 94, cotR = 30, elbowL = 72, cotL = 16,
		pitch = -4, yaw = -14, chestX = 2, chestY = -22, headX = 4, headY = 32, crouch = 0.08,
		legXL = 24, legXR = -24,
		armXL = 48, armYL = -16, armZL = 10,
		armXR = 126, armYR = -16, armZR = 14, laminaX = 98, laminaY = -36, laminaZ = -5,
	}),
	q(0.32, { -- lâmina na frente, perna direita passando
		elbowR = 18, cotR = 12, elbowL = 68, cotL = 16,
		pitch = -9, yaw = -4, chestX = -5, chestY = 0, headX = 12, headY = 3, crouch = 0.08,
		legXL = 4, legXR = 10, liftR = 0.16,
		armXL = 28, armYL = -8, armZL = 18,
		armXR = 86, armYR = 4, armZR = 6, laminaX = 30, laminaY = 2, laminaZ = -26,
	}),
	q(0.44, { -- termina baixo, à esquerda
		elbowR = 16, cotR = 10, elbowL = 45, cotL = 16,
		pitch = -11, yaw = 7, chestX = -7, chestY = 20, headX = 15, headY = -22, crouch = 0.15,
		legXL = -28, legXR = 28,
		armXL = 2, armYL = 0, armZL = 22,
		armXR = 50, armYR = 34, armZR = 0, laminaX = -18, laminaY = 50, laminaZ = -52,
	}),
	q(0.62, {
		elbowR = 34, cotR = 12, elbowL = 45, cotL = 16,
		pitch = -10, yaw = 8, chestX = -6, chestY = 23, headX = 14, headY = -25, crouch = 0.14,
		legXL = -27, legXR = 27,
		armXL = 2, armYL = 0, armZL = 20,
		armXR = 50, armYR = 42, armZR = 0, laminaX = -6, laminaY = 78, laminaZ = -50,
	}),
	q(1, {}),
}

PosesGolpe.Leve2 = {
	q(0.23, { -- sobe até o ombro esquerdo
		elbowR = 74, cotR = 24, elbowL = 45, cotL = 16,
		pitch = -8, yaw = 8, chestX = -5, chestY = 27, headX = 12, headY = -30, crouch = 0.14,
		legXL = -24, legXR = 25,
		armXL = 6, armYL = 0, armZL = 20,
		armXR = 108, armYR = 44, armZR = 0, laminaX = 72, laminaY = 66, laminaZ = 48,
	}),
	q(0.345, { -- perna esquerda passando
		elbowR = 18, cotR = 12, elbowL = 58, cotL = 16,
		pitch = -8, yaw = 0, chestX = -4, chestY = 3, headX = 10, headY = -2, crouch = 0.08,
		legXL = 9, legXR = 4, liftL = 0.16,
		armXL = 24, armYL = -6, armZL = 20,
		armXR = 84, armYR = 8, armZR = 4, laminaX = 24, laminaY = 4, laminaZ = 52,
	}),
	q(0.455, { -- termina baixo, à direita
		elbowR = 14, cotR = 10, elbowL = 74, cotL = 16,
		pitch = -8, yaw = -11, chestX = -2, chestY = -21, headX = 8, headY = 29, crouch = 0.14,
		legXL = 29, legXR = -27,
		armXL = 42, armYL = -14, armZL = 14,
		armXR = 42, armYR = -20, armZR = 14, laminaX = -22, laminaY = -50, laminaZ = 55,
	}),
	q(0.64, {
		elbowR = 34, cotR = 12, elbowL = 74, cotL = 16,
		pitch = -7, yaw = -12, chestX = -2, chestY = -24, headX = 8, headY = 32, crouch = 0.13,
		legXL = 28, legXR = -26,
		armXL = 44, armYL = -16, armZL = 13,
		armXR = 42, armYR = -28, armZR = 18, laminaX = -14, laminaY = -82, laminaZ = 65,
	}),
	q(1, {}),
}

PosesGolpe.Leve3 = {
	q(0.2, { -- arma na altura do peito, à direita, e o corpo se fecha
		elbowR = 70, cotR = 22, elbowL = 74, cotL = 16,
		pitch = -12, yaw = -14, chestX = -7, chestY = -30, headX = 17, headY = 40, crouch = 0.2,
		legXL = 27, legXR = -27,
		armXL = 48, armYL = -14, armZL = 12,
		armXR = 76, armYR = -40, armZR = 8, laminaX = 8, laminaY = -108, laminaZ = -88,
	}),
	q(0.32, { -- perna direita passando, o quadril puxa a lâmina deitada
		elbowR = 15, cotR = 12, elbowL = 54, cotL = 16,
		pitch = -11, yaw = -2, chestX = -4, chestY = 0, headX = 13, headY = 2, crouch = 0.1,
		legXL = 4, legXR = 12, liftR = 0.18,
		armXL = 22, armYL = -4, armZL = 22,
		armXR = 84, armYR = 0, armZR = 4, laminaX = 3, laminaY = -10, laminaZ = -88,
	}),
	q(0.43, { -- termina à esquerda, na mesma altura
		elbowR = 14, cotR = 10, elbowL = 35, cotL = 16,
		pitch = -8, yaw = 9, chestX = 3, chestY = 24, headX = 4, headY = -29, crouch = 0.09,
		legXL = -33, legXR = 33,
		armXL = -10, armYL = 0, armZL = 28,
		armXR = 78, armYR = 40, armZR = 0, laminaX = 0, laminaY = 78, laminaZ = -88,
	}),
	q(0.62, {
		elbowR = 34, cotR = 12, elbowL = 36, cotL = 16,
		pitch = -6, yaw = 10, chestX = 5, chestY = 27, headX = 1, headY = -32, crouch = 0.08,
		legXL = -31, legXR = 31,
		armXL = -6, armYL = 0, armZL = 25,
		armXR = 84, armYR = 44, armZR = 0, laminaX = 16, laminaY = 92, laminaZ = -80,
	}),
	q(1, {}),
}

PosesGolpe.Leve4 = {
	q(0.15, { -- a espada sobe da esquerda até o alto, sem parar
		elbowR = 60, cotR = 18, elbowL = 68, cotL = 16,
		pitch = 0, yaw = 4, chestX = 7, chestY = -6, headX = -4, headY = 2, crouch = 0.07,
		legXL = -26, legXR = 24,
		armXL = 52, armYL = -10, armZL = 10,
		armXR = 134, armYR = 14, armZR = 4, laminaX = 84, laminaY = 18, laminaZ = -20,
	}),
	q(0.28, { -- peso na perna de trás, braço no alto: segura um instante
		elbowR = 90, cotR = 26, elbowL = 54, cotL = 16,
		pitch = 4, yaw = -6, chestX = 9, chestY = -18, headX = -9, headY = 23, crouch = 0.1,
		legXL = -24, legXR = 22, liftL = 0.06,
		armXL = 72, armYL = -12, armZL = 8,
		armXR = 160, armYR = -4, armZR = 9, laminaX = 134, laminaY = -10, laminaZ = 0,
	}),
	q(0.375, { -- a perna esquerda entra e o braço desce inteiro
		elbowR = 30, cotR = 14, elbowL = 50, cotL = 16,
		pitch = -10, yaw = -5, chestX = -8, chestY = 0, headX = 16, headY = 4, crouch = 0.08,
		legXL = 14, legXR = 2, liftL = 0.2,
		armXL = 24, armYL = 0, armZL = 24,
		armXR = 102, armYR = 6, armZR = 4, laminaX = 44, laminaY = 0, laminaZ = -4,
	}),
	q(0.465, { -- o tronco cai por cima da lâmina
		elbowR = 12, cotR = 10, elbowL = 35, cotL = 16,
		pitch = -18, yaw = -8, chestX = -13, chestY = 18, headX = 26, headY = -9, crouch = 0.22,
		legXL = 38, legXR = -38,
		armXL = -22, armYL = 0, armZL = 27,
		armXR = 62, armYR = 16, armZR = 2, laminaX = -9, laminaY = 12, laminaZ = -14,
	}),
	q(0.66, {
		elbowR = 20, cotR = 10, elbowL = 36, cotL = 16,
		pitch = -16, yaw = -9, chestX = -12, chestY = 18, headX = 24, headY = -8, crouch = 0.2,
		legXL = 35, legXR = -35,
		armXL = -18, armYL = 0, armZL = 24,
		armXR = 57, armYR = 17, armZR = 2, laminaX = -11, laminaY = 15, laminaZ = -14,
	}),
	q(1, {}),
}

-- A espera pela queda é logo depois do primeiro quadro; o corpo continua se abrindo durante ela (Golpe)
PosesGolpe.Aereo = {
	q(0.15, { -- os dois ombros abrem, a espada sobe por cima da cabeça
		elbowR = 90, cotR = 26, elbowL = 40, cotL = 16,
		pitch = 5, yaw = -6, chestX = 9, chestY = -18, headX = -14, headY = 20, crouch = 0,
		legXL = -34, legXR = 50, liftR = 0.45, liftL = 0.12,
		armXR = 158, armYR = -4, armZR = 9, armXL = 104, armYL = -10, armZL = 12,
		laminaX = 122, laminaY = -12,
	}),
	q(0.24, { -- o corpo dobra na frente dela
		elbowR = 30, cotR = 14, elbowL = 45, cotL = 16,
		pitch = -12, yaw = 0, chestX = -10, chestY = 0, headX = 16, headY = 0, crouch = 0.06,
		legXL = -36, legXR = 44, liftR = 0.2,
		armXR = 108, armYR = 6, armZR = 4, armXL = 30, armYL = 0, armZL = 24,
		laminaX = 46, laminaY = 0,
	}),
	q(0.33, { -- toca o chão e a lâmina chega junto
		elbowR = 12, cotR = 10, elbowL = 30, cotL = 16,
		pitch = -22, yaw = 5, chestX = -15, chestY = 15, headX = 30, headY = -16, crouch = 0.24,
		legXL = -42, legXR = 42,
		armXR = 66, armYR = 14, armZR = 2, armXL = -34, armYL = 0, armZL = 32,
		laminaX = -3, laminaY = 12,
	}),
	q(0.55, { -- fica embaixo, absorvendo a queda: é aqui que errar custa caro
		elbowR = 22, cotR = 10, elbowL = 36, cotL = 16,
		pitch = -20, yaw = 6, chestX = -14, chestY = 17, headX = 28, headY = -18, crouch = 0.25,
		legXL = -40, legXR = 40,
		armXR = 60, armYR = 16, armZR = 2, armXL = -26, armYL = 0, armZL = 28,
		laminaX = -6, laminaY = 14,
	}),
	q(1, {}),
}

PosesGolpe.Estocada = {
	q(0.12, { -- já no embalo do passo: a mão recua até a cintura, a ponta fica no alvo
		elbowR = 95, cotR = 10, elbowL = 45, cotL = 16,
		pitch = -13, yaw = -8, chestX = -4, chestY = -16, headX = 16, headY = 22, crouch = 0.14,
		legXL = 34, legXR = -32,
		armXR = 12, armYR = 0, armZR = 38, armXL = 66, armYL = -8, armZL = 8,
		laminaX = 5, laminaY = -13, laminaZ = -90,
	}),
	q(0.25, { -- braço, ombro e perna direita vão juntos
		elbowR = 16, cotR = 8, elbowL = 40, cotL = 16,
		pitch = -19, yaw = 7, chestX = -8, chestY = 25, headX = 24, headY = -26, crouch = 0.12,
		legXL = -42, legXR = 42, liftR = 0.06,
		armXR = 95, armYR = -20, armZR = 0, armXL = -26, armYL = 0, armZL = 24,
		laminaX = 2, laminaY = 2, laminaZ = -90,
	}),
	q(0.42, { -- esticado, deslizando no fundo do passo
		elbowR = 6, cotR = 8, elbowL = 40, cotL = 16,
		pitch = -21, yaw = 9, chestX = -9, chestY = 29, headX = 26, headY = -32, crouch = 0.2,
		legXL = -46, legXR = 44,
		armXR = 96, armYR = -24, armZR = 0, armXL = -36, armYL = 0, armZL = 22,
		laminaX = 0, laminaY = 1, laminaZ = -90,
	}),
	q(0.62, { -- puxa a lâmina de volta
		elbowR = 64, cotR = 12, elbowL = 52, cotL = 16,
		pitch = -12, yaw = 0, chestX = -5, chestY = 6, headX = 15, headY = -4, crouch = 0.15,
		legXL = -20, legXR = 22,
		armXR = 52, armYR = -4, armZR = 10, armXL = 6, armYL = -8, armZL = 18,
		laminaX = 12, laminaY = 4, laminaZ = -60,
	}),
	q(1, {}),
}

-- Um movimento só: o passo já está levando o corpo e a espada corta por cima do espaço que se
-- abre. Os pés deslizam; não há segundo salto
PosesGolpe.Recuo = {
	q(0.14, { -- o braço abre para a direita enquanto o corpo sai
		elbowR = 58, cotR = 16, elbowL = 64, cotL = 16,
		pitch = -3, yaw = -10, chestX = -5, chestY = -20, headX = 8, headY = 28, crouch = 0.05, hop = 0.14,
		legXL = 34, legXR = -36,
		armXR = 82, armYR = -26, armZR = 6, armXL = 40, armYL = -8, armZL = 18,
		laminaX = 6, laminaY = -52, laminaZ = -78,
	}),
	q(0.23, { -- lâmina esticada na direção do alvo, tronco por cima da perna da frente
		elbowR = 13, cotR = 10, elbowL = 50, cotL = 16,
		pitch = -11, yaw = 0, chestX = -9, chestY = 3, headX = 18, headY = -2, crouch = 0.09, hop = 0.06,
		legXL = 40, legXR = -38,
		armXR = 90, armYR = 2, armZR = 2, armXL = 12, armYL = 0, armZL = 30,
		laminaX = 0, laminaY = 6, laminaZ = -80,
	}),
	q(0.35, { -- fim do arco, ainda deslizando na perna de trás
		elbowR = 15, cotR = 10, elbowL = 36, cotL = 16,
		pitch = -13, yaw = 6, chestX = -8, chestY = 24, headX = 19, headY = -28, crouch = 0.17,
		legXL = 38, legXR = -36, legZR = 9,
		armXR = 76, armYR = 38, armZR = 0, armXL = -8, armYL = 0, armZL = 36,
		laminaX = -3, laminaY = 74, laminaZ = -84,
	}),
	q(0.54, { -- o deslize acaba e a espada já volta para a frente
		elbowR = 46, cotR = 12, elbowL = 52, cotL = 16,
		pitch = -12, yaw = -2, chestX = -6, chestY = 12, headX = 16, headY = -10, crouch = 0.17,
		legXL = 30, legXR = -31, legZR = 9,
		armXR = 56, armYR = 28, armZR = 4, armXL = 18, armYL = -8, armZL = 28,
		laminaX = 14, laminaY = 48, laminaZ = -46,
	}),
	q(1, {}),
}

-- Golpe reservado para uma habilidade futura.
-- A volta em si é o "giro" do Golpe: aqui o corpo está sempre visto de frente para si mesmo
PosesGolpe.Giro = {
	q(0.14, { -- abre a espada para a direita e agacha
		elbowR = 58, cotR = 16, elbowL = 60, cotL = 16,
		pitch = -6, yaw = -10, chestX = -4, chestY = -30, headX = 8, headY = 20, crouch = 0.17,
		legXL = 18, legXR = -20,
		armXR = 84, armYR = -40, armZR = 4, armXL = 52, armYL = -10, armZL = 14,
		laminaX = -2, laminaY = -112, laminaZ = -90,
	}),
	q(0.34, { -- no meio da volta, na ponta do pé
		elbowR = 30, cotR = 12, elbowL = 50, cotL = 16,
		pitch = -5, yaw = 0, chestX = -3, chestY = -8, headX = 6, headY = 26, crouch = 0.04, hop = 0.12,
		legXL = 12, legXR = -14, liftR = 0.26, legZR = 12,
		armXR = 88, armYR = -44, armZR = 0, armXL = 30, armYL = 10, armZL = 40,
		laminaX = 2, laminaY = -78, laminaZ = -90,
	}),
	q(0.55, { -- fecha a volta e trava as pernas
		elbowR = 12, cotR = 10, elbowL = 36, cotL = 16,
		pitch = -12, yaw = 4, chestX = -6, chestY = 18, headX = 15, headY = -16, crouch = 0.17,
		legXL = -30, legXR = 32,
		armXR = 84, armYR = -4, armZR = 0, armXL = -10, armYL = 0, armZL = 34,
		laminaX = -6, laminaY = 10, laminaZ = -90,
	}),
	q(0.7, {
		elbowR = 20, cotR = 10, elbowL = 36, cotL = 16,
		pitch = -11, yaw = 8, chestX = -6, chestY = 28, headX = 15, headY = -30, crouch = 0.17,
		legXL = -30, legXR = 32,
		armXR = 74, armYR = 30, armZR = 0, armXL = -18, armYL = 0, armZL = 28,
		laminaX = -10, laminaY = 62, laminaZ = -80,
	}),
	q(1, {}),
}

PosesGolpe.Corrida = {
	q(0.12, { -- a espada já vem atrás: só torce o tronco
		elbowR = 32, cotR = 14, elbowL = 68, cotL = 16,
		pitch = -15, yaw = -14, chestX = -8, chestY = -36, headX = 20, headY = 46, crouch = 0.1,
		legXL = 40, legXR = -38,
		armXR = 14, armYR = -30, armZR = 26, armXL = 60, armYL = -10, armZL = 10,
		laminaX = -14, laminaY = -128, laminaZ = 85,
	}),
	q(0.25, { -- varre subindo, perna direita passando
		elbowR = 18, cotR = 12, elbowL = 50, cotL = 16,
		pitch = -17, yaw = 0, chestX = -7, chestY = 2, headX = 21, headY = 0, crouch = 0.05,
		legXL = 2, legXR = 14, liftR = 0.28,
		armXR = 72, armYR = 0, armZR = 6, armXL = 20, armYL = 0, armZL = 30,
		laminaX = 2, laminaY = -14, laminaZ = 86,
	}),
	q(0.37, { -- abre tudo para a esquerda, deslizando
		elbowR = 14, cotR = 10, elbowL = 34, cotL = 16,
		pitch = -17, yaw = 12, chestX = -4, chestY = 34, headX = 18, headY = -42, crouch = 0.16,
		legXL = -46, legXR = 46,
		armXR = 104, armYR = 44, armZR = 0, armXL = -30, armYL = 0, armZL = 34,
		laminaX = 28, laminaY = 84, laminaZ = 82,
	}),
	q(0.58, {
		elbowR = 34, cotR = 12, elbowL = 36, cotL = 16,
		pitch = -13, yaw = 12, chestX = -4, chestY = 38, headX = 15, headY = -44, crouch = 0.22,
		legXL = -42, legXR = 44,
		armXR = 94, armYR = 48, armZR = 0, armXL = -26, armYL = 0, armZL = 30,
		laminaX = 22, laminaY = 102, laminaZ = 80,
	}),
	q(1, {}),
}

PosesGolpe.Pesado = {
	q(0.2, { -- torce para a direita; a mão esquerda aponta para o alvo
		elbowR = 76, cotR = 22, elbowL = 30, cotL = 16,
		pitch = -5, yaw = -20, chestX = -2, chestY = -34, headX = 7, headY = 47, crouch = 0.16,
		legXL = 30, legXR = -26,
		armXR = 96, armYR = -34, armZR = 6, armXL = 74, armYL = -4, armZL = 4,
		laminaX = 44, laminaY = -112, laminaZ = -70,
	}),
	q(0.37, { -- segura o peso um instante, ainda carregando
		elbowR = 86, cotR = 26, elbowL = 24, cotL = 16,
		pitch = -3, yaw = -23, chestX = 1, chestY = -40, headX = 3, headY = 55, crouch = 0.2,
		legXL = 32, legXR = -28,
		armXR = 102, armYR = -40, armZR = 8, armXL = 80, armYL = -4, armZL = 4,
		laminaX = 38, laminaY = -140, laminaZ = -78,
	}),
	q(0.46, { -- o quadril puxa, o braço esquerdo abre e a espada vem inteira
		elbowR = 22, cotR = 12, elbowL = 45, cotL = 16,
		pitch = -14, yaw = -2, chestX = -7, chestY = -4, headX = 18, headY = 6, crouch = 0.1,
		legXL = 6, legXR = 14, liftR = 0.2,
		armXR = 88, armYR = 2, armZR = 2, armXL = 34, armYL = 14, armZL = 26,
		laminaX = 6, laminaY = -16, laminaZ = -73,
	}),
	q(0.55, { -- fim do arco, bem aberto
		elbowR = 10, cotR = 10, elbowL = 34, cotL = 16,
		pitch = -16, yaw = 13, chestX = -9, chestY = 34, headX = 21, headY = -41, crouch = 0.21,
		legXL = -40, legXR = 40,
		armXR = 76, armYR = 46, armZR = 0, armXL = -22, armYL = 0, armZL = 34,
		laminaX = -8, laminaY = 92, laminaZ = -84,
	}),
	q(0.74, {
		elbowR = 24, cotR = 10, elbowL = 36, cotL = 16,
		pitch = -14, yaw = 14, chestX = -8, chestY = 37, headX = 19, headY = -44, crouch = 0.2,
		legXL = -38, legXR = 38,
		armXR = 72, armYR = 51, armZR = 0, armXL = -20, armYL = 0, armZL = 30,
		laminaX = -12, laminaY = 108, laminaZ = -90,
	}),
	q(1, {}),
}

PosesGolpe.PesadoCorrida = {
	q(0.1, { -- a espada que vinha atrás sobe por cima do ombro, sem parar de correr
		elbowR = 60, cotR = 18, elbowL = 70, cotL = 16,
		pitch = -12, yaw = -12, chestX = -4, chestY = -18, headX = 15, headY = 28, crouch = 0.08,
		legXL = 36, legXR = -36,
		armXR = 76, armYR = -14, armZR = 28, armXL = 56, armYL = -10, armZL = 10,
		laminaX = 168, laminaY = 4,
	}),
	q(0.27, { -- última passada: rente ao chão, braço no alto
		elbowR = 90, cotR = 26, elbowL = 45, cotL = 16,
		pitch = -2, yaw = -14, chestX = 8, chestY = -22, headX = -4, headY = 33, crouch = 0.02, hop = 0.26,
		legXL = 40, legXR = -36, liftL = 0.16, liftR = 0.1,
		armXR = 156, armYR = -4, armZR = 9, armXL = 72, armYL = -8, armZL = 8,
		laminaX = 128, laminaY = -8,
	}),
	q(0.42, { -- perna direita entra e a lâmina desce
		elbowR = 30, cotR = 14, elbowL = 50, cotL = 16,
		pitch = -13, yaw = -2, chestX = -9, chestY = 0, headX = 20, headY = 2, crouch = 0.08, hop = 0.08,
		legXL = 0, legXR = 22, liftR = 0.18,
		armXR = 104, armYR = 8, armZR = 3, armXL = 18, armYL = 0, armZL = 28,
		laminaX = 42, laminaY = 2,
	}),
	q(0.52, { -- afunda no golpe, braço esquerdo jogado para trás
		elbowR = 10, cotR = 10, elbowL = 30, cotL = 16,
		pitch = -21, yaw = 5, chestX = -14, chestY = 16, headX = 30, headY = -18, crouch = 0.23, hop = 0.04,
		legXL = -44, legXR = 44,
		armXR = 66, armYR = 14, armZR = 2, armXL = -32, armYL = 0, armZL = 30,
		laminaX = -4, laminaY = 12,
	}),
	q(0.74, {
		elbowR = 20, cotR = 10, elbowL = 34, cotL = 16,
		pitch = -18, yaw = 6, chestX = -13, chestY = 18, headX = 28, headY = -20, crouch = 0.22, hop = 0.04,
		legXL = -42, legXR = 42,
		armXR = 60, armYR = 16, armZR = 2, armXL = -28, armYL = 0, armZL = 28,
		laminaX = -7, laminaY = 15,
	}),
	q(1, {}),
}

PosesGolpe.Quebrada = {
	q(0.1, { -- os braços são jogados para cima e para fora
		elbowR = 36, cotR = 16, elbowL = 32, cotL = 16,
		pitch = 10, yaw = -10, chestX = 14, chestY = -14, headX = -12, headY = 16, crouch = 0.03, hop = 0.05,
		legXL = 32, legXR = -30, liftL = 0.1,
		armXR = 118, armYR = -40, armZR = 16, armXL = 104, armYL = 40, armZL = 16,
		laminaX = 66, laminaY = -74,
	}),
	q(0.32, { -- procura o equilíbrio na perna de trás
		elbowR = 54, cotR = 16, elbowL = 46, cotL = 16,
		pitch = 7, yaw = -14, chestX = 9, chestY = -18, headX = -4, headY = 22, crouch = 0.14,
		legXL = 26, legXR = -36,
		armXR = 84, armYR = -40, armZR = 26, armXL = 66, armYL = 30, armZL = 34,
		laminaX = 30, laminaY = -84,
	}),
	q(0.62, { -- curvado, espada baixa
		elbowR = 38, cotR = 12, elbowL = 42, cotL = 16,
		pitch = -14, yaw = -8, chestX = -13, chestY = -8, headX = 12, headY = 8, crouch = 0.2,
		legXL = 26, legXR = -28,
		armXR = 26, armYR = 0, armZR = 16, armXL = 20, armYL = 0, armZL = 18,
		laminaX = -20, laminaY = -16,
	}),
	q(1, {}),
}

-- Levou um golpe: o ombro atingido é jogado para trás, a espada sai da linha e o pé de trás segura o corpo.
-- O tranco na direção do golpe é do Reacao, que soma por cima
PosesGolpe.TrancoR = {
	q(0.22, {
		elbowR = 60, cotR = 14, elbowL = 50, cotL = 16,
		pitch = 3, yaw = -10, chestX = 5, chestY = -20, headX = 6, headY = 14, headZ = -6, crouch = 0.1,
		legXL = 20, legXR = -26, liftL = 0.05,
		armXR = 46, armYR = -26, armZR = 24, armXL = 44, armYL = 10, armZL = 26,
		laminaX = -6, laminaY = -58,
	}),
	q(0.55, {
		elbowR = 62, cotR = 14, elbowL = 60, cotL = 16,
		pitch = -6, yaw = -8, chestX = -7, chestY = -12, headX = 8, headY = 10, headZ = -2, crouch = 0.16,
		legXL = 22, legXR = -26,
		armXR = 40, armYR = -10, armZR = 16, armXL = 32, armYL = 0, armZL = 20,
		laminaX = -4, laminaY = -34,
	}),
	q(1, {}),
}

PosesGolpe.TrancoL = {
	q(0.22, {
		elbowR = 56, cotR = 14, elbowL = 46, cotL = 16,
		pitch = 2, yaw = 6, chestX = 3, chestY = 20, headX = 8, headY = -16, headZ = 6, crouch = 0.11,
		legXL = 16, legXR = -28, liftL = 0.05,
		armXR = 58, armYR = 26, armZR = 6, armXL = 8, armYL = 0, armZL = 34,
		laminaX = -10, laminaY = 46,
	}),
	q(0.55, {
		elbowR = 62, cotR = 14, elbowL = 56, cotL = 16,
		pitch = -7, yaw = 2, chestX = -8, chestY = 10, headX = 10, headY = -8, headZ = 2, crouch = 0.16,
		legXL = 20, legXR = -26,
		armXR = 48, armYR = 14, armZR = 6, armXL = 18, armYL = 0, armZL = 24,
		laminaX = -2, laminaY = 24,
	}),
	q(1, {}),
}

return PosesGolpe
