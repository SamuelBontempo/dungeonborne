--!strict
-- Menu inicial: câmera no cenário 3D (Cenario), botões e a passagem para o jogo.
-- Enquanto o MainMenuGui existir no PlayerGui, Animacoes e Dash consideram o menu aberto.

local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local DEFAULT_WALK_SPEED = 10 -- igual ao VelocidadeAndar do script Animacoes
local DEFAULT_JUMP_HEIGHT = 7.2

local CAMERA_INICIO = Vector3.new(0, 7, 46)
local CAMERA_FIM = Vector3.new(0, 8.5, -22)
local FOV_VERTICAL = 50
local FOV_HORIZONTAL_MINIMO = 76 -- em telas estreitas a câmera abre até a logo caber
local ESPERA_LUZES = 1.5 -- segundos com a tela escura até as luzes do cenário acenderem
local ESPERA_HEROI = 3 -- segundos, no máximo, esperando o personagem ficar pronto

local COR_BOTAO = Color3.fromHex("E8651F")
local COR_BOTAO_FOCO = Color3.fromHex("FF8A35")
local COR_BOTAO_LADO = Color3.fromHex("8A2F12")
local COR_PEDRA = Color3.fromHex("3A3D50")
local COR_PEDRA_FOCO = Color3.fromHex("4D5169")
local COR_PEDRA_LADO = Color3.fromHex("1F212E")
local COR_TEXTO = Color3.fromHex("FFF4E0")
local COR_ESCURO = Color3.fromHex("0B0B12")

local gui = script.Parent :: ScreenGui
local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui") :: PlayerGui

-- Tela preta logo de cara, para o mapa não piscar antes do cenário
local cortina = Instance.new("Frame")
cortina.Name = "Cortina"
cortina.Size = UDim2.fromScale(1, 1)
cortina.BackgroundColor3 = COR_ESCURO
cortina.BorderSizePixel = 0
cortina.ZIndex = 10
cortina.Parent = gui

local Letras = require(gui:WaitForChild("Letras")) :: any
local Cenario = require(gui:WaitForChild("Cenario")) :: any

local conexoes: { RBXScriptConnection } = {}
local saindo = false
local devolvido = false

--------------------------------------------------------------------------------
-- O QUE O MENU MUDA NO JOGO (e devolve no fim)
--------------------------------------------------------------------------------

local originais: { { alvo: Instance, propriedade: string, valor: any } } = {}

local function ajustar(alvo: Instance, propriedades: { [string]: any })
	for propriedade, valor in propriedades do
		table.insert(originais, { alvo = alvo, propriedade = propriedade, valor = (alvo :: any)[propriedade] });
		(alvo :: any)[propriedade] = valor
	end
end

local atmosferaCriada: Atmosphere? = nil

local function anoitecer()
	ajustar(Lighting, {
		ClockTime = 0,
		Brightness = 1.6,
		Ambient = Color3.fromRGB(44, 48, 78),
		OutdoorAmbient = Color3.fromRGB(52, 58, 96),
		EnvironmentDiffuseScale = 0.3,
		ExposureCompensation = 0.1,
	})
	local atmosfera = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosfera then
		atmosfera = Instance.new("Atmosphere")
		atmosfera.Parent = Lighting
		atmosferaCriada = atmosfera
	end
	ajustar(atmosfera :: Atmosphere, {
		Density = 0.28,
		Offset = 0,
		Color = Color3.fromRGB(70, 80, 140),
		Decay = Color3.fromRGB(30, 32, 70),
		Glare = 0,
		Haze = 1.5,
	})
	for _, efeito in Lighting:GetChildren() do
		if efeito:IsA("DepthOfFieldEffect") or efeito:IsA("SunRaysEffect") then
			ajustar(efeito, { Enabled = false })
		elseif efeito:IsA("BloomEffect") then
			ajustar(efeito, { Intensity = 0.5, Size = 20, Threshold = 1.6 })
		end
	end
end

local CORE_GUIS = {
	Enum.CoreGuiType.Backpack,
	Enum.CoreGuiType.PlayerList,
	Enum.CoreGuiType.Chat,
	Enum.CoreGuiType.EmotesMenu,
	Enum.CoreGuiType.Health,
}

local function mostrarCoreGui(visivel: boolean)
	-- No primeiro instante o CoreGui pode não estar pronto; tenta de novo por um tempo
	task.spawn(function()
		for _ = 1, 10 do
			if not visivel and devolvido then
				return
			end
			local ok = pcall(function()
				for _, tipo in CORE_GUIS do
					StarterGui:SetCoreGuiEnabled(tipo, visivel)
				end
			end)
			if ok then
				return
			end
			task.wait(0.15)
		end
	end)
end

local function travarMovimento(personagem: Model)
	task.spawn(function()
		local humanoid = personagem:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") and not devolvido then
			humanoid.WalkSpeed = 0
			humanoid.JumpHeight = 0
		end
	end)
end

local camera = workspace.CurrentCamera
local fovOriginal = camera.FieldOfView
local cenario: any = nil

local function devolverJogo()
	if devolvido then
		return
	end
	devolvido = true

	for _, conexao in conexoes do
		conexao:Disconnect()
	end
	table.clear(conexoes)
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end

	if cenario then
		cenario:destruir()
	end
	for i = #originais, 1, -1 do
		local original = originais[i];
		(original.alvo :: any)[original.propriedade] = original.valor
	end
	if atmosferaCriada then
		atmosferaCriada:Destroy()
	end

	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	camera.FieldOfView = fovOriginal
	camera.CameraType = Enum.CameraType.Custom
	if humanoid then
		camera.CameraSubject = humanoid
		-- O jogo começa vendo o personagem pelas costas, como no menu
		local root = humanoid.RootPart
		if root then
			camera.CFrame = CFrame.lookAt((root.CFrame * CFrame.new(0, 5, 12)).Position, root.Position + Vector3.new(0, 1.5, 0))
		end
		humanoid.WalkSpeed = DEFAULT_WALK_SPEED
		humanoid.JumpHeight = DEFAULT_JUMP_HEIGHT
	end
	GuiService.TouchControlsEnabled = true
	mostrarCoreGui(true)
end

-- Segurança: se alguém destruir o menu antes do PLAY, o jogo volta ao normal
gui.Destroying:Once(devolverJogo)

mostrarCoreGui(false)
GuiService.TouchControlsEnabled = false
if jogador.Character then
	travarMovimento(jogador.Character)
end
table.insert(conexoes, jogador.CharacterAdded:Connect(travarMovimento))

--------------------------------------------------------------------------------
-- BOTÕES
--------------------------------------------------------------------------------

local painel = Instance.new("Frame")
painel.Name = "Painel"
painel.AnchorPoint = Vector2.new(0.5, 1)
painel.Position = UDim2.fromScale(0.5, 1)
painel.Size = UDim2.fromOffset(420, 168)
painel.BackgroundTransparency = 1
painel.Parent = gui

local escalaPainel = Instance.new("UIScale")
escalaPainel.Parent = painel

local function quadro(pai: Instance, nome: string, posicao: UDim2, tamanho: UDim2, cor: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = nome
	f.Position = posicao
	f.Size = tamanho
	f.BackgroundColor3 = cor
	f.BorderSizePixel = 0
	f.Parent = pai
	return f
end

type Botao = {
	botao: TextButton,
	face: Frame,
	fundura: number,
	corBase: Color3,
	corFoco: Color3,
	emFoco: boolean,
}

-- Botão em forma de bloco: a face fica acima do lado escuro e afunda no clique
local function criarBotao(nome: string, y: number, largura: number, altura: number, fundura: number, corBase: Color3, corFoco: Color3, corLado: Color3): Botao
	local botao = Instance.new("TextButton")
	botao.Name = nome
	botao.AnchorPoint = Vector2.new(0.5, 0)
	botao.Position = UDim2.new(0.5, 0, 0, y)
	botao.Size = UDim2.fromOffset(largura, altura + fundura)
	botao.BackgroundTransparency = 1
	botao.Text = ""
	botao.AutoButtonColor = false
	botao.SelectionImageObject = Instance.new("Frame") -- o foco já aparece no próprio botão
	local vazio = botao.SelectionImageObject :: Frame
	vazio.BackgroundTransparency = 1
	botao.Parent = painel

	quadro(botao, "Contorno", UDim2.fromOffset(-5, -5), UDim2.new(1, 10, 1, 10), COR_ESCURO)
	quadro(botao, "Lado", UDim2.fromOffset(0, fundura), UDim2.fromOffset(largura, altura), corLado)
	local face = quadro(botao, "Face", UDim2.new(), UDim2.fromOffset(largura, altura), corBase)
	local claro = quadro(face, "Claro", UDim2.new(), UDim2.new(1, 0, 0, 5), Color3.new(1, 1, 1))
	claro.BackgroundTransparency = 0.6
	local escuro = quadro(face, "Escuro", UDim2.new(0, 0, 1, -5), UDim2.new(1, 0, 0, 5), Color3.new())
	escuro.BackgroundTransparency = 0.75

	local dados: Botao = { botao = botao, face = face, fundura = fundura, corBase = corBase, corFoco = corFoco, emFoco = false }
	local function focar(emFoco: boolean)
		if saindo then
			return
		end
		dados.emFoco = emFoco
		TweenService:Create(face, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
			BackgroundColor3 = if emFoco then corFoco else corBase,
			Position = UDim2.fromOffset(0, if emFoco then -5 else 0),
		}):Play()
	end
	table.insert(conexoes, botao.MouseEnter:Connect(function()
		focar(true)
	end))
	table.insert(conexoes, botao.MouseLeave:Connect(function()
		focar(false)
	end))
	table.insert(conexoes, botao.SelectionGained:Connect(function()
		focar(true)
	end))
	table.insert(conexoes, botao.SelectionLost:Connect(function()
		focar(false)
	end))
	table.insert(conexoes, botao.MouseButton1Down:Connect(function()
		if not saindo then
			TweenService:Create(face, TweenInfo.new(0.05), { Position = UDim2.fromOffset(0, fundura - 2) }):Play()
		end
	end))
	table.insert(conexoes, botao.MouseButton1Up:Connect(function()
		focar(dados.emFoco)
	end))
	return dados
end

local jogar = criarBotao("PlayButton", 8, 270, 64, 10, COR_BOTAO, COR_BOTAO_FOCO, COR_BOTAO_LADO)
local customizar = criarBotao("CustomizeButton", 98, 180, 28, 6, COR_PEDRA, COR_PEDRA_FOCO, COR_PEDRA_LADO)

-- PLAY escrito com os mesmos cubos da logo
do
	local PIXEL = 5
	local cubos, largura = Letras.montar({ "P", "L", "A", "Y" })
	local x0 = (270 - largura * PIXEL) / 2
	local y0 = (64 - 8 * PIXEL) / 2
	for _, camada in { { d = 4, cor = COR_BOTAO_LADO }, { d = 0, cor = COR_TEXTO } } do
		for _, cubo in cubos do
			quadro(jogar.face, "Cubo", UDim2.fromOffset(x0 + cubo.coluna * PIXEL, y0 + cubo.linha * PIXEL + camada.d), UDim2.fromOffset(PIXEL, PIXEL), camada.cor)
		end
	end
end

local function texto(pai: Instance, nome: string, conteudo: string, tamanho: number): TextLabel
	local rotulo = Instance.new("TextLabel")
	rotulo.Name = nome
	rotulo.BackgroundTransparency = 1
	rotulo.Size = UDim2.fromScale(1, 1)
	rotulo.Font = Enum.Font.Arcade
	rotulo.Text = conteudo
	rotulo.TextColor3 = COR_TEXTO
	rotulo.TextSize = tamanho
	rotulo.Parent = pai
	return rotulo
end

local textoCustomizar = texto(customizar.face, "Texto", "CUSTOMIZE", 17)

local dica = texto(painel, "Dica", "", 14)
dica.Position = UDim2.fromOffset(0, 140)
dica.Size = UDim2.new(1, 0, 0, 22)
dica.TextTransparency = 0.25

local function atualizarDica()
	local entrada = UserInputService.PreferredInput
	if entrada == Enum.PreferredInput.Gamepad then
		dica.Text = "APERTE A PARA JOGAR"
		GuiService.SelectedObject = jogar.botao
	elseif entrada == Enum.PreferredInput.Touch then
		dica.Text = "TOQUE EM PLAY PARA JOGAR"
	else
		dica.Text = "ENTER PARA JOGAR"
	end
end

--------------------------------------------------------------------------------
-- CÂMERA
--------------------------------------------------------------------------------

local avanco = Instance.new("NumberValue") -- 0 = menu, 1 = dentro do portão
local desvio = Vector2.zero

local function atualizarCamera(dt: number)
	local tela = camera.ViewportSize
	local proporcao = math.max(tela.X, 1) / math.max(tela.Y, 1)
	local fovMinimo = math.deg(2 * math.atan(math.tan(math.rad(FOV_HORIZONTAL_MINIMO / 2)) / proporcao))
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = math.clamp(math.max(FOV_VERTICAL, fovMinimo), 1, 110)
	escalaPainel.Scale = math.clamp(math.min(tela.Y / 720, tela.X / 480), 0.5, 2)

	-- O cenário acompanha o mouse de leve
	local alvo = Vector2.zero
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local mouse = UserInputService:GetMouseLocation()
		alvo = Vector2.new(math.clamp(mouse.X / tela.X * 2 - 1, -1, 1), math.clamp(mouse.Y / tela.Y * 2 - 1, -1, 1))
	end
	desvio = desvio:Lerp(alvo, 1 - math.exp(-dt * 4))

	local a = avanco.Value
	local base = CAMERA_INICIO:Lerp(CAMERA_FIM, a)
	local solto = 1 - a
	local respiro = math.sin(os.clock() * 0.6) * 0.12
	local posicao = base + Vector3.new(desvio.X * 1.5, -desvio.Y * 0.5 + respiro, 0) * solto
	local olhar = Vector3.new(0, base.Y, base.Z - 40)
	camera.CFrame = CFrame.lookAt(cenario:ponto(posicao), cenario:ponto(olhar))
end

--------------------------------------------------------------------------------
-- PLAY E CUSTOMIZE
--------------------------------------------------------------------------------

-- Fecha a tela com quadrados pretos, chama noEscuro e abre de novo
local function passagemEmBlocos(noEscuro: () -> ())
	local tela = Instance.new("ScreenGui")
	tela.Name = "PassagemDoMenu"
	tela.ScreenInsets = Enum.ScreenInsets.None
	tela.ResetOnSpawn = false
	tela.DisplayOrder = 100
	tela.Parent = playerGui

	local COLUNAS, LINHAS, FECHAR, CRESCER = 16, 9, 0.45, 0.22
	local rng = Random.new()
	local blocos: { { f: Frame, d: number } } = {}
	for c = 0, COLUNAS - 1 do
		for l = 0, LINHAS - 1 do
			local f = quadro(tela, "Bloco", UDim2.fromScale((c + 0.5) / COLUNAS, (l + 0.5) / LINHAS), UDim2.new(), COR_ESCURO)
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			local dx, dy = (c + 0.5) / COLUNAS * 2 - 1, (l + 0.5) / LINHAS * 2 - 1
			local distancia = math.clamp(math.sqrt(dx * dx + dy * dy) / 1.42 + rng:NextNumber(-0.12, 0.12), 0, 1)
			table.insert(blocos, { f = f, d = distancia })
			TweenService:Create(
				f,
				TweenInfo.new(CRESCER, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, (1 - distancia) * FECHAR),
				{ Size = UDim2.new(1 / COLUNAS, 2, 1 / LINHAS, 2) }
			):Play()
		end
	end
	task.wait(FECHAR + CRESCER + 0.1)

	-- Os tweens de abertura são do TweenService: continuam mesmo depois que este script some
	for _, bloco in blocos do
		TweenService:Create(
			bloco.f,
			TweenInfo.new(CRESCER, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.2 + bloco.d * FECHAR),
			{ Size = UDim2.new() }
		):Play()
	end
	Debris:AddItem(tela, 1.5)
	noEscuro()
end

local function comecarJogo()
	if saindo or not cenario then
		return
	end
	saindo = true

	TweenService:Create(jogar.face, TweenInfo.new(0.07), {
		Position = UDim2.fromOffset(0, jogar.fundura - 2),
		BackgroundColor3 = COR_TEXTO,
	}):Play()
	task.wait(0.12)
	TweenService:Create(painel, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
		Position = UDim2.new(0.5, 0, 1, 260),
	}):Play()
	cenario:abrirPortao(0.9)
	TweenService:Create(
		avanco,
		TweenInfo.new(1.9, Enum.EasingStyle.Cubic, Enum.EasingDirection.In, 0, false, 0.2),
		{ Value = 1 }
	):Play()
	task.wait(1.55)
	passagemEmBlocos(function()
		devolverJogo()
		gui:Destroy()
	end)
end

local tremendo = false
local function avisarCustomizar()
	if saindo or tremendo then
		return
	end
	tremendo = true
	textoCustomizar.Text = "EM BREVE"
	for _, dx in { 8, -8, 5, -5, 2, 0 } do
		local t = TweenService:Create(customizar.botao, TweenInfo.new(0.04), { Position = UDim2.new(0.5, dx, 0, 98) })
		t:Play()
		t.Completed:Wait()
	end
	task.wait(1)
	textoCustomizar.Text = "CUSTOMIZE"
	tremendo = false
end

--------------------------------------------------------------------------------
-- ABERTURA
--------------------------------------------------------------------------------

-- Espera as roupas chegarem: o personagem está pronto quando para de ganhar peças
local function esperarPersonagem(): Model?
	local limite = os.clock() + ESPERA_HEROI
	local quantidade, estavelDesde = -1, os.clock()
	while os.clock() < limite do
		local personagem = jogador.Character
		if personagem and personagem:FindFirstChild("Torso") and personagem:FindFirstChildOfClass("Humanoid") then
			local agora = #personagem:GetDescendants()
			if agora ~= quantidade then
				quantidade, estavelDesde = agora, os.clock()
			elseif os.clock() - estavelDesde > 0.4 then
				return personagem
			end
		end
		task.wait(0.05)
	end
	return jogador.Character
end

anoitecer()
painel.Position = UDim2.new(0.5, 0, 1, 260)
cenario = Cenario.novo()
local cenarioProntoEm = os.clock()
table.insert(conexoes, RunService.PreRender:Connect(function(dt)
	atualizarCamera(dt)
	cenario:atualizar(dt)
end))

local personagem = esperarPersonagem()
if personagem and not devolvido then
	cenario:colocarHeroi(personagem)
end
task.wait(math.max(0, ESPERA_LUZES - (os.clock() - cenarioProntoEm)))

table.insert(conexoes, jogar.botao.Activated:Connect(comecarJogo))
table.insert(conexoes, customizar.botao.Activated:Connect(avisarCustomizar))
table.insert(conexoes, UserInputService.InputBegan:Connect(function(input, processado)
	if not processado and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter) then
		comecarJogo()
	end
end))
table.insert(conexoes, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(atualizarDica))

TweenService:Create(cortina, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
cenario:montarLogo()
task.wait(1.7)
cortina.Visible = false -- senão continuaria por cima dos botões
if not saindo then
	TweenService:Create(painel, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(0.5, 1),
	}):Play()
	atualizarDica()
end
