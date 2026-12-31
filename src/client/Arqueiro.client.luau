--!strict
-- Arqueiro: com o arco nas mãos, segurar o ataque pesado mira e um clique do leve solta a flecha; segurar o leve carrega
-- o tiro forte, que quebra a defesa. Em todo tiro os pés ficam presos no chão; sem mirar, o leve é o combo de
-- perto (Ataque). O corpo de quem mira é do ArcoMao, a câmera no ombro da Trava e o dano do ArcoService (servidor).
-- Aqui também voam as flechas de todos: as do próprio jogador na hora, as dos outros quando o servidor avisa.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Arco = require(ReplicatedStorage:WaitForChild("Arco")) :: any
local ZonaSegura = require(ReplicatedStorage:WaitForChild("ZonaSegura")) :: any
local ArcoMao = require(script.Parent:WaitForChild("ArcoMao")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Impactos = require(script.Parent:WaitForChild("Impactos")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any
local Porte = require(script.Parent:WaitForChild("Porte")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any
local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local Sons = require(script.Parent:WaitForChild("Sons")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any
local Velocidade = require(script.Parent:WaitForChild("Velocidade")) :: any
local Vigor = require(script.Parent:WaitForChild("Vigor")) :: any

local MEMORIA = 0.8 -- segundos que um clique espera a corda chegar ao rosto
local LONGE = 130 -- studs: onde ela passa pelo centro da tela quando não há nada na mira
local GROSSURA = 0.22 -- raio dela para bater nas coisas
local FUNDO = 0.45 -- studs que a ponta entra no que ela acerta
local FICA_CHAO, FICA_CORPO = 6, 4 -- segundos cravada
local MUITAS = 40 -- cravadas ao mesmo tempo: passou disso, a mais velha some
local PONTA = 3.1 -- do fim dela à ponta
local FREIO = 14 -- quem andava mirando planta os pés para atirar
local ESPERA = 1 -- segundos que a flecha dos outros espera o servidor dizer que acertou

local jogador = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("ArcoEvent") :: RemoteEvent
local ataque = ReplicatedStorage:WaitForChild("AtaqueEvent") :: RemoteEvent

type Voo = {
	personagem: Model, n: number, meu: boolean, forte: boolean, modelo: Model, haste: BasePart, encaixe: CFrame,
	origem: Vector3, partida: Vector3, t: number, onde: Vector3, espera: number?,
}

local querMirar = false
local mirava = false
local tiroAte = 0
local leveDesde: number? = nil -- quando o leve foi apertado, se ainda está preso
local cargaDesde: number? = nil -- quando o tiro forte começou a carregar
local firme: { desde: number, entrada: number, humanoid: Humanoid }? = nil -- os pés presos no chão
local presoAte = 0
local contagem = 0
local voos: { Voo } = {}
local cravadas: { Model } = {}
local puxou: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local tensao: { [Model]: { som: Sound?, cheia: boolean } } = setmetatable({}, { __mode = "k" }) :: any

local pasta = Instance.new("Folder")
pasta.Name = "Flechas"
pasta.Parent = workspace

local raio = RaycastParams.new()
raio.FilterType = Enum.RaycastFilterType.Exclude

-- Quem é dono da peça, se for alguém
local function dono(peca: Instance): Model?
	local modelo = peca:FindFirstAncestorOfClass("Model")
	while modelo and not modelo:FindFirstChildOfClass("Humanoid") do
		modelo = modelo:FindFirstAncestorOfClass("Model")
	end
	return modelo
end

-- O que a linha encontra, passando por enfeites que não colidem
local function procurar(de: Vector3, para: Vector3, grossura: number, eu: Model): RaycastResult?
	raio.FilterDescendantsInstances = { eu, pasta }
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

local function sumir(voo: Voo)
	voo.modelo:Destroy()
end

local function por(voo: Voo, onde: Vector3, rumo: Vector3)
	voo.onde = onde
	-- "onde" é a ponta: é ela que bate
	voo.haste.CFrame = CFrame.lookAt(onde, onde + rumo) * CFrame.new(0, 0, PONTA) * voo.encaixe
end

local function lancar(personagem: Model, n: number, origem: Vector3, partida: Vector3, meu: boolean, forte: boolean)
	local item = Arco.naMao(personagem)
	local modelo, haste = Porte.copiar(if item then item.arco.flecha else "FlechaCaca", "Haste")
	if not modelo or not haste then
		return
	end
	local voo: Voo = {
		personagem = personagem, n = n, meu = meu, forte = forte, modelo = modelo, haste = haste, encaixe = haste.CFrame,
		origem = origem, partida = partida, t = 0, onde = origem,
	}
	haste.Anchored = true
	-- Um risco fino atrás dela, só o bastante para o olho seguir
	local cima, baixo = Instance.new("Attachment"), Instance.new("Attachment")
	local largo = if forte then 0.11 else 0.05
	cima.Position, baixo.Position = Vector3.new(0, largo, 1.4), Vector3.new(0, -largo, 1.4)
	cima.Parent, baixo.Parent = haste, haste
	local risco = Instance.new("Trail")
	risco.Attachment0, risco.Attachment1 = cima, baixo
	risco.Lifetime = if forte then 0.16 else 0.09
	risco.FaceCamera = true
	risco.LightInfluence = 0.6
	risco.Color = ColorSequence.new(Color3.fromHex("EDE6D6"))
	risco.Transparency = NumberSequence.new(if forte then 0.35 else 0.62, 1)
	risco.Parent = haste
	por(voo, origem, partida)
	modelo.Parent = pasta
	table.insert(voos, voo)
	Sons.tocar("ArcoSolta", origem, if forte then { volume = 1.3, tom = 0.84 } else nil)
end

-- Fica espetada onde bateu, no chão ou em alguém
local function cravar(voo: Voo, ponto: Vector3, peca: BasePart?, alvo: Model?)
	local rumo = voo.partida - Vector3.yAxis * (Arco.QUEDA * voo.t)
	por(voo, ponto + rumo.Unit * FUNDO, rumo)
	if alvo and peca then
		local solda = Instance.new("Weld")
		solda.Part0, solda.Part1 = peca, voo.haste
		solda.C0 = peca.CFrame:ToObjectSpace(voo.haste.CFrame)
		solda.Parent = voo.haste
		voo.haste.Anchored = false
	else
		Sons.tocar("FlechaCrava", ponto)
	end
	Debris:AddItem(voo.modelo, if alvo then FICA_CORPO else FICA_CHAO)
	table.insert(cravadas, voo.modelo)
	if #cravadas > MUITAS then
		(table.remove(cravadas, 1) :: Model):Destroy()
	end
end

-- A peça do corpo de "alvo" mais perto do ponto: a flecha dos outros só sabe em quem bateu
local function pecaPerto(alvo: Model, ponto: Vector3): BasePart?
	local melhor: BasePart?, menor = nil, math.huge
	for _, nome in { "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg", "Left Shin", "Right Shin" } do
		local peca = alvo:FindFirstChild(nome)
		if peca and peca:IsA("BasePart") and (peca.Position - ponto).Magnitude < menor then
			melhor, menor = peca, (peca.Position - ponto).Magnitude
		end
	end
	return melhor
end

local function bater(voo: Voo, ponto: Vector3, peca: BasePart, alvo: Model?): boolean
	if not alvo or ZonaSegura.impede(voo.personagem, alvo) then
		cravar(voo, ponto, peca, alvo)
		return true
	elseif not voo.meu then
		voo.espera = 0 -- quem diz se acertou alguém é o servidor
		return false
	end
	local root = voo.personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
	local vivo = alvo:FindFirstChildOfClass("Humanoid")
	if root and vivo and vivo.Health > 0 then
		evento:FireServer("Cravou", voo.n, ponto, alvo)
		Impactos.acertar(root, alvo, ponto, voo.forte, false, true)
	end
	if alvo:GetAttribute("Bloqueando") == true and not voo.forte then
		sumir(voo) -- quebra na defesa
	else
		cravar(voo, ponto, peca, alvo)
	end
	return true
end

local function voar(voo: Voo, dt: number): boolean
	if voo.espera then
		voo.espera += dt
		if voo.espera > ESPERA then
			sumir(voo)
			return true
		end
		return false
	end
	voo.t += dt
	local novo = Arco.lugar(voo.origem, voo.partida, voo.t)
	local passo = novo - voo.onde
	local toque = procurar(voo.onde, passo, GROSSURA, voo.personagem)
	if toque then
		return bater(voo, voo.onde + passo.Unit * toque.Distance, toque.Instance, dono(toque.Instance))
	elseif voo.t >= Arco.VOO then
		sumir(voo)
		return true
	end
	por(voo, novo, passo)
	return false
end

-- Antes de desenhar, como as magias
RunService.PreSimulation:Connect(function(dt)
	for i = #voos, 1, -1 do
		if voar(voos[i], math.min(dt, 0.1)) then
			table.remove(voos, i)
		end
	end
	for i = #cravadas, 1, -1 do
		if not cravadas[i].Parent then
			table.remove(cravadas, i)
		end
	end
end)

--------------------------------------------------------------------------------
-- MIRAR E SOLTAR
--------------------------------------------------------------------------------

Teclas.aoApertar("AtaquePesado", function()
	querMirar = true
end)
Teclas.aoSoltar("AtaquePesado", function()
	querMirar = false
end)
Teclas.aoApertar("AtaqueLeve", function()
	if mirava then
		leveDesde = os.clock()
	end
end)
-- O tiro sai ao soltar: é aí que se sabe se era um clique ou uma carga
Teclas.aoSoltar("AtaqueLeve", function(cancelada: boolean?)
	if leveDesde and not cancelada then
		tiroAte = os.clock() + MEMORIA
	end
	leveDesde = nil
end)

local function podeMirar(personagem: Model, humanoid: Humanoid): boolean
	return Arco.naMao(personagem) ~= nil and humanoid.Health > 0 and not humanoid.Sit and Saque.comArco(personagem)
		and Saque.sacada(personagem) and not Vigor.ofegante() and not MenuInicial.aberto() and not MenuJogo.aberto()
end

-- O ponto que o centro da tela aponta
local function alvoDaTela(personagem: Model, de: Vector3, frente: Vector3): Vector3
	local camera = workspace.CurrentCamera.CFrame
	local longe = (camera.Position - de).Magnitude + LONGE
	local toque = procurar(camera.Position, camera.LookVector * longe, 0, personagem)
	local ponto = if toque then toque.Position else camera.Position + camera.LookVector * longe
	-- Algo entre a câmera e o arqueiro: a flecha não volta para trás
	return if (ponto - de):Dot(frente) < 3 then de + camera.LookVector * longe else ponto
end

-- Para de carregar. "avisa" = o servidor ainda não sabe (o tiro já conta para ele)
local function largar(personagem: Model?, avisa: boolean)
	if not cargaDesde then
		return
	end
	cargaDesde = nil
	if personagem then
		ArcoMao.pedirCarga(personagem, false)
	end
	if avisa then
		evento:FireServer("Carregar", false)
	end
end

-- Prende os pés no chão, ou solta. A cada quadro
local function firmar(personagem: Model?, humanoid: Humanoid?, root: BasePart?, sim: boolean)
	local atual = firme
	if not sim or not humanoid or not root then
		if atual then
			firme = nil
			Velocidade.impor("Arco", nil)
			if not (personagem and Rolamento.instante(personagem)) then -- rolando, quem devolve o pulo é o Dash
				atual.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
			end
		end
		return
	end
	if not atual then
		atual = { desde = os.clock(), entrada = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude, humanoid = humanoid }
		firme = atual
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end
	local desde = os.clock() - (atual :: any).desde
	Velocidade.impor("Arco", if desde < 0.4 then (atual :: any).entrada * math.exp(-FREIO * desde) else 0)
end

local function carregar(personagem: Model)
	cargaDesde = os.clock()
	ArcoMao.pedirCarga(personagem, true)
	evento:FireServer("Carregar", true)
end

local function atirar(personagem: Model, root: BasePart, forte: boolean)
	local daMao = ArcoMao.soltar(personagem, forte)
	if not daMao then
		return
	end
	tiroAte, presoAte = 0, os.clock() + Arco.PRESO
	contagem += 1
	local origem = root.CFrame * daMao
	-- Encostado numa parede a mão já passou dela: sai do peito, e crava ali mesmo
	local peito = root.Position + Vector3.yAxis
	if procurar(peito, origem - peito, 0, personagem) then
		origem = peito
	end
	local partida = Arco.partida(origem, alvoDaTela(personagem, origem, root.CFrame.LookVector), forte)
	Vigor.gastar(if forte then Arco.CARGA_VIGOR else Arco.VIGOR)
	evento:FireServer("Atirar", contagem, origem, partida, forte)
	lancar(personagem, contagem, origem, partida, true, forte)
end

-- Depois do Ataque: o golpe que começou neste quadro já vale
RunService:BindToRenderStep("Arqueiro", Enum.RenderPriority.Input.Value + 5, function()
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not personagem or not humanoid or not root then
		mirava, leveDesde = false, nil
		largar(nil, false)
		firmar(nil, nil, nil, false)
		Velocidade.limitar("Mira", nil)
		return
	end
	local mira = querMirar and podeMirar(personagem, humanoid)
	if mira then
		-- Passado o corte, mirar solta o resto do golpe
		local t, golpe, id = Golpe.atual(personagem)
		if t and id ~= "Tranco" and id ~= "Quebrada" and t >= golpe.solta then
			Golpe.encerrar(personagem)
			ataque:FireServer("Fim")
		end
	end
	if mira ~= mirava then
		mirava = mira
		tiroAte, leveDesde = 0, nil
		largar(personagem, true)
		evento:FireServer("Mirar", mira)
	end
	ArcoMao.pedir(personagem, mira)
	Velocidade.limitar("Mira", if mira then Arco.PARADA else nil)
	local agora = os.clock()
	local outraCoisa = Golpe.atual(personagem) ~= nil or Rolamento.instante(personagem) ~= nil or Saque.bloqueando(personagem) or humanoid.Health <= 0
	if outraCoisa then
		presoAte = 0
	end
	-- Do botão descer até a flecha sair, e mais um pouco: não dá para atirar andando
	firmar(personagem, humanoid, root, not outraCoisa and (agora < presoAte or mira and (leveDesde ~= nil or agora < tiroAte)))
	if not mira then
		return
	end
	ArcoMao.inclinar(personagem, math.deg(math.asin(math.clamp(workspace.CurrentCamera.CFrame.LookVector.Y, -1, 1))))
	if outraCoisa then
		if cargaDesde then -- levou um golpe, rolou ou subiu a guarda: perde a carga, e soltar o botão não atira
			largar(personagem, true)
			leveDesde = nil
		end
		return
	end
	local pronta = ArcoMao.puxada(personagem) >= 1 and Vigor.pode()
	if agora < tiroAte then
		if pronta then
			local forte = cargaDesde ~= nil and agora - cargaDesde >= Arco.CARGA
			largar(personagem, not forte)
			atirar(personagem, root, forte)
		end
	elseif leveDesde and not cargaDesde and pronta and agora - leveDesde >= Arco.SEGURA then
		carregar(personagem)
	elseif cargaDesde and not leveDesde then
		largar(personagem, true) -- o botão foi solto por fora do jogo
	end
end)

--------------------------------------------------------------------------------
-- OS OUTROS, E O QUE O SERVIDOR CONTA
--------------------------------------------------------------------------------

local function achar(personagem: Model, n: number): number?
	for i, voo in voos do
		if voo.personagem == personagem and voo.n == n and not voo.meu then
			return i
		end
	end
	return nil
end

evento.OnClientEvent:Connect(function(acao: string, personagem: Model?, a: any, b: any, c: any, d: any, n: any, forte: any)
	if not personagem then
		return -- longe demais para existir aqui
	end
	if acao == "Atirou" then
		ArcoMao.inclinar(personagem, math.deg(math.asin(math.clamp(c.Unit.Y, -1, 1))))
		ArcoMao.soltar(personagem, d == true)
		lancar(personagem, a, b, c, false, d == true)
	elseif acao == "Sumiu" then
		local i = achar(personagem, a)
		if i then
			sumir(table.remove(voos, i) :: Voo)
		end
	elseif acao == "Feriu" and a then
		local i = achar(personagem, n)
		if i then
			local voo = table.remove(voos, i) :: Voo
			if c == "Normal" or forte then
				cravar(voo, b, pecaPerto(a, b), a)
			else
				sumir(voo)
			end
		end
		Impactos.resultado(personagem, a, b, c, forte == true, personagem == jogador.Character, true)
	end
end)

-- A corda cede mais um pouco e, na força toda, um toque avisa
local function somDaCarga(personagem: Model, root: BasePart, perto: boolean)
	local atual = tensao[personagem]
	if not ArcoMao.carregando(personagem) then
		if atual then
			Sons.calar(atual.som, 0.09)
			tensao[personagem] = nil
		end
		return
	end
	if not atual then
		atual = { som = if perto then Sons.tocar("ArcoPuxa", root, { tom = 0.72, volume = 0.9 }) else nil, cheia = false }
		tensao[personagem] = atual
	end
	if not atual.cheia and ArcoMao.carga(personagem) >= 1 then
		atual.cheia = true
		if perto then
			Sons.tocar("CargaCheia", root)
		end
		if personagem == jogador.Character then
			local ponta = ArcoMao.ponta(personagem)
			if ponta then
				Impactos.carregou(root.CFrame * ponta)
			end
		end
	end
end

-- O rangido da corda, de todos: começa quando ela sai do lugar
RunService.PreRender:Connect(function()
	for _, outro in Players:GetPlayers() do
		local personagem = outro.Character
		local root = personagem and personagem:FindFirstChild("HumanoidRootPart")
		if personagem and root and root:IsA("BasePart") then
			local puxa = ArcoMao.puxada(personagem) > 0
			local perto = (workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude < 60
			somDaCarga(personagem, root, perto)
			if puxa and not puxou[personagem] and perto then
				Sons.tocar("ArcoPuxa", root)
			end
			puxou[personagem] = puxa
		end
	end
end)
