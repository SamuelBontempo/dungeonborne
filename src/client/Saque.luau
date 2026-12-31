--!strict
-- Saque: o corpo de quem está em combate, com a espada ou desarmado: sacar, guardar, ficar em guarda,
-- bloquear, dar passos e golpes, mais o modelo na mão. As teclas ficam no Espada, no Bloqueio e no Dash; o Animacoes chama
-- aplicar() e posicionar() a cada quadro, para todos os jogadores.
-- O progresso do saque vai de 0 (guardada) a 1 (em punho) e pode voltar no meio do caminho.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Articulacoes = require(ReplicatedStorage:WaitForChild("Articulacoes")) :: any
local ArcoRegras = require(ReplicatedStorage:WaitForChild("Arco")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local Porte = require(script.Parent:WaitForChild("Porte")) :: any
local PosesEspada = require(script.Parent:WaitForChild("PosesEspada")) :: any
local PosesEscudo = require(script.Parent:WaitForChild("PosesEscudo")) :: any
local PosesFoice = require(script.Parent:WaitForChild("PosesFoice")) :: any
local PosesArco = require(script.Parent:WaitForChild("PosesArco")) :: any
local PosesPunhos = require(script.Parent:WaitForChild("PosesPunhos")) :: any
local Quadros = require(script.Parent:WaitForChild("Quadros")) :: any
local Passo = require(script.Parent:WaitForChild("Passo")) :: any
local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local Rastro = require(script.Parent:WaitForChild("Rastro"))
local BrilhoEspada = require(script.Parent:WaitForChild("BrilhoEspada")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Ferido = require(script.Parent:WaitForChild("Ferido")) :: any

local Saque = {}

-- Atributos do personagem, escritos pelo servidor
Saque.Atributo = "EspadaSacada"
Saque.AtributoArma = "Arma" -- id do item (Itens); nil = nada na mão direita, combate desarmado
Saque.AtributoBloqueio = "Bloqueando"
Saque.AtributoImpacto = "ImpactoBloqueio" -- conta os golpes bloqueados
Saque.AtributoQuebra = "DefesaQuebrada" -- conta as vezes em que um golpe pesado abriu a guarda
Saque.Junta = "PunhoEspada" -- Motor6D da espada (na mão ou no corpo) e o da bainha

local TEMPO_SACAR = 0.5
local TEMPO_GUARDAR = 0.42
local TEMPO_PUNHOS = 0.3 -- levantar ou baixar os punhos
local TEMPO_FOICE = 0.55 -- a foice vem das costas, por cima do ombro
local TEMPO_ARCO = 0.45 -- tirar o arco das costas ou devolver
local NO_QUADRIL = 0.34 -- progresso em que a mão alcança a cintura e pega a espada
local FORA_DA_BAINHA = 0.6 -- progresso em que a lâmina já saiu inteira da bainha
local ROLANDO = CFrame.new(0, -1.3, 0) -- no rolamento ela encolhe para junto do corpo
local PUXADA = 1.5 -- studs que ela desliza para fora antes de ir para a mão
local PASSOU = 0.66 -- fim do arco do saque, com o braço aberto

-- Sem giro no punho a lâmina aponta para a frente do antebraço
-- (-Z), com o fio para cima e para baixo
local ENTRA_PASSO, ENTRA_BRACOS = 0.3, 0.45 -- parte do passo em que o corpo ainda larga a pose de antes
local SOLTA_LEVA = 0.3 -- segundos que a espada ainda fica para trás depois do passo
local PONTA = 3.5 -- altura da ponta da lâmina, a partir do cabo
local PONTA_FOICE = 3.45 -- a cabeça da foice: o risco sai de onde a lâmina começa e acompanha a volta
local LARGA = 1.7 -- a partir de quantos studs do ombro a mão esquerda já largou o cabo da foice
local PEGA_PERTO, PE_DO_CABO, ALTO_DO_CABO = 0.5, -1.7, 2.7 -- entre onde ela pode correr, a partir da mão direita
local VOLTA_FOICE = Vector3.new(1.3, 0.5, 0.35) -- studs para fora do corpo no meio do caminho entre as costas e a mão
local TEMPO_PEGA = 0.13 -- segundos para a mão esquerda pegar ou largar o cabo
local MEDIR = 0.1 -- segundos depois de a roupa mudar para medir as costas: a troca inteira já terminou
local TEMPO_DEITA, TEMPO_LEVANTA = 0.12, 0.45 -- segundos para a foice deitar nas costas no rolamento e voltar
local VOLTA_ROLANDO = 0.68 -- instante do rolamento em que ela começa a voltar
local PONTA_ARCO = 1.95 -- a do arco, que também risca o ar nos golpes dele
local PUNHO = -Articulacoes.PUNHO -- do centro do antebraço à mão fechada
local MAO = Articulacoes.MAO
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
	antesDoPasso: Pose?, -- corpo no quadro em que o passo começou
	antesEscrito: boolean?, -- foice: a direção dele já foi escrita como a do corpo de agora
	leva: number, -- 0 a 1: passo que saiu da corrida e leva a espada para trás do corpo
	soltaLeva: number, -- segundos até a corrida reassumir a espada depois do passo
	embalo: number, -- balanço do braço direito, atrasado: é o que move a ponta da espada
	quique: number, -- sobe e desce do corpo, também atrasado
	punhos: boolean, -- em combate sem espada: com os punhos ou com o arco
	foice: boolean, -- com a foice, que é uma espada nas duas mãos e com outras poses (PosesFoice)
	costas: any, -- onde ela encosta nas costas (Porte.encostos)
	mudouEm: number?, -- quando a roupa mudou, se as costas ainda não foram medidas de novo
	deita: number,
	saiu: { voltas: number, giros: number, porCima: boolean }?, -- como a direção do golpe se escreve enquanto ele se desfaz
	arco: boolean, -- com o arco, que é do módulo ArcoMao; aqui fica só o corpo
	escudo: number, -- 0 a 1: luta com o escudo, com outras poses
	brilhoPunho: any?,
	brilhoEscudo: any?,
	pedidoArma: boolean?, -- se havia arma quando ele pediu
	pedido: boolean?, -- escolha do próprio jogador, sem esperar o servidor
	pedidoBloqueio: boolean?,
	bloqueio: Mola,
	impacto: Mola,
	impactos: number, -- quantos já foram animados
	quebras: number, -- quantas quebras de defesa já foram animadas
	atingido: number, -- e quantos golpes recebidos
	ultimo: Pose?, -- corpo do quadro anterior, de onde o próximo golpe parte
	penultimo: Pose?, -- e o de antes dele: os dois dizem a velocidade em que o corpo estava
	dtUltimo: number, -- segundos entre os dois
	dtQuadro: number,
	apoio: number, -- 0 a 1: quanto a mão esquerda está no cabo da foice
	espada: Model?,
	arma: string?, -- item de que "espada" foi feita
	naMao: boolean, -- false = no corpo, guardada
	lugar: any?, -- onde ela fica guardada (Porte)
	bainha: Model?,
	juntaBainha: Motor6D?,
	punho: Motor6D?,
	balanco: Mola, -- graus que a bainha levanta atrás
	rolando: number,
	brilho: any?,
}

-- Campos que o arco do saque anima; o resto do corpo só vai entrando na guarda
local CAMPOS_SAQUE = { "armXR", "armYR", "armZR", "elbowR", "cotR", "armXL", "armZL", "elbowL", "cotL", "chestY", "headY", "laminaX", "laminaY" }
local doSaque: { [string]: boolean } = {}
for _, campo in CAMPOS_SAQUE do
	doSaque[campo] = true
end

-- Braços e lâmina mudam de posição com peso, sem acompanhar o tranco das pernas
local CAMPOS_BRACOS = {
	"armXR", "armYR", "armZR", "elbowR", "cotR", "armXL", "armYL", "armZL", "elbowL", "cotL",
	"laminaX", "laminaY", "laminaZ", "puxaR", "puxaL", "pega", "segura", "desliza",
	"arcoX", "arcoY", "arcoZ", "arcoG", "flechaX", "flechaY", "flechaP",
}
local dosBracos: { [string]: boolean } = {}
for _, campo in CAMPOS_BRACOS do
	dosBracos[campo] = true
end

-- Braço da espada e lâmina: no passo que sai da corrida eles continuam para trás
local daEspada: { [string]: boolean } = {
	armXR = true, armYR = true, armZR = true, elbowR = true, cotR = true, laminaX = true, laminaY = true, laminaZ = true, desliza = true,
}

local estados: { [Model]: Estado } = setmetatable({}, { __mode = "k" }) :: any

-- A mão direita por cima do ombro, no cabo da foice, e ela passando para a frente
local PEGA_COSTAS: Pose = {
	armXR = 172, armYR = 6, armZR = 6, elbowR = 104, cotR = 24, armXL = 6, armZL = 16, elbowL = 40, cotL = 10,
	chestY = -12, headY = 10, laminaX = 118, laminaY = 18,
}
local PUXA_COSTAS: Pose = {
	armXR = 118, armYR = 2, armZR = 12, elbowR = 40, cotR = 20, armXL = 40, armZL = 14, elbowL = 50, cotL = 14,
	chestY = -4, headY = 4, laminaX = 92, laminaY = 34,
}

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function estadoDe(personagem: Model): Estado
	local atual: Estado? = estados[personagem]
	if atual then
		return atual
	end
	local novo: Estado = {
		punhos = false, arco = false, foice = false, costas = Porte.ENCOSTO_NU.foice, mudouEm = 0, deita = 0, escudo = 0, dtUltimo = 1 / 60, dtQuadro = 1 / 60, apoio = 0,
		naMao = false, balanco = { valor = 0, velocidade = 0 }, rolando = 0,
		progresso = 0, embalo = 0, quique = 0, noPasso = false, leva = 0, soltaLeva = 0,
		guarda = { valor = 1, velocidade = 0 }, tras = { valor = 0, velocidade = 0 },
		arrasto = { valor = 0, velocidade = 0 }, alerta = { valor = 0, velocidade = 0 },
		bloqueio = { valor = 0, velocidade = 0 }, impacto = { valor = 0, velocidade = 0 },
		impactos = (personagem:GetAttribute(Saque.AtributoImpacto) :: number?) or 0,
		quebras = (personagem:GetAttribute(Saque.AtributoQuebra) :: number?) or 0,
		atingido = (personagem:GetAttribute("Atingido") :: number?) or 0,
	}
	estados[personagem] = novo
	local function roupa(solda: Instance)
		if solda:IsA("Weld") and (not solda.Part0 or solda.Part0.Name == "Torso" or solda.Part0.Name == "Head") then
			novo.mudouEm = os.clock()
		end
	end
	personagem.DescendantAdded:Connect(roupa)
	personagem.DescendantRemoving:Connect(roupa)
	return novo
end

function Saque.sacada(personagem: Model): boolean
	local estado = estadoDe(personagem)
	local pedido = estado.pedido
	if pedido ~= nil then
		if estado.pedidoArma == (personagem:GetAttribute(Saque.AtributoArma) ~= nil) then
			return pedido
		end
		-- Equipou ou desequipou: sai do combate, e vale o que o servidor disser
		estado.pedido, estado.pedidoBloqueio = nil, nil
	end
	return personagem:GetAttribute(Saque.Atributo) == true
end

function Saque.pedir(personagem: Model, sacada: boolean)
	local estado = estadoDe(personagem)
	estado.pedido = sacada
	estado.pedidoArma = personagem:GetAttribute(Saque.AtributoArma) ~= nil
end

-- Que corpo a arma equipada pede: é punhos, é arco, é foice?
local function modo(personagem: Model): (boolean, boolean, boolean)
	local arco = ArcoRegras.naMao(personagem) ~= nil
	return arco or personagem:GetAttribute(Saque.AtributoArma) == nil, arco, Itens.comFoice(personagem)
end

-- O corpo ainda é o da arma que está equipada; se não, primeiro ele termina de guardar a outra
local function certo(personagem: Model, estado: Estado): boolean
	local punhos, arco, foice = modo(personagem)
	return estado.punhos == punhos and estado.arco == arco and estado.foice == foice
end

-- Sem arma equipada: em combate, luta com os punhos
function Saque.desarmado(personagem: Model): boolean
	return personagem:GetAttribute(Saque.AtributoArma) == nil
end

-- Já dá para bloquear e bater: a espada saiu da cintura, ou os punhos subiram
function Saque.pronta(personagem: Model): boolean
	local estado = estadoDe(personagem)
	return Saque.sacada(personagem) and certo(personagem, estado) and estado.progresso >= PASSOU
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

-- Para os sons: de 0 (guardada) a 1 (em punho), e se o que sobe são os punhos
function Saque.progresso(personagem: Model): number
	return estadoDe(personagem).progresso
end

function Saque.comPunhos(personagem: Model): boolean
	local estado = estadoDe(personagem)
	return estado.punhos and not estado.arco
end

-- O corpo é o de quem está com o arco nas mãos (ou o tirando das costas)
function Saque.comArco(personagem: Model): boolean
	return estadoDe(personagem).arco
end

-- O corpo é o de quem está com a foice nas mãos
function Saque.comFoice(personagem: Model): boolean
	return estadoDe(personagem).foice
end

-- O corpo do quadro anterior em combate, com os campos do que está nas mãos (PosesArco)
function Saque.corpo(personagem: Model): Pose?
	return estadoDe(personagem).ultimo
end

-- Para o Escudo: o quanto corre para a frente, o quanto bloqueia, o tranco do golpe segurado e quantos graus a
-- ponta da lâmina está para a esquerda
function Saque.sinais(personagem: Model): (number, number, number, number)
	local estado = estadoDe(personagem)
	local lado = if estado.ultimo and not estado.punhos then estado.ultimo.laminaY or 0 else 0
	return math.clamp(estado.tras.valor, 0, 1), estado.bloqueio.valor, estado.impacto.valor, lado
end

-- Cabo da espada que está na mão (a lâmina sai dele em +Y), ou nil
function Saque.cabo(personagem: Model): BasePart?
	local espada = estadoDe(personagem).espada
	return if espada and espada.Parent and estadoDe(personagem).naMao then espada:FindFirstChild("Cabo") :: BasePart? else nil
end

local function descartar(estado: Estado)
	if estado.espada then
		estado.espada:Destroy()
	end
	if estado.bainha then
		estado.bainha:Destroy()
	end
	estado.espada, estado.punho, estado.brilho = nil, nil, nil
	estado.bainha, estado.juntaBainha = nil, nil
end

local function juntar(membro: BasePart, peca: BasePart, c0: CFrame, c1: CFrame): Motor6D
	local junta = Instance.new("Motor6D")
	junta.Name = Saque.Junta
	junta.Part0 = membro
	junta.Part1 = peca
	junta.C0 = c0
	junta.C1 = c1
	junta.Parent = peca
	return junta
end

local function montar(personagem: Model, estado: Estado, arma: string)
	local item = Itens.obter(arma)
	local lugar = Porte.lugar(arma)
	local braco = personagem:FindFirstChild("Right Forearm") :: BasePart?
	local membro = lugar and personagem:FindFirstChild(lugar.membro) :: BasePart?
	if not item or not braco or (lugar and not membro) then
		return
	end
	estado.arma = arma
	estado.lugar = lugar
	local espada, cabo = Porte.copiar(item.modelo, "Cabo")
	if espada and cabo then
		espada.Name = Porte.NomeArma
		estado.espada = espada
		estado.punho = juntar(braco, cabo, MAO, ENCAIXE:Inverse())
		estado.naMao = true
		estado.brilho = BrilhoEspada.novo(cabo, false, nil, item.foice)
	end
	local bainha, boca = Porte.copiar(item.bainha, "Boca")
	if bainha and boca and membro then
		bainha.Name = Porte.NomeBainha
		estado.bainha = bainha
		-- A bainha tem a mesma origem da arma, não o centro da peça "Boca"
		estado.juntaBainha = juntar(membro, boca, lugar.cf, boca.CFrame:Inverse())
		bainha.Parent = personagem
	end
end

-- Põe a arma na mão ou no corpo
local function segurar(personagem: Model, estado: Estado, naMao: boolean)
	local punho, lugar = estado.punho, estado.lugar
	if not punho or estado.naMao == naMao then
		return
	end
	estado.naMao = naMao
	if naMao then
		punho.Part0 = personagem:FindFirstChild("Right Forearm") :: BasePart
		punho.C0, punho.C1 = MAO, ENCAIXE:Inverse()
	elseif lugar then
		punho.Part0 = personagem:FindFirstChild(lugar.membro) :: BasePart
		punho.C0, punho.C1 = lugar.cf, CFrame.identity
	end
end

local function mostrar(personagem: Model, estado: Estado, naMao: boolean)
	-- Desequipada no meio do caminho, a arma antiga fica na mão até terminar de ser guardada
	local arma = personagem:GetAttribute(Saque.AtributoArma) :: string?
	if estado.arma and arma ~= estado.arma and (arma or not naMao) then
		descartar(estado)
		estado.arma = nil
	end
	if arma and not estado.arma and not ArcoRegras.naMao(personagem) then
		montar(personagem, estado, arma)
	end
	segurar(personagem, estado, naMao)
	-- As costas só importam com ela lá: medir varre a roupa inteira
	if not naMao and estado.lugar and estado.lugar.costas and estado.mudouEm and os.clock() - estado.mudouEm > MEDIR then
		estado.mudouEm, estado.costas = nil, Porte.encostos(personagem).foice
	end
	local espada = estado.espada
	-- Sem lugar no corpo, a arma guardada some
	local pai = if naMao or estado.lugar then personagem else nil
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

-- O golpe da foice acaba com a direção escrita do jeito dele, às vezes com uma volta a mais: aqui ela passa a ser escrita
-- como a da pose que volta. A escolha é feita uma vez, para não trocar no meio do caminho
local function desfazer(estado: Estado, dele: Pose, corpo: Pose)
	local saiu = estado.saiu
	if not saiu then
		local x, y, z = dele.laminaX, dele.laminaY, dele.laminaZ
		local copia: Pose = { laminaX = x, laminaY = y, laminaZ = z }
		Golpe.aproximar(copia, corpo, 360)
		local porCima = math.abs((copia.laminaY - y) % 360 - 180) < 1
		saiu = { porCima = porCima, voltas = copia.laminaY - y, giros = copia.laminaZ - z }
		estado.saiu = saiu
	end
	local atual = saiu :: any
	if atual.porCima then
		dele.laminaX = 180 - dele.laminaX
	end
	dele.laminaY += atual.voltas
	dele.laminaZ += atual.giros
end

-- Andando, correndo e parado com os punhos erguidos
local function comPunhos(estado: Estado, pose: Pose, mov: Movimento): Pose
	local corre, t = math.clamp(estado.tras.valor, 0, 1), mov.tempo
	local corpo = table.clone(pose)
	corpo.laminaX, corpo.laminaY, corpo.laminaZ = 0, 0, 0
	local guarda = PosesPunhos.GUARDA :: Pose
	if estado.escudo > 0.001 then
		guarda = table.clone(guarda)
		misturar(guarda, PosesEscudo.CORPO_SO, estado.escudo)
	end

	-- Andando a guarda acompanha os passos, um pouco mais baixa. Correndo os braços bombeiam curtos,
	-- de cotovelos bem dobrados
	local solto = estado.embalo -- balanço do braço direito; o esquerdo faz o contrário
	corpo.armXR = lerp(guarda.armXR - 10 + solto * 0.14, 8 + pose.armXR * 0.9, corre) - estado.quique * 26
	corpo.armXL = lerp(guarda.armXL - 8 - solto * 0.14, 8 + pose.armXL * 0.9, corre) - estado.quique * 26
	corpo.armYR = lerp(guarda.armYR - 6, 12, corre)
	corpo.armYL = lerp(guarda.armYL - 14, -12, corre)
	corpo.armZR, corpo.armZL = lerp(2, 8, corre), lerp(2, 8, corre)
	corpo.elbowR = lerp(guarda.elbowR - 6, pose.elbowR + 8, corre)
	corpo.elbowL = lerp(guarda.elbowL - 4, pose.elbowL + 8, corre)
	corpo.cotR, corpo.cotL = lerp(guarda.cotR, pose.cotR, corre), lerp(guarda.cotL, pose.cotL, corre)
	corpo.puxaR = lerp(guarda.puxaR, 0, corre)
	corpo.puxaL = lerp(guarda.puxaL, 0, corre)
	corpo.chestX -= 3 * (1 - corre)
	corpo.chestY = pose.chestY * lerp(0.45, 1, corre) - 6 * (1 - corre)
	corpo.headX += 2.5 * (1 - corre)
	-- Com o escudo, correr é uma investida: o corpo inclinado atrás dele, a mão direita bombeando
	local investe = corre * estado.escudo
	corpo.pitch -= 5 * investe
	corpo.chestX -= 3 * investe
	corpo.headX += 7 * investe
	corpo.headY = pose.headY * lerp(0.45, 1, corre) + 5 * (1 - corre)
	corpo.chestY = lerp(corpo.chestY, pose.chestY * 0.3 - 17, investe)
	corpo.headY = lerp(corpo.headY, pose.headY * 0.3 + 16, investe)

	-- Parado: em guarda, leve nos pés. O peso troca de uma perna para a outra e os punhos vêm atrás
	local parado = (1 - mov.andando) * (1 - mov.noAr)
	local bracos = estado.guarda.valor
	if parado > 0.001 or math.abs(bracos) > 0.001 then
		local pronta = table.clone(guarda)
		local sobe, atraso, balanco = math.sin(t * 5.2), math.sin(t * 5.2 - 0.9), math.sin(t * 2.6)
		pronta.crouch += 0.018 * (1 - sobe)
		pronta.x += balanco * 0.04
		pronta.roll += balanco * 0.8
		pronta.chestX += sobe * 0.8
		pronta.headX -= atraso * 0.8
		pronta.chestY += balanco * 1.6
		pronta.headY -= balanco * 1.6
		pronta.armXR += atraso * 1.8
		pronta.armXL += math.sin(t * 5.2 - 1.5) * 2.2
		pronta.elbowL -= math.sin(t * 2.6 - 0.8) * 5
		pronta.elbowR += math.sin(t * 2.6 - 0.8) * 4
		misturar(corpo, pronta, parado, bracos)
	end
	-- No ar os braços se abrem para equilibrar, como sem guarda
	for _, campo in CAMPOS_BRACOS do
		if pose[campo] then
			corpo[campo] = lerp(corpo[campo], pose[campo], 0.6 * mov.noAr)
		end
	end
	return corpo
end

-- Andando, correndo e parado com o arco numa mão e a flecha na outra
local function comArco(estado: Estado, pose: Pose, mov: Movimento): Pose
	local corre, t = math.clamp(estado.tras.valor, 0, 1), mov.tempo
	local corpo = table.clone(pose)
	corpo.laminaX, corpo.laminaY, corpo.laminaZ = 0, 0, 0
	for campo, valor in PosesArco.ANDANDO do
		corpo[campo] = lerp(valor, PosesArco.CORRENDO[campo], corre)
	end
	-- Os braços acompanham os passos, o do arco menos: ele pesa
	corpo.armXR += estado.embalo * lerp(0.3, 0.7, corre) - estado.quique * 24
	corpo.armXL += -estado.embalo * lerp(0.2, 0.42, corre) - estado.quique * 18
	corpo.elbowR += estado.embalo * 0.12
	corpo.arcoX += estado.quique * 26 - estado.embalo * 0.1
	corpo.arcoY -= estado.embalo * 0.12
	corpo.flechaX += estado.embalo * 0.14
	corpo.chestY = pose.chestY * lerp(0.6, 0.9, corre) - 7 * (1 - corre)
	corpo.headY = pose.headY * lerp(0.6, 0.9, corre) + 6 * (1 - corre)

	-- Parado: em guarda, respirando
	local parado = (1 - mov.andando) * (1 - mov.noAr)
	local bracos = estado.guarda.valor
	if parado > 0.001 or math.abs(bracos) > 0.001 then
		local guarda = table.clone(PosesArco.GUARDA) :: Pose
		local respiro, atraso, balanco = math.sin(t * 2.1), math.sin(t * 2.1 - 0.8), math.sin(t * 0.9)
		guarda.crouch += 0.016 * (1 - respiro)
		guarda.x += balanco * 0.035
		guarda.chestX += respiro * 1.3
		guarda.headX -= atraso * 1.2
		guarda.yaw += balanco * 1.2
		guarda.armXR += atraso * 2.2
		guarda.armXL += atraso * 1.8
		guarda.elbowR += respiro * 2.4
		guarda.elbowL += respiro * 1.6
		guarda.arcoX += atraso * 1.6
		guarda.arcoZ += math.sin(t * 1.05 - 0.5) * 1.8
		guarda.flechaX += atraso * 2
		misturar(corpo, guarda, parado, bracos)
	end
	-- No ar os braços abrem para equilibrar
	corpo.armZR += 16 * mov.noAr
	corpo.armZL += 12 * mov.noAr
	return corpo
end

-- Andando, correndo e parado com a espada na mão
local function comEspada(estado: Estado, pose: Pose, mov: Movimento): Pose
	local tras, arrasto, t = estado.tras.valor, estado.arrasto.valor, mov.tempo
	local corpo = table.clone(pose)
	corpo.laminaZ = 0

	-- Andando o braço pende solto, com a ponta baixa na frente. Correndo a espada fica para trás:
	-- o braço abre e recua, e a lâmina varre baixo por fora da perna, sempre atrás dele
	local abre = math.sin(math.pi * math.clamp(tras, 0, 1))
	local varre = math.sin(math.pi * math.clamp(arrasto, 0, 1))
	corpo.armXR = lerp(9, -30, tras) + pose.armXR * lerp(0.5, 0.42, tras)
	corpo.armYR = -14 * abre
	corpo.armZR = lerp(8, 17, tras) + 20 * abre
	corpo.elbowR = lerp(42, 22, tras) + estado.embalo * lerp(0.35, 0.2, tras) + 14 * abre
	corpo.cotR = 12
	corpo.laminaX = -20 - 6 * varre + estado.embalo * lerp(0.3, -0.16, arrasto)
		- estado.quique * lerp(20, 38, arrasto)
	corpo.laminaY = lerp(-3, -161, arrasto) + estado.embalo * lerp(0.12, 0.2, arrasto)
	-- O ombro da espada fica um pouco atrás e o olhar continua na frente
	corpo.chestY = pose.chestY * lerp(1, 0.85, tras) - 8 * tras
	corpo.headY = pose.headY * lerp(1, 0.85, tras) + 7 * tras

	-- Com o escudo ela não arrasta: vai armada na cintura, a ponta para a frente. Andando o braço acompanha os
	-- passos; correndo é uma investida, o corpo inclinado atrás do escudo e a estocada pronta
	if estado.escudo > 0.001 then
		local investe = math.clamp(tras, 0, 1)
		misturar(corpo, {
			pitch = pose.pitch - 5 * investe, chestX = pose.chestX - 3 * investe,
			chestY = pose.chestY * lerp(0.6, 0.3, investe) - lerp(8, 17, investe),
			headX = pose.headX + 7 * investe, headY = pose.headY * lerp(0.6, 0.3, investe) + lerp(7, 16, investe),
			armXR = lerp(22, -8, investe) + estado.embalo * lerp(0.3, 0.16, investe), armYR = 0,
			armZR = lerp(13, 17, investe),
			elbowR = lerp(84, 88, investe) + estado.embalo * 0.12, cotR = 12,
			laminaX = lerp(14, 4, investe) + estado.embalo * 0.07 - estado.quique * 22, laminaY = lerp(6, 4, investe),
		}, estado.escudo)
	end

	-- De lado ou de costas não faz sentido arrastar a espada: a ponta fica no adversário, com o
	-- braço acompanhando os passos, e o tronco não se joga para trás
	local alerta = estado.alerta.valor
	if math.abs(alerta) > 0.001 then
		local ritmo = lerp(0.12, 0.2, mov.correndo)
		local solto: Pose = {
			pitch = pose.pitch * 0.4 - 3, chestX = pose.chestX * 0.3 - 3,
			chestY = pose.chestY * 0.35 - 8, headY = pose.headY * 0.35 + 7,
			armXR = 44 + estado.embalo * ritmo - estado.quique * 24, armYR = 8, armZR = 11, elbowR = 72, cotR = 14,
			armXL = 34 + pose.armXL * 0.3, armYL = -14, armZL = 18 + estado.quique * 20, elbowL = 72, cotL = 14,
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
		misturar(guarda, PosesEscudo.CORPO, estado.escudo)
		local respiro, atraso, balanco = math.sin(t * 2.1), math.sin(t * 2.1 - 0.8), math.sin(t * 0.9)
		guarda.crouch += 0.016 * (1 - respiro)
		guarda.x += balanco * 0.035
		guarda.chestX += respiro * 1.3
		guarda.headX -= atraso * 1.2
		guarda.yaw += balanco * 1.2
		guarda.armXR += atraso * 2
		guarda.armXL += atraso * 2.4
		guarda.elbowR += respiro * 2
		guarda.elbowL += respiro * 2.6
		guarda.armZL += respiro * 1.5
		guarda.laminaX += atraso * 2.6
		guarda.laminaY += math.sin(t * 1.05 - 0.5) * 2.4
		misturar(corpo, guarda, parado, bracosEmGuarda)
	end
	return corpo
end

-- Andando, correndo e parado com a foice
local function comFoice(estado: Estado, pose: Pose, mov: Movimento): Pose
	local tras, arrasto, t = estado.tras.valor, estado.arrasto.valor, mov.tempo
	local corpo = table.clone(pose)
	corpo.puxaL, corpo.laminaZ = 0, 0
	-- Andando ela vai em pé, por fora do ombro; correndo cai para trás e vai arrastada, primeiro o braço e depois a lâmina
	for campo, valor in PosesFoice.ANDANDO do
		local lento = campo == "laminaX" or campo == "laminaY" or campo == "laminaZ"
		corpo[campo] = lerp(valor, PosesFoice.CORRENDO[campo], if lento then arrasto else tras)
	end
	-- De uma para a outra ela dá a volta por fora: reto, o cabo atravessaria o ombro
	local caminho = math.clamp(tras, 0, 1)
	local fora = 4 * caminho * (1 - caminho)
	corpo.laminaY -= PosesFoice.POR_FORA.graus * fora
	corpo.desliza += PosesFoice.POR_FORA.desliza * fora
	-- Ela pesa: o braço que a leva quase não balança
	corpo.armXR += estado.embalo * lerp(0.12, 0.3, tras) - estado.quique * 16
	corpo.elbowR += estado.embalo * 0.1
	corpo.laminaX += estado.embalo * lerp(0.06, -0.1, arrasto) + estado.quique * lerp(14, -30, arrasto)
	corpo.laminaY += estado.embalo * lerp(0.05, 0.16, arrasto)
	corpo.chestY = pose.chestY * lerp(0.7, 0.85, tras) - 7 * tras
	corpo.headY = pose.headY * lerp(0.7, 0.85, tras) + 6 * tras

	-- De lado ou de costas: as duas mãos nela, a lâmina entre o corpo e o adversário
	local alerta = estado.alerta.valor
	if math.abs(alerta) > 0.001 then
		local solto: Pose = {
			pitch = pose.pitch * 0.4 - 3, chestX = pose.chestX * 0.3 - 3,
			chestY = pose.chestY * 0.3 - 9, headY = pose.headY * 0.3 + 8,
		}
		solto.headX = -(solto.pitch + solto.chestX) * 0.85
		for _, campo in CAMPOS_BRACOS do
			solto[campo] = PosesFoice.GUARDA[campo]
		end
		solto.armXR += estado.embalo * 0.08 - estado.quique * 16
		solto.laminaX -= estado.quique * 24
		solto.laminaY += estado.embalo * 0.08
		misturar(corpo, solto, alerta)
	end

	-- Parado: em guarda, respirando. A lâmina, lá em cima, balança por último
	local parado = (1 - mov.andando) * (1 - mov.noAr)
	local bracos = estado.guarda.valor
	if parado > 0.001 or bracos > 0.001 then
		local guarda = table.clone(PosesFoice.GUARDA) :: Pose
		local respiro, atraso, balanco = math.sin(t * 1.9), math.sin(t * 1.9 - 0.8), math.sin(t * 0.85)
		guarda.crouch += 0.018 * (1 - respiro)
		guarda.x += balanco * 0.04
		guarda.chestX += respiro * 1.3
		guarda.headX -= atraso * 1.2
		guarda.yaw += balanco * 1.3
		guarda.armXR += atraso * 2
		guarda.elbowR += respiro * 1.6
		guarda.laminaX += atraso * 2.2
		guarda.laminaY += math.sin(t * 0.95 - 0.6) * 3
		misturar(corpo, guarda, parado, bracos)
		local volta = math.clamp(bracos, 0, 1)
		corpo.desliza += PosesFoice.POR_FORA.desliza * 4 * volta * (1 - volta) -- o pé do cabo passa por cima da perna
	end
	return corpo
end

-- Corpo inteiro em combate, partindo da pose que o Animacoes já calculou
local function emPunho(personagem: Model, estado: Estado, pose: Pose, mov: Movimento): Pose
	local corpo = if estado.arco then comArco(estado, pose, mov)
		elseif estado.punhos then comPunhos(estado, pose, mov)
		elseif estado.foice then comFoice(estado, pose, mov) else comEspada(estado, pose, mov)
	local poses = if estado.arco then PosesArco elseif estado.punhos then PosesPunhos elseif estado.foice then PosesFoice else PosesEspada
	local ocupadas = estado.arco or estado.foice
	local parado = (1 - mov.andando) * (1 - mov.noAr)
	Ferido.guarda(personagem, corpo, parado, estado.guarda.valor, mov.andando, mov.noAr, estado.punhos, ocupadas)

	local bloqueio = estado.bloqueio.valor
	if math.abs(bloqueio) > 0.001 then
		-- Com escudo quem protege é ele: a espada recua, pronta. O braço esquerdo fica com o módulo Escudo
		local base, cima = poses.BLOQUEIO_BASE, poses.BLOQUEIO_CIMA
		if personagem:GetAttribute(Porte.AtributoEscudo) then
			base = PosesEscudo.BLOQUEIO_BASE
			cima = if estado.punhos then PosesEscudo.BLOQUEIO_CIMA_PUNHOS else PosesEscudo.BLOQUEIO_CIMA
		end
		misturar(corpo, base, bloqueio * parado)
		corpo.crouch += 0.05 * bloqueio * (1 - parado) * (1 - mov.noAr)
		corpo.pitch -= 4 * bloqueio * (1 - parado)
		misturar(corpo, cima, bloqueio)
		-- A cabeça continua olhando reto por cima da lâmina ou dos punhos
		corpo.headX = lerp(corpo.headX, -(corpo.pitch + corpo.chestX) * 0.8, bloqueio)
		corpo.headY = lerp(corpo.headY, -(corpo.yaw + corpo.chestY) * 0.95, bloqueio)
		Ferido.bloqueio(personagem, corpo, bloqueio)
	end

	-- Golpe bloqueado: os braços cedem e o tronco vai para trás
	local impacto = estado.impacto.valor
	if math.abs(impacto) > 0.001 then
		corpo.crouch += math.max(impacto, 0) * 0.06
		corpo.pitch += impacto * 9
		corpo.chestX += impacto * 7
		corpo.headX -= impacto * 9
		corpo.armXR -= impacto * 6
		corpo.armXL -= impacto * 6
		corpo.elbowR += impacto * 20
		corpo.elbowL += impacto * 20
		corpo.laminaX += impacto * 9
	end

	local golpe = Golpe.peso(personagem)
	if golpe > 0 then
		-- No ar as pernas continuam no pulo; só a parte de cima corta. O golpe aéreo tem as dele
		local _, golpeAtual = Golpe.atual(personagem)
		local ar = if golpeAtual and golpeAtual.aereo then 0 else mov.noAr
		local livre = if ar > 0.01 then table.clone(corpo) else nil
		local dele = Golpe.pose(personagem, estado.ultimo or corpo, estado.penultimo, estado.dtUltimo)
		if estado.foice and golpe < 1 then
			desfazer(estado, dele, corpo)
		else
			estado.saiu = nil
		end
		misturar(corpo, dele, golpe)
		local instanteGolpe, dadosGolpe = Golpe.atual(personagem)
		Ferido.golpe(personagem, corpo, golpe, estado.punhos or estado.foice, instanteGolpe, dadosGolpe)
		if livre then
			for _, campo in { "hop", "crouch", "legXR", "legXL", "legZR", "legZL", "liftR", "liftL" } do
				corpo[campo] = lerp(corpo[campo], livre[campo], ar)
			end
		end
	end

	local instante = Passo.instante(personagem)
	if instante then
		-- O passo nasce do corpo como ele estava. Sem isto o fim do golpe ou da corrida se desfaz ao
		-- mesmo tempo em que o passo entra, e braços e pernas pulam de lugar
		local antes = estado.antesDoPasso
		if antes and estado.foice and not estado.antesEscrito then
			-- Escrita de outro jeito ela daria uma volta à toa no começo do passo
			antes = table.clone(antes)
			Golpe.aproximar(antes, corpo, 360)
			estado.antesDoPasso, estado.antesEscrito = antes, true
		end
		if antes and instante < ENTRA_BRACOS then
			local solta, bracos = Quadros.suave(0, ENTRA_PASSO, instante), Quadros.suave(0, ENTRA_BRACOS, instante)
			for campo, valor in antes do
				corpo[campo] = lerp(valor, corpo[campo] or valor, if dosBracos[campo] then bracos else solta)
			end
		end
		-- Saindo da corrida, a espada vem de trás para a frente durante o passo, não de uma vez
		local peso = Passo.peso(instante)
		-- Braços e espada entram no passo um pouco depois das pernas, sem estalo
		local entra = Quadros.suave(0, ENTRA_BRACOS, instante)
		local arrasto = if estado.punhos then 0 else math.clamp(estado.arrasto.valor, 0, 1) * (1 - estado.escudo)
		local daVez = peso * (1 - arrasto) * entra
		local passo = Passo.pose(personagem, instante, if estado.punhos then PosesPunhos elseif estado.foice then PosesFoice else PosesEspada)
		if estado.leva > 0 and not estado.punhos then
			-- Para a frente vindo da corrida, só o resto do corpo dá o passo: a espada vai no embalo
			for campo in daEspada do
				if passo[campo] then
					passo[campo] = lerp(passo[campo], if estado.foice then PosesFoice.CORRENDO[campo] else corpo[campo], estado.leva)
				end
			end
			if estado.foice then
				passo.chestY = lerp(passo.chestY, corpo.chestY, estado.leva) -- a mão já está atrás: torcido, o cabo entraria no peito
				passo.headY = lerp(passo.headY, corpo.headY, estado.leva)
			else
				passo.armXR = lerp(passo.armXR, -32, estado.leva * (1 - estado.escudo)) -- com o escudo ela já vai armada
				passo.armZR = lerp(passo.armZR, 20, estado.leva * (1 - estado.escudo))
				passo.elbowR = lerp(passo.elbowR, 26, estado.leva * (1 - estado.escudo))
			end
			daVez = lerp(daVez, peso, estado.leva)
		end
		Ferido.passo(personagem, passo, instante, 1, nil, ocupadas)
		misturar(corpo, passo, peso, daVez)
	end
	estado.penultimo, estado.ultimo = estado.ultimo, corpo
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

-- Lutando só com o escudo: o risco sai da borda que vai na frente, e o lampejo do pesado da borda de cima
local function sinalizarEscudo(personagem: Model, estado: Estado, golpe: any, pesado: boolean, carga: number, cheia: number?, saida: number?)
	local punho, altura = Porte.punhoDoEscudo(personagem)
	if not punho then
		return
	end
	local brilho = estado.brilhoEscudo
	if not brilho or brilho.punho ~= punho then
		brilho = { punho = punho, luz = BrilhoEspada.novo(punho, true, altura), ponta = Porte.pontaDoEscudo(punho) }
		estado.brilhoEscudo = brilho
	end
	brilho.luz:atualizar(carga, cheia, saida)
	if golpe.borda and Golpe.cortando(personagem) then
		Rastro.cortar(punho, if golpe.borda < 0 then brilho.ponta else altura, 0, pesado, golpe.borda)
	end
end

-- Rastro do soco e, no pesado, o lampejo no punho
local function sinalizarSoco(personagem: Model, estado: Estado, pesado: boolean, carga: number, cheia: number?, saida: number?)
	local direito = personagem:FindFirstChild("Right Forearm") :: BasePart?
	if direito and not estado.brilhoPunho then
		estado.brilhoPunho = BrilhoEspada.novo(direito, true)
	end
	local _, golpe = Golpe.atual(personagem)
	if golpe and golpe.bate then
		sinalizarEscudo(personagem, estado, golpe, pesado, carga, cheia, saida)
		return
	end
	if estado.brilhoPunho then
		estado.brilhoPunho:atualizar(carga, cheia, saida)
	end
	if golpe and golpe.arco and not golpe.punho then
		local cabo = Porte.caboDoArco(personagem)
		if cabo and Golpe.cortando(personagem) then
			Rastro.cortar(cabo, PONTA_ARCO, 0, false)
		end
		return
	end
	local braco = golpe and golpe.punho and personagem:FindFirstChild(golpe.punho) :: BasePart?
	if braco and Golpe.cortando(personagem) then
		Rastro.cortar(braco, PUNHO, 0, pesado, -1)
	end
end

-- O servidor disse que um golpe entrou: "Tranco" segundos sem atacar, "TrancoDefesa" sem se defender
local function trancar(personagem: Model, estado: Estado, solto: boolean)
	local tempo = (personagem:GetAttribute("Tranco") :: number?) or 0
	local root = personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
	if tempo <= 0 or not root then
		return -- a defesa quebrou: o corpo é da Quebrada
	end
	local para = personagem:GetAttribute("AtingidoDe")
	local direcao = if typeof(para) == "Vector3" then root.CFrame:VectorToObjectSpace(para) else Vector3.zAxis
	local _, _, id = Golpe.atual(personagem)
	-- No passo, no rolamento ou já cambaleando com a defesa quebrada, o corpo termina o que está fazendo
	local corpo = solto and not Passo.instante(personagem) and id ~= "Quebrada"
	Golpe.trancar(personagem, tempo, (personagem:GetAttribute("TrancoDefesa") :: number?) or tempo,
		-direcao.Z, direcao.X, estado.punhos == true, corpo, if estado.ultimo then estado.ultimo.chestY or 0 else 0, estado.arco)
end

-- Escreve os braços em "pose" e devolve para onde a lâmina aponta, no espaço do personagem
-- (nil se a espada não está na mão)
function Saque.aplicar(personagem: Model, pose: Pose, mov: Movimento, dt: number): CFrame?
	local sacada = Saque.sacada(personagem)
	local estado = estados[personagem]
	estado.dtQuadro = dt
	-- Trocou de arma para punhos (ou o contrário) em combate: primeiro termina de sair do que estava
	if estado.progresso <= 0 then
		estado.punhos, estado.arco, estado.foice = modo(personagem)
	end
	local sobe = sacada and certo(personagem, estado)
	local tempo = if estado.arco then TEMPO_ARCO elseif estado.punhos then TEMPO_PUNHOS elseif estado.foice then TEMPO_FOICE elseif sobe then TEMPO_SACAR else TEMPO_GUARDAR
	local passo = if sobe then dt / tempo else -dt / tempo
	local k = math.clamp(estado.progresso + passo, 0, 1)
	estado.progresso = k
	-- Durante o passo o Animacoes conta o corpo como parado; sem isto a espada sairia da posição de
	-- corrida e voltaria. Vale até a corrida reassumir
	local noPasso = Passo.instante(personagem) ~= nil
	if noPasso and not estado.noPasso then
		estado.antesDoPasso = estado.ultimo
		estado.antesEscrito = false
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
	local comEscudo = if personagem:GetAttribute(Porte.AtributoEscudo) then 1 else 0
	estado.escudo = if k <= 0 then comEscudo else estado.escudo + (comEscudo - estado.escudo) * (1 - math.exp(-12 * dt))
	local livre = 1 - 0.75 * math.clamp(estado.arrasto.valor, 0, 1) * (1 - estado.escudo)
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
	local atingido = (personagem:GetAttribute("Atingido") :: number?) or 0
	if atingido ~= estado.atingido then
		estado.atingido = atingido
		trancar(personagem, estado, mov.rolando <= 0)
	end

	Ferido.segurar(personagem, pose, k * k * (3 - 2 * k), (1 - mov.rolando) * (1 - mov.ocupado) * (1 - 0.3 * mov.noAr)
		* (if noPasso and k <= 0 then 1 - Passo.peso(Passo.instante(personagem) or 0) else 1))

	local visivel = k >= NO_QUADRIL and mov.ocupado < 0.5
	mostrar(personagem, estado, visivel and not estado.punhos)
	-- A bainha levanta atrás na corrida e quando o corpo abaixa, e balança com os passos
	-- Com o quadril perto do chão (agachado, pernas abertas no golpe) ela levanta mais, para a ponta não afundar
	local corpoAntes = estado.ultimo or pose
	local baixo = corpoAntes.crouch * 60 + math.max(math.abs(corpoAntes.legXR - corpoAntes.legXL) - 45, 0) * 0.32
	moverMola(estado.balanco, 9 * mov.correndo * mov.andando + estado.embalo * 0.05 - estado.quique * 30
		+ baixo * (1 - mov.rolando), 150, 15, dt)
	estado.rolando = mov.rolando
	if estado.bainha then
		-- O braço esquerdo passa por fora do cabo
		pose.armZL += 7 * (1 - mov.ocupado) * (1 - mov.rolando) * (if estado.punhos then 1 else 1 - k)
	end
	if k <= 0 then
		estado.ultimo, estado.penultimo = nil, nil
		return nil
	end
	local pesado, carga, desdeCheia, desdeSaida = Golpe.sinais(personagem)
	if estado.brilho then
		estado.brilho:atualizar(carga, desdeCheia, desdeSaida)
	end
	local cabo = Saque.cabo(personagem)
	local _, golpeAtual = Golpe.atual(personagem)
	if cabo and visivel and Golpe.cortando(personagem) and not golpeAtual.bate then
		Rastro.cortar(cabo, if estado.foice then PONTA_FOICE else PONTA, Golpe.alcance(personagem), pesado)
	end

	local corpo = emPunho(personagem, estado, pose, mov)
	estado.dtUltimo = math.max(dt, 1 / 240)
	if estado.punhos then
		sinalizarSoco(personagem, estado, pesado, carga, desdeCheia, desdeSaida)
		-- Os punhos sobem um atrás do outro, o da frente primeiro
		local peso = (1 - mov.rolando) * (1 - mov.ocupado)
		for campo, natural in pose do
			local de, ate = 0, 1
			if dosBracos[campo] then
				if string.sub(campo, -1) == "L" then
					ate = 0.75
				else
					de = 0.25
				end
			end
			local entrou = math.clamp((k - de) / (ate - de), 0, 1)
			pose[campo] = lerp(natural, corpo[campo], peso * entrou * entrou * (3 - 2 * entrou))
		end
		return nil
	end
	local quadril: Pose = { -- mão direita na cintura, do lado esquerdo
		armXR = 52, armYR = 62, armZR = 0, elbowR = 34, cotR = 26, armXL = -8, armZL = 14, elbowL = 48, cotL = 10,
		chestY = pose.chestY + 20, headY = pose.headY - 14, laminaX = -24, laminaY = 128,
	}
	local aberto: Pose = { -- fim do arco, braço aberto para a direita
		armXR = 74, armYR = -26, armZR = 6, elbowR = 20, cotR = 14, armXL = -12, armZL = 20, elbowL = 44, cotL = 10,
		chestY = pose.chestY - 14, headY = pose.headY + 10, laminaX = 8, laminaY = -38,
	}
	if estado.foice then
		quadril, aberto = PEGA_COSTAS, PUXA_COSTAS
	end
	-- Rolando ou ocupado, o corpo segue a pose de lá
	local peso = (1 - mov.rolando) * (1 - mov.ocupado)
	for _, campo in CAMPOS_SAQUE do
		local no, fora = quadril[campo], aberto[campo] -- nas costas, o tronco só torce por cima do que já fazia
		if estado.foice and pose[campo] and (campo == "chestY" or campo == "headY") then
			no, fora = pose[campo] + no, pose[campo] + fora
		end
		corpo[campo] = curva(k, pose[campo] or no, no, fora, corpo[campo])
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

-- O corpo como apareceu na tela, já com o cansaço e a inclinação que entram depois de aplicar(): quem
-- ataca ainda ofegante sai da pose curvada, não de uma guarda que ninguém viu
function Saque.lembrar(personagem: Model, pose: Pose)
	local ultimo = estadoDe(personagem).ultimo
	if ultimo then
		for campo in ultimo do
			ultimo[campo] = pose[campo] or ultimo[campo]
		end
	end
end

-- Onde a mão esquerda pega o cabo da foice, para o Esqueleto (solvePose); nil = o braço segue a pose. "lamina" é a do
-- quadro e "livre", de 0 a 1, quanto ela pode segurar
function Saque.maos(personagem: Model, lamina: CFrame?, livre: number): any
	local estado = estados[personagem]
	local corpo = estado and estado.ultimo
	if not corpo or not estado.foice or not estado.naMao or not lamina then
		return nil
	end
	local segura = math.clamp(corpo.segura or 0, 0, 1) * livre * Quadros.suave(FORA_DA_BAINHA, 1, estado.progresso)
	if segura <= 0.001 then
		estado.apoio = 0
		return nil
	end
	local eixo, pega, desliza = lamina.LookVector, corpo.pega or 1, corpo.desliza or 0
	return { [-1] = function(peito: CFrame, direito: CFrame, junta: Vector3, alcance: number): any
		local mao = (direito * MAO).Position
		local ate = peito * junta - mao
		-- O trecho do cabo que o braço alcança; a mão corre por ele até onde a pose pede
		local perto = ate:Dot(eixo)
		local longe2 = ate:Dot(ate) - perto * perto
		local sobra = math.sqrt(math.max(alcance * alcance - longe2, 0))
		local onde = math.clamp(pega, perto - sobra, perto + sobra)
		onde = if pega < 0 then math.clamp(onde, PE_DO_CABO + desliza, -PEGA_PERTO) else math.clamp(onde, PEGA_PERTO, ALTO_DO_CABO + desliza)
		local falta = (ate - eixo * onde).Magnitude
		-- Largar e pegar levam um instante: o cabo sai do alcance de repente, a mão não
		local peso, passo = segura * (1 - Quadros.suave(alcance + 0.12, LARGA, falta)), estado.dtQuadro / TEMPO_PEGA
		estado.apoio = math.clamp(peso, estado.apoio - passo, estado.apoio + passo)
		return { alvo = mao + eixo * onde, peso = Quadros.suave(0, 1, estado.apoio) }
	end }
end

-- Encaixa a arma e a bainha. "braco" (antebraço direito) e "tronco" são as posições deles no espaço do
-- personagem, já com a pose do quadro. lamina nil = arma guardada
function Saque.posicionar(personagem: Model, braco: CFrame, tronco: CFrame, lamina: CFrame?)
	local estado = estados[personagem]
	local lugar, punho = estado.lugar, estado.punho
	local balanco = CFrame.identity
	local guardada = if lugar then lugar.cf else CFrame.identity
	if lugar and lugar.costas then
		-- No rolamento ela deita na largura do corpo, senão o cabo fincaria no chão
		local rola = Rolamento.instante(personagem)
		local alvo = if rola and rola < VOLTA_ROLANDO then 1 else 0
		estado.deita = math.clamp(alvo, estado.deita - estado.dtQuadro / TEMPO_LEVANTA, estado.deita + estado.dtQuadro / TEMPO_DEITA)
		guardada = Porte.foiceNasCostas(estado.costas, Quadros.suave(0, 1, estado.deita))
		balanco = guardada
	elseif lugar then
		local boca = CFrame.new(0, lugar.boca, 0)
		balanco = boca * CFrame.Angles(0, 0, math.rad(estado.balanco.valor)) * boca:Inverse()
		if estado.rolando > 0 then
			balanco = balanco:Lerp(ROLANDO, estado.rolando)
		end
		if estado.juntaBainha then
			estado.juntaBainha.Transform = balanco
		end
	end
	if not punho then
		return
	elseif not estado.naMao or not lamina then
		punho.Transform = balanco
		return
	end
	local naMao = braco.Rotation:Inverse() * lamina
	if estado.foice and estado.ultimo then
		naMao *= CFrame.new(0, 0, -(estado.ultimo.desliza or 0)) -- a mão direita desceu pelo cabo
	end
	local saiu = math.clamp((estado.progresso - NO_QUADRIL) / (FORA_DA_BAINHA - NO_QUADRIL), 0, 1)
	if lugar and saiu < 1 then
		-- Saindo ou entrando na bainha: primeiro desliza pela boca, depois vai para a mão
		local mao = braco * MAO
		local daBainha = if lugar.costas then tronco * CFrame.new(VOLTA_FOICE * math.sin(math.pi * saiu)) * guardada
			else tronco * lugar.cf * balanco * CFrame.new(0, -PUXADA * saiu, 0)
		local peso = saiu * saiu * (3 - 2 * saiu)
		naMao = mao:Inverse() * daBainha:Lerp(mao * naMao * ENCAIXE, peso) * ENCAIXE:Inverse()
	end
	punho.Transform = naMao
end

return Saque
