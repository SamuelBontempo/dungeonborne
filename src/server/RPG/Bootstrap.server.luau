--!strict
-- Bootstrap: inicializa os status de cada player (carregando do DataStore)
-- e mantém o salvamento automático, ao sair e ao desligar o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JogadorStore = require(script.Parent.Parent:WaitForChild("JogadorStore")) :: any
local DataService = require(script.Parent.DataService)
local StatusService = require(script.Parent.StatusService)
local RPGConfig = require(ReplicatedStorage.Shared.RPGConfig)

type StatusData = RPGConfig.StatusData

type Session = {
	loaded: boolean,
	saving: boolean,
	active: boolean,
	characterAdded: RBXScriptConnection?,
}

local AUTOSAVE_INTERVAL = 120 -- segundos
local RETRY_DELAYS = { 2, 5, 10 } -- tentativas extras se o save ao sair falhar

local sessions: { [Player]: Session } = {}

-- Salva o status atual do player. Se já houver um save em andamento:
-- - waitForInFlight = false: ignora (usado pelo autosave);
-- - waitForInFlight = true: espera terminar e salva o estado mais recente.
local function savePlayer(player: Player, session: Session, waitForInFlight: boolean): (boolean, string?)
	if not session.loaded then
		return false, "dados não carregados"
	end

	if session.saving then
		if not waitForInFlight then
			return false, "save já em andamento"
		end
		local deadline = os.clock() + 10
		while session.saving and os.clock() < deadline do
			task.wait(0.1)
		end
		if session.saving then
			return false, "timeout aguardando save anterior"
		end
	end

	local status = StatusService.Get(player)
	if not status then
		return false, "status indisponível"
	end

	session.saving = true
	local ok, err = DataService.Save(player.UserId, status)
	session.saving = false
	return ok, err
end

-- Última tentativa de salvar depois que o Player já saiu (usa apenas o snapshot).
local function retrySaveInBackground(userId: number, snapshot: StatusData)
	for _, delay in RETRY_DELAYS do
		task.wait(delay)
		local ok = DataService.Save(userId, snapshot)
		if ok then
			return
		end
	end
	warn(string.format("[Bootstrap] Não foi possível salvar os status do UserId %d após novas tentativas.", userId))
end

local function setupPlayer(player: Player, session: Session)
	local savedStatus, loadError = DataService.Load(player.UserId)
	if not session.active then
		return -- player saiu enquanto os dados carregavam
	end

	if savedStatus then
		StatusService.Create(player, savedStatus)
		session.loaded = true
	else
		-- Falhou ao carregar: usa os padrões, mas NÃO salva por cima dos dados antigos.
		warn(string.format(
			"[Bootstrap] Status de %s não carregaram (%s); usando padrões sem salvar.",
			player.Name,
			tostring(loadError)
		))
		player:SetAttribute(JogadorStore.SEM_SAVE, true) -- antes do Create: o inventário consulta
		StatusService.Create(player)
		session.loaded = false
	end

	session.characterAdded = player.CharacterAdded:Connect(function(character)
		StatusService.BindCharacter(player, character)
	end)

	if player.Character then
		StatusService.BindCharacter(player, player.Character)
	end
end

local function addPlayer(player: Player)
	local session: Session = {
		loaded = false,
		saving = false,
		active = true,
		characterAdded = nil,
	}
	sessions[player] = session
	task.spawn(setupPlayer, player, session)
end

Players.PlayerAdded:Connect(addPlayer)
for _, player in Players:GetPlayers() do
	addPlayer(player)
end

Players.PlayerRemoving:Connect(function(player)
	local session = sessions[player]
	local userId = player.UserId

	if not session then
		StatusService.Destroy(player)
		return
	end

	session.active = false
	if session.characterAdded then
		session.characterAdded:Disconnect()
		session.characterAdded = nil
	end

	local saved = false
	if session.loaded then
		saved = savePlayer(player, session, true)
	end

	local snapshot = StatusService.Get(player)
	sessions[player] = nil
	StatusService.Destroy(player)

	if session.loaded and not saved and snapshot then
		-- O Player já saiu, mas o snapshot permite tentar de novo em segundo plano.
		task.spawn(retrySaveInBackground, userId, snapshot)
	end
end)

-- Salvamento automático periódico.
task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL)
		for player, session in sessions do
			if session.loaded then
				task.spawn(savePlayer, player, session, false)
			end
		end
	end
end)

-- Salva todos os players quando o servidor for desligado.
game:BindToClose(function()
	local pending = 0
	for player, session in sessions do
		if session.loaded then
			pending += 1
			task.spawn(function()
				savePlayer(player, session, true)
				pending -= 1
			end)
		end
	end

	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)
