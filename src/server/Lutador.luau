--!strict
-- Lutador: quem luta pelas regras do combate. Pode ser um jogador (Player) ou um inimigo, que é o próprio
-- Model com a tag "Lutador". Andamentos, VigorService e Ataques guardam tudo por ele.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Lutador = {}

Lutador.TAG = "Lutador"

export type Quem = Player | Model

-- Quem é o dono deste personagem; nil para o que só apanha, como os bonecos de treino
function Lutador.de(personagem: Model): Quem?
	return Players:GetPlayerFromCharacter(personagem) or (if CollectionService:HasTag(personagem, Lutador.TAG) then personagem else nil)
end

function Lutador.corpo(quem: Quem): Model?
	return if quem:IsA("Player") then quem.Character else quem :: Model
end

function Lutador.inimigos(): { Model }
	return CollectionService:GetTagged(Lutador.TAG) :: any
end

return Lutador
