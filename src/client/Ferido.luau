--!strict
-- Ferido: o corpo de quem está com pouca vida. Não troca as animações, só as pesa: uma das mãos segura o
-- ferimento, o corpo curva, a perna esquerda manca e a guarda cai. Vale para jogadores e inimigos.
-- O Animacoes chama atualizar(), natural(), noAr(), rolar() e passo(); o Saque chama o resto, sempre antes de guardar a
-- pose do quadro, para o próximo golpe nascer do corpo ferido sem estalo. A tela fica no PoucaVida.

local Quadros = require(script.Parent:WaitForChild("Quadros")) :: any

local Ferido = {}

Ferido.VIDA = 0.3 -- parte da vida em que o corpo começa a sentir

local ENTRA, SAI = 5, 2.5 -- rapidez com que o corpo cede e se recompõe
local ENTRA_GOLPE = 0.2 -- segundos
local RITMO = 3.1 -- respiração, em radianos por segundo

type Pose = { [string]: number }
type Estado = {
	alvo: number, peso: number, fase: number,
	golpe: any, instante: number, desde: number, -- golpe do último quadro, onde ele estava e quando começou
}

-- Mão apertando a barriga. Com a espada guardada é a direita, porque o cabo na cintura atravessaria o braço
-- esquerdo; em combate é a esquerda, que está livre. Os números são os da esquerda
local FERIDA_X, FERIDA_Y, FERIDA_Z = 48, -44, 0
local FERIDA_COTOVELO, FERIDA_FORA = 62, 40 -- dobrado, com o cotovelo aberto para fora

-- Referência forte de propósito, como no Ofegante
local estados: { [Model]: Estado } = {}

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function ir(pose: Pose, alvo: Pose, peso: number)
	for campo, valor in alvo do
		pose[campo] = lerp(pose[campo], valor, peso)
	end
end

local function segurar(pose: Pose, peso: number, aperto: number, direita: boolean?)
	if direita then
		pose.armXR = lerp(pose.armXR, FERIDA_X + aperto, peso)
		pose.armYR = lerp(pose.armYR, -FERIDA_Y, peso)
		pose.armZR = lerp(pose.armZR, FERIDA_Z, peso)
		pose.elbowR = lerp(pose.elbowR, FERIDA_COTOVELO + aperto, peso)
		pose.cotR = lerp(pose.cotR, FERIDA_FORA, peso)
		return
	end
	pose.armXL = lerp(pose.armXL, FERIDA_X + aperto, peso)
	pose.armYL = lerp(pose.armYL, FERIDA_Y, peso)
	pose.armZL = lerp(pose.armZL, FERIDA_Z, peso)
	pose.elbowL = lerp(pose.elbowL, FERIDA_COTOVELO + aperto, peso)
	pose.cotL = lerp(pose.cotL, FERIDA_FORA, peso)
end

-- Quanto da vida resta, de 0 a 1
function Ferido.vida(humanoid: Humanoid): number
	return if humanoid.MaxHealth > 0 then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) else 1
end

function Ferido.peso(personagem: Model): number
	local estado = estados[personagem]
	return if estado then estado.peso else 0
end

-- Puxa o ar de uma vez e solta devagar
local function ar(estado: Estado, atraso: number): number
	local f = estado.fase - atraso
	return math.sin(f) + 0.25 * math.sin(2 * f)
end

-- Respiração de quem está ferido, para o rosto acompanhar o corpo
function Ferido.respiro(personagem: Model): number
	local estado = estados[personagem]
	return if estado then ar(estado, 0) else 0
end

function Ferido.atualizar(personagem: Model, humanoid: Humanoid, dt: number)
	local ativo = Ferido.vida(humanoid) <= Ferido.VIDA
	local estado = estados[personagem]
	if not estado then
		if not ativo then
			return
		end
		estado = { alvo = 0, peso = 0, fase = 0, golpe = nil, instante = 0, desde = 0 }
		estados[personagem] = estado
		personagem.Destroying:Once(function()
			estados[personagem] = nil
		end)
	end
	-- Dois filtros seguidos: sai e chega sem tranco
	local passo = 1 - math.exp(-(if ativo then ENTRA else SAI) * dt)
	estado.alvo += ((if ativo then 1 else 0) - estado.alvo) * passo
	estado.peso += (estado.alvo - estado.peso) * passo
	estado.fase += RITMO * dt
	if not ativo and estado.peso < 0.002 then
		estados[personagem] = nil
	end
end

-- Parado, andando e correndo, sem contar a espada. "fase" é a do passo (movePose, no Animacoes)
function Ferido.natural(personagem: Model, pose: Pose, andando: number, correndo: number, fase: number)
	local estado = estados[personagem]
	if not estado then
		return
	end
	local peso, respiro, atraso = estado.peso, ar(estado, 0), ar(estado, 0.8)
	local balanco = math.sin(estado.fase * 0.31)

	-- Parado: o peso na perna boa, a outra só apoiada na frente
	ir(pose, {
		x = 0.07 + balanco * 0.03, crouch = 0.035 - 0.012 * respiro,
		pitch = -8 + respiro * 0.8, yaw = 5, roll = -2.5 + balanco,
		chestX = -11 + respiro * 2.4, chestY = 4, chestZ = -2 + balanco,
		headX = 10 + atraso * 2.6, headY = -6 + balanco * 5, headZ = -3,
		legXR = -5, legXL = 14, legZR = 5, legZL = 7,
		armXR = 18 - respiro * 1.6, armYR = 0, armZR = 6 + respiro,
		armXL = 17 - respiro * 1.6, armYL = 0, armZL = 5 + respiro,
	}, peso * (1 - andando))

	-- Andando: manca. O corpo cede quando a perna esquerda recebe o peso, e o pé dela quase arrasta
	local w = peso * andando
	local apoio = (1 - math.sin(fase - 0.12)) / 2 -- 1 = todo o peso na esquerda
	local cede = apoio * apoio
	pose.bodyY -= lerp(0.13, 0.1, correndo) * cede * w
	pose.roll += (lerp(4.5, 3.5, correndo) * cede - 1.5) * w
	pose.chestZ += 2.5 * cede * w
	pose.pitch -= (3 + 3 * cede) * w
	pose.chestX -= (7 + 3 * cede) * w
	pose.headX += (7 + 2 * cede) * w
	pose.chestY *= 1 - 0.35 * w
	pose.headY *= 1 - 0.35 * w
	pose.footL *= 1 - 0.55 * w
	pose.liftL *= 1 - 0.55 * w
	pose.armXR = lerp(pose.armXR, 10 + pose.armXR * 0.7, w)
	pose.armXL = lerp(pose.armXL, 10 + pose.armXL * 0.7, w)
end

-- A mão no ferimento, trocando de lado enquanto a arma sai. "sacada" vai de 0 (guardada) a 1 (em punho)
function Ferido.segurar(personagem: Model, pose: Pose, sacada: number, livre: number)
	local estado = estados[personagem]
	if estado then
		local peso, aperto = estado.peso * livre, ar(estado, 0) * 1.5
		segurar(pose, peso * (1 - sacada), aperto, true)
		segurar(pose, peso * sacada, aperto)
	end
end

function Ferido.noAr(personagem: Model, pose: Pose, ar: number)
	local w = Ferido.peso(personagem) * ar
	if w > 0 then
		pose.chestX -= 5 * w
	end
end

-- Rolamento: rola com o braço colado no corpo e custa a levantar
function Ferido.rolar(personagem: Model, pose: Pose, k: number)
	local peso = Ferido.peso(personagem)
	if peso <= 0 then
		return
	end
	local levanta = Quadros.suave(0.6, 0.8, k)
	segurar(pose, peso * lerp(0.75, 1, levanta), 8, true)
	pose.pitch -= 9 * levanta * peso
	pose.chestX -= 10 * levanta * peso
	pose.headX += 5 * levanta * peso
	pose.roll += 6 * levanta * peso
	pose.armXL = lerp(pose.armXL, 46, levanta * peso) -- a outra mão procura o chão
end

-- Guarda com a espada ou com os punhos. "parado" vale para o corpo e "bracos" para os braços e a lâmina, que
-- entram na guarda em outro ritmo. "ocupadas" = as duas mãos têm o que segurar (arco, foice)
function Ferido.guarda(personagem: Model, corpo: Pose, parado: number, bracos: number, andando: number, noAr: number, punhos: boolean, ocupadas: boolean?)
	local estado = estados[personagem]
	if not estado then
		return
	end
	local peso, respiro, atraso = estado.peso, ar(estado, 0), ar(estado, 0.8)
	local balanco = math.sin(estado.fase * 0.31)
	ir(corpo, {
		crouch = 0.12 - 0.02 * respiro, x = 0.05 + balanco * 0.03,
		pitch = -10 + respiro * 0.8, roll = -2 + balanco,
		chestX = -10 + respiro * 2.4, headX = 15 + atraso * 2.4, headZ = -3,
		legXR = -24, legXL = 23,
	}, peso * parado)
	if ocupadas and not punhos then
		-- A foice também ocupa as duas, e a lâmina pende
		corpo.laminaX -= 9 * peso * bracos
		corpo.armXR -= 5 * peso
		return
	elseif ocupadas then
		-- As duas mãos estão ocupadas: nenhuma segura o ferimento, e o arco só pende mais
		corpo.armXL -= 12 * peso
		corpo.armXR -= 8 * peso
		corpo.arcoX -= 10 * peso
		return
	elseif punhos then
		-- Só o punho direito continua no alto
		ir(corpo, { armXR = 108 + atraso * 2, armYR = 34 }, peso * bracos)
		corpo.armXR -= 12 * peso * andando
	else
		-- A ponta da espada pesa e cai
		ir(corpo, {
			armXR = 27 + atraso * 1.8, armYR = 4, armZR = 12, elbowR = 52 + respiro * 2,
			laminaX = -7 + atraso * 2.6, laminaY = 16 + balanco * 3,
		}, peso * bracos)
	end
	-- Andando, os braços da guarda também largam a frente para segurar o ferimento
	segurar(corpo, peso * (1 - 0.3 * noAr) * math.clamp(math.max(bracos, andando), 0, 1), respiro * 1.5)
end

function Ferido.bloqueio(personagem: Model, corpo: Pose, bloqueio: number)
	local w = Ferido.peso(personagem) * bloqueio
	corpo.crouch += 0.05 * w
	corpo.pitch -= 4 * w
	corpo.headX += 2 * w
end

-- No golpe o tronco e o braço que acerta ficam como são: o alcance é medido na lâmina de verdade
-- "peso" = quanto o golpe manda no corpo; "instante" e "golpe" vêm do Golpe.atual
function Ferido.golpe(personagem: Model, corpo: Pose, peso: number, punhos: boolean, instante: number?, golpe: any)
	local estado = estados[personagem]
	if not estado then
		return
	end
	-- Cada golpe já parte do corpo ferido do quadro anterior: a variação entra de novo aos poucos, senão ela
	-- valeria duas vezes no primeiro quadro e o braço pularia ao emendar o combo
	if instante and (golpe ~= estado.golpe or instante < estado.instante - 0.03) then
		estado.desde = os.clock()
	end
	estado.golpe, estado.instante = golpe, instante or 0
	local w = estado.peso * peso * Quadros.suave(0, ENTRA_GOLPE, os.clock() - estado.desde)
	corpo.headX -= 5 * w
	if not punhos then
		segurar(corpo, 0.8 * w, 6)
	end
end

-- Passo do Q: chega mais pesado e afunda. "passo" = quanto ele manda no corpo;
-- "livre" = de mãos vazias, com a arma guardada
function Ferido.passo(personagem: Model, corpo: Pose, k: number, passo: number, livre: boolean?, ocupadas: boolean?)
	local w = Ferido.peso(personagem) * passo
	if w <= 0 then
		return
	end
	local chega = Quadros.suave(0.4, 0.7, k)
	corpo.crouch += 0.07 * chega * w
	corpo.pitch -= 7 * chega * w
	corpo.chestX -= (4 + 4 * chega) * w
	corpo.headX += (2 + 6 * chega) * w
	if not ocupadas then
		segurar(corpo, 0.9 * w, 4, livre)
	end
end

return Ferido
