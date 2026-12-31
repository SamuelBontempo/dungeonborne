--!strict
-- Porte: como cada tipo de arma aparece no corpo quando está guardada. O item diz o tipo ("porte") e
-- a bainha ("bainha") no Itens; aqui fica onde ela se prende.
-- Tipo novo de arma = uma entrada em LUGARES (o arco, que vai nas costas com a aljava, tem as funções dele). Sem "porte", a arma guardada não
-- aparece. A bainha é modelada na mesma origem da arma: o meio do cabo, com a ponta para +Y.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any

export type Lugar = {
	membro: string,
	cf: CFrame, -- da origem da arma, em relação ao membro
	boca: number, -- altura da boca da bainha, onde ela balança
	costas: boolean?, -- o lugar depende da roupa: vem do Porte.foiceNasCostas
}

local Porte = {}
Porte.NomeArma = "Arma" -- nomes dentro do personagem (o Cena do menu também usa)
Porte.NomeBainha = "Bainha"
Porte.NomeEscudo = "Escudo"
Porte.AtributoEscudo = "Escudo" -- do personagem: id do item na mão esquerda, se for um escudo

-- Lâmina para trás, para baixo e um pouco para fora, com a face da lâmina virada para a perna
local function naCintura(origem: Vector3, descida: number, abertura: number): CFrame
	local ponta = CFrame.Angles(0, math.rad(-abertura), 0) * Vector3.new(0, -math.sin(math.rad(descida)), math.cos(math.rad(descida)))
	local fora = ponta:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(origem, ponta:Cross(fora), ponta, fora)
end

local LUGARES: { [string]: Lugar } = {
	-- Armas de uma mão: no lado esquerdo, para a mão direita puxar
	Costas = { membro = "Torso", cf = CFrame.identity, boca = 0, costas = true }, -- foice: medida em cada corpo (foiceNasCostas)
	Cintura = { membro = "Torso", cf = naCintura(Vector3.new(-0.86, 0.02, -1.36), 45, 17), boca = 1 },
}

function Porte.lugar(arma: string?): Lugar?
	local item = Itens.obter(arma)
	return item and item.porte and LUGARES[item.porte]
end

-- Escudo pendendo do braço esquerdo: a frente para fora e o topo um pouco afastado, para livrar a ombreira
Porte.DESCANSO = CFrame.Angles(0, 0, math.rad(8)) * CFrame.Angles(0, math.rad(90), 0)
local APOIO = Vector3.new(0, 0.05, 0) -- onde ele se prende no antebraço
local FOLGA = 0.3 -- da pele às costas do escudo: cabe a manopla e a ombreira

-- Lugar do escudo no espaço do antebraço esquerdo, olhando para "direcao". Ele encosta no lado de fora do braço
-- qualquer que seja a direção, então nunca o atravessa. "sobra" = quanto a armadura do braço pede a mais
function Porte.noBraco(direcao: CFrame, sobra: number?): CFrame
	local giro = direcao.Rotation
	local frente = giro.LookVector
	local fora = 0.5 * (math.abs(frente.X) + math.abs(frente.Z)) + 0.55 * math.max(-frente.Y, 0)
	return CFrame.new(APOIO + frente * (fora + FOLGA + (sobra or 0))) * giro
end

-- Escudo pendurado nas costas, atravessado: a ponta para baixo e para a direita, longe da bainha
local TOMBA = 18 -- graus
local ALTURA_COSTAS = -0.3 -- baixo o bastante para a cabeça virar sem bater nele
local CURVA = 0.24 -- as bordas do escudo são curvas para o lado do corpo: sem isto entrariam nele
local RENTE, FUNDO = 0.5, 1.2 -- studs do centro do tronco às costas dele: sem nada, e o máximo que se conta

-- "fundo" = até onde vão as costas (Porte.fundoCostas). "abre" = graus que a ponta se afasta do corpo
function Porte.nasCostas(fundo: number, abre: number?): CFrame
	local a = math.rad(TOMBA)
	local cima = Vector3.new(-math.sin(a), math.cos(a), 0)
	local giro = CFrame.fromMatrix(Vector3.zero, cima:Cross(-Vector3.zAxis), cima, -Vector3.zAxis)
	local alca = CFrame.new(0, 0.8, fundo)
	return alca * CFrame.Angles(math.rad(-(abre or 0)), 0, 0) * CFrame.new(0, ALTURA_COSTAS - 0.8, 0) * giro
end

-- A aljava fica rente às costas, em diagonal, com a boca e as penas acima do ombro direito, que é por onde a mão chega.
-- O arco cruza por cima dela na outra diagonal, da ponta no ombro esquerdo à ponta no quadril direito, com o punho no meio
-- das costas. No rolamento ele deita na largura do corpo ("deita" de 0 a 1), senão as pontas fincam no chão.
-- Os dois encostam na roupa que há embaixo deles (Porte.encostos), e não na peça mais saliente das costas: um vão parece
-- arco levitando, e entrar um pouco num capuz ou numa gola não incomoda (pedido do Samuel)
Porte.NomeArco, Porte.NomeFlecha, Porte.NomeAljava = "Arco", "Flecha", "Aljava"
export type Encosto = { fundo: number, graus: number } -- z das costas atrás do meio da peça, e o quanto elas inclinam
export type Encostos = { arco: Encosto, aljava: Encosto, foice: Encosto }
Porte.ENCOSTO_NU = { arco = { fundo = RENTE, graus = 0 }, aljava = { fundo = RENTE, graus = 0 },
	foice = { fundo = RENTE, graus = 0 } } :: Encostos
local ARCO, TOMBA_ARCO = Vector2.new(-0.22, -0.3), 30 -- meio da peça nas costas, e graus da diagonal
local ALJAVA, TOMBA_ALJAVA = Vector2.new(0.32, 0.26), -28
local MEIA_VERGA, AFUNDA = 0.17, 0.14 -- meia grossura do arco; quanto a aljava entra na roupa, para o arco caber por cima
-- A foice cruza as costas com a cabeça por cima do ombro direito e a lâmina atravessada atrás da nuca. "mão" é a origem dela
local FOICE, TOMBA_FOICE = Vector2.new(0.02, -0.06), -30
local MEIO_CABO = 0.15
local INCLINA_MAXIMO = 9

function Porte.arcoNasCostas(encosto: Encosto, abre: number?, deita: number?): CFrame
	return CFrame.new(ARCO.X, ARCO.Y, encosto.fundo + MEIA_VERGA) * CFrame.Angles(math.rad(-encosto.graus - (abre or 0)), 0, 0)
		* CFrame.Angles(0, 0, math.rad(TOMBA_ARCO + 56 * (deita or 0))) * CFrame.Angles(0, math.rad(90), 0)
end
function Porte.aljavaNasCostas(encosto: Encosto): CFrame
	return CFrame.new(ALJAVA.X, ALJAVA.Y, encosto.fundo - AFUNDA) * CFrame.Angles(math.rad(-encosto.graus), 0, 0)
		* CFrame.Angles(0, 0, math.rad(TOMBA_ALJAVA))
end

function Porte.foiceNasCostas(encosto: Encosto, deita: number?): CFrame
	return CFrame.new(FOICE.X, FOICE.Y, encosto.fundo + MEIO_CABO) * CFrame.Angles(math.rad(-encosto.graus), 0, 0)
		* CFrame.Angles(0, 0, math.rad(TOMBA_FOICE - 56 * (deita or 0)))
end

type Caixa = { cf: CFrame, meio: Vector3, raio: number }

-- Até onde vão as costas neste ponto do tronco; nil = abaixo dele, sem nada pendurado
local function fundoEm(caixas: { Caixa }, x: number, y: number): number?
	local fundo = if math.abs(y) <= 1 then RENTE else nil
	for _, caixa in caixas do
		local centro = caixa.cf.Position
		if math.abs(centro.X - x) > caixa.raio or math.abs(centro.Y - y) > caixa.raio then
			continue
		end
		local o = caixa.cf:PointToObjectSpace(Vector3.new(x, y, 0))
		local d = caixa.cf:VectorToObjectSpace(Vector3.zAxis)
		local entra, sai = -math.huge, math.huge
		for _, eixo in { "X", "Y", "Z" } do
			local onde, rumo, meio = (o :: any)[eixo], (d :: any)[eixo], (caixa.meio :: any)[eixo]
			if math.abs(rumo) > 1e-6 then
				local a, b = (-meio - onde) / rumo, (meio - onde) / rumo
				entra, sai = math.max(entra, math.min(a, b)), math.min(sai, math.max(a, b))
			elseif math.abs(onde) > meio then
				sai = -math.huge
			end
		end
		if sai >= entra and sai > (fundo or 0) then
			fundo = sai
		end
	end
	return fundo
end

-- Mede as costas ao longo da peça, na metade de baixo e na de cima. "baixo" e "cima" = distâncias do meio dela;
-- "qual" = o ponto que vale em cada metade, do mais fundo para o mais raso
local function encostar(caixas: { Caixa }, meio: Vector2, tomba: number, baixo: { number }, cima: { number }, qual: { number }): Encosto
	local rumo = Vector2.new(-math.sin(math.rad(tomba)), math.cos(math.rad(tomba)))
	local fundos, alturas = {}, {}
	for i, lado in { baixo, cima } do
		local achados, altura = {}, 0
		for _, s in lado do
			local ponto = meio + rumo * s
			local fundo = fundoEm(caixas, ponto.X, ponto.Y)
			if fundo then
				table.insert(achados, fundo)
				altura += ponto.Y
			end
		end
		table.sort(achados, function(a, b)
			return a > b
		end)
		fundos[i], alturas[i] = achados[math.min(qual[i], #achados)], altura / #achados
	end
	local graus = math.clamp(math.deg(math.atan2(fundos[1] - fundos[2], alturas[2] - alturas[1])), -INCLINA_MAXIMO, INCLINA_MAXIMO)
	local sobe = (alturas[1] + alturas[2]) / 2 - meio.Y
	return { fundo = (fundos[1] + fundos[2]) / 2 + sobe * math.tan(math.rad(graus)), graus = graus }
end

-- Onde o arco e a aljava encostam, com a capa, o cabelo e a armadura do personagem. Varre as peças: guardar o resultado
-- e só medir de novo quando a roupa muda
function Porte.encostos(personagem: Model): Encostos
	local tronco, cabeca = personagem:FindFirstChild("Torso"), personagem:FindFirstChild("Head")
	local caixas: { Caixa } = {}
	for _, solda in personagem:GetDescendants() do
		if solda:IsA("Weld") and solda.Part1 and (solda.Part0 == tronco or solda.Part0 == cabeca) and solda.Part1.Transparency < 1 then
			local cf = solda.C0 * solda.C1:Inverse()
			if solda.Part0 == cabeca then
				cf += Vector3.new(0, 1.5, 0)
			end
			local meio = solda.Part1.Size / 2
			if cf.Position.Z + meio.Magnitude > RENTE then
				table.insert(caixas, { cf = cf, meio = meio, raio = meio.Magnitude })
			end
		end
	end
	return {
		arco = encostar(caixas, ARCO, TOMBA_ARCO, { -1.9, -1.5, -1.1, -0.7, -0.2 }, { 0.3, 0.65, 1, 1.3 }, { 2, 1 }),
		aljava = encostar(caixas, ALJAVA, TOMBA_ALJAVA, { -0.8, -0.57, -0.33 }, { -0.1, 0.13, 0.37, 0.6 }, { 2, 2 }),
		foice = encostar(caixas, FOICE, TOMBA_FOICE, { -1.3, -1, -0.7, -0.3 }, { 0.2, 0.55, 0.9, 1.2 }, { 1, 1 }),
	}
end

-- O punho do arco, se ele está no corpo
function Porte.caboDoArco(personagem: Model): BasePart?
	local arco = personagem:FindFirstChild(Porte.NomeArco)
	return if arco then arco:FindFirstChild("Cabo") :: BasePart? else nil
end

-- Meia grossura do braço esquerdo vestido: 0.5 é a pele, uma ombreira pesada chega a 0.77
function Porte.grossuraBraco(personagem: Model): number
	local grossura = 0.5
	local braco = personagem:FindFirstChild("Left Arm")
	for _, solda in personagem:GetDescendants() do
		if solda:IsA("Weld") and solda.Part1 and solda.Part0 == braco and solda.Part1.Transparency < 1 then
			local cf, meio = solda.C0 * solda.C1:Inverse(), solda.Part1.Size / 2
			grossura = math.max(grossura, cf.Position.Z + math.abs(cf.UpVector.Z) * meio.Y
				+ math.abs(cf.RightVector.Z) * meio.X + math.abs(cf.LookVector.Z) * meio.Z)
		end
	end
	return grossura
end

-- Quanto capa, cabelo e armadura passam das costas do tronco, onde o escudo vai encostar
function Porte.fundoCostas(personagem: Model): number
	local fundo = RENTE
	local tronco, cabeca = personagem:FindFirstChild("Torso"), personagem:FindFirstChild("Head")
	for _, solda in personagem:GetDescendants() do
		if solda:IsA("Weld") and solda.Part1 and (solda.Part0 == tronco or solda.Part0 == cabeca) then
			local peca = solda.Part1
			local cf = solda.C0 * solda.C1:Inverse()
			local cima = cf.Position.Y + (if solda.Part0 == cabeca then 1.5 else 0)
			local meio = peca.Size / 2
			local alto = math.abs(cf.UpVector.Y) * meio.Y + math.abs(cf.RightVector.Y) * meio.X + math.abs(cf.LookVector.Y) * meio.Z
			if peca.Transparency < 1 and cima - alto < 0.9 and cima + alto > -1.3 and math.abs(cf.Position.X) < 1.1 then
				fundo = math.max(fundo, cf.Position.Z + math.abs(cf.UpVector.Z) * meio.Y
					+ math.abs(cf.RightVector.Z) * meio.X + math.abs(cf.LookVector.Z) * meio.Z)
			end
		end
	end
	return math.min(fundo, FUNDO) + CURVA
end

-- O escudo no corpo do personagem: a peça que o prende e a altura da borda de cima a partir dela
local BORDA = 1.25
function Porte.punhoDoEscudo(personagem: Model): (BasePart?, number)
	local escudo = personagem:FindFirstChild(Porte.NomeEscudo)
	return if escudo then escudo:FindFirstChild("Punho") :: BasePart? else nil, BORDA
end

-- Studs do "Punho" do escudo até a ponta de baixo dele. Varre as peças: guardar o resultado
function Porte.pontaDoEscudo(punho: BasePart): number
	local ponta = 1
	for _, solda in (punho.Parent :: Instance):GetDescendants() do
		if solda:IsA("Weld") and solda.Part0 == punho and solda.Part1 then
			local cf, meio = solda.C0, solda.Part1.Size / 2
			ponta = math.max(ponta, -cf.Position.Y + math.abs(cf.UpVector.Y) * meio.Y + math.abs(cf.RightVector.Y) * meio.X)
		end
	end
	return ponta
end

-- Onde fica essa borda no mundo, ou nil
function Porte.borda(personagem: Model): Vector3?
	local punho, altura = Porte.punhoDoEscudo(personagem)
	return if punho then punho.CFrame:PointToWorldSpace(Vector3.new(0, altura, 0)) else nil
end

-- Copia um modelo de Equipamentos com as peças soldadas na principal
function Porte.copiar(nome: string?, principal: string): (Model?, BasePart?)
	local pasta = ReplicatedStorage:FindFirstChild("Equipamentos")
	local modelo = nome and pasta and pasta:FindFirstChild(nome)
	if not modelo then
		return nil, nil
	end
	local copia = modelo:Clone() :: Model
	local base = copia:FindFirstChild(principal) :: BasePart
	for _, peca in copia:GetChildren() do
		if peca:IsA("BasePart") then
			peca.Anchored = false
			if peca ~= base then
				local solda = Instance.new("Weld")
				solda.Part0 = base
				solda.Part1 = peca
				solda.C0 = base.CFrame:ToObjectSpace(peca.CFrame)
				solda.Parent = peca
			end
		end
	end
	return copia, base
end

-- Boneco parado (retrato do menu): o escudo nas costas, como no jogo fora de combate
function Porte.vestirEscudo(boneco: Model, id: string?)
	local item = Itens.obter(id)
	local tronco = boneco:FindFirstChild("Torso") :: BasePart?
	local pasta = ReplicatedStorage:FindFirstChild("Equipamentos")
	local modelo = item and item.escudo and pasta and pasta:FindFirstChild(item.modelo)
	local lugar = if modelo then Porte.nasCostas(Porte.fundoCostas(boneco)) else CFrame.identity
	for _, peca in if modelo and tronco then modelo:GetChildren() else {} do
		if peca:IsA("BasePart") then
			local copia = peca:Clone()
			copia.CFrame = (tronco :: BasePart).CFrame * lugar * peca.CFrame
			copia.Parent = boneco
		end
	end
end

local function colar(boneco: Model, nome: string, onde: CFrame)
	local pasta = ReplicatedStorage:FindFirstChild("Equipamentos")
	local modelo = pasta and pasta:FindFirstChild(nome)
	for _, peca in if modelo then modelo:GetChildren() else {} do
		if peca:IsA("BasePart") then
			local copia = peca:Clone()
			copia.CFrame = onde * peca.CFrame
			copia.Parent = boneco
		end
	end
end

-- Boneco parado (retrato do menu): a arma na bainha, ou o arco nas costas. Devolve false se ela não tem lugar no corpo
function Porte.vestirBoneco(boneco: Model, arma: string?): boolean
	local item = Itens.obter(arma)
	local tronco = boneco:FindFirstChild("Torso") :: BasePart?
	if item and item.arco and tronco then
		local encostos = Porte.encostos(boneco)
		colar(boneco, item.arco.aljava, tronco.CFrame * Porte.aljavaNasCostas(encostos.aljava))
		colar(boneco, item.modelo, tronco.CFrame * Porte.arcoNasCostas(encostos.arco))
		return true
	end
	local lugar = Porte.lugar(arma)
	local membro = lugar and boneco:FindFirstChild(lugar.membro) :: BasePart?
	if not lugar or not membro then
		return false
	end
	local onde = if lugar.costas then Porte.foiceNasCostas(Porte.encostos(boneco).foice) else lugar.cf
	colar(boneco, item.modelo, membro.CFrame * onde)
	if item.bainha then
		colar(boneco, item.bainha, membro.CFrame * lugar.cf)
	end
	return true
end

return Porte
