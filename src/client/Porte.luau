--!strict
-- Porte: como cada tipo de arma aparece no corpo quando está guardada. O item diz o tipo ("porte") e
-- a bainha ("bainha") no Itens; aqui fica onde ela se prende.
-- Tipo novo de arma (duas mãos, arco...) = uma entrada em LUGARES. Sem "porte", a arma guardada não
-- aparece. A bainha é modelada na mesma origem da arma: o meio do cabo, com a ponta para +Y.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any

export type Lugar = {
	membro: string,
	cf: CFrame, -- da origem da arma, em relação ao membro
	boca: number, -- altura da boca da bainha, onde ela balança
}

local Porte = {}
Porte.NomeArma = "Arma" -- nomes dentro do personagem (o Cena do menu também usa)
Porte.NomeBainha = "Bainha"

-- Lâmina para trás, para baixo e um pouco para fora, com a face da lâmina virada para a perna
local function naCintura(origem: Vector3, descida: number, abertura: number): CFrame
	local ponta = CFrame.Angles(0, math.rad(-abertura), 0) * Vector3.new(0, -math.sin(math.rad(descida)), math.cos(math.rad(descida)))
	local fora = ponta:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(origem, ponta:Cross(fora), ponta, fora)
end

local LUGARES: { [string]: Lugar } = {
	-- Armas de uma mão: no lado esquerdo, para a mão direita puxar
	Cintura = { membro = "Torso", cf = naCintura(Vector3.new(-0.86, 0.02, -1.36), 45, 17), boca = 1 },
}

function Porte.lugar(arma: string?): Lugar?
	local item = Itens.obter(arma)
	return item and item.porte and LUGARES[item.porte]
end

-- Copia um modelo de Equipamentos com as peças soldadas na principal
function Porte.copiar(nome: string?, principal: string): (Model?, BasePart?)
	local pasta = ReplicatedStorage:FindFirstChild("Equipamentos")
	local modelo = nome and pasta and pasta:FindFirstChild(nome)
	if not modelo then
		return nil, nil
	end
	local copia = modelo:Clone() :: Model
	local base = copia:FindFirstChild(principal) :: BasePart
	for _, peca in copia:GetChildren() do
		if peca:IsA("BasePart") then
			peca.Anchored = false
			if peca ~= base then
				local solda = Instance.new("Weld")
				solda.Part0 = base
				solda.Part1 = peca
				solda.C0 = base.CFrame:ToObjectSpace(peca.CFrame)
				solda.Parent = peca
			end
		end
	end
	return copia, base
end

-- Boneco parado (retrato do menu): a arma na bainha. Devolve false se ela não tem lugar no corpo
function Porte.vestirBoneco(boneco: Model, arma: string?): boolean
	local lugar = Porte.lugar(arma)
	local membro = lugar and boneco:FindFirstChild(lugar.membro) :: BasePart?
	local pasta = ReplicatedStorage:FindFirstChild("Equipamentos")
	if not lugar or not membro or not pasta then
		return false
	end
	local item = Itens.obter(arma)
	for _, nome in { item.modelo, item.bainha } do
		local modelo = pasta:FindFirstChild(nome)
		for _, peca in if modelo then modelo:GetChildren() else {} do
			if peca:IsA("BasePart") then
				local copia = peca:Clone()
				copia.CFrame = membro.CFrame * lugar.cf * peca.CFrame
				copia.Parent = boneco
			end
		end
	end
	return true
end

return Porte
