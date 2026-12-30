--!strict
-- Boneco: corpo em blocos para mostrar roupas dentro de um ViewportFrame. Torso na origem, de
-- frente para -Z. Vista com CharacterAppearanceModule.ApplyAppearance.

local MEMBROS: { [string]: { tamanho: Vector3, lugar: Vector3 } } = {
	Torso = { tamanho = Vector3.new(2, 2, 1), lugar = Vector3.zero },
	Head = { tamanho = Vector3.one * 1.25, lugar = Vector3.new(0, 1.5, 0) },
	["Left Arm"] = { tamanho = Vector3.new(1, 2, 1), lugar = Vector3.new(-1.5, 0, 0) },
	["Right Arm"] = { tamanho = Vector3.new(1, 2, 1), lugar = Vector3.new(1.5, 0, 0) },
	["Left Leg"] = { tamanho = Vector3.new(1, 2, 1), lugar = Vector3.new(-0.5, -2, 0) },
	["Right Leg"] = { tamanho = Vector3.new(1, 2, 1), lugar = Vector3.new(0.5, -2, 0) },
}
local Articulacoes = require(script.Parent:WaitForChild("Articulacoes")) :: any

-- Em pé e à vontade: ombro (para a frente, para o lado) e quadril, e quanto o cotovelo e o joelho dobram
local A_VONTADE: { [string]: { frente: number, lado: number, dobra: number } } = {
	["Left Arm"] = { frente = -0.08, lado = -0.08, dobra = 0.3 },
	["Right Arm"] = { frente = -0.08, lado = 0.08, dobra = 0.3 },
	["Left Leg"] = { frente = 0.05, lado = -0.03, dobra = -0.1 },
	["Right Leg"] = { frente = 0, lado = 0.03, dobra = 0 },
}
local RELEVO_ROSTO = 0.012 -- quanto os traços do rosto saem da cabeça

local Boneco = {}

Boneco.ALTURA_OLHO = 1.5 + (125 - 114) / 250 * 1.25 -- meio do olho, com o Torso na origem

-- Onde fica o centro de um membro, com o Torso na origem
function Boneco.lugar(membro: string): Vector3?
	local dados = MEMBROS[membro]
	return dados and dados.lugar
end

-- visiveis nil = corpo inteiro. Os membros escondidos continuam lá para prender as peças
function Boneco.novo(visiveis: { string }?): Model
	local boneco = Instance.new("Model")
	for nome, membro in MEMBROS do
		local parte = Instance.new("Part")
		parte.Name = nome
		parte.Size = membro.tamanho
		parte.Position = membro.lugar
		parte.Anchored = true
		parte.TopSurface = Enum.SurfaceType.Smooth
		parte.BottomSurface = Enum.SurfaceType.Smooth
		parte.Transparency = if visiveis and not table.find(visiveis, nome) then 1 else 0
		parte.Parent = boneco
	end
	return boneco
end

-- Dá cotovelos e joelhos ao boneco e o põe em uma pose natural. Chamar antes de vestir
function Boneco.aVontade(boneco: Model)
	Articulacoes.articular(boneco)
	for nome, pose in A_VONTADE do
		local dados = Articulacoes.MEMBROS[nome]
		local lugar = MEMBROS[nome].lugar
		local cima, meio, baixo =
			boneco:FindFirstChild(nome) :: BasePart, boneco:FindFirstChild(dados.meio) :: BasePart, boneco:FindFirstChild(dados.baixo) :: BasePart
		local eixo = Vector3.new(lugar.X - (if lugar.Y < 0 then 0 else math.sign(lugar.X) * 0.5), lugar.Y + (if lugar.Y < 0 then 1 else 0.5), 0)
		local giro = CFrame.new(eixo) * CFrame.Angles(pose.frente, 0, pose.lado) * CFrame.new(lugar - eixo)
		local dobra = giro * CFrame.new(0, dados.dobra, 0)
		cima.CFrame = giro * CFrame.new(0, (1 + dados.dobra) / 2, 0)
		meio.CFrame = dobra * CFrame.Angles(pose.dobra / 2, 0, 0)
		baixo.CFrame = dobra * CFrame.Angles(pose.dobra, 0, 0) * CFrame.new(0, -(1 + dados.dobra) / 2, 0)
	end
end

-- ViewportFrame não desenha SurfaceGui: troca o rosto por bloquinhos finos na frente da cabeça.
-- Chamar depois de vestir. Só entende traços posicionados em pixels, como são todos os rostos.
function Boneco.esculpirRosto(boneco: Model)
	local cabeca = boneco:FindFirstChild("Head") :: Part?
	local rosto = cabeca and cabeca:FindFirstChildWhichIsA("SurfaceGui")
	if not cabeca or not rosto then
		return
	end
	local tela = rosto.CanvasSize
	local escala = cabeca.Size.X / tela.X
	local ordem = 0

	local function bloco(centro: Vector2, tamanho: Vector2, giro: number, cor: Color3, olho: boolean, brilho: boolean)
		local parte = Instance.new("Part")
		parte.Name = "TracoRosto"
		parte.Anchored = true
		parte.Color = cor
		parte.Material = Enum.Material.SmoothPlastic
		parte.Size = Vector3.new(tamanho.X * escala, tamanho.Y * escala, 0.05)
		-- Quem vem depois fica um fio à frente, para as cores não piscarem uma sobre a outra
		local saida = RELEVO_ROSTO + ordem * 0.0015
		parte.CFrame = cabeca.CFrame * CFrame.new(
			(tela.X / 2 - centro.X) * escala,
			(tela.Y / 2 - centro.Y) * escala,
			-cabeca.Size.Z / 2 - saida + 0.025
		) * CFrame.Angles(0, 0, math.rad(giro))
		if olho then
			parte.Name = "OlhoRosto"
			parte:SetAttribute("Altura", parte.Size.Y)
			parte:SetAttribute("Lugar", parte.CFrame)
			parte:SetAttribute("Brilho", brilho)
		end
		parte.Parent = boneco
	end

	local function percorrer(pai: Instance, canto: Vector2, noOlho: boolean)
		for _, traco in pai:GetChildren() do
			if not traco:IsA("Frame") then
				continue
			end
			local tamanho = Vector2.new(traco.Size.X.Offset, traco.Size.Y.Offset)
			local inicio = canto + Vector2.new(traco.Position.X.Offset, traco.Position.Y.Offset) - tamanho * traco.AnchorPoint
			local olho = noOlho or string.find(traco.Name, "Eye_", 1, true) == 1
			if traco.BackgroundTransparency < 1 and tamanho.X > 0 and tamanho.Y > 0 then
				ordem += 1
				local cor = traco.BackgroundColor3:Lerp(cabeca.Color, traco.BackgroundTransparency)
				local centro = inicio + tamanho / 2
				local quina = math.min(tamanho.X, tamanho.Y) * 0.25
				if quina >= 3 then
					-- Dois blocos em cruz: cantos cortados, como os arredondados do original
					bloco(centro, tamanho - Vector2.new(quina * 2, 0), traco.Rotation, cor, olho, noOlho)
					bloco(centro, tamanho - Vector2.new(0, quina * 2), traco.Rotation, cor, olho, noOlho)
				else
					bloco(centro, tamanho, traco.Rotation, cor, olho, noOlho)
				end
			end
			percorrer(traco, inicio, olho)
		end
	end
	percorrer(rosto, Vector2.zero, false)
end

-- Fecha os olhos do rosto esculpido: 0 abertos, 1 fechados
function Boneco.piscar(boneco: Model, fechado: number)
	for _, parte in boneco:GetChildren() do
		if parte.Name == "OlhoRosto" and parte:IsA("BasePart") then
			local altura, lugar = parte:GetAttribute("Altura") :: number, parte:GetAttribute("Lugar") :: CFrame
			local cheia = math.min(altura, 0.03) -- a linha que sobra do olho fechado
			local nova = altura + (cheia - altura) * fechado
			parte.Size = Vector3.new(parte.Size.X, nova, parte.Size.Z)
			if parte:GetAttribute("Brilho") then
				parte.Transparency = if fechado > 0.4 then 1 else 0
			end
			-- As quinas se juntam na mesma linha, um pouco abaixo do meio do olho
			local linha = Boneco.ALTURA_OLHO - 0.04
			parte.CFrame = lugar + Vector3.new(0, (linha - lugar.Position.Y) * fechado, 0)
		end
	end
end

return Boneco
