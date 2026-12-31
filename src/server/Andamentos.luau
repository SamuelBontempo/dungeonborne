--!strict
-- Andamentos: o golpe que cada um, jogador ou inimigo, está dando, visto pelo servidor. O AtaqueHandler registra, o
-- Combate interrompe quando ele apanha, o DashHandler cancela (o dash corta o golpe) e o EspadaHandler consulta antes de deixar bloquear.

local Players = game:GetService("Players")

local Lutador = require(script.Parent:WaitForChild("Lutador"))

type Quem = Lutador.Quem -- jogador ou inimigo

local FOLGA = 0.1 -- segundos que se perdoa pela rede
local JUNTOS, FOLGA_JUNTOS = 0.12, 0.06 -- o mesmo limite do Dash, mais a variação da rede
local ESPERA_CARGA = 0.1 -- carregando não há hora certa para acabar: pergunta de novo

export type Andamento = {
	golpe: any,
	inicio: number,
	atingidos: { [Model]: boolean },
	carregaDesde: number?,
	carga: number, -- 0 a 1
	cancelado: boolean?,
	interrompidoEm: number?, -- quando um golpe recebido o cortou
	desfeito: boolean?, -- mal tinha começado: não conta no fôlego
	vigor: number, -- SP que ele gastou, para devolver se for trocado pelo golpe do passo
}

-- Quem levou um golpe: até quando não ataca e até quando não bloqueia
type Tranco = { ate: number, defesaAte: number, seguidos: number }

local DEFESA = 0.25 -- segundos até poder bloquear ou esquivar, do segundo golpe seguido em diante
local SEGUIDO = 0.1 -- apanhar até este tempo depois do tranco ainda é a mesma sequência

local andamentos: { [Quem]: Andamento } = {}
local trancos: { [Quem]: Tranco } = {}

local Andamentos = {}

function Andamentos.de(jogador: Quem): Andamento?
	return andamentos[jogador]
end

function Andamentos.iniciar(jogador: Quem, golpe: any, vigor: number)
	andamentos[jogador] = { golpe = golpe, inicio = os.clock(), atingidos = {}, carga = 0, vigor = vigor }
end

-- Continua registrado, porque o golpe do passo precisa saber qual ele substituiu, mas não acerta mais.
-- Devolve o SP a restituir: o Q junto do clique troca o golpe que mal começou (JUNTOS, no Dash)
function Andamentos.cancelar(jogador: Quem): number
	local andamento = andamentos[jogador]
	if not andamento or andamento.cancelado then
		return 0
	end
	andamento.cancelado = true
	local golpe = andamento.golpe
	if golpe.dePasso or golpe.pesado or golpe.repele or (golpe.punho and not golpe.semArma) or golpe.arco or next(andamento.atingidos) ~= nil
		or os.clock() - andamento.inicio > math.min(JUNTOS, golpe.impacto[1]) + FOLGA_JUNTOS then
		return 0
	end
	andamento.desfeito = true
	local vigor = andamento.vigor
	andamento.vigor = 0
	return vigor
end

-- Levou um golpe: o ataque dele acaba aqui e o próximo só sai depois de "tempo". O primeiro golpe de uma
-- sequência também segura a defesa até o fim, por isso o segundo entra; dali em diante dá para escapar.
-- Devolve em quantos segundos a defesa volta
function Andamentos.interromper(jogador: Quem, tempo: number): number
	local agora = os.clock()
	local andamento, antes = andamentos[jogador], trancos[jogador]
	if andamento and not andamento.cancelado then
		andamento.cancelado = true
		andamento.interrompidoEm = agora
	end
	local seguidos = if antes and agora < antes.ate + SEGUIDO then antes.seguidos + 1 else 1
	local defesa = if seguidos > 1 then math.min(DEFESA, tempo) else tempo
	trancos[jogador] = { ate = agora + tempo, defesaAte = agora + defesa, seguidos = seguidos }
	return defesa
end

-- Ainda no tranco de um golpe recebido: não ataca
function Andamentos.trancado(jogador: Quem): boolean
	local tranco = trancos[jogador]
	return tranco ~= nil and os.clock() < tranco.ate - FOLGA
end

-- Segundos até poder bloquear: o golpe solta o corpo ou o tranco passa
function Andamentos.ateDefender(jogador: Quem): number
	local tranco = trancos[jogador]
	return math.max(Andamentos.falta(jogador), if tranco then tranco.defesaAte - FOLGA - os.clock() else 0)
end

-- Segundos até o golpe soltar o corpo; 0 = livre
function Andamentos.falta(jogador: Quem): number
	local andamento = andamentos[jogador]
	if not andamento or andamento.cancelado then
		return 0
	end
	if andamento.carregaDesde and andamento.carga <= 0 then
		return ESPERA_CARGA
	end
	return math.max(andamento.inicio + andamento.golpe.solta - FOLGA - os.clock(), 0)
end

-- O contra-golpe ainda está atrás do escudo: bloqueia como a defesa erguida
function Andamentos.protegido(jogador: Quem): boolean
	local andamento = andamentos[jogador]
	local ate = andamento and not andamento.cancelado and andamento.golpe.guarda
	return ate ~= nil and ate ~= false and os.clock() - (andamento :: Andamento).inicio < ate
end

function Andamentos.esquecer(jogador: Quem)
	andamentos[jogador] = nil
	trancos[jogador] = nil
end

Players.PlayerRemoving:Connect(Andamentos.esquecer)

-- Corpo novo, nada pendente: quem morre segurando um pesado nunca avisa que soltou, e o servidor continuaria
-- achando que ele carrega (sem recuperar SP nem conseguir bloquear)
local function acompanhar(jogador: Player)
	jogador.CharacterAdded:Connect(function()
		Andamentos.esquecer(jogador)
	end)
end
Players.PlayerAdded:Connect(acompanhar)
for _, jogador in Players:GetPlayers() do
	acompanhar(jogador)
end

return Andamentos
