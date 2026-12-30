--!strict
-- Portas: o que servidor e cliente precisam saber das portas que abrem. Cada porta é um Model com a tag "VilaPorta"
-- (no gerador do mapa: o.porta) com uma peça "Eixo" na dobradiça de cada folha, e nela o Attribute "Angulo", quanto a
-- folha gira para abrir. Quem manda é o servidor, no Attribute "Aberta"; a folha só gira nos clientes. O Attribute
-- "Trancada" impede de abrir: tirar ele (ou pôr false) destranca.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Portas = {}

Portas.TAG = "VilaPorta"
Portas.EVENTO = "UsarPorta"
Portas.ALCANCE = 7 -- studs do personagem até o meio da folha
Portas.ESPERA = 0.35 -- segundos entre um uso e outro da mesma porta

-- "eixo" e "angulo" são de cada peça: a dobradiça mais perto dela
export type Folha = {
	centro: CFrame, tamanho: Vector3, solidas: { BasePart },
	partes: { BasePart }, lugares: { CFrame }, eixos: { CFrame }, angulos: { number },
}

-- Lê a porta como o servidor a montou, fechada. Chamar antes de girar a folha
function Portas.ler(porta: Instance): Folha?
	local dobradicas = {}
	for _, peca in porta:GetChildren() do
		if peca.Name == "Eixo" and peca:IsA("BasePart") then
			table.insert(dobradicas, peca)
		end
	end
	if #dobradicas == 0 then
		return nil
	end
	local base = dobradicas[1].CFrame
	local partes, lugares, eixos, angulos, solidas = {}, {}, {}, {}, {}
	local menor, maior = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, parte in porta:GetChildren() do
		if parte:IsA("BasePart") and parte.Name ~= "Eixo" then
			local dela = dobradicas[1]
			for _, outra in dobradicas do
				local plano = Vector3.new(1, 0, 1)
				if ((outra.Position - parte.Position) * plano).Magnitude < ((dela.Position - parte.Position) * plano).Magnitude then
					dela = outra
				end
			end
			table.insert(partes, parte)
			table.insert(lugares, parte.CFrame)
			table.insert(eixos, dela.CFrame)
			table.insert(angulos, math.rad(dela:GetAttribute("Angulo") :: number? or 88))
			if parte.CanQuery then -- as tábuas; ferragem e trinco nunca colidem
				table.insert(solidas, parte)
				local p = base:PointToObjectSpace(parte.Position)
				menor, maior = menor:Min(p - parte.Size / 2), maior:Max(p + parte.Size / 2)
			end
		end
	end
	if #solidas == 0 then
		return nil
	end
	return {
		centro = base * CFrame.new((menor + maior) / 2), tamanho = maior - menor, solidas = solidas,
		partes = partes, lugares = lugares, eixos = eixos, angulos = angulos,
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
