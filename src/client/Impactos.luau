--!strict
-- Impactos: o que se vê (e se ouve, pelo Sons) quando um golpe acerta: lascas em cubinhos, clarão no alvo, tranco na
-- câmera de quem bateu e o balanço dos bonecos de treino (Attribute "Treino").

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local Sons = require(script.Parent:WaitForChild("Sons")) :: any

local LASCAS = 7 -- num golpe comum
local CLARAO = 0.16
local FAISCA = Color3.fromHex("FFC45A")
local CLARA = Color3.fromHex("FFF1D0")
local QUEBRA = Color3.fromHex("FF8A3C")

local CARGA = Color3.fromHex("D03A28")
local FOGO = Color3.fromHex("FF7A1E")

local Impactos = {}

type Boneco = { base: CFrame, eixo: Vector3, angulo: number, velocidade: number }

-- Só os que estão balançando. Referência forte de propósito: com chave fraca o Roblox pode
-- esquecer o boneco no meio do tombo, e ele fica deitado
local bonecos: { [Model]: Boneco } = {}
local tranco, trancoVelocidade = Vector3.zero, Vector3.zero
local ronco, roncoTempo = 0, 0 -- o tremor que sobra depois de uma explosão

local function lascas(ponto: Vector3, para: Vector3, quantas: number, cor: Color3, forca: number, tamanho: number?)
	for _ = 1, quantas do
		local lasca = Instance.new("Part")
		lasca.Name = "Lasca"
		lasca.Size = Vector3.one * (0.07 + math.random() * 0.1) * (tamanho or 1)
		lasca.Color = cor:Lerp(CLARA, math.random() * 0.6)
		lasca.Material = Enum.Material.Neon
		lasca.CanCollide = false
		lasca.CanQuery = false
		lasca.CanTouch = false
		lasca.CastShadow = false
		lasca.CFrame = CFrame.new(ponto) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		local solto = Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5) * 1.6
		lasca.AssemblyLinearVelocity = (para + solto) * forca * (0.6 + math.random() * 0.7)
		lasca.AssemblyAngularVelocity = solto * 30
		lasca.Parent = workspace
		-- Encolhe até sumir, em vez de desaparecer de uma vez
		local vida = 0.24 + math.random() * 0.2
		local some = TweenInfo.new(vida, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(lasca, some, { Size = Vector3.one * 0.01 }):Play()
		Debris:AddItem(lasca, vida)
	end
end

local function clarao(alvo: Model, cor: Color3)
	local brilho = Instance.new("Highlight")
	brilho.FillColor = cor
	brilho.FillTransparency = 0.6
	brilho.OutlineTransparency = 1
	brilho.DepthMode = Enum.HighlightDepthMode.Occluded
	brilho.Adornee = alvo
	brilho.Parent = alvo
	TweenService:Create(brilho, TweenInfo.new(CLARAO), { FillTransparency = 1 }):Play()
	Debris:AddItem(brilho, CLARAO)
end

local function balancar(alvo: Model, para: Vector3, forca: number)
	if alvo:GetAttribute("Treino") ~= true then
		return
	end
	local boneco = bonecos[alvo]
	if not boneco then
		boneco = { base = alvo:GetPivot(), eixo = Vector3.xAxis, angulo = 0, velocidade = 0 }
		bonecos[alvo] = boneco
	end
	boneco.eixo = Vector3.yAxis:Cross(para)
	boneco.velocidade = forca
end

local function direcao(de: BasePart?, ate: Vector3): Vector3
	local para = if de then (ate - de.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	return if para.Magnitude > 0.05 then para.Unit else Vector3.zAxis
end

local function mostrar(de: BasePart?, alvo: Model, ponto: Vector3, pesado: boolean, bloqueado: boolean, flecha: boolean?)
	local para = direcao(de, ponto)
	Sons.impacto(if de then de.Parent :: Model? else nil, alvo, ponto, pesado, bloqueado, flecha)
	if bloqueado then
		lascas(ponto, -para * 0.5, LASCAS, FAISCA, 13) -- faísca volta para quem bateu
	else
		lascas(ponto, para, if pesado then LASCAS + 4 else LASCAS, CLARA, if pesado then 20 else 14)
		clarao(alvo, Color3.new(1, 1, 1))
	end
	balancar(alvo, para, if pesado then 5.5 elseif bloqueado then 1.2 else 2.8)
end

-- Acerto do próprio jogador, na hora
-- "forte" = tem o peso de um pesado sem quebrar a defesa (o contra-golpe)
function Impactos.acertar(root: BasePart, alvo: Model, ponto: Vector3, pesado: boolean, forte: boolean?, flecha: boolean?)
	local bloqueado = alvo:GetAttribute("Bloqueando") == true and not pesado
	local peso = pesado or forte == true
	mostrar(root, alvo, ponto, peso, bloqueado, flecha)
	if flecha then
		return -- quem atira está longe: a câmera não leva o tranco
	end
	trancoVelocidade += direcao(root, ponto) * (if peso then 7 else 2.6) - Vector3.yAxis * (if peso then 5 else 1)
end

-- Resposta do servidor; "meu" = o acerto que este cliente já mostrou
function Impactos.resultado(atacante: Model, alvo: Model, ponto: Vector3, resultado: string, pesado: boolean, meu: boolean, flecha: boolean?)
	local root = atacante:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not meu then
		mostrar(root, alvo, ponto, pesado, resultado == "Bloqueado", flecha)
	end
	if resultado == "Quebrou" then
		lascas(ponto, Vector3.yAxis * 0.4, LASCAS * 2, QUEBRA, 17)
		clarao(alvo, QUEBRA)
		Sons.tocar("QuebraDefesa", ponto)
	end
end

-- Uma explosão em "ponto": a câmera leva o tranco e ainda treme um pouco. "forca" 1 = bem perto; uma grande passa disso
function Impactos.tremer(ponto: Vector3, forca: number)
	local para = workspace.CurrentCamera.CFrame.Position - ponto
	trancoVelocidade += (if para.Magnitude > 0.05 then para.Unit else Vector3.yAxis) * 13 * forca + Vector3.yAxis * 7 * forca
	ronco = math.max(ronco, forca)
end

-- A explosão pegou em alguém
function Impactos.queimar(alvo: Model, ponto: Vector3, resultado: string)
	local root = alvo:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local para = (root.Position - ponto) * Vector3.new(1, 0, 1)
	local bloqueado = resultado == "Bloqueado"
	clarao(alvo, FOGO)
	balancar(alvo, if para.Magnitude > 0.05 then para.Unit else Vector3.zAxis, if bloqueado then 1.2 else 5)
	if bloqueado then
		Sons.tocar("BloqueioPunho", root.Position)
	elseif resultado == "Quebrou" then
		lascas(root.Position, Vector3.yAxis * 0.4, LASCAS * 2, QUEBRA, 17)
		Sons.tocar("QuebraDefesa", root.Position)
	end
end

-- Carga máxima do próprio jogador: poucas fagulhas na ponta e um toque leve na câmera
function Impactos.carregou(ponta: Vector3)
	lascas(ponta, Vector3.yAxis * 0.5, 4, CARGA, 5, 0.5)
	trancoVelocidade -= Vector3.yAxis * 1.1
end

-- Só a posição: a câmera do Roblox relê a rotação a cada quadro e um giro se acumularia
RunService:BindToRenderStep("Impactos", Enum.RenderPriority.Camera.Value + 3, function(dt)
	dt = math.min(dt, 0.05)
	trancoVelocidade += (-420 * tranco - 30 * trancoVelocidade) * dt
	tranco += trancoVelocidade * dt
	if ronco > 0.02 then
		-- Ondas lisas em vez de sorteio: treme sem dar estalo
		roncoTempo += dt
		trancoVelocidade += Vector3.new(math.sin(roncoTempo * 47), math.sin(roncoTempo * 61 + 1), math.sin(roncoTempo * 53 + 2)) * 95 * ronco * dt
		ronco *= math.exp(-5 * dt)
	else
		ronco = 0
	end
	local camera = workspace.CurrentCamera
	if tranco.Magnitude > 0.001 and camera.CameraType == Enum.CameraType.Custom then
		camera.CFrame += tranco * (Ajustes.valor("Tremor") / 100)
	end

	for alvo, boneco in bonecos do
		local humanoid = alvo:FindFirstChildOfClass("Humanoid")
		if not alvo.Parent or not humanoid then
			bonecos[alvo] = nil
			continue
		end
		-- Sem vida ele tomba; quando a vida volta, levanta
		local caido = humanoid.Health <= 0
		local meta = if caido then 1.45 else 0
		local rigidez, freio = if caido then 26 else 150, if caido then 7 else 9
		boneco.velocidade += ((meta - boneco.angulo) * rigidez - boneco.velocidade * freio) * dt
		boneco.angulo = math.min(boneco.angulo + boneco.velocidade * dt, 1.5)
		if meta == 0 and math.abs(boneco.angulo) < 0.001 and math.abs(boneco.velocidade) < 0.01 then
			alvo:PivotTo(boneco.base)
			bonecos[alvo] = nil
			continue
		end
		local pe = boneco.base.Position
		alvo:PivotTo(CFrame.new(pe) * CFrame.fromAxisAngle(boneco.eixo, boneco.angulo) * CFrame.new(-pe) * boneco.base)
	end
end)

return Impactos
