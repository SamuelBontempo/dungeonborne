--!strict
-- RPGConfig: definições base das variáveis do jogador (vitais, atributos e progressão).
-- Edite os valores em "Stats" para balancear o jogo.

export type StatKind = "Vital" | "Attribute" | "Progress"

export type StatDefinition = {
	Name: string,
	Label: string,
	Nome: string, -- como aparece nos menus
	Funcao: string?, -- atributos: o que faz, em uma frase, para o menu
	Kind: StatKind,
	Default: number,
	-- Valor mínimo para variáveis simples (Attribute/Progress). Se nil, não há mínimo.
	Min: number?,
	Max: number?, -- valor máximo, do mesmo jeito
}

-- Nível máximo do jogador, por enquanto (Samuel). Chegando nele, o EXP para de contar.
local NIVEL_MAXIMO = 100

export type StatusData = { [string]: number }

local stats: { StatDefinition } = {
	-- Vitais: possuem valor atual e valor máximo (ex.: HP e MaxHP). O máximo parte do Default e cresce com o
	-- atributo de Status.VITAIS.
	{ Name = "HP",  Label = "Health Points",  Nome = "Vida",         Kind = "Vital",     Default = 100 },
	{ Name = "MP",  Label = "Mana Points",    Nome = "Mana",         Kind = "Vital",     Default = 50 },
	{ Name = "SP",  Label = "Stamina Points", Nome = "Vigor",        Kind = "Vital",     Default = 100 },
	-- Atributos: os pontos do jogador. O que cada um faz está em Status (shared).
	{ Name = "VIT", Label = "Vitality",       Nome = "Vitalidade",   Kind = "Attribute", Default = 10,
		Funcao = "Aumenta a vida." },
	{ Name = "END", Label = "Endurance",      Nome = "Resistência",  Kind = "Attribute", Default = 10,
		Funcao = "Aumenta o vigor: mais golpes, dashes e bloqueios." },
	{ Name = "STR", Label = "Strength",       Nome = "Força",        Kind = "Attribute", Default = 10,
		Funcao = "Dano e requisito das armas pesadas." },
	{ Name = "DEX", Label = "Dexterity",      Nome = "Destreza",     Kind = "Attribute", Default = 10,
		Funcao = "Dano e requisito das armas leves, e dash mais barato." },
	{ Name = "INT", Label = "Intelligence",   Nome = "Inteligência", Kind = "Attribute", Default = 10,
		Funcao = "Mana, dano e requisito das armas mágicas." },
	{ Name = "LCK", Label = "Luck",           Nome = "Sorte",        Kind = "Attribute", Default = 10 },
	-- Progressão
	{ Name = "LVL", Label = "Level",          Nome = "Nível",        Kind = "Progress",  Default = 1, Min = 1, Max = NIVEL_MAXIMO },
	{ Name = "EXP", Label = "Experience",     Nome = "Experiência",  Kind = "Progress",  Default = 0, Min = 0 },
}

-- EXP que falta juntar dentro de um nível para passar ao próximo. O EXP do jogador recomeça do
-- zero a cada nível. Quem dá EXP: src/server/Recompensas.luau.
local EXP_BASE = 100
local EXP_CURVA = 1.5

local function expParaSubir(nivel: number): number
	return math.round(EXP_BASE * math.max(nivel, 1) ^ EXP_CURVA / 10) * 10
end

-- Nomes dos atributos, na ordem do menu
local atributos: { string } = {}
for _, definicao in stats do
	if definicao.Kind == "Attribute" then
		table.insert(atributos, definicao.Name)
	end
end

local RPGConfig = table.freeze({
	Atributos = table.freeze(atributos),
	Stats = table.freeze(stats),
	ExpParaSubir = expParaSubir,
	NivelMaximo = NIVEL_MAXIMO,
})

return RPGConfig
