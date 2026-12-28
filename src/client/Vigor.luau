--!strict
-- Vigor: o SP visto pelo cliente. Quem manda é o servidor (VigorService), que publica o Attribute "SP".
-- Aqui se desconta na hora o que acabou de ser gasto, para dois comandos seguidos não passarem com o
-- mesmo SP enquanto a resposta não chega.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CustosVigor = require(ReplicatedStorage:WaitForChild("CustosVigor")) :: any
local Ofegante = require(script.Parent:WaitForChild("Ofegante")) :: any

local VALIDADE = 0.6 -- segundos que um gasto espera o servidor confirmar

local jogador = Players.LocalPlayer

local Vigor = {}

local pendente, venceEm = 0, 0
local visto = jogador:GetAttribute("SP") :: number?

jogador:GetAttributeChangedSignal("SP"):Connect(function()
	local novo = jogador:GetAttribute("SP") :: number?
	if visto and novo and novo < visto then
		pendente = math.max(pendente - (visto - novo), 0) -- o servidor já descontou
	end
	visto = novo
end)

-- Ofegante: só dá para andar
function Vigor.ofegante(): boolean
	return jogador.Character ~= nil and Ofegante.ativo(jogador.Character)
end

-- Antes de os status carregarem não há SP para conferir: tudo vale
function Vigor.tem(quanto: number): boolean
	if Vigor.ofegante() then
		return false
	end
	if not visto then
		return true
	end
	if os.clock() > venceEm then
		pendente = 0
	end
	return visto - pendente >= quanto
end

function Vigor.pode(): boolean
	return Vigor.tem(CustosVigor.MINIMO)
end

function Vigor.gastar(custo: number)
	local agora = os.clock()
	pendente = (if agora > venceEm then 0 else pendente) + custo
	venceEm = agora + VALIDADE
end

-- A ação foi trocada por outra antes de valer
function Vigor.devolver(custo: number)
	pendente = math.max(pendente - custo, 0)
end

return Vigor
