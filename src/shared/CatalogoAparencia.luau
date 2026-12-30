--!strict
-- Tudo o que o jogador pode escolher na aparência, na ordem em que aparece no menu.
-- O menu monta a tela a partir daqui e o servidor só aceita o que está nesta lista.
-- Peça nova: criar em CustomizationAssets e acrescentar uma linha na categoria.

export type Opcao = { id: string, nome: string }
export type Cor = { id: string, nome: string, cor: Color3? }
export type Categoria = {
	id: string,
	nome: string,
	opcoes: { Opcao }?,
	corId: string?, -- chave do visual onde a cor é guardada
	cores: { Cor }?,
}
-- Visual do jogador: id da categoria (ou da cor) -> id da escolha. É o que fica salvo.
export type Visual = { [string]: string }

local NENHUM = "None"

local function cor(id: string, nome: string, hex: string?): Cor
	return { id = id, nome = nome, cor = if hex then Color3.fromHex(hex) else nil }
end

local CatalogoAparencia = {}

CatalogoAparencia.NENHUM = NENHUM

local CATEGORIAS: { Categoria } = {
	{
		id = "Hair",
		nome = "CABELO",
		opcoes = {
			{ id = "DefaultHair", nome = "CURTO" },
			{ id = "ShortMessyBrown", nome = "BAGUNÇADO" },
			{ id = "WildSpikyAuburn", nome = "ESPETADO" },
			{ id = "LongStraightSilver", nome = "LONGO" },
			{ id = "HighPonytailBlack", nome = "RABO" },
			{ id = "BraidedBlonde", nome = "TRANÇAS" },
			{ id = "SidePart", nome = "DE LADO" },
			{ id = "SlickedBack", nome = "PENTEADO" },
			{ id = "BowlCut", nome = "TIGELA" },
			{ id = "CurlyBrown", nome = "CACHEADO" },
			{ id = "RoundAfro", nome = "BLACK" },
			{ id = "TopKnot", nome = "COQUE ALTO" },
			{ id = "Mohawk", nome = "MOICANO" },
			{ id = "ShortBob", nome = "CHANEL" },
			{ id = "LowBun", nome = "COQUE" },
			{ id = "LongWavy", nome = "ONDULADO" },
			{ id = "BackBraid", nome = "TRANÇA" },
			{ id = "PigTails", nome = "CHIQUINHAS" },
			{ id = "BaldingGray", nome = "CALVO" },
			{ id = NENHUM, nome = "CARECA" },
		},
		corId = "HairColor",
		cores = {
			cor("Original", "ORIGINAL"), -- a cor com que cada penteado foi feito
			cor("Preto", "PRETO", "24262E"),
			cor("Castanho", "CASTANHO", "563A26"),
			cor("Ruivo", "RUIVO", "A8451F"),
			cor("Loiro", "LOIRO", "D6A844"),
			cor("Prata", "PRATA", "D0D7E2"),
			cor("Vinho", "VINHO", "7A2438"),
			cor("Azul", "AZUL", "35598C"),
			cor("Verde", "VERDE", "3F6B45"),
			cor("Roxo", "ROXO", "65468C"),
		},
	},
	{
		id = "Face",
		nome = "ROSTO",
		opcoes = {
			{ id = "DefaultFace", nome = "CALMO" },
			{ id = "Cheerful", nome = "ALEGRE" },
			{ id = "Serious", nome = "SÉRIO" },
			{ id = "Determined", nome = "FIRME" },
			{ id = "Freckled", nome = "SARDAS" },
			{ id = "Wink", nome = "PISCADA" },
			{ id = "Gentle", nome = "DOCE" },
			{ id = "Elegant", nome = "ELEGANTE" },
			{ id = "Sly", nome = "MALANDRO" },
			{ id = "Sleepy", nome = "SONOLENTO" },
			{ id = "Rosy", nome = "CORADO" },
			{ id = "Scarred", nome = "CICATRIZ" },
			{ id = "Elder", nome = "IDOSO" },
			{ id = "Stubble", nome = "BARBA RALA" },
			{ id = "Mustache", nome = "BIGODE" },
			{ id = "Goatee", nome = "CAVANHAQUE" },
			{ id = "FullBeard", nome = "BARBA" },
			{ id = "LongBeard", nome = "BARBÃO" },
		},
	},
	{
		id = "Skin",
		nome = "PELE",
		corId = "Skin",
		cores = {
			cor("Porcelana", "PORCELANA", "F6D3B8"),
			cor("Clara", "CLARA", "ECBF9A"),
			cor("Padrao", "DOURADA", "DEAA82"),
			cor("Mel", "MEL", "C68A5E"),
			cor("Bronze", "BRONZE", "A56B43"),
			cor("Canela", "CANELA", "8A5636"),
			cor("Cacau", "CACAU", "6E4229"),
			cor("Cafe", "CAFÉ", "573521"),
			cor("Ebano", "ÉBANO", "402719"),
		},
	},
	{
		id = "Shirt",
		nome = "CAMISA",
		opcoes = {
			{ id = "DefaultShirt", nome = "PADRÃO" },
			{ id = "BlueTraveler", nome = "VIAJANTE" },
			{ id = "CrimsonLaced", nome = "CARMESIM" },
			{ id = "LinenSuspenders", nome = "LINHO" },
			{ id = "ForestVest", nome = "FLORESTA" },
			{ id = "DuskTunic", nome = "ANOITECER" },
			{ id = "PeasantTunic", nome = "CAMPONÊS" },
			{ id = "FieldVest", nome = "LAVOURA" },
			{ id = "LumberPlaid", nome = "LENHADOR" },
			{ id = "SailorStripes", nome = "MARUJO" },
			{ id = "WoolSweater", nome = "LÃ" },
			{ id = "SmithApron", nome = "FERREIRO" },
			{ id = "TavernBodice", nome = "TAVERNA" },
			{ id = "VillageDress", nome = "VESTIDO" },
			{ id = "MerchantCoat", nome = "MERCADOR" },
			{ id = "NobleDoublet", nome = "NOBRE" },
			{ id = "MonkRobe", nome = "MONGE" },
		},
	},
	{
		id = "Pants",
		nome = "CALÇA",
		opcoes = {
			{ id = "DefaultPants", nome = "PADRÃO" },
			{ id = "BrownTrousers", nome = "MARROM" },
			{ id = "StripedBlue", nome = "LISTRADA" },
			{ id = "RolledCanvas", nome = "LONA" },
			{ id = "GreenCargo", nome = "VERDE" },
			{ id = "CharcoalWraps", nome = "CARVÃO" },
			{ id = "PatchedTrousers", nome = "REMENDADA" },
			{ id = "FarmShorts", nome = "BERMUDA" },
			{ id = "PlaidTrousers", nome = "XADREZ" },
			{ id = "LacedLeather", nome = "COURO" },
			{ id = "PuffedBreeches", nome = "BUFANTE" },
			{ id = "TwoTone", nome = "DUAS CORES" },
			{ id = "LongSkirt", nome = "SAIA" },
		},
	},
	{
		id = "Boots",
		nome = "BOTAS",
		opcoes = {
			{ id = "DefaultBoots", nome = "PADRÃO" },
			{ id = "LeatherBoots", nome = "COURO" },
			{ id = "ShadowBoots", nome = "SOMBRA" },
			{ id = "ClothBoots", nome = "PANO" },
			{ id = "Sandals", nome = "SANDÁLIA" },
			{ id = "WoodenClogs", nome = "TAMANCO" },
			{ id = "RidingBoots", nome = "MONTARIA" },
			{ id = "WinterBoots", nome = "INVERNO" },
			{ id = "PointedShoes", nome = "BICO FINO" },
		},
	},
	{
		id = "Cape",
		nome = "CAPA",
		opcoes = {
			{ id = NENHUM, nome = "NENHUMA" },
			{ id = "TravelerCloak", nome = "VIAGEM" },
			{ id = "RoyalCape", nome = "REAL" },
			{ id = "NomadScarf", nome = "CACHECOL" },
			{ id = "FurMantle", nome = "PELES" },
			{ id = "HalfCape", nome = "MEIA CAPA" },
			{ id = "KnitShawl", nome = "XALE" },
			{ id = "NeckKerchief", nome = "LENÇO" },
		},
	},
	{
		id = "Belt",
		nome = "CINTO",
		opcoes = {
			{ id = "BeltPouch", nome = "COMPLETO" },
			{ id = "Belt", nome = "SÓ CINTO" },
			{ id = "ClothSash", nome = "FAIXA" },
			{ id = "RopeBelt", nome = "CORDA" },
			{ id = NENHUM, nome = "NENHUM" },
		},
	},
}
CatalogoAparencia.CATEGORIAS = CATEGORIAS

CatalogoAparencia.PADRAO = table.freeze({
	Hair = "DefaultHair",
	HairColor = "Original",
	Face = "DefaultFace",
	Skin = "Padrao",
	Shirt = "DefaultShirt",
	Pants = "DefaultPants",
	Boots = "DefaultBoots",
	Cape = NENHUM,
	Belt = "BeltPouch",
}) :: Visual

local CINTOS: { [string]: { string } } = {
	BeltPouch = { "DefaultBelt", "DefaultPouch" },
	Belt = { "DefaultBelt" },
	ClothSash = { "ClothSash" },
	RopeBelt = { "RopeBelt" },
}

local function procurar(lista: { any }?, id: any): any
	for _, item in lista or {} do
		if item.id == id then
			return item
		end
	end
	return nil
end

-- Devolve um visual completo: o que faltar ou não existir no catálogo vira o padrão
function CatalogoAparencia.sanear(entrada: any): Visual
	local visual = table.clone(CatalogoAparencia.PADRAO)
	if type(entrada) ~= "table" then
		return visual
	end
	for _, categoria in CATEGORIAS do
		if procurar(categoria.opcoes, entrada[categoria.id]) then
			visual[categoria.id] = entrada[categoria.id]
		end
		local corId = categoria.corId
		if corId and procurar(categoria.cores, entrada[corId]) then
			visual[corId] = entrada[corId]
		end
	end
	return visual
end

function CatalogoAparencia.sortear(): Visual
	local visual: Visual = {}
	for _, categoria in CATEGORIAS do
		if categoria.opcoes then
			visual[categoria.id] = categoria.opcoes[math.random(#categoria.opcoes)].id
		end
		if categoria.corId and categoria.cores then
			visual[categoria.corId] = categoria.cores[math.random(#categoria.cores)].id
		end
	end
	return CatalogoAparencia.sanear(visual)
end

function CatalogoAparencia.cor(corId: string, id: string): Color3?
	for _, categoria in CATEGORIAS do
		if categoria.corId == corId then
			local achada = procurar(categoria.cores, id)
			return achada and achada.cor
		end
	end
	return nil
end

-- Traduz o visual para a tabela do CharacterAppearanceModule
function CatalogoAparencia.paraAparencia(visual: Visual): { [string]: any }
	local acessorios = table.clone(CINTOS[visual.Belt] or {})
	if visual.Cape ~= NENHUM then
		table.insert(acessorios, visual.Cape)
	end
	return {
		SkinColor = CatalogoAparencia.cor("Skin", visual.Skin),
		HairColor = CatalogoAparencia.cor("HairColor", visual.HairColor),
		Hair = visual.Hair,
		Face = visual.Face,
		Shirt = visual.Shirt,
		Pants = visual.Pants,
		Boots = visual.Boots,
		Accessories = acessorios,
	}
end

return CatalogoAparencia
