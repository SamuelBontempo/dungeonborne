--!strict
-- HoraTeste: só no Studio, o comando de chat "/hora 22" ou "/hora 6:30" muda o horário do mapa para todos, para
-- testar de dia e de noite. "/hora" sozinho volta ao normal. Quem acerta a luz é o Iluminacao, em cada cliente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

if not RunService:IsStudio() then
	return
end

local Iluminacao = require(ReplicatedStorage:WaitForChild("Iluminacao")) :: any

local comando = Instance.new("TextChatCommand")
comando.Name = "HoraTeste"
comando.PrimaryAlias = "/hora"
comando.Triggered:Connect(function(_origem: TextSource, texto: string)
	local horas, minutos = string.match(texto, "(%d+)[:h]?(%d*)")
	workspace:SetAttribute(Iluminacao.HORA, if horas
		then ((tonumber(horas) :: number) + (tonumber(minutos) or 0) / 60) % 24
		else nil)
end)
comando.Parent = TextChatService
