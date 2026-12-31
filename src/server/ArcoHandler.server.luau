--!strict
-- ArcoHandler: recebe os pedidos de quem luta com o arco (RemoteEvent "ArcoEvent"). As regras ficam no ArcoService.

local Players = game:GetService("Players")

local ArcoService = require(script.Parent:WaitForChild("ArcoService")) :: any

ArcoService.evento.OnServerEvent:Connect(function(jogador: Player, acao: any, a: any, b: any, c: any, d: any)
	if acao == "Mirar" then
		ArcoService.mirar(jogador, a)
	elseif acao == "Carregar" then
		ArcoService.carregar(jogador, a)
	elseif acao == "Atirar" then
		ArcoService.atirar(jogador, a, b, c, d)
	elseif acao == "Cravou" then
		ArcoService.cravar(jogador, a, b, c)
	end
end)

Players.PlayerRemoving:Connect(ArcoService.esquecer)
