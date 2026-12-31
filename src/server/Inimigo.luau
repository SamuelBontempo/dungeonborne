--!strict
-- Inimigo: a cabeça de um inimigo humano com espada. Ele luta pelas mesmas regras do jogador (Lutador): os
-- mesmos golpes, SP, bloqueio, passo e tranco, e as mesmas animações. Aqui ele só decide e anda: vê o que o
-- jogador faz com um atraso de gente (REFLEXO), escolhe um plano e pede os golpes ao Ataques.
-- Quem monta o corpo e chama passo() a cada quadro é o InimigoTreino.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Andamentos = require(script.Parent:WaitForChild("Andamentos")) :: any
local Ataques = require(script.Parent:WaitForChild("Ataques")) :: any
local VidaService = require(script.Parent:WaitForChild("VidaService")) :: any
local VigorService = require(script.Parent:WaitForChild("VigorService")) :: any
local Golpes = require(ReplicatedStorage:WaitForChild("Golpes")) :: any
local Impulso = require(ReplicatedStorage:WaitForChild("Impulso")) :: any

-- Dificuldade
local REFLEXO = { 0.2, 0.34 } -- segundos entre o golpe do jogador começar e ele reagir
local BLOQUEIA, ESQUIVA = 0.45, 0.25 -- chance de cada reação a um golpe que ele viu; o resto passa
local ESCAPA = 0.6 -- chance de tentar sair do meio de um combo quando a defesa volta
local DESCANSO = { 0.4, 1 } -- segundos rodeando entre um ataque e outro: é a brecha do jogador
local CASTIGA = 0.55 -- chance de atacar quem acabou de errar um golpe perto dele
local CLIQUE = { 0.02, 0.12 } -- atraso entre um golpe do combo e o próximo

local VISAO, DESISTE = 20, 60 -- studs: percebe o jogador; larga dele longe de casa
local CACA = 180 -- e até onde vai atrás de quem o acertou há pouco: uma flecha de longe não sai de graça
local ALCANCE = 5.6 -- distância boa para começar um combo
local PERTO = 3.1 -- os golpes não empurram o alvo: param aqui
local ANDAR, CORRER, BLOQUEANDO = 10, 21, 5
local ACELERACAO = 45
local PASSO = 0.44 -- segundos do passo, como no cliente
local SP_BAIXO = 32
local PLANO = Vector3.new(1, 0, 1)

type Golpe = {
	id: string, golpe: any, inicio: number, dir: Vector3, entrada: number, combo: number,
	emendaEm: number?, segura: number?, carregando: number?,
}
type Passo = { inicio: number, dir: Vector3, frente: number, golpe: string? }
type Alvo = { jogador: Player, personagem: Model, humanoid: Humanoid, root: BasePart }

local Inimigo = {}
Inimigo.__index = Inimigo

local function entre(faixa: { number }): number
	return faixa[1] + math.random() * (faixa[2] - faixa[1])
end

local function plano(v: Vector3): Vector3?
	local chato = v * PLANO
	return if chato.Magnitude > 0.05 then chato.Unit else nil
end

-- "giro" é o AlignOrientation que segura o corpo virado para onde ele olha
function Inimigo.novo(personagem: Model, humanoid: Humanoid, root: BasePart, giro: AlignOrientation)
	local self = setmetatable({
		personagem = personagem, humanoid = humanoid, root = root, giro = giro,
		lar = root.Position, olhar = plano(root.CFrame.LookVector) or -Vector3.zAxis,
		golpe = nil :: Golpe?, passada = nil :: Passo?,
		empurrao = nil :: { inicio: number, dir: Vector3 }?,
		plano = "roda", planoAte = 0, combo = 0, lado = 1,
		guardaAte = 0, velocidade = ANDAR,
		visto = nil :: any, vistoEm = 0, reagiu = true, reflexo = 0.25, castigou = nil :: any,
		atingido = 0, quebrado = 0, empurrado = 0, bravoAte = 0, escapar = false, prontoEm = 0,
	}, Inimigo)
	return self
end

--------------------------------------------------------------------------------
-- O que ele vê
--------------------------------------------------------------------------------

function Inimigo.alvo(self: any): Alvo?
	local bravo = os.clock() < self.bravoAte
	local melhor: Alvo?, menor = nil, if bravo then CACA elseif self.lutando then DESISTE else VISAO
	local longe = if bravo then CACA else DESISTE + VISAO
	for _, jogador in Players:GetPlayers() do
		local personagem = jogador.Character
		local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
		local root = personagem and personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
		if personagem and humanoid and root and humanoid.Health > 0 and not jogador:GetAttribute("NoMenu")
			and (root.Position - self.lar).Magnitude < longe then
			local distancia = (root.Position - self.root.Position).Magnitude
			if distancia < menor then
				melhor, menor = { jogador = jogador, personagem = personagem, humanoid = humanoid, root = root }, distancia
			end
		end
	end
	return melhor
end

function Inimigo.livreParaDefender(self: any): boolean
	return Andamentos.ateDefender(self.personagem) <= 0 and self.personagem:GetAttribute("Atordoado") ~= true
		and self.personagem:GetAttribute("Ofegante") ~= true
end

--------------------------------------------------------------------------------
-- O que ele faz
--------------------------------------------------------------------------------

function Inimigo.bloquear(self: any, segundos: number)
	self.guardaAte = os.clock() + segundos
end

-- Direção do mundo vista pelo corpo: frente e lado, como o cliente manda
function Inimigo.componentes(self: any, dir: Vector3): (number, number)
	return dir:Dot(self.olhar), dir:Dot(self.olhar:Cross(Vector3.yAxis))
end

function Inimigo.atacar(self: any, id: string, combo: number, dir: Vector3?, segura: number?): boolean
	if self.personagem:GetAttribute("Escudo") ~= nil and Golpes[id].comEscudo then
		id = Golpes[id].comEscudo
	end
	local para: Vector3 = dir or self.olhar
	local frente, lado = self:componentes(para)
	if not Ataques.comecar(self.personagem, self.personagem, id, math.clamp(frente, -1, 1), math.clamp(lado, -1, 1)) then
		return false
	end
	self.guardaAte = 0
	self.passada = nil
	self.golpe = {
		id = id, golpe = Golpes[id], inicio = os.clock(), dir = para, combo = combo, segura = segura,
		entrada = math.clamp(self.root.AssemblyLinearVelocity:Dot(para), 0, 30),
	}
	return true
end

-- Passo com a espada na mão. "golpe" sai de dentro dele: Estocada para a frente, Recuo para trás
function Inimigo.darPasso(self: any, dir: Vector3, golpe: string?): boolean
	if not self:livreParaDefender() or not VigorService.pode(self.personagem) then
		return false
	end
	local evento = ReplicatedStorage:FindFirstChild("DashEvent") :: RemoteEvent?
	local frente, lado = self:componentes(dir)
	Andamentos.cancelar(self.personagem)
	VigorService.dash(self.personagem, true)
	self.personagem:SetAttribute("Bloqueando", false)
	self.guardaAte = 0
	self.golpe = nil
	self.passada = { inicio = os.clock(), dir = dir, frente = frente, golpe = golpe }
	if evento then
		evento:FireAllClients(self.personagem, math.clamp(frente, -1, 1), math.clamp(lado, -1, 1))
	end
	return true
end

function Inimigo.planejar(self: any, nome: string, segundos: number)
	self.plano, self.planoAte = nome, os.clock() + segundos
	self.lado = if math.random() < 0.5 then 1 else -1
end

-- Depois de atacar ele abre distância e dá a vez
function Inimigo.descansar(self: any)
	self:planejar(if math.random() < 0.3 then "recua" else "roda", entre(DESCANSO))
	if math.random() < 0.3 then
		self:bloquear(0.4 + math.random() * 0.5)
	end
end

--------------------------------------------------------------------------------
-- Cada quadro
--------------------------------------------------------------------------------

function Inimigo.andar(self: any, dir: Vector3, velocidade: number, imposta: boolean?, dt: number)
	if imposta then
		self.velocidade = velocidade
	else
		local muda = ACELERACAO * dt
		-- Saindo de um impulso ele volta logo para o andar
		self.velocidade = math.min(self.velocidade, math.max(velocidade, CORRER))
		self.velocidade += math.clamp(velocidade - self.velocidade, -muda, muda)
	end
	self.humanoid.WalkSpeed = self.velocidade
	self.humanoid:Move(if velocidade <= 0 then Vector3.zero else dir)
end

-- Golpe levado ou defesa quebrada: larga o que fazia
function Inimigo.sentir(self: any, agora: number)
	local personagem = self.personagem
	local quebrado = personagem:GetAttribute("DefesaQuebrada") or 0
	local atingido = personagem:GetAttribute("Atingido") or 0
	local empurrado = personagem:GetAttribute("Empurrado") or 0
	if empurrado ~= self.empurrado and not self.passada then -- segurou, mas foi jogado para trás
		self.golpe = nil
		self.empurrao = { inicio = agora, dir = personagem:GetAttribute("AtingidoDe"), segurou = true,
			golpe = Impulso.empurrao(personagem:GetAttribute("Empurrao")) }
	end
	self.empurrado = empurrado
	if atingido == self.atingido and quebrado == self.quebrado then
		return
	end
	self.atingido, self.quebrado = atingido, quebrado
	self.bravoAte = agora + 12
	self.guardaAte = 0
	self.golpe = nil
	if not self.passada then
		local para = personagem:GetAttribute("AtingidoDe")
		self.empurrao = {
			inicio = agora, dir = if typeof(para) == "Vector3" then para else -self.olhar,
			golpe = Impulso.empurrao(personagem:GetAttribute("Empurrao")),
		}
	end
	self.escapar = math.random() < ESCAPA
	self:planejar("roda", 0.15)
end

-- Viu um golpe começar: decide uma vez o que fazer, depois do reflexo
function Inimigo.reagir(self: any, alvo: Alvo, distancia: number, agora: number)
	local deles = Andamentos.de(alvo.jogador)
	if deles ~= self.visto then
		self.visto, self.vistoEm, self.reagiu, self.reflexo = deles, agora, false, entre(REFLEXO)
	end
	if self.reagiu or not deles or agora - self.vistoEm < self.reflexo then
		return
	end
	self.reagiu = true
	local golpe = deles.golpe
	local paraMim = plano(self.root.Position - alvo.root.Position) or self.olhar
	if deles.cancelado or distancia > 6.5 + golpe.avanco[3] * 0.2
		or alvo.root.CFrame.LookVector:Dot(paraMim) < 0.3 or not self:livreParaDefender() then
		return
	end
	local sorte = math.random()
	if golpe.pesado then
		-- O bloqueio não segura: sai da frente, ou corta a carga dele com um golpe rápido
		if deles.carregaDesde and distancia < ALCANCE and sorte < 0.35 then
			self:atacar("Leve1", math.random(1, 2))
		elseif sorte < 0.75 then
			local direita = self.olhar:Cross(Vector3.yAxis)
			self:darPasso(if math.random() < 0.5 then -self.olhar else direita * self.lado)
		end
	elseif sorte < BLOQUEIA then
		self:bloquear(0.45 + math.random() * 0.5)
	elseif sorte < BLOQUEIA + ESQUIVA then
		self:darPasso(-self.olhar, if math.random() < 0.45 then "Recuo" else nil)
	end
end

function Inimigo.continuarGolpe(self: any, atual: Golpe, alvo: Alvo?, distancia: number, agora: number, dt: number)
	local golpe = atual.golpe
	local t = agora - atual.inicio
	if atual.carregando then
		if agora >= atual.carregando then
			Ataques.soltar(self.personagem, self.personagem)
			atual.carregando, atual.segura = nil, nil
			atual.inicio, atual.entrada = agora - golpe.carga[1], 0
			t = golpe.carga[1]
		else
			self:andar(Vector3.zero, 0, true, dt)
			return
		end
	elseif atual.segura and t >= golpe.carga[1] then
		Ataques.carregar(self.personagem, self.personagem)
		atual.carregando = agora + atual.segura
		return
	end
	-- Segue o alvo só até a lâmina sair; depois o golpe é reto
	if alvo and t < golpe.impacto[1] and not golpe.dePasso then
		self.olhar = plano(alvo.root.Position - self.root.Position) or self.olhar
		atual.dir = self.olhar
	end
	local velocidade = Impulso.golpe(golpe, t, atual.entrada, 1)
	if alvo and atual.dir:Dot(self.olhar) > 0.5 then
		velocidade *= math.clamp((distancia - PERTO) / 1.5, 0, 1)
	end
	self:andar(atual.dir, velocidade, true, dt)

	if t >= golpe.encadeia and atual.combo > 0 and alvo and distancia < ALCANCE + 1.6 then
		atual.emendaEm = atual.emendaEm or agora + entre(CLIQUE)
		if agora >= atual.emendaEm then
			local proximo = golpe.proximo
			-- Contra a guarda erguida ele às vezes larga o combo para tentar quebrar
			if alvo.personagem:GetAttribute("Bloqueando") == true and math.random() < 0.4 then
				atual.combo = 0
				self:planejar("quebra", 1)
			elseif not self:atacar(proximo, atual.combo - 1) then
				atual.combo = 0
			end
		end
	elseif t >= golpe.solta then
		self.golpe = nil
		Ataques.fim(self.personagem, self.personagem)
		if self.plano ~= "quebra" then
			self:descansar()
		end
	end
end

function Inimigo.continuarPasso(self: any, atual: Passo, agora: number, dt: number)
	local k = (agora - atual.inicio) / PASSO
	if atual.golpe and k >= (if atual.golpe == "Recuo" then 0.08 else 0.36) then
		local golpe = atual.golpe
		atual.golpe = nil
		if self:atacar(golpe, if golpe == "Estocada" then math.random(0, 2) else 0, atual.dir) then
			return
		end
	end
	if k >= 1 then
		self.passada = nil
		return
	end
	self:andar(atual.dir, Impulso.passo(k, ANDAR, math.clamp(-atual.frente, 0, 1)), true, dt)
end

-- Livre: segue o plano ou escolhe outro. Devolve para onde e com que velocidade andar
function Inimigo.decidir(self: any, alvo: Alvo, distancia: number, agora: number): (Vector3, number)
	local personagem = self.personagem
	local direita = self.olhar:Cross(Vector3.yAxis) * self.lado
	local sp = personagem:GetAttribute("SP") or 100
	if personagem:GetAttribute("Ofegante") == true then
		return if distancia < 12 then -self.olhar else direita, ANDAR
	end

	local dele = alvo.personagem
	local aberto = dele:GetAttribute("Ofegante") == true or dele:GetAttribute("Atordoado") == true
	if aberto and distancia < 12 and self.plano ~= "castiga" and sp > SP_BAIXO then
		self:planejar("castiga", 2)
	end

	-- O jogador errou e ainda está se recompondo: é a vez dele
	local deles = self.visto
	if deles and self.castigou ~= deles and not deles.cancelado and next(deles.atingidos) == nil
		and not deles.carregaDesde and agora - deles.inicio > deles.golpe.impacto[2] + 0.1 then
		self.castigou = deles
		if distancia < ALCANCE + 1 and agora - deles.inicio < deles.golpe.duracao and math.random() < CASTIGA then
			self.combo = math.random(2, 4)
			self:planejar("combo", 1)
		end
	end
	-- Encostaram nele enquanto rodeava: não espera o fim do descanso
	if self.plano == "roda" and distancia < 4.5 then
		self.planoAte = math.min(self.planoAte, agora + 0.2)
	end

	if agora >= self.planoAte then
		local guarda = dele:GetAttribute("Bloqueando") == true
		local sorte = math.random()
		if sp < SP_BAIXO then
			self:planejar("recua", 0.8 + math.random() * 0.8)
		elseif distancia > 14 then
			self:planejar("corre", 1.5)
		elseif guarda and sorte < 0.5 then
			self:planejar("quebra", 1.6)
		elseif sorte < 0.5 then
			self.combo = math.random(1, 4)
			self:planejar("combo", 1.8)
		elseif sorte < 0.64 then
			self:planejar("quebra", 1.6)
		elseif sorte < 0.76 then
			self:planejar("estoca", 1.4)
		elseif sorte < 0.88 then
			self:planejar("guarda", 0.6 + math.random() * 0.8)
		else
			self:planejar("roda", entre(DESCANSO))
		end
	end

	local nome = self.plano
	if nome == "corre" then
		if distancia < 10.5 then
			self.planoAte = 0
			if self.velocidade > 15 and math.random() < 0.5 then
				self:atacar("Corrida", math.random(0, 2))
			end
		end
		return self.olhar, CORRER
	elseif nome == "combo" or nome == "castiga" or nome == "quebra" then
		if distancia > (if nome == "quebra" then ALCANCE + 1 else ALCANCE) then
			return self.olhar, if distancia > 11 then CORRER else ANDAR
		end
		local pesado = nome == "quebra" or (nome == "castiga" and math.random() < 0.6)
		local saiu = if pesado
			then self:atacar("Pesado", 0, nil, if math.random() < 0.35 then 0.3 + math.random() * 0.8 else nil)
			else self:atacar("Leve1", if nome == "castiga" then 3 else self.combo - 1)
		if not saiu then
			self:descansar() -- pausa do combo ou sem SP
		end
		return self.olhar, 0
	elseif nome == "estoca" then
		if distancia > 9.5 then
			return self.olhar, ANDAR
		elseif distancia < 5 or not self:darPasso(self.olhar, "Estocada") then
			self.planoAte = 0
		end
		return self.olhar, 0
	elseif nome == "guarda" then
		self:bloquear(0.1)
		return if distancia > 6 then (self.olhar + direita).Unit else direita, ANDAR
	elseif nome == "recua" then
		return if distancia < 9 then (direita * 0.5 - self.olhar).Unit else direita, ANDAR
	end
	-- Rodeia medindo a distância
	local ajuste = math.clamp((distancia - 7) / 3, -1, 1)
	return (direita + self.olhar * ajuste).Unit, ANDAR
end

function Inimigo.voltar(self: any, agora: number, dt: number)
	self.lutando = false
	self.golpe, self.passada = nil, nil
	self.personagem:SetAttribute("Bloqueando", false)
	local ate = (self.lar - self.root.Position) * PLANO
	if ate.Magnitude > 2 then
		self.olhar = ate.Unit
		self:andar(ate.Unit, ANDAR, false, dt)
	else
		self:andar(Vector3.zero, 0, false, dt)
		self.personagem:SetAttribute("EspadaSacada", false)
		-- Morto não se cura: senão a morte nunca seria vista e ele não voltaria
		if self.humanoid.Health > 0 then
			self.humanoid.Health = self.humanoid.MaxHealth
		end
	end
end

function Inimigo.quadro(self: any, dt: number)
	local agora = os.clock()
	local personagem = self.personagem
	self:sentir(agora)
	local alvo: Alvo? = self:alvo()
	local distancia = if alvo then ((alvo.root.Position - self.root.Position) * PLANO).Magnitude else math.huge

	if alvo and not self.lutando then
		self.lutando = true
		self.prontoEm = agora + 0.7
		personagem:SetAttribute("EspadaSacada", true)
		self:planejar("roda", 1)
	end

	if alvo then
		VidaService.lutou(alvo.jogador) -- perseguido também é em combate
	end

	-- Cambaleando: é empurrado e não decide nada
	local empurrao = self.empurrao
	local preso = Andamentos.trancado(personagem) and Andamentos.ateDefender(personagem) > 0
	if empurrao and empurrao.segurou and agora - empurrao.inicio >= empurrao.golpe.avanco[2] then
		empurrao, self.empurrao = nil, nil
	end
	if personagem:GetAttribute("Atordoado") == true or preso or (empurrao and empurrao.segurou) then
		local v = if empurrao then Impulso.golpe(empurrao.golpe, agora - empurrao.inicio, 0, 1) else 0
		if self.passada then
			self:continuarPasso(self.passada, agora, dt)
		else
			self:andar(if empurrao then empurrao.dir else self.olhar, v, true, dt)
		end
	elseif self.passada then
		self:continuarPasso(self.passada, agora, dt)
	elseif self.golpe then
		self:continuarGolpe(self.golpe, alvo, distancia, agora, dt)
	elseif not alvo then
		self:voltar(agora, dt)
	else
		self.empurrao = nil
		self.olhar = plano(alvo.root.Position - self.root.Position) or self.olhar
		if self.escapar then
			-- A defesa voltou no meio do combo do jogador
			self.escapar = false
			if math.random() < 0.6 then
				self:bloquear(0.5 + math.random() * 0.5)
			else
				self:darPasso(-self.olhar)
			end
		end
		if agora >= self.prontoEm and not self.passada then
			self:reagir(alvo, distancia, agora)
		end
		if not self.golpe and not self.passada then
			local bloqueando = agora < self.guardaAte and self:livreParaDefender() and personagem:GetAttribute("EspadaSacada") == true
			local dir, velocidade
			if Andamentos.trancado(personagem) and not bloqueando then
				dir, velocidade = self.olhar, 0
			elseif bloqueando and self.plano ~= "guarda" then
				dir, velocidade = self.olhar:Cross(Vector3.yAxis) * self.lado, BLOQUEANDO
			elseif agora < self.prontoEm then
				dir, velocidade = self.olhar, 0
			else
				dir, velocidade = self:decidir(alvo, distancia, agora)
			end
			if not self.golpe and not self.passada then
				bloqueando = agora < self.guardaAte and self:livreParaDefender()
				personagem:SetAttribute("Bloqueando", bloqueando)
				self:andar(dir, if bloqueando then math.min(velocidade, BLOQUEANDO) else velocidade, false, dt)
			end
		end
	end
	self.giro.CFrame = CFrame.lookAlong(Vector3.zero, self.olhar)
end

return Inimigo
