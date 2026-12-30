--!strict
-- PosesEscudo: o corpo de quem tem um escudo na mão esquerda. Só números; quem mistura é o Escudo (braço
-- esquerdo e o próprio escudo) e o Saque (o resto do corpo, no bloqueio).
-- Mesma convenção do PosesEspada. escudoX = topo inclinado para trás, escudoY = frente dele virada para a
-- esquerda (0 = para a frente do personagem), escudoZ = tombado.

type Pose = { [string]: number }

local PosesEscudo = {}

-- Em guarda: o escudo cobre o ombro e o lado esquerdo, com o olhar livre por cima dele
PosesEscudo.GUARDA = { armXL = 48, armYL = -24, armZL = 8, puxaL = 0, escudoX = 6, escudoY = 36, escudoZ = 4 } :: Pose
-- Andando e correndo em combate: mais baixo e mais para o lado, para as pernas passarem
PosesEscudo.ANDANDO = { armXL = 44, armYL = -22, armZL = 9, puxaL = 0, escudoX = 3, escudoY = 42, escudoZ = 2 } :: Pose
PosesEscudo.CORRENDO = { armXL = 34, armYL = -14, armZL = 12, puxaL = 0, escudoX = -4, escudoY = 62, escudoZ = -4 } :: Pose
-- Bloqueio: sobe na frente do corpo inteiro, do queixo aos joelhos
PosesEscudo.BLOQUEIO = { armXL = 96, armYL = -50, armZL = 0, puxaL = 0, escudoX = 5, escudoY = 2, escudoZ = 0 } :: Pose
-- Defesa quebrada: o escudo é jogado para fora e abre o corpo
PosesEscudo.ABERTO = { armXL = 88, armYL = 34, armZL = 34, puxaL = 0, escudoX = 24, escudoY = 74, escudoZ = 24 } :: Pose

-- O resto do corpo no bloqueio (entra no lugar do BLOQUEIO do PosesEspada e do PosesPunhos): ombro
-- esquerdo na frente, encolhido atrás do escudo, a espada recolhida no quadril com a ponta no adversário
PosesEscudo.BLOQUEIO_CIMA = {
	chestX = -7, chestY = -13, chestZ = 0, headZ = 0,
	armXR = 26, armYR = 2, armZR = 17,
	laminaX = 20, laminaY = 10,
} :: Pose
PosesEscudo.BLOQUEIO_CIMA_PUNHOS = {
	chestX = -8, chestY = -13, chestZ = 0, headZ = 0,
	armXR = 112, armYR = 34, armZR = 4, puxaR = -0.05,
} :: Pose
PosesEscudo.BLOQUEIO_BASE = {
	hop = 0.07, crouch = 0.17, pitch = -8, yaw = -13, roll = 0,
	legXR = -28, legXL = 25, legZR = 9, legZL = 7,
} :: Pose

return PosesEscudo
