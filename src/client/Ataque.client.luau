--!strict
-- Ataque: clique esquerdo faz o combo de 4 golpes, clique direito o golpe pesado. Correndo cada um
-- tem a sua versão, o esquerdo no ar é o golpe aéreo, e no meio do passo (Q) ele vira estocada ou recuo com corte.
-- Desarmado: combo de 4 socos no esquerdo e o soco pesado no direito. Só com o escudo: combo de 5, com golpe aéreo e de passo como a espada. Com o arco: combo de 4 no esquerdo, e o direito é a mira (Arqueiro). Com a foice: os mesmos cliques da espada, com os golpes dela ("comFoice" no Golpes). Aqui ficam os cliques, a ordem do combo, o impulso do corpo e o acerto.
-- As poses ficam em PosesGolpe e PosesPunhos, os números em Golpes e o dano no servidor (AtaqueHandler).

local MEMORIA = 0.4 -- clicar um pouco antes da hora ainda conta
local MEMORIA_PAUSA = 0.8 -- na pausa entre combos o clique espera ela acabar
local RETOMAR = 0.35 -- tempo depois de um golpe em que o combo continua de onde parou
-- Instante do passo (0 a 1) em que o golpe já pode sair de dentro dele
local SAI_FRENTE, SAI_TRAS, SAI_LADO = 0.3, 0.06, 0.4
local DEPOIS_DO_PASSO = 0.2 -- segundos em que o clique ainda conta como do passo para a frente
local DE_LADO, PARA_TRAS = 0.85, 0.75 -- parte do impulso fora da frente
local PARADO = 0.4 -- parte do impulso quando nenhuma tecla de andar está apertada
local EMBALO = 30 -- studs/s: o máximo de velocidade que passa para o golpe
local PERTO, PERTO_PUNHO, PERTO_FOICE = 3.1, 2.5, 4 -- não empurra o alvo: para a esta distância dele
local AJUDA_ALCANCE, AJUDA_ANGULO = 9, 60 -- sem a trava, o golpe vira para um alvo próximo
local TOQUE, ARRASTO = 0.22, 8 -- sem a trava, segurar o botão direito gira a câmera: só o toque ataca
local RAIO_LAMINA = 0.75 -- folga em volta da lâmina
local ACERTEI_ANTES = 0.3 -- segundos em que um golpe meu ainda pode estar interrompendo o do inimigo
local PES = 3 -- do centro do corpo ao chão, em pé
local ALTO = 1 -- studs dos pés ao chão para o clique virar golpe aéreo: um degrau não conta
local PULO_JUNTO = 0.1 -- pular até este tempo depois do clique ainda vira golpe aéreo
local FOICE, FOICE_MEIO = Vector3.new(3.4, 4.3, 1.5), Vector3.new(-0.95, 2.2, 0) -- caixa da foice, da cabeça até perto da mão
local FOICE_PONTA = Vector3.new(-2.72, 2.4, 0)
local PUNHO = Vector3.new(1.7, 2.2, 1.7) -- caixa do soco, em volta do punho
local ARCO = Vector3.new(1.4, 5, 1.6) -- caixa da pancada com o arco, em volta do punho dele
local ESCUDO = Vector3.new(2.6, 3, 2) -- caixa do golpe com o escudo, na frente dele

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Arco = require(ReplicatedStorage:WaitForChild("Arco")) :: any
local ArcoMao = require(script.Parent:WaitForChild("ArcoMao")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any
local Articulacoes = require(ReplicatedStorage:WaitForChild("Articulacoes")) :: any
local Golpes = require(ReplicatedStorage:WaitForChild("Golpes")) :: any
local ZonaSegura = require(ReplicatedStorage:WaitForChild("ZonaSegura")) :: any
local Cadencia = require(ReplicatedStorage:WaitForChild("Cadencia")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local Giro = require(script.Parent:WaitForChild("Giro")) :: any
local Conjuro = require(script.Parent:WaitForChild("Conjuro")) :: any
local Impactos = require(script.Parent:WaitForChild("Impactos")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any
local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any
local Impulso = require(ReplicatedStorage:WaitForChild("Impulso")) :: any
local Porte = require(script.Parent:WaitForChild("Porte")) :: any
local Passo = require(script.Parent:WaitForChild("Passo")) :: any
local Rolamento = require(script.Parent:WaitForChild("Rolamento")) :: any
local Saque = require(script.Parent:WaitForChild("Saque")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any
local Velocidade = require(script.Parent:WaitForChild("Velocidade")) :: any
local Vigor = require(script.Parent:WaitForChild("Vigor")) :: any

local jogador = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("AtaqueEvent") :: RemoteEvent

type DoPasso = { frente: number, lado: number, instante: number }
type Pedido = { pesado: boolean, desde: number, ate: number, contra: boolean? } -- contra: clicou com a defesa erguida
type Controle = {
	id: string,
	personagem: Model,
	humanoid: Humanoid,
	root: BasePart,
	olhar: Vector3,
	forca: number, -- quanto do impulso vale
	frente: number, -- direção do impulso vista pelo personagem
	lado: number,
	entrada: number, -- velocidade que o corpo já trazia nessa direção
	alvo: BasePart?,
	atingidos: { [Model]: boolean },
	lamina: CFrame?, -- onde a lâmina estava no quadro anterior
	subiu: boolean?, -- golpe aéreo: já saiu do chão
	pousou: boolean?, -- e já voltou
}

local pedido: Pedido? = nil
local controle: Controle? = nil
local gasto = 0 -- SP do último golpe
local proximo: string? = nil -- próximo golpe do combo, enquanto dá para retomar
local retomarAte = 0
local passoFrenteAte = 0
local folego = Cadencia.novo()
local segurando = false -- botão do pesado apertado: o golpe carrega
local avisouCheia = false
local trancoVisto: any = nil -- o tranco que o corpo já assumiu
local raio = RaycastParams.new()
raio.FilterType = Enum.RaycastFilterType.Exclude

--------------------------------------------------------------------------------
-- Cliques
--------------------------------------------------------------------------------

local function podeClicar(): boolean
	return not MenuInicial.aberto() and not MenuJogo.aberto()
end

local function pedir(pesado: boolean)
	local personagem = jogador.Character
	local contra = pesado and personagem ~= nil and Saque.bloqueando(personagem)
		and personagem:GetAttribute(Porte.AtributoEscudo) ~= nil
	pedido = { pesado = pesado, desde = os.clock(), ate = os.clock() + MEMORIA, contra = contra }
end

Passo.pedirGolpe = function()
	Cadencia.desfazer(folego) -- o golpe que mal começou não conta
	Vigor.devolver(gasto)
	gasto = 0
	pedir(false)
end

local direitoEm: number? = nil
local arrastado = 0

Teclas.aoApertar("AtaqueLeve", function()
	-- Com o arco apontado o clique é a flecha (Arqueiro)
	if podeClicar() and not (jogador.Character and ArcoMao.mirando(jogador.Character)) then
		pedir(false)
	end
end)

Teclas.aoApertar("AtaquePesado", function()
	if not podeClicar() or Arco.naMao(jogador.Character) then
		return -- com o arco este botão é a mira
	end
	-- Só o botão direito também gira a câmera; em outra tecla o golpe sai direto
	if Giro.pediu("Trava") or Ajustes.tecla("AtaquePesado") ~= "MouseRightButton" then
		segurando = true
		pedir(true)
	else
		-- Lançando uma magia ele só gira a câmera
		if not (jogador.Character and Conjuro.ocupado(jogador.Character)) then
			direitoEm, arrastado = os.clock(), 0
		end
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if direitoEm and input.UserInputType == Enum.UserInputType.MouseMovement then
		arrastado += Vector2.new(input.Delta.X, input.Delta.Y).Magnitude
	end
end)

Teclas.aoSoltar("AtaquePesado", function(cancelada)
	segurando = false
	if direitoEm and not cancelada and os.clock() - direitoEm < TOQUE and arrastado < ARRASTO and podeClicar() then
		pedir(true)
	end
	direitoEm = nil
end)

-- Sem a trava, segurar o botão parado carrega; arrastando, só gira a câmera
local function conferirBotao()
	if direitoEm and arrastado >= ARRASTO then
		direitoEm = nil
	elseif direitoEm and os.clock() - direitoEm >= TOQUE then
		direitoEm = nil
		if podeClicar() and jogador.Character and Saque.pronta(jogador.Character) then
			segurando = true
			pedir(true)
		end
	end
	-- Segurando durante a pausa, o pesado sai assim que ela acaba
	if segurando and pedido and pedido.pesado then
		pedido.ate = os.clock() + MEMORIA
	end
end

--------------------------------------------------------------------------------
-- Alvo e acerto
--------------------------------------------------------------------------------

-- Personagem ou inimigo vivo a que a peça pertence
local function donoDe(peca: Instance, eu: Model): (Model?, BasePart?)
	local modelo = peca:FindFirstAncestorOfClass("Model")
	while modelo do
		local humanoid = modelo:FindFirstChildOfClass("Humanoid")
		if humanoid then
			local root = modelo:FindFirstChild("HumanoidRootPart")
			if modelo == eu or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
				return nil, nil
			end
			return modelo, root
		end
		modelo = modelo:FindFirstAncestorOfClass("Model")
	end
	return nil, nil
end

local function alvoPerto(eu: Model, root: BasePart, olhar: Vector3): BasePart?
	local melhor: BasePart?, menor = nil, math.huge
	for _, peca in workspace:GetPartBoundsInRadius(root.Position, AJUDA_ALCANCE) do
		local modelo, rootAlvo = donoDe(peca, eu)
		if modelo and rootAlvo and rootAlvo ~= melhor and not ZonaSegura.impede(eu, modelo) then
			local ate = rootAlvo.Position - root.Position
			local direcao = Giro.noPlano(ate)
			if direcao and direcao:Dot(olhar) > math.cos(math.rad(AJUDA_ANGULO)) and ate.Magnitude < menor then
				melhor, menor = rootAlvo, ate.Magnitude
			end
		end
	end
	return melhor
end

-- Procura quem está no caminho da lâmina entre o quadro anterior ("antes") e este. Devolve onde ela está agora
local function varrer(personagem: Model, golpe: any, antes: CFrame?, aoTocar: (Model, Vector3) -> ()): CFrame?
	local agora: CFrame, caixaTamanho: Vector3
	if golpe.bate then
		local escudo = personagem:FindFirstChild(Porte.NomeEscudo)
		local punho = escudo and escudo:FindFirstChild("Punho") :: BasePart?
		if not punho then
			return nil
		end
		-- "alcance" cresce para o lado da ponta, que vai na frente
		local extra = golpe.alcance or 0
		agora, caixaTamanho = punho.CFrame * CFrame.new(0, -extra / 2, -0.7), ESCUDO + Vector3.new(0, extra, 0)
	elseif golpe.arco and not golpe.punho then
		local cabo = Porte.caboDoArco(personagem)
		if not cabo then
			return nil
		end
		agora, caixaTamanho = cabo.CFrame, ARCO
	elseif golpe.punho then
		local braco = personagem:FindFirstChild(golpe.punho) :: BasePart?
		if not braco then
			return nil
		end
		agora, caixaTamanho = braco.CFrame * CFrame.new(0, -0.32, 0), PUNHO
	else
		local cabo = Saque.cabo(personagem)
		if not cabo then
			return nil
		end
		local extra = golpe.alcance or 0
		if golpe.foice then
			agora, caixaTamanho = cabo.CFrame * CFrame.new(FOICE_MEIO + Vector3.new(0, extra / 2, 0)), FOICE + Vector3.new(0, extra, 0)
		else
			agora = cabo.CFrame * CFrame.new(0, 1.9 + extra / 2, 0)
			caixaTamanho = Vector3.new(RAIO_LAMINA * 2, 4.4 + extra, RAIO_LAMINA * 2)
		end
	end
	local de = antes or agora
	local volta = math.deg(math.acos(math.clamp(agora.UpVector:Dot(de.UpVector), -1, 1)))
	local partes = math.clamp(math.ceil(volta / 14), 1, 10)
	for i = 1, partes do
		local caixa = de:Lerp(agora, i / partes)
		for _, peca in workspace:GetPartBoundsInBox(caixa, caixaTamanho) do
			local modelo = donoDe(peca, personagem)
			if modelo then
				aoTocar(modelo, peca.CFrame:PointToWorldSpace(peca.CFrame:PointToObjectSpace(caixa.Position):Max(-peca.Size / 2):Min(peca.Size / 2)))
			end
		end
	end
	return agora
end

local acertouEm: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local function cortar(atual: Controle, golpe: any)
	atual.lamina = varrer(atual.personagem, golpe, atual.lamina, function(modelo, ponto)
		if atual.atingidos[modelo] or ZonaSegura.impede(atual.personagem, modelo) then
			return
		end
		atual.atingidos[modelo] = true
		acertouEm[modelo] = os.clock()
		evento:FireServer("Acertou", modelo, ponto)
		-- Tudo o que quem bateu sente é na hora, sem esperar o servidor
		Golpe.congelar(atual.personagem, golpe.parada)
		Impactos.acertar(atual.root, modelo, ponto, golpe.pesado == true, golpe.repele ~= nil or golpe.forte == true)
	end) or atual.lamina
end

-- Golpes dos inimigos: quem confere se a lâmina encostou é o cliente de quem apanha, pelo que está na tela
local laminas: { [Model]: { cf: CFrame?, tocou: boolean } } = {}

CollectionService:GetInstanceRemovedSignal("Lutador"):Connect(function(inimigo)
	laminas[inimigo :: any] = nil
end)

local function levar()
	local eu = jogador.Character
	for _, inimigo in CollectionService:GetTagged("Lutador") do
		local t, golpe = Golpe.atual(inimigo)
		if not eu or not t or golpe.dano <= 0 or t < golpe.impacto[1] or t > golpe.impacto[2] then
			laminas[inimigo] = nil
			continue
		end
		local lamina = laminas[inimigo] or { tocou = false }
		laminas[inimigo] = lamina
		lamina.cf = varrer(inimigo, golpe, lamina.cf, function(modelo, ponto)
			-- Acertei antes: o golpe dele já foi interrompido, só falta a resposta do servidor chegar
			if modelo == eu and not lamina.tocou and os.clock() - (acertouEm[inimigo] or 0) > ACERTEI_ANTES then
				lamina.tocou = true
				evento:FireServer("Levou", inimigo, ponto)
			end
		end)
	end
end

--------------------------------------------------------------------------------
-- Golpe em andamento
--------------------------------------------------------------------------------

local function soltar()
	local atual = controle
	if not atual then
		return
	end
	controle = nil
	Velocidade.impor("Golpe", nil)
	atual.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	Giro.pedir("Golpe", nil)
end

Golpe.aoTerminar = function(personagem: Model)
	if controle and controle.personagem == personagem then
		soltar()
	end
end

-- Assume o corpo no começo de cada golpe
-- "passo" é o passo de onde o golpe saiu, se saiu de um
local function assumir(personagem: Model, humanoid: Humanoid, root: BasePart, id: string, passo: DoPasso?): (number, number)
	local pedida: Vector3? = Giro.noPlano(humanoid.MoveDirection)
	local frente = (Giro.noPlano(root.CFrame.LookVector) or -Vector3.zAxis) :: Vector3
	local olhar, alvo = frente, nil :: BasePart?
	local apanhou = id == "Quebrada" or id == "Tranco"
	if not apanhou then
		if Giro.pediu("Trava") then
			olhar = Giro.daCamera() or frente
			alvo = alvoPerto(personagem, root, olhar)
		else
			-- Saindo do passo a tecla pode estar para trás: o corpo não vira
			olhar = if passo or Golpes[id].dePasso then frente else pedida or frente
			alvo = alvoPerto(personagem, root, olhar)
			if alvo then
				olhar = Giro.noPlano(alvo.Position - root.Position) or olhar
			end
		end
	end
	-- O golpe anda para onde o jogador anda (ou para onde o passo já ia), sem virar o corpo
	local forca: number, frenteGolpe: number, lado: number = 1, 1, 0
	local direita = (olhar :: Vector3):Cross(Vector3.yAxis)
	if Golpes[id].dePasso then
		-- Quanto mais tarde o clique, mais o passo já andou: o golpe completa, não dá outro passo
		local gasto = if passo then math.clamp((passo.instante - 0.4) / 0.4, 0, 1) else 1
		forca = 1 - (if Golpes[id].recua then 0.85 else 0.55) * gasto
	end
	if passo and (Golpes[id].recua or not Golpes[id].dePasso) then
		-- O passo foi medido pelo corpo; o golpe pode ter virado para um alvo
		local mundo = frente * passo.frente + frente:Cross(Vector3.yAxis) * passo.lado
		frenteGolpe, lado = mundo:Dot(olhar :: Vector3), mundo:Dot(direita)
	elseif not apanhou and not Golpes[id].dePasso then
		if pedida then
			local pedidaCerta = pedida :: Vector3
			frenteGolpe, lado = pedidaCerta:Dot(olhar :: Vector3), pedidaCerta:Dot(direita)
			forca = if frenteGolpe < -0.4 then PARA_TRAS elseif frenteGolpe < 0.4 then DE_LADO else 1
		else
			-- Sem espada o alcance vem do corpo: com um alvo na frente, entra nele mesmo sem andar
			forca = if alvo and (Saque.desarmado(personagem) or Golpes[id].arco) then 1 else PARADO
		end
	end
	local direcao = (olhar :: Vector3) * frenteGolpe + direita * lado
	local entrada = if apanhou then 0 else math.clamp(root.AssemblyLinearVelocity:Dot(direcao), 0, EMBALO)
	controle = {
		id = id, personagem = personagem, humanoid = humanoid, root = root,
		olhar = olhar, forca = forca, alvo = alvo, atingidos = {},
		frente = frenteGolpe, lado = lado, entrada = entrada,
	}
	-- No aéreo o pulo pode estar começando neste mesmo quadro: quem trava é o "cair", na volta ao chão
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, Golpes[id].aereo == true)
	return frenteGolpe, lado
end

local function comecar(personagem: Model, humanoid: Humanoid, root: BasePart, id: string, passo: DoPasso?)
	local frente, lado = assumir(personagem, humanoid, root, id, passo)
	Golpe.iniciar(personagem, id, frente, lado)
	proximo = Golpes[id].proximo
	retomarAte = os.clock() + Golpes[id].duracao + RETOMAR
	pedido = nil
	avisouCheia = false
	Cadencia.registrar(folego, Golpes[id])
	gasto = Golpes[id].vigor
	Vigor.gastar(gasto)
	evento:FireServer("Golpe", id, frente, lado)
end

-- Direção do passo que ainda vale para o golpe: 1 frente, -1 trás, 0 nenhuma
local function ladoDoPasso(personagem: Model): number
	if Passo.instante(personagem) then
		local frente = Passo.frente(personagem)
		return if frente > 0.5 then 1 elseif frente < -0.5 then -1 else 0
	end
	return if os.clock() < passoFrenteAte then 1 else 0
end

-- Lutando só com os punhos ou com o arco: não há golpe do passo nem do pulo
local function soPunhos(personagem: Model): boolean
	return Arco.naMao(personagem) ~= nil or Saque.desarmado(personagem) and not personagem:GetAttribute(Porte.AtributoEscudo)
end

-- O passo já andou o bastante para o golpe sair dele
local function passoLibera(personagem: Model, pesado: boolean): boolean
	local k = Passo.instante(personagem)
	if not k then
		return true
	end
	local lado = if pesado or soPunhos(personagem) then 0 else ladoDoPasso(personagem)
	return k >= (if lado > 0 then SAI_FRENTE elseif lado < 0 then SAI_TRAS else SAI_LADO)
end

-- O clique venceu? Enquanto o que segura o golpe é o passo, a pausa do combo ou o fim de um tranco, ele continua valendo:
-- quem clicou na hora certa não pode ficar sem resposta
local function venceu(atual: Pedido, personagem: Model, emGolpe: boolean): boolean
	local agora = os.clock()
	if agora <= atual.ate or not passoLibera(personagem, atual.pesado) then
		return false
	end
	return emGolpe or (Cadencia.pode(folego, atual.pesado, 0) and not Golpe.preso(personagem)) or agora > atual.desde + MEMORIA_PAUSA
end

-- Quantos segundos faltam para os pés tocarem o chão, e a que altura eles estão
local function queda(personagem: Model, root: BasePart): (number, number)
	raio.FilterDescendantsInstances = { personagem }
	local chao = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), raio)
	if not chao then
		return math.huge, math.huge
	end
	local altura = math.max(root.Position.Y - chao.Position.Y - PES, 0)
	local sobe, g = root.AssemblyLinearVelocity.Y, workspace.Gravity
	return (sobe + math.sqrt(sobe * sobe + 2 * g * altura)) / g, altura
end

local function noAr(humanoid: Humanoid): boolean
	return humanoid.FloorMaterial == Enum.Material.Air
end

-- Pulou agora mesmo ou está no ar de verdade (degrau e emenda de piso não contam)
local function pulando(personagem: Model, humanoid: Humanoid, root: BasePart): boolean
	if humanoid.Jump or humanoid:GetState() == Enum.HumanoidStateType.Jumping then
		return true
	elseif not noAr(humanoid) then
		return false
	end
	local _, altura = queda(personagem, root)
	return altura > ALTO or root.AssemblyLinearVelocity.Y > 15
end

-- Golpe aéreo: a espada espera no alto e desce para chegar ao chão junto com o corpo, de qualquer altura
local function cair(atual: Controle, golpe: any, t: number)
	local personagem = atual.personagem
	local solto = noAr(atual.humanoid)
	if solto then
		atual.subiu = true
	elseif not atual.pousou and (atual.subiu or t >= golpe.carga[1]) then
		atual.pousou = true
		atual.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end
	local espera = Golpe.carregando(personagem)
	if not espera and (not solto or t < golpe.carga[1] or t >= golpe.impacto[1]) then
		return
	end
	local falta = queda(personagem, atual.root)
	if espera and (not solto or falta <= golpe.queda or espera >= golpe.carga[3]) then
		Golpe.soltarCarga(personagem)
		local resta = golpe.duracao - t
		Cadencia.esticar(folego, resta, false)
		retomarAte = os.clock() + resta + RETOMAR
		evento:FireServer("Soltar")
	elseif not espera and falta > golpe.queda then
		Golpe.carregar(personagem)
		if Golpe.carregando(personagem) then
			evento:FireServer("Carregar")
		end
	end
end

-- Qual golpe o clique vira, ainda sem contar o escudo
local function escolherBase(pesado: boolean, personagem: Model, humanoid: Humanoid, root: BasePart, emGolpe: boolean): string
	local seguinte = if proximo and os.clock() < retomarAte then proximo else nil
	if Arco.naMao(personagem) then
		return if seguinte and Golpes[seguinte].arco then seguinte else "Arco1"
	end
	local velocidade = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	-- Os golpes de corrida são para a frente. De costas ou de lado, com a trava, sai o combo
	local pedida = Giro.noPlano(humanoid.MoveDirection)
	local olhar = if Giro.pediu("Trava") then Giro.daCamera() else pedida
	local correndo = not emGolpe and not Passo.instante(personagem) and velocidade > Velocidade.limiarCorrida()
		and pedida and olhar and pedida:Dot(olhar) > 0.5
		and humanoid.FloorMaterial ~= Enum.Material.Air
	local desarmado = Saque.desarmado(personagem)
	local soEscudo = desarmado and not soPunhos(personagem)
	if not pesado and not emGolpe and (soEscudo or not desarmado) then
		if pulando(personagem, humanoid, root) then
			return if soEscudo then "SoAereo" else "Aereo"
		end
		local passo = ladoDoPasso(personagem)
		if passo ~= 0 then
			return if soEscudo then (if passo > 0 then "SoEstocada" else "SoRecuo") elseif passo > 0 then "Estocada" else "Recuo"
		end
	end
	if desarmado then
		if correndo and soEscudo then
			return if pesado then "Trombada" else "SoCorrida"
		end
		local vale = seguinte and (Golpes[seguinte].punho or (soEscudo and Golpes[seguinte].semArma))
		return if pesado then "SocoPesado" elseif seguinte and vale then seguinte else "Soco1"
	end
	if pesado then
		return if correndo then "PesadoCorrida" else "Pesado"
	elseif correndo then
		return "Corrida"
	end
	return if seguinte and not Golpes[seguinte].punho and not Golpes[seguinte].semArma then seguinte else "Leve1"
end

local function escolher(atual: Pedido, personagem: Model, humanoid: Humanoid, root: BasePart, emGolpe: boolean): string
	if atual.contra then
		return "Contragolpe"
	end
	local id = escolherBase(atual.pesado, personagem, humanoid, root, emGolpe)
	local comEscudo = Golpes[id].comEscudo
	return if comEscudo and personagem:GetAttribute(Porte.AtributoEscudo) then comEscudo
		elseif Itens.comFoice(personagem) then Golpes[id].comFoice or id else id
end

local function mover(atual: Controle, golpe: any, t: number)
	if atual.alvo and not Giro.pediu("Trava") then
		-- Segue o alvo só até a lâmina sair; depois o golpe é reto
		local direcao = Giro.noPlano(atual.alvo.Position - atual.root.Position)
		if direcao and t < golpe.impacto[1] then
			atual.olhar = direcao
		end
	elseif Giro.pediu("Trava") then
		atual.olhar = Giro.daCamera() or atual.olhar
	end
	local carregando = if golpe.aereo then nil else Golpe.carregando(atual.personagem)
	if carregando and not atual.alvo and not Giro.pediu("Trava") then
		atual.olhar = Giro.noPlano(atual.humanoid.MoveDirection) or atual.olhar -- mira com as teclas
	end
	Giro.pedir("Golpe", atual.olhar, 3, if carregando then 14 else 26)

	local velocidade = if Golpe.congelado(atual.personagem) then 0
		else Golpe.velocidade(golpe, t, atual.entrada, atual.forca)
	if carregando then
		velocidade *= math.exp(-7 * carregando) -- quem vinha correndo freia e planta os pés
	end
	if atual.alvo and velocidade > 0 and atual.frente > 0.5 then
		local ate = (atual.alvo.Position - atual.root.Position) * Vector3.new(1, 0, 1)
		velocidade *= math.clamp((ate.Magnitude - (if golpe.foice then PERTO_FOICE elseif golpe.punho and not golpe.arco then PERTO_PUNHO else PERTO)) / 1.5, 0, 1)
	end
	local direcao = atual.olhar * atual.frente + atual.olhar:Cross(Vector3.yAxis) * atual.lado
	Velocidade.impor("Golpe", math.abs(velocidade))
	atual.humanoid:Move(if velocidade == 0 then Vector3.zero else direcao * math.sign(velocidade))
end

-- Segura o pesado enquanto o botão estiver apertado e solta quando ele sobe ou a carga passa do limite
local function carregar(personagem: Model, golpe: any, t: number)
	local carga = golpe.carga
	local tempo = Golpe.carregando(personagem)
	if not tempo then
		if segurando and t >= carga[1] and t < golpe.impacto[1] then
			Golpe.carregar(personagem)
			if Golpe.carregando(personagem) then
				evento:FireServer("Carregar")
			end
		end
		return
	end
	if tempo >= carga[2] and not avisouCheia then
		avisouCheia = true
		local cabo = Saque.cabo(personagem)
		local braco = golpe.punho and personagem:FindFirstChild(golpe.punho) :: BasePart?
		if cabo then
			Impactos.carregou(cabo.CFrame:PointToWorldSpace(if golpe.foice then FOICE_PONTA else Vector3.new(0, 3.5, 0)))
		elseif braco then
			Impactos.carregou(braco.CFrame:PointToWorldSpace(Vector3.new(0, Articulacoes.PUNHO - 0.05, 0)))
		elseif golpe.bate then
			local borda = Porte.borda(personagem)
			if borda then
				Impactos.carregou(borda)
			end
		end
	end
	if not segurando or tempo >= carga[3] then
		segurando = false
		Golpe.soltarCarga(personagem)
		local resta = golpe.duracao - t
		Cadencia.esticar(folego, resta, true)
		retomarAte = os.clock() + resta + RETOMAR
		if controle and controle.frente > 0.5 and controle.humanoid.MoveDirection.Magnitude > 0.05 then
			controle.forca = 1 -- soltou andando: entra com o passo inteiro
		end
		evento:FireServer("Soltar")
	end
end

-- Segurou um contra-golpe no bloqueio: a guarda continua erguida, mas o corpo é jogado para trás
local empurrados: number? = nil
local empurrao: { inicio: number, dir: Vector3, golpe: any }? = nil

local function serEmpurrado(personagem: Model, humanoid: Humanoid)
	local vezes = (personagem:GetAttribute("Empurrado") :: number?) or 0
	if empurrados and vezes > empurrados then
		local para = personagem:GetAttribute("AtingidoDe")
		if typeof(para) == "Vector3" then
			empurrao = { inicio = os.clock(), dir = para, golpe = Impulso.empurrao(personagem:GetAttribute("Empurrao")) }
		end
	end
	empurrados = vezes
	local atual = empurrao
	if not atual then
		return
	end
	local t = os.clock() - atual.inicio
	if t >= atual.golpe.avanco[2] or Golpe.atual(personagem) or Passo.instante(personagem) or Rolamento.instante(personagem) then
		empurrao = nil
		Velocidade.impor("Empurrao", nil)
		return
	end
	Velocidade.impor("Empurrao", Impulso.golpe(atual.golpe, t, 0, 1))
	humanoid:Move(atual.dir)
end

-- Depois dos controles, do Dash e do Bloqueio: o que eles decidiram neste quadro já vale
RunService:BindToRenderStep("Ataque", Enum.RenderPriority.Input.Value + 3, function()
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if controle and (controle.personagem ~= personagem or not humanoid or humanoid.Health <= 0 or humanoid.Sit) then
		Golpe.encerrar(controle.personagem)
		soltar()
	end
	if not personagem or not humanoid or not root or humanoid.Health <= 0 then
		pedido, empurrao = nil, nil
		Velocidade.impor("Empurrao", nil)
		return
	end
	serEmpurrado(personagem, humanoid)

	if Passo.instante(personagem) and Passo.frente(personagem) > 0.5 then
		passoFrenteAte = os.clock() + DEPOIS_DO_PASSO
	end
	conferirBotao()
	local t, golpe, id = Golpe.atual(personagem)
	local atual = pedido
	if atual and venceu(atual, personagem, t ~= nil) then
		pedido, atual = nil, nil
	end
	if atual and (not t or t >= golpe.encadeia) and not Golpe.preso(personagem) and Saque.pronta(personagem) and not humanoid.Sit
		and Vigor.pode() and Cadencia.pode(folego, atual.pesado, 0) and passoLibera(personagem, atual.pesado) and not Rolamento.instante(personagem)
		and not Conjuro.ocupado(personagem) and humanoid:GetState() ~= Enum.HumanoidStateType.Climbing then
		local novo = escolher(atual, personagem, humanoid, root, t ~= nil)
		passoFrenteAte = 0
		local instante = Passo.instante(personagem)
		local passo: DoPasso? = if instante
			then { frente = Passo.frente(personagem), lado = Passo.lado(personagem), instante = instante }
			else nil
		Passo.encerrar(personagem) -- solta a velocidade antes de o golpe assumir
		comecar(personagem, humanoid, root, novo, passo)
		t, golpe, id = Golpe.atual(personagem)
	end
	if not t or not id then
		return
	end

	-- Clicou um instante antes de pular: o golpe que mal começou vira o aéreo
	if (id == "Leve1" or id == "Escudo1" or id == "So1" or id == "Foice1") and t < PULO_JUNTO and humanoid.Jump and not noAr(humanoid) then
		Golpe.encerrar(personagem) -- libera o pulo
		Cadencia.desfazer(folego)
		Vigor.devolver(gasto)
		comecar(personagem, humanoid, root, if id == "So1" then "SoAereo" elseif id == "Foice1" then "FoiceAereo" else "Aereo")
		t, golpe, id = Golpe.atual(personagem)
	end

	if golpe.aereo and controle then
		cair(controle, golpe, t)
		t = Golpe.atual(personagem) or t
	elseif golpe.carga then
		carregar(personagem, golpe, t)
		t = Golpe.atual(personagem) or t
	end

	-- Defesa quebrada: quem começa é o Saque, pelo aviso do servidor
	if id == "Quebrada" and (not controle or controle.id ~= id) then
		assumir(personagem, humanoid, root, id)
		proximo, pedido = nil, nil
	end
	-- Levou um golpe: idem. O combo recomeça e o corpo é empurrado para longe de quem bateu
	if id == "Tranco" and golpe ~= trancoVisto then
		trancoVisto = golpe
		assumir(personagem, humanoid, root, id)
		if controle then
			controle.frente, controle.lado = golpe.empurra[1], golpe.empurra[2]
		end
		proximo, pedido, segurando = nil, nil, false
		Cadencia.interromper(folego)
	end
	-- Passada a lâmina, andar corta o resto do golpe
	if id ~= "Tranco" and t >= golpe.solta and not pedido and humanoid.MoveDirection.Magnitude > 0.05 then
		Golpe.encerrar(personagem)
		evento:FireServer("Fim")
		return
	end
	if controle then
		mover(controle, golpe, t)
	end
end)

-- Depois da física a espada já está na posição que aparece na tela
RunService.PostSimulation:Connect(function()
	levar()
	local atual = controle
	if not atual then
		return
	end
	local t, golpe = Golpe.atual(atual.personagem)
	if t and golpe.dano > 0 and t >= golpe.impacto[1] and t <= golpe.impacto[2] then
		cortar(atual, golpe)
	else
		atual.lamina = nil
	end
end)

-- Golpes dos outros jogadores e o resultado de todos
evento.OnClientEvent:Connect(function(acao: string, personagem: Model?, a: any, b: any, c: any, d: any, _dano: any, forte: any)
	if not personagem then
		return
	end
	if acao == "Golpe" then
		Passo.encerrar(personagem)
		Golpe.iniciar(personagem, a, b, c)
	elseif acao == "Carregar" then
		Golpe.carregar(personagem)
	elseif acao == "Soltar" then
		Golpe.soltarCarga(personagem)
	elseif acao == "Fim" then
		Golpe.encerrar(personagem)
	elseif acao == "Acertou" and a then
		local _, golpe = Golpe.atual(personagem)
		if golpe and personagem ~= jogador.Character then
			Golpe.congelar(personagem, golpe.parada) -- quem apanha vê o mesmo peso que quem bateu sente
		end
		Impactos.resultado(personagem, a, b, c, d or (forte == true and c ~= "Bloqueado"), personagem == jogador.Character)
	end
end)
