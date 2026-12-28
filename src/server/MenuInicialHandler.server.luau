--!strict
-- MenuInicialHandler: quem ainda está no menu inicial não aparece no mapa. O personagem existe (o
-- menu mostra uma cópia dele), mas fica preso longe de tudo até o PLAY, e o Combate não dá dano nele.
-- O Attribute "NoMenu" do Player diz se ele ainda está lá.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ESPERA = CFrame.new(0, 6000, 0)
local ESPERA_MAPA = 2 -- segundos, no máximo, esperando o mapa em volta do spawn carregar

local evento = Instance.new("RemoteEvent")
evento.Name = "MenuInicialEvent"
evento.Parent = ReplicatedStorage

local lugares: { [Player]: CFrame } = {} -- onde o personagem nasceu, para onde volta no PLAY
local saindo: { [Player]: boolean } = {}

local function guardar(jogador: Player, personagem: Model)
	local root = personagem:WaitForChild("HumanoidRootPart", 5)
	if not root or not root:IsA("BasePart") or not jogador:GetAttribute("NoMenu") or jogador.Character ~= personagem then
		return
	end
	lugares[jogador] = personagem:GetPivot()
	root.Anchored = true
	personagem:PivotTo(ESPERA)
end

local function entrar(jogador: Player)
	jogador:SetAttribute("NoMenu", true)
	jogador.CharacterAdded:Connect(function(personagem)
		guardar(jogador, personagem)
	end)
	if jogador.Character then
		guardar(jogador, jogador.Character)
	end
end

evento.OnServerEvent:Connect(function(jogador: Player)
	if not jogador:GetAttribute("NoMenu") or saindo[jogador] then
		return
	end
	saindo[jogador] = true
	-- O personagem estava longe: carrega o mapa em volta antes de ele chegar (StreamingEnabled)
	if lugares[jogador] then
		pcall(function()
			jogador:RequestStreamAroundAsync(lugares[jogador].Position, ESPERA_MAPA)
		end)
	end
	saindo[jogador] = nil
	if not jogador.Parent then
		return
	end
	local personagem, lugar = jogador.Character, lugares[jogador]
	local root = personagem and personagem:FindFirstChild("HumanoidRootPart")
	if personagem and lugar and root and root:IsA("BasePart") then
		personagem:PivotTo(lugar)
		root.Anchored = false
	end
	lugares[jogador] = nil
	jogador:SetAttribute("NoMenu", false)
end)

Players.PlayerAdded:Connect(entrar)
Players.PlayerRemoving:Connect(function(jogador)
	lugares[jogador], saindo[jogador] = nil, nil
end)
for _, jogador in Players:GetPlayers() do
	task.spawn(entrar, jogador)
end
