--!strict
-- ControlesRoblox: acha os InputContexts dos controles padrão do Roblox (PlayerModule). Ele fica no
-- StarterPlayer; em versões mais antigas, no PlayerScripts.

local StarterPlayer = game:GetService("StarterPlayer")

local PRAZO = 15

local ControlesRoblox = {}

function ControlesRoblox.contexto(nome: string): Instance?
	local limite = os.clock() + PRAZO
	repeat
		local modulo = StarterPlayer:FindFirstChild("PlayerModule") or script.Parent:FindFirstChild("PlayerModule")
		local contextos = modulo and modulo:FindFirstChild("InputContexts")
		local contexto = contextos and contextos:FindFirstChild(nome)
		if contexto then
			return contexto
		end
		task.wait(0.1)
	until os.clock() > limite
	warn(`[ControlesRoblox] {nome} não apareceu: as opções que dependem dele ficam sem efeito`)
	return nil
end

return ControlesRoblox
