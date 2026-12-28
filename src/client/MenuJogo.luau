--!strict
-- MenuJogo: o menu de dentro do jogo. À esquerda o personagem, o nível e o EXP; à direita a aba
-- aberta (status ou inventário). Os números vêm dos Attributes do Player, publicados pelo
-- StatusService, e se atualizam sozinhos. Aba nova = acrescentar em ABAS.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local RPGConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RPGConfig")) :: any
local Icones = require(script.Parent:WaitForChild("Icones")) :: any
local Retrato = require(script.Parent:WaitForChild("Retrato")) :: any

local COR_PAINEL = Color3.fromHex("3A2618")
local COR_CARTAO = Color3.fromHex("24170F")
local COR_OURO = Color3.fromHex("E2A93B")
local COR_APAGADO = Color3.fromHex("B89A7C")
local COR_BARRA: { [string]: Color3 } = {
	HP = Color3.fromHex("C93A34"),
	MP = Color3.fromHex("2F7BCB"),
	SP = Color3.fromHex("4F9E3E"),
}

local LARGURA, ALTURA = 900, 520
local ALTURA_ABAS = 60 -- as abas ficam em pé sobre o painel
local MARGEM = 20
local COLUNA = 260 -- a do personagem
local LARGURA_ABA = LARGURA - COLUNA - MARGEM * 3
local ESPACOS, COLUNAS_INVENTARIO = 24, 6

local ENTRAR = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SAIR = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local ENCHER = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local DENTRO = UDim2.fromScale(0.5, 0.5)
local FORA = UDim2.fromScale(0.5, -0.6)

local jogador = Players.LocalPlayer
local quadro, texto = Blocos.quadro, Blocos.texto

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
-- PEÇAS
--------------------------------------------------------------------------------

local function escrever(pai: Instance, nome: string, conteudo: string, tamanho: number, posicao: UDim2, area: UDim2, lado: Enum.TextXAlignment?): TextLabel
	local rotulo = texto(pai, nome, conteudo, tamanho)
	rotulo.Position = posicao
	rotulo.Size = area
	rotulo.TextXAlignment = lado or Enum.TextXAlignment.Left
	return rotulo
end

local function cartao(pai: Instance, nome: string, posicao: UDim2, tamanho: UDim2): Frame
	local borda = quadro(pai, nome, posicao, tamanho, Blocos.ESCURO)
	return quadro(borda, "Miolo", UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -8), COR_CARTAO)
end

-- Barra com o número escrito em cima. Devolve a função que muda a fração cheia e o texto
local function barra(pai: Instance, nome: string, posicao: UDim2, tamanho: UDim2, cor: Color3, letra: number): (number, string) -> ()
	local miolo = cartao(pai, nome, posicao, tamanho)
	local cheia = quadro(miolo, "Cheia", UDim2.new(), UDim2.fromScale(0, 1), cor)
	Blocos.relevo(cheia, 4)
	local numero = texto(miolo, "Numero", "", letra)
	numero.TextStrokeTransparency = 0.4
	return function(fracao: number, escrito: string)
		numero.Text = escrito
		TweenService:Create(cheia, ENCHER, { Size = UDim2.fromScale(math.clamp(fracao, 0, 1), 1) }):Play()
	end
end

--------------------------------------------------------------------------------
-- ABAS
--------------------------------------------------------------------------------

local function montarStatus(pagina: Frame)
	local y = 0
	local function titulo(nome: string)
		local rotulo = escrever(pagina, "Titulo", nome, 20, UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, 20))
		rotulo.TextColor3 = COR_OURO
		y += 30
	end

	titulo("VITAIS")
	for _, status in RPGConfig.Stats do
		if status.Kind == "Vital" then
			Icones.desenhar(pagina, status.Name, UDim2.fromOffset(0, y + 4), 3)
			escrever(pagina, "Sigla", status.Name, 20, UDim2.fromOffset(40, y), UDim2.fromOffset(40, 36))
			local rotulo = escrever(pagina, "Nome", status.Nome, 13, UDim2.fromOffset(78, y), UDim2.fromOffset(60, 36))
			rotulo.TextColor3 = COR_APAGADO
			local encher = barra(pagina, status.Name, UDim2.fromOffset(136, y), UDim2.new(1, -136, 0, 36), COR_BARRA[status.Name] or COR_OURO, 18)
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
			rotulo.TextColor3 = COR_APAGADO
			local numero = escrever(miolo, "Valor", "", 34, UDim2.new(1, -114, 0, 0), UDim2.new(0, 100, 1, 0), Enum.TextXAlignment.Right)
			numero.TextColor3 = COR_OURO
			acompanhar({ status.Name }, function()
				numero.Text = tostring(math.floor(valor(status.Name)))
			end)
			ordem += 1
		end
	end
end

-- Só o lugar dos itens: ainda não existe inventário
local function montarInventario(pagina: Frame)
	escrever(pagina, "Titulo", "INVENTÁRIO", 20, UDim2.new(), UDim2.new(1, 0, 0, 20)).TextColor3 = COR_OURO
	escrever(pagina, "Contagem", `0 / {ESPACOS}`, 20, UDim2.new(), UDim2.new(1, 0, 0, 20), Enum.TextXAlignment.Right)

	local FOLGA = 10
	local lado = (LARGURA_ABA - FOLGA * (COLUNAS_INVENTARIO - 1)) // COLUNAS_INVENTARIO
	for i = 0, ESPACOS - 1 do
		local lugar = UDim2.fromOffset(i % COLUNAS_INVENTARIO * (lado + FOLGA), 34 + i // COLUNAS_INVENTARIO * (lado + FOLGA))
		cartao(pagina, "Espaco" .. (i + 1), lugar, UDim2.fromOffset(lado, lado))
	end
	local aviso = escrever(pagina, "Aviso", "SEUS ITENS VÃO APARECER AQUI", 15, UDim2.new(0, 0, 1, -30), UDim2.new(1, 0, 0, 30), Enum.TextXAlignment.Center)
	aviso.TextColor3 = COR_APAGADO
end

local ABAS: { Aba } = {
	{ id = "Status", nome = "STATUS", montar = montarStatus },
	{ id = "Inventario", nome = "INVENTÁRIO", montar = montarInventario },
}

--------------------------------------------------------------------------------
-- TELA
--------------------------------------------------------------------------------

local function montarPersonagem(fundo: Frame): any
	local moldura = cartao(fundo, "Moldura", UDim2.fromOffset(MARGEM, MARGEM), UDim2.fromOffset(COLUNA, 344))
	-- Chão de pedra, para o personagem não flutuar
	quadro(moldura, "Chao", UDim2.new(0, 0, 1, -58), UDim2.new(1, 0, 0, 58), Blocos.PEDRA.lado)
	quadro(moldura, "BeiraDoChao", UDim2.new(0, 0, 1, -58), UDim2.new(1, 0, 0, 5), Blocos.PEDRA.base)
	local retrato = Retrato.novo(moldura)

	local coluna = quadro(fundo, "Progresso", UDim2.fromOffset(MARGEM, 376), UDim2.fromOffset(COLUNA, 124), COR_PAINEL)
	coluna.BackgroundTransparency = 1
	local nome = escrever(coluna, "Nome", jogador.DisplayName, 20, UDim2.new(), UDim2.new(1, 0, 0, 24), Enum.TextXAlignment.Center)
	nome.TextTruncate = Enum.TextTruncate.AtEnd
	local nivel = escrever(coluna, "Nivel", "", 32, UDim2.fromOffset(0, 28), UDim2.new(1, 0, 0, 32), Enum.TextXAlignment.Center)
	nivel.TextColor3 = COR_OURO
	local encher = barra(coluna, "EXP", UDim2.fromOffset(0, 66), UDim2.new(1, 0, 0, 34), COR_OURO, 16)
	local falta = escrever(coluna, "Falta", "", 13, UDim2.fromOffset(0, 106), UDim2.new(1, 0, 0, 16), Enum.TextXAlignment.Center)
	falta.TextColor3 = COR_APAGADO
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

	local painel = quadro(corpo, "Painel", UDim2.fromOffset(0, ALTURA_ABAS), UDim2.fromOffset(LARGURA, ALTURA), Blocos.ESCURO)
	painel.BackgroundTransparency = 1
	painel.Active = true -- clicar no painel não passa para o jogo
	quadro(painel, "Contorno", UDim2.fromOffset(-5, -5), UDim2.new(1, 10, 1, 18), Blocos.ESCURO)
	quadro(painel, "Lado", UDim2.fromOffset(0, 8), UDim2.fromScale(1, 1), Blocos.MADEIRA.lado)
	local fundo = quadro(painel, "Fundo", UDim2.new(), UDim2.fromScale(1, 1), COR_PAINEL)
	Blocos.relevo(fundo, 5)

	tela.retrato = montarPersonagem(fundo)
	for _, aba in ABAS do
		local pagina = quadro(fundo, aba.id, UDim2.fromOffset(COLUNA + MARGEM * 2, MARGEM), UDim2.fromOffset(LARGURA_ABA, ALTURA - MARGEM * 2), COR_PAINEL)
		pagina.BackgroundTransparency = 1
		tela.paginas[aba.id] = pagina
		aba.montar(pagina)
	end

	local function ajustar()
		local area = gui.AbsoluteSize
		escala.Scale = math.clamp(math.min(area.Y / 660, area.X / 960), 0.3, 2.5)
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

	tela.retrato:recomecar()
	tela.retrato:vestir()
	tela.retrato:atualizar(0)
	for _, leitor in leitores do
		leitor.mostrar()
		for _, nome in leitor.nomes do
			table.insert(conexoes, jogador:GetAttributeChangedSignal(nome):Connect(leitor.mostrar))
		end
	end
	table.insert(conexoes, jogador:GetAttributeChangedSignal("Visual"):Connect(function()
		tela.retrato:vestir()
	end))
	table.insert(conexoes, RunService.PreRender:Connect(function(dt)
		tela.retrato:atualizar(dt)
	end))
	table.insert(conexoes, UserInputService.InputChanged:Connect(function(input)
		tela.retrato:moveu(input)
	end))
	table.insert(conexoes, UserInputService.InputEnded:Connect(function(input)
		tela.retrato:soltou(input)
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
