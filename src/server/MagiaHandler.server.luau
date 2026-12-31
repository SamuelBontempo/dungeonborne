--!strict
-- MagiaHandler: recebe os pedidos de magia dos jogadores (RemoteEvent "MagiaEvent") e guarda o que cada um equipou nas casas
-- de 1 a 9: DataStore próprio e Attribute "Magias" do Player (JSON). As regras do lançamento ficam no MagiaService.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Magias = require(ReplicatedStorage:WaitForChild("Magias")) :: any
local JogadorStore = require(script.Parent:WaitForChild("JogadorStore")) :: any
local MagiaService = require(script.Parent:WaitForChild("MagiaService")) :: any

local INTERVALO_SAVE = 8 -- segundos entre dois saves do mesmo jogador

type Sessao = { equipadas: any, carregou: boolean, sujo: boolean, salvando: boolean }

local loja = JogadorStore.nova("PlayerSpells_v1", "Magias")
local sessoes: { [Player]: Sessao } = {}

local function publicar(player: Player, sessao: Sessao)
	player:SetAttribute(Magias.ATRIBUTO, HttpService:JSONEncode(sessao.equipadas))
end

local function gravar(player: Player, sessao: Sessao): boolean
	sessao.sujo = false
	local ok, erro = loja.salvar(player.UserId, sessao.equipadas)
	if not ok then
		sessao.sujo = true -- tenta de novo na próxima mudança ou quando o jogador sair
		warn(`[MagiaHandler] Magias de {player.Name} não foram salvas: {erro}`)
	end
	return ok
end

-- Mudanças feitas durante a espera entram no save seguinte
local function salvar(player: Player, sessao: Sessao)
	if sessao.salvando or not sessao.carregou then
		return
	end
	sessao.salvando = true
	while sessao.sujo and sessoes[player] == sessao and gravar(player, sessao) do
		task.wait(INTERVALO_SAVE)
	end
	sessao.salvando = false
end

MagiaService.evento.OnServerEvent:Connect(function(player: Player, acao: any, a: any, b: any, c: any)
	local sessao = sessoes[player]
	if not sessao or sessao.equipadas == nil then
		return
	end
	if acao == "Conjurar" then
		MagiaService.conjurar(player, sessao.equipadas, a)
	elseif acao == "Soltar" then
		MagiaService.soltar(player)
	elseif acao == "Lancar" then
		MagiaService.lancar(player, a, b, c)
	elseif acao == "Estourar" then
		MagiaService.estourar(player, a, b)
	elseif acao == "Cancelar" then
		MagiaService.cancelar(player)
	elseif acao == "Equipar" then
		local novas = Magias.equipar(sessao.equipadas, a, b)
		if novas then
			sessao.equipadas = novas
			sessao.sujo = true
			publicar(player, sessao)
			salvar(player, sessao)
		end
	end
end)

local function entrar(player: Player)
	if sessoes[player] then
		return
	end
	local sessao: Sessao = { equipadas = nil, carregou = false, sujo = false, salvando = false }
	sessoes[player] = sessao
	player.CharacterAdded:Connect(function()
		MagiaService.renasceu(player)
	end)
	local ok, salvo = loja.carregar(player.UserId)
	if sessoes[player] ~= sessao then
		return -- saiu enquanto carregava
	end
	sessao.carregou = ok
	if not ok then
		player:SetAttribute(JogadorStore.SEM_SAVE, true) -- joga com nada equipado, e nada é salvo por cima
		warn(`[MagiaHandler] Magias de {player.Name} não carregaram: {salvo}`)
	end
	sessao.equipadas = Magias.sanear(if ok then salvo else nil)
	publicar(player, sessao)
end

local function sair(player: Player)
	local sessao = sessoes[player]
	sessoes[player] = nil
	MagiaService.esquecer(player)
	if sessao and sessao.sujo and sessao.carregou then
		gravar(player, sessao)
	end
end

Players.PlayerAdded:Connect(entrar)
Players.PlayerRemoving:Connect(sair) -- ao desligar, o JogadorStore espera estes saves
for _, player in Players:GetPlayers() do
	task.spawn(entrar, player)
end
