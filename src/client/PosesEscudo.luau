--!strict
-- PosesEscudo: o corpo de quem luta com espada e escudo, ou só com o escudo. Só números; quem mistura é o Escudo (braço esquerdo e o
-- próprio escudo), o Saque (o resto do corpo) e o Golpe (os quadros dos golpes).
-- Mesma convenção do PosesEspada. escudoX = topo inclinado para trás, escudoY = frente dele virada para a
-- esquerda (0 = para a frente do personagem), escudoZ = tombado.
-- O estilo: ombro esquerdo na frente, o corpo atrás do escudo e a espada armada na cintura, com a ponta no adversário.

local PosesEspada = require(script.Parent:WaitForChild("PosesEspada")) :: any
local PosesPunhos = require(script.Parent:WaitForChild("PosesPunhos")) :: any

type Pose = { [string]: number }
export type Lista = { { t: number, pose: Pose } }

local PosesEscudo = {}

--------------------------------------------------------------------------------
-- BRAÇO E ESCUDO
--------------------------------------------------------------------------------

-- Mão esquerda nas costas, na borda do escudo: é daqui que ele sai e para cá que volta
PosesEscudo.PEGAR = { armXL = -40, armYL = 0, armZL = 27, puxaL = 0, elbowL = 52, cotL = 10, escudoX = 0, escudoY = 150, escudoZ = 14 } :: Pose
-- Em guarda: o escudo cobre o peito e o lado esquerdo, com o olhar livre por cima dele
PosesEscudo.GUARDA = { armXL = 62, armYL = -34, armZL = 5, puxaL = 0, elbowL = 78, cotL = 10, escudoX = 7, escudoY = 20, escudoZ = 3 } :: Pose
-- Andando: mais baixo e um pouco para o lado, para as pernas passarem. DE_LADO é correndo de lado ou de costas
PosesEscudo.ANDANDO = { armXL = 52, armYL = -28, armZL = 7, puxaL = 0, elbowL = 76, cotL = 10, escudoX = 5, escudoY = 28, escudoZ = 2 } :: Pose
PosesEscudo.DE_LADO = { armXL = 50, armYL = -24, armZL = 9, puxaL = 0, elbowL = 78, cotL = 10, escudoX = 4, escudoY = 34, escudoZ = 0 } :: Pose
-- Correndo para a frente: investida, o corpo inteiro atrás dele
PosesEscudo.INVESTIDA = { armXL = 90, armYL = -40, armZL = 0, puxaL = 0, elbowL = 72, cotL = 10, escudoX = 10, escudoY = 4, escudoZ = 0 } :: Pose
-- Bloqueio: sobe na frente do corpo inteiro, do queixo aos joelhos
PosesEscudo.BLOQUEIO = { armXL = 96, armYL = -50, armZL = 0, puxaL = 0, elbowL = 64, cotL = 10, escudoX = 5, escudoY = 2, escudoZ = 0 } :: Pose
-- Defesa quebrada: o escudo é jogado para fora e abre o corpo
PosesEscudo.ABERTO = { armXL = 88, armYL = 34, armZL = 34, puxaL = 0, elbowL = 50, cotL = 10, escudoX = 24, escudoY = 74, escudoZ = 24 } :: Pose

--------------------------------------------------------------------------------
-- O RESTO DO CORPO
--------------------------------------------------------------------------------

-- Parado em combate (no lugar da GUARDA do PosesEspada)
local CORPO: Pose = table.clone(PosesEspada.GUARDA)
for campo, valor in {
	crouch = 0.12, pitch = -7, yaw = -16, chestX = -5, chestY = -13, headX = 9, headY = 27,
	legXR = -25, legXL = 24, legZR = 9, legZL = 6,
	armXR = 27, armYR = 0, armZR = 17, elbowR = 90, cotR = 12, laminaX = 24, laminaY = 7,
} do
	CORPO[campo] = valor
end
PosesEscudo.CORPO = CORPO

-- O mesmo sem espada: o escudo é a arma, e a mão direita fica atrás dele, pronta para empurrar junto
local CORPO_SO: Pose = table.clone(PosesPunhos.GUARDA)
for campo, valor in {
	crouch = 0.13, pitch = -8, chestY = -15, headX = 10, headY = 29,
	legXR = -26, legXL = 25, legZR = 9,
	armXR = 100, armYR = 30, armZR = 3, elbowR = 116, cotR = 14, puxaR = -0.04,
} do
	CORPO_SO[campo] = valor
end
PosesEscudo.CORPO_SO = CORPO_SO

-- No bloqueio (no lugar do BLOQUEIO do PosesEspada e do PosesPunhos): encolhido atrás do escudo, a espada
-- recolhida na cintura com a ponta no adversário
PosesEscudo.BLOQUEIO_CIMA = {
	chestX = -7, chestY = -13, chestZ = 0, headZ = 0,
	armXR = 16, armYR = 0, armZR = 20, elbowR = 100, cotR = 12,
	laminaX = 16, laminaY = 5,
} :: Pose
PosesEscudo.BLOQUEIO_CIMA_PUNHOS = {
	chestX = -8, chestY = -13, chestZ = 0, headZ = 0,
	armXR = 110, armYR = 34, armZR = 4, elbowR = 108, cotR = 10, puxaR = -0.05,
} :: Pose
PosesEscudo.BLOQUEIO_BASE = {
	hop = 0, crouch = 0.17, pitch = -8, yaw = -13, roll = 0,
	legXR = -29, legXL = 26, legZR = 9, legZL = 7,
} :: Pose

--------------------------------------------------------------------------------
-- GOLPES
--------------------------------------------------------------------------------

-- Cada quadro traz o corpo e, separado, o braço do escudo { armXL, armYL, armZL, puxaL, escudoX, escudoY, escudoZ, elbowL }.
-- Como nos outros golpes, não há quadro em t = 0: ele nasce da pose que estiver na tela
local GOLPES: { [string]: Lista } = {}
local BRACO: { [string]: Lista } = {}
PosesEscudo.GOLPES, PosesEscudo.BRACO = GOLPES, BRACO

local BASE: Pose = table.clone(CORPO)
BASE.laminaZ = 0
local g = PosesEscudo.GUARDA
local EM_GUARDA = { g.armXL, g.armYL, g.armZL, g.puxaL, g.escudoX, g.escudoY, g.escudoZ, g.elbowL }

local function golpe(id: string, quadros: { { any } }, base: Pose?)
	local corpo: Lista, braco: Lista = {}, {}
	for _, quadro in quadros do
		local pose = table.clone(base or BASE)
		for campo, valor in quadro[2] do
			pose[campo] = valor
		end
		local b = quadro[3] or EM_GUARDA
		table.insert(corpo, { t = quadro[1], pose = pose })
		table.insert(braco, { t = quadro[1], pose = {
			armXL = b[1], armYL = b[2], armZL = b[3], puxaL = b[4], escudoX = b[5], escudoY = b[6], escudoZ = b[7],
			elbowL = b[8], cotL = g.cotL,
		} })
	end
	GOLPES[id], BRACO[id] = corpo, braco
end

-- Estocada curta por cima da borda: o escudo mal sai do lugar
golpe("Escudo1", {
	{ 0.16, { -- a mão recua junto da costela, a ponta já no alvo
		elbowR = 100, cotR = 10, elbowL = 78, cotL = 10,
		crouch = 0.13, pitch = -8, yaw = -14, chestX = -4, chestY = -24, headX = 11, headY = 36,
		legXL = 26, legXR = -26,
		armXR = 38, armYR = -8, armZR = 28, laminaX = 10, laminaY = -4, laminaZ = -90,
	}, { 74, -34, 3, 0, 6, 12, 0, 82 } },
	{ 0.3, { -- o ombro direito entra e a perna de trás passa
		elbowR = 15, cotR = 8, elbowL = 78, cotL = 10,
		crouch = 0.1, pitch = -14, yaw = -2, chestX = -7, chestY = 8, headX = 19, headY = -4,
		legXL = 0, legXR = 14, liftR = 0.14,
		armXR = 98, armYR = -8, armZR = 0, laminaX = 5, laminaY = 2, laminaZ = -90,
	}, { 62, -28, 6, 0, 6, 26, 0, 76 } },
	{ 0.43, {
		elbowR = 6, cotR = 8, elbowL = 78, cotL = 10,
		crouch = 0.15, pitch = -15, yaw = 6, chestX = -8, chestY = 17, headX = 21, headY = -20,
		legXL = -28, legXR = 28,
		armXR = 97, armYR = -14, armZR = 0, laminaX = 2, laminaY = 2, laminaZ = -90,
	}, { 58, -30, 8, 0, 6, 30, 0, 75 } },
	{ 0.62, {
		elbowR = 50, cotR = 14, elbowL = 78, cotL = 10,
		crouch = 0.14, pitch = -11, yaw = 5, chestX = -6, chestY = 15, headX = 16, headY = -17,
		legXL = -24, legXR = 25,
		armXR = 100, armYR = 24, armZR = 0, laminaX = 34, laminaY = 40, laminaZ = -40,
	}, { 58, -32, 8, 0, 6, 28, 0, 76 } },
	{ 1, {} },
})

-- A lâmina sobe por cima do escudo e desce na diagonal, para a direita
golpe("Escudo2", {
	{ 0.21, {
		elbowR = 74, cotR = 24, elbowL = 78, cotL = 10,
		crouch = 0.14, pitch = -8, yaw = 7, chestX = -4, chestY = 24, headX = 12, headY = -27,
		legXL = -24, legXR = 25,
		armXR = 112, armYR = 44, armZR = 0, laminaX = 70, laminaY = 62, laminaZ = 48,
	}, { 26, -4, 20, 0, 0, 66, 0, 55 } },
	{ 0.33, { -- perna esquerda passando
		elbowR = 18, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.08, pitch = -9, yaw = 0, chestX = -4, chestY = 2, headX = 12, headY = -1,
		legXL = 10, legXR = 4, liftL = 0.16,
		armXR = 86, armYR = 8, armZR = 4, laminaX = 24, laminaY = 4, laminaZ = 54,
	}, { 42, -16, 14, 0, 2, 44, 0, 68 } },
	{ 0.45, { -- abre à direita e o ombro esquerdo já vem na frente, para a pancada
		elbowR = 14, cotR = 10, elbowL = 78, cotL = 10,
		crouch = 0.14, pitch = -9, yaw = -11, chestX = -3, chestY = -22, headX = 10, headY = 31,
		legXL = 28, legXR = -27,
		armXR = 44, armYR = -22, armZR = 14, laminaX = -20, laminaY = -52, laminaZ = 58,
	}, { 60, -22, 6, 0, 6, 14, 0, 74 } },
	{ 0.63, {
		elbowR = 44, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.14, pitch = -8, yaw = -12, chestX = -3, chestY = -24, headX = 10, headY = 33,
		legXL = 27, legXR = -26,
		armXR = 36, armYR = -24, armZR = 26, laminaX = -10, laminaY = -80, laminaZ = 66,
	}, { 64, -26, 5, 0, 7, 12, 0, 76 } },
	{ 1, {} },
})

-- Pancada: o escudo sai do peito com o peso do corpo atrás dele
golpe("Escudo3", {
	{ 0.16, { -- encolhe atrás dele
		elbowR = 70, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.17, pitch = -10, yaw = -4, chestX = -7, chestY = -2, headX = 16, headY = 6,
		legXL = 22, legXR = -26,
		armXR = 32, armYR = -18, armZR = 34, laminaX = 4, laminaY = -84, laminaZ = 50,
	}, { 78, -52, 2, 0.02, 12, 4, 0, 98 } },
	{ 0.3, {
		elbowR = 52, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.09, pitch = -18, yaw = -14, chestX = -9, chestY = -28, headX = 24, headY = 40,
		legXL = 40, legXR = -36, liftL = 0.05,
		armXR = 30, armYR = -10, armZR = 42, laminaX = 16, laminaY = -80, laminaZ = 50,
	}, { 98, -4, 0, -0.14, -6, 0, 0, 26 } },
	{ 0.43, {
		elbowR = 50, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.12, pitch = -18, yaw = -16, chestX = -9, chestY = -33, headX = 24, headY = 47,
		legXL = 42, legXR = -38,
		armXR = 44, armYR = -14, armZR = 42, laminaX = 34, laminaY = -74, laminaZ = 40,
	}, { 100, 0, 0, -0.15, -8, 0, 0, 14 } },
	{ 0.64, { -- a espada já ficou armada atrás para a última
		elbowR = 84, cotR = 24, elbowL = 78, cotL = 10,
		crouch = 0.14, pitch = -13, yaw = -15, chestX = -6, chestY = -28, headX = 17, headY = 41,
		legXL = 34, legXR = -32,
		armXR = 98, armYR = -18, armZR = 28, laminaX = 82, laminaY = -54, laminaZ = 0,
	}, { 84, -22, 3, -0.03, 2, 8, 0, 68 } },
	{ 1, {} },
})

-- Fecha: corte grande na diagonal, do ombro direito para baixo, com o escudo abrindo para fazer o contrapeso
golpe("Escudo4", {
	{ 0.15, {
		elbowR = 90, cotR = 28, elbowL = 78, cotL = 10,
		crouch = 0.2, pitch = -9, yaw = -18, chestX = -5, chestY = -34, headX = 13, headY = 50,
		legXL = 28, legXR = -32,
		armXR = 128, armYR = -16, armZR = 18, laminaX = 100, laminaY = -44, laminaZ = -10,
	}, { 84, -16, 3, 0, 4, 6, 0, 74 } },
	{ 0.27, { -- segura um instante, o peso na perna de trás
		elbowR = 98, cotR = 30, elbowL = 78, cotL = 10,
		crouch = 0.23, pitch = -5, yaw = -21, chestX = -4, chestY = -40, headX = 8, headY = 59,
		legXL = 32, legXR = -33,
		armXR = 142, armYR = -14, armZR = 17, laminaX = 118, laminaY = -46, laminaZ = 0,
	}, { 88, -10, 3, 0, 3, 4, 0, 68 } },
	{ 0.37, {
		elbowR = 22, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.12, pitch = -17, yaw = -2, chestX = -7, chestY = 6, headX = 22, headY = -2,
		legXL = 2, legXR = 18, liftR = 0.16,
		armXR = 92, armYR = 4, armZR = 6, laminaX = 36, laminaY = -2, laminaZ = -24,
	}, { 52, -4, 16, 0, 2, 50, 0, 58 } },
	{ 0.465, {
		elbowR = 12, cotR = 10, elbowL = 78, cotL = 10,
		crouch = 0.22, pitch = -22, yaw = 10, chestX = -10, chestY = 30, headX = 29, headY = -35,
		legXL = -46, legXR = 45,
		armXR = 54, armYR = 32, armZR = 0, laminaX = -7, laminaY = 46, laminaZ = -46,
	}, { 18, 4, 26, 0, 0, 84, 0, 38 } },
	{ 0.68, {
		elbowR = 22, cotR = 10, elbowL = 78, cotL = 10,
		crouch = 0.21, pitch = -20, yaw = 9, chestX = -9, chestY = 27, headX = 26, headY = -31,
		legXL = -42, legXR = 42,
		armXR = 50, armYR = 37, armZR = 0, laminaX = -10, laminaY = 60, laminaZ = -46,
	}, { 22, 0, 23, 0, 2, 78, 0, 44 } },
	{ 1, {} },
})

-- Pesado: o escudo mira o alvo enquanto a espada sobe por trás dele; na descida ele abre e ela passa por cima
golpe("EscudoPesado", {
	{ 0.19, {
		elbowR = 84, cotR = 24, elbowL = 78, cotL = 10,
		crouch = 0.13, pitch = -3, yaw = -17, chestX = 3, chestY = -24, headX = 3, headY = 38,
		legXL = 28, legXR = -26,
		armXR = 136, armYR = -14, armZR = 16, laminaX = 112, laminaY = -22, laminaZ = -10,
	}, { 88, -26, 2, 0, 2, 4, 0, 70 } },
	{ 0.36, {
		elbowR = 90, cotR = 26, elbowL = 78, cotL = 10,
		crouch = 0.19, pitch = -1, yaw = -20, chestX = 7, chestY = -30, headX = -2, headY = 46,
		legXL = 31, legXR = -29,
		armXR = 158, armYR = -8, armZR = 13, laminaX = 136, laminaY = -14,
	}, { 92, -22, 2, -0.02, 0, 3, 0, 64 } },
	{ 0.445, {
		elbowR = 30, cotR = 14, elbowL = 78, cotL = 10,
		crouch = 0.09, pitch = -11, yaw = -4, chestX = -7, chestY = -2, headX = 16, headY = 6,
		legXL = 8, legXR = 14, liftR = 0.2,
		armXR = 106, armYR = 2, armZR = 4, laminaX = 46, laminaY = 0, laminaZ = -4,
	}, { 62, -6, 14, 0, 0, 46, 0, 58 } },
	{ 0.535, {
		elbowR = 12, cotR = 10, elbowL = 78, cotL = 10,
		crouch = 0.24, pitch = -21, yaw = 8, chestX = -14, chestY = 24, headX = 30, headY = -27,
		legXL = -42, legXR = 42,
		armXR = 64, armYR = 10, armZR = 2, laminaX = -4, laminaY = 8, laminaZ = -18,
	}, { 14, 4, 28, 0, -2, 84, 0, 38 } },
	{ 0.74, {
		elbowR = 22, cotR = 10, elbowL = 78, cotL = 10,
		crouch = 0.23, pitch = -19, yaw = 8, chestX = -13, chestY = 23, headX = 28, headY = -26,
		legXL = -39, legXR = 39,
		armXR = 59, armYR = 12, armZR = 2, laminaX = -6, laminaY = 11, laminaZ = -18,
	}, { 18, 0, 25, 0, 0, 78, 0, 44 } },
	{ 1, {} },
})

-- Correndo: a investida termina com a espada, que já vinha armada
golpe("EscudoCorrida", {
	{ 0.11, {
		elbowR = 94, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.12, pitch = -17, yaw = -14, chestX = -6, chestY = -30, headX = 21, headY = 42,
		legXL = 38, legXR = -36,
		armXR = 26, armYR = -4, armZR = 30, laminaX = 2, laminaY = -22, laminaZ = -90,
	}, { 84, -28, 2, 0, 6, 8, 0, 74 } },
	{ 0.24, {
		elbowR = 30, cotR = 10, elbowL = 78, cotL = 10,
		crouch = 0.07, pitch = -20, yaw = 0, chestX = -8, chestY = 8, headX = 25, headY = -6,
		legXL = 0, legXR = 18, liftR = 0.26,
		armXR = 84, armYR = -14, armZR = 10, laminaX = 3, laminaY = -4, laminaZ = -90,
	}, { 48, -4, 17, 0, 2, 54, 0, 56 } },
	{ 0.37, {
		elbowR = 6, cotR = 8, elbowL = 78, cotL = 10,
		crouch = 0.18, pitch = -23, yaw = 11, chestX = -9, chestY = 32, headX = 28, headY = -38,
		legXL = -46, legXR = 46,
		armXR = 98, armYR = -26, armZR = 0, laminaX = 0, laminaY = 2, laminaZ = -90,
	}, { 18, 4, 26, 0, 0, 84, 0, 38 } },
	{ 0.6, {
		elbowR = 30, cotR = 10, elbowL = 78, cotL = 10,
		crouch = 0.21, pitch = -18, yaw = 9, chestX = -7, chestY = 27, headX = 23, headY = -31,
		legXL = -40, legXR = 42,
		armXR = 84, armYR = -14, armZR = 3, laminaX = 3, laminaY = 5, laminaZ = -86,
	}, { 26, -2, 21, 0, 2, 74, 0, 48 } },
	{ 1, {} },
})

golpe("Trombada", {
	{ 0.1, { -- abaixa a cabeça atrás do escudo, ainda na passada
		elbowR = 66, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.12, pitch = -20, yaw = -14, chestX = -9, chestY = -26, headX = 23, headY = 38,
		legXL = 36, legXR = -38,
		armXR = 18, armYR = 0, armZR = 34, laminaX = -8, laminaY = -54, laminaZ = 40,
	}, { 90, -34, 0, 0, 12, 4, 0, 78 } },
	{ 0.22, {
		elbowR = 42, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.05, pitch = -25, yaw = -20, chestX = -10, chestY = -34, headX = 28, headY = 52,
		legXL = 14, legXR = 6, liftL = 0.18, liftR = 0.1, hop = 0.12,
		armXR = -2, armYR = 0, armZR = 40, laminaX = -16, laminaY = -80, laminaZ = 50,
	}, { 108, -10, 0, -0.11, 0, 0, 0, 30 } },
	{ 0.36, { -- o choque: o pé esquerdo finca e o corpo empurra
		elbowR = 38, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.1, pitch = -25, yaw = -20, chestX = -11, chestY = -36, headX = 29, headY = 54,
		legXL = 46, legXR = -44,
		armXR = -6, armYR = 0, armZR = 42, laminaX = -18, laminaY = -88, laminaZ = 50,
	}, { 116, -4, 0, -0.15, -4, 0, 0, 14 } },
	{ 0.62, {
		elbowR = 58, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.14, pitch = -18, yaw = -18, chestX = -8, chestY = -28, headX = 22, headY = 44,
		legXL = 40, legXR = -38,
		armXR = 6, armYR = 0, armZR = 34, laminaX = -6, laminaY = -56, laminaZ = 40,
	}, { 88, -20, 2, -0.05, 2, 6, 0, 64 } },
	{ 1, {} },
})

-- Contra-golpe: sai de dentro do bloqueio. Afunda recebendo o golpe e devolve tudo para a frente e para cima
golpe("Contragolpe", {
	{ 0.1, {
		elbowR = 88, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.2, pitch = -5, yaw = -8, chestX = -7, chestY = -4, headX = 12, headY = 12,
		legXL = 26, legXR = -32,
		armXR = 14, armYR = 0, armZR = 28, laminaX = 4, laminaY = -24, laminaZ = 0,
	}, { 84, -56, 0, 0.02, 14, 2, 0, 88 } },
	{ 0.22, {
		elbowR = 42, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.07, pitch = -21, yaw = -18, chestX = -8, chestY = -32, headX = 26, headY = 48,
		legXL = 42, legXR = -38, liftL = 0.06,
		armXR = 0, armYR = 0, armZR = 40, laminaX = -14, laminaY = -74, laminaZ = 40,
	}, { 104, -4, 0, -0.16, -10, 0, 0, 18 } },
	{ 0.36, {
		elbowR = 38, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.09, pitch = -21, yaw = -20, chestX = -6, chestY = -38, headX = 24, headY = 56,
		legXL = 45, legXR = -42,
		armXR = -6, armYR = 0, armZR = 42, laminaX = -18, laminaY = -86, laminaZ = 50,
	}, { 112, 2, 0, -0.17, -14, 0, 0, 8 } },
	{ 0.62, {
		elbowR = 66, cotR = 12, elbowL = 78, cotL = 10,
		crouch = 0.14, pitch = -13, yaw = -17, chestX = -6, chestY = -25, headX = 17, headY = 40,
		legXL = 34, legXR = -34,
		armXR = 8, armYR = 0, armZR = 32, laminaX = -2, laminaY = -46, laminaZ = 30,
	}, { 88, -28, 2, -0.03, 2, 8, 0, 68 } },
	{ 1, {} },
})

--------------------------------------------------------------------------------
-- SÓ O ESCUDO: ele é a arma. Empurra, varre com a face, sobe com a borda de baixo e desce como martelo
--------------------------------------------------------------------------------

local function golpeSo(id: string, quadros: { { any } })
	golpe(id, quadros, CORPO_SO)
end

-- Empurrão curto, com a mão direita atrás dele
golpeSo("So1", {
	{ 0.15, {
		crouch = 0.17, pitch = -9, yaw = -8, chestX = -6, chestY = 0, headX = 15, headY = 8,
		legXL = 24, legXR = -26,
		armXR = 96, armYR = 42, elbowR = 118,
	}, { 76, -50, 2, 0.02, 10, 4, 0, 100 } },
	{ 0.32, {
		crouch = 0.1, pitch = -16, yaw = -14, chestX = -8, chestY = -24, headX = 22, headY = 36,
		legXL = 39, legXR = -35, liftL = 0.05,
		armXR = 92, armYR = 48, elbowR = 72,
	}, { 97, -8, 0, -0.13, -6, 0, 0, 26 } },
	{ 0.45, {
		crouch = 0.12, pitch = -16, yaw = -15, chestX = -8, chestY = -28, headX = 22, headY = 41,
		legXL = 40, legXR = -36,
		armXR = 92, armYR = 50, elbowR = 68,
	}, { 99, -6, 0, -0.14, -8, 0, 0, 16 } },
	{ 0.66, { -- já recolhe cruzado, para a varrida
		crouch = 0.14, pitch = -12, yaw = -15, chestX = -6, chestY = -31, headX = 16, headY = 44,
		legXL = 32, legXR = -30,
		armXR = 98, armYR = 40, elbowR = 104,
	}, { 88, -40, 3, -0.04, 2, -12, 0, 60 } },
	{ 1, {} },
})

-- Varrida: sai de trás do ombro direito e abre para a esquerda, a frente do escudo indo na frente
golpeSo("So2", {
	{ 0.2, {
		crouch = 0.17, pitch = -9, yaw = -16, chestX = -5, chestY = -38, headX = 13, headY = 52,
		legXL = 26, legXR = -28,
		armXR = 84, armYR = 14, armZR = 8, elbowR = 112,
	}, { 84, -66, 4, 0, 4, -34, 0, 74 } },
	{ 0.32, { -- perna direita passando
		crouch = 0.09, pitch = -11, yaw = -3, chestX = -5, chestY = -8, headX = 15, headY = 11,
		legXL = 6, legXR = 8, liftR = 0.14,
		armXR = 54, armYR = 0, armZR = 14, elbowR = 86,
	}, { 90, -14, 6, -0.08, 0, 14, -8, 28 } },
	{ 0.45, {
		crouch = 0.15, pitch = -11, yaw = 10, chestX = -5, chestY = 24, headX = 15, headY = -32,
		legXL = -27, legXR = 28,
		armXR = 26, armYR = -6, armZR = 22, elbowR = 70,
	}, { 84, 28, 12, -0.08, 0, 62, -12, 16 } },
	{ 0.64, { -- desce por fora, para subir com a borda
		crouch = 0.18, pitch = -12, yaw = 9, chestX = -6, chestY = 25, headX = 17, headY = -31,
		legXL = -24, legXR = 26,
		armXR = 44, armYR = 6, armZR = 16, elbowR = 86,
	}, { 56, 20, 20, -0.06, 10, 48, -4, 26 } },
	{ 1, {} },
})

-- Sobe com a borda de baixo, as pernas esticando
golpeSo("So3", {
	{ 0.19, {
		crouch = 0.27, pitch = -16, yaw = 6, chestX = -10, chestY = 20, headX = 23, headY = -24,
		legXL = -20, legXR = 24,
		armXR = 78, armYR = 18, armZR = 8, elbowR = 106,
	}, { 34, 10, 20, -0.1, 24, 28, 0, 30 } },
	{ 0.32, { -- perna esquerda passando
		crouch = 0.12, pitch = -10, yaw = -4, chestX = -4, chestY = -2, headX = 13, headY = 6,
		legXL = 12, legXR = 0, liftL = 0.15,
		armXR = 66, armYR = 10, armZR = 12, elbowR = 100,
	}, { 74, -2, 10, -0.1, 34, 10, 0, 28 } },
	{ 0.45, {
		crouch = 0.03, pitch = -2, yaw = -14, chestX = 5, chestY = -23, headX = -3, headY = 36,
		legXL = 34, legXR = -32,
		armXR = 44, armYR = 4, armZR = 18, elbowR = 90,
	}, { 124, -8, 2, -0.12, 38, 0, 0, 20 } },
	{ 0.62, { -- a mão direita sobe para pegar a borda
		crouch = 0.07, pitch = -1, yaw = -14, chestX = 6, chestY = -21, headX = -5, headY = 34,
		legXL = 32, legXR = -30,
		armXR = 112, armYR = 24, armZR = 6, elbowR = 92,
	}, { 138, -12, 3, -0.05, 26, 0, 0, 44 } },
	{ 1, {} },
})

-- Fecha: martelada com as duas mãos, de cima da cabeça
golpeSo("So4", {
	{ 0.15, {
		crouch = 0.1, pitch = 1, yaw = -14, chestX = 7, chestY = -16, headX = -7, headY = 28,
		legXL = 30, legXR = -27,
		armXR = 146, armYR = 18, armZR = 2, elbowR = 66,
	}, { 150, -16, 4, 0, 20, 0, 0, 60 } },
	{ 0.275, { -- segura um instante no alto
		crouch = 0.15, pitch = 3, yaw = -15, chestX = 10, chestY = -17, headX = -12, headY = 30,
		legXL = 32, legXR = -29,
		armXR = 158, armYR = 18, armZR = 2, elbowR = 72,
	}, { 164, -16, 4, 0, 34, 0, 0, 68 } },
	{ 0.37, {
		crouch = 0.1, pitch = -12, yaw = -2, chestX = -7, chestY = -2, headX = 18, headY = 4,
		legXL = 4, legXR = 16, liftR = 0.18,
		armXR = 110, armYR = 20, armZR = 2, elbowR = 36,
	}, { 112, -14, 2, -0.08, -34, 0, 0, 28 } },
	{ 0.465, { -- o corpo todo cai atrás dele
		crouch = 0.24, pitch = -22, yaw = 6, chestX = -14, chestY = 6, headX = 31, headY = -11,
		legXL = -42, legXR = 42,
		armXR = 70, armYR = 20, armZR = 2, elbowR = 24,
	}, { 80, -14, 2, -0.14, -52, 0, 0, 14 } },
	{ 0.68, {
		crouch = 0.23, pitch = -20, yaw = 6, chestX = -13, chestY = 6, headX = 29, headY = -11,
		legXL = -39, legXR = 39,
		armXR = 68, armYR = 22, armZR = 2, elbowR = 34,
	}, { 78, -16, 3, -0.1, -44, 2, 0, 26 } },
	{ 1, {} },
})

-- Pesado: recolhe o escudo junto do quadril, o corpo torcido atrás dele, e joga tudo para a frente
golpeSo("SoPesado", {
	{ 0.19, {
		crouch = 0.18, pitch = -5, yaw = 2, chestX = -2, chestY = 22, headX = 7, headY = -22,
		legXL = 22, legXR = -28,
		armXR = 92, armYR = 4, armZR = 4, elbowR = 58,
	}, { 60, -4, 12, 0.02, 10, 34, 0, 100 } },
	{ 0.35, {
		crouch = 0.25, pitch = -4, yaw = 5, chestX = -1, chestY = 30, headX = 5, headY = -33,
		legXL = 20, legXR = -31,
		armXR = 94, armYR = -4, armZR = 4, elbowR = 46,
	}, { 54, 4, 14, 0.03, 12, 42, 0, 108 } },
	{ 0.445, {
		crouch = 0.12, pitch = -17, yaw = -8, chestX = -7, chestY = -6, headX = 22, headY = 14,
		legXL = 34, legXR = -30, liftL = 0.16,
		armXR = 62, armYR = 4, armZR = 14, elbowR = 72,
	}, { 88, -10, 4, -0.08, 2, 6, 0, 48 } },
	{ 0.535, { -- o ombro entra atrás do escudo
		crouch = 0.17, pitch = -25, yaw = -19, chestX = -11, chestY = -35, headX = 30, headY = 52,
		legXL = 47, legXR = -45,
		armXR = 14, armYR = 0, armZR = 32, elbowR = 52,
	}, { 112, -2, 0, -0.15, -6, 0, 0, 8 } },
	{ 0.74, {
		crouch = 0.17, pitch = -22, yaw = -18, chestX = -10, chestY = -32, headX = 27, headY = 48,
		legXL = 44, legXR = -42,
		armXR = 18, armYR = 0, armZR = 30, elbowR = 58,
	}, { 106, -6, 0, -0.12, -4, 0, 0, 24 } },
	{ 1, {} },
})

-- Correndo: o escudo se inclina e a borda de cima bate na altura do rosto
golpeSo("SoCorrida", {
	{ 0.11, {
		crouch = 0.12, pitch = -17, yaw = 2, chestX = -6, chestY = 12, headX = 21, headY = -12,
		legXL = -34, legXR = 38,
		armXR = 74, armYR = 12, armZR = 8, elbowR = 92,
	}, { 84, -22, 6, 0, -16, 12, 0, 102 } },
	{ 0.24, {
		crouch = 0.08, pitch = -20, yaw = -7, chestX = -8, chestY = -14, headX = 25, headY = 21,
		legXL = 18, legXR = 2, liftL = 0.24,
		armXR = 46, armYR = 4, armZR = 16, elbowR = 84,
	}, { 112, -6, 2, -0.1, -34, 2, 0, 38 } },
	{ 0.37, {
		crouch = 0.16, pitch = -23, yaw = -16, chestX = -9, chestY = -33, headX = 28, headY = 48,
		legXL = 47, legXR = -46,
		armXR = 4, armYR = 0, armZR = 30, elbowR = 56,
	}, { 132, -2, 0, -0.16, -40, 0, 0, 8 } },
	{ 0.6, {
		crouch = 0.17, pitch = -18, yaw = -15, chestX = -7, chestY = -28, headX = 23, headY = 41,
		legXL = 42, legXR = -40,
		armXR = 24, armYR = 6, armZR = 24, elbowR = 72,
	}, { 108, -14, 2, -0.06, -22, 2, 0, 44 } },
	{ 1, {} },
})

return PosesEscudo
