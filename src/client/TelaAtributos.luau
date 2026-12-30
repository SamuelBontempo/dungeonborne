--!strict
-- TelaAtributos: a coluna dos atributos na aba STATUS. O + e o - mexem em uma prévia (segurar repete, cada vez mais rápido); "Confirmar" gasta os pontos
-- (StatusEvent, quem decide é o servidor). Embaixo, o que o atributo escolhido faz, quanto muda e os marcos.
-- As contas são as do Status (shared), as mesmas da luta.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Armadura = require(ReplicatedStorage:WaitForChild("Armadura")) :: any
local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local CustosVigor = require(ReplicatedStorage:WaitForChild("CustosVigor")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local RPGConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RPGConfig")) :: any
local Status = require(ReplicatedStorage:WaitForChild("Status")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local Icones = require(script.Parent:WaitForChild("Icones")) :: any
local TelaInventario = require(script.Parent:WaitForChild("TelaInventario")) :: any

local ALTURA_LINHA = 40
-- Segurar o + ou o -: segundos até começar a repetir, entre os primeiros pontos e, já embalado, entre os últimos
local ESPERA, LENTO, RAPIDO, EMBALO = 0.35, 0.12, 0.03, 0.85
local TEMPO_CERTEZA = 3 -- segundos para o segundo clique em "Redistribuir"

local jogador = Players.LocalPlayer
local quadro, escrever = Blocos.quadro, EstiloMenu.escrever

local TelaAtributos = {}

type Linha = { nome: string, numero: TextLabel, extra: TextLabel, mais: TextButton, menos: TextButton, fundo: Frame }

local linhas: { Linha } = {}
local previa: { [string]: number } = {} -- pontos ainda não confirmados
local escolhido = RPGConfig.Atributos[1] :: string
local certezaAte = 0
local segurando: InputObject? = nil -- o clique que está repetindo um + ou -
local detalhe: any = nil

local definicoes: { [string]: any } = {}
for _, definicao in RPGConfig.Stats do
	definicoes[definicao.Name] = definicao
end

local function livres(): number
	local pontos = jogador:GetAttribute("Pontos")
	local total = if type(pontos) == "number" then pontos else 0
	for _, n in previa do
		total -= n
	end
	return total
end

local function porcento(parte: number): string
	return `+{math.round(parte * 100)}%`
end

-- O que muda com o atributo neste valor: { nome, valor }
local function efeitos(nome: string, valor: number): { { string } }
	local lista = {}
	for vital, atributo in Status.VITAIS do
		if atributo == nome then
			local info = definicoes[vital]
			table.insert(lista, { info.Nome .. " máxim" .. (if vital == "SP" then "o" else "a"), tostring(Status.maximo(vital, info.Default, valor)) })
		end
	end
	if nome == "END" then
		table.insert(lista, { "Vigor recuperado por segundo", EstiloMenu.decimal(CustosVigor.volta(Status.maximo("SP", definicoes.SP.Default, valor)) * Armadura.vezes(jogador, "volta")) })
	end
	if nome == "STR" or nome == "DEX" or nome == "INT" then
		table.insert(lista, { "Dano com arma de nota A", porcento(Status.curva("Dano", valor)) })
	end
	if nome == "DEX" then
		table.insert(lista, { "Vigor gasto no rolamento", EstiloMenu.decimal(CustosVigor.ROLAMENTO * (1 - Status.curva("Dash", valor)) * Armadura.vezes(jogador, "dash")) })
	end
	return lista
end

local function mostrar()
	if not detalhe then
		return
	end
	local sobra = livres()
	if sobra < 0 then -- os pontos mudaram com o menu aberto
		table.clear(previa)
		sobra = livres()
	end
	detalhe.pontos.Text = if sobra == 1 then "1 ponto" else `{sobra} pontos`
	detalhe.pontos.TextColor3 = if sobra > 0 then EstiloMenu.LUZ else EstiloMenu.APAGADO

	local bonus = Itens.somarBonus(TelaInventario.equipados())
	for _, linha in linhas do
		local nome = linha.nome
		local mais = previa[nome] or 0
		local fechado = Status.FECHADOS[nome] ~= nil
		linha.numero.Text = tostring(math.floor(Status.valor(jogador, nome)) + mais)
		linha.numero.TextColor3 = if mais > 0 then EstiloMenu.BOM elseif fechado then EstiloMenu.APAGADO else EstiloMenu.TEXTO
		-- O número já inclui o equipamento; ao lado, quanto dele vem daí
		local extra = bonus[nome] or 0
		linha.extra.Text = if extra == 0 then "" else `{if extra > 0 then "+" else ""}{extra}`
		linha.extra.TextColor3 = if extra > 0 then EstiloMenu.BOM else EstiloMenu.RUIM
		linha.mais.Visible = not fechado and sobra > 0 and Status.base(jogador, nome) + mais < Status.MAXIMO
		linha.menos.Visible = mais > 0
		linha.fundo.BackgroundTransparency = if nome == escolhido then 0.86 else 1
	end

	local info = definicoes[escolhido]
	detalhe.nome.Text = info.Nome
	detalhe.funcao.Text = Status.FECHADOS[escolhido] or info.Funcao or ""
	local valor = Status.valor(jogador, escolhido)
	local depois = valor + (previa[escolhido] or 0)
	-- Sem prévia, mostra o que o próximo ponto daria
	local proximo = if depois > valor then depois elseif sobra > 0 then valor + 1 else valor
	local fechado = Status.FECHADOS[escolhido] ~= nil
	local agora, novo = efeitos(escolhido, valor), efeitos(escolhido, proximo)
	for i, linha in detalhe.efeitos do
		local efeito = if fechado then nil else agora[i]
		linha.nome.Text = if efeito then efeito[1] else ""
		linha.valor.Text = if not efeito then "" elseif novo[i][2] == efeito[2] then efeito[2] else `{efeito[2]}  >  {novo[i][2]}`
		linha.valor.TextColor3 = if depois > valor then EstiloMenu.BOM else EstiloMenu.TEXTO
	end
	local marcos = Status.MARCOS[escolhido] or {}
	for i, linha in detalhe.marcos do
		local marco = marcos[i]
		linha.valor.Text = if marco then tostring(marco.valor) else ""
		linha.texto.Text = if marco then marco.texto else ""
		local tem = marco ~= nil and valor >= marco.valor
		linha.valor.TextColor3 = if tem then EstiloMenu.LUZ else EstiloMenu.OURO
		linha.texto.TextColor3 = if tem then EstiloMenu.TEXTO else EstiloMenu.APAGADO
	end
	detalhe.confirmar.Visible = next(previa) ~= nil
	local gastou = false
	for _, nome in RPGConfig.Atributos do
		gastou = gastou or Status.base(jogador, nome) > Status.BASE
	end
	detalhe.refazer.Visible = gastou
end

local function escolher(nome: string)
	if escolhido ~= nome then
		escolhido = nome
		mostrar()
	end
end

-- Devolve se ainda dá para mexer mais
local function mexer(nome: string, quanto: number): boolean
	escolhido = nome
	if quanto > 0 and (livres() <= 0 or Status.base(jogador, nome) + (previa[nome] or 0) >= Status.MAXIMO) then
		return false
	end
	local novo = (previa[nome] or 0) + quanto
	previa[nome] = if novo > 0 then novo else nil
	mostrar()
	return if quanto > 0 then livres() > 0 and Status.base(jogador, nome) + novo < Status.MAXIMO else novo > 0
end

local function pedir(...: any)
	local evento = ReplicatedStorage:FindFirstChild("StatusEvent")
	if evento and evento:IsA("RemoteEvent") then
		evento:FireServer(...)
	end
end

local function textoRefazer(texto: string, segundos: number)
	detalhe.refazer.Text = texto
	local ate = os.clock() + segundos
	detalhe.textoAte = ate
	task.delay(segundos, function()
		if detalhe.textoAte == ate then
			detalhe.refazer.Text = "Redistribuir"
		end
	end)
end

-- "acompanhar" roda a função ao abrir o menu e a cada mudança dos Attributes; "usavel" = o menu está aberto
function TelaAtributos.montar(pagina: Frame, largura: number, acompanhar: ({ string }, () -> ()) -> (), usavel: () -> boolean)
	EstiloMenu.titulo(pagina, "Atributos", UDim2.new(), largura)
	local pontos = escrever(pagina, "Pontos", "", 20, UDim2.new(), UDim2.fromOffset(largura, 26), Enum.TextXAlignment.Right)

	local function botaoDe(pai: Instance, nome: string, texto: string, x: number, atributo: string, quanto: number): TextButton
		local botao = EstiloMenu.botao(pai, nome, texto, UDim2.fromOffset(x, 6), UDim2.fromOffset(30, ALTURA_LINHA - 12))
		-- O toque rápido vale um ponto ao soltar; segurando, os pontos entram em sequência e soltar não soma mais um
		local repetiu = false
		botao.InputBegan:Connect(function(input)
			local tipo = input.UserInputType
			if tipo ~= Enum.UserInputType.MouseButton1 and tipo ~= Enum.UserInputType.Touch and input.KeyCode ~= Enum.KeyCode.ButtonA then
				return
			end
			repetiu = false
			segurando = input
			task.spawn(function()
				task.wait(ESPERA)
				local intervalo = LENTO
				while segurando == input and input.UserInputState ~= Enum.UserInputState.End and usavel() do
					repetiu = true
					if not mexer(atributo, quanto) then
						break
					end
					task.wait(intervalo)
					intervalo = math.max(intervalo * EMBALO, RAPIDO)
				end
			end)
		end)
		botao.InputEnded:Connect(function(input)
			if segurando == input then
				segurando = nil
			end
		end)
		botao.Activated:Connect(function()
			if usavel() and not repetiu then
				mexer(atributo, quanto)
			end
			repetiu = false
		end)
		botao.SelectionGained:Connect(function()
			escolher(atributo)
		end)
		return botao
	end

	local y = 38
	for _, nome in RPGConfig.Atributos do
		local linha = quadro(pagina, "Linha" .. nome, UDim2.fromOffset(0, y), UDim2.fromOffset(largura, ALTURA_LINHA), EstiloMenu.OURO)
		linha.BackgroundTransparency = 1
		linha.Active = true
		linha.MouseEnter:Connect(function()
			escolher(nome)
		end)
		Icones.desenhar(linha, nome, UDim2.fromOffset(8, 7), 3)
		escrever(linha, "Nome", definicoes[nome].Nome, 21, UDim2.fromOffset(46, 0), UDim2.fromOffset(120, ALTURA_LINHA))
		local fio = EstiloMenu.fio(linha, UDim2.fromOffset(0, ALTURA_LINHA - 1), UDim.new(0, largura))
		fio.BackgroundTransparency = 0.82
		table.insert(linhas, {
			nome = nome,
			fundo = linha,
			extra = escrever(linha, "Bonus", "", 17, UDim2.fromOffset(160, 1), UDim2.fromOffset(40, ALTURA_LINHA), Enum.TextXAlignment.Right),
			menos = botaoDe(linha, "Menos", "-", largura - 122, nome, -1),
			numero = escrever(linha, "Valor", "", 23, UDim2.fromOffset(largura - 90, 0), UDim2.fromOffset(54, ALTURA_LINHA), Enum.TextXAlignment.Center),
			mais = botaoDe(linha, "Mais", "+", largura - 34, nome, 1),
		})
		y += ALTURA_LINHA
	end

	y += 12
	local nome = escrever(pagina, "Escolhido", "", 22, UDim2.fromOffset(8, y), UDim2.fromOffset(largura - 16, 24))
	nome.TextColor3 = EstiloMenu.OURO
	local function paragrafo(nomeDoTexto: string, x: number, topo: number, altura: number): TextLabel
		local texto = escrever(pagina, nomeDoTexto, "", 17, UDim2.fromOffset(x, topo), UDim2.fromOffset(largura - x - 8, altura))
		texto.TextWrapped = true
		texto.TextYAlignment = Enum.TextYAlignment.Top
		return texto
	end
	local funcao = paragrafo("Funcao", 8, y + 26, 38)
	funcao.TextColor3 = EstiloMenu.APAGADO

	local listaEfeitos, listaMarcos = {}, {}
	for i = 1, 2 do
		local topo = y + 66 + (i - 1) * 22
		table.insert(listaEfeitos, {
			nome = escrever(pagina, "Efeito" .. i, "", 18, UDim2.fromOffset(8, topo), UDim2.fromOffset(largura - 16, 22)),
			valor = escrever(pagina, "ValorEfeito" .. i, "", 18, UDim2.fromOffset(8, topo), UDim2.fromOffset(largura - 16, 22), Enum.TextXAlignment.Right),
		})
		local topoMarco = y + 118 + (i - 1) * 38
		local valor = escrever(pagina, "ValorMarco" .. i, "", 20, UDim2.fromOffset(8, topoMarco - 1), UDim2.fromOffset(30, 20))
		table.insert(listaMarcos, { valor = valor, texto = paragrafo("Marco" .. i, 42, topoMarco, 36) })
	end

	local metade = (largura - 16) / 2
	local confirmar = EstiloMenu.botao(pagina, "Confirmar", "Confirmar", UDim2.fromOffset(metade + 16, y + 206), UDim2.fromOffset(metade, 32))
	local refazer = EstiloMenu.botao(pagina, "Redistribuir", "Redistribuir", UDim2.fromOffset(0, y + 206), UDim2.fromOffset(metade, 32))
	confirmar.TextSize, refazer.TextSize = 20, 20
	confirmar.Activated:Connect(function()
		if usavel() and next(previa) then
			pedir("Distribuir", previa)
			table.clear(previa)
			mostrar()
		end
	end)
	refazer.Activated:Connect(function()
		if not usavel() then
			return
		elseif os.clock() < certezaAte then
			certezaAte = 0
			table.clear(previa)
			textoRefazer("Redistribuir", 0)
			pedir("Redistribuir")
		else
			certezaAte = os.clock() + TEMPO_CERTEZA
			textoRefazer("Tem certeza?", TEMPO_CERTEZA)
		end
	end)
	task.spawn(function()
		local evento = ReplicatedStorage:WaitForChild("StatusEvent") :: RemoteEvent
		evento.OnClientEvent:Connect(function(aviso: any)
			if aviso == "EmLuta" then
				textoRefazer("Só fora de luta", 2)
			end
		end)
	end)

	detalhe = {
		pontos = pontos, nome = nome, funcao = funcao, efeitos = listaEfeitos, marcos = listaMarcos,
		confirmar = confirmar, refazer = refazer, textoAte = 0,
	}
	local nomes = { "Pontos", "Inventario" }
	for _, atributo in RPGConfig.Atributos do
		table.insert(nomes, atributo)
	end
	acompanhar(nomes, mostrar)
end

-- O menu fechou: o que não foi confirmado se perde
function TelaAtributos.fechar()
	table.clear(previa)
	certezaAte = 0
	segurando = nil
end

return TelaAtributos
