--!strict
-- PecasHud: o que os indicadores da tela (Hud, Equipado, MagiasHud, ContadorDano, Chat) têm em comum: a tela com a escala,
-- quando aparecer, as cores e o desenho em quadradinhos do mesmo tamanho, sem nada girado nem suavizado.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local IconeMira = require(script.Parent:WaitForChild("IconeMira")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any

local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any

local OURO, PONTO, ESCURO = IconeMira.OURO, IconeMira.PONTO, IconeMira.ESCURO
local BRONZE = Color3.fromHex("8A6128") -- ouro na sombra
local FERRUGEM = Color3.fromHex("50371B") -- ouro mais na sombra, e enfeites apagados
local TAMANHOS = { Pequeno = -1, Grande = 1 } -- pixels a mais em cada quadradinho

local quadro = Blocos.quadro
local jogador = Players.LocalPlayer

local PecasHud = {}
PecasHud.OURO, PecasHud.PONTO, PecasHud.ESCURO = OURO, PONTO, ESCURO
PecasHud.BRONZE, PecasHud.FERRUGEM = BRONZE, FERRUGEM

--------------------------------------------------------------------------------
-- TELA
--------------------------------------------------------------------------------

-- Pixels de cada quadradinho: 3 em 1080p, 4 em 1440p; inteiro para ficar todo mundo do mesmo tamanho
function PecasHud.escala(area: Vector2): number
	local normal = math.clamp(math.round(math.min(area.Y / 360, area.X / 600)), 2, 8)
	return normal + (TAMANHOS[Ajustes.valor("TamanhoHud")] or 0)
end

-- ScreenGui com um corpo de "largura" x "altura" quadradinhos. "lugar" recebe a área da tela e o tamanho do
-- corpo, em pixels, e devolve o canto dele (sem "lugar", fica no canto de cima, à esquerda). Devolve também a função
-- que o recoloca, para quem muda de lugar
function PecasHud.tela(nome: string, largura: number, altura: number, lugar: ((area: Vector2, tamanho: Vector2) -> Vector2)?): (ScreenGui, Frame, () -> ())
	local gui = Instance.new("ScreenGui")
	gui.Name = nome
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 1
	gui.Enabled = false
	local corpo = quadro(gui, "Corpo", UDim2.new(), UDim2.fromOffset(largura, altura), ESCURO)
	corpo.BackgroundTransparency = 1
	local escala = Instance.new("UIScale")
	escala.Parent = corpo

	local function ajustar()
		local area = gui.AbsoluteSize
		local px = PecasHud.escala(area)
		escala.Scale = px
		if lugar then
			-- Em pixels inteiros, para os quadradinhos não borrarem
			local canto = lugar(area, Vector2.new(largura, altura) * px)
			corpo.Position = UDim2.fromOffset(math.floor(canto.X), math.floor(canto.Y))
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajustar)
	gui.Parent = jogador:WaitForChild("PlayerGui")
	Ajustes.acompanhar(ajustar)
	return gui, corpo, ajustar
end

-- No jogo, com a "opcao" das configurações ligada e sem nenhum menu na frente
function PecasHud.aparece(opcao: string): boolean
	return Ajustes.ligado(opcao) and jogador:GetAttribute("NoMenu") == false and not MenuInicial.aberto() and not MenuJogo.aberto()
end

--------------------------------------------------------------------------------
-- DESENHO
--------------------------------------------------------------------------------

function PecasHud.bloco(pai: Instance, x: number, y: number, largura: number, altura: number, cor: Color3): Frame
	return quadro(pai, "Bloco", UDim2.fromOffset(x, y), UDim2.fromOffset(largura, altura), cor)
end

-- Desenha um losango perguntando a cor de cada quadradinho pela distância até o centro (em passos,
-- sem diagonal) e pela posição. Vizinhos da mesma cor viram uma faixa só.
function PecasHud.losango(pai: Instance, centro: Vector2, raio: number, corEm: (number, number, number) -> Color3?): { Frame }
	local faixas = {}
	for y = math.floor(centro.Y - raio), math.ceil(centro.Y + raio) do
		local inicio, cor = 0, nil :: Color3?
		local fim = math.ceil(centro.X + raio) + 1
		for x = math.floor(centro.X - raio), fim do
			local dx, dy = x - centro.X, y - centro.Y
			local distancia = math.abs(dx) + math.abs(dy)
			local nova = if distancia <= raio then corEm(distancia, dx, dy) else nil
			if nova ~= cor then
				if cor then
					table.insert(faixas, PecasHud.bloco(pai, inicio, y, x - inicio, 1, cor))
				end
				inicio, cor = x, nova
			end
		end
	end
	return faixas
end

local bloco, losango = PecasHud.bloco, PecasHud.losango

-- O losango da mira: contorno escuro, aro dourado e um ponto no meio. Devolve a função que acende
function PecasHud.enfeite(pai: Instance, centro: Vector2, raio: number): (boolean) -> ()
	losango(pai, centro, raio + 1, function()
		return ESCURO
	end)
	local aro = losango(pai, centro, raio, function(distancia)
		return if distancia > raio - 1 then OURO else nil
	end)
	local ponto = losango(pai, centro, 0, function()
		return PONTO
	end)
	return function(aceso: boolean)
		for _, f in aro do
			f.BackgroundColor3 = if aceso then OURO else BRONZE
		end
		for _, f in ponto do
			f.BackgroundColor3 = if aceso then PONTO else FERRUGEM
		end
	end
end

-- Desenho de "lado" x "lado", um quadradinho por letra. Vizinhos da mesma cor viram uma faixa só
function PecasHud.pintar(pai: Instance, lado: number, corEm: (number, number) -> Color3?)
	pai:ClearAllChildren()
	for y = 1, lado do
		local inicio, cor = 1, nil :: Color3?
		for x = 1, lado + 1 do
			local nova = if x <= lado then corEm(x, y) else nil
			if nova ~= cor then
				if cor then
					bloco(pai, inicio - 1, y - 1, x - inicio, 1, cor)
				end
				inicio, cor = x, nova
			end
		end
	end
end

--------------------------------------------------------------------------------
-- CASAS DO CANTO (equipado e magias)
--------------------------------------------------------------------------------

local DESENHO, BORDA = 20, 2 -- o desenho, e contorno com moldura
local LADO = DESENHO + BORDA * 2
PecasHud.DESENHO, PecasHud.LADO = DESENHO, LADO
PecasHud.SOBRA = 3 -- quanto a plaquinha da tecla passa do quadrado para cima e para a direita
PecasHud.MARGEM = 4 -- até o fim da tela
PecasHud.PASSO = LADO + PecasHud.SOBRA + 2 -- de uma casa à outra

-- Quadrado com moldura; "x" é o canto dele. Devolve o lugar do desenho e a função que acende a moldura
function PecasHud.casa(pai: Instance, x: number): (Frame, (boolean) -> ())
	local fundo = bloco(pai, x, PecasHud.SOBRA, LADO, LADO, ESCURO)
	local claras = { bloco(fundo, 1, 1, LADO - 2, 1, OURO), bloco(fundo, 1, 2, 1, LADO - 3, OURO) }
	local escuras = { bloco(fundo, 2, LADO - 2, LADO - 3, 1, BRONZE), bloco(fundo, LADO - 2, 2, 1, LADO - 4, BRONZE) }
	local interior = bloco(fundo, BORDA, BORDA, DESENHO, DESENHO, Color3.fromHex("261F1B"))
	return interior, function(aceso: boolean)
		for _, f in claras do
			f.BackgroundColor3 = if aceso then EstiloMenu.LUZ else OURO
		end
		for _, f in escuras do
			f.BackgroundColor3 = if aceso then OURO else BRONZE
		end
	end
end

--------------------------------------------------------------------------------
-- LETRAS
--------------------------------------------------------------------------------

export type Letras = { [string]: { string } }

PecasHud.NUMEROS = {
	["0"] = { ".###.", "##.##", "##.##", "##.##", "##.##", "##.##", "##.##", "##.##", ".###." },
	["1"] = { "..##.", ".###.", "#.##.", "..##.", "..##.", "..##.", "..##.", "..##.", ".####" },
	["2"] = { ".###.", "##.##", "#..##", "...##", "..##.", ".##..", "##...", "##..#", "#####" },
	["3"] = { ".###.", "##.##", "#..##", "...##", "..##.", "...##", "#..##", "##.##", ".###." },
	["4"] = { "...##", "..###", ".#.##", "#..##", "#..##", "#####", "...##", "...##", "..###" },
	["5"] = { "#####", "##..#", "##...", "####.", "...##", "...##", "#..##", "##.##", ".###." },
	["6"] = { "..##.", ".##..", "##...", "####.", "##.##", "##.##", "##.##", "##.##", ".###." },
	["7"] = { "#####", "#..##", "...##", "..##.", "..##.", ".##..", ".##..", ".##..", ".##.." },
	["8"] = { ".###.", "##.##", "##.##", "##.##", ".###.", "##.##", "##.##", "##.##", ".###." },
	["9"] = { ".###.", "##.##", "##.##", "##.##", ".####", "...##", "...##", "..##.", ".##.." },
} :: Letras
-- Cinco de altura. Também servem de número onde os grandes não cabem
PecasHud.LETRAS = {
	["0"] = { "###", "#.#", "#.#", "#.#", "###" },
	["1"] = { ".#.", "##.", ".#.", ".#.", "###" },
	["2"] = { "##.", "..#", ".#.", "#..", "###" },
	["3"] = { "##.", "..#", ".#.", "..#", "##." },
	["4"] = { "#.#", "#.#", "###", "..#", "..#" },
	["5"] = { "###", "#..", "##.", "..#", "##." },
	["6"] = { ".##", "#..", "###", "#.#", "###" },
	["7"] = { "###", "..#", ".#.", ".#.", ".#." },
	["8"] = { "###", "#.#", "###", "#.#", "###" },
	["9"] = { "###", "#.#", "###", "..#", "##." },
	["A"] = { "###", "#.#", "###", "#.#", "#.#" },
	["B"] = { "##.", "#.#", "##.", "#.#", "##." },
	["C"] = { ".##", "#..", "#..", "#..", ".##" },
	["D"] = { "##.", "#.#", "#.#", "#.#", "##." },
	["E"] = { "###", "#..", "##.", "#..", "###" },
	["F"] = { "###", "#..", "##.", "#..", "#.." },
	["G"] = { ".##", "#..", "#.#", "#.#", ".##" },
	["H"] = { "#.#", "#.#", "###", "#.#", "#.#" },
	["I"] = { "###", ".#.", ".#.", ".#.", "###" },
	["J"] = { "..#", "..#", "..#", "#.#", ".#." },
	["K"] = { "#.#", "#.#", "##.", "#.#", "#.#" },
	["L"] = { "#..", "#..", "#..", "#..", "###" },
	["M"] = { "#...#", "##.##", "#.#.#", "#...#", "#...#" },
	["N"] = { "#..#", "##.#", "#.##", "#..#", "#..#" },
	["O"] = { "###", "#.#", "#.#", "#.#", "###" },
	["P"] = { "###", "#.#", "###", "#..", "#.." },
	["Q"] = { "###.", "#.#.", "#.#.", "###.", "..##" },
	["R"] = { "##.", "#.#", "##.", "#.#", "#.#" },
	["S"] = { ".##", "#..", ".#.", "..#", "##." },
	["T"] = { "###", ".#.", ".#.", ".#.", ".#." },
	["U"] = { "#.#", "#.#", "#.#", "#.#", "###" },
	["V"] = { "#.#", "#.#", "#.#", ".#.", ".#." },
	["W"] = { "#...#", "#...#", "#.#.#", "##.##", "#...#" },
	["X"] = { "#.#", "#.#", ".#.", "#.#", "#.#" },
	["Y"] = { "#.#", "#.#", ".#.", ".#.", ".#." },
	["Z"] = { "###", "..#", ".#.", "#..", "###" },
	["Ç"] = { ".##", "#..", "#..", ".##", ".#." },
	[" "] = { "..", "..", "..", "..", ".." },
	[","] = { "..", "..", "..", ".#", "#." },
	["."] = { ".", ".", ".", ".", "#" },
	[";"] = { "..", ".#", "..", ".#", "#." },
	["'"] = { "#", "#", ".", ".", "." },
	["["] = { "##", "#.", "#.", "#.", "##" },
	["]"] = { "##", ".#", ".#", ".#", "##" },
	["-"] = { "...", "...", "###", "...", "..." },
	["="] = { "...", "###", "...", "###", "..." },
	["/"] = { "..#", "..#", ".#.", "#..", "#.." },
	["\\"] = { "#..", "#..", ".#.", "..#", "..#" },
	["+"] = { "...", ".#.", "###", ".#.", "..." },
	["~"] = { "....", ".#.#", "#.#.", "....", "...." },
	["`"] = { "#.", ".#", "..", "..", ".." },
	["´"] = { ".#", "#.", "..", "..", ".." },
	["*"] = { "#.#", ".#.", "#.#", "...", "..." },
	["↑"] = { "..#..", ".###.", "#.#.#", "..#..", "..#.." },
	["↓"] = { "..#..", "..#..", "#.#.#", ".###.", "..#.." },
	["←"] = { "..#..", ".#...", "#####", ".#...", "..#.." },
	["→"] = { "..#..", "...#.", "#####", "...#.", "..#.." },
} :: Letras

-- Uma por caractere: "Ç" ocupa mais de um byte
local function separar(conteudo: string): { string }
	local lista = {}
	for _, codigo in utf8.codes(conteudo) do
		table.insert(lista, utf8.char(codigo))
	end
	return lista
end

-- Todas as letras têm desenho?
function PecasHud.escreve(conteudo: string, letras: Letras): boolean
	for _, letra in separar(conteudo) do
		if not letras[letra] then
			return false
		end
	end
	return true
end

-- Nomes que não cabem numa plaquinha
local CURTAS: { [string]: string } = {
	MouseLeftButton = "M1", MouseRightButton = "M2", MouseMiddleButton = "M3",
	Up = "↑", Down = "↓", Left = "←", Right = "→", Return = "ENTER", CapsLock = "CAPS",
	Delete = "DEL", Insert = "INS", PageUp = "PGUP", PageDown = "PGDN",
}

-- A tecla de um comando como ela cabe numa plaquinha, só com letras que têm desenho ("" = sem tecla)
function PecasHud.tecla(acao: string): string
	local tecla = Ajustes.tecla(acao)
	if tecla == "" then
		return ""
	end
	local nome = CURTAS[tecla] or (string.gsub(string.upper(Teclas.nome(acao)), "ç", "Ç"))
	return if PecasHud.escreve(nome, PecasHud.LETRAS) then nome else string.upper(tecla) -- sinal sem desenho: em inglês
end

function PecasHud.largura(conteudo: string, letras: Letras): number
	local largura = -1
	for _, letra in separar(conteudo) do
		largura += #letras[letra][1] + 1
	end
	return largura
end

-- Plaquinha com a tecla do comando no canto da casa que começa em "x". Cresce para a esquerda, presa no canto. Devolve a
-- função que a reescreve se a tecla mudou
function PecasHud.placa(pai: Instance, x: number, acao: string): () -> ()
	local placa = bloco(pai, x, 0, 0, 9, ESCURO)
	placa.ZIndex = 2
	local escrita: string? = nil
	return function()
		local nome = PecasHud.tecla(acao)
		if nome == escrita then
			return
		end
		escrita = nome
		placa:ClearAllChildren()
		placa.Visible = nome ~= ""
		if placa.Visible then
			local largura = PecasHud.largura(nome, PecasHud.LETRAS) + 4
			placa.Position = UDim2.fromOffset(x + LADO + PecasHud.SOBRA - largura, 0)
			placa.Size = UDim2.fromOffset(largura, 9)
			bloco(placa, 1, 1, largura - 2, 7, FERRUGEM)
			PecasHud.escrever(placa, nome, PecasHud.LETRAS, 2, 2, function()
				return PONTO
			end)
		end
	end
end

-- "corDa" recebe a linha de 0 a 1. "contorno" = um quadradinho escuro em volta, para ler sobre qualquer fundo
function PecasHud.escrever(pai: Instance, conteudo: string, letras: Letras, x: number, y: number, corDa: (number) -> Color3, contorno: boolean?)
	for _, letra in separar(conteudo) do
		local desenho = letras[letra]
		for linha, pontos in desenho do
			for inicio, trecho in string.gmatch(pontos, "()(#+)") do
				local onde, quantos = x + (inicio :: any) - 1, #(trecho :: any)
				bloco(pai, onde, y + linha - 1, quantos, 1, corDa((linha - 1) / (#desenho - 1))).ZIndex = 2
				if contorno then
					bloco(pai, onde - 1, y + linha - 2, quantos + 2, 3, ESCURO)
				end
			end
		end
		x += #desenho[1] + 1
	end
end

return PecasHud
