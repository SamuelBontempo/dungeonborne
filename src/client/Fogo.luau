--!strict
-- Fogo: o visual da bola de fogo, em cubinhos acesos como o resto do jogo: a bola na mão e no ar (com o rastro dela) e a
-- explosão. Só desenho: onde e quando são de quem chama. "pai" é o workspace ou a vitrine do menu (ViewportFrame).
-- No jogo o Neon clareia tudo: as cores aqui são mais escuras e laranjas do que aparecem.
-- Por cima dos cubinhos vão chamas, fumaça e brasas de partículas, que dão o volume (a vitrine do menu não as desenha).
-- "poder" (0 a 1) é o quanto a Inteligência de quem lança pesa no visual: ver Magias.poder.
-- A quantidade segue a opção "Partículas" dos gráficos, e as sombras da luz, a "Iluminação avançada".

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any

local BRANCO, OURO = Color3.fromHex("FFE7A0"), Color3.fromHex("FF9E2C")
local LARANJA, VERMELHO, BRASA = Color3.fromHex("F9630F"), Color3.fromHex("D23A0E"), Color3.fromHex("5A1610")
local FUMACA_CLARA, FUMACA_ESCURA = Color3.fromHex("5E5552"), Color3.fromHex("2B2524")
local POEIRA = Color3.fromHex("8C7C69")
local CASCA, TERRA = Color3.fromHex("8A3213"), Color3.fromHex("5E4E40")
local QUEIMADO = Color3.fromHex("1B1614")
local LUZ = Color3.fromHex("FF8A35")
local QUANTOS = { Poucas = 0.55, Normais = 1, Muitas = 1.5 }

local APAGA = 0.7 -- idade em que um pedaço de fogo deixa de brilhar
local FRIO = 0.2 -- quanto o fogo de quem não tem poder já nasce adiantado para o vermelho

-- A bola pronta, sem poder nenhum e com todo ele
local RAIO = { 0.36, 0.74 }
local CHAMAS, FAGULHAS = { 5, 13 }, { 3, 11 } -- em volta dela
local ENTRE_RASTROS = 0.85 -- studs entre um cubinho do rastro e o seguinte
local VIDA_RASTRO = { 0.32, 0.6 }
local BRILHO, ALCANCE_LUZ = { 0.9, 2.6 }, { 10, 22 } -- da luz na mão

local TAU = math.pi * 2

type Efeito = { andar: (dt: number) -> boolean } -- false = acabou

local Fogo = {}
local efeitos: { [Efeito]: boolean } = {}

local function quantos(n: number): number
	return math.max(math.round(n * (QUANTOS[Ajustes.valor("Particulas")] or 1)), 1)
end

-- Criar as centenas de peças de uma explosão num quadro só dava um engasgo na hora do impacto. As usadas no mundo voltam
-- para a reserva, e enquanto a bola está na mão ela se enche aos poucos
local RESERVA, POR_QUADRO = 360, 10
local GUARDADAS = CFrame.new(0, -300, 0)
local reserva: { Part } = {}

local function nova(pai: Instance): Part
	local parte = Instance.new("Part")
	parte.Name = "Fogo"
	parte.Anchored = true
	parte.CanCollide = false
	parte.CanTouch = false
	parte.CanQuery = false
	parte.CastShadow = false
	parte.TopSurface = Enum.SurfaceType.Smooth
	parte.BottomSurface = Enum.SurfaceType.Smooth
	parte.Material = Enum.Material.Neon
	parte.Size = Vector3.one * 0.05
	parte.CFrame = GUARDADAS
	parte.Parent = pai
	return parte
end

local function cubo(pai: Instance, cor: Color3, material: Enum.Material?): Part
	local parte = (if pai == workspace then table.remove(reserva) else nil) or nova(pai)
	parte.Shape = Enum.PartType.Block
	parte.CastShadow = false
	parte.Transparency = 0
	parte.Material = material or Enum.Material.Neon
	parte.Color = cor
	parte.Size = Vector3.one * 0.05
	return parte
end

-- Acabou de usar. As que levam luz ou partículas não servem para outra coisa
local function largar(parte: BasePart)
	if parte.Parent == workspace and parte:IsA("Part") and #reserva < RESERVA and #parte:GetChildren() == 0 then
		parte.Transparency = 1
		parte.CFrame = GUARDADAS
		table.insert(reserva, parte)
	else
		parte:Destroy()
	end
end

local function encher(ate: number)
	efeitos[{ andar = function()
		for _ = 1, POR_QUADRO do
			if #reserva >= math.min(ate, RESERVA) then
				return false
			end
			local parte = nova(workspace)
			parte.Transparency = 1
			table.insert(reserva, parte)
		end
		return true
	end }] = true
end

local function entre(faixa: { number }, k: number): number
	return faixa[1] + (faixa[2] - faixa[1]) * k
end

local function luzEm(parte: BasePart, brilho: number, alcance: number, sombra: boolean): PointLight?
	if not parte:IsDescendantOf(workspace) then
		return nil -- na vitrine do menu não há luz
	end
	local luz = Instance.new("PointLight")
	luz.Color = LUZ
	luz.Brightness = brilho
	luz.Range = alcance
	luz.Shadows = sombra
	luz.Parent = parte
	return luz
end

-- Do branco ao carvão, pela idade de 0 a 1
local function corDoFogo(idade: number): Color3
	if idade < 0.22 then
		return BRANCO:Lerp(OURO, idade / 0.22)
	elseif idade < 0.5 then
		return OURO:Lerp(LARANJA, (idade - 0.22) / 0.28)
	elseif idade < 0.78 then
		return LARANJA:Lerp(VERMELHO, (idade - 0.5) / 0.28)
	end
	return VERMELHO:Lerp(BRASA, (idade - 0.78) / 0.22)
end

local function sorteio(): Vector3
	local giro, alto = math.random() * TAU, math.random() * 2 - 1
	local lado = math.sqrt(1 - alto * alto)
	return Vector3.new(math.cos(giro) * lado, alto, math.sin(giro) * lado)
end

--------------------------------------------------------------------------------
-- PARTÍCULAS
--------------------------------------------------------------------------------

local FOGO_TEXTURA, FUMACA_TEXTURA = "rbxasset://textures/particles/fire_main.dds", "rbxasset://textures/particles/smoke_main.dds"
local PONTO_TEXTURA = "rbxasset://textures/whiteCircle.png"
local COR_FOGO = ColorSequence.new({
	ColorSequenceKeypoint.new(0, BRANCO), ColorSequenceKeypoint.new(0.25, OURO),
	ColorSequenceKeypoint.new(0.6, LARANJA), ColorSequenceKeypoint.new(1, VERMELHO),
})
local COR_BRASA = ColorSequence.new(OURO, VERMELHO)
local COR_FUMACA = ColorSequence.new(FUMACA_ESCURA, FUMACA_CLARA)

-- { tempo, valor } em sequência
local function curva(...: { number }): NumberSequence
	local pontos = {}
	for _, par in { ... } do
		table.insert(pontos, NumberSequenceKeypoint.new(par[1], par[2]))
	end
	return NumberSequence.new(pontos)
end

local function emissor(pai: Instance, propriedades: { [string]: any }): ParticleEmitter
	local novo = Instance.new("ParticleEmitter")
	novo.Enabled = false
	novo.Rotation = NumberRange.new(0, 360)
	for nome, valor in propriedades do
		(novo :: any)[nome] = valor
	end
	novo.Parent = pai
	return novo
end

local function chamas(pai: Instance, tamanho: number, vida: NumberRange, rapidez: NumberRange): ParticleEmitter
	return emissor(pai, {
		Texture = FOGO_TEXTURA, Color = COR_FOGO, LightEmission = 1, LightInfluence = 0, Brightness = 2.2,
		Size = curva({ 0, tamanho * 0.45 }, { 0.25, tamanho }, { 1, tamanho * 0.3 }), Transparency = curva({ 0, 0.25 }, { 0.5, 0.5 }, { 1, 1 }),
		Lifetime = vida, Speed = rapidez, Drag = 5, SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(-140, 140),
		Acceleration = Vector3.new(0, 9, 0),
	})
end

local function fumaca(pai: Instance, tamanho: number, vida: NumberRange, rapidez: NumberRange, opaca: number): ParticleEmitter
	return emissor(pai, {
		Texture = FUMACA_TEXTURA, Color = COR_FUMACA, LightEmission = 0, LightInfluence = 1,
		Size = curva({ 0, tamanho * 0.35 }, { 0.3, tamanho * 0.8 }, { 1, tamanho * 1.3 }), Transparency = curva({ 0, 1 }, { 0.15, 1 - opaca }, { 0.5, 1 - opaca * 0.6 }, { 1, 1 }),
		Lifetime = vida, Speed = rapidez, Drag = 3, SpreadAngle = Vector2.new(180, 180), RotSpeed = NumberRange.new(-35, 35),
		Acceleration = Vector3.new(0.6, 5, 0),
	})
end

local function brasas(pai: Instance, vida: NumberRange, rapidez: NumberRange): ParticleEmitter
	return emissor(pai, {
		Texture = PONTO_TEXTURA, Color = COR_BRASA, LightEmission = 1, LightInfluence = 0, Brightness = 4,
		Size = curva({ 0, 0.13 }, { 0.6, 0.09 }, { 1, 0 }), Transparency = NumberSequence.new(0),
		Lifetime = vida, Speed = rapidez, Drag = 2.4, SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(1.2, 3.5, 0.6),
	})
end

-- De uma vez só: labaredas, a fumaça que sobe, a poeira rente ao chão e as brasas que ficam no ar
local function particulasDaExplosao(foco: BasePart, raio: number, chao: number?, p: number, n: (number, number) -> number)
	chamas(foco, raio * (0.4 + 0.3 * p), NumberRange.new(0.35, 0.7 + 0.5 * p), NumberRange.new(raio * 0.8, raio * (2 + 1.4 * p))):Emit(n(14, 44))
	brasas(foco, NumberRange.new(1, 1.6 + 1.6 * p), NumberRange.new(raio * 0.5, raio * (1.8 + p))):Emit(n(12, 60))
	local sobe = fumaca(foco, raio * (0.4 + 0.4 * p), NumberRange.new(1.4, 1.9 + 2 * p), NumberRange.new(raio * 0.2, raio * (0.9 + 0.5 * p)), 0.4 + 0.45 * p)
	task.delay(0.12, function()
		if sobe.Parent then
			sobe:Emit(n(7, 27))
		end
	end)
	if chao then
		-- A poeira que a onda de choque empurra: corre rente ao chão para todos os lados
		for i = 1, 8 do
			local lado = Instance.new("Attachment")
			lado.CFrame = foco.CFrame:ToObjectSpace(CFrame.new(foco.Position.X, chao + 0.5, foco.Position.Z)) * CFrame.Angles(0, i / 8 * TAU, 0)
			lado.Parent = foco
			local poeira = fumaca(lado, raio * 0.3, NumberRange.new(0.6, 1.1 + 0.5 * p), NumberRange.new(raio * 2.2, raio * 3.2), 0.3 + 0.35 * p)
			poeira.EmissionDirection = Enum.NormalId.Front
			poeira.SpreadAngle = Vector2.new(6, 24)
			poeira.Acceleration = Vector3.new(0, 1, 0)
			poeira.Color = ColorSequence.new(POEIRA)
			poeira:Emit(math.ceil(n(2, 3)))
		end
	end
end

--------------------------------------------------------------------------------
-- BOLA
--------------------------------------------------------------------------------

type Rastro = { parte: Part, idade: number, de: Vector3, sobe: Vector3, tamanho: number }

local Bola = {}
Bola.__index = Bola

-- As partículas já soltas terminam sozinhas
local function calar(self: any)
	if self.sopro and self.sopro.Parent then
		for _, coisa in self.sopro:GetChildren() do
			if coisa:IsA("ParticleEmitter") then
				coisa.Enabled = false
			end
		end
		Debris:AddItem(self.sopro, 2)
	end
end

-- forma: 0 = só fagulhas vindo de fora, 1 = pronta
function Bola.por(self: any, onde: Vector3, forma: number)
	self.onde, self.forma = onde, forma
end

-- Voando: o rastro começa a sair
function Bola.voar(self: any, velocidade: Vector3)
	self.velocidade = velocidade
	self.ultimoRastro = self.onde
end

-- Some aos poucos; o rastro que já saiu termina sozinho
function Bola.apagar(self: any)
	self.apagando = true
	calar(self)
end

-- Some já: a explosão toma o lugar dela
function Bola.sumir(self: any)
	self.apagando, self.vida = true, 0
	calar(self)
end

local function andarBola(self: any, dt: number): boolean
	self.tempo += dt
	if self.apagando then
		self.vida = math.max(self.vida - dt / 0.16, 0)
	end
	local t, vida = self.tempo, self.vida
	local onde: Vector3?, forma = self.onde, self.forma
	if onde and vida > 0 then
		local rapidez = if self.velocidade then self.velocidade.Magnitude else 0
		local reto = if rapidez > 1 then CFrame.lookAlong(onde, self.velocidade) else CFrame.new(onde)
		local comprida = if rapidez > 1 then 1.35 else 1
		-- Pronta, ela estala: cresce um pouco além e volta
		local cheia = math.clamp((forma - 0.15) / 0.85, 0, 1)
		cheia = cheia * cheia * (3 - 2 * cheia) * (1 + 0.28 * math.sin(math.clamp((forma - 0.7) / 0.3, 0, 1) * math.pi))
		local pulsa = 1 + 0.06 * math.sin(t * 17) + 0.04 * math.sin(t * 29)
		local lado = self.raio * cheia * pulsa * vida
		local miolo, meio, halo = self.miolo, self.meio, self.halo
		miolo.Size = Vector3.one * math.max(lado * 0.95, 0.02)
		miolo.CFrame = reto * CFrame.Angles(t * 3.1, t * 4.3, 0)
		meio.Size = Vector3.new(1, 1, comprida) * math.max(lado * 1.3, 0.02)
		meio.CFrame = reto * CFrame.Angles(0, 0, t * 5) * CFrame.Angles(if rapidez > 1 then 0 else t * 2.2, 0, 0)
		halo.Size = Vector3.new(1, 1, comprida) * math.max(lado * 1.9, 0.02)
		halo.CFrame = reto * CFrame.Angles(0, 0, -t * 3.4) * CFrame.Angles(if rapidez > 1 then 0 else t * 1.7, 0, 0)
		-- Línguas: nascem na superfície, sobem (ou ficam para trás no voo) e encolhem
		for i, parte in self.chamas do
			local volta = t * 2.1 + i * 0.618
			local idade = volta % 1
			local giro = i * 2.4 + math.floor(volta) * 1.7
			local raio = lado * (1.05 - 0.55 * idade)
			local fora = Vector3.new(math.cos(giro) * raio, 0, math.sin(giro) * raio)
			local foge = if rapidez > 1 then Vector3.new(fora.X, fora.Z, idade * lado * 4.2) else Vector3.new(fora.X, (idade * 2.3 - 0.45) * lado, fora.Z)
			parte.Size = Vector3.one * math.max(lado * 1.05 * (1 - idade), 0.02)
			parte.CFrame = reto * CFrame.new(foge) * CFrame.Angles(giro + t * 3, t * 2, 0)
			parte.Color = corDoFogo(math.min(0.28 + self.frio + idade * 0.7, 1))
		end
		-- Fagulhas: enquanto ela se forma vêm de longe para dentro; depois escapam para cima
		for i, parte in self.fagulhas do
			local volta = t * (if forma < 1 then 2.6 else 1.1) + i * 0.381
			local idade = volta % 1
			local giro = i * 2.1 + math.floor(volta) * 2.7 + idade * 3.5
			local longe = if forma < 1 then (1 - idade) * (1.4 + self.poder) else self.raio * 0.7 + idade * 0.55
			local alto = if forma < 1 then math.sin(giro * 1.3) * longe * 0.7 else idade * 1.7
			parte.Size = Vector3.one * math.max((if forma < 1 then 0.05 + 0.09 * idade else 0.11 * (1 - idade)) * vida, 0.02)
			parte.CFrame = CFrame.new(onde + Vector3.new(math.cos(giro) * longe, alto, math.sin(giro) * longe)) * CFrame.Angles(giro, giro, 0)
			parte.Color = OURO:Lerp(LARANJA, idade)
		end
		if self.sopro then
			self.sopro.CFrame = CFrame.new(onde)
			local pronta = forma > 0.6 and not self.apagando
			self.fogoSolto.Enabled, self.brasasSoltas.Enabled = pronta, pronta
			self.fumacaSolta.Enabled = pronta and rapidez > 1
		end
		if self.luz then
			self.luz.Brightness = self.brilho * cheia * vida * (1 + 0.12 * math.sin(t * 13) + 0.08 * math.sin(t * 23))
		end
		if rapidez > 1 and not self.apagando then
			local para = onde - self.ultimoRastro
			local passos = math.floor(para.Magnitude / self.entreRastros)
			for i = 1, math.min(passos, 12) do
				local ali = self.ultimoRastro + para.Unit * self.entreRastros * i
				local espalha = sorteio()
				table.insert(self.rastro, {
					parte = cubo(self.pai, OURO), idade = 0, de = ali + espalha * 0.16,
					sobe = espalha * 0.9 + Vector3.yAxis * 1.3 + self.velocidade * 0.07, tamanho = self.raio * (0.9 + math.random() * 0.6),
				} :: Rastro)
			end
			if passos > 0 then
				self.ultimoRastro += para.Unit * self.entreRastros * passos
			end
		end
	end
	if vida <= 0 and self.miolo.Parent then
		for _, parte in self.partes do
			largar(parte)
		end
	end
	for i = #self.rastro, 1, -1 do
		local pedaco: Rastro = self.rastro[i]
		pedaco.idade += dt / self.vidaRastro
		if pedaco.idade >= 1 then
			largar(pedaco.parte)
			table.remove(self.rastro, i)
		else
			local k = pedaco.idade
			pedaco.parte.Size = Vector3.one * math.max(pedaco.tamanho * (1 - k) ^ 1.2, 0.02)
			pedaco.parte.CFrame = CFrame.new(pedaco.de + pedaco.sobe * k) * CFrame.Angles(k * 4, i + k * 3, 0)
			pedaco.parte.Color = corDoFogo(math.min(0.15 + self.frio + k * 0.85, 1))
		end
	end
	return vida > 0 or #self.rastro > 0
end

-- Cresce entre as mãos conforme "forma"; fica onde por() mandar. Com pouco poder é pequena, avermelhada e rala; com muito,
-- grande, de miolo branco e com a mão inteira iluminada
function Fogo.bola(pai: Instance, poder: number): any
	local p = math.clamp(poder, 0, 1)
	local frio = FRIO * (1 - p)
	local self = setmetatable({
		pai = pai, tempo = math.random() * 10, vida = 1, forma = 0, rastro = {}, chamas = {}, fagulhas = {},
		poder = p, frio = frio, raio = entre(RAIO, p), brilho = entre(BRILHO, p), vidaRastro = entre(VIDA_RASTRO, p),
		miolo = cubo(pai, corDoFogo(frio)), meio = cubo(pai, corDoFogo(0.34 + frio)), halo = cubo(pai, corDoFogo(0.5 + frio)),
		entreRastros = ENTRE_RASTROS / (QUANTOS[Ajustes.valor("Particulas")] or 1),
	}, Bola) :: any
	-- Uma dentro da outra: as de fora deixam ver o miolo
	self.meio.Transparency, self.halo.Transparency = 0.25, 0.68
	self.partes = { self.miolo, self.meio, self.halo }
	for _ = 1, quantos(entre(CHAMAS, p)) do
		local parte = cubo(pai, LARANJA)
		table.insert(self.chamas, parte)
		table.insert(self.partes, parte)
	end
	for _ = 1, quantos(entre(FAGULHAS, p)) do
		local parte = cubo(pai, OURO)
		table.insert(self.fagulhas, parte)
		table.insert(self.partes, parte)
	end
	if pai == workspace then
		encher(quantos(80 + 190 * p))
		-- Numa peça à parte, que fica um pouco mais que a bola
		local sopro = cubo(pai, OURO)
		sopro.Transparency = 1
		self.sopro = sopro
		self.fogoSolto = chamas(sopro, self.raio * 1.5, NumberRange.new(0.2, 0.3 + 0.2 * p), NumberRange.new(0.2, 1))
		self.fogoSolto.Rate = quantos(14 + 34 * p)
		self.brasasSoltas = brasas(sopro, NumberRange.new(0.5, 0.8 + 0.8 * p), NumberRange.new(0.8, 2 + 2 * p))
		self.brasasSoltas.Rate = quantos(5 + 28 * p)
		self.fumacaSolta = fumaca(sopro, 0.8 + 1.1 * p, NumberRange.new(0.5, 0.8 + 0.6 * p), NumberRange.new(0.2, 0.8), 0.2 + 0.25 * p)
		self.fumacaSolta.Rate = quantos(20 + 40 * p)
		sopro.CFrame = CFrame.new(0, -500, 0)
	end
	for _, parte in self.partes do
		parte.CFrame = CFrame.new(0, -500, 0) -- até o primeiro por()
	end
	self.luz = luzEm(self.miolo, 0, entre(ALCANCE_LUZ, p), false)
	efeitos[{ andar = function(dt)
		return andarBola(self, dt)
	end }] = true
	return self
end

--------------------------------------------------------------------------------
-- EXPLOSÃO
--------------------------------------------------------------------------------

local LONGE = 90 -- studs: além disso a explosão usa metade das peças
local QUEDA = 34 -- gravidade das pedras e das fagulhas

type Pedaco = { parte: BasePart, nasce: number, vida: number, mover: (parte: any, k: number) -> () }

-- "raio" é o alcance do dano: o anel no chão para exatamente nele. "chao" = altura do chão ali embaixo, ou nil se é longe.
-- "poder" (0 a 1, de Magias.poder) é o peso dela: com pouco é um estouro ralo e avermelhado, com muito vem a cúpula de
-- choque, os estouros em cadeia, a coluna de fogo e o chão rachado.
function Fogo.explodir(pai: Instance, ponto: Vector3, raio: number, chao: number?, poder: number)
	local p = math.clamp(poder, 0, 1)
	local noMundo = pai == workspace
	local perto = not noMundo or (workspace.CurrentCamera.CFrame.Position - ponto).Magnitude < LONGE
	local function n(base: number, aMais: number): number
		return quantos((base + aMais * p) * (if perto then 1 else 0.5))
	end
	local function cor(idade: number): Color3
		return corDoFogo(math.min(idade + FRIO * (1 - p), 1))
	end
	-- O fogo que esfria perde o brilho: vira uma casca escura, que recebe a luz do que ainda queima
	local function pintar(parte: Part, idade: number)
		idade = math.min(idade + FRIO * (1 - p), 1)
		local apagado = idade > APAGA
		local material = if apagado then Enum.Material.SmoothPlastic else Enum.Material.Neon
		if parte.Material ~= material then
			parte.Material = material
		end
		parte.Color = if apagado then CASCA:Lerp(FUMACA_ESCURA, (idade - APAGA) / (1 - APAGA)) else corDoFogo(idade)
	end
	local pedacos: { Pedaco } = {}
	local function por(parte: BasePart, nasce: number, vida: number, mover: (any, number) -> ())
		parte.Transparency = 1
		parte.CFrame = CFrame.new(ponto)
		table.insert(pedacos, { parte = parte, nasce = nasce, vida = vida, mover = mover })
	end
	-- Um estouro: cubos quentes que abrem de uma vez, freiam, sobem rolando e escurecem de fora para dentro
	local function estouro(onde: Vector3, tamanho: number, quantas: number, atraso: number, dura: number)
		for _ = 1, quantas do
			local para = sorteio()
			if chao and para.Y < -0.1 then
				para = Vector3.new(para.X, -para.Y * 0.6, para.Z)
			end
			local solta = math.random()
			local longe, lado = tamanho * (0.16 + 0.6 * solta), tamanho * (0.3 - 0.17 * solta) * (0.75 + 0.5 * math.random())
			local fria = 0.34 * solta - 0.06 + 0.14 * math.random() -- o miolo fica claro, e as pontas já saem vermelhas
			local giro, sobe = sorteio() * 3.4, tamanho * (0.1 + math.random() * (0.2 + 0.25 * p))
			por(cubo(pai, OURO), atraso + math.random() * 0.05, dura * (0.6 + math.random() * 0.55), function(parte, k)
				local foi = 1 - (1 - k) ^ 4
				parte.Size = Vector3.one * math.max(lado * math.min(k / 0.1, 1) * (1 - k * k) ^ 1.1, 0.02)
				parte.CFrame = CFrame.new(onde + para * longe * foi + Vector3.yAxis * sobe * k) * CFrame.Angles(giro.X * k, giro.Y * k, giro.Z * k)
				pintar(parte, fria + k * (1.02 - fria))
				parte.Transparency = 0
			end)
		end
	end

	-- Clarão: cubos girados que estouram e somem quase na hora
	for i = 0, 1 do
		local giro = CFrame.Angles(0.6 * i, 0.8 * i, 0.5)
		por(cubo(pai, BRANCO), 0, 0.1 + 0.08 * p, function(parte, k)
			parte.Size = Vector3.one * raio * (0.3 + 0.32 * p) * (0.7 + 0.5 * (1 - (1 - k) ^ 3))
			parte.CFrame = CFrame.new(ponto) * giro
			parte.Color = BRANCO:Lerp(OURO, k)
			parte.Transparency = 0.1 + 0.9 * k * k
		end)
	end

	estouro(ponto, raio * (0.85 + 0.15 * p), n(16, 26), 0, 0.6 + 0.4 * p)
	-- Em cadeia: outros estouros menores em volta, um depois do outro
	for i = 1, math.floor(p * 5) do
		local giro = i * 2.4 + math.random()
		local ali = ponto + Vector3.new(math.cos(giro), 0.25 + 0.5 * math.random(), math.sin(giro)) * raio * 0.5
		local atraso = 0.07 + i * 0.05
		estouro(ali, raio * 0.42, n(3, 4), atraso, 0.65)
		por(cubo(pai, BRANCO), atraso, 0.1, function(parte, k)
			parte.Size = Vector3.one * raio * 0.26 * (0.6 + k * 0.5)
			parte.CFrame = CFrame.new(ali) * CFrame.Angles(giro, giro, 0)
			parte.Transparency = 0.15 + 0.85 * k
		end)
	end

	-- Coluna: o fogo sobe, abre no alto e vira fumaça
	local altura = raio * (0.4 + 1.1 * p)
	for i = 1, n(3, 17) do
		local solta, giro = math.random(), i * 2.4
		local lado = raio * (0.13 + 0.12 * math.random()) * (0.8 + 0.3 * p)
		por(cubo(pai, OURO), 0.04 + 0.32 * solta, 0.75 + 0.5 * p * math.random(), function(parte, k)
			local foi = 1 - (1 - k) ^ 2.2
			-- Estreita no meio e aberta em cima, como um cogumelo
			local abre = raio * (0.1 + 0.34 * math.clamp((foi - 0.45) / 0.55, 0, 1) ^ 1.5) * (1 - 0.4 * solta)
			parte.Size = Vector3.one * math.max(lado * math.min(k / 0.12, 1) * (1.15 - 0.3 * solta) * (1 - k ^ 3), 0.02)
			parte.CFrame = CFrame.new(ponto + Vector3.new(math.cos(giro + k) * abre, altura * foi * (1 - 0.35 * solta), math.sin(giro + k) * abre)) * CFrame.Angles(k * 3 + i, i, k * 2)
			pintar(parte, 0.1 + k * 0.95)
			parte.Transparency = 0
		end)
	end

	-- Cúpula de choque: só um contorno que passa por cima de tudo até a beira do dano
	if p > 0.2 then
		local cupula = cubo(pai, OURO, Enum.Material.ForceField)
		cupula.Shape = Enum.PartType.Ball
		por(cupula, 0, 0.26 + 0.1 * p, function(parte, k)
			parte.Size = Vector3.one * raio * 2 * (0.2 + 0.85 * (1 - (1 - k) ^ 2.6))
			parte.CFrame = CFrame.new(ponto)
			parte.Color = BRANCO:Lerp(LARANJA, k)
			parte.Transparency = (1 - 0.7 * p) + 0.7 * p * k
		end)
	end

	if chao then
		local embaixo = Vector3.new(ponto.X, chao, ponto.Z)
		-- Anel rente ao chão, que mostra até onde queima
		local total = n(20, 16)
		for i = 1, total do
			local giro = i / total * TAU
			local para = Vector3.new(math.cos(giro), 0, math.sin(giro))
			local alto, largo, fria = 0.35 + math.random() ^ 2 * (0.9 + 2 * p), 0.07 + math.random() * 0.08, math.random() * 0.4
			por(cubo(pai, OURO), 0.02 + math.random() * 0.04, 0.45 + (0.25 + 0.2 * p) * math.random(), function(parte, k)
				local foi = 1 - (1 - math.min(k / 0.55, 1)) ^ 2.8
				local some = 1 - math.clamp((k - 0.45) / 0.55, 0, 1)
				local lado = raio * largo * some
				parte.Size = Vector3.new(math.max(lado * 1.25, 0.02), math.max(alto * some * (0.4 + math.sin(math.min(k * 2, 1) * math.pi) * 0.9), 0.02), math.max(lado, 0.02))
				local ali = embaixo + para * raio * (0.12 + 0.88 * foi)
				parte.CFrame = CFrame.lookAlong(ali + Vector3.yAxis * parte.Size.Y / 2, para)
				parte.Color = cor(0.08 + fria + k * (0.8 - fria))
				parte.Transparency = 0
			end)
		end

		-- Chão queimado: grossa, para passar por cima da terra e das lajes, que são só enfeite e não entram no "chao"
		local marca = cubo(pai, QUEIMADO, Enum.Material.Slate) -- fosco: liso ele espelharia o céu
		marca.Shape = Enum.PartType.Cylinder
		por(marca, 0.05, 3 + 3 * p, function(parte, k)
			local lado = raio * (1 + 0.45 * p) * math.min(k / 0.03, 1)
			parte.Size = Vector3.new(0.2, lado, lado)
			parte.CFrame = CFrame.new(embaixo + Vector3.yAxis * 0.1) * CFrame.Angles(0, 0, math.pi / 2)
			parte.Transparency = 0.5 - 0.2 * p + (0.5 + 0.2 * p) * math.clamp((k - 0.5) / 0.5, 0, 1)
		end)
		-- Rachaduras acesas, em dois trechos quebrados, que esfriam devagar
		local rachas = if p > 0.12 then n(2, 9) else 0
		for i = 1, rachas do
			local giro = i / rachas * TAU + math.random() * 0.4
			local de, fina = embaixo + Vector3.yAxis * 0.21, 0.1 + 0.16 * p * (0.5 + math.random() * 0.5)
			local esfria = 1.6 + 2.4 * p * (0.6 + 0.4 * math.random())
			for trecho = 1, 2 do
				local para = Vector3.new(math.cos(giro), 0, math.sin(giro))
				local comprido = raio * (0.2 + 0.2 * math.random()) * (0.7 + 0.4 * p)
				local origem, larga = de, fina / trecho
				por(cubo(pai, OURO), 0.03 * trecho, esfria, function(parte, k)
					local cresce = math.min(k * esfria / 0.12, 1)
					parte.Size = Vector3.new(math.max(larga * (1 - k * k), 0.02), 0.05, comprido * cresce)
					parte.CFrame = CFrame.lookAlong(origem + para * comprido * cresce / 2, para)
					parte.Color = cor(0.25 + 0.75 * k + 0.05 * math.sin(k * 40 + i))
					parte.Transparency = math.clamp((k - 0.8) / 0.2, 0, 1)
				end)
				de += para * comprido * 0.98
				giro += (if math.random() < 0.5 then -1 else 1) * (0.35 + math.random() * 0.4)
			end
		end
		-- Chamas que demoram a apagar
		for i = 1, n(3, 7) do
			local giro, longe = i * 2.4 + math.random(), raio * (0.1 + 0.5 * math.random())
			local ali = embaixo + Vector3.new(math.cos(giro), 0, math.sin(giro)) * longe
			local tamanho = (0.4 + math.random() * 0.4) * (0.8 + 0.7 * p)
			for j = 1, 2 do
				por(cubo(pai, LARANJA), 0.18 + math.random() * 0.1, (0.9 + math.random() * 0.8) * (1 + p), function(parte, k)
					local idade = (k * 5 * (1 + p) + j * 0.5 + i * 0.37) % 1
					local forca = tamanho * (1 - k)
					parte.Size = Vector3.one * math.max(forca * (1 - idade), 0.02)
					parte.CFrame = CFrame.new(ali + Vector3.yAxis * (0.1 + idade * forca * 2.4)) * CFrame.Angles(idade * 2, i + idade, 0)
					parte.Color = cor(0.2 + idade * 0.6)
					parte.Transparency = 0
				end)
			end
		end
		-- Pedras e torrões, que voam, quicam uma vez e somem
		for _ = 1, n(3, 11) do
			local giro = math.random() * TAU
			local v = Vector3.new(math.cos(giro), 0, math.sin(giro)) * raio * (0.4 + math.random() * 0.7) + Vector3.yAxis * (9 + math.random() * (7 + 9 * p))
			local lado = 0.18 + math.random() ^ 2 * (0.3 + 0.55 * p)
			local forma = Vector3.new(1, 0.6 + math.random() * 0.4, 0.7 + math.random() * 0.5) * lado
			local cai, gira = 2 * v.Y / QUEDA, sorteio() * 9
			local vida = cai + 0.9 + math.random() * 0.5
			local pedra = cubo(pai, TERRA:Lerp(FUMACA_ESCURA, math.random() * 0.5), Enum.Material.Slate)
			pedra.CastShadow = perto
			por(pedra, 0, vida, function(parte, k)
				local s = k * vida
				local voa = math.min(s, cai)
				local pulo = math.clamp((s - cai) / 0.3, 0, 1)
				local ali = embaixo + v * Vector3.new(1, 0, 1) * (voa + 0.12 * pulo)
				local alto = v.Y * voa - QUEDA / 2 * voa * voa + 4 * pulo * (1 - pulo) * 0.45
				local volta = voa + pulo * 0.15
				parte.Size = forma * (1 - math.clamp((k - 0.8) / 0.2, 0, 1) * 0.98)
				parte.CFrame = CFrame.new(ali + Vector3.yAxis * (alto + lado * 0.3)) * CFrame.Angles(gira.X * volta, gira.Y * volta, gira.Z * volta)
				parte.Transparency = 0
			end)
		end
	end

	-- Fagulhas: riscos que voam longe, deitados na direção em que vão, e caem
	for _ = 1, n(12, 28) do
		local para = sorteio()
		local v = Vector3.new(para.X, math.abs(para.Y) * 0.9 + 0.3, para.Z) * raio * (1.5 + math.random() * (1.4 + 1.3 * p))
		local vida, fina = 0.45 + math.random() * (0.4 + 0.5 * p), 0.06 + math.random() * 0.09
		por(cubo(pai, OURO), 0, vida, function(parte, k)
			local s = k * vida
			local ali = ponto + v * s * (1 - 0.3 * k) - Vector3.yAxis * QUEDA / 2 * s * s
			local vai = v * (1 - 0.6 * k) - Vector3.yAxis * QUEDA * s
			if chao and ali.Y < chao + 0.08 then
				ali = Vector3.new(ali.X, chao + 0.08, ali.Z)
				vai *= Vector3.new(1, 0, 1)
			end
			parte.Size = Vector3.new(fina, fina, fina + vai.Magnitude * 0.035) * math.max(1 - k * k, 0.1)
			parte.CFrame = CFrame.lookAlong(ali, if vai.Magnitude > 0.1 then vai else Vector3.zAxis)
			parte.Color = cor(0.05 + 0.7 * k)
			parte.Transparency = 0
		end)
	end

	-- Fumaça em blocos: aparece quando o fogo escurece e sobe devagar
	for _ = 1, n(5, 9) do
		local para = sorteio()
		local ali = ponto + Vector3.new(para.X, math.abs(para.Y) * (0.4 + p), para.Z) * raio * 0.45
		local tamanho, giro = raio * (0.16 + 0.16 * math.random()), math.random() * 3
		por(cubo(pai, FUMACA_ESCURA, Enum.Material.SmoothPlastic), 0.22 + math.random() * 0.25, 0.8 + (0.4 + 0.9 * p) * math.random(), function(parte, k)
			parte.Size = Vector3.one * tamanho * (0.5 + k * 0.9)
			parte.CFrame = CFrame.new(ali + Vector3.yAxis * (0.4 + k * raio * (0.35 + 0.4 * p))) * CFrame.Angles(giro + k, giro * 2 + k * 1.4, 0)
			parte.Color = FUMACA_ESCURA:Lerp(FUMACA_CLARA, k)
			parte.Transparency = 1 - (0.35 + 0.2 * p) * math.min(k / 0.2, 1) * (1 - k)
		end)
	end

	local foco = cubo(pai, BRANCO)
	foco.Transparency = 1
	foco.CFrame = CFrame.new(ponto + Vector3.yAxis * 1.4)
	local dura = 1.4 + 1.6 * p -- da luz das chamas no chão
	local luz: PointLight?, respira = nil, 1
	if noMundo then
		-- A luz que faz as sombras correrem pelo chão e pelas casas
		luz = luzEm(foco, 0, math.min(raio * (3 + 2.5 * p), 60), Ajustes.ligado("LuzAvancada"))
		particulasDaExplosao(foco, raio, chao, p, n)
		dura = math.max(dura, 2.2 + 2 * p) -- as partículas somem junto com o foco
	end

	local t = 0
	efeitos[{ andar = function(dt)
		t += dt
		if luz then
			respira += (0.75 + 0.5 * math.random() - respira) * math.min(dt * 14, 1)
			local chamas = math.clamp(1 - t / (1.4 + 1.6 * p), 0, 1)
			luz.Brightness = (2.5 + 4 * p) * math.exp(-t * (7 - 2.5 * p)) + (0.4 + 0.8 * p) * chamas * respira
			luz.Color = BRANCO:Lerp(LUZ, math.min(t / 0.25, 1))
			if chamas <= 0 then
				luz.Enabled = false
			end
		end
		if t >= dura and foco.Parent then
			foco:Destroy()
			luz = nil
		end
		for i = #pedacos, 1, -1 do
			local pedaco = pedacos[i]
			local k = (t - pedaco.nasce) / pedaco.vida
			if k >= 1 then
				largar(pedaco.parte)
				table.remove(pedacos, i)
			elseif k >= 0 then
				pedaco.mover(pedaco.parte, k)
			end
		end
		return #pedacos > 0 or foco.Parent ~= nil
	end }] = true
end

local avisou = false

RunService.PreRender:Connect(function(dt)
	dt = math.min(dt, 0.1)
	for efeito in efeitos do
		local ok, vivo = pcall(efeito.andar, dt)
		if not ok and not avisou then
			avisou = true
			warn(`[Fogo] {vivo}`)
		end
		if not ok or not vivo then
			efeitos[efeito] = nil
		end
	end
end)

return Fogo
