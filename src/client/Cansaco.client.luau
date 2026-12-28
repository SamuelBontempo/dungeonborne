--!strict
-- Cansaco: o que só o próprio jogador sente enquanto está ofegante: as laterais da tela ficam um pouco
-- amarelas, respirando junto com o personagem, e ele não pula. O corpo fica no Ofegante, a barra no Hud
-- e a duração no CustosVigor.

local FORCA = 0.34 -- opacidade na beirada da tela; é só um aviso
local LARGURA = 0.17 -- parte da tela, de cada lado

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local Ofegante = require(script.Parent:WaitForChild("Ofegante")) :: any

local jogador = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "CansacoGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 0 -- atrás do HUD
gui.Enabled = false

local lados: { Frame } = {}
for lado = 0, 1 do
	local faixa = Instance.new("Frame")
	faixa.Name = if lado == 0 then "Esquerda" else "Direita"
	faixa.AnchorPoint = Vector2.new(lado, 0)
	faixa.Position = UDim2.fromScale(lado, 0)
	faixa.Size = UDim2.fromScale(LARGURA, 1)
	faixa.BackgroundColor3 = EstiloMenu.VITAIS.SP
	faixa.BorderSizePixel = 0
	faixa.Active = false
	EstiloMenu.degrade(faixa, if lado == 0 then 0 else 180, { 0, 0.45, 0.78, 0.94, 1 })
	faixa.Parent = gui
	table.insert(lados, faixa)
end
gui.Parent = jogador:WaitForChild("PlayerGui")

RunService.PreRender:Connect(function()
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local peso, ar = 0, 0
	if personagem and humanoid and humanoid.Health > 0 then
		peso, ar = Ofegante.respiro(personagem)
	end
	gui.Enabled = peso > 0.01
	if gui.Enabled then
		for _, faixa in lados do
			faixa.BackgroundTransparency = 1 - FORCA * peso * (0.85 - 0.15 * ar)
		end
	end
end)

-- Logo depois dos controles, que acabaram de pedir o pulo
RunService:BindToRenderStep("Cansaco", Enum.RenderPriority.Input.Value + 1, function()
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if personagem and humanoid and Ofegante.ativo(personagem) then
		humanoid.Jump = false
	end
end)
