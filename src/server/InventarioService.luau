--!strict
-- InventarioService: o inventário de cada jogador no servidor. As regras ficam no Inventario e os
-- itens no Itens (shared). Aqui: carregar, salvar, vestir o personagem e somar os bônus.
-- O estado fica no Attribute "Inventario" do Player (JSON), que o menu lê. O personagem recebe o
-- Attribute "Arma" (id do item na mão direita), que o Saque lê; sem ele o combate é desarmado. O do escudo,
-- na mão esquerda, é "Escudo". A qualidade dos dois vai em "ArmaQualidade" e "EscudoQualidade" (Itens.naMao).
-- Para dar ou tirar itens de outro script: InventarioService.dar, tirar e contar.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Articulacoes = require(ReplicatedStorage:WaitForChild("Articulacoes")) :: any
local Aparencia = require(ReplicatedStorage:WaitForChild("CharacterAppearanceModule")) :: any
local Armadura = require(ReplicatedStorage:WaitForChild("Armadura")) :: any
local Inventario = require(ReplicatedStorage:WaitForChild("Inventario")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local JogadorStore = require(script.Parent:WaitForChild("JogadorStore")) :: any
local Qualidade = require(ReplicatedStorage:WaitForChild("Qualidade")) :: any
local RPGConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RPGConfig")) :: any
local Status = require(ReplicatedStorage:WaitForChild("Status")) :: any
local StatusService = require(script.Parent:WaitForChild("RPG"):WaitForChild("StatusService")) :: any

local MEMBROS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local INTERVALO_PEDIDO = 0.08 -- segundos entre dois pedidos do mesmo jogador
local INTERVALO_SAVE = 8 -- segundos entre dois saves do mesmo jogador

type Sessao = {
	dados: any,
	pronto: boolean, -- a leitura terminou: já dá para mexer
	carregou: boolean, -- se a leitura falhou, não salva por cima do que já existia
	sujo: boolean,
	salvando: boolean,
	ultimoPedido: number,
	conexao: RBXScriptConnection?,
}

local loja = JogadorStore.nova("PlayerInventory_v1", "Inventario")
local sessoes: { [Player]: Sessao } = {}

local InventarioService = {}

local function vestir(player: Player, personagem: Model)
	for _, nome in MEMBROS do
		if not personagem:WaitForChild(nome, 5) then
			return
		end
	end
	local sessao = sessoes[player]
	if not sessao or not sessao.pronto or player.Character ~= personagem then
		return
	end
	local equipados = Inventario.ids(sessao.dados.equipados)
	local function qualidade(espaco: string): number?
		local pilha = sessao.dados.equipados[espaco]
		return pilha and pilha.q
	end
	Articulacoes.articular(personagem)
	Aparencia.ApplyEquipment(personagem, equipados)

	local item = Itens.obter(equipados.MaoDireita)
	local arma = if item and item.arma then equipados.MaoDireita else nil
	personagem:SetAttribute("ArmaQualidade", if arma then qualidade("MaoDireita") else nil)
	if personagem:GetAttribute("Arma") ~= arma then
		-- Largou a arma ou pegou uma estando desarmado: sai do combate. Trocar uma pela outra não
		if not arma or not personagem:GetAttribute("Arma") then
			personagem:SetAttribute("EspadaSacada", false)
			personagem:SetAttribute("Bloqueando", false)
		end
		personagem:SetAttribute("Arma", arma)
	end
	-- O cliente monta o escudo no braço e o Combate usa os números dele
	local escudo = Itens.obter(equipados.MaoEsquerda)
	local temEscudo = escudo ~= nil and escudo.escudo ~= nil
	personagem:SetAttribute("EscudoQualidade", if temEscudo then qualidade("MaoEsquerda") else nil)
	personagem:SetAttribute("Escudo", if temEscudo then equipados.MaoEsquerda else nil)
end

-- Salva o estado mais recente; mudanças feitas durante a espera entram no save seguinte
local function salvar(player: Player, sessao: Sessao)
	if sessao.salvando or not sessao.carregou then
		return
	end
	sessao.salvando = true
	while sessao.sujo and sessoes[player] == sessao do
		sessao.sujo = false
		local ok, erro = loja.salvar(player.UserId, sessao.dados)
		if not ok then
			warn(`[InventarioService] Inventário de {player.Name} não foi salvo: {erro}`)
			sessao.sujo = true -- tenta de novo na próxima mudança ou quando o jogador sair
			break
		end
		task.wait(INTERVALO_SAVE)
	end
	sessao.salvando = false
end

local function publicar(player: Player, sessao: Sessao)
	player:SetAttribute("Inventario", HttpService:JSONEncode({
		mochila = sessao.dados.mochila,
		equipados = sessao.dados.equipados,
	}))
end

local function publicarEquipados(player: Player, sessao: Sessao)
	local vestidos = Inventario.vestidos(sessao.dados.equipados)
	Armadura.publicar(player, vestidos)
	StatusService.SetBonus(player, Itens.somarBonus(vestidos), Itens.somarVida(vestidos))
	if player.Character then
		task.spawn(vestir, player, player.Character)
	end
end

local function mudou(player: Player, sessao: Sessao)
	sessao.sujo = true
	publicar(player, sessao)
	task.spawn(salvar, player, sessao)
end

local function sessaoPronta(player: Player): Sessao?
	local sessao = sessoes[player]
	return if sessao and sessao.pronto then sessao else nil
end

-- Os status podem carregar depois do inventário: até lá tudo passa, e conferirEquipados revê quando chegarem
local function podeUsar(player: Player, id: string): boolean
	return StatusService.Get(player) == nil or Status.podeUsar(player, Itens.obter(id), RPGConfig.Atributos)
end

-- Guarda o que o jogador não pode mais usar, como depois de redistribuir os pontos
local function conferirEquipados(player: Player)
	local sessao = sessaoPronta(player)
	-- Sem os status de verdade ele parece nível 1: não tirar o equipamento por isso
	if not sessao or player:GetAttribute(JogadorStore.SEM_SAVE) then
		return
	end
	local guardou = false
	for espaco, pilha in table.clone(sessao.dados.equipados) do
		if not podeUsar(player, pilha.id) then
			if not Inventario.desequipar(sessao.dados, espaco) then
				-- Mochila cheia: fica guardado e volta quando houver lugar, na próxima entrada
				sessao.dados.equipados[espaco] = nil
				table.insert(sessao.dados.perdidos, pilha)
			end
			guardou = true
		end
	end
	if guardou then
		mudou(player, sessao)
		publicarEquipados(player, sessao)
	end
end

StatusService.aoMudar(conferirEquipados)

--------------------------------------------------------------------------------
-- PARA OUTROS SCRIPTS (loot, loja, missões)
--------------------------------------------------------------------------------

-- Devolve quantas unidades não couberam na mochila (0 = entrou tudo). Cada equipamento sai com uma qualidade
-- sorteada; para escolher (prêmio, loja), passar "qualidade" de 0 a 100
function InventarioService.dar(player: Player, id: string, n: number?, qualidade: number?): number
	local sessao = sessaoPronta(player)
	local quantidade = n or 1
	if not sessao then
		return quantidade
	end
	local resta = Inventario.adicionar(sessao.dados, id, quantidade, if Qualidade.valida(qualidade) then qualidade else nil)
	if resta < quantidade then
		mudou(player, sessao)
	end
	return resta
end

-- Tira da mochila. Se não houver tudo isso, não tira nada e devolve false
function InventarioService.tirar(player: Player, id: string, n: number?): boolean
	local sessao = sessaoPronta(player)
	if not sessao or not Inventario.remover(sessao.dados, id, n) then
		return false
	end
	mudou(player, sessao)
	return true
end

-- O que está vestido, por espaço ({ MaoEsquerda = "EscudoMadeira", ... }). Só para ler
function InventarioService.equipados(player: Player): { [string]: string }?
	local sessao = sessaoPronta(player)
	return if sessao then Inventario.ids(sessao.dados.equipados) else nil
end

function InventarioService.contar(player: Player, id: string): number
	local sessao = sessaoPronta(player)
	return if sessao then Inventario.contar(sessao.dados, id) else 0
end

--------------------------------------------------------------------------------
-- PEDIDOS DO MENU
--------------------------------------------------------------------------------

function InventarioService.pedido(player: Player, acao: any, a: any, b: any)
	local sessao = sessaoPronta(player)
	local agora = os.clock()
	if not sessao or agora - sessao.ultimoPedido < INTERVALO_PEDIDO then
		return
	end
	sessao.ultimoPedido = agora
	if acao == "Mover" then
		if Inventario.mover(sessao.dados, a, b) then
			mudou(player, sessao)
		end
		return
	elseif acao == "Ordenar" then
		if Inventario.ordenar(sessao.dados, a, b == true) then
			mudou(player, sessao)
		end
		return
	end
	local feito = false
	local function pode(id: string): boolean
		return podeUsar(player, id)
	end
	if acao == "Equipar" then
		feito = Inventario.equipar(sessao.dados, a, pode)
	elseif acao == "Desequipar" then
		feito = Inventario.desequipar(sessao.dados, a, b, pode)
	end
	if feito then
		mudou(player, sessao)
		publicarEquipados(player, sessao)
	end
end

--------------------------------------------------------------------------------
-- ENTRADA E SAÍDA
--------------------------------------------------------------------------------

function InventarioService.entrar(player: Player)
	if sessoes[player] then
		return
	end
	local sessao: Sessao = {
		dados = Inventario.novo(),
		pronto = false,
		carregou = false,
		sujo = false,
		salvando = false,
		ultimoPedido = -math.huge,
		conexao = nil,
	}
	sessoes[player] = sessao
	sessao.conexao = player.CharacterAdded:Connect(function(personagem)
		vestir(player, personagem)
	end)

	local ok, salvo = loja.carregar(player.UserId)
	if sessoes[player] ~= sessao then
		return -- saiu enquanto carregava
	end
	if ok then
		sessao.dados, sessao.sujo = Inventario.sanear(salvo)
	else
		warn(`[InventarioService] Inventário de {player.Name} não carregou: {salvo}`)
		player:SetAttribute(JogadorStore.SEM_SAVE, true)
	end
	sessao.carregou = ok
	sessao.pronto = true
	publicar(player, sessao)
	publicarEquipados(player, sessao)
	conferirEquipados(player)
	task.spawn(salvar, player, sessao)
end

local function salvarSaida(player: Player, sessao: Sessao)
	if sessao.sujo and sessao.carregou then
		local ok, erro = loja.salvar(player.UserId, sessao.dados)
		if ok then
			sessao.sujo = false
		else
			warn(`[InventarioService] Inventário de {player.Name} não foi salvo na saída: {erro}`)
		end
	end
end

function InventarioService.sair(player: Player)
	local sessao = sessoes[player]
	if not sessao then
		return
	end
	sessoes[player] = nil
	if sessao.conexao then
		sessao.conexao:Disconnect()
	end
	salvarSaida(player, sessao)
	StatusService.SetBonus(player, nil)
end

function InventarioService.desligar()
	local pendentes = 0
	for player, sessao in sessoes do
		pendentes += 1
		task.spawn(function()
			salvarSaida(player, sessao)
			pendentes -= 1
		end)
	end
	local limite = os.clock() + 20
	while pendentes > 0 and os.clock() < limite do
		task.wait(0.1)
	end
end

return InventarioService
