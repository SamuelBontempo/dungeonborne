--!strict
-- Iluminacao: único lugar que mexe no Lighting e nos efeitos dele. Cada cena (o mapa, o portão do menu inicial, a
-- taverna) tem o seu clima, e as opções de gráficos dizem quanto dele aparece. Quem troca a cena é o MenuController;
-- quem passa as opções é o Graficos. Vale só no cliente: a luz é de cada jogador.
-- O estilo da luz (LightingStyle = Realistic) é o mesmo para todos e fica no default.project.json: o Roblox não deixa
-- script nenhum trocar. Lugar novo com clima próprio (masmorra, noite) = uma entrada em CENAS e Iluminacao.cena(nome).

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Iluminacao = {}

type Valores = { [string]: any }
type Cena = {
	luz: Valores, -- Lighting, com a iluminação comum
	avancada: Valores, -- o que muda com a iluminação avançada
	ar: Valores, -- Atmosphere
	arSempre: boolean?, -- o ar faz parte do desenho da cena: fica mesmo com "Nuvens e neblina" desligado
	brilho: Valores, -- BloomEffect
	cor: Valores, -- ColorCorrectionEffect
	raios: number, -- força dos raios de sol (0 = sem)
	desfoque: Valores?, -- DepthOfFieldEffect
	nuvens: Valores?,
	noite: { luz: Valores, ar: Valores, nuvens: Valores }?, -- com isto a cena segue o horário (Iluminacao.HORA)
}

-- Attribute do Workspace com o horário do mapa (0 a 24), igual para todos. Sem ele vale o ClockTime da cena.
-- Hoje só o "/hora" do ComandosAdm escreve; um ciclo de dia e noite escreveria aqui também
Iluminacao.HORA = "Hora"

local CENAS: { [string]: Cena } = {
	Mapa = {
		luz = {
			ClockTime = 16.2, GeographicLatitude = 28, Brightness = 3, ExposureCompensation = 0.05,
			Ambient = Color3.fromRGB(78, 72, 70), OutdoorAmbient = Color3.fromRGB(82, 84, 98),
			ColorShift_Top = Color3.fromRGB(50, 30, 4),
			EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.2,
		},
		avancada = {
			Brightness = 3.6, ExposureCompensation = 0.12,
			Ambient = Color3.fromRGB(66, 58, 54), OutdoorAmbient = Color3.fromRGB(80, 82, 98),
			ShadowSoftness = 0.12,
		},
		ar = {
			Density = 0.3, Offset = 0.3, Glare = 0.25, Haze = 0.5,
			Color = Color3.fromRGB(232, 220, 200), Decay = Color3.fromRGB(214, 196, 176),
		},
		brilho = { Intensity = 0.7, Size = 28, Threshold = 1.7 },
		cor = { Brightness = 0, Contrast = 0.06, Saturation = 0.08, TintColor = Color3.fromRGB(255, 250, 240) },
		raios = 0.07,
		desfoque = { FarIntensity = 0.22, NearIntensity = 0, FocusDistance = 20, InFocusRadius = 130 },
		nuvens = { Cover = 0.56, Density = 0.35, Color = Color3.fromRGB(255, 246, 232) },
		noite = {
			luz = {
				Brightness = 2.6, ExposureCompensation = 0.35,
				Ambient = Color3.fromRGB(84, 82, 108), OutdoorAmbient = Color3.fromRGB(96, 108, 164),
				ColorShift_Top = Color3.new(), EnvironmentDiffuseScale = 0.6,
			},
			ar = {
				Offset = 0, Glare = 0, Haze = 1,
				Color = Color3.fromRGB(76, 88, 140), Decay = Color3.fromRGB(34, 38, 74),
			},
			nuvens = { Color = Color3.fromRGB(70, 78, 112) },
		},
	},
	Portao = {
		luz = {
			ClockTime = 0, GeographicLatitude = 0, Brightness = 1.6, ExposureCompensation = 0.2,
			Ambient = Color3.fromRGB(66, 66, 96), OutdoorAmbient = Color3.fromRGB(66, 72, 114),
			ColorShift_Top = Color3.new(),
			EnvironmentDiffuseScale = 0.3, EnvironmentSpecularScale = 1, ShadowSoftness = 0.2,
		},
		avancada = {},
		ar = {
			Density = 0.28, Offset = 0, Glare = 0, Haze = 1.5,
			Color = Color3.fromRGB(70, 80, 140), Decay = Color3.fromRGB(30, 32, 70),
		},
		arSempre = true,
		brilho = { Intensity = 0.5, Size = 20, Threshold = 1.6 },
		cor = { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) },
		raios = 0,
	},
}
CENAS.Taverna = table.clone(CENAS.Portao)
CENAS.Taverna.luz = table.clone(CENAS.Portao.luz)
CENAS.Taverna.luz.Ambient = Color3.fromRGB(72, 62, 64)
CENAS.Taverna.luz.OutdoorAmbient = Color3.fromRGB(60, 46, 44)

local cena = "Mapa"
-- Até as opções chegarem vale o nível médio
local opcoes = { avancada = false, sombras = true, reflexos = false, brilho = true, ceu = true, desfoque = false }

local function por(alvo: Instance, valores: Valores)
	for nome, valor in valores do
		if (alvo :: any)[nome] ~= valor then
			(alvo :: any)[nome] = valor
		end
	end
end

-- O efeito que o place já tem, ou um novo
local function efeito(classe: string, pai: Instance): Instance
	local achado = pai:FindFirstChildOfClass(classe)
	if not achado then
		achado = Instance.new(classe);
		(achado :: Instance).Parent = pai
	end
	return achado :: Instance
end

-- 0 = dia, 1 = noite; muda aos poucos no nascer e no pôr do sol
local function escuro(hora: number): number
	return math.clamp(math.max(hora - 17, 7 - hora) / 1.6, 0, 1)
end

-- "de" com os valores de "para" misturados nele
local function misturar(de: Valores, para: Valores, quanto: number): Valores
	local novo = table.clone(de)
	for nome, valor in para do
		local antes = de[nome]
		novo[nome] = if typeof(valor) == "Color3" then antes:Lerp(valor, quanto) else antes + (valor - antes) * quanto
	end
	return novo
end

local function aplicar()
	local clima = CENAS[cena]
	por(Lighting, { GlobalShadows = opcoes.sombras })
	local luz = table.clone(clima.luz)
	if opcoes.avancada then
		for nome, valor in clima.avancada do
			luz[nome] = valor
		end
	end
	if not opcoes.reflexos then
		luz.EnvironmentSpecularScale = 0.3
	end
	local doAr, dasNuvens, raios = clima.ar, clima.nuvens or {}, clima.raios
	local noite, hora = clima.noite, workspace:GetAttribute(Iluminacao.HORA)
	if noite and type(hora) == "number" then
		local quanto = escuro(hora)
		luz = misturar(luz, noite.luz, quanto)
		luz.ClockTime = hora
		doAr, dasNuvens = misturar(doAr, noite.ar, quanto), misturar(dasNuvens, noite.nuvens, quanto)
		raios *= 1 - quanto
	end
	por(Lighting, luz)

	local ar = efeito("Atmosphere", Lighting)
	por(ar, doAr)
	if not opcoes.ceu and not clima.arSempre then
		por(ar, { Density = 0.18, Haze = 0, Glare = 0 })
	end
	por(efeito("BloomEffect", Lighting), clima.brilho)
	por(efeito("BloomEffect", Lighting), { Enabled = opcoes.brilho })
	por(efeito("SunRaysEffect", Lighting), { Enabled = opcoes.brilho and raios > 0, Intensity = raios, Spread = 0.6 })
	por(efeito("ColorCorrectionEffect", Lighting), clima.cor)
	local desfoque = efeito("DepthOfFieldEffect", Lighting)
	por(desfoque, { Enabled = opcoes.desfoque and clima.desfoque ~= nil })
	por(desfoque, clima.desfoque or {})
	local nuvens = efeito("Clouds", workspace.Terrain)
	por(nuvens, { Enabled = opcoes.ceu and clima.nuvens ~= nil })
	por(nuvens, dasNuvens)
end

-- O servidor também carrega este módulo (ComandosAdm), mas não mexe na luz
if RunService:IsClient() then
	workspace:GetAttributeChangedSignal(Iluminacao.HORA):Connect(aplicar)
end

-- Um clarão na tela inteira, por cima do clima da cena e só por um instante (explosões). "forca" de 0 a 1; segue a opção
-- "Brilho e raios de sol". Os efeitos dele ficam na câmera, para não se misturar com os da cena
local claro: { cor: ColorCorrectionEffect, brilho: BloomEffect }? = nil
local quantoClaro = 0

function Iluminacao.clarao(forca: number)
	if not opcoes.brilho or forca <= quantoClaro then
		return
	end
	local parado = quantoClaro <= 0
	quantoClaro = math.min(forca, 1)
	if not claro then
		claro = { cor = Instance.new("ColorCorrectionEffect"), brilho = Instance.new("BloomEffect") }
	end
	if not parado then
		return
	end
	local cor, brilho = (claro :: any).cor, (claro :: any).brilho
	local conexao: RBXScriptConnection
	conexao = RunService.PreRender:Connect(function(dt)
		local camera = workspace.CurrentCamera
		cor.Parent, brilho.Parent = camera, camera
		cor.Brightness, cor.Contrast = 0.1 * quantoClaro, 0.12 * quantoClaro
		cor.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 226, 190), quantoClaro)
		brilho.Intensity, brilho.Size, brilho.Threshold = 0.9 * quantoClaro, 40, 1.3
		quantoClaro *= math.exp(-6 * dt)
		if quantoClaro < 0.02 then
			quantoClaro = 0
			cor.Parent, brilho.Parent = nil, nil
			conexao:Disconnect()
		end
	end)
end

function Iluminacao.cena(nome: string)
	cena = nome
	aplicar()
end

function Iluminacao.configurar(novas: typeof(opcoes))
	opcoes = novas
	aplicar()
end

return Iluminacao
