--!strict
-- Bloqueio: segurar F com a espada na mão bloqueia. O personagem anda devagar e fica virado para
-- onde a câmera olha. A pose fica no Saque, a velocidade no Velocidade e o dano no Combate (servidor).

local TECLA = Enum.KeyCode.F
local TEMPO_MINIMO = 0.2 -- um toque rápido ainda mostra o bloqueio inteiro
local RAPIDEZ_GIRO = 16

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local Velocidade = require(script.Parent:WaitForChild("Velocidade")) :: any
local Giro = require(script.Parent:WaitForChild("Giro")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any
local Passo = require(script.Parent:WaitForChild("Passo")) :: any
local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Vigor = require(script.Parent:WaitForChild("Vigor")) :: any
local jogador = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("EspadaEvent") :: RemoteEvent

local comecouEm = 0

local function podeBloquear(personagem: Model, humanoid: Humanoid): boolean
	if humanoid.Health <= 0 or humanoid.Sit or humanoid:GetState() == Enum.HumanoidStateType.Climbing then
		return false
	elseif Passo.instante(personagem) or Rolamento.instante(personagem) or MenuInicial.aberto() or Vigor.ofegante() then
		return false
	end
	-- O golpe termina antes; no fim dele, segurar F já volta para o bloqueio
	local t, golpe = Golpe.atual(personagem)
	if t and t < golpe.solta then
		return false
	end
	return Saque.pronta(personagem)
end

-- Depois do Dash: o passo que começou neste quadro já interrompe o bloqueio
RunService:BindToRenderStep("Bloqueio", Enum.RenderPriority.Input.Value + 2, function()
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if not personagem or not humanoid then
		Giro.pedir("Bloqueio", nil)
		Velocidade.limitar("Bloqueio", nil)
		return
	end

	local antes = Saque.bloqueando(personagem)
	local segurando = UserInputService:IsKeyDown(TECLA) and not UserInputService:GetFocusedTextBox()
	local agora = (segurando or (antes and os.clock() - comecouEm < TEMPO_MINIMO))
		and podeBloquear(personagem, humanoid)

	if agora ~= antes then
		if agora then
			comecouEm = os.clock()
			Golpe.encerrar(personagem)
		end
		Saque.pedirBloqueio(personagem, agora)
		evento:FireServer("Bloquear", agora)
	end
	Giro.pedir("Bloqueio", if agora then Giro.daCamera() else nil, 2, RAPIDEZ_GIRO)
	Velocidade.limitar("Bloqueio", if agora then Velocidade.BLOQUEANDO else nil)
end)
