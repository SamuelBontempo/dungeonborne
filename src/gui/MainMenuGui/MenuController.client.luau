--!strict
-- Menu inicial: câmera nos cenários 3D (Cenario e Taverna), botões, a passagem para o jogo
-- e a ida e volta da customização.
-- Enquanto o MainMenuGui existir no PlayerGui, o módulo MenuInicial considera o menu aberto: as teclas
-- do jogo não valem e o personagem não anda. No servidor ele fica fora do mapa até o PLAY.

local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local DEFAULT_JUMP_HEIGHT = 7.2

local CAMERA_INICIO = Vector3.new(0, 7, 46)
local CAMERA_FIM = Vector3.new(0, 8.5, -22)
local FOV_VERTICAL = 50
local FOV_HORIZONTAL_MINIMO = 76 -- em telas estreitas a câmera abre até a logo caber
local ESPERA_LUZES = 1.5 -- segundos com a tela escura até as luzes do cenário acenderem
local ESPERA_HEROI = 3 -- segundos, no máximo, esperando o personagem ficar pronto
local ESPERA_ENTRADA = 4 -- segundos, no máximo, com a tela preta até o servidor pôr o personagem no mapa

-- Taverna: de onde a câmera olha em cada categoria. giro = quanto o personagem vira de lado
type Foco = { distancia: number, altura: number, giro: number }
local FOCOS: { [string]: Foco } = {
	Tudo = { distancia = 11, altura = 3.9, giro = 0.35 },
	Hair = { distancia = 6.6, altura = 5.2, giro = 0.5 },
	Face = { distancia = 5.6, altura = 5.2, giro = 0 },
	Skin = { distancia = 9, altura = 4.2, giro = 0.25 },
	Shirt = { distancia = 7.6, altura = 4, giro = 0.35 },
	Pants = { distancia = 7.4, altura = 2.5, giro = 0.35 },
	Boots = { distancia = 6.2, altura = 1.9, giro = 0.6 },
	Cape = { distancia = 9, altura = 4, giro = math.pi - 0.5 },
	Belt = { distancia = 6.4, altura = 3.1, giro = 0.3 },
}
local PORTA_DA_TAVERNA = Vector3.new(0, 6, 22) -- centro do vão

-- Luz ambiente de cada cenário
local AMBIENTE_NOITE = { Ambient = Color3.fromRGB(44, 48, 78), OutdoorAmbient = Color3.fromRGB(52, 58, 96) }
local AMBIENTE_TAVERNA = { Ambient = Color3.fromRGB(72, 62, 64), OutdoorAmbient = Color3.fromRGB(60, 46, 44) }

local gui = script.Parent :: ScreenGui
local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui") :: PlayerGui

-- Tela preta logo de cara, para o mapa não piscar antes do cenário
local cortina = Instance.new("Frame")
cortina.Name = "Cortina"
cortina.Size = UDim2.fromScale(1, 1)
cortina.BackgroundColor3 = Color3.fromHex("0B0B12")
cortina.BorderSizePixel = 0
cortina.ZIndex = 10
cortina.Parent = gui

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local Letras = require(gui:WaitForChild("Letras")) :: any
local Cenario = require(gui:WaitForChild("Cenario")) :: any
local Taverna = require(gui:WaitForChild("Taverna")) :: any
local Porta = require(gui:WaitForChild("Porta")) :: any
local Customizar = require(gui:WaitForChild("Customizar")) :: any
local CharacterAppearanceModule = require(ReplicatedStorage:WaitForChild("CharacterAppearanceModule")) :: any
local CatalogoAparencia = require(ReplicatedStorage:WaitForChild("CatalogoAparencia")) :: any

local conexoes: { RBXScriptConnection } = {}
local saindo = false -- PLAY apertado
local ocupado = false -- no meio da ida ou da volta da taverna
local lugar: "portao" | "taverna" = "portao"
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
		Ambient = AMBIENTE_NOITE.Ambient,
		OutdoorAmbient = AMBIENTE_NOITE.OutdoorAmbient,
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

local function travarPulo(personagem: Model)
	task.spawn(function()
		local humanoid = personagem:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") and not devolvido then
			humanoid.JumpHeight = 0
		end
	end)
end

local camera = workspace.CurrentCamera
local fovOriginal = camera.FieldOfView
local cenario: any = nil
local taverna: any = nil
local porta: any = nil

local pediuEntrada = false

-- Avisa o servidor que o jogador saiu do menu
local function pedirEntrada()
	if pediuEntrada then
		return
	end
	pediuEntrada = true
	local evento = ReplicatedStorage:WaitForChild("MenuInicialEvent", 5)
	if evento and evento:IsA("RemoteEvent") then
		evento:FireServer()
	end
end

-- O personagem já está de volta no mapa
local function esperarEntrada()
	local limite = os.clock() + ESPERA_ENTRADA
	while os.clock() < limite do
		local personagem = jogador.Character
		local root = personagem and personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
		if jogador:GetAttribute("NoMenu") == false and root and not root.Anchored then
			return
		end
		task.wait()
	end
end

local function devolverJogo()
	if devolvido then
		return
	end
	devolvido = true
	task.spawn(pedirEntrada)

	for _, conexao in conexoes do
		conexao:Disconnect()
	end
	table.clear(conexoes)
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end

	for _, cena in { cenario, taverna, porta } do
		cena:destruir()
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
	travarPulo(jogador.Character)
end
table.insert(conexoes, jogador.CharacterAdded:Connect(travarPulo))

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

local quadro, texto = Blocos.quadro, Blocos.texto

local function podeUsarMenu(): boolean
	return not saindo and not ocupado and lugar == "portao"
end

local jogar = Blocos.botao(painel, "PlayButton", 270, 64, 10, Blocos.BRASA, podeUsarMenu)
jogar.botao.AnchorPoint = Vector2.new(0.5, 0)
jogar.botao.Position = UDim2.new(0.5, 0, 0, 8)
local customizar = Blocos.botao(painel, "CustomizeButton", 180, 28, 6, Blocos.PEDRA, podeUsarMenu)
customizar.botao.AnchorPoint = Vector2.new(0.5, 0)
customizar.botao.Position = UDim2.new(0.5, 0, 0, 98)

-- PLAY escrito com os mesmos cubos da logo
do
	local PIXEL = 5
	local cubos, largura = Letras.montar({ "P", "L", "A", "Y" })
	local x0 = (270 - largura * PIXEL) / 2
	local y0 = (64 - 8 * PIXEL) / 2
	for _, camada in { { d = 4, cor = Blocos.BRASA.lado }, { d = 0, cor = Blocos.TEXTO } } do
		for _, cubo in cubos do
			quadro(jogar.face, "Cubo", UDim2.fromOffset(x0 + cubo.coluna * PIXEL, y0 + cubo.linha * PIXEL + camada.d), UDim2.fromOffset(PIXEL, PIXEL), camada.cor)
		end
	end
end

texto(customizar.face, "Texto", "CUSTOMIZE", 17)

local dica = texto(painel, "Dica", "", 14)
dica.Position = UDim2.fromOffset(0, 140)
dica.Size = UDim2.new(1, 0, 0, 22)
dica.TextTransparency = 0.25

local telaCustomizar: any = nil

local function atualizarDica()
	local entrada = UserInputService.PreferredInput
	if lugar == "taverna" then
		if entrada == Enum.PreferredInput.Gamepad then
			telaCustomizar.dica.Text = "ANALÓGICO DIREITO PARA GIRAR"
			GuiService.SelectedObject = telaCustomizar:primeiraAba()
		else
			telaCustomizar.dica.Text = "ARRASTE PARA GIRAR"
		end
		return
	end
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

-- Taverna: 0 = do lado de fora da porta, 1 = na frente do personagem
local entrada = Instance.new("NumberValue")
local foco: Foco = FOCOS.Tudo
local distanciaAtual, alturaAtual = foco.distancia, foco.altura
local tremor = 0 -- batida da porta

local function cameraDoPortao(): CFrame
	local a = avanco.Value
	local base = CAMERA_INICIO:Lerp(CAMERA_FIM, a)
	local solto = 1 - a
	local respiro = math.sin(os.clock() * 0.6) * 0.12
	local posicao = base + Vector3.new(desvio.X * 1.5, -desvio.Y * 0.5 + respiro, 0) * solto
	local olhar = Vector3.new(0, base.Y, base.Z - 40)
	return CFrame.lookAt(cenario:ponto(posicao), cenario:ponto(olhar))
end

local function cameraDaTaverna(dt: number, tela: Vector2): CFrame
	local suave = 1 - math.exp(-dt * 5)
	distanciaAtual += (foco.distancia - distanciaAtual) * suave
	alturaAtual += (foco.altura - alturaAtual) * suave

	local distancia, descida = distanciaAtual, 0
	if tela.X < tela.Y * 1.15 then
		-- Em pé, as peças ocupam a parte de baixo: o personagem sobe na tela
		distancia *= 0.75
		descida = distancia * math.tan(math.rad(camera.FieldOfView / 2)) * 0.45
	end
	local a = entrada.Value
	local fora = PORTA_DA_TAVERNA + Vector3.new(0, 0, Porta.distancia(camera))
	local dentro = Vector3.new(desvio.X * 0.6, alturaAtual - descida + 0.5 - desvio.Y * 0.3, distancia)
	local posicao = fora:Lerp(dentro, a)
	local olhar = (fora - Vector3.new(0, 0, 20)):Lerp(Vector3.new(0, alturaAtual - descida, 0), a)
	return CFrame.lookAt(taverna:ponto(posicao), taverna:ponto(olhar))
end

local function atualizarCamera(dt: number)
	local tela = camera.ViewportSize
	local proporcao = math.max(tela.X, 1) / math.max(tela.Y, 1)
	local fovMinimo = math.deg(2 * math.atan(math.tan(math.rad(FOV_HORIZONTAL_MINIMO / 2)) / proporcao))
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = math.clamp(math.max(FOV_VERTICAL, fovMinimo), 1, 110)
	if telaCustomizar then
		telaCustomizar:organizar(tela)
	end
	escalaPainel.Scale = math.clamp(math.min(tela.Y / 720, tela.X / 480), 0.5, 2)

	-- A câmera acompanha o mouse de leve
	local alvo = Vector2.zero
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local mouse = UserInputService:GetMouseLocation()
		alvo = Vector2.new(math.clamp(mouse.X / tela.X * 2 - 1, -1, 1), math.clamp(mouse.Y / tela.Y * 2 - 1, -1, 1))
	end
	desvio = desvio:Lerp(alvo, 1 - math.exp(-dt * 4))

	local cf = if lugar == "taverna" then cameraDaTaverna(dt, tela) else cameraDoPortao()
	tremor *= math.exp(-dt * 9)
	if tremor > 0.01 then
		local t = os.clock() * 45
		cf *= CFrame.Angles(math.sin(t) * 0.012 * tremor, math.cos(t * 1.3) * 0.008 * tremor, math.sin(t * 0.7) * 0.01 * tremor)
	end
	camera.CFrame = cf
	if porta and porta.pasta.Parent then
		porta:posicionar(if lugar == "taverna"
			then CFrame.new(taverna:ponto(PORTA_DA_TAVERNA))
			else cf * CFrame.new(0, 0, -Porta.distancia(camera)))
	end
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
			local f = quadro(tela, "Bloco", UDim2.fromScale((c + 0.5) / COLUNAS, (l + 0.5) / LINHAS), UDim2.new(), Blocos.ESCURO)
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
	pedirEntrada()
	task.wait(FECHAR + CRESCER + 0.1)
	esperarEntrada()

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
	if not cenario or not podeUsarMenu() then
		return
	end
	saindo = true

	TweenService:Create(jogar.face, TweenInfo.new(0.07), {
		Position = UDim2.fromOffset(0, jogar.fundura - 2),
		BackgroundColor3 = Blocos.TEXTO,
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

--------------------------------------------------------------------------------
-- CUSTOMIZAÇÃO
--------------------------------------------------------------------------------

-- O servidor publica o visual salvo neste Attribute assim que termina de carregar
local function visualSalvo(): any
	local ok, visual = pcall(function()
		return HttpService:JSONDecode(jogador:GetAttribute("Visual") :: any)
	end)
	return CatalogoAparencia.sanear(if ok then visual else nil)
end

local visualAtual: any = nil -- último confirmado no PRONTO

local function vestir(boneco: Model?, visual: any)
	if boneco then
		CharacterAppearanceModule.ApplyAppearance(boneco, CatalogoAparencia.paraAparencia(visual))
	end
end

local function animar(alvo: Instance, propriedade: string, valor: any, duracao: number, estilo: Enum.EasingStyle, direcao: Enum.EasingDirection)
	TweenService:Create(alvo, TweenInfo.new(duracao, estilo, direcao), { [propriedade] = valor }):Play()
end

local montagemPorta = Instance.new("NumberValue")
local aberturaPorta = Instance.new("NumberValue")
montagemPorta.Changed:Connect(function(valor)
	porta.montagem = valor
end)
aberturaPorta.Changed:Connect(function(valor)
	porta.abertura = valor
end)

local function trocarAmbiente(ambiente: { [string]: any })
	for propriedade, valor in ambiente do
		(Lighting :: any)[propriedade] = valor
	end
end

local function podeUsarCustomizar(): boolean
	return not ocupado and lugar == "taverna"
end

local irParaTaverna: () -> ()
local voltarAoPortao: (salvar: boolean) -> ()

local ALTURA_ESTOURO = { Hair = 5, Face = 4, Skin = 3, Shirt = 3, Pants = 1.4, Boots = 0.5, Cape = 3, Belt = 2.2, Tudo = 3 }

local function criarCustomizacao()
	taverna = Taverna.nova()
	telaCustomizar = Customizar.nova(gui, visualSalvo(), {
		podeUsar = podeUsarCustomizar,
		mudar = function(visual, categoria)
			vestir(taverna.heroi, visual)
			local cor = CatalogoAparencia.cor("HairColor", visual.HairColor)
			if categoria == "Skin" then
				cor = CatalogoAparencia.cor("Skin", visual.Skin)
			elseif categoria ~= "Hair" or not cor then
				cor = Color3.fromHex("E2A93B")
			end
			taverna:comemorar(cor, ALTURA_ESTOURO[categoria])
		end,
		abrir = function(categoria)
			foco = FOCOS[categoria]
			taverna:virarPara(foco.giro)
		end,
		pronto = function()
			voltarAoPortao(true)
		end,
		voltar = function()
			voltarAoPortao(false)
		end,
	})
end

-- As tábuas voam, viram uma porta e batem. Atrás dela o portão vira taverna; a porta se
-- abre, as velas acendem em sequência e o personagem se vira para a câmera.
irParaTaverna = function()
	if not podeUsarMenu() or not cenario then
		return
	end
	ocupado = true
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
	if not taverna then
		criarCustomizacao()
	end
	visualAtual = visualAtual or visualSalvo()

	-- Já deixa a taverna no mundo: as luzes levam um instante para aparecer
	taverna:prepararEntrada()
	taverna:mostrar(true)
	Blocos.soltar(customizar)
	animar(painel, "Position", UDim2.new(0.5, 0, 1, 260), 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	animar(avanco, "Value", 0.14, 1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	task.wait(0.15)
	montagemPorta.Value = 0
	aberturaPorta.Value = 0
	porta:mostrar(true)
	animar(montagemPorta, "Value", Porta.TEMPO_MONTAR, Porta.TEMPO_MONTAR, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	task.wait(Porta.TEMPO_MONTAR - 0.12)
	tremor = 1
	task.wait(0.25)

	-- Tela coberta: troca o cenário
	if devolvido then
		return
	end
	if taverna.heroi then
		taverna.heroi:Destroy()
		taverna.heroi = nil
	end
	local personagem = jogador.Character
	if personagem and taverna:colocarHeroi(personagem) then
		vestir(taverna.heroi, visualAtual)
	end
	entrada.Value = 0
	foco = FOCOS.Tudo
	distanciaAtual, alturaAtual = foco.distancia, foco.altura
	cenario:mostrar(false)
	trocarAmbiente(AMBIENTE_TAVERNA)
	lugar = "taverna"
	task.wait(0.25)

	animar(aberturaPorta, "Value", 1, 1.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	taverna:acender()
	animar(entrada, "Value", 1, 2.2, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
	task.wait(1.45)
	if devolvido then
		return
	end
	taverna:virarPara(foco.giro)
	taverna:comemorar(Color3.fromHex("FFAE42"), 0.4)
	task.wait(0.75)
	if devolvido then
		return
	end
	porta:mostrar(false)
	telaCustomizar:entrar(visualAtual)
	ocupado = false
	atualizarDica()
end

voltarAoPortao = function(salvar: boolean)
	if not podeUsarCustomizar() then
		return
	end
	ocupado = true
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
	if salvar then
		visualAtual = telaCustomizar.visual
		local evento = ReplicatedStorage:FindFirstChild("SalvarAparencia")
		if evento and evento:IsA("RemoteEvent") then
			evento:FireServer(visualAtual)
		end
	end
	cenario:mostrar(true) -- idem: dá tempo de as luzes aparecerem
	telaCustomizar:sair()
	taverna:virarPara(foco.giro)
	montagemPorta.Value = Porta.TEMPO_MONTAR
	aberturaPorta.Value = 1
	porta:mostrar(true)
	animar(entrada, "Value", 0, 1, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	task.wait(0.75)
	animar(aberturaPorta, "Value", 0, 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.wait(0.4)
	tremor = 1
	task.wait(0.25)
	if devolvido then
		return
	end

	-- Tela coberta: volta para o portão, já com o visual novo
	vestir(cenario.heroi, visualAtual)
	taverna:mostrar(false)
	trocarAmbiente(AMBIENTE_NOITE)
	lugar = "portao"
	avanco.Value = 0.14
	task.wait(0.25)
	animar(montagemPorta, "Value", 0, Porta.TEMPO_MONTAR, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	animar(avanco, "Value", 0, 1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	task.wait(0.5)
	animar(painel, "Position", UDim2.fromScale(0.5, 1), 0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	task.wait(0.45)
	if devolvido then
		return
	end
	porta:mostrar(false)
	ocupado = false
	atualizarDica()
end

-- Arrastar fora dos botões gira o personagem; no controle, o analógico direito
local arrastando: InputObject? = nil
local ultimoX = 0
local analogico = 0

local function ligarGiro()
	table.insert(conexoes, UserInputService.InputBegan:Connect(function(input, processado)
		if processado or not podeUsarCustomizar() then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			arrastando = input
			ultimoX = input.Position.X
		elseif input.KeyCode == Enum.KeyCode.ButtonB then
			voltarAoPortao(false)
		end
	end))
	table.insert(conexoes, UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			analogico = if math.abs(input.Position.X) > 0.2 then input.Position.X else 0
		elseif arrastando and (input == arrastando or input.UserInputType == Enum.UserInputType.MouseMovement) then
			if podeUsarCustomizar() then
				taverna:girar((input.Position.X - ultimoX) / camera.ViewportSize.Y * 7)
			end
			ultimoX = input.Position.X
		end
	end))
	table.insert(conexoes, UserInputService.InputEnded:Connect(function(input)
		if arrastando and (input == arrastando or input.UserInputType == Enum.UserInputType.MouseButton1) then
			arrastando = nil
		end
	end))
end

--------------------------------------------------------------------------------
-- ABERTURA
--------------------------------------------------------------------------------

-- As pastas das roupas às vezes chegam ao cliente bem antes das peças
local function vestido(personagem: Model): boolean
	local tronco = personagem:FindFirstChild("Torso")
	local roupas = tronco and tronco:FindFirstChild("Outfit")
	return roupas ~= nil and roupas:FindFirstChildWhichIsA("BasePart") ~= nil
end

-- Espera as roupas chegarem: o personagem está pronto quando para de ganhar peças
local function esperarPersonagem(): Model?
	local limite = os.clock() + ESPERA_HEROI
	local quantidade, estavelDesde = -1, os.clock()
	while os.clock() < limite do
		local personagem = jogador.Character
		if personagem and jogador:GetAttribute("Visual") and jogador:GetAttribute("Inventario") and vestido(personagem) and personagem:FindFirstChildOfClass("Humanoid") then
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
porta = Porta.nova()
local cenarioProntoEm = os.clock()
table.insert(conexoes, RunService.PreRender:Connect(function(dt)
	atualizarCamera(dt)
	if lugar == "taverna" then
		if analogico ~= 0 and podeUsarCustomizar() then
			taverna:girar(analogico * dt * 3.5)
		end
		taverna:atualizar(dt)
	else
		cenario:atualizar(dt)
	end
end))

local personagem = esperarPersonagem()
if personagem and not devolvido then
	cenario:colocarHeroi(personagem)
end
task.wait(math.max(0, ESPERA_LUZES - (os.clock() - cenarioProntoEm)))

table.insert(conexoes, jogar.botao.Activated:Connect(comecarJogo))
table.insert(conexoes, customizar.botao.Activated:Connect(irParaTaverna))
ligarGiro()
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

-- Monta a taverna enquanto o jogador olha o menu, para não travar no clique do CUSTOMIZE
task.wait(0.8)
if not saindo and not devolvido and not taverna then
	criarCustomizacao()
end
