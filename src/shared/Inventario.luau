--!strict
-- Inventario: as regras da mochila e dos equipamentos, sem nada do Roblox. O servidor
-- (InventarioService) aplica cada mudança e o menu só lê. As funções mudam o "dados" recebido e
-- devolvem se deu certo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any

export type Pilha = { id: string, n: number }
export type Dados = {
	mochila: { Pilha | false }, -- sempre com CAPACIDADE posições; false = vazia
	equipados: { [string]: string }, -- id do espaço -> id do item
	perdidos: { Pilha }, -- itens que saíram do catálogo ou não couberam: voltam quando der
	novos: number, -- quantos de Itens.KIT_NOVOS já recebeu
}

local Inventario = {}
Inventario.CAPACIDADE = 60
-- Jeitos de arrumar a mochila, na ordem em que o menu mostra. Jeito novo = uma linha aqui e outra em CHAVES
Inventario.ORDENS = table.freeze({
	{ id = "Raridade", nome = "Raridade" },
	{ id = "Nivel", nome = "Nível" },
	{ id = "Tipo", nome = "Tipo" },
	{ id = "Peso", nome = "Peso" },
	{ id = "Nome", nome = "Nome" },
}) :: { { id: string, nome: string } }

local function cabeNaPilha(id: string): number
	local item = Itens.obter(id)
	return math.max((item and item.pilha) or 1, 1)
end

local function posicaoValida(i: any): boolean
	return type(i) == "number" and i % 1 == 0 and i >= 1 and i <= Inventario.CAPACIDADE
end

local function vazio(): Dados
	return { mochila = table.create(Inventario.CAPACIDADE, false) :: any, equipados = {}, perdidos = {}, novos = #Itens.KIT_NOVOS }
end

local function primeiraVazia(dados: Dados): number?
	return table.find(dados.mochila, false)
end

-- Põe "n" unidades na mochila, completando as pilhas que já existem. Devolve quantas não couberam
function Inventario.adicionar(dados: Dados, id: string, n: number?): number
	local resta = n or 1
	local item = Itens.obter(id)
	if not item then
		return resta
	end
	local maximo = cabeNaPilha(id)
	for _, pilha in dados.mochila do
		if resta > 0 and pilha and pilha.id == id and pilha.n < maximo then
			local cabe = math.min(maximo - pilha.n, resta)
			pilha.n += cabe
			resta -= cabe
		end
	end
	while resta > 0 do
		local i = primeiraVazia(dados)
		if not i then
			break
		end
		local cabe = math.min(maximo, resta)
		dados.mochila[i] = { id = id, n = cabe }
		resta -= cabe
	end
	return resta
end

function Inventario.contar(dados: Dados, id: string): number
	local total = 0
	for _, pilha in dados.mochila do
		if pilha and pilha.id == id then
			total += pilha.n
		end
	end
	return total
end

-- Tira "n" unidades da mochila (não mexe no que está equipado). Ou tira tudo, ou nada
function Inventario.remover(dados: Dados, id: string, n: number?): boolean
	local resta = n or 1
	if Inventario.contar(dados, id) < resta then
		return false
	end
	for i = Inventario.CAPACIDADE, 1, -1 do
		local pilha = dados.mochila[i]
		if resta > 0 and pilha and pilha.id == id then
			local tira = math.min(pilha.n, resta)
			pilha.n -= tira
			resta -= tira
			if pilha.n <= 0 then
				dados.mochila[i] = false
			end
		end
	end
	return true
end

-- Troca duas posições de lugar, ou junta pilhas do mesmo item
function Inventario.mover(dados: Dados, de: any, para: any): boolean
	if not posicaoValida(de) or not posicaoValida(para) or de == para then
		return false
	end
	local origem, destino = dados.mochila[de], dados.mochila[para]
	if not origem then
		return false
	end
	if destino and destino.id == origem.id and destino.n < cabeNaPilha(origem.id) then
		local cabe = math.min(cabeNaPilha(origem.id) - destino.n, origem.n)
		destino.n += cabe
		origem.n -= cabe
		if origem.n <= 0 then
			dados.mochila[de] = false
		end
	else
		dados.mochila[de], dados.mochila[para] = destino, origem
	end
	return true
end

local PESOS = { Leve = 1, Media = 2, Pesada = 3 }
local lugarDoEspaco: { [string]: number } = {}
for i, espaco in Itens.ESPACOS do
	lugarDoEspaco[espaco.id] = i
end

-- O menor vem primeiro; nil (sem peso, sem espaço) vai sempre para o fim
local CHAVES: { [string]: (item: any) -> any } = {
	Raridade = function(item)
		return -(Itens.RARIDADES[item.raridade] or Itens.RARIDADES.Comum).ordem
	end,
	Nivel = function(item)
		return -(item.nivel or 1)
	end,
	Tipo = function(item)
		return lugarDoEspaco[item.espaco]
	end,
	Peso = function(item)
		return PESOS[item.classe]
	end,
	-- Sem os acentos, para "Épico" não ir parar depois do Z
	Nome = function(item)
		return string.lower((string.gsub(utf8.nfdnormalize(item.nome), "[\204\205][\128-\191]", "")))
	end,
}
-- Empatou: nesta ordem, que também deixa juntas as peças de um conjunto
local DESEMPATE = { "Nivel", "Raridade", "Peso", "Tipo", "Nome" }

-- Arruma a mochila: junta as pilhas, tira os buracos e põe em ordem. "invertido" vira só o critério escolhido.
-- Devolve false se nada mudou de lugar
function Inventario.ordenar(dados: Dados, criterio: any, invertido: boolean?): boolean
	local principal = if type(criterio) == "string" then CHAVES[criterio] else nil
	if not principal then
		return false
	end
	local arrumada = vazio()
	for _, pilha in dados.mochila do
		if pilha then
			Inventario.adicionar(arrumada, pilha.id, pilha.n)
		end
	end
	local fila: { { pilha: Pilha, chave: any, empate: { any } } } = {}
	for _, pilha in arrumada.mochila do
		if pilha then
			local item = Itens.obter(pilha.id)
			local empate = {}
			for i, nome in DESEMPATE do
				local chave = CHAVES[nome](item)
				empate[i] = if chave == nil then math.huge else chave
			end
			table.insert(fila, { pilha = pilha, chave = principal(item), empate = empate })
		end
	end
	table.sort(fila, function(a, b)
		if a.chave ~= b.chave then
			if a.chave == nil or b.chave == nil then
				return b.chave == nil
			end
			return (a.chave < b.chave) ~= (invertido == true)
		end
		for i, chave in a.empate do
			if chave ~= b.empate[i] then
				return chave < b.empate[i]
			end
		end
		if a.pilha.id ~= b.pilha.id then
			return a.pilha.id < b.pilha.id
		end
		return a.pilha.n > b.pilha.n
	end)
	local mudou = false
	for i = 1, Inventario.CAPACIDADE do
		local antes = dados.mochila[i]
		local agora: Pilha | false = if fila[i] then fila[i].pilha else false
		if (antes and antes.id) ~= (agora and agora.id) or (antes and agora and antes.n ~= agora.n) then
			mudou = true
		end
		dados.mochila[i] = agora
	end
	return mudou
end

-- Equipa o item da posição "i"; o que estava equipado volta para a mochila. "pode" recusa o item que o jogador
-- ainda não consegue usar (Status)
function Inventario.equipar(dados: Dados, i: any, pode: ((id: string) -> boolean)?): boolean
	local pilha = posicaoValida(i) and dados.mochila[i]
	local item = pilha and Itens.obter(pilha.id)
	local espaco = item and item.espaco
	if not pilha or not espaco or (pode and not pode(pilha.id)) then
		return false
	end
	local anterior = dados.equipados[espaco]
	if pilha.n > 1 then
		if anterior and Inventario.adicionar(dados, anterior) > 0 then
			return false
		end
		pilha.n -= 1
	else
		dados.mochila[i] = if anterior then { id = anterior, n = 1 } else false
	end
	dados.equipados[espaco] = pilha.id
	return true
end

-- Guarda o que está equipado: na posição "i", se vier uma, ou na primeira vazia. Se em "i" houver
-- outro item do mesmo espaço, os dois trocam
function Inventario.desequipar(dados: Dados, espaco: any, i: any?, pode: ((id: string) -> boolean)?): boolean
	local id = if type(espaco) == "string" then dados.equipados[espaco] else nil
	if not id then
		return false
	end
	if i ~= nil then
		if not posicaoValida(i) then
			return false
		end
		local ocupante = dados.mochila[i]
		if ocupante then
			local item = Itens.obter(ocupante.id)
			return item ~= nil and item.espaco == espaco and Inventario.equipar(dados, i, pode)
		end
		dados.mochila[i] = { id = id, n = 1 }
	elseif Inventario.adicionar(dados, id) > 0 then
		return false
	end
	dados.equipados[espaco] = nil
	return true
end

function Inventario.novo(): Dados
	local dados = vazio()
	for espaco, id in Itens.KIT_INICIAL.equipados do
		dados.equipados[espaco] = id
	end
	for _, id in Itens.KIT_INICIAL.mochila do
		Inventario.adicionar(dados, id)
	end
	return dados
end

-- Refaz os dados salvos. Nada some: o que não existe mais no catálogo fica em "perdidos"
function Inventario.sanear(salvo: any): Dados
	if type(salvo) ~= "table" then
		return Inventario.novo()
	end
	local dados = vazio()
	local soltos: { Pilha } = {}
	local function lerPilha(valor: any): Pilha?
		if type(valor) == "table" and type(valor.id) == "string" and type(valor.n) == "number" and valor.n >= 1 then
			return { id = valor.id, n = math.floor(valor.n) }
		end
		return nil
	end

	for espaco, id in (if type(salvo.equipados) == "table" then salvo.equipados else {}) :: any do
		local item = Itens.obter(id)
		if item and item.espaco == espaco then
			dados.equipados[espaco] = id
		elseif type(id) == "string" then
			table.insert(soltos, { id = id, n = 1 })
		end
	end
	for i, valor in (if type(salvo.mochila) == "table" then salvo.mochila else {}) :: any do
		local pilha = lerPilha(valor)
		if pilha and posicaoValida(i) and Itens.obter(pilha.id) and pilha.n <= cabeNaPilha(pilha.id) then
			dados.mochila[i] = pilha
		elseif pilha then
			table.insert(soltos, pilha)
		end
	end
	for _, valor in (if type(salvo.perdidos) == "table" then salvo.perdidos else {}) :: any do
		local pilha = lerPilha(valor)
		if pilha then
			table.insert(soltos, pilha)
		end
	end
	-- O que entrou no kit depois deste save
	local novos = if type(salvo.novos) == "number" then salvo.novos else 0
	local jaTem: { [string]: boolean } = {} -- um item antigo que voltou ao jogo não vem em dobro
	for _, pilha in soltos do
		jaTem[pilha.id] = true
	end
	for i = novos + 1, #Itens.KIT_NOVOS do
		if not jaTem[Itens.KIT_NOVOS[i]] then
			table.insert(soltos, { id = Itens.KIT_NOVOS[i], n = 1 })
		end
	end
	dados.novos = math.max(novos, #Itens.KIT_NOVOS)
	for _, pilha in soltos do
		local resta = Inventario.adicionar(dados, pilha.id, pilha.n)
		if resta > 0 then
			table.insert(dados.perdidos, { id = pilha.id, n = resta })
		end
	end
	return dados
end

return Inventario
