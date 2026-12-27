--!strict
-- RPGConfig: definições base das variáveis do jogador (vitais, atributos e progressão).
-- Edite os valores em "Stats" para balancear o jogo.

export type StatKind = "Vital" | "Attribute" | "Progress"

export type StatDefinition = {
	Name: string,
	Label: string,
	Kind: StatKind,
	Default: number,
	-- Valor mínimo para variáveis simples (Attribute/Progress). Se nil, não há mínimo.
	Min: number?,
}

export type StatusData = { [string]: number }

local stats: { StatDefinition } = {
	-- Vitais: possuem valor atual e valor máximo (ex.: HP e MaxHP).
	{ Name = "HP",  Label = "Health Points",  Kind = "Vital",     Default = 100 },
	{ Name = "MP",  Label = "Mana Points",    Kind = "Vital",     Default = 50 },
	{ Name = "SP",  Label = "Stamina Points", Kind = "Vital",     Default = 100 },
	-- Atributos: valores numéricos simples.
	{ Name = "STR", Label = "Strength",       Kind = "Attribute", Default = 10 },
	{ Name = "END", Label = "Endurance",      Kind = "Attribute", Default = 10 },
	{ Name = "INT", Label = "Intelligence",   Kind = "Attribute", Default = 10 },
	{ Name = "DEX", Label = "Dexterity",      Kind = "Attribute", Default = 10 },
	{ Name = "AGI", Label = "Agility",        Kind = "Attribute", Default = 10 },
	{ Name = "LCK", Label = "Luck",           Kind = "Attribute", Default = 10 },
	-- Progressão: valores simples, sem relação entre si por enquanto.
	{ Name = "LVL", Label = "Level",          Kind = "Progress",  Default = 1, Min = 1 },
	{ Name = "EXP", Label = "Experience",     Kind = "Progress",  Default = 0, Min = 0 },
}

local RPGConfig = table.freeze({
	Stats = table.freeze(stats),
})

return RPGConfig
