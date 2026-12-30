--!strict
-- Escudo: o escudo no braço esquerdo de quem tem um equipado (Attribute "Escudo" do personagem, posto pelo
-- InventarioService). Guardada a arma, ele pende do lado do braço; em combate vai para a frente do corpo.
-- O Animacoes chama aplicar() depois do Saque.lembrar: aqui a pose só passa por uma conta que muda aos poucos,
-- e o que o próximo golpe lembra é o braço de antes dela. Assim nada é somado duas vezes.
-- O escudo só existe nos clientes, como a espada. Modelo: ver Itens.

local Itens = require(game:GetService("ReplicatedStorage"):WaitForChild("Itens")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Ferido = require(script.Parent:WaitForChild("Ferido")) :: any
local Ofegante = require(script.Parent:WaitForChild("Ofegante")) :: any
local Porte = require(script.Parent:WaitForChild("Porte")) :: any
local Poses = require(script.Parent:WaitForChild("PosesEscudo")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any

local Escudo = {}

local JUNTA = "PunhoEscudo"
local SOLTO = 0.22 -- parte do movimento do braço esquerdo que passa em combate
local NO_GOLPE = 0.7 -- e no golpe: o escudo abre para trás e a lâmina passa livre na frente do corpo
local CEDE_BRACO, CEDE_LADO = 0.4, 0.3 -- graus que o braço sai por grau da lâmina
local TORCIDO = -24 -- giro do tronco em guarda; o que passa disso leva o escudo junto
local RECOLHE = 0.7 -- no rolamento ele sobe para junto do corpo, senão a ponta entra no chão
local PESO = 0.6 -- e quando ele pende na caminhada: o escudo segura o balanço
local CAMPOS = { "armXL", "armYL", "armZL", "puxaL", "escudoX", "escudoY", "escudoZ" }

type Pose = { [string]: number }
type Estado = {
	id: string?,
	modelo: Model?,
	junta: Motor6D?,
	combate: number, -- 0 = pendendo do braço, 1 = na frente do corpo
	golpeia: number, -- no meio de um golpe
	soco: number, -- a mão do escudo está dando um soco
	aberto: number, -- defesa quebrada
	rolando: number,
	fora: number, -- levou um golpe
	balanco: number, -- braço esquerdo da pose, atrasado
	mira: CFrame, -- para onde o escudo olha, no espaço do personagem
}

local estados: { [Model]: Estado } = setmetatable({}, { __mode = "k" }) :: any

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function suave(t: number): number
	return t * t * (3 - 2 * t)
end

local function vestir(personagem: Model, estado: Estado, id: string?)
	if estado.modelo then
		estado.modelo:Destroy()
	end
	estado.id, estado.modelo, estado.junta = id, nil, nil
	local item = Itens.obter(id)
	local braco = personagem:FindFirstChild("Left Arm") :: BasePart?
	if not item or not braco then
		return
	end
	local modelo, punho = Porte.copiar(item.modelo, "Punho")
	if not modelo or not punho then
		return
	end
	modelo.Name = Porte.NomeEscudo
	local junta = Instance.new("Motor6D")
	junta.Name = JUNTA
	junta.Part0 = braco
	junta.Part1 = punho
	junta.C0 = CFrame.identity
	junta.C1 = punho.CFrame:Inverse() -- a origem é onde o braço encosta, não o centro da almofada
	junta.Transform = Porte.noBraco()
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
		estado = { combate = 0, golpeia = 0, soco = 0, aberto = 0, fora = 0, rolando = 0, balanco = 0, mira = CFrame.identity } :: Estado
		estados[personagem] = estado
	end
	if estado.id ~= id or (estado.modelo and estado.modelo.Parent ~= personagem) then
		vestir(personagem, estado, id)
	end
	if not estado.modelo then
		return
	end

	estado.rolando = rolando
	local sacada, bloqueio, impacto, lado = Saque.sinais(personagem)
	local cansaco = Ofegante.respiro(personagem)
	estado.combate = suave(sacada) * (1 - rolando) * (1 - ocupado) * (1 - cansaco)
	local instante, golpe, nome = Golpe.atual(personagem)
	local function ir(campo: string, liga: boolean, rapidez: number)
		local valores = estado :: any
		valores[campo] += ((if liga then 1 else 0) - valores[campo]) * (1 - math.exp(-rapidez * dt))
	end
	ir("golpeia", instante ~= nil and golpe.dano > 0 and instante < golpe.solta, 16)
	ir("soco", instante ~= nil and golpe.punho == "Left Arm" and instante < golpe.encadeia, 26)
	ir("aberto", nome == "Quebrada" and (instante :: number) < 0.55, 16)
	ir("fora", nome == "Tranco", 18)
	estado.balanco += (pose.armXL - estado.balanco) * (1 - math.exp(-12 * dt))

	-- Pendendo do lado: o peso segura o braço e atrasa o balanço
	local livre = math.max(rolando, ocupado)
	local solto: Pose = {
		armXL = lerp(estado.balanco * PESO, pose.armXL, livre),
		armYL = lerp(pose.armYL * 0.5, pose.armYL, livre),
		armZL = lerp(5 + pose.armZL * 0.35, pose.armZL, livre),
		puxaL = pose.puxaL,
	}
	local w = estado.combate
	if w > 0.001 then
		local alvo: Pose = {}
		local parado = (1 - andando) * (1 - noAr)
		for _, campo in CAMPOS do
			local passada = lerp(Poses.ANDANDO[campo], Poses.CORRENDO[campo], correndo)
			alvo[campo] = lerp(lerp(passada, Poses.GUARDA[campo], parado), Poses.BLOQUEIO[campo], bloqueio)
		end
		-- O corpo respira, anda e golpeia, e o escudo vai junto só um pouco
		local segue = 1 - math.clamp(bloqueio, 0, 1)
		local acompanha = lerp(SOLTO, NO_GOLPE, estado.golpeia) * (1 - 0.7 * math.clamp(bloqueio, 0, 1))
		alvo.armXL += (pose.armXL - alvo.armXL) * acompanha
		alvo.armYL += (pose.armYL - alvo.armYL) * acompanha
		alvo.armZL += (pose.armZL - alvo.armZL) * acompanha
		-- Com a lâmina recolhida na esquerda, o escudo sai da frente dela
		local cede = math.clamp(lado - 40, 0, 60) * estado.golpeia
		alvo.armXL -= cede * CEDE_BRACO
		alvo.armYL += cede * CEDE_LADO
		-- Virando o tronco ou recuando o braço, a frente do escudo vira para fora com eles
		alvo.escudoY += segue * (0.6 * (pose.yaw + pose.chestY - TORCIDO) + 0.7 * math.max(30 - alvo.armXL, 0) * estado.golpeia)
		-- Golpe segurado: o escudo cede e a parte de cima vem para trás
		alvo.armXL -= impacto * 9
		alvo.escudoX += impacto * 13
		-- Ferido, ele pesa
		local ferido = Ferido.peso(personagem)
		alvo.armXL -= 12 * ferido
		alvo.escudoX -= 6 * ferido
		for _, campo in CAMPOS do
			alvo[campo] = lerp(alvo[campo], Poses.ABERTO[campo], math.max(estado.aberto, 0.4 * estado.fora))
		end
		-- O soco da mão esquerda sai com o escudo na frente
		for _, campo in { "armXL", "armYL", "armZL", "puxaL" } do
			alvo[campo] = lerp(alvo[campo], pose[campo], estado.soco)
		end
		alvo.escudoY *= 1 - estado.soco
		for campo in solto do
			solto[campo] = lerp(solto[campo], alvo[campo], w)
		end
		estado.mira = CFrame.fromEulerAnglesYXZ(math.rad(alvo.escudoX), math.rad(alvo.escudoY), math.rad(alvo.escudoZ))
	end
	for campo, valor in solto do
		pose[campo] = valor
	end
end

-- Encaixa o escudo no braço. "braco" = posição do braço esquerdo no espaço do personagem, com a pose do quadro
function Escudo.posicionar(personagem: Model, braco: CFrame)
	local estado = estados[personagem]
	if estado and estado.junta then
		local mira = braco.Rotation:Inverse() * estado.mira
		estado.junta.Transform = Porte.noBraco(Porte.DESCANSO:Lerp(mira, estado.combate), RECOLHE * estado.rolando)
	end
end

return Escudo
