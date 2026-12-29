--!strict
-- EstiloMenu: a cara do menu do jogo e do HUD. Fundo escuro e translúcido, letra serifada, dourado
-- fino e luz que se apaga nas pontas, no clima dos menus de Elden Ring. Cores e peças usadas por
-- todas as abas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local quadro = Blocos.quadro

local EstiloMenu = {}

EstiloMenu.FUNDO = Color3.fromHex("0C0A08")
EstiloMenu.CASA = Color3.fromHex("1A1712") -- dentro das casas e das barras
EstiloMenu.TEXTO = Color3.fromHex("E9E1CE")
EstiloMenu.APAGADO = Color3.fromHex("A0957F")
EstiloMenu.OURO = Color3.fromHex("C9A35A")
EstiloMenu.LUZ = Color3.fromHex("FFE9B0") -- o que está escolhido
EstiloMenu.BOM = Color3.fromHex("9CC77A")
EstiloMenu.RUIM = Color3.fromHex("D9705A")
-- Vida verde, mana azul e vigor amarelo, a pedido do Samuel
EstiloMenu.VITAIS = {
	HP = Color3.fromHex("4E9B45"),
	MP = Color3.fromHex("3C74C4"),
	SP = Color3.fromHex("D3A52F"),
} :: { [string]: Color3 }

EstiloMenu.LETRA = Font.new(Font.fromEnum(Enum.Font.Garamond).Family, Enum.FontWeight.Bold)
local ENCHER = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FOCAR = TweenInfo.new(0.12, Enum.EasingStyle.Quad)

function EstiloMenu.escrever(pai: Instance, nome: string, conteudo: string, tamanho: number, posicao: UDim2, area: UDim2, lado: Enum.TextXAlignment?): TextLabel
	local rotulo = Instance.new("TextLabel")
	rotulo.Name = nome
	rotulo.BackgroundTransparency = 1
	rotulo.Position = posicao
	rotulo.Size = area
	rotulo.FontFace = EstiloMenu.LETRA
	rotulo.Text = conteudo
	rotulo.TextColor3 = EstiloMenu.TEXTO
	rotulo.TextSize = tamanho
	rotulo.TextXAlignment = lado or Enum.TextXAlignment.Left
	rotulo.Parent = pai
	return rotulo
end

-- Número com uma casa, com vírgula
function EstiloMenu.decimal(valor: number): string
	return (string.gsub(string.format("%.1f", valor), "%.", ","))
end

function EstiloMenu.contorno(pai: Instance, cor: Color3, espessura: number): UIStroke
	local traco = Instance.new("UIStroke")
	traco.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	traco.LineJoinMode = Enum.LineJoinMode.Miter
	traco.Color = cor
	traco.Thickness = espessura
	traco.Parent = pai
	return traco
end

-- Transparência ao longo do quadro, em partes iguais (0 graus = da esquerda para a direita)
function EstiloMenu.degrade(pai: Instance, giro: number, transparencias: { number }): UIGradient
	local pontos = {}
	for i, valor in transparencias do
		table.insert(pontos, NumberSequenceKeypoint.new((i - 1) / (#transparencias - 1), valor))
	end
	local degrade = Instance.new("UIGradient")
	degrade.Rotation = giro
	degrade.Transparency = NumberSequence.new(pontos)
	degrade.Parent = pai
	return degrade
end

-- Fio de 1 pixel. Em telas pequenas a escala o deixaria com menos que isso e ele sumiria: quem monta
-- a tela chama ajustarFios quando a escala muda
local fios: { Frame } = {}

function EstiloMenu.fio(pai: Instance, posicao: UDim2, largura: UDim): Frame
	local fio = quadro(pai, "Fio", posicao, UDim2.new(largura, UDim.new(0, 1)), EstiloMenu.OURO)
	table.insert(fios, fio)
	return fio
end

function EstiloMenu.ajustarFios(escala: number)
	for _, fio in fios do
		fio.Size = UDim2.new(fio.Size.X, UDim.new(0, math.max(math.ceil(1 / escala), 1)))
	end
end

function EstiloMenu.losango(pai: Instance, nome: string, centro: UDim2, lado: number, cor: Color3): Frame
	local f = quadro(pai, nome, centro, UDim2.fromOffset(lado, lado), cor)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Rotation = 45
	return f
end

-- Fio dourado que some para a direita ("meio" = some dos dois lados)
function EstiloMenu.linha(pai: Instance, posicao: UDim2, largura: number, meio: boolean?): Frame
	local fio = EstiloMenu.fio(pai, posicao, UDim.new(0, largura))
	EstiloMenu.degrade(fio, 0, if meio then { 1, 0.35, 1 } else { 0.3, 0.55, 1 })
	return fio
end

-- Título de uma parte da página, com o fio embaixo. Ocupa 32 de altura
function EstiloMenu.titulo(pai: Instance, nome: string, posicao: UDim2, largura: number): TextLabel
	local rotulo = EstiloMenu.escrever(pai, "Titulo", nome, 24, posicao, UDim2.fromOffset(largura, 26))
	rotulo.TextColor3 = EstiloMenu.OURO
	EstiloMenu.linha(pai, posicao + UDim2.fromOffset(0, 31), largura)
	return rotulo
end

-- Barra fina, sem texto. Devolve a função que muda a fração cheia
function EstiloMenu.barra(pai: Instance, nome: string, posicao: UDim2, tamanho: UDim2, cor: Color3): (number) -> ()
	local fundo = quadro(pai, nome, posicao, tamanho, EstiloMenu.FUNDO)
	fundo.BackgroundTransparency = 0.25
	EstiloMenu.contorno(fundo, Color3.fromHex("6B5A38"), 1)
	local cheia = quadro(fundo, "Cheia", UDim2.new(), UDim2.fromScale(0, 1), Color3.new(1, 1, 1))
	-- Mais clara em cima, para a barra ter volume
	local volume = Instance.new("UIGradient")
	volume.Rotation = 90
	volume.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, cor:Lerp(Color3.new(1, 1, 1), 0.3)),
		ColorSequenceKeypoint.new(0.4, cor),
		ColorSequenceKeypoint.new(1, cor:Lerp(Color3.new(), 0.45)),
	})
	volume.Parent = cheia
	return function(fracao: number)
		TweenService:Create(cheia, ENCHER, { Size = UDim2.fromScale(math.clamp(fracao, 0, 1), 1) }):Play()
	end
end

-- Botão de texto sobre uma faixa de luz que some nas pontas; acende com o mouse em cima
function EstiloMenu.botao(pai: Instance, nome: string, conteudo: string, posicao: UDim2, tamanho: UDim2): TextButton
	local botao = Instance.new("TextButton")
	botao.Name = nome
	botao.Position = posicao
	botao.Size = tamanho
	botao.BackgroundTransparency = 1
	botao.AutoButtonColor = false
	botao.FontFace = EstiloMenu.LETRA
	botao.Text = conteudo
	botao.TextSize = 24
	botao.TextColor3 = EstiloMenu.TEXTO
	Blocos.semMoldura(botao)

	-- Atrás do texto: o texto do próprio botão ficaria embaixo de um filho comum
	local faixa = quadro(botao, "Faixa", UDim2.new(), UDim2.fromScale(1, 1), EstiloMenu.OURO)
	faixa.ZIndex = -1
	faixa.BackgroundTransparency = 0.45
	EstiloMenu.degrade(faixa, 0, { 1, 0.55, 1 })
	for _, y in { 0, 1 } do
		local fio = EstiloMenu.fio(botao, UDim2.fromScale(0, y), UDim.new(1, 0))
		EstiloMenu.degrade(fio, 0, { 1, 0.3, 1 })
	end

	local function focar(emFoco: boolean)
		TweenService:Create(faixa, FOCAR, { BackgroundTransparency = if emFoco then 0 else 0.45 }):Play()
		TweenService:Create(botao, FOCAR, { TextColor3 = if emFoco then EstiloMenu.LUZ else EstiloMenu.TEXTO }):Play()
	end
	botao.MouseEnter:Connect(function()
		focar(true)
	end)
	botao.MouseLeave:Connect(function()
		focar(false)
	end)
	botao.SelectionGained:Connect(function()
		focar(true)
	end)
	botao.SelectionLost:Connect(function()
		focar(false)
	end)
	botao.Parent = pai
	return botao
end

return EstiloMenu
