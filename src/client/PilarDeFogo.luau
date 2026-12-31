--!strict
-- PilarDeFogo: o desenho do círculo arcano e do pilar que sai dele. Só desenho, como o Fogo, de onde vêm as peças, as cores
-- e as partículas. O círculo tem três momentos: apagado (só quem mira vê), aceso (se desenha, gira e junta força até o
-- fogo sair) e com o pilar em cima. O anel de fora fica exatamente no raio do dano.
-- "poder" (0 a 1, de Magias.poder): com pouco é um triângulo simples e uma labareda; com muito, a estrela inteira, aros que
-- sobem no ar e uma coluna que passa dos telhados.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MiraChao = require(ReplicatedStorage:WaitForChild("MiraChao")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local Fogo = require(script.Parent:WaitForChild("Fogo")) :: any
local P: any = Fogo.pecas

-- No jogo o Neon clareia: estes vermelhos são mais fechados do que aparecem
local VIVO, FUNDO, QUENTE = Color3.fromHex("D5140F"), Color3.fromHex("7E0A10"), Color3.fromHex("FF5A1E")
local LUZ_CIRCULO = Color3.fromHex("FF2A1C")

local TAU = math.pi * 2
local DEITADO = CFrame.Angles(0, 0, math.pi / 2) -- o eixo do cilindro para cima
local RENTE = 0.2 -- studs acima do chão que colide: as lajes desenhadas passam até 0.14 dele
local DEGRAU = 1.2 -- o mais alto que ele flutua para passar por cima de lajes e degraus
local DESENHA = 0.42 -- parte do tempo em que o círculo ainda está se desenhando
local JUNTA = 0.74 -- e a partir de quando ele recolhe a força
local APAGADO = 0.42 -- quanto se vê dele enquanto se mira
local GIRO = { 0.9, -1.25, 0.6 } -- voltas de cada camada, em radianos por segundo
local LONGE = 110 -- studs: além disso o pilar usa metade das peças
local QUEDA = 34

-- Runas: traços em uma grade de 2 x 3, cada um { x1, y1, x2, y2 }
local RUNAS: { { { number } } } = {
	{ { -1, -1.5, -1, 1.5 }, { -1, 1.5, 1, 0.5 }, { 1, 0.5, -1, -0.3 } },
	{ { 0, -1.5, 0, 1.5 }, { 0, 1.5, -1, 0.5 }, { 0, 1.5, 1, 0.5 } },
	{ { -1, -1.5, 1, 1.5 }, { -1, 1.5, 1, -1.5 } },
	{ { -1, -1.5, -1, 1.5 }, { 1, -1.5, 1, 1.5 }, { -1, 0.6, 1, -0.6 } },
	{ { 0, 1.5, 1, 0 }, { 1, 0, 0, -1.5 }, { 0, -1.5, -1, 0 }, { -1, 0, 0, 1.5 } },
	{ { 1, 1.5, -1, 0.5 }, { -1, 0.5, 1, -0.5 }, { 1, -0.5, -1, -1.5 } },
}

type Traco = {
	parte: Part, camada: number, onde: CFrame, tamanho: Vector3, nasce: number, visto: number,
	guia: boolean, -- aparece já na mira
	sobe: number, -- studs que se ergue ao juntar força
	aro: number?, -- no ar: qual dos aros
}

local PilarDeFogo = {}

local function suave(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

--------------------------------------------------------------------------------
-- CÍRCULO
--------------------------------------------------------------------------------

local Circulo = {}
Circulo.__index = Circulo

function Circulo.por(self: any, onde: Vector3)
	if self.ponto == onde then
		return
	end
	self.ponto = onde
	-- Chão desigual: ele fica na altura do ponto mais alto embaixo dele, senão um pedaço some dentro das lajes
	local alto = 0
	if self.pai == workspace then
		for i = 0, 15 do
			local giro, longe = i / 16 * TAU, self.raio * (if i % 2 == 0 then 0.97 else 0.6)
			local toque = MiraChao.parede(onde + Vector3.new(math.cos(giro) * longe, DEGRAU, math.sin(giro) * longe), Vector3.yAxis * -DEGRAU, {})
			if toque then
				alto = math.max(alto, toque.Position.Y - onde.Y)
			end
		end
	end
	self.alto = alto
end

-- "brota" = segundos até o fogo sair
function Circulo.acender(self: any, brota: number)
	self.brota, self.aceso, self.tempo = brota, true, 0
	self.centro = self.ponto + Vector3.yAxis * self.alto
end

-- Desfeito antes da hora
function Circulo.apagar(self: any)
	self.apagando = true
end

function Circulo.brotar(self: any)
	self.brotou = 0
	self.dura = PilarDeFogo.pilar(self.pai, self.ponto, self.raio, self.poder)
end

local function andarCirculo(self: any, dt: number): boolean
	self.tempo += dt
	if not self.ponto then
		return not self.apagando
	end
	local p, raio = self.poder, self.raio
	-- Na mira ele corre atrás do ponto; aceso, não sai mais do lugar
	self.centro = if self.centro and not self.aceso then self.centro:Lerp(self.ponto + Vector3.yAxis * self.alto, 1 - math.exp(-28 * dt)) else self.centro or self.ponto
	local f = if self.aceso then self.tempo / self.brota else 0
	if self.brotou then
		self.brotou += dt
	elseif f > 2 then
		self.apagando = true -- ninguém disse que o fogo saiu
	end
	local junta = if self.aceso then math.clamp((f - JUNTA) / (1 - JUNTA), 0, 1) else 0
	local fim = if self.brotou then math.clamp(self.brotou / self.dura, 0, 1) else 0
	-- Abre com um estalo, e no estouro empurra o anel um instante para fora
	local abre = if self.aceso then 0.55 + 0.45 * suave(0, 0.3, f) + 0.06 * math.sin(math.clamp(f / 0.42, 0, 1) * math.pi) else 0.94 + 0.02 * math.sin(self.tempo * 4)
	if self.brotou then
		abre = 1 + 0.05 * math.exp(-self.brotou * 9)
	end
	-- Gira cada vez mais depressa enquanto junta força
	self.giro += dt * (if not self.aceso then 0.35 elseif self.brotou then 2.2 else 1 + 1.6 * suave(0, 0.5, f) + 5 * junta * junta)
	local base = CFrame.new(self.centro + Vector3.yAxis * RENTE)
	local quente = if self.brotou then math.exp(-self.brotou * 2.5) else junta * junta
	local pulsa = 0.88 + 0.12 * math.sin(self.tempo * 11)

	local vivos = false
	for _, t: Traco in self.tracos do
		local alvo = if self.apagando then 0
			elseif self.brotou then (if t.aro or t.sobe > 0 then 0 else 1 - suave(0.45, 1, fim))
			elseif not self.aceso then (if t.guia then APAGADO else 0)
			elseif f >= t.nasce * DESENHA then 1 else 0
		t.visto += (alvo - t.visto) * (1 - math.exp(-(if self.brotou and t.sobe > 0 then 30 else 16) * dt))
		local visto = t.visto
		if visto > 0.02 then
			vivos = true
			local alto, fecha = t.sobe * junta * junta, abre
			local parte = t.parte
			if t.aro then
				-- Aros que sobem do chão, um depois do outro, e se fecham no caminho
				local foi = suave(0.4 + 0.14 * t.aro, 1, f)
				alto = foi * raio * (0.45 + 0.42 * t.aro)
				visto *= math.min(foi * 4, 1)
				fecha = 1 - 0.3 * foi
			end
			-- A estrela e as runas se fecham quando ele recolhe a força
			fecha *= if t.camada == 1 then 1 else 1 - 0.12 * junta
			local onde = t.onde.Position * fecha
			parte.Size = Vector3.new(t.tamanho.X * fecha, t.tamanho.Y * (0.5 + 0.5 * visto), t.tamanho.Z * visto * (1 + 0.5 * quente))
			parte.CFrame = base * CFrame.Angles(0, self.giro * GIRO[t.camada], 0) * CFrame.new(onde + Vector3.yAxis * alto) * t.onde.Rotation
			parte.Transparency = 1 - math.clamp(visto * 1.15, 0, 1) * (if self.aceso then 1 else pulsa)
			local cor = if self.aceso then FUNDO:Lerp(VIVO, math.min(visto * pulsa * 1.15, 1)) else VIVO
			parte.Color = if quente > 0.01 then cor:Lerp(if quente > 0.5 then QUENTE:Lerp(P.OURO, quente * 2 - 1) else QUENTE, math.min(quente * 2, 1)) else cor
		else
			t.parte.Transparency = 1
		end
	end

	-- O chão embaixo avermelha, e a luz sobe com ele
	local brilho = if self.apagando then 0 elseif self.brotou then 1 - fim elseif self.aceso then 0.35 * suave(0, 0.4, f) + 0.65 * junta else 0.12
	self.brilho += (brilho - self.brilho) * (1 - math.exp(-14 * dt))
	local fundo = self.fundo
	fundo.Size = Vector3.new(0.06, raio * 1.96 * abre, raio * 1.96 * abre)
	fundo.CFrame = CFrame.new(self.centro + Vector3.yAxis * (RENTE - 0.05)) * DEITADO
	fundo.Transparency = 1 - (0.2 + 0.18 * p) * self.brilho
	if self.sopro then
		self.sopro.CFrame = base
		local solta = self.aceso and not self.apagando and not self.brotou
		self.brasas.Enabled = solta
		self.brasas.Rate = P.quantos((14 + 60 * p) * (0.4 + junta * 1.6))
	end
	if self.luz then
		self.luz.Brightness = if self.brotou then 0 else (1.2 + 2.6 * p) * self.brilho * pulsa
	end
	if (self.apagando and not vivos and self.brilho < 0.02) or (self.brotou and fim >= 1) then
		for _, t: Traco in self.tracos do
			P.largar(t.parte)
		end
		P.largar(fundo)
		if self.sopro then
			self.brasas.Enabled = false
			self.sopro.Transparency = 1
			Debris:AddItem(self.sopro, 2)
		end
		return false
	end
	return true
end

function PilarDeFogo.circulo(pai: Instance, raio: number, poder: number): any
	local p = math.clamp(poder, 0, 1)
	local self = setmetatable({
		pai = pai, raio = raio, poder = p, tempo = 0, giro = math.random() * TAU, tracos = {}, brilho = 0,
		aceso = false, apagando = false, fundo = P.cubo(pai, VIVO),
	}, Circulo) :: any
	self.fundo.Shape = Enum.PartType.Cylinder
	self.fundo.Transparency = 1

	local fino = 0.13 + 0.06 * p
	-- "de" e "ate" no plano do círculo, em partes do raio
	local function traco(camada: number, x1: number, z1: number, x2: number, z2: number, grossura: number, nasce: number, guia: boolean, sobe: number?, aro: number?)
		local a, b = Vector3.new(x1, 0, z1) * raio, Vector3.new(x2, 0, z2) * raio
		local ao = (b - a).Unit
		local parte = P.cubo(pai, VIVO)
		parte.Transparency = 1
		-- Alturas um pouco diferentes: duas faces no mesmo plano piscam
		local altura = 0.07 + 0.012 * camada + 0.004 * (#self.tracos % 3)
		table.insert(self.tracos, {
			parte = parte, camada = camada, tamanho = Vector3.new((b - a).Magnitude + grossura * 0.6, altura, grossura),
			onde = CFrame.fromMatrix((a + b) / 2, ao, Vector3.yAxis), nasce = nasce, visto = 0, guia = guia, sobe = sobe or 0, aro = aro,
		} :: Traco)
	end
	local function anel(camada: number, r: number, lados: number, grossura: number, comeco: number, guia: boolean, aro: number?)
		for i = 0, lados - 1 do
			local a, b = i / lados * TAU, (i + 1) / lados * TAU
			traco(camada, math.cos(a) * r, math.sin(a) * r, math.cos(b) * r, math.sin(b) * r, grossura, comeco + 0.6 * i / lados, guia, 0, aro)
		end
	end
	local function poligono(camada: number, r: number, pontas: number, pula: number, vira: number, grossura: number, comeco: number, guia: boolean)
		for i = 0, pontas - 1 do
			local a, b = vira + i / pontas * TAU, vira + (i + pula) / pontas * TAU
			traco(camada, math.cos(a) * r, math.sin(a) * r, math.cos(b) * r, math.sin(b) * r, grossura, comeco + 0.3 * i / pontas, guia)
		end
	end

	anel(1, 0.985, 32, fino * 1.7, 0, true)
	anel(1, 0.9, 28, fino * 0.8, 0.1, false)
	anel(2, 0.68, 24, fino, 0.2, true)
	-- Estrela: um triângulo, depois os dois, depois também o miolo
	poligono(3, 0.68, 3, 1, 0, fino, 0.45, true)
	if p > 0.25 then
		poligono(3, 0.68, 3, 1, math.pi, fino, 0.55, true)
	end
	if p > 0.5 then
		anel(3, 0.3, 14, fino * 0.8, 0.6, false)
		poligono(2, 0.3, 4, 1, 0, fino * 0.7, 0.7, false)
	end
	-- Runas entre os anéis: acendem uma a uma e se soltam do chão no fim
	local runas = 6 + math.round(6 * p)
	for i = 1, runas do
		local giro = i / runas * TAU
		local fora, lado = Vector3.new(math.cos(giro), 0, math.sin(giro)), Vector3.new(-math.sin(giro), 0, math.cos(giro))
		for _, linha in RUNAS[(i * 5) % #RUNAS + 1] do
			local a = fora * (0.79 + linha[2] * 0.042) + lado * linha[1] * 0.045
			local b = fora * (0.79 + linha[4] * 0.042) + lado * linha[3] * 0.045
			traco(2, a.X, a.Z, b.X, b.Z, fino * 0.75, 0.4 + 0.6 * i / runas, false, 1.2 + 1.8 * p)
		end
	end
	for aro = 1, math.floor(p * 3.4) do
		anel(if aro % 2 == 0 then 1 else 2, 0.8 - 0.12 * aro, 20, fino, 0.9, false, aro)
	end

	if pai == workspace then
		P.encher(P.quantos(120 + 200 * p))
		-- Um disco invisível do tamanho dele solta as brasas do chão inteiro
		local sopro = P.cubo(pai, VIVO)
		sopro.Transparency = 1
		sopro.Size = Vector3.new(raio * 1.5, 0.1, raio * 1.5)
		sopro.CFrame = CFrame.new(0, -500, 0)
		self.sopro = sopro
		self.brasas = P.brasas(sopro, NumberRange.new(0.5, 0.9 + 0.6 * p), NumberRange.new(2, 5 + 6 * p))
		self.brasas.EmissionDirection = Enum.NormalId.Top
		self.brasas.SpreadAngle = Vector2.new(8, 8)
		self.brasas.Color = ColorSequence.new(QUENTE, VIVO)
		local lampada = Instance.new("Attachment")
		lampada.Position = Vector3.new(0, 2, 0)
		lampada.Parent = sopro
		local luz = Instance.new("PointLight")
		luz.Color, luz.Brightness, luz.Range, luz.Shadows = LUZ_CIRCULO, 0, raio * (1.8 + 0.8 * p), false
		luz.Parent = lampada
		self.luz = luz
	end
	P.animar(function(dt)
		return andarCirculo(self, dt)
	end)
	return self
end

--------------------------------------------------------------------------------
-- PILAR
--------------------------------------------------------------------------------

type Pedaco = { parte: Part?, cor: Color3, material: Enum.Material?, nasce: number, vida: number, mover: (parte: any, k: number) -> () }

-- Cada peça só existe na hora dela e volta para a reserva quando acaba: o pilar inteiro cabe em poucas peças
local function tocar(pai: Instance, pedacos: { Pedaco }, cadaQuadro: ((t: number) -> boolean)?)
	local t = 0
	P.animar(function(dt)
		t += dt
		for i = #pedacos, 1, -1 do
			local pedaco = pedacos[i]
			local k = (t - pedaco.nasce) / pedaco.vida
			if k >= 1 then
				if pedaco.parte then
					P.largar(pedaco.parte)
				end
				table.remove(pedacos, i)
			elseif k >= 0 then
				local parte = pedaco.parte or P.cubo(pai, pedaco.cor, pedaco.material)
				pedaco.parte = parte
				pedaco.mover(parte, k)
			end
		end
		local vivo = cadaQuadro ~= nil and cadaQuadro(t)
		return vivo or #pedacos > 0
	end)
end

-- A mão batendo no chão: fagulhas que correm rente a ele e um sopro de poeira
function PilarDeFogo.toque(pai: Instance, ponto: Vector3, poder: number)
	local pedacos: { Pedaco } = {}
	for i = 1, P.quantos(8 + 10 * poder) do
		local giro = i * 2.4 + math.random()
		local v = Vector3.new(math.cos(giro), 0, math.sin(giro)) * (4 + math.random() * (4 + 5 * poder))
		local alto, vida, lado = 3 + math.random() * 4, 0.28 + math.random() * 0.2, 0.1 + math.random() * 0.1
		table.insert(pedacos, { cor = P.OURO, nasce = 0, vida = vida, mover = function(peca, k)
			local s = k * vida
			peca.Size = Vector3.one * math.max(lado * (1 - k), 0.02)
			peca.CFrame = CFrame.new(ponto + v * s + Vector3.yAxis * math.max(alto * s - 16 * s * s, -0.3)) * CFrame.Angles(giro, k * 6, 0)
			peca.Color = P.corDoFogo(0.2 + 0.6 * k)
		end })
	end
	tocar(pai, pedacos)
end

-- Devolve por quantos segundos ele arde. "chao" = o centro do círculo
function PilarDeFogo.pilar(pai: Instance, chao: Vector3, raio: number, poder: number): number
	local p = math.clamp(poder, 0, 1)
	local noMundo = pai == workspace
	local perto = not noMundo or (workspace.CurrentCamera.CFrame.Position - chao).Magnitude < LONGE
	local function n(base: number, aMais: number): number
		return P.quantos((base + aMais * p) * (if perto then 1 else 0.5))
	end
	local altura = raio * (2.1 + 3.1 * p)
	local dura = 0.85 + 0.55 * p
	local frio = P.FRIO * (1 - p)
	local pedacos: { Pedaco } = {}
	local function por(cor: Color3, nasce: number, vida: number, mover: (any, number) -> (), material: Enum.Material?)
		table.insert(pedacos, { cor = cor, material = material, nasce = nasce, vida = vida, mover = mover })
	end
	local function pintar(parte: Part, idade: number)
		idade = math.min(idade + frio, 1)
		local apagado = idade > P.APAGA
		local material = if apagado then Enum.Material.SmoothPlastic else Enum.Material.Neon
		if parte.Material ~= material then
			parte.Material = material
		end
		parte.Color = if apagado then P.CASCA:Lerp(P.FUMACA_ESCURA, (idade - P.APAGA) / (1 - P.APAGA)) else P.corDoFogo(idade)
	end
	-- A silhueta: larga na boca, apertada no meio e aberta outra vez no alto
	local function largura(k: number): number
		return 0.62 + 0.38 * (1 - math.min(k / 0.16, 1)) ^ 2 + 0.28 * math.clamp((k - 0.6) / 0.4, 0, 1) ^ 1.6
	end

	-- Clarão na boca do círculo
	for i = 0, 1 do
		por(P.BRANCO, 0, 0.12 + 0.08 * p, function(parte, k)
			parte.Size = Vector3.new(1, 0.7, 1) * raio * (0.7 + 0.45 * p) * (0.7 + 0.5 * k)
			parte.CFrame = CFrame.new(chao + Vector3.yAxis * raio * 0.3) * CFrame.Angles(0, 0.8 * i, 0)
			parte.Color = P.BRANCO:Lerp(P.OURO, k)
			parte.Transparency = 0.1 + 0.9 * k * k
		end)
	end

	-- Miolo: três colunas de luz, uma dentro da outra, que sobem de uma vez e se afinam até sumir
	for i, camada in {
		{ cor = P.BRANCO, r = 0.15 + 0.04 * p, opaca = 0.8 }, { cor = P.OURO, r = 0.3 + 0.04 * p, opaca = 0.3 }, { cor = P.VERMELHO, r = 0.52 + 0.06 * p, opaca = 0.22 },
	} do
		por(camada.cor :: Color3, 0, dura + 0.25, function(parte, k)
			local s = k * (dura + 0.25)
			local subiu = 1 - (1 - math.min(s / (0.16 + 0.02 * i), 1)) ^ 3
			local afina = 1 - suave(dura - 0.2, dura + 0.25, s)
			local treme = 1 + 0.06 * math.sin(s * 43 + i * 2) + 0.05 * math.sin(s * 71 + i)
			local alto = altura * (0.94 - 0.13 * i) * subiu -- mais baixas que os cubos, que fecham o topo
			local grosso = raio * 2 * camada.r * treme * afina * (1 + 0.5 * math.exp(-s * 12))
			parte.Shape = Enum.PartType.Cylinder
			parte.Size = Vector3.new(math.max(alto, 0.05), math.max(grosso, 0.02), math.max(grosso, 0.02))
			parte.CFrame = CFrame.new(chao + Vector3.yAxis * alto / 2) * DEITADO
			parte.Color = (camada.cor :: Color3):Lerp(P.LARANJA, (frio + 0.5 * (1 - afina)))
			parte.Transparency = 1 - camada.opaca * (0.6 + 0.4 * afina)
		end)
	end

	-- O corpo: cubos que nascem na boca sem parar e sobem girando; os de dentro claros, os de fora vermelhos e com casca
	for i = 1, n(80, 230) do
		local solta = math.random()
		local fora = math.sqrt(solta)
		local giro, vai = i * 2.4, (1.6 + 2.6 * p) * (0.6 + 0.8 * math.random())
		local vida = (0.42 + 0.3 * p) * (0.8 + 0.5 * math.random())
		local nasce = math.random() ^ 1.25 * dura
		local lado = raio * (0.3 - 0.13 * solta) * (0.5 + 0.8 * math.random())
		local ate = altura * (1.05 - 0.4 * solta * math.random()) * (0.9 + 0.25 * math.random())
		local fria, gira = 0.05 + 0.14 * p + 0.38 * solta + 0.12 * math.random(), P.sorteio() * 4
		por(P.OURO, nasce, vida, function(parte, k)
			local foi = 1 - (1 - k) ^ 1.5
			local r = raio * 0.86 * fora * largura(foi)
			local angulo = giro + vai * k
			local tam = lado * math.min(k / 0.12, 1) * (1 - k ^ 2.6)
			parte.Size = Vector3.new(1, 1.7 - 0.7 * k, 1) * math.max(tam, 0.02)
			parte.CFrame = CFrame.new(chao + Vector3.new(math.cos(angulo) * r, ate * foi, math.sin(angulo) * r))
				* CFrame.Angles(gira.X * k * 0.5, gira.Y * k + angulo, gira.Z * k * 0.5)
			pintar(parte, fria + k * (0.98 - fria))
		end)
	end

	-- Fitas que sobem em espiral por fora
	for fita = 1, math.floor(1 + p * 2.6) do
		local total = n(12, 12)
		for i = 1, total do
			local nasce = 0.05 + (dura - 0.25) * i / total
			por(P.OURO, nasce, 0.5 + 0.2 * p, function(parte, k)
				local angulo = fita * TAU / 3 + nasce * 9 + k * (3.4 + 2 * p)
				local r = raio * (0.98 - 0.12 * k) * largura(k)
				local para = Vector3.new(-math.sin(angulo), 0.9 + p, math.cos(angulo))
				local fina = raio * 0.075 * math.sin(math.min(k * 1.15 + 0.05, 1) * math.pi) ^ 0.7
				parte.Size = Vector3.new(math.max(fina, 0.02), math.max(fina, 0.02), math.max(raio * 0.42 * (1 - 0.5 * k), 0.02))
				parte.CFrame = CFrame.lookAlong(chao + Vector3.new(math.cos(angulo) * r, altura * 0.86 * k, math.sin(angulo) * r), para)
				parte.Color = P.corDoFogo(math.min(0.12 + frio + 0.6 * k, 1))
			end)
		end
	end

	-- Labaredas na beira do círculo: mostram até onde queima enquanto o pilar arde
	local beira = n(22, 26)
	for i = 1, beira do
		local giro = i / beira * TAU
		local para = Vector3.new(math.cos(giro), 0, math.sin(giro))
		local alto, compasso = (0.35 + 1.9 * math.random() ^ 2) * (0.8 + 1.3 * p), 5 + math.random() * 3
		por(P.LARANJA, 0.02 + math.random() * 0.06, dura + 0.15 + math.random() * 0.25, function(parte, k)
			local bate = 0.55 + 0.45 * math.abs(math.sin(k * compasso * 2 + i * 1.9))
			local forca = math.min(k / 0.08, 1) * (1 - suave(0.7, 1, k))
			local tam = raio * (0.055 + 0.05 * (i % 3) / 2) * forca
			parte.Size = Vector3.new(math.max(tam, 0.02), math.max(alto * bate * forca, 0.02), math.max(tam * 0.8, 0.02))
			parte.CFrame = CFrame.lookAlong(chao + para * raio * 0.96 + Vector3.yAxis * parte.Size.Y / 2, para) * CFrame.Angles(0.3 * bate, 0, 0)
			parte.Color = P.corDoFogo(math.min(0.22 + frio + 0.35 * bate + 0.2 * k, 1))
		end)
	end

	-- Ondas que correm pela coluna acima
	if p > 0.35 then
		for onda = 0, math.floor(p * 3) do
			local lados = 16
			for i = 1, lados do
				local giro = i / lados * TAU
				local para = Vector3.new(math.cos(giro), 0, math.sin(giro))
				por(P.OURO, 0.03 + onda * 0.2, 0.42, function(parte, k)
					local r = raio * (0.75 + 0.55 * k)
					local fina = raio * 0.09 * (1 - k)
					parte.Size = Vector3.new(TAU * r / lados * 1.05, math.max(fina, 0.02), math.max(fina, 0.02))
					parte.CFrame = CFrame.lookAlong(chao + para * r + Vector3.yAxis * (0.4 + altura * 0.8 * (1 - (1 - k) ^ 1.6)), para)
					parte.Color = P.corDoFogo(math.min(0.1 + 0.6 * k, 1))
					parte.Transparency = 0.15 + 0.85 * k * k
				end)
			end
		end
	end

	-- Pedras que o estouro arranca
	for _ = 1, n(4, 14) do
		local giro = math.random() * TAU
		local v = Vector3.new(math.cos(giro), 0, math.sin(giro)) * raio * (0.5 + math.random() * 0.9) + Vector3.yAxis * (11 + math.random() * (9 + 16 * p))
		local lado = 0.2 + math.random() ^ 2 * (0.3 + 0.6 * p)
		local forma, gira = Vector3.new(1, 0.6 + math.random() * 0.4, 0.7 + math.random() * 0.5) * lado, P.sorteio() * 8
		local vida = 2 * v.Y / QUEDA
		por(P.TERRA:Lerp(P.FUMACA_ESCURA, math.random() * 0.5), 0, vida, function(parte, k)
			local s = k * vida
			parte.CastShadow = perto
			parte.Size = forma * (1 - math.clamp((k - 0.85) / 0.15, 0, 1) * 0.95)
			parte.CFrame = CFrame.new(chao + v * s - Vector3.yAxis * QUEDA / 2 * s * s + Vector3.yAxis * lado * 0.3) * CFrame.Angles(gira.X * s, gira.Y * s, gira.Z * s)
		end, Enum.Material.Slate)
	end

	-- Fumaça em blocos, que abre no alto e escorre para fora
	for _ = 1, n(6, 16) do
		local para, solta = P.sorteio(), math.random()
		local tamanho, giro = raio * (0.22 + 0.24 * math.random()), math.random() * 3
		por(P.FUMACA_ESCURA, 0.25 + dura * 0.85 * math.random(), 0.9 + (0.4 + 0.7 * p) * math.random(), function(parte, k)
			local alto = altura * (0.62 + 0.4 * solta) + raio * 0.7 * k
			local r = raio * (0.35 + 0.75 * k)
			parte.Size = Vector3.one * tamanho * (0.6 + k * 0.9)
			parte.CFrame = CFrame.new(chao + Vector3.new(para.X * r, alto, para.Z * r)) * CFrame.Angles(giro + k, giro * 2 + k * 1.4, 0)
			parte.Color = P.FUMACA_ESCURA:Lerp(P.FUMACA_CLARA, k)
			parte.Transparency = 1 - (0.3 + 0.22 * p) * math.min(k / 0.2, 1) * (1 - k)
		end, Enum.Material.SmoothPlastic)
	end

	if not noMundo then
		tocar(pai, pedacos)
		return dura
	end

	-- No mundo, por cima dos cubos: chamas, fumaça, brasas, poeira e a luz com sombra
	local corpo = P.cubo(pai, P.BRANCO)
	corpo.Transparency = 1
	corpo.Size = Vector3.new(raio * 0.9, altura * 0.75, raio * 0.9)
	corpo.CFrame = CFrame.new(chao + Vector3.yAxis * altura * 0.4)
	local fogo = P.chamas(corpo, raio * (0.55 + 0.25 * p), NumberRange.new(0.3, 0.5 + 0.3 * p), NumberRange.new(altura * 0.5, altura))
	fogo.EmissionDirection, fogo.SpreadAngle, fogo.Drag = Enum.NormalId.Top, Vector2.new(9, 9), 1.5
	-- Menos claras que as da explosão: aqui são muitas, uma sobre a outra, e tudo viraria uma mancha branca
	fogo.Brightness, fogo.LightEmission = 1, 0.55
	fogo.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 1) })
	fogo.Color = ColorSequence.new(P.LARANJA, P.VERMELHO)
	fogo.Rate, fogo.Enabled = n(35, 75), true
	fogo:Emit(n(8, 20))
	local faiscas = P.brasas(corpo, NumberRange.new(0.9, 1.6 + 1.4 * p), NumberRange.new(raio, raio * (2 + 1.6 * p)))
	faiscas.Rate, faiscas.Enabled = n(30, 120), true
	faiscas:Emit(n(10, 50))
	local topo = Instance.new("Attachment")
	topo.Position = Vector3.new(0, altura * 0.5, 0)
	topo.Parent = corpo
	local sobe = P.fumaca(topo, raio * (0.7 + 0.5 * p), NumberRange.new(1.2, 1.8 + 1.4 * p), NumberRange.new(raio * 0.4, raio), 0.35 + 0.4 * p)
	sobe.Rate, sobe.Enabled = n(10, 26), true
	for i = 1, 8 do
		local lado = Instance.new("Attachment")
		lado.CFrame = CFrame.new(0, 0.5 - altura * 0.4, 0) * CFrame.Angles(0, i / 8 * TAU, 0)
		lado.Parent = corpo
		local poeira = P.fumaca(lado, raio * 0.34, NumberRange.new(0.6, 1.1 + 0.5 * p), NumberRange.new(raio * 2.4, raio * 3.6), 0.3 + 0.35 * p)
		poeira.EmissionDirection = Enum.NormalId.Front
		poeira.SpreadAngle = Vector2.new(6, 24)
		poeira.Acceleration = Vector3.new(0, 1, 0)
		poeira.Color = ColorSequence.new(P.POEIRA)
		poeira:Emit(math.ceil(n(2, 3)))
	end
	local lampada = Instance.new("Attachment")
	lampada.Position = Vector3.new(0, 4 + 2 * p - altura * 0.4, 0)
	lampada.Parent = corpo
	local luz = Instance.new("PointLight")
	luz.Range, luz.Shadows = math.min(raio * (4 + 3 * p), 60), Ajustes.ligado("LuzAvancada")
	luz.Brightness, luz.Color = 0, P.BRANCO
	luz.Parent = lampada
	local respira, acesa = 1, true
	tocar(pai, pedacos, function(t)
		if t < dura + 0.4 then
			respira += (0.8 + 0.4 * math.random() - respira) * 0.25
			local arde = 1 - suave(dura - 0.25, dura + 0.4, t)
			luz.Brightness = (3 + 5 * p) * math.exp(-t * 7) + (1.4 + 2.4 * p) * arde * respira
			luz.Color = P.BRANCO:Lerp(P.LUZ, math.min(t / 0.3, 1))
		else
			luz.Enabled = false
		end
		if acesa and t >= dura - 0.1 then
			acesa = false
			fogo.Enabled, faiscas.Enabled, sobe.Enabled = false, false, false
			Debris:AddItem(corpo, 3.5) -- as partículas já soltas terminam
		end
		return t < dura + 0.4
	end)
	return dura
end

return PilarDeFogo
