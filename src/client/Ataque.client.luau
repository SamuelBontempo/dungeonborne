--!strict
-- Ataque: clique esquerdo faz o combo de 5 golpes, clique direito o golpe pesado; correndo, cada
-- um tem a sua versão. Aqui ficam os cliques, a ordem do combo, o impulso do corpo e o acerto.
-- As poses ficam em PosesGolpe, os números em Golpes e o dano no servidor (AtaqueHandler).

local MEMORIA = 0.35 -- clicar um pouco antes da hora ainda conta
local RETOMAR = 0.35 -- tempo depois de um golpe em que o combo continua de onde parou
local CORRENDO = 15 -- studs/s a partir dos quais o golpe é o de corrida
local PARADO = 0.4 -- parte do impulso quando nenhuma tecla de andar está apertada
local PERTO = 3.1 -- não empurra o alvo: para a esta distância dele
local AJUDA_ALCANCE, AJUDA_ANGULO = 9, 60 -- sem a trava, o golpe vira para um alvo próximo
local TOQUE, ARRASTO = 0.22, 8 -- sem a trava, segurar o botão direito gira a câmera: só o toque ataca
local RAIO_LAMINA = 0.75 -- folga em volta da lâmina

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Golpes = require(ReplicatedStorage:WaitForChild("Golpes")) :: any
local Giro = require(script.Parent:WaitForChild("Giro")) :: any
local Impactos = require(script.Parent:WaitForChild("Impactos")) :: any
local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any
local Passo = require(script.Parent:WaitForChild("Passo")) :: any
local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any

local jogador = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("AtaqueEvent") :: RemoteEvent

type Pedido = { pesado: boolean, ate: number }
type Controle = {
	id: string,
	personagem: Model,
	humanoid: Humanoid,
	root: BasePart,
	walkSpeed: number, -- velocidade de antes, devolvida no fim
	olhar: Vector3,
	forca: number, -- quanto do impulso vale
	alvo: BasePart?,
	atingidos: { [Model]: boolean },
	lamina: CFrame?, -- onde a lâmina estava no quadro anterior
}

local pedido: Pedido? = nil
local controle: Controle? = nil
local proximo: string? = nil -- próximo golpe do combo, enquanto dá para retomar
local retomarAte = 0

--------------------------------------------------------------------------------
-- Cliques
--------------------------------------------------------------------------------

local function podeClicar(): boolean
	local playerGui = jogador:FindFirstChildOfClass("PlayerGui")
	return not (playerGui and playerGui:FindFirstChild("MainMenuGui")) and not MenuJogo.aberto()
end

local function pedir(pesado: boolean)
	pedido = { pesado = pesado, ate = os.clock() + MEMORIA }
end

local direitoEm: number? = nil
local arrastado = 0

UserInputService.InputBegan:Connect(function(input, naInterface)
	if naInterface or not podeClicar() then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		pedir(false)
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		if Giro.pediu("Trava") then
			pedir(true)
		else
			direitoEm, arrastado = os.clock(), 0
		end
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if direitoEm and input.UserInputType == Enum.UserInputType.MouseMovement then
		arrastado += Vector2.new(input.Delta.X, input.Delta.Y).Magnitude
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 and direitoEm then
		if os.clock() - direitoEm < TOQUE and arrastado < ARRASTO and podeClicar() then
			pedir(true)
		end
		direitoEm = nil
	end
end)

--------------------------------------------------------------------------------
-- Alvo e acerto
--------------------------------------------------------------------------------

-- Personagem ou inimigo vivo a que a peça pertence
local function donoDe(peca: Instance, eu: Model): (Model?, BasePart?)
	local modelo = peca:FindFirstAncestorOfClass("Model")
	while modelo do
		local humanoid = modelo:FindFirstChildOfClass("Humanoid")
		if humanoid then
			local root = modelo:FindFirstChild("HumanoidRootPart")
			if modelo == eu or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
				return nil, nil
			end
			return modelo, root
		end
		modelo = modelo:FindFirstAncestorOfClass("Model")
	end
	return nil, nil
end

local function alvoPerto(eu: Model, root: BasePart, olhar: Vector3): BasePart?
	local melhor: BasePart?, menor = nil, math.huge
	for _, peca in workspace:GetPartBoundsInRadius(root.Position, AJUDA_ALCANCE) do
		local modelo, rootAlvo = donoDe(peca, eu)
		if modelo and rootAlvo and rootAlvo ~= melhor then
			local ate = rootAlvo.Position - root.Position
			local direcao = Giro.noPlano(ate)
			if direcao and direcao:Dot(olhar) > math.cos(math.rad(AJUDA_ANGULO)) and ate.Magnitude < menor then
				melhor, menor = rootAlvo, ate.Magnitude
			end
		end
	end
	return melhor
end

-- Procura quem está no caminho da lâmina entre o quadro anterior e este
local function cortar(atual: Controle, golpe: any)
	local cabo = Saque.cabo(atual.personagem)
	if not cabo then
		return
	end
	local agora = cabo.CFrame * CFrame.new(0, 1.9, 0)
	local antes = atual.lamina or agora
	atual.lamina = agora
	local volta = math.deg(math.acos(math.clamp(agora.UpVector:Dot(antes.UpVector), -1, 1)))
	local partes = math.clamp(math.ceil(volta / 14), 1, 10)
	for i = 1, partes do
		local caixa = antes:Lerp(agora, i / partes)
		for _, peca in workspace:GetPartBoundsInBox(caixa, Vector3.new(RAIO_LAMINA * 2, 4.4, RAIO_LAMINA * 2)) do
			local modelo = donoDe(peca, atual.personagem)
			if modelo and not atual.atingidos[modelo] then
				atual.atingidos[modelo] = true
				local ponto = peca.CFrame:PointToWorldSpace(peca.CFrame:PointToObjectSpace(caixa.Position):Max(-peca.Size / 2):Min(peca.Size / 2))
				evento:FireServer("Acertou", modelo, ponto)
				-- Tudo o que quem bateu sente é na hora, sem esperar o servidor
				Golpe.congelar(atual.personagem, golpe.parada)
				Impactos.acertar(atual.root, modelo, ponto, golpe.pesado == true)
			end
		end
	end
end

--------------------------------------------------------------------------------
-- Golpe em andamento
--------------------------------------------------------------------------------

local function soltar()
	local atual = controle
	if not atual then
		return
	end
	controle = nil
	atual.humanoid.WalkSpeed = atual.walkSpeed
	atual.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	Giro.pedir("Golpe", nil)
end

Golpe.aoTerminar = function(personagem: Model)
	if controle and controle.personagem == personagem then
		soltar()
	end
end

-- Assume o corpo no começo de cada golpe; no meio do combo aproveita a velocidade já guardada
local function assumir(personagem: Model, humanoid: Humanoid, root: BasePart, id: string)
	local walkSpeed = if controle then controle.walkSpeed else humanoid.WalkSpeed
	local pedida: Vector3? = Giro.noPlano(humanoid.MoveDirection)
	local frente = (Giro.noPlano(root.CFrame.LookVector) or -Vector3.zAxis) :: Vector3
	local olhar, alvo = frente, nil :: BasePart?
	if id ~= "Quebrada" then
		if Giro.pediu("Trava") then
			olhar = Giro.daCamera() or frente
			alvo = alvoPerto(personagem, root, olhar)
		else
			olhar = pedida or frente
			alvo = alvoPerto(personagem, root, olhar)
			if alvo then
				olhar = Giro.noPlano(alvo.Position - root.Position) or olhar
			end
		end
	end
	local forca = 1
	if id ~= "Quebrada" then
		forca = if not pedida then PARADO elseif pedida:Dot(olhar) < -0.3 then 0 else 1
	end
	controle = {
		id = id, personagem = personagem, humanoid = humanoid, root = root, walkSpeed = walkSpeed,
		olhar = olhar, forca = forca, alvo = alvo, atingidos = {},
	}
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
end

local function comecar(personagem: Model, humanoid: Humanoid, root: BasePart, id: string)
	Golpe.iniciar(personagem, id)
	assumir(personagem, humanoid, root, id)
	proximo = Golpes[id].proximo
	retomarAte = os.clock() + Golpes[id].duracao + RETOMAR
	pedido = nil
	evento:FireServer("Golpe", id)
end

-- Qual golpe o clique vira
local function escolher(pesado: boolean, humanoid: Humanoid, root: BasePart, emGolpe: boolean): string
	local velocidade = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local correndo = not emGolpe and velocidade > CORRENDO and humanoid.MoveDirection.Magnitude > 0.05
		and humanoid.FloorMaterial ~= Enum.Material.Air
	if pesado then
		return if correndo then "PesadoCorrida" else "Pesado"
	elseif correndo then
		return "Corrida"
	end
	return if proximo and os.clock() < retomarAte then proximo else "Leve1"
end

-- Impulso do golpe: arranca e freia dentro do trecho. Os de corrida começam em t = 0 e já saem
-- embalados, sem perder a velocidade que o corpo trazia
local function impulso(golpe: any, t: number): number
	local a, b, velocidade = golpe.avanco[1], golpe.avanco[2], golpe.avanco[3]
	if t <= a or t >= b then
		return 0
	end
	local u = (t - a) / (b - a)
	local arranque = if a <= 0 then 1 else math.min(1, u * 6 + 0.4)
	return velocidade * arranque * (1 - u * u * u)
end

local function mover(atual: Controle, golpe: any, t: number)
	if atual.alvo and not Giro.pediu("Trava") then
		-- Segue o alvo só até a lâmina sair; depois o golpe é reto
		local direcao = Giro.noPlano(atual.alvo.Position - atual.root.Position)
		if direcao and t < golpe.impacto[1] then
			atual.olhar = direcao
		end
	elseif Giro.pediu("Trava") then
		atual.olhar = Giro.daCamera() or atual.olhar
	end
	Giro.pedir("Golpe", atual.olhar, 3, 26)

	local velocidade = if Golpe.congelado(atual.personagem) then 0 else impulso(golpe, t) * atual.forca
	if atual.alvo and velocidade > 0 then
		local ate = (atual.alvo.Position - atual.root.Position) * Vector3.new(1, 0, 1)
		velocidade *= math.clamp((ate.Magnitude - PERTO) / 1.5, 0, 1)
	end
	atual.humanoid.WalkSpeed = math.abs(velocidade)
	atual.humanoid:Move(if velocidade == 0 then Vector3.zero else atual.olhar * math.sign(velocidade))
end

-- Depois dos controles, do Dash e do Bloqueio: o que eles decidiram neste quadro já vale
RunService:BindToRenderStep("Ataque", Enum.RenderPriority.Input.Value + 3, function()
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if controle and (controle.personagem ~= personagem or not humanoid or humanoid.Health <= 0 or humanoid.Sit) then
		Golpe.encerrar(controle.personagem)
		soltar()
	end
	if not personagem or not humanoid or not root or humanoid.Health <= 0 then
		pedido = nil
		return
	end

	local t, golpe, id = Golpe.atual(personagem)
	local atual = pedido
	if atual and os.clock() > atual.ate then
		pedido, atual = nil, nil
	end
	if atual and (not t or t >= golpe.encadeia) and Saque.pronta(personagem) and not humanoid.Sit
		and not Passo.instante(personagem) and not Rolamento.instante(personagem)
		and humanoid:GetState() ~= Enum.HumanoidStateType.Climbing then
		comecar(personagem, humanoid, root, escolher(atual.pesado, humanoid, root, t ~= nil))
		t, golpe, id = Golpe.atual(personagem)
	end
	if not t or not id then
		return
	end

	-- Defesa quebrada: quem começa é o Saque, pelo aviso do servidor
	if id == "Quebrada" and (not controle or controle.id ~= id) then
		assumir(personagem, humanoid, root, id)
		proximo, pedido = nil, nil
	end
	-- Passada a lâmina, andar corta o resto do golpe
	if t >= golpe.solta and not pedido and humanoid.MoveDirection.Magnitude > 0.05 then
		Golpe.encerrar(personagem)
		evento:FireServer("Fim")
		return
	end
	if controle then
		mover(controle, golpe, t)
	end
end)

-- Depois da física a espada já está na posição que aparece na tela
RunService.PostSimulation:Connect(function()
	local atual = controle
	if not atual then
		return
	end
	local t, golpe = Golpe.atual(atual.personagem)
	if t and golpe.dano > 0 and t >= golpe.impacto[1] and t <= golpe.impacto[2] then
		cortar(atual, golpe)
	else
		atual.lamina = nil
	end
end)

-- Golpes dos outros jogadores e o resultado de todos
evento.OnClientEvent:Connect(function(acao: string, personagem: Model?, a: any, b: any, c: any, d: any)
	if not personagem then
		return
	end
	if acao == "Golpe" then
		Golpe.iniciar(personagem, a)
	elseif acao == "Fim" then
		Golpe.encerrar(personagem)
	elseif acao == "Acertou" and a then
		Impactos.resultado(personagem, a, b, c, d, personagem == jogador.Character)
	end
end)
