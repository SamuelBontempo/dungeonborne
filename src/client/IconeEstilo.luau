--!strict
-- IconeEstilo: as pixel arts do quadrado do equipado (Equipado), uma por estilo de luta e não por item, feitas à
-- mão (pedido do Samuel). Cada letra é uma cor da PALETA e o ponto é vazio. Todas têm 20 x 20.

local PALETA: { [string]: Color3 } = {
	-- contorno
	["o"] = Color3.fromHex("17131F"),
	-- aço
	["1"] = Color3.fromHex("F4F7FA"), ["2"] = Color3.fromHex("C3CCD8"), ["3"] = Color3.fromHex("8E99AB"), ["4"] = Color3.fromHex("5E687C"), ["5"] = Color3.fromHex("3C4356"),
	-- ouro
	["a"] = Color3.fromHex("FFE9B0"), ["b"] = Color3.fromHex("E2A93B"), ["c"] = Color3.fromHex("A8722A"), ["e"] = Color3.fromHex("6B4319"),
	-- couro
	["l"] = Color3.fromHex("9A5E36"), ["m"] = Color3.fromHex("6E3F26"), ["n"] = Color3.fromHex("472819"),
	-- vinho
	["r"] = Color3.fromHex("C2453B"), ["s"] = Color3.fromHex("95302F"), ["t"] = Color3.fromHex("682128"), ["u"] = Color3.fromHex("471823"),
	-- pele
	["p"] = Color3.fromHex("F2C39B"), ["q"] = Color3.fromHex("D99A70"), ["v"] = Color3.fromHex("B0704E"), ["w"] = Color3.fromHex("7D4938"),
	-- faixa
	["f"] = Color3.fromHex("F5EAD0"), ["g"] = Color3.fromHex("D3C094"), ["h"] = Color3.fromHex("9C8760"), ["i"] = Color3.fromHex("6B5A45"),
}

local DESENHOS: { [string]: { string } } = {
	Arco = {
		"......ooo...........",
		".....oabbo..........",
		"......olmoo.........",
		".......olllo........",
		".......ohollo.......",
		".......oho.llo......",
		".......ogo.olmo.....",
		".......ogo..olo.....",
		".......ogo..olmo.oo.",
		"ooooooooooooonnoo2o.",
		"s1s1lllllllllnnl332o",
		"ooooooooooooonnoo3o.",
		".......ogo..olmo.oo.",
		".......ogo..olo.....",
		".......ogo.olmo.....",
		".......oho.llo......",
		".......ohollo.......",
		".......olllo........",
		".....oolmoo.........",
		".....oabbo..........",
	},
	Foice = {
		"......oooooooo......",
		"...ooo11111112ooo...",
		"..o11122222222234oo.",
		".o1233333333333322co",
		"o1234oooooooo3344abo",
		"o134o........oo4bco.",
		"o14o..........olmo..",
		"o3o..........olmo...",
		".o...........olno...",
		"............olmo....",
		"...........olmo.....",
		"...........ormo.....",
		"..........orso......",
		".........osro.......",
		".........olmo.......",
		"........olmo........",
		".......olmo.........",
		".......obno.........",
		"......obco..........",
		".......oo...........",
	},
	Punhos = {
		".....ooo.ooo........",
		".oooofffofffoooo....",
		"offfoffgoffgofffo...",
		"offgoffgoffgoffgo...",
		"ofghofghofghofghqo..",
		"ohhiohhiohhiohhiqvo.",
		"opqvopqvopqvopqvqvo.",
		"opqvopqvopqvopqvqvo.",
		"opqvopqvopqvoqqvqvo.",
		"oqvwoqvwoqvwoqvwqvo.",
		"owwwowwwowwwowwqqvo.",
		"oopppppppppppqqqvwo.",
		"opqqqqqqqqqqqqqvvwo.",
		"ovvvvvvvvvvvvvvvwo..",
		".owwwqqqqqqvvvwwo...",
		"..oooffffggghhoo....",
		"....ohhhhhiiiio.....",
		"....offffggghho.....",
		"....oggghhhiiio.....",
		".....ooooooooo......",
	},
	Espada = {
		"..o.................",
		".o2oo...............",
		"o3221o..............",
		".o3221o.............",
		".o43321o............",
		"..o43321o...........",
		"...o43321o.....oo...",
		"....o43321o...oabo..",
		".....o43321o..obco..",
		"......o43321ooabco..",
		".......o43321abco...",
		"........o433abco....",
		".........o4arco.....",
		".........oabcmno....",
		".......oobbconllo...",
		"......oabbco.ommno..",
		"......obcco...onabo.",
		".......ooo.....obbco",
		"................oco.",
		".................o..",
	},
	EspadaEscudo = {
		"....o...............",
		"...o1o..............",
		"..o121o.............",
		"..o1243o............",
		"..o1243o............",
		"..o1243oooooooooooo.",
		"..o1243o22222222223o",
		"..o1243o12222222233o",
		"..o1243o3rrrrrsss43o",
		"..o1243o3rrrrasss43o",
		"..o1243o3rrrabbss43o",
		".oo1243o3rrabocct43o",
		"oabbbbbcorrrabcst43o",
		"obocccocosrrrcstt43o",
		".o.olooo23srrstt443o",
		"...omo.o332srst443o.",
		"...olo..o332st443o..",
		"..oabco..o321443o...",
		"...oco....o3344o....",
		"....o......oooo.....",
	},
	Escudo = {
		"..oooooooooooooooo..",
		".o3222222222222223o.",
		".o2122222222222233o.",
		".o23rrrrrrrsssss43o.",
		".o23rrrrrrasssss43o.",
		".o23rrrrrabbssss43o.",
		".o23rrrrabbccsss43o.",
		".o23rrrabbocccss43o.",
		".o23rrabbosoccct43o.",
		".o23rrrabbocccst43o.",
		".o23srrrabbccstt43o.",
		".o323srrrabcstt443o.",
		"..o32ssrrrcsttt43o..",
		"..o332ssrrsttt443o..",
		"...o332ssrstt443o...",
		"....o321sstt443o....",
		".....o321st443o.....",
		"......o321443o......",
		".......o3344o.......",
		"........oooo........",
	},
}

local IconeEstilo = {}
IconeEstilo.LADO = 20

-- O estilo de quem tem isso nas mãos
function IconeEstilo.de(temArma: boolean, temEscudo: boolean, temArco: boolean?, temFoice: boolean?): string
	return if temArco then "Arco" elseif temFoice then "Foice" elseif temArma then (if temEscudo then "EspadaEscudo" else "Espada") elseif temEscudo then "Escudo" else "Punhos"
end

-- A cor de um quadradinho, contando de 1; nil = vazio
function IconeEstilo.cor(estilo: string, x: number, y: number): Color3?
	return PALETA[string.sub(DESENHOS[estilo][y], x, x)]
end

return IconeEstilo
