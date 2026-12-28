--!strict
-- MenuJogo: o menu de dentro do jogo. À esquerda, sempre à vista, o personagem com o equipamento, o
-- nível e o EXP; à direita a aba aberta. Os números vêm dos Attributes do Player, publicados pelo
-- StatusService, e se atualizam sozinhos. O inventário fica no TelaInventario e o desenho das peças
-- no EstiloMenu. Aba nova = acrescentar em ABAS.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local RPGConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RPGConfig")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local Icones = require(script.Parent:WaitForChild("Icones")) :: any
local Retrato = require(script.Parent:WaitForChild("Retrato")) :: any
local TelaInventario = require(script.Parent:WaitForChild("TelaInventario")) :: any

local COR_BARRA: { [string]: Color3 } = {
	HP = Color3.fromHex("C93A34"),
	MP = Color3.fromHex("2F7BCB"),
	SP = Color3.fromHex("4F9E3E"),
}

local LARGURA, ALTURA = 1120, 610
local ALTURA_ABAS = 60 -- as abas ficam em pé sobre o painel
local MARGEM = 24
local COLUNA = 470 -- a do personagem
local VAO = 30 -- entre as duas colunas
local MOLDURA = 9 -- espessura da moldura do painel
local LARGURA_ABA = LARGURA - MOLDURA * 2 - MARGEM * 2 - COLUNA - VAO
local ALTURA_ABA = ALTURA - MOLDURA * 2 - MARGEM * 2
local CASA, PASSO = 92, 130 -- espaços de equipamento

local ENTRAR = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SAIR = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local DENTRO = UDim2.fromScale(0.5, 0.5)
local FORA = UDim2.fromScale(0.5, -0.6)

local jogador = Players.LocalPlayer
local quadro, texto = Blocos.quadro, Blocos.texto
local escrever, cartao, barra = EstiloMenu.escrever, EstiloMenu.cartao, EstiloMenu.barra

local MenuJogo = {}

type Aba = { id: string, nome: string, montar: (pagina: Frame) -> () }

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

local function montarStatus(pagina: Frame)
	local y = 0
	local function titulo(nome: string)
		EstiloMenu.titulo(pagina, nome, y, LARGURA_ABA)
		y += 34
	end

	titulo("VITAIS")
	for _, status in RPGConfig.Stats do
		if status.Kind == "Vital" then
			Icones.desenhar(pagina, status.Name, UDim2.fromOffset(0, y + 4), 3)
			escrever(pagina, "Sigla", status.Name, 20, UDim2.fromOffset(40, y), UDim2.fromOffset(40, 36))
			local rotulo = escrever(pagina, "Nome", status.Nome, 13, UDim2.fromOffset(78, y), UDim2.fromOffset(60, 36))
			rotulo.TextColor3 = EstiloMenu.APAGADO
			local encher = barra(pagina, status.Name, UDim2.fromOffset(136, y), UDim2.new(1, -136, 0, 36), COR_BARRA[status.Name] or EstiloMenu.OURO, 18)
			local maximo = "Max" .. status.Name
			acompanhar({ status.Name, maximo }, function()
				local atual, total = valor(status.Name), valor(maximo)
				-- Para cima: com um fio de vida mostra 1, não 0
				encher(atual / math.max(total, 1), `{math.ceil(atual)} / {math.ceil(total)}`)
			end)
			y += 44
		end
	end

	y += 12
	titulo("ATRIBUTOS")
	local FOLGA, ALTURA_CARTAO = 12, 80
	local largura = (LARGURA_ABA - FOLGA) / 2
	local ordem = 0
	for _, status in RPGConfig.Stats do
		if status.Kind == "Attribute" then
			local lugar = UDim2.fromOffset(ordem % 2 * (largura + FOLGA), y + ordem // 2 * (ALTURA_CARTAO + FOLGA))
			local miolo = cartao(pagina, status.Name, lugar, UDim2.fromOffset(largura, ALTURA_CARTAO))
			Icones.desenhar(miolo, status.Name, UDim2.fromOffset(14, 18), 4)
			escrever(miolo, "Sigla", status.Name, 24, UDim2.fromOffset(64, 14), UDim2.fromOffset(80, 24))
			local rotulo = escrever(miolo, "Nome", status.Nome, 13, UDim2.fromOffset(64, 42), UDim2.fromOffset(110, 16))
			rotulo.TextColor3 = EstiloMenu.APAGADO
			local extra = escrever(miolo, "Bonus", "", 14, UDim2.new(1, -114, 1, -24), UDim2.fromOffset(100, 16), Enum.TextXAlignment.Right)
			local numero = escrever(miolo, "Valor", "", 34, UDim2.new(1, -114, 0, -4), UDim2.new(0, 100, 1, 0), Enum.TextXAlignment.Right)
			numero.TextColor3 = EstiloMenu.OURO
			acompanhar({ status.Name, "Inventario" }, function()
				numero.Text = tostring(math.floor(valor(status.Name)))
				-- O número já inclui o equipamento; embaixo, quanto dele vem daí
				local bonus = Itens.somarBonus(TelaInventario.equipados())[status.Name] or 0
				extra.Text = if bonus == 0 then "" else `{if bonus > 0 then "+" else ""}{bonus}`
				extra.TextColor3 = if bonus > 0 then EstiloMenu.BOM else EstiloMenu.RUIM
			end)
			ordem += 1
		end
	end
end

local function montarInventario(pagina: Frame)
	TelaInventario.montarMochila(pagina, LARGURA_ABA, ALTURA_ABA, function()
		return aberto
	end)
end

local ABAS: { Aba } = {
	{ id = "Inventario", nome = "INVENTÁRIO", montar = montarInventario },
	{ id = "Status", nome = "STATUS", montar = montarStatus },
}

--------------------------------------------------------------------------------
-- TELA
--------------------------------------------------------------------------------

local function montarPersonagem(fundo: Frame): any
	local coluna = quadro(fundo, "Personagem", UDim2.fromOffset(MARGEM, MARGEM), UDim2.fromOffset(COLUNA, ALTURA_ABA), EstiloMenu.PEDRA)
	coluna.BackgroundTransparency = 1
	EstiloMenu.titulo(coluna, "EQUIPAMENTO", 0, COLUNA)
	TelaInventario.montarEquipamento(coluna, COLUNA, 34, CASA, PASSO)

	local moldura = cartao(coluna, "Moldura", UDim2.fromOffset(CASA + 14, 34), UDim2.fromOffset(COLUNA - (CASA + 14) * 2, PASSO * 3 - 18))
	-- Chão de pedra, para o personagem não flutuar
	quadro(moldura, "Chao", UDim2.new(0, 0, 1, -76), UDim2.new(1, 0, 0, 76), Blocos.PEDRA.lado)
	quadro(moldura, "BeiraDoChao", UDim2.new(0, 0, 1, -76), UDim2.new(1, 0, 0, 5), Blocos.PEDRA.base)
	local retrato = Retrato.novo(moldura)

	local nome = escrever(coluna, "Nome", jogador.DisplayName, 20, UDim2.fromOffset(0, 432), UDim2.fromOffset(COLUNA - 130, 28))
	nome.TextTruncate = Enum.TextTruncate.AtEnd
	local nivel = escrever(coluna, "Nivel", "", 28, UDim2.fromOffset(COLUNA - 130, 432), UDim2.fromOffset(130, 28), Enum.TextXAlignment.Right)
	nivel.TextColor3 = EstiloMenu.OURO
	local encher = barra(coluna, "EXP", UDim2.fromOffset(0, 468), UDim2.fromOffset(COLUNA, 36), EstiloMenu.OURO, 16)
	local falta = escrever(coluna, "Falta", "", 13, UDim2.fromOffset(0, 512), UDim2.fromOffset(COLUNA, 16), Enum.TextXAlignment.Center)
	falta.TextColor3 = EstiloMenu.APAGADO
	acompanhar({ "LVL", "EXP" }, function()
		local lvl, exp = math.floor(valor("LVL")), math.floor(valor("EXP"))
		local meta = RPGConfig.ExpParaSubir(lvl)
		nivel.Text = `LVL {lvl}`
		encher(exp / meta, `EXP {exp} / {meta}`)
		falta.Text = `FALTAM {math.max(meta - exp, 0)} PARA O LVL {lvl + 1}`
	end)
	return retrato
end

local function abrirAba(id: string)
	for _, aba in ABAS do
		local escolhida = aba.id == id
		tela.paginas[aba.id].Visible = escolhida
		Blocos.pintar(tela.abas[aba.id], if escolhida then Blocos.BRASA else Blocos.PEDRA)
	end
end

local function montar()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MenuJogoGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.Enabled = false

	local sombra = quadro(gui, "Sombra", UDim2.new(), UDim2.fromScale(1, 1), Blocos.ESCURO)
	sombra.BackgroundTransparency = 1

	local corpo = Instance.new("Frame")
	corpo.Name = "Corpo"
	corpo.AnchorPoint = Vector2.new(0.5, 0.5)
	corpo.Position = FORA
	corpo.Size = UDim2.fromOffset(LARGURA, ALTURA + ALTURA_ABAS)
	corpo.BackgroundTransparency = 1
	corpo.Parent = gui
	local escala = Instance.new("UIScale")
	escala.Parent = corpo

	tela = { gui = gui, sombra = sombra, corpo = corpo, abas = {}, paginas = {} }

	local function podeUsar(): boolean
		return aberto
	end
	for i, aba in ABAS do
		local botao = Blocos.botao(corpo, "Aba" .. aba.id, 200, 42, 7, Blocos.PEDRA, podeUsar)
		botao.botao.Position = UDim2.fromOffset(MARGEM + (i - 1) * 216, 0)
		texto(botao.face, "Texto", aba.nome, 18)
		botao.botao.Activated:Connect(function()
			if aberto then
				abrirAba(aba.id)
			end
		end)
		tela.abas[aba.id] = botao
	end
	local fechar = Blocos.botao(corpo, "Fechar", 48, 42, 7, Blocos.PEDRA, podeUsar)
	fechar.botao.Position = UDim2.fromOffset(LARGURA - MARGEM - 48, 0)
	fechar.botao.Modal = true -- solta o mouse em primeira pessoa
	texto(fechar.face, "Texto", "X", 22)
	fechar.botao.Activated:Connect(function()
		MenuJogo.fechar()
	end)

	local fundo = EstiloMenu.painel(corpo, UDim2.fromOffset(0, ALTURA_ABAS), LARGURA, ALTURA)
	tela.retrato = montarPersonagem(fundo)
	for _, aba in ABAS do
		local pagina = quadro(fundo, aba.id, UDim2.fromOffset(MARGEM + COLUNA + VAO, MARGEM), UDim2.fromOffset(LARGURA_ABA, ALTURA_ABA), EstiloMenu.PEDRA)
		pagina.BackgroundTransparency = 1
		tela.paginas[aba.id] = pagina
		aba.montar(pagina)
	end

	local function ajustar()
		local area = gui.AbsoluteSize
		escala.Scale = math.clamp(math.min(area.Y / 740, area.X / 1170), 0.3, 2.5)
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
	if not tela then
		montar()
	end

	local function mudouInventario()
		TelaInventario.atualizar()
		tela.retrato:vestir(TelaInventario.equipados())
	end
	tela.retrato:recomecar()
	mudouInventario()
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
	end))
	table.insert(conexoes, UserInputService.InputEnded:Connect(function(input)
		tela.retrato:soltou(input)
		TelaInventario.soltou(input)
	end))

	tela.gui.Enabled = true
	TweenService:Create(tela.sombra, ENTRAR, { BackgroundTransparency = 0.45 }):Play()
	TweenService:Create(tela.corpo, ENTRAR, { Position = DENTRO }):Play()
end

function MenuJogo.fechar()
	if not aberto then
		return
	end
	aberto = false
	TelaInventario.fechar()
	for _, conexao in conexoes do
		conexao:Disconnect()
	end
	table.clear(conexoes)
	TweenService:Create(tela.sombra, SAIR, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(tela.corpo, SAIR, { Position = FORA }):Play()
	task.delay(SAIR.Time, function()
		if not aberto then
			tela.gui.Enabled = false
		end
	end)
end

return MenuJogo
