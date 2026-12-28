--!strict
-- Saque: tempos, poses e modelo da espada na mão. A tecla fica no Espada; o Animacoes chama
-- aplicar() e posicionar() a cada quadro, para todos os jogadores.
-- O progresso vai de 0 (guardada) a 1 (em punho) e pode voltar no meio do caminho.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Saque = {}

Saque.Atributo = "EspadaSacada" -- no personagem, escrito pelo servidor
Saque.Junta = "PunhoEspada" -- Motor6D entre a mão direita e a espada

local TEMPO_SACAR = 0.5
local TEMPO_GUARDAR = 0.42
local NO_QUADRIL = 0.34 -- progresso em que a mão alcança a cintura e a espada aparece
local PASSOU = 0.66 -- fim do arco do saque, com o braço aberto

-- Mão a 0.72 do centro do braço. Sem giro no punho a lâmina aponta para a frente do braço
-- (-Z), com o fio para cima e para baixo
local MAO = CFrame.new(0, -0.72, 0)
local ENCAIXE = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, -Vector3.zAxis, -Vector3.xAxis)

type Pose = { [string]: number }

export type Movimento = {
	tempo: number,
	andando: number, -- todos de 0 a 1
	correndo: number,
	rolando: number,
	ocupado: number, -- sentado ou escalando: a espada some e os braços ficam livres
}

type Estado = {
	progresso: number,
	correndo: number,
	pedido: boolean?, -- escolha do próprio jogador, sem esperar o servidor
	espada: Model?,
}

-- Mesma convenção das poses do Animacoes. laminaX = ponta para cima, laminaY = ponta para a esquerda
local CAMPOS = { "armXR", "armYR", "armZR", "armXL", "armZL", "chestY", "headY", "laminaX", "laminaY" }

local estados: { [Model]: Estado } = setmetatable({}, { __mode = "k" }) :: any

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function estadoDe(personagem: Model): Estado
	local atual: Estado? = estados[personagem]
	if atual then
		return atual
	end
	local novo: Estado = { progresso = 0, correndo = 0 }
	estados[personagem] = novo
	return novo
end

function Saque.sacada(personagem: Model): boolean
	local pedido = estadoDe(personagem).pedido
	if pedido ~= nil then
		return pedido
	end
	return personagem:GetAttribute(Saque.Atributo) == true
end

function Saque.pedir(personagem: Model, sacada: boolean)
	estadoDe(personagem).pedido = sacada
end

local function montar(personagem: Model): Model?
	local braco = personagem:FindFirstChild("Right Arm")
	local pasta = ReplicatedStorage:FindFirstChild("Equipamentos")
	local modelo = pasta and pasta:FindFirstChild("EspadaMedieval")
	if not braco or not modelo then
		return nil
	end
	local espada = modelo:Clone() :: Model
	local cabo = espada:FindFirstChild("Cabo") :: BasePart
	for _, peca in espada:GetChildren() do
		if peca:IsA("BasePart") then
			peca.Anchored = false
			if peca ~= cabo then
				local solda = Instance.new("Weld")
				solda.Part0 = cabo
				solda.Part1 = peca
				solda.C0 = cabo.CFrame:ToObjectSpace(peca.CFrame)
				solda.Parent = peca
			end
		end
	end
	local punho = Instance.new("Motor6D")
	punho.Name = Saque.Junta
	punho.Part0 = braco :: BasePart
	punho.Part1 = cabo
	punho.C0 = MAO
	punho.C1 = ENCAIXE:Inverse()
	punho.Parent = cabo
	return espada
end

local function mostrar(personagem: Model, estado: Estado, visivel: boolean)
	if visivel and not estado.espada then
		estado.espada = montar(personagem)
	end
	local espada = estado.espada
	local pai = if visivel then personagem else nil
	if espada and espada.Parent ~= pai then
		espada.Parent = pai
	end
end

-- Espada em punho: parado e andando ela aponta para a frente; correndo fica para trás, ao lado do corpo
local function emPunho(pose: Pose, mov: Movimento, correndo: number): Pose
	local andando = mov.andando
	local respiro = math.sin(mov.tempo * 1.9 - 0.7)
	return {
		armXR = lerp(24, lerp(16, -20, correndo), andando) + pose.armXR * 0.3,
		armYR = lerp(6, 0, andando),
		armZR = lerp(9, lerp(8, 17, correndo), andando) + respiro * 0.8,
		armXL = pose.armXL,
		armZL = pose.armZL,
		chestY = pose.chestY,
		headY = pose.headY,
		laminaX = lerp(28 + respiro * 2, lerp(16, -12, correndo), andando) + pose.armXR * 0.12,
		laminaY = lerp(12, lerp(8, -158, correndo), andando),
	}
end

-- Curva que passa pelos quadros do saque sem parar neles
local function curva(k: number, a: number, b: number, c: number, d: number): number
	local t0, t1, v0, v1, m0, m1
	local inclinacaoB = (c - a) / PASSOU
	local inclinacaoC = (d - b) / (1 - NO_QUADRIL)
	if k < NO_QUADRIL then
		t0, t1, v0, v1, m0, m1 = 0, NO_QUADRIL, a, b, 0, inclinacaoB
	elseif k < PASSOU then
		t0, t1, v0, v1, m0, m1 = NO_QUADRIL, PASSOU, b, c, inclinacaoB, inclinacaoC
	else
		t0, t1, v0, v1, m0, m1 = PASSOU, 1, c, d, inclinacaoC, 0
	end
	local trecho = t1 - t0
	local u = (k - t0) / trecho
	local u2, u3 = u * u, u * u * u
	return (2 * u3 - 3 * u2 + 1) * v0 + (u3 - 2 * u2 + u) * m0 * trecho
		+ (3 * u2 - 2 * u3) * v1 + (u3 - u2) * m1 * trecho
end

-- Escreve os braços em "pose" e devolve para onde a lâmina aponta, no espaço do personagem
-- (nil se a espada não está na mão)
function Saque.aplicar(personagem: Model, pose: Pose, mov: Movimento, dt: number): CFrame?
	local sacada = Saque.sacada(personagem)
	local estado = estados[personagem]
	local passo = if sacada then dt / TEMPO_SACAR else -dt / TEMPO_GUARDAR
	local k = math.clamp(estado.progresso + passo, 0, 1)
	estado.progresso = k
	estado.correndo += (mov.correndo * mov.andando - estado.correndo) * (1 - math.exp(-9 * dt))

	local visivel = k >= NO_QUADRIL and mov.ocupado < 0.5
	mostrar(personagem, estado, visivel)
	if k <= 0 then
		return nil
	end

	local punho = emPunho(pose, mov, estado.correndo)
	local quadril: Pose = { -- mão direita na cintura, do lado esquerdo
		armXR = 52, armYR = 62, armZR = 0, armXL = -14, armZL = 14,
		chestY = pose.chestY + 20, headY = pose.headY - 14, laminaX = -24, laminaY = 128,
	}
	local aberto: Pose = { -- fim do arco, braço aberto para a direita
		armXR = 74, armYR = -26, armZR = 6, armXL = -20, armZL = 20,
		chestY = pose.chestY - 14, headY = pose.headY + 10, laminaX = 8, laminaY = -38,
	}
	-- Rolando ou ocupado, os braços seguem a pose de lá
	local peso = (1 - mov.rolando) * (1 - mov.ocupado)
	local lamina: Pose = {}
	for _, campo in CAMPOS do
		local natural = pose[campo] or quadril[campo]
		local valor = curva(k, natural, quadril[campo], aberto[campo], punho[campo])
		if pose[campo] then
			pose[campo] = lerp(natural, valor, peso)
		else
			lamina[campo] = valor
		end
	end
	if not visivel then
		return nil
	end
	-- No rolamento a lâmina fica de lado, paralela ao eixo do giro, para não bater no chão
	local x = lerp(lamina.laminaX, 0, mov.rolando)
	local y = lerp(lamina.laminaY, -90, mov.rolando)
	return CFrame.fromEulerAnglesYXZ(math.rad(x), math.rad(y), 0)
end

-- "braco" é a posição do braço direito no espaço do personagem, já com a pose do quadro
function Saque.posicionar(personagem: Model, braco: CFrame, lamina: CFrame)
	local espada = estados[personagem].espada
	local punho = espada and espada:FindFirstChild(Saque.Junta, true)
	if punho and punho:IsA("Motor6D") then
		punho.Transform = braco.Rotation:Inverse() * lamina
	end
end

return Saque
