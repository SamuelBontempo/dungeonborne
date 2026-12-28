--!strict
-- Cenário 3D do menu: a entrada da masmorra e a logo, tudo de blocos.
-- Só existe no cliente, longe do mapa, e some quando o jogo começa.

local TweenService = game:GetService("TweenService")

local Letras = require(script.Parent:WaitForChild("Letras")) :: any

local ORIGEM = Vector3.new(0, 2000, 0)
local CUBO = 0.42 -- tamanho de cada cubo da logo
local LOGO_CENTRO = Vector3.new(0, 16.4, 14)

local CORES = {
	pedra = { Color3.fromHex("4A4E63"), Color3.fromHex("565A70"), Color3.fromHex("3F4357"), Color3.fromHex("61657A") },
	chao = { Color3.fromHex("2E3A3A"), Color3.fromHex("293433"), Color3.fromHex("354341") },
	caminho = { Color3.fromHex("5F6272"), Color3.fromHex("535666"), Color3.fromHex("6A6D7D") },
	folha = { Color3.fromHex("1F3B3C"), Color3.fromHex("264647"), Color3.fromHex("1A3234") },
	tronco = Color3.fromHex("3A2A24"),
	ferro = Color3.fromHex("23242E"),
	osso = { Color3.fromHex("F3E9D6"), Color3.fromHex("E9DCC4"), Color3.fromHex("DCCDB2") },
	aco = Color3.fromHex("C9D3E6"),
	acoEscuro = Color3.fromHex("8F9BB5"),
	ouro = Color3.fromHex("E2A93B"),
	couro = Color3.fromHex("6B3F2A"),
	brasa = Color3.fromHex("FF7A24"),
	brasaApagada = Color3.fromHex("3A2018"),
	chamaClara = Color3.fromHex("FFAE42"),
	chamaEscura = Color3.fromHex("E2431B"),
	tecido = Color3.fromHex("8E2B2B"),
	contorno = Color3.fromHex("17131F"),
	lua = Color3.fromHex("DCE6FF"),
}

type CuboLogo = {
	parte: Part,
	base: CFrame,
	inicio: CFrame,
	atraso: number,
	x: number,
	saida: Vector3,
}
type Fogo = { cubos: { Part }, posicao: Vector3, escala: number, luz: PointLight, brilho: number }

local Cenario = {}
Cenario.__index = Cenario

local function sortear<T>(rng: Random, lista: { T }): T
	return lista[rng:NextInteger(1, #lista)]
end

function Cenario.novo()
	local self = setmetatable({}, Cenario) :: any
	self.rng = Random.new(12)
	self.pasta = Instance.new("Folder")
	self.pasta.Name = "CenarioDoMenu"
	self.fogos = {} :: { Fogo }
	self.logo = {} :: { CuboLogo }
	self.espada = {} :: { CuboLogo }
	self.brasas = {} :: { Part }
	self.fagulhas = {}
	self.grade = {} :: { Part }
	self.relogio = 0
	self.inicioLogo = nil :: number?
	self.saidaLogo = nil :: number?
	self:_construirChao()
	self:_construirFachada()
	self:_construirArredores()
	self:_construirLogo()
	self:_construirFagulhas()
	self.pasta.Parent = workspace
	return self
end

function Cenario:_bloco(tamanho: Vector3, posicao: Vector3, cor: Color3, material: Enum.Material?): Part
	local parte = Instance.new("Part")
	parte.Anchored = true
	parte.CanCollide = false
	parte.CanTouch = false
	parte.CanQuery = false
	parte.TopSurface = Enum.SurfaceType.Smooth
	parte.BottomSurface = Enum.SurfaceType.Smooth
	parte.Size = tamanho
	parte.Position = ORIGEM + posicao
	parte.Color = cor
	parte.Material = material or Enum.Material.SmoothPlastic
	parte.CastShadow = parte.Material ~= Enum.Material.Neon
	parte.Parent = self.pasta
	return parte
end

function Cenario:_luz(posicao: Vector3, cor: Color3, brilho: number, alcance: number, sombra: boolean?): PointLight
	local suporte = self:_bloco(Vector3.one * 0.2, posicao, cor)
	suporte.Transparency = 1
	suporte.CastShadow = false
	local luz = Instance.new("PointLight")
	luz.Color = cor
	luz.Brightness = brilho
	luz.Range = alcance
	luz.Shadows = sombra == true
	luz.Parent = suporte
	return luz
end

function Cenario:_fogo(posicao: Vector3, escala: number, brilho: number, alcance: number)
	local cubos = {}
	for _ = 1, 8 do
		table.insert(cubos, self:_bloco(Vector3.one, posicao, CORES.brasa, Enum.Material.Neon))
	end
	local luz = self:_luz(posicao + Vector3.new(0, escala, escala * 0.8), Color3.fromHex("FF9A4A"), brilho, alcance)
	table.insert(self.fogos, { cubos = cubos, posicao = ORIGEM + posicao, escala = escala, luz = luz, brilho = brilho })
end

--------------------------------------------------------------------------------
-- CONSTRUÇÃO
--------------------------------------------------------------------------------

function Cenario:_construirChao()
	local rng: Random = self.rng
	for x = -44, 44, 4 do
		for z = 2, 46, 4 do
			local caminho = math.abs(x) <= 4
			local altura = if caminho then rng:NextNumber(-0.12, 0.05) else rng:NextNumber(-0.5, 0.35)
			local cor = sortear(rng, if caminho then CORES.caminho else CORES.chao)
			self:_bloco(Vector3.new(3.94, 4, 3.94), Vector3.new(x, altura - 2, z), cor, Enum.Material.Slate)
		end
	end
	-- Junta escura entre as lajes
	self:_bloco(Vector3.new(96, 1, 60), Vector3.new(0, -1.4, 20), Color3.fromHex("171A20"))
end

function Cenario:_construirFachada()
	local rng: Random = self.rng

	-- Portão: 12 de largura e 16 de altura, com os cantos de cima em degraus
	local function noPortao(x: number, y: number): boolean
		if y > 16 then
			return false
		end
		local meia = if y > 14 then 3 elseif y > 12 then 4.5 else 6
		return math.abs(x) < meia
	end

	for fileira = 0, 12 do
		local y = fileira * 2 + 1
		local desvio = if fileira % 2 == 0 then 0 else 1.5
		for coluna = -9, 9 do
			local x = coluna * 3 + desvio
			if math.abs(x) <= 25.5 and not noPortao(x, y) and not (y > 22 and coluna % 2 == 0) then
				local recuo = rng:NextNumber(-0.25, 0.25)
				self:_bloco(Vector3.new(2.94, 1.94, 4), Vector3.new(x, y, recuo), sortear(rng, CORES.pedra), Enum.Material.Slate)
			end
		end
	end

	-- Fundo da parede (não deixa ver o céu pelas juntas)
	for _, lado in { -1, 1 } do
		self:_bloco(Vector3.new(21, 22, 1), Vector3.new(lado * 17, 11, -1.2), Color3.fromHex("1D1F2A"))
	end
	self:_bloco(Vector3.new(14, 6, 1), Vector3.new(0, 19.4, -1.2), Color3.fromHex("1D1F2A"))

	-- Moldura do portão
	for _, lado in { -1, 1 } do
		for y = 0, 5 do
			local largura = if y % 2 == 0 then 2.4 else 1.9
			self:_bloco(Vector3.new(largura, 1.95, 5.4), Vector3.new(lado * 7, y * 2 + 1, 0), CORES.pedra[4], Enum.Material.Slate)
		end
		self:_bloco(Vector3.new(2.6, 2, 5.4), Vector3.new(lado * 5.6, 13, 0), CORES.pedra[4], Enum.Material.Slate)
		self:_bloco(Vector3.new(2.6, 2, 5.4), Vector3.new(lado * 4, 15, 0), CORES.pedra[4], Enum.Material.Slate)
	end
	self:_bloco(Vector3.new(6, 2.2, 5.6), Vector3.new(0, 17, 0), CORES.pedra[4], Enum.Material.Slate)

	-- Torres
	for _, lado in { -1, 1 } do
		for y = 0, 14 do
			local cor = sortear(rng, CORES.pedra)
			local folga = rng:NextNumber(-0.2, 0.2)
			self:_bloco(Vector3.new(7 + folga, 1.95, 9 + folga), Vector3.new(lado * 24.6, y * 2 + 1, 2), cor, Enum.Material.Slate)
		end
		for _, dx in { -2.3, 2.3 } do
			self:_bloco(Vector3.new(2.4, 2.4, 2.4), Vector3.new(lado * 24.6 + dx, 31, 5), CORES.pedra[2], Enum.Material.Slate)
		end
		-- Estandarte
		self:_bloco(Vector3.new(4.4, 0.5, 0.6), Vector3.new(lado * 24.6, 21, 7), CORES.couro)
		self:_bloco(Vector3.new(3.6, 9, 0.3), Vector3.new(lado * 24.6, 16.4, 6.9), CORES.tecido, Enum.Material.Fabric)
		for _, dx in { -1.2, 1.2 } do
			self:_bloco(Vector3.new(1.2, 1.4, 0.3), Vector3.new(lado * 24.6 + dx, 11.2, 6.9), CORES.tecido, Enum.Material.Fabric)
		end
		for _, p in { Vector2.new(0, 1.1), Vector2.new(0, -1.1), Vector2.new(1.1, 0), Vector2.new(-1.1, 0) } do
			self:_bloco(Vector3.new(1, 1, 0.2), Vector3.new(lado * 24.6 + p.X, 17 + p.Y, 7.1), CORES.ouro)
		end
	end

	-- Túnel que desce para a masmorra
	for passo = 0, 8 do
		local z = -4 - passo * 3
		for _, lado in { -1, 1 } do
			for y = 0, 3 do
				self:_bloco(Vector3.new(2, 3.9, 2.9), Vector3.new(lado * (7 + rng:NextNumber(-0.2, 0.2)), y * 4 + 2, z), sortear(rng, CORES.pedra), Enum.Material.Slate)
			end
		end
		self:_bloco(Vector3.new(14, 1, 2.95), Vector3.new(0, 16.5, z), CORES.pedra[3], Enum.Material.Slate)
		self:_bloco(Vector3.new(14, 2, 2.95), Vector3.new(0, -1, z), sortear(rng, CORES.caminho), Enum.Material.Slate)
	end
	self:_bloco(Vector3.new(16, 18, 1), Vector3.new(0, 8, -31), Color3.fromHex("FF6A1C"), Enum.Material.Neon)
	self:_luz(Vector3.new(0, 7, -22), Color3.fromHex("FF7B2E"), 1.6, 30)
	self:_luz(Vector3.new(0, 6, -6), Color3.fromHex("FF8A3C"), 1.1, 24, true)

	-- Grade de ferro, que sobe quando o jogador aperta PLAY
	for x = -5, 5, 2 do
		table.insert(self.grade, self:_bloco(Vector3.new(0.55, 15.6, 0.55), Vector3.new(x, 7.9, -3), CORES.ferro, Enum.Material.Metal))
	end
	for y = 2.5, 14, 2.8 do
		table.insert(self.grade, self:_bloco(Vector3.new(12, 0.5, 0.45), Vector3.new(0, y, -3), CORES.ferro, Enum.Material.Metal))
	end

	-- Fogo: tochas na parede e braseiros no caminho
	for _, lado in { -1, 1 } do
		self:_bloco(Vector3.new(0.7, 2.6, 0.7), Vector3.new(lado * 11, 8.2, 3.2), CORES.couro)
		self:_bloco(Vector3.new(1.3, 0.6, 1.3), Vector3.new(lado * 11, 9.6, 3.2), CORES.ferro)
		self:_fogo(Vector3.new(lado * 11, 10.2, 3.2), 1.1, 0.9, 18)

		self:_bloco(Vector3.new(3, 1, 3), Vector3.new(lado * 9.5, 0.5, 16), CORES.pedra[4], Enum.Material.Slate)
		self:_bloco(Vector3.new(1.6, 2, 1.6), Vector3.new(lado * 9.5, 2, 16), CORES.pedra[2], Enum.Material.Slate)
		self:_bloco(Vector3.new(2.8, 0.8, 2.8), Vector3.new(lado * 9.5, 3.4, 16), CORES.ferro, Enum.Material.Metal)
		self:_fogo(Vector3.new(lado * 9.5, 4, 16), 1.6, 0.9, 20)
	end
end

function Cenario:_construirArredores()
	local rng: Random = self.rng

	local function pinheiro(x: number, z: number, escala: number)
		self:_bloco(Vector3.new(1.4, 4, 1.4) * escala, Vector3.new(x, 2 * escala, z), CORES.tronco)
		for camada = 0, 3 do
			local largura = (7 - camada * 1.7) * escala
			self:_bloco(
				Vector3.new(largura, 2.6 * escala, largura),
				Vector3.new(x + rng:NextNumber(-0.2, 0.2), (4.6 + camada * 2.5) * escala, z),
				sortear(rng, CORES.folha)
			)
		end
	end
	for _, lado in { -1, 1 } do
		pinheiro(lado * 33, 14, 1.25)
		pinheiro(lado * 25, 23, 0.8)
		pinheiro(lado * 38, 5, 1.05)
		pinheiro(lado * 45, 10, 1.3)
		pinheiro(lado * 56, 2, 1.2)
		-- Muro baixo que continua para os lados
		for coluna = 0, 11 do
			local altura = 7 + (coluna * 5) % 3
			self:_bloco(Vector3.new(3.9, altura, 3), Vector3.new(lado * (31 + coluna * 4), altura / 2, -2), sortear(rng, CORES.pedra), Enum.Material.Slate)
		end
	end

	for _, p in { Vector3.new(-14, 0, 22), Vector3.new(-18, 0, 15), Vector3.new(15, 0, 21), Vector3.new(19, 0, 13) } do
		local cor = sortear(rng, CORES.pedra)
		self:_bloco(Vector3.new(2, 2.6, 0.7), p + Vector3.new(0, 1.3, 0), cor, Enum.Material.Slate)
		self:_bloco(Vector3.new(1.2, 0.6, 0.7), p + Vector3.new(0, 2.9, 0), cor, Enum.Material.Slate)
	end

	-- Lua quadrada
	self:_bloco(Vector3.new(11, 11, 1), Vector3.new(-151, 78, -150), CORES.lua, Enum.Material.Neon)
end

function Cenario:_novoCubo(lista: { CuboLogo }, parte: Part, x: number, inicio: CFrame, atraso: number)
	local rng: Random = self.rng
	parte.CastShadow = false
	table.insert(lista, {
		parte = parte,
		base = parte.CFrame,
		inicio = inicio,
		atraso = atraso,
		x = x,
		saida = Vector3.new(rng:NextNumber(-10, 10), rng:NextNumber(2, 16), rng:NextNumber(2, 14)),
	})
	parte.CFrame = inicio
end

function Cenario:_construirLogo()
	local rng: Random = self.rng
	local cubos, largura = Letras.montar(Letras.LOGO)
	local altura = 12

	local function lugar(coluna: number, linha: number, z: number): Vector3
		return LOGO_CENTRO + Vector3.new((coluna + 0.5 - largura / 2) * CUBO, (altura / 2 - linha - 0.5) * CUBO, z)
	end

	for _, cubo in cubos do
		-- As fileiras de baixo ficam mais escuras, como pedra gasta
		local cor = sortear(rng, CORES.osso):Lerp(Color3.fromHex("9C8468"), (cubo.linha / 11) ^ 2 * 0.55)
		local z = rng:NextNumber(-0.05, 0.08)
		local parte = self:_bloco(Vector3.new(CUBO * 0.96, CUBO * 0.96, CUBO * 1.6), lugar(cubo.coluna, cubo.linha, z), cor)
		local queda = CFrame.new(rng:NextNumber(-3, 3), rng:NextNumber(12, 20), rng:NextNumber(-4, 6))
			* CFrame.Angles(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), rng:NextNumber(-3, 3))
		self:_novoCubo(self.logo, parte, cubo.coluna / largura, parte.CFrame * queda, cubo.coluna / largura * 0.8 + rng:NextNumber(0, 0.25))
	end

	-- Contorno escuro atrás das letras: uma barra por trecho de cada fileira
	local cheio: { [number]: { [number]: boolean } } = {}
	for _, cubo in cubos do
		for linha = cubo.linha - 1, cubo.linha + 1 do
			cheio[linha] = cheio[linha] or {}
			for coluna = cubo.coluna - 1, cubo.coluna + 1 do
				cheio[linha][coluna] = true
			end
		end
	end
	for linha, colunas in cheio do
		local inicio: number? = nil
		for coluna = -1, largura + 1 do
			if colunas[coluna] and not inicio then
				inicio = coluna
			elseif inicio and not colunas[coluna] then
				local meio = (lugar(inicio, linha, -0.5) + lugar(coluna - 1, linha, -0.5)) / 2
				local parte = self:_bloco(Vector3.new((coluna - inicio) * CUBO, CUBO, 0.5), meio, CORES.contorno)
				self:_novoCubo(self.logo, parte, -1, parte.CFrame * CFrame.new(0, 14, 0), rng:NextNumber(0.5, 1.1))
				inicio = nil
			end
		end
	end

	-- Brasa dentro dos dois "O"
	local coluna = 0
	for _, nome in Letras.LOGO do
		local _, larguraLetra = Letras.montar({ nome })
		if nome == "O" then
			local parte = self:_bloco(Vector3.new(CUBO * 1.9, CUBO * 3.9, CUBO), lugar(coluna + 2.5, 3.5, -0.2), CORES.brasaApagada)
			self:_novoCubo(self.logo, parte, coluna / largura, parte.CFrame * CFrame.new(0, 16, 0), 1)
			table.insert(self.brasas, parte)
		end
		coluna += larguraLetra + 1
	end

	-- Espada que sublinha o nome, entre o D e o E
	local function peca(c1: number, c2: number, l1: number, l2: number, fundo: number, cor: Color3, material: Enum.Material?)
		local meio = (lugar(c1, l1, 0) + lugar(c2, l2, 0)) / 2
		local tamanho = Vector3.new((c2 - c1 + 1) * CUBO, (l2 - l1 + 1) * CUBO, CUBO * fundo)
		local parte = self:_bloco(tamanho, meio, cor, material)
		self:_novoCubo(self.espada, parte, c1 / largura, parte.CFrame * CFrame.new(-62, 0, 0), 0)
	end
	peca(8, 9, 9, 10, 2.6, CORES.ouro)
	peca(10, 14, 9.25, 9.75, 1.8, CORES.couro)
	peca(15, 16, 8.4, 10.6, 3, CORES.ouro)
	peca(17, 74, 9, 9, 1.4, CORES.aco)
	peca(17, 72, 10, 10, 1.4, CORES.acoEscuro)
	peca(75, 76, 9.25, 9.5, 1.2, CORES.aco)

	self:_luz(LOGO_CENTRO + Vector3.new(-9, 3, 11), Color3.fromHex("FFF1DC"), 0.28, 24)
	self:_luz(LOGO_CENTRO + Vector3.new(9, 3, 11), Color3.fromHex("FFF1DC"), 0.28, 24)
	self.luzBrasa = self:_luz(LOGO_CENTRO + Vector3.new(1, 0, 2.5), CORES.brasa, 0, 12)
end

function Cenario:_construirFagulhas()
	local rng: Random = self.rng
	for _ = 1, 34 do
		local tamanho = rng:NextNumber(0.1, 0.26)
		local parte = self:_bloco(Vector3.one * tamanho, Vector3.zero, if rng:NextNumber() < 0.4 then CORES.chamaClara else CORES.brasa, Enum.Material.Neon)
		table.insert(self.fagulhas, {
			parte = parte,
			x = rng:NextNumber(-22, 22),
			z = rng:NextNumber(3, 34),
			fase = rng:NextNumber(),
			velocidade = rng:NextNumber(0.05, 0.12),
			balanco = rng:NextNumber(0.5, 1.6),
		})
	end
end

--------------------------------------------------------------------------------
-- HERÓI: uma cópia do personagem do jogador, de costas, olhando o portão
--------------------------------------------------------------------------------

function Cenario:colocarHeroi(personagem: Model)
	local arquivavel = personagem.Archivable
	personagem.Archivable = true
	local copia = personagem:Clone()
	personagem.Archivable = arquivavel
	if not copia then
		return
	end

	local torso = copia:FindFirstChild("Torso") :: BasePart?
	if not torso then
		copia:Destroy()
		return
	end
	for _, item in copia:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Humanoid") or item:IsA("ForceField") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = item == torso
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
			item.Massless = true
		end
	end
	copia.Name = "Heroi"
	copia.Parent = self.pasta

	-- O pé fica 3 abaixo do centro do Torso no R6
	self.heroiBase = CFrame.new(ORIGEM + Vector3.new(0, 3, 13))
	self.heroiTorso = torso
	self.heroiJuntas = {}
	for _, nome in { "Neck", "Left Shoulder", "Right Shoulder", "Left Hip", "Right Hip" } do
		local junta = torso:FindFirstChild(nome)
		if junta and junta:IsA("Motor6D") then
			junta.Transform = CFrame.identity
			self.heroiJuntas[nome] = { junta = junta, c0 = junta.C0 }
		end
	end

	-- Espada fincada no chão, sob a mão direita
	local x, z = 2.25, 12.8
	self:_bloco(Vector3.new(0.5, 2, 0.16), Vector3.new(x, 0.7, z), CORES.aco, Enum.Material.Metal)
	self:_bloco(Vector3.new(1.5, 0.3, 0.4), Vector3.new(x, 1.75, z), CORES.ouro)
	self:_bloco(Vector3.new(0.28, 0.8, 0.28), Vector3.new(x, 2.2, z), CORES.couro)
	self:_luz(Vector3.new(0, 6, 18), Color3.fromHex("9DB4FF"), 0.35, 12)
end

function Cenario:_animarHeroi(t: number)
	if not self.heroiTorso then
		return
	end
	local respiro = math.sin(t * 1.7)
	self.heroiTorso.CFrame = self.heroiBase * CFrame.new(0, respiro * 0.025, 0)

	-- Gira a junta em eixos do Torso, qualquer que seja a orientação do C0
	local function girar(nome: string, rx: number, ry: number, rz: number)
		local dados = self.heroiJuntas[nome]
		if dados then
			local c0: CFrame = dados.c0
			dados.junta.C0 = CFrame.new(c0.Position) * CFrame.Angles(rx, ry, rz) * c0.Rotation
		end
	end
	girar("Neck", 0.1 + respiro * 0.015, math.sin(t * 0.45) * 0.22, 0)
	girar("Left Shoulder", 0, 0, -0.07 - respiro * 0.015)
	girar("Right Shoulder", 0.05, 0, 0.42 + respiro * 0.012)
	girar("Left Hip", 0, 0, -0.05)
	girar("Right Hip", 0, 0, 0.05)
end

--------------------------------------------------------------------------------
-- ANIMAÇÃO
--------------------------------------------------------------------------------

function Cenario:montarLogo()
	self.inicioLogo = self.relogio
end

function Cenario:abrirPortao(duracao: number)
	self.saidaLogo = self.relogio
	for _, lista in { self.logo, self.espada } do
		for _, cubo in lista do
			cubo.base = cubo.parte.CFrame
		end
	end
	local info = TweenInfo.new(duracao, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, parte in self.grade do
		TweenService:Create(parte, info, { CFrame = parte.CFrame + Vector3.new(0, 16, 0) }):Play()
	end
end

function Cenario:_animarLogo(t: number)
	if not self.inicioLogo then
		return
	end
	local partes: { BasePart }, destinos: { CFrame } = {}, {}

	if self.saidaLogo then
		-- Cubos se soltam e voam por cima da câmera
		local passado = t - self.saidaLogo
		local a = passado * passado * 2.4
		for _, lista in { self.logo, self.espada } do
			for _, cubo in lista do
				local s = cubo.saida
				table.insert(partes, cubo.parte)
				table.insert(destinos, (cubo.base + s * a) * CFrame.Angles(s.Y * a * 0.1, s.X * a * 0.1, 0))
			end
		end
		self.luzBrasa.Brightness = 0
		workspace:BulkMoveTo(partes, destinos, Enum.BulkMoveMode.FireCFrameChanged)
		return
	end

	local passado = t - self.inicioLogo
	if passado < 2.1 then
		for _, cubo in self.logo do
			local a = math.clamp((passado - cubo.atraso) / 0.75, 0, 1)
			table.insert(partes, cubo.parte)
			table.insert(destinos, cubo.inicio:Lerp(cubo.base, TweenService:GetValue(a, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)))
		end
	else
		-- De tempos em tempos uma onda empurra os cubos para a frente
		local onda = ((passado - 3.5) % 6) / 1.3 * 1.4 - 0.2
		for _, cubo in self.logo do
			local forca = if passado > 3.5 then math.max(0, 1 - math.abs(cubo.x - onda) / 0.09) else 0
			table.insert(partes, cubo.parte)
			table.insert(destinos, cubo.base + Vector3.new(0, 0, forca * CUBO * 1.3))
		end
	end

	local aEspada = TweenService:GetValue(math.clamp((passado - 1.35) / 0.6, 0, 1), Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	for _, cubo in self.espada do
		table.insert(partes, cubo.parte)
		table.insert(destinos, cubo.inicio:Lerp(cubo.base, aEspada))
	end
	workspace:BulkMoveTo(partes, destinos, Enum.BulkMoveMode.FireCFrameChanged)

	-- A brasa acende quando a espada chega
	local aceso = math.clamp((passado - 1.8) / 0.5, 0, 1)
	local pulso = 0.85 + 0.15 * math.sin(t * 3.1) * math.sin(t * 1.3)
	for _, parte in self.brasas do
		parte.Material = if aceso > 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		parte.Color = CORES.brasaApagada:Lerp(CORES.brasa, aceso * pulso)
	end
	self.luzBrasa.Brightness = aceso * pulso * 0.6
end

function Cenario:atualizar(dt: number)
	self.relogio += dt
	local t: number = self.relogio

	for indice, fogo in self.fogos do
		for i, parte in fogo.cubos do
			local fase = (t * 0.8 + i / 8 + indice * 0.21) % 1
			local e = fogo.escala
			local giro = i * 2.4 + indice
			local raio = 0.45 * e * (1 - fase)
			parte.Size = Vector3.one * math.max(0.05, (1 - fase) * 0.95 * e)
			parte.CFrame = CFrame.new(fogo.posicao + Vector3.new(math.cos(giro) * raio, fase * 2.6 * e, math.sin(giro) * raio))
			parte.Color = CORES.chamaClara:Lerp(CORES.chamaEscura, fase)
		end
		fogo.luz.Brightness = fogo.brilho * (0.88 + 0.12 * math.noise(t * 3, indice * 7) * 2)
	end

	local partes: { BasePart }, destinos: { CFrame } = {}, {}
	for _, f in self.fagulhas do
		local fase = (f.fase + t * f.velocidade) % 1
		local p = Vector3.new(f.x + math.sin(t * 0.8 + f.fase * 20) * f.balanco, fase * 26, f.z)
		table.insert(partes, f.parte)
		table.insert(destinos, CFrame.new(ORIGEM + p) * CFrame.Angles(t + f.fase * 6, t * 0.7, 0))
	end
	workspace:BulkMoveTo(partes, destinos, Enum.BulkMoveMode.FireCFrameChanged)

	self:_animarHeroi(t)
	self:_animarLogo(t)
end

-- Ponto do cenário em coordenadas do mundo
function Cenario:ponto(p: Vector3): Vector3
	return ORIGEM + p
end

function Cenario:destruir()
	self.pasta:Destroy()
end

return Cenario
