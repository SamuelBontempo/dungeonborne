--!strict
-- Peças de interface dos menus (inicial e do jogo), no estilo de blocos: quadros, textos e botões.

local TweenService = game:GetService("TweenService")

local Blocos = {}

export type Cores = { base: Color3, foco: Color3, lado: Color3 }
export type Botao = {
	botao: TextButton,
	face: Frame,
	lado: Frame,
	fundura: number,
	cores: Cores,
	emFoco: boolean,
}

Blocos.TEXTO = Color3.fromHex("FFF4E0")
Blocos.ESCURO = Color3.fromHex("0B0B12")
Blocos.BRASA = { base = Color3.fromHex("E8651F"), foco = Color3.fromHex("FF8A35"), lado = Color3.fromHex("8A2F12") } :: Cores
Blocos.PEDRA = { base = Color3.fromHex("3A3D50"), foco = Color3.fromHex("4D5169"), lado = Color3.fromHex("1F212E") } :: Cores
Blocos.MADEIRA = { base = Color3.fromHex("6B4226"), foco = Color3.fromHex("8A5832"), lado = Color3.fromHex("3A2214") } :: Cores

function Blocos.quadro(pai: Instance, nome: string, posicao: UDim2, tamanho: UDim2, cor: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = nome
	f.Position = posicao
	f.Size = tamanho
	f.BackgroundColor3 = cor
	f.BorderSizePixel = 0
	f.Parent = pai
	return f
end

function Blocos.texto(pai: Instance, nome: string, conteudo: string, tamanho: number): TextLabel
	local rotulo = Instance.new("TextLabel")
	rotulo.Name = nome
	rotulo.BackgroundTransparency = 1
	rotulo.Size = UDim2.fromScale(1, 1)
	rotulo.Font = Enum.Font.Arcade
	rotulo.Text = conteudo
	rotulo.TextColor3 = Blocos.TEXTO
	rotulo.TextSize = tamanho
	rotulo.Parent = pai
	return rotulo
end

-- Faixa clara em cima e escura embaixo, para a face parecer um bloco
function Blocos.relevo(face: Frame, espessura: number)
	local claro = Blocos.quadro(face, "Claro", UDim2.new(), UDim2.new(1, 0, 0, espessura), Color3.new(1, 1, 1))
	claro.BackgroundTransparency = 0.6
	local escuro = Blocos.quadro(face, "Escuro", UDim2.new(0, 0, 1, -espessura), UDim2.new(1, 0, 0, espessura), Color3.new())
	escuro.BackgroundTransparency = 0.75
end

-- O foco do controle já aparece no próprio botão
function Blocos.semMoldura(botao: GuiButton)
	local vazio = Instance.new("Frame")
	vazio.BackgroundTransparency = 1
	botao.SelectionImageObject = vazio
end

local function animarFace(dados: Botao)
	TweenService:Create(dados.face, TweenInfo.new(0.12, Enum.EasingStyle.Quad), {
		BackgroundColor3 = if dados.emFoco then dados.cores.foco else dados.cores.base,
		Position = UDim2.fromOffset(0, if dados.emFoco then -math.min(5, dados.fundura) else 0),
	}):Play()
end

-- Botão em forma de bloco: a face fica acima do lado escuro e afunda no clique.
-- Enquanto podeUsar devolver false, ele não reage ao mouse.
function Blocos.botao(pai: Instance, nome: string, largura: number, altura: number, fundura: number, cores: Cores, podeUsar: () -> boolean): Botao
	local botao = Instance.new("TextButton")
	botao.Name = nome
	botao.Size = UDim2.fromOffset(largura, altura + fundura)
	botao.BackgroundTransparency = 1
	botao.Text = ""
	botao.AutoButtonColor = false
	Blocos.semMoldura(botao)
	botao.Parent = pai

	Blocos.quadro(botao, "Contorno", UDim2.fromOffset(-5, -5), UDim2.new(1, 10, 1, 10), Blocos.ESCURO)
	local lado = Blocos.quadro(botao, "Lado", UDim2.fromOffset(0, fundura), UDim2.fromOffset(largura, altura), cores.lado)
	local face = Blocos.quadro(botao, "Face", UDim2.new(), UDim2.fromOffset(largura, altura), cores.base)
	Blocos.relevo(face, 5)

	local dados: Botao = { botao = botao, face = face, lado = lado, fundura = fundura, cores = cores, emFoco = false }
	local function focar(emFoco: boolean)
		if podeUsar() then
			dados.emFoco = emFoco
			animarFace(dados)
		end
	end
	botao.MouseEnter:Connect(function()
		focar(true)
	end)
	botao.MouseLeave:Connect(function()
		focar(false)
	end)
	botao.SelectionGained:Connect(function()
		focar(true)
	end)
	botao.SelectionLost:Connect(function()
		focar(false)
	end)
	botao.MouseButton1Down:Connect(function()
		if podeUsar() then
			TweenService:Create(face, TweenInfo.new(0.05), { Position = UDim2.fromOffset(0, fundura - 2) }):Play()
		end
	end)
	botao.MouseButton1Up:Connect(function()
		focar(dados.emFoco)
	end)
	return dados
end

function Blocos.pintar(dados: Botao, cores: Cores)
	dados.cores = cores
	dados.lado.BackgroundColor3 = cores.lado
	animarFace(dados)
end

function Blocos.soltar(dados: Botao)
	dados.emFoco = false
	animarFace(dados)
end

return Blocos
