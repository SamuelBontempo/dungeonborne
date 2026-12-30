--!strict
-- TelaGuilda: a aba Guilda do menu do jogo. À esquerda, criar uma guilda ou entrar em uma (ou a guilda do
-- jogador, se ele já tem); à direita, o ranking por pontos. Tudo vem do GuildaService, a cada vez que a
-- aba abre.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local Guildas = require(ReplicatedStorage:WaitForChild("Guildas")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any

local COLUNA, VAO = 480, 80
local LINHA = 44 -- cada guilda do ranking
local BORDA = Color3.fromHex("6B5A38")
local CONFIRMAR = 4 -- segundos para clicar de novo em sair

local quadro, escrever = Blocos.quadro, EstiloMenu.escrever

local TelaGuilda = {}

type Linha = { botao: TextButton, faixa: Frame, lugar: TextLabel, nome: TextLabel, membros: TextLabel, pontos: TextLabel, guilda: string }

local semGuilda: Frame
local comGuilda: Frame
local recado: TextLabel
local avisoRanking: TextLabel
local campos: { [string]: TextBox } = {}
local ficha: { [string]: TextLabel } = {}
local linhas: { Linha } = {}
local botaoSair: TextButton
local ocupado = false
local confirmando = 0 -- muda a cada pergunta: a espera de uma antiga não apaga a nova
local perguntando = false
local minha: string? = nil

local function vazio(pai: Instance, nome: string, x: number, largura: number, altura: number): Frame
	local f = quadro(pai, nome, UDim2.fromOffset(x, 0), UDim2.fromOffset(largura, altura), EstiloMenu.FUNDO)
	f.BackgroundTransparency = 1
	return f
end

local function avisar(texto: string, cor: Color3?)
	recado.Text = texto
	recado.TextColor3 = cor or EstiloMenu.APAGADO
end

local function pararDePerguntar()
	perguntando = false
	confirmando += 1
	botaoSair.Text = "Sair da guilda"
end

--------------------------------------------------------------------------------
-- MOSTRAR
--------------------------------------------------------------------------------

local function mostrarRanking(lista: { any }?)
	for i, linha in linhas do
		local guilda = lista and lista[i]
		linha.botao.Visible = guilda ~= nil
		if guilda then
			local dele = guilda.id == minha
			linha.guilda = guilda.nome
			linha.nome.Text = guilda.nome
			linha.nome.TextColor3 = if dele then EstiloMenu.LUZ else EstiloMenu.TEXTO
			linha.membros.Text = tostring(guilda.membros)
			linha.pontos.Text = tostring(guilda.pontos)
			linha.faixa.Visible = dele
		end
	end
	avisoRanking.Visible = not lista or #lista == 0
	avisoRanking.Text = if lista then "Nenhuma guilda ainda. Crie a primeira." else "O ranking não carregou. Abra a aba de novo."
end

local function mostrar(estado: any)
	local guilda = estado.guilda
	minha = guilda and guilda.id
	semGuilda.Visible = guilda == nil
	comGuilda.Visible = guilda ~= nil
	recado.Position = UDim2.fromOffset(8, if guilda then 420 else 316)
	pararDePerguntar()
	if guilda then
		ficha.nome.Text = guilda.nome
		ficha.lider.Text = guilda.lider
		ficha.membros.Text = tostring(guilda.membros)
		ficha.pontos.Text = tostring(guilda.pontos)
	end
	mostrarRanking(estado.ranking)
end

--------------------------------------------------------------------------------
-- PEDIR
--------------------------------------------------------------------------------

local function pedir(acao: string, texto: string?, espera: string, pronto: string)
	if ocupado then
		return
	end
	ocupado = true
	avisar(espera)
	local ok, recusa, resposta = pcall(function()
		return (ReplicatedStorage:WaitForChild("GuildaPedido") :: RemoteFunction):InvokeServer(acao, texto)
	end)
	ocupado = false
	if ok and not recusa then
		for _, campo in campos do
			if acao ~= "Ver" then
				campo.Text = ""
			end
		end
		mostrar(resposta)
		avisar(pronto, EstiloMenu.BOM)
		return
	end
	local motivo = Guildas.RECADOS[if ok then recusa else "Falhou"] or Guildas.RECADOS.Falhou
	avisar(if recusa == "Espere" then `{motivo} {resposta} s.` else motivo, EstiloMenu.RUIM)
	if acao == "Ver" and avisoRanking.Visible then
		mostrarRanking(nil)
	end
end

local function enviar(acao: string)
	local nome, motivo = Guildas.limpar(campos[acao].Text)
	if not nome then
		avisar(Guildas.RECADOS[motivo], EstiloMenu.RUIM)
	elseif acao == "Criar" then
		pedir(acao, nome, "Criando a guilda...", "Guilda criada.")
	else
		pedir(acao, nome, "Entrando na guilda...", "Você entrou na guilda.")
	end
end

--------------------------------------------------------------------------------
-- MONTAR
--------------------------------------------------------------------------------

local function montarCampo(pai: Frame, acao: string, titulo: string, ajuda: string, dica: string, y: number)
	EstiloMenu.titulo(pai, titulo, UDim2.fromOffset(0, y), COLUNA)
	local texto = escrever(pai, "Ajuda", ajuda, 20, UDim2.fromOffset(8, y + 42), UDim2.fromOffset(COLUNA - 16, 24))
	texto.TextColor3 = EstiloMenu.APAGADO

	local campo = Instance.new("TextBox")
	campo.Name = "Campo" .. acao
	campo.Position = UDim2.fromOffset(8, y + 78)
	campo.Size = UDim2.fromOffset(COLUNA - 178, 44)
	campo.BackgroundColor3 = EstiloMenu.CASA
	campo.BackgroundTransparency = 0.2
	campo.BorderSizePixel = 0
	campo.ClearTextOnFocus = false
	campo.FontFace = EstiloMenu.LETRA
	campo.TextSize = 24
	campo.TextColor3 = EstiloMenu.TEXTO
	campo.PlaceholderText = dica
	campo.PlaceholderColor3 = EstiloMenu.APAGADO
	campo.Text = ""
	campo.TextXAlignment = Enum.TextXAlignment.Left
	campo.ClipsDescendants = true
	local margem = Instance.new("UIPadding")
	margem.PaddingLeft, margem.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	margem.Parent = campo
	local traco = EstiloMenu.contorno(campo, BORDA, 1)
	campo.Parent = pai
	campos[acao] = campo

	campo.Focused:Connect(function()
		traco.Color = EstiloMenu.LUZ
	end)
	campo.FocusLost:Connect(function(enter)
		traco.Color = BORDA
		if enter then
			enviar(acao)
		end
	end)
	campo:GetPropertyChangedSignal("Text"):Connect(function()
		local corte = utf8.offset(campo.Text, Guildas.MAXIMO + 1)
		if corte and corte <= #campo.Text then
			campo.Text = string.sub(campo.Text, 1, corte - 1)
		end
	end)

	local botao = EstiloMenu.botao(pai, acao, acao, UDim2.fromOffset(COLUNA - 150, y + 80), UDim2.fromOffset(142, 40))
	botao.Activated:Connect(function()
		enviar(acao)
	end)
end

local function montarSemGuilda(pai: Frame)
	montarCampo(pai, "Criar", "Criar guilda", "Escolha o nome. Você começa como líder.", "Nome da nova guilda", 0)
	montarCampo(pai, "Entrar", "Entrar em uma guilda", "Escreva o nome ou clique em uma guilda do ranking.", "Nome da guilda", 176)
end

local function montarComGuilda(pai: Frame)
	EstiloMenu.titulo(pai, "Sua guilda", UDim2.new(), COLUNA)
	local vulto = EstiloMenu.losango(pai, "Vulto", UDim2.fromOffset(COLUNA / 2, 100), 58, EstiloMenu.OURO)
	vulto.BackgroundTransparency = 0.95
	EstiloMenu.contorno(vulto, EstiloMenu.OURO, 1).Transparency = 0.5
	EstiloMenu.losango(pai, "Marca", UDim2.fromOffset(COLUNA / 2, 100), 12, EstiloMenu.LUZ)
	ficha.nome = escrever(pai, "Nome", "", 38, UDim2.fromOffset(0, 154), UDim2.fromOffset(COLUNA, 44), Enum.TextXAlignment.Center)
	ficha.nome.TextColor3 = EstiloMenu.LUZ
	local y = 214
	for _, dado in { { "lider", "Líder" }, { "membros", "Membros" }, { "pontos", "Pontos" } } do
		escrever(pai, "Rotulo", dado[2], 22, UDim2.fromOffset(8, y), UDim2.fromOffset(160, 40))
		ficha[dado[1]] = escrever(pai, dado[1], "", 24, UDim2.fromOffset(170, y), UDim2.fromOffset(COLUNA - 178, 40), Enum.TextXAlignment.Right)
		EstiloMenu.fio(pai, UDim2.fromOffset(0, y + 40), UDim.new(0, COLUNA)).BackgroundTransparency = 0.82
		y += 41
	end
	botaoSair = EstiloMenu.botao(pai, "Sair", "Sair da guilda", UDim2.fromOffset(COLUNA / 2 - 150, y + 24), UDim2.fromOffset(300, 38))
	botaoSair.TextSize = 22
	botaoSair.Activated:Connect(function()
		if ocupado then
			return
		elseif perguntando then
			pedir("Sair", nil, "Saindo da guilda...", "Você saiu da guilda.")
			return
		end
		pararDePerguntar()
		perguntando = true
		botaoSair.Text = "Clique de novo para sair"
		local esta = confirmando
		task.delay(CONFIRMAR, function()
			if confirmando == esta then
				pararDePerguntar()
			end
		end)
	end)
end

local function montarRanking(pai: Frame, largura: number)
	EstiloMenu.titulo(pai, "Guildas com mais pontos", UDim2.new(), largura)
	local colunas: { [string]: number } = { membros = largura - 250, pontos = largura - 118 }
	for nome, x in colunas do
		local rotulo = escrever(pai, "Coluna", if nome == "membros" then "Membros" else "Pontos", 18, UDim2.fromOffset(x, 38), UDim2.fromOffset(110, 26), Enum.TextXAlignment.Right)
		rotulo.TextColor3 = EstiloMenu.APAGADO
	end
	for i = 1, Guildas.NO_RANKING do
		local botao = Instance.new("TextButton")
		botao.Name = "Guilda" .. i
		botao.Position = UDim2.fromOffset(0, 66 + (i - 1) * LINHA)
		botao.Size = UDim2.fromOffset(largura, LINHA)
		botao.BackgroundTransparency = 1
		botao.AutoButtonColor = false
		botao.Text = ""
		botao.Visible = false
		Blocos.semMoldura(botao)
		botao.Parent = pai
		local faixa = quadro(botao, "Faixa", UDim2.new(), UDim2.fromScale(1, 1), EstiloMenu.OURO)
		faixa.BackgroundTransparency = 0.7
		EstiloMenu.degrade(faixa, 0, { 0.2, 0.7, 1 })
		local function texto(nome: string, tamanho: number, x: number, espaco: number, lado: Enum.TextXAlignment?): TextLabel
			return escrever(botao, nome, "", tamanho, UDim2.fromOffset(x, 0), UDim2.fromOffset(espaco, LINHA), lado)
		end
		local linha: Linha = {
			botao = botao,
			faixa = faixa,
			lugar = texto("Lugar", 24, 0, 40, Enum.TextXAlignment.Center),
			nome = texto("Nome", 24, 56, largura - 300),
			membros = texto("Membros", 22, colunas.membros, 110, Enum.TextXAlignment.Right),
			pontos = texto("Pontos", 24, colunas.pontos, 110, Enum.TextXAlignment.Right),
			guilda = "",
		}
		linha.lugar.Text = tostring(i)
		linha.lugar.TextColor3 = if i <= 3 then EstiloMenu.OURO else EstiloMenu.APAGADO
		EstiloMenu.fio(botao, UDim2.new(0, 0, 1, 0), UDim.new(1, 0)).BackgroundTransparency = 0.82
		linhas[i] = linha

		local function focar(emFoco: boolean)
			linha.nome.TextColor3 = if emFoco or linha.faixa.Visible then EstiloMenu.LUZ else EstiloMenu.TEXTO
		end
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
		botao.Activated:Connect(function()
			if semGuilda.Visible then
				campos.Entrar.Text = linha.guilda
			end
		end)
	end
	avisoRanking = escrever(pai, "Aviso", "Carregando...", 22, UDim2.fromOffset(0, 200), UDim2.fromOffset(largura, 30), Enum.TextXAlignment.Center)
	avisoRanking.TextColor3 = EstiloMenu.APAGADO
end

function TelaGuilda.montar(pagina: Frame, largura: number, altura: number)
	semGuilda = vazio(pagina, "SemGuilda", 0, COLUNA, altura)
	comGuilda = vazio(pagina, "ComGuilda", 0, COLUNA, altura)
	semGuilda.Visible, comGuilda.Visible = false, false -- até o servidor dizer qual das duas
	montarSemGuilda(semGuilda)
	montarComGuilda(comGuilda)
	recado = escrever(pagina, "Recado", "", 21, UDim2.fromOffset(8, 440), UDim2.fromOffset(COLUNA - 16, 52))
	recado.TextWrapped = true
	recado.TextYAlignment = Enum.TextYAlignment.Top
	montarRanking(vazio(pagina, "Ranking", COLUNA + VAO, largura - COLUNA - VAO, altura), largura - COLUNA - VAO)
	local divisa = quadro(pagina, "Divisa", UDim2.fromOffset(COLUNA + VAO / 2, 0), UDim2.fromOffset(2, altura - 20), EstiloMenu.OURO)
	divisa.BackgroundTransparency = 0.8
end

-- A aba apareceu
function TelaGuilda.abrir()
	task.spawn(pedir, "Ver", nil, if minha or semGuilda.Visible then "" else "Carregando...", "")
end

-- O menu fechou ou mudou de aba
function TelaGuilda.fechar()
	for _, campo in campos do
		campo:ReleaseFocus()
	end
	pararDePerguntar()
end

return TelaGuilda
