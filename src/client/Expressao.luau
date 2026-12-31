--!strict
-- Expressao: escolhe a cara de cada personagem pelo que está acontecendo com ele. O desenho é do Rosto; o
-- Animacoes chama uma vez por quadro, para jogadores e inimigos. Cara nova = uma entrada em CARAS e uma linha
-- em escolher(), da mais fraca para a mais forte.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Conjuro = require(script.Parent:WaitForChild("Conjuro")) :: any
local Ferido = require(script.Parent:WaitForChild("Ferido")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Ofegante = require(script.Parent:WaitForChild("Ofegante")) :: any
local Rosto = require(ReplicatedStorage:WaitForChild("Rosto")) :: any

local Expressao = {}

local LONGE = 90 -- studs da câmera; além disso ninguém vê o rosto

-- Só os campos que a cara muda (ver Rosto). Os outros ficam como a camada de baixo deixou
local CARAS: { [string]: { [string]: number } } = {
	Guarda = { olhoE = 0.9, olhoD = 0.9, cenho = 7, sobe = -2 },
	Bloqueio = { olhoE = 0.72, olhoD = 0.72, cenho = 13, sobe = -5, boca = 1, largura = 34, altura = 6, dentes = 0, canto = -0.5 },
	Golpe = { olhoE = 0.85, olhoD = 0.85, cenho = 15, sobe = -4, boca = 1, largura = 38, altura = 16, dentes = 1, canto = 0 },
	Carga = { olhoE = 0.65, olhoD = 0.65, cenho = 18, sobe = -6, boca = 1, largura = 44, altura = 18, dentes = 1, canto = 0 },
	Grito = { olhoE = 0.9, olhoD = 0.9, cenho = 20, sobe = -3, boca = 1, largura = 46, altura = 38, dentes = 0.3, canto = 0 },
	Ferido = { olhoE = 0.72, olhoD = 0.52, cenho = -14, sobe = 0, boca = 1, largura = 38, altura = 15, dentes = 1, canto = -0.4 },
	Cansado = { olhoE = 0.45, olhoD = 0.45, cenho = -11, sobe = -1, boca = 1, largura = 33, altura = 22, dentes = 0.25, canto = 0 },
	Dor = { aperto = 1, cenho = 11, sobe = -4, boca = 1, largura = 46, altura = 19, dentes = 1, canto = 0 },
	DorForte = { aperto = 1, cenho = 8, sobe = -1, boca = 1, largura = 44, altura = 38, dentes = 0.3, canto = 0 },
	Tranco = { olhoE = 0.6, olhoD = 0.6, cenho = 14, sobe = -5, boca = 1, largura = 40, altura = 16, dentes = 1, canto = 0 },
	Susto = { olhoE = 1.2, olhoD = 1.2, aperto = 0, cenho = -10, sobe = 9, boca = 1, largura = 28, altura = 31, dentes = 0, canto = 0 },
	Morto = { olhoE = 0, olhoD = 0, aperto = 0, cenho = -5, sobe = 0, boca = 1, largura = 24, altura = 10, dentes = 0, canto = -0.4 },
}

-- Contadores que o servidor soma no personagem e a cara que cada mudança provoca, com a duração em segundos
local REACOES = {
	{ atributo = "ImpactoBloqueio", cara = "Tranco", dura = 0.28 },
	{ atributo = "Atingido", cara = "Dor", dura = 0.42 },
	{ atributo = "DefesaQuebrada", cara = "Susto", dura = 0.8 }, -- depois de Atingido: os dois vêm juntos
}

type Estado = { contagem: { [string]: number }, cara: string?, ate: number }

local estados: { [Model]: Estado } = setmetatable({}, { __mode = "k" }) :: any
local rascunho: { [string]: number } = {}

local function somar(nome: string, peso: number)
	for campo, valor in CARAS[nome] do
		rascunho[campo] += (valor - rascunho[campo]) * peso
	end
end

-- Reação em andamento, ou nil
local function reacao(personagem: Model): string?
	local agora = os.clock()
	local estado = estados[personagem]
	if not estado then
		estado = { contagem = {}, cara = nil, ate = 0 } :: Estado
		estados[personagem] = estado
	end
	for _, dados in REACOES do
		local vezes = (personagem:GetAttribute(dados.atributo) :: number?) or 0
		local antes = estado.contagem[dados.atributo]
		estado.contagem[dados.atributo] = vezes
		if antes and vezes > antes then
			estado.cara, estado.ate = dados.cara, agora + dados.dura
			if dados.cara == "Dor" and personagem:GetAttribute("AtingidoForte") then
				estado.cara, estado.ate = "DorForte", agora + 0.65
			end
		end
	end
	return if agora < estado.ate then estado.cara else nil
end

-- Monta a cara do quadro no rascunho e devolve a rapidez com que o rosto vai até ela
local function escolher(personagem: Model, humanoid: Humanoid): number
	for campo, valor in Rosto.NEUTRO do
		rascunho[campo] = valor
	end
	local sentindo = reacao(personagem) -- sempre lida, para não reagir atrasado depois
	if humanoid.Health <= 0 then
		somar("Morto", 1)
		return 9
	end
	local rapidez = 9

	if personagem:GetAttribute("EspadaSacada") == true then
		somar("Guarda", 1)
	end
	local ferido, arFerido = Ferido.peso(personagem), Ferido.respiro(personagem)
	if ferido > 0 then
		somar("Ferido", ferido)
		rascunho.altura += arFerido * 2.5 * ferido
	end
	local cansado, ar = Ofegante.respiro(personagem)
	if cansado > 0 then
		somar("Cansado", cansado)
		rascunho.altura += ar * 7 * cansado
		rascunho.sobe += ar * 2 * cansado
		rapidez = 16
	end
	if personagem:GetAttribute("Bloqueando") == true then
		somar("Bloqueio", 1)
		rapidez = 18
	end

	local t, golpe = Golpe.atual(personagem)
	if t and golpe.dano > 0 then
		if Golpe.carregando(personagem) then
			somar("Carga", 1)
			rapidez = 14
		elseif t < golpe.impacto[2] + 0.1 then
			-- Os golpes de peso (e o que fecha o combo) saem no grito, um instante antes de a lâmina cortar
			local grita = golpe.pesado or golpe.fecha or golpe.aereo
			somar(if grita and t > golpe.impacto[1] - 0.06 then "Grito" elseif grita then "Carga" else "Golpe", 1)
			rapidez = 26
		end
	end

	if Conjuro.segurando(personagem) then
		somar("Golpe", 1)
		rapidez = 14
	elseif (Conjuro.lancando(personagem) or 1) < 0.35 then
		somar("Grito", 1)
		rapidez = 26
	end

	if sentindo then
		somar(sentindo, 1)
		rapidez = 38
	end
	return rapidez
end

function Expressao.atualizar(personagem: Model, humanoid: Humanoid, dt: number)
	local cabeca = personagem:FindFirstChild("Head")
	local camera = workspace.CurrentCamera
	if not cabeca or not cabeca:IsA("BasePart") or not camera then
		return
	end
	local rapidez = escolher(personagem, humanoid)
	if (camera.CFrame.Position - cabeca.Position).Magnitude < LONGE then
		Rosto.atualizar(personagem, rascunho, rapidez, dt)
	end
end

return Expressao
