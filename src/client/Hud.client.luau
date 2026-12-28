--!strict
-- Hud: no canto de cima, à esquerda, o losango com o nível e, saindo dele, as barras de vida, mana e
-- vigor, cada uma menor que a de cima. O EXP é uma linha que contorna o losango a partir da ponta de
-- cima; quando ela se fecha, o nível sobe. Os números vêm dos Attributes do Player (StatusService).
-- Some no menu inicial e com o menu do M aberto.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local RPGConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RPGConfig")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any

local RAIO = 60 -- do centro do losango até a ponta, em 1080p
local CENTRO = Vector2.new(RAIO + 26, RAIO + 14)
-- De cima para baixo. "y" conta do centro do losango até o meio da barra
local BARRAS = {
	{ nome = "HP", y = -21, largura = 340, altura = 18 },
	{ nome = "MP", y = 0, largura = 270, altura = 13 },
	{ nome = "SP", y = 18, largura = 210, altura = 10 },
}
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

local corpo = quadro(gui, "Corpo", UDim2.new(), UDim2.fromOffset(460, 160), EstiloMenu.FUNDO)
corpo.BackgroundTransparency = 1
local escala = Instance.new("UIScale")
escala.Parent = corpo

--------------------------------------------------------------------------------
-- BARRAS
--------------------------------------------------------------------------------

for _, info in BARRAS do
	-- Começa na beirada do losango, que fica por cima e esconde a quina
	local inicio = CENTRO.X + RAIO - math.abs(info.y) - info.altura / 2
	local encher = EstiloMenu.barra(corpo, info.nome, UDim2.fromOffset(inicio, CENTRO.Y + info.y - info.altura / 2), UDim2.fromOffset(info.largura, info.altura), EstiloMenu.VITAIS[info.nome])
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

local pedra = EstiloMenu.losango(corpo, "Losango", UDim2.fromOffset(CENTRO.X, CENTRO.Y), RAIO * math.sqrt(2), EstiloMenu.FUNDO)
pedra.ZIndex = 2
local clarao = EstiloMenu.losango(corpo, "Clarao", UDim2.fromOffset(CENTRO.X, CENTRO.Y), RAIO * math.sqrt(2), EstiloMenu.OURO)
clarao.ZIndex = 3
clarao.BackgroundTransparency = 1
-- Um losango menor por dentro, como moldura do número
local dentro = EstiloMenu.losango(corpo, "Dentro", UDim2.fromOffset(CENTRO.X, CENTRO.Y), (RAIO - 9) * math.sqrt(2), EstiloMenu.CASA)
dentro.ZIndex = 3
EstiloMenu.contorno(dentro, Color3.fromHex("4A4232"), 1)

local numero = EstiloMenu.escrever(corpo, "Nivel", "", 50, UDim2.fromOffset(CENTRO.X - 50, CENTRO.Y - 33), UDim2.fromOffset(100, 50), Enum.TextXAlignment.Center)
numero.ZIndex = 5
local sigla = EstiloMenu.escrever(corpo, "Sigla", "LVL", 18, UDim2.fromOffset(CENTRO.X - 30, CENTRO.Y + 15), UDim2.fromOffset(60, 18), Enum.TextXAlignment.Center)
sigla.TextColor3 = EstiloMenu.APAGADO
sigla.ZIndex = 5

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

contornar(novoTraco("Trilho", Color3.fromHex("5A4C32"), 2, 1), 1)
-- Script não pode mudar a transparência de um Path2D: o halo já vem na cor apagada
local halo = novoTraco("Halo", Color3.fromHex("5E4A26"), 8, 2)
local linha = novoTraco("Linha", EstiloMenu.LUZ, 3, 3)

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
	numero.TextSize = if nivel < 100 then 50 elseif nivel < 1000 then 38 else 28
	contornar(halo, valor - nivel)
	contornar(linha, valor - nivel)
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
		clarao.Size = UDim2.fromOffset(RAIO * math.sqrt(2) + 30 * (1 - brilho), RAIO * math.sqrt(2) + 30 * (1 - brilho))
		clarao.BackgroundTransparency = 1 - 0.6 * forca
		numero.TextColor3 = EstiloMenu.TEXTO:Lerp(EstiloMenu.OURO, forca)
	end
end

--------------------------------------------------------------------------------
-- TELA
--------------------------------------------------------------------------------

local function ajustar()
	local area = gui.AbsoluteSize
	escala.Scale = math.clamp(math.min(area.Y / 1080, area.X / 1700), 0.55, 2.5)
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
end)

-- A barra de vida do Roblox sobra, e o chat ocupava este canto
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
local chat = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
if chat then
	chat.VerticalAlignment = Enum.VerticalAlignment.Bottom
end
