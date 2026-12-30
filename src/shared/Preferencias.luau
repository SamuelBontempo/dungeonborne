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
}
export type Tecla = { id: string, grupo: string, nome: string, padrao: string }
export type Dados = { opcoes: { [string]: any }, teclas: { [string]: string } }

Preferencias.ATRIBUTO = "Preferencias" -- no Player, em JSON

Preferencias.SECOES = {
	{ id = "Audio", nome = "Áudio" },
	{ id = "Camera", nome = "Câmera" },
	{ id = "Jogabilidade", nome = "Jogabilidade" },
	{ id = "Interface", nome = "Interface" },
	{ id = "Teclas", nome = "Key-binds" },
}

local LIGA: { Escolha } = { { id = "Nao", nome = "Desligado" }, { id = "Sim", nome = "Ligado" } }
local MODO: { Escolha } = { { id = "Alternar", nome = "Alternar" }, { id = "Segurar", nome = "Segurar" } }

Preferencias.OPCOES = {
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
	{ id = "AtaquePesado", grupo = "Combate", nome = "Ataque pesado", padrao = "MouseRightButton" },
	{ id = "Bloquear", grupo = "Combate", nome = "Bloquear", padrao = "F" },
	{ id = "Trava", grupo = "Combate", nome = "Trava de mira", padrao = "LeftControl" },
	{ id = "Interagir", grupo = "Geral", nome = "Interagir", padrao = "E" },
	{ id = "Menu", grupo = "Geral", nome = "Abrir o menu", padrao = "M" },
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
