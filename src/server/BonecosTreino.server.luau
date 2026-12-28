--!strict
-- BonecosTreino: dois bonecos perto do spawn para testar a espada. Um só apanha; o outro fica de
-- escudo erguido, e só o golpe pesado abre a defesa dele. A vida volta sozinha.
-- Para tirar os bonecos do jogo, basta apagar este arquivo.

local VIDA = 160
local DESCANSO = 3 -- segundos sem apanhar até a vida voltar
local ESCUDO_CAIDO = 3 -- segundos de defesa aberta depois do golpe pesado
local LUGARES = { -- em relação ao SpawnLocation
	{ nome = "Boneco de treino", lugar = Vector3.new(-6, 0, -20), escudo = false },
	{ nome = "Boneco com escudo", lugar = Vector3.new(6, 0, -20), escudo = true },
}

local MADEIRA = Color3.fromHex("6B4A2F")
local MADEIRA_CLARA = Color3.fromHex("8A6440")
local PANO = Color3.fromHex("B59A6A")
local PALHA = Color3.fromHex("D1B15E")
local COURO = Color3.fromHex("5A3A26")
local FERRO = Color3.fromHex("6E7178")

local function peca(boneco: Model, nome: string, tamanho: Vector3, lugar: Vector3, cor: Color3, material: Enum.Material): Part
	local parte = Instance.new("Part")
	parte.Name = nome
	parte.Size = tamanho
	parte.CFrame = CFrame.new(lugar)
	parte.Color = cor
	parte.Material = material
	parte.Anchored = true
	parte.TopSurface = Enum.SurfaceType.Smooth
	parte.BottomSurface = Enum.SurfaceType.Smooth
	parte.Parent = boneco
	return parte
end

-- Montado com o pé na origem, de frente para -Z
local function montar(nome: string, comEscudo: boolean): (Model, Model?)
	local boneco = Instance.new("Model")
	boneco.Name = nome
	local madeira, pano = Enum.Material.Wood, Enum.Material.Fabric
	local root = peca(boneco, "HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), PANO, pano)
	root.Transparency = 1
	root.CanCollide = false
	peca(boneco, "Base", Vector3.new(2.6, 0.3, 0.6), Vector3.new(0, 0.15, 0), MADEIRA, madeira)
	peca(boneco, "Base2", Vector3.new(0.6, 0.32, 2.6), Vector3.new(0, 0.16, 0), MADEIRA, madeira)
	peca(boneco, "Poste", Vector3.new(0.5, 2, 0.5), Vector3.new(0, 1.2, 0), MADEIRA_CLARA, madeira)
	peca(boneco, "Tronco", Vector3.new(1.9, 2, 1.1), Vector3.new(0, 3.1, 0), PANO, pano)
	peca(boneco, "Remendo", Vector3.new(0.7, 0.6, 0.06), Vector3.new(0.4, 3.4, -0.57), COURO, pano)
	peca(boneco, "Corda", Vector3.new(1.98, 0.18, 1.18), Vector3.new(0, 2.6, 0), COURO, pano)
	peca(boneco, "Palha", Vector3.new(1.5, 0.3, 0.8), Vector3.new(0, 2, 0), PALHA, Enum.Material.Grass)
	peca(boneco, "Bracos", Vector3.new(4, 0.45, 0.45), Vector3.new(0, 3.7, 0), MADEIRA_CLARA, madeira)
	peca(boneco, "Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 4.75, 0), PANO, pano)
	peca(boneco, "Gola", Vector3.new(1, 0.16, 1), Vector3.new(0, 4.14, 0), PALHA, Enum.Material.Grass)
	peca(boneco, "OlhoD", Vector3.new(0.18, 0.26, 0.06), Vector3.new(-0.26, 4.8, -0.61), COURO, pano)
	peca(boneco, "OlhoE", Vector3.new(0.18, 0.26, 0.06), Vector3.new(0.26, 4.8, -0.61), COURO, pano)
	boneco.PrimaryPart = root
	boneco.WorldPivot = CFrame.new()
	root.PivotOffset = CFrame.new(0, -3, 0)

	local escudo: Model? = nil
	if comEscudo then
		local novo = Instance.new("Model")
		novo.Name = "Escudo"
		local tabua = peca(novo, "Tabua", Vector3.new(2, 2.4, 0.22), Vector3.new(0, 3.1, -1.1), MADEIRA, madeira)
		peca(novo, "Faixa", Vector3.new(2.06, 0.24, 0.28), Vector3.new(0, 3.8, -1.1), FERRO, Enum.Material.Metal)
		peca(novo, "Faixa2", Vector3.new(2.06, 0.24, 0.28), Vector3.new(0, 2.4, -1.1), FERRO, Enum.Material.Metal)
		peca(novo, "Umbo", Vector3.new(0.6, 0.6, 0.4), Vector3.new(0, 3.1, -1.16), FERRO, Enum.Material.Metal)
		novo.PrimaryPart = tabua
		novo.Parent = boneco
		escudo = novo
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayName = nome
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.EvaluateStateMachine = false -- não anda nem morre: quem cuida da vida é este script
	humanoid.MaxHealth = VIDA
	humanoid.Health = VIDA
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = boneco
	boneco:SetAttribute("Treino", true)
	boneco:SetAttribute("Bloqueando", comEscudo)
	return boneco, escudo
end

-- Barra de vida em cima da cabeça, só enquanto está machucado
local function barraDeVida(boneco: Model, humanoid: Humanoid)
	local placa = Instance.new("BillboardGui")
	placa.Name = "Vida"
	placa.Size = UDim2.fromScale(2.4, 0.26)
	placa.StudsOffsetWorldSpace = Vector3.new(0, 3.1, 0)
	placa.MaxDistance = 60
	placa.Enabled = false
	placa.Adornee = boneco.PrimaryPart
	local fundo = Instance.new("Frame")
	fundo.Size = UDim2.fromScale(1, 1)
	fundo.BackgroundColor3 = Color3.fromHex("17131F")
	fundo.BorderSizePixel = 0
	fundo.Parent = placa
	local cheia = Instance.new("Frame")
	cheia.Position = UDim2.fromScale(0.02, 0.2)
	cheia.BackgroundColor3 = Color3.fromHex("C8402F")
	cheia.BorderSizePixel = 0
	cheia.Parent = fundo
	placa.Parent = boneco
	local function atualizar()
		local parte = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
		cheia.Size = UDim2.fromScale(0.96 * parte, 0.6)
		placa.Enabled = parte < 1
	end
	humanoid.HealthChanged:Connect(atualizar)
	atualizar()
end

local function cuidar(boneco: Model, escudo: Model?)
	local humanoid = boneco:FindFirstChildOfClass("Humanoid") :: Humanoid
	barraDeVida(boneco, humanoid)
	local ultimo = 0
	local vida = humanoid.Health
	humanoid.HealthChanged:Connect(function(nova)
		if nova < vida then
			ultimo += 1
			local este = ultimo
			task.delay(DESCANSO, function()
				if este == ultimo then
					humanoid.Health = VIDA
				end
			end)
		end
		vida = nova
	end)

	if escudo then
		-- Em relação ao corpo, para valer também com o boneco balançando na tela de alguém
		local erguido = boneco:GetPivot():ToObjectSpace(escudo:GetPivot())
		local caido = CFrame.new(-1.9, -1.7, 0.1) * erguido * CFrame.Angles(math.rad(-12), 0, math.rad(8))
		local quebra = 0
		boneco:GetAttributeChangedSignal("DefesaQuebrada"):Connect(function()
			quebra += 1
			local esta = quebra
			escudo:PivotTo(boneco:GetPivot() * caido)
			task.delay(ESCUDO_CAIDO, function()
				if esta == quebra then
					escudo:PivotTo(boneco:GetPivot() * erguido)
					boneco:SetAttribute("Bloqueando", true)
				end
			end)
		end)
	end
end

local spawn = workspace:WaitForChild("SpawnLocation", 10)
local centro = if spawn and spawn:IsA("BasePart") then spawn.Position else Vector3.zero
for _, dados in LUGARES do
	local lugar = centro + dados.lugar
	local chao = workspace:Raycast(lugar + Vector3.yAxis * 20, -Vector3.yAxis * 60)
	if chao then
		local boneco, escudo = montar(dados.nome, dados.escudo)
		local pe = chao.Position
		boneco:PivotTo(CFrame.lookAt(pe, Vector3.new(centro.X, pe.Y, centro.Z)))
		boneco.Parent = workspace
		cuidar(boneco, escudo)
	end
end
