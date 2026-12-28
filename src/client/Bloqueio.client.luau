--!strict
-- Bloqueio: segurar F com a espada na mão bloqueia. O personagem anda devagar e fica virado para
-- onde a câmera olha. A pose fica no Saque, a velocidade no Animacoes e o dano no Combate (servidor).

local TECLA = Enum.KeyCode.F
local TEMPO_MINIMO = 0.2 -- um toque rápido ainda mostra o bloqueio inteiro
local RAPIDEZ_GIRO = 16

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Saque = require(script.Parent:WaitForChild("Saque")) :: any
local Passo = require(script.Parent:WaitForChild("Passo")) :: any
local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local jogador = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("EspadaEvent") :: RemoteEvent

local comecouEm = 0

local function menuAberto(): boolean
	local playerGui = jogador:FindFirstChildOfClass("PlayerGui")
	return playerGui ~= nil and playerGui:FindFirstChild("MainMenuGui") ~= nil
end

local function podeBloquear(personagem: Model, humanoid: Humanoid): boolean
	if humanoid.Health <= 0 or humanoid.Sit or humanoid:GetState() == Enum.HumanoidStateType.Climbing then
		return false
	elseif Passo.instante(personagem) or Rolamento.instante(personagem) or menuAberto() then
		return false
	end
	return Saque.pronta(personagem)
end

-- Depois do Dash: o passo que começou neste quadro já interrompe o bloqueio
RunService:BindToRenderStep("Bloqueio", Enum.RenderPriority.Input.Value + 2, function(dt)
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not personagem or not humanoid or not root then
		return
	end

	local antes = Saque.bloqueando(personagem)
	local segurando = UserInputService:IsKeyDown(TECLA) and not UserInputService:GetFocusedTextBox()
	local agora = (segurando or (antes and os.clock() - comecouEm < TEMPO_MINIMO))
		and podeBloquear(personagem, humanoid)

	if agora ~= antes then
		if agora then
			comecouEm = os.clock()
		end
		Saque.pedirBloqueio(personagem, agora)
		evento:FireServer("Bloquear", agora)
		-- No meio de um passo quem cuida do giro é o Dash
		if not Passo.instante(personagem) then
			humanoid.AutoRotate = not agora
		end
	end

	local camera = workspace.CurrentCamera
	if agora and camera then
		humanoid.AutoRotate = false
		local olhar = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
		if olhar.Magnitude > 0.05 then
			Passo.virar(root, olhar.Unit, RAPIDEZ_GIRO, dt)
		end
	end
end)
