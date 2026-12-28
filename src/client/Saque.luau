--!strict
-- Saque: o corpo de quem usa a espada: sacar, guardar, ficar em guarda, bloquear, dar passos e golpes,
-- mais o modelo na mão. As teclas ficam no Espada, no Bloqueio e no Dash; o Animacoes chama
-- aplicar() e posicionar() a cada quadro, para todos os jogadores.
-- O progresso do saque vai de 0 (guardada) a 1 (em punho) e pode voltar no meio do caminho.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PosesEspada = require(script.Parent:WaitForChild("PosesEspada")) :: any
local Passo = require(script.Parent:WaitForChild("Passo")) :: any
local BrilhoEspada = require(script.Parent:WaitForChild("BrilhoEspada")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any

local Saque = {}

-- Atributos do personagem, escritos pelo servidor
Saque.Atributo = "EspadaSacada"
Saque.AtributoBloqueio = "Bloqueando"
Saque.AtributoImpacto = "ImpactoBloqueio" -- conta os golpes bloqueados
Saque.AtributoQuebra = "DefesaQuebrada" -- conta as vezes em que um golpe pesado abriu a guarda
Saque.Junta = "PunhoEspada" -- Motor6D entre a mão direita e a espada

local TEMPO_SACAR = 0.5
local TEMPO_GUARDAR = 0.42
local NO_QUADRIL = 0.34 -- progresso em que a mão alcança a cintura e a espada aparece
local PASSOU = 0.66 -- fim do arco do saque, com o braço aberto

-- Mão a 0.72 do centro do braço. Sem giro no punho a lâmina aponta para a frente do braço
-- (-Z), com o fio para cima e para baixo
local SOLTA_LEVA = 0.3 -- segundos que a espada ainda fica para trás depois do passo
local RASTRO = 0.13 -- segundos que o rastro do corte dura
local PONTA = 3.5 -- altura da ponta da lâmina, a partir do cabo
local RASTRO_LEVE = ColorSequence.new(Color3.fromHex("FFF3D6"), Color3.fromHex("C9D3E6"))
local RASTRO_PESADO = ColorSequence.new(Color3.fromHex("C8281E"), Color3.fromHex("5A0E12"))
local FIO_PESADO = ColorSequence.new(Color3.fromHex("FF6A50"), Color3.fromHex("B01E18"))
local LARGURA_FIO = 0.16
local MAO = CFrame.new(0, -0.72, 0)
local ENCAIXE = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, -Vector3.zAxis, -Vector3.xAxis)

type Pose = { [string]: number }

export type Movimento = {
	tempo: number,
	andando: number, -- todos de 0 a 1
	correndo: number,
	frente: number, -- direção do movimento vista pelo personagem: 1 = frente, 0 = lado, -1 = trás
	noAr: number,
	rolando: number,
	ocupado: number, -- sentado ou escalando: a espada some e os braços ficam livres
}

type Mola = { valor: number, velocidade: number }

type Estado = {
	progresso: number,
	guarda: Mola, -- quanto os braços estão na guarda; mais lento que as pernas
	tras: Mola, -- braço indo para a posição de corrida, com a espada para trás
	arrasto: Mola, -- a lâmina, que vai atrás do braço
	alerta: Mola, -- andando de lado ou de costas: a espada fica entre o corpo e o adversário
	noPasso: boolean, -- estava no meio de um passo no quadro anterior
	leva: number, -- 0 a 1: passo que saiu da corrida e leva a espada para trás do corpo
	soltaLeva: number, -- segundos até a corrida reassumir a espada depois do passo
	embalo: number, -- balanço do braço direito, atrasado: é o que move a ponta da espada
	quique: number, -- sobe e desce do corpo, também atrasado
	pedido: boolean?, -- escolha do próprio jogador, sem esperar o servidor
	pedidoBloqueio: boolean?,
	bloqueio: Mola,
	impacto: Mola,
	impactos: number, -- quantos já foram animados
	quebras: number, -- quantas quebras de defesa já foram animadas
	ultimo: Pose?, -- corpo do quadro anterior, de onde o próximo golpe parte
	espada: Model?,
	rastro: Trail?,
	fio: Trail?, -- risco fino na ponta, só nos pesados
	rastroPesado: boolean?, -- cor que o rastro está usando
	brilho: any?,
}

-- Campos que o arco do saque anima; o resto do corpo só vai entrando na guarda
local CAMPOS_SAQUE = { "armXR", "armYR", "armZR", "armXL", "armZL", "chestY", "headY", "laminaX", "laminaY" }
local doSaque: { [string]: boolean } = {}
for _, campo in CAMPOS_SAQUE do
	doSaque[campo] = true
end

-- Braços e lâmina mudam de posição com peso, sem acompanhar o tranco das pernas
local CAMPOS_BRACOS = { "armXR", "armYR", "armZR", "armXL", "armYL", "armZL", "laminaX", "laminaY", "laminaZ" }
local dosBracos: { [string]: boolean } = {}
for _, campo in CAMPOS_BRACOS do
	dosBracos[campo] = true
end

-- Braço da espada e lâmina: no passo que sai da corrida eles continuam para trás
local daEspada: { [string]: boolean } = {
	armXR = true, armYR = true, armZR = true, laminaX = true, laminaY = true,
}

local estados: { [Model]: Estado } = setmetatable({}, { __mode = "k" }) :: any

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function estadoDe(personagem: Model): Estado
	local atual: Estado? = estados[personagem]
	if atual then
		return atual
	end
	local novo: Estado = {
		progresso = 0, embalo = 0, quique = 0, noPasso = false, leva = 0, soltaLeva = 0,
		guarda = { valor = 1, velocidade = 0 }, tras = { valor = 0, velocidade = 0 },
		arrasto = { valor = 0, velocidade = 0 }, alerta = { valor = 0, velocidade = 0 },
		bloqueio = { valor = 0, velocidade = 0 }, impacto = { valor = 0, velocidade = 0 },
		impactos = (personagem:GetAttribute(Saque.AtributoImpacto) :: number?) or 0,
		quebras = (personagem:GetAttribute(Saque.AtributoQuebra) :: number?) or 0,
	}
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

-- Já dá para bloquear: a espada saiu da cintura
function Saque.pronta(personagem: Model): boolean
	return Saque.sacada(personagem) and estadoDe(personagem).progresso >= PASSOU
end

function Saque.bloqueando(personagem: Model): boolean
	local pedido = estadoDe(personagem).pedidoBloqueio
	if pedido ~= nil then
		return pedido
	end
	return personagem:GetAttribute(Saque.AtributoBloqueio) == true
end

function Saque.pedirBloqueio(personagem: Model, bloqueando: boolean)
	estadoDe(personagem).pedidoBloqueio = bloqueando
end

-- Cabo da espada que está na mão (a lâmina sai dele em +Y), ou nil
function Saque.cabo(personagem: Model): BasePart?
	local espada = estadoDe(personagem).espada
	return if espada and espada.Parent then espada:FindFirstChild("Cabo") :: BasePart? else nil
end

-- Rastro claro que a lâmina deixa durante o corte
local function criarRastro(cabo: BasePart): Trail
	local base, ponta = Instance.new("Attachment"), Instance.new("Attachment")
	base.Position = Vector3.new(0, 1.5, 0)
	ponta.Position = Vector3.new(0, PONTA, 0)
	base.Parent = cabo
	ponta.Parent = cabo
	local rastro = Instance.new("Trail")
	rastro.Attachment0 = base
	rastro.Attachment1 = ponta
	rastro.Lifetime = RASTRO
	rastro.MinLength = 0
	rastro.LightEmission = 0.5
	rastro.LightInfluence = 0.3
	rastro.Color = RASTRO_LEVE
	rastro.Transparency = NumberSequence.new(0.55, 1)
	rastro.Enabled = false
	rastro.Parent = cabo
	return rastro
end

-- Risco fino na ponta da lâmina, que afina até sumir. Só nos golpes pesados
local function criarFio(cabo: BasePart, ponta: Attachment): Trail
	local base = Instance.new("Attachment")
	base.Position = Vector3.new(0, PONTA - LARGURA_FIO, 0)
	base.Parent = cabo
	local fio = Instance.new("Trail")
	fio.Name = "Fio"
	fio.Attachment0 = base
	fio.Attachment1 = ponta
	fio.Lifetime = RASTRO * 1.6
	fio.MinLength = 0
	fio.LightEmission = 0.3
	fio.LightInfluence = 0.2
	fio.Color = FIO_PESADO
	fio.Transparency = NumberSequence.new(0.2, 1)
	fio.WidthScale = NumberSequence.new(1, 0.1)
	fio.Enabled = false
	fio.Parent = cabo
	return fio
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
		local nova = montar(personagem)
		estado.espada = nova
		local cabo = nova and nova:FindFirstChild("Cabo")
		estado.rastro = if cabo then criarRastro(cabo :: BasePart) else nil
		local rastro = estado.rastro
		estado.fio = if cabo and rastro then criarFio(cabo :: BasePart, rastro.Attachment1 :: Attachment) else nil
		estado.brilho = if cabo then BrilhoEspada.novo(cabo :: BasePart) else nil
	end
	local espada = estado.espada
	local pai = if visivel then personagem else nil
	if espada and espada.Parent ~= pai then
		espada.Parent = pai
	end
end

-- Mola em passos pequenos, para se comportar igual em qualquer FPS
local function moverMola(mola: Mola, alvo: number, rigidez: number, amortecimento: number, dt: number)
	local resta = dt
	while resta > 0 do
		local h = math.min(resta, 1 / 120)
		mola.velocidade += ((alvo - mola.valor) * rigidez - mola.velocidade * amortecimento) * h
		mola.valor += mola.velocidade * h
		resta -= h
	end
end

-- pesoBracos: só para os campos de CAMPOS_BRACOS, quando eles entram em outro ritmo
local function misturar(alvo: Pose, outra: Pose, peso: number, pesoBracos: number?)
	for campo, valor in outra do
		alvo[campo] = lerp(alvo[campo], valor, if pesoBracos and dosBracos[campo] then pesoBracos else peso)
	end
end

-- Corpo inteiro com a espada na mão, partindo da pose que o Animacoes já calculou
local function emPunho(personagem: Model, estado: Estado, pose: Pose, mov: Movimento): Pose
	local tras, arrasto, t = estado.tras.valor, estado.arrasto.valor, mov.tempo
	local corpo = table.clone(pose)
	corpo.laminaZ = 0

	-- Andando o braço pende solto, com a ponta baixa na frente. Correndo a espada fica para trás:
	-- o braço abre e recua, e a lâmina varre baixo por fora da perna, sempre atrás dele
	local abre = math.sin(math.pi * math.clamp(tras, 0, 1))
	local varre = math.sin(math.pi * math.clamp(arrasto, 0, 1))
	corpo.armXR = lerp(9, -24, tras) + pose.armXR * lerp(0.5, 0.34, tras)
	corpo.armYR = -14 * abre
	corpo.armZR = lerp(8, 17, tras) + 20 * abre
	corpo.laminaX = -20 - 6 * varre + estado.embalo * lerp(0.3, -0.16, arrasto)
		- estado.quique * lerp(20, 38, arrasto)
	corpo.laminaY = lerp(-3, -161, arrasto) + estado.embalo * lerp(0.12, 0.2, arrasto)
	-- O ombro da espada fica um pouco atrás e o olhar continua na frente
	corpo.chestY = pose.chestY * lerp(1, 0.85, tras) - 8 * tras
	corpo.headY = pose.headY * lerp(1, 0.85, tras) + 7 * tras

	-- De lado ou de costas não faz sentido arrastar a espada: a ponta fica no adversário, com o
	-- braço acompanhando os passos, e o tronco não se joga para trás
	local alerta = estado.alerta.valor
	if math.abs(alerta) > 0.001 then
		local ritmo = lerp(0.12, 0.2, mov.correndo)
		local solto: Pose = {
			pitch = pose.pitch * 0.4 - 3, chestX = pose.chestX * 0.3 - 3,
			chestY = pose.chestY * 0.35 - 8, headY = pose.headY * 0.35 + 7,
			armXR = 44 + estado.embalo * ritmo - estado.quique * 24, armYR = 8, armZR = 11,
			armXL = 34 + pose.armXL * 0.3, armYL = -14, armZL = 18 + estado.quique * 20,
			laminaX = 34 - estado.quique * 34, laminaY = 10 + estado.embalo * 0.1,
		}
		solto.headX = -(solto.pitch + solto.chestX) * 0.85
		misturar(corpo, solto, alerta)
	end

	-- Parado: em guarda, respirando. A ponta da espada chega um pouco depois do corpo
	local parado = (1 - mov.andando) * (1 - mov.noAr)
	local bracosEmGuarda = estado.guarda.valor
	if parado > 0.001 or bracosEmGuarda > 0.001 then
		local guarda = table.clone(PosesEspada.GUARDA) :: Pose
		local respiro, atraso, balanco = math.sin(t * 2.1), math.sin(t * 2.1 - 0.8), math.sin(t * 0.9)
		guarda.crouch += 0.016 * (1 - respiro)
		guarda.x += balanco * 0.035
		guarda.chestX += respiro * 1.3
		guarda.headX -= atraso * 1.2
		guarda.yaw += balanco * 1.2
		guarda.armXR += atraso * 2
		guarda.armXL += atraso * 2.4
		guarda.armZL += respiro * 1.5
		guarda.laminaX += atraso * 2.6
		guarda.laminaY += math.sin(t * 1.05 - 0.5) * 2.4
		misturar(corpo, guarda, parado, bracosEmGuarda)
	end

	local bloqueio = estado.bloqueio.valor
	if math.abs(bloqueio) > 0.001 then
		misturar(corpo, PosesEspada.BLOQUEIO_BASE, bloqueio * parado)
		corpo.crouch += 0.05 * bloqueio * (1 - parado) * (1 - mov.noAr)
		corpo.pitch -= 4 * bloqueio * (1 - parado)
		misturar(corpo, PosesEspada.BLOQUEIO_CIMA, bloqueio)
		-- A cabeça continua olhando reto por cima da lâmina
		corpo.headX = lerp(corpo.headX, -(corpo.pitch + corpo.chestX) * 0.8, bloqueio)
		corpo.headY = lerp(corpo.headY, -(corpo.yaw + corpo.chestY) * 0.95, bloqueio)
	end

	-- Golpe bloqueado: os braços cedem e o tronco vai para trás
	local impacto = estado.impacto.valor
	if math.abs(impacto) > 0.001 then
		corpo.crouch += math.max(impacto, 0) * 0.06
		corpo.pitch += impacto * 9
		corpo.chestX += impacto * 7
		corpo.headX -= impacto * 9
		corpo.armXR -= impacto * 11
		corpo.armXL -= impacto * 11
		corpo.laminaX += impacto * 9
	end

	local golpe = Golpe.peso(personagem)
	if golpe > 0 then
		-- No ar as pernas continuam no pulo; só a parte de cima corta
		local ar = mov.noAr
		local livre = if ar > 0.01 then table.clone(corpo) else nil
		misturar(corpo, Golpe.pose(personagem, estado.ultimo or corpo), golpe)
		if livre then
			for _, campo in { "hop", "crouch", "legXR", "legXL", "legZR", "legZL", "liftR", "liftL" } do
				corpo[campo] = lerp(corpo[campo], livre[campo], ar)
			end
		end
	end

	local instante = Passo.instante(personagem)
	if instante then
		-- Saindo da corrida, a espada vem de trás para a frente durante o passo, não de uma vez
		local peso = Passo.peso(instante)
		-- A espada entra no passo um pouco depois das pernas, sem estalo
		local entra = math.clamp(instante / 0.3, 0, 1)
		local daVez = peso * (1 - math.clamp(arrasto, 0, 1)) * entra * entra * (3 - 2 * entra)
		local passo = Passo.pose(personagem, instante)
		if estado.leva > 0 then
			-- Para a frente vindo da corrida, só o resto do corpo dá o passo: a espada vai no embalo
			for campo in daEspada do
				passo[campo] = lerp(passo[campo], corpo[campo], estado.leva)
			end
			passo.armXR = lerp(passo.armXR, -32, estado.leva)
			passo.armZR = lerp(passo.armZR, 20, estado.leva)
			daVez = lerp(daVez, peso, estado.leva)
		end
		misturar(corpo, passo, peso, daVez)
	end
	estado.ultimo = corpo
	return corpo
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
	-- Durante o passo o Animacoes conta o corpo como parado; sem isto a espada sairia da posição de
	-- corrida e voltaria. Vale até a corrida reassumir
	local noPasso = Passo.instante(personagem) ~= nil
	if noPasso and not estado.noPasso then
		estado.leva = math.clamp(estado.tras.valor, 0, 1) * math.clamp((Passo.frente(personagem) - 0.1) / 0.5, 0, 1)
		estado.soltaLeva = SOLTA_LEVA
	elseif not noPasso and estado.leva > 0 then
		estado.soltaLeva -= if mov.andando < 0.1 then dt * 3 else dt -- parou: volta logo para a guarda
		if estado.soltaLeva <= 0 or Golpe.atual(personagem) then
			estado.leva = 0
		end
	end
	estado.noPasso = noPasso
	-- Vindo da corrida, primeiro a espada volta para a frente e só depois sobe para a guarda
	local livre = 1 - 0.75 * math.clamp(estado.arrasto.valor, 0, 1)
	moverMola(estado.guarda, (1 - mov.andando) * (1 - mov.noAr) * livre * (1 - estado.leva), 110, 21, dt)
	local paraFrente = math.clamp((mov.frente - 0.1) / 0.5, 0, 1)
	moverMola(estado.tras, math.max(mov.correndo * mov.andando * paraFrente, estado.leva), 90, 19, dt)
	moverMola(estado.alerta, (1 - paraFrente) * mov.andando * (1 - mov.noAr) * (1 - estado.leva), 100, 20, dt)
	moverMola(estado.arrasto, estado.tras.valor, 190, 21, dt)
	local atraso = 1 - math.exp(-11 * dt)
	estado.embalo += (pose.armXR - estado.embalo) * atraso
	estado.quique += (pose.bodyY - estado.quique) * atraso

	-- Entra rápido e passa um pouco do ponto; sai mais devagar
	local bloqueando = sacada and Saque.bloqueando(personagem) and not Passo.instante(personagem)
	if bloqueando then
		moverMola(estado.bloqueio, 1, 900, 40, dt)
	else
		moverMola(estado.bloqueio, 0, 320, 34, dt)
	end
	local impactos = (personagem:GetAttribute(Saque.AtributoImpacto) :: number?) or 0
	if impactos ~= estado.impactos then
		estado.impactos = impactos
		estado.impacto.velocidade = 46
	end
	moverMola(estado.impacto, 0, 380, 24, dt)
	local quebras = (personagem:GetAttribute(Saque.AtributoQuebra) :: number?) or 0
	if quebras ~= estado.quebras then
		estado.quebras = quebras
		Golpe.iniciar(personagem, "Quebrada")
	end

	local visivel = k >= NO_QUADRIL and mov.ocupado < 0.5
	mostrar(personagem, estado, visivel)
	if k <= 0 then
		estado.ultimo = nil
		return nil
	end
	local pesado, carga, desdeCheia, desdeSaida = Golpe.sinais(personagem)
	if estado.brilho then
		estado.brilho:atualizar(carga, desdeCheia, desdeSaida)
	end
	local rastro = estado.rastro
	if rastro then
		if Golpe.cortando(personagem) and estado.rastroPesado ~= pesado then
			estado.rastroPesado = pesado
			rastro.Color = if pesado then RASTRO_PESADO else RASTRO_LEVE
			rastro.Transparency = NumberSequence.new(if pesado then 0.68 else 0.55, 1)
			rastro.WidthScale = NumberSequence.new(1, if pesado then 0.35 else 1)
			rastro.LightEmission = if pesado then 0.2 else 0.5 -- claro demais o vermelho vira rosa
			rastro.Lifetime = if pesado then RASTRO * 1.3 else RASTRO
		end
		rastro.Enabled = visivel and Golpe.cortando(personagem)
		local ponta, fio = rastro.Attachment1, estado.fio
		if ponta then
			ponta.Position = Vector3.new(0, PONTA + Golpe.alcance(personagem), 0)
		end
		if fio then
			fio.Enabled = rastro.Enabled and pesado
			if ponta and fio.Attachment0 then
				fio.Attachment0.Position = ponta.Position - Vector3.yAxis * LARGURA_FIO
			end
		end
	end

	local corpo = emPunho(personagem, estado, pose, mov)
	local quadril: Pose = { -- mão direita na cintura, do lado esquerdo
		armXR = 52, armYR = 62, armZR = 0, armXL = -14, armZL = 14,
		chestY = pose.chestY + 20, headY = pose.headY - 14, laminaX = -24, laminaY = 128,
	}
	local aberto: Pose = { -- fim do arco, braço aberto para a direita
		armXR = 74, armYR = -26, armZR = 6, armXL = -20, armZL = 20,
		chestY = pose.chestY - 14, headY = pose.headY + 10, laminaX = 8, laminaY = -38,
	}
	-- Rolando ou ocupado, o corpo segue a pose de lá
	local peso = (1 - mov.rolando) * (1 - mov.ocupado)
	for _, campo in CAMPOS_SAQUE do
		corpo[campo] = curva(k, pose[campo] or quadril[campo], quadril[campo], aberto[campo], corpo[campo])
	end
	local entrou = math.clamp((k - NO_QUADRIL) / (1 - NO_QUADRIL), 0, 1)
	entrou = entrou * entrou * (3 - 2 * entrou)
	for campo, natural in pose do
		pose[campo] = lerp(natural, corpo[campo], if doSaque[campo] then peso else peso * entrou)
	end
	if not visivel then
		return nil
	end
	-- No rolamento a lâmina fica de lado, paralela ao eixo do giro, para não bater no chão
	local x = lerp(corpo.laminaX, 0, mov.rolando)
	local y = lerp(corpo.laminaY, -90, mov.rolando)
	return CFrame.fromEulerAnglesYXZ(math.rad(x), math.rad(y), math.rad(corpo.laminaZ * entrou * (1 - mov.rolando)))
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
