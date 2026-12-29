--!strict
-- Menu: a tecla do menu (M) abre e fecha o menu do jogo (MenuJogo). O personagem continua andando com ele
-- aberto.

local MenuJogo = require(script.Parent:WaitForChild("MenuJogo")) :: any
local Teclas = require(script.Parent:WaitForChild("Teclas")) :: any

Teclas.aoApertar("Menu", function()
	if MenuJogo.aberto() then
		MenuJogo.fechar()
	else
		MenuJogo.abrir()
	end
end)
