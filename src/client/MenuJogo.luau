--!strict
-- MenuJogo: o menu de dentro do jogo, em tela cheia. À esquerda, sempre à vista, o
-- personagem com o equipamento, o nome e o nível; à direita a aba aberta. Os números vêm dos
-- Attributes do Player, publicados pelo StatusService, e se atualizam sozinhos. O inventário fica no TelaInventario, os
-- atributos no TelaAtributos, as magias no TelaMagias, as guildas no TelaGuilda, as configurações no TelaConfig e o desenho das peças no EstiloMenu. Aba nova = acrescentar em ABAS.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local RPGConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RPGConfig")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local Retrato = require(script.Parent:WaitForChild("Retrato")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any
local TelaAtributos = require(script.Parent:WaitForChild("TelaAtributos")) :: any
local TelaConfig = require(script.Parent:WaitForChild("TelaConfig")) :: any
local TelaGuilda = require(script.Parent:WaitForChild("TelaGuilda")) :: any
local TelaMagias = require(script.Parent:WaitForChild("TelaMagias")) :: any
local TelaInventario = require(script.Parent:WaitForChild("TelaInventario")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any

local LARGURA, ALTURA = 1280, 720 -- a tela inteira, antes da escala
local MARGEM = 56
local TOPO = 104 -- onde começa o conteúdo, abaixo das abas
local COLUNA = 400 -- a do personagem
local VAO = 46 -- entre o personagem e a aba
local LARGURA_ABA = LARGURA - MARGEM * 2 - COLUNA - VAO
local ALTURA_ABA = 540
local CASA, PASSO = 80, 126 -- espaços de equipamento
local LARGURA_TODA = LARGURA - MARGEM * 2 -- aba sem o personagem ao lado
local AJUDA = "Clique: ver item     Dois cliques: equipar     Arrastar: mover"

local ENTRAR = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SAIR = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local OPACO = 0.14 -- transparência do fundo: o jogo continua e dá para ver o vulto dele
local DENTRO = UDim2.fromScale(0.5, 0.5)
local FORA = UDim2.new(0.5, 0, 0.5, 14)

local jogador = Players.LocalPlayer
local quadro = Blocos.quadro
local escrever, barra = EstiloMenu.escrever, EstiloMenu.barra

local MenuJogo = {}

type Aba = { id: string, nome: string, montar: (pagina: Frame) -> (), ajuda: string?, larga: boolean?, aoAbrir: (() -> ())? }

local aberto = false
local tela: any = nil -- montada na primeira vez que abre
local conexoes: { RBXScriptConnection } = {} -- só enquanto está aberto

-- Quem mostra cada número: o Attribute mudou, a função roda de novo
local leitores: { { nomes: { string }, mostrar: () -> () } } = {}

local padroes: { [string]: number } = {}
for _, status in RPGConfig.Stats do
	padroes[status.Name] = status.Default
	padroes["Max" .. status.Name] = status.Default
end

local function valor(nome: string): number
	local atual = jogador:GetAttribute(nome)
	return if type(atual) == "number" then atual else padroes[nome]
end

local function acompanhar(nomes: { string }, mostrar: () -> ())
	table.insert(leitores, { nomes = nomes, mostrar = mostrar })
end

--------------------------------------------------------------------------------
-- ABAS
--------------------------------------------------------------------------------

-- Uma linha da ficha: nome à esquerda e número à direita, com um fio embaixo
local function linhaDaFicha(pai: Instance, nome: string, y: number, altura: number, recuo: number, largura: number): TextLabel
	escrever(pai, "Nome", nome, 22, UDim2.fromOffset(recuo, y), UDim2.fromOffset(largura - recuo, altura))
	local numero = escrever(pai, "Valor", "", 24, UDim2.fromOffset(0, y), UDim2.fromOffset(largura - 8, altura), Enum.TextXAlignment.Right)
	local fio = EstiloMenu.fio(pai, UDim2.fromOffset(0, y + altura), UDim.new(0, largura))
	fio.BackgroundTransparency = 0.82
	return numero
end

local function montarStatus(pagina: Frame)
	local FOLGA = 50
	local largura = (LARGURA_ABA - FOLGA) / 2

	EstiloMenu.titulo(pagina, "Progresso", UDim2.new(), largura)
	local nivel = linhaDaFicha(pagina, "Nível", 38, 40, 8, largura)
	local exp = linhaDaFicha(pagina, "Experiência", 79, 40, 8, largura)
	local falta = linhaDaFicha(pagina, "Falta para subir", 120, 40, 8, largura)
	local encherExp = barra(pagina, "EXP", UDim2.fromOffset(8, 174), UDim2.fromOffset(largura - 16, 6), EstiloMenu.OURO)
	acompanhar({ "LVL", "EXP" }, function()
		local lvl, atual = math.floor(valor("LVL")), math.floor(valor("EXP"))
		local meta = RPGConfig.ExpParaSubir(lvl)
		nivel.Text = tostring(lvl)
		if lvl >= RPGConfig.NivelMaximo then
			exp.Text, falta.Text = "Nível máximo", "–"
			encherExp(1)
			return
		end
		exp.Text = `{atual} / {meta}`
		falta.Text = tostring(math.max(meta - atual, 0))
		encherExp(atual / meta)
	end)

	local y = 214
	EstiloMenu.titulo(pagina, "Vitais", UDim2.fromOffset(0, y), largura)
	y += 42
	for _, status in RPGConfig.Stats do
		if status.Kind == "Vital" then
			escrever(pagina, "Nome", status.Nome, 22, UDim2.fromOffset(8, y), UDim2.fromOffset(largura - 16, 30))
			local numero = escrever(pagina, "Valor", "", 22, UDim2.fromOffset(8, y), UDim2.fromOffset(largura - 16, 30), Enum.TextXAlignment.Right)
			local encher = barra(pagina, status.Name, UDim2.fromOffset(8, y + 36), UDim2.fromOffset(largura - 16, 12), EstiloMenu.VITAIS[status.Name] or EstiloMenu.OURO)
			local maximo = "Max" .. status.Name
			acompanhar({ status.Name, maximo }, function()
				local atual, total = valor(status.Name), valor(maximo)
				encher(atual / math.max(total, 1))
				-- Para cima: com um fio de vida mostra 1, não 0
				numero.Text = `{math.ceil(atual)} / {math.ceil(total)}`
			end)
			y += 68
		end
	end

	local direita = quadro(pagina, "Atributos", UDim2.fromOffset(largura + FOLGA, 0), UDim2.fromOffset(largura, ALTURA_ABA), EstiloMenu.FUNDO)
	direita.BackgroundTransparency = 1
	TelaAtributos.montar(direita, largura, acompanhar, function()
		return aberto
	end)
end

local function montarInventario(pagina: Frame)
	TelaInventario.montarMochila(pagina, LARGURA_ABA, ALTURA_ABA, function()
		return aberto
	end)
	-- Distribuir pontos muda o que dá para equipar e o dano que aparece no item
	acompanhar({ "Pontos" }, TelaInventario.atualizar)
end

local function montarMagias(pagina: Frame)
	TelaMagias.montar(pagina, LARGURA_TODA, ALTURA_ABA)
	acompanhar({ "INT", "Pontos", "Inventario" }, TelaMagias.atualizar)
end

local function montarGuilda(pagina: Frame)
	TelaGuilda.montar(pagina, LARGURA_TODA, ALTURA_ABA)
end

local function montarConfig(pagina: Frame)
	TelaConfig.montar(pagina, LARGURA_TODA, ALTURA_ABA)
end

local ABAS: { Aba } = {
	{ id = "Inventario", nome = "Inventário", montar = montarInventario, ajuda = AJUDA },
	{ id = "Status", nome = "Status", montar = montarStatus },
	{ id = "Magias", nome = "Magias", montar = montarMagias, larga = true, aoAbrir = TelaMagias.abrir, ajuda = "Aperte de 1 a 9, ou clique em uma casa, para equipar" },
	{ id = "Guilda", nome = "Guilda", montar = montarGuilda, larga = true, aoAbrir = TelaGuilda.abrir },
	{ id = "Config", nome = "Configurações", montar = montarConfig, larga = true, ajuda = "As mudanças valem na hora e ficam salvas" },
}

--------------------------------------------------------------------------------
-- TELA
--------------------------------------------------------------------------------

local function montarPersonagem(corpo: Frame): (Frame, any)
	local coluna = quadro(corpo, "Personagem", UDim2.fromOffset(MARGEM, TOPO), UDim2.fromOffset(COLUNA, ALTURA_ABA), EstiloMenu.FUNDO)
	coluna.BackgroundTransparency = 1
	EstiloMenu.titulo(coluna, "Equipamento", UDim2.new(), COLUNA)

	-- Um losango apagado atrás do personagem, o mesmo do nível no HUD
	local vulto = EstiloMenu.losango(coluna, "Vulto", UDim2.fromOffset(COLUNA / 2, 236), 206, EstiloMenu.OURO)
	vulto.BackgroundTransparency = 0.95
	EstiloMenu.contorno(vulto, EstiloMenu.OURO, 1).Transparency = 0.7

	-- O retrato passa por trás das casas: a arma e o escudo não são cortados
	local palco = quadro(coluna, "Palco", UDim2.fromOffset(0, 44), UDim2.fromOffset(COLUNA, 386), EstiloMenu.FUNDO)
	palco.BackgroundTransparency = 1
	local retrato = Retrato.novo(palco)
	TelaInventario.montarEquipamento(coluna, COLUNA, 46, CASA, PASSO)

	EstiloMenu.linha(coluna, UDim2.fromOffset(0, 446), COLUNA, true)
	EstiloMenu.losango(coluna, "Marca", UDim2.fromOffset(COLUNA / 2, 446), 7, EstiloMenu.OURO)
	local nome = escrever(coluna, "Nome", jogador.DisplayName, 30, UDim2.fromOffset(0, 460), UDim2.fromOffset(COLUNA, 32), Enum.TextXAlignment.Center)
	nome.TextTruncate = Enum.TextTruncate.AtEnd
	local nivel = escrever(coluna, "Nivel", "", 20, UDim2.fromOffset(0, 494), UDim2.fromOffset(COLUNA, 22), Enum.TextXAlignment.Center)
	nivel.TextColor3 = EstiloMenu.APAGADO
	acompanhar({ "LVL" }, function()
		nivel.Text = `Nível {math.floor(valor("LVL"))}`
	end)
	return coluna, retrato
end

local function abrirAba(id: string)
	tela.aba = id
	TelaConfig.fechar()
	TelaGuilda.fechar()
	TelaMagias.fechar()
	for _, aba in ABAS do
		local escolhida = aba.id == id
		if escolhida then
			tela.personagem.Visible = not aba.larga
			tela.ajuda.Text = aba.ajuda or ""
			if aba.aoAbrir then
				aba.aoAbrir()
			end
		end
		tela.paginas[aba.id].Visible = escolhida
		tela.abas[aba.id].botao.TextColor3 = if escolhida then EstiloMenu.LUZ else EstiloMenu.APAGADO
		tela.abas[aba.id].marca.Visible = escolhida
		tela.abas[aba.id].ponta.Visible = escolhida
	end
end

-- Só o texto; a aba aberta tem um fio claro e um losango embaixo
local function montarAba(corpo: Frame, aba: Aba, x: number): number
	local largura = 36 + utf8.len(aba.nome) :: number * 15
	local botao = Instance.new("TextButton")
	botao.Name = "Aba" .. aba.id
	botao.Position = UDim2.fromOffset(x, 30)
	botao.Size = UDim2.fromOffset(largura, 46)
	botao.BackgroundTransparency = 1
	botao.AutoButtonColor = false
	botao.FontFace = EstiloMenu.LETRA
	botao.TextSize = 34
	botao.Text = aba.nome
	Blocos.semMoldura(botao)
	botao.Parent = corpo
	local marca = quadro(botao, "Marca", UDim2.new(0, 0, 1, -1), UDim2.new(1, 0, 0, 2), EstiloMenu.LUZ)
	EstiloMenu.degrade(marca, 0, { 1, 0, 1 })
	-- Irmão da marca, e não filho: o degradê dela o apagaria
	local ponta = EstiloMenu.losango(botao, "Ponta", UDim2.new(0.5, 0, 1, 0), 9, EstiloMenu.LUZ)

	local function focar(emFoco: boolean)
		if tela.aba ~= aba.id then
			botao.TextColor3 = if emFoco then EstiloMenu.TEXTO else EstiloMenu.APAGADO
		end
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
		if aberto then
			abrirAba(aba.id)
		end
	end)
	tela.abas[aba.id] = { botao = botao, marca = marca, ponta = ponta }
	return largura
end

local function montar()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MenuJogoGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 10
	gui.Enabled = false

	local sombra = quadro(gui, "Sombra", UDim2.new(), UDim2.fromScale(1, 1), EstiloMenu.FUNDO)
	sombra.BackgroundTransparency = 1
	sombra.Active = true -- clicar no menu não passa para o jogo

	local corpo = Instance.new("Frame")
	corpo.Name = "Corpo"
	corpo.AnchorPoint = Vector2.new(0.5, 0.5)
	corpo.Position = FORA
	corpo.Size = UDim2.fromOffset(LARGURA, ALTURA)
	corpo.BackgroundTransparency = 1
	corpo.Parent = gui
	local escala = Instance.new("UIScale")
	escala.Parent = corpo

	tela = { gui = gui, sombra = sombra, corpo = corpo, abas = {}, paginas = {}, aba = "" }

	local x = MARGEM - 18 -- o texto da primeira aba alinha com a coluna
	for _, aba in ABAS do
		x += montarAba(corpo, aba, x) + 12
	end
	-- Pontos para gastar: um número claro ao lado do nome da aba
	local novos = escrever(tela.abas.Status.botao, "Pontos", "", 20, UDim2.new(1, -16, 0, 0), UDim2.fromOffset(30, 22))
	novos.TextColor3 = EstiloMenu.LUZ
	acompanhar({ "Pontos" }, function()
		local pontos = jogador:GetAttribute("Pontos")
		novos.Text = if type(pontos) == "number" and pontos > 0 then tostring(pontos) else ""
	end)
	EstiloMenu.linha(corpo, UDim2.fromOffset(MARGEM, 76), LARGURA - MARGEM * 2)

	tela.personagem, tela.retrato = montarPersonagem(corpo)
	for _, aba in ABAS do
		local x = if aba.larga then MARGEM else MARGEM + COLUNA + VAO
		local largura = if aba.larga then LARGURA_TODA else LARGURA_ABA
		local pagina = quadro(corpo, aba.id, UDim2.fromOffset(x, TOPO), UDim2.fromOffset(largura, ALTURA_ABA), EstiloMenu.FUNDO)
		pagina.BackgroundTransparency = 1
		tela.paginas[aba.id] = pagina
		aba.montar(pagina)
	end

	EstiloMenu.linha(corpo, UDim2.fromOffset(MARGEM, 662), LARGURA - MARGEM * 2)
	local ajuda = escrever(corpo, "Ajuda", "", 19, UDim2.fromOffset(MARGEM, 670), UDim2.fromOffset(700, 32))
	ajuda.TextColor3 = EstiloMenu.APAGADO
	tela.ajuda = ajuda
	local fechar = EstiloMenu.botao(corpo, "Fechar", "", UDim2.fromOffset(LARGURA - MARGEM - 230, 670), UDim2.fromOffset(230, 32))
	fechar.TextSize = 20
	Ajustes.acompanhar(function()
		local semTecla = Ajustes.tecla("Menu") == ""
		fechar.Text = if semTecla then "Fechar" else `{Teclas.nome("Menu")}  Fechar`
	end)
	fechar.Modal = true -- solta o mouse em primeira pessoa
	fechar.Activated:Connect(function()
		MenuJogo.fechar()
	end)

	local function ajustar()
		local area = gui.AbsoluteSize
		escala.Scale = math.clamp(math.min(area.Y / ALTURA, area.X / LARGURA), 0.3, 3)
		EstiloMenu.ajustarFios(escala.Scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajustar)
	gui.Parent = jogador:WaitForChild("PlayerGui")
	ajustar()
	abrirAba(ABAS[1].id)
end

--------------------------------------------------------------------------------
-- ABRIR E FECHAR
--------------------------------------------------------------------------------

function MenuJogo.aberto(): boolean
	return aberto
end

function MenuJogo.abrir()
	if aberto then
		return
	end
	aberto = true
	if tela then
		abrirAba(tela.aba) -- a que estava aberta antes, com os dados de agora
	else
		montar()
	end

	local function mudouInventario()
		TelaInventario.atualizar()
		tela.retrato:vestir(TelaInventario.equipados())
	end
	tela.retrato:recomecar()
	mudouInventario()
	TelaInventario.escolherPrimeiro()
	tela.retrato:atualizar(0)
	-- Antes dos leitores: os status mostram o bônus do que acabou de ser lido
	table.insert(conexoes, jogador:GetAttributeChangedSignal("Inventario"):Connect(mudouInventario))
	for _, leitor in leitores do
		leitor.mostrar()
		for _, nome in leitor.nomes do
			table.insert(conexoes, jogador:GetAttributeChangedSignal(nome):Connect(leitor.mostrar))
		end
	end
	table.insert(conexoes, jogador:GetAttributeChangedSignal("Visual"):Connect(function()
		tela.retrato:vestir(TelaInventario.equipados())
	end))
	table.insert(conexoes, RunService.PreRender:Connect(function(dt)
		tela.retrato:atualizar(dt)
	end))
	table.insert(conexoes, UserInputService.InputChanged:Connect(function(input)
		tela.retrato:moveu(input)
		TelaInventario.moveu(input)
		TelaConfig.moveu(input)
	end))
	table.insert(conexoes, UserInputService.InputEnded:Connect(function(input)
		tela.retrato:soltou(input)
		TelaInventario.soltou(input)
		TelaConfig.soltou(input)
	end))

	tela.gui.Enabled = true
	tela.corpo.Visible = true
	tela.corpo.Position = FORA
	TweenService:Create(tela.sombra, ENTRAR, { BackgroundTransparency = OPACO }):Play()
	TweenService:Create(tela.corpo, ENTRAR, { Position = DENTRO }):Play()
end

function MenuJogo.fechar()
	if not aberto then
		return
	end
	aberto = false
	TelaInventario.fechar()
	TelaAtributos.fechar()
	TelaGuilda.fechar()
	TelaMagias.fechar()
	TelaConfig.fechar()
	for _, conexao in conexoes do
		conexao:Disconnect()
	end
	table.clear(conexoes)
	TweenService:Create(tela.sombra, SAIR, { BackgroundTransparency = 1 }):Play()
	tela.corpo.Visible = false
	task.delay(SAIR.Time, function()
		if not aberto then
			tela.gui.Enabled = false
		end
	end)
end

return MenuJogo
