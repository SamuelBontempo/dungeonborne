--!strict
-- MapaHandler: monta a parte sólida da vila e da planície quando o servidor abre, a partir dos números em
-- Mapa/<Grupo>/<Obra>. O que não colide (telhas, móveis miúdos, flores, luzes) nem existe aqui: cada cliente
-- monta em volta de si (MapaDetalhes). Pelo Rojo, como instâncias, tudo isso trava o Studio; como números, não.
-- Para mudar o mapa: editar o gerador (pasta mapa/ do repositório) e rodar gera.py.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MontarMapa = require(ReplicatedStorage:WaitForChild("MontarMapa")) :: any

local FUNDO = -6 -- o Baseplate do place desce até aqui, para caber o leito do riacho

local mapa = Instance.new("Folder")
mapa.Name = "Mapa"
for _, grupo in script.Parent:WaitForChild("Mapa"):GetChildren() do
	local pasta = Instance.new("Folder")
	pasta.Name = grupo.Name
	for _, modulo in grupo:GetChildren() do
		if modulo:IsA("ModuleScript") then
			local obra = Instance.new("Model")
			obra.Name = modulo.Name
			local mais = MontarMapa.abrir((require :: any)(modulo), obra)
			while mais() do
			end
			obra.Parent = pasta
		end
	end
	pasta.Parent = mapa
end

local base = workspace:FindFirstChild("Baseplate")
if base and base:IsA("BasePart") then
	base.CFrame = CFrame.new(base.Position.X, FUNDO - base.Size.Y / 2, base.Position.Z)
end
mapa.Parent = workspace
