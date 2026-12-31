--!strict
-- Preferencias: tudo o que o jogador pode mudar nas configurações do menu do M, e as teclas do jogo.
-- O menu (TelaConfig), a validação e o que é salvo saem daqui. Opção nova = uma linha em OPCOES e
-- alguém que leia Ajustes.valor(id). Tecla nova = uma linha em TECLAS e um Teclas.aoApertar(id).
-- Não renomear ids sem necessidade: é por eles que a escolha fica salva.

local Preferencias = {}

export type Escolha = { id: string, nome: string }
export type Opcao = {
	id: string,
	secao: string,
	nome: string,
	ajuda: string,
	padrao: any,
	-- Barra: de "minimo" a "maximo", de "passo" em "passo"
	minimo: number?,
	maximo: number?,
	passo: number?,
	unidade: string?,
	-- Ou uma lista de escolhas
	escolhas: { Escolha }?,
	-- Quem decide é o nível dos gráficos (NIVEIS), a não ser em "Personalizado"
	doNivel: boolean?,
}
export type Tecla = { id: string, grupo: string, nome: string, padrao: string }
export type Dados = { opcoes: { [string]: any }, teclas: { [string]: string } }

Preferencias.ATRIBUTO = "Preferencias" -- no Player, em JSON

Preferencias.SECOES = {
	{ id = "Graficos", nome = "Gráficos" },
	{ id = "Audio", nome = "Áudio" },
	{ id = "Camera", nome = "Câmera" },
	{ id = "Jogabilidade", nome = "Jogabilidade" },
	{ id = "Interface", nome = "Interface" },
	{ id = "Teclas", nome = "Key-binds" },
}

local LIGA: { Escolha } = { { id = "Nao", nome = "Desligado" }, { id = "Sim", nome = "Ligado" } }
local MODO: { Escolha } = { { id = "Alternar", nome = "Alternar" }, { id = "Segurar", nome = "Segurar" } }

-- Níveis prontos dos gráficos, do mais leve ao mais bonito. Em "Automatico" quem escolhe um deles é o
-- Desempenho, medindo o aparelho do jogador. Opção de gráfico nova = uma linha em OPCOES com doNivel e o
-- valor dela em cada nível
Preferencias.NIVEIS = {
	{ id = "MuitoBaixo", nome = "Muito baixo", valores = {
		LuzAvancada = "Nao", Sombras = "Nao", Reflexos = "Nao", BrilhoLuz = "Nao", CeuNeblina = "Nao",
		Desfoque = "Nao", Particulas = "Poucas", DistanciaDetalhes = 40,
	} },
	{ id = "Baixo", nome = "Baixo", valores = {
		LuzAvancada = "Nao", Sombras = "Sim", Reflexos = "Nao", BrilhoLuz = "Nao", CeuNeblina = "Nao",
		Desfoque = "Nao", Particulas = "Poucas", DistanciaDetalhes = 70,
	} },
	{ id = "Medio", nome = "Médio", valores = {
		LuzAvancada = "Nao", Sombras = "Sim", Reflexos = "Nao", BrilhoLuz = "Sim", CeuNeblina = "Sim",
		Desfoque = "Nao", Particulas = "Normais", DistanciaDetalhes = 100,
	} },
	{ id = "Alto", nome = "Alto", valores = {
		LuzAvancada = "Sim", Sombras = "Sim", Reflexos = "Sim", BrilhoLuz = "Sim", CeuNeblina = "Sim",
		Desfoque = "Nao", Particulas = "Normais", DistanciaDetalhes = 100,
	} },
	{ id = "Ultra", nome = "Ultra", valores = {
		LuzAvancada = "Sim", Sombras = "Sim", Reflexos = "Sim", BrilhoLuz = "Sim", CeuNeblina = "Sim",
		Desfoque = "Sim", Particulas = "Muitas", DistanciaDetalhes = 150,
	} },
}

local QUALIDADES: { Escolha } = { { id = "Automatico", nome = "Automático" } }
for _, nivel in Preferencias.NIVEIS do
	table.insert(QUALIDADES, { id = nivel.id, nome = nivel.nome })
end
table.insert(QUALIDADES, { id = "Personalizado", nome = "Personalizado" })

Preferencias.OPCOES = {
	{ id = "Graficos", secao = "Graficos", nome = "Qualidade", ajuda = "Automático: o jogo mede o seu aparelho e escolhe", padrao = "Automatico", escolhas = QUALIDADES },
	{ id = "LuzAvancada", secao = "Graficos", nome = "Iluminação avançada", ajuda = "Tochas e lampiões fazem sombra; é o que mais pesa", padrao = "Sim", escolhas = LIGA, doNivel = true },
	{ id = "Sombras", secao = "Graficos", nome = "Sombras do sol", ajuda = "Desligar alivia bastante um computador fraco", padrao = "Sim", escolhas = LIGA, doNivel = true },
	{ id = "Reflexos", secao = "Graficos", nome = "Reflexos", ajuda = "O céu na água e no metal", padrao = "Sim", escolhas = LIGA, doNivel = true },
	{ id = "BrilhoLuz", secao = "Graficos", nome = "Brilho e raios de sol", ajuda = "O halo em volta do fogo e do sol", padrao = "Sim", escolhas = LIGA, doNivel = true },
	{ id = "CeuNeblina", secao = "Graficos", nome = "Nuvens e neblina", ajuda = "O ar que clareia as colinas ao longe", padrao = "Sim", escolhas = LIGA, doNivel = true },
	{ id = "Desfoque", secao = "Graficos", nome = "Desfoque ao longe", ajuda = "Suaviza o que está muito distante", padrao = "Nao", escolhas = LIGA, doNivel = true },
	{ id = "Particulas", secao = "Graficos", nome = "Partículas", ajuda = "Fogo, fagulhas, fumaça e poeira no ar", padrao = "Normais", escolhas = { { id = "Poucas", nome = "Poucas" }, { id = "Normais", nome = "Normais" }, { id = "Muitas", nome = "Muitas" } }, doNivel = true },
	{ id = "DistanciaDetalhes", secao = "Graficos", nome = "Distância dos detalhes", ajuda = "Até onde aparecem as peças pequenas do mapa", padrao = 100, minimo = 40, maximo = 150, passo = 10, unidade = "%", doNivel = true },

	{ id = "VolumeGeral", secao = "Audio", nome = "Volume geral", ajuda = "Todos os sons do jogo", padrao = 100, minimo = 0, maximo = 100, passo = 5, unidade = "%" },
	{ id = "VolumeMusica", secao = "Audio", nome = "Música", ajuda = "Trilha sonora", padrao = 100, minimo = 0, maximo = 100, passo = 5, unidade = "%" },
	{ id = "VolumeEfeitos", secao = "Audio", nome = "Efeitos", ajuda = "Passos, pulos e combate", padrao = 100, minimo = 0, maximo = 100, passo = 5, unidade = "%" },
	{ id = "SilenciarFora", secao = "Audio", nome = "Silenciar em segundo plano", ajuda = "Corta o som quando você troca de janela", padrao = "Nao", escolhas = LIGA },

	{ id = "Sensibilidade", secao = "Camera", nome = "Sensibilidade do mouse", ajuda = "Rapidez com que a câmera gira", padrao = 100, minimo = 10, maximo = 300, passo = 5, unidade = "%" },
	{ id = "SensibilidadeMira", secao = "Camera", nome = "Sensibilidade com a trava", ajuda = "Vale só com a trava de mira ligada", padrao = 100, minimo = 10, maximo = 300, passo = 5, unidade = "%" },
	{ id = "InverterY", secao = "Camera", nome = "Inverter eixo vertical", ajuda = "Mouse para cima olha para baixo", padrao = "Nao", escolhas = LIGA },
	{ id = "CampoDeVisao", secao = "Camera", nome = "Campo de visão", ajuda = "Quanto do mundo cabe na tela", padrao = 70, minimo = 60, maximo = 100, passo = 1, unidade = "°" },
	{ id = "Tremor", secao = "Camera", nome = "Tremor da câmera", ajuda = "O tranco ao acertar um golpe", padrao = 100, minimo = 0, maximo = 100, passo = 5, unidade = "%" },
	{ id = "Ombro", secao = "Camera", nome = "Ombro da câmera", ajuda = "Lado da câmera com a trava de mira", padrao = "Direito", escolhas = { { id = "Direito", nome = "Direito" }, { id = "Esquerdo", nome = "Esquerdo" } } },

	{ id = "ModoCorrer", secao = "Jogabilidade", nome = "Correr", ajuda = "Alternar: um toque liga, outro desliga", padrao = "Alternar", escolhas = MODO },
	{ id = "ModoTrava", secao = "Jogabilidade", nome = "Trava de mira", ajuda = "Segurar: vale só enquanto a tecla está apertada", padrao = "Alternar", escolhas = MODO },
	{ id = "ModoBloqueio", secao = "Jogabilidade", nome = "Bloquear", ajuda = "Alternar: um toque levanta a guarda, outro baixa", padrao = "Segurar", escolhas = MODO },

	{ id = "MostrarHud", secao = "Interface", nome = "Mostrar HUD", ajuda = "Nível, vida, mana e vigor na tela", padrao = "Sim", escolhas = LIGA },
	{ id = "TamanhoHud", secao = "Interface", nome = "Tamanho do HUD", ajuda = "Nível, barras, equipamento e contador", padrao = "Normal", escolhas = { { id = "Pequeno", nome = "Pequeno" }, { id = "Normal", nome = "Normal" }, { id = "Grande", nome = "Grande" } } },
	{ id = "MostrarEquipado", secao = "Interface", nome = "Equipamento na mão", ajuda = "O quadrado no canto com a tecla de sacar", padrao = "Sim", escolhas = LIGA },
	{ id = "MostrarMagias", secao = "Interface", nome = "Magias equipadas", ajuda = "No canto, ao lado do equipamento", padrao = "Sim", escolhas = LIGA },
	{ id = "MostrarDano", secao = "Interface", nome = "Contador de dano", ajuda = "À direita, quanto dano você deu", padrao = "Sim", escolhas = LIGA },
	{ id = "MostrarChat", secao = "Interface", nome = "Mostrar chat", ajuda = "A conversa no canto de baixo", padrao = "Sim", escolhas = LIGA },
	{ id = "MostrarInteracao", secao = "Interface", nome = "Aviso de interagir", ajuda = "A tecla que aparece perto de uma porta", padrao = "Sim", escolhas = LIGA },
	{ id = "MostrarMira", secao = "Interface", nome = "Mostrar mira", ajuda = "O losango no centro com a trava ligada", padrao = "Sim", escolhas = LIGA },
} :: { Opcao }

-- "padrao" é o nome do Enum.KeyCode. Shift, Ctrl e Alt valem dos dois lados do teclado
Preferencias.TECLAS = {
	{ id = "MoverFrente", grupo = "Movimento", nome = "Andar para a frente", padrao = "W" },
	{ id = "MoverTras", grupo = "Movimento", nome = "Andar para trás", padrao = "S" },
	{ id = "MoverEsquerda", grupo = "Movimento", nome = "Andar para a esquerda", padrao = "A" },
	{ id = "MoverDireita", grupo = "Movimento", nome = "Andar para a direita", padrao = "D" },
	{ id = "Pular", grupo = "Movimento", nome = "Pular", padrao = "Space" },
	{ id = "Correr", grupo = "Movimento", nome = "Correr", padrao = "LeftShift" },
	{ id = "Esquivar", grupo = "Movimento", nome = "Esquivar", padrao = "Q" },
	{ id = "Sacar", grupo = "Combate", nome = "Sacar arma ou punhos", padrao = "R" },
	{ id = "AtaqueLeve", grupo = "Combate", nome = "Ataque leve", padrao = "MouseLeftButton" },
	{ id = "AtaquePesado", grupo = "Combate", nome = "Ataque pesado ou mira", padrao = "MouseRightButton" },
	{ id = "Bloquear", grupo = "Combate", nome = "Bloquear", padrao = "F" },
	{ id = "Trava", grupo = "Combate", nome = "Trava de mira", padrao = "LeftControl" },
	{ id = "Interagir", grupo = "Geral", nome = "Interagir", padrao = "E" },
	{ id = "Menu", grupo = "Geral", nome = "Abrir o menu", padrao = "M" },
	{ id = "Magia1", grupo = "Magias", nome = "Magia 1", padrao = "One" },
	{ id = "Magia2", grupo = "Magias", nome = "Magia 2", padrao = "Two" },
	{ id = "Magia3", grupo = "Magias", nome = "Magia 3", padrao = "Three" },
	{ id = "Magia4", grupo = "Magias", nome = "Magia 4", padrao = "Four" },
	{ id = "Magia5", grupo = "Magias", nome = "Magia 5", padrao = "Five" },
	{ id = "Magia6", grupo = "Magias", nome = "Magia 6", padrao = "Six" },
	{ id = "Magia7", grupo = "Magias", nome = "Magia 7", padrao = "Seven" },
	{ id = "Magia8", grupo = "Magias", nome = "Magia 8", padrao = "Eight" },
	{ id = "Magia9", grupo = "Magias", nome = "Magia 9", padrao = "Nine" },
} :: { Tecla }

-- Do outro lado do teclado: conta como a mesma tecla
Preferencias.PARES = { RightShift = "LeftShift", RightControl = "LeftControl", RightAlt = "LeftAlt" } :: { [string]: string }

local BOTOES = { MouseLeftButton = true, MouseRightButton = true, MouseMiddleButton = true }
-- O Roblox (menu, chat, lista de jogadores, captura) ou o Windows já usam. Backspace cancela a troca
local RESERVADAS = {
	Unknown = true, None = true, Escape = true, Backspace = true, Tab = true, Slash = true,
	F9 = true, F11 = true, F12 = true, Print = true, SysReq = true,
	LeftMeta = true, RightMeta = true, LeftSuper = true, RightSuper = true, Menu = true, Power = true,
}

function Preferencias.teclaValida(nome: any): boolean
	if type(nome) ~= "string" or RESERVADAS[nome] or Preferencias.PARES[nome] then
		return false
	elseif BOTOES[nome] then
		return true
	end
	local existe, tecla = pcall(function()
		return (Enum.KeyCode :: any)[nome]
	end)
	return existe and tecla.Value < 1000 -- daí para cima é controle, toque e mouse
end

-- Sem escolhas o valor é um número dentro da barra; com elas, o id de uma delas
function Preferencias.ajustar(opcao: Opcao, valor: any): any
	if opcao.escolhas then
		for _, escolha in opcao.escolhas do
			if escolha.id == valor then
				return valor
			end
		end
		return opcao.padrao
	end
	if type(valor) ~= "number" or valor ~= valor then
		return opcao.padrao
	end
	local minimo, passo = opcao.minimo :: number, opcao.passo :: number
	return math.clamp(minimo + math.round((valor - minimo) / passo) * passo, minimo, opcao.maximo :: number)
end

-- Valores prontos de um nível (id de NIVEIS). nil = não é um nível pronto
function Preferencias.nivel(id: string): { [string]: any }?
	for _, nivel in Preferencias.NIVEIS do
		if nivel.id == id then
			return nivel.valores
		end
	end
	return nil
end

-- Devolve sempre um conjunto completo e sem tecla repetida ("" = sem tecla), venha o que vier
function Preferencias.sanear(pedido: any): Dados
	local opcoes = if type(pedido) == "table" and type(pedido.opcoes) == "table" then pedido.opcoes else {}
	local teclas = if type(pedido) == "table" and type(pedido.teclas) == "table" then pedido.teclas else {}
	local dados: Dados = { opcoes = {}, teclas = {} }
	for _, opcao in Preferencias.OPCOES do
		dados.opcoes[opcao.id] = Preferencias.ajustar(opcao, opcoes[opcao.id])
	end
	-- Primeiro o que o jogador escolheu; uma ação nova só fica com a tecla padrão se ela sobrou
	local usadas: { [string]: boolean } = {}
	for _, tecla in Preferencias.TECLAS do
		local nome = teclas[tecla.id]
		if nome == "" then
			dados.teclas[tecla.id] = ""
		elseif Preferencias.teclaValida(nome) and not usadas[nome] then
			usadas[nome] = true
			dados.teclas[tecla.id] = nome
		end
	end
	for _, tecla in Preferencias.TECLAS do
		if not dados.teclas[tecla.id] then
			dados.teclas[tecla.id] = if usadas[tecla.padrao] then "" else tecla.padrao
			usadas[tecla.padrao] = true
		end
	end
	return dados
end

return Preferencias
