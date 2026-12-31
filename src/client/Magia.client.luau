--!strict
-- Magia: lançar o que está nas casas de 1 a 9. Apertar faz a magia nascer na mão, segurar mira parado e soltar
-- arremessa. Mira onde está o mouse; com a trava (Ctrl), que é escolha do jogador, no centro da tela. A pose e a bola na mão são do Conjuro, o fogo do Fogo e o dano do MagiaService (servidor).
-- Aqui também voam as bolas e se abrem os círculos de todos: os do próprio jogador na hora, os dos outros quando o
-- servidor avisa. No pilar, soltar leva a mão ao chão e abre o círculo onde ele mirava; o fogo sai "brota" segundos depois.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Iluminacao = require(ReplicatedStorage:WaitForChild("Iluminacao")) :: any
local Magias = require(ReplicatedStorage:WaitForChild("Magias")) :: any
local Conjuro = require(script.Parent:WaitForChild("Conjuro")) :: any
local Fogo = require(script.Parent:WaitForChild("Fogo")) :: any
local Giro = require(script.Parent:WaitForChild("Giro")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Grimorio = require(script.Parent:WaitForChild("Grimorio")) :: any
local Impactos = require(script.Parent:WaitForChild("Impactos")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any
local MiraChao = require(ReplicatedStorage:WaitForChild("MiraChao")) :: any
local Passo = require(script.Parent:WaitForChild("Passo")) :: any
local PilarDeFogo = require(script.Parent:WaitForChild("PilarDeFogo")) :: any
local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local Sons = require(script.Parent:WaitForChild("Sons")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any
local Velocidade = require(script.Parent:WaitForChild("Velocidade")) :: any
local Vigor = require(script.Parent:WaitForChild("Vigor")) :: any

local MEMORIA = 0.4 -- segundos: apertar um pouco antes da hora ainda conta
local FREIO = 9 -- quem vinha correndo freia e planta os pés
local GROSSURA = 0.45 -- raio da bola para bater nas coisas
local PRIORIDADE, RAPIDEZ_GIRO = 3, 18
local RAPIDEZ_MIRA = 22 -- o corpo sobe e desce atrás do mouse, sem pular quando ele passa de uma árvore para o céu
local PERTO = 1 -- studs: mirando em cima de si mesmo o corpo não vira
local TREMOR_ATE = 75 -- studs: explosão além disso não mexe a câmera nem clareia a tela

local jogador = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("MagiaEvent") :: RemoteEvent
local ataque = ReplicatedStorage:WaitForChild("AtaqueEvent") :: RemoteEvent

type Lancamento = {
	magia: any, casa: number, personagem: Model, humanoid: Humanoid, root: BasePart,
	entrada: number, golpes: number,
	soltou: boolean, saiu: boolean, cancelado: boolean?,
	ponto: Vector3, achou: boolean, -- o que está na mira, e se há mesmo algo ali
	olhar: Vector3?, sobe: number?, -- para onde o corpo vira, e quantos graus a mira está para cima
	alvo: Vector3?, riscou: boolean?, -- no pilar: onde ele vai sair, e se o círculo já se abriu
}
type Voo = {
	magia: any, personagem: Model, n: number, bola: any, onde: Vector3, direcao: Vector3,
	resta: number, meu: boolean, espera: number,
}

local pedido: { casa: number, ate: number }? = nil
local atual: Lancamento? = nil
local voos: { Voo } = {}
local circulos: { [Model]: any } = {} -- o círculo aberto de cada um (PilarDeFogo.circulo)
local contagem = 0

local raio = RaycastParams.new()
raio.FilterType = Enum.RaycastFilterType.Exclude

local function golpesLevados(personagem: Model): number
	return (personagem:GetAttribute("Atingido") :: number?) or 0
end

local function noChao(humanoid: Humanoid): boolean
	return humanoid.FloorMaterial ~= Enum.Material.Air and humanoid:GetState() ~= Enum.HumanoidStateType.Climbing and not humanoid.Sit
end

-- Quem é dono da peça, se for alguém
local function dono(peca: Instance): Model?
	local modelo = peca:FindFirstAncestorOfClass("Model")
	while modelo and not modelo:FindFirstChildOfClass("Humanoid") do
		modelo = modelo:FindFirstAncestorOfClass("Model")
	end
	return modelo
end

-- O que a linha encontra, passando por enfeites que não colidem
local function procurar(de: Vector3, para: Vector3, grossura: number, fora: { Instance }): RaycastResult?
	raio.FilterDescendantsInstances = fora
	for _ = 1, 10 do
		local toque = if grossura > 0 then workspace:Spherecast(de, grossura, para, raio) else workspace:Raycast(de, para, raio)
		if not toque or toque.Instance.CanCollide or dono(toque.Instance) then
			return toque
		end
		raio:AddToFilter(toque.Instance)
	end
	return nil
end

--------------------------------------------------------------------------------
-- NO AR
--------------------------------------------------------------------------------

-- A câmera treme e a tela clareia, conforme a distância e o peso da magia
local function abalar(ponto: Vector3, poder: number)
	local longe = (workspace.CurrentCamera.CFrame.Position - ponto).Magnitude
	if longe < TREMOR_ATE then
		local perto = 1 - longe / TREMOR_ATE
		Impactos.tremer(ponto, perto * (0.6 + 1.1 * poder))
		Iluminacao.clarao(perto * (0.3 + 0.7 * poder))
	end
end

local function explodir(voo: Voo, ponto: Vector3)
	voo.bola:sumir()
	local quem = Magias.dono(voo.personagem)
	local poder, tamanho = Magias.poder(quem), Magias.raio(quem, voo.magia)
	local toque = procurar(ponto + Vector3.yAxis * 0.5, Vector3.yAxis * -(tamanho * 0.6), 0, { voo.personagem })
	local chao = if toque and not dono(toque.Instance) then toque else nil
	Fogo.explodir(workspace, ponto, tamanho, chao and chao.Position.Y, poder)
	Sons.tocar("FogoExplode", ponto)
	abalar(ponto, poder)
end

local function lancar(magia: any, personagem: Model, n: number, bola: any, onde: Vector3, direcao: Vector3, meu: boolean)
	bola:por(onde, 1)
	bola:voar(direcao * magia.velocidade)
	table.insert(voos, {
		magia = magia, personagem = personagem, n = n, bola = bola, onde = onde, direcao = direcao,
		resta = magia.alcance, meu = meu, espera = 0,
	})
end

local function voar(dt: number)
	for i = #voos, 1, -1 do
		local voo = voos[i]
		local passo = math.min(voo.magia.velocidade * dt, voo.resta)
		local toque = if passo > 0 then procurar(voo.onde, voo.direcao * passo, GROSSURA, { voo.personagem }) else nil
		if voo.meu and (toque or voo.resta - passo <= 0) then
			-- Um pouco antes do que ela tocou, para a explosão não ficar dentro da parede
			local ponto = if toque then voo.onde + voo.direcao * toque.Distance else voo.onde + voo.direcao * passo
			table.remove(voos, i)
			explodir(voo, ponto)
			evento:FireServer("Estourar", voo.n, ponto)
		elseif toque or passo <= 0 then
			-- A bola dos outros espera o servidor dizer onde bateu
			voo.onde += voo.direcao * (if toque then toque.Distance else 0)
			voo.resta = 0
			voo.bola:por(voo.onde, 1)
			voo.espera += dt
			if voo.espera > 1 then
				table.remove(voos, i)
				voo.bola:apagar()
			end
		else
			voo.onde += voo.direcao * passo
			voo.resta -= passo
			voo.bola:por(voo.onde, 1)
		end
	end
end

--------------------------------------------------------------------------------
-- CÍRCULO E PILAR
--------------------------------------------------------------------------------

local function apagarCirculo(personagem: Model)
	local circulo = circulos[personagem]
	if circulo then
		circulos[personagem] = nil
		circulo:apagar()
		Sons.calar(circulo.som, 0.15)
	end
end

local function circuloDe(personagem: Model, magia: any): any
	local circulo = circulos[personagem]
	if not circulo then
		local quem = Magias.dono(personagem)
		circulo = PilarDeFogo.circulo(workspace, Magias.raio(quem, magia), Magias.poder(quem))
		circulos[personagem] = circulo
		personagem.Destroying:Once(function()
			apagarCirculo(personagem)
		end)
	end
	return circulo
end

-- A mão bateu no chão: o fogo dela some ali, e o círculo se abre no alvo
local function riscar(personagem: Model, magia: any, ponto: Vector3)
	local bola, mao = Conjuro.largar(personagem)
	if bola then
		bola:sumir()
	end
	local circulo = circuloDe(personagem, magia)
	circulo:por(ponto)
	circulo:acender(magia.brota)
	circulo.som = Sons.tocar("CirculoArcano", ponto)
	if mao then
		PilarDeFogo.toque(workspace, mao, Magias.poder(Magias.dono(personagem)))
		Sons.tocar("Queda", mao, { volume = 0.6, tom = 1.15 })
	end
end

local function brotar(personagem: Model)
	local circulo = circulos[personagem]
	if not circulo then
		return
	end
	circulos[personagem] = nil
	circulo:brotar()
	Sons.tocar("FogoPilar", circulo.ponto)
	abalar(circulo.ponto, 0.25 + 0.75 * circulo.poder)
end

--------------------------------------------------------------------------------
-- LANÇAR
--------------------------------------------------------------------------------

for casa = 1, Magias.CASAS do
	Teclas.aoApertar("Magia" .. casa, function()
		-- Com o menu aberto a tecla é da aba Magias
		if Grimorio.na(casa) and not MenuJogo.aberto() and not MenuInicial.aberto() then
			pedido = { casa = casa, ate = os.clock() + MEMORIA }
		end
	end)
	Teclas.aoSoltar("Magia" .. casa, function(cancelada)
		-- Trocou de janela segurando: desiste em vez de lançar
		if cancelada and atual and atual.casa == casa and not atual.soltou then
			atual.cancelado = true
		end
	end)
end

local function devolver(quem: Lancamento)
	atual = nil
	Velocidade.impor("Magia", nil)
	Giro.pedir("Magia", nil)
	quem.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
end

local function desistir(quem: Lancamento)
	if not quem.saiu then
		Conjuro.cancelar(quem.personagem)
		apagarCirculo(quem.personagem)
		evento:FireServer("Cancelar")
	end
	devolver(quem)
end

-- Alguma coisa ainda segura o corpo? O pedido espera ela acabar
local function livre(personagem: Model, humanoid: Humanoid): boolean
	local t, golpe = Golpe.atual(personagem)
	return noChao(humanoid) and (not t or t >= golpe.encadeia) and not Golpe.preso(personagem) and not Conjuro.ocupado(personagem)
		and not Passo.instante(personagem) and not Rolamento.instante(personagem) and not Vigor.ofegante()
		and personagem:GetAttribute("Atordoado") ~= true
end

local function comecar(personagem: Model, humanoid: Humanoid, root: BasePart, casa: number)
	local magia = Grimorio.na(casa)
	pedido = nil
	if not magia then
		return
	elseif Grimorio.falta(magia) > 0 then
		Grimorio.recusar(magia, "Recarga")
		return
	elseif not Grimorio.temMana(magia) then
		Grimorio.recusar(magia, "Mana")
		return
	end
	if Golpe.atual(personagem) then
		Golpe.encerrar(personagem)
		ataque:FireServer("Fim")
	end
	atual = {
		magia = magia, casa = casa, personagem = personagem, humanoid = humanoid, root = root,
		entrada = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude, golpes = golpesLevados(personagem),
		soltou = false, saiu = false, ponto = root.Position, achou = false,
	}
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	Conjuro.iniciar(personagem, magia.id)
	evento:FireServer("Conjurar", magia.id)
end

-- O que está embaixo do mouse; com a trava, no centro da tela
local function visar(quem: Lancamento)
	local camera = workspace.CurrentCamera
	local origem, direcao = camera.CFrame.Position, camera.CFrame.LookVector
	if not Giro.pediu("Trava") then
		local mouse = UserInputService:GetMouseLocation()
		direcao = camera:ViewportPointToRay(mouse.X, mouse.Y).Direction.Unit
	end
	local longe = (origem - quem.root.Position).Magnitude + quem.magia.alcance
	local toque = procurar(origem, direcao * longe, 0, { quem.personagem })
	quem.ponto, quem.achou = if toque then toque.Position else origem + direcao * longe, toque ~= nil
end

-- O corpo olha para a mira: com a trava, para onde a câmera olha
local function acompanhar(quem: Lancamento, dt: number)
	local olhar, altura = Giro.daCamera(), workspace.CurrentCamera.CFrame.LookVector.Y
	if not Giro.pediu("Trava") then
		local ate = quem.ponto - quem.root.Position
		olhar = if (ate * Vector3.new(1, 0, 1)).Magnitude > PERTO then Giro.noPlano(ate) else nil
		altura = if ate.Magnitude > PERTO then ate.Unit.Y else 0
	end
	quem.olhar = olhar or quem.olhar or Giro.noPlano(quem.root.CFrame.LookVector)
	local graus = math.deg(math.asin(math.clamp(altura, -1, 1)))
	local antes = quem.sobe or graus
	quem.sobe = antes + (graus - antes) * (1 - math.exp(-RAPIDEZ_MIRA * dt))
	Conjuro.inclinar(quem.personagem, quem.sobe)
end

-- Da mão até a mira
local function mirar(quem: Lancamento, de: Vector3): Vector3
	local ate = quem.ponto - de
	-- Algo entre a câmera e o personagem: a bola não volta para trás
	if Giro.pediu("Trava") and ate:Dot(quem.root.CFrame.LookVector) < 2 then
		return workspace.CurrentCamera.CFrame.LookVector
	end
	return if ate.Magnitude > 0.1 then ate.Unit else quem.root.CFrame.LookVector
end

-- O chão embaixo da mira, dentro do alcance
local function mirarChao(quem: Lancamento): Vector3?
	local alvo = quem.ponto
	if not quem.achou then
		alvo = Vector3.new(alvo.X, quem.root.Position.Y, alvo.Z) -- mirou o céu
	end
	return MiraChao.ponto(quem.root.Position, alvo, quem.magia.alcance, { quem.personagem })
end

local function continuarPilar(quem: Lancamento, segurando: number?, lancando: number?)
	local personagem, magia = quem.personagem, quem.magia
	if segurando then
		quem.alvo = mirarChao(quem) or quem.alvo
		if quem.alvo then
			-- Só quem lança vê o círculo apagado antes de ele se abrir
			circuloDe(personagem, magia):por(quem.alvo)
		end
		if segurando >= magia.formar and quem.alvo and not Teclas.apertada("Magia" .. quem.casa) then
			quem.soltou = true
			Conjuro.soltar(personagem)
			evento:FireServer("Soltar")
		end
		return
	end
	local alvo, t = quem.alvo :: Vector3, lancando :: number
	-- Com a mão no chão a câmera fica livre, e o corpo olha para o círculo
	local para = Giro.noPlano(alvo - quem.root.Position)
	if para then
		Giro.pedir("Magia", para, PRIORIDADE, RAPIDEZ_GIRO)
	end
	if t >= Magias.SOLTA and not quem.riscou then
		quem.riscou = true
		riscar(personagem, magia, alvo)
		Grimorio.recarregar(magia)
		evento:FireServer("Lancar", alvo)
	end
	if t >= Magias.SOLTA + magia.brota and not quem.saiu then
		quem.saiu = true
		brotar(personagem)
	end
	if t >= Magias.livre(magia) then
		devolver(quem)
	end
end

local function continuar(quem: Lancamento, dt: number)
	local personagem, humanoid = quem.personagem, quem.humanoid
	local segurando, lancando = Conjuro.segurando(personagem), Conjuro.lancando(personagem)
	-- Levou um golpe, morreu, caiu ou esquivou: a magia se desfaz
	if quem.cancelado or humanoid.Health <= 0 or not quem.root:IsDescendantOf(workspace) or (not segurando and not lancando)
		or (not quem.saiu and (golpesLevados(personagem) ~= quem.golpes or Golpe.preso(personagem) or Golpe.atual(personagem) or humanoid.Sit or MenuJogo.aberto()))
		or Rolamento.instante(personagem) or Passo.instante(personagem) then
		desistir(quem)
		return
	end
	-- Depois que a magia saiu o corpo termina o movimento sem seguir o mouse
	if not quem.saiu then
		visar(quem)
		acompanhar(quem, dt)
	end
	Giro.pedir("Magia", quem.olhar, PRIORIDADE, RAPIDEZ_GIRO)
	local desde = (segurando or 0) + (if lancando then 1 else 0)
	Velocidade.impor("Magia", if desde < 0.6 then quem.entrada * math.exp(-FREIO * desde) else 0)

	if quem.magia.forma == "pilar" then
		continuarPilar(quem, segurando, lancando)
	elseif segurando and segurando >= quem.magia.formar and not Teclas.apertada("Magia" .. quem.casa) then
		quem.soltou = true
		Conjuro.soltar(personagem)
		evento:FireServer("Soltar")
	elseif lancando and lancando >= Magias.SOLTA and not quem.saiu then
		local bola, onde = Conjuro.largar(personagem)
		if not bola or not onde then
			desistir(quem)
			return
		end
		quem.saiu = true
		contagem += 1
		local direcao = mirar(quem, onde)
		Grimorio.recarregar(quem.magia)
		evento:FireServer("Lancar", contagem, onde, onde + direcao * 10)
		-- Encostado numa parede a mão já passou dela: explode ali mesmo
		local peito = quem.root.Position
		local toque = procurar(peito, onde - peito, 0, { personagem })
		lancar(quem.magia, personagem, contagem, bola, if toque then toque.Position - (onde - peito).Unit * 0.3 else onde, direcao, true)
	elseif lancando and lancando >= Magias.livre(quem.magia) then
		devolver(quem)
	end
end

-- Depois dos controles, do Dash, do Bloqueio e do Ataque: o que eles decidiram neste quadro já vale
RunService:BindToRenderStep("Magia", Enum.RenderPriority.Input.Value + 4, function(dt)
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if atual and atual.personagem ~= personagem then
		desistir(atual)
	end
	if atual then
		continuar(atual, dt)
	end
	local agora = pedido
	if not agora then
		return
	elseif os.clock() > agora.ate or not personagem or not humanoid or not root or humanoid.Health <= 0 or root.Anchored then
		pedido = nil
	elseif not atual and livre(personagem, humanoid) then
		comecar(personagem, humanoid, root, agora.casa)
	end
end)

-- Antes de desenhar: a bola anda e o Fogo a põe no lugar no mesmo quadro
RunService.PreSimulation:Connect(function(dt)
	voar(math.min(dt, 0.1))
end)

--------------------------------------------------------------------------------
-- O QUE O SERVIDOR CONTA
--------------------------------------------------------------------------------

evento.OnClientEvent:Connect(function(acao: string, personagem: Model?, a: any, b: any, c: any, d: any)
	if not personagem then
		return -- longe demais para existir aqui
	end
	if acao == "Conjurou" then
		Conjuro.iniciar(personagem, a)
	elseif acao == "Soltou" then
		Conjuro.soltar(personagem)
	elseif acao == "Cancelou" then
		Conjuro.cancelar(personagem)
		apagarCirculo(personagem)
	elseif acao == "Riscou" then
		local magia = Magias.obter(a)
		if magia then
			riscar(personagem, magia, b)
		end
	elseif acao == "Brotou" then
		brotar(personagem)
	elseif acao == "Lancou" then
		local magia = Magias.obter(a)
		if magia then
			lancar(magia, personagem, b, Conjuro.largar(personagem) or Fogo.bola(workspace, Magias.poder(Magias.dono(personagem))), c, d, false)
		end
	elseif acao == "Estourou" then
		for i, voo in voos do
			if voo.personagem == personagem and voo.n == a and not voo.meu then
				table.remove(voos, i)
				explodir(voo, b)
				return
			end
		end
	elseif acao == "Queimou" then
		for _, acerto in b do
			if acerto.alvo then
				Impactos.queimar(acerto.alvo, a, acerto.resultado)
			end
		end
	end
end)
