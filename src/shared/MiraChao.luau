--!strict
-- MiraChao: o que as magias acham no cenário, igual no cliente e no servidor. Gente e enfeites que não colidem não contam.

local MiraChao = {}

local PLANO = Vector3.new(1, 0, 1)
local PEITO = Vector3.new(0, 1, 0)
local ACIMA = 3 -- studs: a linha até o alvo passa por cima de degraus e canteiros
local RECUO = 1.2 -- antes de uma parede
local FUNDO = 80 -- até onde se procura chão embaixo do alvo

-- De "origem" até onde a linha encontra uma parede
function MiraChao.parede(origem: Vector3, ate: Vector3, fora: { Instance }): RaycastResult?
	local raio = RaycastParams.new()
	raio.FilterType = Enum.RaycastFilterType.Exclude
	raio.RespectCanCollide = true
	raio.FilterDescendantsInstances = fora
	for _ = 1, 12 do
		local toque = workspace:Raycast(origem, ate, raio)
		local modelo = toque and toque.Instance:FindFirstAncestorOfClass("Model")
		while modelo and not modelo:FindFirstChildOfClass("Humanoid") do
			modelo = modelo:FindFirstAncestorOfClass("Model")
		end
		if not modelo then
			return toque
		end
		raio:AddToFilter(modelo)
	end
	return nil
end

-- O ponto do chão mais perto do que quem está em "de" mirou, sem passar do alcance nem atravessar parede; nil = sem chão
function MiraChao.ponto(de: Vector3, alvo: Vector3, alcance: number, fora: { Instance }): Vector3?
	local para = (alvo - de) * PLANO
	if para.Magnitude > alcance then
		para = para.Unit * alcance
		alvo = Vector3.new(de.X + para.X, de.Y, de.Z + para.Z)
	end
	local peito, alto = de + PEITO, alvo + Vector3.yAxis * ACIMA
	local toque = MiraChao.parede(peito, alto - peito, fora)
	if toque then
		local linha = toque.Position - peito
		alto = peito + linha.Unit * math.max(linha.Magnitude - RECUO, 0)
	end
	local chao = MiraChao.parede(alto, Vector3.yAxis * -FUNDO, fora)
	return chao and chao.Position
end

return MiraChao
