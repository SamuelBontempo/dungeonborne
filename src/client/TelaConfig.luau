--!strict
-- TelaConfig: a aba de configurações do menu do jogo. À esquerda as seções, à direita as opções da que
-- está aberta. As linhas saem de Preferencias; quem guarda e avisa é o Ajustes.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local Preferencias = require(ReplicatedStorage:WaitForChild("Preferencias")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any

local COLUNA, VAO = 230, 60 -- lista de seções
local LINHA = 66 -- altura de cada opção; com muitas elas se apertam até caber em cima do "Restaurar"
local CONTROLE = 330 -- largura da barra ou da escolha
local TRILHO = 240 -- parte do controle em que a barra corre
local LINHA_TECLA, TECLA = 34, 170
local VAO_MAGIA = 10 -- entre as teclas de magia, que ficam lado a lado

local quadro, escrever = Blocos.quadro, EstiloMenu.escrever

local TelaConfig = {}

type Arrasto = { input: InputObject, seguir: (x: number) -> () }

local arrasto: Arrasto? = nil
local aviso: any = nil -- a faixa "aperte a nova tecla"
local acaoEsperando: string? = nil
local recado: TextLabel
local botoesTecla: { [string]: TextButton } = {}

local function botaoLiso(pai: Instance, nome: string, conteudo: string, tamanho: number, posicao: UDim2, area: UDim2): TextButton
	local botao = Instance.new("TextButton")
	botao.Name = nome
	botao.Position = posicao
	botao.Size = area
	botao.BackgroundTransparency = 1
	botao.AutoButtonColor = false
	botao.FontFace = EstiloMenu.LETRA
	botao.Text = conteudo
	botao.TextSize = tamanho
	botao.TextColor3 = EstiloMenu.APAGADO
	Blocos.semMoldura(botao)
	botao.Parent = pai
	return botao
end

local function aoFocar(botao: GuiButton, focar: (emFoco: boolean) -> ())
	for _, sinal in { botao.MouseEnter, botao.SelectionGained } :: { any } do
		sinal:Connect(function()
			focar(true)
		end)
	end
	for _, sinal in { botao.MouseLeave, botao.SelectionLost } :: { any } do
		sinal:Connect(function()
			focar(false)
		end)
	end
end

--------------------------------------------------------------------------------
-- OPÇÕES
--------------------------------------------------------------------------------

local function montarBarra(linha: Frame, opcao: any)
	local numero = escrever(linha, "Valor", "", 24, UDim2.new(1, -78, 0, 0), UDim2.new(0, 70, 1, 0), Enum.TextXAlignment.Right)
	-- A área do clique é mais alta que o fio
	local area = botaoLiso(linha, "Barra", "", 1, UDim2.new(1, -CONTROLE, 0.5, -16), UDim2.fromOffset(TRILHO, 32))
	local fundo = quadro(area, "Fundo", UDim2.new(0, 0, 0.5, -2), UDim2.new(1, 0, 0, 4), Color3.fromHex("4A3F28"))
	local cheia = quadro(fundo, "Cheia", UDim2.new(), UDim2.fromScale(0, 1), EstiloMenu.OURO)
	local marca = EstiloMenu.losango(area, "Marca", UDim2.fromScale(0, 0.5), 13, EstiloMenu.OURO)
	local faixa = opcao.maximo - opcao.minimo

	Ajustes.acompanhar(function()
		local valor = Ajustes.valor(opcao.id)
		local fracao = (valor - opcao.minimo) / faixa
		cheia.Size = UDim2.fromScale(fracao, 1)
		marca.Position = UDim2.fromScale(fracao, 0.5)
		numero.Text = `{valor}{opcao.unidade or ""}`
	end)
	aoFocar(area, function(emFoco)
		marca.BackgroundColor3 = if emFoco then EstiloMenu.LUZ else EstiloMenu.OURO
	end)
	local function seguir(x: number)
		local fracao = math.clamp((x - area.AbsolutePosition.X) / area.AbsoluteSize.X, 0, 1)
		Ajustes.mudar(opcao.id, opcao.minimo + fracao * faixa)
	end
	area.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			arrasto = { input = input, seguir = seguir }
			seguir(input.Position.X)
		end
	end)
end

local function nomeDoNivel(): string
	for _, nivel in Preferencias.NIVEIS do
		if nivel.id == Ajustes.nivel() then
			return nivel.nome
		end
	end
	return ""
end

-- Valor no meio, com uma seta de cada lado; clicar no valor passa para o próximo
local function montarEscolha(linha: Frame, opcao: any)
	local escolhas = opcao.escolhas
	local function passar(quanto: number)
		for i, escolha in escolhas do
			if escolha.id == Ajustes.valor(opcao.id) then
				Ajustes.mudar(opcao.id, escolhas[(i - 1 + quanto) % #escolhas + 1].id)
				return
			end
		end
	end
	local meio = botaoLiso(linha, "Valor", "", 24, UDim2.new(1, -CONTROLE + 40, 0, 0), UDim2.new(0, CONTROLE - 80, 1, 0))
	meio.TextColor3 = EstiloMenu.TEXTO
	local botoes: { [TextButton]: number } = {
		[meio] = 1,
		[botaoLiso(linha, "Antes", "<", 26, UDim2.new(1, -CONTROLE, 0, 0), UDim2.new(0, 40, 1, 0))] = -1,
		[botaoLiso(linha, "Depois", ">", 26, UDim2.new(1, -40, 0, 0), UDim2.new(0, 40, 1, 0))] = 1,
	}
	for botao, quanto in botoes do
		local cor = if botao == meio then EstiloMenu.TEXTO else EstiloMenu.OURO
		botao.TextColor3 = cor
		aoFocar(botao, function(emFoco)
			botao.TextColor3 = if emFoco then EstiloMenu.LUZ else cor
		end)
		botao.Activated:Connect(function()
			passar(quanto)
		end)
	end
	Ajustes.acompanhar(function()
		for _, escolha in escolhas do
			if escolha.id == Ajustes.valor(opcao.id) then
				meio.Text = if escolha.id == "Automatico" then `{escolha.nome} ({nomeDoNivel()})` else escolha.nome
			end
		end
	end)
end

local function montarOpcoes(pagina: Frame, secao: string, largura: number, altura: number)
	local quantas = 0
	for _, opcao in Preferencias.OPCOES do
		quantas += if opcao.secao == secao then 1 else 0
	end
	local y = 40
	local cada = math.min(LINHA, (altura - y - 50) // quantas)
	local topo = (cada - 48) // 2
	for _, opcao in Preferencias.OPCOES do
		if opcao.secao == secao then
			local linha = quadro(pagina, opcao.id, UDim2.fromOffset(0, y), UDim2.fromOffset(largura, cada), EstiloMenu.FUNDO)
			linha.BackgroundTransparency = 1
			escrever(linha, "Nome", opcao.nome, 24, UDim2.fromOffset(8, topo), UDim2.fromOffset(largura - CONTROLE - 20, 26))
			local ajuda = escrever(linha, "Ajuda", opcao.ajuda, 18, UDim2.fromOffset(8, topo + 26), UDim2.fromOffset(largura - CONTROLE - 20, 20))
			ajuda.TextColor3 = EstiloMenu.APAGADO
			if opcao.escolhas then
				montarEscolha(linha, opcao)
			else
				montarBarra(linha, opcao)
			end
			EstiloMenu.fio(linha, UDim2.new(0, 0, 1, 0), UDim.new(1, 0)).BackgroundTransparency = 0.82
			y += cada
		end
	end
end

--------------------------------------------------------------------------------
-- TECLAS
--------------------------------------------------------------------------------

local function nomeDaAcao(id: string): string
	for _, tecla in Preferencias.TECLAS do
		if tecla.id == id then
			return tecla.nome
		end
	end
	return id
end

local function pararDeEsperar()
	if acaoEsperando then
		acaoEsperando = nil
		aviso.fundo.Visible = false
		Teclas.pararCaptura()
	end
end

local function esperarTecla(acao: string)
	acaoEsperando = acao
	recado.Text = ""
	aviso.acao.Text = nomeDaAcao(acao)
	aviso.ajuda.Text = "Aperte a nova tecla ou um botão do mouse. Backspace cancela."
	aviso.ajuda.TextColor3 = EstiloMenu.APAGADO
	aviso.fundo.Visible = true
	Teclas.capturar(function(tecla: string?, proibida: boolean?)
		if proibida then
			aviso.ajuda.Text = "Essa tecla já é usada pelo Roblox. Escolha outra ou aperte Backspace."
			aviso.ajuda.TextColor3 = EstiloMenu.RUIM
			return
		end
		pararDeEsperar()
		local trocada = tecla and Ajustes.mudarTecla(acao, tecla)
		if trocada then
			recado.Text = `Essa tecla era de "{nomeDaAcao(trocada)}", que agora usa: {Teclas.nome(trocada)}`
		end
	end)
end

-- Cobre a tela toda e segura os cliques: enquanto espera, qualquer clique é a nova tecla
local function montarAviso(corpo: Instance)
	local fundo = botaoLiso(corpo, "AvisoTecla", "", 1, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(6, 6))
	fundo.AnchorPoint = Vector2.new(0.5, 0.5)
	fundo.BackgroundColor3 = EstiloMenu.FUNDO
	fundo.BackgroundTransparency = 0.06
	fundo.ZIndex = 20
	fundo.Visible = false
	local meio = quadro(fundo, "Meio", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(760, 130), EstiloMenu.FUNDO)
	meio.AnchorPoint = Vector2.new(0.5, 0.5)
	meio.BackgroundTransparency = 1
	EstiloMenu.linha(meio, UDim2.new(), 760, true)
	EstiloMenu.linha(meio, UDim2.fromOffset(0, 130), 760, true)
	local acao = escrever(meio, "Acao", "", 38, UDim2.fromOffset(0, 22), UDim2.fromOffset(760, 44), Enum.TextXAlignment.Center)
	acao.TextColor3 = EstiloMenu.LUZ
	local ajuda = escrever(meio, "Ajuda", "", 22, UDim2.fromOffset(0, 74), UDim2.fromOffset(760, 30), Enum.TextXAlignment.Center)
	aviso = { fundo = fundo, acao = acao, ajuda = ajuda }
	GuiService.MenuOpened:Connect(pararDeEsperar) -- Esc abre o menu do Roblox
end

local function botaoDaTecla(pagina: Frame, id: string, x: number, y: number, largura: number)
	local botao = botaoLiso(pagina, "Tecla" .. id, "", 20, UDim2.fromOffset(x, y), UDim2.fromOffset(largura, LINHA_TECLA - 6))
	botao.BackgroundColor3 = EstiloMenu.CASA
	botao.BackgroundTransparency = 0.2
	botao.TextColor3 = EstiloMenu.TEXTO
	botao.TextTruncate = Enum.TextTruncate.AtEnd
	local traco = EstiloMenu.contorno(botao, Color3.fromHex("6B5A38"), 1)
	aoFocar(botao, function(emFoco)
		traco.Color = if emFoco then EstiloMenu.LUZ else Color3.fromHex("6B5A38")
	end)
	botao.Activated:Connect(function()
		esperarTecla(id)
	end)
	botoesTecla[id] = botao
end

local function montarTeclas(pagina: Frame, largura: number)
	local meia = (largura - 50) / 2
	local colunas = {
		{ x = 0, grupos = { "Movimento" } },
		{ x = meia + 50, grupos = { "Combate", "Geral" } },
	}
	for _, coluna in colunas do
		local y = 0
		for _, grupo in coluna.grupos do
			EstiloMenu.titulo(pagina, grupo, UDim2.fromOffset(coluna.x, y), meia)
			y += 38
			for _, tecla in Preferencias.TECLAS do
				if tecla.grupo ~= grupo then
					continue
				end
				escrever(pagina, "Nome", tecla.nome, 22, UDim2.fromOffset(coluna.x + 8, y), UDim2.fromOffset(meia - TECLA - 16, LINHA_TECLA))
				botaoDaTecla(pagina, tecla.id, coluna.x + meia - TECLA, y + 3, TECLA)
				y += LINHA_TECLA
			end
			y += 22
		end
	end
	-- Uma tecla por casa de magia, na ordem delas
	local y = 352
	EstiloMenu.titulo(pagina, "Magias, casas de 1 a 9", UDim2.fromOffset(0, y), largura)
	local x = 0
	for _, tecla in Preferencias.TECLAS do
		if tecla.grupo == "Magias" then
			botaoDaTecla(pagina, tecla.id, x, y + 42, (largura - VAO_MAGIA * 8) / 9)
			x += (largura - VAO_MAGIA * 8) / 9 + VAO_MAGIA
		end
	end
	recado = escrever(pagina, "Recado", "", 20, UDim2.fromOffset(8, 440), UDim2.fromOffset(largura - 16, 28))
	recado.TextColor3 = EstiloMenu.OURO
	Ajustes.acompanhar(function()
		for acao, botao in botoesTecla do
			botao.Text = Teclas.nome(acao)
			botao.TextColor3 = if Ajustes.tecla(acao) == "" then EstiloMenu.RUIM else EstiloMenu.TEXTO
		end
	end)
end

--------------------------------------------------------------------------------
-- TELA
--------------------------------------------------------------------------------

function TelaConfig.montar(pagina: Frame, largura: number, altura: number)
	local conteudo = largura - COLUNA - VAO
	local paginas: { [string]: Frame } = {}
	local nomes: { [string]: { botao: TextButton, marca: Frame } } = {}
	local aberta = ""

	local function abrir(id: string)
		aberta = id
		arrasto = nil
		recado.Text = ""
		for outra, dela in paginas do
			dela.Visible = outra == id
			nomes[outra].marca.Visible = outra == id
			nomes[outra].botao.TextColor3 = if outra == id then EstiloMenu.LUZ else EstiloMenu.APAGADO
		end
	end

	for i, secao in Preferencias.SECOES do
		local botao = botaoLiso(pagina, "Secao" .. secao.id, secao.nome, 28, UDim2.fromOffset(24, (i - 1) * 52), UDim2.fromOffset(COLUNA - 24, 46))
		botao.TextXAlignment = Enum.TextXAlignment.Left
		local marca = EstiloMenu.losango(pagina, "Marca" .. secao.id, UDim2.fromOffset(8, (i - 1) * 52 + 24), 9, EstiloMenu.LUZ)
		nomes[secao.id] = { botao = botao, marca = marca }
		aoFocar(botao, function(emFoco)
			if aberta ~= secao.id then
				botao.TextColor3 = if emFoco then EstiloMenu.TEXTO else EstiloMenu.APAGADO
			end
		end)
		botao.Activated:Connect(function()
			abrir(secao.id)
		end)

		local dela = quadro(pagina, secao.id, UDim2.fromOffset(COLUNA + VAO, 0), UDim2.fromOffset(conteudo, altura), EstiloMenu.FUNDO)
		dela.BackgroundTransparency = 1
		paginas[secao.id] = dela
		if secao.id == "Teclas" then
			montarTeclas(dela, conteudo)
		else
			EstiloMenu.titulo(dela, secao.nome, UDim2.new(), conteudo)
			montarOpcoes(dela, secao.id, conteudo, altura)
		end
	end
	local divisa = quadro(pagina, "Divisa", UDim2.fromOffset(COLUNA + VAO / 2, 0), UDim2.fromOffset(2, altura - 20), EstiloMenu.OURO)
	divisa.BackgroundTransparency = 0.8

	local restaurar = EstiloMenu.botao(pagina, "Restaurar", "Restaurar padrão", UDim2.fromOffset(largura - 230, altura - 46), UDim2.fromOffset(230, 34))
	restaurar.TextSize = 20
	restaurar.Activated:Connect(function()
		Ajustes.restaurar(aberta)
		recado.Text = ""
	end)

	montarAviso(pagina.Parent :: Instance)
	abrir(Preferencias.SECOES[1].id)
end

function TelaConfig.moveu(input: InputObject)
	local atual = arrasto
	if atual and (input == atual.input or input.UserInputType == Enum.UserInputType.MouseMovement) then
		atual.seguir(input.Position.X)
	end
end

function TelaConfig.soltou(input: InputObject)
	local atual = arrasto
	if atual and (input == atual.input or input.UserInputType == Enum.UserInputType.MouseButton1) then
		arrasto = nil
	end
end

-- O menu fechou ou mudou de aba
function TelaConfig.fechar()
	arrasto = nil
	pararDeEsperar()
end

return TelaConfig
