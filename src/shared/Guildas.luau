--!strict
-- Guildas: o que o menu e o servidor precisam saber em comum sobre guildas: como é um nome válido e o
-- que cada recusa diz ao jogador. Quem cria, guarda e responde é o GuildaService.

local Guildas = {}

Guildas.MINIMO, Guildas.MAXIMO = 3, 20 -- letras no nome
Guildas.NO_RANKING = 10

-- Recusas do servidor. "Espere" ganha os segundos no fim
Guildas.RECADOS = {
	Curto = `O nome precisa de pelo menos {Guildas.MINIMO} letras.`,
	Longo = `O nome pode ter até {Guildas.MAXIMO} letras.`,
	Letras = "Use só letras, números e espaços.",
	Existe = "Já existe uma guilda com esse nome.",
	NaoExiste = "Nenhuma guilda com esse nome.",
	Proibido = "O Roblox não permite esse nome. Escolha outro.",
	JaTem = "Você já está em uma guilda.",
	SemGuilda = "Você não está em uma guilda.",
	Espere = "Espere um pouco para tentar outro nome:",
	Falhou = "Não deu certo agora. Tente de novo.",
} :: { [string]: string }

-- Letras com acento que o nome aceita, e a letra sem acento de cada uma
local SEM_ACENTO: { [string]: string } = {}
local ACENTOS: { [string]: string } = {
	a = "áàâãäÁÀÂÃÄ", e = "éèêëÉÈÊË", i = "íìîïÍÌÎÏ", o = "óòôõöÓÒÔÕÖ", u = "úùûüÚÙÛÜ", c = "çÇ", n = "ñÑ",
}
for letra, acentos in ACENTOS do
	for _, codigo in utf8.codes(acentos) do
		SEM_ACENTO[utf8.char(codigo)] = letra
	end
end

-- Tira espaços sobrando e confere. Devolve o nome limpo, ou nil e o motivo da recusa
function Guildas.limpar(nome: any): (string?, string?)
	if type(nome) ~= "string" or #nome > 200 or not utf8.len(nome) then
		return nil, "Letras"
	end
	local limpo = string.gsub(string.gsub(nome, "%s+", " "), "^ ?(.-) ?$", "%1")
	local letras = 0
	for _, codigo in utf8.codes(limpo) do
		local letra = utf8.char(codigo)
		if not (SEM_ACENTO[letra] or string.match(letra, "^[%w ]$")) then
			return nil, "Letras"
		end
		if letra ~= " " then
			letras += 1
		end
	end
	if letras < Guildas.MINIMO then
		return nil, "Curto"
	elseif utf8.len(limpo) :: number > Guildas.MAXIMO then
		return nil, "Longo"
	end
	return limpo, nil
end

-- A guilda é achada por aqui: "Dragões do Sul" e "dragoesdosul" são a mesma, para ninguém copiar nome
function Guildas.chave(limpo: string): string
	local letras = {}
	for _, codigo in utf8.codes(limpo) do
		local letra = utf8.char(codigo)
		if letra ~= " " then
			table.insert(letras, SEM_ACENTO[letra] or string.lower(letra))
		end
	end
	return table.concat(letras)
end

return Guildas
