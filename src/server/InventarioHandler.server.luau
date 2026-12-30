--!strict
-- InventarioHandler: liga o InventarioService aos jogadores e ao RemoteEvent "InventarioEvent".
-- Pedidos do menu: ("Equipar", posição), ("Desequipar", espaço, posição?), ("Mover", de, para)
-- e ("Ordenar", critério, invertido).
-- No Studio, o comando de chat "/item elmo da guarda real 100" põe um item na mochila, para testar. Sem o número, a
-- qualidade é sorteada.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local InventarioService = require(script.Parent:WaitForChild("InventarioService")) :: any

local evento = Instance.new("RemoteEvent")
evento.Name = "InventarioEvent"
evento.Parent = ReplicatedStorage
evento.OnServerEvent:Connect(InventarioService.pedido)

Players.PlayerAdded:Connect(InventarioService.entrar)
Players.PlayerRemoving:Connect(InventarioService.sair)
for _, player in Players:GetPlayers() do
	task.spawn(InventarioService.entrar, player)
end

game:BindToClose(InventarioService.desligar)

if RunService:IsStudio() then
	local comando = Instance.new("TextChatCommand")
	comando.Name = "ItemTeste"
	comando.PrimaryAlias = "/item"
	comando.Triggered:Connect(function(origem: TextSource, texto: string)
		local jogador = Players:GetPlayerByUserId(origem.UserId)
		local pedido = string.match(texto, "^%S+%s+(.-)%s*$") or ""
		local nome, qualidade = string.match(pedido, "^(.-)%s+(%d+)%%?$")
		local id = Itens.procurar(nome or pedido)
		if jogador and id then
			InventarioService.dar(jogador, id, 1, tonumber(qualidade))
		else
			warn(`[InventarioHandler] Nenhum item se chama "{nome or pedido}"`)
		end
	end)
	comando.Parent = TextChatService
end
