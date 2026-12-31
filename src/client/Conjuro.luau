--!strict
-- Conjuro: o corpo de quem está lançando uma magia, e a magia na mão dele. Vale para todos os jogadores: o próprio
-- começa na hora (Magia), os outros quando o servidor avisa. O Animacoes chama aplicar() e posicionar() a cada quadro.
-- Fases: "segura" (nasce na mão e fica ali, mirando), "lanca" (o arremesso, ou a mão no chão) e "sai" (desfeita antes de sair).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Articulacoes = require(ReplicatedStorage:WaitForChild("Articulacoes")) :: any
local Magias = require(ReplicatedStorage:WaitForChild("Magias")) :: any
local Fogo = require(script.Parent:WaitForChild("Fogo")) :: any
local Poses = require(script.Parent:WaitForChild("PosesMagia")) :: any
local Quadros = require(script.Parent:WaitForChild("Quadros")) :: any
local Sons = require(script.Parent:WaitForChild("Sons")) :: any

local Conjuro = {}

local ENTRA = 0.2 -- segundos para o corpo largar o que fazia
local SOLTA_CORPO = 0.3 -- e para voltar a ele no fim do arremesso
local DESFAZ = 0.14 -- quando a magia é interrompida
local NA_PALMA = 0.95 -- studs do meio da mão ao centro da bola, para cima
local CHAMA_DESDE = 0.3 -- segundos até o fogo começar a crepitar
local EMENDA = 0.12 -- segundos em que um crepitar cobre o seguinte

type Pose = { [string]: number }
type Estado = {
	magia: any,
	poses: any, -- as da forma dela
	fase: "segura" | "lanca" | "sai",
	inicio: number, -- da fase
	desde: number, -- da magia
	partida: Pose?, -- no arremesso: a pose em que ele começou
	ultima: Pose?,
	pesoSaida: number, -- quanto valia quando foi desfeita
	bola: any?,
	ponta: Vector3?, -- onde ela está
	inclina: number, -- graus que a mira está para cima
	chama: Sound?,
	chamaAte: number,
}

local estados: { [Model]: Estado } = {}

local function suave(a: number, b: number, x: number): number
	return Quadros.suave(a, b, x)
end

local function apagar(estado: Estado)
	if estado.bola then
		estado.bola:apagar()
		estado.bola = nil
	end
	Sons.calar(estado.chama, 0.15)
	estado.chama = nil
end

function Conjuro.iniciar(personagem: Model, id: string)
	local magia = Magias.obter(id)
	if not magia then
		return
	end
	local antes = estados[personagem]
	if antes then
		apagar(antes)
	else
		personagem.Destroying:Once(function()
			local estado = estados[personagem]
			if estado then
				apagar(estado)
				estados[personagem] = nil
			end
		end)
	end
	local agora = os.clock()
	estados[personagem] = {
		magia = magia, poses = Poses[magia.forma], fase = "segura", inicio = agora, desde = agora, pesoSaida = 1, bola = Fogo.bola(workspace, Magias.poder(Magias.dono(personagem))), inclina = 0, chamaAte = 0,
	} :: Estado
	local root = personagem:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		Sons.tocar("FogoAcende", root)
	end
end

-- O braço vai; a bola sai da mão Magias.SOLTA segundos depois, quando alguém chamar largar()
function Conjuro.soltar(personagem: Model)
	local estado = estados[personagem]
	if estado and estado.fase == "segura" then
		estado.fase, estado.inicio = "lanca", os.clock()
		estado.partida = estado.ultima or estado.poses.MIRA
		local root = personagem:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			Sons.tocar("FogoLanca", root)
		end
	end
end

-- A bola deixa a mão: devolve a peça e o lugar, para quem a faz voar
function Conjuro.largar(personagem: Model): (any?, Vector3?)
	local estado = estados[personagem]
	if not estado or not estado.bola then
		return nil, nil
	end
	local bola, ponta = estado.bola, estado.ponta
	estado.bola = nil
	apagar(estado)
	return bola, ponta
end

function Conjuro.cancelar(personagem: Model)
	local estado = estados[personagem]
	if estado and estado.fase ~= "sai" then
		local peso = Conjuro.peso(personagem)
		estado.fase, estado.inicio, estado.pesoSaida = "sai", os.clock(), peso
		apagar(estado)
	end
end

-- Segundos com a magia na mão, ou nil
function Conjuro.segurando(personagem: Model): number?
	local estado = estados[personagem]
	return if estado and estado.fase == "segura" then os.clock() - estado.inicio else nil
end

-- Segundos desde que o braço foi, ou nil
function Conjuro.lancando(personagem: Model): number?
	local estado = estados[personagem]
	return if estado and estado.fase == "lanca" then os.clock() - estado.inicio else nil
end

-- O id da magia que está na mão ou saindo dela
function Conjuro.lancandoQual(personagem: Model): string?
	local estado = estados[personagem]
	return if estado and Conjuro.ocupado(personagem) then estado.magia.id else nil
end

-- O corpo ainda é da magia: nada de golpe, bloqueio ou saque
function Conjuro.ocupado(personagem: Model): boolean
	local lanca = Conjuro.lancando(personagem)
	return Conjuro.segurando(personagem) ~= nil or (lanca ~= nil and lanca < Magias.livre((estados[personagem] :: Estado).magia))
end

-- Para onde a mira aponta, em graus acima do horizonte: só o próprio jogador sabe
function Conjuro.inclinar(personagem: Model, graus: number)
	local estado = estados[personagem]
	if estado then
		estado.inclina = math.clamp(graus, -35, 35)
	end
end

-- Quanto a magia manda no corpo, de 0 a 1
function Conjuro.peso(personagem: Model): number
	local estado = estados[personagem]
	if not estado then
		return 0
	end
	local agora = os.clock()
	if estado.fase == "segura" then
		return suave(0, ENTRA, agora - estado.inicio)
	elseif estado.fase == "lanca" then
		-- Um toque rápido solta antes de o corpo entrar inteiro
		local entrou = suave(0, ENTRA, agora - estado.desde)
		return entrou * (1 - suave(estado.poses.LANCA_DURACAO - SOLTA_CORPO, estado.poses.LANCA_DURACAO, agora - estado.inicio))
	end
	return estado.pesoSaida * (1 - suave(0, DESFAZ, agora - estado.inicio))
end

-- A pose no instante t de cada fase. O menu usa para a prévia
function Conjuro.pose(magia: any, fase: string, t: number, partida: Pose?): Pose
	local pose: Pose = {}
	local poses = Poses[magia.forma]
	if fase == "lanca" then
		local lista: any = { { t = 0, pose = partida or poses.MIRA } }
		for _, quadro in poses.LANCA do
			table.insert(lista, quadro)
		end
		local k = math.clamp(t / poses.LANCA_DURACAO, 0, 1)
		for campo in poses.MIRA do
			pose[campo] = Quadros.valor(lista, k, campo)
		end
		if magia.brota then
			-- Com a mão no chão, o esforço treme pelo braço cada vez mais, até o fogo sair
			local forca = suave(Magias.SOLTA, Magias.SOLTA + magia.brota, t) * (1 - suave(0, 0.06, t - Magias.SOLTA - magia.brota))
			pose.chestX += 0.7 * math.sin(t * 47) * forca
			pose.armXR += 1.6 * math.sin(t * 41 + 1) * forca
			pose.headX += 0.8 * math.sin(t * 53 + 2) * forca
		end
		return pose
	end
	local k = math.clamp(t / magia.formar, 0, 1)
	for campo in poses.MIRA do
		pose[campo] = Quadros.valor(poses.CONJURA, k, campo)
	end
	-- Pronta: o corpo respira, e a mão sente o peso do fogo
	local pronta = suave(0.8, 1.4, t / magia.formar)
	local respiro, atraso = math.sin(t * 2.4), math.sin(t * 2.4 - 0.9)
	pose.crouch += 0.012 * (1 - respiro) * pronta
	pose.chestX += 1.2 * respiro * pronta
	pose.headX -= 1.1 * atraso * pronta
	pose.armXL += (2.4 * atraso + 0.5 * math.sin(t * 31)) * pronta
	pose.elbowL += 2 * respiro * pronta
	pose.armXR += 1.6 * atraso * pronta
	pose.laminaX += 1.4 * atraso * pronta
	return pose
end

-- Escreve o corpo inteiro na pose do quadro e devolve para onde a lâmina aponta
function Conjuro.aplicar(personagem: Model, pose: Pose, lamina: CFrame?): CFrame?
	local estado = estados[personagem]
	if not estado then
		return lamina
	end
	local peso = Conjuro.peso(personagem)
	local t = os.clock() - estado.inicio
	if (estado.fase == "lanca" and t >= estado.poses.LANCA_DURACAO) or (estado.fase == "sai" and t >= DESFAZ) then
		apagar(estado)
		estados[personagem] = nil
		return lamina
	end
	local alvo = if estado.fase == "sai" then estado.ultima or estado.poses.MIRA else Conjuro.pose(estado.magia, estado.fase, t, estado.partida)
	estado.ultima = alvo
	for campo, valor in alvo do
		if pose[campo] then
			pose[campo] += (valor - pose[campo]) * peso
		end
	end
	-- O corpo acompanha a mira para cima e para baixo
	local sobe = estado.inclina * estado.poses.inclina * peso
	pose.chestX += sobe * 0.35
	pose.headX += sobe * 0.35
	pose.armXR += sobe * 0.5
	if estado.fase == "lanca" then
		pose.armXL += sobe * 0.5
	end
	if lamina then
		local dela = CFrame.fromEulerAnglesYXZ(math.rad(alvo.laminaX + sobe * 0.6), math.rad(alvo.laminaY), 0)
		return lamina:Lerp(dela, peso)
	end
	return nil
end

-- "mao" = antebraço esquerdo no espaço do personagem, com a pose do quadro
function Conjuro.posicionar(personagem: Model, root: BasePart, mao: CFrame)
	local estado = estados[personagem]
	if not estado or not estado.bola then
		return
	end
	local t = os.clock() - estado.desde
	local palma = root.CFrame * mao * Articulacoes.MAO
	-- Flutua acima da palma; no arremesso vai na ponta dos dedos
	local lancando = if estado.fase == "lanca" then suave(0, Magias.SOLTA, os.clock() - estado.inicio) else 0
	local acima = Vector3.yAxis * NA_PALMA
	local naPonta = -palma.UpVector * (NA_PALMA + 0.1)
	local onde = palma.Position + acima:Lerp(naPonta, lancando)
	estado.ponta = onde
	estado.bola:por(onde, math.clamp(t / estado.magia.formar, 0, 1))
	if t >= CHAMA_DESDE and os.clock() >= estado.chamaAte and estado.fase == "segura" then
		estado.chama = Sons.tocar("FogoChama", root)
		local som = estado.chama
		local dura = if som then (som.PlaybackRegion.Max - som.PlaybackRegion.Min) / som.PlaybackSpeed else 1
		estado.chamaAte = os.clock() + math.max(dura - EMENDA, 0.3)
	end
end

return Conjuro
