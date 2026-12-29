--!strict
-- Rastro: o arco que a ponta da espada deixa em cada golpe. O Trail do Roblox liga os quadros
-- com retas, e num corte de 20 graus por quadro o arco vira um polígono. Aqui cada quadro é
-- ligado ao seguinte por um Beam curvo. Quem chama é o Saque, a cada quadro do corte.

local RunService = game:GetService("RunService")

local FOLGA = 0.05 -- sem chamada por esse tempo, o corte acabou
local PASSO_MINIMO = 0.6 -- studs entre amostras; mais juntas, no impacto, as fitas se amontoam

type Camada = { largura: number, opacidade: number, cor: Color3 }
type Estilo = { vida: number, camadas: { Camada } }

-- vida em segundos. Camadas: primeiro o véu, depois o risco da ponta. A largura (studs) conta a
-- partir da ponta da lâmina
local LEVE: Estilo = { vida = 0.15, camadas = {
	{ largura = 0.95, opacidade = 0.2, cor = Color3.fromHex("DDE5F0") },
	{ largura = 0.06, opacidade = 0.65, cor = Color3.fromHex("FFF6E2") },
} }
local PESADO: Estilo = { vida = 0.2, camadas = {
	{ largura = 1.25, opacidade = 0.3, cor = Color3.fromHex("9E1B18") },
	{ largura = 0.09, opacidade = 0.8, cor = Color3.fromHex("D8402F") },
} }

type Amostra = {
	ponta: Vector3,
	lamina: Vector3,
	em: number,
	estilo: Estilo,
	alcance: number,
	anterior: Amostra?, -- nil na primeira de cada corte: dois golpes seguidos não se ligam
	seguinte: Amostra?,
	pinos: { Attachment },
	fitas: { Beam },
}
type Arco = { sentido: number, ponta: number, alcance: number, estilo: Estilo, chamado: number, novo: boolean, amostras: { Amostra } }

local Rastro = {}
local arcos: { [BasePart]: Arco } = {}

local function novaAmostra(arco: Arco, ponta: Vector3, lamina: Vector3, em: number, anterior: Amostra?): Amostra
	local amostra: Amostra = {
		ponta = ponta, lamina = lamina, em = em, estilo = arco.estilo, alcance = arco.alcance,
		anterior = anterior, seguinte = nil, pinos = {}, fitas = {},
	}
	if anterior then
		anterior.seguinte = amostra
	end
	for i, camada in arco.estilo.camadas do
		local pino = Instance.new("Attachment")
		pino.Name = "RastroEspada"
		pino.Parent = workspace.Terrain
		amostra.pinos[i] = pino
		if anterior then
			local fita = Instance.new("Beam")
			fita.Attachment0 = anterior.pinos[i]
			fita.Attachment1 = pino
			fita.Color = ColorSequence.new(camada.cor)
			fita.FaceCamera = false
			fita.LightEmission = 0 -- somando luz, o vermelho vira rosa
			fita.LightInfluence = 0
			fita.Segments = 6
			fita.Parent = pino
			amostra.fitas[i] = fita
		end
	end
	return amostra
end

local function apagar(amostra: Amostra)
	for _, pino in amostra.pinos do
		pino:Destroy()
	end
	if amostra.seguinte then
		amostra.seguinte.anterior = nil
	end
end

local function forcaDe(amostra: Amostra, agora: number): number
	return math.clamp(1 - (agora - amostra.em) / amostra.estilo.vida, 0, 1)
end

local function desenhar(amostras: { Amostra }, agora: number)
	for _, amostra in amostras do
		local antes, depois = amostra.anterior or amostra, amostra.seguinte or amostra
		local rumo = depois.ponta - antes.ponta
		if depois == amostra and antes.anterior then
			-- Na última falta o quadro seguinte: continua a curva dos dois anteriores
			rumo = (amostra.ponta - antes.ponta) * 1.5 - (antes.ponta - antes.anterior.ponta) * 0.5
		end
		if rumo.Magnitude < 0.001 then
			rumo = amostra.lamina:Cross(Vector3.yAxis) + Vector3.xAxis * 0.001
		end
		rumo = rumo.Unit
		-- Na estocada a lâmina anda no próprio sentido: o véu some e fica só o risco
		local para = amostra.lamina - rumo * amostra.lamina:Dot(rumo)
		local aberto = para.Magnitude
		if aberto < 0.2 then
			para = Vector3.yAxis - rumo * rumo.Y
		end
		para = if para.Magnitude > 0.01 then para.Unit else rumo:Cross(Vector3.xAxis).Unit

		local forca, forcaAntes = forcaDe(amostra, agora), forcaDe(antes, agora)
		for i, camada in amostra.estilo.camadas do
			-- Afina para a ponta, que fica no mesmo lugar. O véu também cobre o que o golpe alcança
			-- além da lâmina, para o arco não ficar solto no ar
			local cheia = if i == 1 then (camada.largura + amostra.alcance) * aberto else camada.largura
			local largura = cheia * forca
			amostra.pinos[i].WorldCFrame = CFrame.fromMatrix(amostra.ponta - amostra.lamina * largura / 2, rumo, para)
			local fita = amostra.fitas[i]
			if fita then
				local curva = (amostra.ponta - antes.ponta).Magnitude * 0.34
				fita.CurveSize0, fita.CurveSize1 = curva, curva
				fita.Width0, fita.Width1 = cheia * forcaAntes, largura
				fita.Transparency = NumberSequence.new(1 - camada.opacidade * forcaAntes, 1 - camada.opacidade * forca)
			end
		end
	end
end

-- ponta: distância da ponta da lâmina até o centro do cabo. alcance: studs que o golpe passa dela.
-- No soco "cabo" é o próprio braço, e a ponta (o punho) fica para baixo dele: sentido -1
function Rastro.cortar(cabo: BasePart, ponta: number, alcance: number, pesado: boolean, sentido: number?)
	local agora = os.clock()
	local arco = arcos[cabo]
	if not arco then
		arco = { sentido = 1, ponta = 0, alcance = 0, estilo = LEVE, chamado = 0, novo = true, amostras = {} }
		arcos[cabo] = arco
	end
	arco.novo = arco.novo or agora - arco.chamado >= FOLGA
	arco.sentido = sentido or 1
	arco.ponta, arco.alcance = ponta + alcance, alcance
	arco.estilo = if pesado then PESADO else LEVE
	arco.chamado = agora
end

-- No RenderStepped a espada já está onde vai ser desenhada, então o arco encosta na lâmina
RunService.RenderStepped:Connect(function()
	local agora = os.clock()
	for cabo, arco in arcos do
		local amostras = arco.amostras
		if cabo:IsDescendantOf(workspace) and agora - arco.chamado < FOLGA then
			local lamina = cabo.CFrame.UpVector * arco.sentido
			local ponta = cabo.Position + lamina * arco.ponta
			local ultima = if arco.novo then nil else amostras[#amostras]
			local penultima = if ultima then ultima.anterior else nil
			if ultima and penultima and (ultima.ponta - penultima.ponta).Magnitude < PASSO_MINIMO then
				-- Ainda perto da anterior: a última acompanha a lâmina
				ultima.ponta, ultima.lamina, ultima.em = ponta, lamina, agora
			else
				table.insert(amostras, novaAmostra(arco, ponta, lamina, agora, ultima))
			end
			arco.novo = false
		end
		-- A fita sai da amostra anterior: uma amostra só é apagada quando a seguinte também já sumiu
		while amostras[1] and forcaDe(amostras[1].seguinte or amostras[1], agora) <= 0 do
			apagar(table.remove(amostras, 1) :: Amostra)
		end
		if #amostras == 0 and agora - arco.chamado >= FOLGA then
			arcos[cabo] = nil
		else
			desenhar(amostras, agora)
		end
	end
end)

return Rastro
