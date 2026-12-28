--!strict
-- Trava de mira: Ctrl liga e desliga. O mouse fica preso no centro e gira a câmera, a câmera vai
-- para o ombro direito e o personagem fica virado para a mira. É a "trava do shift" do Roblox,
-- refeita aqui porque o Shift é a corrida e a original depende de uma opção do jogador.

local TECLAS = { [Enum.KeyCode.LeftControl] = true, [Enum.KeyCode.RightControl] = true }
local OMBRO = 1.75 -- studs para a direita
local FOLGA = 0.5 -- distância mínima da câmera até uma parede
local RAPIDEZ_GIRO = 28

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Giro = require(script.Parent:WaitForChild("Giro")) :: any
local IconeMira = require(script.Parent:WaitForChild("IconeMira")) :: any
local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any
local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

local ligada = false -- o que o jogador escolheu
local mousePreso = false
local deslocamento = 0
local icone: any = nil

local raio = RaycastParams.new()
raio.FilterType = Enum.RaycastFilterType.Exclude

local function menuAberto(): boolean
	return playerGui:FindFirstChild("MainMenuGui") ~= nil
end

local function prenderMouse(prender: boolean)
	if prender then
		-- Todo quadro: o botão direito do mouse troca este valor
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
	if prender ~= mousePreso then
		mousePreso = prender
		UserInputService.MouseIconEnabled = not prender
		if not prender then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		if prender and not icone then
			icone = IconeMira.novo(playerGui)
		end
		if icone then
			icone:mostrar(prender)
		end
	end
end

UserInputService.InputBegan:Connect(function(input)
	if TECLAS[input.KeyCode] and not UserInputService:GetFocusedTextBox() and not menuAberto() then
		ligada = not ligada
	end
end)

-- Logo depois da câmera do Roblox, que recalcula a posição a cada quadro: o desvio não acumula
RunService:BindToRenderStep("Trava", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = workspace.CurrentCamera
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local vale = ligada and not menuAberto() and camera.CameraType == Enum.CameraType.Custom
		and humanoid ~= nil and humanoid.Health > 0

	-- Com o chat, o menu do jogo ou o do Roblox abertos o mouse fica livre, mas a trava continua ligada
	prenderMouse(vale and not UserInputService:GetFocusedTextBox() and not GuiService.MenuIsOpen and not MenuJogo.aberto())
	Giro.pedir("Trava", if vale then Giro.daCamera() else nil, 1, RAPIDEZ_GIRO)

	-- Em primeira pessoa não há ombro
	local distancia = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	local alvo = if vale then OMBRO * math.clamp((distancia - 1) / 3, 0, 1) else 0
	deslocamento += (alvo - deslocamento) * (1 - math.exp(-14 * dt))
	if deslocamento < 0.01 or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local direita = camera.CFrame.RightVector
	raio.FilterDescendantsInstances = if personagem then { personagem } else {}
	local parede = workspace:Raycast(camera.CFrame.Position, direita * (deslocamento + FOLGA), raio)
	local livre = if parede then math.max(parede.Distance - FOLGA, 0) else deslocamento
	camera.CFrame += direita * math.min(deslocamento, livre)
end)
