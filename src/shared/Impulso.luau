--!strict
-- Impulso: a velocidade que o golpe e o passo dão ao corpo a cada instante. O jogador se move no cliente e o
-- inimigo no servidor, os dois por estas contas.

local Impulso = {}

local FREIO = 0.2 -- segundos em que o corpo gasta a velocidade que trazia ao começar o golpe
local PASSO = 29 -- studs/s no impulso do passo

local function suave(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Velocidade do corpo no instante t do golpe. "entrada" é a que ele já trazia: vira parte do golpe em vez
-- de parar de uma vez. O impulso arranca e freia dentro do trecho
function Impulso.golpe(golpe: any, t: number, entrada: number, forca: number): number
	local a, b, velocidade = golpe.avanco[1], golpe.avanco[2], golpe.avanco[3]
	local impulso = 0
	if t >= a and t < b then
		local u = (t - a) / (b - a)
		impulso = velocidade * forca * (if a <= 0 then 1 else math.min(1, u * 6 + 0.4)) * (1 - u * u * u)
	end
	local desde = golpe.embala or 0
	local embalo = entrada * (1 - suave(desde, desde + (golpe.freio or FREIO), t))
	return if embalo > math.abs(impulso) then embalo else impulso
end

local COMUM = 9 -- empurrão de um golpe comum, em studs/s

-- O corpo de quem apanhou, jogado para longe a "forca" studs/s (Attribute "Empurrao"): devolve um golpe que só
-- tem impulso, para a conta de cima. Mais forte também dura mais
function Impulso.empurrao(forca: any): any
	local v = if type(forca) == "number" then forca else COMUM
	return { avanco = { 0, 0.18 + math.clamp((v - COMUM) / 21, 0, 1) * 0.22, v } }
end

-- O passo arranca de uma vez e freia até "final" quando o pé pega o chão. Para trás ("paraTras" 1) o corpo
-- ganha velocidade um pouco mais devagar: é o que deixa o corte do Recuo alcançar quem está perto
function Impulso.passo(k: number, final: number, paraTras: number): number
	local arranque = 0.6 - 0.2 * paraTras
	local impulso = PASSO * (arranque + (1 - arranque) * suave(0, 0.12 + 0.18 * paraTras, k))
	return impulso + (final - impulso) * suave(0.38, 0.85, k)
end

return Impulso
