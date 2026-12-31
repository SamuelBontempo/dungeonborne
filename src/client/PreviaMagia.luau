--!strict
-- PreviaMagia: a cena pequena da aba Magias: o personagem do jogador, com a roupa e a armadura dele, lança a magia de
-- novo e de novo. As poses são as mesmas do jogo (Conjuro) e o fogo é o mesmo (Fogo). Só existe com a aba aberta.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Articulacoes = require(ReplicatedStorage:WaitForChild("Articulacoes")) :: any
local Aparencia = require(ReplicatedStorage:WaitForChild("CharacterAppearanceModule")) :: any
local Boneco = require(ReplicatedStorage:WaitForChild("Boneco")) :: any
local Catalogo = require(ReplicatedStorage:WaitForChild("CatalogoAparencia")) :: any
local Magias = require(ReplicatedStorage:WaitForChild("Magias")) :: any
local Conjuro = require(script.Parent:WaitForChild("Conjuro")) :: any
local Esqueleto = require(script.Parent:WaitForChild("Esqueleto")) :: any
local Fogo = require(script.Parent:WaitForChild("Fogo")) :: any
local PilarDeFogo = require(script.Parent:WaitForChild("PilarDeFogo")) :: any
local Poses = require(script.Parent:WaitForChild("PosesMagia")) :: any

local ESPERA, SEGURA, DESCANSA = 0.5, 1.5, 3.2 -- segundos antes, com a bola na mão e depois da explosão
local LONGE = 17 -- studs até o que ela acerta
local VOO = 42 -- mais devagar que no jogo, para dar para ver
local SOLA = -3 -- altura do chão, com o meio do tronco em 0
local NA_PALMA = 0.95
local LIGACOES: { { any } } = { -- juntas do corpo, com o Torso na origem
	{ "Head", Vector3.new(0, 1, 0) },
	{ "Left Arm", Vector3.new(-1, 0.5, 0) }, { "Right Arm", Vector3.new(1, 0.5, 0) },
	{ "Left Leg", Vector3.new(-0.5, -1, 0) }, { "Right Leg", Vector3.new(0.5, -1, 0) },
}
-- Câmera de lado: de perto enquanto ele mira, e abre para a explosão
local PERTO = { olha = Vector3.new(0, 0.1, -1.2), de = Vector3.new(-10.5, 2.4, -9.5) }
-- O pilar sobe mais do que a explosão se abre, ainda mais com muita Inteligência
local ALTA = {
	fraca = { olha = Vector3.new(0, 4.5, -10.5), de = Vector3.new(-46, 9, -10) },
	forte = { olha = Vector3.new(0, 16, -11), de = Vector3.new(-86, 17, -12) },
}
local ABERTA = { olha = Vector3.new(0, 1.6, -12), de = Vector3.new(-43, 10, -10) }

local jogador = Players.LocalPlayer

local Previa = {}
Previa.__index = Previa

type Preso = { parte: BasePart, em: BasePart, lugar: CFrame }

local function chao(pai: Instance)
	-- Lajes de pedra, de tons próximos, que somem no escuro do menu
	for i = -3, 8 do
		for j = -3, 4 do
			local laje = Instance.new("Part")
			laje.Anchored = true
			laje.Size = Vector3.new(4.9, 0.6, 4.9)
			laje.CFrame = CFrame.new(j * 5, SOLA - 0.3, -i * 5 + 2)
			laje.Material = Enum.Material.SmoothPlastic
			laje.Color = Color3.fromHex("3A342E"):Lerp(Color3.fromHex("4B443B"), ((i * 7 + j * 13) % 5) / 4)
			laje.Parent = pai
		end
	end
end

-- O corpo, do mesmo jeito que o dos moradores: as juntas só servem para medir, e cada parte é posta no lugar por conta
function Previa.vestir(self: any, equipados: { [string]: string })
	if self.boneco then
		self.boneco:Destroy()
	end
	local boneco = Boneco.novo()
	local torso = boneco:FindFirstChild("Torso") :: BasePart
	local raiz = torso:Clone()
	raiz.Name = "Raiz"
	raiz.Transparency = 1
	raiz.Parent = boneco
	local function juntar(de: BasePart, para: BasePart, onde: Vector3)
		local junta = Instance.new("Motor6D")
		junta.Name = para.Name
		junta.Part0, junta.Part1 = de, para
		junta.C0, junta.C1 = CFrame.new(onde), CFrame.new(onde - para.Position)
		junta.Parent = de
	end
	juntar(raiz, torso, Vector3.zero)
	for _, ligacao in LIGACOES do
		juntar(torso, boneco:FindFirstChild(ligacao[1]) :: BasePart, ligacao[2])
	end
	Articulacoes.articular(boneco)
	local rig = Esqueleto.buildRig(boneco, raiz)
	local membros: { [BasePart]: boolean } = {}
	for _, junta in rig.joints do
		membros[junta.part1] = true
		junta.part1.Anchored = true
		junta.part1.CFrame = junta.rest
	end
	for _, coisa in boneco:GetDescendants() do
		if coisa:IsA("Motor6D") then
			coisa:Destroy()
		end
	end

	local ok, visual = pcall(function()
		return HttpService:JSONDecode(jogador:GetAttribute("Visual") :: any)
	end)
	Aparencia.ApplyAppearance(boneco, Catalogo.paraAparencia(Catalogo.sanear(if ok then visual else nil)))
	Aparencia.ApplyEquipment(boneco, equipados)
	Boneco.esculpirRosto(boneco)

	-- Na vitrine nada anda preso: guarda o lugar de cada peça no membro dela
	local presos: { Preso } = {}
	local cabeca = boneco:FindFirstChild("Head") :: BasePart
	for _, parte in boneco:GetDescendants() do
		if parte:IsA("BasePart") and not membros[parte] and parte ~= raiz then
			local em = cabeca
			local solda = parte:FindFirstChildWhichIsA("Weld")
			if solda and solda.Part0 and solda.Part1 then
				em = if solda.Part0 == parte then solda.Part1 else solda.Part0
			end
			parte.Anchored = true
			table.insert(presos, { parte = parte, em = em, lugar = em.CFrame:ToObjectSpace(parte.CFrame) })
		end
	end
	for _, preso in presos do
		for _, coisa in preso.parte:GetChildren() do
			if coisa:IsA("JointInstance") then
				coisa:Destroy()
			end
		end
	end
	boneco.Parent = self.vitrine
	self.boneco, self.rig, self.presos = boneco, rig, presos
	self.pose, self.outra = Esqueleto.newPose(), Esqueleto.newPose()
end

local function posar(self: any): Vector3
	local pose, t = self.pose, self.t
	Esqueleto.idlePose(pose, self.relogio)
	local magia, fase, na, peso = self.magia, "segura", t - ESPERA, 1
	if na >= SEGURA then
		fase, na = "lanca", na - SEGURA
		local dura = Poses[magia.forma].LANCA_DURACAO
		peso = 1 - Esqueleto.smoothstep(dura, dura + 0.4, na)
	else
		peso = Esqueleto.smoothstep(0, 0.2, na)
	end
	if na > 0 and peso > 0 then
		local alvo = Conjuro.pose(magia, fase, na)
		for campo, valor in alvo do
			if pose[campo] then
				pose[campo] += (valor - pose[campo]) * peso
			end
		end
	end
	Esqueleto.solvePose(self.rig, pose, 1)
	for _, junta in self.rig.joints do
		junta.part1.CFrame = junta.delta * junta.rest
	end
	for _, preso: Preso in self.presos do
		preso.parte.CFrame = preso.em.CFrame * preso.lugar
	end
	local antebraco = self.rig.arm[-1].lower or self.rig.arm[-1].upper
	local palma = antebraco.delta * antebraco.rest * Articulacoes.MAO
	local lancando = if fase == "lanca" then Esqueleto.smoothstep(0, Magias.SOLTA, na) else 0
	return palma.Position + (Vector3.yAxis * NA_PALMA):Lerp(-palma.UpVector * (NA_PALMA + 0.1), lancando)
end

function Previa.nova(pai: GuiObject): any
	local self = setmetatable({}, Previa) :: any
	local vitrine = Instance.new("ViewportFrame")
	vitrine.Name = "Previa"
	vitrine.Size = UDim2.fromScale(1, 1)
	vitrine.BackgroundColor3 = Color3.fromHex("100D0B")
	vitrine.BackgroundTransparency = 0.15
	vitrine.BorderSizePixel = 0
	vitrine.Ambient = Color3.fromRGB(158, 146, 138)
	vitrine.LightColor = Color3.fromRGB(255, 214, 170)
	vitrine.LightDirection = Vector3.new(0.9, -1, -0.35)
	vitrine.Parent = pai
	local camera = Instance.new("Camera")
	camera.FieldOfView = 34
	camera.Parent = vitrine
	vitrine.CurrentCamera = camera
	chao(vitrine)
	self.vitrine, self.camera = vitrine, camera
	self.relogio, self.abre = 0, 0
	return self
end

local function recomecar(self: any)
	-- bateu = o fogo já não está na mão
	self.t, self.voando, self.bateu, self.explodiu = 0, false, false, false
	if self.fogo then
		self.fogo:Destroy()
	end
	self.bola, self.circulo = nil, nil
	self.fogo = Instance.new("Folder")
	self.fogo.Name = "Efeitos"
	self.fogo.Parent = self.vitrine
end

-- "t" = segundos desde que a mão bateu no chão
local function atualizarPilar(self: any, t: number, mao: Vector3)
	if t < 0 then
		if self.bola then
			self.bola:por(mao, math.clamp((self.t - ESPERA) / self.magia.formar, 0, 1))
		end
	elseif self.bola then
		self.bola:sumir()
		self.bola, self.bateu = nil, true
		local poder = Magias.poder(jogador)
		PilarDeFogo.toque(self.fogo, mao, poder)
		self.circulo = PilarDeFogo.circulo(self.fogo, Magias.raio(jogador, self.magia), poder)
		self.circulo:por(Vector3.new(0, SOLA, -LONGE))
		self.circulo:acender(self.magia.brota)
	elseif self.circulo and t >= self.magia.brota then
		self.circulo:brotar()
		self.circulo, self.explodiu, self.fim = nil, true, self.t
	end
end

local function atualizar(self: any, dt: number)
	self.relogio += dt
	self.t += dt
	local t = self.t
	local mao = posar(self)
	if t >= ESPERA and not self.bola and not self.bateu then
		self.bola = Fogo.bola(self.fogo, Magias.poder(jogador))
	end
	local alvo = Vector3.new(0, SOLA + 1.6, -LONGE)
	if self.magia.forma == "pilar" then
		atualizarPilar(self, t - ESPERA - SEGURA - Magias.SOLTA, mao)
	elseif self.bola then
		local voo = t - ESPERA - SEGURA - Magias.SOLTA
		if voo < 0 then
			self.bola:por(mao, math.clamp((t - ESPERA) / self.magia.formar, 0, 1))
		else
			if not self.voando then
				self.voando, self.de = true, mao
				self.bola:por(mao, 1)
				self.bola:voar((alvo - mao).Unit * VOO)
			end
			local foi = voo * VOO / (alvo - self.de).Magnitude
			self.bola:por(self.de:Lerp(alvo, math.min(foi, 1)), 1)
			if foi >= 1 then
				self.bola:sumir()
				self.bola, self.bateu, self.explodiu, self.fim = nil, true, true, t
				Fogo.explodir(self.fogo, alvo, Magias.raio(jogador, self.magia), SOLA, Magias.poder(jogador))
			end
		end
	end
	if self.explodiu and t - self.fim > DESCANSA then
		recomecar(self)
	end
	-- Abre com o arremesso e volta para perto quando a cena recomeça
	local abre = if self.t > ESPERA + SEGURA then 1 else 0
	self.abre += (abre - self.abre) * (1 - math.exp(-(if abre == 1 then 5 else 3) * dt))
	local longeDe: Vector3, longeOlha: Vector3 = ABERTA.de, ABERTA.olha
	if self.magia.forma == "pilar" then
		local poder = Magias.poder(jogador)
		longeDe, longeOlha = ALTA.fraca.de:Lerp(ALTA.forte.de, poder), ALTA.fraca.olha:Lerp(ALTA.forte.olha, poder)
	end
	self.camera.CFrame = CFrame.lookAt((PERTO.de :: Vector3):Lerp(longeDe, self.abre), (PERTO.olha :: Vector3):Lerp(longeOlha, self.abre))
end

function Previa.tocar(self: any, magia: any, equipados: { [string]: string })
	self:parar()
	self.magia = magia
	self:vestir(equipados)
	recomecar(self)
	atualizar(self, 0)
	self.conexao = RunService.PreRender:Connect(function(dt)
		atualizar(self, math.min(dt, 0.1))
	end)
end

function Previa.parar(self: any)
	if self.conexao then
		self.conexao:Disconnect()
		self.conexao = nil
	end
	if self.bola then
		self.bola:sumir()
		self.bola = nil
	end
	if self.circulo then
		self.circulo:apagar()
		self.circulo = nil
	end
	if self.fogo then
		self.fogo:Destroy()
		self.fogo = nil
	end
	if self.boneco then
		self.boneco:Destroy()
		self.boneco = nil
	end
end

return Previa
