--!strict
-- MapaDetalhes: os blocos do mapa que não colidem existem só aqui no cliente, e só em volta da câmera. O gerador
-- (mapa/leve.py) corta o mapa em regiões e separa as peças de cada uma por tamanho: as grandes aparecem de longe,
-- as pequenas só de perto. Monta e desmonta um pouco por quadro, a região mais perto primeiro, para não engasgar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MontarMapa = require(ReplicatedStorage:WaitForChild("MontarMapa")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any

-- Studs da câmera até a beirada da região, com "Distância dos detalhes" em 100%
local ALCANCES = { Longe = 900, Medio = 230, Perto = 90 }
local FOLGA = 1.2 -- só desmonta além disso, para não ficar indo e voltando na beirada
local OLHADA = 0.25 -- segundos entre uma conferida e outra das distâncias
local TEMPO_NO_JOGO = 0.0015 -- segundos por quadro montando
local TEMPO_NO_MENU = 0.005 -- com o menu inicial na frente dá para gastar mais
local DE_CADA_VEZ = 10 -- blocos entre uma olhada no relógio e outra

type Pedaco = {
	modulo: string, nivel: string, alcance: number, de: Vector3, ate: Vector3,
	distancia: number, querido: boolean, pasta: Folder?, montar: (() -> boolean)?, pronto: boolean,
}

local jogador = Players.LocalPlayer
local dados = ReplicatedStorage:WaitForChild("Mapa")
local raiz = Instance.new("Folder")
raiz.Name = "MapaDetalhes"
raiz.Parent = workspace

local pedacos: { Pedaco } = {}
for _, regiao in (require :: any)(dados:WaitForChild("Indice")) do
	for nivel, alcance in ALCANCES do
		if regiao[nivel] then
			table.insert(pedacos, {
				modulo = regiao.nome, nivel = nivel, alcance = alcance, de = regiao.de, ate = regiao.ate,
				distancia = math.huge, querido = false, pronto = false,
			})
		end
	end
end

local fila: { Pedaco } = {} -- o mais urgente por último
local lixo: { Folder } = {}

local function noMenu(): boolean
	return jogador:GetAttribute("NoMenu") ~= false
end

-- No menu inicial a câmera está noutro lugar: adianta a vila, que é onde o jogador vai aparecer
local function foco(): Vector3
	local camera = workspace.CurrentCamera
	if camera and not noMenu() then
		return camera.CFrame.Position
	end
	local nascer = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	return if nascer then nascer.Position else Vector3.zero
end

local function olhar()
	local olho = foco()
	local quanto = Ajustes.valor("DistanciaDetalhes") / 100
	table.clear(fila)
	for _, pedaco in pedacos do
		pedaco.distancia = (olho - olho:Max(pedaco.de):Min(pedaco.ate)).Magnitude
		pedaco.querido = pedaco.distancia < pedaco.alcance * quanto * (if pedaco.pasta then FOLGA else 1)
		if pedaco.querido then
			if not pedaco.pronto then
				table.insert(fila, pedaco)
			end
		elseif pedaco.pasta then
			table.insert(lixo, pedaco.pasta)
			pedaco.pasta, pedaco.montar, pedaco.pronto = nil, nil, false
		end
	end
	table.sort(fila, function(a, b)
		return a.distancia / a.alcance > b.distancia / b.alcance
	end)
end

-- Um punhado de blocos do pedaço mais urgente. false = nada a fazer
local function trabalhar(): boolean
	local pedaco = fila[#fila]
	if pedaco then
		if not pedaco.montar then
			local pasta = Instance.new("Folder")
			pasta.Name = pedaco.modulo .. pedaco.nivel
			pasta.Parent = raiz
			local modulo = dados:WaitForChild(pedaco.nivel):WaitForChild(pedaco.modulo)
			pedaco.pasta, pedaco.montar = pasta, MontarMapa.abrir((require :: any)(modulo), pasta)
		end
		local mais = pedaco.montar :: () -> boolean
		for _ = 1, DE_CADA_VEZ do
			if not mais() then
				pedaco.pronto, pedaco.montar = true, nil
				table.remove(fila)
				break
			end
		end
		return true
	end
	local pasta = lixo[#lixo]
	if pasta then
		local blocos = pasta:GetChildren()
		for i = #blocos, math.max(1, #blocos - DE_CADA_VEZ), -1 do
			blocos[i]:Destroy()
		end
		if #blocos <= DE_CADA_VEZ then
			pasta:Destroy()
			table.remove(lixo)
		end
		return true
	end
	return false
end

local ateOlhar = 0
RunService.Heartbeat:Connect(function(dt)
	ateOlhar -= dt
	if ateOlhar <= 0 then
		ateOlhar = OLHADA
		olhar()
	end
	local fim = os.clock() + (if noMenu() then TEMPO_NO_MENU else TEMPO_NO_JOGO)
	while trabalhar() and os.clock() < fim do
	end
end)
