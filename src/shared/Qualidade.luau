--!strict
-- Qualidade: o que torna cada equipamento único. Todo item de equipar nasce com uma qualidade de 0 a 100 (%), que
-- não muda mais: dois elmos iguais têm o mesmo nível e exigem o mesmo, mas o de qualidade maior dá números melhores.
-- Não confundir com a raridade, que é do item no catálogo (Itens).
-- Os números do catálogo são os da qualidade NEUTRA; daí ela puxa para cima ou para baixo até o que está em FORCA.
-- O peso (velocidade, dash, volta do vigor) é da classe da armadura e do tipo do escudo: não muda.

export type Grau = { minimo: number, chance: number, nome: string, cor: Color3 }

local Qualidade = {}

Qualidade.NEUTRA = 50

-- Do melhor ao pior. "chance" = quantos em cada 100 sorteios caem no grau; dentro dele, qualquer valor sai igual
Qualidade.GRAUS = table.freeze({
	{ minimo = 100, chance = 0.5, nome = "Obra-prima", cor = Color3.fromHex("FFE08A") },
	{ minimo = 90, chance = 4.5, nome = "Excelente", cor = Color3.fromHex("E0A94A") },
	{ minimo = 80, chance = 10, nome = "Ótimo", cor = Color3.fromHex("8FCB6B") },
	{ minimo = 65, chance = 20, nome = "Bom", cor = Color3.fromHex("A9BE8C") },
	{ minimo = 40, chance = 35, nome = "Regular", cor = Color3.fromHex("B9B09C") },
	{ minimo = 20, chance = 20, nome = "Ruim", cor = Color3.fromHex("A08268") },
	{ minimo = 0, chance = 10, nome = "Péssimo", cor = Color3.fromHex("86685C") },
}) :: { Grau }

-- Quanto um item de 100% ganha sobre o neutro; o de 0% perde o mesmo tanto
local FORCA = {
	dano = 0.06, -- da arma, e do escudo quando ele é a arma
	vida = 0.3, -- da armadura
	bonus = 0.3, -- atributos que o item soma
	passa = 0.1, -- parte do dano que atravessa o bloqueio do escudo
	vigor = 0.08, -- vigor gasto ao segurar um golpe com o escudo
}
-- Conjunto completo de armadura. Vale igual para as três classes, para a qualidade não desequilibrar uma contra a outra
local CONJUNTO = { dano = 0.02, defesa = 0.04 }

function Qualidade.sortear(): number
	local total = 0
	for _, grau in Qualidade.GRAUS do
		total += grau.chance
	end
	local sorte = math.random() * total
	local maximo = 100
	for _, grau in Qualidade.GRAUS do
		sorte -= grau.chance
		if sorte < 0 then
			return math.random(grau.minimo, maximo)
		end
		maximo = grau.minimo - 1
	end
	return Qualidade.NEUTRA
end

function Qualidade.valida(valor: any): boolean
	return type(valor) == "number" and valor % 1 == 0 and valor >= 0 and valor <= 100
end

function Qualidade.grau(valor: number): Grau
	for _, grau in Qualidade.GRAUS do
		if valor >= grau.minimo then
			return grau
		end
	end
	return Qualidade.GRAUS[#Qualidade.GRAUS]
end

-- -1 em 0%, 0 na neutra e 1 em 100%
local function desvio(valor: number): number
	return (valor - Qualidade.NEUTRA) / Qualidade.NEUTRA
end

-- Cópia do item do catálogo com os números desta qualidade
function Qualidade.aplicar(item: any, valor: number): any
	local d = desvio(valor)
	local novo = table.clone(item)
	novo.qualidade = valor
	if item.dano then
		novo.dano = item.dano * (1 + FORCA.dano * d)
	end
	if item.vida then
		novo.vida = item.vida * (1 + FORCA.vida * d)
	end
	if item.bonus then
		novo.bonus = {}
		for atributo, soma in item.bonus do
			novo.bonus[atributo] = if soma > 0 then math.round(soma * (1 + FORCA.bonus * d)) else soma
		end
	end
	local escudo = item.escudo
	if escudo then
		novo.escudo = table.clone(escudo)
		novo.escudo.dano = escudo.dano * (1 + FORCA.dano * d)
		novo.escudo.segura = 1 - (1 - escudo.segura) * (1 - FORCA.passa * d)
		novo.escudo.vigor = escudo.vigor * (1 - FORCA.vigor * d)
	end
	return novo
end

-- Quanto a qualidade soma ao efeito "id" de uma peça de armadura. "cheio" = o efeito no conjunto completo da classe e
-- "parte" = quanto a peça vale dele (Armadura)
function Qualidade.daArmadura(id: string, cheio: number, parte: number, valor: number?): number
	if not valor then
		return 0
	elseif id == "dano" then
		return (1 + cheio) * CONJUNTO.dano * parte * desvio(valor)
	elseif id == "defesa" then
		return (1 - cheio) * CONJUNTO.defesa * parte * desvio(valor)
	end
	return 0
end

return Qualidade
