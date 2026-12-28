--!strict
-- Guarda o visual escolhido por cada jogador (separado dos status do RPG).

local JogadorStore = require(script.Parent:WaitForChild("JogadorStore")) :: any

return JogadorStore.nova("PlayerAppearance_v1", "Visual")
