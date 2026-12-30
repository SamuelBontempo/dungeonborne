--!strict
-- Gente: quem mora na vila. Morador novo = uma entrada aqui: o visual (ids do CatalogoAparencia), o que faz e por onde
-- anda. Os pontos são { x, z } do mapa. Depois de mexer, conferir com npcs/ nos arquivos do projeto (se ninguém
-- atravessa parede, móvel ou outro morador). Os gestos e os itens estão em Gestos.

export type Morador = {
	nome: string,
	visual: { [string]: string },
	veste: { [string]: string }?, -- itens do catálogo por cima do visual, como no jogador
	escala: number?,
	comeca: { number },
	volta: number?, -- segundos da volta inteira (padrão: Roteiro.CICLO)
	roteiro: { any },
	sempre: string?, -- gesto por baixo dos outros: o jeito de carregar alguma coisa
	itens: { string }?,
	chao: number?, -- altura aproximada do piso, para quem está dentro de casa
	sentado: boolean?, -- "chao" é o piso certo: medindo, ele acharia o tampo do banco
	parado: boolean?, -- não vira o corpo nem sai do lugar
	fantasma: boolean?, -- não segura ninguém: criança correndo
}

-- As crianças correm em volta do carvalho da praça
local function roda(cx: number, cz: number, raio: number, voltas: number, sentido: number, de: number): { { number } }
	local pontos = {}
	for i = 1, 12 * voltas do
		local a = de + sentido * i * math.pi / 6
		table.insert(pontos, { cx + raio * math.cos(a), cz + raio * math.sin(a) })
	end
	return pontos
end

-- "de" = ângulo onde ela para. Uma sai na frente numa volta e atrás na outra, quando correm para o outro lado
local function crianca(nome: string, visual: { [string]: string }, escala: number, raio: number, de: number): Morador
	local x, z = -22 + raio * math.cos(de), -29 + raio * math.sin(de)
	local function corre(sentido: number): { { number } }
		local pontos = roda(-22, -29, raio, 2, sentido, de)
		pontos[#pontos] = { x, z }
		return pontos
	end
	local vel = 8 * raio / 10 -- a volta de fora e maior: as duas dao a volta no mesmo tempo
	return {
		nome = nome, visual = visual, escala = escala, comeca = { x, z }, volta = 60, fantasma = true,
		roteiro = {
			{ vai = corre(1), vel = vel },
			{ fica = 5, faz = "rir", olha = { -8, -20 } },
			{ fica = 4, faz = "pular", olha = { -8, -20 } },
			{ vai = corre(-1), vel = vel },
			{ fica = 6, faz = "pular", olha = { -8, -20 } },
		},
	}
end

-- Os estrados do moinho (ver moinho, em mapa/construcoes.py): meio de cada saco, com dois lugares em cada estrado
local SACOS_X, SACOS_Z, SACO_Y = { 107.5, 128.5 }, { -122.5, -120.5 }, 9.1
local PERTO_SACO = 1.8 -- studs dele até o meio do saco

local function levaETraz(): { any }
	local roteiro = {}
	for ida = 1, 2 do
		local de, para = ida, 3 - ida
		local lado = if ida == 1 then 1 else -1 -- para onde ele anda carregado: 1 = leste
		local xDe, xPara = SACOS_X[de] + PERTO_SACO * lado, SACOS_X[para] - PERTO_SACO * lado
		for n, z in SACOS_Z do
			local saco = "Saco" .. n
			local torto = ({ 5, -4 })[n] * lado
			local meio = -120.4
			table.insert(roteiro, { fica = 5.4, faz = "pegarSaco", pega = saco, olha = { SACOS_X[de], z } })
			table.insert(roteiro, { vai = { { xDe + 2.4 * lado, meio }, { xPara - 2.4 * lado, meio }, { xPara, z } }, vel = 3.6, com = "comSaco" })
			table.insert(roteiro, { fica = 5.4, faz = "largarSaco", larga = saco, olha = { SACOS_X[para], z }, onde = { SACOS_X[para], SACO_Y, z, 90 + torto } })
			if n < #SACOS_Z then
				table.insert(roteiro, { vai = { { xPara - 2.4 * lado, meio }, { xDe + 2.4 * lado, meio }, { xDe, SACOS_Z[n + 1] } }, vel = 4.4 })
			else
				-- Acabou esta leva: respira e recomeça do primeiro
				table.insert(roteiro, { vai = { { xPara - 1.6 * lado, -120.4 } }, vel = 3 })
				table.insert(roteiro, { fica = 11, faz = "enxugar", olha = { 118, -100 } })
				table.insert(roteiro, { vai = { { xPara, SACOS_Z[1] } }, vel = 3 })
			end
		end
	end
	return roteiro
end

local GENTE: { Morador } = {
	{
		nome = "Ferreiro", escala = 1.07,
		visual = { Hair = "BaldingGray", HairColor = "Castanho", Face = "FullBeard", Skin = "Bronze", Shirt = "SmithApron", Pants = "CharcoalWraps", Boots = "LeatherBoots", Belt = "None" },
		comeca = { 56.55, -27.6 }, parado = true, chao = 0.62,
		roteiro = { { fica = 240, faz = "martelar", olha = { 54.8, -26.8 } } },
		itens = { "Martelo", "EspadaBrasa" },
	},
	{
		nome = "Bandido",
		visual = { Hair = "ShortMessyBrown", HairColor = "Preto", Face = "Scarred", Skin = "Clara", Shirt = "ForestVest", Pants = "CharcoalWraps", Boots = "ShadowBoots", Belt = "Belt" },
		veste = { Cabeca = "CapuzBatedor" },
		comeca = { 20.9, 41.42 }, parado = true,
		roteiro = { { fica = 240, faz = "encostar", olha = { 20.9, 0 } } },
		itens = { "Moeda" },
	},
	{
		nome = "Taberneiro",
		visual = { Hair = "SlickedBack", HairColor = "Preto", Face = "Mustache", Skin = "Clara", Shirt = "LinenSuspenders", Pants = "BrownTrousers", Boots = "LeatherBoots", Belt = "ClothSash" },
		comeca = { -17.55, -68.2 }, chao = 1.6, volta = 120,
		roteiro = {
			{ fica = 40, faz = "secar", olha = { 0, -66 } },
			{ vai = { { -17.55, -72.4 } }, vel = 2.6 },
			{ fica = 40, faz = "secar", olha = { 0, -66 } },
			{ vai = { { -17.55, -68.2 } }, vel = 2.6 },
		},
		itens = { "CanecaLimpa", "Trapo" },
	},
	{
		nome = "Fregues",
		visual = { Hair = "CurlyBrown", HairColor = "Ruivo", Face = "FullBeard", Skin = "Porcelana", Shirt = "LumberPlaid", Pants = "BrownTrousers", Boots = "WinterBoots", Belt = "Belt" },
		comeca = { -14.1, -46.72 }, parado = true, sentado = true, chao = 0.28,
		roteiro = { { fica = 240, faz = "beberA", olha = { -14.1, -60 } } },
		itens = { "Caneca" },
	},
	{
		nome = "Marujo",
		visual = { Hair = "TopKnot", HairColor = "Preto", Face = "Goatee", Skin = "Canela", Shirt = "SailorStripes", Pants = "RolledCanvas", Boots = "Sandals", Belt = "RopeBelt" },
		comeca = { -12.1, -51.68 }, parado = true, sentado = true, chao = 0.28,
		roteiro = { { fica = 240, faz = "beberB", olha = { -12.1, -40 } } },
		itens = { "Caneca" },
	},
	{
		nome = "Feirante",
		visual = { Hair = "SidePart", HairColor = "Loiro", Face = "Cheerful", Skin = "Mel", Shirt = "MerchantCoat", Pants = "PuffedBreeches", Boots = "PointedShoes", Belt = "BeltPouch" },
		comeca = { 25.5, 11 }, parado = true, chao = 1.4,
		roteiro = { { fica = 240, faz = "vender", olha = { 0, 11 } } },
		itens = { "Maca" },
	},
	{
		nome = "Padeira",
		visual = { Hair = "LowBun", HairColor = "Castanho", Face = "Rosy", Skin = "Porcelana", Shirt = "TavernBodice", Pants = "LongSkirt", Boots = "ClothBoots", Belt = "None" },
		comeca = { -25.5, 12 }, parado = true, chao = 1.4,
		roteiro = { { fica = 240, faz = "apregoar", olha = { 0, 12 } } },
		itens = { "Pao" },
	},
	{
		nome = "Guarda", escala = 1.03,
		visual = { Hair = "DefaultHair", Face = "Stubble", Skin = "Padrao", Shirt = "DefaultShirt", Pants = "CharcoalWraps", Boots = "LeatherBoots" },
		veste = { Cabeca = "ElmoSentinela", Torso = "CotaSentinela", Botas = "GrevasSentinela" },
		comeca = { 4.6, 77.5 }, volta = 120, sempre = "comLanca",
		roteiro = {
			{ fica = 40, faz = "vigiar", olha = { 4.6, 120 } },
			{ vai = { { 3.4, 60 }, { 3.4, 30 }, { 13, 16.5 }, { 17, 6 } }, vel = 5 },
			{ fica = 10, faz = "vigiar", olha = { 0, 0 } },
			{ vai = { { 16.6, -11 }, { 9, -20 }, { 7.5, -38 }, { 5.5, -42.5 } }, vel = 5 },
			{ fica = 12, faz = "vigiar", olha = { 0, -10 } },
			{ vai = { { -7.5, -36 }, { -9, -16 }, { -13, 2 }, { -12, 16 }, { -3.4, 30 }, { -3.4, 72 }, { 0, 77 }, { 4.6, 77.5 } }, vel = 5 },
		},
		itens = { "Lanca" },
	},
	{
		nome = "Aguadeira", -- descansa ao lado da porta, fora do vão: parada nele, ninguém entraria na casa
		visual = { Hair = "BackBraid", HairColor = "Ruivo", Face = "Freckled", Skin = "Porcelana", Shirt = "VillageDress", Pants = "LongSkirt", Boots = "WoodenClogs", Belt = "None" },
		comeca = { 0, -21.6 }, volta = 60, sempre = "comBalde",
		roteiro = {
			{ fica = 14, faz = "encher", olha = { 0, -27 } },
			{ vai = { { 8, -17 }, { 10, -10 }, { 14.2, -3 }, { 14.2, 16 }, { 24, 22.3 }, { 34, 21.5 }, { 38, 19.8 } }, vel = 4.4 },
			{ fica = 16, faz = "folego", olha = { 34, 6 } },
			{ vai = { { 34, 21.5 }, { 24, 22.3 }, { 14.2, 16 }, { 14.2, -3 }, { 7, -15.5 }, { 0, -21.6 } }, vel = 4.8 },
		},
		itens = { "Balde" },
	},
	{
		nome = "Compradora",
		visual = { Hair = "ShortBob", HairColor = "Preto", Face = "Elegant", Skin = "Cacau", Shirt = "CrimsonLaced", Pants = "LongSkirt", Boots = "ClothBoots", Belt = "ClothSash", Cape = "KnitShawl" },
		comeca = { 18.6, 11 }, volta = 120, sempre = "comCesta",
		roteiro = {
			{ fica = 24, faz = "comprar", olha = { 26, 11 } },
			{ vai = { { 14.5, 15.5 }, { 4, 13.5 }, { -10, 13.5 }, { -18.6, 11 } }, vel = 4.2 },
			{ fica = 22, faz = "comprar", olha = { -26, 12 } },
			{ vai = { { -17.4, 4 }, { -18.6, -2.5 } }, vel = 4.2 },
			{ fica = 18, faz = "comprar", olha = { -26, -2.5 } },
			{ vai = { { -13.5, -7 }, { -9, -12 }, { -5, -17.5 }, { 6, -18.5 }, { 9.5, -29 }, { 10.5, -35.5 }, { 15.4, -36.6 } }, vel = 4.2 },
			{ fica = 20, faz = "ler", olha = { 18, -41 } },
			{ vai = { { 10, -35.5 }, { 9.5, -18 }, { 10, -10 }, { 11.2, 2 }, { 18.6, 11 } }, vel = 4.2 },
		},
		itens = { "Cesta" },
	},
	{
		nome = "Monge",
		visual = { Hair = "BaldingGray", HairColor = "Castanho", Face = "DefaultFace", Skin = "Bronze", Shirt = "MonkRobe", Pants = "LongSkirt", Boots = "Sandals", Belt = "RopeBelt" },
		comeca = { -36.5, -33 }, volta = 120, sempre = "maosJuntas",
		roteiro = {
			{ fica = 20, faz = "rezar", olha = { -60, -33 } },
			{ vai = { { -35.2, -18 }, { -38, -6 }, { -58, -4 }, { -88, -6 }, { -98.5, -14 }, { -101.5, -21 } }, vel = 4 },
			{ fica = 40, faz = "rezar", olha = { -102, -36 } },
			{ vai = { { -98.5, -14 }, { -88, -6 }, { -58, -4 }, { -38, -6 }, { -35.2, -18 }, { -36.5, -33 } }, vel = 4 },
		},
	},
	{
		nome = "Varredora",
		visual = { Hair = "PigTails", HairColor = "Loiro", Face = "Rosy", Skin = "Clara", Shirt = "PeasantTunic", Pants = "LongSkirt", Boots = "ClothBoots", Belt = "RopeBelt", Cape = "NeckKerchief" },
		comeca = { 22, -30 }, volta = 60, sempre = "comVassoura",
		roteiro = {
			{ fica = 26, faz = "varrer", olha = { 15, -20 } },
			{ vai = { { 23.5, -22 } }, vel = 3 },
			{ fica = 26, faz = "varrer", olha = { 17, -14 } },
			{ vai = { { 28, -28 }, { 27, -36 } }, vel = 3 },
			{ fica = 26, faz = "varrer", olha = { 21, -30 } },
			{ vai = { { 22, -30 } }, vel = 3 },
		},
		itens = { "Vassoura" },
	},
	{
		nome = "Lavrador",
		visual = { Hair = "BowlCut", HairColor = "Castanho", Face = "Stubble", Skin = "Mel", Shirt = "FieldVest", Pants = "PatchedTrousers", Boots = "LeatherBoots", Belt = "RopeBelt" },
		comeca = { 65, 11 }, volta = 60, sempre = "comEnxada",
		roteiro = {
			{ fica = 30, faz = "capinar", olha = { 75, 11 } },
			{ vai = { { 64, 14 }, { 65, 17.5 } }, vel = 3.4 },
			{ fica = 30, faz = "capinar", olha = { 75, 17.5 } },
			{ vai = { { 64, 21 }, { 65, 24 } }, vel = 3.4 },
			{ fica = 30, faz = "capinar", olha = { 75, 24 } },
			{ vai = { { 63.6, 21 }, { 63.6, 14 }, { 65, 11 } }, vel = 3.8 },
		},
		itens = { "Enxada" },
	},
	{
		nome = "Fazendeiro",
		visual = { Hair = "ShortMessyBrown", HairColor = "Loiro", Face = "Mustache", Skin = "Mel", Shirt = "LinenSuspenders", Pants = "GreenCargo", Boots = "LeatherBoots", Belt = "None" },
		comeca = { 98.2, -44 }, volta = 80, sempre = "comForcado",
		roteiro = {
			{ fica = 30, faz = "remexer", olha = { 94, -44 } },
			{ vai = { { 101.5, -49 }, { 101.8, -62 }, { 98.6, -70.9 } }, vel = 4 },
			{ fica = 26, faz = "remexer", olha = { 95, -70.9 } },
			{ vai = { { 101.8, -62 }, { 101.5, -49 }, { 98.2, -44 } }, vel = 4 },
		},
		itens = { "Forcado", "Feno" },
	},
	{
		-- Muda os dois sacos de um estrado para o outro, na frente do moinho, e depois traz de volta
		nome = "Moleiro",
		visual = { Hair = "None", Face = "Goatee", HairColor = "Prata", Skin = "Porcelana", Shirt = "PeasantTunic", Pants = "BrownTrousers", Boots = "ClothBoots", Belt = "RopeBelt" },
		comeca = { SACOS_X[1] + PERTO_SACO, SACOS_Z[1] }, volta = 120, chao = 8,
		roteiro = levaETraz(),
		itens = { "Saco1", "Saco2" },
	},
	{
		nome = "Velho",
		visual = { Hair = "BaldingGray", Face = "LongBeard", HairColor = "Prata", Skin = "Clara", Shirt = "WoolSweater", Pants = "PlaidTrousers", Boots = "ClothBoots", Belt = "None" },
		comeca = { -22.8, -21.75 }, parado = true, sentado = true, chao = 0.25,
		roteiro = { { fica = 240, faz = "descansar", olha = { -22.8, 0 } } },
		itens = { "Bengala" },
	},
	crianca("Menino", { Hair = "ShortMessyBrown", HairColor = "Original", Face = "Freckled", Skin = "Mel", Shirt = "BlueTraveler", Pants = "FarmShorts", Boots = "Sandals", Belt = "RopeBelt" }, 0.68, 10.4, 0.1),
	crianca("Menina", { Hair = "PigTails", HairColor = "Ruivo", Face = "Cheerful", Skin = "Porcelana", Shirt = "ForestVest", Pants = "LongSkirt", Boots = "ClothBoots", Belt = "None" }, 0.63, 10, 0.5),
}

return GENTE
