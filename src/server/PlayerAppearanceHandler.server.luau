--!strict
-- PlayerAppearanceHandler
-- Veste o personagem com o visual do jogador ao entrar e a cada respawn, e recebe as
-- escolhas feitas no menu de customização.
-- O visual atual fica no Attribute "Visual" do Player (JSON), que o menu lê. Ele só aparece
-- depois que a leitura do DataStore termina, com sucesso ou não.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Articulacoes = require(ReplicatedStorage:WaitForChild("Articulacoes")) :: any
local CharacterAppearanceModule = require(ReplicatedStorage:WaitForChild("CharacterAppearanceModule")) :: any
local CatalogoAparencia = require(ReplicatedStorage:WaitForChild("CatalogoAparencia")) :: any
local AparenciaStore = require(script.Parent:WaitForChild("AparenciaStore")) :: any
local JogadorStore = require(script.Parent:WaitForChild("JogadorStore")) :: any

local REQUIRED_PARTS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local INTERVALO_TROCA = 0.5 -- segundos entre dois pedidos do mesmo jogador
local INTERVALO_SAVE = 8 -- segundos entre dois saves do mesmo jogador

-- Cotovelos e joelhos entram no modelo de onde todos nascem
local modeloInicial = StarterPlayer:FindFirstChild("StarterCharacter")
if modeloInicial and modeloInicial:IsA("Model") then
	Articulacoes.articular(modeloInicial)
end

type Sessao = {
	visual: { [string]: string },
	carregou: boolean, -- se a leitura falhou, não salva por cima do que já existia
	sujo: boolean,
	salvando: boolean,
	ultimaTroca: number,
	conexao: RBXScriptConnection?,
}

local sessoes: { [Player]: Sessao } = {}

local evento = Instance.new("RemoteEvent")
evento.Name = "SalvarAparencia"
evento.Parent = ReplicatedStorage

local function waitForRigParts(character: Model): boolean
	for _, partName in REQUIRED_PARTS do
		if not character:WaitForChild(partName, 5) or not character.Parent then
			return false
		end
	end
	return true
end

local function vestir(player: Player, character: Model)
	if not waitForRigParts(character) then
		return
	end
	Articulacoes.articular(character) -- só quem nasceu antes de o modelo ser dividido ainda precisa
	local sessao = sessoes[player]
	if sessao and player.Character == character then
		CharacterAppearanceModule.ApplyAppearance(character, CatalogoAparencia.paraAparencia(sessao.visual))
	end
end

local function publicar(player: Player, sessao: Sessao)
	player:SetAttribute("Visual", HttpService:JSONEncode(sessao.visual))
	if player.Character then
		vestir(player, player.Character)
	end
end

-- Salva o estado mais recente; trocas feitas durante a espera entram no save seguinte
local function salvar(player: Player, sessao: Sessao)
	if sessao.salvando or not sessao.carregou then
		return
	end
	sessao.salvando = true
	while sessao.sujo and sessoes[player] == sessao do
		sessao.sujo = false
		local ok, erro = AparenciaStore.salvar(player.UserId, sessao.visual)
		if not ok then
			warn(`[PlayerAppearanceHandler] Visual de {player.Name} não foi salvo: {erro}`)
			sessao.sujo = true -- tenta de novo na próxima troca ou quando o jogador sair
			break
		end
		task.wait(INTERVALO_SAVE)
	end
	sessao.salvando = false
end

evento.OnServerEvent:Connect(function(player: Player, pedido: any)
	local sessao = sessoes[player]
	local agora = os.clock()
	if not sessao or type(pedido) ~= "table" or agora - sessao.ultimaTroca < INTERVALO_TROCA then
		return
	end
	sessao.ultimaTroca = agora
	sessao.visual = CatalogoAparencia.sanear(pedido)
	sessao.sujo = true
	task.spawn(salvar, player, sessao)
	publicar(player, sessao)
end)

local function onPlayerAdded(player: Player)
	if sessoes[player] then
		return
	end
	local sessao: Sessao = {
		visual = CatalogoAparencia.sanear(nil),
		carregou = false,
		sujo = false,
		salvando = false,
		ultimaTroca = -math.huge,
		conexao = nil,
	}
	sessoes[player] = sessao
	sessao.conexao = player.CharacterAdded:Connect(function(character)
		vestir(player, character)
	end)
	if player.Character then
		task.spawn(vestir, player, player.Character)
	end

	local ok, salvo = AparenciaStore.carregar(player.UserId)
	if sessoes[player] ~= sessao then
		return -- saiu enquanto carregava
	end
	sessao.carregou = ok
	if ok and salvo and not sessao.sujo then
		sessao.visual = CatalogoAparencia.sanear(salvo)
	elseif not ok then
		warn(`[PlayerAppearanceHandler] Visual de {player.Name} não carregou: {salvo}`)
		player:SetAttribute(JogadorStore.SEM_SAVE, true)
	end
	publicar(player, sessao)
end

local function salvarSaida(player: Player, sessao: Sessao)
	if sessao.sujo and sessao.carregou then
		local ok, erro = AparenciaStore.salvar(player.UserId, sessao.visual)
		if ok then
			sessao.sujo = false
		else
			warn(`[PlayerAppearanceHandler] Visual de {player.Name} não foi salvo na saída: {erro}`)
		end
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	local sessao = sessoes[player]
	if not sessao then
		return
	end
	sessoes[player] = nil
	if sessao.conexao then
		sessao.conexao:Disconnect()
	end
	salvarSaida(player, sessao)
end)

for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

game:BindToClose(function()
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
end)
