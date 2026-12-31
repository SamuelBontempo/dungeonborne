--!strict
-- ArcoService: o tiro com arco no servidor. O cliente de quem atira anima, faz a flecha voar e diz onde ela bateu, como na
-- bola de fogo; aqui se confere se ele podia atirar (Arco: arma, cadência, SP) e se a flecha podia mesmo ter chegado ali,
-- e se dá o dano (Combate). A ordem é: Mirar, Atirar e Cravou.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Arco = require(ReplicatedStorage:WaitForChild("Arco")) :: any
local MiraChao = require(ReplicatedStorage:WaitForChild("MiraChao")) :: any
local Andamentos = require(script.Parent:WaitForChild("Andamentos")) :: any
local Combate = require(script.Parent:WaitForChild("Combate")) :: any
local Recompensas = require(script.Parent:WaitForChild("Recompensas")) :: any
local VidaService = require(script.Parent:WaitForChild("VidaService")) :: any
local VigorService = require(script.Parent:WaitForChild("VigorService")) :: any

local FOLGA = 0.15 -- segundos que se perdoa pela rede na cadência e na puxada
local DA_MAO = 8 -- studs: o mais longe do corpo que a flecha pode nascer
local ATRASO = 0.4 -- segundos: quanto a flecha do cliente pode estar adiantada em relação à daqui
local DESVIO = 4 -- studs que o ponto da batida pode estar fora da curva dela
local CORPO = 9 -- do ponto da batida ao centro de quem levou: ele anda enquanto o aviso chega
local PEDACO = 0.06 -- segundos de voo em cada linha que procura parede

type Voo = { personagem: Model, item: any, origem: Vector3, partida: Vector3, ate: number, inicio: number }

local ArcoService = {}

local voos: { [Player]: { [number]: Voo } } = {}
local miraDesde: { [Player]: number } = {}
local ultimo: { [Player]: number } = {}

local evento = Instance.new("RemoteEvent")
evento.Name = "ArcoEvent"
evento.Parent = ReplicatedStorage
ArcoService.evento = evento

local function avisarOutros(jogador: Player, ...: any)
	for _, outro in Players:GetPlayers() do
		if outro ~= jogador then
			evento:FireClient(outro, ...)
		end
	end
end

local function corpoDe(jogador: Player): (Model?, BasePart?)
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local root = personagem and personagem:FindFirstChild("HumanoidRootPart")
	if not personagem or not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") or jogador:GetAttribute("NoMenu") then
		return nil, nil
	end
	return personagem, root
end

local function finito(v: any): boolean
	return typeof(v) == "Vector3" and v.Magnitude < 1e6 -- NaN também falha aqui
end

function ArcoService.mirar(jogador: Player, sim: any)
	local personagem = corpoDe(jogador)
	if type(sim) ~= "boolean" or not personagem then
		return
	end
	local mira = sim and Arco.naMao(personagem) ~= nil and personagem:GetAttribute("EspadaSacada") == true
	if mira and personagem:GetAttribute(Arco.ATRIBUTO) ~= true then
		miraDesde[jogador] = os.clock()
	end
	personagem:SetAttribute(Arco.ATRIBUTO, mira)
end

-- Segundos de voo até a primeira parede
local function ateParede(personagem: Model, peito: Vector3, origem: Vector3, partida: Vector3): number
	-- Encostado na parede a flecha pode já estar do outro lado: a linha começa no peito
	if MiraChao.parede(peito, origem - peito, { personagem }) then
		return 0
	end
	local de, t = origem, 0
	while t < Arco.VOO do
		local para = Arco.lugar(origem, partida, t + PEDACO)
		local toque = MiraChao.parede(de, para - de, { personagem })
		if toque then
			return t + PEDACO * (toque.Position - de).Magnitude / math.max((para - de).Magnitude, 0.01)
		end
		de, t = para, t + PEDACO
	end
	return Arco.VOO
end

function ArcoService.atirar(jogador: Player, n: any, origem: any, partida: any)
	local personagem, root = corpoDe(jogador)
	local item = personagem and Arco.naMao(personagem)
	local agora = os.clock()
	if not personagem or not root or not item or type(n) ~= "number" or n ~= n or not finito(origem) or not finito(partida)
		or personagem:GetAttribute(Arco.ATRIBUTO) ~= true or personagem:GetAttribute("EspadaSacada") ~= true
		or personagem:GetAttribute("Atordoado") == true or personagem:GetAttribute("Bloqueando") == true
		or Andamentos.trancado(jogador) or Andamentos.falta(jogador) > 0 or not VigorService.pode(jogador)
		or agora - (ultimo[jogador] or 0) < Arco.ENTRE - FOLGA or agora - (miraDesde[jogador] or agora) < Arco.PUXA - FOLGA
		or (origem - root.Position).Magnitude > DA_MAO
		or partida.Magnitude > Arco.VELOCIDADE * 1.05 or partida.Magnitude < Arco.VELOCIDADE * 0.8 then
		return
	end
	ultimo[jogador] = agora
	VigorService.gastar(jogador, Arco.VIGOR)
	local voo: Voo = {
		personagem = personagem, item = item, origem = origem, partida = partida, inicio = agora,
		ate = ateParede(personagem, root.Position, origem, partida),
	}
	local dele = voos[jogador] or {}
	voos[jogador] = dele
	dele[n] = voo
	avisarOutros(jogador, "Atirou", personagem, n, origem, partida)
	task.delay(Arco.VOO + 1, function()
		if dele[n] == voo then
			dele[n] = nil
		end
	end)
end

function ArcoService.cravar(jogador: Player, n: any, ponto: any, tocado: any)
	local dele = voos[jogador]
	local voo = if dele and type(n) == "number" then dele[n] else nil
	if not voo or not finito(ponto) or typeof(tocado) ~= "Instance" or not tocado:IsA("Model")
		or tocado == voo.personagem or not tocado:IsDescendantOf(workspace) then
		return
	end
	dele[n] = nil
	local alvo = tocado :: Model
	local root = alvo:FindFirstChild("HumanoidRootPart")
	local rumo = voo.partida * Vector3.new(1, 0, 1)
	-- Para cima ou para baixo demais não há chão a medir: vale a distância
	local t = if rumo.Magnitude > 20 then (ponto - voo.origem):Dot(rumo) / rumo:Dot(rumo) else (ponto - voo.origem).Magnitude / Arco.VELOCIDADE
	if not root or not root:IsA("BasePart") or t < -0.05 or t > voo.ate + 0.05 or t > os.clock() - voo.inicio + ATRASO
		or (ponto - Arco.lugar(voo.origem, voo.partida, t)).Magnitude > DESVIO or (root.Position - ponto).Magnitude > CORPO then
		avisarOutros(jogador, "Sumiu", voo.personagem, n)
		return
	end
	local dano, resultado = Combate.causarDano(alvo, Arco.dano(jogador, voo.item), voo.origem, false, Arco.TRANCO, jogador)
	if resultado == "Nada" then
		avisarOutros(jogador, "Sumiu", voo.personagem, n)
		return
	end
	VidaService.lutou(jogador)
	Recompensas.acertou(alvo, jogador, dano)
	evento:FireAllClients("Feriu", voo.personagem, alvo, ponto, resultado, dano, n)
end

function ArcoService.esquecer(jogador: Player)
	voos[jogador], miraDesde[jogador], ultimo[jogador] = nil, nil, nil
end

return ArcoService
