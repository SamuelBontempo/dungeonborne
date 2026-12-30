--!strict
-- Quadros: lê uma animação feita de poses-chave (t de 0 a 1). A curva passa por todas as
-- poses sem parar nelas. Usado pelo Rolamento e pelo Passo.

local Quadros = {}

export type Pose = { [string]: number }
-- vel: velocidade com que se sai do primeiro quadro (por unidade de t); para: chega parado no último
export type Lista = { { t: number, pose: Pose, vel: Pose?, para: boolean? } }

-- Valor de um campo no instante k; campo que a pose não cita vale 0
function Quadros.valor(quadros: Lista, k: number, campo: string): number
	local i = 1
	while i < #quadros - 1 and k > quadros[i + 1].t do
		i += 1
	end
	local a, b = quadros[i], quadros[i + 1]
	local antes, depois = quadros[i - 1] or a, quadros[i + 2] or b
	local trecho = b.t - a.t
	local u = math.clamp((k - a.t) / trecho, 0, 1)
	local u2, u3 = u * u, u * u * u
	local va, vb = a.pose[campo] or 0, b.pose[campo] or 0
	local ma = (vb - (antes.pose[campo] or 0)) / (b.t - antes.t) * trecho
	if a.vel then
		ma = (a.vel[campo] or 0) * trecho
	end
	local mb = if b.para then 0 else ((depois.pose[campo] or 0) - va) / (depois.t - a.t) * trecho
	return (2 * u3 - 3 * u2 + 1) * va + (u3 - 2 * u2 + u) * ma + (3 * u2 - 2 * u3) * vb + (u3 - u2) * mb
end

-- 0 antes de "a", 1 depois de "b", sem quina no caminho
function Quadros.suave(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

return Quadros
