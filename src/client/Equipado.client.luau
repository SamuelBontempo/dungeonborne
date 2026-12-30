--!strict
-- Equipado: o quadrado pequeno no canto de baixo, à direita, com o estilo de luta do que está nas mãos
-- (IconeEstilo) e, no canto dele, a tecla que saca. A moldura acende com a arma em punho. Desliga em Configurações > Interface.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local IconeEstilo = require(script.Parent:WaitForChild("IconeEstilo")) :: any
local PecasHud = require(script.Parent:WaitForChild("PecasHud")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any

local DESENHO: number = IconeEstilo.LADO -- em quadradinhos
local BORDA = 2 -- contorno e moldura
local LADO = DESENHO + BORDA * 2
local SOBRA = 3 -- quanto a plaquinha da tecla passa do quadrado para cima e para a direita
local MARGEM = 4 -- até o fim da tela
-- Nomes que não cabem na plaquinha
local CURTAS: { [string]: string } = {
	MouseLeftButton = "M1", MouseRightButton = "M2", MouseMiddleButton = "M3",
	Up = "↑", Down = "↓", Left = "←", Right = "→", Return = "ENTER", CapsLock = "CAPS",
	Delete = "DEL", Insert = "INS", PageUp = "PGUP", PageDown = "PGDN",
}

local bloco = PecasHud.bloco
local ESCURO = PecasHud.ESCURO
local jogador = Players.LocalPlayer

local gui, corpo = PecasHud.tela("EquipadoGui", LADO + SOBRA + MARGEM, LADO + SOBRA + MARGEM, function(area: Vector2, tamanho: Vector2)
	return Vector2.new(area.X - tamanho.X, area.Y - tamanho.Y)
end)

local fundo = bloco(corpo, 0, SOBRA, LADO, LADO, ESCURO)
local claras = { bloco(fundo, 1, 1, LADO - 2, 1, PecasHud.OURO), bloco(fundo, 1, 2, 1, LADO - 3, PecasHud.OURO) }
local escuras = { bloco(fundo, 2, LADO - 2, LADO - 3, 1, PecasHud.BRONZE), bloco(fundo, LADO - 2, 2, 1, LADO - 4, PecasHud.BRONZE) }
local interior = bloco(fundo, BORDA, BORDA, DESENHO, DESENHO, Color3.fromHex("261F1B"))

local mao = bloco(interior, 0, 0, DESENHO, DESENHO, ESCURO)
mao.BackgroundTransparency = 1
local placa = bloco(corpo, 0, 0, 0, 9, ESCURO)
placa.ZIndex = 2

local function acender(sacada: boolean)
	for _, f in claras do
		f.BackgroundColor3 = if sacada then EstiloMenu.LUZ else PecasHud.OURO
	end
	for _, f in escuras do
		f.BackgroundColor3 = if sacada then PecasHud.OURO else PecasHud.BRONZE
	end
end

local function desenhar(estilo: string)
	mao:ClearAllChildren()
	for y = 1, DESENHO do
		-- Vizinhos da mesma cor viram uma faixa só
		local inicio, cor = 1, nil :: Color3?
		for x = 1, DESENHO + 1 do
			local nova = IconeEstilo.cor(estilo, x, y)
			if nova ~= cor then
				if cor then
					bloco(mao, inicio - 1, y - 1, x - inicio, 1, cor)
				end
				inicio, cor = x, nova
			end
		end
	end
end

local escrita: string? = nil

local function escreverTecla()
	local tecla = Ajustes.tecla("Sacar")
	local nome = CURTAS[tecla] or (string.gsub(string.upper(Teclas.nome("Sacar")), "ç", "Ç"))
	if not PecasHud.escreve(nome, PecasHud.LETRAS) then
		nome = string.upper(tecla) -- sinal sem desenho: o nome dela em inglês
	end
	if nome == escrita then
		return
	end
	escrita = nome
	placa:ClearAllChildren()
	placa.Visible = tecla ~= ""
	if not placa.Visible then
		return
	end
	-- Cresce para a esquerda, presa no canto
	local texto = PecasHud.largura(nome, PecasHud.LETRAS)
	local largura = texto + 4
	placa.Position = UDim2.fromOffset(LADO + SOBRA - largura, 0)
	placa.Size = UDim2.fromOffset(largura, 9)
	bloco(placa, 1, 1, largura - 2, 7, PecasHud.FERRUGEM)
	PecasHud.escrever(placa, nome, PecasHud.LETRAS, 2, 2, function()
		return PecasHud.PONTO
	end)
end

Ajustes.acompanhar(escreverTecla)

local desenhado: string? = nil

RunService.PreRender:Connect(function()
	gui.Enabled = PecasHud.aparece("MostrarEquipado")
	local personagem = jogador.Character
	if not gui.Enabled or not personagem then
		return
	end
	local estilo = IconeEstilo.de(personagem:GetAttribute("Arma") ~= nil, personagem:GetAttribute("Escudo") ~= nil)
	if estilo ~= desenhado then
		desenhado = estilo
		desenhar(estilo)
	end
	acender(personagem:GetAttribute("EspadaSacada") == true)
end)
