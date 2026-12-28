--!strict
-- Miniatura: um item em 3D dentro de um quadro do menu. Usa o próprio modelo de Equipamentos e
-- enquadra sozinha, então item novo não precisa de ícone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boneco = require(ReplicatedStorage:WaitForChild("Boneco")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any

local VISTA = Vector3.new(-0.55, 0.45, -1)
local VISTA_ARMA = Vector3.new(0.15, 0, -1) -- a lâmina quase de frente, deitada em diagonal
local ABERTURA = 20 -- graus: pouca perspectiva
local FOLGA = 1.1

local Miniatura = {}

-- Preenche o quadro com o item. Devolve nil se ele não tem modelo
function Miniatura.nova(pai: GuiObject, id: string): ViewportFrame?
	local item = Itens.obter(id)
	local pasta = ReplicatedStorage:FindFirstChild("Equipamentos")
	local modelo = item and item.modelo and pasta and pasta:FindFirstChild(item.modelo)
	if not modelo then
		return nil
	end

	local vitrine = Instance.new("ViewportFrame")
	vitrine.Name = "Miniatura"
	vitrine.Size = UDim2.fromScale(1, 1)
	vitrine.BackgroundTransparency = 1
	vitrine.Ambient = Color3.fromRGB(170, 165, 165)
	vitrine.LightColor = Color3.fromRGB(255, 238, 214)

	local pecas: { BasePart } = {}
	for _, peca in modelo:GetDescendants() do
		if peca:IsA("BasePart") then
			local copia = peca:Clone()
			-- Peça de vestir fica na posição do membro; arma já vem montada
			local relativo = peca:GetAttribute("RelativeCFrame")
			local membro = peca.Parent and Boneco.lugar(peca.Parent.Name)
			if typeof(relativo) == "CFrame" and membro then
				copia.CFrame = CFrame.new(membro) * relativo
			end
			copia.Parent = vitrine
			table.insert(pecas, copia)
		end
	end

	-- Eixos da câmera. A arma é vista com a ponta para o canto de cima
	local tras = (item.vista or if item.arma then VISTA_ARMA else VISTA).Unit
	local direita = Vector3.yAxis:Cross(tras).Unit
	local cima = tras:Cross(direita)
	if item.arma then
		direita, cima = (direita + cima).Unit, (cima - direita).Unit
	end

	-- Quanto o modelo ocupa em cada eixo da câmera
	local menor, maior = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, peca in pecas do
		local cf, meio = peca.CFrame, peca.Size / 2
		for canto = 0, 7 do
			local ponto = cf * Vector3.new(
				if canto % 2 == 0 then meio.X else -meio.X,
				if canto // 2 % 2 == 0 then meio.Y else -meio.Y,
				if canto // 4 == 0 then meio.Z else -meio.Z
			)
			local visto = Vector3.new(ponto:Dot(direita), ponto:Dot(cima), ponto:Dot(tras))
			menor, maior = menor:Min(visto), maior:Max(visto)
		end
	end
	local centro, tamanho = (menor + maior) / 2, maior - menor
	local distancia = math.max(tamanho.X, tamanho.Y) / 2 * FOLGA / math.tan(math.rad(ABERTURA / 2)) + tamanho.Z / 2

	local camera = Instance.new("Camera")
	camera.FieldOfView = ABERTURA
	camera.CFrame = CFrame.fromMatrix(
		direita * centro.X + cima * centro.Y + tras * (centro.Z + distancia),
		direita, cima, tras
	)
	camera.Parent = vitrine
	vitrine.CurrentCamera = camera
	vitrine.LightDirection = -tras - cima * 0.9 + direita * 0.6
	vitrine.Parent = pai
	return vitrine
end

return Miniatura
