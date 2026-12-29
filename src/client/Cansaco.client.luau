--!strict
-- Cansaco: o que só o próprio jogador sente enquanto está ofegante: as laterais da tela ficam um pouco
-- amarelas, respirando junto com o personagem, e ele não pula. O corpo fica no Ofegante, a barra no Hud
-- e a duração no CustosVigor.

local FORCA = 0.34 -- opacidade na beirada da tela; é só um aviso
local LARGURA = 0.17 -- parte da tela, de cada lado

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local BordasTela = require(script.Parent:WaitForChild("BordasTela")) :: any
local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local Ofegante = require(script.Parent:WaitForChild("Ofegante")) :: any

local jogador = Players.LocalPlayer

local pintar = BordasTela.novo("CansacoGui", EstiloMenu.VITAIS.SP, 0, LARGURA, 0) -- atrás do HUD

RunService.PreRender:Connect(function()
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local peso, ar = 0, 0
	if personagem and humanoid and humanoid.Health > 0 then
		peso, ar = Ofegante.respiro(personagem)
	end
	pintar(FORCA * peso * (0.85 - 0.15 * ar))
end)

-- Logo depois dos controles, que acabaram de pedir o pulo
RunService:BindToRenderStep("Cansaco", Enum.RenderPriority.Input.Value + 1, function()
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if personagem and humanoid and Ofegante.ativo(personagem) then
		humanoid.Jump = false
	end
end)
