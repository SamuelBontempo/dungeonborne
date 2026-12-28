--!strict
-- IconeMira: o ícone da trava de mira, um losango pequeno com um ponto no meio. Feito de
-- quadradinhos em pixels inteiros (nada girado), para ficar simétrico em qualquer tela.

local TweenService = game:GetService("TweenService")

local RAIO = 3 -- do ponto até a ponta do losango, em quadradinhos
local BORDA = 1 -- contorno escuro, em pixels, para aparecer em fundo claro
local OURO = Color3.fromHex("E2A93B")
local PONTO = Color3.fromHex("FFF4E0")
local ESCURO = Color3.fromHex("17131F")
local SURGIR = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local IconeMira = {}
IconeMira.__index = IconeMira
-- O HUD usa as mesmas cores nos seus losangos
IconeMira.OURO = OURO
IconeMira.PONTO = PONTO
IconeMira.ESCURO = ESCURO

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

	local centro = Instance.new("Frame")
	centro.BackgroundTransparency = 1
	centro.Parent = gui

	self.quadrados = {} :: { Frame }
	local function quadrado(x: number, y: number, borda: number, cor: Color3, camada: number)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = cor
		f.BorderSizePixel = 0
		f.ZIndex = camada
		f:SetAttribute("X", x)
		f:SetAttribute("Y", y)
		f:SetAttribute("Borda", borda)
		f.Parent = centro
		table.insert(self.quadrados, f)
	end
	for x = -RAIO, RAIO do
		for y = -RAIO, RAIO do
			local distancia = math.abs(x) + math.abs(y)
			if distancia == RAIO or distancia == 0 then
				quadrado(x, y, BORDA, ESCURO, 1)
				quadrado(x, y, 0, if distancia == 0 then PONTO else OURO, 2)
			end
		end
	end

	-- 14 px de ponta a ponta em 1080p; 21 em 1440p
	local function ajustar()
		local tela = gui.AbsoluteSize
		local px = math.clamp(math.round(tela.Y / 540), 2, 4)
		local canto = Vector2.new(math.floor((tela.X - px) / 2), math.floor((tela.Y - px) / 2))
		centro.Position = UDim2.fromOffset(canto.X, canto.Y)
		for _, f: Frame in self.quadrados do
			local borda = f:GetAttribute("Borda") :: number
			local x, y = f:GetAttribute("X") :: number, f:GetAttribute("Y") :: number
			f.Position = UDim2.fromOffset(x * px - borda, y * px - borda)
			f.Size = UDim2.fromOffset(px + borda * 2, px + borda * 2)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajustar)
	ajustar()
	return self
end

function IconeMira.mostrar(self: any, visivel: boolean)
	self.gui.Enabled = visivel
	if visivel then
		for _, f: Frame in self.quadrados do
			f.BackgroundTransparency = 1
			TweenService:Create(f, SURGIR, { BackgroundTransparency = 0 }):Play()
		end
	end
end

return IconeMira
