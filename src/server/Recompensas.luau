--!strict
-- Recompensas: quem ganha o quê quando um inimigo morre. O Ataques conta o dano de cada jogador; quem cuida do
-- inimigo chama pagar quando ele cai. Quem ajudou de verdade recebe o EXP inteiro, sem dividir.

local Lutador = require(script.Parent:WaitForChild("Lutador"))
local StatusService = require(script.Parent:WaitForChild("RPG"):WaitForChild("StatusService")) :: any

local AJUDOU = 0.2 -- parte da vida do inimigo que o jogador precisa ter tirado

local Recompensas = {}

local danos: { [Model]: { [Player]: number } } = setmetatable({}, { __mode = "k" }) :: any

function Recompensas.acertou(alvo: Model, quem: Lutador.Quem, dano: number)
	if quem:IsA("Player") and Lutador.de(alvo) == alvo then
		local conta = danos[alvo] or {}
		danos[alvo] = conta
		conta[quem] = (conta[quem] or 0) + dano
	end
end

function Recompensas.pagar(inimigo: Model, exp: number)
	local humanoid = inimigo:FindFirstChildOfClass("Humanoid")
	local conta = danos[inimigo]
	danos[inimigo] = nil
	if not humanoid or not conta then
		return
	end
	for jogador, dano in conta do
		if jogador.Parent and dano >= humanoid.MaxHealth * AJUDOU then
			StatusService.AddExp(jogador, exp)
		end
	end
end

return Recompensas
