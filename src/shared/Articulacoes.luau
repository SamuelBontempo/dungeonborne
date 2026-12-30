--!strict
-- Articulacoes: cotovelos e joelhos do personagem. O modelo do place é um R6 (braço e perna de um bloco só); aqui
-- cada um vira três peças: a de cima mantém o nome antigo ("Right Arm"), a de baixo é a nova ("Right Forearm") e no
-- meio fica um cilindro ("Right Elbow") que gira metade da dobra e tapa o vão que se abriria do lado de fora.
-- As roupas continuam desenhadas para o membro inteiro, como antes: encaixar() decide em qual das três peças cada
-- pedaço delas vai, e corta em dois o que passa pela dobra. Quem veste é o CharacterAppearanceModule.

export type Membro = {
	meio: string,
	baixo: string,
	dobra: number, -- altura da dobra, medida do centro do membro inteiro
}
export type Pedaco = {
	peca: BasePart, -- onde ele se prende
	cf: CFrame, -- em relação a essa peça
	tamanho: Vector3?, -- nil = o original
	cilindro: boolean?,
}

local Articulacoes = {}

local ALTURA = 2 -- do membro inteiro
local COTOVELO, JOELHO = -0.15, 0.07
local MEMBROS: { [string]: Membro } = {
	["Left Arm"] = { meio = "Left Elbow", baixo = "Left Forearm", dobra = COTOVELO },
	["Right Arm"] = { meio = "Right Elbow", baixo = "Right Forearm", dobra = COTOVELO },
	["Left Leg"] = { meio = "Left Knee", baixo = "Left Shin", dobra = JOELHO },
	["Right Leg"] = { meio = "Right Knee", baixo = "Right Shin", dobra = JOELHO },
}
Articulacoes.MEMBROS = MEMBROS

local FINO = 0.006 -- a metade de baixo é um fio mais estreita, senão as laterais piscam uma sobre a outra na dobra
local RENTE = 0.01 -- e o cilindro um fio menor que o que ele tapa
local RENTE_A_DOBRA = 0.08
local SOBRA = 0.12 -- peça que passa da dobra até aqui não precisa ser cortada

-- Do centro do membro inteiro ao centro da peça de cima e da de baixo
local function centros(dobra: number): (number, number)
	return (ALTURA / 2 + dobra) / 2, (dobra - ALTURA / 2) / 2
end

-- Meio da mão fechada e ponta dela, no espaço do antebraço
local _, baixoDoBraco = centros(COTOVELO)
Articulacoes.MAO = CFrame.new(0, -0.72 - baixoDoBraco, 0)
Articulacoes.PUNHO = -1 - baixoDoBraco
-- Do membro inteiro para o antebraço, para medidas feitas no braço reto
Articulacoes.NO_ANTEBRACO = CFrame.new(0, -baixoDoBraco, 0)

local function nova(nome: string, modelo: BasePart, tamanho: Vector3): Part
	local parte = Instance.new("Part")
	parte.Name = nome
	parte.Size = tamanho
	parte.Color = modelo.Color
	parte.Material = modelo.Material
	parte.Transparency = modelo.Transparency
	parte.TopSurface = Enum.SurfaceType.Smooth
	parte.BottomSurface = Enum.SurfaceType.Smooth
	parte.Anchored = modelo.Anchored
	parte.CanCollide = false
	parte.CanTouch = false
	return parte
end

local function juntar(nome: string, de: BasePart, para: BasePart, c0: CFrame, c1: CFrame)
	local junta = Instance.new("Motor6D")
	junta.Name = nome
	junta.Part0 = de
	junta.Part1 = para
	junta.C0 = c0
	junta.C1 = c1
	junta.Parent = de
	para.CFrame = de.CFrame * c0 * c1:Inverse()
end

-- Divide braços e pernas de um personagem de blocos inteiros. Chamar antes de vestir; de novo não faz nada
function Articulacoes.articular(personagem: Model)
	local dividiu = false
	for nome, dados in MEMBROS do
		local membro = personagem:FindFirstChild(nome) :: BasePart?
		if not membro or personagem:FindFirstChild(dados.baixo) then
			continue
		end
		local junta: Motor6D? = nil
		for _, item in personagem:GetDescendants() do
			if item:IsA("Motor6D") and item.Part1 == membro then
				junta = item
			end
		end
		local dobra = dados.dobra
		local centroCima, centroBaixo = centros(dobra)
		local inteiro, largura, fundo = membro.CFrame, membro.Size.X, membro.Size.Z
		membro.Size = Vector3.new(largura, ALTURA / 2 - dobra, fundo)
		membro.CFrame = inteiro * CFrame.new(0, centroCima, 0)
		if junta then
			junta.C1 = CFrame.new(0, -centroCima, 0) * junta.C1
		end
		local meio = nova(dados.meio, membro, Vector3.new(largura - 2 * RENTE, fundo - RENTE, fundo - RENTE))
		meio.Shape = Enum.PartType.Cylinder
		meio.CanQuery = false
		meio.Massless = true
		local baixo = nova(dados.baixo, membro, Vector3.new(largura - FINO, ALTURA / 2 + dobra, fundo))
		juntar(dados.meio, membro, meio, CFrame.new(0, dobra - centroCima, 0), CFrame.identity)
		juntar(dados.baixo, meio, baixo, CFrame.identity, CFrame.new(0, dobra - centroBaixo, 0))
		meio.Parent = personagem
		baixo.Parent = personagem
		dividiu = true
	end
	-- O Humanoid mede a altura do corpo pela peça "Leg": o que saiu dela volta como HipHeight
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	if dividiu and humanoid then
		humanoid.HipHeight += ALTURA / 2 + JOELHO
	end
end

-- As peças que formam um membro: braço, cotovelo e antebraço. Sem dobra, só ele mesmo
function Articulacoes.pecas(personagem: Instance, nome: string): { BasePart }
	local lista: { BasePart } = {}
	local dados = MEMBROS[nome]
	for _, qual in if dados then { nome, dados.meio, dados.baixo } else { nome } do
		local parte = personagem:FindFirstChild(qual)
		if parte and parte:IsA("BasePart") then
			table.insert(lista, parte)
		end
	end
	return lista
end

--------------------------------------------------------------------------------
-- ROUPAS
--------------------------------------------------------------------------------

-- Pelo começo do nome da peça, o que a posição sozinha não diz. O Attribute "Dobra" na peça ("cima", "meio" ou
-- "baixo") vale mais que esta lista
local PELO_NOME: { { string } } = {
	{ "meio", "Joelho" }, { "meio", "Boot_Knee" }, { "meio", "Knee_" }, { "meio", "Cotovelo" }, -- joelheira e cotoveleira
	{ "cima", "Estola" }, { "cima", "Escap" }, { "cima", "Veste" }, { "cima", "Pano" }, { "cima", "Avental" }, -- pendem da cintura
	{ "baixo", "Bracal" }, { "baixo", "Braco_" }, { "baixo", "Cano" }, -- barra de cima da manopla e da bota
}
local ANEIS = { "Anel", "Wrap", "Sleeve_Stripe" } -- faixas finas em volta do membro
local PERTO_DO_MEIO = 0.08 -- distância da dobra em que um anel vira com ela

local function comecaCom(texto: string, comeco: string): boolean
	return string.sub(texto, 1, #comeco) == comeco
end

local function escolhido(peca: BasePart): string?
	local marcado = peca:GetAttribute("Dobra")
	if type(marcado) == "string" then
		return marcado
	end
	for _, regra in PELO_NOME do
		if comecaCom(peca.Name, regra[2]) then
			return regra[1]
		end
	end
	return nil
end

-- Onde cada pedaço de uma peça de roupa (ou de armadura) se prende. "cf" é a posição dela em relação ao membro inteiro
function Articulacoes.encaixar(personagem: Instance, nome: string, peca: BasePart, cf: CFrame, armadura: boolean?): { Pedaco }
	local cima = personagem:FindFirstChild(nome) :: BasePart
	local dados = MEMBROS[nome]
	local meio = dados and personagem:FindFirstChild(dados.meio) :: BasePart?
	local baixo = dados and personagem:FindFirstChild(dados.baixo) :: BasePart?
	if not dados or not meio or not baixo then
		return { { peca = cima, cf = cf } }
	end
	local dobra = dados.dobra
	local centroCima, centroBaixo = centros(dobra)
	local function inteira(onde: string): { Pedaco }
		if onde == "meio" then
			return { { peca = meio, cf = CFrame.new(0, -dobra, 0) * cf } }
		elseif onde == "baixo" then
			return { { peca = baixo, cf = CFrame.new(0, -centroBaixo, 0) * cf } }
		end
		return { { peca = cima, cf = CFrame.new(0, -centroCima, 0) * cf } }
	end

	local onde = escolhido(peca)
	if onde then
		return inteira(onde)
	end
	-- Quanto ela ocupa em cada eixo do membro
	local r, u, l, tamanho = cf.RightVector, cf.UpVector, cf.LookVector, peca.Size
	local function extensao(a: number, b: number, c: number): number
		return math.abs(a) * tamanho.X + math.abs(b) * tamanho.Y + math.abs(c) * tamanho.Z
	end
	local altura, largura, fundo = extensao(r.Y, u.Y, l.Y), extensao(r.X, u.X, l.X), extensao(r.Z, u.Z, l.Z)
	local centro = cf.Position
	local acima, abaixo = centro.Y + altura / 2 - dobra, dobra - (centro.Y - altura / 2)
	for _, anel in ANEIS do
		if comecaCom(peca.Name, anel) and math.abs(centro.Y - dobra) <= PERTO_DO_MEIO then
			return inteira("meio")
		end
	end
	local maior = if centro.Y >= dobra then "cima" else "baixo"
	-- Só dá para cortar bloco reto. Painel na frente ou atrás fica inteiro: dobrado, ele abriria
	local reto = math.max(math.abs(r.Y), math.abs(u.Y), math.abs(l.Y)) > 0.999
		and math.max(math.abs(r.X), math.abs(u.X), math.abs(l.X)) > 0.999
	local envolve = math.abs(centro.Z) < 0.08
	local noLado = math.abs(centro.X) > 0.45
	local cotovelo: Pedaco = {
		peca = meio, cf = CFrame.new(centro.X, 0, 0),
		tamanho = Vector3.new(math.max(largura - RENTE, 0.01), fundo - RENTE, fundo - RENTE), cilindro = true,
	}
	local passa = math.min(acima, abaixo)
	if passa <= SOBRA then
		local pedacos = inteira(maior)
		-- Manga de armadura que acaba rente à dobra: dobrada, a camisa apareceria entre ela e a peça seguinte. Na
		-- camisa não precisa, e sobraria uma meia-lua de pano em cima da pele
		if armadura and passa > -RENTE_A_DOBRA and reto and envolve and altura >= 0.25 and largura > 0.9 and fundo > 0.9 then
			table.insert(pedacos, cotovelo)
		end
		return pedacos
	end
	if not reto or not peca:IsA("Part") or not (envolve or noLado) then
		return inteira(maior)
	end
	local function corte(alto: number, base: number, menos: number): (CFrame, Vector3)
		local novo = Vector3.new(largura - menos, alto - base, fundo)
		-- De volta aos eixos da peça
		local local_ = Vector3.new(
			math.abs(r.X) * novo.X + math.abs(r.Y) * novo.Y + math.abs(r.Z) * novo.Z,
			math.abs(u.X) * novo.X + math.abs(u.Y) * novo.Y + math.abs(u.Z) * novo.Z,
			math.abs(l.X) * novo.X + math.abs(l.Y) * novo.Y + math.abs(l.Z) * novo.Z
		)
		return CFrame.new(centro.X, (alto + base) / 2, centro.Z) * cf.Rotation, local_
	end
	local cfCima, tamanhoCima = corte(dobra + acima, dobra, 0)
	local cfBaixo, tamanhoBaixo = corte(dobra, dobra - abaixo, FINO)
	local pedacos: { Pedaco } = {
		{ peca = cima, cf = CFrame.new(0, -centroCima, 0) * cfCima, tamanho = tamanhoCima },
		{ peca = baixo, cf = CFrame.new(0, -centroBaixo, 0) * cfBaixo, tamanho = tamanhoBaixo },
	}
	if envolve then
		-- Manga curta: o cilindro passa da barra dela, então fica por dentro da largura do braço, senão apareceria
		-- uma meia-lua de pano na pele
		if not armadura and abaixo < fundo / 2 then
			cotovelo.cf = CFrame.identity
			cotovelo.tamanho = Vector3.new(1 - FINO - RENTE / 2, fundo - RENTE, fundo - RENTE)
		end
		table.insert(pedacos, cotovelo)
	end
	return pedacos
end

return Articulacoes
