--!strict
-- Interacao: tudo o que o jogador usa com a tecla Interagir. Quem oferece algo chama Interacao.por(item, ...); aqui
-- se escolhe o mais perto, mostra o aviso em baixo da tela (a tecla e o que ela faz) e chama "agir".

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any
local PecasHud = require(script.Parent:WaitForChild("PecasHud")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any

local LARGURA, ALTURA = 110, 15 -- em quadradinhos
local SUBIDA = 0.2 -- altura do aviso, em telas a partir de baixo
local CREME = Color3.fromHex("F3E7CB")

export type Oferta = { lugar: Vector3, alcance: number, texto: () -> string, agir: () -> () }

local Interacao = {}

local jogador = Players.LocalPlayer
local ofertas: { [Instance]: Oferta } = {}

function Interacao.por(item: Instance, oferta: Oferta)
	ofertas[item] = oferta
end

function Interacao.tirar(item: Instance)
	ofertas[item] = nil
end

local function maisPerto(): Oferta?
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local corpo = personagem and personagem:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not corpo or not corpo:IsA("BasePart") then
		return nil
	end
	local melhor, menor = nil :: Oferta?, math.huge
	for _, oferta in ofertas do
		local distancia = (oferta.lugar - corpo.Position).Magnitude
		if distancia < oferta.alcance and distancia < menor then
			melhor, menor = oferta, distancia
		end
	end
	return melhor
end

local function usar()
	local oferta = maisPerto()
	if oferta and not MenuJogo.aberto() then
		oferta.agir()
	end
end

local gui, corpo = PecasHud.tela("InteracaoGui", LARGURA, ALTURA, function(area: Vector2, tamanho: Vector2)
	return Vector2.new((area.X - tamanho.X) / 2, area.Y * (1 - SUBIDA) - tamanho.Y)
end)
-- No toque não há tecla: o próprio aviso é o botão
local botao = Instance.new("TextButton")
botao.Name = "Usar"
botao.Text = ""
botao.AutoButtonColor = false
botao.BorderSizePixel = 0
botao.BackgroundColor3 = PecasHud.ESCURO
botao.BackgroundTransparency = 0.35
botao.Parent = corpo
botao.Activated:Connect(usar)

local escrito: string? = nil

local function escrever(texto: string)
	local tecla = PecasHud.tecla("Interagir")
	local novo = tecla .. "|" .. texto
	if novo == escrito then
		return
	end
	escrito = novo
	botao:ClearAllChildren()
	local letras = PecasHud.LETRAS
	local daTecla = if tecla == "" then 0 else PecasHud.largura(tecla, letras) + 6
	local largura = 4 + daTecla + (if daTecla > 0 then 4 else 0) + PecasHud.largura(texto, letras) + 4
	botao.Size = UDim2.fromOffset(largura, ALTURA)
	botao.Position = UDim2.fromOffset(math.floor((LARGURA - largura) / 2), 0)
	if daTecla > 0 then
		PecasHud.bloco(botao, 3, 2, daTecla, 11, PecasHud.OURO)
		PecasHud.bloco(botao, 4, 3, daTecla - 2, 9, PecasHud.FERRUGEM).ZIndex = 2
		local dentro = PecasHud.bloco(botao, 0, 0, 0, 0, PecasHud.ESCURO)
		dentro.ZIndex = 3
		PecasHud.escrever(dentro, tecla, letras, 6, 5, function()
			return PecasHud.PONTO
		end)
	end
	PecasHud.escrever(botao, texto, letras, largura - 4 - PecasHud.largura(texto, letras), 5, function()
		return CREME
	end)
end

Teclas.aoApertar("Interagir", usar)

RunService.PreRender:Connect(function()
	local oferta = if PecasHud.aparece("MostrarInteracao") then maisPerto() else nil
	gui.Enabled = oferta ~= nil
	if oferta then
		escrever(oferta.texto())
	end
end)

return Interacao
