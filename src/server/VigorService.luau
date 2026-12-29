--!strict
-- VigorService: gasta e recupera o SP dos jogadores e dos inimigos. Os números ficam no CustosVigor (shared) e o valor
-- no StatusService. Quem zera fica ofegante: assim que a ação que gastou o resto termina, o personagem
-- ganha o Attribute "Ofegante" por alguns segundos, e só pode andar.
-- A corrida é medida pela velocidade do corpo, sem depender de aviso do cliente.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Andamentos = require(script.Parent:WaitForChild("Andamentos")) :: any
local Lutador = require(script.Parent:WaitForChild("Lutador"))
local StatusService = require(script.Parent:WaitForChild("RPG"):WaitForChild("StatusService")) :: any
local Status = require(ReplicatedStorage:WaitForChild("Status")) :: any
local Armadura = require(ReplicatedStorage:WaitForChild("Armadura")) :: any
local CustosVigor = require(ReplicatedStorage:WaitForChild("CustosVigor")) :: any

type Quem = Lutador.Quem -- jogador ou inimigo

local PASSO = 0.1 -- segundos entre duas contas
local FOLGA = 0.25 -- o cliente pode ter agido antes de saber que o SP zerou
-- studs/s: entre andar (10) e correr (21), sem o peso da armadura
local CORRENDO = 15
-- segundos em que a velocidade é do dash, não da corrida
local ROLAMENTO, PASSO_DADO = 0.85, 0.5

local voltaEm: { [Quem]: number } = {}
local zerouEm: { [Quem]: number } = {}
local dashAte: { [Quem]: number } = {}
local zerado: { [Quem]: boolean } = {} -- vai ficar ofegante quando a ação atual acabar
local ofegante: { [Quem]: { personagem: Model, ate: number } } = {}

local VigorService = {}

-- O SP do jogador fica no StatusService; o do inimigo, nos Attributes dele
local function ler(quem: Quem, nome: string): number?
	return if quem:IsA("Player") then StatusService.GetStat(quem, nome) else quem:GetAttribute(nome) :: number?
end

local function gravar(quem: Quem, sp: number)
	if quem:IsA("Player") then
		StatusService.Set(quem, "SP", sp)
	else
		quem:SetAttribute("SP", sp)
	end
end

local function adiar(jogador: Quem, espera: number)
	voltaEm[jogador] = math.max(voltaEm[jogador] or 0, os.clock() + espera)
end

function VigorService.pode(jogador: Quem): boolean
	if ofegante[jogador] then
		return false
	end
	local sp = ler(jogador, "SP")
	return sp == nil or sp >= CustosVigor.MINIMO or os.clock() - (zerouEm[jogador] or -math.huge) < FOLGA
end

-- Gasta até onde der. Devolve quanto saiu de verdade e se o custo inteiro coube. "espera" = segundos até o SP
-- voltar, se não for o comum
function VigorService.gastar(jogador: Quem, custo: number, espera: number?): (number, boolean)
	local sp = ler(jogador, "SP")
	if not sp then
		return 0, true
	end
	local gasto = math.min(sp, custo)
	gravar(jogador, sp - gasto)
	if sp - gasto < CustosVigor.MINIMO then
		if sp >= CustosVigor.MINIMO then
			zerouEm[jogador] = os.clock()
		end
		zerado[jogador] = true
	end
	adiar(jogador, espera or CustosVigor.ESPERA)
	return gasto, sp >= custo
end

function VigorService.devolver(jogador: Quem, quanto: number)
	gravar(jogador, math.min((ler(jogador, "SP") or 0) + quanto, ler(jogador, "MaxSP") or math.huge))
	if (ler(jogador, "SP") or 0) >= CustosVigor.MINIMO then
		zerado[jogador] = nil
	end
end

function VigorService.dash(jogador: Quem, passo: boolean)
	dashAte[jogador] = os.clock() + (if passo then PASSO_DADO else ROLAMENTO)
	local custo = (if passo then CustosVigor.PASSO else CustosVigor.ROLAMENTO) * Status.custoDash(jogador)
	VigorService.gastar(jogador, custo, if Status.marco(jogador, "DEX", 50) then Status.DASH_ESPERA else nil)
end

local function correndo(jogador: Quem, personagem: Model): boolean
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not humanoid or not root or humanoid.Health <= 0 or humanoid.Sit or os.clock() < (dashAte[jogador] or 0) then
		return false
	end
	return (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > CORRENDO * Armadura.vezes(jogador, "velocidade")
end

-- Liga e desliga o cansaço. Devolve true enquanto ele espera a última ação acabar
local function ofegar(jogador: Quem, personagem: Model?): boolean
	local atual, agora = ofegante[jogador], os.clock()
	if atual then
		if atual.personagem == personagem and agora < atual.ate then
			return false
		end
		atual.personagem:SetAttribute("Ofegante", false)
		ofegante[jogador] = nil
	end
	if not zerado[jogador] then
		return false
	end
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if not personagem or not humanoid or humanoid.Health <= 0 then
		zerado[jogador] = nil
		return false
	end
	-- O golpe, o dash ou o atordoamento terminam antes
	if Andamentos.falta(jogador) > 0 or agora < (dashAte[jogador] or 0) or personagem:GetAttribute("Atordoado") == true then
		return true
	end
	zerado[jogador] = nil
	local menos = if Status.marco(jogador, "END", 30) then Status.OFEGANTE_MENOS else 0
	ofegante[jogador] = { personagem = personagem, ate = agora + CustosVigor.OFEGANTE - menos }
	voltaEm[jogador] = agora
	personagem:SetAttribute("Bloqueando", false)
	personagem:SetAttribute("Ofegante", true)
	return false
end

local function atualizar(jogador: Quem, dt: number)
	local sp, maximo = ler(jogador, "SP"), ler(jogador, "MaxSP")
	if not sp or not maximo then
		return
	end
	local personagem = Lutador.corpo(jogador)
	if ofegar(jogador, personagem) then
		return
	end
	if Andamentos.falta(jogador) > 0 then
		adiar(jogador, CustosVigor.ESPERA) -- a volta só conta depois que o golpe solta o corpo
	elseif not ofegante[jogador] and personagem and correndo(jogador, personagem) then
		VigorService.gastar(jogador, CustosVigor.CORRER * dt)
	elseif sp < maximo and os.clock() >= (voltaEm[jogador] or 0) then
		local bloqueando = personagem and personagem:GetAttribute("Bloqueando") == true
		local vezes = if ofegante[jogador] then CustosVigor.VOLTA_OFEGANTE elseif bloqueando then CustosVigor.VOLTA_BLOQUEANDO else 1
		vezes *= Armadura.vezes(jogador, "volta")
		gravar(jogador, math.min(sp + CustosVigor.volta(maximo) * vezes * dt, maximo))
	end
end

local acumulado = 0
RunService.Heartbeat:Connect(function(dt)
	acumulado += dt
	if acumulado < PASSO then
		return
	end
	local passou = math.min(acumulado, 0.5)
	acumulado = 0
	for _, jogador in Players:GetPlayers() do
		atualizar(jogador, passou)
	end
	for _, inimigo in Lutador.inimigos() do
		atualizar(inimigo, passou)
	end
end)

function VigorService.esquecer(jogador: Quem)
	voltaEm[jogador], zerouEm[jogador], dashAte[jogador] = nil, nil, nil
	zerado[jogador], ofegante[jogador] = nil, nil
end

Players.PlayerRemoving:Connect(VigorService.esquecer)

return VigorService
