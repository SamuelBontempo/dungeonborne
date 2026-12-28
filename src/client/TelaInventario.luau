--!strict
-- TelaInventario: os espaços de equipamento (coluna da esquerda do menu) e a mochila (aba
-- INVENTÁRIO). Lê o Attribute "Inventario" do Player e pede as mudanças pelo InventarioEvent; quem
-- decide é o servidor. As regras são as mesmas dos dois lados (Inventario).
-- Clique seleciona, dois cliques ou o botão direito equipam, e dá para arrastar.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local Inventario = require(ReplicatedStorage:WaitForChild("Inventario")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local RPGConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RPGConfig")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local Icones = require(script.Parent:WaitForChild("Icones")) :: any
local Miniatura = require(script.Parent:WaitForChild("Miniatura")) :: any

local COLUNAS = 6
local FOLGA = 9
local ARRASTAR = 8 -- pixels até o clique virar arrasto
local DOIS_CLIQUES = 0.35
local TEMPO_AVISO = 1.6
local COR_VAZIA = Color3.fromHex("3A3D50")
local DICA = "Dois cliques equipam o item. Também dá para arrastar até o espaço dele."

local quadro, texto = Blocos.quadro, Blocos.texto
local escrever = EstiloMenu.escrever
local jogador = Players.LocalPlayer

type Casa = {
	botao: TextButton,
	borda: Frame,
	miolo: Frame,
	escala: UIScale,
	silhueta: Frame?,
	quantidade: TextLabel,
	espaco: string?, -- casa de equipamento
	posicao: number?, -- casa da mochila
	id: string?,
	figura: GuiObject?,
	emFoco: boolean,
}

local TelaInventario = {}

local casas: { Casa } = {}
local dados: any = nil
local escolhida: Casa? = nil
local arrasto: { casa: Casa, inicio: Vector2, input: InputObject, fantasma: Frame? }? = nil
local ultimoClique: { casa: Casa, quando: number }? = nil
local ignorarCliqueAte = 0
local avisoAte = 0
local contagem: TextLabel? = nil
local detalhe: any = nil
local podeUsar: () -> boolean = function()
	return true
end

local function ler(): any
	local ok, lido = pcall(function()
		return HttpService:JSONDecode(jogador:GetAttribute("Inventario") :: any)
	end)
	return if ok and type(lido) == "table" then lido else { mochila = {}, equipados = {} }
end

function TelaInventario.equipados(): { [string]: string }
	return (dados or ler()).equipados
end

local function pedir(...: any)
	local evento = ReplicatedStorage:FindFirstChild("InventarioEvent")
	if evento and evento:IsA("RemoteEvent") then
		evento:FireServer(...)
	end
end

--------------------------------------------------------------------------------
-- CASAS
--------------------------------------------------------------------------------

-- Espaço em que o item da casa poderia ser equipado
local function espacoDe(casa: Casa?): string?
	local item = casa and Itens.obter(casa.id)
	return item and item.espaco
end

local function pintar(casa: Casa)
	local cor = if casa.id then Itens.cor(casa.id) else COR_VAZIA
	local ativa = if arrasto and arrasto.fantasma then arrasto.casa else escolhida
	-- O espaço certo acende quando o item está escolhido ou sendo arrastado
	local destino = casa.espaco ~= nil and ativa ~= nil and ativa.espaco == nil and espacoDe(ativa) == casa.espaco
	if casa == escolhida then
		casa.borda.BackgroundColor3 = Blocos.TEXTO
	elseif destino then
		casa.borda.BackgroundColor3 = EstiloMenu.OURO
	else
		casa.borda.BackgroundColor3 = if casa.emFoco then cor:Lerp(Color3.new(1, 1, 1), 0.35) else cor
	end
	casa.miolo.BackgroundColor3 = if casa.id then EstiloMenu.FUNDO:Lerp(cor, 0.2) else EstiloMenu.FUNDO
end

local function pintarTodas()
	for _, casa in casas do
		pintar(casa)
	end
end

local function preencher(casa: Casa, id: string?, n: number)
	casa.quantidade.Text = if n > 1 then tostring(n) else ""
	if casa.id == id then
		return
	end
	casa.id = id
	if casa.figura then
		casa.figura:Destroy()
		casa.figura = nil
	end
	if casa.silhueta then
		casa.silhueta.Visible = id == nil
	end
	if id then
		casa.figura = Miniatura.nova(casa.miolo, id) or texto(casa.miolo, "SemModelo", "?", 30)
		casa.escala.Scale = 1.14
		TweenService:Create(casa.escala, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

--------------------------------------------------------------------------------
-- DETALHE DO ITEM
--------------------------------------------------------------------------------

local function textoDoBonus(bonus: { [string]: number }): { { texto: string, bom: boolean } }
	local partes = {}
	for _, status in RPGConfig.Stats do
		local valor = bonus[status.Name]
		if valor and valor ~= 0 then
			table.insert(partes, { texto = `{status.Name} {if valor > 0 then "+" else ""}{valor}`, bom = valor > 0 })
		end
	end
	return partes
end

local function mostrarDetalhe()
	if not detalhe then
		return
	end
	local id = escolhida and escolhida.id
	local item = Itens.obter(id)
	if detalhe.id ~= id then
		detalhe.id = id
		if detalhe.figura then
			detalhe.figura:Destroy()
		end
		detalhe.figura = if id then Miniatura.nova(detalhe.vitrine, id) else nil
	end
	detalhe.botao.botao.Visible = item ~= nil and item.espaco ~= nil
	for _, rotulo in detalhe.bonus do
		rotulo.Text = ""
	end
	if not item then
		detalhe.nome.Text = "NENHUM ITEM ESCOLHIDO"
		detalhe.nome.TextColor3 = EstiloMenu.APAGADO
		detalhe.tipo.Text = ""
		detalhe.descricao.Text = DICA
		detalhe.vitrine.BackgroundColor3 = EstiloMenu.FUNDO
		return
	end
	local cor = Itens.cor(id :: string)
	local raridade = Itens.RARIDADES[item.raridade] or Itens.RARIDADES.Comum
	detalhe.nome.Text = item.nome
	detalhe.nome.TextColor3 = cor:Lerp(Color3.new(1, 1, 1), 0.25)
	detalhe.tipo.Text = raridade.nome .. (if item.espaco then " - " .. Itens.nomeDoEspaco(item.espaco) else "")
	detalhe.descricao.Text = item.descricao
	detalhe.vitrine.BackgroundColor3 = EstiloMenu.FUNDO:Lerp(cor, 0.2)
	detalhe.textoBotao.Text = if escolhida and escolhida.espaco then "GUARDAR" else "EQUIPAR"
	for i, parte in textoDoBonus(item.bonus or {}) do
		local rotulo = detalhe.bonus[i]
		if rotulo then
			rotulo.Text = parte.texto
			rotulo.TextColor3 = if parte.bom then EstiloMenu.BOM else EstiloMenu.RUIM
		end
	end
end

local function escolher(casa: Casa?)
	escolhida = if casa and casa.id then casa else nil
	pintarTodas()
	mostrarDetalhe()
end

local function avisar(mensagem: string)
	if not detalhe then
		return
	end
	avisoAte = os.clock() + TEMPO_AVISO
	detalhe.descricao.Text = mensagem
	detalhe.descricao.TextColor3 = EstiloMenu.RUIM
	task.delay(TEMPO_AVISO, function()
		if os.clock() >= avisoAte - 0.05 then
			detalhe.descricao.TextColor3 = EstiloMenu.APAGADO
			mostrarDetalhe()
		end
	end)
end

--------------------------------------------------------------------------------
-- AÇÕES
--------------------------------------------------------------------------------

-- Equipa o item da mochila ou guarda o que está equipado
local function usar(casa: Casa)
	if casa.espaco and casa.id then
		if table.find(dados.mochila, false) then
			pedir("Desequipar", casa.espaco)
		else
			avisar("A mochila está cheia.")
		end
	elseif casa.posicao and espacoDe(casa) then
		pedir("Equipar", casa.posicao)
	end
end

local function largar(origem: Casa, destino: Casa)
	if origem == destino then
		return
	elseif origem.posicao and destino.posicao then
		pedir("Mover", origem.posicao, destino.posicao)
	elseif origem.posicao then
		if espacoDe(origem) == destino.espaco then
			pedir("Equipar", origem.posicao)
		else
			avisar("Este item não serve nesse espaço.")
		end
	elseif destino.posicao then
		-- Em cima de um item que não serve no lugar, vai para a primeira posição vazia
		if destino.id and espacoDe(destino) ~= origem.espaco then
			usar(origem)
		else
			pedir("Desequipar", origem.espaco, destino.posicao)
		end
	end
end

local function clicou(casa: Casa, input: InputObject?)
	if not podeUsar() or os.clock() < ignorarCliqueAte or (arrasto and arrasto.fantasma) then
		return
	end
	local agora = os.clock()
	local anterior = ultimoClique
	ultimoClique = { casa = casa, quando = agora }
	local controle = input ~= nil and input.UserInputType.Name:find("Gamepad", 1, true) ~= nil
	local repetiu = anterior ~= nil and anterior.casa == casa and agora - anterior.quando < DOIS_CLIQUES
	-- No controle não há pressa: o segundo aperto no mesmo item já equipa
	if casa.id and (repetiu or (controle and casa == escolhida)) then
		ultimoClique = nil
		usar(casa)
	else
		escolher(casa)
	end
end

local function posicaoDe(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

local function casaEm(ponto: Vector2): Casa?
	for _, casa in casas do
		local canto, tamanho = casa.botao.AbsolutePosition, casa.botao.AbsoluteSize
		if ponto.X >= canto.X and ponto.Y >= canto.Y and ponto.X <= canto.X + tamanho.X and ponto.Y <= canto.Y + tamanho.Y then
			return casa
		end
	end
	return nil
end

local function cancelarArrasto()
	local atual = arrasto
	arrasto = nil
	if atual and atual.fantasma then
		atual.fantasma:Destroy()
		ignorarCliqueAte = os.clock() + 0.1
		pintarTodas()
	end
end

-- Repassados pelo menu: o arrasto continua com o mouse fora da casa
function TelaInventario.moveu(input: InputObject)
	local atual = arrasto
	if not atual or not (input == atual.input or input.UserInputType == Enum.UserInputType.MouseMovement) then
		return
	end
	local ponto = posicaoDe(input)
	local casa = atual.casa
	local gui = casa.botao:FindFirstAncestorOfClass("ScreenGui")
	if not atual.fantasma then
		if (ponto - atual.inicio).Magnitude < ARRASTAR or not casa.id or not gui then
			return
		end
		local lado = casa.botao.AbsoluteSize.X
		local fantasma = quadro(gui, "Arrastando", UDim2.new(), UDim2.fromOffset(lado, lado), EstiloMenu.FUNDO)
		fantasma.AnchorPoint = Vector2.new(0.5, 0.5)
		fantasma.BackgroundTransparency = 1
		fantasma.ZIndex = 20
		local figura = Miniatura.nova(fantasma, casa.id) or texto(fantasma, "SemModelo", "?", 30)
		figura.ZIndex = 20
		atual.fantasma = fantasma
		pintarTodas()
	end
	local fantasma = atual.fantasma
	if fantasma and gui then
		-- A posição do mouse não conta a barra do topo; a do ScreenGui já vem com o mesmo desconto
		local lugar = ponto - gui.AbsolutePosition
		fantasma.Position = UDim2.fromOffset(lugar.X, lugar.Y)
	end
end

function TelaInventario.soltou(input: InputObject)
	local atual = arrasto
	if not atual or not (input == atual.input or input.UserInputType == Enum.UserInputType.MouseButton1) then
		return
	end
	local arrastou = atual.fantasma ~= nil
	cancelarArrasto()
	local destino = casaEm(posicaoDe(input))
	if arrastou and destino then
		largar(atual.casa, destino)
	end
end

--------------------------------------------------------------------------------
-- MONTAGEM
--------------------------------------------------------------------------------

local function novaCasa(pai: Instance, nome: string, x: number, y: number, lado: number): Casa
	local botao = Instance.new("TextButton")
	botao.Name = nome
	botao.AnchorPoint = Vector2.new(0.5, 0.5) -- para o "pulo" crescer do centro
	botao.Position = UDim2.fromOffset(x + lado / 2, y + lado / 2)
	botao.Size = UDim2.fromOffset(lado, lado)
	botao.BackgroundColor3 = Blocos.ESCURO
	botao.BorderSizePixel = 0
	botao.AutoButtonColor = false
	botao.Text = ""
	Blocos.semMoldura(botao)
	botao.Parent = pai
	local escala = Instance.new("UIScale")
	escala.Parent = botao

	local borda = quadro(botao, "Borda", UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6), COR_VAZIA)
	local miolo = quadro(borda, "Miolo", UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6), EstiloMenu.FUNDO)
	-- Sombra em cima: a casa parece funda na pedra
	quadro(miolo, "Sombra", UDim2.new(), UDim2.new(1, 0, 0, 5), Color3.new()).BackgroundTransparency = 0.6
	local quantidade = escrever(botao, "Quantidade", "", 16, UDim2.new(0, 0, 1, -28), UDim2.new(1, -10, 0, 20), Enum.TextXAlignment.Right)
	quantidade.TextStrokeTransparency = 0.2
	quantidade.ZIndex = 3

	local casa: Casa = {
		botao = botao, borda = borda, miolo = miolo, escala = escala, quantidade = quantidade, emFoco = false,
	}
	table.insert(casas, casa)

	local function focar(emFoco: boolean)
		casa.emFoco = emFoco
		pintar(casa)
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
	botao.Activated:Connect(function(input)
		clicou(casa, input)
	end)
	botao.InputBegan:Connect(function(input)
		if not podeUsar() then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			usar(casa)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			cancelarArrasto()
			arrasto = { casa = casa, inicio = posicaoDe(input), input = input }
		end
	end)
	return casa
end

-- Uma casa por espaço: a primeira metade na coluna da esquerda, a outra na da direita
function TelaInventario.montarEquipamento(pai: Instance, largura: number, y: number, lado: number, passo: number)
	local porColuna = math.ceil(#Itens.ESPACOS / 2)
	for i, espaco in Itens.ESPACOS do
		local x = if i <= porColuna then 0 else largura - lado
		local topo = y + (i - 1) % porColuna * passo
		local casa = novaCasa(pai, "Equipado" .. espaco.id, x, topo, lado)
		casa.espaco = espaco.id
		local px = 5
		local desenho = Icones.desenhar(casa.miolo, espaco.id, UDim2.new(0.5, -Icones.LADO * px / 2, 0.5, -Icones.LADO * px / 2), px)
		casa.silhueta = desenho
		local rotulo = escrever(pai, "Nome", espaco.nome, 13, UDim2.fromOffset(x - 10, topo + lado + 3), UDim2.fromOffset(lado + 20, 16), Enum.TextXAlignment.Center)
		rotulo.TextColor3 = EstiloMenu.APAGADO
	end
end

function TelaInventario.montarMochila(pagina: Instance, largura: number, altura: number, usavel: () -> boolean)
	podeUsar = usavel
	EstiloMenu.titulo(pagina, "MOCHILA", 0, largura, 90)
	contagem = escrever(pagina, "Contagem", "", 18, UDim2.new(), UDim2.fromOffset(largura, 20), Enum.TextXAlignment.Right)

	local lado = (largura - FOLGA * (COLUNAS - 1)) // COLUNAS
	local passo = (largura - lado) / (COLUNAS - 1) -- a última coluna encosta na borda
	for i = 1, Inventario.CAPACIDADE do
		local casa = novaCasa(pagina, "Mochila" .. i, (i - 1) % COLUNAS * passo, 32 + (i - 1) // COLUNAS * passo, lado)
		casa.posicao = i
	end

	local topo = 32 + math.ceil(Inventario.CAPACIDADE / COLUNAS) * passo + 5
	local tamanho = altura - topo
	local cartao = EstiloMenu.cartao(pagina, "Detalhe", UDim2.fromOffset(0, topo), UDim2.fromOffset(largura, tamanho))
	local vitrine = quadro(cartao, "Vitrine", UDim2.fromOffset(0, 0), UDim2.fromOffset(tamanho - 10, tamanho - 10), EstiloMenu.FUNDO)
	local x = tamanho + 4
	local livre = largura - 10 - x - 10
	local nome = escrever(cartao, "Nome", "", 18, UDim2.fromOffset(x, 10), UDim2.fromOffset(livre, 20))
	local tipo = escrever(cartao, "Tipo", "", 13, UDim2.fromOffset(x, 32), UDim2.fromOffset(livre, 14))
	tipo.TextColor3 = EstiloMenu.APAGADO
	local descricao = escrever(cartao, "Descricao", "", 14, UDim2.fromOffset(x, 51), UDim2.fromOffset(livre - 142, 36))
	descricao.TextColor3 = EstiloMenu.APAGADO
	descricao.TextWrapped = true
	descricao.TextYAlignment = Enum.TextYAlignment.Top
	local bonus = {}
	for i = 1, 4 do
		table.insert(bonus, escrever(cartao, "Bonus" .. i, "", 16, UDim2.fromOffset(x + (i - 1) * 74, tamanho - 34), UDim2.fromOffset(74, 18)))
	end
	local botao = Blocos.botao(cartao, "Usar", 126, 34, 6, Blocos.BRASA, podeUsar)
	botao.botao.Position = UDim2.new(1, -140, 1, -54)
	local textoBotao = texto(botao.face, "Texto", "EQUIPAR", 16)
	botao.botao.Activated:Connect(function()
		if podeUsar() and escolhida then
			usar(escolhida)
		end
	end)
	detalhe = {
		vitrine = vitrine, nome = nome, tipo = tipo, descricao = descricao, bonus = bonus,
		botao = botao, textoBotao = textoBotao,
	}
end

--------------------------------------------------------------------------------
-- ATUALIZAÇÃO
--------------------------------------------------------------------------------

-- Lê o inventário de novo. O item escolhido continua escolhido se só mudou de lugar
function TelaInventario.atualizar()
	local antes = escolhida
	local idAntes = antes and antes.id
	local espacoAntes = espacoDe(antes)
	dados = ler()
	local ocupadas = 0
	for _, casa in casas do
		if casa.espaco then
			preencher(casa, dados.equipados[casa.espaco], 1)
		else
			local pilha = dados.mochila[casa.posicao :: number]
			preencher(casa, if pilha then pilha.id else nil, if pilha then pilha.n else 0)
			if pilha then
				ocupadas += 1
			end
		end
	end
	if contagem then
		contagem.Text = `{ocupadas} / {Inventario.CAPACIDADE}`
	end
	if arrasto and arrasto.fantasma then
		cancelarArrasto() -- o item pode não estar mais lá
	end

	local agora = antes
	if antes and antes.id ~= idAntes then
		agora = nil
		for _, casa in casas do
			if casa.id == idAntes and (casa.espaco == nil or casa.espaco == espacoAntes) then
				agora = casa
				break
			end
		end
	end
	escolher(agora)
end

function TelaInventario.fechar()
	cancelarArrasto()
	ultimoClique = nil
	escolher(nil)
end

return TelaInventario
