--!strict
-- Dash: apertar Q faz o personagem rolar na direção em que está andando
-- (parado, rola para a frente). A animação fica no Rolamento + Animacoes.
-- Com a espada na mão o rolamento vira um passo (módulo Passo): o personagem olha para onde a
-- câmera olha e se desloca para a frente, para trás ou para o lado. Parado, passo para trás.

local TECLA = Enum.KeyCode.Q
local RECARGA = 0.15 -- segundos entre o fim de um rolamento e o começo do próximo
local MEMORIA = 0.25 -- apertar um pouco antes da hora ainda conta
local VELOCIDADE_FINAL_PARADO = 4 -- fim do rolamento sem nenhuma tecla de andar

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local Passo = require(script.Parent:WaitForChild("Passo")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any
local jogador = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("DashEvent") :: RemoteEvent

type Dash = {
	personagem: Model,
	humanoid: Humanoid,
	root: BasePart,
	direcao: Vector3,
	walkSpeed: number, -- velocidade de antes, devolvida no fim
	movimento: any, -- Rolamento ou Passo
	olhar: Vector3?, -- no passo, para onde o corpo fica virado
}

local dash: Dash? = nil
local pedidoAte = 0
local liberadoEm = 0

local function menuAberto(): boolean
	local playerGui = jogador:FindFirstChildOfClass("PlayerGui")
	return playerGui ~= nil and playerGui:FindFirstChild("MainMenuGui") ~= nil
end

-- Direção na horizontal, ou nil se não sobra nada dela
local function noPlano(v: Vector3): Vector3?
	local plano = Vector3.new(v.X, 0, v.Z)
	return if plano.Magnitude > 0.05 then plano.Unit else nil
end

local function comecar()
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not personagem or not humanoid or not root or humanoid.Health <= 0 or root.Anchored then
		return
	end
	-- WalkSpeed 0 = travado por outro script. Sentado, escalando ou no ar também não rola
	local estado = humanoid:GetState()
	local noChao = estado == Enum.HumanoidStateType.Running or estado == Enum.HumanoidStateType.RunningNoPhysics
		or estado == Enum.HumanoidStateType.Landed
	if not noChao or humanoid.FloorMaterial == Enum.Material.Air or humanoid.WalkSpeed <= 0 then
		return
	end

	local corpo = noPlano(root.CFrame.LookVector)
	local pedida = noPlano(humanoid.MoveDirection)
	local olhar: Vector3? = nil
	if Saque.sacada(personagem) then
		local camera = workspace.CurrentCamera
		olhar = if pedida and camera then noPlano(camera.CFrame.LookVector) or corpo else corpo
	end
	local direcao = pedida or (if olhar then -olhar else corpo)
	if not direcao then
		return
	end

	pedidoAte = 0
	dash = {
		personagem = personagem, humanoid = humanoid, root = root,
		direcao = direcao, walkSpeed = humanoid.WalkSpeed,
		movimento = if olhar then Passo else Rolamento, olhar = olhar,
	}
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	if olhar then
		local frente = direcao:Dot(olhar)
		local lado = direcao:Dot(olhar:Cross(Vector3.yAxis))
		humanoid.AutoRotate = false
		Passo.iniciar(personagem, frente, lado)
		evento:FireServer(frente, lado)
	else
		Rolamento.iniciar(personagem)
		evento:FireServer()
	end
end

local function terminar(atual: Dash)
	dash = nil
	liberadoEm = os.clock() + RECARGA
	atual.humanoid.WalkSpeed = atual.walkSpeed
	atual.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	if atual.olhar then
		atual.humanoid.AutoRotate = true
	else
		atual.root.CanCollide = false
	end
end

local function continuar(atual: Dash, dt: number)
	local humanoid = atual.humanoid
	local k = atual.movimento.instante(atual.personagem)
	if not k or humanoid.Health <= 0 or humanoid.Sit or not atual.root:IsDescendantOf(workspace) then
		terminar(atual)
		return
	end

	-- Os controles já escreveram a direção deste quadro; o rolamento passa por cima
	local pedida = humanoid.MoveDirection
	local andando = pedida.Magnitude > 0.05
	humanoid.WalkSpeed = atual.movimento.velocidade(k, if andando then atual.walkSpeed else VELOCIDADE_FINAL_PARADO)
	if not andando or k < 0.85 then
		humanoid:Move(atual.direcao)
	end
	if atual.olhar then
		Passo.virar(atual.root, atual.olhar, 30, dt)
	end
end

-- De cabeça para baixo o tronco e a cabeça bateriam no chão e jogariam o personagem
-- para cima. Durante o rolamento quem colide é o HumanoidRootPart, que fica em pé.
local function trocarColisao(atual: Dash)
	for _, nome in { "Torso", "Head" } do
		local parte = atual.personagem:FindFirstChild(nome)
		if parte and parte:IsA("BasePart") then
			parte.CanCollide = false
		end
	end
	atual.root.CanCollide = true
end

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == TECLA and not UserInputService:GetFocusedTextBox() and not menuAberto() then
		pedidoAte = os.clock() + MEMORIA
	end
end)

-- Rolamento e passo dos outros jogadores (o próprio já começou na hora, sem esperar o servidor)
evento.OnClientEvent:Connect(function(personagem: Model?, frente: number?, lado: number?)
	if personagem and frente and lado then
		Passo.iniciar(personagem, frente, lado)
	elseif personagem then
		Rolamento.iniciar(personagem)
	end
end)

-- Logo depois dos controles (que rodam em Input): mais tarde que isso o Humanoid
-- já leu a direção do quadro e ignora a do rolamento
RunService:BindToRenderStep("Dash", Enum.RenderPriority.Input.Value + 1, function(dt)
	if dash then
		continuar(dash, dt)
	end
	local agora = os.clock()
	if not dash and agora < pedidoAte and agora >= liberadoEm then
		comecar()
	end
end)

-- O Humanoid religa a colisão do tronco e da cabeça a cada passo da física
RunService.PreSimulation:Connect(function()
	if dash and not dash.olhar then
		trocarColisao(dash)
	end
end)
