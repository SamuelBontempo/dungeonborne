--!nonstrict
--[[
	ESQUELETO
	Tudo o que põe um corpo de blocos numa pose: reconhece as partes do modelo, calcula as poses de andar, correr e
	ficar parado e acha onde fica cada braço e perna. Quem decide a pose é quem chama: o Animacoes (jogadores e
	inimigos) e o Moradores (gente da vila).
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

-- "skip": nome da junta que não faz parte do corpo (a da arma na mão)
local function buildRig(character, root, skip)
	local motorsByPart0 = {}
	for _, motor in character:GetDescendants() do
		if motor:IsA("Motor6D") and motor.Part0 and motor.Part1 then
			local inTool = motor.Part1:FindFirstAncestorOfClass("Tool") or motor.Part1:FindFirstAncestorOfClass("Accessory")
			if not inTool and motor.Name ~= skip then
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

local function poseLine(pose, suffix, side)
	return angles(0, 0, side * pose["armZ" .. suffix]) * angles(pose["armX" .. suffix], pose["armY" .. suffix], 0)
		* CFrame.new(0, pose["puxa" .. suffix], 0)
end

local function placeArm(limb, pose, side, chest, line)
	local suffix = if side == 1 then "R" else "L"
	line = line or poseLine(pose, suffix, side)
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

local JUNTO = 0.2 -- quão perto da vertical a linha do braço está quando o cotovelo deixa de seguir o lado dela
local ESTICA = 0.94 -- parte do alcance em que o braço começa a resistir a esticar: reto, o cotovelo daria um estalo

-- A linha do ombro até a mão na direção "dir". O cotovelo vira para o lado em que a mão está, menos com o braço
-- pendurado ou para trás: ali um passo da mão jogaria o cotovelo meia volta de um quadro para o outro
local function armLine(dir)
	local swing
	if dir.Y > 0.9999 then
		swing = angles(180, 0, 0)
	elseif dir.Y < -0.9999 then
		swing = IDENTITY
	else
		swing = CFrame.fromAxisAngle(Vector3.new(-dir.Z, 0, dir.X).Unit, math.acos(math.clamp(-dir.Y, -1, 1)))
	end
	return swing * CFrame.Angles(0, math.atan2(-dir.X, math.sqrt(dir.Z * dir.Z + JUNTO * JUNTO)), 0)
end

-- Põe o meio da mão em "target" (espaço do personagem). Mistura giros, e não números: a mão nunca dá a volta por trás
local function reachFor(limb, pose, side, chest, target, weight)
	if not limb.lower or weight <= 0.001 then
		return nil
	end
	local suffix = if side == 1 then "R" else "L"
	local goal = chest:Inverse() * target - limb.upper.pivot
	local axis = Vector3.new(limb.axis, 0, 0)
	local line, distance = IDENTITY, 1
	-- A linha do braço sai do lado do ombro, e esse lado gira junto com ele: chega em poucas voltas
	for _ = 1, 6 do
		local away = goal - line * axis
		distance = max(away.Magnitude, 0.05)
		line = armLine(away / distance)
	end
	local a, b = limb.upperArm, limb.forearm
	local soft = (a + b) * ESTICA
	if distance > soft then
		local rest = a + b - soft
		distance = soft + rest * (1 - math.exp(-(distance - soft) / rest))
	end
	local reach = max(distance, spanOf(a, b, 140))
	local bend = math.deg(math.acos(math.clamp((reach * reach - a * a - b * b) / (2 * a * b), -1, 1)))
	pose["elbow" .. suffix] = lerp(pose["elbow" .. suffix], bend, weight)
	return if weight >= 0.999 then line else poseLine(pose, suffix, side):Lerp(line, weight)
end

local ARMS = { 1, -1 } -- a direita primeiro

-- Onde cada parte fica (joint.delta, no espaço do personagem), sem mexer no modelo.
-- "hands": { [1] = mão direita, [-1] = esquerda }, cada uma { alvo, peso }: leva o meio da mão até um ponto. Pode ser uma
-- função, que recebe onde o peito ficou e devolve isso. Uma das mãos também pode ser função: recebe o peito, o antebraço
-- direito já no lugar e o ombro, para a esquerda seguir o que a direita segura
local function solvePose(rig, pose, height, hands)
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
	if type(hands) == "function" then
		hands = hands(chest)
	end
	for _, side in ARMS do
		local limb = rig.arm[side]
		if not limb then
			continue
		end
		local hand = hands and hands[side]
		if type(hand) == "function" then
			local other = rig.arm[1]
			local lower = other and other.lower
			hand = if lower and limb.lower
				then hand(chest, lower.delta * lower.rest, limb.upper.pivot + Vector3.new(limb.axis, 0, 0), limb.upperArm + limb.forearm)
				else nil
		end
		placeArm(limb, pose, side, chest, hand and reachFor(limb, pose, side, chest, hand.alvo, hand.peso))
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
	end
end

local function applyPose(rig, pose, height, actionWeight, hands)
	solvePose(rig, pose, height, hands)
	for _, joint in rig.joints do
		local role = joint.role
		if not role then
			continue
		end
		local parentDelta = if joint.parent then joint.parent.delta else IDENTITY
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

return {
	CONFIG = CONFIG,
	lerp = lerp,
	smoothstep = smoothstep,
	damp = damp,
	angles = angles,
	halfExtents = halfExtents,
	buildRig = buildRig,
	newPose = newPose,
	blendInto = blendInto,
	idlePose = idlePose,
	movePose = movePose,
	airPose = airPose,
	sitPose = sitPose,
	climbPose = climbPose,
	rotateAbout = rotateAbout,
	solvePose = solvePose,
	applyPose = applyPose,
	turnBody = turnBody,
}
