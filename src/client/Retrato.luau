--!strict
-- Retrato: o personagem do jogador em 3D dentro do menu, com o visual e o equipamento atuais.
-- Arrastar gira.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Articulacoes = require(ReplicatedStorage:WaitForChild("Articulacoes")) :: any
local Aparencia = require(ReplicatedStorage:WaitForChild("CharacterAppearanceModule")) :: any
local Boneco = require(ReplicatedStorage:WaitForChild("Boneco")) :: any
local Catalogo = require(ReplicatedStorage:WaitForChild("CatalogoAparencia")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local Rosto = require(ReplicatedStorage:WaitForChild("Rosto")) :: any

local CENTRO = Vector3.new(0, -0.35, 0)
local DISTANCIA = 14.6
local ALTURA_CAMERA = 1.6
local GIRO_INICIAL = 0.4
-- Mão direita do boneco, com a ponta da arma para a frente, para fora e para baixo
local PUNHO = Articulacoes.MAO * CFrame.Angles(0, 0.1, 0) * CFrame.Angles(math.rad(-135), 0, 0)

local Porte = require(script.Parent:WaitForChild("Porte")) :: any

local jogador = Players.LocalPlayer

local Retrato = {}
Retrato.__index = Retrato

function Retrato.novo(pai: GuiObject): any
	local self = setmetatable({}, Retrato) :: any
	self.giro = GIRO_INICIAL
	self.relogio = 0
	self.piscadas = Rosto.piscadas()
	self.fechado = 0
	self.arrasto = nil :: InputObject?
	self.ultimoX = 0

	local vitrine = Instance.new("ViewportFrame")
	vitrine.Name = "Retrato"
	vitrine.Size = UDim2.fromScale(1, 1)
	vitrine.BackgroundTransparency = 1
	vitrine.Ambient = Color3.fromRGB(135, 126, 116)
	vitrine.LightColor = Color3.fromRGB(255, 226, 184)
	vitrine.Active = true -- arrastar aqui não gira a câmera do jogo
	vitrine.Parent = pai
	self.vitrine = vitrine
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.Parent = vitrine
	vitrine.CurrentCamera = camera
	self.camera = camera

	vitrine.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			self.arrasto = input
			self.ultimoX = input.Position.X
		end
	end)
	return self
end

-- Repassados pelo menu: o arrasto continua valendo com o mouse fora do retrato
function Retrato.moveu(self: any, input: InputObject)
	local arrasto = self.arrasto
	if arrasto and (input == arrasto or input.UserInputType == Enum.UserInputType.MouseMovement) then
		self.giro += (input.Position.X - self.ultimoX) / math.max(self.vitrine.AbsoluteSize.X, 1) * 4
		self.ultimoX = input.Position.X
	end
end

function Retrato.soltou(self: any, input: InputObject)
	if input == self.arrasto or input.UserInputType == Enum.UserInputType.MouseButton1 then
		self.arrasto = nil
	end
end

local function porArma(boneco: Model, id: string?)
	if Porte.vestirBoneco(boneco, id) then
		return
	end
	local item = Itens.obter(id)
	local pasta = ReplicatedStorage:FindFirstChild("Equipamentos")
	local modelo = item and item.arma and pasta and pasta:FindFirstChild(item.modelo)
	local mao = boneco:FindFirstChild("Right Forearm") :: BasePart
	for _, peca in if modelo then modelo:GetChildren() else {} do
		if peca:IsA("BasePart") then
			local copia = peca:Clone()
			copia.CFrame = mao.CFrame * PUNHO * peca.CFrame
			copia.Parent = boneco
		end
	end
end

-- O servidor publica o visual no Attribute "Visual"; só remonta se ele ou o equipamento mudou
function Retrato.vestir(self: any, equipados: { [string]: string })
	local salvo = jogador:GetAttribute("Visual")
	local vestido = tostring(salvo)
	for _, espaco in Itens.ESPACOS do
		vestido ..= "|" .. (equipados[espaco.id] or "")
	end
	if self.boneco and self.vestido == vestido then
		return
	end
	self.vestido = vestido
	if self.boneco then
		self.boneco:Destroy()
	end
	local ok, visual = pcall(function()
		return HttpService:JSONDecode(salvo :: any)
	end)
	local boneco = Boneco.novo()
	Boneco.aVontade(boneco)
	Aparencia.ApplyAppearance(boneco, Catalogo.paraAparencia(Catalogo.sanear(if ok then visual else nil)))
	Aparencia.ApplyEquipment(boneco, equipados)
	porArma(boneco, equipados.MaoDireita)
	Porte.vestirEscudo(boneco, equipados.MaoEsquerda)
	Boneco.esculpirRosto(boneco)
	boneco.Parent = self.vitrine
	self.boneco = boneco
end

function Retrato.recomecar(self: any)
	self.giro = GIRO_INICIAL
	self.arrasto = nil
end

function Retrato.atualizar(self: any, dt: number)
	self.relogio += dt
	local fechado = self.piscadas(dt)
	if self.boneco and fechado ~= self.fechado then
		self.fechado = fechado
		Boneco.piscar(self.boneco, fechado)
	end
	-- Balança de leve, para não parecer uma foto
	local angulo = self.giro + math.sin(self.relogio * 0.8) * 0.06
	local lado = Vector3.new(-math.sin(angulo), 0, -math.cos(angulo)) * DISTANCIA
	local cf = CFrame.lookAt(CENTRO + lado + Vector3.new(0, ALTURA_CAMERA, 0), CENTRO)
	self.camera.CFrame = cf
	self.vitrine.LightDirection = cf:VectorToWorldSpace(Vector3.new(0.7, -1, -1))
end

return Retrato
