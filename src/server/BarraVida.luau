--!strict
-- BarraVida: barra de vida em cima da cabeça de bonecos e inimigos, só enquanto estão machucados.

local BarraVida = {}

function BarraVida.pendurar(boneco: Model, humanoid: Humanoid)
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

return BarraVida
