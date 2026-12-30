--!strict
-- GuildaService: cria, guarda e lista as guildas. Por enquanto só o básico: criar, entrar pelo nome, sair e
-- o ranking por pontos. Ainda não existe jeito de ganhar pontos: quando existir, é um IncrementAsync em
-- "GuildPoints_v1", o único lugar onde os pontos ficam.
--
-- Vale a lista de membros da guilda. O registro do jogador (PlayerGuild_v1) só diz em qual procurar: ao
-- entrar ele é escrito antes da lista, e ao sair, depois. Assim, se algo falhar no meio, sobra um registro
-- apontando para uma guilda em que ele não está, que é ignorado, e nunca um membro fantasma.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Guildas = require(ReplicatedStorage:WaitForChild("Guildas")) :: any
local JogadorStore = require(script.Parent:WaitForChild("JogadorStore")) :: any

local VALIDADE = 60 -- segundos que uma guilda ou o ranking lidos continuam valendo neste servidor
local ENTRE_PEDIDOS = 1 -- segundos: cada pedido lê o DataStore, e a cota dele é a mesma dos saves de todos
local ESPERA_NOME = 60 -- o Roblox pede no máximo um texto filtrado por minuto de cada jogador

type Ficha = {
	nome: string,
	criador: number,
	lider: number,
	criada: number,
	membros: { [string]: number }, -- UserId -> quando entrou. Sem ninguém = a guilda acabou e o nome está livre
}
type Sessao = { guilda: string?, carregou: boolean, ocupado: boolean, pedidoEm: number, nomeEm: number }

local final = if RunService:IsStudio() then "_Studio" else ""
local loja: any, pontos: any = nil, nil
pcall(function()
	loja = DataStoreService:GetDataStore("Guilds_v1" .. final)
	pontos = DataStoreService:GetOrderedDataStore("GuildPoints_v1" .. final)
end)
local dosJogadores = JogadorStore.nova("PlayerGuild_v1", "Guilda")
local tentar = JogadorStore.tentar

local GuildaService = {}

local sessoes: { [Player]: Sessao } = {}
local lidas: { [string]: { ficha: Ficha?, quando: number } } = {}
local nomes: { [string]: { salvo: string, visto: string } } = {}
local ranking: { lista: { { id: string, pontos: number } }, quando: number }? = nil
local lendoRanking = false

--------------------------------------------------------------------------------
-- GUILDAS
--------------------------------------------------------------------------------

local function existe(ficha: any): boolean
	return type(ficha) == "table" and type(ficha.membros) == "table" and next(ficha.membros) ~= nil
end

local function guardar(id: string, ficha: any): Ficha?
	local valida = if existe(ficha) then ficha else nil
	lidas[id] = { ficha = valida, quando = os.clock() }
	return valida
end

-- (true, ficha ou nil se não existe) ou (false) se o DataStore falhou
local function ler(id: string): (boolean, Ficha?)
	local lida = lidas[id]
	if lida and os.clock() - lida.quando < VALIDADE then
		return true, lida.ficha
	end
	local ok, ficha = tentar(function()
		return loja:GetAsync(id)
	end)
	if not ok then
		return false, nil
	end
	return true, guardar(id, ficha)
end

-- "mexer" recebe a guilda e devolve como ela fica, ou nil e o motivo para não mexer
local function mudar(id: string, mexer: (Ficha?) -> (Ficha?, string?)): string?
	local recusa: string? = nil
	local ok, ficha = tentar(function()
		return loja:UpdateAsync(id, function(atual)
			local nova
			nova, recusa = mexer(if existe(atual) then atual else nil)
			return nova
		end)
	end)
	if not ok then
		warn(`[GuildaService] A guilda {id} não foi salva: {ficha}`)
		return "Falhou"
	elseif recusa then
		lidas[id] = nil
		return recusa
	end
	guardar(id, ficha)
	return nil
end

-- Como o nome aparece para todos, segundo o filtro do Roblox. nil = o filtro não respondeu
local function filtrar(nome: string, autor: number): string?
	local ok, visto = pcall(function()
		return TextService:FilterStringAsync(nome, autor):GetNonChatStringForBroadcastAsync()
	end)
	return if ok and visto ~= "" then visto else nil
end

-- O nome já passou pelo filtro ao ser criado; passa de novo uma vez por servidor porque o filtro muda
local function nomeVisto(id: string, ficha: Ficha): string
	local guardado = nomes[id]
	if guardado and guardado.salvo == ficha.nome then
		return guardado.visto
	end
	local visto = filtrar(ficha.nome, ficha.criador) or ficha.nome
	nomes[id] = { salvo = ficha.nome, visto = visto }
	return visto
end

local function quantos(ficha: Ficha): number
	local total = 0
	for _ in ficha.membros do
		total += 1
	end
	return total
end

local function nomeDoJogador(userId: number): string
	local presente = Players:GetPlayerByUserId(userId)
	if presente then
		return presente.Name
	end
	local ok, nome = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	return if ok then nome else "–"
end

--------------------------------------------------------------------------------
-- RANKING
--------------------------------------------------------------------------------

local function lerRanking()
	while lendoRanking do
		task.wait(0.1)
	end
	local atual = ranking
	if atual and os.clock() - atual.quando < VALIDADE then
		return
	end
	lendoRanking = true
	local ok, pagina = tentar(function()
		return pontos:GetSortedAsync(false, Guildas.NO_RANKING):GetCurrentPage()
	end)
	if ok then
		local lista = {}
		for _, linha in pagina do
			table.insert(lista, { id = linha.key, pontos = linha.value })
		end
		ranking = { lista = lista, quando = os.clock() }
	else
		warn(`[GuildaService] O ranking não carregou: {pagina}`)
	end
	lendoRanking = false
end

local function montarRanking(): { any }?
	lerRanking()
	local atual = ranking
	if not atual then
		return nil
	end
	local linhas = {}
	for _, linha in atual.lista do
		local ok, ficha = ler(linha.id)
		if ok and ficha then
			table.insert(linhas, { id = linha.id, nome = nomeVisto(linha.id, ficha), membros = quantos(ficha), pontos = linha.pontos })
		end
	end
	return linhas
end

-- Guilda sem linha no ranking (nova, ou a gravação falhou ao criar) ganha uma com 0
local function pontosDe(id: string): number
	local ok, valor = tentar(function()
		return pontos:GetAsync(id)
	end)
	if ok and valor == nil then
		ok, valor = tentar(function()
			return pontos:IncrementAsync(id, 0)
		end)
		ranking = nil
	end
	return if ok and type(valor) == "number" then valor else 0
end

--------------------------------------------------------------------------------
-- PEDIDOS
--------------------------------------------------------------------------------

-- Devolve a guilda do jogador, se ele está em uma
local function minha(jogador: Player, sessao: Sessao): (boolean, Ficha?)
	if not sessao.carregou then
		local ok, id = dosJogadores.carregar(jogador.UserId)
		if not ok then
			return false, nil
		end
		sessao.guilda = if type(id) == "string" then id else nil
		sessao.carregou = true
	end
	local id = sessao.guilda
	if not id then
		return true, nil
	end
	local ok, ficha = ler(id)
	if not ok then
		return false, nil
	end
	if not ficha or not ficha.membros[tostring(jogador.UserId)] then
		sessao.guilda = nil
		return true, nil
	end
	return true, ficha
end

local function estado(jogador: Player, sessao: Sessao): any
	local ok, ficha = minha(jogador, sessao)
	if not ok then
		return nil
	end
	local dela = nil
	local id = sessao.guilda
	if ficha and id then
		dela = {
			id = id,
			nome = nomeVisto(id, ficha),
			lider = nomeDoJogador(ficha.lider),
			membros = quantos(ficha),
			pontos = pontosDe(id), -- antes do ranking: a guilda nova já aparece nele
		}
	end
	return { guilda = dela, ranking = montarRanking() }
end

-- O jogador passa a apontar para a guilda e só depois entra na lista dela
local function juntar(jogador: Player, sessao: Sessao, id: string, mexer: (Ficha?) -> (Ficha?, string?)): string?
	if not dosJogadores.salvar(jogador.UserId, id) then
		return "Falhou"
	end
	local recusa = mudar(id, mexer)
	if recusa == "Falhou" then
		sessao.carregou = false -- pode ter gravado mesmo assim: confere de novo no próximo pedido
		lidas[id] = nil
	elseif not recusa then
		sessao.guilda = id
	end
	return recusa
end

local function criar(jogador: Player, sessao: Sessao, nome: string, id: string): (string?, number?)
	local falta = ESPERA_NOME - (os.clock() - sessao.nomeEm)
	if falta > 0 then
		return "Espere", math.ceil(falta)
	end
	lidas[id] = nil
	local ok, ficha = ler(id)
	if not ok then
		return "Falhou"
	elseif ficha then
		return "Existe"
	end
	sessao.nomeEm = os.clock()
	local visto = filtrar(nome, jogador.UserId)
	if not visto then
		return "Falhou"
	elseif visto ~= nome then
		return "Proibido"
	end
	local eu, agora = jogador.UserId, os.time()
	local recusa = juntar(jogador, sessao, id, function(atual)
		if atual then
			return nil, "Existe"
		end
		return { nome = nome, criador = eu, lider = eu, criada = agora, membros = { [tostring(eu)] = agora } }, nil
	end)
	if not recusa then
		nomes[id] = { salvo = nome, visto = visto }
	end
	return recusa
end

local function entrar(jogador: Player, sessao: Sessao, id: string): string?
	lidas[id] = nil
	local ok, ficha = ler(id)
	if not ok then
		return "Falhou"
	elseif not ficha then
		return "NaoExiste"
	end
	return juntar(jogador, sessao, id, function(atual)
		if not atual then
			return nil, "NaoExiste"
		end
		atual.membros[tostring(jogador.UserId)] = os.time()
		return atual, nil
	end)
end

-- Se quem sai é o líder, fica no lugar quem está há mais tempo. Sem ninguém, a guilda acaba
local function sair(jogador: Player, sessao: Sessao, id: string): string?
	local acabou = false
	local recusa = mudar(id, function(atual)
		if not atual then
			return nil, "SemGuilda"
		end
		atual.membros[tostring(jogador.UserId)] = nil
		acabou = next(atual.membros) == nil
		if atual.lider == jogador.UserId and not acabou then
			local antigo, desde = nil, math.huge
			for membro, quando in atual.membros do
				if quando < desde then
					antigo, desde = membro, quando
				end
			end
			atual.lider = tonumber(antigo) or atual.lider
		end
		return atual, nil
	end)
	if recusa then
		return recusa
	end
	sessao.guilda = nil
	if acabou then
		tentar(function()
			return pontos:RemoveAsync(id)
		end)
		ranking = nil
	end
	dosJogadores.salvar(jogador.UserId, false)
	return nil
end

local function atender(jogador: Player, sessao: Sessao, acao: any, texto: any): (string?, any)
	if acao ~= "Ver" then
		local ok, ficha = minha(jogador, sessao)
		if not ok then
			return "Falhou"
		end
		local recusa: string?, extra: number? = nil, nil
		if acao == "Sair" then
			if not ficha then
				return "SemGuilda"
			end
			recusa = sair(jogador, sessao, sessao.guilda :: string)
		elseif acao == "Criar" or acao == "Entrar" then
			if ficha then
				return "JaTem"
			end
			local nome, motivo = Guildas.limpar(texto)
			if not nome then
				return motivo
			end
			if acao == "Criar" then
				recusa, extra = criar(jogador, sessao, nome, Guildas.chave(nome))
			else
				recusa = entrar(jogador, sessao, Guildas.chave(nome))
			end
		else
			return "Falhou"
		end
		if recusa then
			return recusa, extra
		end
	end
	local atual = estado(jogador, sessao)
	return if atual then nil else "Falhou", atual
end

-- acao: "Ver", "Criar" (nome), "Entrar" (nome) ou "Sair". Devolve (nil, { guilda, ranking }) ou (recusa, segundos)
function GuildaService.pedir(jogador: Player, acao: any, texto: any): (string?, any)
	local sessao = sessoes[jogador]
	if not sessao then
		if jogador.Parent ~= Players then
			return "Falhou"
		end
		sessao = { guilda = nil, carregou = false, ocupado = false, pedidoEm = -math.huge, nomeEm = -math.huge }
		sessoes[jogador] = sessao
	end
	if sessao.ocupado then
		return "Falhou"
	end
	sessao.ocupado = true
	-- Pediu depressa demais: espera a vez em vez de recusar
	local falta = sessao.pedidoEm + ENTRE_PEDIDOS - os.clock()
	if falta > 0 then
		task.wait(falta)
	end
	sessao.pedidoEm = os.clock()
	local ok, recusa, resposta = pcall(atender, jogador, sessao, acao, texto)
	sessao.ocupado = false
	if not ok then
		warn(`[GuildaService] {recusa}`)
		return "Falhou"
	end
	return recusa, resposta
end

Players.PlayerRemoving:Connect(function(jogador)
	sessoes[jogador] = nil
end)

return GuildaService
