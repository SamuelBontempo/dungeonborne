--!strict
-- CustosVigor: quanto SP cada ação gasta e como ele volta. O custo de cada golpe fica no próprio
-- golpe (campo "vigor" em Golpes) e o de aguentar um golpe no bloqueio depende do que o jogador
-- segura (campo "bloqueio" em Itens).
-- Regra de souls-like: com qualquer sobra de SP a ação sai, mesmo custando mais do que resta. Zerar é
-- que castiga: a recuperação demora mais para começar.

local Itens = require(script.Parent:WaitForChild("Itens")) :: any

local CustosVigor = {}

CustosVigor.MINIMO = 1 -- SP para uma ação poder sair
CustosVigor.ROLAMENTO = 20
CustosVigor.PASSO = 15
CustosVigor.CORRER = 6 -- por segundo
CustosVigor.MINIMO_CORRER = 15 -- SP para voltar a correr; abaixo disso a corrida acabaria logo em seguida

CustosVigor.VOLTA = 32 -- SP recuperado por segundo
CustosVigor.VOLTA_BLOQUEANDO = 0.35 -- vezes a recuperação com a guarda erguida
CustosVigor.ESPERA = 0.6 -- segundos entre a última ação e a volta do SP
CustosVigor.ESPERA_VAZIO = 1.2 -- a mesma espera, quando o SP zerou

local BLOQUEIO_COMUM = 1.6 -- SP por ponto de dano com o que não foi feito para bloquear (espada, lança...)

-- SP por ponto de dano que o golpe teria sem o bloqueio. O escudo fica na mão esquerda
function CustosVigor.doBloqueio(equipados: { [string]: string }?): number
	local item = equipados and Itens.obter(equipados.MaoEsquerda)
	return item and item.bloqueio or BLOQUEIO_COMUM
end

return CustosVigor
