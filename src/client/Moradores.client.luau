--!nonstrict
-- Moradores: dá corpo e movimento a quem vive na vila. Existe só aqui no cliente e só em volta da câmera: o servidor não
-- gasta nada com eles, e todos os jogadores veem a mesma cena porque o lugar de cada um sai do relógio do servidor
-- (Roteiro). Quem são e o que fazem: Gente. Como se mexem: Gestos. Longe ou fora da tela, atualizam menos vezes.
-- Quem anda espera se um jogador está no caminho, e depois recupera o atraso aos poucos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Articulacoes = require(ReplicatedStorage:WaitForChild("Articulacoes"))
local Aparencia = require(ReplicatedStorage:WaitForChild("CharacterAppearanceModule"))
local Boneco = require(ReplicatedStorage:WaitForChild("Boneco"))
local CatalogoAparencia = require(ReplicatedStorage:WaitForChild("CatalogoAparencia"))
local Rosto = require(ReplicatedStorage:WaitForChild("Rosto"))
local Ajustes = require(script.Parent:WaitForChild("Ajustes"))
local Esqueleto = require(script.Parent:WaitForChild("Esqueleto"))
local Gente = require(script.Parent:WaitForChild("Gente"))
local Gestos = require(script.Parent:WaitForChild("Gestos"))
local Roteiro = require(script.Parent:WaitForChild("Roteiro"))

local ALCANCE = 150 -- studs da câmera até onde existem, com "Distância dos detalhes" em 100%
local FOLGA = 1.15 -- só somem além disso, para não ficar indo e voltando na beirada
local OLHADA = 0.25 -- segundos entre uma conferida e outra das distâncias
local ENTRE_CORPOS = 0.1 -- segundos entre montar um e outro, para não engasgar
local PERTO, MEIO = 80, 120 -- até PERTO mexem em todo quadro; até MEIO, a cada 2; além, a cada 3 (menos nos gráficos baixos)
local FORA_DA_TELA = 6 -- quadros entre uma atualização e outra de quem não aparece
local ROSTO = 55 -- studs até onde o rosto se mexe
local REPARA = 11 -- studs em que ele olha para o jogador
local DISTANCIA = 3.4 -- studs que quem anda guarda de um jogador à frente
local RECUPERA = 1.25 -- quanto anda mais depressa enquanto está atrasado
local LIGACOES = { -- juntas do corpo, com o Torso na origem
	{ "Head", Vector3.new(0, 1, 0) },
	{ "Left Arm", Vector3.new(-1, 0.5, 0) }, { "Right Arm", Vector3.new(1, 0.5, 0) },
	{ "Left Leg", Vector3.new(-0.5, -1, 0) }, { "Right Leg", Vector3.new(0.5, -1, 0) },
}
local BRASA_FRIA, BRASA_QUENTE = Color3.fromHex("B23A1E"), Color3.fromHex("FFA64A")
local FAISCAS, VIDA_FAISCA = 7, 0.5

local TAU = math.pi * 2
local lerp, damp, smoothstep = Esqueleto.lerp, Esqueleto.damp, Esqueleto.smoothstep

local jogador = Players.LocalPlayer
local pasta = Instance.new("Folder")
pasta.Name = "Moradores"
pasta.Parent = workspace

local raios = RaycastParams.new()
raios.FilterType = Enum.RaycastFilterType.Include

local function preparar(parte: BasePart)
	parte.CanCollide = false
	parte.CanTouch = false
	parte.CanQuery = false
	-- Peça miúda não faz sombra que se note
	local s = parte.Size
	if s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) < 0.9 then
		parte.CastShadow = false
	end
end

local function bloco(tamanho: Vector3, cor: Color3, material: Enum.Material): Part
	local parte = Instance.new("Part")
	parte.Size = tamanho
	parte.Color = cor
	parte.Material = material
	parte.TopSurface = Enum.SurfaceType.Smooth
	parte.BottomSurface = Enum.SurfaceType.Smooth
	return parte
end

--------------------------------------------------------------------------------
-- CORPO
--------------------------------------------------------------------------------

local function montarItem(nome: string, modelo: Model)
	local dados = Gestos.ITENS[string.match(nome, "%a+")] -- Saco1, Saco2... são todos Saco
	local cabo = bloco(Vector3.one * 0.1, Color3.new(), Enum.Material.SmoothPlastic)
	cabo.Name = nome
	cabo.Transparency = 1
	cabo.Anchored = true
	cabo.Parent = modelo
	local item = { nome = nome, mao = dados.mao, cabo = cabo, pecas = {}, quente = nil, visivel = true }
	for _, d in dados.pecas do
		local peca = bloco(d[1], Color3.fromHex(d[3]), Enum.Material[d[4]])
		peca.Name = d[6] or "Peca"
		peca.Massless = true
		local solda = Instance.new("Weld")
		solda.Part0, solda.Part1 = cabo, peca
		solda.C0 = CFrame.new(d[2]) * CFrame.Angles(0, 0, math.rad(d[5] or 0))
		solda.Parent = peca
		peca.CFrame = cabo.CFrame * solda.C0
		peca.Parent = modelo
		table.insert(item.pecas, peca)
		if d[6] == "Quente" then
			item.quente = peca
		end
	end
	return item
end

-- O corpo é o mesmo dos jogadores, mas sem Humanoid nem física: cada parte fica ancorada e as roupas, soldadas nela
local function montar(m)
	local dados = m.dados
	local modelo = Boneco.novo()
	modelo.Name = dados.nome
	local torso = modelo:FindFirstChild("Torso")
	local raiz = bloco(torso.Size, Color3.new(), Enum.Material.SmoothPlastic)
	raiz.Name = "Raiz"
	raiz.Transparency = 1
	raiz.Anchored = true
	raiz.CFrame = torso.CFrame
	raiz.Parent = modelo
	local juntas = {}
	local function juntar(de: BasePart, para: BasePart, onde: Vector3)
		local junta = Instance.new("Motor6D")
		junta.Name = para.Name
		junta.Part0, junta.Part1 = de, para
		junta.C0, junta.C1 = CFrame.new(onde), CFrame.new(onde - para.Position)
		junta.Parent = de
	end
	juntar(raiz, torso, Vector3.zero)
	for _, ligacao in LIGACOES do
		juntar(torso, modelo:FindFirstChild(ligacao[1]), ligacao[2])
	end
	Articulacoes.articular(modelo)
	Aparencia.ApplyAppearance(modelo, CatalogoAparencia.paraAparencia(CatalogoAparencia.sanear(dados.visual)))
	if dados.veste then
		Aparencia.ApplyEquipment(modelo, dados.veste)
	end
	local rig = Esqueleto.buildRig(modelo, raiz)
	-- As juntas só serviram para medir: daqui em diante cada parte é posta no lugar por conta
	for _, coisa in modelo:GetDescendants() do
		if coisa:IsA("Motor6D") then
			table.insert(juntas, coisa)
		end
	end
	for _, junta in juntas do
		junta:Destroy()
	end
	m.partes, m.lugares = {}, {}
	for i, junta in rig.joints do
		junta.part1.Anchored = true
		m.partes[i] = junta.part1
	end

	m.itens = {}
	for _, nome in dados.itens or {} do
		table.insert(m.itens, montarItem(nome, modelo))
	end
	m.faiscas = nil
	if dados.nome == "Ferreiro" then
		m.faiscas = {}
		for i = 1, FAISCAS do
			local faisca = bloco(Vector3.one * 0.09, Color3.fromHex("FFC468"), Enum.Material.Neon)
			faisca.Name = "Faisca"
			faisca.Anchored = true
			faisca.Transparency = 1
			faisca.Parent = modelo
			m.faiscas[i] = faisca
		end
	end
	for _, coisa in modelo:GetDescendants() do
		if coisa:IsA("BasePart") then
			preparar(coisa)
		end
	end
	-- Um bloco invisível só, para ninguém atravessar o morador
	if not dados.fantasma then
		local corpo = bloco(Vector3.new(1.9, 5, 1.5), Color3.new(), Enum.Material.SmoothPlastic)
		corpo.Name = "Colisor"
		corpo.Transparency = 1
		corpo.Anchored = true
		corpo.CanTouch = false
		corpo.CanQuery = false
		corpo.CastShadow = false
		corpo.Parent = modelo
		m.corpo = corpo
	end
	if m.escala ~= 1 then
		modelo:ScaleTo(m.escala)
	end
	m.modelo, m.rig = modelo, rig
	m.pose, m.outra = Esqueleto.newPose(), Esqueleto.newPose()
	m.atraso, m.ritmo, m.olhando, m.viraCabeca = 0, 1, 0, 0
	m.altura, m.mediu, m.guardado, m.pula = nil, false, 0, 0
end

local function desmontar(m)
	if m.modelo then
		m.modelo:Destroy()
	end
	m.modelo, m.rig, m.partes, m.itens, m.corpo, m.faiscas = nil, nil, nil, nil, nil, nil
end

--------------------------------------------------------------------------------
-- MOVIMENTO
--------------------------------------------------------------------------------

-- Um gesto por cima da pose, com o peso "w": números, mãos e itens
local function camada(m, estado, nome: string?, tempo: number, w: number, dura: number, onde: CFrame?)
	local gesto = nome and Gestos.FAZER[nome]
	if not gesto or w <= 0.001 then
		return
	end
	local pose, outra = m.pose, m.outra
	for campo, valor in pose do
		outra[campo] = valor
	end
	local c = { maos = {}, itens = {}, livre = true, dura = dura, onde = onde }
	gesto(outra, tempo, c)
	Esqueleto.blendInto(pose, outra, w)
	for lado, alvo in c.maos do
		local antes = estado.maos[lado]
		local quanto = w * (c.segura or 1)
		estado.maos[lado] = if antes
			then { alvo = antes.alvo:Lerp(alvo, w), peso = lerp(antes.peso, 1, quanto) }
			else { alvo = alvo, peso = quanto }
	end
	for item, cf in c.itens do
		local antes = estado.itens[item]
		estado.itens[item] = if antes then antes:Lerp(cf, w) else cf
	end
	if w > 0.5 then
		estado.preso = c.preso
		estado.cara = c.cara
		estado.senta, estado.some, estado.calor, estado.faiscas = c.senta, c.some, c.calor, c.faiscas
	end
	estado.pulo += (c.pulo or 0) * w
	estado.livre *= if c.livre then 1 else 1 - w
end

-- Jogador mais perto, e se algum está logo à frente de quem anda
local function jogadores(m, lugar: Vector3, frente: Vector3): (Vector3?, boolean)
	local perto, menor, nafrente = nil, REPARA, false
	for _, outro in Players:GetPlayers() do
		local raiz = outro.Character and outro.Character:FindFirstChild("HumanoidRootPart")
		if raiz then
			local ate = raiz.Position - lugar
			if math.abs(ate.Y) < 6 then
				ate = Vector3.new(ate.X, 0, ate.Z)
				local d = ate.Magnitude
				if d < menor then
					perto, menor = ate, d
				end
				if d < DISTANCIA * m.escala and d > 0.01 and ate:Dot(frente) / d > 0.3 then
					nafrente = true
				end
			end
		end
	end
	return perto, nafrente
end

local function medirChao(m, lugar: Vector3): number?
	local de = (m.altura or m.dados.chao or 0) + 2.6
	local toque = workspace:Raycast(Vector3.new(lugar.X, de, lugar.Z), Vector3.new(0, -7, 0), raios)
	return toque and toque.Position.Y
end

local function faiscar(m, raiz: CFrame, f)
	for i, faisca in m.faiscas do
		local idade = f and f.idade or 9
		if idade > VIDA_FAISCA then
			faisca.Transparency = 1
			continue
		end
		local a = (f.sorte * 1.9 + i * 0.9) % TAU
		local forca = 1.6 + ((f.sorte * 7 + i * 5) % 6) * 0.45
		local salto = Vector3.new(math.cos(a) * forca, 2.2 + (i * 3 + f.sorte) % 4 * 0.7, math.sin(a) * forca)
		faisca.Transparency = 0
		faisca.CFrame = raiz * CFrame.new((f.lugar + salto * idade - Vector3.new(0, 11 * idade * idade, 0)) * m.escala)
			* CFrame.Angles(idade * 9, a, 0)
	end
end

local cara = {}
local function mexerRosto(m, estado, t: number, dt: number)
	local alvo = Gestos.CARAS[estado.cara or ""]
	for campo, valor in Rosto.NEUTRO do
		cara[campo] = if alvo and alvo[campo] then alvo[campo] else valor
	end
	if alvo and alvo.fala then
		-- Sílabas: abre e fecha sem repetir o compasso
		local silaba = math.max(0, math.sin(t * 13) * 0.6 + math.sin(t * 7.3 + 1) * 0.6)
		cara.altura = 6 + 15 * math.min(silaba, 1)
	end
	Rosto.atualizar(m.modelo, cara, if alvo and alvo.fala then 26 else 9, dt)
end

local function mover(m, agora: number, dt: number, distancia: number)
	local dados, e, pose = m.dados, m.escala, m.pose
	local i = Roteiro.em(m.rota, agora - m.atraso)

	-- Alguém no caminho: para e espera
	local frente = Vector3.new(-math.sin(i.angulo), 0, -math.cos(i.angulo))
	local perto, nafrente = jogadores(m, Vector3.new(i.lugar.X, (m.altura or 0) + 3, i.lugar.Z), frente)
	local andando = i.cruzeiro > 0
	local querido = if not andando then 1 elseif nafrente then 0 elseif m.atraso > 0.05 then RECUPERA else 1
	m.ritmo = damp(m.ritmo, querido, 9, dt)
	if andando then
		m.atraso = math.max(m.atraso + (1 - m.ritmo) * dt, 0)
	end

	local vel = i.vel * m.ritmo / e
	local t = agora + m.semente
	Esqueleto.idlePose(pose, t)
	local anda = smoothstep(0.1, 3, vel)
	if anda > 0.001 then
		local cruzeiro = i.cruzeiro / e
		local passada = lerp(Esqueleto.CONFIG.PassadaAndar, Esqueleto.CONFIG.PassadaCorrer, smoothstep(7, 13, cruzeiro)) * e
		Esqueleto.movePose(m.outra, i.passo / passada * TAU - 0.6, smoothstep(7, 13, vel), 1, 0, 1)
		Esqueleto.blendInto(pose, m.outra, anda)
	end
	local estado = { maos = {}, itens = {}, livre = 1, pulo = 0 }
	-- O que ele vai pegar ou largar tem lugar certo no mapa: aqui, visto por ele
	local carga = i.carga
	local parada = carga and (carga.de or carga.para)
	local onde = if parada
		then (CFrame.new(i.lugar.X, (m.altura or dados.chao or 0) + 3.04, i.lugar.Z) * CFrame.Angles(0, i.angulo, 0)):ToObjectSpace(parada)
		else nil
	camada(m, estado, dados.sempre or i.com, i.tempo, 1, i.dura)
	camada(m, estado, i.faz, i.tempo, i.peso, i.dura, onde)

	-- Repara em quem chega perto
	local lado = 0
	if perto then
		lado = math.deg((math.atan2(-perto.X, -perto.Z) - i.angulo + math.pi) % TAU - math.pi)
	end
	local ve = if perto and math.abs(lado) < 80 then estado.livre else 0
	m.olhando = damp(m.olhando, ve, 5, dt)
	if ve > 0 then
		m.viraCabeca = damp(m.viraCabeca, math.clamp(lado, -62, 62), 7, dt)
	end
	if m.olhando > 0.01 then
		pose.headY = lerp(pose.headY, m.viraCabeca - pose.yaw - pose.chestY, m.olhando)
		pose.headX = lerp(pose.headX, 12 * (1 - e) * 2 - (pose.pitch + pose.chestX) * 0.8, m.olhando)
	end

	-- Chão: quem não sai do lugar mede uma vez só
	if dados.sentado then
		m.altura = dados.chao
	elseif not m.mediu or not dados.parado and (andando or m.altura == nil) then
		local chao = medirChao(m, i.lugar)
		if chao then
			m.mediu = true
			m.altura = if m.altura and not dados.parado then damp(m.altura, chao, 13, dt) else chao
		end
	end
	local chao = (m.altura or dados.chao or 0) + 0.04
	-- Sentado, o quadril fica no assento; em pé, a sola no chão
	local meio = if estado.senta then estado.senta + 1.47 else (3 + estado.pulo) * e
	local raiz = CFrame.new(i.lugar.X, chao + meio, i.lugar.Z) * CFrame.Angles(0, i.angulo, 0)

	Esqueleto.solvePose(m.rig, pose, if estado.senta then 0 else 1, estado.maos)
	local lugares = m.lugares
	for n, junta in m.rig.joints do
		local cf = junta.delta * junta.rest
		lugares[n] = raiz * (if e == 1 then cf else cf.Rotation + cf.Position * e)
	end
	workspace:BulkMoveTo(m.partes, lugares, Enum.BulkMoveMode.FireCFrameChanged)

	for _, item in m.itens do
		local daVez = carga ~= nil and carga.nome == item.nome
		local cf = estado.itens[if daVez then "Carga" else item.nome]
		local pousado = i.lugares[item.nome] or if daVez and estado.preso ~= 1 then parada else nil
		if daVez and estado.preso == 1 then
			pousado = nil
		end
		if pousado then
			cf = pousado
		elseif cf then
			cf = raiz * (cf.Rotation + cf.Position * e)
		elseif item.mao then
			local braco = m.rig.arm[if string.sub(item.mao, -1) == "D" then 1 else -1].lower
			local mao = braco.delta * braco.rest * Articulacoes.MAO
			mao = raiz * (mao.Rotation + mao.Position * e)
			cf = if #item.mao > 1 then CFrame.new(mao.Position) * raiz.Rotation else mao
		end
		if cf then
			item.cabo.CFrame = cf
		end
		local aparece = cf ~= nil and not (estado.some and estado.some[item.nome])
		if aparece ~= item.visivel then
			item.visivel = aparece
			for _, peca in item.pecas do
				peca.Transparency = if aparece then 0 else 1
			end
		end
		if item.quente and estado.calor then
			item.quente.Color = BRASA_FRIA:Lerp(BRASA_QUENTE, estado.calor)
		end
	end
	if m.faiscas then
		faiscar(m, raiz, estado.faiscas)
	end
	if m.corpo then
		m.corpo.CFrame = raiz * CFrame.new(0, -0.5 * e, 0)
	end
	if distancia < ROSTO then
		mexerRosto(m, estado, t, dt)
	end
end

--------------------------------------------------------------------------------
-- QUEM EXISTE AGORA
--------------------------------------------------------------------------------

local moradores = {}
for n, dados in Gente do
	table.insert(moradores, {
		dados = dados, rota = Roteiro.novo(dados.comeca, dados.roteiro, dados.volta), escala = dados.escala or 1,
		semente = n * 7.31, vez = n, atraso = 0,
	})
end

raios.FilterDescendantsInstances = { workspace:WaitForChild("Mapa") }

-- No menu inicial a câmera está noutro lugar: adianta quem o jogador vai ver ao entrar
local function noMenu(): boolean
	return jogador:GetAttribute("NoMenu") ~= false
end

local nascer = nil
local ateOlhar, ateMontar = 0, 0
local function olhar(olho: Vector3)
	local alcance = ALCANCE * math.min(Ajustes.valor("DistanciaDetalhes") / 100, 1.2)
	local proximo, menor = nil, alcance
	local agora = workspace:GetServerTimeNow() % 86400
	for _, m in moradores do
		local lugar = Roteiro.em(m.rota, agora - m.atraso).lugar
		local d = (Vector3.new(lugar.X, 3, lugar.Z) - olho).Magnitude
		if m.modelo then
			if d > alcance * FOLGA then
				desmontar(m)
			end
		elseif d < menor then
			proximo, menor = m, d
		end
	end
	if proximo and ateMontar <= 0 then
		ateMontar = ENTRE_CORPOS
		montar(proximo)
		mover(proximo, agora, 1 / 60, menor)
		proximo.modelo.Parent = pasta
	end
end

-- O relógio do servidor é corrigido aos pulinhos, e cada um viraria um tranco no corpo: aqui ele só anda para a frente,
-- no passo dos quadros, e encosta no do servidor aos poucos
local relogio = nil
local function acertar(dt: number): number
	local certo = workspace:GetServerTimeNow() % 86400
	if not relogio or math.abs(certo - relogio) > 1 then
		relogio = certo
	else
		relogio += dt + (certo - relogio - dt) * math.min(dt * 0.6, 1)
	end
	return relogio
end

RunService.PreRender:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local menu = noMenu()
	local olho = camera.CFrame.Position
	if menu then
		nascer = nascer or workspace:FindFirstChildWhichIsA("SpawnLocation", true)
		olho = if nascer then nascer.Position else Vector3.zero
	end
	ateMontar -= dt
	ateOlhar -= dt
	if ateOlhar <= 0 then
		ateOlhar = if menu then OLHADA else ENTRE_CORPOS
		olhar(olho)
	end
	if menu then
		return
	end
	local agora = acertar(dt)
	local tela = camera.ViewportSize
	local quanto = math.min(Ajustes.valor("DistanciaDetalhes") / 100, 1)
	for _, m in moradores do
		if m.modelo then
			m.guardado += dt
			m.pula -= 1
			if m.pula <= 0 then
				local lugar = m.partes[1].Position
				local d = (lugar - olho).Magnitude
				local ponto = camera:WorldToViewportPoint(lugar)
				local aparece = d < 14 or ponto.Z > 0 and math.abs(ponto.X / tela.X - 0.5) < 0.62 and math.abs(ponto.Y / tela.Y - 0.5) < 0.75
				m.pula = if not aparece then FORA_DA_TELA elseif d < PERTO * quanto then 1 elseif d < MEIO * quanto then 2 else 3
				-- Um morador com defeito não pode parar os outros
				local ok, erro = pcall(mover, m, agora, math.min(m.guardado, 0.2), d)
				if not ok and not m.avisou then
					m.avisou = true
					warn(`[Moradores] {m.modelo}: {erro}`)
				end
				m.guardado = 0
			end
		end
	end
end)
