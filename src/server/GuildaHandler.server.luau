--!strict
-- GuildaHandler: os pedidos da aba Guilda do menu, pelo RemoteFunction "GuildaPedido". As regras ficam no
-- GuildaService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GuildaService = require(script.Parent:WaitForChild("GuildaService")) :: any

local pedido = Instance.new("RemoteFunction")
pedido.Name = "GuildaPedido"
pedido.OnServerInvoke = GuildaService.pedir
pedido.Parent = ReplicatedStorage
