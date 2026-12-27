--!strict
-- DataService: carrega e salva os status dos players em um DataStore.
-- Recebe o UserId em vez do Player, então também consegue salvar em segundo plano
-- depois que o player já saiu do jogo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local RPGConfig = require(ReplicatedStorage.Shared.RPGConfig)

type StatusData = RPGConfig.StatusData

local DataService = {}

-- No Studio usamos um DataStore separado para não misturar com os dados reais do jogo.
local STORE_NAME = "PlayerStatus_v1"
if RunService:IsStudio() then
	STORE_NAME = STORE_NAME .. "_Studio"
end

local SAVE_VERSION = 1
local MAX_ATTEMPTS = 3
local RETRY_DELAY = 1

local dataStore = DataStoreService:GetDataStore(STORE_NAME)

local function isValidNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function keyFor(userId: number): string
	-- Prefixo fixo + UserId (compatível com pedidos de exclusão de dados / RTBF).
	return "Player_" .. tostring(userId)
end

local function isStudioAccessDenied(message: string): boolean
	return string.find(message, "Studio access to APIs is not allowed", 1, true) ~= nil
		or string.find(message, "StudioAccessToApisNotAllowed", 1, true) ~= nil
end

-- Carrega os status salvos do player.
-- Retorna (status, nil) em sucesso (tabela vazia se for o primeiro acesso)
-- ou (nil, erro) se todas as tentativas falharem.
function DataService.Load(userId: number): (StatusData?, string?)
	local key = keyFor(userId)
	local lastError = "erro desconhecido"

	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(function()
			return dataStore:GetAsync(key)
		end)

		if ok then
			if type(result) == "table" and type(result.Status) == "table" then
				return result.Status :: StatusData, nil
			end
			-- Sem dados salvos (primeiro acesso) ou formato inesperado: usa os padrões.
			return {} :: StatusData, nil
		end

		lastError = tostring(result)
		if isStudioAccessDenied(lastError) then
			return nil, lastError
		end

		warn(string.format("[DataService] Falha ao carregar %s (tentativa %d/%d): %s", key, attempt, MAX_ATTEMPTS, lastError))
		if attempt < MAX_ATTEMPTS then
			task.wait(RETRY_DELAY * attempt)
		end
	end

	return nil, lastError
end

-- Salva os status do player. Retorna (true, nil) em sucesso ou (false, erro).
function DataService.Save(userId: number, status: StatusData): (boolean, string?)
	if type(status) ~= "table" then
		return false, "status inválido"
	end

	-- Copia e valida antes de enviar (um valor inválido faria o save inteiro falhar).
	local snapshot: StatusData = {}
	for statName, value in status do
		if type(statName) ~= "string" or not isValidNumber(value) then
			local message = string.format("valor inválido para salvar: %s = %s", tostring(statName), tostring(value))
			warn(string.format("[DataService] %s", message))
			return false, message
		end
		snapshot[statName] = value
	end

	local key = keyFor(userId)
	local payload = {
		Version = SAVE_VERSION,
		Status = snapshot,
		UpdatedAt = os.time(),
	}
	local lastError = "erro desconhecido"

	for attempt = 1, MAX_ATTEMPTS do
		local ok, err = pcall(function()
			dataStore:UpdateAsync(key, function()
				return payload, { userId }
			end)
		end)

		if ok then
			return true, nil
		end

		lastError = tostring(err)
		if isStudioAccessDenied(lastError) then
			warn("[DataService] DataStore indisponível no Studio (ative 'Enable Studio Access to API Services' nas configurações do jogo para testar localmente).")
			return false, lastError
		end
		warn(string.format("[DataService] Falha ao salvar %s (tentativa %d/%d): %s", key, attempt, MAX_ATTEMPTS, lastError))
		if attempt < MAX_ATTEMPTS then
			task.wait(RETRY_DELAY * attempt)
		end
	end

	return false, lastError
end

return DataService
