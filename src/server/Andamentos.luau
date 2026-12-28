--!strict
-- Andamentos: o golpe que cada jogador está dando, visto pelo servidor. O AtaqueHandler registra, o
-- DashHandler cancela (o dash corta o golpe) e o EspadaHandler consulta antes de deixar bloquear.

local Players = game:GetService("Players")

local FOLGA = 0.1 -- segundos que se perdoa pela rede
local ESPERA_CARGA = 0.1 -- carregando não há hora certa para acabar: pergunta de novo

export type Andamento = {
	golpe: any,
	inicio: number,
	atingidos: { [Model]: boolean },
	carregaDesde: number?,
	carga: number, -- 0 a 1
	cancelado: boolean?,
	vigor: number, -- SP que ele gastou, para devolver se for trocado pelo golpe do passo
}

local andamentos: { [Player]: Andamento } = {}

local Andamentos = {}

function Andamentos.de(jogador: Player): Andamento?
	return andamentos[jogador]
end

function Andamentos.iniciar(jogador: Player, golpe: any, vigor: number)
	andamentos[jogador] = { golpe = golpe, inicio = os.clock(), atingidos = {}, carga = 0, vigor = vigor }
end

-- Continua registrado, porque o golpe do passo precisa saber qual ele substituiu, mas não acerta mais
function Andamentos.cancelar(jogador: Player)
	local andamento = andamentos[jogador]
	if andamento then
		andamento.cancelado = true
	end
end

-- Segundos até o golpe soltar o corpo; 0 = livre
function Andamentos.falta(jogador: Player): number
	local andamento = andamentos[jogador]
	if not andamento or andamento.cancelado then
		return 0
	end
	if andamento.carregaDesde and andamento.carga <= 0 then
		return ESPERA_CARGA
	end
	return math.max(andamento.inicio + andamento.golpe.solta - FOLGA - os.clock(), 0)
end

Players.PlayerRemoving:Connect(function(jogador)
	andamentos[jogador] = nil
end)

return Andamentos
