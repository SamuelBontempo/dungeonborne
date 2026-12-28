--!strict
-- RPGConfig: definições base das variáveis do jogador (vitais, atributos e progressão).
-- Edite os valores em "Stats" para balancear o jogo.

export type StatKind = "Vital" | "Attribute" | "Progress"

export type StatDefinition = {
	Name: string,
	Label: string,
	Nome: string, -- como aparece nos menus
	Kind: StatKind,
	Default: number,
	-- Valor mínimo para variáveis simples (Attribute/Progress). Se nil, não há mínimo.
	Min: number?,
}

export type StatusData = { [string]: number }

local stats: { StatDefinition } = {
	-- Vitais: possuem valor atual e valor máximo (ex.: HP e MaxHP).
	{ Name = "HP",  Label = "Health Points",  Nome = "Vida",         Kind = "Vital",     Default = 100 },
	{ Name = "MP",  Label = "Mana Points",    Nome = "Mana",         Kind = "Vital",     Default = 50 },
	{ Name = "SP",  Label = "Stamina Points", Nome = "Vigor",        Kind = "Vital",     Default = 100 },
	-- Atributos: valores numéricos simples.
	{ Name = "STR", Label = "Strength",       Nome = "Força",        Kind = "Attribute", Default = 10 },
	{ Name = "END", Label = "Endurance",      Nome = "Resistência",  Kind = "Attribute", Default = 10 },
	{ Name = "INT", Label = "Intelligence",   Nome = "Inteligência", Kind = "Attribute", Default = 10 },
	{ Name = "DEX", Label = "Dexterity",      Nome = "Destreza",     Kind = "Attribute", Default = 10 },
	{ Name = "AGI", Label = "Agility",        Nome = "Agilidade",    Kind = "Attribute", Default = 10 },
	{ Name = "LCK", Label = "Luck",           Nome = "Sorte",        Kind = "Attribute", Default = 10 },
	-- Progressão: valores simples, sem relação entre si por enquanto.
	{ Name = "LVL", Label = "Level",          Nome = "Nível",        Kind = "Progress",  Default = 1, Min = 1 },
	{ Name = "EXP", Label = "Experience",     Nome = "Experiência",  Kind = "Progress",  Default = 0, Min = 0 },
}

-- EXP que falta juntar dentro de um nível para passar ao próximo. O EXP do jogador recomeça do
-- zero a cada nível. Ainda não há como ganhar EXP: a curva é provisória, ajuste aqui.
local EXP_BASE = 100
local EXP_CURVA = 1.5

local function expParaSubir(nivel: number): number
	return math.round(EXP_BASE * math.max(nivel, 1) ^ EXP_CURVA / 10) * 10
end

local RPGConfig = table.freeze({
	Stats = table.freeze(stats),
	ExpParaSubir = expParaSubir,
})

return RPGConfig
