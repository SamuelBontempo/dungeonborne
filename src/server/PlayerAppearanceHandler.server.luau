--!strict
-- PlayerAppearanceHandler
-- Aplica automaticamente o conjunto padrão (Default) quando o jogador entra e
-- a cada respawn, mantendo o visual idêntico ao StarterCharacter original.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterAppearanceModule = require(ReplicatedStorage:WaitForChild("CharacterAppearanceModule"))

local REQUIRED_PARTS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local charConnections: { [Player]: RBXScriptConnection } = {}

local function waitForRigParts(character: Model): boolean
	for _, partName in REQUIRED_PARTS do
		if not character:FindFirstChild(partName) then
			local found = character:WaitForChild(partName, 5)
			if not found then
				return false
			end
		end
		if not character.Parent then
			return false
		end
	end
	return true
end

local function onCharacterAdded(character: Model)
	if not waitForRigParts(character) then
		return
	end
	CharacterAppearanceModule.ApplyAppearance(character, CharacterAppearanceModule.DEFAULT_APPEARANCE)
end

local function onPlayerAdded(player: Player)
	local existingConn = charConnections[player]
	if existingConn then
		existingConn:Disconnect()
	end

	charConnections[player] = player.CharacterAdded:Connect(onCharacterAdded)

	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	local conn = charConnections[player]
	if conn then
		conn:Disconnect()
		charConnections[player] = nil
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
