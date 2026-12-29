--!strict
-- Icones: desenhos em quadradinhos para os menus, um por status e um por espaço de equipamento
-- (a silhueta que aparece quando ele está vazio). Cada letra é uma cor da PALETA e
-- o ponto é vazio. Todos têm 9 x 9.

local PALETA: { [string]: Color3 } = {
	r = Color3.fromHex("D8433B"), R = Color3.fromHex("8E2430"), p = Color3.fromHex("FF9C8A"),
	b = Color3.fromHex("3E8FE0"), B = Color3.fromHex("24518F"), c = Color3.fromHex("A9DCFF"),
	g = Color3.fromHex("6FBF4B"), G = Color3.fromHex("3B7A35"),
	y = Color3.fromHex("E2A93B"), Y = Color3.fromHex("9A6424"), w = Color3.fromHex("FFF4E0"),
	s = Color3.fromHex("B9BFD0"), S = Color3.fromHex("6C7189"),
	m = Color3.fromHex("8A5832"), M = Color3.fromHex("5A3620"),
	v = Color3.fromHex("9A63D0"), V = Color3.fromHex("5E3690"),
	k = Color3.fromHex("3A342A"), -- silhueta
}

local DESENHOS: { [string]: { string } } = {
	HP = { -- coração
		".........", ".rr...rr.", "rpprrrrrr", "rprrrrrrr", "rrrrrrrrR", ".rrrrrrR.", "..rrrrR..", "...rrR...", "....R....",
	},
	MP = { -- gota
		"....b....", "....b....", "...bbb...", "..bcbbb..", ".bcbbbbb.", ".bcbbbbB.", ".bbbbbbB.", "..bbbBB..", "...BBB...",
	},
	SP = { -- raio
		"....yyyy.", "...yyyy..", "..yyyy...", ".yyyyyyy.", "...yyyY..", "..yyyY...", "..yyY....", ".yyY.....", ".yY......",
	},
	VIT = { -- coração
		".........", ".rr...rr.", "rpprrrrrr", "rprrrrrrr", "rrrrrrrrR", ".rrrrrrR.", "..rrrrR..", "...rrR...", "....R....",
	},
	STR = { -- espada
		".......ss", "......sws", ".....sws.", "....sws..", "y..sws...", "yysws....", ".yys.....", ".mYyy....", "m...yy...",
	},
	END = { -- escudo
		"SSSSSSSSS", "SbbbybbBS", "SbbbybbBS", "SyyyyyyyS", "SbbbybbBS", "SbbbybbBS", ".SbbybBS.", "..SbyBS..", "...SSS...",
	},
	INT = { -- livro
		".........", "vvvv.vvvv", "vwwwvwwwv", "vwSwvwSwv", "vwwwvwwwv", "vwSwvwSwv", "vwwwvwwwv", "VVVVVVVVV", ".........",
	},
	DEX = { -- alvo
		"..rrrrr..", ".rwwwwwr.", "rwwrrrwwr", "rwrwwwrwr", "rwrwywrwr", "rwrwwwrwr", "rwwrrrwwr", ".rwwwwwr.", "..rrrrr..",
	},
	LCK = { -- trevo
		"..gg.gg..", ".gggggggg", ".gggGgggg", "..gGgGgg.", ".gggGgggg", ".gggggggg", "..gg.gg..", "....GG...", ".....GG..",
	},
	Cabeca = {
		"..kkkkk..", ".kkkkkkk.", "kkkkkkkkk", "kkkkkkkkk", "kk..k..kk", "kk..k..kk", "kkk.k.kkk", "kkk...kkk", ".kk...kk.",
	},
	Torso = {
		"kk.....kk", "kkkk.kkkk", "kkkkkkkkk", "kkkkkkkkk", ".kkkkkkk.", ".kkkkkkk.", ".kkkkkkk.", ".kkkkkkk.", "..kkkkk..",
	},
	Botas = {
		".kkkk....", ".kkkk....", ".kkkk....", ".kkkk....", ".kkkkk...", ".kkkkkkk.", ".kkkkkkkk", ".kkkkkkkk", ".kk..kkkk",
	},
	Acessorio = {
		"...kkk...", "...kkk...", "....k....", "..kkkkk..", ".kk...kk.", ".k.....k.", ".k.....k.", ".kk...kk.", "..kkkkk..",
	},
	MaoDireita = {
		".......kk", "......kkk", ".....kkk.", "....kkk..", "k..kkk...", "kkkkk....", ".kkk.....", ".kkkk....", "k...k....",
	},
	MaoEsquerda = {
		"kkkkkkkkk", "kkkkkkkkk", "kkkkkkkkk", "kkkkkkkkk", "kkkkkkkkk", ".kkkkkkk.", ".kkkkkkk.", "..kkkkk..", "....k....",
	},
}

local Icones = {}
Icones.LADO = 9

-- Quadradinhos vizinhos da mesma cor viram uma faixa só
function Icones.desenhar(pai: Instance, nome: string, posicao: UDim2, px: number): Frame?
	local linhas = DESENHOS[nome]
	if not linhas then
		return nil
	end
	local icone = Instance.new("Frame")
	icone.Name = "Icone"
	icone.BackgroundTransparency = 1
	icone.Position = posicao
	icone.Size = UDim2.fromOffset(Icones.LADO * px, Icones.LADO * px)
	icone.Parent = pai
	for y, linha in linhas do
		local x = 1
		while x <= #linha do
			local letra = string.sub(linha, x, x)
			local fim = x
			while string.sub(linha, fim + 1, fim + 1) == letra do
				fim += 1
			end
			local cor = PALETA[letra]
			if cor then
				local faixa = Instance.new("Frame")
				faixa.Name = "Faixa"
				faixa.BorderSizePixel = 0
				faixa.BackgroundColor3 = cor
				faixa.Position = UDim2.fromOffset((x - 1) * px, (y - 1) * px)
				faixa.Size = UDim2.fromOffset((fim - x + 1) * px, px)
				faixa.Parent = icone
			end
			x = fim + 1
		end
	end
	return icone
end

return Icones
