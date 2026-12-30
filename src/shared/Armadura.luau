--!strict
-- Armadura: as três classes (leve, média e pesada) e o que cada uma muda na luta, para jogadores e inimigos.
-- Cada peça vale uma parte do conjunto (PARTES), então dá para misturar classes. As porcentagens são as mesmas em
-- todo nível: o que melhora na armadura de nível maior é a vida que ela soma (campo "vida" em Itens).
-- O golpe nunca fica mais lento com o peso: só mudam o vigor, o dash e a velocidade de andar.
-- O peso de um escudo entra na mesma soma: é o campo "efeitos" do item, com estes mesmos nomes.
-- O InventarioService publica o total nos Attributes do Player; um inimigo com armadura recebe os mesmos no Model.

local Qualidade = require(script.Parent:WaitForChild("Qualidade")) :: any

export type Efeitos = { [string]: number }
export type Classe = { nome: string, efeitos: Efeitos }

local Armadura = {}

-- Conjunto completo, somado a 1 onde vale: 0.25 = +25%. "defesa" é a parte do dano que não passa
Armadura.CLASSES = table.freeze({
	Leve = { nome = "Leve", efeitos = { dano = 0.25, defesa = 0.08, volta = 0.1, dash = -0.15 } },
	Media = { nome = "Média", efeitos = { dano = 0.15, defesa = 0.2, velocidade = -0.03 } },
	Pesada = {
		nome = "Pesada",
		efeitos = { dano = 0.05, defesa = 0.36, volta = -0.1, dash = 0.15, distancia = -0.1, velocidade = -0.06, bloqueio = -0.15 },
	},
}) :: { [string]: Classe }

-- Quanto cada espaço vale do conjunto
Armadura.PARTES = table.freeze({ Torso = 0.6, Cabeca = 0.2, Botas = 0.2 }) :: { [string]: number }

-- Na ordem em que o menu mostra
Armadura.EFEITOS = table.freeze({
	{ id = "dano", nome = "Dano causado" },
	{ id = "defesa", nome = "Dano recebido", menos = true }, -- aparece como "-20%"
	{ id = "volta", nome = "Volta do vigor" },
	{ id = "dash", nome = "Vigor gasto no dash", ruim = true }, -- subir é ruim
	{ id = "distancia", nome = "Distância do dash" },
	{ id = "velocidade", nome = "Velocidade" },
	{ id = "bloqueio", nome = "Vigor gasto ao bloquear", ruim = true },
}) :: { { id: string, nome: string, menos: boolean?, ruim: boolean? } }

local PREFIXO = "Armadura_"

-- O que uma peça sozinha dá, pela classe (com a qualidade dela) ou pelos "efeitos" próprios
function Armadura.daPeca(item: any): Efeitos
	local soma: Efeitos = {}
	local classe = item and item.classe and Armadura.CLASSES[item.classe]
	local parte = item and Armadura.PARTES[item.espaco]
	if classe and parte then
		for id, valor in classe.efeitos do
			soma[id] = valor * parte + Qualidade.daArmadura(id, valor, parte, item.qualidade)
		end
	end
	for id, valor in item and item.efeitos or {} do
		soma[id] = (soma[id] or 0) + valor
	end
	return soma
end

-- Grava o total das peças em quem luta. "itens" = lista de itens (Itens.obter); {} tira tudo
function Armadura.publicar(quem: Instance, itens: { any })
	local soma: Efeitos = {}
	for _, item in itens do
		for id, valor in Armadura.daPeca(item) do
			soma[id] = (soma[id] or 0) + valor
		end
	end
	for _, efeito in Armadura.EFEITOS do
		quem:SetAttribute(PREFIXO .. efeito.id, soma[efeito.id])
	end
end

-- Parte que a armadura soma: 0 sem armadura
function Armadura.efeito(quem: Instance?, id: string): number
	local valor = quem and quem:GetAttribute(PREFIXO .. id)
	return if type(valor) == "number" then valor else 0
end

-- O mesmo, pronto para multiplicar: 1 sem armadura
function Armadura.vezes(quem: Instance?, id: string): number
	return 1 + Armadura.efeito(quem, id)
end

return Armadura
