--!strict
-- Ataques: as regras dos golpes de espada e dos socos, para jogadores e inimigos (Lutador). Confere se o golpe era
-- possível, dá o dano (Combate) e avisa todos. Quem pede: o AtaqueHandler pelos jogadores e o Inimigo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Andamentos = require(script.Parent:WaitForChild("Andamentos")) :: any
local Combate = require(script.Parent:WaitForChild("Combate")) :: any
local Lutador = require(script.Parent:WaitForChild("Lutador"))
local Recompensas = require(script.Parent:WaitForChild("Recompensas")) :: any
local VidaService = require(script.Parent:WaitForChild("VidaService")) :: any
local VigorService = require(script.Parent:WaitForChild("VigorService")) :: any
local Arco = require(ReplicatedStorage:WaitForChild("Arco")) :: any
local Cadencia = require(ReplicatedStorage:WaitForChild("Cadencia")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local Status = require(ReplicatedStorage:WaitForChild("Status")) :: any
local Golpes = require(ReplicatedStorage:WaitForChild("Golpes")) :: any

local ALCANCE = 5.2 -- do centro do corpo à ponta da espada
local ALCANCE_FOICE = 6.4
local ALCANCE_PUNHO = 3.4 -- e ao punho esticado
local FOLGA = 5 -- studs a mais, pelo atraso da rede com os dois em movimento
local RECUO_ABERTURA = 3 -- studs: o cone do acerto nasce atrás do corpo, pelo mesmo atraso
local DEFASAGEM = 0.3 -- segundos: num golpe com impulso, a posição que o servidor vê está atrasada
local FOLGA_CADENCIA = 0.15 -- segundos que a pausa entre golpes perdoa pela rede
local TROCA = 0.3 -- segundos: quem acertou antes de saber que tinha apanhado ainda acerta, os dois se cortam
local ATRASO = 0.4 -- segundos a mais para o aviso do acerto chegar

local evento = Instance.new("RemoteEvent")
evento.Name = "AtaqueEvent"
evento.Parent = ReplicatedStorage

type Quem = Lutador.Quem

local Ataques = {}

local folegos: { [Quem]: any } = {}

local function avisarOutros(jogador: Quem, ...: any)
	for _, outro in Players:GetPlayers() do
		if outro ~= jogador then
			evento:FireClient(outro, ...)
		end
	end
end

-- Componente de uma direção: número de -1 a 1
local function componente(valor: any): number?
	return if type(valor) == "number" and valor >= -1.01 and valor <= 1.01 then valor else nil
end

-- Devolve se o golpe saiu
function Ataques.comecar(jogador: Quem, personagem: Model, id: any, frente: any, lado: any): boolean
	local golpe = if type(id) == "string" then Golpes[id] else nil
	if not golpe or golpe.dano <= 0 or golpe.reservado or personagem:GetAttribute("EspadaSacada") ~= true
		or personagem:GetAttribute("Atordoado") == true or Andamentos.trancado(jogador)
		or (golpe.arco == true) ~= (Arco.naMao(personagem) ~= nil) -- o arco só tem os golpes dele, e eles só saem com ele
		or (not golpe.bate and not golpe.arco and (golpe.punho ~= nil) ~= (personagem:GetAttribute("Arma") == nil)) -- soco só sem arma
		or (golpe.foice == true) ~= Itens.comFoice(personagem) -- a foice também só tem os dela
		or (golpe.semArma and personagem:GetAttribute("Arma") ~= nil)
		or (golpe.escudo and personagem:GetAttribute("Escudo") == nil) then
		return false
	end
	local anterior, agora = Andamentos.de(jogador), os.clock()
	-- O anterior só pode ser cortado depois que a lâmina passou, ou bem no começo por um golpe do passo ou do pulo
	local decorrido = if anterior then agora - anterior.inicio else 0
	local noComeco = (golpe.dePasso or golpe.aereo) and anterior and next(anterior.atingidos) == nil
		and decorrido < anterior.golpe.impacto[1] + 0.1
	-- O que o dash já cortou não segura o próximo
	if anterior and not anterior.cancelado and not noComeco and decorrido < anterior.golpe.impacto[2] - 0.08 then
		return false
	end
	local folego = folegos[jogador] or Cadencia.novo()
	folegos[jogador] = folego
	if noComeco or (anterior and anterior.desfeito) then
		Cadencia.desfazer(folego)
		VigorService.devolver(jogador, anterior.vigor)
		anterior.vigor = 0
	end
	if not Cadencia.pode(folego, Cadencia.pesado(golpe), FOLGA_CADENCIA) or not VigorService.pode(jogador) then
		return false
	end
	Cadencia.registrar(folego, golpe)
	Andamentos.iniciar(jogador, golpe, (VigorService.gastar(jogador, golpe.vigor)))
	personagem:SetAttribute("Bloqueando", false)
	avisarOutros(jogador, "Golpe", personagem, id, componente(frente), componente(lado))
	return true
end

-- O tempo de carga é medido aqui: o cliente só diz quando segurou e quando soltou. O golpe aéreo usa o mesmo
-- caminho enquanto espera a queda, sem ganhar dano
function Ataques.carregar(jogador: Quem, personagem: Model)
	local andamento = Andamentos.de(jogador)
	local carga = andamento and andamento.golpe.carga
	if not carga or andamento.carregaDesde then
		return
	end
	local agora = os.clock()
	local decorrido = agora - andamento.inicio
	if decorrido < carga[1] - 0.12 or decorrido > andamento.golpe.impacto[1] + 0.15 then
		return
	end
	andamento.carregaDesde = agora
	avisarOutros(jogador, "Carregar", personagem)
end

function Ataques.soltar(jogador: Quem, personagem: Model)
	local andamento = Andamentos.de(jogador)
	local desde = andamento and andamento.carregaDesde
	if not desde or andamento.carga > 0 then
		return
	end
	local golpe, agora = andamento.golpe, os.clock()
	-- 0.06 s de tolerância, para a carga cheia na tela valer cheia aqui
	andamento.carga = math.clamp((agora - desde + 0.06) / golpe.carga[2], 0.01, 1)
	andamento.inicio = agora - golpe.carga[1]
	Cadencia.esticar(folegos[jogador], golpe.duracao - golpe.carga[1], golpe.pesado == true)
	avisarOutros(jogador, "Soltar", personagem)
end

function Ataques.acertar(jogador: Quem, personagem: Model, tocado: any, ponto: any)
	local andamento = Andamentos.de(jogador)
	local root = personagem:FindFirstChild("HumanoidRootPart")
	-- O golpe interrompido só vale para o que já vinha pela rede
	local cortado = andamento and andamento.cancelado
		and not (andamento.interrompidoEm and os.clock() - andamento.interrompidoEm < TROCA)
	if not andamento or cortado or not root or not root:IsA("BasePart") or personagem:GetAttribute("Atordoado") == true then
		return
	end
	if typeof(tocado) ~= "Instance" then
		return
	end
	local alvo = tocado :: Instance
	if not alvo:IsA("Model") or alvo == personagem or not alvo:IsDescendantOf(workspace) then
		return
	end
	local golpe = andamento.golpe
	local t = os.clock() - andamento.inicio
	if t < golpe.impacto[1] - 0.1 or t > golpe.impacto[2] + ATRASO or andamento.atingidos[alvo] then
		return
	end
	local rootAlvo = alvo:FindFirstChild("HumanoidRootPart")
	if not rootAlvo or not rootAlvo:IsA("BasePart") then
		return
	end
	local ate = rootAlvo.Position - root.Position
	local plano = ate * Vector3.new(1, 0, 1)
	local alcance = if golpe.punho then ALCANCE_PUNHO elseif golpe.foice then ALCANCE_FOICE else ALCANCE
	local limite = alcance + FOLGA + (golpe.alcance or 0) + math.abs(golpe.avanco[3]) * DEFASAGEM
	if plano.Magnitude > limite or math.abs(ate.Y) > ALCANCE + FOLGA then
		return
	end
	-- Quem avança passa do alvo no servidor antes ou depois do que viu na tela: medido do próprio corpo,
	-- um corte certeiro de perto pareceria dado de costas
	local olhar = root.CFrame.LookVector
	local desde = plano + olhar * (RECUO_ABERTURA + math.abs(golpe.avanco[3]) * DEFASAGEM)
	if plano.Magnitude > 3 and desde.Unit:Dot(olhar) < math.cos(math.rad(golpe.abertura)) then
		return
	end

	andamento.atingidos[alvo] = true
	local vezes = 1 + ((golpe.cargaDano or 1) - 1) * andamento.carga
	local arma = Itens.naMao(personagem, "Arma")
	if not arma and (golpe.bate or golpe.semArma) then
		local escudo = Itens.naMao(personagem, "Escudo")
		arma = escudo and escudo.escudo -- só com o escudo, a arma é ele, e o soco e o chute do combo vão juntos
	end
	vezes *= Status.dano(jogador, arma, golpe.pesado)
	-- Uma casa decimal: arredondar para inteiro esconderia os pontos nos golpes leves
	local bruto = math.round(golpe.dano * vezes * 10) / 10
	local dano, resultado = Combate.causarDano(alvo, bruto, root.Position, golpe.pesado, golpe.tranco, jogador, golpe.repele or (golpe.puxa and -golpe.puxa))
	if resultado == "Nada" then
		return
	end
	VidaService.lutou(jogador)
	Recompensas.acertou(alvo, jogador, dano)
	local vitima = Lutador.de(alvo)
	if vitima and folegos[vitima] and resultado == "Normal" then
		Cadencia.interromper(folegos[vitima])
	end
	-- O ponto só serve para as faíscas: longe do alvo, usa o centro dele
	local onde = rootAlvo.Position
	if typeof(ponto) == "Vector3" and (ponto - onde).Magnitude < 6 then
		onde = ponto
	end
	evento:FireAllClients("Acertou", personagem, alvo, onde, resultado, golpe.pesado == true, dano, golpe.repele ~= nil or golpe.forte == true)
end

-- O corpo saiu do resto do golpe antes da hora
function Ataques.fim(jogador: Quem, personagem: Model)
	avisarOutros(jogador, "Fim", personagem)
end

function Ataques.esquecer(jogador: Quem)
	folegos[jogador] = nil
end

Players.PlayerRemoving:Connect(Ataques.esquecer)

return Ataques
