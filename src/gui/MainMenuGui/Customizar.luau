--!strict
-- Tela da customização: abas de categoria, cartões com as peças em miniatura e cores.
-- Só cuida da interface. Quem mexe no personagem e na câmera é o MenuController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local Boneco = require(ReplicatedStorage:WaitForChild("Boneco")) :: any
local Aparencia = require(ReplicatedStorage:WaitForChild("CharacterAppearanceModule")) :: any
local Catalogo = require(ReplicatedStorage:WaitForChild("CatalogoAparencia")) :: any

local COR_PAINEL = Color3.fromHex("3A2618")
local COR_CARTAO = Color3.fromHex("24170F")
local COR_CARTAO_FOCO = Color3.fromHex("4A3120")
local COR_OURO = Color3.fromHex("E2A93B")
local CARTAO = Vector2.new(92, 104)
local FOLGA = 10
local AMOSTRA = 48 -- quadrado de cor
-- Altura máxima do painel: o que passar disso rola. Em pé sobra menos espaço embaixo do personagem
local ALTURA_DEITADO, ALTURA_EM_PE = 590, 388
local MINIATURAS_POR_QUADRO = 3 -- montadas aos poucos, para a troca de aba não engasgar

-- Como cada categoria aparece na miniatura. Boneco com o Torso na origem, de frente para -Z.
local MINIATURAS: { [string]: { olhar: Vector3, de: Vector3, membros: { string } } } = {
	Hair = { olhar = Vector3.new(0, 1.45, 0.1), de = Vector3.new(-1.6, 0.75, -3), membros = { "Head" } },
	Shirt = { olhar = Vector3.new(0, -0.1, 0), de = Vector3.new(-1.7, 0.6, -5.2), membros = { "Torso", "Left Arm", "Right Arm" } },
	Pants = { olhar = Vector3.new(0, -2, 0), de = Vector3.new(-1.5, 0.5, -3.7), membros = { "Left Leg", "Right Leg" } },
	Boots = { olhar = Vector3.new(0, -2.55, 0), de = Vector3.new(-1.8, 1, -2.6), membros = { "Left Leg", "Right Leg" } },
	Cape = { olhar = Vector3.new(0, -0.35, 0), de = Vector3.new(2.2, 0.7, 5.6), membros = { "Torso", "Left Arm", "Right Arm" } },
	Belt = { olhar = Vector3.new(0, -0.7, 0), de = Vector3.new(-1.2, 0.6, -3.3), membros = { "Torso" } },
}

type Acoes = {
	mudar: (visual: any, categoria: string) -> (),
	abrir: (categoria: string) -> (),
	pronto: () -> (),
	voltar: () -> (),
	podeUsar: () -> boolean,
}

local Customizar = {}
Customizar.__index = Customizar

function Customizar.nova(gui: ScreenGui, visual: any, acoes: Acoes)
	local self = setmetatable({}, Customizar) :: any
	self.visual = visual
	self.acoes = acoes
	self.abas = {}
	self.categoria = Catalogo.CATEGORIAS[1]
	self.retrato = false
	self.dentro = false

	local raiz = Instance.new("Frame")
	raiz.Name = "TelaCustomizar"
	raiz.Size = UDim2.fromScale(1, 1)
	raiz.BackgroundTransparency = 1
	raiz.Visible = false
	raiz.Parent = gui
	self.raiz = raiz

	-- Cada grupo tem um lugar na tela e sai pela beirada mais próxima
	self.grupos = {}
	local function grupo(nome: string, ancora: Vector2): Frame
		local f = Instance.new("Frame")
		f.Name = nome
		f.AnchorPoint = ancora
		f.BackgroundTransparency = 1
		f.Parent = raiz
		local escala = Instance.new("UIScale")
		escala.Parent = f
		self.grupos[nome] = { quadro = f, escala = escala, dentro = UDim2.new(), fora = UDim2.new() }
		return f
	end

	-- Placa pendurada
	local placa = grupo("Placa", Vector2.new(0.5, 0))
	placa.Size = UDim2.fromOffset(330, 96)
	for _, x in { 0.18, 0.82 } do
		local corrente = Blocos.quadro(placa, "Corrente", UDim2.new(x, -4, 0, -60), UDim2.fromOffset(8, 92), Color3.fromHex("2B2C38"))
		corrente.ZIndex = 0
	end
	Blocos.quadro(placa, "Contorno", UDim2.fromOffset(-5, 25), UDim2.new(1, 10, 1, -20), Blocos.ESCURO)
	Blocos.quadro(placa, "Lado", UDim2.fromOffset(0, 38), UDim2.new(1, 0, 1, -38), Blocos.MADEIRA.lado)
	local tabua = Blocos.quadro(placa, "Tabua", UDim2.fromOffset(0, 30), UDim2.new(1, 0, 1, -38), Blocos.MADEIRA.base)
	Blocos.relevo(tabua, 5)
	for _, p in { UDim2.fromOffset(10, 12), UDim2.new(1, -18, 0, 12), UDim2.new(0, 10, 1, -20), UDim2.new(1, -18, 1, -20) } do
		Blocos.quadro(tabua, "Prego", p, UDim2.fromOffset(8, 8), COR_OURO)
	end
	Blocos.texto(tabua, "Titulo", "CUSTOMIZE", 30)

	-- Abas
	local abas = grupo("Abas", Vector2.new(0, 0.5))
	self.gradeAbas = Instance.new("UIGridLayout")
	self.gradeAbas.SortOrder = Enum.SortOrder.LayoutOrder
	self.gradeAbas.Parent = abas
	for ordem, categoria in Catalogo.CATEGORIAS do
		local celula = Instance.new("Frame")
		celula.Name = categoria.id
		celula.BackgroundTransparency = 1
		celula.LayoutOrder = ordem
		celula.Parent = abas
		local aba = Blocos.botao(celula, "Aba", 176, 42, 7, Blocos.PEDRA, acoes.podeUsar)
		Blocos.texto(aba.face, "Texto", categoria.nome, 18)
		aba.botao.Activated:Connect(function()
			if acoes.podeUsar() then
				self:abrir(categoria)
			end
		end)
		self.abas[categoria.id] = aba
	end

	-- Painel das peças
	local painel = grupo("Painel", Vector2.new(1, 0.5))
	self.painel = painel
	Blocos.quadro(painel, "Contorno", UDim2.fromOffset(-5, -5), UDim2.new(1, 10, 1, 18), Blocos.ESCURO)
	Blocos.quadro(painel, "Lado", UDim2.fromOffset(0, 8), UDim2.fromScale(1, 1), Blocos.MADEIRA.lado)
	local fundo = Blocos.quadro(painel, "Fundo", UDim2.new(), UDim2.fromScale(1, 1), COR_PAINEL)
	Blocos.relevo(fundo, 5)
	self.fundo = fundo

	-- Ações
	local botoes = grupo("Acoes", Vector2.new(0.5, 1))
	botoes.Size = UDim2.fromOffset(520, 104)
	local voltar = Blocos.botao(botoes, "Voltar", 130, 38, 7, Blocos.PEDRA, acoes.podeUsar)
	voltar.botao.Position = UDim2.fromOffset(0, 16)
	Blocos.texto(voltar.face, "Texto", "VOLTAR", 17)
	local pronto = Blocos.botao(botoes, "Pronto", 200, 54, 9, Blocos.BRASA, acoes.podeUsar)
	pronto.botao.Position = UDim2.fromOffset(160, 4)
	Blocos.texto(pronto.face, "Texto", "PRONTO", 28)
	local sortear = Blocos.botao(botoes, "Sortear", 130, 38, 7, Blocos.PEDRA, acoes.podeUsar)
	sortear.botao.Position = UDim2.fromOffset(390, 16)
	Blocos.texto(sortear.face, "Texto", "SORTEAR", 17)
	self.dica = Blocos.texto(botoes, "Dica", "", 14)
	self.dica.Position = UDim2.fromOffset(0, 80)
	self.dica.Size = UDim2.new(1, 0, 0, 20)
	self.dica.TextTransparency = 0.2

	voltar.botao.Activated:Connect(function()
		if acoes.podeUsar() then
			acoes.voltar()
		end
	end)
	pronto.botao.Activated:Connect(function()
		if acoes.podeUsar() then
			acoes.pronto()
		end
	end)
	sortear.botao.Activated:Connect(function()
		if acoes.podeUsar() then
			self.visual = Catalogo.sortear()
			self:_preencher()
			acoes.mudar(self.visual, "Tudo")
		end
	end)
	self.botoes = { voltar, pronto, sortear }
	return self
end

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------

function Customizar:_miniatura(pai: Frame, categoria: any, id: string)
	local corPele = Catalogo.cor("Skin", self.visual.Skin)

	if id == Catalogo.NENHUM and categoria.id ~= "Hair" then
		for _, giro in { 45, -45 } do
			local traco = Blocos.quadro(pai, "Traco", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(46, 8), Color3.fromHex("7A5B40"))
			traco.AnchorPoint = Vector2.new(0.5, 0.5)
			traco.Rotation = giro
		end
		return
	end

	if categoria.id == "Face" then
		-- ViewportFrame não desenha SurfaceGui: mostra o rosto como interface comum
		local item = ReplicatedStorage.CustomizationAssets.Faces:FindFirstChild(id)
		local superficie = item and item:FindFirstChildWhichIsA("SurfaceGui", true)
		if superficie then
			local pele = Blocos.quadro(pai, "Pele", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(250, 250), corPele)
			pele.AnchorPoint = Vector2.new(0.5, 0.5)
			local escala = Instance.new("UIScale")
			escala.Scale = 64 / 250
			escala.Parent = pele
			local copia = superficie:Clone()
			Aparencia.TintFace(copia, corPele)
			for _, filho in copia:GetChildren() do
				if filho:IsA("GuiObject") then
					filho.Parent = pele
				end
			end
			copia:Destroy()
		end
		return
	end

	local receita = MINIATURAS[categoria.id]
	local vitrine = Instance.new("ViewportFrame")
	vitrine.Name = "Vitrine"
	vitrine.Size = UDim2.fromScale(1, 1)
	vitrine.BackgroundTransparency = 1
	vitrine.Ambient = Color3.fromRGB(185, 175, 168)
	vitrine.LightColor = Color3.fromRGB(255, 236, 210)
	vitrine.LightDirection = -receita.de + Vector3.new(-1.5, -3, 0)
	local olho = Instance.new("Camera")
	olho.FieldOfView = 36
	olho.CFrame = CFrame.lookAt(receita.olhar + receita.de, receita.olhar)
	olho.Parent = vitrine
	vitrine.CurrentCamera = olho

	local boneco = Boneco.novo(receita.membros)
	-- Só a peça do cartão, sobre a pele (a capa e o cinto ficam sobre a camisa escolhida)
	local visual = Catalogo.paraAparencia(self.visual)
	local roupa: { [string]: any } = { SkinColor = visual.SkinColor }
	local escolhido = table.clone(self.visual)
	escolhido[categoria.id] = id
	if categoria.id == "Cape" then
		escolhido.Belt = Catalogo.NENHUM
	elseif categoria.id == "Belt" then
		escolhido.Cape = Catalogo.NENHUM
	end
	local aparencia = Catalogo.paraAparencia(escolhido)
	if categoria.id == "Cape" or categoria.id == "Belt" then
		roupa.Shirt = aparencia.Shirt
		roupa.Accessories = aparencia.Accessories
	else
		roupa[categoria.id] = aparencia[categoria.id]
	end
	if categoria.id == "Hair" then
		roupa.HairColor = aparencia.HairColor
	elseif categoria.id == "Boots" then
		roupa.Pants = aparencia.Pants
	end
	Aparencia.ApplyAppearance(boneco, roupa, { clearUnspecified = true })
	boneco.Parent = vitrine
	vitrine.Parent = pai
end

type Marcador = { id: string, chave: string, borda: Frame }

function Customizar:_marcar()
	for _, marcador: Marcador in self.marcadores do
		marcador.borda.BackgroundColor3 = if self.visual[marcador.chave] == marcador.id then COR_OURO else Blocos.ESCURO
	end
end

function Customizar:_escolher(chave: string, id: string)
	if not self.acoes.podeUsar() or self.visual[chave] == id then
		return
	end
	self.visual = table.clone(self.visual)
	self.visual[chave] = id
	if chave == "HairColor" then
		self:_preencher() -- os penteados mudam de cor nas miniaturas
	else
		self:_marcar()
	end
	self.acoes.mudar(self.visual, self.categoria.id)
end

function Customizar:_cartao(pai: Instance, chave: string, id: string, tamanho: Vector2, ordem: number): Frame
	local botao = Instance.new("TextButton")
	botao.Name = id
	botao.Size = UDim2.fromOffset(tamanho.X, tamanho.Y)
	botao.LayoutOrder = ordem
	botao.Text = ""
	botao.AutoButtonColor = false
	botao.BackgroundColor3 = Blocos.ESCURO
	botao.BorderSizePixel = 0
	Blocos.semMoldura(botao)
	botao.Parent = pai
	local borda = Blocos.quadro(botao, "Borda", UDim2.new(), UDim2.fromScale(1, 1), Blocos.ESCURO)
	local miolo = Blocos.quadro(botao, "Miolo", UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -8), COR_CARTAO)
	miolo.ClipsDescendants = true
	table.insert(self.marcadores, { id = id, chave = chave, borda = borda })

	local function focar(emFoco: boolean)
		TweenService:Create(miolo, TweenInfo.new(0.1), { BackgroundColor3 = if emFoco then COR_CARTAO_FOCO else COR_CARTAO }):Play()
		borda.Position = UDim2.fromOffset(if emFoco then -2 else 0, if emFoco then -2 else 0)
		borda.Size = UDim2.new(1, if emFoco then 4 else 0, 1, if emFoco then 4 else 0)
	end
	botao.MouseEnter:Connect(function()
		focar(true)
	end)
	botao.MouseLeave:Connect(function()
		focar(false)
	end)
	botao.SelectionGained:Connect(function()
		focar(true)
	end)
	botao.SelectionLost:Connect(function()
		focar(false)
	end)
	botao.Activated:Connect(function()
		self:_escolher(chave, id)
	end)
	return miolo
end

local function grade(pai: Instance, nome: string, y: number, altura: number, celula: Vector2, folga: number): Frame
	local f = Instance.new("Frame")
	f.Name = nome
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromOffset(14, y)
	f.Size = UDim2.new(1, -28, 0, altura)
	f.Parent = pai
	local arranjo = Instance.new("UIGridLayout")
	arranjo.CellSize = UDim2.fromOffset(celula.X, celula.Y)
	arranjo.CellPadding = UDim2.fromOffset(folga, folga)
	arranjo.SortOrder = Enum.SortOrder.LayoutOrder
	arranjo.HorizontalAlignment = Enum.HorizontalAlignment.Center
	arranjo.Parent = f
	return f
end

-- Moldura que rola quando as peças não cabem na altura dada
local function rolagem(pai: Instance, y: number, util: number, altura: number, visivel: number): ScrollingFrame
	local f = Instance.new("ScrollingFrame")
	f.Name = "Rolagem"
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	-- Uma folga em volta para a borda do cartão em foco, e a barra na margem do painel
	f.Position = UDim2.fromOffset(0, y - 3)
	f.Size = UDim2.fromOffset(util + 28 - 3, visivel + 6)
	f.CanvasSize = UDim2.fromOffset(0, altura + 6)
	f.ScrollingDirection = Enum.ScrollingDirection.Y
	f.ScrollBarThickness = if altura > visivel then 8 else 0
	f.ScrollBarImageColor3 = COR_OURO
	f.ScrollBarImageTransparency = 0
	f.ScrollingEnabled = altura > visivel
	for _, ponta in { "TopImage", "MidImage", "BottomImage" } do
		(f :: any)[ponta] = "rbxasset://textures/ui/Scroll/scroll-middle.png" -- pontas retas
	end
	f.Parent = pai
	return f
end

-- Monta o painel da categoria aberta e ajusta a altura dele ao conteúdo
function Customizar:_preencher()
	local antigo = self.fundo:FindFirstChild("Conteudo")
	local rolado: number? = nil -- a mesma aba remontada continua onde estava
	if antigo then
		local lista = antigo:FindFirstChild("Rolagem")
		if lista and antigo:GetAttribute("Categoria") == self.categoria.id then
			rolado = (lista :: ScrollingFrame).CanvasPosition.Y
		end
		antigo:Destroy()
	end
	self.marcadores = {} :: { Marcador }
	local categoria = self.categoria
	local largura = if self.retrato then 640 else 324
	local util = largura - 28

	local conteudo = Instance.new("Frame")
	conteudo.Name = "Conteudo"
	conteudo:SetAttribute("Categoria", categoria.id)
	conteudo.BackgroundTransparency = 1
	conteudo.Size = UDim2.fromScale(1, 1)
	conteudo.Parent = self.fundo

	local titulo = Blocos.texto(conteudo, "Titulo", categoria.nome, 22)
	titulo.TextColor3 = COR_OURO
	titulo.Position = UDim2.fromOffset(0, 14)
	titulo.Size = UDim2.new(1, 0, 0, 24)
	local y = 50

	if categoria.opcoes then
		local colunas = math.floor((util + FOLGA) / (CARTAO.X + FOLGA))
		local linhas = math.ceil(#categoria.opcoes / colunas)
		local altura = linhas * (CARTAO.Y + FOLGA) - FOLGA
		-- As cores ficam sempre à vista, embaixo da lista
		local embaixo = 20
		if categoria.cores then
			local porLinha = math.min(math.floor((util + 12) / (AMOSTRA + 12)), #categoria.cores)
			embaixo += 26 + 16 + math.ceil(#categoria.cores / porLinha) * (AMOSTRA + 12) - 12
		end
		local visivel = math.min(altura, (if self.retrato then ALTURA_EM_PE else ALTURA_DEITADO) - y - embaixo)
		local lista = rolagem(conteudo, y, util, altura, visivel)
		local pecas = grade(lista, "Pecas", 3, altura, CARTAO, FOLGA)
		pecas.Size = UDim2.fromOffset(util, altura)
		local areas: { { area: Frame, id: string } } = {}
		local escolhida = 1
		for ordem, opcao in categoria.opcoes do
			local miolo = self:_cartao(pecas, categoria.id, opcao.id, CARTAO, ordem)
			local area = Instance.new("Frame")
			area.BackgroundTransparency = 1
			area.Size = UDim2.new(1, 0, 1, -20)
			area.Parent = miolo
			table.insert(areas, { area = area, id = opcao.id })
			if self.visual[categoria.id] == opcao.id then
				escolhida = ordem
			end
			local nome = Blocos.texto(miolo, "Nome", opcao.nome, 11)
			nome.Position = UDim2.new(0, 0, 1, -20)
			nome.Size = UDim2.new(1, 0, 0, 16)
		end
		-- Abre com a peça em uso à vista
		local linha = math.floor((escolhida - 1) / colunas) * (CARTAO.Y + FOLGA)
		local inicio = rolado or math.max(0, linha - (visivel - CARTAO.Y) / 2)
		lista.CanvasPosition = Vector2.new(0, math.clamp(inicio, 0, math.max(0, altura - visivel)))
		-- Primeiro as miniaturas mais perto do que está à vista
		local meio = lista.CanvasPosition.Y + visivel / 2
		local distancia: { [Frame]: number } = {}
		for ordem, item in areas do
			distancia[item.area] = math.abs(math.floor((ordem - 1) / colunas) * (CARTAO.Y + FOLGA) + CARTAO.Y / 2 - meio) + ordem / 100
		end
		table.sort(areas, function(p, q)
			return distancia[p.area] < distancia[q.area]
		end)
		task.spawn(function()
			for i, item in areas do
				if not conteudo.Parent then
					return -- trocou de aba no meio
				end
				self:_miniatura(item.area, categoria, item.id)
				if i % MINIATURAS_POR_QUADRO == 0 then
					task.wait()
				end
			end
		end)
		y += visivel + 16
	end

	if categoria.cores and categoria.corId then
		-- Categoria só de cores (pele) usa quadrados grandes
		local lado = if categoria.opcoes then AMOSTRA else 92
		local folga = if categoria.opcoes then 12 else FOLGA
		local colunas = math.min(math.floor((util + folga) / (lado + folga)), #categoria.cores)
		local linhas = math.ceil(#categoria.cores / colunas)
		local altura = linhas * (lado + folga) - folga
		if categoria.opcoes then
			local rotulo = Blocos.texto(conteudo, "RotuloCor", "COR", 16)
			rotulo.TextColor3 = COR_OURO
			rotulo.Position = UDim2.fromOffset(0, y - 2)
			rotulo.Size = UDim2.new(1, 0, 0, 18)
			y += 26
		end
		local amostras = grade(conteudo, "Cores", y, altura, Vector2.one * lado, folga)
		for ordem, amostra in categoria.cores do
			local miolo = self:_cartao(amostras, categoria.corId, amostra.id, Vector2.one * lado, ordem)
			if amostra.cor then
				local cor = Blocos.quadro(miolo, "Cor", UDim2.fromOffset(2, 2), UDim2.new(1, -4, 1, -4), amostra.cor)
				Blocos.relevo(cor, if categoria.opcoes then 4 else 7)
			else
				-- "Original": a cor de fábrica de cada penteado
				for i, hex in { "563A26", "D6A844", "B84D24", "D6DCE6" } do
					Blocos.quadro(miolo, "Cor", UDim2.fromScale((i - 1) % 2 * 0.5, math.floor((i - 1) / 2) * 0.5), UDim2.fromScale(0.5, 0.5), Color3.fromHex(hex))
				end
			end
		end
		y += altura + 16
	end

	self.painel.Size = UDim2.fromOffset(largura, y + 4)
	self:_marcar()
end

function Customizar:abrir(categoria: any)
	self.categoria = categoria
	for id, aba in self.abas do
		Blocos.pintar(aba, if id == categoria.id then Blocos.BRASA else Blocos.PEDRA)
	end
	self:_preencher()
	self.acoes.abrir(categoria.id)
end

--------------------------------------------------------------------------------
-- LUGAR NA TELA
--------------------------------------------------------------------------------

-- Deitado: abas à esquerda e peças à direita. Em pé: tudo embaixo do personagem.
function Customizar:organizar(tela: Vector2)
	if tela == self.tela then
		return
	end
	self.tela = tela
	local retrato = tela.X < tela.Y * 1.15
	local escala = if retrato
		then math.clamp(math.min(tela.X / 680, tela.Y / 1050), 0.3, 2)
		else math.clamp(math.min(tela.Y / 720, tela.X / 1080), 0.4, 2)
	local g = self.grupos
	for _, grupo in g do
		grupo.escala.Scale = escala
	end
	local function lugar(nome: string, dentro: UDim2, fora: UDim2)
		g[nome].dentro = dentro
		g[nome].fora = fora
		g[nome].quadro.Position = if self.dentro then dentro else fora
	end

	local ladrilho = UDim2.fromOffset(176, 60)
	self.gradeAbas.CellSize = ladrilho
	self.gradeAbas.CellPadding = UDim2.new()
	lugar("Placa", UDim2.new(0.5, 0, 0, if retrato then 40 * escala else 0), UDim2.new(0.5, 0, 0, -180 * escala))
	lugar("Acoes", UDim2.new(0.5, 0, 1, -8 * escala), UDim2.new(0.5, 0, 1, 140 * escala))
	if retrato then
		-- 4 abas por linha, encolhidas para caber em 640
		self.gradeAbas.CellSize = UDim2.fromOffset(160, 60)
		g.Abas.quadro.Size = UDim2.fromOffset(640, 120)
		g.Abas.quadro.AnchorPoint = Vector2.new(0.5, 1)
		self.painel.AnchorPoint = Vector2.new(0.5, 0)
		lugar("Abas", UDim2.new(0.5, 0, 1, -516 * escala), UDim2.new(-0.6, 0, 1, -516 * escala))
		lugar("Painel", UDim2.new(0.5, 0, 1, -502 * escala), UDim2.new(1.6, 0, 1, -502 * escala))
	else
		g.Abas.quadro.Size = UDim2.fromOffset(176, 480)
		g.Abas.quadro.AnchorPoint = Vector2.new(0, 0.5)
		self.painel.AnchorPoint = Vector2.new(1, 0.5)
		lugar("Abas", UDim2.new(0, 44 * escala, 0.5, 0), UDim2.new(0, -240 * escala, 0.5, 0))
		lugar("Painel", UDim2.new(1, -40 * escala, 0.5, 0), UDim2.new(1, 380 * escala, 0.5, 0))
	end
	for _, aba in self.abas do
		local largura = if retrato then 148 else 176
		aba.botao.Size = UDim2.fromOffset(largura, 49)
		aba.face.Size = UDim2.fromOffset(largura, 42)
		aba.lado.Size = UDim2.fromOffset(largura, 42)
	end
	if retrato ~= self.retrato then
		self.retrato = retrato
		if self.dentro then
			self:_preencher()
		end
	end
end

function Customizar:_mover(dentro: boolean, info: TweenInfo)
	self.dentro = dentro
	for _, grupo in self.grupos do
		TweenService:Create(grupo.quadro, info, { Position = if dentro then grupo.dentro else grupo.fora }):Play()
	end
end

function Customizar:entrar(visual: any)
	self.visual = visual
	self.raiz.Visible = true
	self:abrir(Catalogo.CATEGORIAS[1])
	self:_mover(true, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
end

function Customizar:sair()
	for _, botao in self.botoes do
		Blocos.soltar(botao)
	end
	self:_mover(false, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In))
	task.delay(0.4, function()
		if not self.dentro then
			self.raiz.Visible = false
		end
	end)
end

function Customizar:primeiraAba(): GuiObject
	return self.abas[self.categoria.id].botao
end

return Customizar
