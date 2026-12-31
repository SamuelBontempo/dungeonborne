--!strict
-- Equipado: o quadrado pequeno no canto de baixo, à direita, com o estilo de luta do que está nas mãos
-- (IconeEstilo) e, no canto dele, a tecla que saca. A moldura acende com a arma em punho. As magias equipadas ficam à
-- direita dele (MagiasHud) e ele abre lugar para elas. Desliga em Configurações > Interface.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Arco = require(game:GetService("ReplicatedStorage"):WaitForChild("Arco")) :: any
local Itens = require(game:GetService("ReplicatedStorage"):WaitForChild("Itens")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local Grimorio = require(script.Parent:WaitForChild("Grimorio")) :: any
local IconeEstilo = require(script.Parent:WaitForChild("IconeEstilo")) :: any
local PecasHud = require(script.Parent:WaitForChild("PecasHud")) :: any

local LARGURA = PecasHud.LADO + PecasHud.SOBRA + PecasHud.MARGEM
local jogador = Players.LocalPlayer

local gui, corpo, recolocar = PecasHud.tela("EquipadoGui", LARGURA, LARGURA, function(area: Vector2, tamanho: Vector2)
	local magias = if Ajustes.ligado("MostrarMagias") then Grimorio.quantas() else 0
	return Vector2.new(area.X - tamanho.X - magias * PecasHud.PASSO * tamanho.X / LARGURA, area.Y - tamanho.Y)
end)
Grimorio.acompanhar(recolocar)

local interior, acender = PecasHud.casa(corpo, 0)
Ajustes.acompanhar(PecasHud.placa(corpo, 0, "Sacar"))

local desenhado: string? = nil

RunService.PreRender:Connect(function()
	gui.Enabled = PecasHud.aparece("MostrarEquipado")
	local personagem = jogador.Character
	if not gui.Enabled or not personagem then
		return
	end
	local estilo = IconeEstilo.de(personagem:GetAttribute("Arma") ~= nil, personagem:GetAttribute("Escudo") ~= nil, Arco.naMao(personagem) ~= nil, Itens.comFoice(personagem))
	if estilo ~= desenhado then
		desenhado = estilo
		PecasHud.pintar(interior, PecasHud.DESENHO, function(x, y)
			return IconeEstilo.cor(estilo, x, y)
		end)
	end
	acender(personagem:GetAttribute("EspadaSacada") == true)
end)
