--!strict
-- Magias: lista de todas as magias e as regras de equipá-las nas casas de 1 a 9. O menu, o canto da tela, o servidor e
-- a animação leem daqui. Magia nova = uma entrada em LISTA e um desenho no IconeMagia. Há duas formas: "bola" (voa e
-- explode) e "pilar" (um círculo no chão, de onde o fogo sobe); forma nova precisa também de poses, visual e regra.
-- Tempos em segundos, distâncias em studs.
-- Por enquanto todo jogador tem todas (pedido do Samuel, para testar).

local Players = game:GetService("Players")

local Status = require(script.Parent:WaitForChild("Status")) :: any

export type Magia = {
	id: string, -- não renomear: é o que fica salvo
	nome: string,
	tipo: string,
	forma: "bola" | "pilar",
	descricao: string,
	uso: string,
	dano: number, -- no centro, sem nenhum bônus
	borda: number, -- parte do dano que chega à beira
	raio: number, -- da explosão ou do círculo, com a Inteligência no começo
	raioCresce: number, -- parte do raio que a Inteligência toda acrescenta: na bola pouco, de propósito (pedido do Samuel)
	alcance: number,
	velocidade: number?, -- da bola no ar
	brota: number?, -- pilar: do toque no chão até o fogo sair do círculo, com quem lança preso ali
	queima: number?, -- pilar: por quanto tempo ele ainda pega quem entrar
	pesado: boolean?, -- quebra a defesa, como um golpe pesado
	mana: number,
	recarga: number,
	formar: number, -- até a magia estar pronta na mão: antes disso ela não sai
	tranco: number, -- quem levou fica este tempo sem atacar
	repele: number, -- studs/s com que quem levou é jogado para longe
	escala: { [string]: string }, -- nota por atributo, como nas armas (Status.NOTAS)
}
export type Equipadas = { [string]: string } -- "1" a "9" -> id

local Magias = {}

Magias.CASAS = 9
Magias.ATRIBUTO = "Magias" -- no Player, em JSON: o que está em cada casa
Magias.SOLTA = 0.16 -- entre soltar o botão e a magia sair da mão
Magias.LIVRE = 0.44 -- entre soltar o botão e o corpo poder fazer outra coisa, na bola
local LEVANTA = 0.34 -- no pilar, entre ele sair e quem lançou estar livre

Magias.LISTA = {
	{
		id = "BolaDeFogo", nome = "Bola de Fogo", tipo = "Magia de fogo", forma = "bola",
		descricao = "Fogo recolhido na palma da mão e arremessado. Quanto mais Inteligência, mais forte e um pouco maior a explosão.",
		uso = "Segure para mirar, solte para lançar",
		dano = 22, borda = 0.5, raio = 8.5, raioCresce = 0.2, alcance = 60, velocidade = 80, mana = 15, recarga = 4, formar = 0.45,
		tranco = 0.6, repele = 16, escala = { INT = "A" },
	},
	{
		id = "PilarDeFogo", nome = "Pilar de Fogo", tipo = "Magia de fogo", forma = "pilar",
		descricao = "Um círculo arcano se abre no chão e dele sobe um pilar de fogo, que quebra a defesa. Levar um golpe antes disso apaga o círculo.",
		uso = "Segure para mirar o chão, solte para conjurar",
		dano = 36, borda = 0.7, raio = 5.5, raioCresce = 0.35, alcance = 50, mana = 28, recarga = 10, formar = 0.55,
		brota = 1.1, queima = 0.8, pesado = true, tranco = 0.8, repele = 14, escala = { INT = "A" },
	},
} :: { Magia }

local porId: { [string]: Magia } = {}
for _, magia in Magias.LISTA do
	porId[magia.id] = magia
end

function Magias.obter(id: any): Magia?
	return if type(id) == "string" then porId[id] else nil
end

-- O dano no centro da explosão, com os atributos e a armadura de quem lança
function Magias.dano(quem: Instance?, magia: Magia): number
	return magia.dano * Status.dano(quem, { escala = magia.escala }, false)
end

-- Os atributos de um personagem estão no Player dele; os de um inimigo, no próprio Model
function Magias.dono(personagem: Model): Instance
	return Players:GetPlayerFromCharacter(personagem) or personagem
end

-- Entre soltar o botão e o corpo poder fazer outra coisa
function Magias.livre(magia: Magia): number
	return if magia.brota then Magias.SOLTA + magia.brota + LEVANTA else Magias.LIVRE
end

-- De 0 (Inteligência inicial) a 1 (no máximo): o peso da magia. Aumenta um pouco o raio e muda o visual inteiro (Fogo)
function Magias.poder(quem: Instance?): number
	return math.clamp((Status.valor(quem, "INT") - Status.BASE) / (Status.MAXIMO - Status.BASE), 0, 1)
end

function Magias.raio(quem: Instance?, magia: Magia): number
	return magia.raio * (1 + magia.raioCresce * Magias.poder(quem))
end

-- Parte do dano que chega a quem está a esta distância do centro; 0 = fora da explosão. "raio" = o de quem lançou
function Magias.parte(magia: Magia, distancia: number, raio: number): number
	if distancia > raio then
		return 0
	end
	local perto = raio * 0.25 -- até aqui é acerto em cheio
	return 1 - (1 - magia.borda) * math.clamp((distancia - perto) / (raio - perto), 0, 1)
end

-- Venha o que vier, só ids que existem, em casas de verdade e sem repetir
function Magias.sanear(pedido: any): Equipadas
	local limpas: Equipadas = {}
	local usadas: { [string]: boolean } = {}
	if type(pedido) == "table" then
		for casa = 1, Magias.CASAS do
			local id = pedido[tostring(casa)]
			if type(id) == "string" and porId[id] and not usadas[id] then
				usadas[id] = true
				limpas[tostring(casa)] = id
			end
		end
	end
	return limpas
end

function Magias.casaDe(equipadas: Equipadas, id: string): number?
	for casa, dela in equipadas do
		if dela == id then
			return tonumber(casa)
		end
	end
	return nil
end

-- Põe a magia na casa (nil esvazia). A mesma magia não fica em duas: ela muda de lugar, e a que estava ali troca com ela
function Magias.equipar(equipadas: Equipadas, casa: any, id: any): Equipadas?
	if type(casa) ~= "number" or casa % 1 ~= 0 or casa < 1 or casa > Magias.CASAS or (id ~= nil and not Magias.obter(id)) then
		return nil
	end
	local novas = table.clone(equipadas)
	local chave = tostring(casa)
	local antes = if id then Magias.casaDe(novas, id) else nil
	if antes then
		novas[tostring(antes)] = novas[chave]
	end
	novas[chave] = id
	return novas
end

return Magias
