--!strict
-- BordasTela: cor que entra pelas beiradas da tela e some para o centro. Quem avisa o jogador assim: Cansaco
-- (amarelo, sem SP) e PoucaVida (vermelho).

local Players = game:GetService("Players")

local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any

local BordasTela = {}

-- largura e altura: parte da tela que cada lado, e cada faixa de cima e de baixo, ocupa (altura 0 = só os lados).
-- Devolve quem pinta, com a opacidade na beirada
function BordasTela.novo(nome: string, cor: Color3, ordem: number, largura: number, altura: number): (forca: number) -> ()
	local gui = Instance.new("ScreenGui")
	gui.Name = nome
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = ordem
	gui.Enabled = false

	local faixas: { Frame } = {}
	local function faixa(lado: string, ancora: Vector2, tamanho: UDim2, giro: number)
		local quadro = Instance.new("Frame")
		quadro.Name = lado
		quadro.AnchorPoint = ancora
		quadro.Position = UDim2.fromScale(ancora.X, ancora.Y)
		quadro.Size = tamanho
		quadro.BackgroundColor3 = cor
		quadro.BorderSizePixel = 0
		quadro.Active = false
		EstiloMenu.degrade(quadro, giro, { 0, 0.45, 0.78, 0.94, 1 })
		quadro.Parent = gui
		table.insert(faixas, quadro)
	end
	faixa("Esquerda", Vector2.new(0, 0), UDim2.fromScale(largura, 1), 0)
	faixa("Direita", Vector2.new(1, 0), UDim2.fromScale(largura, 1), 180)
	if altura > 0 then
		faixa("Cima", Vector2.new(0, 0), UDim2.fromScale(1, altura), 90)
		faixa("Baixo", Vector2.new(0, 1), UDim2.fromScale(1, altura), 270)
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	return function(forca: number)
		gui.Enabled = forca > 0.003
		if gui.Enabled then
			for _, quadro in faixas do
				quadro.BackgroundTransparency = 1 - forca
			end
		end
	end
end

return BordasTela
