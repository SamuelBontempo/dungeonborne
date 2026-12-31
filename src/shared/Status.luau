--!strict
-- Status: o que cada atributo faz, os pontos por nível, os marcos e os requisitos dos itens. Servidor, menu e
-- cliente leem as mesmas contas daqui. "quem" é o Player ou o Model do inimigo: os números vêm dos Attributes
-- dele, e quem não tem (inimigos, bonecos) vale como BASE.
-- Marco novo = uma linha em MARCOS e um Status.marco(quem, atributo, valor) onde ele age.

local Armadura = require(script.Parent:WaitForChild("Armadura")) :: any

local Status = {}

Status.BASE = 10 -- todo atributo começa aqui
Status.MAXIMO = 80
Status.PONTOS_POR_NIVEL = 3

-- O ganho por ponto muda nestas faixas: cheio até 30, menor até 50, pequeno até 80
local FAIXAS = { { 10, 30 }, { 30, 50 }, { 50, 80 } }

local CURVAS: { [string]: { number } } = {
	HP = { 4, 2.5, 1 }, -- vida por ponto de Vitalidade
	SP = { 3, 1.5, 0.7 }, -- SP por ponto de Resistência
	MP = { 3, 2, 1 }, -- mana por ponto de Inteligência
	Dano = { 0.02, 0.01, 0.005 }, -- parte do dano por ponto, antes da nota da arma
	Dash = { 0.008, 0.004, 0.0013 }, -- desconto no SP do dash por ponto de Destreza
}

-- Que atributo aumenta cada barra
Status.VITAIS = table.freeze({ HP = "VIT", SP = "END", MP = "INT" }) :: { [string]: string }

-- Quanto do bônus de dano a arma aproveita (campo "escala" em Itens)
Status.NOTAS = table.freeze({ A = 1, B = 0.75, C = 0.5, D = 0.25 }) :: { [string]: number }
local PUNHOS = { STR = "C", DEX = "C" }

-- Bônus de marco: pequenos, nos valores em que o ganho por ponto diminui
Status.MARCOS = table.freeze({
	VIT = {
		{ valor = 30, texto = "Fora de luta, a vida volta 50% mais rápido" },
		{ valor = 50, texto = "Com pouca vida, você recebe 10% menos dano" },
	},
	END = {
		{ valor = 30, texto = "Ofegante, você se recupera 1 segundo antes" },
		{ valor = 50, texto = "Bloquear gasta 15% menos vigor" },
	},
	STR = {
		{ valor = 30, texto = "Golpes pesados causam 8% mais dano" },
		{ valor = 50, texto = "Seus golpes gastam 20% mais vigor de quem bloqueia" },
	},
	DEX = {
		{ valor = 30, texto = "Seu dash vai um pouco mais longe" },
		{ valor = 50, texto = "Depois do dash, o vigor volta mais cedo" },
	},
	INT = {
		{ valor = 30, texto = "Armas mágicas atravessam parte do bloqueio" },
		{ valor = 50, texto = "Armas mágicas causam 8% mais dano" },
	},
}) :: { [string]: { { valor: number, texto: string } } }

-- Força dos marcos
Status.VIDA_VOLTA = 1.5 -- vezes a regeneração
Status.POUCA_VIDA = 0.3 -- parte da vida, a mesma do Ferido
Status.DANO_POUCA_VIDA = 0.9
Status.OFEGANTE_MENOS = 1 -- segundos
Status.BLOQUEIO_BARATO = 0.85
Status.BLOQUEIO_CASTIGADO = 1.2
Status.DASH_LONGO = 1.1 -- vezes a velocidade do dash
Status.DASH_ESPERA = 0.25 -- segundos até o SP voltar, no lugar do CustosVigor.ESPERA
Status.BLOQUEIO_ATRAVESSA = 0.1 -- parte do dano que passa a mais pelo bloqueio
local PESADO, MAGICA = 1.08, 1.08

-- Atributos que ainda não aceitam pontos, e por quê
Status.FECHADOS = table.freeze({
	LCK = "Vai melhorar os itens que você encontra. Abre quando houver itens para encontrar.",
}) :: { [string]: string }

function Status.curva(nome: string, valor: number): number
	local total = 0
	for i, faixa in FAIXAS do
		total += CURVAS[nome][i] * math.clamp(valor - faixa[1], 0, faixa[2] - faixa[1])
	end
	return total
end

-- O atributo como vale na luta, já com o equipamento
function Status.valor(quem: Instance?, atributo: string): number
	local valor = quem and quem:GetAttribute(atributo)
	return if type(valor) == "number" then valor else Status.BASE
end

function Status.marco(quem: Instance?, atributo: string, valor: number): boolean
	return Status.valor(quem, atributo) >= valor
end

--------------------------------------------------------------------------------
-- EFEITOS
--------------------------------------------------------------------------------

-- Máximo de uma barra ("HP", "SP" ou "MP") que começa em "inicial"
function Status.maximo(vital: string, inicial: number, valor: number): number
	return math.round(inicial + Status.curva(vital, valor))
end

function Status.magica(item: any): boolean
	return item ~= nil and item.escala ~= nil and item.escala.INT ~= nil
end

-- Vezes o dano do golpe com esta arma (nil = punhos) e com a armadura de quem bate
function Status.dano(quem: Instance?, item: any, pesado: boolean?): number
	local escala: { [string]: string } = if item then item.escala or {} else PUNHOS
	local vezes = 1
	for atributo, nota in escala do
		vezes += Status.curva("Dano", Status.valor(quem, atributo)) * Status.NOTAS[nota]
	end
	vezes *= if item then item.dano or 1 else 1
	if pesado and Status.marco(quem, "STR", 30) then
		vezes *= PESADO
	end
	if Status.magica(item) and Status.marco(quem, "INT", 50) then
		vezes *= MAGICA
	end
	return vezes * Armadura.vezes(quem, "dano")
end

-- Vezes o SP do rolamento e do passo
function Status.custoDash(quem: Instance?): number
	return (1 - Status.curva("Dash", Status.valor(quem, "DEX"))) * Armadura.vezes(quem, "dash")
end

--------------------------------------------------------------------------------
-- PONTOS
--------------------------------------------------------------------------------

-- Pontos que sobram com estes valores base, sem equipamento
function Status.livres(nivel: number, base: { [string]: number }, atributos: { string }): number
	local gastos = 0
	for _, atributo in atributos do
		gastos += (base[atributo] or Status.BASE) - Status.BASE
	end
	return (math.floor(nivel) - 1) * Status.PONTOS_POR_NIVEL - gastos
end

--------------------------------------------------------------------------------
-- REQUISITOS
--------------------------------------------------------------------------------

export type Requisito = { atributo: string, precisa: number, tem: number }

-- O valor base é só o que o jogador investiu: bônus de item não ajuda a cumprir requisito
function Status.base(quem: Instance?, atributo: string): number
	local valor = quem and quem:GetAttribute(atributo .. "Base")
	return if type(valor) == "number" then valor else Status.valor(quem, atributo)
end

-- Tudo o que o item exige, com o que o jogador tem. "ordem" = atributos na ordem do menu
function Status.requisitos(quem: Instance?, item: any, ordem: { string }): { Requisito }
	local lista: { Requisito } = {}
	if not item then
		return lista
	end
	if (item.nivel or 1) > 1 then
		local nivel = quem and quem:GetAttribute("LVL")
		table.insert(lista, { atributo = "LVL", precisa = item.nivel, tem = if type(nivel) == "number" then nivel else 1 })
	end
	for _, atributo in ordem do
		local precisa = item.requer and item.requer[atributo]
		if precisa then
			table.insert(lista, { atributo = atributo, precisa = precisa, tem = Status.base(quem, atributo) })
		end
	end
	return lista
end

function Status.podeUsar(quem: Instance?, item: any, ordem: { string }): boolean
	for _, requisito in Status.requisitos(quem, item, ordem) do
		if requisito.tem < requisito.precisa then
			return false
		end
	end
	return true
end

return Status
