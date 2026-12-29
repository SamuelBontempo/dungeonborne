--!strict
-- PreferenciasHandler: guarda as configurações e as teclas de cada jogador. Só o cliente usa esses
-- valores: o servidor lê ao entrar, publica no Attribute "Preferencias" do Player (JSON) e salva o que
-- o menu manda pelo RemoteEvent "SalvarPreferencias".

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Preferencias = require(ReplicatedStorage:WaitForChild("Preferencias")) :: any
local JogadorStore = require(script.Parent:WaitForChild("JogadorStore")) :: any

local INTERVALO_SAVE = 8 -- segundos entre dois saves do mesmo jogador

type Sessao = {
	dados: any, -- nil = nada mudou desde que entrou
	carregou: boolean, -- se a leitura falhou, não salva por cima do que já existia
	sujo: boolean,
	salvando: boolean,
}

local loja = JogadorStore.nova("PlayerPreferences_v1", "Preferencias")
local sessoes: { [Player]: Sessao } = {}

local evento = Instance.new("RemoteEvent")
evento.Name = "SalvarPreferencias"
evento.Parent = ReplicatedStorage

local function gravar(player: Player, sessao: Sessao): boolean
	sessao.sujo = false
	local ok, erro = loja.salvar(player.UserId, sessao.dados)
	if not ok then
		sessao.sujo = true -- tenta de novo na próxima mudança ou quando o jogador sair
		warn(`[PreferenciasHandler] Configurações de {player.Name} não foram salvas: {erro}`)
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

evento.OnServerEvent:Connect(function(player: Player, pedido: any)
	local sessao = sessoes[player]
	if sessao and type(pedido) == "table" then
		sessao.dados = Preferencias.sanear(pedido)
		sessao.sujo = true
		salvar(player, sessao)
	end
end)

local function entrar(player: Player)
	if sessoes[player] then
		return
	end
	local sessao: Sessao = { dados = nil, carregou = false, sujo = false, salvando = false }
	sessoes[player] = sessao
	local ok, salvo = loja.carregar(player.UserId)
	if sessoes[player] ~= sessao then
		return -- saiu enquanto carregava
	end
	sessao.carregou = ok
	if not ok then
		warn(`[PreferenciasHandler] Configurações de {player.Name} não carregaram: {salvo}`)
	end
	player:SetAttribute(Preferencias.ATRIBUTO, HttpService:JSONEncode(Preferencias.sanear(if ok then salvo else nil)))
	salvar(player, sessao) -- mudou alguma coisa antes de a leitura terminar
end

local function sair(player: Player)
	local sessao = sessoes[player]
	sessoes[player] = nil
	if sessao and sessao.sujo and sessao.carregou then
		gravar(player, sessao)
	end
end

Players.PlayerAdded:Connect(entrar)
Players.PlayerRemoving:Connect(sair) -- ao desligar, o JogadorStore espera estes saves
for _, player in Players:GetPlayers() do
	task.spawn(entrar, player)
end
