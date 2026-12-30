--!nonstrict
-- Gestos: o que cada morador faz com o corpo (martelar, varrer, beber...) e as coisas que carrega.
-- Um gesto recebe a pose do momento (mesmos campos do Esqueleto), o tempo em segundos e a mesa "c", onde pede:
--   c.maos[1] ou c.maos[-1] = ponto a que a mão direita ou esquerda precisa chegar
--   c.segura = de 0 a 1, quanto as mãos obedecem a c.maos (sem isso, 1)
--   c.itens.Nome = CFrame de um item solto (os outros seguem a mão sozinhos)
--   c.faiscas = { lugar, idade em segundos }; c.livre = false: não vira a cabeça para quem chega perto
--   c.dura = quanto dura a parada, para o gesto que precisa acabar na hora de sair
--   c.itens.Carga = a coisa que ele está mudando de lugar; c.onde = lugar dela no mapa; c.preso = 0: está lá, parada
--   c.senta = altura do assento, medida do chão; c.pulo = studs acima do chão
-- Tudo no espaço do personagem: chão em Y -3, frente em -Z, direita em +X. Gesto novo = uma função em FAZER.

local rad, sin, cos, abs, max, min, pi = math.rad, math.sin, math.cos, math.abs, math.max, math.min, math.pi

local Gestos = {}

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function suave(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- 1 entre a e b, com subida e descida de "r" segundos
local function janela(x, a, b, r)
	return suave(a, a + r, x) * (1 - suave(b - r, b, x))
end

-- Sorteio que sai sempre igual para o mesmo número
local function sorte(n)
	return (sin(n * 127.1 + 3.7) * 43758.5453) % 1
end

-- Ponto medido a partir do chão
local function P(x, y, z)
	return Vector3.new(x, y - 3, z)
end

-- Ferramenta na mão: +Y vai para "ponta" e -Z para "fio"
local function empunhar(mao, ponta, fio)
	local y = ponta.Unit
	local z = -(fio - y * fio:Dot(y)).Unit
	return CFrame.fromMatrix(mao, y:Cross(z), y, z)
end

local function por(p, mudancas)
	for campo, valor in mudancas do
		p[campo] = valor
	end
end

--------------------------------------------------------------------------------
-- ITENS
-- "mao": "D" ou "E" segue o antebraço; "pendeD" ou "pendeE" fica em pé na mão; nil = solto (o gesto diz onde).
-- Peças { tamanho, lugar, cor, material, giro }, com a mão na origem.
--------------------------------------------------------------------------------

local CABO, ACO = "7A5232", "9AA0A8"
local MAD, LISO, PANO, NEON = "Wood", "SmoothPlastic", "Fabric", "Neon"

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

Gestos.ITENS = {
	Martelo = { pecas = {
		{ v(0.17, 1.5, 0.17), v(0, 0.42, 0), CABO, MAD },
		{ v(0.42, 0.42, 0.95), v(0, 1.08, 0), "4A4D56", LISO },
		{ v(0.5, 0.5, 0.2), v(0, 1.08, -0.42), "6B6F79", LISO },
		{ v(0.21, 0.1, 0.21), v(0, 1.31, 0), "2F3138", LISO },
	} },
	-- Espada em brasa presa na tenaz: o meio da lâmina é o que está mais quente
	EspadaBrasa = { pecas = {
		{ v(0.1, 0.95, 0.1), v(-0.08, 0.2, 0), "3A3C45", LISO, 4 },
		{ v(0.1, 0.95, 0.1), v(0.08, 0.2, 0), "44464F", LISO, -4 },
		{ v(0.26, 0.16, 0.16), v(0, 0.42, 0), "2F3138", LISO },
		{ v(0.17, 0.5, 0.1), v(0, 0.8, 0), "5C5550", LISO },
		{ v(0.4, 0.55, 0.12), v(0, 1.28, 0), "A8432A", LISO },
		{ v(0.42, 1.0, 0.13), v(0, 2.03, 0), "FF8A3A", NEON, nil, "Quente" },
		{ v(0.4, 0.6, 0.12), v(0, 2.8, 0), "D85A28", LISO },
		{ v(0.285, 0.285, 0.11), v(0, 3.08, 0), "9C4630", LISO, 45 },
	} },
	Moeda = { pecas = {
		{ v(0.24, 0.24, 0.07), v(0, 0, 0), "E2B33C", LISO },
		{ v(0.32, 0.13, 0.065), v(0, 0, 0), "C9972A", LISO },
	} },
	Caneca = { mao = "pendeD", pecas = {
		{ v(0.42, 0.5, 0.42), v(-0.22, 0.05, -0.1), "8A5A30", MAD },
		{ v(0.46, 0.08, 0.46), v(-0.22, -0.1, -0.1), "4A4D56", LISO },
		{ v(0.34, 0.1, 0.34), v(-0.22, 0.29, -0.1), "F2E7C8", LISO },
	} },
	CanecaLimpa = { pecas = {
		{ v(0.44, 0.54, 0.44), v(0, 0, 0), "8A5A30", MAD },
		{ v(0.48, 0.08, 0.48), v(0, -0.14, 0), "4A4D56", LISO },
		{ v(0.48, 0.08, 0.48), v(0, 0.16, 0), "4A4D56", LISO },
		{ v(0.1, 0.32, 0.14), v(0.3, 0, 0), "6B4427", MAD },
	} },
	Trapo = { mao = "D", pecas = {
		{ v(0.7, 0.14, 0.62), v(0, -0.32, 0), "E6DCC2", PANO },
		{ v(0.5, 0.5, 0.1), v(0.1, -0.5, 0.26), "D8CCAE", PANO, 8 },
	} },
	Maca = { pecas = {
		{ v(0.36, 0.34, 0.36), v(0, 0, 0), "C23B2E", LISO },
		{ v(0.07, 0.16, 0.07), v(0, 0.22, 0), "4F3A22", LISO },
		{ v(0.2, 0.04, 0.1), v(0.1, 0.24, 0), "6E9A3E", LISO },
	} },
	Pao = { mao = "pendeE", pecas = {
		{ v(0.42, 0.36, 1.1), v(0, 0.24, -0.2), "C98F4A", LISO },
		{ v(0.44, 0.06, 0.12), v(0, 0.41, -0.45), "E8C98C", LISO },
		{ v(0.44, 0.06, 0.12), v(0, 0.41, -0.15), "E8C98C", LISO },
	} },
	Lanca = { pecas = {
		{ v(0.17, 6.6, 0.17), v(0, 0.35, 0), "5E4029", MAD },
		{ v(0.3, 0.7, 0.1), v(0, 3.95, 0), ACO, LISO },
		{ v(0.212, 0.212, 0.09), v(0, 4.3, 0), ACO, LISO, 45 },
		{ v(0.27, 0.22, 0.27), v(0, 3.6, 0), "B98B36", LISO },
		{ v(0.06, 0.55, 0.62), v(0, 3.2, 0.36), "3E6FB0", PANO },
	} },
	Vassoura = { pecas = {
		{ v(0.14, 4.4, 0.14), v(0, -0.6, 0), "8A6440", MAD },
		{ v(0.42, 0.24, 0.3), v(0, -2.8, 0), "5A3A26", PANO },
		{ v(0.95, 0.7, 0.36), v(0, -3.2, 0), "D1B15E", "Grass" },
	} },
	Enxada = { pecas = {
		{ v(0.15, 4.2, 0.15), v(0, 0.75, 0), "8A6440", MAD },
		{ v(0.22, 0.24, 0.3), v(0, 2.85, 0), "4A4D56", LISO },
		{ v(0.62, 0.1, 0.75), v(0, 2.88, -0.45), "7C818A", LISO },
	} },
	Forcado = { pecas = {
		{ v(0.15, 4.3, 0.15), v(0, 0.35, 0), "8A6440", MAD },
		{ v(0.72, 0.13, 0.13), v(0, 2.5, 0), "4A4D56", LISO },
		{ v(0.09, 0.85, 0.09), v(-0.31, 2.95, 0), "7C818A", LISO },
		{ v(0.09, 0.85, 0.09), v(0, 2.95, 0), "7C818A", LISO },
		{ v(0.09, 0.85, 0.09), v(0.31, 2.95, 0), "7C818A", LISO },
	} },
	Feno = { pecas = {
		{ v(1.15, 0.7, 0.75), v(0, 0, 0), "D1B15E", "Grass" },
		{ v(0.8, 0.95, 0.6), v(0.1, 0.05, 0.08), "C4A24E", "Grass", 24 },
	} },
	-- Igual aos sacos do mapa (saco, em mapa/base.py)
	Saco = { pecas = {
		{ v(1.7, 1.5, 1.3), v(0, 0, 0), "B59A6A", PANO },
		{ v(1.3, 0.45, 1.0), v(0, 0.975, 0), "BDA373", PANO },
		{ v(0.6, 0.3, 0.5), v(0, 1.35, 0), "7A5232", PANO },
		{ v(0.9, 0.3, 0.7), v(0, 1.6, 0), "B59A6A", PANO },
	} },
	Balde = { pecas = {
		{ v(0.06, 0.42, 0.06), v(-0.36, -0.2, 0), "4A4D56", LISO },
		{ v(0.06, 0.42, 0.06), v(0.36, -0.2, 0), "4A4D56", LISO },
		{ v(0.8, 0.07, 0.09), v(0, 0, 0), "4A4D56", LISO },
		{ v(0.84, 0.74, 0.84), v(0, -0.75, 0), "8A6440", MAD },
		{ v(0.9, 0.1, 0.9), v(0, -0.94, 0), "4A4D56", LISO },
		{ v(0.9, 0.1, 0.9), v(0, -0.5, 0), "4A4D56", LISO },
		{ v(0.68, 0.06, 0.68), v(0, -0.375, 0), "3E8CAE", LISO },
	} },
	Cesta = { pecas = {
		{ v(0.1, 0.62, 0.12), v(-0.5, -0.28, 0), "9A7340", MAD },
		{ v(0.1, 0.62, 0.12), v(0.5, -0.28, 0), "9A7340", MAD },
		{ v(1.1, 0.1, 0.12), v(0, 0, 0), "9A7340", MAD },
		{ v(1.14, 0.6, 0.84), v(0, -0.84, 0), "B5894C", MAD },
		{ v(1.22, 0.12, 0.92), v(0, -0.58, 0), "8E6838", MAD },
		{ v(0.36, 0.34, 0.36), v(-0.28, -0.5, 0.12), "C23B2E", LISO },
		{ v(0.34, 0.34, 0.34), v(0.08, -0.5, -0.16), "D9862E", LISO },
		{ v(0.3, 0.3, 0.62), v(0.36, -0.46, 0.02), "C98F4A", LISO },
	} },
	Bengala = { pecas = {
		{ v(0.15, 2.7, 0.15), v(0, -1.2, 0), "5E4029", MAD },
		{ v(0.18, 0.18, 0.6), v(0, 0.16, 0.1), "5E4029", MAD },
	} },
}

--------------------------------------------------------------------------------
-- GESTOS
--------------------------------------------------------------------------------

local FAZER = {}
Gestos.FAZER = FAZER

-- Ferreiro: sete marteladas na espada em brasa, depois ergue a lâmina, olha o fio e a vira do outro lado
local BATIDA, BATIDAS, OLHAR = 1.12, 7, 3.2
local CAI = 0.74 -- fração da batida em que o martelo encosta
local SOBRE = P(0.02, 2.44, -1.9) -- onde o martelo bate: em cima da lâmina, na bigorna
local LAMINA = v(0.8, 0, -0.6).Unit

function FAZER.martelar(p, t, c)
	local volta = BATIDA * BATIDAS + OLHAR
	local u = t % volta
	local lado = math.floor(t / volta) % 2 -- qual face está para cima
	local olha = janela(u, BATIDA * BATIDAS - 0.25, volta, 0.7)
	local n = min(math.floor(u / BATIDA), BATIDAS - 1)
	local k = if u < BATIDA * BATIDAS then u / BATIDA - n else 1
	-- Sobe devagar, segura um instante no alto e cai de uma vez
	local alto = suave(0, 0.5, k)
	if k > 0.58 then
		alto = 1 - math.clamp((k - 0.58) / (CAI - 0.58), 0, 1) ^ 2.2
	end
	if k > CAI then
		alto = 0.07 * sin(pi * math.clamp((k - CAI) / 0.16, 0, 1)) -- o ferro devolve o martelo
	end
	local peso = 1 - alto

	por(p, {
		crouch = 0.05 + 0.04 * peso, legXR = -15, legXL = 14, legZR = 7, legZL = 7,
		pitch = lerp(-2, -7, peso), yaw = lerp(-8, 2, peso),
		chestX = lerp(3, -11, peso) + olha * 9, chestY = lerp(-15, 9, peso) * (1 - olha), chestZ = lerp(4, -3, peso) * (1 - olha),
		cotR = lerp(34, 12, peso), cotL = 26,
	})
	p.headX = -19 - (p.pitch + p.chestX) * 0.7 + olha * 13
	p.headY = -(p.yaw + p.chestY) * 0.9
	p.headZ = olha * 7

	-- A lâmina corre um pouco pela bigorna entre uma batida e outra
	local corre = (sorte(n) - 0.5) * 0.7
	local antes = (sorte(max(n - 1, 0)) - 0.5) * 0.7
	corre = lerp(antes, corre, suave(0.05, 0.45, k))
	local cabo = SOBRE - LAMINA * (2.0 + corre) + v(0, -0.02, 0)
	local deitada = empunhar(cabo, LAMINA, v(0, -1, 0)) * CFrame.Angles(0, pi * lado, 0)
	local erguida = empunhar(P(-0.75, 3.05, -1.0), v(0.42, 0.62, -0.66), v(0, 1, 0.2))
		* CFrame.Angles(0, pi * lado + pi * suave(0.35, 0.72, (u - BATIDA * BATIDAS) / OLHAR), 0)
	if olha > 0 and u < BATIDA * BATIDAS + OLHAR * 0.5 then
		c.itens.EspadaBrasa = deitada:Lerp(erguida, olha)
	elseif olha > 0 then
		c.itens.EspadaBrasa = (deitada * CFrame.Angles(0, pi, 0)):Lerp(erguida, olha)
	else
		c.itens.EspadaBrasa = deitada
	end
	c.maos[-1] = c.itens.EspadaBrasa.Position

	local bate = empunhar(SOBRE + v(0.62, 0.5, 0.74), v(-0.62, -0.05, -0.74), v(0, -1, 0))
	local ergue = empunhar(P(1.45, 4.35, -0.35), v(-0.1, 0.9, 0.42), v(-0.1, 0.4, -0.9))
	local descansa = empunhar(P(1.35, 2.25, -0.55), v(-0.15, -0.72, -0.62), v(0, -0.7, 0.7))
	local martelo = bate:Lerp(ergue, alto) + v(0.16, 0, -0.3) * sin(pi * alto)
	c.itens.Martelo = martelo:Lerp(descansa, olha)
	c.maos[1] = c.itens.Martelo.Position

	local idade = (k - CAI) * BATIDA
	if u >= BATIDA * BATIDAS then
		idade = u - BATIDA * (BATIDAS - 1 + CAI)
	elseif idade < 0 then
		idade += BATIDA
		idade = if n == 0 then 9 else idade
	end
	c.faiscas = { lugar = SOBRE, idade = idade, sorte = math.floor(t / volta) * 16 + (if (k - CAI) < 0 then n - 1 else n) }
	c.calor = 1 - 0.75 * suave(0, BATIDA * BATIDAS, u) + 0.75 * suave(volta - 0.6, volta, u)
	c.livre = false
	c.cara = if olha > 0.5 then "Atento" else "Forca"
end

-- Bandido: costas e um pé na parede, vigia os dois lados e às vezes brinca com uma moeda
function FAZER.encostar(p, t, c)
	local volta = 19
	local u = t % volta
	local respira = sin(t * 1.5)
	por(p, {
		x = 0, crouch = 0.03, pitch = 7, yaw = 0, roll = 1.5, chestX = 2 + respira, chestY = 0, chestZ = -1,
		legXR = 17, legZR = 4, legXL = -13, legZL = 5, kneeL = 104, cotR = 6, cotL = 4,
	})
	-- Olha para um lado, para o outro, e volta
	local vira = 34 * janela(u, 1.2, 4.6, 0.5) - 40 * janela(u, 5.4, 9.2, 0.55)
	local joga = janela(u, 11.2, 18.4, 0.8)
	p.headY = vira
	p.headX = -13 - respira * 0.8 - joga * 7
	p.headZ = -vira * 0.1
	local cruzaD, cruzaE = P(-0.5, 2.72 + respira * 0.02, -0.98), P(0.35, 2.55 + respira * 0.02, -0.72)
	-- Três moedas ao alto dentro da janela
	local m = (u - 12.3) / 1.7
	local k = m % 1
	local voa = if m > 0 and m < 3 then math.clamp(k / 0.52, 0, 1) else 0
	local mao = P(0.85, 2.75, -0.95) + v(0, 0.12 * janela(k, 0, 0.16, 0.07) * (if m > 0 and m < 3 then 1 else 0), 0)
	c.maos[1] = cruzaD:Lerp(mao, joga)
	c.maos[-1] = cruzaE
	c.itens.Moeda = CFrame.new(c.maos[1] + v(0, 0.3 + 4 * 1.35 * voa * (1 - voa), 0)) * CFrame.Angles(voa * pi * 10, 0.4, 0)
	c.some = { Moeda = joga < 0.9 }
	c.livre = joga < 0.1 and abs(vira) < 4
	c.cara = "Manha"
end

-- Taberneiro: seca uma caneca e de vez em quando confere o brilho
function FAZER.secar(p, t, c)
	local u = t % 9
	local confere = janela(u, 6, 8.8, 0.6)
	local a = t * 5.2
	local caneca = P(-0.3, 2.95, -1.0):Lerp(P(-0.45, 3.75, -1.05), confere)
	c.itens.CanecaLimpa = CFrame.new(caneca) * CFrame.Angles(0.35 + 0.5 * confere, 0.5 * sin(t * 1.3), 0.35)
	c.maos[-1] = caneca + v(-0.25, -0.12, 0.05)
	c.maos[1] = (caneca + v(0.34 + 0.1 * cos(a), 0.1 + 0.16 * sin(a), 0.02)):Lerp(P(0.6, 2.7, -0.85), confere)
	p.headX = lerp(-17, 2, confere)
	p.headY = lerp(8, 12, confere)
	p.chestY = 3 * sin(t * 0.6)
	p.cotR, p.cotL = 10, 10
	c.livre = confere < 0.1
end

local function sentar(p, c, altura)
	-- O assento é mais baixo que a perna: a coxa desce até o joelho e a canela fica em pé
	c.senta = altura
	por(p, { crouch = 0, x = 0, yaw = 0, pitch = 0, roll = 0, chestZ = 0, legXR = 26, legXL = 23, legZR = 5, legZL = 6, kneeR = 55, kneeL = 50 })
end

-- Freguês sentado à mesa: a caneca descansa no tampo e de vez em quando ele bebe, ri ou explica alguma coisa
local function beber(fase)
	return function(p, t, c)
		sentar(p, c, 1.15)
		local u = (t + fase) % 13
		local bebe = janela(u, 1.2, 4.2, 0.75)
		local conta = janela(u, 6, 10.8, 0.7)
		local ri = janela((t + fase + 6.5) % 13, 6.6, 9.4, 0.5)
		p.chestX = -7 + bebe * 10 - ri * 3 + ri * 2 * sin(t * 11)
		p.chestY = 4 * sin(t * 0.7) * (1 - bebe)
		p.headX = 3 + bebe * 17 + ri * 7 + conta * 3 * sin(t * 4.2)
		p.headY = 5 * sin(t * 0.9) * (1 - bebe)
		c.maos[1] = P(0.62, 3.28, -1.05):Lerp(P(0.32, 4.28, -0.98), bebe)
		c.maos[-1] = P(-0.72, 3.1, -1.0):Lerp(P(-0.95 + 0.2 * sin(t * 3.1), 3.6 + 0.28 * sin(t * 4.7), -1.05), conta * (1 - bebe))
		p.cotR, p.cotL = 26, 26
		c.livre = false
		c.cara = if ri > 0.4 then "Riso" elseif conta > 0.4 then "Fala" else nil
	end
end
FAZER.beberA = beber(0)
FAZER.beberB = beber(6.5)

-- Feirante: joga a maçã para cima e apregoa com o braço no ar
function FAZER.vender(p, t, c)
	local u = t % 14
	local chama = janela(u, 8, 13.4, 1)
	local k = (u % 1.3) / 1.3
	local voa = if u < 7.8 then math.clamp(k / 0.6, 0, 1) else 0
	local mao = P(0.8, 3.0 + 0.14 * janela(k, 0, 0.2, 0.09) * (1 - chama), -0.95)
	c.maos[1] = mao
	c.itens.Maca = CFrame.new(mao + v(0, 0.34 + 4 * 1.15 * voa * (1 - voa), 0)) * CFrame.Angles(voa * 7, 0, voa * 3)
	c.maos[-1] = P(-1.35, 2.3, -0.35):Lerp(P(-1.75 + 0.35 * sin(t * 6), 5.5, -1.0), chama)
	p.chestY = 6 * sin(t * 0.8) + chama * 10
	p.headX = -9 * (1 - chama) + voa * (1 - voa) * 45 + chama * 6
	p.headY = chama * 22 * sin(t * 1.4)
	c.livre = chama < 0.1
	c.cara = if chama > 0.4 then "Fala" else nil
end

-- Padeira: mostra o pão, põe a mão em concha na boca e chama
function FAZER.apregoar(p, t, c)
	local u = t % 11
	local mostra, chama = janela(u, 0.4, 4.6, 0.6), janela(u, 5.6, 9.8, 0.6)
	c.maos[-1] = P(-0.75, 2.85, -0.95):Lerp(P(-0.7, 3.75, -1.0), mostra)
	c.maos[1] = P(1.35, 2.2, -0.3):Lerp(P(0.55, 4.0, -0.95), chama):Lerp(P(0.75 + 0.25 * sin(t * 5), 3.3, -1.0), mostra)
	p.chestX = 3 * chama
	p.chestY = 8 * sin(t * 0.9) * (1 - chama) + 18 * sin(t * 0.8) * chama
	p.headX = 5 * chama - 4 * mostra
	p.cotR, p.cotL = 20, 22
	c.livre = chama < 0.1
	c.cara = if chama > 0.4 or mostra > 0.4 and sin(t * 2) > 0 then "Fala" else nil
end

-- Lança em pé ao lado do corpo: vale andando e parado
function FAZER.comLanca(p, t, c)
	local balanco = p.armXR
	c.maos[1] = P(1.5, 2.95, -0.62 - 0.004 * balanco)
	c.itens.Lanca = CFrame.new(c.maos[1]) * CFrame.Angles(rad(-3 + balanco * 0.12), rad(-90), 0)
end

function FAZER.vigiar(p, t, c)
	local u = t % 12
	por(p, { legXR = 0, legXL = 0, legZR = 6, legZL = 6, crouch = 0.01, x = 0, yaw = 0, chestX = 3 + sin(t * 1.7), chestY = 0, chestZ = 0 })
	p.headY = 42 * janela(u, 1.5, 4.8, 0.7) - 42 * janela(u, 6.2, 9.8, 0.7)
	p.chestY = p.headY * 0.18
	c.maos[-1] = P(-1.28, 2.15, -0.42) -- no cinto
	p.cotL = 48
	c.livre = abs(p.headY) < 5
end

-- Vassoura: de lado a lado, com um passo do corpo junto
function FAZER.comVassoura(p, t, c)
	c.maos[1] = P(1.35, 2.75, -0.7)
	c.itens.Vassoura = CFrame.new(c.maos[1]) * CFrame.Angles(rad(8), 0, rad(4))
end

function FAZER.varrer(p, t, c)
	local u = t % 14
	local descansa = janela(u, 10.6, 13.8, 0.7)
	local a = sin(t * 2.7) * (1 - descansa)
	local ergue = max(0, cos(t * 2.7)) * (1 - descansa)
	por(p, {
		crouch = 0.05, legXR = -10, legXL = 10, legZR = 6, legZL = 6, x = 0.07 * a,
		chestX = -13 + descansa * 13, chestY = -14 * a, pitch = -3 * (1 - descansa), yaw = -5 * a,
		headX = -9 + descansa * 9, headY = 13 * a, headZ = 0, cotR = 30, cotL = 24,
	})
	local pe = P(0.95 * a, 0.12 + 0.22 * ergue, -2.35):Lerp(P(0.35, 0.05, -1.15), descansa)
	local topo = P(0.2 - 0.25 * a, 3.35, -0.85):Lerp(P(0.35, 3.4, -1.02), descansa)
	local eixo = (topo - pe).Unit
	c.itens.Vassoura = empunhar(pe + eixo * 3.4, eixo, v(0, 0, -1))
	c.maos[-1] = pe + eixo * lerp(3.15, 3.25, descansa)
	c.maos[1] = pe + eixo * lerp(2.2, 2.75, descansa)
	c.livre = descansa > 0.9
end

-- Enxada: no ombro para andar; ergue e crava na terra
function FAZER.comEnxada(p, t, c)
	c.maos[1] = P(1.2, 3.0, -0.85)
	c.itens.Enxada = empunhar(c.maos[1], v(0.12, 0.62, 1), v(0, 1, -0.6))
end

function FAZER.capinar(p, t, c)
	local volta = 2.1
	local n, k = math.floor(t / volta), (t % volta) / volta
	local descansa = if n % 6 == 5 then janela(k, 0, 1, 0.25) else 0
	local alto = suave(0, 0.42, k)
	if k > 0.5 then
		alto = 1 - math.clamp((k - 0.5) / 0.16, 0, 1) ^ 2
	end
	local puxa = janela(k, 0.68, 1, 0.13)
	alto *= 1 - descansa
	local peso = (1 - alto) * (1 - descansa)
	por(p, {
		crouch = 0.04 + 0.09 * peso, legXR = -17, legXL = 17, legZR = 6, legZL = 6,
		pitch = lerp(2, -9, peso), chestX = lerp(4, -19, peso), chestY = lerp(-10, 4, peso) * (1 - descansa), yaw = 0,
		headX = lerp(-4, 3, peso), headY = 0, headZ = 0, cotR = 26, cotL = 26,
	})
	local crava = empunhar(P(0.35, 2.35, -0.75) + v(0, 0.1, 0.35) * puxa, v(-0.08, -0.62, -0.72) - v(0, 0, -0.1) * puxa, v(0, -0.7, 0.72))
	local ergue = empunhar(P(0.62, 3.85, -0.9), v(-0.1, 0.93, 0.3), v(0, 0.3, -1))
	local apoia = empunhar(P(0.4, 3.0, -1.0), v(0, -1, -0.12), v(0, 0, -1))
	local cabo = crava:Lerp(ergue, alto):Lerp(apoia, descansa)
	c.itens.Enxada = cabo
	c.maos[1] = (cabo * CFrame.new(0, 0.75 * (1 - descansa), 0)).Position
	c.maos[-1] = (cabo * CFrame.new(0, -0.55 + 0.4 * descansa, 0)).Position
	c.livre = descansa > 0.9
end

-- Forcado: no ombro para andar; no monte, espeta o feno, ergue e o vira para arejar
function FAZER.comForcado(p, t, c)
	c.maos[1] = P(1.2, 3.0, -0.85)
	c.itens.Forcado = empunhar(c.maos[1], v(0.12, 0.62, 1), v(0, 1, -0.6))
end

function FAZER.remexer(p, t, c)
	local volta = 3.4
	local n, k = math.floor(t / volta), (t % volta) / volta
	local descansa = if n % 4 == 3 then janela(k, 0, 1, 0.2) else 0
	local crava = janela(k, 0.02, 0.36, 0.13) * (1 - descansa)
	local alto = janela(k, 0.3, 0.92, 0.2) * (1 - descansa)
	local vira = janela(k, 0.56, 0.86, 0.12) * (1 - descansa)
	por(p, {
		crouch = 0.05 + 0.1 * crava, legXR = -17, legXL = 17, legZR = 6, legZL = 6, x = 0,
		pitch = -3 - 5 * crava, chestX = -6 - 13 * crava + 9 * alto, chestY = 7 * crava - 12 * alto + 10 * vira, chestZ = -5 * vira, yaw = 0, roll = 0,
		headX = -6 + 6 * alto + 4 * crava, headY = 4 * alto, headZ = 0, cotR = 24, cotL = 24,
	})
	local pronto = empunhar(P(0.42, 2.45, -0.95), v(-0.1, -0.1, -1), v(0, 1, 0))
	local espeta = empunhar(P(0.3, 2.45, -1.0), v(-0.06, -0.5, -0.87), v(0, 1, 0))
	local ergue = empunhar(P(0.4, 2.95, -0.85), v(-0.1, 0.36, -0.93), v(0, 1, 0))
	local apoia = empunhar(P(0.45, 2.9, -1.0), v(0, 1, 0.05), v(0, 0, -1))
	local cabo = pronto:Lerp(espeta, crava):Lerp(ergue, alto) * CFrame.Angles(0, rad(-125) * vira, 0)
	cabo = cabo:Lerp(apoia, descansa)
	c.itens.Forcado = cabo
	c.maos[-1] = (cabo * CFrame.new(0, 0.85 - 0.45 * descansa, 0)).Position
	c.maos[1] = (cabo * CFrame.new(0, -0.35 + 0.15 * descansa, 0)).Position
	-- O feno sobe nas pontas e cai quando ele vira o cabo
	if descansa == 0 and k > 0.14 and k < 0.86 then
		local preso = CFrame.new((cabo * CFrame.new(0, 2.95, 0)).Position) * CFrame.Angles(0.2, 0.4, 0.15)
		local cai = max(0, (k - 0.63) * volta)
		c.itens.Feno = preso + v(0, -9 * cai * cai, 0)
	end
	c.livre = descansa > 0.9
end

-- Moleiro: abaixa, abraça um saco que está no estrado, ergue com as pernas, leva e pousa no outro estrado. O saco é um
-- só o tempo todo: "c.onde" = onde ele está ou vai ficar, e "c.preso" = 0 no estrado, 1 no colo (ver "carga" no Roteiro)
local COLO = CFrame.new(P(0, 2.72, -1.4))
local PALMA = v(0.88, -0.22, 0.12) -- de cada lado do saco, contado do meio dele

local function abracar(c, saco)
	c.itens.Carga = saco
	c.maos[1], c.maos[-1] = saco * PALMA, saco * v(-PALMA.X, PALMA.Y, PALMA.Z)
end

function FAZER.comSaco(p, t, c)
	-- O peso leva o corpo para trás e o saco balança junto com o tronco, sem os braços soltarem
	p.chestX += 7
	p.chestY *= 0.45
	p.crouch = 0.035
	p.headX = -2
	p.headY = -(p.yaw + p.chestY) * 0.8
	p.cotR, p.cotL = 5, 5
	abracar(c, CFrame.new(p.x, p.bodyY * 0.8, 0) * CFrame.Angles(0, rad(p.yaw + p.chestY), rad(p.roll + p.chestZ * 0.5)) * COLO)
	c.preso = 1
	c.livre = false
end

-- "baixo" = quanto está abaixado; "sobe" = caminho do saco, do estrado (0) ao colo (1); "segura" = mãos nele
local function mexerSaco(p, c, baixo, sobe, segura)
	local pernas, costas = min(baixo, 1 - suave(0, 0.8, sobe)), min(baixo, 1 - suave(0.15, 1, sobe))
	local peso = sobe * (1 - sobe) * 4 -- no meio do caminho é quando mais pesa
	por(p, {
		crouch = 0.035 * sobe + 0.4 * pernas, x = 0, bodyY = 0, yaw = 0, roll = 0,
		legXR = -3 - 9 * pernas, legXL = 3 + 11 * pernas, legZR = 3 + 7 * pernas, legZL = 3 + 7 * pernas,
		pitch = -9 * costas, chestX = 5 * sobe - 19 * costas + 5 * peso * (1 - costas), chestY = 0, chestZ = 0,
		headX = 12 * costas - 2 * sobe, headY = 0, headZ = 0, cotR = 5 + 12 * pernas, cotL = 5 + 12 * pernas,
	})
	-- Primeiro sai do estrado, depois vem para o peito
	local onde = c.onde or COLO
	local de, para = onde.Position, COLO.Position
	local y, z = suave(0, 0.85, sobe), suave(0.2, 1, sobe)
	local gira = onde.Rotation:Lerp(COLO.Rotation, suave(0.1, 0.9, sobe))
	local saco = CFrame.new(lerp(de.X, para.X, z), lerp(de.Y, para.Y, y), lerp(de.Z, para.Z, z)) * gira
	abracar(c, saco)
	c.preso = if sobe > 0 then 1 else 0
	-- Solto, o braço pende; e a mão abre para fora antes de sair e de chegar, senão atravessa o pano
	c.segura = segura
	por(p, { armXR = 4 + 18 * costas, armXL = 4 + 18 * costas, armZR = 7, armZL = 7, elbowR = 20, elbowL = 20 })
	for lado = -1, 1, 2 do
		c.maos[lado] += v(0.5 * lado, 0.15, 0) * (1 - segura)
	end
	c.livre = false
end

function FAZER.pegarSaco(p, t, c)
	local u = t / c.dura * 5.4
	mexerSaco(p, c, suave(0.4, 1.5, u), suave(1.75, 3.35, u), suave(0.55, 1.6, u))
	-- Já de pé, dá um tranco para ajeitar o saco no colo
	local ajeita = sin(pi * math.clamp((u - 3.45) / 0.6, 0, 1)) ^ 2
	c.itens.Carga += v(0, 0.16 * ajeita, 0)
	c.maos[1] += v(0, 0.16 * ajeita, 0)
	c.maos[-1] += v(0, 0.16 * ajeita, 0)
	p.crouch += 0.05 * sin(pi * math.clamp((u - 3.3) / 0.5, 0, 1)) ^ 2
	p.chestX += 4 * ajeita
end

function FAZER.largarSaco(p, t, c)
	local u = t / c.dura * 5.4
	local desce = suave(0.95, 2.55, u)
	mexerSaco(p, c, desce * (1 - suave(3.1, 4.2, u)), 1 - desce, 1 - suave(2.75, 3.7, u))
end

-- Entre uma leva e outra: uma mão na cintura e a outra enxuga a testa
function FAZER.enxugar(p, t, c)
	local testa = janela(t, 0.9, c.dura - 0.9, 0.9)
	por(p, { chestX = 2 + 2 * sin(t * 2.1), headX = 7 * testa, headY = 0, cotL = 44, legZR = 5, legZL = 5 })
	c.maos[1] = P(1.45, 2.3, -0.3):Lerp(P(0.45 + 0.26 * sin(t * 3.2), 5.35, -0.98), testa) + v(0.3, -0.1, -0.9) * sin(pi * testa)
	c.maos[-1] = P(-1.3, 2.25, -0.42)
	c.livre = testa < 0.1
end

-- Balde: cheio na mão, puxa o ombro para baixo; no poço ela o apoia na borda e o enche
function FAZER.comBalde(p, t, c)
	c.maos[1] = P(1.62, 1.98, -0.05 - 0.006 * p.armXR)
	c.itens.Balde = CFrame.new(c.maos[1]) * CFrame.Angles(rad(p.armXR * 0.35), rad(90), rad(4))
	p.chestZ -= 5
	p.roll -= 1
	p.headZ += 4
	p.armZL += 9
end

-- Descansa na soleira com o balde na mão: troca o peso de perna e passa a outra mão na testa
function FAZER.folego(p, t, c)
	local testa = janela(t % 8, 1.6, 5.2, 0.9)
	p.chestX, p.headX = -2 + 2 * sin(t * 1.8), 6 * testa
	c.maos[-1] = P(-1.45, 2.2, -0.2):Lerp(P(-0.45 - 0.24 * sin(t * 3.2), 5.35, -0.98), testa) + v(-0.3, -0.1, -0.9) * sin(pi * testa)
	FAZER.comBalde(p, t, c)
	c.livre = testa < 0.1
end

function FAZER.encher(p, t, c)
	local u = t % 9
	local mergulha = janela(u, 1.6, 5.4, 0.9)
	local mexe = mergulha * sin(t * 3)
	por(p, {
		crouch = 0.04 + 0.05 * mergulha, legXR = -11, legXL = 12, legZR = 5, legZL = 5, x = 0, yaw = 0, roll = 0,
		pitch = -4 - 6 * mergulha, chestX = -5 - 17 * mergulha, chestY = 3 * mexe, chestZ = 0,
		headX = -8, headY = 0, headZ = 0, cotR = 20, cotL = 20, armZL = 5,
	})
	local alca = P(0, 3.95, -1.25):Lerp(P(0.08 * mexe, 3.45, -1.85), mergulha)
	c.itens.Balde = CFrame.new(alca) * CFrame.Angles(rad(-26 * mergulha), rad(4 * mexe), 0)
	c.maos[1], c.maos[-1] = alca + v(0.26, 0, 0), alca - v(0.26, 0, 0)
	c.livre = false
end

-- Cesta no braço
function FAZER.comCesta(p, t, c)
	c.maos[-1] = P(-0.85, 2.75, -0.85)
	c.itens.Cesta = CFrame.new(c.maos[-1] + v(-0.12, -0.08, 0.28)) * CFrame.Angles(rad(p.armXR * 0.18), rad(82), 0)
	p.cotL = 32
end

-- Olha a mercadoria, aponta e pensa com a mão no queixo
function FAZER.comprar(p, t, c)
	local u = t % 9
	local aponta, pensa = janela(u, 0.8, 3.6, 0.55), janela(u, 4.8, 8.4, 0.6)
	c.maos[1] = P(1.35, 2.2, -0.25):Lerp(P(0.75 + 0.12 * sin(t * 4), 3.35, -1.15), aponta):Lerp(P(0.2, 3.85, -0.82), pensa)
	p.headX, p.headY = -11 + pensa * 4, 14 * sin(t * 0.8) * (1 - aponta)
	p.headZ = pensa * 7
	p.chestX = -4
	p.cotR = 24
	c.livre = false
	c.cara = if aponta > 0.5 then "Fala" elseif pensa > 0.5 then "Atento" else nil
end

function FAZER.ler(p, t, c)
	local u = t % 8
	local pensa = janela(u, 2, 7, 0.7)
	c.maos[1] = P(1.35, 2.2, -0.25):Lerp(P(0.2, 3.85, -0.82), pensa)
	p.headX, p.headY, p.headZ = 5 + 4 * sin(t * 0.45), 16 * sin(t * 1.1), pensa * 6
	p.cotR = 24
	c.livre = false
	c.cara = "Atento"
end

-- Monge: mãos juntas andando; parado, baixa a cabeça
function FAZER.maosJuntas(p, t, c)
	c.maos[1], c.maos[-1] = P(0.12, 2.85, -0.92), P(-0.12, 2.8, -0.9)
	p.chestY *= 0.35
	p.headX -= 9
	p.cotR, p.cotL = 4, 4
	c.livre = false
end

function FAZER.rezar(p, t, c)
	local curva = 0.5 + 0.5 * sin(t * 0.7)
	c.maos[1], c.maos[-1] = P(0.08, 3.4, -0.86), P(-0.08, 3.4, -0.86)
	p.chestX, p.headX, p.headY = -6 - 5 * curva, -16 - 5 * curva, 0
	p.cotR, p.cotL = 4, 4
	c.cara = "Sereno"
	c.livre = false
end

-- Velho no banco: as duas mãos na bengala, acompanha as crianças com a cabeça e às vezes cochila
function FAZER.descansar(p, t, c)
	sentar(p, c, 1.15)
	local u = t % 34
	local cochila = janela(u, 22, 33, 2.2)
	local topo = P(0, 2.72 + 0.02 * sin(t * 1.4), -1.12)
	c.itens.Bengala = CFrame.new(topo - v(0, 0.12, 0)) * CFrame.Angles(rad(3), 0, 0)
	c.maos[1], c.maos[-1] = topo + v(0.14, 0.2, 0), topo + v(-0.14, 0.12, 0)
	p.cotR, p.cotL = -6, -6
	p.chestX = -9 - cochila * 6 + 1.6 * sin(t * 1.4)
	p.headX = lerp(4 + 2 * sin(t * 0.8), -21 + 3 * sin(t * 1.4), cochila)
	p.headY = 26 * sin(t * 0.75) * (1 - cochila)
	c.livre = cochila < 0.1
	c.cara = if cochila > 0.6 then "Dorme" else nil
end

-- Crianças: pulam no lugar de braços para cima
function FAZER.pular(p, t, c)
	local k = (t * 1.65) % 1
	local ar = max(0, sin(pi * math.clamp((k - 0.2) / 0.62, 0, 1)))
	local cede = if k < 0.2 then sin(pi * k / 0.2) else 0
	p.crouch = 0.16 * cede
	c.pulo = ar * 0.75
	local solta = ar * ar * (3 - 2 * ar) -- os braços sobem e descem sem tranco, mesmo com o pé batendo no chão
	p.armXR, p.armXL = 40 + 85 * solta, 40 + 85 * solta
	p.armZR, p.armZL = 16, 16
	p.elbowR, p.elbowL = 50 - 30 * solta, 50 - 30 * solta
	p.headX = 6 * ar
	c.cara = "Riso"
end

function FAZER.rir(p, t, c)
	por(p, { chestX = -13 + 3 * sin(t * 12), headX = 8 + 4 * sin(t * 12 + 1), crouch = 0.06, legZR = 7, legZL = 7 })
	c.maos[1], c.maos[-1] = P(0.35, 2.4, -0.72), P(-0.35, 2.4, -0.72) -- mãos na barriga
	p.cotR, p.cotL = 34, 34
	c.cara = "Riso"
end

--------------------------------------------------------------------------------
-- CARAS (campos do Rosto)
--------------------------------------------------------------------------------

Gestos.CARAS = {
	Forca = { olhoE = 0.82, olhoD = 0.82, cenho = 8, sobe = -3 },
	Atento = { olhoE = 0.8, olhoD = 0.8, cenho = 4, sobe = 1 },
	Manha = { olhoE = 0.66, olhoD = 0.66, cenho = 6, sobe = -2 },
	Riso = { olhoE = 0.45, olhoD = 0.45, sobe = 4, boca = 1, largura = 40, altura = 22, dentes = 0.3, canto = 0.6 },
	Fala = { sobe = 2, boca = 1, largura = 28, altura = 14, dentes = 0.3, canto = 0.2, fala = true },
	Sereno = { olhoE = 0, olhoD = 0, sobe = 1 },
	Dorme = { olhoE = 0, olhoD = 0, sobe = -1, boca = 1, largura = 18, altura = 9, canto = 0 },
}

return Gestos
