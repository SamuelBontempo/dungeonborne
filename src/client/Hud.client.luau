--!strict
-- Hud: no canto de cima, à esquerda, o losango com o nível e, saindo dele, as barras de vida, mana e
-- vigor, cada uma menor que a de cima. O EXP é uma linha que contorna o losango a partir da ponta de
-- cima; quando ela se fecha, o nível sobe. Os números vêm dos Attributes do Player (StatusService).
-- Os enfeites são o losango da trava de mira (IconeMira): um em cada ponta, que acende quando o EXP
-- passa por ela, e um no fim de cada barra. Some no menu inicial e com o menu do M aberto.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local RPGConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RPGConfig")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local IconeMira = require(script.Parent:WaitForChild("IconeMira")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any
local Vigor = require(script.Parent:WaitForChild("Vigor")) :: any

local RAIO = 60 -- do centro do losango até a linha do EXP, em 1080p
local FORA, DENTRO = RAIO + 7, RAIO - 8 -- as duas molduras: a linha do EXP corre entre elas
local CENTRO = Vector2.new(FORA + 24, FORA + 14)
-- De cima para baixo. "y" conta do centro do losango até o meio da barra
local BARRAS = {
	{ nome = "HP", y = -23, largura = 350, altura = 20 },
	{ nome = "MP", y = 2, largura = 270, altura = 14 },
	{ nome = "SP", y = 22, largura = 205, altura = 10 },
}
local EXAUSTO = Color3.fromHex("B8352A") -- a barra de vigor enquanto o personagem está ofegante
local BRONZE = Color3.fromHex("7A5A2A") -- moldura e enfeites apagados
local ENCHER = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- O que foi perdido fica claro por um instante antes de escorrer
local ESCORRER = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.4)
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

local corpo = quadro(gui, "Corpo", UDim2.new(), UDim2.fromOffset(520, 170), EstiloMenu.FUNDO)
corpo.BackgroundTransparency = 1
local escala = Instance.new("UIScale")
escala.Parent = corpo

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------

local function losango(nome: string, centro: Vector2, raio: number, cor: Color3, camada: number): Frame
	local f = EstiloMenu.losango(corpo, nome, UDim2.fromOffset(centro.X, centro.Y), raio * math.sqrt(2), cor)
	f.ZIndex = camada
	return f
end

-- Cor de cima e de baixo, para a peça parecer metal ou pedra e não um quadro liso
local function sombrear(pai: Instance, giro: number, cima: Color3, baixo: Color3): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = giro
	g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, cima), ColorSequenceKeypoint.new(1, baixo) })
	g.Parent = pai
	return g
end

-- O losango da mira: contorno escuro, aro dourado e um ponto no meio. Devolve a função que acende
local function enfeite(centro: Vector2, raio: number, camada: number): (boolean) -> ()
	losango("Borda", centro, raio + 3, IconeMira.ESCURO, camada)
	local aro = losango("Aro", centro, raio, IconeMira.OURO, camada)
	losango("Furo", centro, raio * 0.6, IconeMira.ESCURO, camada)
	local ponto = losango("Ponto", centro, raio * 0.32, IconeMira.PONTO, camada)
	return function(aceso: boolean)
		aro.BackgroundColor3 = if aceso then IconeMira.OURO else BRONZE
		ponto.Visible = aceso
	end
end

--------------------------------------------------------------------------------
-- BARRAS
--------------------------------------------------------------------------------

local CLARO = Color3.new(1, 1, 1)

-- Devolve a função que muda a fração cheia e a que troca a cor
local function novaBarra(info: any): ((number) -> (), (Color3) -> ())
	-- Começa na beirada do losango, que fica por cima e esconde a quina
	local inicio = CENTRO.X + FORA - math.abs(info.y) - info.altura / 2
	local meio = CENTRO.Y + info.y
	local moldura = quadro(corpo, info.nome, UDim2.fromOffset(inicio, meio - info.altura / 2), UDim2.fromOffset(info.largura, info.altura), IconeMira.ESCURO)
	EstiloMenu.contorno(moldura, IconeMira.ESCURO, 3)
	local aro = quadro(moldura, "Aro", UDim2.new(), UDim2.fromScale(1, 1), CLARO)
	sombrear(aro, 90, IconeMira.OURO, BRONZE)
	local fundo = quadro(aro, "Fundo", UDim2.fromOffset(0, 2), UDim2.new(1, 0, 1, -4), CLARO)
	sombrear(fundo, 90, Color3.fromHex("0B0908"), Color3.fromHex("2A251D"))

	local perdido = quadro(fundo, "Perdido", UDim2.new(), UDim2.fromScale(0, 1), CLARO)
	local cheia = quadro(fundo, "Cheia", UDim2.new(), UDim2.fromScale(0, 1), CLARO)
	local volume = sombrear(cheia, 90, CLARO, CLARO)
	local reflexo = quadro(cheia, "Reflexo", UDim2.fromScale(0, 0.12), UDim2.fromScale(1, 0.24), CLARO)
	reflexo.BackgroundTransparency = 0.68
	-- Fio de luz onde a barra termina
	local ponta = quadro(cheia, "Ponta", UDim2.fromScale(1, 0), UDim2.new(0, 2, 1, 0), CLARO)
	ponta.AnchorPoint = Vector2.new(1, 0)
	for quarto = 1, 3 do
		local marca = quadro(fundo, "Marca", UDim2.fromScale(quarto / 4, 0), UDim2.new(0, 2, 1, 0), IconeMira.ESCURO)
		marca.BackgroundTransparency = 0.55
	end
	enfeite(Vector2.new(inicio + info.largura, meio), info.altura / 2 + 3, 2)

	local function pintar(cor: Color3)
		perdido.BackgroundColor3 = cor:Lerp(EstiloMenu.LUZ, 0.7)
		volume.Color = ColorSequence.new(cor:Lerp(CLARO, 0.12), cor:Lerp(Color3.new(), 0.45))
		ponta.BackgroundColor3 = cor:Lerp(CLARO, 0.7)
	end
	pintar(EstiloMenu.VITAIS[info.nome])

	local antes = 0
	local escorrendo: Tween? = nil
	local function encher(fracao: number)
		local tamanho = UDim2.fromScale(math.clamp(fracao, 0, 1), 1)
		ponta.Visible = fracao > 0
		TweenService:Create(cheia, ENCHER, { Size = tamanho }):Play()
		local caiu = antes - tamanho.X.Scale
		antes = tamanho.X.Scale
		if caiu > AOS_POUCOS then
			perdido.Size = UDim2.fromScale(math.max(perdido.Size.X.Scale, antes + caiu), 1)
			local tween = TweenService:Create(perdido, ESCORRER, { Size = tamanho })
			tween:Play()
			escorrendo = tween
		elseif not escorrendo or escorrendo.PlaybackState == Enum.PlaybackState.Completed then
			-- Subindo, ou descendo aos poucos como na corrida: acompanha, sem deixar rastro claro
			TweenService:Create(perdido, ENCHER, { Size = tamanho }):Play()
		end
	end
	return encher, pintar
end

local pintarVigor: ((Color3) -> ())? = nil
local exausto = false

for _, info in BARRAS do
	local encher, pintar = novaBarra(info)
	if info.nome == "SP" then
		pintarVigor = pintar
	end
	local maximo = "Max" .. info.nome
	local function mostrar()
		local atual, total = jogador:GetAttribute(info.nome), jogador:GetAttribute(maximo)
		if type(atual) == "number" and type(total) == "number" then
			encher(atual / math.max(total, 1))
		end
	end
	jogador:GetAttributeChangedSignal(info.nome):Connect(mostrar)
	jogador:GetAttributeChangedSignal(maximo):Connect(mostrar)
	mostrar()
end

--------------------------------------------------------------------------------
-- LOSANGO
--------------------------------------------------------------------------------

-- De fora para dentro: contorno escuro, moldura dourada, o sulco do EXP, outra moldura e a pedra.
-- O degradê gira junto com o losango: 45 graus fica de cima para baixo na tela
losango("Contorno", CENTRO, FORA + 4, IconeMira.ESCURO, 3)
sombrear(losango("MolduraDeFora", CENTRO, FORA, CLARO, 3), 45, IconeMira.OURO, BRONZE)
losango("Sulco", CENTRO, FORA - 3, IconeMira.ESCURO, 3)
sombrear(losango("MolduraDeDentro", CENTRO, DENTRO, CLARO, 3), 45, BRONZE, IconeMira.OURO)
sombrear(losango("Pedra", CENTRO, DENTRO - 2.5, CLARO, 3), 45, Color3.fromHex("3A3226"), Color3.fromHex("100D0A"))
local clarao = losango("Clarao", CENTRO, FORA, EstiloMenu.OURO, 3)
clarao.BackgroundTransparency = 1

local numero = EstiloMenu.escrever(corpo, "Nivel", "", 46, UDim2.fromOffset(CENTRO.X - 50, CENTRO.Y - 34), UDim2.fromOffset(100, 46), Enum.TextXAlignment.Center)
numero.ZIndex = 6
local divisa = quadro(corpo, "Divisa", UDim2.fromOffset(CENTRO.X - 28, CENTRO.Y + 12), UDim2.fromOffset(56, 2), IconeMira.OURO)
divisa.ZIndex = 6
EstiloMenu.degrade(divisa, 0, { 1, 0.2, 1 })
local sigla = EstiloMenu.escrever(corpo, "Sigla", "LVL", 17, UDim2.fromOffset(CENTRO.X - 30, CENTRO.Y + 16), UDim2.fromOffset(60, 17), Enum.TextXAlignment.Center)
sigla.TextColor3 = IconeMira.OURO
sigla.ZIndex = 6

-- Os traços ficam em um quadro do tamanho exato do losango, com pontos de 0 a 1
local volta = quadro(corpo, "Volta", UDim2.fromOffset(CENTRO.X - RAIO, CENTRO.Y - RAIO), UDim2.fromOffset(RAIO * 2, RAIO * 2), EstiloMenu.OURO)
volta.BackgroundTransparency = 1
volta.ZIndex = 4
local PONTAS = { Vector2.new(0.5, 0), Vector2.new(1, 0.5), Vector2.new(0.5, 1), Vector2.new(0, 0.5), Vector2.new(0.5, 0) }

local tracos: { { path: Path2D, espessura: number } } = {}
local function novoTraco(nome: string, cor: Color3, espessura: number, camada: number): Path2D
	local path = Instance.new("Path2D")
	path.Name = nome
	path.Color3 = cor
	path.ZIndex = camada
	path.Parent = volta
	table.insert(tracos, { path = path, espessura = espessura })
	return path
end

-- Desenha só a fração pedida do contorno, no sentido do relógio
local function contornar(path: Path2D, fracao: number)
	path.Visible = fracao > 0.001
	if not path.Visible then
		return
	end
	local pontos = {}
	local lados = math.clamp(fracao, 0, 1) * 4
	for i, ponta in PONTAS do
		local feito = lados - (i - 2) -- quanto do lado que chega nesta ponta já foi percorrido
		if feito <= 0 then
			break
		end
		local lugar = if i == 1 or feito >= 1 then ponta else PONTAS[i - 1]:Lerp(ponta, feito)
		table.insert(pontos, Path2DControlPoint.new(UDim2.fromScale(lugar.X, lugar.Y)))
	end
	path:SetControlPoints(pontos)
end

contornar(novoTraco("Trilho", Color3.fromHex("3D3222"), 3, 1), 1)
-- Script não pode mudar a transparência de um Path2D: o halo já vem na cor apagada
local halo = novoTraco("Halo", Color3.fromHex("6E5222"), 7, 2)
local linha = novoTraco("Linha", EstiloMenu.LUZ, 3, 3)

-- Um enfeite por ponta, na ordem em que a linha passa: cima, direita, baixo e esquerda
local pontas: { (boolean) -> () } = {}
for i = 1, 4 do
	pontas[i] = enfeite(CENTRO + (PONTAS[i] - Vector2.new(0.5, 0.5)) * RAIO * 2, 9, 5)
end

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

local function desenharNivel(valor: number)
	local nivel = math.floor(valor)
	numero.Text = tostring(nivel)
	numero.TextSize = if nivel < 100 then 46 elseif nivel < 1000 then 36 else 27
	contornar(halo, valor - nivel)
	contornar(linha, valor - nivel)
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
		local forca = brilho * brilho
		local lado = FORA * math.sqrt(2) + 30 * (1 - brilho)
		clarao.Size = UDim2.fromOffset(lado, lado)
		clarao.BackgroundTransparency = 1 - 0.6 * forca
		numero.TextColor3 = EstiloMenu.TEXTO:Lerp(EstiloMenu.OURO, forca)
	end
end

--------------------------------------------------------------------------------
-- TELA
--------------------------------------------------------------------------------

local function ajustar()
	local area = gui.AbsoluteSize
	escala.Scale = math.clamp(math.min(area.Y / 1080, area.X / 1700), 0.7, 2.5)
	for _, traco in tracos do
		traco.path.Thickness = traco.espessura * escala.Scale
	end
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
	end
	local agora = Vigor.ofegante()
	if agora ~= exausto and pintarVigor then
		exausto = agora
		pintarVigor(if agora then EXAUSTO else EstiloMenu.VITAIS.SP)
	end
end)

-- A barra de vida do Roblox sobra, e o chat ocupava este canto
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
local chat = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
if chat then
	chat.VerticalAlignment = Enum.VerticalAlignment.Bottom
end
