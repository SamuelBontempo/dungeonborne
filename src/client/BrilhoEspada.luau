--!strict
-- BrilhoEspada: brasa discreta na lâmina durante os golpes pesados. Enquanto carrega, o vinco
-- acende da guarda até a ponta; na carga máxima e na hora de o golpe sair, a ponta dá um lampejo
-- fino. No soco pesado só há o lampejo, no punho. Quem chama é o Saque.

local Articulacoes = require(game:GetService("ReplicatedStorage"):WaitForChild("Articulacoes")) :: any

local PONTA = 3.5 -- ponta da lâmina, a partir do cabo
local VINCO_BASE, VINCO_TOPO = 1.12, 3.02 -- trecho do vinco que acende
-- Na foice o vinco corre deitado, ao longo da lâmina: do soquete até perto da ponta
local FOICE_PONTA = Vector3.new(-2.72, 2.4, 0)
local FOICE_DE, FOICE_ATE = Vector3.new(-0.5, 3.66, 0), Vector3.new(-2.1, 3.4, 0)
local LAMPEJO = 0.2 -- segundos
local APAGA = 0.28 -- segundos que o vinco leva para apagar
local FOICE_RUMO = (FOICE_ATE - FOICE_DE).Unit
local BRASA = Color3.fromHex("C8281E")
local QUENTE = Color3.fromHex("FF7A5C")
local LUZ = 0.7

local BrilhoEspada = {}
BrilhoEspada.__index = BrilhoEspada

-- Traço fino que some nas duas extremidades
local function traco(pai: Instance, largura: number, altura: number, cor: Color3, giro: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(largura, altura)
	frame.BackgroundColor3 = cor
	frame.BorderSizePixel = 0
	local some = Instance.new("UIGradient")
	some.Rotation = giro
	some.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1),
	})
	some.Parent = frame
	frame.Parent = pai
	return frame
end

-- punho: "cabo" é o antebraço, e quem brilha é a mão. altura: ou então o ponto dele que brilha
function BrilhoEspada.novo(cabo: BasePart, punho: boolean?, altura: number?, foice: boolean?)
	local ponta = Instance.new("Attachment")
	ponta.Name = "PontaBrilho"
	ponta.Position = if foice then FOICE_PONTA else Vector3.new(0, if altura then altura elseif punho then Articulacoes.PUNHO - 0.05 else PONTA, 0)
	ponta.Parent = cabo

	local tela = Instance.new("BillboardGui")
	tela.Name = "Lampejo"
	tela.LightInfluence = 0
	tela.Enabled = false
	tela.Parent = ponta
	local tracos = { traco(tela, 1, 0.07, QUENTE, 0), traco(tela, 0.07, 1, QUENTE, 90) }

	local vinco = Instance.new("Part")
	vinco.Name = "Brasa"
	vinco.Color = BRASA
	vinco.Material = Enum.Material.Neon
	vinco.Transparency = 1
	vinco.CanCollide = false
	vinco.CanTouch = false
	vinco.CanQuery = false
	vinco.CastShadow = false
	vinco.Massless = true
	vinco.Size = Vector3.new(0.07, 0.05, 0.27) -- um fio acima do vinco da lâmina
	local solda = Instance.new("Weld")
	if not punho then
		solda.Part0 = cabo
		solda.Part1 = vinco
		solda.Parent = vinco
		vinco.Parent = cabo.Parent
	end

	local luz = Instance.new("PointLight")
	luz.Color = BRASA
	luz.Range = 5
	luz.Brightness = 0
	luz.Parent = ponta
	return setmetatable({
		tela = tela, tracos = tracos, vinco = vinco, foice = foice, solda = solda, luz = luz,
		aceso = 0, comprimento = 0, relogio = os.clock(),
	}, BrilhoEspada)
end

-- carga: 0 a 1. desdeCheia e desdeSaida: segundos desde a carga máxima e desde que o golpe começou
-- a sair (nil se ainda não)
function BrilhoEspada.atualizar(self: any, carga: number, desdeCheia: number?, desdeSaida: number?)
	local agora = os.clock()
	local dt = agora - self.relogio
	self.relogio = agora

	-- Vinco: cresce com a carga, respira devagar quando cheio e apaga aos poucos
	if carga > 0 then
		self.comprimento = 1 - (1 - carga) ^ 1.6
		local respira = if desdeCheia then 0.12 * math.sin(desdeCheia * 7) else 0
		self.aceso = math.min(carga * 4, 0.55 + 0.3 * carga) + respira
	elseif desdeSaida and desdeSaida < LAMPEJO * 0.4 then
		self.comprimento = 1
		self.aceso = math.min(self.aceso + dt * 12, 0.85)
	else
		self.aceso = math.max(self.aceso - dt / APAGA, 0)
	end

	-- Lampejo: abre rápido, fecha macio, uma vez só
	local desde = desdeSaida or desdeCheia
	local lampejo = 0
	if desde and desde < LAMPEJO then
		local k = desde / LAMPEJO
		lampejo = if k < 0.25 then k / 0.25 else (1 - (k - 0.25) / 0.75) ^ 2
	end

	local vinco = self.vinco
	vinco.Transparency = 1 - self.aceso
	if self.aceso > 0 then
		local altura = math.max((if self.foice then (FOICE_ATE - FOICE_DE).Magnitude else VINCO_TOPO - VINCO_BASE) * self.comprimento, 0.05)
		vinco.Size = Vector3.new(vinco.Size.X, altura, vinco.Size.Z)
		self.solda.C0 = if self.foice
			then CFrame.fromMatrix(FOICE_DE + FOICE_RUMO * (altura / 2), Vector3.zAxis:Cross(-FOICE_RUMO), FOICE_RUMO)
			else CFrame.new(0, VINCO_BASE + altura / 2, 0)
	end
	self.luz.Brightness = LUZ * math.max(self.aceso * self.comprimento * 0.5, lampejo)
	self.tela.Enabled = lampejo > 0
	if lampejo > 0 then
		local tamanho = 0.4 + 0.55 * lampejo
		self.tela.Size = UDim2.fromScale(tamanho, tamanho)
		for _, frame in self.tracos do
			frame.BackgroundTransparency = 1 - 0.8 * lampejo
		end
	end
end

return BrilhoEspada
