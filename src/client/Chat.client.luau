--!strict
-- Chat: o chat do Roblox com a cara do jogo, no canto de baixo à esquerda. As letras e as cores são as do menu;
-- o fundo dele fica transparente e quem aparece atrás é o nosso painel, com a moldura do HUD. O chat do Roblox é
-- desenhado sempre por cima da nossa interface, por isso basta seguir o lugar e o tamanho dele.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local PecasHud = require(script.Parent:WaitForChild("PecasHud")) :: any

local VAZIO = 0.3 -- transparência do fundo do painel
local ESPERA = 8 -- segundos que o painel fica depois da última mensagem
local SUMIR = 0.6 -- segundos sumindo
local TAMANHO = 18
local RESPIRO = 4 -- quadradinhos

local quadro = Blocos.quadro
local janela = TextChatService:WaitForChild("ChatWindowConfiguration") :: ChatWindowConfiguration
local entrada = TextChatService:WaitForChild("ChatInputBarConfiguration") :: ChatInputBarConfiguration

janela.VerticalAlignment = Enum.VerticalAlignment.Bottom
for _, parte in { janela, entrada } :: { any } do
	parte.BackgroundTransparency = 1
	parte.FontFace = EstiloMenu.LETRA
	parte.TextSize = TAMANHO
	parte.TextColor3 = EstiloMenu.TEXTO
	parte.TextStrokeColor3 = PecasHud.ESCURO
	parte.TextStrokeTransparency = 0.4 -- sem o painel o texto ainda precisa ser lido
end
entrada.PlaceholderColor3 = EstiloMenu.APAGADO

--------------------------------------------------------------------------------
-- PAINEL
--------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "ChatFundoGui"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Enabled = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local painel = quadro(gui, "Painel", UDim2.new(), UDim2.new(), PecasHud.ESCURO)
painel.BackgroundTransparency = 1
local molduras: { Frame } = {}

-- Medidas em pixels; "px" é o quadradinho do HUD
local function montar(largura: number, altura: number, divisa: number, px: number)
	painel:ClearAllChildren()
	molduras = {}
	local function faixa(x: number, y: number, l: number, a: number, cor: Color3)
		table.insert(molduras, quadro(painel, "Faixa", UDim2.fromOffset(x, y), UDim2.fromOffset(l, a), cor))
	end
	local escuro, ouro, bronze = PecasHud.ESCURO, PecasHud.OURO, PecasHud.BRONZE
	local fundo = quadro(painel, "Fundo", UDim2.fromOffset(px, px), UDim2.fromOffset(largura - px * 2, altura - px * 2), EstiloMenu.FUNDO)
	fundo.ZIndex = 0
	-- Contorno escuro e, dentro dele, a moldura: a luz vem de cima
	faixa(0, 0, largura, px, escuro)
	faixa(0, altura - px, largura, px, escuro)
	faixa(0, px, px, altura - px * 2, escuro)
	faixa(largura - px, px, px, altura - px * 2, escuro)
	faixa(px, px, largura - px * 2, px, ouro)
	faixa(px, altura - px * 2, largura - px * 2, px, bronze)
	faixa(px, px * 2, px, altura - px * 4, ouro)
	faixa(largura - px * 2, px * 2, px, altura - px * 4, bronze)
	-- Entre as mensagens e onde se digita
	faixa(px * 2, divisa, largura - px * 4, px, PecasHud.FERRUGEM)
	-- Um rebite em cada canto
	for _, x in { px, largura - px * 2 } do
		for _, y in { px, altura - px * 2 } do
			faixa(x, y, px, px, PecasHud.PONTO)
		end
	end
	return fundo
end

local fundo: Frame? = nil
local medida = ""

-- Segue o chat do Roblox, que muda de tamanho com a tela e com o que se digita
local function acompanhar()
	local canto, tamanho = janela.AbsolutePosition, janela.AbsoluteSize
	local base, caixa = entrada.AbsolutePosition, entrada.AbsoluteSize
	local px = PecasHud.escala(gui.AbsoluteSize)
	local nova = `{canto} {tamanho} {base} {caixa} {px}`
	if nova == medida then
		return
	end
	medida = nova
	-- Um respiro em cima: a primeira mensagem encosta na beirada do chat
	local x, y = math.floor(canto.X), math.floor(canto.Y) - px * RESPIRO
	local largura = math.ceil(canto.X + tamanho.X) - x
	local altura = math.ceil(math.max(base.Y + caixa.Y, canto.Y + tamanho.Y)) - y
	painel.Position = UDim2.fromOffset(x, y)
	painel.Size = UDim2.fromOffset(largura, altura)
	fundo = montar(largura, altura, math.round(canto.Y + tamanho.Y) - y, px)
end

local function mouseEmCima(): boolean
	-- O mouse conta desde o topo da tela, e a interface desde baixo da barra do Roblox
	local ponto = UserInputService:GetMouseLocation() - gui.AbsolutePosition
	local canto, tamanho = painel.AbsolutePosition - gui.AbsolutePosition, painel.AbsoluteSize
	return UserInputService.MouseEnabled and ponto.X >= canto.X and ponto.Y >= canto.Y and ponto.X <= canto.X + tamanho.X and ponto.Y <= canto.Y + tamanho.Y
end

--------------------------------------------------------------------------------
-- MENSAGENS
--------------------------------------------------------------------------------

local parado = 0 -- segundos sem nada acontecer no chat

TextChatService.MessageReceived:Connect(function()
	parado = 0
end)

-- Nome em dourado; aviso do jogo inteiro mais apagado
TextChatService.OnChatWindowAdded = function(mensagem: TextChatMessage): any
	local jeito = janela:DeriveNewMessageProperties()
	if mensagem.TextSource then
		jeito.PrefixTextProperties = janela:DeriveNewMessageProperties()
		jeito.PrefixTextProperties.TextColor3 = PecasHud.OURO
	else
		jeito.TextColor3 = EstiloMenu.APAGADO
	end
	return jeito
end

--------------------------------------------------------------------------------
-- TELA
--------------------------------------------------------------------------------

Ajustes.acompanhar(function()
	local ligado = Ajustes.ligado("MostrarChat")
	janela.Enabled = ligado
	entrada.Enabled = ligado
end)

-- O jogador também pode esconder o chat pelo botão do Roblox
local function ativo(): boolean
	local ok, valor = pcall(StarterGui.GetCore, StarterGui, "ChatActive")
	return not ok or valor ~= false
end

RunService.PreRender:Connect(function(dt)
	parado += dt
	local aparece = PecasHud.aparece("MostrarChat") and janela.AbsoluteSize.Y > 0 and ativo()
	if aparece then
		acompanhar()
		if entrada.IsFocused or mouseEmCima() then
			parado = 0
		end
	end
	gui.Enabled = aparece and parado < ESPERA + SUMIR
	if gui.Enabled and fundo then
		local sumido = math.clamp(math.ceil((parado - ESPERA) / SUMIR * 4) / 4, 0, 1)
		fundo.BackgroundTransparency = VAZIO + (1 - VAZIO) * sumido
		for _, f in molduras do
			f.BackgroundTransparency = sumido
		end
	end
end)
