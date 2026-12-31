--!strict
-- TelaMagias: a aba Magias do menu do jogo. À esquerda a lista de todas, no meio a prévia com as casas de 1 a 9 embaixo,
-- e à direita a ficha da escolhida. Clicar em uma casa, ou apertar a tecla dela, equipa ali; de novo na mesma casa, tira.
-- Tudo sai de Magias; o que está equipado é do Grimorio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blocos = require(ReplicatedStorage:WaitForChild("Blocos")) :: any
local Magias = require(ReplicatedStorage:WaitForChild("Magias")) :: any
local RPGConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RPGConfig")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local Grimorio = require(script.Parent:WaitForChild("Grimorio")) :: any
local IconeMagia = require(script.Parent:WaitForChild("IconeMagia")) :: any
local PreviaMagia = require(script.Parent:WaitForChild("PreviaMagia")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any
local TelaInventario = require(script.Parent:WaitForChild("TelaInventario")) :: any

local LISTA, MEIO, VAO = 300, 440, 38 -- larguras das colunas e o espaço entre elas
local LINHA = 68 -- cada magia da lista
local TOPO = 46 -- abaixo dos títulos
local CENA = 330 -- altura da prévia
local LINHA_FICHA = 30
local BORDA = Color3.fromHex("6B5A38")

local quadro, escrever = Blocos.quadro, EstiloMenu.escrever
local jogador = Players.LocalPlayer

local TelaMagias = {}

type Linha = { magia: any, botao: TextButton, faixa: Frame, traco: UIStroke, casa: TextLabel }
type Casa = { botao: TextButton, traco: UIStroke, icone: Frame, tecla: TextLabel, mostra: string?, emFoco: boolean }

local aberta = false
local escolhida: any = Magias.LISTA[1]
local linhas: { Linha } = {}
local casas: { Casa } = {}
local ficha: any = nil
local previa: any = nil

-- A pixel art em quadros de tamanho igual; "lado" múltiplo de 20 deixa cada quadradinho com pixels inteiros
local function porIcone(pai: Frame, id: string, lado: number)
	pai:ClearAllChildren()
	local n = IconeMagia.LADO
	local px = lado / n
	for y = 1, n do
		local inicio, cor = 1, nil :: Color3?
		for x = 1, n + 1 do
			local nova = if x <= n then IconeMagia.cor(id, x, y) else nil
			if nova ~= cor then
				if cor then
					quadro(pai, "Bloco", UDim2.fromOffset((inicio - 1) * px, (y - 1) * px), UDim2.fromOffset((x - inicio) * px, px), cor)
				end
				inicio, cor = x, nova
			end
		end
	end
end

local function vazio(pai: Instance, nome: string, posicao: UDim2, tamanho: UDim2): Frame
	local f = quadro(pai, nome, posicao, tamanho, EstiloMenu.FUNDO)
	f.BackgroundTransparency = 1
	return f
end

local function novoBotao(pai: Instance, nome: string, posicao: UDim2, tamanho: UDim2): TextButton
	local botao = Instance.new("TextButton")
	botao.Name = nome
	botao.Position = posicao
	botao.Size = tamanho
	botao.BackgroundColor3 = EstiloMenu.CASA
	botao.BackgroundTransparency = 0.25
	botao.AutoButtonColor = false
	botao.Text = ""
	Blocos.semMoldura(botao)
	botao.Parent = pai
	return botao
end

--------------------------------------------------------------------------------
-- MOSTRAR
--------------------------------------------------------------------------------

local function numero(valor: number): string
	return if math.abs(valor - math.round(valor)) < 0.05 then tostring(math.round(valor)) else EstiloMenu.decimal(valor)
end

local function mostrarFicha()
	local magia = escolhida
	ficha.nome.Text, ficha.tipo.Text = magia.nome, magia.tipo
	porIcone(ficha.icone, magia.id, 80)
	local cheio = Magias.dano(jogador, magia)
	local notas = {}
	for _, atributo in RPGConfig.Stats do
		if magia.escala[atributo.Name] then
			table.insert(notas, `{atributo.Nome} {magia.escala[atributo.Name]}`)
		end
	end
	local preparo = magia.formar + (magia.brota or 0) -- até o fogo sair, contando o círculo
	local linhasDaFicha = {
		{ "Dano", tostring(math.round(cheio)) },
		{ "Dano na beirada", tostring(math.round(cheio * magia.borda)) },
		{ "Escala com", table.concat(notas, ", ") },
		{ "Alcance", `{numero(magia.alcance)} studs` },
		{ if magia.forma == "pilar" then "Raio do círculo" else "Raio da explosão", `{numero(Magias.raio(jogador, magia))} studs` },
		{ "Custo de mana", numero(magia.mana) },
		{ "Recarga", `{numero(magia.recarga)} s` },
		{ "Preparo", `{string.gsub(string.format("%.2f", preparo), "%.", ",")} s` },
	}
	for i, linha in ficha.linhas do
		local dados = linhasDaFicha[i]
		linha.nome.Text, linha.valor.Text = dados[1], dados[2]
	end
	ficha.descricao.Text = magia.descricao
	ficha.uso.Text = magia.uso
end

local function mostrarEquipadas()
	for _, linha in linhas do
		local casa = Grimorio.casaDe(linha.magia.id)
		linha.casa.Text = if casa then Teclas.nome("Magia" .. casa) else ""
		local dela = linha.magia == escolhida
		linha.faixa.Visible = dela
		linha.traco.Color = if dela then EstiloMenu.LUZ else BORDA
	end
	for i, casa in casas do
		local magia = Grimorio.na(i)
		local id = magia and magia.id
		if casa.mostra ~= id then
			casa.mostra = id
			casa.icone:ClearAllChildren()
			if id then
				porIcone(casa.icone, id, 40)
			end
		end
		local dela = magia ~= nil and magia == escolhida
		casa.tecla.Text = Teclas.nome("Magia" .. i)
		casa.tecla.TextColor3 = if dela then EstiloMenu.LUZ else EstiloMenu.APAGADO
		casa.traco.Color = if dela then EstiloMenu.LUZ elseif casa.emFoco then EstiloMenu.OURO else BORDA
		casa.traco.Thickness = if dela then 2 else 1
	end
end

local function equipar(casa: number)
	-- A que já está ali sai
	Grimorio.equipar(casa, if Grimorio.na(casa) == escolhida then nil else escolhida.id)
end

local function escolher(magia: any)
	escolhida = magia
	mostrarFicha()
	mostrarEquipadas()
	if aberta then
		previa:tocar(magia, TelaInventario.equipados())
	end
end

--------------------------------------------------------------------------------
-- MONTAR
--------------------------------------------------------------------------------

local function montarLista(pagina: Frame, altura: number)
	EstiloMenu.titulo(pagina, "Todas as magias", UDim2.new(), LISTA)
	local rolagem = Instance.new("ScrollingFrame")
	rolagem.Name = "Lista"
	rolagem.Position = UDim2.fromOffset(0, TOPO)
	rolagem.Size = UDim2.fromOffset(LISTA, altura - TOPO)
	rolagem.BackgroundTransparency = 1
	rolagem.BorderSizePixel = 0
	rolagem.ScrollBarThickness = 4
	rolagem.ScrollBarImageColor3 = EstiloMenu.OURO
	rolagem.ScrollBarImageTransparency = 0.35
	rolagem.ElasticBehavior = Enum.ElasticBehavior.Never
	rolagem.ScrollingDirection = Enum.ScrollingDirection.Y
	rolagem.Selectable = false
	rolagem.CanvasSize = UDim2.fromOffset(0, #Magias.LISTA * LINHA)
	rolagem.Parent = pagina
	for i, magia in Magias.LISTA do
		local botao = novoBotao(rolagem, magia.id, UDim2.fromOffset(2, (i - 1) * LINHA + 2), UDim2.fromOffset(LISTA - 14, LINHA - 8))
		local faixa = quadro(botao, "Faixa", UDim2.new(), UDim2.fromScale(1, 1), EstiloMenu.OURO)
		EstiloMenu.degrade(faixa, 0, { 0.72, 1 })
		local traco = EstiloMenu.contorno(botao, BORDA, 1)
		porIcone(vazio(botao, "Icone", UDim2.fromOffset(10, 10), UDim2.fromOffset(40, 40)), magia.id, 40)
		escrever(botao, "Nome", magia.nome, 23, UDim2.fromOffset(62, 8), UDim2.fromOffset(170, 24))
		escrever(botao, "Tipo", magia.tipo, 17, UDim2.fromOffset(62, 33), UDim2.fromOffset(170, 18)).TextColor3 = EstiloMenu.APAGADO
		local casa = escrever(botao, "Casa", "", 24, UDim2.new(1, -62, 0, 0), UDim2.new(0, 50, 1, 0), Enum.TextXAlignment.Right)
		casa.TextColor3 = EstiloMenu.LUZ
		botao.Activated:Connect(function()
			escolher(magia)
		end)
		table.insert(linhas, { magia = magia, botao = botao, faixa = faixa, traco = traco, casa = casa })
	end
end

local function montarMeio(pagina: Frame, x: number)
	EstiloMenu.titulo(pagina, "Prévia", UDim2.fromOffset(x, 0), MEIO)
	local cena = vazio(pagina, "Cena", UDim2.fromOffset(x, TOPO), UDim2.fromOffset(MEIO, CENA))
	cena.ClipsDescendants = true
	EstiloMenu.contorno(cena, BORDA, 1)
	previa = PreviaMagia.nova(cena)

	EstiloMenu.titulo(pagina, "Equipar", UDim2.fromOffset(x, TOPO + CENA + 20), MEIO)
	local lado = 44
	local passo = (MEIO - lado) / (Magias.CASAS - 1)
	local y = TOPO + CENA + 86
	for i = 1, Magias.CASAS do
		local onde = x + (i - 1) * passo
		local tecla = escrever(pagina, "Tecla" .. i, "", 18, UDim2.fromOffset(onde - 2, y - 24), UDim2.fromOffset(lado + 4, 20), Enum.TextXAlignment.Center)
		tecla.TextTruncate = Enum.TextTruncate.AtEnd
		local botao = novoBotao(pagina, "Casa" .. i, UDim2.fromOffset(onde, y), UDim2.fromOffset(lado, lado))
		local casa: Casa = {
			botao = botao, traco = EstiloMenu.contorno(botao, BORDA, 1), tecla = tecla, emFoco = false,
			icone = vazio(botao, "Icone", UDim2.fromOffset(2, 2), UDim2.fromOffset(40, 40)),
		}
		table.insert(casas, casa)
		local function focar(emFoco: boolean)
			casa.emFoco = emFoco
			mostrarEquipadas()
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
			equipar(i)
		end)
		Teclas.aoApertar("Magia" .. i, function()
			if aberta then
				equipar(i)
			end
		end)
	end
end

local function montarFicha(pagina: Frame, x: number, largura: number)
	EstiloMenu.titulo(pagina, "Detalhes", UDim2.fromOffset(x, 0), largura)
	local moldura = quadro(pagina, "Icone", UDim2.fromOffset(x + 1, TOPO + 1), UDim2.fromOffset(88, 88), EstiloMenu.CASA)
	EstiloMenu.contorno(moldura, EstiloMenu.OURO, 1)
	ficha = { linhas = {}, icone = vazio(moldura, "Desenho", UDim2.fromOffset(4, 4), UDim2.fromOffset(80, 80)) }
	local texto = x + 108
	ficha.nome = escrever(pagina, "Nome", "", 34, UDim2.fromOffset(texto, TOPO + 12), UDim2.fromOffset(largura - 108, 36))
	ficha.nome.TextColor3 = EstiloMenu.LUZ
	ficha.tipo = escrever(pagina, "Tipo", "", 20, UDim2.fromOffset(texto, TOPO + 50), UDim2.fromOffset(largura - 108, 22))
	ficha.tipo.TextColor3 = EstiloMenu.APAGADO
	local y = TOPO + 104
	for _ = 1, 8 do
		local nome = escrever(pagina, "Linha", "", 20, UDim2.fromOffset(x + 4, y), UDim2.fromOffset(largura - 8, LINHA_FICHA))
		local valor = escrever(pagina, "Valor", "", 21, UDim2.fromOffset(x + 4, y), UDim2.fromOffset(largura - 8, LINHA_FICHA), Enum.TextXAlignment.Right)
		EstiloMenu.fio(pagina, UDim2.fromOffset(x, y + LINHA_FICHA), UDim.new(0, largura)).BackgroundTransparency = 0.82
		table.insert(ficha.linhas, { nome = nome, valor = valor })
		y += LINHA_FICHA + 1
	end
	ficha.descricao = escrever(pagina, "Descricao", "", 19, UDim2.fromOffset(x + 4, y + 14), UDim2.fromOffset(largura - 8, 66))
	ficha.descricao.TextWrapped = true
	ficha.descricao.TextYAlignment = Enum.TextYAlignment.Top
	ficha.uso = escrever(pagina, "Uso", "", 19, UDim2.fromOffset(x + 4, y + 84), UDim2.fromOffset(largura - 8, 24))
	ficha.uso.TextColor3 = EstiloMenu.OURO
end

function TelaMagias.montar(pagina: Frame, largura: number, altura: number)
	montarLista(pagina, altura)
	montarMeio(pagina, LISTA + VAO)
	local x = LISTA + VAO + MEIO + VAO
	montarFicha(pagina, x, largura - x)
	mostrarFicha()
	Grimorio.acompanhar(mostrarEquipadas)
	Ajustes.acompanhar(mostrarEquipadas)
end

-- A Inteligência ou o equipamento mudou: muda o dano
function TelaMagias.atualizar()
	mostrarFicha()
end

function TelaMagias.abrir()
	aberta = true
	escolher(escolhida)
end

-- Fechou o menu ou mudou de aba: a prévia não gasta nada parada
function TelaMagias.fechar()
	if aberta then
		aberta = false
		previa:parar()
	end
end

return TelaMagias
