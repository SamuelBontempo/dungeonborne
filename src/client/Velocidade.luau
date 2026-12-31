--!strict
-- Velocidade: único lugar que escreve o WalkSpeed do personagem do jogador. Ninguém guarda a
-- velocidade "de antes" para devolver: cada um põe o seu pedido e tira no fim.
--   * correr(true/false): andar ou correr (Corrida);
--   * limitar(nome, maximo): teto enquanto durar, como o bloqueio;
--   * multiplicar(nome, vezes): vale para andar, correr e bloquear, como efeitos de lentidão;
--     vezes 0 = preso no lugar. O peso da armadura (Armadura) já entra sozinho;
--   * impor(nome, studs): movimento que manda sozinho na velocidade, como o dash e o golpe.
-- nil no lugar do número retira o pedido.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Armadura = require(ReplicatedStorage:WaitForChild("Armadura")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any

local Velocidade = {}
Velocidade.ANDAR = 10
Velocidade.CORRER = 21
Velocidade.BLOQUEANDO = 5

local ACELERACAO = 45 -- studs/s² na troca entre andar, correr e bloquear
local CORRENDO = 15 -- a partir desta velocidade, sem peso, conta como correndo
local PRIORIDADE: { [string]: number } = { Magia = -1, Arco = -1, Empurrao = 0, Dash = 1, Golpe = 2 } -- se dois impõem, vale o maior

local jogador = Players.LocalPlayer
local correndo = false
local atual = Velocidade.ANDAR -- muda aos poucos; ainda sem os multiplicadores
local limites: { [string]: number } = {}
local multiplicadores: { [string]: number } = {}
local impostas: { [string]: number } = {}

local function vezes(): number
	local total = Armadura.vezes(jogador, "velocidade")
	for _, valor in multiplicadores do
		total *= valor
	end
	return total
end

local function imposta(): number?
	local escolhida: string? = nil
	for nome in impostas do
		if not escolhida or (PRIORIDADE[nome] or 0) > (PRIORIDADE[escolhida] or 0) then
			escolhida = nome
		end
	end
	return if escolhida then impostas[escolhida] else nil
end

local function escrever()
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local valor = if MenuInicial.aberto() then 0 else imposta() or Velocidade.normal()
	if humanoid.WalkSpeed ~= valor then
		humanoid.WalkSpeed = valor
	end
end

-- Velocidade de andar, correr ou bloquear neste instante, sem contar dash e golpe
function Velocidade.normal(): number
	return atual * vezes()
end

-- A partir de quantos studs/s o personagem está correndo. Acompanha o peso
function Velocidade.limiarCorrida(): number
	return CORRENDO * vezes()
end

function Velocidade.correr(sim: boolean)
	correndo = sim
end

function Velocidade.correndo(): boolean
	return correndo
end

function Velocidade.limitar(nome: string, maximo: number?)
	limites[nome] = maximo :: any
end

function Velocidade.multiplicar(nome: string, valor: number?)
	multiplicadores[nome] = valor :: any
end

-- Vale na hora, no mesmo quadro
function Velocidade.impor(nome: string, studs: number?)
	impostas[nome] = studs :: any
	escrever()
end

jogador.CharacterAdded:Connect(function()
	correndo, atual = false, Velocidade.ANDAR
end)

RunService.PreSimulation:Connect(function(dt)
	-- Durante o dash e o golpe a troca espera: depois deles continua de onde estava
	if not imposta() then
		local alvo = if correndo then Velocidade.CORRER else Velocidade.ANDAR
		for _, maximo in limites do
			alvo = math.min(alvo, maximo)
		end
		local muda = ACELERACAO * math.min(dt, 0.1)
		atual += math.clamp(alvo - atual, -muda, muda)
	end
	escrever()
end)

return Velocidade
