--!strict
-- Fogo: o visual da bola de fogo, em cubinhos acesos como o resto do jogo: a bola na mão e no ar (com o rastro dela) e a
-- explosão. Só desenho: onde e quando são de quem chama. "pai" é o workspace ou a vitrine do menu (ViewportFrame).
-- No jogo o Neon clareia tudo: as cores aqui são mais escuras e laranjas do que aparecem.
-- A quantidade segue a opção "Partículas" dos gráficos.

local RunService = game:GetService("RunService")

local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any

local BRANCO, OURO = Color3.fromHex("FFE7A0"), Color3.fromHex("FF9E2C")
local LARANJA, VERMELHO, BRASA = Color3.fromHex("F9630F"), Color3.fromHex("CC2B12"), Color3.fromHex("5A1610")
local FUMACA_CLARA, FUMACA_ESCURA = Color3.fromHex("5E5552"), Color3.fromHex("2B2524")
local LUZ = Color3.fromHex("FF8A35")
local QUANTOS = { Poucas = 0.55, Normais = 1, Muitas = 1.5 }

local RAIO = 0.52 -- da bola pronta
local CHAMAS, FAGULHAS = 9, 6 -- em volta da bola
local ENTRE_RASTROS = 0.85 -- studs entre um cubinho do rastro e o seguinte
local VIDA_RASTRO = 0.42
local BRILHO, ALCANCE_LUZ = 1.5, 14 -- da luz na mão

local TAU = math.pi * 2

type Efeito = { andar: (dt: number) -> boolean } -- false = acabou

local Fogo = {}
local efeitos: { [Efeito]: boolean } = {}

local function quantos(n: number): number
	return math.max(math.round(n * (QUANTOS[Ajustes.valor("Particulas")] or 1)), 1)
end

local function cubo(pai: Instance, cor: Color3, material: Enum.Material?): Part
	local parte = Instance.new("Part")
	parte.Name = "Fogo"
	parte.Anchored = true
	parte.CanCollide = false
	parte.CanTouch = false
	parte.CanQuery = false
	parte.CastShadow = false
	parte.TopSurface = Enum.SurfaceType.Smooth
	parte.BottomSurface = Enum.SurfaceType.Smooth
	parte.Material = material or Enum.Material.Neon
	parte.Color = cor
	parte.Size = Vector3.one * 0.05
	parte.Parent = pai
	return parte
end

local function luzEm(parte: BasePart, brilho: number, alcance: number): PointLight?
	if not parte:IsDescendantOf(workspace) then
		return nil -- na vitrine do menu não há luz
	end
	local luz = Instance.new("PointLight")
	luz.Color = LUZ
	luz.Brightness = brilho
	luz.Range = alcance
	luz.Shadows = false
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
-- BOLA
--------------------------------------------------------------------------------

type Rastro = { parte: Part, idade: number, de: Vector3, sobe: Vector3, tamanho: number }

local Bola = {}
Bola.__index = Bola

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
end

-- Some já: a explosão toma o lugar dela
function Bola.sumir(self: any)
	self.apagando, self.vida = true, 0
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
		local lado = RAIO * cheia * pulsa * vida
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
			parte.Color = corDoFogo(0.2 + idade * 0.7)
		end
		-- Fagulhas: enquanto ela se forma vêm de longe para dentro; depois escapam para cima
		for i, parte in self.fagulhas do
			local volta = t * (if forma < 1 then 2.6 else 1.1) + i * 0.381
			local idade = volta % 1
			local giro = i * 2.1 + math.floor(volta) * 2.7 + idade * 3.5
			local longe = if forma < 1 then (1 - idade) * 1.9 else 0.35 + idade * 0.55
			local alto = if forma < 1 then math.sin(giro * 1.3) * longe * 0.7 else idade * 1.7
			parte.Size = Vector3.one * math.max((if forma < 1 then 0.05 + 0.09 * idade else 0.11 * (1 - idade)) * vida, 0.02)
			parte.CFrame = CFrame.new(onde + Vector3.new(math.cos(giro) * longe, alto, math.sin(giro) * longe)) * CFrame.Angles(giro, giro, 0)
			parte.Color = OURO:Lerp(LARANJA, idade)
		end
		if self.luz then
			self.luz.Brightness = BRILHO * cheia * vida * (1 + 0.12 * math.sin(t * 13) + 0.08 * math.sin(t * 23))
		end
		if rapidez > 1 and not self.apagando then
			local para = onde - self.ultimoRastro
			local passos = math.floor(para.Magnitude / self.entreRastros)
			for i = 1, math.min(passos, 12) do
				local ali = self.ultimoRastro + para.Unit * self.entreRastros * i
				local espalha = sorteio()
				table.insert(self.rastro, {
					parte = cubo(self.pai, OURO), idade = 0, de = ali + espalha * 0.16,
					sobe = espalha * 0.9 + Vector3.yAxis * 1.3 + self.velocidade * 0.07, tamanho = RAIO * (0.9 + math.random() * 0.6),
				} :: Rastro)
			end
			if passos > 0 then
				self.ultimoRastro += para.Unit * self.entreRastros * passos
			end
		end
	end
	if vida <= 0 and self.miolo.Parent then
		for _, parte in self.partes do
			parte:Destroy()
		end
	end
	for i = #self.rastro, 1, -1 do
		local pedaco: Rastro = self.rastro[i]
		pedaco.idade += dt / VIDA_RASTRO
		if pedaco.idade >= 1 then
			pedaco.parte:Destroy()
			table.remove(self.rastro, i)
		else
			local k = pedaco.idade
			pedaco.parte.Size = Vector3.one * math.max(pedaco.tamanho * (1 - k) ^ 1.2, 0.02)
			pedaco.parte.CFrame = CFrame.new(pedaco.de + pedaco.sobe * k) * CFrame.Angles(k * 4, i + k * 3, 0)
			pedaco.parte.Color = corDoFogo(0.15 + k * 0.85)
		end
	end
	return vida > 0 or #self.rastro > 0
end

-- Cresce entre as mãos conforme "forma"; fica onde por() mandar
function Fogo.bola(pai: Instance): any
	local self = setmetatable({
		pai = pai, tempo = math.random() * 10, vida = 1, forma = 0, rastro = {}, chamas = {}, fagulhas = {},
		miolo = cubo(pai, BRANCO), meio = cubo(pai, OURO), halo = cubo(pai, LARANJA),
		entreRastros = ENTRE_RASTROS / (QUANTOS[Ajustes.valor("Particulas")] or 1),
	}, Bola) :: any
	-- Uma dentro da outra: as de fora deixam ver o miolo
	self.meio.Transparency, self.halo.Transparency = 0.25, 0.68
	self.partes = { self.miolo, self.meio, self.halo }
	for _ = 1, quantos(CHAMAS) do
		local parte = cubo(pai, LARANJA)
		table.insert(self.chamas, parte)
		table.insert(self.partes, parte)
	end
	for _ = 1, quantos(FAGULHAS) do
		local parte = cubo(pai, OURO)
		table.insert(self.fagulhas, parte)
		table.insert(self.partes, parte)
	end
	for _, parte in self.partes do
		parte.CFrame = CFrame.new(0, -500, 0) -- até o primeiro por()
	end
	self.luz = luzEm(self.miolo, 0, ALCANCE_LUZ)
	efeitos[{ andar = function(dt)
		return andarBola(self, dt)
	end }] = true
	return self
end

--------------------------------------------------------------------------------
-- EXPLOSÃO
--------------------------------------------------------------------------------

local DURA = 1.5 -- do clarão à última fumaça
local MARCA = 3.2 -- segundos que o chão fica queimado

type Pedaco = { parte: Part, nasce: number, vida: number, mover: (parte: Part, k: number) -> () }

-- "raio" é o alcance do dano: o anel no chão para exatamente nele. "chao" = altura do chão ali embaixo, ou nil se é longe
function Fogo.explodir(pai: Instance, ponto: Vector3, raio: number, chao: number?)
	local pedacos: { Pedaco } = {}
	local function por(parte: Part, nasce: number, vida: number, mover: (Part, number) -> ())
		parte.Transparency = 1
		parte.CFrame = CFrame.new(ponto)
		table.insert(pedacos, { parte = parte, nasce = nasce, vida = vida, mover = mover })
	end

	-- Clarão: dois cubos girados que estouram e somem quase na hora
	for i = 0, 1 do
		local giro = CFrame.Angles(0.6 * i, 0.8 * i, 0.5)
		por(cubo(pai, BRANCO), 0, 0.15, function(parte, k)
			parte.Size = Vector3.one * raio * (0.4 + 0.25 * (1 - (1 - k) ^ 3))
			parte.CFrame = CFrame.new(ponto) * giro
			parte.Color = BRANCO:Lerp(OURO, k)
			parte.Transparency = 0.15 + 0.85 * k * k
		end)
	end

	-- Labaredas: arrancam para todos os lados, freiam e sobem, cada vez mais escuras
	for _ = 1, quantos(24) do
		local para = sorteio()
		if chao and para.Y < -0.1 then
			para = Vector3.new(para.X, -para.Y * 0.6, para.Z)
		end
		local solta = math.random()
		local longe, tamanho = raio * (0.22 + 0.6 * solta), raio * (0.3 - 0.16 * solta) * (0.8 + 0.4 * math.random())
		local fria = 0.36 * solta - 0.06 + 0.14 * math.random() -- o miolo fica claro, e as pontas já saem vermelhas
		local giro, sobe = sorteio() * 3, 1 + math.random() * 1.8
		por(cubo(pai, OURO), math.random() * 0.05, 0.42 + math.random() * 0.34, function(parte, k)
			local foi = 1 - (1 - k) ^ 3.2
			local cresce = math.min(k / 0.14, 1)
			parte.Size = Vector3.one * math.max(tamanho * cresce * (1 - k) ^ 0.8, 0.02)
			parte.CFrame = CFrame.new(ponto + para * longe * foi + Vector3.yAxis * sobe * k * k) * CFrame.Angles(giro.X * k, giro.Y * k, giro.Z * k)
			parte.Color = corDoFogo(math.min(fria + k * (1.05 - fria), 1))
			parte.Transparency = 0
		end)
	end

	-- Anel rente ao chão, que mostra até onde queima
	if chao then
		local n = quantos(28)
		for i = 1, n do
			local giro = i / n * TAU
			local para = Vector3.new(math.cos(giro), 0, math.sin(giro))
			local alto, largo, fria = 0.4 + math.random() ^ 2 * 1.7, 0.09 + math.random() * 0.09, math.random() * 0.4
			por(cubo(pai, OURO), 0.02 + math.random() * 0.05, 0.45 + math.random() * 0.25, function(parte, k)
				local foi = 1 - (1 - math.min(k / 0.62, 1)) ^ 2.4
				local some = 1 - math.clamp((k - 0.45) / 0.55, 0, 1)
				local lado = raio * largo * some
				parte.Size = Vector3.new(math.max(lado * 1.25, 0.02), math.max(alto * some * (0.4 + math.sin(math.min(k * 2, 1) * math.pi) * 0.9), 0.02), math.max(lado, 0.02))
				local ali = Vector3.new(ponto.X, chao, ponto.Z) + para * raio * (0.15 + 0.85 * foi)
				parte.CFrame = CFrame.lookAlong(ali + Vector3.yAxis * parte.Size.Y / 2, para)
				parte.Color = corDoFogo(0.1 + fria + k * (0.9 - fria))
				parte.Transparency = 0
			end)
		end
		-- Chão queimado, com umas chamas que demoram a apagar
		local marca = cubo(pai, FUMACA_ESCURA, Enum.Material.Slate) -- fosco: liso ele espelharia o céu
		marca.Shape = Enum.PartType.Cylinder
		por(marca, 0.05, MARCA, function(parte, k)
			local lado = raio * 1.05 * math.min(k / 0.04, 1)
			parte.Size = Vector3.new(0.04, lado, lado)
			parte.CFrame = CFrame.new(ponto.X, chao + 0.03, ponto.Z) * CFrame.Angles(0, 0, math.pi / 2)
			parte.Transparency = 0.45 + 0.55 * math.clamp((k - 0.4) / 0.6, 0, 1)
		end)
		for i = 1, quantos(6) do
			local giro, longe = i * 2.4 + math.random(), raio * (0.12 + 0.36 * math.random())
			local ali = Vector3.new(ponto.X + math.cos(giro) * longe, chao, ponto.Z + math.sin(giro) * longe)
			local tamanho = 0.45 + math.random() * 0.4
			for j = 1, 2 do
				por(cubo(pai, LARANJA), 0.18 + math.random() * 0.1, 1 + math.random() * 0.7, function(parte, k)
					local idade = (k * 5 + j * 0.5 + i * 0.37) % 1
					local forca = tamanho * (1 - k)
					parte.Size = Vector3.one * math.max(forca * (1 - idade), 0.02)
					parte.CFrame = CFrame.new(ali + Vector3.yAxis * (0.1 + idade * forca * 2.4)) * CFrame.Angles(idade * 2, i + idade, 0)
					parte.Color = corDoFogo(0.25 + idade * 0.6)
					parte.Transparency = 0
				end)
			end
		end
	end

	-- Fagulhas que voam longe e caem
	for _ = 1, quantos(16) do
		local para = sorteio()
		local v = Vector3.new(para.X, math.abs(para.Y) * 0.9 + 0.35, para.Z) * raio * (1.6 + math.random() * 1.6)
		local vida, tamanho = 0.55 + math.random() * 0.5, 0.12 + math.random() * 0.13
		por(cubo(pai, OURO), 0, vida, function(parte, k)
			local s = k * vida
			local ali = ponto + v * s * (1 - 0.25 * k) - Vector3.yAxis * 17 * s * s
			if chao and ali.Y < chao + 0.08 then
				ali = Vector3.new(ali.X, chao + 0.08, ali.Z)
			end
			parte.Size = Vector3.one * math.max(tamanho * (1 - k * k), 0.02)
			parte.CFrame = CFrame.new(ali) * CFrame.Angles(s * 9, s * 7, 0)
			parte.Color = OURO:Lerp(VERMELHO, k)
			parte.Transparency = 0
		end)
	end

	-- Fumaça: aparece quando o fogo escurece e sobe devagar
	for _ = 1, quantos(9) do
		local para = sorteio()
		local ali = ponto + Vector3.new(para.X, math.abs(para.Y) * 0.6, para.Z) * raio * 0.42
		local tamanho, giro = raio * (0.18 + 0.16 * math.random()), math.random() * 3
		por(cubo(pai, FUMACA_ESCURA, Enum.Material.SmoothPlastic), 0.2 + math.random() * 0.2, 0.75 + math.random() * 0.35, function(parte, k)
			parte.Size = Vector3.one * tamanho * (0.5 + k * 0.9)
			parte.CFrame = CFrame.new(ali + Vector3.yAxis * (0.4 + k * raio * 0.5)) * CFrame.Angles(giro + k, giro * 2 + k * 1.4, 0)
			parte.Color = FUMACA_ESCURA:Lerp(FUMACA_CLARA, k)
			parte.Transparency = 1 - 0.5 * math.min(k / 0.2, 1) * (1 - k)
		end)
	end

	local foco = cubo(pai, BRANCO)
	foco.Transparency = 1
	foco.CFrame = CFrame.new(ponto + Vector3.yAxis * 1.2)
	local luz = luzEm(foco, 0, raio * 4)

	local t = 0
	efeitos[{ andar = function(dt)
		t += dt
		if luz then
			-- Estoura e vai embora; o resto é das chamas no chão
			luz.Brightness = 9 * math.exp(-t * 6.5) + 1.1 * math.clamp(1 - t / DURA, 0, 1) * (1 + 0.2 * math.sin(t * 21))
		end
		if t >= DURA and foco.Parent then
			foco:Destroy()
			luz = nil
		end
		for i = #pedacos, 1, -1 do
			local pedaco = pedacos[i]
			local k = (t - pedaco.nasce) / pedaco.vida
			if k >= 1 then
				pedaco.parte:Destroy()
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
