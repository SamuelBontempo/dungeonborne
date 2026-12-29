--!strict
-- Teclas: único lugar que lê o teclado e os botões do mouse para os comandos do jogo. Cada comando é
-- uma ação de Preferencias.TECLAS e o jogador escolhe a tecla dela no menu do M. Andar e pular são do
-- Roblox: o Movimento passa as teclas escolhidas para ele.

local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Preferencias = require(ReplicatedStorage:WaitForChild("Preferencias")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local MenuInicial = require(script.Parent:WaitForChild("MenuInicial")) :: any

local CANCELAR = "Backspace"

local BOTOES: { [Enum.UserInputType]: string } = {
	[Enum.UserInputType.MouseButton1] = "MouseLeftButton",
	[Enum.UserInputType.MouseButton2] = "MouseRightButton",
	[Enum.UserInputType.MouseButton3] = "MouseMiddleButton",
}
local NOMES: { [string]: string } = {
	[""] = "Nenhuma",
	MouseLeftButton = "Clique esquerdo", MouseRightButton = "Clique direito", MouseMiddleButton = "Botão do meio",
	Space = "Espaço", LeftShift = "Shift", LeftControl = "Ctrl", LeftAlt = "Alt", Return = "Enter",
	CapsLock = "Caps Lock", Up = "Seta para cima", Down = "Seta para baixo", Left = "Seta esquerda",
	Right = "Seta direita", Delete = "Delete", Insert = "Insert", Home = "Home", End = "End",
	PageUp = "Page Up", PageDown = "Page Down", KeypadEnter = "Num Enter",
}

local Teclas = {}

type Resposta = (cancelada: boolean?) -> ()

local apertou: { [string]: { Resposta } } = {}
local soltou: { [string]: { Resposta } } = {}
local acaoDe: { [string]: string } = {} -- tecla -> ação
local pressas: { [string]: string } = {} -- ação -> tecla que está apertada
local captura: ((string?, boolean?) -> ())? = nil

local function nomeDe(input: InputObject): string?
	if input.UserInputType == Enum.UserInputType.Keyboard then
		local nome = input.KeyCode.Name
		return Preferencias.PARES[nome] or nome
	end
	return BOTOES[input.UserInputType]
end

local function responder(lista: { Resposta }?, cancelada: boolean?)
	for _, resposta in lista or {} do
		task.spawn(resposta, cancelada)
	end
end

local function soltarTudo()
	local antes = pressas
	pressas = {}
	for acao in antes do
		responder(soltou[acao], true)
	end
end

function Teclas.aoApertar(acao: string, resposta: Resposta)
	apertou[acao] = apertou[acao] or {}
	table.insert(apertou[acao], resposta)
end

-- "cancelada": não foi o jogador que soltou (trocou de janela ou mudou a tecla)
function Teclas.aoSoltar(acao: string, resposta: Resposta)
	soltou[acao] = soltou[acao] or {}
	table.insert(soltou[acao], resposta)
end

function Teclas.apertada(acao: string): boolean
	return pressas[acao] ~= nil and not UserInputService:GetFocusedTextBox()
end

-- Como a tecla da ação aparece na tela. Letras e sinais seguem o teclado do jogador (Ç no ABNT)
function Teclas.nome(acao: string): string
	local tecla = Ajustes.tecla(acao)
	if NOMES[tecla] then
		return NOMES[tecla]
	end
	local escrita = UserInputService:GetStringForKeyCode((Enum.KeyCode :: any)[tecla])
	if string.sub(tecla, 1, 6) == "Keypad" then
		return if escrita ~= "" then "Num " .. escrita else tecla
	end
	return if escrita ~= "" and escrita ~= " " then string.upper(escrita) else tecla
end

-- A próxima tecla ou clique não vai para o jogo: vai para "resposta". nil = desistiu. Com o segundo
-- valor true a tecla não pode ser usada e a espera continua
function Teclas.capturar(resposta: (string?, boolean?) -> ())
	soltarTudo()
	captura = resposta
end

function Teclas.pararCaptura()
	captura = nil
end

UserInputService.InputBegan:Connect(function(input, naInterface)
	local nome = nomeDe(input)
	if not nome then
		return
	end
	local resposta = captura
	if resposta then
		if nome == CANCELAR then
			captura = nil
			resposta(nil)
		elseif Preferencias.teclaValida(nome) then
			captura = nil
			resposta(nome)
		else
			resposta(nome, true)
		end
		return
	end
	local acao = acaoDe[nome]
	-- Clique em botão da tela não é comando. O teclado chega marcado só porque o Roblox também o lê
	local clique = nome == "MouseLeftButton" or nome == "MouseRightButton"
	if acao and not (clique and naInterface) and MenuInicial.teclasLivres() then
		pressas[acao] = nome
		responder(apertou[acao])
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local nome = nomeDe(input)
	local acao = nome and acaoDe[nome]
	if acao and pressas[acao] then
		pressas[acao] = nil
		responder(soltou[acao])
	end
end)

UserInputService.WindowFocusReleased:Connect(soltarTudo)

local anterior = ""
Ajustes.acompanhar(function()
	local novas: { [string]: string } = {}
	local todas = {}
	for _, tecla in Preferencias.TECLAS do
		local nome = Ajustes.tecla(tecla.id)
		table.insert(todas, nome)
		if nome ~= "" then
			novas[nome] = tecla.id
		end
	end
	local assinatura = table.concat(todas, ",")
	if assinatura ~= anterior then -- mexer no volume não solta o que está apertado
		anterior = assinatura
		soltarTudo()
		acaoDe = novas
	end
end)

return Teclas
