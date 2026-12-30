--!strict
-- Cenário 3D da customização: uma taverna de blocos com o personagem no centro.
-- A porta fica em z = 22, a parede do fundo em z = -16 e o personagem em (0, 0, 0).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Aparencia = require(ReplicatedStorage:WaitForChild("CharacterAppearanceModule")) :: any
local Cena = require(script.Parent:WaitForChild("Cena")) :: any

-- Logo atrás da câmera do portão: se ficar longe, o Roblox demora cerca de 1 s para acender as
-- luzes depois da troca de cenário
local ORIGEM = Vector3.new(0, 2000, 110)
local MEIA = 19 -- metade da largura do salão
local FUNDO = -16
local FRENTE = 22
local ALTURA = 14
local PALCO = 0.9 -- altura do tablado do personagem
local GRAVIDADE = 26

local CORES = {
	tabua = { Color3.fromHex("5B3A24"), Color3.fromHex("664329"), Color3.fromHex("50321F"), Color3.fromHex("6F4A2E") },
	viga = Color3.fromHex("3B2417"),
	movel = Color3.fromHex("7A4D2C"),
	movelClaro = Color3.fromHex("946038"),
	pedra = { Color3.fromHex("5A5663"), Color3.fromHex("68636F"), Color3.fromHex("4D4A57"), Color3.fromHex("736D78") },
	reboco = { Color3.fromHex("8E7557"), Color3.fromHex("866E52"), Color3.fromHex("967C5D") },
	ferro = Color3.fromHex("23242E"),
	ouro = Color3.fromHex("E2A93B"),
	tecido = Color3.fromHex("8E2B2B"),
	tecidoEscuro = Color3.fromHex("6B1F22"),
	cera = Color3.fromHex("F0E3C4"),
	cerveja = Color3.fromHex("E8A02E"),
	espuma = Color3.fromHex("FFF6E3"),
	noite = Color3.fromHex("263A63"),
	brasa = Color3.fromHex("FF7A24"),
	garrafas = { Color3.fromHex("3F7D5A"), Color3.fromHex("8C3A3A"), Color3.fromHex("3E6C9C"), Color3.fromHex("C08A2E"), Color3.fromHex("6A4A8C") },
}

local FRENTE_HEROI = math.pi -- virado para a câmera

local MADEIRA = Enum.Material.Wood
local SLATE = Enum.Material.Slate

local Taverna = setmetatable({}, { __index = Cena }) :: any
Taverna.__index = Taverna

local function sortear<T>(rng: Random, lista: { T }): T
	return lista[rng:NextInteger(1, #lista)]
end

function Taverna.nova()
	local self = Cena.iniciar(Taverna, "TavernaDoMenu", ORIGEM, 21)
	self.velas = {} -- acendem da porta para o fundo
	self.lustres = {}
	self.fagulhas = {}
	self.estouro = {}
	self.giro = 0 -- 0 = de costas para a câmera
	self.giroAlvo = 0
	self.saltoEm = -10
	self:_construirSala()
	self:_construirLareira()
	self:_construirBar()
	self:_construirMesas()
	self:_construirLustres()
	self:_construirPalco()
	self:_construirParticulas()
	return self
end

--------------------------------------------------------------------------------
-- CONSTRUÇÃO
--------------------------------------------------------------------------------

function Taverna:_vela(posicao: Vector3, altura: number)
	self:_bloco(Vector3.new(0.26, altura, 0.26), posicao + Vector3.new(0, altura / 2, 0), CORES.cera)
	local fogo = self:_fogo(posicao + Vector3.new(0, altura + 0.1, 0), 0.24, 0, 0, 3, true)
	table.insert(self.velas, { fogo = fogo, z = posicao.Z })
end

function Taverna:_caneca(posicao: Vector3)
	self:_bloco(Vector3.new(0.6, 0.7, 0.6), posicao + Vector3.new(0, 0.35, 0), CORES.movelClaro, MADEIRA)
	self:_bloco(Vector3.new(0.66, 0.12, 0.66), posicao + Vector3.new(0, 0.2, 0), CORES.ferro)
	self:_bloco(Vector3.new(0.5, 0.2, 0.5), posicao + Vector3.new(0, 0.76, 0), CORES.espuma)
	self:_bloco(Vector3.new(0.16, 0.4, 0.2), posicao + Vector3.new(0.4, 0.36, 0), CORES.movelClaro, MADEIRA)
end

function Taverna:_barril(posicao: Vector3)
	self:_bloco(Vector3.new(2, 2.6, 2), posicao + Vector3.new(0, 1.3, 0), CORES.movel, MADEIRA)
	self:_bloco(Vector3.new(2.3, 1.3, 2.3), posicao + Vector3.new(0, 1.3, 0), CORES.movel, MADEIRA)
	for _, y in { 0.45, 2.15 } do
		self:_bloco(Vector3.new(2.12, 0.22, 2.12), posicao + Vector3.new(0, y, 0), CORES.ferro)
	end
end

function Taverna:_construirSala()
	local rng: Random = self.rng

	-- Assoalho de tábuas que correm da porta para o fundo
	for x = -MEIA + 1, MEIA - 1, 2 do
		local z = FUNDO - rng:NextNumber(0, 5)
		while z < FRENTE + 1 do
			local comprimento = rng:NextNumber(6, 10)
			self:_bloco(
				Vector3.new(1.95, 1, comprimento - 0.06),
				Vector3.new(x, -0.5 + rng:NextNumber(-0.05, 0.02), z + comprimento / 2),
				sortear(rng, CORES.tabua),
				MADEIRA
			)
			z += comprimento
		end
	end
	self:_bloco(Vector3.new(MEIA * 2 + 2, 0.4, 44), Vector3.new(0, -0.9, 3), Color3.fromHex("170E09"))

	-- Paredes: pedra embaixo, reboco em cima, tudo amarrado por vigas
	local function parede(comprimento: number, colocar: (number, number, number) -> CFrame)
		for fileira = 0, 1 do
			local desvio = if fileira == 0 then 0 else 1.5
			for passo = -comprimento / 2 + desvio, comprimento / 2, 3 do
				local parte = self:_bloco(Vector3.new(2.95, 1.95, 1.4), Vector3.zero, sortear(rng, CORES.pedra), SLATE)
				parte.CFrame = colocar(passo, fileira * 2 + 1, rng:NextNumber(-0.12, 0.12))
			end
		end
		for passo = -comprimento / 2, comprimento / 2, 4 do
			local parte = self:_bloco(Vector3.new(4, ALTURA - 4, 0.8), Vector3.zero, sortear(rng, CORES.reboco), Enum.Material.Sandstone)
			parte.CFrame = colocar(passo, 4 + (ALTURA - 4) / 2, 0)
		end
		for passo = -comprimento / 2, comprimento / 2, comprimento / 5 do
			local parte = self:_bloco(Vector3.new(0.9, ALTURA - 4, 1.5), Vector3.zero, CORES.viga, MADEIRA)
			parte.CFrame = colocar(passo, 4 + (ALTURA - 4) / 2, 0)
		end
		for _, y in { 0.1, 4.2, ALTURA - 0.5 } do
			local parte = self:_bloco(Vector3.new(comprimento + 1, 0.8, 1.7), Vector3.zero, CORES.viga, MADEIRA)
			parte.CFrame = colocar(0, y, 0)
		end
	end
	local meioZ = (FRENTE + FUNDO) / 2
	parede(MEIA * 2, function(passo, y, folga)
		return CFrame.new(ORIGEM + Vector3.new(passo, y, FUNDO - 0.7 + folga))
	end)
	for _, lado in { -1, 1 } do
		parede(FRENTE - FUNDO, function(passo, y, folga)
			return CFrame.new(ORIGEM + Vector3.new(lado * (MEIA + 0.7) + folga, y, meioZ + passo)) * CFrame.Angles(0, math.pi / 2, 0)
		end)
		-- Janelas com a noite lá fora
		for _, z in { -7, 8 } do
			local x = lado * (MEIA + 0.1)
			self:_bloco(Vector3.new(0.5, 4.4, 4.4), Vector3.new(x, 8.2, z), CORES.viga, MADEIRA)
			self:_bloco(Vector3.new(0.5, 3.6, 3.6), Vector3.new(x - lado * 0.1, 8.2, z), CORES.noite, Enum.Material.Neon)
			self:_bloco(Vector3.new(0.6, 3.6, 0.3), Vector3.new(x - lado * 0.2, 8.2, z), CORES.viga, MADEIRA)
			self:_bloco(Vector3.new(0.6, 0.3, 3.6), Vector3.new(x - lado * 0.2, 8.2, z), CORES.viga, MADEIRA)
			self:_bloco(Vector3.new(1.2, 0.4, 5), Vector3.new(x - lado * 0.4, 5.9, z), CORES.movel, MADEIRA)
		end
		-- Parede da porta, dos lados e em cima do vão
		self:_bloco(Vector3.new(MEIA - 8, ALTURA, 1.2), Vector3.new(lado * (8 + (MEIA - 8) / 2), ALTURA / 2, FRENTE), CORES.reboco[2], Enum.Material.Sandstone)
	end
	self:_bloco(Vector3.new(16, ALTURA - 12, 1.2), Vector3.new(0, 12 + (ALTURA - 12) / 2, FRENTE), CORES.viga, MADEIRA)

	-- Teto com vigas
	for x = -MEIA + 1.5, MEIA, 3 do
		self:_bloco(Vector3.new(2.96, 0.5, FRENTE - FUNDO), Vector3.new(x, ALTURA + 0.3, meioZ), sortear(rng, CORES.tabua):Lerp(Color3.new(), 0.35), MADEIRA)
	end
	for z = FUNDO + 4, FRENTE - 2, 7 do
		self:_bloco(Vector3.new(MEIA * 2, 1.1, 1.1), Vector3.new(0, ALTURA - 0.5, z), CORES.viga, MADEIRA)
	end

	-- Estandarte no fundo, atrás do personagem
	self:_bloco(Vector3.new(5, 0.4, 0.5), Vector3.new(0, 12.4, FUNDO + 0.5), CORES.ouro)
	self:_bloco(Vector3.new(4.2, 7, 0.25), Vector3.new(0, 8.8, FUNDO + 0.45), CORES.tecido, Enum.Material.Fabric)
	for _, dx in { -1.4, 1.4 } do
		self:_bloco(Vector3.new(1.4, 1.3, 0.25), Vector3.new(dx, 4.8, FUNDO + 0.45), CORES.tecido, Enum.Material.Fabric)
	end
	for _, p in { Vector2.new(0, 1), Vector2.new(0, -1), Vector2.new(1, 0), Vector2.new(-1, 0) } do
		self:_bloco(Vector3.new(0.95, 0.95, 0.2), Vector3.new(p.X, 9.6 + p.Y, FUNDO + 0.65), CORES.ouro)
	end
end

function Taverna:_construirLareira()
	local rng: Random = self.rng
	local X = 8.6
	local z = FUNDO + 1.6
	for fileira = 0, 6 do
		local y = fileira * 2 + 1
		local desvio = if fileira % 2 == 0 then 0 else 1
		for x = -5, 5, 2 do
			local px = x + desvio
			local meia = if fileira < 3 then 5 else 5 - (fileira - 2) * 0.7
			if math.abs(px) <= meia and not (fileira < 2 and math.abs(px) < 2.6) then
				self:_bloco(Vector3.new(1.96, 1.95, 3.2 + rng:NextNumber(-0.2, 0.2)), Vector3.new(X + px, y, z), sortear(rng, CORES.pedra), SLATE)
			end
		end
	end
	self:_bloco(Vector3.new(5.6, 4, 0.4), Vector3.new(X, 2, FUNDO + 0.2), Color3.fromHex("2A130B"))
	self:_bloco(Vector3.new(11.6, 0.6, 4.2), Vector3.new(X, 4.7, z + 0.2), CORES.viga, MADEIRA)
	self:_bloco(Vector3.new(10, 0.5, 2.6), Vector3.new(X, 0.2, z + 2.6), CORES.pedra[4], SLATE)
	for _, dx in { -1.1, 0, 1.1 } do
		self:_bloco(Vector3.new(0.8, 0.7, 2), Vector3.new(X + dx, 0.6, z + 0.2), CORES.viga, MADEIRA)
	end
	self:_bloco(Vector3.new(3.4, 0.2, 1.8), Vector3.new(X, 0.3, z + 0.2), CORES.brasa, Enum.Material.Neon)
	self:_fogo(Vector3.new(X, 1, z + 0.4), 1.35, 0.8, 26)
	self:_luz(Vector3.new(X - 2, 4, z + 6), Color3.fromHex("FF8A3C"), 0.35, 20)

	-- Em cima da lareira
	self:_vela(Vector3.new(X - 4.6, 5, z + 1.2), 0.8)
	self:_vela(Vector3.new(X - 3.9, 5, z + 1.4), 0.5)
	self:_bloco(Vector3.new(2.4, 2.4, 0.4), Vector3.new(X, 7.4, z + 1.9), CORES.movel, MADEIRA)
	for _, d in { -1, 1 } do
		local espada = self:_bloco(Vector3.new(0.35, 4.6, 0.2), Vector3.zero, Color3.fromHex("C9D3E6"), Enum.Material.Metal)
		espada.CFrame = CFrame.new(ORIGEM + Vector3.new(X, 7.4, z + 2.2 + d * 0.1)) * CFrame.Angles(0, 0, d * math.rad(45))
		local guarda = self:_bloco(Vector3.new(1.2, 0.3, 0.3), Vector3.zero, CORES.ouro)
		guarda.CFrame = espada.CFrame * CFrame.new(0, -1.5, 0)
	end

	-- Gato dormindo no tapete da lareira
	local g = Vector3.new(X - 5.6, 0, z + 5.4)
	local pelo, listra = Color3.fromHex("D98A3D"), Color3.fromHex("B5682A")
	self:_bloco(Vector3.new(4, 0.12, 3), g + Vector3.new(0, 0.06, 0), CORES.tecidoEscuro, Enum.Material.Fabric)
	self.gato = self:_bloco(Vector3.new(1.7, 0.8, 1.1), g + Vector3.new(0, 0.5, 0), pelo)
	self:_bloco(Vector3.new(0.3, 0.84, 1.14), g + Vector3.new(0.2, 0.5, 0), listra)
	self:_bloco(Vector3.new(0.3, 0.84, 1.14), g + Vector3.new(0.65, 0.5, 0), listra)
	self:_bloco(Vector3.new(0.75, 0.65, 0.75), g + Vector3.new(-0.95, 0.5, 0.35), pelo)
	for _, dz in { 0.12, 0.58 } do
		self:_bloco(Vector3.new(0.2, 0.25, 0.2), g + Vector3.new(-0.95, 0.92, dz), listra)
	end
	self:_bloco(Vector3.new(1.3, 0.3, 0.3), g + Vector3.new(0.2, 0.28, 0.75), listra)
end

function Taverna:_construirBar()
	local rng: Random = self.rng
	local z = -8.5
	-- Balcão
	for x = -17.5, -6.5, 1.6 do
		self:_bloco(Vector3.new(1.55, 3.4, 1.8), Vector3.new(x, 1.7, z), sortear(rng, CORES.tabua), MADEIRA)
	end
	self:_bloco(Vector3.new(13.6, 0.5, 2.8), Vector3.new(-12.2, 3.6, z), CORES.movelClaro, MADEIRA)
	self:_bloco(Vector3.new(13.6, 0.4, 0.3), Vector3.new(-12.2, 0.5, z + 1), CORES.viga, MADEIRA)
	self:_caneca(Vector3.new(-6.6, 3.85, z + 0.5))
	self:_caneca(Vector3.new(-13, 3.85, z + 0.6))
	self:_vela(Vector3.new(-7.6, 3.85, z - 0.3), 0.7)
	self:_vela(Vector3.new(-14.4, 3.85, z), 0.9)
	for x = -15.5, -7, 3.6 do
		self:_bloco(Vector3.new(1.5, 0.4, 1.5), Vector3.new(x, 2.4, z + 3), CORES.movel, MADEIRA)
		self:_bloco(Vector3.new(0.5, 2.3, 0.5), Vector3.new(x, 1.15, z + 3), CORES.viga, MADEIRA)
	end

	-- Prateleiras com garrafas
	for prateleira = 0, 1 do
		local y = 6 + prateleira * 2.6
		self:_bloco(Vector3.new(11, 0.35, 1.4), Vector3.new(-11.4, y, FUNDO + 0.9), CORES.movel, MADEIRA)
		for x = -16.2, -6.4, 0.95 do
			if rng:NextNumber() < 0.85 then
				local cor = sortear(rng, CORES.garrafas)
				local altura = rng:NextNumber(0.8, 1.3)
				self:_bloco(Vector3.new(0.5, altura, 0.5), Vector3.new(x, y + 0.18 + altura / 2, FUNDO + 0.9), cor)
				self:_bloco(Vector3.new(0.22, 0.4, 0.22), Vector3.new(x, y + 0.35 + altura, FUNDO + 0.9), cor)
			end
		end
	end
	self:_luz(Vector3.new(-11, 9.5, FUNDO + 5), Color3.fromHex("FFB15C"), 0.4, 16)
	self:_barril(Vector3.new(-17.4, 0, FUNDO + 1.6))
	self:_barril(Vector3.new(-14.9, 0, FUNDO + 1.6))
	self:_barril(Vector3.new(-16.2, 2.6, FUNDO + 1.6))

	-- Taverneiro polindo uma caneca
	local t = Vector3.new(-9.8, 0.4, z - 2.4)
	local pele, camisa, avental = Color3.fromHex("C98F68"), Color3.fromHex("6E7F5B"), Color3.fromHex("D9CBB0")
	self:_bloco(Vector3.new(2.3, 2.2, 1.2), t + Vector3.new(0, 3.1, 0), camisa, Enum.Material.Fabric)
	self:_bloco(Vector3.new(1.7, 1.7, 0.2), t + Vector3.new(0, 2.9, 0.65), avental, Enum.Material.Fabric)
	self.taverneiroBase = CFrame.new(ORIGEM + t + Vector3.new(0, 4.85, 0))
	self.taverneiro = {}
	local function cabeca(tamanho: Vector3, lugar: Vector3, cor: Color3)
		table.insert(self.taverneiro, { parte = self:_bloco(tamanho, Vector3.zero, cor), lugar = CFrame.new(lugar) })
	end
	local barba = Color3.fromHex("8A4A24")
	cabeca(Vector3.new(1.25, 1.25, 1.25), Vector3.zero, pele)
	cabeca(Vector3.new(1.33, 0.62, 1.33), Vector3.new(0, -0.38, 0.05), barba)
	cabeca(Vector3.new(0.8, 0.5, 0.4), Vector3.new(0, -0.8, 0.5), barba)
	cabeca(Vector3.new(1.33, 0.4, 0.9), Vector3.new(0, 0.2, -0.25), barba)
	cabeca(Vector3.new(0.16, 0.22, 0.1), Vector3.new(-0.28, 0.12, 0.62), Color3.fromHex("2C1F16"))
	cabeca(Vector3.new(0.16, 0.22, 0.1), Vector3.new(0.28, 0.12, 0.62), Color3.fromHex("2C1F16"))
	cabeca(Vector3.new(0.3, 0.3, 0.24), Vector3.new(0, -0.05, 0.7), Color3.fromHex("B87B56"))
	self.taverneiroBracos = {}
	for _, lado in { -1, 1 } do
		local braco = self:_bloco(Vector3.new(0.85, 2, 0.85), Vector3.zero, pele)
		local ombro = CFrame.new(ORIGEM + t + Vector3.new(lado * 1.5, 3.9, 0))
		table.insert(self.taverneiroBracos, { parte = braco, ombro = ombro, lado = lado })
	end
	self:_caneca(t + Vector3.new(0, 3, 1.75))
end

function Taverna:_construirMesas()
	local function mesa(x: number, z: number, comVela: boolean)
		self:_bloco(Vector3.new(4.6, 0.45, 4.6), Vector3.new(x, 3, z), CORES.movelClaro, MADEIRA)
		self:_bloco(Vector3.new(1.1, 2.8, 1.1), Vector3.new(x, 1.4, z), CORES.viga, MADEIRA)
		self:_bloco(Vector3.new(2.6, 0.35, 2.6), Vector3.new(x, 0.18, z), CORES.viga, MADEIRA)
		for _, d in { Vector3.new(3.4, 0, 0), Vector3.new(-3.4, 0, 0) } do
			self:_bloco(Vector3.new(1.6, 0.4, 1.6), Vector3.new(x, 1.8, z) + d, CORES.movel, MADEIRA)
			for _, p in { Vector2.new(-0.55, -0.55), Vector2.new(0.55, -0.55), Vector2.new(-0.55, 0.55), Vector2.new(0.55, 0.55) } do
				self:_bloco(Vector3.new(0.3, 1.7, 0.3), Vector3.new(x + p.X, 0.85, z + p.Y) + d, CORES.viga, MADEIRA)
			end
		end
		self:_caneca(Vector3.new(x - 1.1, 3.2, z + 0.9))
		self:_caneca(Vector3.new(x + 1.2, 3.2, z - 0.7))
		if comVela then
			self:_vela(Vector3.new(x, 3.2, z), 0.9)
			self:_vela(Vector3.new(x + 0.4, 3.2, z + 0.3), 0.5)
		end
	end
	mesa(-12, 0.5, true)
	mesa(12.5, 0, true)
	mesa(-12.5, 11, true)
	mesa(12.5, 11.5, true)
	self:_barril(Vector3.new(17.3, 0, -10))
	self:_barril(Vector3.new(17.3, 0, -7.2))
	self:_barril(Vector3.new(17.3, 2.6, -8.6))
end

function Taverna:_construirLustres()
	for _, z in { 9, -5 } do
		local lustre = { eixo = CFrame.new(ORIGEM + Vector3.new(0, ALTURA - 0.8, z)), pecas = {}, chamas = {}, fase = z }
		local function peca(tamanho: Vector3, lugar: Vector3, cor: Color3, material: Enum.Material?)
			table.insert(lustre.pecas, { parte = self:_bloco(tamanho, Vector3.zero, cor, material), lugar = CFrame.new(lugar) })
		end
		peca(Vector3.new(0.18, 1.8, 0.18), Vector3.new(0, -0.7, 0), CORES.ferro)
		for _, lado in { -1, 1 } do
			peca(Vector3.new(5, 0.4, 0.5), Vector3.new(0, -1.7, lado * 2.25), CORES.viga, MADEIRA)
			peca(Vector3.new(0.5, 0.4, 5), Vector3.new(lado * 2.25, -1.7, 0), CORES.viga, MADEIRA)
		end
		peca(Vector3.new(4.6, 0.22, 0.22), Vector3.new(0, -1.7, 0), CORES.ferro)
		peca(Vector3.new(0.22, 0.22, 4.6), Vector3.new(0, -1.7, 0), CORES.ferro)
		for _, p in { Vector2.new(-2.25, -2.25), Vector2.new(2.25, -2.25), Vector2.new(-2.25, 2.25), Vector2.new(2.25, 2.25) } do
			peca(Vector3.new(0.3, 0.6, 0.3), Vector3.new(p.X, -1.2, p.Y), CORES.cera)
			local fogo = self:_fogo(Vector3.zero, 0.28, 0, 0, 3, true)
			table.insert(lustre.chamas, { fogo = fogo, lugar = Vector3.new(p.X, -0.8, p.Y) })
			table.insert(self.velas, { fogo = fogo, z = z })
		end
		table.insert(self.lustres, lustre)
	end
	-- As luzes do salão nascem apagadas e sobem junto com as velas
	self.luzes = {
		{ luz = self:_luz(Vector3.new(0, 10.5, 9), Color3.fromHex("FFD2A0"), 0, 26), brilho = 0.28, z = 9 },
		{ luz = self:_luz(Vector3.new(0, 10.5, -5), Color3.fromHex("FFC488"), 0, 26), brilho = 0.32, z = -5 },
		-- Luz de frente, para ler bem as cores do personagem
		{ luz = self:_luz(Vector3.new(-3.5, 7.5, 8.5), Color3.fromHex("FFF6EC"), 0, 15), brilho = 0.42, z = 4 },
		{ luz = self:_luz(Vector3.new(4.5, 3.5, 8), Color3.fromHex("E8F0FF"), 0, 13), brilho = 0.16, z = 4 },
	}
	self.acenderEm = nil :: number?
end

function Taverna:_construirPalco()
	-- Tapete da porta até o tablado
	self:_bloco(Vector3.new(5, 0.1, 17), Vector3.new(0, 0.06, 13), CORES.tecido, Enum.Material.Fabric)
	for _, lado in { -1, 1 } do
		self:_bloco(Vector3.new(0.35, 0.12, 17), Vector3.new(lado * 2.1, 0.07, 13), CORES.ouro, Enum.Material.Fabric)
	end
	-- Tablado redondo de blocos, em dois degraus
	for degrau, meia in { 4, 3 } do
		local topo = PALCO * degrau / 2
		local cor = if degrau == 1 then CORES.viga else CORES.movelClaro
		for _, t in { Vector2.new(meia * 2, meia), Vector2.new(meia, meia * 2), Vector2.new(meia * 1.6, meia * 1.6) } do
			self:_bloco(Vector3.new(t.X, topo, t.Y), Vector3.new(0, topo / 2 - (t.X - t.Y) * 0.0006, 0), cor, MADEIRA)
		end
	end
	for _, d in { Vector3.new(0, 0, 3.02), Vector3.new(0, 0, -3.02), Vector3.new(3.02, 0, 0), Vector3.new(-3.02, 0, 0) } do
		local deitado = d.X == 0
		self:_bloco(Vector3.new(if deitado then 3 else 0.12, 0.16, if deitado then 0.12 else 3), d + Vector3.new(0, PALCO - 0.12, 0), CORES.ouro)
	end
end

function Taverna:_construirParticulas()
	local rng: Random = self.rng
	for _ = 1, 16 do
		local parte = self:_bloco(Vector3.one * rng:NextNumber(0.06, 0.14), Vector3.zero, if rng:NextNumber() < 0.5 then CORES.cerveja else CORES.brasa, Enum.Material.Neon)
		table.insert(self.fagulhas, {
			parte = parte,
			x = rng:NextNumber(-14, 14),
			z = rng:NextNumber(-13, 6),
			fase = rng:NextNumber(),
			velocidade = rng:NextNumber(0.03, 0.08),
		})
	end
	for _ = 1, 18 do
		local parte = self:_bloco(Vector3.one * 0.3, Vector3.zero, CORES.ouro)
		parte.Transparency = 1
		parte.CastShadow = false
		table.insert(self.estouro, { parte = parte, inicio = -10, velocidade = Vector3.zero, tamanho = 0.3 })
	end
end

--------------------------------------------------------------------------------
-- PERSONAGEM
--------------------------------------------------------------------------------

function Taverna:colocarHeroi(personagem: Model): boolean
	if not self:copiarHeroi(personagem, CFrame.new(ORIGEM + Vector3.new(0, PALCO + 3, 0))) then
		return false
	end
	Aparencia.ApplyEquipment(self.heroi, {}) -- sem equipamento, para ver o visual que está escolhendo
	return true
end

-- Pulo com giro e um estouro de cubinhos, a cada peça trocada
function Taverna:comemorar(cor: Color3, altura: number)
	self.saltoEm = self.relogio
	local rng: Random = self.rng
	for i, cubo in self.estouro do
		local angulo = i / #self.estouro * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		cubo.inicio = self.relogio
		cubo.origem = ORIGEM + Vector3.new(math.cos(angulo) * 1.1, PALCO + altura + rng:NextNumber(-0.6, 0.6), math.sin(angulo) * 0.9)
		cubo.velocidade = Vector3.new(math.cos(angulo) * rng:NextNumber(3, 6), rng:NextNumber(3, 8), math.sin(angulo) * rng:NextNumber(3, 6))
		cubo.tamanho = rng:NextNumber(0.14, 0.34)
		cubo.parte.Color = cor:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.35))
	end
end

function Taverna:virarPara(desvio: number)
	-- Vai pelo caminho mais curto, mesmo depois de o jogador girar várias voltas
	local alvo = FRENTE_HEROI + desvio
	local volta = math.pi * 2
	self.giroAlvo = alvo + math.round((self.giro - alvo) / volta) * volta
end

function Taverna:girar(delta: number)
	self.giroAlvo += delta
end

function Taverna:prepararEntrada()
	self.giro = 0
	self.giroAlvo = 0
	self.acenderEm = nil
	for _, vela in self.velas do
		vela.fogo.acendeEm = nil
	end
end

-- Velas e luzes acendem em sequência, da porta para o fundo
function Taverna:acender()
	self.acenderEm = self.relogio
	for _, vela in self.velas do
		vela.fogo.acendeEm = self.relogio + (FRENTE - vela.z) / (FRENTE - FUNDO) * 1.3
	end
end

function Taverna:_animarHeroi(t: number, dt: number)
	if not self.heroiTorso then
		return
	end
	self.giro += (self.giroAlvo - self.giro) * (1 - math.exp(-dt * 7))
	local respiro = math.sin(t * 1.7)
	local salto = math.clamp((t - self.saltoEm) / 0.4, 0, 1)
	local arco = math.sin(salto * math.pi)
	self.heroiTorso.CFrame = self.heroiBase
		* CFrame.new(0, respiro * 0.025 + arco * 0.7, 0)
		* CFrame.Angles(0, self.giro, 0)
	self:girarJunta("Neck", respiro * 0.02, math.sin(t * 0.5) * 0.12, 0)
	self:girarJunta("Left Shoulder", arco * 0.3 - 0.08, 0, -0.08 - respiro * 0.02 - arco * 0.9)
	self:girarJunta("Right Shoulder", arco * 0.3 - 0.08, 0, 0.08 + respiro * 0.02 + arco * 0.9)
	self:girarJunta("Left Hip", 0.05 - arco * 0.2, 0, -0.04)
	self:girarJunta("Right Hip", arco * 0.75, 0, 0.04)
	self:dobrar("Left", 0.28 + respiro * 0.02 + arco * 0.5, 0.1 + arco * 0.6)
	self:dobrar("Right", 0.28 + respiro * 0.02 + arco * 0.5, arco * 1.1)
end

--------------------------------------------------------------------------------
-- ANIMAÇÃO
--------------------------------------------------------------------------------

function Taverna:atualizar(dt: number)
	-- Os lustres balançam; as chamas vão junto
	for _, lustre in self.lustres do
		local t = self.relogio
		local cf = lustre.eixo * CFrame.Angles(math.sin(t * 0.7 + lustre.fase) * 0.035, 0, math.sin(t * 0.9 + lustre.fase) * 0.03)
		for _, peca in lustre.pecas do
			peca.parte.CFrame = cf * peca.lugar
		end
		for _, chama in lustre.chamas do
			chama.fogo.posicao = cf * chama.lugar
		end
	end

	self:passarTempo(dt)
	local t: number = self.relogio

	for i, item in self.luzes do
		local passado = if self.acenderEm then t - self.acenderEm - (FRENTE - item.z) / (FRENTE - FUNDO) * 1.3 else 0
		item.luz.Brightness = item.brilho * math.clamp(passado / 0.6, 0, 1) * (1 + 0.05 * math.noise(t * 2, i * 5))
	end

	for _, f in self.fagulhas do
		local fase = (f.fase + t * f.velocidade) % 1
		local p = Vector3.new(f.x + math.sin(t * 0.6 + f.fase * 20), 0.5 + fase * 11, f.z)
		f.parte.CFrame = CFrame.new(ORIGEM + p) * CFrame.Angles(t + f.fase * 6, t * 0.7, 0)
	end

	for _, cubo in self.estouro do
		local passado = t - cubo.inicio
		local vivo = passado < 0.7
		cubo.parte.Transparency = if vivo then 0 else 1
		if vivo then
			local p = cubo.origem + cubo.velocidade * passado - Vector3.new(0, GRAVIDADE / 2 * passado * passado, 0)
			cubo.parte.Size = Vector3.one * cubo.tamanho * (1 - (passado / 0.7) ^ 3)
			cubo.parte.CFrame = CFrame.new(p) * CFrame.Angles(passado * 8, passado * 6, 0)
		end
	end

	local olhar = math.sin(t * 0.4) * 0.5
	for _, peca in self.taverneiro do
		peca.parte.CFrame = self.taverneiroBase * CFrame.Angles(0.06, olhar, 0) * peca.lugar
	end
	for _, braco in self.taverneiroBracos do
		local esfrega = if braco.lado == 1 then math.sin(t * 5) * 0.12 else 0
		braco.parte.CFrame = braco.ombro * CFrame.Angles(-1.15 + esfrega, 0, -braco.lado * 0.35) * CFrame.new(0, -0.8, 0)
	end
	self.gato.Size = Vector3.new(1.7, 0.8 + math.sin(t * 1.3) * 0.04, 1.1)

	self:_animarHeroi(t, dt)
	self:animarRosto(dt)
end

return Taverna
