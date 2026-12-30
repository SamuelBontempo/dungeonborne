--!strict
-- IconeArma: transforma o que está nas mãos em um desenho de quadradinhos para o HUD. O desenho sai do
-- próprio modelo de Equipamentos, então arma ou escudo novo não precisa de ícone. Sem nada nas mãos, são
-- dois punhos enfaixados.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any

local AMOSTRAS = 3 -- por lado de cada quadradinho
local CHEIO = 4 -- amostras (de 9) que acendem um quadradinho
local CONTORNO = Color3.fromHex("17131F")

export type Desenho = { [number]: { [number]: Color3 } } -- [y][x], a partir de 0; vazio = nil
type Peca = { cf: CFrame, tamanho: Vector3, cor: Color3 }
-- Onde a camada fica no desenho, em partes do lado; "giro" em graus, "tras" = de que lado se olha
type Lugar = { x: number, y: number, tamanho: number, giro: number, tras: Vector3 }

-- Ponta para a esquerda: no canto de cima à direita fica a tecla
local ESPADA: Lugar = { x = 0.5, y = 0.5, tamanho = 1, giro = -45, tras = Vector3.new(0.15, 0, -1) }
local ESCUDO: Lugar = { x = 0.5, y = 0.5, tamanho = 0.94, giro = 0, tras = Vector3.new(0, 0.1, -1) }
-- Com os dois, a espada passa por trás do escudo e sobram a ponta e o cabo
local ESCUDO_FRENTE: Lugar = { x = 0.5, y = 0.57, tamanho = 0.7, giro = 0, tras = ESCUDO.tras }

local IconeArma = {}

-- O punho direito de quem olha; o outro é o espelho dele
local PUNHO = {
	".oo.oo.oo.oo.",
	"offoffoffoffo",
	"offoffoffoffo",
	"oFFoFFoFFoFFo",
	"oppoppoppoppo",
	"opsopsopsopso",
	"opsopsopsopso",
	"odsodsodsodso",
	"ooooooooooopo",
	"oppppppppoppo",
	"opsssssssopso",
	"odddddddopsso",
	".ooooooosssdo",
	"..osssssssdo.",
	"..offffffFFo.",
	"..oFFFFFFFFo.",
	"..offffffFFo.",
	"..oFFFFFFFFo.",
	"...oooooooo..",
}
local CORES_PUNHO = {
	o = CONTORNO,
	p = Color3.fromHex("DDA37C"), s = Color3.fromHex("BF8260"), d = Color3.fromHex("935C42"), -- pele
	f = Color3.fromHex("E4D6B4"), F = Color3.fromHex("AD9A74"), -- faixa
}

-- Um mais alto que o outro, no meio do desenho
local function punhos(desenho: Desenho, lado: number)
	local largura, altura, desnivel = #PUNHO[1], #PUNHO, 4
	local topo = (lado - altura - desnivel) // 2
	for linha, letras in PUNHO do
		for coluna = 1, largura do
			local cor = CORES_PUNHO[string.sub(letras, coluna, coluna)]
			if cor then
				desenho[topo + desnivel + linha - 1][lado // 2 + coluna - 1] = cor
				desenho[topo + linha - 1][lado // 2 - coluna] = cor
			end
		end
	end
end

local function pecasDe(id: string): { Peca }?
	local item = Itens.obter(id)
	local pasta = ReplicatedStorage:FindFirstChild("Equipamentos")
	local modelo = item and item.modelo and pasta and pasta:FindFirstChild(item.modelo)
	if not modelo then
		return nil
	end
	local pecas: { Peca } = {}
	for _, peca in modelo:GetDescendants() do
		if peca:IsA("BasePart") and peca.Transparency < 0.5 then
			table.insert(pecas, { cf = peca.CFrame, tamanho = peca.Size, cor = peca.Color })
		end
	end
	return pecas
end

-- Desenha as peças por cima do que já existe, com um contorno escuro em volta
local function pintar(desenho: Desenho, lado: number, pecas: { Peca }, lugar: Lugar)
	-- Eixos de quem olha
	local tras = lugar.tras.Unit
	local direita = Vector3.yAxis:Cross(tras).Unit
	local cima = tras:Cross(direita)
	local giro = math.rad(lugar.giro)
	direita, cima = direita * math.cos(giro) + cima * math.sin(giro), cima * math.cos(giro) - direita * math.sin(giro)

	-- Quanto cada peça ocupa na vista
	local limites = {}
	local menorX, menorY, maiorX, maiorY = math.huge, math.huge, -math.huge, -math.huge
	for i, peca in pecas do
		local cf, meio = peca.cf, peca.tamanho / 2
		local x, y = cf.Position:Dot(direita), cf.Position:Dot(cima)
		local eixoX, eixoY, eixoZ = cf.XVector * meio.X, cf.YVector * meio.Y, cf.ZVector * meio.Z
		local largura = math.abs(eixoX:Dot(direita)) + math.abs(eixoY:Dot(direita)) + math.abs(eixoZ:Dot(direita))
		local altura = math.abs(eixoX:Dot(cima)) + math.abs(eixoY:Dot(cima)) + math.abs(eixoZ:Dot(cima))
		limites[i] = { x - largura, y - altura, x + largura, y + altura }
		menorX, menorY = math.min(menorX, x - largura), math.min(menorY, y - altura)
		maiorX, maiorY = math.max(maiorX, x + largura), math.max(maiorY, y + altura)
	end

	-- Amostras: a peça mais perto de quem olha fica com cada uma. Sobra um quadradinho para o contorno
	local passo = math.max(maiorX - menorX, maiorY - menorY) / ((lado - 2) * lugar.tamanho * AMOSTRAS)
	local total = lado * AMOSTRAS
	local esquerda = (menorX + maiorX) / 2 - lugar.x * total * passo
	local topo = (menorY + maiorY) / 2 + lugar.y * total * passo
	local fundura: { [number]: number } = {}
	local cores: { [number]: Color3 } = {}
	local luz = (tras + cima * 0.8 - direita * 0.5).Unit
	for i, peca in pecas do
		local limite, cf, meio = limites[i], peca.cf, peca.tamanho / 2
		-- Uma cor por face, mais clara de frente para a luz
		local eixos = { cf.XVector, cf.YVector, cf.ZVector }
		local metades = { meio.X, meio.Y, meio.Z }
		local tons = {}
		for eixo, vetor in eixos do
			local para = vetor:Dot(tras)
			local claro = 0.72 + 0.42 * math.max((if para < 0 then -vetor else vetor):Dot(luz), 0)
			tons[eixo] = Color3.new(math.min(peca.cor.R * claro, 1), math.min(peca.cor.G * claro, 1), math.min(peca.cor.B * claro, 1))
		end
		for ay = math.max(math.floor((topo - limite[4]) / passo), 0), math.min(math.ceil((topo - limite[2]) / passo), total - 1) do
			for ax = math.max(math.floor((limite[1] - esquerda) / passo), 0), math.min(math.ceil((limite[3] - esquerda) / passo), total - 1) do
				local ponto = direita * (esquerda + (ax + 0.5) * passo) + cima * (topo - (ay + 0.5) * passo) - cf.Position
				-- Entrada da linha de visão na caixa: a maior distância em que ela cruza um par de faces
				local entra, sai, face = -math.huge, math.huge, 1
				for eixo, vetor in eixos do
					local onde, anda = ponto:Dot(vetor), -tras:Dot(vetor)
					if math.abs(anda) < 1e-5 then
						if math.abs(onde) > metades[eixo] then
							entra = math.huge
						end
					else
						local a, b = (-metades[eixo] - onde) / anda, (metades[eixo] - onde) / anda
						if a > b then
							a, b = b, a
						end
						if a > entra then
							entra, face = a, eixo
						end
						sai = math.min(sai, b)
					end
				end
				local amostra = ay * total + ax
				if entra <= sai and entra < (fundura[amostra] or math.huge) then
					fundura[amostra], cores[amostra] = entra, tons[face]
				end
			end
		end
	end

	-- Cada quadradinho fica com a cor que mais aparece nele, sem misturar
	local cheios: Desenho = {}
	for y = 0, lado - 1 do
		cheios[y] = {}
		for x = 0, lado - 1 do
			local votos: { [Color3]: number } = {}
			local quantas, melhor, maisVotos = 0, CONTORNO, 0
			for sy = 0, AMOSTRAS - 1 do
				for sx = 0, AMOSTRAS - 1 do
					local cor = cores[(y * AMOSTRAS + sy) * total + x * AMOSTRAS + sx]
					if cor then
						quantas += 1
						votos[cor] = (votos[cor] or 0) + 1
						if votos[cor] > maisVotos then
							melhor, maisVotos = cor, votos[cor]
						end
					end
				end
			end
			if quantas >= CHEIO then
				cheios[y][x] = melhor
			end
		end
	end
	for y = 0, lado - 1 do
		for x = 0, lado - 1 do
			if cheios[y][x] then
				desenho[y][x] = cheios[y][x]
			elseif cheios[y][x - 1] or cheios[y][x + 1] or (cheios[y - 1] and cheios[y - 1][x]) or (cheios[y + 1] and cheios[y + 1][x]) then
				desenho[y][x] = CONTORNO
			end
		end
	end
end

-- "arma" e "escudo" são ids de Itens ou nil. "lado" de 26 para cima, por causa dos punhos. O desenho tem "lado" x "lado" quadradinhos
function IconeArma.desenhar(arma: string?, escudo: string?, lado: number): Desenho
	local desenho: Desenho = {}
	for y = 0, lado - 1 do
		desenho[y] = {}
	end
	local daArma = if arma then pecasDe(arma) else nil
	local doEscudo = if escudo then pecasDe(escudo) else nil
	if daArma then
		pintar(desenho, lado, daArma, ESPADA)
	end
	if doEscudo then
		pintar(desenho, lado, doEscudo, if daArma then ESCUDO_FRENTE else ESCUDO)
	end
	if not daArma and not doEscudo then
		punhos(desenho, lado)
	end
	return desenho
end

return IconeArma
