--!strict
-- CustosVigor: quanto SP cada ação gasta e como ele volta. O custo de cada golpe fica no próprio
-- golpe (campo "vigor" em Golpes) e o de aguentar um golpe no bloqueio depende do que o jogador
-- segura (campo "escudo" em Itens).
-- O SP existe só para impedir combo infinito ou longo demais: numa luta normal ele não obriga ninguém a parar
-- (pedido do Samuel). Com qualquer sobra de SP a ação sai, mesmo custando mais do que resta. Zerar é
-- que castiga: o personagem fica ofegante e, por alguns segundos, só consegue andar.

local CustosVigor = {}

CustosVigor.MINIMO = 1 -- SP para uma ação poder sair
CustosVigor.ROLAMENTO = 12
CustosVigor.PASSO = 9
CustosVigor.CORRER = 2 -- por segundo
CustosVigor.MINIMO_CORRER = 8 -- SP para voltar a correr; abaixo disso a corrida acabaria logo em seguida

CustosVigor.VOLTA = 40 -- SP recuperado por segundo com a barra inicial
CustosVigor.VOLTA_POR_PONTO = 0.2 -- e a mais por ponto de SP máximo além dela: barra grande não pode demorar mais para encher
local BARRA_INICIAL = 100
CustosVigor.VOLTA_BLOQUEANDO = 0.35 -- vezes a recuperação com a guarda erguida
CustosVigor.ESPERA = 0.45 -- segundos entre a última ação e a volta do SP
CustosVigor.OFEGANTE = 2.5 -- segundos só andando depois que o SP zera
CustosVigor.VOLTA_OFEGANTE = 0.55 -- vezes a recuperação enquanto isso: termina com pouco mais da metade

local BLOQUEIO_COMUM = 1 -- SP por ponto de dano com o que não foi feito para bloquear (espada, lança...)

-- SP por segundo de quem tem esta barra
function CustosVigor.volta(maximo: number): number
	return CustosVigor.VOLTA + math.max(maximo - BARRA_INICIAL, 0) * CustosVigor.VOLTA_POR_PONTO
end

-- SP por ponto de dano que o golpe teria sem o bloqueio. "item" = o da mão esquerda (Itens)
function CustosVigor.doBloqueio(item: any): number
	return if item and item.escudo then item.escudo.vigor else BLOQUEIO_COMUM
end

-- O mesmo, comparado com bloquear sem escudo: 0.6 = gasta 60%
function CustosVigor.vezesBloqueio(item: any): number
	return CustosVigor.doBloqueio(item) / BLOQUEIO_COMUM
end

return CustosVigor
