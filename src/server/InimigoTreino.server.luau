--!strict
-- InimigoTreino: um espadachim no campo de treino da vila, para testar a luta de espada sem outro jogador. Fica parado até
-- alguém chegar perto, luta (Inimigo) e, derrotado, volta depois de alguns segundos.
-- Para tirar o inimigo do jogo, basta apagar este arquivo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local Andamentos = require(script.Parent:WaitForChild("Andamentos")) :: any
local Ataques = require(script.Parent:WaitForChild("Ataques")) :: any
local Recompensas = require(script.Parent:WaitForChild("Recompensas")) :: any
local BarraVida = require(script.Parent:WaitForChild("BarraVida")) :: any
local Inimigo = require(script.Parent:WaitForChild("Inimigo")) :: any
local Lutador = require(script.Parent:WaitForChild("Lutador"))
local VigorService = require(script.Parent:WaitForChild("VigorService")) :: any
local Articulacoes = require(ReplicatedStorage:WaitForChild("Articulacoes")) :: any
local Aparencia = require(ReplicatedStorage:WaitForChild("CharacterAppearanceModule")) :: any
local CatalogoAparencia = require(ReplicatedStorage:WaitForChild("CatalogoAparencia")) :: any

local NOME = "Espadachim"
local VIDA, SP = 100, 100 -- como um jogador novo
local EXP = 50 -- para quem o derrotou
local ARMA = "EspadaMedieval"
local LUGAR = Vector3.new(-133, 0, 51) -- em relação ao SpawnLocation, depois dos bonecos de treino
local CAIDO, VOLTA = 4, 2 -- segundos com o corpo no chão e até o próximo aparecer
local VISUAL = {
	Hair = "HighPonytailBlack", HairColor = "Original", Face = "Serious", Skin = "Mel",
	Shirt = "CrimsonLaced", Pants = "CharcoalWraps", Boots = "ShadowBoots",
}

local function montar(lugar: CFrame): (Model?, Humanoid?, BasePart?, AlignOrientation?)
	local base = StarterPlayer:FindFirstChild("StarterCharacter")
	local personagem = base and base:Clone() :: Model
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local root = personagem and personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not personagem or not humanoid or not root then
		return nil
	end
	personagem.Name = NOME
	Articulacoes.articular(personagem)
	personagem.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	Aparencia.ApplyAppearance(personagem, CatalogoAparencia.paraAparencia(CatalogoAparencia.sanear(VISUAL)))
	humanoid.DisplayName = NOME
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.AutoRotate = false
	humanoid.MaxHealth, humanoid.Health = VIDA, VIDA
	personagem:SetAttribute("SP", SP)
	personagem:SetAttribute("MaxSP", SP)
	personagem:SetAttribute("Arma", ARMA)
	personagem:SetAttribute("EspadaSacada", false)

	local apoio = Instance.new("Attachment")
	apoio.Name = "Olhar"
	apoio.Parent = root
	local giro = Instance.new("AlignOrientation")
	giro.Mode = Enum.OrientationAlignmentMode.OneAttachment
	giro.Attachment0 = apoio
	giro.MaxTorque = math.huge
	giro.Responsiveness = 45
	giro.CFrame = lugar.Rotation
	giro.Parent = root

	personagem:PivotTo(lugar)
	personagem:AddTag(Lutador.TAG)
	personagem.Parent = workspace
	root:SetNetworkOwner(nil) -- senão o corpo passa a ser simulado por quem chega perto
	return personagem, humanoid, root, giro
end

workspace:WaitForChild("Mapa", 10) -- o chão vem do MapaHandler
local spawn = workspace:WaitForChild("SpawnLocation", 10)
local centro = if spawn and spawn:IsA("BasePart") then spawn.Position else Vector3.zero

while true do
	local lugar = centro + LUGAR
	local chao = workspace:Raycast(lugar + Vector3.yAxis * 20, -Vector3.yAxis * 60)
	if not chao then
		break
	end
	local pe = chao.Position + Vector3.yAxis * 3
	local personagem, humanoid, root, giro = montar(CFrame.lookAt(pe, Vector3.new(centro.X, pe.Y, centro.Z)))
	if not personagem then
		warn("[InimigoTreino] Falta o StarterCharacter para montar o inimigo")
		break
	end
	BarraVida.pendurar(personagem, humanoid)
	local cabeca = Inimigo.novo(personagem, humanoid, root, giro)
	local avisou = false
	while humanoid.Health > 0 and personagem:IsDescendantOf(workspace) do
		-- Um erro num quadro não pode deixar o inimigo parado para sempre
		local ok, erro = pcall(cabeca.quadro, cabeca, RunService.Heartbeat:Wait())
		if not ok and not avisou then
			avisou = true
			warn(`[InimigoTreino] {erro}`)
		end
	end
	giro:Destroy() -- sem ele o corpo cai
	Recompensas.pagar(personagem, EXP)
	personagem:SetAttribute("Bloqueando", false)
	task.wait(CAIDO)
	personagem:Destroy()
	Andamentos.esquecer(personagem)
	Ataques.esquecer(personagem)
	VigorService.esquecer(personagem)
	task.wait(VOLTA)
end
