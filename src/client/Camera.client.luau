--!strict
-- Camera: sensibilidade do mouse, eixo vertical e campo de visão escolhidos nas configurações.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ArcoMao = require(script.Parent:WaitForChild("ArcoMao")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local ControlesRoblox = require(script.Parent:WaitForChild("ControlesRoblox")) :: any
local Giro = require(script.Parent:WaitForChild("Giro")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any

local APROXIMA = 0.16 -- parte do campo de visão que fecha com o arco apontado

-- Só com a câmera normal: o menu inicial tem o enquadramento dele
RunService:BindToRenderStep("CampoDeVisao", Enum.RenderPriority.Camera.Value - 1, function()
	local camera = workspace.CurrentCamera
	local personagem = Players.LocalPlayer.Character
	local visao = Ajustes.valor("CampoDeVisao") * (1 - APROXIMA * (if personagem then ArcoMao.peso(personagem) else 0))
	if camera.CameraType == Enum.CameraType.Custom and not MenuInicial.aberto() and camera.FieldOfView ~= visao then
		camera.FieldOfView = visao
	end
end)

local contexto = ControlesRoblox.contexto("CameraContext")
if not contexto then
	return
end
local ligacao = contexto:WaitForChild("CameraRotationAction"):WaitForChild("MouseBinding") :: any

-- Multiplica o valor do Roblox em vez de trocar: ele também inverte o eixo por aqui
local atual = Vector2.one
RunService:BindToRenderStep("Sensibilidade", Enum.RenderPriority.Input.Value - 1, function()
	local fator = Ajustes.valor("Sensibilidade") / 100
	if Giro.pediu("Trava") then
		fator = Ajustes.valor("SensibilidadeMira") / 100
	end
	local novo = Vector2.new(fator, if Ajustes.ligado("InverterY") then -fator else fator)
	if novo ~= atual then
		ligacao.Vector2Scale = ligacao.Vector2Scale / atual * novo
		atual = novo
	end
end)
