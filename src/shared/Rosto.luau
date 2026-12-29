--!strict
-- Rosto: mexe nos traços do rosto escolhido (SurfaceGui na Head) sem trocar o desenho dele. Cada quadro recebe
-- uma Expressao e leva olhos, sobrancelhas e boca até ela, sempre partindo do original; o piscar é por conta
-- própria. Vale para qualquer rosto com as peças de sempre: Eye_1 e Eye_2 (ou Wink_Top e Wink_Bot), Brow_L e
-- Brow_R, Mouth_Center e, se houver, Mouth_L, Mouth_R, Teeth e Lip_Shade. Quem escolhe a expressão no jogo é o
-- Expressao (cliente); no menu inicial o herói só pisca.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rosto = {}

-- Medidas em pixels da tela do rosto (250 x 250). Esquerda e direita são as de quem olha
export type Expressao = {
	olhoE: number, olhoD: number, -- abertura: 0 fechado, 1 normal, 1.2 arregalado
	aperto: number, -- 0 a 1: olhos espremidos, > <
	cenho: number, -- graus: positivo é bravo, negativo é aflito
	sobe: number, -- sobrancelhas para cima
	boca: number, -- 0 = a boca do rosto escolhido, 1 = a boca descrita abaixo
	largura: number, altura: number,
	dentes: number, -- 0 sem dentes, 0.3 só os de cima, 1 cerrados
	canto: number, -- -1 para baixo, 1 sorriso
}

Rosto.NEUTRO = {
	olhoE = 1, olhoD = 1, aperto = 0, cenho = 0, sobe = 0, boca = 0, largura = 30, altura = 6, dentes = 0, canto = 0,
} :: Expressao

local PISCAR_DE, PISCAR_ATE = 2.4, 5.8 -- segundos entre uma piscada e outra
local FECHA, FECHADO, ABRE = 0.06, 0.03, 0.11 -- segundos de cada parte da piscada
local DUPLA = 0.18 -- chance de piscar duas vezes seguidas

local DENTE = Color3.fromHex("FFFAF0")
local FUNDO_BOCA = Color3.fromHex("5A2A22")
local PALPEBRA = 6 -- espessura do olho fechado

type Base = { x: number, y: number, l: number, a: number, giro: number, cor: Color3 }
type Traco = { gui: Frame, base: Base, ultimo: { number }, cor: Color3? }
type Olho = {
	lado: number, -- -1 = o da esquerda de quem olha
	x: number, y: number,
	globo: Traco?, brilho: Traco?, -- nil no olho que o rosto já traz fechado
	cima: Traco, baixo: Traco, -- as duas metades da pálpebra
}
type Estado = {
	rosto: SurfaceGui, atual: { [string]: number }, piscada: number, espera: number,
	olhos: { Olho }, sobrancelhas: { Traco }, centro: Traco?, cantos: { Traco },
	dentes: Traco?, risco: Traco?, sombra: Traco?,
}

local estados: { [Model]: Estado } = setmetatable({}, { __mode = "k" }) :: any

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function suave(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function medir(quadro: Frame, cor: Color3?): Base
	return {
		x = quadro.Position.X.Offset, y = quadro.Position.Y.Offset,
		l = quadro.Size.X.Offset, a = quadro.Size.Y.Offset,
		giro = quadro.Rotation, cor = cor or quadro.BackgroundColor3,
	}
end

-- Só escreve o que mudou, em meios pixels: mexer na SurfaceGui faz o Roblox desenhá-la de novo
local function por(traco: Traco, x: number, y: number, l: number, a: number, giro: number)
	local gui, ultimo = traco.gui, traco.ultimo
	local visivel = l >= 1 and a >= 1
	if gui.Visible ~= visivel then
		gui.Visible = visivel
	end
	if not visivel then
		return
	end
	x, y, l, a, giro = math.round(x * 2) / 2, math.round(y * 2) / 2, math.round(l * 2) / 2, math.round(a * 2) / 2, math.round(giro)
	if ultimo[1] ~= x or ultimo[2] ~= y then
		ultimo[1], ultimo[2] = x, y
		gui.Position = UDim2.fromOffset(x, y)
	end
	if ultimo[3] ~= l or ultimo[4] ~= a then
		ultimo[3], ultimo[4] = l, a
		gui.Size = UDim2.fromOffset(l, a)
	end
	if ultimo[5] ~= giro then
		ultimo[5] = giro
		gui.Rotation = giro
	end
end

local function pintar(traco: Traco, cor: Color3)
	if traco.cor ~= cor then
		traco.cor = cor
		traco.gui.BackgroundColor3 = cor
	end
end

local function criar(tela: Instance, nome: string, cor: Color3, quina: number): Traco
	local gui = Instance.new("Frame")
	gui.Name = nome
	gui:SetAttribute("Expressao", true)
	gui.AnchorPoint = Vector2.new(0.5, 0.5)
	gui.BorderSizePixel = 0
	gui.BackgroundColor3 = cor
	gui.Visible = false
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(quina, 0)
	canto.Parent = gui
	gui.Parent = tela
	return { gui = gui, base = { x = 0, y = 0, l = 0, a = 0, giro = 0, cor = cor }, ultimo = {} }
end

local function ligar(rosto: SurfaceGui): Estado?
	local tela = rosto:FindFirstChild("FaceCanvas")
	if not tela then
		return nil
	end
	-- Cópia de um personagem que já estava com expressão: joga fora o que foi acrescentado
	for _, item in tela:GetChildren() do
		if item:GetAttribute("Expressao") then
			item:Destroy()
		end
	end
	-- As medidas saem do original no CustomizationAssets, porque a cópia pode ter sido feita no meio de uma careta
	local original: Instance = tela
	local pasta = ReplicatedStorage:FindFirstChild("CustomizationAssets")
	local rostos = pasta and pasta:FindFirstChild("Faces")
	local item = rostos and rostos:FindFirstChild(tostring(rosto:GetAttribute("AppearanceItem")))
	local desenho = item and item:FindFirstChildWhichIsA("SurfaceGui", true)
	original = desenho and desenho:FindFirstChild("FaceCanvas") or tela

	local function traco(nome: string, pai: Instance?, paiOriginal: Instance?): Traco?
		local gui = (pai or tela):FindFirstChild(nome)
		if not gui or not gui:IsA("Frame") then
			return nil
		end
		local molde = (paiOriginal or original):FindFirstChild(nome)
		return { gui = gui, base = medir(if molde and molde:IsA("Frame") then molde else gui), ultimo = {} }
	end

	local olhos: { Olho } = {}
	for _, nome in { "Eye_1", "Eye_2" } do
		local globo = traco(nome)
		if globo then
			local cor = globo.base.cor
			table.insert(olhos, {
				lado = if globo.base.x < 125 then -1 else 1, x = globo.base.x, y = globo.base.y, globo = globo,
				brilho = traco("Highlight", globo.gui, original:FindFirstChild(nome)),
				cima = criar(tela, "Palpebra", cor, 0.5), baixo = criar(tela, "Palpebra", cor, 0.5),
			})
		end
	end
	local cima, baixo = traco("Wink_Top"), traco("Wink_Bot")
	if cima and baixo then
		local x = (cima.base.x + baixo.base.x) / 2
		table.insert(olhos, { lado = if x < 125 then -1 else 1, x = x, y = cima.base.y, cima = cima, baixo = baixo })
	end

	local sobrancelhas: { Traco } = {}
	for _, nome in { "Brow_L", "Brow_R" } do
		local sobrancelha = traco(nome)
		if sobrancelha then
			sobrancelha.gui.ZIndex = 2 -- por cima da pálpebra
			table.insert(sobrancelhas, sobrancelha)
		end
	end
	local centro = traco("Mouth_Center")
	local cantos: { Traco } = {}
	local dentes, risco: Traco? = traco("Teeth"), nil
	if centro then
		for _, nome in { "Mouth_L", "Mouth_R" } do
			local canto = traco(nome)
			if canto then
				table.insert(cantos, canto)
			end
		end
		-- Todo rosto passa a ter os dois cantos; os que faltavam começam sem tamanho
		for _, lado in { -1, 1 } do
			local tem = false
			for _, canto in cantos do
				tem = tem or (canto.base.x - centro.base.x) * lado > 0
			end
			if not tem then
				local novo = criar(tela, "CantoBoca", centro.base.cor, 0.5)
				novo.base.x = centro.base.x + lado * centro.base.l / 2
				novo.base.y = centro.base.y
				novo.base.a = 6
				table.insert(cantos, novo)
			end
		end
		if not dentes then
			local novos = criar(tela, "Dentes", DENTE, 0.3)
			novos.base.x, novos.base.y, novos.base.l = centro.base.x, centro.base.y, centro.base.l * 0.7
			dentes = novos
		end
		risco = criar(tela, "RiscoDentes", FUNDO_BOCA, 0)
	end
	return {
		rosto = rosto, atual = table.clone(Rosto.NEUTRO) :: any, piscada = -1,
		espera = PISCAR_DE + math.random() * (PISCAR_ATE - PISCAR_DE),
		olhos = olhos, sobrancelhas = sobrancelhas, centro = centro, cantos = cantos,
		dentes = dentes, risco = risco, sombra = traco("Lip_Shade"),
	}
end

-- Quanto o olho está fechado por causa da piscada, de 0 a 1. "relogio" guarda { piscada, espera }
local function andarPiscada(relogio: any, dt: number): number
	if relogio.piscada < 0 then
		relogio.espera -= dt
		if relogio.espera > 0 then
			return 0
		end
		relogio.piscada = 0
	end
	relogio.piscada += dt
	local t = relogio.piscada
	if t >= FECHA + FECHADO + ABRE then
		relogio.piscada = -1
		relogio.espera = if math.random() < DUPLA then 0.08 else PISCAR_DE + math.random() * (PISCAR_ATE - PISCAR_DE)
		return 0
	end
	return suave(0, FECHA, t) * (1 - suave(FECHA + FECHADO, FECHA + FECHADO + ABRE, t))
end

-- Piscada para quem não tem SurfaceGui (o retrato do menu, em bloquinhos)
function Rosto.piscadas(): (dt: number) -> number
	local relogio = { piscada = -1, espera = PISCAR_DE }
	return function(dt: number): number
		return andarPiscada(relogio, dt)
	end
end

-- "sorrindo" 1 = o olho que o rosto já traz fechado fica como no desenho; 0 = vira um traço reto
local function desenharOlho(olho: Olho, abertura: number, aperto: number, sorrindo: number)
	local globo = olho.globo
	-- Metades da pálpebra espremidas: as pontas se juntam do lado do nariz
	local giroAperto = -olho.lado * 26
	if not globo then
		for i, metade in { olho.cima, olho.baixo } do
			local base, sinal = metade.base, if i == 1 then 1 else -1
			por(metade, lerp(base.x, olho.x, aperto), lerp(base.y + 7 * (1 - sorrindo), olho.y + 2 - sinal * 5, aperto),
				lerp(base.l, 26, aperto), base.a, lerp(base.giro * sorrindo, sinal * giroAperto, aperto))
		end
		return
	end

	local base = globo.base
	abertura = math.max(abertura, 0) * (1 - aperto)
	local altura = base.a * abertura
	-- Fecha de cima para baixo: o pé do olho quase não sai do lugar
	local pe = base.y + base.a / 2 - (1 - math.min(abertura, 1)) * base.a * 0.22
	if abertura > 1 then
		pe = base.y + altura / 2
	end
	local topo = pe - altura
	local mostra = if altura > PALPEBRA then 1 else 0
	por(globo, base.x, pe - altura / 2, base.l * mostra, altura * mostra, base.giro)
	local brilho = olho.brilho
	if brilho then
		local b = brilho.base
		local cabe = suave(0.3, 0.6, abertura)
		por(brilho, b.x, b.y * math.min(abertura, 1), b.l * cabe, b.a * cabe * math.min(abertura + 0.15, 1), 0)
	end
	-- A pálpebra aparece quando o olho começa a cair e vira o próprio olho quando ele fecha
	local peso = suave(0.86, 0.6, abertura)
	local largura = lerp(lerp(base.l - 2, base.l + 6, peso), 26, aperto)
	local y = math.min(topo + PALPEBRA / 2, pe - PALPEBRA / 2)
	local existe = if peso > 0 then 1 else 0
	por(olho.cima, base.x, lerp(y, base.y - 3, aperto), largura * existe, lerp(PALPEBRA, 7, aperto), giroAperto * aperto)
	por(olho.baixo, base.x, lerp(y, base.y + 7, aperto), if aperto > 0.02 then largura else 0, lerp(PALPEBRA, 7, aperto), -giroAperto * aperto)
end

local function desenharBoca(estado: Estado, e: Expressao)
	local centro = estado.centro
	if not centro then
		return
	end
	local peso, base = e.boca, centro.base
	local x = lerp(base.x, 125, peso)
	local largura, altura = lerp(base.l, e.largura, peso), lerp(base.a, e.altura, peso)
	-- Abre mais para baixo do que para cima
	local y = lerp(base.y, 181 + (e.altura - 6) * 0.3, peso)
	por(centro, x, y, largura, altura, base.giro)
	pintar(centro, base.cor:Lerp(base.cor:Lerp(FUNDO_BOCA, suave(6, 14, e.altura)), peso))

	for _, canto in estado.cantos do
		local b = canto.base
		local lado = if b.x < base.x then -1 else 1
		por(canto, lerp(b.x, 125 + lado * (e.largura / 2 - 1), peso), lerp(b.y, y - 3 * e.canto, peso),
			lerp(b.l, 11 * math.min(math.abs(e.canto) * 2, 1), peso), b.a, lerp(b.giro, -lado * 32 * e.canto, peso))
		pintar(canto, centro.cor or base.cor)
	end

	local dentes, risco = estado.dentes, estado.risco
	if dentes and risco then
		local b = dentes.base
		local cabe = math.max(e.altura - 6, 0)
		local alturaDentes = lerp(b.a, cabe * e.dentes, peso)
		local topo = lerp(b.y - b.a / 2, y - altura / 2 + 3, peso)
		if alturaDentes < 2 then
			alturaDentes = 0
		end
		por(dentes, x, topo + alturaDentes / 2, lerp(b.l, e.largura - lerp(12, 7, e.dentes), peso), alturaDentes, 0)
		local cerrados = suave(0.75, 0.95, e.dentes * peso)
		por(risco, x, topo + alturaDentes / 2, if cerrados > 0 then e.largura - 7 else 0, 2 * cerrados, 0)
	end
	local sombra = estado.sombra
	if sombra then
		local b = sombra.base
		por(sombra, b.x, b.y + math.max(y + altura / 2 - (base.y + base.a / 2), 0), b.l, b.a, b.giro)
	end
end

-- "expressao" nil = o rosto de sempre. "rapidez" é a velocidade com que ele chega lá (por segundo)
function Rosto.atualizar(personagem: Model, expressao: Expressao?, rapidez: number, dt: number)
	local estado = estados[personagem]
	local cabeca = personagem:FindFirstChild("Head")
	if not cabeca then
		return
	end
	if not estado or estado.rosto.Parent ~= cabeca then
		-- Entrou agora ou trocou de rosto
		local rosto = cabeca:FindFirstChildWhichIsA("SurfaceGui")
		local novo = rosto and ligar(rosto)
		if not novo then
			return
		end
		estado = novo
		estados[personagem] = novo
	end

	local alvo, atual = (expressao or Rosto.NEUTRO) :: any, estado.atual
	local passo = 1 - math.exp(-rapidez * dt)
	for campo, valor in alvo do
		atual[campo] += (valor - atual[campo]) * passo
	end
	local e = atual :: any
	-- Espremido ou fechado, não há o que piscar
	local fechado = andarPiscada(estado, dt)
	local aperto = suave(0.02, 0.98, e.aperto)
	for _, olho in estado.olhos do
		desenharOlho(olho, (if olho.lado < 0 then e.olhoE else e.olhoD) * (1 - fechado), aperto, 1 - e.boca)
	end
	for _, sobrancelha in estado.sobrancelhas do
		local b = sobrancelha.base
		local lado = if b.x < 125 then -1 else 1
		-- Passa do limite e viraria um "V" caricato; o rosto que já nasce bravo tem menos para onde ir
		local giro = math.clamp(b.giro - lado * e.cenho, -28, 28)
		por(sobrancelha, b.x - lado * math.max(e.cenho, 0) * 0.15, b.y - e.sobe + fechado * 1.5, b.l, b.a, giro)
	end
	desenharBoca(estado, e)
end

return Rosto
