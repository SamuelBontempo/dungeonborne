--!strict
-- Cadencia: de quanto em quanto tempo dá para atacar. O cliente consulta para segurar o clique e o
-- servidor para recusar quem passar do limite; os dois contam do mesmo jeito.

local Cadencia = {}

local GOLPES = 5 -- golpes leves seguidos antes da pausa, contando os do passo e da corrida; o golpe que "fecha" o combo também a pede
local DESCANSO = 0.45 -- segundos sem atacar depois que o último deles termina
local DESCANSO_PESADO = 0.6 -- segundos entre o fim de um pesado (ou contra-golpe) e o começo do próximo
local PAUSA = 0.35 -- ficar este tempo sem atacar zera a contagem

export type Folego = {
	golpes: number,
	fim: number, -- quando o último golpe termina
	pesadoEm: number, -- quando o pesado volta
	antes: { number }?, -- os três valores antes do último golpe
}

function Cadencia.novo(): Folego
	return { golpes = 0, fim = 0, pesadoEm = 0 }
end

-- Golpe que espera a pausa dos pesados. O que empurra e fecha um combo conta como o fim dele
function Cadencia.pesado(golpe: any): boolean
	return golpe.pesado == true or (golpe.repele ~= nil and not golpe.fecha)
end

-- "folga" é o quanto se perdoa pelo atraso da rede
function Cadencia.pode(folego: Folego, pesado: boolean, folga: number): boolean
	local agora = os.clock() + folga
	if folego.golpes >= GOLPES and agora < folego.fim + DESCANSO then
		return false
	end
	return not pesado or agora >= folego.pesadoEm
end

function Cadencia.registrar(folego: Folego, golpe: any)
	local agora = os.clock()
	folego.antes = { folego.golpes, folego.fim, folego.pesadoEm }
	if agora > folego.fim + PAUSA or folego.golpes >= GOLPES then
		folego.golpes = 0
	end
	folego.fim = agora + golpe.duracao
	if Cadencia.pesado(golpe) then
		folego.pesadoEm = folego.fim + DESCANSO_PESADO
	else
		folego.golpes = if golpe.fecha then GOLPES else folego.golpes + 1
	end
end

-- O golpe ficou esperando (pesado carregando, ou o aéreo pela queda): o tempo conta a partir de quando ele sai
function Cadencia.esticar(folego: Folego, resta: number, pesado: boolean)
	folego.fim = os.clock() + resta
	if pesado then
		folego.pesadoEm = folego.fim + DESCANSO_PESADO
	end
end

-- Um golpe recebido interrompeu o combo: a contagem recomeça
function Cadencia.interromper(folego: Folego)
	folego.golpes = 0
	folego.antes = nil
end

-- O golpe foi trocado por outro antes de a lâmina sair: não conta
function Cadencia.desfazer(folego: Folego)
	local antes = folego.antes
	if antes then
		folego.golpes, folego.fim, folego.pesadoEm = antes[1], antes[2], antes[3]
		folego.antes = nil
	end
end

return Cadencia
