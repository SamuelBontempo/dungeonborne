--!strict
-- Giro: decide para onde o personagem fica virado quando não é para onde ele anda. O passo, o
-- bloqueio e a trava de mira pedem aqui; vale o pedido de maior prioridade. Só este módulo mexe
-- no AutoRotate.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Giro = {}

type Pedido = { olhar: Vector3, prioridade: number, rapidez: number }

local jogador = Players.LocalPlayer
local pedidos: { [string]: Pedido } = {}
local travado: Humanoid? = nil -- quem está com o AutoRotate desligado por aqui

-- Direção na horizontal, ou nil se não sobra nada dela
function Giro.noPlano(v: Vector3): Vector3?
	local plano = Vector3.new(v.X, 0, v.Z)
	return if plano.Magnitude > 0.05 then plano.Unit else nil
end

-- Para onde a câmera olha, na horizontal
function Giro.daCamera(): Vector3?
	local camera = workspace.CurrentCamera
	return if camera then Giro.noPlano(camera.CFrame.LookVector) else nil
end

-- "olhar" nil retira o pedido
function Giro.pedir(nome: string, olhar: Vector3?, prioridade: number?, rapidez: number?)
	pedidos[nome] = if olhar
		then { olhar = olhar, prioridade = prioridade or 1, rapidez = rapidez or 20 }
		else nil
end

function Giro.pediu(nome: string): boolean
	return pedidos[nome] ~= nil
end

local function soltar()
	if travado then
		travado.AutoRotate = true
		travado = nil
	end
end

-- Depois da câmera, para o personagem acompanhar a mira no mesmo quadro
RunService:BindToRenderStep("Giro", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local escolhido: Pedido? = nil
	for _, pedido in pedidos do
		if not escolhido or pedido.prioridade > escolhido.prioridade then
			escolhido = pedido
		end
	end
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not escolhido or not humanoid or not root or humanoid.Health <= 0 or humanoid.Sit
		or root.Anchored or humanoid:GetState() == Enum.HumanoidStateType.Climbing then
		soltar()
		return
	end
	if travado ~= humanoid then
		soltar()
		travado = humanoid
	end
	humanoid.AutoRotate = false
	if root.CFrame.LookVector:Dot(escolhido.olhar) < 0.99999 then
		local alvo = CFrame.lookAlong(root.Position, escolhido.olhar)
		root.CFrame = root.CFrame:Lerp(alvo, 1 - math.exp(-escolhido.rapidez * dt))
	end
end)

return Giro
