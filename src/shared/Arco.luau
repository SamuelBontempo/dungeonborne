--!strict
-- Arco: as regras do tiro com arco, iguais no cliente (que anima e mira) e no servidor (que confere). O arco é a arma de
-- duas mãos: segurar o botão do pesado mira, o do leve solta a flecha, e sem mirar o leve é o combo corpo a corpo, fraco
-- de propósito (Golpes Arco1 a Arco4). Arco novo = item com o campo "arco" em Itens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local Status = require(ReplicatedStorage:WaitForChild("Status")) :: any

local Arco = {}

Arco.ATRIBUTO = "Mirando" -- do personagem, posto pelo servidor

Arco.DANO = 14 -- da flecha, antes da arma e dos atributos: quase o dobro do primeiro corte da espada
Arco.VIGOR = 13 -- SP por flecha: atirar sem parar gasta mais do que volta
Arco.TRANCO = 0.3 -- segundos sem atacar para quem levou: interrompe, mas não prende até a próxima
Arco.PARADA = 6 -- studs/s: o máximo que se anda mirando

-- Segundos de cada parte do tiro. Com a flecha já na mão, o primeiro pula a BUSCA
Arco.BUSCA = 0.42 -- a mão vai à aljava
Arco.ENCAIXA = 0.21 -- a flecha chega à corda
Arco.PUXA = 0.34 -- a corda vem até o rosto
Arco.SOLTA = 0.13 -- a mão abre, antes de buscar outra
Arco.PRONTA = Arco.BUSCA + Arco.ENCAIXA + Arco.PUXA
Arco.ENTRE = Arco.SOLTA + Arco.PRONTA -- de uma flecha à outra: 1,1 s (pedido do Samuel)

Arco.VELOCIDADE = 150 -- studs/s
Arco.QUEDA = 28 -- studs/s²: bem menos que a do mundo, para o arco dela ser leve
Arco.VOO = 1.15 -- segundos até ela sumir: uns 170 studs

-- O item na mão, se ele for um arco
function Arco.naMao(personagem: Instance?): any
	local item = Itens.naMao(personagem, "Arma")
	return if item and item.arco then item else nil
end

-- Velocidade com que ela sai de "de" para passar exatamente por "para"
function Arco.partida(de: Vector3, para: Vector3): Vector3
	local ate = para - de
	local tempo = math.max(ate.Magnitude, 1) / Arco.VELOCIDADE
	return ate.Unit * Arco.VELOCIDADE + Vector3.yAxis * (Arco.QUEDA * tempo / 2)
end

-- Onde ela está "t" segundos depois
function Arco.lugar(origem: Vector3, partida: Vector3, t: number): Vector3
	return origem + partida * t - Vector3.yAxis * (Arco.QUEDA * t * t / 2)
end

-- Uma casa decimal, como nos golpes
function Arco.dano(quem: Instance?, item: any): number
	return math.round(Arco.DANO * Status.dano(quem, item) * 10) / 10
end

return Arco
