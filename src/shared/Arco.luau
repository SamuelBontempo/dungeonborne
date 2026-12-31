--!strict
-- Arco: as regras do tiro com arco, iguais no cliente (que anima e mira) e no servidor (que confere). O arco é a arma de
-- duas mãos: segurar o botão do pesado mira; com ele preso, um clique do leve solta a flecha e segurar o leve carrega o tiro
-- forte, parado, que quebra a defesa; sem mirar o leve é o combo corpo a corpo, fraco
-- de propósito (Golpes Arco1 a Arco4). Arco novo = item com o campo "arco" em Itens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local Status = require(ReplicatedStorage:WaitForChild("Status")) :: any

local Arco = {}

Arco.ATRIBUTO, Arco.ATRIBUTO_CARGA = "Mirando", "ArcoCarga" -- do personagem, postos pelo servidor

Arco.DANO = 14 -- da flecha, antes da arma e dos atributos: quase o dobro do primeiro corte da espada
Arco.VIGOR = 24 -- SP por flecha
Arco.FOLEGO = 1.1 -- segundos sem o SP voltar depois de cada uma: com a espera comum o intervalo entre elas pagava o tiro
Arco.TRANCO = 0.3 -- segundos sem atacar para quem levou: interrompe, mas não prende até a próxima
Arco.PARADA = 6 -- studs/s: o máximo que se anda mirando, entre um tiro e outro

-- Segundos de cada parte do tiro. Com a flecha já na mão, o primeiro pula a BUSCA
Arco.BUSCA = 0.48 -- a mão vai à aljava
Arco.ENCAIXA = 0.24 -- a flecha chega à corda
Arco.PUXA = 0.38 -- a corda vem até o rosto
Arco.SOLTA = 0.15 -- a mão abre, antes de buscar outra
Arco.PRONTA = Arco.BUSCA + Arco.ENCAIXA + Arco.PUXA
Arco.ENTRE = Arco.SOLTA + Arco.PRONTA -- de uma flecha à outra: 1,25 s (pedido do Samuel)
Arco.PRESO = 0.45 -- segundos com os pés presos depois da flecha; antes dela, desde que o botão desce (pedido do Samuel)

-- Tiro carregado: com a corda no rosto, segurar o botão puxa mais um pouco. Quebra a defesa.
-- Contando a flecha seguinte, dá o mesmo dano por segundo que os tiros comuns: o ganho é a defesa aberta
Arco.SEGURA = 0.18 -- segundos com o botão preso para deixar de ser um clique
Arco.CARGA = 0.9 -- segundos até a força toda; soltar antes disso é um tiro comum
Arco.CARGA_DANO = 1.9 -- vezes o dano da flecha
Arco.CARGA_VIGOR = 38
Arco.CARGA_TRANCO = 0.6
Arco.CARGA_VELOCIDADE = 190

Arco.VELOCIDADE = 150 -- studs/s
Arco.QUEDA = 28 -- studs/s²: bem menos que a do mundo, para o arco dela ser leve
Arco.VOO = 1.15 -- segundos até ela sumir: uns 170 studs

-- O item na mão, se ele for um arco
function Arco.naMao(personagem: Instance?): any
	local item = Itens.naMao(personagem, "Arma")
	return if item and item.arco then item else nil
end

-- Velocidade com que ela sai de "de" para passar exatamente por "para"
function Arco.partida(de: Vector3, para: Vector3, forte: boolean?): Vector3
	local ate = para - de
	local rapidez = if forte then Arco.CARGA_VELOCIDADE else Arco.VELOCIDADE
	local tempo = math.max(ate.Magnitude, 1) / rapidez
	return ate.Unit * rapidez + Vector3.yAxis * (Arco.QUEDA * tempo / 2)
end

-- Onde ela está "t" segundos depois
function Arco.lugar(origem: Vector3, partida: Vector3, t: number): Vector3
	return origem + partida * t - Vector3.yAxis * (Arco.QUEDA * t * t / 2)
end

-- Uma casa decimal, como nos golpes
function Arco.dano(quem: Instance?, item: any, forte: boolean?): number
	return math.round(Arco.DANO * (if forte then Arco.CARGA_DANO else 1) * Status.dano(quem, item) * 10) / 10
end

return Arco
