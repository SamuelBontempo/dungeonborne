--!strict
-- ComandosAdm: escreve no chat a resposta dos comandos de ADM (só quem digitou vê) e, para os ADMs, mostra os comandos
-- ao digitar "/". Quem confere a permissão e faz tudo é o ComandosAdm do servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local jogador = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("AdmEvent") :: RemoteEvent

evento.OnClientEvent:Connect(function(resposta: string)
	local canal = TextChatService:WaitForChild("TextChannels"):WaitForChild("RBXGeneral") :: TextChannel
	-- O chat lê RichText: o que foi digitado não pode virar marcação
	local texto = string.gsub(string.gsub(string.gsub(resposta, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
	canal:DisplaySystemMessage(texto)
end)

local function mostrar(item: Instance)
	if item:IsA("TextChatCommand") and string.match(item.Name, "^Adm_") then
		item.AutocompleteVisible = jogador:GetAttribute("Adm") == true
	end
end

local function mostrarTodos()
	for _, item in TextChatService:GetChildren() do
		mostrar(item)
	end
end

TextChatService.ChildAdded:Connect(mostrar)
jogador:GetAttributeChangedSignal("Adm"):Connect(mostrarTodos)
mostrarTodos()
