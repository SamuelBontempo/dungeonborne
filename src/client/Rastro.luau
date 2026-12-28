--!strict
-- Rastro: o arco que a ponta da espada deixa nos golpes pesados. O Trail do Roblox liga os quadros
-- com retas, e num corte de 20 graus por quadro o arco vira um polígono. Aqui cada quadro é
-- ligado ao seguinte por um Beam curvo. Quem chama é o Saque, a cada quadro do corte.

local RunService = game:GetService("RunService")

local VIDA = 0.2 -- segundos
local FOLGA = 0.05 -- sem chamada por esse tempo, o corte acabou
local PASSO_MINIMO = 0.6 -- studs entre amostras; mais juntas, no impacto, as fitas se amontoam
-- Largura a partir da ponta (studs), opacidade e cor de cada camada
local CAMADAS = {
	{ largura = 1.25, opacidade = 0.3, cor = Color3.fromHex("9E1B18") }, -- véu
	{ largura = 0.09, opacidade = 0.8, cor = Color3.fromHex("D8402F") }, -- risco da ponta
}

type Amostra = { ponta: Vector3, lamina: Vector3, em: number, pinos: { Attachment }, fitas: { Beam } }
type Arco = { ponta: number, chamado: number, amostras: { Amostra } }

local Rastro = {}
local arcos: { [BasePart]: Arco } = {}

local function novaAmostra(ponta: Vector3, lamina: Vector3, em: number, anterior: Amostra?): Amostra
	local amostra: Amostra = { ponta = ponta, lamina = lamina, em = em, pinos = {}, fitas = {} }
	for i, camada in CAMADAS do
		local pino = Instance.new("Attachment")
		pino.Name = "RastroPesado"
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
end

local function desenhar(amostras: { Amostra }, agora: number)
	for n, amostra in amostras do
		local antes, depois = amostras[n - 1] or amostra, amostras[n + 1] or amostra
		local rumo = depois.ponta - antes.ponta
		if n == #amostras and n > 2 then
			-- Na última falta o quadro seguinte: continua a curva dos dois anteriores
			rumo = (amostra.ponta - antes.ponta) * 1.5 - (antes.ponta - amostras[n - 2].ponta) * 0.5
		end
		if rumo.Magnitude < 0.001 then
			rumo = amostra.lamina:Cross(Vector3.yAxis) + Vector3.xAxis * 0.001
		end
		rumo = rumo.Unit
		local para = amostra.lamina - rumo * amostra.lamina:Dot(rumo)
		para = if para.Magnitude > 0.05 then para.Unit else amostra.lamina
		local forca = math.clamp(1 - (agora - amostra.em) / VIDA, 0, 1)
		for i, camada in CAMADAS do
			-- Afina para a ponta, que fica no mesmo lugar
			local largura = camada.largura * forca
			amostra.pinos[i].WorldCFrame = CFrame.fromMatrix(amostra.ponta - amostra.lamina * largura / 2, rumo, para)
			local fita = amostra.fitas[i]
			if fita then
				local forcaAntes = math.clamp(1 - (agora - antes.em) / VIDA, 0, 1)
				local curva = (amostra.ponta - antes.ponta).Magnitude * 0.34
				fita.CurveSize0, fita.CurveSize1 = curva, curva
				fita.Width0, fita.Width1 = camada.largura * forcaAntes, largura
				fita.Transparency = NumberSequence.new(1 - camada.opacidade * forcaAntes, 1 - camada.opacidade * forca)
			end
		end
	end
end

-- ponta: distância da ponta da lâmina até o centro do cabo
function Rastro.cortar(cabo: BasePart, ponta: number)
	local arco = arcos[cabo]
	if not arco then
		arco = { ponta = ponta, chamado = 0, amostras = {} }
		arcos[cabo] = arco
	end
	arco.ponta, arco.chamado = ponta, os.clock()
end

-- No RenderStepped a espada já está onde vai ser desenhada, então o arco encosta na lâmina
RunService.RenderStepped:Connect(function()
	local agora = os.clock()
	for cabo, arco in arcos do
		local amostras = arco.amostras
		if cabo:IsDescendantOf(workspace) and agora - arco.chamado < FOLGA then
			local lamina = cabo.CFrame.UpVector
			local ponta = cabo.Position + lamina * arco.ponta
			local ultima, penultima = amostras[#amostras], amostras[#amostras - 1]
			if penultima and (ultima.ponta - penultima.ponta).Magnitude < PASSO_MINIMO then
				-- Ainda perto da anterior: a última acompanha a lâmina
				ultima.ponta, ultima.lamina, ultima.em = ponta, lamina, agora
			else
				table.insert(amostras, novaAmostra(ponta, lamina, agora, ultima))
			end
		end
		-- A fita de uma amostra depende da anterior: só sai quando a seguinte também já sumiu
		while #amostras > 0 and agora - (amostras[2] or amostras[1]).em >= VIDA do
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
