--!strict
-- Itens: catálogo de tudo que existe no inventário. O menu, a validação do servidor e o personagem
-- saem desta lista.
-- Item novo = uma entrada em LISTA e, se ele tiver modelo, um arquivo em Equipamentos:
--   * peça de vestir: pastas com o nome do membro (Head, Torso, Left Arm...) e, nas peças,
--     RelativeCFrame em relação a ele (igual às peças de customização);
--   * arma: um Model com a peça "Cabo" na origem e a ponta para +Y (3.5 na espada de uma mão, igual
--     nos dois fios); a bainha é outro Model, na mesma origem, com a peça "Boca".
--   * foice: como a espada, sem bainha: o cabo reto no eixo Y (a mão esquerda corre por ele), a lâmina para -X com o
--     fio por dentro da curva e as medidas do FoiceCombate (Saque, Ataque e BrilhoEspada contam com elas).
--   * escudo: um Model com a peça "Punho" (a almofada do braço). A origem é onde o antebraço encosta nas
--     costas dele, a frente para -Z e o topo para +Y.
--   * arco: um Model com a peça "Cabo" na origem (a mão esquerda), a ponta de cima para +Y, a flecha para -Z e a corda
--     em +Z. As peças "Cima_n" e "Baixo_n" vergam e "Corda_n" só aparece no menu. A flecha tem a peça "Haste", a origem
--     no fim dela e a ponta para -Z; a aljava, a peça "Corpo" e a origem onde encosta nas costas.
-- O desenho do item no menu é o próprio modelo em 3D: não precisa de ícone.
-- Os números daqui são os de um item de qualidade neutra; cada exemplar tem a sua (Qualidade).

local Qualidade = require(script.Parent:WaitForChild("Qualidade")) :: any

export type Espaco = {
	id: string,
	nome: string,
}

export type Raridade = {
	ordem: number, -- da mais comum à mais rara
	nome: string,
	cor: Color3,
}

export type Item = {
	nome: string,
	descricao: string,
	raridade: string,
	nivel: number?, -- nível mínimo para equipar (nil = 1)
	requer: { [string]: number }?, -- atributos mínimos para equipar; só contam os pontos do jogador (Status)
	dano: number?, -- arma: vezes o dano dos golpes (nil = 1)
	escala: { [string]: string }?, -- arma: nota de A a D por atributo, quanto ela aproveita dele (Status.NOTAS)
	espaco: string?, -- onde se equipa (ESPACOS); nil = não se equipa
	modelo: string?, -- nome em Equipamentos
	classe: string?, -- armadura: "Leve", "Media" ou "Pesada" (Armadura.CLASSES)
	vida: number?, -- armadura: vida máxima que soma. É o que cresce com o nível dela
	bonus: { [string]: number }?, -- atributos do RPGConfig (VIT, END, STR, DEX, INT, LCK). Arma usa "escala"
	som: string?, -- arma ou escudo: "madeira" muda o barulho; sem nada, aço (Sons)
	arma: boolean?, -- na mão direita: só aparece ao sacar (R), animada pelo Saque
	duasMaos: boolean?, -- na mão direita, mas ocupa também a esquerda (Inventario)
	foice: boolean?, -- foice de duas mãos: golpes e corpo próprios (PosesFoice)
	-- arma de tiro (Arco): os modelos da flecha e da aljava
	arco: { flecha: string, aljava: string }?,
	porte: string?, -- arma: como ela aparece guardada no corpo (Porte); "Cintura" = de uma mão, "Costas" = foice
	bainha: string?, -- arma: modelo da bainha em Equipamentos, com a peça "Boca"
	-- escudo (na mão esquerda): parte do dano que o bloqueio segura (sem escudo, 0.8), SP gasto por ponto de dano
	-- (sem escudo, 1.7) e graus para cada lado da frente em que ele vale (sem escudo, 75)
	-- dano e escala: os da arma, para quem luta só com ele
	escudo: { segura: number, vigor: number, angulo: number, dano: number, escala: { [string]: string } }?,
	efeitos: { [string]: number }?, -- peso e proteção que somam com os da armadura (nomes em Armadura.EFEITOS)
	cobre: { string }?, -- partes do visual que somem com ele: "Hair" e "Boots"
	vista: Vector3?, -- de que lado o menu mostra o modelo; nil = de frente, um pouco de cima
	fora: boolean?, -- guardado para depois: para o jogo é como se não existisse. Tirar a linha traz de volta
	pilha: number?, -- quantos cabem em um espaço da mochila (nil = 1); o que se equipa nunca empilha
	qualidade: number?, -- só no que vem do Itens.obter com qualidade, nunca no catálogo
}

local Itens = {}

-- Na ordem em que aparecem no menu: os três primeiros à esquerda do personagem, o resto à direita
Itens.ESPACOS = table.freeze({
	{ id = "Cabeca", nome = "Cabeça" },
	{ id = "Torso", nome = "Torso" },
	{ id = "Botas", nome = "Botas" },
	{ id = "Acessorio", nome = "Acessório" },
	{ id = "MaoDireita", nome = "Mão direita" },
	{ id = "MaoEsquerda", nome = "Mão esquerda" },
}) :: { Espaco }

Itens.RARIDADES = table.freeze({
	Comum = { ordem = 1, nome = "Comum", cor = Color3.fromHex("9AA0B4") },
	Incomum = { ordem = 2, nome = "Incomum", cor = Color3.fromHex("5FB548") },
	Raro = { ordem = 3, nome = "Raro", cor = Color3.fromHex("3E8FE0") },
	Epico = { ordem = 4, nome = "Épico", cor = Color3.fromHex("A45BE0") },
	Lendario = { ordem = 5, nome = "Lendário", cor = Color3.fromHex("F0A52E") },
}) :: { [string]: Raridade }

local LISTA: { [string]: Item } = {
	-- Espadas de uma mão: mesmos golpes, muda a força e o que cada uma exige. Os requisitos pedem menos da metade
	-- dos pontos que o jogador tem naquele nível
	-- Começo do jogo
	EspadaMadeira = {
		nome = "Espada de Madeira",
		descricao = "De treino. Não corta, mas ensina. Aperte R para sacar.",
		raridade = "Comum",
		nivel = 1,
		espaco = "MaoDireita",
		modelo = "EspadaMadeira",
		som = "madeira",
		dano = 0.9,
		escala = { STR = "D", DEX = "D" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaPano",
	},
	EspadaMedieval = {
		nome = "Espada de Ferro",
		descricao = "Ferro comum, bem equilibrado.",
		raridade = "Comum",
		nivel = 3,
		espaco = "MaoDireita",
		modelo = "EspadaMedieval",
		requer = { STR = 11, DEX = 11 },
		dano = 1,
		escala = { STR = "C", DEX = "C" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaFerro",
	},
	EspadaBronze = {
		nome = "Espada de Bronze",
		descricao = "Antiga, com a lâmina larga em forma de folha.",
		raridade = "Incomum",
		nivel = 7,
		espaco = "MaoDireita",
		modelo = "EspadaBronze",
		requer = { STR = 11, DEX = 15 },
		dano = 1.05,
		escala = { DEX = "B", STR = "D" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaBronze",
	},
	EspadaMercenario = {
		nome = "Espada do Mercenário",
		descricao = "Trocou de dono muitas vezes, quase nunca por dinheiro.",
		raridade = "Incomum",
		nivel = 11,
		espaco = "MaoDireita",
		modelo = "EspadaMercenario",
		requer = { STR = 16, DEX = 16 },
		dano = 1.1,
		escala = { STR = "C", DEX = "C" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaMercenario",
	},
	EspadaAcolito = {
		nome = "Espada do Acólito",
		descricao = "Os votos vão lacrados na bainha. Quem quebra um devolve a espada.",
		raridade = "Incomum",
		nivel = 14,
		espaco = "MaoDireita",
		modelo = "EspadaAcolito",
		requer = { STR = 12, INT = 20 },
		dano = 1.12,
		escala = { INT = "C", STR = "D" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaAcolito",
	},
	-- Meio do jogo
	EspadaCacador = {
		nome = "Espada do Caçador",
		descricao = "A guarda é a galhada do primeiro cervo. Os cortes na lâmina contam os outros.",
		raridade = "Raro",
		nivel = 20,
		espaco = "MaoDireita",
		modelo = "EspadaCacador",
		requer = { STR = 16, DEX = 24 },
		dano = 1.16,
		escala = { DEX = "B", STR = "D" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaCacador",
	},
	EspadaGuardaReal = {
		nome = "Espada da Guarda Real",
		descricao = "Asas de ouro na guarda e nenhuma mancha no aço.",
		raridade = "Raro",
		nivel = 27,
		espaco = "MaoDireita",
		modelo = "EspadaGuardaReal",
		requer = { STR = 18, DEX = 30 },
		dano = 1.2,
		escala = { DEX = "B", STR = "C" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaGuardaReal",
	},
	EspadaRunica = {
		nome = "Espada Rúnica",
		descricao = "Ninguém na superfície sabe ler o que está escrito nela.",
		raridade = "Raro",
		nivel = 33,
		espaco = "MaoDireita",
		modelo = "EspadaRunica",
		requer = { STR = 16, INT = 36 },
		dano = 1.24,
		escala = { INT = "B", STR = "D" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaRunica",
	},
	EspadaCarrasco = {
		nome = "Espada do Carrasco",
		descricao = "Não tem ponta. Nunca precisou de uma.",
		raridade = "Raro",
		nivel = 40,
		espaco = "MaoDireita",
		modelo = "EspadaCarrasco",
		requer = { STR = 44, DEX = 16 },
		dano = 1.28,
		escala = { STR = "B", DEX = "D" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaCarrasco",
	},
	EspadaAfogado = {
		nome = "Espada do Afogado",
		descricao = "Passou cem anos no fundo. O mar a devolveu, mas ficou com o dono.",
		raridade = "Epico",
		nivel = 48,
		espaco = "MaoDireita",
		modelo = "EspadaAfogado",
		requer = { STR = 24, INT = 46 },
		dano = 1.32,
		escala = { INT = "B", STR = "C" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaAfogado",
	},
	-- Fim do jogo
	EspadaObsidiana = {
		nome = "Lâmina de Obsidiana",
		descricao = "Vidro de vulcão, lascado à mão. Corta antes de encostar.",
		raridade = "Epico",
		nivel = 57,
		espaco = "MaoDireita",
		modelo = "EspadaObsidiana",
		requer = { STR = 20, DEX = 56 },
		dano = 1.37,
		escala = { DEX = "A", STR = "D" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaObsidiana",
	},
	EspadaBrasa = {
		nome = "Última Brasa",
		descricao = "Queimou junto com o dono e nunca terminou de apagar.",
		raridade = "Epico",
		nivel = 66,
		espaco = "MaoDireita",
		modelo = "EspadaBrasa",
		requer = { STR = 62, DEX = 20 },
		dano = 1.42,
		escala = { STR = "A", DEX = "D" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaBrasa",
	},
	EspadaEclipse = {
		nome = "Eclipse",
		descricao = "A lâmina escurece a sala. O anel em volta dela, não.",
		raridade = "Epico",
		nivel = 76,
		espaco = "MaoDireita",
		modelo = "EspadaEclipse",
		requer = { DEX = 24, INT = 68 },
		dano = 1.48,
		escala = { INT = "A", DEX = "D" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaEclipse",
	},
	EspadaDragao = {
		nome = "Presa do Dragão",
		descricao = "Uma presa só. O dragão tinha muitas.",
		raridade = "Lendario",
		nivel = 87,
		espaco = "MaoDireita",
		modelo = "EspadaDragao",
		requer = { STR = 74, DEX = 28 },
		dano = 1.54,
		escala = { STR = "A", DEX = "D" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaDragao",
	},
	EspadaUltimoRei = {
		nome = "Espada do Último Rei",
		descricao = "Quebrou com o reino. Alguém juntou os pedaços com ouro.",
		raridade = "Lendario",
		nivel = 96,
		espaco = "MaoDireita",
		modelo = "EspadaUltimoRei",
		requer = { STR = 40, DEX = 74 },
		dano = 1.6,
		escala = { DEX = "A", STR = "C" },
		arma = true,
		porte = "Cintura",
		bainha = "BainhaUltimoRei",
	},
	-- Armaduras de nível 1, um conjunto por classe (Armadura): linho, couro cru e tábuas
	CapuzAprendiz = {
		nome = "Capuz de Aprendiz",
		descricao = "Linho remendado. Já passou por três aprendizes antes de você.",
		raridade = "Comum",
		nivel = 1,
		espaco = "Cabeca",
		classe = "Leve",
		vida = 1,
		modelo = "CapuzAprendiz",
		cobre = { "Hair" },
	},
	TunicaAprendiz = {
		nome = "Túnica de Aprendiz",
		descricao = "Leve como nada, e protege quase isso.",
		raridade = "Comum",
		nivel = 1,
		espaco = "Torso",
		classe = "Leve",
		vida = 3,
		modelo = "TunicaAprendiz",
	},
	SandaliasCorda = {
		nome = "Sandálias de Corda",
		descricao = "Sola de couro, corda e pressa.",
		raridade = "Comum",
		nivel = 1,
		espaco = "Botas",
		classe = "Leve",
		vida = 1,
		modelo = "SandaliasCorda",
		cobre = { "Boots" },
	},
	GorroCouro = {
		nome = "Gorro de Couro Cru",
		descricao = "Costurado à mão, por alguém com pouca paciência.",
		raridade = "Comum",
		nivel = 1,
		espaco = "Cabeca",
		classe = "Media",
		vida = 1,
		modelo = "GorroCouro",
		cobre = { "Hair" },
	},
	ColeteCouro = {
		nome = "Colete de Couro Cru",
		descricao = "Duro no primeiro dia. No segundo já é seu.",
		raridade = "Comum",
		nivel = 1,
		espaco = "Torso",
		classe = "Media",
		vida = 3,
		modelo = "ColeteCouro",
	},
	BotasCouro = {
		nome = "Botas de Couro Cru",
		descricao = "Fazem bolha, mas não deixam entrar água.",
		raridade = "Comum",
		nivel = 1,
		espaco = "Botas",
		classe = "Media",
		vida = 1,
		modelo = "BotasCouro",
		cobre = { "Boots" },
	},
	ElmoMadeira = {
		nome = "Elmo de Tábuas",
		descricao = "Já foi um balde. Ainda lembra um.",
		raridade = "Comum",
		nivel = 1,
		espaco = "Cabeca",
		classe = "Pesada",
		vida = 1,
		modelo = "ElmoMadeira",
		cobre = { "Hair" },
	},
	PeitoralMadeira = {
		nome = "Peitoral de Tábuas",
		descricao = "Porta de celeiro, corda e boa vontade.",
		raridade = "Comum",
		nivel = 1,
		espaco = "Torso",
		classe = "Pesada",
		vida = 3,
		modelo = "PeitoralMadeira",
	},
	GrevasMadeira = {
		nome = "Grevas de Tábuas",
		descricao = "Tamancos com ambição.",
		raridade = "Comum",
		nivel = 1,
		espaco = "Botas",
		classe = "Pesada",
		vida = 1,
		modelo = "GrevasMadeira",
		cobre = { "Boots" },
	},
	-- Peregrino: lã de estrada, nível 12
	ChapeuPeregrino = {
		nome = "Chapéu do Peregrino",
		descricao = "Aba larga o bastante para esconder um rosto cansado.",
		raridade = "Incomum",
		nivel = 12,
		requer = { INT = 14 },
		espaco = "Cabeca",
		classe = "Leve",
		vida = 2,
		modelo = "ChapeuPeregrino",
		cobre = { "Hair" },
	},
	PonchoPeregrino = {
		nome = "Poncho do Peregrino",
		descricao = "Cada listra é uma vila. Algumas já não existem.",
		raridade = "Incomum",
		nivel = 12,
		requer = { INT = 14 },
		espaco = "Torso",
		classe = "Leve",
		vida = 5,
		modelo = "PonchoPeregrino",
	},
	BotasPeregrino = {
		nome = "Botas do Peregrino",
		descricao = "Sabem o caminho de volta. Nunca foram usadas para isso.",
		raridade = "Incomum",
		nivel = 12,
		requer = { INT = 14 },
		espaco = "Botas",
		classe = "Leve",
		vida = 2,
		modelo = "BotasPeregrino",
		cobre = { "Boots" },
	},
	-- Astrólogo: ameixa e ouro velho, nível 28
	CapuzAstrologo = {
		nome = "Capuz do Astrólogo",
		descricao = "Quem o costurou previu a própria morte, e errou por um dia.",
		raridade = "Raro",
		nivel = 28,
		requer = { INT = 22 },
		espaco = "Cabeca",
		classe = "Leve",
		vida = 3,
		modelo = "CapuzAstrologo",
		cobre = { "Hair" },
	},
	MantoAstrologo = {
		nome = "Manto do Astrólogo",
		descricao = "A constelação bordada nas costas não está em nenhum céu.",
		raridade = "Raro",
		nivel = 28,
		requer = { INT = 22 },
		espaco = "Torso",
		classe = "Leve",
		vida = 9,
		modelo = "MantoAstrologo",
	},
	SapatosAstrologo = {
		nome = "Sapatos do Astrólogo",
		descricao = "Feitos para andar olhando para cima.",
		raridade = "Raro",
		nivel = 28,
		requer = { INT = 22 },
		espaco = "Botas",
		classe = "Leve",
		vida = 3,
		modelo = "SapatosAstrologo",
		cobre = { "Boots" },
	},
	-- Afogado: túnica de mar fundo, rede e coral, nível 45. Combina com a Espada do Afogado
	CapuzAfogado = {
		nome = "Capuz do Afogado",
		descricao = "O coral cresceu na coroa. Ele não mandou tirar.",
		raridade = "Epico",
		nivel = 45,
		requer = { INT = 36 },
		espaco = "Cabeca",
		classe = "Leve",
		vida = 4,
		modelo = "CapuzAfogado",
		cobre = { "Hair" },
	},
	TunicaAfogado = {
		nome = "Túnica do Afogado",
		descricao = "Nunca seca. Quem a veste aprende a respirar devagar.",
		raridade = "Epico",
		nivel = 45,
		requer = { INT = 36 },
		espaco = "Torso",
		classe = "Leve",
		vida = 13,
		modelo = "TunicaAfogado",
	},
	SandaliasAfogado = {
		nome = "Sandálias do Afogado",
		descricao = "Deixam pegadas molhadas, mesmo longe do mar.",
		raridade = "Epico",
		nivel = 45,
		requer = { INT = 36 },
		espaco = "Botas",
		classe = "Leve",
		vida = 4,
		modelo = "SandaliasAfogado",
		cobre = { "Boots" },
	},
	-- Batedor: gibão acolchoado e pele de lobo, nível 12
	CapuzBatedor = {
		nome = "Capuz do Batedor",
		descricao = "Cobre a boca. Batedor que fala não volta.",
		raridade = "Incomum",
		nivel = 12,
		requer = { DEX = 14 },
		espaco = "Cabeca",
		classe = "Media",
		vida = 2,
		modelo = "CapuzBatedor",
		cobre = { "Hair" },
	},
	GibaoBatedor = {
		nome = "Gibão do Batedor",
		descricao = "O lobo no ombro chegou perto demais.",
		raridade = "Incomum",
		nivel = 12,
		requer = { DEX = 14 },
		espaco = "Torso",
		classe = "Media",
		vida = 5,
		modelo = "GibaoBatedor",
	},
	BotasBatedor = {
		nome = "Botas do Batedor",
		descricao = "Três tiras apertadas, para não fazer barulho.",
		raridade = "Incomum",
		nivel = 12,
		requer = { DEX = 14 },
		espaco = "Botas",
		classe = "Media",
		vida = 2,
		modelo = "BotasBatedor",
		cobre = { "Boots" },
	},
	-- Veterano: brigantina com rebites, nível 28
	ChapeuVeterano = {
		nome = "Chapéu de Ferro do Veterano",
		descricao = "O amassado na frente salvou alguém uma vez.",
		raridade = "Raro",
		nivel = 28,
		requer = { DEX = 22 },
		espaco = "Cabeca",
		classe = "Media",
		vida = 3,
		modelo = "ChapeuVeterano",
		cobre = { "Hair" },
	},
	BrigantinaVeterano = {
		nome = "Brigantina do Veterano",
		descricao = "Os riscos no peito contam batalhas. Ele parou de riscar.",
		raridade = "Raro",
		nivel = 28,
		requer = { DEX = 22 },
		espaco = "Torso",
		classe = "Media",
		vida = 9,
		modelo = "BrigantinaVeterano",
	},
	BotasVeterano = {
		nome = "Botas do Veterano",
		descricao = "Marcharam mais do que qualquer rei.",
		raridade = "Raro",
		nivel = 28,
		requer = { DEX = 22 },
		espaco = "Botas",
		classe = "Media",
		vida = 3,
		modelo = "BotasVeterano",
		cobre = { "Boots" },
	},
	-- Caçador: pele de lobo cinza, couro com tachas e braçal de arqueiro, nível 45. Combina com a Espada do Caçador
	CapuzCacador = {
		nome = "Capuz de Lobo do Caçador",
		descricao = "Era o líder da alcateia. Agora quem usa é ele.",
		raridade = "Epico",
		nivel = 45,
		requer = { DEX = 36 },
		espaco = "Cabeca",
		classe = "Media",
		vida = 4,
		modelo = "CapuzCacador",
		cobre = { "Hair" },
	},
	CasacoCacador = {
		nome = "Casaco do Caçador",
		descricao = "Três invernos, três lobos. O couro grosso no peito é por causa da corda do arco.",
		raridade = "Epico",
		nivel = 45,
		requer = { DEX = 36 },
		espaco = "Torso",
		classe = "Media",
		vida = 13,
		modelo = "CasacoCacador",
	},
	BotasCacador = {
		nome = "Botas do Caçador",
		descricao = "Forradas de pele de lobo. A caça nunca as ouviu.",
		raridade = "Epico",
		nivel = 45,
		requer = { DEX = 36 },
		espaco = "Botas",
		classe = "Media",
		vida = 4,
		modelo = "BotasCacador",
		cobre = { "Boots" },
	},
	-- Sentinela: malha, ferro escuro e sobreveste, nível 12
	ElmoSentinela = {
		nome = "Elmo da Sentinela",
		descricao = "A muralha caiu. A sentinela não foi avisada.",
		raridade = "Incomum",
		nivel = 12,
		requer = { STR = 16 },
		espaco = "Cabeca",
		classe = "Pesada",
		vida = 2,
		modelo = "ElmoSentinela",
		cobre = { "Hair" },
	},
	CotaSentinela = {
		nome = "Cota da Sentinela",
		descricao = "As chaves no cinto ainda abrem um portão, em algum lugar.",
		raridade = "Incomum",
		nivel = 12,
		requer = { STR = 16 },
		espaco = "Torso",
		classe = "Pesada",
		vida = 5,
		modelo = "CotaSentinela",
	},
	GrevasSentinela = {
		nome = "Grevas da Sentinela",
		descricao = "Gastas nos calcanhares, de tanto ficar parado.",
		raridade = "Incomum",
		nivel = 12,
		requer = { STR = 16 },
		espaco = "Botas",
		classe = "Pesada",
		vida = 2,
		modelo = "GrevasSentinela",
		cobre = { "Boots" },
	},
	-- Cavaleiro Errante: placa completa, nível 28
	ElmoCavaleiro = {
		nome = "Elmo do Cavaleiro Errante",
		descricao = "Ninguém lembra o rosto. Talvez nem ele.",
		raridade = "Raro",
		nivel = 28,
		requer = { STR = 26 },
		espaco = "Cabeca",
		classe = "Pesada",
		vida = 3,
		modelo = "ElmoCavaleiro",
		cobre = { "Hair" },
	},
	CouracaCavaleiro = {
		nome = "Couraça do Cavaleiro Errante",
		descricao = "O sol no peito era o brasão de um reino sem herdeiros.",
		raridade = "Raro",
		nivel = 28,
		requer = { STR = 26 },
		espaco = "Torso",
		classe = "Pesada",
		vida = 9,
		modelo = "CouracaCavaleiro",
	},
	GrevasCavaleiro = {
		nome = "Grevas do Cavaleiro Errante",
		descricao = "Aço que já se ajoelhou uma vez, e jurou não repetir.",
		raridade = "Raro",
		nivel = 28,
		requer = { STR = 26 },
		espaco = "Botas",
		classe = "Pesada",
		vida = 3,
		modelo = "GrevasCavaleiro",
		cobre = { "Boots" },
	},
	-- Guarda Real: aço polido, azul e ouro, nível 45. Combina com a Espada da Guarda Real
	ElmoGuardaReal = {
		nome = "Elmo da Guarda Real",
		descricao = "As asas lembram a quem serve: ninguém fica acima do rei.",
		raridade = "Epico",
		nivel = 45,
		requer = { STR = 38 },
		espaco = "Cabeca",
		classe = "Pesada",
		vida = 4,
		modelo = "ElmoGuardaReal",
		cobre = { "Hair" },
	},
	CouracaGuardaReal = {
		nome = "Couraça da Guarda Real",
		descricao = "O último a sair do salão do trono ainda a usava.",
		raridade = "Epico",
		nivel = 45,
		requer = { STR = 38 },
		espaco = "Torso",
		classe = "Pesada",
		vida = 13,
		modelo = "CouracaGuardaReal",
	},
	GrevasGuardaReal = {
		nome = "Grevas da Guarda Real",
		descricao = "Polidas toda manhã, mesmo depois que o rei morreu.",
		raridade = "Epico",
		nivel = 45,
		requer = { STR = 38 },
		espaco = "Botas",
		classe = "Pesada",
		vida = 4,
		modelo = "GrevasGuardaReal",
		cobre = { "Boots" },
	},
	-- Escudos: seguram mais dano gastando menos SP, e pesam em tudo o que é andar, esquivar e recuperar o fôlego.
	-- Quanto melhor, mais protege e mais pesa
	-- Arco (duas mãos): segurar o botão direito mira, o esquerdo atira. Ver Arco
	ArcoCaca = {
		nome = "Arco de Caça",
		descricao = "Teixo, corda de linho e couro no punho. De longe, abate um javali; de perto, é só um pedaço de pau.",
		raridade = "Comum",
		dano = 0.9,
		escala = { DEX = "C" },
		espaco = "MaoDireita",
		duasMaos = true,
		modelo = "ArcoCaca",
		som = "madeira",
		arma = true,
		arco = { flecha = "FlechaCaca", aljava = "AljavaCaca" },
		vista = Vector3.new(-1, 0, -0.35),
	},
	-- Foice (duas mãos): golpes largos e longos, mais lentos que os da espada. Ver PosesFoice
	FoiceCombate = {
		nome = "Foice de Combate",
		descricao = "Ferramenta de campo que alguém reforçou para a guerra. A colheita mudou.",
		raridade = "Comum",
		nivel = 1,
		espaco = "MaoDireita",
		duasMaos = true,
		modelo = "FoiceCombate",
		dano = 0.85,
		escala = { STR = "C", DEX = "D" },
		arma = true,
		foice = true,
		porte = "Costas",
	},
	EscudoMadeira = {
		nome = "Escudo de Madeira",
		descricao = "Já foi tampa de barril. Subiu na vida.",
		raridade = "Comum",
		nivel = 1,
		espaco = "MaoEsquerda",
		modelo = "EscudoMadeira",
		som = "madeira",
		escudo = { segura = 0.83, vigor = 0.82, angulo = 80, dano = 0.9, escala = { STR = "D", DEX = "D" } },
		efeitos = { defesa = 0.01, volta = -0.05, dash = 0.05, velocidade = -0.01 },
	},
	-- Combina com a armadura do Cavaleiro Errante
	EscudoCavaleiro = {
		nome = "Escudo do Cavaleiro Errante",
		descricao = "O sol ainda está nele. O reino, não.",
		raridade = "Raro",
		nivel = 28,
		requer = { STR = 26 },
		espaco = "MaoEsquerda",
		modelo = "EscudoCavaleiro",
		escudo = { segura = 0.9, vigor = 0.65, angulo = 85, dano = 1.13, escala = { STR = "B" } },
		efeitos = { defesa = 0.03, volta = -0.1, dash = 0.1, velocidade = -0.03 },
	},
	-- Fecha o conjunto da Guarda Real: espada, armadura e escudo
	EscudoGuardaReal = {
		nome = "Escudo da Guarda Real",
		descricao = "Atrás dele cabia um rei. Uma vez, não coube.",
		raridade = "Epico",
		nivel = 45,
		requer = { STR = 38 },
		espaco = "MaoEsquerda",
		modelo = "EscudoGuardaReal",
		escudo = { segura = 0.95, vigor = 0.56, angulo = 90, dano = 1.24, escala = { STR = "B", DEX = "D" } },
		efeitos = { defesa = 0.02, volta = -0.14, dash = 0.14, velocidade = -0.05 },
	},
	ElmoFerro = {
		fora = true,
		nome = "Elmo de Ferro",
		descricao = "Pesado, mas já salvou muita cabeça.",
		raridade = "Comum",
		espaco = "Cabeca",
		modelo = "ElmoFerro",
		bonus = { END = 2 },
		cobre = { "Hair" },
	},
	TiaraSafira = {
		fora = true,
		nome = "Tiara de Safira",
		descricao = "A pedra brilha quando há magia por perto.",
		raridade = "Raro",
		espaco = "Cabeca",
		modelo = "TiaraSafira",
		bonus = { INT = 4, LCK = 1 },
	},
	PeitoralFerro = {
		fora = true,
		nome = "Peitoral de Ferro",
		descricao = "Placas da antiga guarda da masmorra.",
		raridade = "Incomum",
		espaco = "Torso",
		modelo = "PeitoralFerro",
		bonus = { END = 5, DEX = -1 },
	},
	GrevasFerro = {
		fora = true,
		nome = "Grevas de Ferro",
		descricao = "Protegem a canela e anunciam a sua chegada.",
		raridade = "Comum",
		espaco = "Botas",
		modelo = "GrevasFerro",
		bonus = { END = 2 },
		cobre = { "Boots" },
	},
	BotasGuardaReal = {
		fora = true,
		nome = "Botas da Guarda Real",
		descricao = "Feitas para marchar, melhores para correr.",
		raridade = "Raro",
		espaco = "Botas",
		modelo = "BotasGuardaReal",
		bonus = { END = 2, DEX = 3 },
		cobre = { "Boots" },
	},
	SapatosMago = {
		fora = true,
		nome = "Sapatos de Mago",
		descricao = "As runas esquentam os pés no inverno.",
		raridade = "Incomum",
		espaco = "Botas",
		modelo = "SapatosMago",
		bonus = { INT = 3 },
		cobre = { "Boots" },
	},
	BraceleteSorte = {
		fora = true,
		nome = "Bracelete da Sorte",
		descricao = "Ninguém sabe se funciona. Ninguém tira para testar.",
		raridade = "Incomum",
		espaco = "Acessorio",
		modelo = "BraceleteSorte",
		vista = Vector3.new(1, 0.7, -0.6),
		bonus = { LCK = 3 },
	},
}

-- Quem tinha um item "fora" fica com ele em "perdidos" (Inventario) e o recebe quando ele voltar
for id, item in LISTA do
	if item.fora then
		LISTA[id] = nil
	end
end

-- O que todo jogador novo recebe. Provisório, para testar: quando houver loot ou loja, deixar só uma
-- espada
Itens.KIT_INICIAL = table.freeze({
	equipados = { MaoDireita = "EspadaMadeira" } :: { [string]: string },
	mochila = {
		"EspadaMedieval", "EspadaBronze", "EspadaMercenario", "EspadaAcolito", "EspadaCacador", "EspadaGuardaReal",
		"EspadaRunica", "EspadaCarrasco", "EspadaAfogado", "EspadaObsidiana", "EspadaBrasa", "EspadaEclipse",
		"EspadaDragao", "EspadaUltimoRei",
		"CapuzAprendiz", "TunicaAprendiz", "SandaliasCorda",
		"GorroCouro", "ColeteCouro", "BotasCouro",
		"ElmoMadeira", "PeitoralMadeira", "GrevasMadeira",
		"ChapeuPeregrino", "PonchoPeregrino", "BotasPeregrino",
		"CapuzAstrologo", "MantoAstrologo", "SapatosAstrologo",
		"CapuzBatedor", "GibaoBatedor", "BotasBatedor",
		"ChapeuVeterano", "BrigantinaVeterano", "BotasVeterano",
		"ElmoSentinela", "CotaSentinela", "GrevasSentinela",
		"ElmoCavaleiro", "CouracaCavaleiro", "GrevasCavaleiro",
		"CapuzAfogado", "TunicaAfogado", "SandaliasAfogado",
		"CapuzCacador", "CasacoCacador", "BotasCacador",
		"ElmoGuardaReal", "CouracaGuardaReal", "GrevasGuardaReal",
		"EscudoMadeira", "EscudoCavaleiro", "EscudoGuardaReal",
		"ArcoCaca", "FoiceCombate",
	},
})

-- Itens que entraram no kit depois: quem já tinha save recebe uma vez, na ordem da lista. Só
-- acrescentar no fim: o save guarda quantos já foram entregues
Itens.KIT_NOVOS = table.freeze({
	"EspadaMadeira", "EspadaBronze", "EspadaGuardaReal", "EspadaRunica",
	"EspadaMercenario", "EspadaCarrasco", "EspadaBrasa", "EspadaEclipse", "EspadaUltimoRei",
	"EspadaAcolito", "EspadaCacador", "EspadaAfogado", "EspadaObsidiana", "EspadaDragao",
	"CapuzAprendiz", "TunicaAprendiz", "SandaliasCorda",
	"GorroCouro", "ColeteCouro", "BotasCouro",
	"ElmoMadeira", "PeitoralMadeira", "GrevasMadeira",
	"ChapeuPeregrino", "PonchoPeregrino", "BotasPeregrino",
	"CapuzAstrologo", "MantoAstrologo", "SapatosAstrologo",
	"CapuzBatedor", "GibaoBatedor", "BotasBatedor",
	"ChapeuVeterano", "BrigantinaVeterano", "BotasVeterano",
	"ElmoSentinela", "CotaSentinela", "GrevasSentinela",
	"ElmoCavaleiro", "CouracaCavaleiro", "GrevasCavaleiro",
	"CapuzAfogado", "TunicaAfogado", "SandaliasAfogado",
	"CapuzCacador", "CasacoCacador", "BotasCacador",
	"ElmoGuardaReal", "CouracaGuardaReal", "GrevasGuardaReal",
	"EscudoMadeira", "EscudoCavaleiro", "EscudoGuardaReal",
	"ArcoCaca",
	"FoiceCombate",
})

local comQualidade: { [string]: { [number]: Item } } = {}

-- O item do catálogo ou, com "qualidade", os números daquele exemplar. Só para ler
function Itens.obter(id: any, qualidade: any?): Item?
	local item = if type(id) == "string" then LISTA[id] else nil
	if not item or type(qualidade) ~= "number" then
		return item
	end
	local prontos = comQualidade[id] or {}
	comQualidade[id] = prontos
	prontos[qualidade] = prontos[qualidade] or Qualidade.aplicar(item, qualidade)
	return prontos[qualidade]
end

-- O que está em uma das mãos de quem luta, "Arma" ou "Escudo": o Attribute com o id e o da qualidade, que o
-- InventarioService publica no personagem. Um inimigo sem qualidade usa os números do catálogo
function Itens.naMao(personagem: Instance?, mao: string): Item?
	return if personagem then Itens.obter(personagem:GetAttribute(mao), personagem:GetAttribute(mao .. "Qualidade")) else nil
end

-- Quem está com uma foice equipada: outros golpes, outro corpo
function Itens.comFoice(personagem: Instance?): boolean
	local item = if personagem then Itens.obter(personagem:GetAttribute("Arma")) else nil
	return item ~= nil and item.foice == true
end

-- Só o que se equipa tem qualidade; o resto (materiais, por exemplo) é tudo igual e empilha
function Itens.temQualidade(id: string): boolean
	local item = LISTA[id]
	return item ~= nil and item.espaco ~= nil
end

-- Para comandos de teste: acha pelo id ou pelo nome, sem ligar para acentos e maiúsculas
function Itens.procurar(nome: string): string?
	local buscado = Itens.semAcento(nome)
	for id, item in LISTA do
		if string.lower(id) == buscado or Itens.semAcento(item.nome) == buscado then
			return id
		end
	end
	return nil
end

function Itens.semAcento(texto: string): string
	return string.lower((string.gsub(utf8.nfdnormalize(texto), "[\204\205][\128-\191]", "")))
end

function Itens.nomeDoEspaco(id: string): string
	for _, espaco in Itens.ESPACOS do
		if espaco.id == id then
			return espaco.nome
		end
	end
	return ""
end

function Itens.cor(id: string): Color3
	local item = LISTA[id]
	local raridade = item and Itens.RARIDADES[item.raridade]
	return (raridade or Itens.RARIDADES.Comum).cor
end

-- Soma dos bônus de uma lista de itens (Inventario.vestidos)
function Itens.somarBonus(vestidos: { Item }): { [string]: number }
	local soma: { [string]: number } = {}
	for _, item in vestidos do
		for nome, valor in (item.bonus or {}) :: { [string]: number } do
			soma[nome] = (soma[nome] or 0) + valor
		end
	end
	return soma
end

-- Vida máxima que a armadura vestida soma, em pontos inteiros
function Itens.somarVida(vestidos: { Item }): number
	local soma = 0
	for _, item in vestidos do
		soma += item.vida or 0
	end
	return math.round(soma)
end

return Itens
