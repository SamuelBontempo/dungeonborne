--!strict
-- Inventario: as regras da mochila e dos equipamentos, sem nada do Roblox. O servidor
-- (InventarioService) aplica cada mudança e o menu só lê. As funções mudam o "dados" recebido e
-- devolvem se deu certo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local Qualidade = require(ReplicatedStorage:WaitForChild("Qualidade")) :: any

-- "q" = qualidade de 0 a 100, em tudo que se equipa. Cada um desses é um exemplar próprio: nunca empilha
export type Pilha = { id: string, n: number, q: number? }
export type Dados = {
	mochila: { Pilha | false }, -- sempre com CAPACIDADE posições; false = vazia
	equipados: { [string]: Pilha }, -- id do espaço -> item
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
	return if Itens.temQualidade(id) then 1 else math.max((item and item.pilha) or 1, 1)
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

-- Põe "n" unidades na mochila, completando as pilhas que já existem. Devolve quantas não couberam. Sem "q", cada
-- equipamento sai com uma qualidade sorteada
function Inventario.adicionar(dados: Dados, id: string, n: number?, q: number?): number
	local resta = n or 1
	local item = Itens.obter(id)
	if not item then
		return resta
	end
	local maximo, unico = cabeNaPilha(id), Itens.temQualidade(id)
	for _, pilha in dados.mochila do
		if not unico and resta > 0 and pilha and pilha.id == id and pilha.n < maximo then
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
		dados.mochila[i] = { id = id, n = cabe, q = if unico then q or Qualidade.sortear() else nil }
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

-- Tira "n" unidades da mochila (não mexe no que está equipado), começando pelas de pior qualidade. Ou tira tudo,
-- ou nada
function Inventario.remover(dados: Dados, id: string, n: number?): boolean
	local resta = n or 1
	if Inventario.contar(dados, id) < resta then
		return false
	end
	local lugares: { number } = {}
	for i, pilha in dados.mochila do
		if pilha and pilha.id == id then
			table.insert(lugares, i)
		end
	end
	table.sort(lugares, function(a, b)
		local qa, qb = (dados.mochila[a] :: Pilha).q or 0, (dados.mochila[b] :: Pilha).q or 0
		return if qa ~= qb then qa < qb else a > b
	end)
	for _, i in lugares do
		local pilha = dados.mochila[i] :: Pilha
		local tira = math.min(pilha.n, resta)
		pilha.n -= tira
		resta -= tira
		if pilha.n <= 0 then
			dados.mochila[i] = false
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
		return Itens.semAcento(item.nome)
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
			Inventario.adicionar(arrumada, pilha.id, pilha.n, pilha.q)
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
		if a.pilha.q ~= b.pilha.q then
			return (a.pilha.q or 0) > (b.pilha.q or 0) -- dos iguais, o melhor primeiro
		end
		return a.pilha.n > b.pilha.n
	end)
	local mudou = false
	for i = 1, Inventario.CAPACIDADE do
		local antes = dados.mochila[i]
		local agora: Pilha | false = if fila[i] then fila[i].pilha else false
		if (antes and antes.id) ~= (agora and agora.id) or (antes and agora and (antes.n ~= agora.n or antes.q ~= agora.q)) then
			mudou = true
		end
		dados.mochila[i] = agora
	end
	return mudou
end

local function duasMaos(pilha: Pilha?): boolean
	local item = pilha and Itens.obter(pilha.id)
	return item ~= nil and item.duasMaos == true
end

-- O item equipado que ocupa este espaço: a arma de duas mãos ocupa também a mão esquerda
function Inventario.ocupa(equipados: { [string]: Pilha }, espaco: string): string
	return if espaco == "MaoEsquerda" and duasMaos(equipados.MaoDireita) then "MaoDireita" else espaco
end

-- Pegar a arma de duas mãos da posição "i" tira a arma e o escudo de uma vez: falta lugar para um deles?
function Inventario.semLugar(dados: Dados, i: any): boolean
	local pilha = posicaoValida(i) and dados.mochila[i] or nil
	return pilha ~= nil and duasMaos(pilha :: Pilha) and dados.equipados.MaoDireita ~= nil and dados.equipados.MaoEsquerda ~= nil
		and primeiraVazia(dados) == nil
end

-- Equipa o item da posição "i"; o que estava equipado volta para a mochila. "pode" recusa o item que o jogador
-- ainda não consegue usar (Status)
function Inventario.equipar(dados: Dados, i: any, pode: ((id: string) -> boolean)?): boolean
	local pilha = posicaoValida(i) and dados.mochila[i]
	local item = pilha and Itens.obter(pilha.id)
	local espaco = item and item.espaco
	if not pilha or not espaco or (pode and not pode(pilha.id)) or Inventario.semLugar(dados, i) then
		return false
	end
	-- O que vai para a mão esquerda tira das duas a arma que as ocupava
	local sai = Inventario.ocupa(dados.equipados, espaco)
	local anterior = dados.equipados[sai]
	dados.equipados[sai] = nil
	dados.mochila[i] = anterior or false
	dados.equipados[espaco] = pilha
	local escudo = dados.equipados.MaoEsquerda
	if escudo and duasMaos(pilha) then
		dados.equipados.MaoEsquerda = nil
		dados.mochila[primeiraVazia(dados) :: number] = escudo
	end
	return true
end

-- Guarda o que está equipado: na posição "i", se vier uma, ou na primeira vazia. Se em "i" houver
-- outro item do mesmo espaço, os dois trocam
function Inventario.desequipar(dados: Dados, espaco: any, i: any?, pode: ((id: string) -> boolean)?): boolean
	local pilha = if type(espaco) == "string" then dados.equipados[espaco] else nil
	if not pilha then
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
		dados.mochila[i] = pilha
	elseif Inventario.adicionar(dados, pilha.id, 1, pilha.q) > 0 then
		return false
	end
	dados.equipados[espaco] = nil
	return true
end

-- O que está vestido, com os números de cada exemplar (Itens.obter)
function Inventario.vestidos(equipados: { [string]: Pilha }): { any }
	local lista = {}
	for _, pilha in equipados do
		table.insert(lista, Itens.obter(pilha.id, pilha.q))
	end
	return lista
end

-- Só os ids, por espaço: é o que basta para desenhar o personagem
function Inventario.ids(equipados: { [string]: Pilha }): { [string]: string }
	local ids = {}
	for espaco, pilha in equipados do
		ids[espaco] = pilha.id
	end
	return ids
end

function Inventario.novo(): Dados
	local dados = vazio()
	for espaco, id in Itens.KIT_INICIAL.equipados do
		dados.equipados[espaco] = { id = id, n = 1, q = Qualidade.sortear() }
	end
	for _, id in Itens.KIT_INICIAL.mochila do
		Inventario.adicionar(dados, id)
	end
	return dados
end

-- Refaz os dados salvos. Nada some: o que não existe mais no catálogo fica em "perdidos". O segundo valor diz se
-- alguma qualidade foi sorteada agora (save novo ou de antes da qualidade): quem chama salva, senão ela mudaria a
-- cada entrada
function Inventario.sanear(salvo: any): (Dados, boolean)
	if type(salvo) ~= "table" then
		return Inventario.novo(), true
	end
	local dados = vazio()
	local sorteou = false
	local soltos: { Pilha } = {}
	local function lerPilha(valor: any): Pilha?
		if type(valor) == "table" and type(valor.id) == "string" and type(valor.n) == "number" and valor.n >= 1 then
			local pilha: Pilha = { id = valor.id, n = math.floor(valor.n), q = if Qualidade.valida(valor.q) then valor.q else nil }
			if pilha.n == 1 and not pilha.q and Itens.temQualidade(pilha.id) then
				pilha.q = Qualidade.sortear()
				sorteou = true
			end
			return pilha
		end
		return nil
	end

	for espaco, valor in (if type(salvo.equipados) == "table" then salvo.equipados else {}) :: any do
		-- Antes da qualidade, o save guardava só o id
		local pilha = lerPilha(if type(valor) == "string" then { id = valor, n = 1 } else valor)
		local item = pilha and Itens.obter(pilha.id)
		if item and item.espaco == espaco then
			dados.equipados[espaco] = pilha :: Pilha
		elseif pilha then
			table.insert(soltos, pilha)
		end
	end
	if dados.equipados.MaoEsquerda and duasMaos(dados.equipados.MaoDireita) then
		table.insert(soltos, dados.equipados.MaoEsquerda)
		dados.equipados.MaoEsquerda = nil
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
			sorteou = true
		end
	end
	dados.novos = math.max(novos, #Itens.KIT_NOVOS)
	for _, pilha in soltos do
		local resta = Inventario.adicionar(dados, pilha.id, pilha.n, pilha.q)
		if resta > 0 then
			table.insert(dados.perdidos, { id = pilha.id, n = resta, q = pilha.q })
		end
	end
	return dados, sorteou
end

return Inventario
