--!strict
-- Bloqueio: segurar F com a espada na mão bloqueia (ou um toque liga e outro desliga: "ModoBloqueio"). O personagem anda devagar e fica virado para
-- onde a câmera olha. A pose fica no Saque, a velocidade no Velocidade e o dano no Combate (servidor).

local TEMPO_MINIMO = 0.2 -- um toque rápido ainda mostra o bloqueio inteiro
local RAPIDEZ_GIRO = 16

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any
local Velocidade = require(script.Parent:WaitForChild("Velocidade")) :: any
local Giro = require(script.Parent:WaitForChild("Giro")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any
local Passo = require(script.Parent:WaitForChild("Passo")) :: any
local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local Conjuro = require(script.Parent:WaitForChild("Conjuro")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Vigor = require(script.Parent:WaitForChild("Vigor")) :: any
local jogador = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("EspadaEvent") :: RemoteEvent
local ataque = ReplicatedStorage:WaitForChild("AtaqueEvent") :: RemoteEvent

local comecouEm = 0
local ligado = false -- no modo de alternar

Teclas.aoApertar("Bloquear", function()
	ligado = not ligado
end)

local function podeBloquear(personagem: Model, humanoid: Humanoid): boolean
	if humanoid.Health <= 0 or humanoid.Sit or humanoid:GetState() == Enum.HumanoidStateType.Climbing then
		return false
	elseif Passo.instante(personagem) or Rolamento.instante(personagem) or MenuInicial.aberto() or Vigor.ofegante()
		or Conjuro.ocupado(personagem) then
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
		ligado = false
		Giro.pedir("Bloqueio", nil)
		Velocidade.limitar("Bloqueio", nil)
		return
	end

	local antes = Saque.bloqueando(personagem)
	local segurando = Teclas.apertada("Bloquear")
	if Ajustes.valor("ModoBloqueio") == "Alternar" then
		-- Guardou a arma, caiu ou ficou ofegante: a guarda não volta sozinha
		ligado = ligado and humanoid.Health > 0 and Saque.sacada(personagem) and not Vigor.ofegante()
		segurando = ligado
	else
		ligado = false
	end
	local agora = (segurando or (antes and os.clock() - comecouEm < TEMPO_MINIMO))
		and podeBloquear(personagem, humanoid)

	if agora ~= antes then
		if agora then
			comecouEm = os.clock()
			if Golpe.atual(personagem) then
				Golpe.encerrar(personagem)
				ataque:FireServer("Fim") -- na tela dos outros a guarda também sobe já
			end
		end
		Saque.pedirBloqueio(personagem, agora)
		evento:FireServer("Bloquear", agora)
	end
	Giro.pedir("Bloqueio", if agora then Giro.daCamera() else nil, 2, RAPIDEZ_GIRO)
	Velocidade.limitar("Bloqueio", if agora then Velocidade.BLOQUEANDO else nil)
end)
