--!strict
-- Movimento: passa as teclas de andar e pular escolhidas pelo jogador para os controles do Roblox
-- (PlayerModule, que lê InputActions). Setas, I e O são da câmera e do andar dele: quando o jogador usa
-- uma delas para outra coisa, ela deixa de valer ali.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Preferencias = require(ReplicatedStorage:WaitForChild("Preferencias")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any
local ControlesRoblox = require(script.Parent:WaitForChild("ControlesRoblox")) :: any

local personagem = ControlesRoblox.contexto("CharacterContext")
local camera = ControlesRoblox.contexto("CameraContext")
if not personagem or not camera then
	return
end

local LADOS = { Up = "MoverFrente", Down = "MoverTras", Left = "MoverEsquerda", Right = "MoverDireita" }

local andar = personagem:WaitForChild("MoveAction"):WaitForChild("KeyboardPrimaryBinding") :: any
local pular = personagem:WaitForChild("JumpAction"):WaitForChild("KeyboardBinding") :: any
-- Para o Shift, o Ctrl e o Alt da direita
local andarPar, pularPar = andar:Clone(), pular:Clone()
andarPar.Name, pularPar.Name = "KeyboardPairBinding", "KeyboardPairBinding"

local outros: { { ligacao: any, lado: string, tecla: Enum.KeyCode } } = {}
for _, ligacao in {
	personagem:WaitForChild("MoveAction"):WaitForChild("KeyboardSecondaryBinding"),
	camera:WaitForChild("CameraRotationAction"):WaitForChild("KeyboardBinding"),
	camera:WaitForChild("CameraZoomAction"):WaitForChild("KeyboardBinding"),
} :: { any } do
	for lado in LADOS do
		if ligacao[lado] ~= Enum.KeyCode.None then
			table.insert(outros, { ligacao = ligacao, lado = lado, tecla = ligacao[lado] })
		end
	end
end

local function codigo(nome: string?): Enum.KeyCode
	return if nome and nome ~= "" then (Enum.KeyCode :: any)[nome] else Enum.KeyCode.None
end

local function par(nome: string): string?
	for direita, esquerda in Preferencias.PARES do
		if esquerda == nome then
			return direita
		end
	end
	return nil
end

local function trocar(ligacao: any, campo: string, tecla: Enum.KeyCode)
	if ligacao[campo] ~= tecla then
		ligacao[campo] = tecla
	end
end

Ajustes.acompanhar(function()
	for lado, acao in LADOS do
		trocar(andar, lado, codigo(Ajustes.tecla(acao)))
		trocar(andarPar, lado, codigo(par(Ajustes.tecla(acao))))
	end
	trocar(pular, "KeyCode", codigo(Ajustes.tecla("Pular")))
	trocar(pularPar, "KeyCode", codigo(par(Ajustes.tecla("Pular"))))

	local usadas: { [Enum.KeyCode]: boolean } = {}
	for _, tecla in Preferencias.TECLAS do
		usadas[codigo(Ajustes.tecla(tecla.id))] = true
	end
	for _, outro in outros do
		trocar(outro.ligacao, outro.lado, if usadas[outro.tecla] then Enum.KeyCode.None else outro.tecla)
	end
end)
andarPar.Parent = andar.Parent
pularPar.Parent = pular.Parent
