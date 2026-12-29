--!strict
-- Hud: no canto de cima, à esquerda, o losango com o nível e, saindo dele, as barras de vida, mana e
-- vigor, cada uma menor que a de cima. O EXP é uma linha que contorna o losango a partir da ponta de
-- cima; quando ela se fecha, o nível sobe. Os números vêm dos Attributes do Player (StatusService).
-- Tudo é desenhado em quadradinhos do mesmo tamanho, sem nada girado nem suavizado, como o losango da
-- trava de mira. As medidas são em quadradinhos: a escala, sempre inteira, diz quantos pixels cada um
-- tem.
-- Os enfeites são o losango da trava de mira (IconeMira): um em cada ponta, que acende quando o EXP
-- passa por ela, e um no fim de cada barra. Some no menu inicial e com o menu do M aberto.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local RPGConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RPGConfig")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local IconeMira = require(script.Parent:WaitForChild("IconeMira")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any
local Vigor = require(script.Parent:WaitForChild("Vigor")) :: any

local RAIO = 24 -- do centro do losango até a ponta
local TRILHO = 18 -- distância do centro em que corre a linha do EXP
local PEDRA = 15 -- daqui para dentro é a pedra com o número
local CENTRO = Vector2.new(RAIO + 5, RAIO + 3)
-- De cima para baixo. "topo" conta do centro do losango; "altura" e "largura" são só da parte que
-- enche, sem a moldura. Uma barra divide o contorno escuro com a de baixo
local BARRAS = {
	{ nome = "HP", topo = -9, largura = 100, altura = 5, enfeite = 4 },
	{ nome = "MP", topo = -1, largura = 78, altura = 4, enfeite = 3.5 },
	{ nome = "SP", topo = 6, largura = 58, altura = 3, enfeite = 3 },
}
local OURO, PONTO, ESCURO = IconeMira.OURO, IconeMira.PONTO, IconeMira.ESCURO
local BRONZE = Color3.fromHex("8A6128") -- ouro na sombra
local FERRUGEM = Color3.fromHex("50371B") -- ouro mais na sombra, e enfeites apagados
local EXAUSTO = Color3.fromHex("B8352A") -- a barra de vigor enquanto o personagem está ofegante
local ENCHER = 14 -- quanto maior, mais depressa a barra chega ao valor novo
local ESPERA = 0.4 -- segundos em que o que foi perdido fica claro antes de escorrer
local ESCORRER = 0.9 -- barras por segundo
local RAIZ = 5 -- quanto a barra entra por baixo do losango, que é inclinado, para não sobrar fresta
local AOS_POUCOS = 0.02 -- parte da barra: uma queda menor que esta não deixa rastro
local RAPIDEZ = 5 -- a linha do EXP alcança o valor certo nesse ritmo
local MINIMO = 0.12 -- voltas por segundo, para o fim do caminho não se arrastar
local PULO = 3 -- diferença de níveis a partir da qual não vale animar
local APAGAR = 1.1 -- segundos do clarão ao subir de nível

local quadro = Blocos.quadro
local jogador = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "HudGui"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 1
gui.Enabled = false

local corpo = quadro(gui, "Corpo", UDim2.new(), UDim2.fromOffset(160, 56), ESCURO)
corpo.BackgroundTransparency = 1
local escala = Instance.new("UIScale")
escala.Parent = corpo

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------

local function camada(nome: string, altura: number): Frame
	local f = quadro(corpo, nome, UDim2.new(), UDim2.fromScale(1, 1), ESCURO)
	f.BackgroundTransparency = 1
	f.ZIndex = altura
	return f
end

local function bloco(pai: Instance, x: number, y: number, largura: number, altura: number, cor: Color3): Frame
	return quadro(pai, "Bloco", UDim2.fromOffset(x, y), UDim2.fromOffset(largura, altura), cor)
end

-- Desenha um losango perguntando a cor de cada quadradinho pela distância até o centro (em passos,
-- sem diagonal) e pela posição. Vizinhos da mesma cor viram uma faixa só. Com o centro em meio
-- quadradinho o losango fica com lado par
local function losango(pai: Instance, centro: Vector2, raio: number, corEm: (number, number, number) -> Color3?): { Frame }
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
					table.insert(faixas, bloco(pai, inicio, y, x - inicio, 1, cor))
				end
				inicio, cor = x, nova
			end
		end
	end
	return faixas
end

-- O losango da mira: contorno escuro, aro dourado e um ponto no meio. Devolve a função que acende
local function enfeite(pai: Instance, centro: Vector2, raio: number): (boolean) -> ()
	losango(pai, centro, raio + 1, function()
		return ESCURO
	end)
	local aro = losango(pai, centro, raio, function(distancia)
		return if distancia > raio - 1 then OURO else nil
	end)
	-- Com o centro em meio quadradinho não há um no meio: o ponto são os quatro em volta
	local ponto = losango(pai, centro, if centro.Y % 1 == 0 then 0 else 1, function()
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

local LETRAS: { [string]: { string } } = {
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
	L = { "#..", "#..", "#..", "#..", "###" },
	V = { "#.#", "#.#", "#.#", ".#.", ".#." },
}
-- Do nível 100 em diante os números grandes não cabem na pedra
local PEQUENAS: { [string]: { string } } = {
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
}

-- Escreve centralizado no losango, com a primeira linha em "topo". "corDa" recebe a linha de 0 a 1
local function escrever(pai: Instance, conteudo: string, letras: { [string]: { string } }, topo: number, corDa: (number) -> Color3)
	local largura = -1
	for letra in string.gmatch(conteudo, ".") do
		largura += #letras[letra][1] + 1
	end
	local x = CENTRO.X - (largura - 1) // 2
	for letra in string.gmatch(conteudo, ".") do
		local desenho = letras[letra]
		for linha, pontos in desenho do
			for inicio, trecho in string.gmatch(pontos, "()(#+)") do
				bloco(pai, x + (inicio :: any) - 1, CENTRO.Y + topo + linha - 1, #(trecho :: any), 1, corDa((linha - 1) / (#desenho - 1)))
			end
		end
		x += #desenho[1] + 1
	end
end

--------------------------------------------------------------------------------
-- BARRAS
--------------------------------------------------------------------------------

local CLARO, PRETO = Color3.new(1, 1, 1), Color3.new()

local barras: { any } = {}

local function novaBarra(info: any): any
	local pai = camada(info.nome, 1)
	local L, A = info.largura, info.altura
	local topo = CENTRO.Y + info.topo
	local meio = topo + (A - 1) / 2
	-- Começa na beirada do losango, que fica por cima e esconde a quina
	local x = math.floor(CENTRO.X + RAIO - math.abs(meio - CENTRO.Y))

	bloco(pai, x - RAIZ, topo - 2, L + RAIZ + 2, A + 4, ESCURO)
	bloco(pai, x - RAIZ, topo - 1, L + RAIZ + 1, 1, OURO)
	bloco(pai, x - RAIZ, topo + A, L + RAIZ + 1, 1, BRONZE)
	-- Rebites na moldura a cada quarto da barra
	for quarto = 1, 3 do
		local lugar = x + math.round(L * quarto / 4)
		bloco(pai, lugar - 1, topo - 1, 3, 1, FERRUGEM)
		bloco(pai, lugar, topo - 1, 1, 1, PONTO)
		bloco(pai, lugar - 1, topo + A, 3, 1, FERRUGEM)
		bloco(pai, lugar, topo + A, 1, 1, OURO)
	end
	bloco(pai, x - RAIZ, topo, L + RAIZ, A, Color3.fromHex("2B2118"))
	bloco(pai, x - RAIZ, topo, L + RAIZ, 1, Color3.fromHex("1A130E")) -- sombra da moldura

	local perdido = bloco(pai, x - RAIZ, topo, 0, A, CLARO)
	local cheia = bloco(pai, x - RAIZ, topo, 0, A, CLARO)
	local luz = quadro(cheia, "Luz", UDim2.new(), UDim2.new(1, 0, 0, 1), CLARO)
	local sombra = quadro(cheia, "Sombra", UDim2.new(0, 0, 1, -1), UDim2.new(1, 0, 0, 1), CLARO)
	local ponta = quadro(cheia, "Ponta", UDim2.new(1, -1, 0, 0), UDim2.new(0, 1, 1, 0), CLARO)

	-- O fim da barra: o losango da mira e, depois dele, uma ponta de lança
	local fim = Vector2.new(x + L + 1, meio)
	local lanca = info.enfeite + 1
	for y = topo - 1, topo + A do
		local recuo = math.abs(y - meio)
		if recuo <= 1 then
			bloco(pai, fim.X, y, math.ceil(lanca + 3 - recuo), 1, ESCURO)
		end
	end
	for y = topo, topo + A - 1 do
		if math.abs(y - meio) < 1 then
			bloco(pai, fim.X, y, math.ceil(lanca + 1.5), 1, BRONZE)
		end
	end
	-- Altura par: o enfeite também tem lado par
	enfeite(pai, if meio % 1 == 0 then fim else fim + Vector2.new(0.5, 0), info.enfeite)

	local barra = { alvo = 0, visto = 0, rastro = 0, espera = 0, escorrendo = false }

	function barra.pintar(cor: Color3)
		perdido.BackgroundColor3 = cor:Lerp(EstiloMenu.LUZ, 0.7)
		cheia.BackgroundColor3 = cor
		luz.BackgroundColor3 = cor:Lerp(CLARO, 0.35)
		sombra.BackgroundColor3 = cor:Lerp(PRETO, 0.4)
		ponta.BackgroundColor3 = cor:Lerp(CLARO, 0.6)
	end

	function barra.encher(fracao: number)
		fracao = math.clamp(fracao, 0, 1)
		-- Descendo aos poucos, como na corrida, não deixa rastro claro
		if barra.alvo - fracao > AOS_POUCOS then
			barra.escorrendo = true
			barra.espera = ESPERA
		end
		barra.alvo = fracao
	end

	-- Sempre em quadradinhos inteiros; com um fio de vida ainda aparece um
	local function medir(fracao: number): UDim2
		local n = if fracao > 0.001 then RAIZ + math.max(math.round(fracao * L), 1) else 0
		return UDim2.fromOffset(n, A)
	end

	function barra.animar(dt: number)
		barra.visto += (barra.alvo - barra.visto) * math.min(dt * ENCHER, 1)
		if barra.escorrendo then
			barra.espera -= dt
			if barra.espera <= 0 then
				barra.rastro -= ESCORRER * dt
			end
			barra.escorrendo = barra.rastro > barra.visto
		end
		if not barra.escorrendo then
			barra.rastro = barra.visto
		end
		cheia.Size = medir(barra.visto)
		cheia.Visible = cheia.Size.X.Offset > 0
		perdido.Size = medir(barra.rastro)
	end

	barra.pintar(EstiloMenu.VITAIS[info.nome])
	return barra
end

local exausto = false

for _, info in BARRAS do
	local barra = novaBarra(info)
	barras[info.nome] = barra
	local maximo = "Max" .. info.nome
	local function mostrar()
		local atual, total = jogador:GetAttribute(info.nome), jogador:GetAttribute(maximo)
		if type(atual) == "number" and type(total) == "number" then
			barra.encher(atual / math.max(total, 1))
		end
	end
	jogador:GetAttributeChangedSignal(info.nome):Connect(mostrar)
	jogador:GetAttributeChangedSignal(maximo):Connect(mostrar)
	mostrar()
end

--------------------------------------------------------------------------------
-- LOSANGO
--------------------------------------------------------------------------------

local PEDRAS = { Color3.fromHex("463C31"), Color3.fromHex("352D26"), Color3.fromHex("261F1B"), Color3.fromHex("1A1514") }
local SULCO = Color3.fromHex("33271A")

-- De fora para dentro: contorno escuro, moldura de ouro, o sulco do EXP, um fio de bronze e a pedra
losango(camada("Losango", 3), CENTRO, RAIO, function(distancia, dx, dy)
	if distancia > RAIO - 2 then
		return ESCURO
	elseif distancia > TRILHO + 1 then
		-- Um rebite no meio de cada lado; a luz vem de cima
		if math.abs(math.abs(dx) - math.abs(dy)) <= 1 then
			return if distancia == TRILHO + 3 then PONTO else FERRUGEM
		end
		return if distancia == TRILHO + 2 then (if dy < 0 then BRONZE else FERRUGEM) elseif dy < 0 then OURO else BRONZE
	elseif distancia == TRILHO + 1 or distancia == TRILHO - 2 then
		return ESCURO
	elseif distancia > PEDRA + 1 then
		return SULCO
	elseif distancia == PEDRA then
		return if dy < 0 then FERRUGEM else BRONZE
	end
	-- Pedra: escurece para baixo, com os tons misturados em xadrez
	local tom = 1 + (dy + PEDRA) / (PEDRA * 2) * (#PEDRAS - 1)
	local resto = tom % 1
	local sobe = if (dx + dy) % 2 == 0 then resto > 0.33 else resto > 0.66
	return PEDRAS[math.clamp(math.floor(tom) + (if sobe then 1 else 0), 1, #PEDRAS)]
end)

-- A linha do EXP, um quadradinho de cada vez, a partir da ponta de cima e no sentido do relógio. Os
-- que ficam embaixo dos enfeites das pontas não contam
local passos: { { Frame } } = {}
local volta = camada("Volta", 4)
local direcao, lado = Vector2.new(0, -1), Vector2.new(1, 0)
for _ = 1, 4 do
	for i = 3, TRILHO - 3 do
		local passo = {}
		for fundo = 0, 1 do
			local lugar = CENTRO + direcao * (TRILHO - i - (if i <= TRILHO // 2 then fundo else 0)) + lado * (i - (if i > TRILHO // 2 then fundo else 0))
			table.insert(passo, bloco(volta, lugar.X, lugar.Y, 1, 1, if fundo == 0 then EstiloMenu.LUZ else OURO))
		end
		table.insert(passos, passo)
	end
	direcao, lado = lado, -direcao
end

-- Um enfeite por ponta, na ordem em que a linha passa: cima, direita, baixo e esquerda
local pontas: { (boolean) -> () } = {}
for i, para in { Vector2.new(0, -1), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(-1, 0) } do
	pontas[i] = enfeite(camada("Ponta", 5), CENTRO + para * TRILHO, 3)
end

local textos = camada("Textos", 6)
escrever(textos, "LVL", LETRAS, 4, function()
	return OURO
end)
for x = -5, 5, 2 do
	bloco(textos, CENTRO.X + x, CENTRO.Y + 2, 1, 1, BRONZE)
end
local numero = camada("Nivel", 6)

local clarao = camada("Clarao", 7)
local luzes = losango(clarao, CENTRO, RAIO - 2, function()
	return EstiloMenu.LUZ
end)
clarao.Visible = false

--------------------------------------------------------------------------------
-- NÍVEL E EXP
--------------------------------------------------------------------------------

-- Nível e EXP em um número só: 3.25 = nível 3 com um quarto da volta. Passar de um inteiro é fechar
-- o losango e subir de nível
local alvo: number? = nil
local mostrado: number? = nil
local brilho = 0

local function lerNivel()
	local lvl, exp = jogador:GetAttribute("LVL"), jogador:GetAttribute("EXP")
	if type(lvl) == "number" and type(exp) == "number" then
		local nivel = math.floor(lvl)
		alvo = nivel + math.clamp(exp / RPGConfig.ExpParaSubir(nivel), 0, 0.999)
	end
end

local escrito: number? = nil

local function desenharNivel(valor: number)
	local nivel = math.floor(valor)
	if nivel ~= escrito then
		escrito = nivel
		numero:ClearAllChildren()
		local grande = nivel < 100
		escrever(numero, tostring(nivel), if grande then LETRAS else PEQUENAS, if grande then -8 else -5, function(linha)
			return if linha < 0.6 then PONTO else Color3.fromHex("CDB88C")
		end)
	end
	local acesos = math.floor((valor - nivel) * #passos)
	for i, passo in passos do
		for _, f in passo do
			f.Visible = i <= acesos
		end
	end
	for i, acender in pontas do
		acender(i == 1 or valor - nivel >= (i - 1) / 4)
	end
end

local function animarNivel(dt: number)
	local fim = alvo
	if not fim then
		return
	end
	local atual = mostrado
	if not atual or fim < atual or fim - atual > PULO then
		mostrado = fim
		desenharNivel(fim)
	elseif atual < fim then
		local novo = math.min(atual + math.max((fim - atual) * RAPIDEZ, MINIMO) * dt, fim)
		if math.floor(novo) > math.floor(atual) then
			brilho = 1
		end
		mostrado = novo
		desenharNivel(novo)
	end
	if brilho > 0 then
		brilho = math.max(brilho - dt / APAGAR, 0)
		-- Apaga em degraus, no ritmo do resto do desenho
		local forca = math.ceil(brilho * brilho * 6) / 6
		clarao.Visible = brilho > 0
		for _, f in luzes do
			f.BackgroundTransparency = 1 - 0.75 * forca
		end
	end
end

--------------------------------------------------------------------------------
-- TELA
--------------------------------------------------------------------------------

local function ajustar()
	local area = gui.AbsoluteSize
	-- 3 pixels por quadradinho em 1080p, 4 em 1440p; inteiro para ficar todo mundo do mesmo tamanho
	escala.Scale = math.clamp(math.round(math.min(area.Y / 360, area.X / 600)), 2, 8)
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajustar)
gui.Parent = jogador:WaitForChild("PlayerGui")
ajustar()

-- LVL e EXP mudam juntos ao subir de nível: espera os dois chegarem
for _, nome in { "LVL", "EXP" } do
	jogador:GetAttributeChangedSignal(nome):Connect(function()
		task.defer(lerNivel)
	end)
end
lerNivel()

RunService.PreRender:Connect(function(dt)
	gui.Enabled = jogador:GetAttribute("NoMenu") == false and not MenuInicial.aberto() and not MenuJogo.aberto()
	if gui.Enabled then
		animarNivel(dt)
		for _, barra in barras do
			barra.animar(dt)
		end
	end
	local agora = Vigor.ofegante()
	if agora ~= exausto then
		exausto = agora
		barras.SP.pintar(if agora then EXAUSTO else EstiloMenu.VITAIS.SP)
	end
end)

-- A barra de vida do Roblox sobra, e o chat ocupava este canto
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
local chat = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
if chat then
	chat.VerticalAlignment = Enum.VerticalAlignment.Bottom
end
