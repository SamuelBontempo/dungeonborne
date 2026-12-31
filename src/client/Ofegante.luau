--!strict
-- Ofegante: o corpo de quem deixou o SP zerar (Attribute "Ofegante" do personagem, posto pelo
-- VigorService). Parado, se apoia nos joelhos e puxa o ar; andando, vai curvado e arrastado. Com a
-- espada na mão, a ponta descansa no chão. O Animacoes chama; a tela (Cansaco) respira no mesmo ritmo.

local Ofegante = {}

local ENTRA, SAI = 7, 4.5 -- rapidez com que o corpo desaba e se recompõe
local RITMO, CALMA = 9.5, 6 -- respiração no começo e no fim, em radianos por segundo
local ACALMA = 4 -- segundos até a respiração chegar no ritmo calmo

type Pose = { [string]: number }
type Estado = { alvo: number, peso: number, fase: number, tempo: number }

-- Referência forte de propósito: com chave fraca o Roblox pode esquecer o personagem no meio
local estados: { [Model]: Estado } = {}

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function Ofegante.ativo(personagem: Model): boolean
	return personagem:GetAttribute("Ofegante") == true
end

-- Quanto o cansaço aparece (0 a 1) e onde está a respiração (-1 soltou o ar, 1 encheu o peito)
function Ofegante.respiro(personagem: Model): (number, number)
	local estado = estados[personagem]
	if not estado then
		return 0, 0
	end
	return estado.peso, math.sin(estado.fase)
end

-- "livre" = quanto o corpo pode mostrar o cansaço (0 no meio de golpe, rolamento, no ar, sentado).
-- Muda a pose do quadro e devolve a direção da lâmina
function Ofegante.aplicar(personagem: Model, pose: Pose, lamina: CFrame?, andando: number, livre: number, dt: number, foice: boolean?): CFrame?
	local ativo = Ofegante.ativo(personagem)
	local estado = estados[personagem]
	if not estado then
		if not ativo then
			return lamina
		end
		estado = { alvo = 0, peso = 0, fase = 0, tempo = 0 }
		estados[personagem] = estado
		personagem.Destroying:Once(function()
			estados[personagem] = nil
		end)
	end
	-- Dois filtros seguidos: o corpo sai e chega sem tranco
	local passo = 1 - math.exp(-(if ativo then ENTRA else SAI) * 1.8 * dt)
	estado.alvo += ((if ativo then 1 else 0) - estado.alvo) * passo
	estado.peso += (estado.alvo - estado.peso) * passo
	estado.tempo += dt
	estado.fase += lerp(RITMO, CALMA, math.min(estado.tempo / ACALMA, 1)) * dt
	if not ativo and estado.peso < 0.002 then
		estados[personagem] = nil
		return lamina
	end

	local peso = estado.peso * livre
	local ar, atraso = math.sin(estado.fase), math.sin(estado.fase - 0.9)
	local cambaleia = math.sin(estado.fase * 0.23)

	-- Parado: mãos nos joelhos, costas subindo e descendo
	local parado: Pose = {
		x = cambaleia * 0.05, hop = 0, crouch = 0.1 - 0.022 * ar, plan = 0, bodyY = 0,
		pitch = -21 + 2.2 * ar, yaw = 0, roll = cambaleia * 1.5,
		chestX = -18 + 3.6 * ar, chestY = 0, chestZ = cambaleia * 1.5,
		headX = 4 + 6 * atraso, headY = cambaleia * 4, headZ = 0,
		legXR = -9, legXL = 15, legZR = 8, legZL = 8, liftR = 0, liftL = 0, footR = 0, footL = 0,
		armXR = 44 - 5 * ar, armYR = 0, armZR = 7 + 2.5 * ar,
		armXL = 44 - 5 * ar, armYL = 0, armZL = 7 + 2.5 * ar,
		elbowR = 26 + 7 * ar, elbowL = 26 + 7 * ar, cotR = 44, cotL = 44,
		puxaR = 0, puxaL = 0,
	}
	-- Andando: as pernas são as do passo; o resto pende para a frente
	local curvado: Pose = {
		pitch = pose.pitch - 9 + 1.2 * ar, roll = pose.roll * 1.5,
		chestX = pose.chestX - 13 + 3 * ar, chestY = pose.chestY * 0.6, chestZ = pose.chestZ * 1.5,
		headX = 7 + 5 * atraso, headY = pose.headY * 0.6,
		armXR = 24 + pose.armXR * 0.35 - 3 * ar, armYR = 0, armZR = 6 + 2 * ar,
		armXL = 24 + pose.armXL * 0.35 - 3 * ar, armYL = 0, armZL = 6 + 2 * ar,
		elbowR = 24 + 4 * ar, elbowL = 24 + 4 * ar, cotR = 12, cotL = 12,
		puxaR = 0, puxaL = 0,
	}
	for campo, valor in parado do
		local alvo = lerp(valor, curvado[campo] or pose[campo], andando)
		pose[campo] = lerp(pose[campo], alvo, peso)
	end

	if lamina then
		local descansa = CFrame.fromEulerAnglesYXZ(math.rad(lerp(-24, -17, andando)), math.rad(lerp(-6, -10, andando)), 0)
		if foice then
			-- A foice vira apoio: em pé, com o pé do cabo no chão e a lâmina por cima dele
			descansa = CFrame.fromEulerAnglesYXZ(math.rad(lerp(84, 98, andando)), math.rad(8), math.rad(-10))
		end
		return lamina:Lerp(descansa, peso)
	end
	return nil
end

return Ofegante
