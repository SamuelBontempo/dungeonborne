--!strict
-- Portas: o que servidor e cliente precisam saber das portas que abrem. Cada porta é um Model com a tag "VilaPorta"
-- (no gerador do mapa: o.porta(..., fechada=True)), uma peça "Eixo" na dobradiça e o Attribute "Angulo", quanto ela
-- gira para abrir. Quem manda é o servidor, no Attribute "Aberta"; a folha só gira nos clientes.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Portas = {}

Portas.TAG = "VilaPorta"
Portas.EVENTO = "UsarPorta"
Portas.ALCANCE = 7 -- studs do personagem até o meio da folha
Portas.ESPERA = 0.35 -- segundos entre um uso e outro da mesma porta

export type Folha = { eixo: CFrame, centro: CFrame, tamanho: Vector3, partes: { BasePart }, lugares: { CFrame }, solidas: { BasePart } }

-- Lê a porta como o servidor a montou, fechada. Chamar antes de girar a folha
function Portas.ler(porta: Instance): Folha?
	local eixo = porta:FindFirstChild("Eixo")
	if not eixo or not eixo:IsA("BasePart") then
		return nil
	end
	local partes, lugares, solidas = {}, {}, {}
	local menor, maior = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, parte in porta:GetChildren() do
		if parte:IsA("BasePart") and parte ~= eixo then
			table.insert(partes, parte)
			table.insert(lugares, parte.CFrame)
			if parte.CanQuery then -- as tábuas; ferragem e trinco nunca colidem
				table.insert(solidas, parte)
				local p = eixo.CFrame:PointToObjectSpace(parte.Position)
				menor, maior = menor:Min(p - parte.Size / 2), maior:Max(p + parte.Size / 2)
			end
		end
	end
	if #solidas == 0 then
		return nil
	end
	return {
		eixo = eixo.CFrame, centro = eixo.CFrame * CFrame.new((menor + maior) / 2), tamanho = maior - menor,
		partes = partes, lugares = lugares, solidas = solidas,
	}
end

local function noVao(folha: Folha, personagem: Instance?): boolean
	local corpo = personagem and personagem:FindFirstChild("HumanoidRootPart")
	if not corpo or not corpo:IsA("BasePart") then
		return false
	end
	local p = folha.centro:PointToObjectSpace(corpo.Position)
	return math.abs(p.X) < folha.tamanho.X / 2 + 1 and math.abs(p.Y) < folha.tamanho.Y / 2 and math.abs(p.Z) < 1.4
end

-- Com alguém no meio da passagem ela não fecha: a pessoa ficaria presa na madeira
function Portas.livre(folha: Folha): boolean
	for _, jogador in Players:GetPlayers() do
		if noVao(folha, jogador.Character) then
			return false
		end
	end
	for _, inimigo in CollectionService:GetTagged("Lutador") do
		if noVao(folha, inimigo) then
			return false
		end
	end
	return true
end

function Portas.colidir(folha: Folha, colide: boolean)
	for _, parte in folha.solidas do
		parte.CanCollide = colide
	end
end

return Portas
