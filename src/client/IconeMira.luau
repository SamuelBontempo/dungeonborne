--!strict
-- IconeMira: o ícone da trava de mira. Quatro espadinhas de blocos apontando para uma brasa no
-- centro da tela. Desenhado em quadrados, no mesmo estilo da logo, sem imagem publicada.

local TweenService = game:GetService("TweenService")

local CORES: { [string]: Color3 } = {
	o = Color3.fromHex("17131F"), -- contorno
	A = Color3.fromHex("E8EEF8"), -- aço claro (ponta)
	a = Color3.fromHex("B4C0D6"), -- aço
	d = Color3.fromHex("E2A93B"), -- ouro
	c = Color3.fromHex("7A4A30"), -- couro
}
local BRASA = Color3.fromHex("FF7A24")
local BRASA_CLARA = Color3.fromHex("FFC15A")

-- Espada de cima, apontando para o centro
local ESPADA = {
	" ooo ",
	" odo ",
	"oocoo",
	"odddo",
	"ooaoo",
	" oao ",
	" oAo ",
	"  o  ",
}
local MEIO = 10 -- do topo da espada até o centro do ícone, em quadradinhos
local AFASTADA = 7 -- quanto cada espada recua antes de cravar

type Braco = { eixo: Frame, espada: Frame, giro: number }

local IconeMira = {}
IconeMira.__index = IconeMira

local function quadrado(pai: Instance, x: number, y: number, lado: number, cor: Color3): Frame
	local f = Instance.new("Frame")
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(lado, lado)
	f.BackgroundColor3 = cor
	f.BorderSizePixel = 0
	f.Parent = pai
	return f
end

function IconeMira.novo(pai: Instance): any
	local self = setmetatable({}, IconeMira) :: any

	local gui = Instance.new("ScreenGui")
	gui.Name = "MiraGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.Parent = pai
	self.gui = gui

	-- Quadradinhos inteiros em qualquer tela: 2 px em 720p, 3 em 1080p, 4 em 1440p
	local camera = workspace.CurrentCamera
	local px = math.clamp(math.round((if camera then camera.ViewportSize.Y else 1080) / 360), 2, 6)
	self.px = px

	self.bracos = {}
	for i = 0, 3 do
		-- Um quadro que gira em torno do centro da tela; a espada desliza dentro dele
		local eixo = Instance.new("Frame")
		eixo.AnchorPoint = Vector2.new(0.5, 0.5)
		eixo.Position = UDim2.fromScale(0.5, 0.5)
		eixo.Size = UDim2.fromOffset(px, px)
		eixo.Rotation = i * 90
		eixo.BackgroundTransparency = 1
		eixo.Parent = gui
		local espada = Instance.new("Frame")
		espada.Size = UDim2.fromOffset(px, px)
		espada.BackgroundTransparency = 1
		espada.Parent = eixo
		for linha, texto in ESPADA do
			for coluna = 1, #texto do
				local cor = CORES[texto:sub(coluna, coluna)]
				if cor then
					quadrado(espada, (coluna - 3) * px, (linha - 1) * px, px, cor)
				end
			end
		end
		table.insert(self.bracos, { eixo = eixo, espada = espada, giro = i * 90 })
	end

	local centro = Instance.new("Frame")
	centro.AnchorPoint = Vector2.new(0.5, 0.5)
	centro.Position = UDim2.fromScale(0.5, 0.5)
	centro.Size = UDim2.fromOffset(px, px)
	centro.BackgroundTransparency = 1
	centro.Parent = gui
	for x = -1, 1 do
		for y = -1, 1 do
			if x ~= 0 or y ~= 0 then
				quadrado(centro, x * px, y * px, px, CORES.o)
			end
		end
	end
	self.brasa = quadrado(centro, 0, 0, px, BRASA)
	self.centro = centro
	TweenService:Create(self.brasa, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		BackgroundColor3 = BRASA_CLARA,
	}):Play()
	return self
end

-- As espadas chegam girando e cravam em volta da brasa; ao sair, recuam e somem
function IconeMira.mostrar(self: any, visivel: boolean)
	if self.visivel == visivel then
		return
	end
	self.visivel = visivel
	local px: number = self.px
	local perto = UDim2.fromOffset(0, -MEIO * px)
	local longe = UDim2.fromOffset(0, -(MEIO + AFASTADA) * px)
	local info = if visivel
		then TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		else TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	if visivel then
		self.gui.Enabled = true
	end
	local ultimo: Tween
	for _, braco in self.bracos :: { Braco } do
		if visivel then
			braco.espada.Position = longe
			braco.eixo.Rotation = braco.giro - 45
		end
		TweenService:Create(braco.eixo, info, { Rotation = if visivel then braco.giro else braco.giro + 45 }):Play()
		ultimo = TweenService:Create(braco.espada, info, { Position = if visivel then perto else longe })
		ultimo:Play()
	end
	if not visivel then
		ultimo.Completed:Once(function()
			if not self.visivel then
				self.gui.Enabled = false
			end
		end)
	end
end

return IconeMira
