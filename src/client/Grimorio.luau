--!strict
-- Grimorio: as magias do próprio jogador: o que está em cada casa (1 a 9), a recarga e se dá para lançar agora. O menu
-- (TelaMagias), o canto da tela (MagiasHud) e o lançamento (Magia) leem daqui. Quem manda é o servidor; a troca de
-- casa e a recarga aparecem na hora, sem esperar por ele.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Magias = require(ReplicatedStorage:WaitForChild("Magias")) :: any

local RECUSA = 0.35 -- segundos em que a casa mostra que a magia não saiu

local jogador = Players.LocalPlayer

local Grimorio = {}

local equipadas: { [string]: string } = {}
local ouvintes: { () -> () } = {}
local prontaEm: { [string]: number } = {}
local recusas: { [string]: { em: number, motivo: string } } = {}

local function avisar()
	for _, ouvir in ouvintes do
		ouvir()
	end
end

local function ler()
	local ok, dados = pcall(function()
		return HttpService:JSONDecode(jogador:GetAttribute(Magias.ATRIBUTO) :: any)
	end)
	equipadas = Magias.sanear(if ok then dados else nil)
	avisar()
end

-- A magia desta casa, ou nil
function Grimorio.na(casa: number): any
	return Magias.obter(equipadas[tostring(casa)])
end

function Grimorio.casaDe(id: string): number?
	return Magias.casaDe(equipadas, id)
end

-- Casas ocupadas
function Grimorio.quantas(): number
	local n = 0
	for _ in equipadas do
		n += 1
	end
	return n
end

-- Roda agora e a cada troca
function Grimorio.acompanhar(ouvir: () -> ())
	table.insert(ouvintes, ouvir)
	ouvir()
end

-- id nil esvazia a casa
function Grimorio.equipar(casa: number, id: string?)
	local novas = Magias.equipar(equipadas, casa, id)
	if novas then
		equipadas = novas
		avisar();
		(ReplicatedStorage:WaitForChild("MagiaEvent") :: RemoteEvent):FireServer("Equipar", casa, id)
	end
end

-- Segundos que faltam para poder lançar de novo
function Grimorio.falta(magia: any): number
	return math.max((prontaEm[magia.id] or 0) - os.clock(), 0)
end

function Grimorio.recarregar(magia: any)
	prontaEm[magia.id] = os.clock() + magia.recarga
end

function Grimorio.temMana(magia: any): boolean
	local mana = jogador:GetAttribute("MP")
	return type(mana) ~= "number" or mana >= magia.mana
end

-- Tentou e não deu ("Mana" ou "Recarga")
function Grimorio.recusar(magia: any, motivo: string)
	recusas[magia.id] = { em = os.clock(), motivo = motivo }
end

-- O motivo da recusa que ainda está na tela, ou nil
function Grimorio.recusada(magia: any): string?
	local recusa = recusas[magia.id]
	return if recusa and os.clock() - recusa.em < RECUSA then recusa.motivo else nil
end

jogador:GetAttributeChangedSignal(Magias.ATRIBUTO):Connect(ler)
ler()

return Grimorio
