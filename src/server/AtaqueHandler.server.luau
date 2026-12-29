--!strict
-- AtaqueHandler: os pedidos de golpe que chegam dos jogadores. O cliente de quem ataca avisa quando começa e em
-- quem a lâmina (ou o punho) encostou. O golpe de um inimigo quem confere é o cliente de quem apanha ("Levou"):
-- vale o que ele viu na própria tela, já com o passo que deu. As regras ficam no Ataques.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ataques = require(script.Parent:WaitForChild("Ataques")) :: any
local Lutador = require(script.Parent:WaitForChild("Lutador"))

local evento = ReplicatedStorage:WaitForChild("AtaqueEvent") :: RemoteEvent

evento.OnServerEvent:Connect(function(jogador: Player, acao: any, a: any, b: any, c: any)
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if not personagem or not humanoid or humanoid.Health <= 0 then
		return
	end
	if acao == "Golpe" then
		Ataques.comecar(jogador, personagem, a, b, c)
	elseif acao == "Acertou" then
		Ataques.acertar(jogador, personagem, a, b)
	elseif acao == "Levou" then
		if typeof(a) == "Instance" and a:IsA("Model") and Lutador.de(a) == a then
			local dele = a:FindFirstChildOfClass("Humanoid")
			if dele and dele.Health > 0 then
				Ataques.acertar(a, a, personagem, b)
			end
		end
	elseif acao == "Carregar" then
		Ataques.carregar(jogador, personagem)
	elseif acao == "Soltar" then
		Ataques.soltar(jogador, personagem)
	elseif acao == "Fim" then
		Ataques.fim(jogador, personagem)
	end
end)
