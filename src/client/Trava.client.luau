--!strict
-- Trava de mira: Ctrl liga e desliga, ou vale enquanto segura (configuração "ModoTrava"). O mouse fica preso no centro e gira a câmera, a câmera vai
-- para o ombro (configuração "Ombro") e o personagem fica virado para a mira. É a "trava do shift" do Roblox,
-- refeita aqui porque o Shift é a corrida e a original depende de uma opção do jogador. Mirando uma magia ou o arco ela liga sozinha.

local OMBRO = 1.75 -- studs para o lado
local FOLGA = 0.5 -- distância mínima da câmera até uma parede
local RAPIDEZ_GIRO = 28

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local ArcoMao = require(script.Parent:WaitForChild("ArcoMao")) :: any
local Conjuro = require(script.Parent:WaitForChild("Conjuro")) :: any
local Giro = require(script.Parent:WaitForChild("Giro")) :: any
local IconeMira = require(script.Parent:WaitForChild("IconeMira")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any
local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

local ligada = false -- o que o jogador escolheu
local mousePreso = false
local miraNaTela = false
local deslocamento = 0
local icone: any = nil

local raio = RaycastParams.new()
raio.FilterType = Enum.RaycastFilterType.Exclude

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
	end
	local mostrar = prender and Ajustes.ligado("MostrarMira")
	if icone and mostrar ~= miraNaTela then
		miraNaTela = mostrar
		icone:mostrar(mostrar)
	end
end

local function segurar(): boolean
	return Ajustes.valor("ModoTrava") == "Segurar"
end

Teclas.aoApertar("Trava", function()
	ligada = segurar() or not ligada
end)
Teclas.aoSoltar("Trava", function()
	if segurar() then
		ligada = false
	end
end)

-- Logo depois da câmera do Roblox, que recalcula a posição a cada quadro: o desvio não acumula
RunService:BindToRenderStep("Trava", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = workspace.CurrentCamera
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	-- Mirando uma magia ou o arco ela liga sozinha, e desliga quando o braço volta
	local mirando = personagem ~= nil and (Conjuro.ocupado(personagem) or ArcoMao.mirando(personagem))
	local vale = (ligada or mirando) and not MenuInicial.aberto() and camera.CameraType == Enum.CameraType.Custom
		and humanoid ~= nil and humanoid.Health > 0

	-- Com o chat, o menu do jogo ou o do Roblox abertos o mouse fica livre, mas a trava continua ligada
	prenderMouse(vale and not UserInputService:GetFocusedTextBox() and not GuiService.MenuIsOpen and not MenuJogo.aberto())
	Giro.pedir("Trava", if vale then Giro.daCamera() else nil, 1, RAPIDEZ_GIRO)

	-- Em primeira pessoa não há ombro
	local distancia = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	local alvo = if vale then OMBRO * math.clamp((distancia - 1) / 3, 0, 1) else 0
	if Ajustes.valor("Ombro") == "Esquerdo" then
		alvo = -alvo
	end
	deslocamento += (alvo - deslocamento) * (1 - math.exp(-14 * dt))
	if math.abs(deslocamento) < 0.01 or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local lado = camera.CFrame.RightVector * math.sign(deslocamento)
	local quanto = math.abs(deslocamento)
	raio.FilterDescendantsInstances = if personagem then { personagem } else {}
	local parede = workspace:Raycast(camera.CFrame.Position, lado * (quanto + FOLGA), raio)
	local livre = if parede then math.max(parede.Distance - FOLGA, 0) else quanto
	camera.CFrame += lado * math.min(quanto, livre)
end)
