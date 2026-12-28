--!strict
-- EstiloMenu: a cara do menu do jogo (pedra da masmorra com moldura de bronze). Cores e peças usadas
-- por todas as abas. Botões e textos vêm do Blocos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local quadro, texto = Blocos.quadro, Blocos.texto

local EstiloMenu = {}

EstiloMenu.PEDRA = Color3.fromHex("20222E")
EstiloMenu.FUNDO = Color3.fromHex("12131B") -- dentro dos cartões e das casas
EstiloMenu.BRONZE = Color3.fromHex("8A6430")
EstiloMenu.OURO = Color3.fromHex("E2A93B")
EstiloMenu.APAGADO = Color3.fromHex("9094AA")
EstiloMenu.BOM = Color3.fromHex("7FD35B")
EstiloMenu.RUIM = Color3.fromHex("E8604C")

local TIJOLOS = { Color3.fromHex("262937"), Color3.fromHex("2B2E3E"), Color3.fromHex("232531") }
local FIADA, TIJOLO = 50, 124
local ENCHER = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

function EstiloMenu.escrever(pai: Instance, nome: string, conteudo: string, tamanho: number, posicao: UDim2, area: UDim2, lado: Enum.TextXAlignment?): TextLabel
	local rotulo = texto(pai, nome, conteudo, tamanho)
	rotulo.Position = posicao
	rotulo.Size = area
	rotulo.TextXAlignment = lado or Enum.TextXAlignment.Left
	return rotulo
end

-- Placa funda na pedra, com um fio de bronze em volta. Devolve o miolo
function EstiloMenu.cartao(pai: Instance, nome: string, posicao: UDim2, tamanho: UDim2): Frame
	local borda = quadro(pai, nome, posicao, tamanho, Blocos.ESCURO)
	local fio = quadro(borda, "Fio", UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6), Color3.fromHex("4A3B27"))
	return quadro(fio, "Miolo", UDim2.fromOffset(2, 2), UDim2.new(1, -4, 1, -4), EstiloMenu.FUNDO)
end

-- Título dourado com um traço de bronze até o fim da linha ("fim" = espaço livre à direita)
function EstiloMenu.titulo(pai: Instance, nome: string, y: number, largura: number, fim: number?): TextLabel
	local rotulo = EstiloMenu.escrever(pai, "Titulo", nome, 20, UDim2.fromOffset(16, y), UDim2.fromOffset(largura, 20))
	rotulo.TextColor3 = EstiloMenu.OURO
	quadro(pai, "Marca", UDim2.fromOffset(0, y + 6), UDim2.fromOffset(8, 8), EstiloMenu.OURO)
	local inicio = 30 + utf8.len(nome) :: number * 12
	quadro(pai, "Traco", UDim2.fromOffset(inicio, y + 9), UDim2.fromOffset(math.max(largura - inicio - (fim or 0), 0), 2), EstiloMenu.BRONZE)
	return rotulo
end

-- Barra com o número escrito em cima. Devolve a função que muda a fração cheia e o texto
function EstiloMenu.barra(pai: Instance, nome: string, posicao: UDim2, tamanho: UDim2, cor: Color3, letra: number): (number, string) -> ()
	local miolo = EstiloMenu.cartao(pai, nome, posicao, tamanho)
	local cheia = quadro(miolo, "Cheia", UDim2.new(), UDim2.fromScale(0, 1), cor)
	Blocos.relevo(cheia, 4)
	local numero = texto(miolo, "Numero", "", letra)
	numero.TextStrokeTransparency = 0.4
	return function(fracao: number, escrito: string)
		numero.Text = escrito
		TweenService:Create(cheia, ENCHER, { Size = UDim2.fromScale(math.clamp(fracao, 0, 1), 1) }):Play()
	end
end

-- O painel inteiro: parede de blocos, moldura de bronze e cantoneiras. Devolve onde pôr o conteúdo
function EstiloMenu.painel(pai: Instance, posicao: UDim2, largura: number, altura: number): Frame
	local painel = quadro(pai, "Painel", posicao, UDim2.fromOffset(largura, altura), Blocos.ESCURO)
	painel.BackgroundTransparency = 1
	painel.Active = true -- clicar no painel não passa para o jogo
	quadro(painel, "Contorno", UDim2.fromOffset(-5, -5), UDim2.new(1, 10, 1, 18), Blocos.ESCURO)
	quadro(painel, "Lado", UDim2.fromOffset(0, 8), UDim2.fromScale(1, 1), Color3.fromHex("4B3418"))
	local moldura = quadro(painel, "Moldura", UDim2.new(), UDim2.fromScale(1, 1), EstiloMenu.BRONZE)
	Blocos.relevo(moldura, 3)
	quadro(moldura, "Sulco", UDim2.fromOffset(6, 6), UDim2.new(1, -12, 1, -12), Blocos.ESCURO)
	local fundo = quadro(moldura, "Fundo", UDim2.fromOffset(9, 9), UDim2.new(1, -18, 1, -18), EstiloMenu.PEDRA)

	local dentroX, dentroY = largura - 18, altura - 18
	local conta = 0
	for y = 0, dentroY - 1, FIADA do
		for x = if y // FIADA % 2 == 0 then 0 else -TIJOLO // 2, dentroX - 1, TIJOLO do
			conta += 1
			local cor = TIJOLOS[(conta * 7 + y // FIADA * 5) % #TIJOLOS + 1]
			local inicio, fim = math.max(x, 0), math.min(x + TIJOLO - 3, dentroX)
			quadro(fundo, "Bloco", UDim2.fromOffset(inicio, y), UDim2.fromOffset(fim - inicio, math.min(FIADA - 3, dentroY - y)), cor)
		end
	end

	for _, canto in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		local peca = quadro(moldura, "Cantoneira", UDim2.fromScale(canto.X, canto.Y), UDim2.fromOffset(26, 26), Blocos.ESCURO)
		peca.AnchorPoint = canto
		local chapa = quadro(peca, "Chapa", UDim2.fromOffset(2, 2), UDim2.fromOffset(22, 22), EstiloMenu.BRONZE)
		Blocos.relevo(chapa, 3)
		quadro(chapa, "Rebite", UDim2.fromOffset(7, 7), UDim2.fromOffset(8, 8), EstiloMenu.OURO)
	end
	return fundo
end

return EstiloMenu
