--!strict
-- Combate: todo dano de golpe passa por aqui, para o bloqueio valer.

local Combate = {}

local REDUCAO_BLOQUEIO = 0.8 -- parte do dano que o bloqueio segura
local ANGULO_BLOQUEIO = 75 -- graus para cada lado da frente do personagem

-- O golpe vem de "origem". De costas ou muito de lado o bloqueio não pega
function Combate.bloqueia(alvo: Model, origem: Vector3): boolean
	local root = alvo:FindFirstChild("HumanoidRootPart")
	if alvo:GetAttribute("Bloqueando") ~= true or not root or not root:IsA("BasePart") then
		return false
	end
	local ate = (origem - root.Position) * Vector3.new(1, 0, 1)
	local olhar = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if ate.Magnitude < 0.05 or olhar.Magnitude < 0.05 then
		return true
	end
	return ate.Unit:Dot(olhar.Unit) >= math.cos(math.rad(ANGULO_BLOQUEIO))
end

-- Aplica o golpe. Retorna o dano causado e se foi bloqueado
function Combate.causarDano(alvo: Model, dano: number, origem: Vector3): (number, boolean)
	local humanoid = alvo:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or dano <= 0 then
		return 0, false
	end
	local bloqueado = Combate.bloqueia(alvo, origem)
	if bloqueado then
		dano *= 1 - REDUCAO_BLOQUEIO
		-- Os clientes animam o tranco quando este número muda
		alvo:SetAttribute("ImpactoBloqueio", ((alvo:GetAttribute("ImpactoBloqueio") :: number?) or 0) + 1)
	end
	humanoid:TakeDamage(dano)
	return dano, bloqueado
end

return Combate
