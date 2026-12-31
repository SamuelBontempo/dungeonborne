--!strict
-- MagiasHud: as magias equipadas, no canto de baixo à direita, depois do quadrado do equipado: o desenho de cada uma
-- (IconeMagia) e a tecla que a lança. Na recarga uma sombra desce sobre o desenho com os segundos que faltam; sem mana ele
-- fica apagado. A moldura acende com a magia na mão e quando ela volta. Desliga em Configurações > Interface.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Magias = require(ReplicatedStorage:WaitForChild("Magias")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local Conjuro = require(script.Parent:WaitForChild("Conjuro")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local Grimorio = require(script.Parent:WaitForChild("Grimorio")) :: any
local IconeMagia = require(script.Parent:WaitForChild("IconeMagia")) :: any
local PecasHud = require(script.Parent:WaitForChild("PecasHud")) :: any

local DESENHO = PecasHud.DESENHO
local VOLTOU = 0.3 -- segundos de moldura acesa quando a recarga acaba
local SEM_MANA = Color3.fromHex("1B2A4A")

type Casa = {
	magia: any, acender: (boolean) -> (), escrever: () -> (),
	sombra: Frame, veu: Frame, numero: Frame, escrito: number, voltou: number, faltava: boolean,
}

local jogador = Players.LocalPlayer
local bloco = PecasHud.bloco
local casas: { Casa } = {}

local cabem = Magias.CASAS * PecasHud.PASSO
local gui, corpo = PecasHud.tela("MagiasGui", cabem + PecasHud.MARGEM, PecasHud.LADO + PecasHud.SOBRA + PecasHud.MARGEM, function(area: Vector2, tamanho: Vector2)
	return Vector2.new(area.X - tamanho.X, area.Y - tamanho.Y)
end)

local camada = bloco(corpo, 0, 0, 0, 0, PecasHud.ESCURO)

Grimorio.acompanhar(function()
	camada:ClearAllChildren()
	table.clear(casas)
	-- Em ordem, com a última encostada na margem
	local x = cabem - PecasHud.PASSO * Grimorio.quantas() + PecasHud.PASSO - PecasHud.LADO - PecasHud.SOBRA
	for i = 1, Magias.CASAS do
		local magia = Grimorio.na(i)
		if magia then
			local interior, acender = PecasHud.casa(camada, x)
			local desenho = bloco(interior, 0, 0, DESENHO, DESENHO, PecasHud.ESCURO)
			desenho.BackgroundTransparency = 1
			PecasHud.pintar(desenho, DESENHO, function(px, py)
				return IconeMagia.cor(magia.id, px, py)
			end)
			local veu = bloco(interior, 0, 0, DESENHO, DESENHO, SEM_MANA)
			veu.BackgroundTransparency = 0.35
			veu.ZIndex = 2
			local sombra = bloco(interior, 0, 0, DESENHO, 0, PecasHud.ESCURO)
			sombra.BackgroundTransparency = 0.25
			sombra.ZIndex = 3
			local numero = bloco(interior, 0, 0, DESENHO, DESENHO, PecasHud.ESCURO)
			numero.BackgroundTransparency = 1
			numero.ZIndex = 4
			local escrever = PecasHud.placa(camada, x, "Magia" .. i)
			escrever()
			table.insert(casas, {
				magia = magia, acender = acender, escrever = escrever, sombra = sombra, veu = veu, numero = numero,
				escrito = 0, voltou = -1, faltava = false,
			})
			x += PecasHud.PASSO
		end
	end
end)

Ajustes.acompanhar(function()
	for _, casa in casas do
		casa.escrever()
	end
end)

RunService.PreRender:Connect(function()
	gui.Enabled = #casas > 0 and PecasHud.aparece("MostrarMagias")
	if not gui.Enabled then
		return
	end
	local agora = os.clock()
	local personagem = jogador.Character
	for _, casa in casas do
		local falta = Grimorio.falta(casa.magia)
		if casa.faltava and falta <= 0 then
			casa.voltou = agora
		end
		casa.faltava = falta > 0
		casa.sombra.Size = UDim2.fromOffset(DESENHO, math.ceil(DESENHO * math.min(falta / casa.magia.recarga, 1)))
		local segundos = math.ceil(falta)
		if segundos ~= casa.escrito then
			casa.escrito = segundos
			casa.numero:ClearAllChildren()
			if segundos > 0 then
				local texto = tostring(segundos)
				PecasHud.escrever(casa.numero, texto, PecasHud.NUMEROS, (DESENHO - PecasHud.largura(texto, PecasHud.NUMEROS)) // 2, 6, function()
					return EstiloMenu.LUZ
				end, true)
			end
		end
		casa.veu.Visible = falta <= 0 and not Grimorio.temMana(casa.magia)
		-- Pisca duas vezes quando não deu para lançar
		local recusada = Grimorio.recusada(casa.magia)
		local naMao = personagem ~= nil and Conjuro.lancandoQual(personagem) == casa.magia.id
		casa.acender(naMao or agora - casa.voltou < VOLTOU or (recusada ~= nil and agora % 0.16 < 0.08))
	end
end)
