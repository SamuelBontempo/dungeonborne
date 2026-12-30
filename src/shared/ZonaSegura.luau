--!strict
-- ZonaSegura: onde um jogador não machuca outro. Hoje só a vila inicial, com a fazenda, o moinho e o campo de treino
-- (pedido do Samuel). Inimigos e bonecos de treino não mudam: a regra é só entre jogadores. Quem manda é o Combate, no
-- servidor; o Ataque pergunta também, para não mostrar um acerto que não vale.
-- Lugar seguro novo = uma linha em ZONAS.

local Players = game:GetService("Players")

type Zona = { x0: number, z0: number, x1: number, z1: number }

local ZONAS: { Zona } = {
	{ x0 = -150, z0 = -145, x1 = 136, z1 = 90 }, -- a vila; ao sul acaba logo depois do portal
}

local ZonaSegura = {}

function ZonaSegura.dentro(lugar: Vector3): boolean
	for _, zona in ZONAS do
		if lugar.X >= zona.x0 and lugar.X <= zona.x1 and lugar.Z >= zona.z0 and lugar.Z <= zona.z1 then
			return true
		end
	end
	return false
end

local function protegido(personagem: Model): boolean
	local root = personagem:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root:IsA("BasePart") and ZonaSegura.dentro(root.Position)
end

-- Os dois são jogadores e um deles está em lugar seguro: de dentro também não se bate em quem está fora
function ZonaSegura.impede(atacante: Model?, alvo: Model): boolean
	if not atacante or not Players:GetPlayerFromCharacter(atacante) or not Players:GetPlayerFromCharacter(alvo) then
		return false
	end
	return protegido(atacante) or protegido(alvo)
end

return ZonaSegura
