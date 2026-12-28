--!strict
-- Porta da taverna que faz a passagem entre o portão e a customização.
-- As tábuas voam e se montam na frente da câmera; por trás delas o cenário é trocado e as
-- duas folhas se abrem. Montada, ela mede LARGURA x ALTURA e cobre a tela inteira.

local TweenService = game:GetService("TweenService")

local LARGURA = 16
local ALTURA = 12
local VOO = 0.42 -- segundos que cada tábua leva até o lugar
local ESPERA_MAXIMA = 0.42 -- atraso da última tábua
local ABERTURA_MAXIMA = math.rad(112)

local MADEIRA = { Color3.fromHex("6B4226"), Color3.fromHex("7A4D2C"), Color3.fromHex("5C381F"), Color3.fromHex("85562F") }
local FERRO = Color3.fromHex("2B2C38")
local OURO = Color3.fromHex("E2A93B")

type Peca = { parte: Part, lado: number, lugar: CFrame, longe: CFrame, atraso: number }

local Porta = {}
Porta.__index = Porta

Porta.LARGURA = LARGURA
Porta.ALTURA = ALTURA
Porta.TEMPO_MONTAR = VOO + ESPERA_MAXIMA

function Porta.nova()
	local self = setmetatable({}, Porta) :: any
	self.pecas = {} :: { Peca }
	self.montagem = 0 -- segundos: 0 = tábuas fora da tela, TEMPO_MONTAR = porta pronta
	self.abertura = 0 -- 0 = fechada, 1 = aberta
	self.pasta = Instance.new("Folder")
	self.pasta.Name = "PortaDoMenu"
	local rng = Random.new(7)

	local function peca(lado: number, x: number, y: number, z: number, tamanho: Vector3, cor: Color3, material: Enum.Material, atraso: number)
		local parte = Instance.new("Part")
		parte.Anchored = true
		parte.CanCollide = false
		parte.CanTouch = false
		parte.CanQuery = false
		parte.CastShadow = false
		parte.TopSurface = Enum.SurfaceType.Smooth
		parte.BottomSurface = Enum.SurfaceType.Smooth
		parte.Size = tamanho
		parte.Color = cor
		parte.Material = material
		parte.Parent = self.pasta
		-- As tábuas de cima vêm de cima, as de baixo vêm de baixo, sempre pelo lado da folha
		local longe = CFrame.new(lado * rng:NextNumber(12, 20), y * 1.6 + rng:NextNumber(-4, 4), rng:NextNumber(0, 1.5))
			* CFrame.Angles(rng:NextNumber(-2, 2), rng:NextNumber(-2, 2), rng:NextNumber(-3, 3))
		table.insert(self.pecas, {
			parte = parte,
			lado = lado,
			lugar = CFrame.new(lado * x, y, z),
			longe = longe,
			atraso = atraso,
		})
	end

	for _, lado in { -1, 1 } do
		for tabua = 0, 3 do
			local x = 1 + tabua * 2
			for bloco = -1, 1 do
				local cor = MADEIRA[rng:NextInteger(1, #MADEIRA)]
				-- Começa pela beirada e fecha no meio
				local atraso = (3 - tabua) / 3 * 0.24 + rng:NextNumber(0, 0.06)
				peca(lado, x, bloco * 4, rng:NextNumber(-0.06, 0.06), Vector3.new(2, 4, 0.7), cor, Enum.Material.Wood, atraso)
			end
		end
		for _, y in { -3.4, 3.4 } do
			peca(lado, 4, y, 0.42, Vector3.new(8, 0.8, 0.25), FERRO, Enum.Material.Metal, 0.36)
			for x = 1, 7, 2 do
				peca(lado, x, y, 0.6, Vector3.new(0.34, 0.34, 0.25), OURO, Enum.Material.SmoothPlastic, ESPERA_MAXIMA)
			end
		end
		-- Argola quadrada
		peca(lado, 0.95, 0.75, 0.6, Vector3.new(0.7, 0.4, 0.5), FERRO, Enum.Material.Metal, ESPERA_MAXIMA)
		for _, p in { Vector2.new(0, 0.5), Vector2.new(0, -0.5) } do
			peca(lado, 0.95 + p.X, p.Y - 0.1, 0.7, Vector3.new(1.2, 0.22, 0.22), OURO, Enum.Material.SmoothPlastic, ESPERA_MAXIMA)
		end
		for _, dx in { -0.5, 0.5 } do
			peca(lado, 0.95 + dx, -0.1, 0.7, Vector3.new(0.22, 0.8, 0.22), OURO, Enum.Material.SmoothPlastic, ESPERA_MAXIMA)
		end
	end

	local suporte = Instance.new("Part")
	suporte.Anchored = true
	suporte.CanCollide = false
	suporte.CanQuery = false
	suporte.CanTouch = false
	suporte.Transparency = 1
	suporte.Size = Vector3.one * 0.2
	suporte.Parent = self.pasta
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromHex("FFC98A")
	luz.Range = 16
	luz.Brightness = 0
	luz.Parent = suporte
	self.suporte = suporte
	self.luz = luz
	return self
end

-- Centro da porta para ela cobrir a tela inteira, quando ainda está presa à câmera
function Porta.distancia(camera: Camera): number
	local tela = camera.ViewportSize
	local meiaAltura = math.tan(math.rad(camera.FieldOfView / 2))
	local meiaLargura = meiaAltura * tela.X / math.max(tela.Y, 1)
	return math.min((LARGURA - 1.6) / 2 / meiaLargura, (ALTURA - 1.2) / 2 / meiaAltura)
end

function Porta:posicionar(centro: CFrame)
	local partes: { BasePart }, destinos: { CFrame } = {}, {}
	for _, p: Peca in self.pecas do
		local a = math.clamp((self.montagem - p.atraso) / VOO, 0, 1)
		a = TweenService:GetValue(a, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		local eixo = CFrame.new(p.lado * LARGURA / 2, 0, 0)
		local folha = eixo * CFrame.Angles(0, -p.lado * self.abertura * ABERTURA_MAXIMA, 0) * eixo:Inverse()
		table.insert(partes, p.parte)
		table.insert(destinos, centro * folha * p.longe:Lerp(CFrame.identity, a) * p.lugar)
	end
	workspace:BulkMoveTo(partes, destinos, Enum.BulkMoveMode.FireCFrameChanged)
	self.suporte.CFrame = centro * CFrame.new(0, 1.5, 4)
	self.luz.Brightness = 0.9 * math.clamp(self.montagem / Porta.TEMPO_MONTAR, 0, 1) * (1 - self.abertura)
end

function Porta:mostrar(visivel: boolean)
	self.pasta.Parent = if visivel then workspace else nil
end

function Porta:destruir()
	self.pasta:Destroy()
end

return Porta
