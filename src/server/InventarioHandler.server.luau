--!strict
-- InventarioHandler: liga o InventarioService aos jogadores e ao RemoteEvent "InventarioEvent".
-- Pedidos do menu: ("Equipar", posição), ("Desequipar", espaço, posição?), ("Mover", de, para)
-- e ("Ordenar", critério, invertido).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
