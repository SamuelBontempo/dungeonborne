--!strict
-- Roteiro: onde cada morador está em cada instante. É só conta: o mesmo horário dá sempre o mesmo lugar, então todos
-- os jogadores veem a mesma cena sem o servidor mandar nada, e ninguém se perde nem fica preso num canto.
-- Todo roteiro fecha a volta em CICLO segundos (ou num divisor dele): as paradas esticam ou encolhem para caber.

export type Etapa = {
	vai: { { number } }?, -- pontos { x, z } por onde anda
	vel: number?,
	com: string?, -- gesto por baixo enquanto anda este pedaço: o que ele leva só nesta viagem
	fica: number?, -- segundos parado (antes do ajuste)
	faz: string?, -- gesto enquanto está parado (ver Gestos)
	olha: { number }?, -- ponto { x, z } para onde vira parado
	pega: string?, larga: string?, -- parado: item que tira do lugar ou deixa num lugar (o mesmo item, sempre à vista)
	onde: { number }?, -- lugar em que ele larga: { x, y, z, graus }
}
export type Carga = { nome: string, de: CFrame?, para: CFrame? } -- "de" vazio: já vem no colo; "para" vazio: fica no colo
type Trecho = {
	de: number, dura: number,
	pontos: { Vector3 }?, marcos: { number }, comprimento: number, vel: number,
	carga: Carga?, lugares: { [string]: CFrame }, -- o que tem nas mãos e onde estão os outros itens
	lugar: Vector3, faz: string?, com: string?, comDepois: string?, chega: number, olha: number, sai: number, -- ângulos
}
export type Rota = { trechos: { Trecho }, volta: number }
export type Instante = {
	lugar: Vector3, angulo: number, -- radianos em volta de Y; 0 = olhando para -Z
	vel: number, cruzeiro: number, passo: number, -- studs por segundo, a velocidade cheia do trecho (0 parado) e studs andados
	com: string?, dura: number, -- gesto da viagem (parado: da que acabou e, da metade em diante, da próxima) e duração
	faz: string?, tempo: number, peso: number, -- gesto, há quanto tempo e quanto dele aparece
	carga: Carga?, lugares: { [string]: CFrame },
}

local Roteiro = {}

Roteiro.CICLO = 240

local ARRANQUE = 0.5 -- segundos para pegar velocidade e para parar
local CURVA = 1.3 -- studs antes e depois da esquina em que ele já está virando
local GIRO = 0.7 -- segundos para virar parado
local ENTRA = 0.85 -- segundos para o gesto aparecer e sumir

local function suave(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

local function anguloDe(direcao: Vector3): number
	return math.atan2(-direcao.X, -direcao.Z)
end

local function virar(a: number, b: number, t: number): number
	return a + ((b - a + math.pi) % (math.pi * 2) - math.pi) * t
end

local function ponto(trecho: Trecho, s: number): Vector3
	local pontos, marcos = trecho.pontos :: { Vector3 }, trecho.marcos
	for i = 2, #pontos do
		if s <= marcos[i] or i == #pontos then
			return pontos[i - 1]:Lerp(pontos[i], math.clamp((s - marcos[i - 1]) / (marcos[i] - marcos[i - 1]), 0, 1))
		end
	end
	return pontos[1]
end

-- Direção em que o corpo anda na altura "s" do caminho
local function rumo(trecho: Trecho, s: number): number
	local folga = math.max(math.min(CURVA, s, trecho.comprimento - s), 0.1)
	return anguloDe(ponto(trecho, math.min(s + folga, trecho.comprimento)) - ponto(trecho, math.max(s - folga, 0)))
end

function Roteiro.novo(comeco: { number }, etapas: { Etapa }, volta: number?): Rota
	local total = volta or Roteiro.CICLO
	assert(Roteiro.CICLO % total == 0, "a volta precisa caber certinha no CICLO")
	local trechos: { Trecho } = {}
	local lugar = Vector3.new(comeco[1], 0, comeco[2])
	local andando, parado = 0, 0
	for _, etapa in etapas do
		local trecho: Trecho = {
			de = 0, dura = etapa.fica or 0, pontos = nil, marcos = {}, comprimento = 0, vel = etapa.vel or 5,
			lugar = lugar, faz = etapa.faz, com = etapa.com, chega = 0, olha = 0, sai = 0,
			carga = nil, lugares = {},
		}
		if etapa.vai then
			local pontos, marcos = { lugar }, { 0 }
			for _, p in etapa.vai do
				local novo = Vector3.new(p[1], 0, p[2])
				table.insert(marcos, marcos[#marcos] + (novo - pontos[#pontos]).Magnitude)
				table.insert(pontos, novo)
			end
			lugar = pontos[#pontos]
			trecho.pontos, trecho.marcos, trecho.comprimento = pontos, marcos, marcos[#marcos]
			trecho.dura = trecho.comprimento / trecho.vel + ARRANQUE
			andando += trecho.dura
		else
			parado += trecho.dura
		end
		table.insert(trechos, trecho)
	end
	local fim = lugar - Vector3.new(comeco[1], 0, comeco[2])
	assert(fim.Magnitude < 0.01, "o roteiro precisa terminar onde começa")
	assert(total - andando > parado * 0.3 and parado > 0, "não sobra tempo para as paradas")

	-- Onde está cada coisa que ele muda de lugar. A primeira volta só serve para saber como a segunda começa
	local lugares: { [string]: CFrame } = {}
	for _ = 1, 2 do
		local nasMaos: string? = nil
		for i, trecho in trechos do
			local etapa = etapas[i]
			if etapa.pega then
				nasMaos = etapa.pega
				trecho.carga = { nome = etapa.pega, de = lugares[etapa.pega], para = nil }
				lugares[etapa.pega] = nil
			elseif etapa.larga then
				local o = etapa.onde :: { number }
				local lugar = CFrame.new(o[1], o[2], o[3]) * CFrame.Angles(0, math.rad(o[4]), 0)
				trecho.carga = { nome = etapa.larga, de = nil, para = lugar }
				lugares[etapa.larga] = lugar
				nasMaos = nil
			else
				trecho.carga = if nasMaos then { nome = nasMaos, de = nil, para = nil } else nil
			end
			trecho.lugares = table.clone(lugares)
		end
	end

	local quando = 0
	for i, trecho in trechos do
		if not trecho.pontos then
			trecho.dura *= (total - andando) / parado
			local antes, depois = trechos[(i - 2) % #trechos + 1], trechos[i % #trechos + 1]
			trecho.com, trecho.comDepois = antes.com, depois.com
			local alvo = etapas[i].olha
			local chega = if antes.pontos then rumo(antes, antes.comprimento) else nil
			trecho.olha = if alvo then anguloDe(Vector3.new(alvo[1], 0, alvo[2]) - trecho.lugar) else chega or 0
			trecho.chega = chega or trecho.olha
			trecho.sai = if depois.pontos then rumo(depois, 0) else trecho.olha
		end
		trecho.de = quando
		quando += trecho.dura
	end
	return { trechos = trechos, volta = total }
end

function Roteiro.em(rota: Rota, tempo: number): Instante
	local t = tempo % rota.volta
	local trecho = rota.trechos[#rota.trechos]
	for _, este in rota.trechos do
		if t < este.de + este.dura then
			trecho = este
			break
		end
	end
	t -= trecho.de
	if trecho.pontos then
		local vel, falta = trecho.vel, trecho.dura - t
		local s, agora = 0, vel
		if t < ARRANQUE then
			s, agora = vel * t * t / (2 * ARRANQUE), vel * t / ARRANQUE
		elseif falta < ARRANQUE then
			s, agora = trecho.comprimento - vel * falta * falta / (2 * ARRANQUE), vel * falta / ARRANQUE
		else
			s = vel * (t - ARRANQUE / 2)
		end
		-- A média de um ponto atrás e um à frente arredonda as esquinas
		local folga = math.min(CURVA, s, trecho.comprimento - s)
		return {
			lugar = ponto(trecho, s - folga):Lerp(ponto(trecho, s + folga), 0.5), angulo = rumo(trecho, s),
			vel = agora, cruzeiro = vel, passo = s, com = trecho.com, dura = trecho.dura, faz = nil, tempo = 0, peso = 0,
			carga = trecho.carga, lugares = trecho.lugares,
		}
	end
	local vira = trecho.chega ~= trecho.olha
	local devolve = trecho.sai ~= trecho.olha
	local angulo, vel, passo = trecho.olha, 0, 0
	-- Virando no lugar ele dá uns passinhos
	local function girar(de: number, para: number, k: number)
		angulo = virar(de, para, suave(k))
		local quanto = math.abs(virar(0, para - de, 1))
		vel = math.min(quanto, 1.6) * 1.4 * math.sin(math.pi * math.clamp(k, 0, 1))
		passo = quanto * 1.1 * suave(k)
	end
	if vira and t < GIRO then
		girar(trecho.chega, trecho.olha, t / GIRO)
	elseif devolve and trecho.dura - t < GIRO then
		girar(trecho.olha, trecho.sai, 1 - (trecho.dura - t) / GIRO)
	end
	-- Quem nunca sai do lugar faz o gesto o tempo todo, sem emenda na virada do ciclo
	local peso = 1
	if #rota.trechos > 1 then
		local comeca, acaba = if vira then GIRO * 0.6 else 0, trecho.dura - (if devolve then GIRO * 0.6 else 0)
		peso = suave((t - comeca) / ENTRA) * suave((acaba - t) / ENTRA)
	end
	return {
		lugar = trecho.lugar, angulo = angulo, vel = vel, cruzeiro = 0, passo = passo,
		com = if t < trecho.dura / 2 then trecho.com else trecho.comDepois, dura = trecho.dura,
		faz = trecho.faz, tempo = if #rota.trechos > 1 then t else tempo, peso = peso,
		carga = trecho.carga, lugares = trecho.lugares,
	}
end

return Roteiro
