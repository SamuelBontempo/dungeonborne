--!strict
-- ContadorDano: no lado direito da tela, no meio da altura, quanto dano o jogador deu. O número grande soma
-- os golpes seguidos e o pequeno é o último deles; depois de um tempo sem acertar, some e a soma recomeça.
-- O dano é o que o servidor diz que entrou, já com armadura e bloqueio. Desliga em Configurações > Interface.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EstiloMenu = require(script.Parent:WaitForChild("EstiloMenu")) :: any
local PecasHud = require(script.Parent:WaitForChild("PecasHud")) :: any

local LARGURA, ALTURA = 64, 32 -- em quadradinhos
local MARGEM = 6 -- até a beirada da tela
local ESPERA = 4 -- segundos sem acertar até a soma acabar
local SUMIR = 0.5 -- segundos sumindo
local FIO = 34 -- largura do fio
local LAMPEJO = 0.12 -- segundos em que o número fica claro a cada golpe

local jogador = Players.LocalPlayer
local PRETO = Color3.new()

local gui, corpo = PecasHud.tela("DanoGui", LARGURA, ALTURA, function(area: Vector2, tamanho: Vector2)
	return Vector2.new(area.X - tamanho.X, (area.Y - tamanho.Y) / 2)
end)
gui.IgnoreGuiInset = true -- o meio é o da tela inteira

-- A parte que não muda: o título e, embaixo do número, o fio com o losango da mira
PecasHud.escrever(corpo, "DANO", PecasHud.LETRAS, LARGURA - MARGEM - PecasHud.largura("DANO", PecasHud.LETRAS), 1, function()
	return PecasHud.OURO
end, true)
PecasHud.bloco(corpo, LARGURA - MARGEM - FIO, 20, FIO, 3, PecasHud.ESCURO)
PecasHud.bloco(corpo, LARGURA - MARGEM - FIO + 1, 21, FIO - 1, 1, PecasHud.BRONZE)
PecasHud.enfeite(corpo, Vector2.new(LARGURA - MARGEM - 3, 21), 2)

local numeros = PecasHud.bloco(corpo, 0, 0, LARGURA, ALTURA, PRETO)
numeros.BackgroundTransparency = 1
numeros.ZIndex = 3

local soma = 0
local ultimoGolpe = 0
local desde = math.huge -- segundos desde o último acerto
local aceso = false -- os números estão com a cor do lampejo
local visto = -1 -- transparência que está na tela

local function escreverNumeros()
	aceso = desde < LAMPEJO
	numeros:ClearAllChildren()
	local grande, pequeno = tostring(soma), `+{ultimoGolpe}`
	PecasHud.escrever(numeros, grande, PecasHud.NUMEROS, LARGURA - MARGEM - PecasHud.largura(grande, PecasHud.NUMEROS), 9, function(linha)
		return if aceso then EstiloMenu.LUZ elseif linha < 0.6 then PecasHud.PONTO else Color3.fromHex("CDB88C")
	end, true)
	PecasHud.escrever(numeros, pequeno, PecasHud.LETRAS, LARGURA - MARGEM - PecasHud.largura(pequeno, PecasHud.LETRAS), 26, function()
		return if aceso then PecasHud.PONTO else PecasHud.OURO
	end, true)
	visto = 0
end

local function apagar(transparencia: number)
	if transparencia == visto then
		return
	end
	visto = transparencia
	for _, f in corpo:GetDescendants() do
		if f:IsA("Frame") and f ~= numeros then
			f.BackgroundTransparency = transparencia
		end
	end
end

local function somar(dano: number)
	if desde >= ESPERA then
		soma = 0
	end
	-- Soma o que aparece: com os quebrados, 4 + 4 poderia dar 9
	ultimoGolpe = math.max(math.round(dano), 1)
	soma += ultimoGolpe
	desde = 0
	apagar(0)
	escreverNumeros()
end

(ReplicatedStorage:WaitForChild("AtaqueEvent") :: RemoteEvent).OnClientEvent:Connect(function(acao: string, personagem: Model?, _alvo: any, _onde: any, _resultado: any, _pesado: any, dano: any)
	if acao == "Acertou" and personagem and personagem == jogador.Character and type(dano) == "number" then
		somar(dano)
	end
end);

(ReplicatedStorage:WaitForChild("ArcoEvent") :: RemoteEvent).OnClientEvent:Connect(function(acao: string, personagem: Model?, _alvo: any, _onde: any, _resultado: any, dano: any)
	if acao == "Feriu" and personagem and personagem == jogador.Character and type(dano) == "number" then
		somar(dano)
	end
end);

-- Magia: uma explosão pode pegar vários de uma vez, e conta como um golpe só
(ReplicatedStorage:WaitForChild("MagiaEvent") :: RemoteEvent).OnClientEvent:Connect(function(acao: string, personagem: Model?, _ponto: any, acertos: any)
	if acao == "Queimou" and personagem and personagem == jogador.Character then
		local total = 0
		for _, acerto in acertos do
			total += math.max(math.round(acerto.dano), 1)
		end
		somar(total)
	end
end)

RunService.PreRender:Connect(function(dt)
	desde += dt
	gui.Enabled = desde < ESPERA + SUMIR and PecasHud.aparece("MostrarDano")
	if not gui.Enabled then
		return
	end
	if aceso and desde >= LAMPEJO then
		escreverNumeros()
	end
	-- Some em degraus, no ritmo do resto do desenho
	apagar(math.clamp(math.ceil((desde - ESPERA) / SUMIR * 4) / 4, 0, 1))
end)
