--!strict
-- IconeMagia: as pixel arts das magias (canto da tela e aba Magias), feitas à mão como as do IconeEstilo. Cada letra é
-- uma cor da PALETA e o ponto é vazio. 20 x 20, com o canto de cima à direita livre: é onde fica a tecla.

local PALETA: { [string]: Color3 } = {
	-- fogo, do contorno ao miolo
	["o"] = Color3.fromHex("2A0F14"), ["w"] = Color3.fromHex("FFF6D2"), ["a"] = Color3.fromHex("FFD766"), ["b"] = Color3.fromHex("FFA62E"), ["c"] = Color3.fromHex("F2691B"), ["d"] = Color3.fromHex("C93A1B"), ["e"] = Color3.fromHex("86201C"), ["f"] = Color3.fromHex("541319"),
	-- círculo arcano
	["r"] = Color3.fromHex("E0231C"), ["s"] = Color3.fromHex("8E1018"),
}

local DESENHOS: { [string]: { string } } = {
	BolaDeFogo = {
		"....................",
		"..........oo........",
		".........oco..oo....",
		"....oo..oddo.odo....",
		"...odo..odco.oco....",
		"...occoodbcoodco....",
		"...odbcocbbcocbdo...",
		"....ocbbbabbcbbco.o.",
		".oo.ocbaaaabbabcoodo",
		"odo.odbaawaaaabcooco",
		"oco.ocbawwwaaabbdoco",
		"ocdocbaawwwwaaabccbo",
		"odccbbawwwwwwaabbcdo",
		".odcbbawwwwwwaabbco.",
		".oedcbaawwwwaaabcdo.",
		"..oedcbbaaaaabbcdo..",
		"...oedccbbbbbccdo...",
		"....oeeddcccddeo....",
		".....ooeeeeeeoo.....",
		".......oooooo.......",
	},
	PilarDeFogo = {
		".......owo..........",
		"......owao..........",
		".....odwwbo.........",
		".....ocwwado........",
		"....odoawwco........",
		"....ocbwwwbo........",
		".....obwwwaco.......",
		"....odawwwbodo..o...",
		"...oocbwwwwbco.odo..",
		"..odooawwwwbo..oco..",
		"..ocodbwwwwacoodco..",
		"..ocdcawwwwwbdocbo..",
		"..odbcbwwwwwacdbco..",
		"..oocaawwwwwwbcboo..",
		".orrdbawwwwwwabdrro.",
		"orrsrcbawwwwabcrsrro",
		"rrsoorrcbaabcrroosrr",
		"orrsroorrrrrroorsrro",
		".oorrssroooorssrroo.",
		"...oorrrrrrrrrroo...",
	},
}

local IconeMagia = {}
IconeMagia.LADO = 20

-- A cor de um quadradinho, contando de 1; nil = vazio
function IconeMagia.cor(id: string, x: number, y: number): Color3?
	local desenho = DESENHOS[id]
	return desenho and PALETA[string.sub(desenho[y], x, x)]
end

return IconeMagia
