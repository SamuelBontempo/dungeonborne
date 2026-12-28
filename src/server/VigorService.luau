--!strict
-- VigorService: gasta e recupera o SP dos jogadores. Os números ficam no CustosVigor (shared) e o valor
-- no StatusService. A corrida é medida pela velocidade do corpo, sem depender de aviso do cliente.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Andamentos = require(script.Parent:WaitForChild("Andamentos")) :: any
local StatusService = require(script.Parent:WaitForChild("RPG"):WaitForChild("StatusService")) :: any
local CustosVigor = require(ReplicatedStorage:WaitForChild("CustosVigor")) :: any

local PASSO = 0.1 -- segundos entre duas contas
local FOLGA = 0.25 -- o cliente pode ter agido antes de saber que o SP zerou
-- studs/s: entre andar (10) e correr (21). Quando a armadura tiver peso, precisa acompanhar o peso
local CORRENDO = 15
local DASH = 0.85 -- segundos em que a velocidade é do dash, não da corrida

local voltaEm: { [Player]: number } = {}
local zerouEm: { [Player]: number } = {}
local dashAte: { [Player]: number } = {}

local VigorService = {}

local function adiar(jogador: Player, espera: number)
	voltaEm[jogador] = math.max(voltaEm[jogador] or 0, os.clock() + espera)
end

function VigorService.pode(jogador: Player): boolean
	local sp = StatusService.GetStat(jogador, "SP")
	return sp == nil or sp >= CustosVigor.MINIMO or os.clock() - (zerouEm[jogador] or -math.huge) < FOLGA
end

-- Gasta até onde der. Devolve quanto saiu de verdade e se o custo inteiro coube
function VigorService.gastar(jogador: Player, custo: number): (number, boolean)
	local sp = StatusService.GetStat(jogador, "SP")
	if not sp then
		return 0, true
	end
	local gasto = math.min(sp, custo)
	StatusService.Set(jogador, "SP", sp - gasto)
	if sp - gasto < CustosVigor.MINIMO then
		if sp >= CustosVigor.MINIMO then
			zerouEm[jogador] = os.clock()
		end
		adiar(jogador, CustosVigor.ESPERA_VAZIO)
	else
		adiar(jogador, CustosVigor.ESPERA)
	end
	return gasto, sp >= custo
end

function VigorService.devolver(jogador: Player, quanto: number)
	StatusService.Add(jogador, "SP", quanto)
end

function VigorService.dash(jogador: Player, custo: number)
	dashAte[jogador] = os.clock() + DASH
	VigorService.gastar(jogador, custo)
end

local function correndo(jogador: Player, personagem: Model): boolean
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not humanoid or not root or humanoid.Health <= 0 or humanoid.Sit or os.clock() < (dashAte[jogador] or 0) then
		return false
	end
	return (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > CORRENDO
end

local function atualizar(jogador: Player, dt: number)
	local sp, maximo = StatusService.GetStat(jogador, "SP"), StatusService.GetStat(jogador, "MaxSP")
	if not sp or not maximo then
		return
	end
	local personagem = jogador.Character
	if Andamentos.falta(jogador) > 0 then
		adiar(jogador, CustosVigor.ESPERA) -- a volta só conta depois que o golpe solta o corpo
	elseif personagem and correndo(jogador, personagem) then
		VigorService.gastar(jogador, CustosVigor.CORRER * dt)
	elseif sp < maximo and os.clock() >= (voltaEm[jogador] or 0) then
		local bloqueando = personagem and personagem:GetAttribute("Bloqueando") == true
		local vezes = if bloqueando then CustosVigor.VOLTA_BLOQUEANDO else 1
		StatusService.Set(jogador, "SP", math.min(sp + CustosVigor.VOLTA * vezes * dt, maximo))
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
end)

Players.PlayerRemoving:Connect(function(jogador)
	voltaEm[jogador], zerouEm[jogador], dashAte[jogador] = nil, nil, nil
end)

return VigorService
