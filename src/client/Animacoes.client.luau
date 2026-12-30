--!nonstrict
--[[
	ANIMAÇÕES PROCEDURAIS
	- A corrida (Shift) fica no Corrida e a velocidade no Velocidade.
	- Andar, correr, parado, pular, cair, aterrissar, sentar e escalar são calculados
	  por código (não precisa publicar animação nem usar AnimationId).
	- Cada cliente anima TODOS os jogadores, então todo mundo vê as animações.
	- Precisa que o modelo seja ligado por Motor6D e olhe para a frente do HumanoidRootPart.
]]

local CONFIG = {
	-- Estilo: 1 = padrão, 0 = sem efeito, 1.5 = exagerado
	Balanco = 1, -- amplitude de braços e pernas
	Inclinacao = 1, -- corpo inclinando na corrida, nas curvas e ao frear
	Impacto = 1, -- quanto o corpo afunda ao aterrissar

	-- Quantos studs o personagem anda em 1 ciclo (2 passos), para uma perna de 2 studs.
	-- Pé deslizando no chão? Diminua. Passinhos rápidos demais? Aumente.
	PassadaAndar = 4.9,
	PassadaCorrer = 10,

	DistanciaMaxima = 250, -- não anima personagens mais longe que isso da câmera
	MostrarDiagnostico = true, -- escreve no Output quais partes foram reconhecidas

	-- Só preencha se o diagnóstico disser que não reconheceu alguma parte.
	-- Valores: "torso", "head", "arm", "hand", "leg" ou "ignorar"
	-- Exemplo: ["Cubo3"] = "arm",
	NomesDasPartes = {} :: { [string]: string },
}

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Rolamento = require(script.Parent:WaitForChild("Rolamento"))
local Saque = require(script.Parent:WaitForChild("Saque"))
local Passo = require(script.Parent:WaitForChild("Passo"))
local Golpe = require(script.Parent:WaitForChild("Golpe"))
local Reacao = require(script.Parent:WaitForChild("Reacao"))
local Ofegante = require(script.Parent:WaitForChild("Ofegante"))
local Ferido = require(script.Parent:WaitForChild("Ferido"))
local Escudo = require(script.Parent:WaitForChild("Escudo"))
local Velocidade = require(script.Parent:WaitForChild("Velocidade"))
local Expressao = require(script.Parent:WaitForChild("Expressao"))

local localPlayer = Players.LocalPlayer
local rad, sin, cos, abs, max, min, pi = math.rad, math.sin, math.cos, math.abs, math.max, math.min, math.pi
local TAU = pi * 2
local IDENTITY = CFrame.new()

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function smoothstep(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Suavização que funciona igual em qualquer FPS
local function damp(current, target, rate, dt)
	return target + (current - target) * math.exp(-rate * dt)
end

-- abs() e max() sem a quina: a quina vira um tranco visível quando mexe o corpo inteiro
local function softAbs(x)
	return math.sqrt(x * x + 0.0064) - 0.08
end

local function softMax(a, b, width)
	local h = max(width - abs(a - b), 0) / width
	return max(a, b) + h * h * width / 4
end

local function angles(x, y, z)
	return CFrame.fromEulerAnglesYXZ(rad(x), rad(y), rad(z))
end

--------------------------------------------------------------------------------
-- RECONHECIMENTO DO MODELO
--------------------------------------------------------------------------------

local ACCENTS = {
	["á"] = "a", ["ã"] = "a", ["â"] = "a", ["é"] = "e", ["ê"] = "e", ["í"] = "i", ["ó"] = "o", ["ç"] = "c",
	["Á"] = "a", ["Ã"] = "a", ["Â"] = "a", ["É"] = "e", ["Ê"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ç"] = "c",
}

-- A ordem importa: "LeftHand" tem que virar mão antes de qualquer outra coisa
local PATTERNS = {
	{ "ignorar", { "foot", "feet", "^pe$", "^pe[de]", "ankle" } }, -- sem junta de tornozelo
	{ "dobra", { "elbow", "cotovelo", "knee", "joelho" } }, -- o cilindro no meio do membro (Articulacoes)
	{ "hand", { "hand", "^mao", "mao$", "wrist" } },
	{ "head", { "head", "cabeca", "neck", "pescoco" } },
	{ "arm", { "arm", "braco", "shoulder", "ombro" } },
	{ "leg", { "leg", "perna", "thigh", "coxa", "shin", "calf", "canela" } },
	{ "torso", { "torso", "tronco", "corpo", "body", "chest", "peito", "waist", "cintura", "hips", "pelvis", "quadril", "spine" } },
}

local function kindFromName(name)
	if CONFIG.NomesDasPartes[name] then
		return CONFIG.NomesDasPartes[name]
	end
	local clean = name
	for from, to in ACCENTS do
		clean = clean:gsub(from, to)
	end
	clean = clean:lower():gsub("[^%a]", "")
	for _, entry in PATTERNS do
		for _, pattern in entry[2] do
			if clean:find(pattern) then
				return entry[1]
			end
		end
	end
	return nil
end

-- Metade da altura (Y), da profundidade (Z) e da largura (X) de uma parte, vista pelo personagem
local function halfExtents(cf, size)
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	return (abs(r.Y) * size.X + abs(u.Y) * size.Y + abs(l.Y) * size.Z) / 2,
		(abs(r.Z) * size.X + abs(u.Z) * size.Y + abs(l.Z) * size.Z) / 2,
		(abs(r.X) * size.X + abs(u.X) * size.Y + abs(l.X) * size.Z) / 2
end

local HAND = 0.67 -- parte do antebraço, da dobra para baixo, em que fica o meio da mão fechada

local function buildRig(character, root)
	local motorsByPart0 = {}
	for _, motor in character:GetDescendants() do
		if motor:IsA("Motor6D") and motor.Part0 and motor.Part1 then
			local inTool = motor.Part1:FindFirstAncestorOfClass("Tool") or motor.Part1:FindFirstAncestorOfClass("Accessory")
			if not inTool and motor.Name ~= Saque.Junta then
				motorsByPart0[motor.Part0] = motorsByPart0[motor.Part0] or {}
				table.insert(motorsByPart0[motor.Part0], motor)
			end
		end
	end

	-- Percorre o esqueleto a partir do root guardando a pose de descanso de tudo
	local joints, unknown = {}, {}
	local visited = { [root] = true }
	local rig = { root = root, joints = joints, leg = {}, arm = {} }

	local function visit(part0, rest0, parentJoint)
		local motors = motorsByPart0[part0] or {}
		-- De cima para baixo: garante coxa antes de canela mesmo se tudo sai do mesmo ponto
		table.sort(motors, function(a, b)
			local heightA = (rest0 * a.C0 * a.C1:Inverse()).Position.Y
			return heightA > (rest0 * b.C0 * b.C1:Inverse()).Position.Y
		end)
		for _, motor in motors do
			local part1 = motor.Part1
			if not visited[part1] then
				visited[part1] = true
				local pivot = (rest0 * motor.C0).Position
				local rest = rest0 * motor.C0 * motor.C1:Inverse()
				local kind = kindFromName(part1.Name) or kindFromName(motor.Name)
				local halfY, halfZ, halfX = halfExtents(rest, part1.Size)

				local joint = {
					motor = motor, part0 = part0, part1 = part1, rest = rest, rest0 = rest0,
					c0Inv = motor.C0:Inverse(), c1 = motor.C1, parent = parentJoint,
					pivot = pivot, kind = kind, halfY = halfY, halfZ = halfZ, halfX = halfX, delta = IDENTITY,
				}
				table.insert(joints, joint)

				if kind == "torso" then
					if not rig.torso then
						joint.role, rig.torso = "torso", joint
					elseif not rig.waist then
						joint.role, rig.waist = "waist", joint
					end
				elseif kind == "head" then
					if not rig.head then
						joint.role, rig.head = "head", joint
					end
				elseif kind == "dobra" and parentJoint and parentJoint.limb and not parentJoint.limb.mid then
					joint.role, joint.side, joint.limb = "mid", parentJoint.side, parentJoint.limb
					joint.kind = parentJoint.kind
					joint.limb.mid = joint
				elseif kind == "arm" or kind == "leg" then
					-- O lado vem da posição, não do nome: +X é a direita do personagem
					local side = if rest.Position.X >= 0 then 1 else -1
					local group = if kind == "arm" then rig.arm else rig.leg
					local limb = group[side] or {}
					group[side] = limb
					if not limb.upper then
						joint.role, limb.upper = "upper", joint
					elseif not limb.lower then
						joint.role, limb.lower = "lower", joint
					end
					joint.side, joint.limb = side, limb
				elseif not kind then
					table.insert(unknown, part1.Name)
				end

				visit(part1, rest, joint)
			end
		end
	end
	visit(root, IDENTITY, nil)

	-- Se a junta foi criada no meio da parte, gira a partir do topo dela (ombro/quadril)
	for _, group in { rig.arm, rig.leg } do
		for side, limb in group do
			if not limb.upper then
				group[side] = nil
				continue
			end
			for _, joint in { limb.upper, limb.lower } do
				local center = joint.rest.Position
				if (joint.pivot - center).Magnitude < joint.halfY * 0.3 then
					local inset = if group == rig.arm then min(joint.halfZ, joint.halfY) else 0
					joint.pivot = center + Vector3.new(0, joint.halfY - inset, 0)
				end
			end
		end
	end

	-- No R6 a junta da perna fica na lateral; centraliza para ela não afundar ao abrir
	for _, limb in rig.leg do
		local pivot, center = limb.upper.pivot, limb.upper.rest.Position
		limb.upper.pivot = Vector3.new(center.X, pivot.Y, pivot.Z)
	end

	-- Medidas das pernas
	local ground, hips, legs = math.huge, Vector3.zero, 0
	for _, limb in rig.leg do
		for _, joint in { limb.upper, limb.lower or limb.upper } do
			ground = min(ground, joint.rest.Position.Y - joint.halfY)
		end
		hips += limb.upper.pivot
		legs += 1
	end
	if legs > 0 then
		rig.hips = hips / legs
		rig.legLength = max(rig.hips.Y - ground, 0.1)
	else
		rig.hips = Vector3.zero
		rig.legLength = 2
		ground = -root.Size.Y / 2 - 2
	end
	rig.ground = ground
	rig.scale = rig.legLength / 2
	-- Medidas de cada membro: da junta de cima à dobra, e da dobra à sola ou ao meio da mão
	for _, limb in rig.leg do
		if limb.lower then
			local hip, knee = limb.upper.pivot, limb.lower.pivot
			limb.bend = Vector3.new(hip.X, knee.Y, hip.Z)
			limb.thigh = max(hip.Y - knee.Y, 0.05)
			limb.shin = max(knee.Y - ground, 0.05)
			limb.reach = limb.thigh + limb.shin
		end
	end
	for _, limb in rig.arm do
		if limb.lower then
			local shoulder, elbow, center = limb.upper.pivot, limb.lower.pivot, limb.upper.rest.Position
			limb.bend = Vector3.new(center.X, elbow.Y, center.Z)
			limb.axis = center.X - shoulder.X -- a junta do ombro fica na lateral do braço
			limb.upperArm = max(shoulder.Y - elbow.Y, 0.05)
			limb.forearm = max(limb.lower.halfY * HAND * 2, 0.05)
		end
	end
	rig.unknown = unknown
	return rig
end

local function printDiagnostics(character, rig)
	local function name(joint)
		return joint and joint.part1.Name or "-"
	end
	print("[Animacoes] Modelo de " .. character.Name .. ":")
	print("  tronco: " .. name(rig.torso) .. " | cintura: " .. name(rig.waist) .. " | cabeça: " .. name(rig.head))
	for _, side in { -1, 1 } do
		local arm, leg = rig.arm[side] or {}, rig.leg[side] or {}
		print(
			(if side == 1 then "  lado direito" else "  lado esquerdo")
				.. " -> braço: " .. name(arm.upper) .. " / " .. name(arm.lower)
				.. " | perna: " .. name(leg.upper) .. " / " .. name(leg.lower)
		)
	end
	if #rig.unknown > 0 then
		warn("[Animacoes] Partes não reconhecidas (ficam paradas): " .. table.concat(rig.unknown, ", "))
	end
	if not (rig.leg[1] and rig.leg[-1] and rig.arm[1] and rig.arm[-1]) then
		warn("[Animacoes] Faltou braço ou perna. O modelo usa Motor6D? Ajuste CONFIG.NomesDasPartes se for só o nome.")
		for _, item in character:GetDescendants() do
			if item:IsA("JointInstance") or item:IsA("WeldConstraint") then
				print("   ", item.ClassName, item.Name, tostring(item.Part0), "->", tostring(item.Part1))
			end
		end
	end
end

--------------------------------------------------------------------------------
-- POSES
-- Cada pose é uma tabela de números (graus e studs), então dá para misturar
-- qualquer uma com qualquer outra. Convenções: perna/braço X+ = para a frente,
-- Z+ = para fora do corpo; tronco/cabeça X- = inclinado para a frente.
-- O ângulo do braço é o da linha entre o ombro e a mão, e o da perna entre o quadril e o pé: dobrar o cotovelo
-- (elbow) ou o joelho (knee) só encurta essa linha, sem mudar para onde ela aponta. "cot" gira o cotovelo em volta
-- dela, para fora do corpo. O joelho também dobra sozinho quando o corpo abaixa e o pé fica no chão.
--------------------------------------------------------------------------------

local function newPose()
	return {
		x = 0, hop = 0, pitch = 0, yaw = 0, roll = 0, -- quadril
		chestX = 0, chestY = 0, chestZ = 0, -- peito, somado ao quadril
		headX = 0, headY = 0, headZ = 0,
		legXR = 0, legXL = 0, legZR = 0, legZL = 0, kneeR = 0, kneeL = 0,
		liftR = 0, liftL = 0,
		armXR = 0, armXL = 0, armZR = 0, armZL = 0, armYR = 0, armYL = 0,
		elbowR = 0, elbowL = 0, cotR = 0, cotL = 0, crouch = 0,
		puxaR = 0, puxaL = 0, -- studs que o braço recua pelo ombro, no próprio eixo
		-- plan = 1: a passada define a altura do corpo (bodyY) e de cada pé (foot)
		plan = 0, bodyY = 0, footR = 0, footL = 0,
	}
end

local function blendInto(target, other, weight)
	if weight > 0.001 then
		for key, value in other do
			target[key] = lerp(target[key], value, weight)
		end
	end
end

local function idlePose(p, t)
	local breath = sin(t * 1.9)
	local late = sin(t * 1.9 - 0.7)
	local shift = sin(t * 0.55)
	p.crouch = 0.004 * (1 - breath)
	p.x, p.hop = shift * 0.03, 0
	p.pitch, p.yaw, p.roll = 0, shift * 1.5, 0
	p.chestX, p.chestY, p.chestZ = breath * 1.3, shift * 1.5, shift * -0.8
	p.headX, p.headY, p.headZ = late * -1.6, sin(t * 0.37) * 7 * smoothstep(0.1, 0.8, abs(sin(t * 0.21))), shift * 1.2
	p.legXR, p.legXL, p.legZR, p.legZL = -2, 3, 2.5, 2.5
	p.kneeR, p.kneeL, p.liftR, p.liftL = 0, 0, 0, 0
	p.armXR, p.armXL = 4 + late * 2, 5 - late * 1.2
	p.armZR, p.armZL = 5 + late * 1.6, 5 + late * 1.6
	p.armYR, p.armYL, p.elbowR, p.elbowL = 0, 0, 20 + late * 3, 23 + late * 3
	p.cotR, p.cotL = 14, 14
	p.puxaR, p.puxaL = 0, 0
	p.plan, p.bodyY, p.footR, p.footL = 0, 0, 0, 0
end

-- Um passo: no apoio o pé vai para trás em velocidade constante (não patina);
-- no ar ele volta para a frente em arco, saindo e chegando na mesma velocidade
-- do apoio, para a perna não dar um tranco na troca.
-- Devolve onde o pé está (1 = na frente, -1 = atrás) e a altura dele, de 0 a 1. "early" < 1 adianta o alto do arco:
-- correndo o calcanhar sobe logo que o pé sai do chão, com a perna ainda atrás
local function legCycle(phase, duty, early)
	local u = (phase / TAU) % 1
	if u < duty then
		return 1 - 2 * u / duty, 0
	end
	local k = (u - duty) / (1 - duty)
	local slope = -2 * (1 - duty) / duty
	local reach = -1 + slope * k + (6 - 3 * slope) * k ^ 2 + (2 * slope - 4) * k ^ 3
	return reach, sin(pi * k ^ early) ^ 2
end

-- run: 0 = andando, 1 = correndo (qualquer valor no meio funciona)
local function movePose(p, phase, run, forward, side, scale)
	local style = CONFIG.Balanco
	local duty = lerp(0.56, 0.31, run) -- parte do ciclo com o pé no chão; alta demais, ele patina
	local swing = lerp(36, 45, run) * style
	local sideways = abs(side)

	for _, s in { 1, -1 } do
		local suffix = if s == 1 then "R" else "L"
		local legPhase = if s == 1 then phase else phase + pi
		local reach, air = legCycle(legPhase, duty, lerp(0.85, 0.72, run))
		local angle = reach * swing + lerp(1, -2, run) + air * lerp(2, 5, run)

		p["legX" .. suffix] = angle * forward
		-- De lado as pernas abrem e fecham em vez de cruzarem uma na outra
		p["legZ" .. suffix] = angle * side * s * 0.6 + lerp(1.5, 0.5, run) + sideways * 7
		p["knee" .. suffix], p["lift" .. suffix] = 0, 0
		-- De costas ou de lado o pé passa rente ao chão
		p["foot" .. suffix] = air * lerp(0.24, 0.66 * lerp(0.45, 1, max(forward, 0)), run) * scale * style

		-- Braço oposto à perna, um tiquinho atrasado para não parecer robô. Correndo a perna já abriu
		-- tudo no ar, antes de o pé tocar o chão, e o braço chega junto com ela
		local armSwing = cos(legPhase + pi - lerp(0.42, -0.12, run))
		local armAmount = lerp(25, 41, run) * style * lerp(1, 0.45, sideways)
		p["armX" .. suffix] = armSwing * armAmount * lerp(-0.6, 1, smoothstep(-0.5, 0.2, forward))
			-- O tronco deita para a frente e joga os braços para trás: o centro do balanço compensa
			+ lerp(7, 14 + 22 * max(forward, 0), run)
		p["armZ" .. suffix] = lerp(5, 8, run) + armSwing ^ 2 * lerp(1, 4, run) + sideways * 6
		-- Na frente o braço fecha em direção ao peito
		p["armY" .. suffix] = s * ((1 + armSwing) / 2) ^ 2 * lerp(6, 20, run)
		-- O cotovelo fecha quando a mão vem para a frente e abre lá atrás
		local late = cos(legPhase + pi - lerp(0.75, 0.15, run))
		p["elbow" .. suffix] = lerp(24, 88, run) + late * lerp(10, 15, run)
		p["cot" .. suffix] = lerp(12, 16, run)
		p["puxa" .. suffix] = 0
	end

	local stride = cos(phase - lerp(0.12, -0.2, run)) -- 1 = perna direita na frente
	local weightSide = sin(phase - 0.12) -- 1 = peso na perna direita
	local step = cos(2 * (phase - pi * (duty + 0.5))) -- 1 = no ar, -1 = no meio do apoio

	p.x = weightSide * lerp(0.09, 0.04, run) * scale
	-- Uma onda só por passo. Andando o corpo sobe no meio do apoio; correndo sobe no ar, e o joelho de quem
	-- está no chão cede para receber o peso
	p.plan, p.hop, p.crouch = 1, 0, 0
	p.bodyY = (lerp(-0.075, -0.15, run) + step * lerp(-0.035, 0.1, run) * style) * scale

	local lean = CONFIG.Inclinacao
	p.pitch = (lerp(-1.5, -7, run) + step * lerp(0.4, 1.5, run)) * forward * lean
	p.yaw = stride * lerp(5, 7, run) * forward
	p.roll = weightSide * lerp(-2.2, -2.8, run) - side * lerp(2, 7, run) * lean
	p.chestX = (lerp(-2, -10, run) - step * lerp(0.6, 2.2, run)) * forward * lean
	p.chestY = -stride * lerp(13, 18, run) * forward * style
	p.chestZ = weightSide * lerp(3.4, 4.5, run)

	-- A cabeça segura o olhar na frente e balança com atraso
	p.headX = -(p.pitch + p.chestX) * 0.85 + cos(2 * (phase - pi * (duty + 0.5)) - 0.9) * lerp(1.2, 2.6, run)
	p.headY = -(p.yaw + p.chestY) * 0.9
	p.headZ = -(p.roll + p.chestZ) * 0.8
end

local function airPose(p, rising, t, scale, speedRatio)
	local flap = sin(t * 17) * (1 - rising)
	p.x, p.hop, p.crouch = 0, 0, 0
	p.pitch, p.yaw, p.roll = lerp(3, -5, rising) - speedRatio * 5, 0, 0
	p.chestX, p.chestY, p.chestZ = lerp(-7, 5, rising), rising * 7, flap
	p.headX, p.headY, p.headZ = lerp(-13, 9, rising), rising * -6, 0
	-- Subindo, um joelho no alto e a outra perna esticada atrás; caindo, as duas buscam o chão já dobradas
	p.legXR, p.legXL = lerp(13, 22, rising), lerp(-13, -22, rising)
	p.legZR, p.legZL = lerp(7, 2, rising), lerp(7, 2, rising)
	p.kneeR, p.kneeL = lerp(46, 92, rising), lerp(44, 30, rising)
	p.liftR, p.liftL = 0, 0
	p.armXR, p.armXL = lerp(24, -26, rising), lerp(4, 74, rising)
	p.armZR, p.armZL = lerp(70, 20, rising) + flap * 11, lerp(70, 16, rising) - flap * 11
	p.armYR, p.armYL = 0, 0
	p.elbowR, p.elbowL = lerp(42, 58, rising), lerp(42, 62, rising)
	p.cotR, p.cotL = lerp(0, 20, rising), lerp(0, 20, rising)
	p.puxaR, p.puxaL = 0, 0
	p.plan, p.bodyY, p.footR, p.footL = 0, 0, 0, 0
end

local function sitPose(p, t)
	idlePose(p, t)
	p.crouch, p.x, p.yaw = 0, 0, 0
	p.legXR, p.legXL, p.legZR, p.legZL = 41, 41, 3, 3
	p.kneeR, p.kneeL = 88, 88
	p.armXR, p.armXL = 38, 38
	p.elbowR, p.elbowL = 62, 62
end

local function climbPose(p, phase, scale)
	local a = sin(phase)
	p.x, p.hop, p.crouch = 0, 0, 0
	p.pitch, p.yaw, p.roll = -3, 0, a * 3
	p.chestX, p.chestY, p.chestZ = 0, a * 7, a * 3
	p.headX, p.headY, p.headZ = 14, a * -5, 0
	p.armXR, p.armXL, p.armZR, p.armZL = 142 + a * 22, 142 - a * 22, 4, 4
	p.armYR, p.armYL, p.elbowR, p.elbowL = 0, 0, 62 - a * 44, 62 + a * 44
	p.cotR, p.cotL, p.puxaR, p.puxaL = 24, 24, 0, 0
	p.legXR, p.legXL, p.legZR, p.legZL = 14 - a * 8, 14 + a * 8, 4, 4
	p.kneeR, p.kneeL = 66 - a * 46, 66 + a * 46
	p.liftR, p.liftL = 0, 0
	p.plan, p.bodyY, p.footR, p.footL = 0, 0, 0, 0
end

--------------------------------------------------------------------------------
-- APLICAÇÃO DA POSE NO MODELO
--------------------------------------------------------------------------------

local function rotateAbout(pivot, rotation)
	return CFrame.new(pivot) * rotation * CFrame.new(-pivot)
end

local MIN_KNEE = 5 -- a perna nunca trava reta: perto disso o joelho iria e voltaria de uma vez
local MAX_KNEE = 150
local SOFT = 0.92 -- no passo, a parte do comprimento da perna em que ela começa a resistir a esticar
local SINK = 0.05 -- a quina da sola pode afundar isto: sem essa folga, ficar de pé já dobraria os joelhos

-- Distância entre as pontas de um membro de dois ossos dobrado em "bend" graus
local function spanOf(a, b, bend)
	return math.sqrt(a * a + b * b + 2 * a * b * cos(rad(bend)))
end

-- Quanto o osso de cima sai da linha entre as pontas, em graus
local function offLine(a, b, bend)
	return math.deg(math.atan2(b * sin(rad(bend)), a + b * cos(rad(bend))))
end

-- Do quadril ao pé, no espaço do personagem, antes de o chão entrar na conta
local function footLine(rig, limb, pose, suffix, side)
	local frame = angles(0, pose.yaw * 0.4, 0) * angles(0, 0, side * pose["legZ" .. suffix])
	local length = if limb.lower then spanOf(limb.thigh, limb.shin, pose["knee" .. suffix]) else rig.legLength
	local line = (frame * angles(pose["legX" .. suffix], 0, 0)):VectorToWorldSpace(Vector3.new(0, -length, 0))
	return line + Vector3.new(0, pose["lift" .. suffix], 0), frame
end

-- Desnível entre a pose atual e a perna esticada: mantém o pé de apoio no chão
local function groundOffset(rig, pose, hipsRotation)
	local best = nil
	for side, limb in rig.leg do
		local line = footLine(rig, limb, pose, if side == 1 then "R" else "L", side)
		-- O quadril inclinado levanta um lado e abaixa o outro
		local arm = limb.upper.pivot - rig.hips
		local needed = -line.Y - (hipsRotation * arm).Y + arm.Y
		best = if best then softMax(best, needed, 0.05 * rig.scale) else needed
	end
	return if best then best - rig.legLength else 0
end

-- Coxa e canela que levam a sola de "hip" até "foot", com o joelho para a frente de "frame"
local function solveLeg(limb, hip, foot, frame, soft)
	local line = foot - hip
	local a, b = limb.thigh, limb.shin
	local longest, shortest = spanOf(a, b, MIN_KNEE), spanOf(a, b, MAX_KNEE)
	local distance = max(line.Magnitude, 0.001)
	local down = line / distance
	-- Chega perto do limite aos poucos: esticando de uma vez o joelho daria um estalo
	local near = longest * soft
	if distance > near then
		local room = longest - near
		distance = near + room * (1 - math.exp(-(distance - near) / room))
	end
	distance = max(distance, shortest)
	local bend = math.deg(math.acos(math.clamp((distance * distance - a * a - b * b) / (2 * a * b), -1, 1)))
	local right = frame.RightVector
	right = (right - down * right:Dot(down)).Unit
	local straight = CFrame.fromMatrix(Vector3.zero, right, -down, right:Cross(-down))
	local thigh = straight * angles(offLine(a, b, bend), 0, 0)
	return thigh, thigh * angles(-bend, 0, 0), bend
end

-- grounded: 0 a 1, quanto o chão manda nos pés
local function placeLeg(rig, limb, pose, side, hips, grounded)
	local suffix = if side == 1 then "R" else "L"
	local line, frame = footLine(rig, limb, pose, suffix, side)
	-- A perna acompanha a posição do quadril, mas não a inclinação dele
	local hip = hips * limb.upper.pivot
	if not limb.lower then
		limb.upper.delta = CFrame.new(hip) * frame * angles(pose["legX" .. suffix], 0, 0) * CFrame.new(-limb.upper.pivot)
		return
	end
	local foot = hip + line
	local plan = pose.plan
	local height = foot.Y - rig.ground
	if plan > 0.001 then
		height = lerp(height, pose["foot" .. suffix] / plan, plan)
	end
	-- A sola não tem tornozelo: inclinada, quem encosta no chão é a quina, e o pé sobe o que ela desce
	local thigh, shin, bend = nil, nil, 0
	local corner = 0
	for _ = 1, 4 do
		local free = foot.Y + (height - (foot.Y - rig.ground)) * plan
		local planted = rig.ground + lerp(softMax(height, corner, 0.06 * rig.scale), height + corner, plan)
		local target = Vector3.new(foot.X, lerp(free, planted, grounded), foot.Z)
		thigh, shin, bend = solveLeg(limb, hip, target, frame, lerp(0.985, SOFT, plan))
		corner = limb.lower.halfZ * softAbs(shin.LookVector.Y) + limb.lower.halfX * softAbs(shin.RightVector.Y)
		corner = softMax(corner - SINK * rig.scale, 0, SINK * rig.scale)
	end
	local knee = hip + thigh:VectorToWorldSpace(limb.bend - limb.upper.pivot)
	limb.upper.delta = CFrame.new(hip) * thigh * CFrame.new(-limb.upper.pivot)
	limb.lower.delta = CFrame.new(knee) * shin * CFrame.new(-limb.bend)
	if limb.mid then
		limb.mid.delta = CFrame.new(knee) * thigh * angles(-bend / 2, 0, 0) * CFrame.new(-limb.bend)
	end
end

local function placeArm(limb, pose, side, chest)
	local suffix = if side == 1 then "R" else "L"
	local line = angles(0, 0, side * pose["armZ" .. suffix]) * angles(pose["armX" .. suffix], pose["armY" .. suffix], 0)
		* CFrame.new(0, pose["puxa" .. suffix], 0)
	if not limb.lower then
		limb.upper.delta = chest * rotateAbout(limb.upper.pivot, line)
		return
	end
	local bend = math.clamp(pose["elbow" .. suffix], 0, 150)
	local axis = Vector3.new(limb.axis, 0, 0)
	local upper = line * rotateAbout(axis, angles(0, side * pose["cot" .. suffix], 0))
		* angles(-offLine(limb.upperArm, limb.forearm, bend), 0, 0)
	limb.upper.delta = chest * rotateAbout(limb.upper.pivot, upper)
	limb.lower.delta = limb.upper.delta * rotateAbout(limb.bend, angles(bend, 0, 0))
	if limb.mid then
		limb.mid.delta = limb.upper.delta * rotateAbout(limb.bend, angles(bend / 2, 0, 0))
	end
end

local function applyPose(rig, pose, height, actionWeight)
	-- Agachar encurta a linha até o pé: quem dobra é o joelho
	if pose.crouch > 0 then
		-- Quem agacha senta para trás: com os pés um pouco à frente do quadril a canela fica em pé e a sola, no chão
		local sit = math.deg(math.acos(1 - min(pose.crouch, 0.6))) * 0.5 * pose.crouch / (pose.crouch + 0.02)
		for _, suffix in { "R", "L" } do
			pose["legX" .. suffix] += sit * (1 - pose.plan)
			pose["lift" .. suffix] += pose.crouch * rig.legLength
			pose["legZ" .. suffix] += pose.crouch * 12
		end
	end
	-- Quadril gira em torno da linha das pernas, para os pés não escaparem
	local hipsRotation = angles(pose.pitch, pose.yaw, pose.roll)
	local chestRotation = angles(pose.chestX, pose.chestY, pose.chestZ)
	local tilt = if rig.waist then hipsRotation else hipsRotation * chestRotation
	local y = groundOffset(rig, pose, if rig.torso then tilt else IDENTITY) * height + pose.hop
	local plan = pose.plan
	y = y * (1 - plan) + pose.bodyY - pose.crouch * rig.legLength * plan
	local move = CFrame.new(pose.x, y, 0)
	local hips, chest
	if rig.waist then
		hips = move * rotateAbout(rig.hips, hipsRotation)
		chest = hips * rotateAbout(rig.waist.pivot, chestRotation)
	else
		hips = move * rotateAbout(rig.hips, tilt)
		chest = hips
	end
	-- Tronco preso direto no root sem junta: só os membros se mexem
	if not rig.torso then
		hips, chest = CFrame.new(0, y, 0), IDENTITY
	end
	for side, limb in rig.leg do
		placeLeg(rig, limb, pose, side, hips, height)
	end
	for side, limb in rig.arm do
		placeArm(limb, pose, side, chest)
	end

	for _, joint in rig.joints do
		local role = joint.role
		local parentDelta = if joint.parent then joint.parent.delta else IDENTITY
		if not role then
			joint.delta = parentDelta
			continue
		end

		if role == "torso" then
			joint.delta = hips
		elseif role == "waist" then
			joint.delta = chest
		elseif role == "head" then
			joint.delta = chest * rotateAbout(joint.pivot, angles(pose.headX, pose.headY, pose.headZ))
		end

		-- delta está no espaço do personagem; converte para o espaço do Motor6D
		local transform = joint.c0Inv * (parentDelta * joint.rest0):Inverse() * joint.delta * joint.rest * joint.c1
		local isLeg = joint.kind == "leg"
		if actionWeight > 0 and not isLeg and role ~= "torso" then
			-- Um ataque/gesto está tocando nesta junta: deixa ele aparecer
			local current = joint.motor.Transform
			if current ~= IDENTITY then
				transform = transform:Lerp(current, actionWeight)
			end
		end
		joint.motor.Transform = transform
	end
end

-- Gira o corpo inteiro já posado: só a junta presa no root precisa mudar
local function turnBody(rig, body)
	for _, joint in rig.joints do
		if not joint.parent then
			joint.motor.Transform = joint.c0Inv * joint.rest0:Inverse() * body * joint.delta * joint.rest * joint.c1
		end
	end
end

local SHIELD_ROLL = 0.32 -- studs que o corpo fica mais alto ao passar por cima do escudo

-- Rolamento: gira o corpo inteiro já posado e apoia o ponto mais baixo dele no chão
-- "shield" = há um escudo nas costas. Ele não conta como parte que encosta no chão: grande e chato, jogava o corpo para
-- cima de uma vez no meio da volta, e parecia um pulo. O corpo só passa um pouco mais alto, subindo e descendo aos poucos
local function applyRoll(rig, k, weight, shield)
	local turn = rotateAbout(Rolamento.Centro * rig.scale, Rolamento.giro(k))
	-- Máximo suave entre as partes, para a troca de quem encosta no chão não dar tranco
	local width, y = 0.1 * rig.scale, nil
	local function touch(cf, size)
		local depth = rig.ground - cf.Position.Y + halfExtents(cf, size)
		y = if y then max(y, depth) + width * math.log(1 + math.exp(-abs(y - depth) / width)) else depth
	end
	for _, joint in rig.joints do
		if joint.role and joint.role ~= "mid" then
			touch(turn * joint.delta * joint.rest, joint.part1.Size)
		end
	end
	y = (y or 0) + Rolamento.salto(k) * rig.scale
	if shield then
		y += SHIELD_ROLL * rig.scale * Rolamento.deCostas(k)
	end
	local body = CFrame.new(0, y * weight, 0) * turn
	turnBody(rig, body)
end

--------------------------------------------------------------------------------
-- ANIMADOR DE CADA PERSONAGEM
--------------------------------------------------------------------------------

local animators = {}

local function newAnimator(player, character)
	local self = {
		player = player, character = character, isLocal = player == localPlayer,
		dirty = true, dirtyAt = os.clock() + 0.2, rig = nil, time = math.random() * 20, phase = 0, climbPhase = 0,
		speed = 0, moving = 0, run = 0, forward = 1, swordForward = 1, side = 0,
		air = 0, rising = 0, airborne = false, airTime = 0, fallSpeed = 0,
		sit = 0, climb = 0, tool = 0, action = 0,
		slowForward = 0, slowSide = 0, turn = 0, airGap = 0, leanX = 0, leanZ = 0, look = nil,
		squash = 0, squashVelocity = 0,
		pose = newPose(), scratch = newPose(), connections = {}, printed = false,
		rayParams = RaycastParams.new(),
	}
	self.rayParams.FilterDescendantsInstances = { character }
	self.rayParams.FilterType = Enum.RaycastFilterType.Exclude

	local function markDirty(item)
		if item:IsA("Motor6D") or item:IsA("BasePart") then
			self.dirty, self.dirtyAt = true, os.clock()
		end
	end
	table.insert(self.connections, character.DescendantAdded:Connect(markDirty))
	table.insert(self.connections, character.DescendantRemoving:Connect(markDirty))
	return self
end

local function isAirborne(self, humanoid, root, velocity, dt)
	if self.isLocal then
		return humanoid.FloorMaterial == Enum.Material.Air
	end
	-- Nos outros jogadores o estado do Humanoid não é confiável: olha o chão com um raio
	local reach = -self.rig.ground + 0.6 * self.rig.scale
	if workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), self.rayParams) then
		return false
	end
	-- Parado na beirada de um bloco: o raio não acerta nada, mas ele não está caindo
	self.still = if abs(velocity.Y) < 1.5 then (self.still or 0) + dt else 0
	return self.still < 0.15 and (self.airborne or abs(velocity.Y) > 4)
end

local function actionWeightOf(humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	local weight = 0
	if animator then
		for _, track in animator:GetPlayingAnimationTracks() do
			local priority = track.Priority.Value
			-- Action..Action4. Animações em loop (o andar antigo, por exemplo) não contam
			if priority >= 2 and priority <= 5 and not track.Looped then
				weight = max(weight, track.WeightCurrent)
			end
		end
	end
	return min(weight, 1)
end

local function step(self, dt)
	local character = self.character
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") or (humanoid and humanoid.RootPart)
	if humanoid then
		Expressao.atualizar(character, humanoid, dt)
	end
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - root.Position).Magnitude > CONFIG.DistanciaMaxima then
		return
	end

	if self.dirty and os.clock() - self.dirtyAt > 0.1 then
		self.dirty = false
		self.rig = buildRig(character, root)
		if self.isLocal and CONFIG.MostrarDiagnostico and not self.printed then
			self.printed = true
			printDiagnostics(character, self.rig)
		end
	end
	local rig = self.rig
	if not rig then
		return
	end
	local scale = rig.scale
	self.time += dt

	-- Leitura do movimento
	local velocity = root.AssemblyLinearVelocity
	-- A velocidade da física oscila de um quadro para o outro; filtra antes de usar
	local measured = Vector3.new(velocity.X, 0, velocity.Z)
	self.velocity = if self.velocity then self.velocity:Lerp(measured, 1 - math.exp(-18 * dt)) else measured
	local flat = self.velocity
	if self.isLocal and humanoid.MoveDirection.Magnitude < 0.05 and self.air < 0.5 then
		flat = Vector3.zero -- empurrado ou em cima de plataforma: não é passo
	end
	-- O embalo do passo e do golpe com a espada não é corrida: por baixo dele o corpo já espera parado
	local stepTime = Passo.instante(character)
	local attackTime = Golpe.atual(character)
	if (stepTime and stepTime < 0.82) or attackTime then
		self.velocity, flat = measured, Vector3.zero
	end
	local localVelocity = root.CFrame:VectorToObjectSpace(flat)
	local forwardSpeed, sideSpeed = -localVelocity.Z, localVelocity.X
	local rawSpeed = flat.Magnitude

	self.speed = damp(self.speed, rawSpeed, 14, dt)
	self.moving = damp(self.moving, smoothstep(0.3, Velocidade.ANDAR * 0.55, self.speed), 16, dt)
	self.run = damp(
		self.run,
		smoothstep(Velocidade.ANDAR * 1.15, lerp(Velocidade.ANDAR, Velocidade.CORRER, 0.9), self.speed),
		12, dt
	)
	if rawSpeed > 0.5 then
		self.forward = damp(self.forward, forwardSpeed / rawSpeed, 12, dt)
		self.side = damp(self.side, sideSpeed / rawSpeed, 12, dt)
	end

	local state = humanoid:GetState()
	local seated = humanoid.Sit or state == Enum.HumanoidStateType.Seated
	local climbing = state == Enum.HumanoidStateType.Climbing
	local wasAirborne = self.airborne
	-- O contato com o chão pisca em quinas e emendas; só conta como ar se durar um pouco
	local offGround = not seated and not climbing and isAirborne(self, humanoid, root, velocity, dt)
	self.airGap = if offGround then self.airGap + dt else 0
	self.airborne = offGround and (wasAirborne or self.airGap > 0.05 or velocity.Y > 12)

	-- Fase do passo avança pela distância percorrida, não pelo tempo
	local strideLength = lerp(CONFIG.PassadaAndar, CONFIG.PassadaCorrer, self.run) * scale
	if self.moving < 0.03 and not self.airborne then
		self.phase = -0.6 -- recomeça sempre com o mesmo pé saindo
	else
		self.phase += self.speed * dt / strideLength * TAU
	end
	self.climbPhase += abs(velocity.Y) * dt * 1.5 / scale

	-- Ar e aterrissagem
	if self.airborne then
		self.airTime += dt
		self.fallSpeed = max(0, -velocity.Y)
	elseif wasAirborne then
		if self.airTime > 0.12 and not seated and not climbing then
			self.squashVelocity += math.clamp(self.fallSpeed / 50, 0.15, 1.3) * 5.5 * CONFIG.Impacto
		end
		self.airTime = 0
	end
	-- Descer degrau não pode virar pose de queda, por isso a pequena espera
	local inAir = self.airborne and (self.airTime > 0.09 or velocity.Y > 12)
	self.air = damp(self.air, if inAir then 1 else 0, if inAir then 14 else 15, dt)
	self.rising = damp(self.rising, smoothstep(-14, 14, velocity.Y), 11, dt)

	-- Mola amortecida do impacto (passos pequenos para não explodir com FPS baixo)
	local remaining = dt
	while remaining > 0 do
		local h = min(remaining, 1 / 120)
		self.squashVelocity += (-260 * self.squash - 21 * self.squashVelocity) * h
		self.squash += self.squashVelocity * h
		remaining -= h
	end

	-- Inércia: inclina ao arrancar, joga para trás ao frear, deita nas curvas
	self.slowForward = damp(self.slowForward, forwardSpeed, 6, dt)
	self.slowSide = damp(self.slowSide, sideSpeed, 6, dt)
	local look = root.CFrame.LookVector
	local turn = 0
	if self.look and dt > 0 then
		turn = math.clamp((self.look.Z * look.X - self.look.X * look.Z) / dt, -8, 8)
	end
	self.look = look
	-- O giro vem em "degraus" (física a 60 Hz, tela em outra taxa): suaviza antes de inclinar
	self.turn = damp(self.turn, turn, 10, dt)
	-- Direção que a espada segue. Sem a trava, dar meia-volta anda "de costas" só enquanto o corpo
	-- vira: isso não conta, senão a espada iria para a frente e voltaria
	local turning = smoothstep(1.5, 4, max(abs(turn), abs(self.turn)))
	self.swordForward = damp(self.swordForward, self.forward, 14 * (1 - turning), dt)
	local leanGain = CONFIG.Inclinacao * (1 - self.air)
	self.leanX = damp(self.leanX, math.clamp((self.slowForward - forwardSpeed) * 1.1, -13, 13) * leanGain, 13, dt)
	self.leanZ = damp(
		self.leanZ,
		(math.clamp(self.turn * self.speed * 0.16, -15, 15) + math.clamp((self.slowSide - sideSpeed) * 0.6, -8, 8)) * leanGain,
		9, dt
	)

	self.sit = damp(self.sit, if seated then 1 else 0, 12, dt)
	self.climb = damp(self.climb, if climbing then 1 else 0, 14, dt)
	self.tool = damp(self.tool, if character:FindFirstChildOfClass("Tool") then 1 else 0, 14, dt)

	-- Mistura das poses
	local pose, other = self.pose, self.scratch
	idlePose(pose, self.time)
	if self.moving > 0.001 then
		movePose(other, self.phase, self.run, self.forward, self.side, scale)
		blendInto(pose, other, self.moving)
	end
	-- Pouca vida: curvado, mancando
	Ferido.atualizar(character, humanoid, dt)
	Ferido.natural(character, pose, self.moving, self.run, self.phase)
	if self.air > 0.001 then
		airPose(other, self.rising, self.time, scale, min(self.speed / Velocidade.CORRER, 1))
		blendInto(pose, other, self.air)
		Ferido.noAr(character, pose, self.air)
	end
	if self.climb > 0.001 then
		climbPose(other, self.climbPhase, scale)
		blendInto(pose, other, self.climb)
	end
	if self.sit > 0.001 then
		sitPose(other, self.time)
		blendInto(pose, other, self.sit)
	end

	local rollTime = Rolamento.instante(character)
	local roll = if rollTime then Rolamento.peso(rollTime) else 0
	if rollTime then
		Rolamento.pose(other, rollTime)
		Ferido.rolar(character, other, rollTime)
		blendInto(pose, other, roll)
	end

	-- Com a espada na mão o Saque troca esta pose pela dele
	if stepTime then
		blendInto(pose, Passo.poseLivre(character, stepTime), Passo.peso(stepTime))
		Ferido.passo(character, pose, stepTime, Passo.peso(stepTime), true)
	end

	-- Espada na mão ou punhos erguidos: guarda, bloqueio, passos e golpes trocam a pose do corpo inteiro
	local blade = Saque.aplicar(character, pose, {
		tempo = self.time, andando = self.moving, correndo = self.run, noAr = self.air,
		frente = self.swordForward,
		rolando = roll, ocupado = max(self.sit, self.climb),
	}, dt)

	-- Sem SP: curvado, puxando o ar
	blade = Ofegante.aplicar(character, pose, blade, self.moving, (1 - roll) * (1 - self.air)
		* (1 - max(self.sit, self.climb)) * (1 - Golpe.peso(character)) * (if stepTime then 1 - Passo.peso(stepTime) else 1), dt)

	-- Camadas somadas por cima
	local squash = self.squash * (1 - self.air) * (1 - roll)
	-- O arranque do passo já está na pose: a inclinação automática exageraria
	local leanAmount = (1 - roll) * (if stepTime then 1 - Passo.peso(stepTime) else 1)
		* (1 - Golpe.peso(character))
	local leanX, leanZ = self.leanX * leanAmount, self.leanZ * leanAmount
	pose.chestX += leanX * 0.6
	pose.pitch += leanX * 0.4
	pose.headX -= leanX * 0.6
	pose.roll += leanZ * 0.5
	pose.chestZ += leanZ * 0.5
	pose.headZ -= leanZ * 0.55
	-- O próximo golpe ou passo nasce daqui; as camadas de baixo continuam por cima dele
	Saque.lembrar(character, pose)
	pose.crouch += math.clamp(squash, 0, 0.32)
	pose.chestX -= max(squash, 0) * 45
	pose.headX += max(squash, 0) * 22
	pose.armZR += max(squash, 0) * 90
	pose.armZL += max(squash, 0) * 90

	Reacao.aplicar(character, root, pose, dt)

	-- Segurando ferramenta: braço direito estendido
	local tool = self.tool * (1 - roll)
	pose.armXR = lerp(pose.armXR, 90 + pose.armXR * 0.08, tool)
	pose.armZR = lerp(pose.armZR, 0, tool)
	pose.armYR = lerp(pose.armYR, 0, tool)
	pose.elbowR = lerp(pose.elbowR, 0, tool)

	-- Por último: só o braço do escudo muda, e o golpe seguinte não pode nascer dele (ver Escudo)
	Escudo.aplicar(character, pose, self.moving * (if stepTime then 1 - Passo.peso(stepTime) else 1), self.run,
		self.air, roll, max(self.sit, self.climb), dt)

	local grounded = (1 - self.air) * (1 - self.sit) * (1 - self.climb)
	self.action = actionWeightOf(humanoid)
	-- Rolando, a altura vem do applyRoll: a conta pelas pernas não vale de cabeça para baixo
	applyPose(rig, pose, grounded * (1 - roll), self.action)
	local swordArm = rig.arm[1]
	if swordArm and rig.torso then
		local hand = swordArm.lower or swordArm.upper
		Saque.posicionar(character, hand.delta * hand.rest, rig.torso.delta * rig.torso.rest, blade)
	end
	local shieldArm = rig.arm[-1]
	local shield = nil
	if shieldArm and rig.torso then
		local hand = shieldArm.lower or shieldArm.upper
		shield = Escudo.posicionar(character, hand.delta * hand.rest, rig.torso.delta * rig.torso.rest,
			if grounded * (1 - roll) > 0.6 then rig.ground else nil)
	end
	if rollTime then
		applyRoll(rig, rollTime, roll, shield)
	else
		local spin = Golpe.giro(character)
		if spin ~= 0 then
			turnBody(rig, angles(0, spin, 0))
		end
	end
end

--------------------------------------------------------------------------------
-- LIGAÇÃO COM OS JOGADORES
--------------------------------------------------------------------------------

local function removeCharacter(player)
	local animator = animators[player]
	if animator then
		for _, connection in animator.connections do
			connection:Disconnect()
		end
		animators[player] = nil
	end
end

local function addCharacter(player, character)
	removeCharacter(player)
	animators[player] = newAnimator(player, character)
end

local function addPlayer(player)
	player.CharacterAdded:Connect(function(character)
		addCharacter(player, character)
	end)
	if player.Character then
		addCharacter(player, player.Character)
	end
end

Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(removeCharacter)
for _, player in Players:GetPlayers() do
	addPlayer(player)
end

-- Inimigos que lutam como jogadores (Lutador, no servidor): o próprio personagem é a chave
CollectionService:GetInstanceAddedSignal("Lutador"):Connect(function(character)
	addCharacter(character, character)
end)
CollectionService:GetInstanceRemovedSignal("Lutador"):Connect(removeCharacter)
for _, character in CollectionService:GetTagged("Lutador") do
	addCharacter(character, character)
end

-- Com um ataque tocando, zera as juntas antes do Animator para saber quais ele moveu
RunService.PreAnimation:Connect(function()
	for _, animator in animators do
		if animator.action > 0 and animator.rig then
			for _, joint in animator.rig.joints do
				if joint.role and joint.role ~= "torso" and joint.kind ~= "leg" then
					joint.motor.Transform = IDENTITY
				end
			end
		end
	end
end)

-- PreSimulation roda depois do Animator, então esta pose vence as animações antigas
RunService.PreSimulation:Connect(function(dt)
	dt = min(dt, 0.1)
	for _, animator in animators do
		step(animator, dt)
	end
end)
