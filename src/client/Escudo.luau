--!strict
-- Escudo: o escudo de quem tem um equipado (Attribute "Escudo" do personagem, posto pelo InventarioService).
-- Fora de combate ele vai pendurado nas costas; no R a mão esquerda busca ele lá atrás e o traz pelo lado do corpo.
-- O Animacoes chama aplicar() depois do Saque.lembrar: aqui a pose só passa por uma conta que muda aos poucos,
-- e o que o próximo golpe lembra é o braço de antes dela. Assim nada é somado duas vezes.
-- O escudo só existe nos clientes, como a espada. Poses: PosesEscudo. Modelo: ver Itens.

local Itens = require(game:GetService("ReplicatedStorage"):WaitForChild("Itens")) :: any
local Conjuro = require(script.Parent:WaitForChild("Conjuro")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Ferido = require(script.Parent:WaitForChild("Ferido")) :: any
local Ofegante = require(script.Parent:WaitForChild("Ofegante")) :: any
local Porte = require(script.Parent:WaitForChild("Porte")) :: any
local Poses = require(script.Parent:WaitForChild("PosesEscudo")) :: any
local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any

local Escudo = {}

local JUNTA = "PunhoEscudo"
local TEMPO_PEGAR, TEMPO_GUARDAR = 0.6, 0.55 -- segundos entre as costas e a guarda
local TEMPO_MAGIA = 0.36 -- o mesmo quando a mão vai lançar uma magia
local NAS_COSTAS = 0.34 -- parte do caminho em que a mão chega ao escudo; dali em diante ele vai com ela
local SOLTA_COSTAS = 0.8 -- e a parte em que ele já está inteiro na mão
local VOLTA = Vector3.new(-0.35, 0.1, 0.75) -- studs para fora do corpo no meio dessa volta
local MEDIR = 0.5 -- de quanto em quanto tempo confere a grossura de capa e armadura nas costas
local ENCOLHE, RENTE = 0.45, 0.5 -- studs que ele se aperta contra as costas no rolamento, e até onde
local ABRE_BRACO, MENOS_ATRAS = 7, 0.45 -- graus, e parte do balanço para trás que se perde com ele nas costas
local SOLTO = 0.22 -- parte do movimento do braço esquerdo que passa em combate
local NO_GOLPE = 0.7 -- e nos golpes só da espada: o escudo abre para trás e a lâmina passa livre na frente do corpo
local CEDE_BRACO, CEDE_LADO = 0.4, 0.3 -- graus que o braço sai por grau da lâmina
-- Com ombreira grossa ele fica mais longe do braço (studs) e o canto de cima vira para a frente (graus)
local GROSSO_SOBRA, GROSSO_X, GROSSO_Y = 0.1, 6, 8
local SOBRA_ABERTO = 0.2 -- studs a mais nos golpes só da espada, em que o braço abre e o escudo passa pelo ombro
local AFASTA = 0.3 -- studs que a mão o desencosta das costas antes de trazer
local ACIMA_DO_CHAO = 0.05 -- studs, da ponta dele ao chão
local TORCIDO = -29 -- giro do tronco em guarda; o que passa disso leva o escudo junto
local CAMPOS = { "armXL", "armYL", "armZL", "puxaL", "elbowL", "cotL", "escudoX", "escudoY", "escudoZ", "escudoP" }
local DO_BRACO = { "armXL", "armYL", "armZL", "puxaL", "elbowL", "cotL" }

type Pose = { [string]: number }
type Estado = {
	id: string?,
	modelo: Model?,
	junta: Motor6D?,
	saque: number, -- 0 = nas costas, 1 = em guarda
	cansaco: number, -- ofegante: o escudo pende do braço
	golpeia: number, -- no meio de um golpe só da espada
	proprio: number, -- num golpe do estilo, que traz a pose do escudo
	quadro: Pose?, -- a última pose dele
	alvo: Pose, -- braço e escudo no quadro anterior
	alvoAntes: Pose, -- e no de antes dele
	dtAlvo: number,
	soco: number, -- a mão do escudo está dando um soco
	aberto: number, -- defesa quebrada
	fora: number, -- levou um golpe
	rolando: number,
	grosso: number, -- 0 a 1: o quanto a armadura do braço é grossa
	fundo: number, -- quanto as costas são grossas
	medidoEm: number,
	abre: number, -- a ponta batendo atrás na corrida
	altura: number, -- da origem dele até a ponta de baixo
	mira: CFrame, -- para onde o escudo olha, no espaço do personagem
	desliza: number, -- studs que ele corre na mão para o lado da ponta: segurado pelo topo, como uma lâmina
}

local estados: { [Model]: Estado } = setmetatable({}, { __mode = "k" }) :: any

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function suave(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function vestir(personagem: Model, estado: Estado, id: string?)
	if estado.modelo then
		estado.modelo:Destroy()
	end
	estado.id, estado.modelo, estado.junta = id, nil, nil
	local item = Itens.obter(id)
	local tronco = personagem:FindFirstChild("Torso") :: BasePart?
	if not item or not tronco then
		return
	end
	local modelo, punho = Porte.copiar(item.modelo, "Punho")
	if not modelo or not punho then
		return
	end
	estado.altura = 0
	for _, peca in modelo:GetChildren() do
		if peca:IsA("BasePart") then
			local cf, meio = peca.CFrame, peca.Size / 2
			estado.altura = math.max(estado.altura, -cf.Position.Y + math.abs(cf.RightVector.Y) * meio.X
				+ math.abs(cf.UpVector.Y) * meio.Y + math.abs(cf.LookVector.Y) * meio.Z)
		end
	end
	modelo.Name = Porte.NomeEscudo
	local junta = Instance.new("Motor6D")
	junta.Name = JUNTA
	junta.Part0 = tronco
	junta.Part1 = punho
	junta.C0 = CFrame.identity
	junta.C1 = punho.CFrame:Inverse() -- a origem é onde o braço encosta, não o centro da almofada
	junta.Transform = Porte.nasCostas(Porte.fundoCostas(personagem))
	junta.Parent = punho
	modelo.Parent = personagem
	estado.modelo, estado.junta = modelo, junta
end

-- Muda o braço esquerdo da pose. "rolando" e "ocupado" (sentado, escalando) vão de 0 a 1
function Escudo.aplicar(personagem: Model, pose: Pose, andando: number, correndo: number, noAr: number, rolando: number, ocupado: number, dt: number)
	local id = personagem:GetAttribute(Porte.AtributoEscudo) :: string?
	local estado = estados[personagem]
	if not estado then
		if not id then
			return
		end
		estado = {
			saque = if Saque.sacada(personagem) then 1 else 0, cansaco = 0, golpeia = 0, proprio = 0, soco = 0,
			aberto = 0, fora = 0, rolando = 0, grosso = 0, fundo = 0.6, medidoEm = 0,
			alvo = table.clone(Poses.GUARDA), alvoAntes = table.clone(Poses.GUARDA), dtAlvo = 1 / 60, abre = 0, altura = 0, mira = CFrame.identity, desliza = 0,
		} :: Estado
		estados[personagem] = estado
	end
	if estado.id ~= id or (estado.modelo and estado.modelo.Parent ~= personagem) then
		vestir(personagem, estado, id)
	end
	if not estado.modelo then
		return
	end
	if (estado.saque < 1 or estado.medidoEm == 0) and os.clock() - estado.medidoEm > MEDIR then
		estado.medidoEm, estado.fundo = os.clock(), Porte.fundoCostas(personagem)
		estado.grosso = math.clamp((Porte.grossuraBraco(personagem) - 0.56) / 0.21, 0, 1)
	end

	local function ir(campo: string, alvo: number, rapidez: number)
		local valores = estado :: any
		valores[campo] += (alvo - valores[campo]) * (1 - math.exp(-rapidez * dt))
	end
	local function liga(campo: string, ligado: boolean, rapidez: number)
		ir(campo, if ligado then 1 else 0, rapidez)
	end
	estado.rolando = rolando
	-- Nas costas ele bate de leve com os passos, e na corrida a ponta sai da frente das pernas
	ir("abre", andando * lerp(4, 12, correndo) + 5 * noAr + math.abs(pose.armXL) * 0.08 * andando, 9)

	-- A magia precisa da mão dele: vai para as costas depressa e volta depois
	local magia = Conjuro.ocupado(personagem)
	local sobe = Saque.sacada(personagem) and ocupado < 0.5 and not magia
	estado.saque = math.clamp(estado.saque + (if sobe then dt / TEMPO_PEGAR else -dt / (if magia then TEMPO_MAGIA else TEMPO_GUARDAR)), 0, 1)
	local k = estado.saque
	local instante, golpe, nome = Golpe.atual(personagem)
	local quadro = Golpe.escudo(personagem, estado.alvo, estado.alvoAntes, estado.dtAlvo)
	estado.quadro = quadro or estado.quadro
	if quadro then
		estado.proprio = 1 -- ele já nasce da pose em que o braço estava
	else
		liga("proprio", false, 13)
	end
	liga("golpeia", instante ~= nil and golpe.dano > 0 and not quadro and instante < golpe.solta, 16)
	liga("soco", instante ~= nil and golpe.punho == "Left Forearm" and instante < golpe.encadeia, 26)
	liga("aberto", nome == "Quebrada" and (instante :: number) < 0.55, 16)
	liga("fora", nome == "Tranco", 18)
	estado.cansaco = Ofegante.respiro(personagem)
	-- Nas costas ele é mais largo que o corpo: os braços balançam mais abertos e vão menos para trás
	local atras = (1 - suave(0, NAS_COSTAS, k)) * (1 - rolando) * (1 - ocupado)
	pose.armZR += ABRE_BRACO * atras
	pose.armZL += ABRE_BRACO * atras
	pose.armXR += math.max(-pose.armXR, 0) * MENOS_ATRAS * atras
	pose.armXL += math.max(-pose.armXL, 0) * MENOS_ATRAS * atras
	if k <= 0 then
		return
	end

	local investe, bloqueio, impacto, lado = Saque.sinais(personagem)
	local alvo: Pose = {}
	local parado = (1 - andando) * (1 - noAr)
	for _, campo in CAMPOS do
		local passada = lerp(lerp(Poses.ANDANDO[campo], Poses.DE_LADO[campo], correndo), Poses.INVESTIDA[campo], investe)
		alvo[campo] = lerp(lerp(passada, Poses.GUARDA[campo], parado), Poses.BLOQUEIO[campo], bloqueio)
	end
	-- O corpo respira, anda e golpeia, e o escudo vai junto só um pouco
	local segue = 1 - math.clamp(bloqueio, 0, 1)
	local acompanha = lerp(SOLTO * (1 - 0.6 * investe), NO_GOLPE, estado.golpeia) * (1 - 0.7 * math.clamp(bloqueio, 0, 1))
	alvo.armXL += (pose.armXL - alvo.armXL) * acompanha
	alvo.armYL += (pose.armYL - alvo.armYL) * acompanha
	alvo.armZL += (pose.armZL - alvo.armZL) * acompanha
	alvo.elbowL += (pose.elbowL - alvo.elbowL) * acompanha * 0.5
	-- Com a lâmina recolhida na esquerda, o escudo sai da frente dela
	local cede = math.clamp(lado - 40, 0, 60) * estado.golpeia
	alvo.armXL -= cede * CEDE_BRACO
	alvo.armYL += cede * CEDE_LADO
	-- Virando o tronco ou recuando o braço, a frente do escudo vira para fora com eles
	alvo.escudoY += segue * (0.6 * (pose.yaw + pose.chestY - TORCIDO) * (1 - 0.6 * investe) + 0.7 * math.max(30 - alvo.armXL, 0) * estado.golpeia)
	-- Golpe do estilo: a pose é toda dele
	local dele = estado.quadro
	if dele and estado.proprio > 0.001 then
		for _, campo in CAMPOS do
			alvo[campo] = lerp(alvo[campo], dele[campo], estado.proprio)
		end
	end
	-- Golpe segurado: o escudo cede e a parte de cima vem para trás
	alvo.armXL -= impacto * 5
	alvo.elbowL += impacto * 22
	alvo.escudoX += impacto * 13
	-- Ferido, ele pesa
	local ferido = Ferido.peso(personagem)
	alvo.armXL -= 12 * ferido
	alvo.escudoX -= 6 * ferido
	for _, campo in CAMPOS do
		alvo[campo] = lerp(alvo[campo], Poses.ABERTO[campo], math.max(estado.aberto, 0.4 * estado.fora))
	end
	-- O soco da mão esquerda sai com o escudo na frente
	for _, campo in DO_BRACO do
		alvo[campo] = lerp(alvo[campo], pose[campo], estado.soco)
	end
	alvo.escudoY *= 1 - estado.soco
	-- Ofegante, o braço é o do cansaço e o escudo pende dele
	for _, campo in DO_BRACO do
		alvo[campo] = lerp(alvo[campo], pose[campo], estado.cansaco)
	end

	estado.alvoAntes, estado.alvo, estado.dtAlvo = estado.alvo, alvo, math.max(dt, 1 / 240)

	-- A mão vai até as costas, pega e volta para a frente
	local alcanca, traz = suave(0, NAS_COSTAS, k), suave(NAS_COSTAS, 1, k)
	local livre = (1 - rolando) * (1 - ocupado)
	for _, campo in DO_BRACO do
		pose[campo] = lerp(pose[campo], lerp(Poses.PEGAR[campo], alvo[campo], traz), alcanca * livre)
	end
	-- Por números, e não de uma direção à outra: assim ele sempre dá a volta pelo lado esquerdo
	local x, y, z = lerp(Poses.PEGAR.escudoX, alvo.escudoX, traz), lerp(Poses.PEGAR.escudoY, alvo.escudoY, traz), lerp(Poses.PEGAR.escudoZ, alvo.escudoZ, traz)
	x -= GROSSO_X * estado.grosso * traz
	y -= GROSSO_Y * estado.grosso * traz
	estado.desliza = alvo.escudoP * traz
	estado.mira = CFrame.fromEulerAnglesYXZ(math.rad(x), math.rad(y), math.rad(z))
end

-- Encaixa o escudo. "braco" (antebraço esquerdo) e "tronco" = posições no espaço do personagem, com a pose do quadro;
-- "chao" = altura do chão ali, se o corpo está apoiado nele.
-- Devolve onde ele está quando vai nas costas, para o rolamento
function Escudo.posicionar(personagem: Model, braco: CFrame, tronco: CFrame, chao: number?): CFrame?
	local estado = estados[personagem]
	if not estado or not estado.junta then
		return nil
	end
	local fundo = estado.fundo
	-- Só enquanto as costas estão no chão: de pé, a capa e a armadura apareceriam por cima dele
	local rolamento = Rolamento.instante(personagem)
	local noChao = if rolamento then Rolamento.deCostas(rolamento) ^ 2 else 0
	fundo = lerp(fundo, math.min(fundo, math.max(fundo - ENCOLHE, RENTE)), noChao)
	local costas = Porte.nasCostas(fundo + AFASTA * suave(0, NAS_COSTAS, estado.saque), estado.abre * (1 - estado.rolando))
	local k = estado.saque
	if k <= NAS_COSTAS then
		estado.junta.Transform = costas
		return tronco * costas
	end
	local daMao = braco.Rotation:Inverse() * estado.mira
	local noBraco = braco * Porte.noBraco(daMao:Lerp(Porte.DESCANSO, estado.cansaco), GROSSO_SOBRA * estado.grosso + SOBRA_ABERTO * (1 + estado.grosso) * estado.golpeia)
		* CFrame.new(0, -estado.desliza, 0)
	if chao then
		-- Com o corpo muito baixo a ponta bateria no chão: ele sobe no braço
		local falta = chao + ACIMA_DO_CHAO - (noBraco * Vector3.new(0, -estado.altura, 0)).Y
		noBraco += Vector3.new(0, (falta + math.sqrt(falta * falta + 0.01)) / 2, 0)
	end
	-- Primeiro desencosta das costas, depois já é da mão
	local passou = suave(NAS_COSTAS, SOLTA_COSTAS, k)
	local volta = VOLTA * math.sin(math.pi * passou) -- contorna o ombro em vez de cortar caminho pelo corpo
	estado.junta.Transform = CFrame.new(volta) * costas:Lerp(tronco:Inverse() * noBraco, passou)
	return nil
end

return Escudo
