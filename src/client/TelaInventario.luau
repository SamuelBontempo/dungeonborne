--!strict
-- TelaInventario: os espaços de equipamento (coluna da esquerda do menu) e a mochila (aba
-- INVENTÁRIO). Lê o Attribute "Inventario" do Player e pede as mudanças pelo InventarioEvent; quem
-- decide é o servidor. As regras são as mesmas dos dois lados (Inventario).
-- Clique seleciona, dois cliques ou o botão direito equipam, e dá para arrastar.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Arco = require(ReplicatedStorage:WaitForChild("Arco")) :: any
local Armadura = require(ReplicatedStorage:WaitForChild("Armadura")) :: any
local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local CustosVigor = require(ReplicatedStorage:WaitForChild("CustosVigor")) :: any
local Inventario = require(ReplicatedStorage:WaitForChild("Inventario")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local Qualidade = require(ReplicatedStorage:WaitForChild("Qualidade")) :: any
local Golpes = require(ReplicatedStorage:WaitForChild("Golpes")) :: any
local Status = require(ReplicatedStorage:WaitForChild("Status")) :: any
local RPGConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RPGConfig")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local Icones = require(script.Parent:WaitForChild("Icones")) :: any
local Miniatura = require(script.Parent:WaitForChild("Miniatura")) :: any

local COLUNAS, FILEIRAS = 4, 6 -- à vista; o resto da mochila rola
local TOPO_CASAS = 70 -- abaixo do título e da linha de ordenar
local FOLGA = 4 -- em volta das casas, para o contorno não ser cortado
local LARGURA_MOCHILA = 330
local VAO = 40 -- entre a mochila e o detalhe
local VITRINE = 196 -- altura do desenho do item no detalhe
-- Da ficha: até LINHAS_COMUNS cabem sem encolher a vitrine; depois de LINHAS_VITRINE a descrição desce
local LINHAS, LINHAS_VITRINE, LINHAS_COMUNS, ALTURA_LINHA = 11, 9, 5, 23
local DESCRICAO = 384 -- onde começa a descrição do item
local ARRASTAR = 8 -- pixels até o clique virar arrasto
local DOIS_CLIQUES = 0.35
local TEMPO_AVISO = 1.6
local COR_VAZIA = Color3.fromHex("4A4232")

local quadro = Blocos.quadro
local escrever = EstiloMenu.escrever
local jogador = Players.LocalPlayer

type Casa = {
	botao: TextButton,
	miolo: Frame,
	traco: UIStroke,
	brilho: Frame,
	escala: UIScale,
	silhueta: Frame?,
	quantidade: TextLabel,
	espaco: string?, -- casa de equipamento
	posicao: number?, -- casa da mochila
	id: string?,
	q: number?, -- qualidade do item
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
local rolagem: ScrollingFrame? = nil -- as casas da mochila
local detalhe: any = nil
-- Ordenar: um texto por critério. "ordem" é a última pedida; a seta só aparece enquanto a mochila segue nela
type Ordenador = { id: string, botao: TextButton, seta: { Frame }, emFoco: boolean }
local ordenadores: { Ordenador } = {}
local ordem: { id: string, invertido: boolean }? = nil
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
	return Inventario.ids((dados or ler()).equipados)
end

-- Os mesmos, com os números de cada um
function TelaInventario.vestidos(): { any }
	return Inventario.vestidos((dados or ler()).equipados)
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

-- O item da casa serve no espaço? O de duas mãos vai em qualquer uma das duas
local function serve(casa: Casa?, espaco: string?): boolean
	local item = casa and Itens.obter(casa.id)
	return item ~= nil and espaco ~= nil and (item.espaco == espaco or (item.duasMaos == true and espaco == "MaoEsquerda"))
end

local function podeEquipar(id: string?): boolean
	return Status.podeUsar(jogador, Itens.obter(id), RPGConfig.Atributos)
end

local function pintar(casa: Casa)
	-- Vermelho = o jogador ainda não cumpre os requisitos
	local cor = if not casa.id then COR_VAZIA elseif podeEquipar(casa.id) then Itens.cor(casa.id) else EstiloMenu.RUIM
	local ativa = if arrasto and arrasto.fantasma then arrasto.casa else escolhida
	-- O espaço certo acende quando o item está escolhido ou sendo arrastado
	local destino = casa.espaco ~= nil and ativa ~= nil and ativa.espaco == nil and serve(ativa, casa.espaco)
	local acesa = casa == escolhida or destino
	if acesa then
		casa.traco.Color = if casa == escolhida then EstiloMenu.LUZ else EstiloMenu.OURO
	elseif casa.emFoco then
		casa.traco.Color = EstiloMenu.OURO
	else
		casa.traco.Color = if casa.id then COR_VAZIA:Lerp(cor, 0.45) else COR_VAZIA
	end
	casa.traco.Thickness = if acesa then 2 else 1
	-- A luz sobe do pé da casa: dourada se acesa, senão na cor da raridade
	casa.brilho.BackgroundColor3 = if acesa or casa.emFoco then EstiloMenu.OURO else cor
	casa.brilho.Visible = acesa or casa.emFoco or casa.id ~= nil
end

local function pintarTodas()
	for _, casa in casas do
		pintar(casa)
	end
end

-- Item sem modelo aparece como "?"
local function semModelo(pai: Instance): TextLabel
	return escrever(pai, "SemModelo", "?", 34, UDim2.new(), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center)
end

-- "soltas" = desenhos que saíram de outras casas, por item: mudar de lugar não monta o modelo de novo
local function preencher(casa: Casa, id: string?, n: number, q: number?, soltas: { [string]: { GuiObject } })
	-- No canto, a qualidade do equipamento ou quantos há na pilha
	casa.q = q
	casa.quantidade.Text = if q then `{q}%` elseif n > 1 then tostring(n) else ""
	casa.quantidade.TextSize = if q then 15 else 18
	casa.quantidade.TextColor3 = if q then Qualidade.grau(q).cor else EstiloMenu.TEXTO
	if casa.id == id then
		return
	end
	casa.id = id
	if casa.silhueta then
		casa.silhueta.Visible = id == nil
	end
	if id then
		local pronta = soltas[id] and table.remove(soltas[id])
		if pronta then
			pronta.Parent = casa.miolo
		end
		casa.figura = pronta or Miniatura.nova(casa.miolo, id) or semModelo(casa.miolo)
		casa.escala.Scale = 1.08
		TweenService:Create(casa.escala, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

--------------------------------------------------------------------------------
-- DETALHE DO ITEM
--------------------------------------------------------------------------------

local nomes: { [string]: string } = {}
for _, status in RPGConfig.Stats do
	nomes[status.Name] = status.Nome
end

-- Uma casa decimal, só quando ela diz alguma coisa
local function semZero(valor: number): string
	return (string.gsub(EstiloMenu.decimal(valor), ",0$", ""))
end

-- As linhas do detalhe: dano e notas da arma, o que o escudo segura, bônus e o que ela exige. "bom" nil = cor comum
local function ficha(item: any): { { nome: string, valor: string, bom: boolean? } }
	local lista = {}
	if item.arco then
		table.insert(lista, { nome = "Dano da flecha", valor = EstiloMenu.decimal(Arco.dano(jogador, item)) })
		table.insert(lista, { nome = "Tiro carregado", valor = EstiloMenu.decimal(Arco.dano(jogador, item, true)) })
		table.insert(lista, { nome = "Dano corpo a corpo", valor = EstiloMenu.decimal(Golpes.Arco1.dano * Status.dano(jogador, item)) })
	elseif item.arma then
		table.insert(lista, { nome = "Dano do golpe leve", valor = EstiloMenu.decimal(Golpes[if item.foice then "Foice1" else "Leve1"].dano * Status.dano(jogador, item)) })
	end
	if item.escala then
		local notas = {}
		for _, atributo in RPGConfig.Atributos do
			if item.escala[atributo] then
				table.insert(notas, `{nomes[atributo]} {item.escala[atributo]}`)
			end
		end
		table.insert(lista, { nome = "Aproveita", valor = table.concat(notas, ", ") })
	end
	if item.vida then
		table.insert(lista, { nome = "Vida máxima", valor = "+" .. semZero(item.vida), bom = true })
	end
	if item.escudo then
		table.insert(lista, { nome = "Dano segurado no bloqueio", valor = `{semZero(item.escudo.segura * 100)}%`, bom = true })
		local gasto = semZero((1 - CustosVigor.vezesBloqueio(item)) * 100)
		table.insert(lista, { nome = "Vigor gasto ao bloquear", valor = `-{gasto}%`, bom = true })
		table.insert(lista, { nome = "Dano sem espada", valor = EstiloMenu.decimal(Golpes.So1.dano * Status.dano(jogador, item.escudo)) })
	end
	local peca = Armadura.daPeca(item)
	for _, efeito in Armadura.EFEITOS do
		local valor = peca[efeito.id]
		if valor then
			local mostra = if efeito.menos then -valor else valor
			table.insert(lista, {
				nome = efeito.nome,
				valor = `{if mostra > 0 then "+" else "-"}{semZero(math.abs(mostra) * 100)}%`,
				bom = if efeito.ruim then valor < 0 else valor > 0,
			})
		end
	end
	for _, atributo in RPGConfig.Atributos do
		local valor = item.bonus and item.bonus[atributo] or 0
		if valor ~= 0 then
			table.insert(lista, { nome = nomes[atributo], valor = `{if valor > 0 then "+" else ""}{valor}`, bom = valor > 0 })
		end
	end
	for _, requisito in Status.requisitos(jogador, item, RPGConfig.Atributos) do
		local tem = requisito.tem >= requisito.precisa
		table.insert(lista, {
			nome = "Exige " .. nomes[requisito.atributo],
			valor = if tem then tostring(requisito.precisa) else `{math.floor(requisito.tem)} / {requisito.precisa}`,
			bom = tem,
		})
	end
	return lista
end

local function mostrarDetalhe()
	if not detalhe then
		return
	end
	local id = escolhida and escolhida.id
	local q = escolhida and escolhida.q
	local item = Itens.obter(id, q)
	if detalhe.id ~= id then
		detalhe.id = id
		if detalhe.figura then
			detalhe.figura:Destroy()
		end
		detalhe.figura = if id then Miniatura.nova(detalhe.vitrine, id) else nil
	end
	detalhe.vazio.Visible = item == nil
	detalhe.conteudo.Visible = item ~= nil
	if not item then
		return
	end
	local cor = Itens.cor(id :: string)
	local raridade = Itens.RARIDADES[item.raridade] or Itens.RARIDADES.Comum
	detalhe.nome.Text = item.nome
	detalhe.tipo.Text = raridade.nome
		.. (if item.espaco then "  ·  " .. (if item.duasMaos then "Duas mãos" else Itens.nomeDoEspaco(item.espaco)) else "")
		.. (if item.classe then "  ·  " .. Armadura.CLASSES[item.classe].nome else "")
	detalhe.tipo.TextColor3 = cor:Lerp(EstiloMenu.TEXTO, 0.3)
	detalhe.descricao.Text = item.descricao
	local grau = q and Qualidade.grau(q)
	detalhe.grau.Text = if grau then grau.nome else ""
	detalhe.qualidade.Text = if grau then `{q}%` else ""
	if grau then
		detalhe.grau.TextColor3 = grau.cor
		detalhe.qualidade.TextColor3 = grau.cor
	end
	detalhe.vitrine.BackgroundColor3 = cor
	detalhe.botao.Visible = item.espaco ~= nil
	detalhe.botao.Text = if escolhida and escolhida.espaco then "Guardar" else "Equipar"

	local lista = ficha(item)
	-- Ficha comprida, como a da armadura: a vitrine cede o lugar das linhas a mais
	local vitrine = VITRINE - math.max(math.min(#lista, LINHAS_VITRINE) - LINHAS_COMUNS, 0) * ALTURA_LINHA
	detalhe.vitrine.Size = UDim2.new(1, 0, 0, vitrine)
	detalhe.risco.Position = UDim2.fromOffset(0, 62 + vitrine)
	local descricao = DESCRICAO + math.max(#lista - LINHAS_VITRINE, 0) * ALTURA_LINHA
	detalhe.riscoDescricao.Position = UDim2.fromOffset(0, descricao)
	detalhe.descricao.Position = UDim2.fromOffset(8, descricao + 10)
	for i, linha in detalhe.linhas do
		local info = lista[i]
		linha.quadro.Position = UDim2.fromOffset(0, 69 + vitrine + (i - 1) * ALTURA_LINHA)
		linha.quadro.Visible = info ~= nil
		if info then
			linha.nome.Text = info.nome
			linha.valor.Text = info.valor
			linha.valor.TextColor3 = if info.bom == nil then EstiloMenu.TEXTO elseif info.bom then EstiloMenu.BOM else EstiloMenu.RUIM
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
	detalhe.aviso.Text = mensagem
	task.delay(TEMPO_AVISO, function()
		if os.clock() >= avisoAte - 0.05 then
			detalhe.aviso.Text = ""
		end
	end)
end

--------------------------------------------------------------------------------
-- AÇÕES
--------------------------------------------------------------------------------

local function equipar(casa: Casa)
	if podeEquipar(casa.id) and Inventario.semLugar(dados, casa.posicao) then
		avisar("A mochila está cheia: falta lugar para o escudo.")
	elseif podeEquipar(casa.id) then
		pedir("Equipar", casa.posicao)
	else
		escolher(casa) -- mostra em vermelho o que falta
		avisar("Você ainda não cumpre os requisitos.")
	end
end

-- Equipa o item da mochila ou guarda o que está equipado
local function usar(casa: Casa)
	if casa.espaco and casa.id then
		if table.find(dados.mochila, false) then
			pedir("Desequipar", Inventario.ocupa(dados.equipados, casa.espaco))
		else
			avisar("A mochila está cheia.")
		end
	elseif casa.posicao and espacoDe(casa) then
		equipar(casa)
	end
end

local function largar(origem: Casa, destino: Casa)
	if origem == destino then
		return
	elseif origem.posicao and destino.posicao then
		pedir("Mover", origem.posicao, destino.posicao)
	elseif origem.posicao then
		if serve(origem, destino.espaco) then
			equipar(origem)
		else
			avisar("Este item não serve nesse espaço.")
		end
	elseif destino.posicao then
		-- Em cima de um item que não serve no lugar, vai para a primeira posição vazia
		local espaco = Inventario.ocupa(dados.equipados, origem.espaco :: string)
		if destino.id and espacoDe(destino) ~= espaco then
			usar(origem)
		else
			pedir("Desequipar", espaco, destino.posicao)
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

local function dentro(gui: GuiObject, ponto: Vector2): boolean
	local canto, tamanho = gui.AbsolutePosition, gui.AbsoluteSize
	return ponto.X >= canto.X and ponto.Y >= canto.Y and ponto.X <= canto.X + tamanho.X and ponto.Y <= canto.Y + tamanho.Y
end

local function casaEm(ponto: Vector2): Casa?
	-- As casas roladas para fora da mochila continuam existindo, só não aparecem
	local naMochila = rolagem ~= nil and dentro(rolagem, ponto)
	for _, casa in casas do
		if (casa.espaco or naMochila) and dentro(casa.botao, ponto) then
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
		if rolagem then
			rolagem.ScrollingEnabled = true
		end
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
		-- No toque, para cima e para baixo rola a mochila; de lado arrasta o item
		local caminho = ponto - atual.inicio
		if casa.posicao and input.UserInputType == Enum.UserInputType.Touch and math.abs(caminho.Y) > math.abs(caminho.X) then
			arrasto = nil
			ignorarCliqueAte = os.clock() + 0.1
			return
		end
		if rolagem and input.UserInputType == Enum.UserInputType.Touch then
			rolagem.ScrollingEnabled = false
		end
		local lado = casa.botao.AbsoluteSize.X
		local fantasma = quadro(gui, "Arrastando", UDim2.new(), UDim2.fromOffset(lado, lado), EstiloMenu.FUNDO)
		fantasma.AnchorPoint = Vector2.new(0.5, 0.5)
		fantasma.BackgroundTransparency = 1
		fantasma.ZIndex = 20
		local figura = Miniatura.nova(fantasma, casa.id) or semModelo(fantasma)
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
-- ORDENAR
--------------------------------------------------------------------------------

-- A mochila ainda está na última ordem pedida? Equipar ou arrastar um item pode ter mudado isso
local function emOrdem(): boolean
	return ordem ~= nil and dados ~= nil and not Inventario.ordenar({ mochila = table.clone(dados.mochila) }, ordem.id, ordem.invertido)
end

local function pintarOrdem()
	local atual = if emOrdem() then ordem else nil
	for _, ordenador in ordenadores do
		local ativo = atual ~= nil and atual.id == ordenador.id
		ordenador.botao.TextColor3 = if ativo then EstiloMenu.LUZ elseif ordenador.emFoco then EstiloMenu.TEXTO else EstiloMenu.APAGADO
		for i, traco in ordenador.seta do
			traco.Visible = ativo
			-- Aponta para baixo na ordem normal e para cima na invertida
			local fileira = if atual and atual.invertido then #ordenador.seta - i else i - 1
			traco.Position = UDim2.new(1, i - 8, 0.5, fileira * 2 - 3)
		end
	end
end

-- De novo no mesmo critério inverte
local function ordenar(id: string)
	local inverter = ordem ~= nil and ordem.id == id and emOrdem() and not ordem.invertido
	ordem = { id = id, invertido = inverter }
	if rolagem then
		rolagem.CanvasPosition = Vector2.zero
	end
	pedir("Ordenar", id, inverter)
	pintarOrdem()
end

local function montarOrdem(pagina: Instance)
	local ALTURA, SETA = 26, 11 -- a seta fica no vão depois do texto
	local rotulo = escrever(pagina, "Ordenar", "Ordenar", 17, UDim2.fromOffset(0, 37), UDim2.fromOffset(60, ALTURA))
	rotulo.TextColor3 = EstiloMenu.OURO
	-- Vãos iguais entre os textos, do tamanho que a letra realmente ocupa
	local function alinhar()
		local escala = rotulo.AbsoluteSize.X / rotulo.Size.X.Offset
		if escala <= 0 then
			return
		end
		local ocupado = rotulo.TextBounds.X / escala
		local larguras = {}
		for i, ordenador in ordenadores do
			larguras[i] = ordenador.botao.TextBounds.X / escala + SETA
			ocupado += larguras[i]
		end
		local vao = math.max((LARGURA_MOCHILA - ocupado) / #ordenadores, 0)
		local x = rotulo.TextBounds.X / escala + vao
		for i, ordenador in ordenadores do
			ordenador.botao.Position = UDim2.fromOffset(x, 37)
			ordenador.botao.Size = UDim2.fromOffset(larguras[i], ALTURA)
			x += larguras[i] + vao
		end
	end
	for _, info in Inventario.ORDENS do
		local botao = Instance.new("TextButton")
		botao.Name = "Ordem" .. info.id
		botao.Position = UDim2.fromOffset(0, 37)
		botao.Size = UDim2.fromOffset(60, ALTURA)
		botao.BackgroundTransparency = 1
		botao.AutoButtonColor = false
		botao.FontFace = EstiloMenu.LETRA
		botao.Text = info.nome
		botao.TextSize = 17
		botao.TextXAlignment = Enum.TextXAlignment.Left
		Blocos.semMoldura(botao)
		botao.Parent = pagina

		local seta = {}
		for fileira = 1, 4 do
			seta[fileira] = quadro(botao, "Seta", UDim2.new(), UDim2.fromOffset(9 - fileira * 2, 2), EstiloMenu.LUZ)
		end
		local ordenador: Ordenador = { id = info.id, botao = botao, seta = seta, emFoco = false }
		table.insert(ordenadores, ordenador)
		local function focar(emFoco: boolean)
			ordenador.emFoco = emFoco
			pintarOrdem()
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
			if podeUsar() then
				ordenar(info.id)
			end
		end)
		botao:GetPropertyChangedSignal("TextBounds"):Connect(alinhar)
	end
	rotulo:GetPropertyChangedSignal("AbsoluteSize"):Connect(alinhar)
	alinhar()
	pintarOrdem()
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
	botao.BackgroundTransparency = 1
	botao.AutoButtonColor = false
	botao.Text = ""
	Blocos.semMoldura(botao)
	botao.Parent = pai
	local escala = Instance.new("UIScale")
	escala.Parent = botao

	local miolo = quadro(botao, "Miolo", UDim2.new(), UDim2.fromScale(1, 1), EstiloMenu.CASA)
	miolo.BackgroundTransparency = 0.25
	local traco = EstiloMenu.contorno(miolo, COR_VAZIA, 1)
	local brilho = quadro(miolo, "Brilho", UDim2.new(), UDim2.fromScale(1, 1), COR_VAZIA)
	EstiloMenu.degrade(brilho, 90, { 1, 0.9, 0.55 })
	local quantidade = escrever(botao, "Quantidade", "", 18, UDim2.new(0, 0, 1, -24), UDim2.new(1, -6, 0, 20), Enum.TextXAlignment.Right)
	quantidade.TextStrokeTransparency = 0.2
	quantidade.ZIndex = 3

	local casa: Casa = {
		botao = botao, miolo = miolo, traco = traco, brilho = brilho, escala = escala,
		quantidade = quantidade, emFoco = false,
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
		local px = 4
		local desenho = Icones.desenhar(casa.miolo, espaco.id, UDim2.new(0.5, -Icones.LADO * px / 2, 0.5, -Icones.LADO * px / 2), px)
		casa.silhueta = desenho
		local rotulo = escrever(pai, "Nome", espaco.nome, 17, UDim2.fromOffset(x - 20, topo + lado + 5), UDim2.fromOffset(lado + 40, 18), Enum.TextXAlignment.Center)
		rotulo.TextColor3 = EstiloMenu.APAGADO
	end
end

local function montarDetalhe(pagina: Instance, x: number, largura: number, altura: number)
	local area = quadro(pagina, "Detalhe", UDim2.fromOffset(x, 0), UDim2.fromOffset(largura, altura), EstiloMenu.CASA)
	area.BackgroundTransparency = 1
	local vazio = escrever(area, "Vazio", "Escolha um item", 22, UDim2.new(), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center)
	vazio.TextColor3 = EstiloMenu.APAGADO
	local conteudo = quadro(area, "Conteudo", UDim2.new(), UDim2.fromScale(1, 1), EstiloMenu.CASA)
	conteudo.BackgroundTransparency = 1

	local nome = escrever(conteudo, "Nome", "", 30, UDim2.new(), UDim2.new(1, 0, 0, 30))
	local tipo = escrever(conteudo, "Tipo", "", 18, UDim2.fromOffset(0, 32), UDim2.new(1, 0, 0, 20))
	EstiloMenu.linha(conteudo, UDim2.fromOffset(0, 60), largura)
	local vitrine = quadro(conteudo, "Vitrine", UDim2.fromOffset(0, 62), UDim2.new(1, 0, 0, VITRINE), EstiloMenu.CASA)
	EstiloMenu.degrade(vitrine, 90, { 1, 0.95, 0.78 })
	-- Por cima do desenho do item, que ocupa a vitrine toda
	local grau = escrever(vitrine, "Grau", "", 20, UDim2.fromOffset(8, 6), UDim2.new(1, -16, 0, 22))
	local qualidade = escrever(vitrine, "Qualidade", "", 20, UDim2.fromOffset(8, 6), UDim2.new(1, -16, 0, 22), Enum.TextXAlignment.Right)
	grau.ZIndex, qualidade.ZIndex = 3, 3
	local risco = EstiloMenu.linha(conteudo, UDim2.fromOffset(0, 62 + VITRINE), largura)

	local linhas = {}
	for i = 1, LINHAS do
		local linha = quadro(conteudo, "Linha" .. i, UDim2.fromOffset(0, 69 + VITRINE + (i - 1) * ALTURA_LINHA), UDim2.new(1, 0, 0, ALTURA_LINHA), EstiloMenu.CASA)
		linha.BackgroundTransparency = 1
		table.insert(linhas, {
			quadro = linha,
			nome = escrever(linha, "Nome", "", 19, UDim2.fromOffset(8, 0), UDim2.new(1, -16, 1, 0)),
			valor = escrever(linha, "Valor", "", 19, UDim2.fromOffset(8, 0), UDim2.new(1, -16, 1, 0), Enum.TextXAlignment.Right),
		})
	end
	local riscoDescricao = EstiloMenu.linha(conteudo, UDim2.fromOffset(0, DESCRICAO), largura)
	local descricao = escrever(conteudo, "Descricao", "", 20, UDim2.fromOffset(8, DESCRICAO + 10), UDim2.new(1, -16, 0, 66))
	descricao.TextColor3 = EstiloMenu.APAGADO
	descricao.TextWrapped = true
	descricao.TextYAlignment = Enum.TextYAlignment.Top
	local botao = EstiloMenu.botao(conteudo, "Usar", "Equipar", UDim2.new(0, 0, 1, -44), UDim2.new(1, 0, 0, 40))
	botao.Activated:Connect(function()
		if podeUsar() and escolhida then
			usar(escolhida)
		end
	end)
	local aviso = escrever(area, "Aviso", "", 18, UDim2.new(0, 0, 1, -72), UDim2.new(1, 0, 0, 20), Enum.TextXAlignment.Center)
	aviso.TextColor3 = EstiloMenu.RUIM

	detalhe = {
		vazio = vazio, conteudo = conteudo, vitrine = vitrine, risco = risco, riscoDescricao = riscoDescricao, nome = nome, tipo = tipo,
		grau = grau, qualidade = qualidade, descricao = descricao, linhas = linhas, botao = botao, aviso = aviso,
	}
end

function TelaInventario.montarMochila(pagina: Instance, largura: number, altura: number, usavel: () -> boolean)
	podeUsar = usavel
	EstiloMenu.titulo(pagina, "Mochila", UDim2.new(), LARGURA_MOCHILA)
	contagem = escrever(pagina, "Contagem", "", 20, UDim2.new(), UDim2.fromOffset(LARGURA_MOCHILA, 26), Enum.TextXAlignment.Right)
	montarOrdem(pagina)

	-- A última fileira à vista encosta no fim da página, e a última coluna no fim da mochila
	local passoY = (altura - TOPO_CASAS + 8) / FILEIRAS
	local lado = math.floor(passoY - 8)
	local passoX = (LARGURA_MOCHILA - lado) / (COLUNAS - 1)
	local fileiras = math.ceil(Inventario.CAPACIDADE / COLUNAS)
	local rolo = Instance.new("ScrollingFrame")
	rolo.Name = "Casas"
	rolo.Position = UDim2.fromOffset(-FOLGA, TOPO_CASAS - FOLGA)
	rolo.Size = UDim2.fromOffset(LARGURA_MOCHILA + FOLGA + 18, altura - TOPO_CASAS + 2 * FOLGA)
	rolo.CanvasSize = UDim2.fromOffset(0, fileiras * passoY - 8 + 2 * FOLGA)
	rolo.BackgroundTransparency = 1
	rolo.ScrollingDirection = Enum.ScrollingDirection.Y
	rolo.ElasticBehavior = Enum.ElasticBehavior.Never
	rolo.ScrollBarThickness = 4
	rolo.ScrollBarImageColor3 = EstiloMenu.OURO
	rolo.ScrollBarImageTransparency = 0.35
	rolo.Selectable = false
	rolo.BorderSizePixel = 0
	rolo.Parent = pagina
	rolagem = rolo
	for i = 1, Inventario.CAPACIDADE do
		local casa = novaCasa(rolo, "Mochila" .. i, FOLGA + (i - 1) % COLUNAS * passoX, FOLGA + (i - 1) // COLUNAS * passoY, lado)
		casa.posicao = i
	end
	montarDetalhe(pagina, LARGURA_MOCHILA + VAO, largura - LARGURA_MOCHILA - VAO, altura)
end

--------------------------------------------------------------------------------
-- ATUALIZAÇÃO
--------------------------------------------------------------------------------

-- Lê o inventário de novo. O item escolhido continua escolhido se só mudou de lugar
function TelaInventario.atualizar()
	local antes = escolhida
	local idAntes, qAntes = antes and antes.id, antes and antes.q
	local espacoAntes = espacoDe(antes)
	dados = ler()
	local ocupadas = 0
	local function conteudo(casa: Casa): (string?, number, number?)
		-- A arma de duas mãos aparece nas duas casas
		local pilha = if casa.espaco then dados.equipados[Inventario.ocupa(dados.equipados, casa.espaco)] else dados.mochila[casa.posicao :: number]
		if pilha then
			return pilha.id, pilha.n, pilha.q
		end
		return nil, 0, nil
	end
	local soltas: { [string]: { GuiObject } } = {}
	for _, casa in casas do
		local id = conteudo(casa)
		if casa.id and casa.id ~= id and casa.figura then
			casa.figura.Parent = nil
			soltas[casa.id] = soltas[casa.id] or {}
			table.insert(soltas[casa.id], casa.figura)
			casa.figura = nil
		end
	end
	for _, casa in casas do
		local id, n, q = conteudo(casa)
		preencher(casa, id, n, q, soltas)
		if casa.figura and casa.figura:IsA("ViewportFrame") then
			casa.figura.ImageTransparency = if casa.espaco and Inventario.ocupa(dados.equipados, casa.espaco) ~= casa.espaco then 0.6 else 0
		end
		if casa.posicao and id then
			ocupadas += 1
		end
	end
	for _, figuras in soltas do
		for _, figura in figuras do
			figura:Destroy()
		end
	end
	pintarOrdem()
	if contagem then
		contagem.Text = `{ocupadas} / {Inventario.CAPACIDADE}`
	end
	if arrasto and arrasto.fantasma then
		cancelarArrasto() -- o item pode não estar mais lá
	end

	local agora = antes
	if antes and (antes.id ~= idAntes or antes.q ~= qAntes) then
		agora = nil
		for _, casa in casas do
			if casa.id == idAntes and casa.q == qAntes and (casa.espaco == nil or casa.espaco == espacoAntes) then
				agora = casa
				break
			end
		end
	end
	escolher(agora)
end

-- Ao abrir o menu já aparece o detalhe de um item: a arma ou, sem ela, o primeiro que houver
function TelaInventario.escolherPrimeiro()
	local primeira: Casa? = nil
	for _, casa in casas do
		if casa.id and (not primeira or casa.espaco == "MaoDireita") then
			primeira = casa
		end
	end
	escolher(primeira)
end

function TelaInventario.fechar()
	cancelarArrasto()
	ultimoClique = nil
	escolher(nil)
end

return TelaInventario
