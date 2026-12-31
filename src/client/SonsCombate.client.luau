--!strict
-- SonsCombate: percebe, a cada quadro, o que cada personagem começou a fazer (sacar, golpear, carregar, bloquear, passo,
-- rolamento, ofegar, cair) e pede o som ao Sons. Só lê o estado das animações, então o som acompanha o que está na
-- tela para jogadores e inimigos (tag "Lutador"). Os acertos vêm do Impactos.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Ofegante = require(script.Parent:WaitForChild("Ofegante")) :: any
local Passo = require(script.Parent:WaitForChild("Passo")) :: any
local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any
local Sons = require(script.Parent:WaitForChild("Sons")) :: any

local DISTANCIA = 95 -- studs da câmera
local PASSA = 0.35 -- parte do trecho de acerto em que a arma está mais rápida
local DEPOIS_DA_CARGA = 0.02 -- segundos: antes disso o golpe ainda pode parar para carregar ou esperar a queda
-- Progresso do saque (0 a 1) em que cada som começa
local PUXA, DEVOLVE = 0.34, 0.66 -- a lâmina corre na bainha
local PUNHOS_SOBEM, PUNHOS_DESCEM = 0.1, 0.8
local ESCUDO_VEM, ESCUDO_VAI = 0.2, 0.75
local CALA = 0.09 -- segundos para a tensão da carga sumir quando o golpe sai

type Estado = {
	visto: number, -- quadro em que apareceu pela última vez
	saque: number,
	bloqueando: boolean,
	golpe: any, -- golpe em andamento, o instante dele e se o vento já soou
	t: number,
	soou: boolean,
	vento: Sound?,
	carga: Sound?,
	carregando: boolean,
	cheia: boolean,
	passo: number?,
	rolamento: number?,
	ar: number,
	subindo: boolean,
	vivo: boolean,
}

local estados: { [Model]: Estado } = {}
local quadro = 0

local function novo(personagem: Model, vivo: boolean): Estado
	return {
		visto = quadro, saque = Saque.progresso(personagem), bloqueando = Saque.bloqueando(personagem),
		golpe = nil, t = 0, soou = true, vento = nil, carga = nil, carregando = false, cheia = false,
		passo = Passo.instante(personagem), rolamento = Rolamento.instante(personagem), ar = 0, subindo = false, vivo = vivo,
	}
end

local function saque(personagem: Model, estado: Estado, root: BasePart)
	local antes, agora = estado.saque, Saque.progresso(personagem)
	estado.saque = agora
	if agora == antes then
		return
	end
	local function passou(sobe: number, desce: number): number
		return if antes < sobe and agora >= sobe then 1 elseif antes > desce and agora <= desce then -1 else 0
	end
	if personagem:GetAttribute("Escudo") then
		local troca = passou(ESCUDO_VEM, ESCUDO_VAI)
		if troca ~= 0 then
			Sons.tocar("PegarEscudo", root, { volume = if troca > 0 then 1 else 0.7 })
		end
	end
	if Saque.comPunhos(personagem) then
		local troca = passou(PUNHOS_SOBEM, PUNHOS_DESCEM)
		if troca ~= 0 then
			Sons.tocar("Punhos", root, { volume = if troca > 0 then 1 else 0.6 })
		end
		return
	end
	local troca = passou(PUXA, DEVOLVE)
	if troca ~= 0 then
		-- Guardar porque a arma foi desequipada: já não há arma, vale o som da de aço
		-- A foice não tem bainha: vale o som do cabo, de madeira
		local madeira = Saque.comFoice(personagem) or Sons.material(personagem, "Arma") == "madeira"
		Sons.tocar((if troca > 0 then "Sacar" else "Guardar") .. (if madeira then "Madeira" else ""), root)
	end
end

local function golpear(personagem: Model, estado: Estado, root: BasePart)
	local t, golpe = Golpe.atual(personagem)
	if golpe ~= estado.golpe or (t and t < estado.t - 0.05) then
		estado.golpe, estado.soou = golpe, golpe == nil or golpe.dano <= 0
		estado.vento = nil
	end
	estado.t = t or 0

	-- A tensão da carga; no aéreo a mesma pausa é só a espera pela queda
	local tempo = if golpe and not golpe.aereo then Golpe.carregando(personagem) else nil
	if tempo and not estado.carregando then
		estado.carga = Sons.tocar("Carga", root)
		if estado.soou then
			-- Nos outros, o aviso da carga chega pela rede depois de o vento já ter saído: ele fica para o corte
			Sons.calar(estado.vento, CALA)
			estado.soou = false
		end
	elseif not tempo and estado.carregando then
		Sons.calar(estado.carga, CALA)
		estado.carga = nil
	end
	estado.carregando = tempo ~= nil
	local cheia = tempo ~= nil and tempo >= golpe.carga[2]
	if cheia and not estado.cheia then
		Sons.tocar("CargaCheia", root)
	end
	estado.cheia = cheia

	if not t or estado.soou or Golpe.carregando(personagem) then
		return
	end
	-- O som começa antes do corte, para o auge dele cair junto com a passagem da arma
	local familia, tom = Sons.doVento(personagem, golpe)
	local auge = golpe.impacto[1] + (golpe.impacto[2] - golpe.impacto[1]) * PASSA
	local comeca = auge - Sons.pico(familia) / tom
	local espera = if golpe.carga then golpe.carga[1] + DEPOIS_DA_CARGA else 0
	if t >= math.max(comeca, espera) then
		estado.soou = true
		if t < golpe.impacto[2] then
			estado.vento = Sons.tocar(familia, root, { tom = tom, volume = if golpe.pesado then 1.2 else 1, pula = math.max(t - comeca, 0) * tom })
		end
	end
end

local function corpo(personagem: Model, estado: Estado, root: BasePart)
	local bloqueando = Saque.sacada(personagem) and Saque.bloqueando(personagem)
	if bloqueando and not estado.bloqueando then
		Sons.tocar("ErguerGuarda", root)
	end
	estado.bloqueando = bloqueando

	local passo = Passo.instante(personagem)
	if passo and (not estado.passo or passo < estado.passo) then
		Sons.tocar("Passo", root)
	end
	estado.passo = passo
	local rolamento = Rolamento.instante(personagem)
	if rolamento and (not estado.rolamento or rolamento < estado.rolamento) then
		Sons.tocar("Rolamento", root)
	end
	estado.rolamento = rolamento

	-- Ofegante: uma respiração a cada vez que o peito começa a encher
	local peso, ar = Ofegante.respiro(personagem)
	local subindo = ar > estado.ar
	if subindo and not estado.subindo and peso > 0.35 then
		Sons.tocar("Folego", root, { volume = peso, tom = 1.1 })
	end
	estado.ar, estado.subindo = ar, subindo
end

local function ouvir(personagem: Model, camera: Vector3)
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	local root = personagem:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") or (root.Position - camera).Magnitude > DISTANCIA then
		return
	end
	local vivo = humanoid.Health > 0
	local estado = estados[personagem]
	if not estado then
		estado = novo(personagem, vivo)
		estados[personagem] = estado
	end
	estado.visto = quadro
	if estado.vivo and not vivo then
		Sons.calar(estado.carga, CALA)
		estado.carga, estado.carregando = nil, false
		Sons.tocar("Queda", root)
	end
	estado.vivo = vivo
	if vivo then
		saque(personagem, estado, root)
		golpear(personagem, estado, root)
		corpo(personagem, estado, root)
	end
end

local avisou = false

-- Depois de os comandos do quadro decidirem os golpes (BindToRenderStep)
RunService.PreRender:Connect(function()
	quadro += 1
	local camera = workspace.CurrentCamera.CFrame.Position
	local function um(personagem: Model)
		-- Um personagem com defeito não cala os outros
		local ok, erro = pcall(ouvir, personagem, camera)
		if not ok and not avisou then
			avisou = true
			warn(`[SonsCombate] {personagem}: {erro}`)
		end
	end
	for _, jogador in Players:GetPlayers() do
		if jogador.Character then
			um(jogador.Character)
		end
	end
	for _, lutador in CollectionService:GetTagged("Lutador") do
		um(lutador :: Model)
	end
	-- Saiu, ou foi para longe: na volta começa do que estiver fazendo, sem tocar nada atrasado
	for personagem, estado in estados do
		if estado.visto ~= quadro then
			Sons.calar(estado.carga, CALA)
			estados[personagem] = nil
		end
	end
end)
