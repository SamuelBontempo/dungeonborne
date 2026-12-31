--!nonstrict
--[[
	ANIMAÇÕES PROCEDURAIS
	- A corrida (Shift) fica no Corrida e a velocidade no Velocidade.
	- Andar, correr, parado, pular, cair, aterrissar, sentar e escalar são calculados
	  por código (não precisa publicar animação nem usar AnimationId).
	- Cada cliente anima TODOS os jogadores, então todo mundo vê as animações.
	- Precisa que o modelo seja ligado por Motor6D e olhe para a frente do HumanoidRootPart.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Esqueleto = require(script.Parent:WaitForChild("Esqueleto"))
local Rolamento = require(script.Parent:WaitForChild("Rolamento"))
local Saque = require(script.Parent:WaitForChild("Saque"))
local Passo = require(script.Parent:WaitForChild("Passo"))
local Golpe = require(script.Parent:WaitForChild("Golpe"))
local Reacao = require(script.Parent:WaitForChild("Reacao"))
local Ofegante = require(script.Parent:WaitForChild("Ofegante"))
local Ferido = require(script.Parent:WaitForChild("Ferido"))
local ArcoMao = require(script.Parent:WaitForChild("ArcoMao"))
local Escudo = require(script.Parent:WaitForChild("Escudo"))
local Conjuro = require(script.Parent:WaitForChild("Conjuro"))
local Velocidade = require(script.Parent:WaitForChild("Velocidade"))
local Expressao = require(script.Parent:WaitForChild("Expressao"))

local localPlayer = Players.LocalPlayer
local CONFIG = Esqueleto.CONFIG -- estilo, passadas e distância: os ajustes ficam lá
local abs, max, min = math.abs, math.max, math.min
local TAU = math.pi * 2
local IDENTITY = CFrame.new()

local lerp = Esqueleto.lerp
local smoothstep = Esqueleto.smoothstep
local damp = Esqueleto.damp
local angles = Esqueleto.angles
local halfExtents = Esqueleto.halfExtents
local buildRig = Esqueleto.buildRig
local newPose = Esqueleto.newPose
local blendInto = Esqueleto.blendInto
local idlePose = Esqueleto.idlePose
local movePose = Esqueleto.movePose
local airPose = Esqueleto.airPose
local sitPose = Esqueleto.sitPose
local climbPose = Esqueleto.climbPose
local rotateAbout = Esqueleto.rotateAbout
local applyPose = Esqueleto.applyPose
local turnBody = Esqueleto.turnBody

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
		self.rig = buildRig(character, root, Saque.Junta)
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
		* (1 - max(self.sit, self.climb)) * (1 - Golpe.peso(character)) * (if stepTime then 1 - Passo.peso(stepTime) else 1), dt, Saque.comFoice(character))

	-- Lançando magia o corpo é dela
	blade = Conjuro.aplicar(character, pose, blade)

	-- Arco: tirar das costas, buscar a flecha e mirar
	ArcoMao.aplicar(character, pose, self.moving, self.air, roll, max(self.sit, self.climb), dt)

	-- Camadas somadas por cima
	local squash = self.squash * (1 - self.air) * (1 - roll)
	-- O arranque do passo já está na pose: a inclinação automática exageraria
	local leanAmount = (1 - roll) * (if stepTime then 1 - Passo.peso(stepTime) else 1)
		* (1 - Golpe.peso(character)) * (1 - Conjuro.peso(character)) * (1 - ArcoMao.peso(character))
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
	local hands = ArcoMao.maos(character) or Saque.maos(character, blade, (1 - roll) * (1 - max(self.sit, self.climb))
		* (1 - Conjuro.peso(character)) * (1 - Ofegante.respiro(character) * (1 - Golpe.peso(character))))
	applyPose(rig, pose, grounded * (1 - roll), self.action, hands)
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
		Conjuro.posicionar(character, root, hand.delta * hand.rest)
		if swordArm then
			local right = swordArm.lower or swordArm.upper
			ArcoMao.posicionar(character, hand.delta * hand.rest, right.delta * right.rest, rig.torso.delta * rig.torso.rest)
		end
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
		-- Um personagem com defeito não pode parar a animação de todos os outros
		local ok, erro = pcall(step, animator, dt)
		if not ok and not animator.printed then
			animator.printed = true
			warn(`[Animacoes] {animator.character}: {erro}`)
		end
	end
end)
