--!strict
-- Alfabeto em blocos da logo e do botão PLAY. Cada # é um cubo.
-- Para escrever outra coisa, basta desenhar as letras que faltam aqui.

export type Cubo = { coluna: number, linha: number, letra: number }

local LETRAS: { [string]: { string } } = {
	A = { ".####.", "######", "##..##", "##..##", "######", "######", "##..##", "##..##" },
	B = { "#####.", "######", "##..##", "#####.", "######", "##..##", "######", "#####." },
	E = { "######", "######", "##....", "#####.", "#####.", "##....", "######", "######" },
	G = { ".#####", "######", "##....", "##.###", "##.###", "##..##", "######", ".#####" },
	L = { "##....", "##....", "##....", "##....", "##....", "##....", "######", "######" },
	N = { "##...##", "###..##", "####.##", "#######", "##.####", "##..###", "##...##", "##...##" },
	O = { ".####.", "######", "##..##", "##..##", "##..##", "##..##", "######", ".####." },
	P = { "#####.", "######", "##..##", "######", "#####.", "##....", "##....", "##...." },
	R = { "#####.", "######", "##..##", "##..##", "#####.", "####..", "##.##.", "##..##" },
	U = { "##..##", "##..##", "##..##", "##..##", "##..##", "##..##", "######", ".####." },
	Y = { "##..##", "##..##", "##..##", "######", ".####.", "..##..", "..##..", "..##.." },
	-- Primeira e última letra da logo: descem mais que as outras e seguram a espada
	["D+"] = {
		"#####.", "######", "##..##", "##..##", "##..##", "##..##",
		"##..##", "##..##", "##..##", "##..##", "######", "#####.",
	},
	["E+"] = {
		"######", "######", "##....", "##....", "##....", "#####.",
		"#####.", "##....", "##....", "##....", "######", "######",
	},
}

local Letras = {}

Letras.LOGO = { "D+", "U", "N", "G", "E", "O", "N", "B", "O", "R", "N", "E+" }

-- Devolve os cubos do texto (coluna e linha a partir de 0) e a largura total em cubos
function Letras.montar(texto: { string }): ({ Cubo }, number)
	local cubos: { Cubo } = {}
	local inicio = 0
	for indice, nome in texto do
		local desenho = LETRAS[nome]
		assert(desenho, `[Letras] Falta desenhar a letra {nome}`)
		for linha, fileira in desenho do
			for coluna = 1, #fileira do
				if string.sub(fileira, coluna, coluna) == "#" then
					table.insert(cubos, { coluna = inicio + coluna - 1, linha = linha - 1, letra = indice })
				end
			end
		end
		inicio += #desenho[1] + 1
	end
	return cubos, inicio - 1
end

return Letras
