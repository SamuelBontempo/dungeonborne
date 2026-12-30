--!strict
-- Portas: gira a folha das portas (ver shared/Portas) e pede ao servidor para abrir ou fechar com a tecla Interagir.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Regras = require(ReplicatedStorage:WaitForChild("Portas")) :: any
local Interacao = require(script.Parent:WaitForChild("Interacao")) :: any

local DURACAO = 0.45 -- segundos para abrir ou fechar
local TREME, QUANTO = 0.35, 0.018 -- a trancada só chacoalha: segundos e quanto do giro
local CONFIANCA = 1.2 -- segundos valendo o que este jogador pediu, enquanto o servidor não responde

type Porta = { folha: any, giro: number, aberta: boolean, de: number, desde: number, palpite: number, treme: number, aviso: RBXScriptConnection }

local evento = ReplicatedStorage:WaitForChild(Regras.EVENTO) :: RemoteEvent
local portas: { [Instance]: Porta } = {}

-- giro: 0 fechada, 1 aberta
local function por(porta: Porta, giro: number)
	local folha = porta.folha
	local novos = table.create(#folha.partes)
	for i, lugar in folha.lugares do
		local eixo: CFrame = folha.eixos[i]
		novos[i] = eixo * CFrame.Angles(0, folha.angulos[i] * giro, 0) * eixo:ToObjectSpace(lugar)
	end
	workspace:BulkMoveTo(folha.partes, novos, Enum.BulkMoveMode.FireCFrameChanged)
end

local function mudar(porta: Porta, aberta: boolean)
	if porta.aberta ~= aberta then
		porta.aberta, porta.de, porta.desde = aberta, porta.giro, os.clock()
	end
	Regras.colidir(porta.folha, not aberta)
end

local function esquecer(modelo: Instance)
	local porta = portas[modelo]
	if porta then
		porta.aviso:Disconnect()
		portas[modelo] = nil
		Interacao.tirar(modelo)
	end
end

local function lembrar(modelo: Instance)
	local folha = Regras.ler(modelo)
	if not folha or portas[modelo] then
		return
	end
	local aberta = modelo:GetAttribute("Aberta") == true
	local porta: Porta
	porta = {
		folha = folha, giro = if aberta then 1 else 0, aberta = aberta, de = 0, desde = 0, palpite = 0, treme = 0,
		aviso = modelo:GetAttributeChangedSignal("Aberta"):Connect(function()
			porta.palpite = 0
			mudar(porta, modelo:GetAttribute("Aberta") == true)
		end),
	}
	portas[modelo] = porta
	por(porta, porta.giro)
	Interacao.por(modelo, {
		lugar = folha.centro.Position,
		alcance = Regras.ALCANCE,
		texto = function()
			return if porta.aberta then "FECHAR" elseif modelo:GetAttribute("Trancada") == true then "TRANCADA" else "ABRIR"
		end,
		agir = function()
			local abrir = not porta.aberta
			if os.clock() - porta.desde < Regras.ESPERA or (not abrir and not Regras.livre(folha)) then
				return
			end
			if abrir and modelo:GetAttribute("Trancada") == true then
				porta.treme = os.clock()
				return
			end
			porta.palpite = os.clock() + CONFIANCA
			mudar(porta, abrir)
			evento:FireServer(modelo, abrir)
		end,
	})
end

CollectionService:GetInstanceAddedSignal(Regras.TAG):Connect(function(modelo)
	-- As peças chegam no mesmo pacote (Atomic), mas o aviso da tag pode vir antes delas
	task.defer(lembrar, modelo)
end)
CollectionService:GetInstanceRemovedSignal(Regras.TAG):Connect(esquecer)
for _, modelo in CollectionService:GetTagged(Regras.TAG) do
	lembrar(modelo)
end

RunService.PreRender:Connect(function()
	local agora = os.clock()
	for modelo, porta in portas do
		if porta.palpite > 0 and agora > porta.palpite then -- o servidor recusou: volta ao que ele diz
			porta.palpite = 0
			mudar(porta, modelo:GetAttribute("Aberta") == true)
		end
		local alvo = if porta.aberta then 1 else 0
		if porta.giro ~= alvo then
			local t = math.clamp((agora - porta.desde) / DURACAO, 0, 1)
			t = if porta.aberta then 1 - (1 - t) ^ 3 else t * t * (3 - 2 * t) -- abre num empurrão, fecha macio
			porta.giro = if t >= 1 then alvo else porta.de + (alvo - porta.de) * t
			por(porta, porta.giro)
		elseif porta.treme > 0 then
			local t = (agora - porta.treme) / TREME
			por(porta, porta.giro + (if t < 1 then QUANTO * (1 - t) * math.abs(math.sin(t * math.pi * 3)) else 0))
			if t >= 1 then
				porta.treme = 0
			end
		end
	end
end)
