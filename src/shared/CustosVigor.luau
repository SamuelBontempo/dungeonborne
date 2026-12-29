--!strict
-- CustosVigor: quanto SP cada ação gasta e como ele volta. O custo de cada golpe fica no próprio
-- golpe (campo "vigor" em Golpes) e o de aguentar um golpe no bloqueio depende do que o jogador
-- segura (campo "bloqueio" em Itens).
-- Regra de souls-like: com qualquer sobra de SP a ação sai, mesmo custando mais do que resta. Zerar é
-- que castiga: o personagem fica ofegante e, por alguns segundos, só consegue andar.

local Itens = require(script.Parent:WaitForChild("Itens")) :: any

local CustosVigor = {}

CustosVigor.MINIMO = 1 -- SP para uma ação poder sair
CustosVigor.ROLAMENTO = 20
CustosVigor.PASSO = 16
CustosVigor.CORRER = 5.5 -- por segundo
CustosVigor.MINIMO_CORRER = 12 -- SP para voltar a correr; abaixo disso a corrida acabaria logo em seguida

CustosVigor.VOLTA = 30 -- SP recuperado por segundo com a barra inicial
CustosVigor.VOLTA_POR_PONTO = 0.15 -- e a mais por ponto de SP máximo além dela: barra grande não pode demorar mais para encher
local BARRA_INICIAL = 100
CustosVigor.VOLTA_BLOQUEANDO = 0.35 -- vezes a recuperação com a guarda erguida
CustosVigor.ESPERA = 0.6 -- segundos entre a última ação e a volta do SP
CustosVigor.OFEGANTE = 4 -- segundos só andando depois que o SP zera
CustosVigor.VOLTA_OFEGANTE = 0.55 -- vezes a recuperação enquanto isso: termina com pouco mais da metade

local BLOQUEIO_COMUM = 1.7 -- SP por ponto de dano com o que não foi feito para bloquear (espada, lança...)

-- SP por segundo de quem tem esta barra
function CustosVigor.volta(maximo: number): number
	return CustosVigor.VOLTA + math.max(maximo - BARRA_INICIAL, 0) * CustosVigor.VOLTA_POR_PONTO
end

-- SP por ponto de dano que o golpe teria sem o bloqueio. O escudo fica na mão esquerda
function CustosVigor.doBloqueio(equipados: { [string]: string }?): number
	local item = equipados and Itens.obter(equipados.MaoEsquerda)
	return item and item.bloqueio or BLOQUEIO_COMUM
end

return CustosVigor
