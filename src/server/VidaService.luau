--!strict
-- VidaService: a vida volta sozinha devagar, mas só fora de combate. Em combate ela não volta nada: no futuro, só
-- com poções e magias (StatusService.Add(jogador, "HP", quanto)).
-- Está em combate quem levou ou acertou um golpe, mesmo bloqueado, há menos de SAIR segundos, ou está sendo
-- perseguido por um inimigo. Substitui o script Health do Roblox (ver src/character/Health.server.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Status = require(ReplicatedStorage:WaitForChild("Status")) :: any

local SAIR = 8 -- segundos sem luta até a vida voltar a subir
local VOLTA = 0.01 -- parte da vida máxima por segundo, igual ao padrão do Roblox
local PASSO = 1 -- segundos entre duas contas

local VidaService = {}

local ate: { [Player]: number } = {}

-- Aconteceu algo de luta com este jogador agora. Aceita nil e inimigos, que não regeneram
function VidaService.lutou(quem: Instance?)
	if quem and quem:IsA("Player") then
		ate[quem] = os.clock() + SAIR
	end
end

function VidaService.emCombate(jogador: Player): boolean
	return os.clock() < (ate[jogador] or 0)
end

local acumulado = 0
RunService.Heartbeat:Connect(function(dt)
	acumulado += dt
	if acumulado < PASSO then
		return
	end
	local passou = math.min(acumulado, PASSO * 2)
	acumulado = 0
	for _, jogador in Players:GetPlayers() do
		local personagem = jogador.Character
		local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and humanoid.Health < humanoid.MaxHealth and not VidaService.emCombate(jogador) then
			local vezes = if Status.marco(jogador, "VIT", 30) then Status.VIDA_VOLTA else 1
			humanoid.Health = math.min(humanoid.Health + humanoid.MaxHealth * VOLTA * vezes * passou, humanoid.MaxHealth)
		end
	end
end)

Players.PlayerRemoving:Connect(function(jogador)
	ate[jogador] = nil
end)

return VidaService
