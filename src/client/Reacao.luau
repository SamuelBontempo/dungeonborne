--!strict
-- Reacao: o tranco no corpo de quem leva um golpe. O servidor soma 1 no Attribute "Atingido" e
-- põe em "AtingidoDe" a direção (no mundo) para onde o golpe empurrou.

local Reacao = {}

type Mola = { valor: number, velocidade: number }
type Estado = { golpes: number, frente: Mola, lado: Mola }

local estados: { [Model]: Estado } = setmetatable({}, { __mode = "k" }) :: any

local function mover(mola: Mola, dt: number)
	local resta = dt
	while resta > 0 do
		local h = math.min(resta, 1 / 120)
		mola.velocidade += (-240 * mola.valor - 19 * mola.velocidade) * h
		mola.valor += mola.velocidade * h
		resta -= h
	end
end

-- Soma o tranco na pose do quadro
function Reacao.aplicar(personagem: Model, root: BasePart, pose: { [string]: number }, dt: number)
	local golpes = (personagem:GetAttribute("Atingido") :: number?) or 0
	local estado = estados[personagem]
	if not estado then
		estado = {
			golpes = golpes,
			frente = { valor = 0, velocidade = 0 }, lado = { valor = 0, velocidade = 0 },
		}
		estados[personagem] = estado
	end
	if golpes ~= estado.golpes then
		estado.golpes = golpes
		local para = personagem:GetAttribute("AtingidoDe")
		local direcao = if typeof(para) == "Vector3" then root.CFrame:VectorToObjectSpace(para) else Vector3.new(0, 0, 1)
		local forca = if personagem:GetAttribute("AtingidoForte") then 40 else 25
		estado.frente.velocidade -= direcao.Z * forca -- negativo: jogado para trás
		estado.lado.velocidade += direcao.X * forca
	end
	mover(estado.frente, dt)
	mover(estado.lado, dt)

	local frente, lado = estado.frente.valor, estado.lado.valor
	if math.abs(frente) + math.abs(lado) < 0.002 then
		return
	end
	-- Para trás o peito abre e a cabeça vai para a frente, com atraso; de lado o corpo dobra
	pose.pitch -= frente * 7
	pose.chestX -= frente * 11
	pose.headX += frente * 14
	pose.roll -= lado * 6
	pose.chestZ -= lado * 9
	pose.headZ += lado * 9
	pose.crouch += math.min(math.abs(frente) + math.abs(lado), 1) * 0.05
	pose.armZR += math.abs(frente) * 14
	pose.armZL += math.abs(frente) * 14
end

return Reacao
