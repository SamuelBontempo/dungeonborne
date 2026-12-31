--!strict
-- Dash: a tecla de esquivar (Q) faz o personagem rolar na direção em que está andando
-- (parado, rola para a frente). A animação fica no Rolamento + Animacoes.
-- Com a espada na mão, ou com os punhos erguidos, o rolamento vira um passo (módulo Passo). Com a trava de mira ou bloqueando, o
-- personagem encara a câmera e o passo sai para a frente, para trás ou para o lado. Sem elas, o
-- passo é para a frente do corpo, na direção em que ele anda. Parado, passo para trás.
-- Com o arco é sempre o rolamento (pedido do Samuel): quem luta de longe precisa da distância.
-- Com a trava de mira ligada, ir para trás também é um passo, mesmo sem espada: rolar de costas
-- obrigaria o corpo a virar e desvirar.

local RECARGA = 0.15 -- segundos entre o fim de um rolamento e o começo do próximo
local PARA_TRAS = -0.35 -- a partir de quanto a direção conta como "para trás" (inclui as diagonais)
local MEMORIA = 0.3 -- apertar um pouco antes da hora ainda conta
local JUNTOS = 0.12 -- Q até este tempo depois do clique: vale como passo com golpe
local VELOCIDADE_FINAL_PARADO = 4 -- fim do rolamento sem nenhuma tecla de andar

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any
local Velocidade = require(script.Parent:WaitForChild("Velocidade")) :: any
local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local Passo = require(script.Parent:WaitForChild("Passo")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any
local Conjuro = require(script.Parent:WaitForChild("Conjuro")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Giro = require(script.Parent:WaitForChild("Giro")) :: any
local Vigor = require(script.Parent:WaitForChild("Vigor")) :: any
local Magias = require(ReplicatedStorage:WaitForChild("Magias")) :: any
local Armadura = require(ReplicatedStorage:WaitForChild("Armadura")) :: any
local Status = require(ReplicatedStorage:WaitForChild("Status")) :: any
local Quadros = require(script.Parent:WaitForChild("Quadros")) :: any
local CustosVigor = require(ReplicatedStorage:WaitForChild("CustosVigor")) :: any
local jogador = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("DashEvent") :: RemoteEvent

type Dash = {
	personagem: Model,
	humanoid: Humanoid,
	root: BasePart,
	direcao: Vector3,
	movimento: any, -- Rolamento ou Passo
	olhar: Vector3?, -- no passo, para onde o corpo fica virado
}

local dash: Dash? = nil
local pedidoAte = 0
local liberadoEm = 0

local function comecar()
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not personagem or not humanoid or not root or humanoid.Health <= 0 or root.Anchored then
		return
	end
	-- Sentado, escalando ou no ar não rola, e o golpe em andamento segue
	local estado = humanoid:GetState()
	local noChao = estado == Enum.HumanoidStateType.Running or estado == Enum.HumanoidStateType.RunningNoPhysics
		or estado == Enum.HumanoidStateType.Landed
	if not noChao or humanoid.FloorMaterial == Enum.Material.Air then
		return
	end
	-- Depois que a lâmina passou, o dash corta o resto do golpe; antes disso espera
	local tGolpe, golpe = Golpe.atual(personagem)
	-- O golpe do passo já é uma esquiva: outro passo só na hora de emendar, senão saem dois seguidos
	local clicouJunto = tGolpe and tGolpe < math.min(JUNTOS, golpe.impacto[1]) and not golpe.dePasso and not golpe.aereo and not golpe.pesado and not golpe.repele
		and golpe.dano > 0 -- cambaleando não há clique nenhum
		and (not golpe.punho or golpe.semArma) and not golpe.arco -- o arco e os socos não têm golpe do passo
	-- O aéreo só solta o corpo na hora de emendar: errar no pulo tem preço
	-- Carregando o pesado dá para desistir com o dash
	if tGolpe and not clicouJunto and not Golpe.carregando(personagem) and tGolpe < (if golpe.dePasso or golpe.aereo then golpe.encadeia else golpe.impacto[2]) then
		return
	end
	-- Com a magia na mão dá para desistir dela; com o braço já indo, só depois que ela sai
	local lancando = Conjuro.lancando(personagem)
	if lancando and lancando < Magias.SOLTA + 0.08 then
		return
	end
	-- No Q junto do clique o golpe que mal começou devolve o SP dele
	if not clicouJunto and not Vigor.pode() then
		return
	end
	if tGolpe then
		Golpe.encerrar(personagem) -- devolve a velocidade na hora
	end
	if Velocidade.normal() <= 0 then -- preso no lugar
		return
	end

	local corpo: Vector3? = Giro.noPlano(root.CFrame.LookVector)
	local pedida: Vector3? = Giro.noPlano(humanoid.MoveDirection)
	local olhar: Vector3? = nil
	if Saque.sacada(personagem) and Saque.comArco(personagem) then
		olhar = nil
	elseif Saque.sacada(personagem) then
		-- Só com a trava ou bloqueando o corpo encara a câmera. Sem elas ele já corre virado para onde
		-- anda: o passo é sempre para a frente dele, sem virar e desvirar
		local encarando = Giro.pediu("Trava") or Giro.pediu("Bloqueio")
		olhar = (if not pedida then corpo elseif encarando then Giro.daCamera() or corpo else pedida) :: Vector3?
	elseif pedida and Giro.pediu("Trava") then
		local mira: Vector3? = Giro.daCamera()
		if mira and pedida:Dot(mira) < PARA_TRAS then
			olhar = mira
		end
	end
	local direcao = pedida or (if olhar then -olhar else corpo)
	if not direcao then
		return
	end

	Conjuro.cancelar(personagem)
	pedidoAte = 0
	dash = {
		personagem = personagem, humanoid = humanoid, root = root,
		direcao = direcao,
		movimento = if olhar then Passo else Rolamento, olhar = olhar,
	}
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	Vigor.gastar((if olhar then CustosVigor.PASSO else CustosVigor.ROLAMENTO) * Status.custoDash(jogador))
	if olhar then
		local frente = direcao:Dot(olhar)
		local lado = direcao:Dot(olhar:Cross(Vector3.yAxis))
		Giro.pedir("Dash", olhar, 3, 30)
		Passo.iniciar(personagem, frente, lado)
		if clicouJunto and Passo.pedirGolpe then
			(Passo.pedirGolpe :: any)()
		end
		evento:FireServer(frente, lado)
	else
		-- Com a trava de mira o corpo não vira sozinho para onde anda
		if Giro.pediu("Trava") then
			Giro.pedir("Dash", direcao, 3, 30)
		end
		Rolamento.iniciar(personagem)
		evento:FireServer()
	end
end

-- De cabeça para baixo o tronco e a cabeça bateriam no chão e jogariam o personagem
-- para cima. Durante o rolamento quem colide é o HumanoidRootPart, que fica em pé.
-- O Humanoid só refaz a colisão quando muda de estado (pulo, queda): sem devolver aqui no
-- fim, o personagem atravessaria as paredes até pular.
local function trocarColisao(atual: Dash, rolando: boolean)
	for _, nome in { "Torso", "Head" } do
		local parte = atual.personagem:FindFirstChild(nome)
		if parte and parte:IsA("BasePart") then
			parte.CanCollide = not rolando
		end
	end
	atual.root.CanCollide = rolando
end

local function terminar(atual: Dash)
	dash = nil
	liberadoEm = os.clock() + RECARGA
	Velocidade.impor("Dash", nil)
	atual.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	Giro.pedir("Dash", nil)
	if not atual.olhar then
		trocarColisao(atual, false)
	end
end

-- Um golpe saiu de dentro do passo
Passo.aoEncerrar = function(personagem: Model)
	if dash and dash.personagem == personagem then
		terminar(dash)
	end
end

local function continuar(atual: Dash)
	local humanoid = atual.humanoid
	local k = atual.movimento.instante(atual.personagem)
	if not k or humanoid.Health <= 0 or humanoid.Sit or not atual.root:IsDescendantOf(workspace) then
		terminar(atual)
		return
	end

	-- Rolou de lado com a trava: volta a olhar para a mira enquanto levanta, não depois
	if not atual.olhar and k > Rolamento.GiroFim and Giro.pediu("Trava") then
		Giro.pedir("Dash", Giro.daCamera(), 3, 12)
	end

	-- Os controles já escreveram a direção deste quadro; o rolamento passa por cima
	local pedida = humanoid.MoveDirection
	local andando = pedida.Magnitude > 0.05
	local final = if andando then Velocidade.normal() else VELOCIDADE_FINAL_PARADO
	local velocidade = atual.movimento.velocidade(k, final, atual.personagem)
	-- Marco de Destreza e peso da armadura: vai mais ou menos longe no mesmo tempo, sem mudar a velocidade com que termina
	local longe = Armadura.vezes(jogador, "distancia") * (if Status.marco(jogador, "DEX", 30) then Status.DASH_LONGO else 1)
	velocidade *= 1 + (longe - 1) * (1 - Quadros.suave(0.6, 0.9, k))
	Velocidade.impor("Dash", velocidade)
	if not andando or k < 0.85 then
		humanoid:Move(atual.direcao)
	end
end

Teclas.aoApertar("Esquivar", function()
	-- Q repetido no meio do golpe do passo não fica guardado: sairia um segundo passo sem querer
	local t, golpe = nil, nil :: any
	if jogador.Character then
		t, golpe = Golpe.atual(jogador.Character)
	end
	if t and golpe.dePasso and t < golpe.encadeia - 0.08 then
		return
	end
	pedidoAte = os.clock() + MEMORIA
end)

-- Rolamento e passo dos outros jogadores (o próprio já começou na hora, sem esperar o servidor)
evento.OnClientEvent:Connect(function(personagem: Model?, frente: number?, lado: number?)
	if personagem then
		Golpe.encerrar(personagem)
	end
	if personagem and frente and lado then
		Passo.iniciar(personagem, frente, lado)
	elseif personagem then
		Rolamento.iniciar(personagem)
	end
end)

-- Logo depois dos controles (que rodam em Input): mais tarde que isso o Humanoid
-- já leu a direção do quadro e ignora a do rolamento
RunService:BindToRenderStep("Dash", Enum.RenderPriority.Input.Value + 1, function()
	if dash then
		continuar(dash)
	end
	local agora = os.clock()
	if not dash and agora < pedidoAte and agora >= liberadoEm then
		comecar()
	end
end)

-- A cada passo da física: se o Humanoid mudar de estado no meio, ele religa o tronco e a cabeça
RunService.PreSimulation:Connect(function()
	if dash and not dash.olhar then
		trocarColisao(dash, true)
	end
end)
