--!strict
-- Equipado: o quadrado embaixo, no meio da tela, com o que está nas mãos (IconeArma) e, no canto de cima à
-- direita, a tecla que saca. A moldura acende com a arma em punho. Desliga em Configurações > Interface.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local IconeArma = require(script.Parent:WaitForChild("IconeArma")) :: any
local PecasHud = require(script.Parent:WaitForChild("PecasHud")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any

local DESENHO = 26 -- lado do desenho, em quadradinhos
local BORDA = 3 -- contorno, moldura e contorno de dentro
local LADO = DESENHO + BORDA * 2
local SOBRA = 4 -- quanto a plaquinha da tecla passa do quadrado para cima e para a direita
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

-- Sobra igual dos dois lados, para o quadrado ficar no meio
local gui, corpo = PecasHud.tela("EquipadoGui", LADO + SOBRA * 2, LADO + SOBRA + MARGEM, function(area: Vector2, tamanho: Vector2)
	return Vector2.new((area.X - tamanho.X) / 2, area.Y - tamanho.Y)
end)

local fundo = bloco(corpo, SOBRA, SOBRA, LADO, LADO, ESCURO)
local claras = { bloco(fundo, 1, 1, LADO - 2, 1, PecasHud.OURO), bloco(fundo, 1, 2, 1, LADO - 3, PecasHud.OURO) }
local escuras = { bloco(fundo, 2, LADO - 2, LADO - 3, 1, PecasHud.BRONZE), bloco(fundo, LADO - 2, 2, 1, LADO - 4, PecasHud.BRONZE) }
local interior = bloco(fundo, BORDA, BORDA, DESENHO, DESENHO, Color3.fromHex("261F1B"))
bloco(interior, 0, 0, DESENHO, 1, Color3.fromHex("1A1514")) -- sombra da moldura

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

local function desenhar(arma: string?, escudo: string?)
	mao:ClearAllChildren()
	local desenho = IconeArma.desenhar(arma, escudo, DESENHO)
	for y = 0, DESENHO - 1 do
		-- Vizinhos da mesma cor viram uma faixa só
		local inicio, cor = 0, nil :: Color3?
		for x = 0, DESENHO do
			local nova = if x < DESENHO then desenho[y][x] else nil
			if nova ~= cor then
				if cor then
					bloco(mao, inicio, y, x - inicio, 1, cor)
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
	-- Cresce para a esquerda, presa no canto. Nome muito comprido passa do quadrado, mas continua legível
	local texto = PecasHud.largura(nome, PecasHud.LETRAS)
	local largura = math.max(texto + 6, 9)
	placa.Position = UDim2.fromOffset(SOBRA * 2 + LADO - largura, 0)
	placa.Size = UDim2.fromOffset(largura, 11)
	bloco(placa, 1, 1, largura - 2, 9, PecasHud.BRONZE)
	bloco(placa, 1, 1, largura - 2, 1, PecasHud.OURO)
	bloco(placa, 2, 2, largura - 4, 7, Color3.fromHex("352D26"))
	PecasHud.escrever(placa, nome, PecasHud.LETRAS, (largura - texto) // 2, 3, function()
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
	local arma = personagem:GetAttribute("Arma") :: string?
	local escudo = personagem:GetAttribute("Escudo") :: string?
	local agora = `{arma} {escudo}`
	if agora ~= desenhado then
		desenhado = agora
		desenhar(arma, escudo)
	end
	acender(personagem:GetAttribute("EspadaSacada") == true)
end)
