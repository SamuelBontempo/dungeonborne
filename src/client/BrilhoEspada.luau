--!strict
-- BrilhoEspada: luz vermelha na ponta da espada nos golpes pesados: a brasa que cresce enquanto
-- carrega, o estouro da carga máxima e a piscada de quando o golpe vai sair. Quem chama é o Saque.

local ALTURA = 3.5 -- ponta da lâmina, a partir do cabo
local PISCADA = 0.17 -- segundos
local ESTOURO = 0.26
local VERMELHO = Color3.fromHex("FF2A1F")
local CLARO = Color3.fromHex("FFD9CC")

local BrilhoEspada = {}
BrilhoEspada.__index = BrilhoEspada

local function quadrado(pai: Instance, largura: number, altura: number, cor: Color3, giro: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(largura, altura)
	frame.BackgroundColor3 = cor
	frame.BorderSizePixel = 0
	frame.Rotation = giro
	frame.Parent = pai
	return frame
end

function BrilhoEspada.novo(cabo: BasePart)
	local ponta = Instance.new("Attachment")
	ponta.Name = "PontaBrilho"
	ponta.Position = Vector3.new(0, ALTURA, 0)
	ponta.Parent = cabo

	-- Um losango com quatro raios finos, sempre de frente para a câmera
	local tela = Instance.new("BillboardGui")
	tela.Name = "Brilho"
	tela.LightInfluence = 0
	tela.Enabled = false
	tela.Parent = ponta
	local raios = {
		quadrado(tela, 1, 0.07, VERMELHO, 0), quadrado(tela, 0.07, 1, VERMELHO, 0),
		quadrado(tela, 0.7, 0.035, CLARO, 0), quadrado(tela, 0.035, 0.7, CLARO, 0),
	}
	local brasa = { quadrado(tela, 0.34, 0.34, VERMELHO, 45), quadrado(tela, 0.17, 0.17, CLARO, 45) }

	local luz = Instance.new("PointLight")
	luz.Color = VERMELHO
	luz.Range = 6
	luz.Brightness = 0
	luz.Parent = ponta
	return setmetatable({ tela = tela, raios = raios, brasa = brasa, luz = luz }, BrilhoEspada)
end

-- carga: 0 a 1. desdeCheia e desdeSaida: segundos desde a carga máxima e desde que o golpe começou
-- a sair (nil se ainda não)
function BrilhoEspada.atualizar(self: any, carga: number, desdeCheia: number?, desdeSaida: number?)
	local tamanho, raio, forca = 0, 0, 0
	if desdeSaida and desdeSaida < PISCADA then
		-- Abre em um quadro ou dois e fecha devagar
		local k = desdeSaida / PISCADA
		local abre = math.min(k / 0.2, 1) * (1 - math.max(k - 0.2, 0) / 0.8)
		tamanho, raio, forca = 1.2 + 1.1 * abre, 1 - abre, abre
	elseif desdeCheia then
		local estouro = math.clamp(1 - desdeCheia / ESTOURO, 0, 1)
		local pulso = 0.5 + 0.5 * math.sin(desdeCheia * 26)
		tamanho = 1.7 + 0.25 * pulso + 2 * estouro * estouro
		raio, forca = 0.45 * (1 - estouro), 0.65 + 0.2 * pulso + estouro
	elseif carga > 0 then
		tamanho, raio, forca = 0.4 + 0.9 * carga, 1, 0.45 * carga
	end
	local visivel = tamanho > 0
	self.tela.Enabled = visivel
	self.luz.Brightness = forca * 1.6
	if visivel then
		self.tela.Size = UDim2.fromScale(tamanho, tamanho)
		for _, frame in self.raios do
			frame.BackgroundTransparency = raio
		end
	end
end

return BrilhoEspada
