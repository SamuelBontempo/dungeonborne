--!strict
-- StatusService: gerencia as variáveis de cada player no servidor
-- (status vitais, atributos e progressão como LVL/EXP).
-- Os valores também ficam expostos como Attributes no Player
-- (ex.: player:GetAttribute("HP"), player:GetAttribute("MaxHP"), player:GetAttribute("LVL")),
-- assim o client consegue ler sem precisar de RemoteEvents.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RPGConfig = require(ReplicatedStorage.Shared.RPGConfig)
local Status = require(ReplicatedStorage:WaitForChild("Status")) :: any

type StatDefinition = RPGConfig.StatDefinition
type StatusData = RPGConfig.StatusData

local StatusService = {}

local statusByPlayer: { [Player]: StatusData } = {}
local bonusByPlayer: { [Player]: StatusData } = {} -- atributos somados pelo equipamento
local vidaByPlayer: { [Player]: number } = {} -- vida máxima somada pela armadura
local characterConnections: { [Player]: { RBXScriptConnection } } = {}
local applyingToHumanoid: { [Player]: boolean } = {}
local ouvintes: { (Player) -> () } = {} -- ver StatusService.aoMudar

-- Lookup por nome de variável (HP, MP, STR, LVL, EXP, ...).
local definitions: { [string]: StatDefinition } = {}
for _, definition in RPGConfig.Stats do
	definitions[definition.Name] = definition
end

local function isValidNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function maxNameFor(statName: string): string
	return "Max" .. statName
end

-- Aplica os limites mínimo e máximo (quando definidos) de uma variável simples.
local function clampPlainValue(definition: StatDefinition, value: number): number
	return math.clamp(value, definition.Min or -math.huge, definition.Max or math.huge)
end

-- Descobre qual variável "statName" representa.
-- Retorna (definição, isMax) ou (nil, false) se o nome não existir.
local function resolveStat(statName: string): (StatDefinition?, boolean)
	local definition = definitions[statName]
	if definition then
		return definition, false
	end

	local baseName = string.match(statName, "^Max(.+)$")
	if baseName then
		local baseDefinition = definitions[baseName]
		if baseDefinition and baseDefinition.Kind == "Vital" then
			return baseDefinition, true
		end
	end

	return nil, false
end

local function buildDefaultStatus(): StatusData
	local status: StatusData = {}
	for _, definition in RPGConfig.Stats do
		status[definition.Name] = definition.Default
		if definition.Kind == "Vital" then
			status[maxNameFor(definition.Name)] = definition.Default
		end
	end
	return status
end

-- Aplica dados salvos em cima dos padrões (ignora campos inválidos/desconhecidos).
local function applySavedData(status: StatusData, saved: StatusData)
	for _, definition in RPGConfig.Stats do
		local savedValue = saved[definition.Name]
		if definition.Kind == "Vital" then
			local maxName = maxNameFor(definition.Name)
			local savedMax = saved[maxName]
			if isValidNumber(savedMax) then
				status[maxName] = math.max(0, savedMax)
			end
			if isValidNumber(savedValue) then
				status[definition.Name] = math.clamp(savedValue, 0, status[maxName])
			end
		elseif isValidNumber(savedValue) then
			status[definition.Name] = clampPlainValue(definition, savedValue)
		end
	end
end

-- Pontos que o jogador ainda não distribuiu. Não são salvos: saem do nível e do que já foi gasto
local function pontosLivres(status: StatusData): number
	return Status.livres(status.LVL, status, RPGConfig.Atributos)
end

-- Um save com valores impossíveis, ou de antes de os pontos existirem, recomeça a distribuição
local function conferirAtributos(status: StatusData)
	for _, nome in RPGConfig.Atributos do
		status[nome] = math.clamp(math.floor(status[nome]), Status.BASE, Status.MAXIMO)
	end
	if pontosLivres(status) < 0 then
		for _, nome in RPGConfig.Atributos do
			status[nome] = Status.BASE
		end
	end
end

-- Atributo já com o bônus do equipamento: é o que o jogo usa e o que aparece no menu.
local function withBonus(player: Player, statName: string, base: number): number
	local bonus = bonusByPlayer[player]
	return base + (bonus and bonus[statName] or 0)
end

local function syncAttributes(player: Player, status: StatusData)
	for _, definition in RPGConfig.Stats do
		player:SetAttribute(definition.Name, withBonus(player, definition.Name, status[definition.Name]))
		if definition.Kind == "Vital" then
			local maxName = maxNameFor(definition.Name)
			player:SetAttribute(maxName, status[maxName])
		elseif definition.Kind == "Attribute" then
			player:SetAttribute(definition.Name .. "Base", status[definition.Name])
		end
	end
	player:SetAttribute("Pontos", pontosLivres(status))
end

local function getHumanoid(player: Player): Humanoid?
	local character = player.Character
	if not character then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local function disconnectCharacter(player: Player)
	local connections = characterConnections[player]
	if not connections then
		return
	end
	characterConnections[player] = nil
	for _, connection in connections do
		connection:Disconnect()
	end
end

local function applyHealthToHumanoid(player: Player, status: StatusData)
	local humanoid = getHumanoid(player)
	if not humanoid then
		return
	end

	applyingToHumanoid[player] = true
	local ok, err = pcall(function()
		humanoid.MaxHealth = status.MaxHP
		humanoid.Health = status.HP
	end)
	applyingToHumanoid[player] = nil

	if not ok then
		warn(string.format("[StatusService] Falha ao aplicar HP em %s: %s", player.Name, tostring(err)))
	end
end

-- Refaz os máximos de vida, SP e mana. A parte cheia da barra continua a mesma: distribuir pontos no meio
-- da luta não cura
local function refazerMaximos(player: Player, status: StatusData)
	for vital, atributo in Status.VITAIS do
		local maximo = maxNameFor(vital)
		local novo = Status.maximo(vital, definitions[vital].Default, withBonus(player, atributo, status[atributo]))
		if vital == "HP" then
			novo += vidaByPlayer[player] or 0
		end
		local antes = status[maximo]
		if novo ~= antes then
			status[vital] = if antes > 0 then status[vital] / antes * novo else novo
			status[maximo] = novo
			if vital == "HP" then
				applyHealthToHumanoid(player, status)
			end
		end
	end
end

-- Os pontos, o nível ou os atributos base mudaram
local function mudou(player: Player, status: StatusData)
	refazerMaximos(player, status)
	syncAttributes(player, status)
	for _, avisar in ouvintes do
		task.spawn(avisar, player)
	end
end

-- Chama fn(player) quando os status carregam e sempre que o nível ou um atributo base muda
function StatusService.aoMudar(fn: (Player) -> ())
	table.insert(ouvintes, fn)
end

-- Cria as variáveis do player (chamado quando o player entra).
-- Se "savedData" for passado (dados carregados do DataStore), aplica em cima dos padrões.
function StatusService.Create(player: Player, savedData: StatusData?): StatusData
	local existing = statusByPlayer[player]
	if existing then
		return existing
	end

	local status = buildDefaultStatus()
	if savedData then
		applySavedData(status, savedData)
	end
	conferirAtributos(status)
	statusByPlayer[player] = status
	mudou(player, status)
	return status
end

-- Troca o bônus do equipamento (só atributos como "STR"; vitais e progressão são ignorados) e a vida da armadura.
-- Ele nunca entra no valor base, então não é salvo junto. Pode ser chamado antes do Create.
function StatusService.SetBonus(player: Player, bonus: StatusData?, vida: number?)
	local valid: StatusData = {}
	for statName, value in bonus or {} do
		local definition = definitions[statName]
		if definition and definition.Kind == "Attribute" and isValidNumber(value) then
			valid[statName] = value
		end
	end
	bonusByPlayer[player] = if bonus then valid else nil
	vidaByPlayer[player] = if bonus and isValidNumber(vida) then vida else nil
	local status = statusByPlayer[player]
	if status then
		refazerMaximos(player, status)
		syncAttributes(player, status)
	end
end

-- Retorna uma cópia da tabela de variáveis do player (ou nil se ainda não foi criada).
-- São os valores base, sem o bônus do equipamento (é o que vai para o DataStore).
-- Por ser uma cópia, alterá-la não muda os valores de verdade: use Set/Add.
function StatusService.Get(player: Player): StatusData?
	local status = statusByPlayer[player]
	if not status then
		return nil
	end
	return table.clone(status)
end

-- Retorna uma variável específica (ex.: "HP", "MaxHP", "STR", "LVL", "EXP"), já com o
-- bônus do equipamento.
function StatusService.GetStat(player: Player, statName: string): number?
	local status = statusByPlayer[player]
	if not status then
		return nil
	end
	local base = status[statName]
	return if base then withBonus(player, statName, base) else nil
end

-- Define uma variável. Aceita status atuais ("HP", "MP", "SP"), atributos ("STR", ...),
-- progressão ("LVL", "EXP") e os máximos vitais ("MaxHP", "MaxMP", "MaxSP").
-- Retorna true se aplicou.
function StatusService.Set(player: Player, statName: string, value: number): boolean
	local status = statusByPlayer[player]
	if not status or not isValidNumber(value) then
		return false
	end

	local definition, isMax = resolveStat(statName)
	if not definition then
		return false
	end

	if definition.Kind ~= "Vital" then
		local clamped = clampPlainValue(definition, value)
		status[statName] = clamped
		if statName == "EXP" then
			player:SetAttribute(statName, clamped)
		else
			mudou(player, status)
		end
		return true
	end

	if isMax then
		local newMax = math.max(0, value)
		status[statName] = newMax
		player:SetAttribute(statName, newMax)
		-- Se o máximo caiu abaixo do atual, ajusta o atual junto.
		if status[definition.Name] > newMax then
			status[definition.Name] = newMax
			player:SetAttribute(definition.Name, newMax)
		end
	else
		local clamped = math.clamp(value, 0, status[maxNameFor(statName)])
		status[statName] = clamped
		player:SetAttribute(statName, clamped)
	end

	if definition.Name == "HP" then
		applyHealthToHumanoid(player, status)
	end
	return true
end

-- Soma (ou subtrai, com valor negativo) uma variável.
function StatusService.Add(player: Player, statName: string, amount: number): boolean
	local status = statusByPlayer[player]
	if not status or not isValidNumber(amount) or type(status[statName]) ~= "number" then
		return false
	end
	return StatusService.Set(player, statName, status[statName] + amount)
end

-- Dá EXP ao player. Ao completar a meta do nível ele sobe, e o que sobrar conta para o próximo.
-- No nível máximo o EXP fica em zero.
function StatusService.AddExp(player: Player, amount: number): boolean
	local status = statusByPlayer[player]
	if not status or not isValidNumber(amount) or amount <= 0 then
		return false
	end
	local level, exp = status.LVL, status.EXP + amount
	local goal = RPGConfig.ExpParaSubir(level)
	while level < RPGConfig.NivelMaximo and exp >= goal do
		exp -= goal
		level += 1
		goal = RPGConfig.ExpParaSubir(level)
	end
	if level >= RPGConfig.NivelMaximo then
		exp = 0
	end
	StatusService.Set(player, "EXP", exp)
	return StatusService.Set(player, "LVL", level)
end

-- Gasta pontos livres: { STR = 2, END = 1 }. Ou vale tudo, ou nada
function StatusService.Distribuir(player: Player, pontos: any): boolean
	local status = statusByPlayer[player]
	if not status or type(pontos) ~= "table" then
		return false
	end
	local total = 0
	for nome, quanto in pontos do
		local definition = if type(nome) == "string" then definitions[nome] else nil
		if not definition or definition.Kind ~= "Attribute" or Status.FECHADOS[nome]
			or not isValidNumber(quanto) or quanto < 1 or quanto % 1 ~= 0 or status[nome] + quanto > Status.MAXIMO then
			return false
		end
		total += quanto
	end
	if total < 1 or total > pontosLivres(status) then
		return false
	end
	for nome, quanto in pontos do
		status[nome] += quanto
	end
	mudou(player, status)
	return true
end

-- Devolve todos os pontos para distribuir de novo
function StatusService.Redistribuir(player: Player): boolean
	local status = statusByPlayer[player]
	if not status then
		return false
	end
	for _, nome in RPGConfig.Atributos do
		status[nome] = Status.BASE
	end
	mudou(player, status)
	return true
end

-- Conecta os status ao personagem (Humanoid): MaxHP vira MaxHealth e HP vira Health.
function StatusService.BindCharacter(player: Player, character: Model)
	local status = statusByPlayer[player]
	if not status then
		return
	end

	disconnectCharacter(player)

	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 5)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end

	-- O player pode ter saído ou trocado de personagem durante a espera acima.
	if statusByPlayer[player] ~= status then
		return
	end

	-- Se o personagem anterior morreu (HP zerado), o novo nasce com HP cheio.
	if status.HP <= 0 then
		status.HP = status.MaxHP
		player:SetAttribute("HP", status.HP)
	end

	local connections: { RBXScriptConnection } = {}
	characterConnections[player] = connections

	-- Dano/cura no Humanoid refletem no status HP.
	table.insert(connections, humanoid.HealthChanged:Connect(function(newHealth: number)
		if applyingToHumanoid[player] then
			return
		end
		local currentStatus = statusByPlayer[player]
		if not currentStatus then
			return
		end
		local clamped = math.clamp(newHealth, 0, currentStatus.MaxHP)
		currentStatus.HP = clamped
		player:SetAttribute("HP", clamped)
	end))

	table.insert(connections, character.Destroying:Connect(function()
		disconnectCharacter(player)
	end))

	applyHealthToHumanoid(player, status)
end

-- Limpa os dados do player (chamado quando o player sai).
function StatusService.Destroy(player: Player)
	disconnectCharacter(player)
	statusByPlayer[player] = nil
	bonusByPlayer[player] = nil
	vidaByPlayer[player] = nil
	applyingToHumanoid[player] = nil
end

return StatusService
