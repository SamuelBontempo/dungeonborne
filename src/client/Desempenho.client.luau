--!strict
-- Desempenho: com a qualidade dos gráficos em "Automático", descobre qual nível este aparelho aguenta. O Roblox não
-- diz qual é a placa de vídeo, então mede o que importa: quanto tempo cada quadro leva. Decide UMA vez, de preferência
-- ainda no menu inicial, e fica: trocar de nível aparece na tela, e o Samuel não quer ver o jogo "duvidando". Depois
-- disso só desce, se pesar de verdade, e não volta a subir. O que o jogador escolher à mão não passa por aqui.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")

local Preferencias = require(ReplicatedStorage:WaitForChild("Preferencias")) :: any
local Ajustes = require(script.Parent:WaitForChild("Ajustes")) :: any

local JANELA = 2 -- segundos de cada medida
local ASSENTAR = 3 -- segundos sem medir depois de trocar de nível ou de entrar no mapa
local LENTO = 1 / 42 -- quadro mais demorado que isso = pesado
local MUITO_LENTO = 1 / 25
local LISO = 1 / 54 -- quadro mais rápido que isso = liso
-- Milissegundos da placa de vídeo por quadro com que ainda dá para subir PARA cada nível
local FOLGA = { Baixo = 13, Medio = 11, Alto = 8, Ultra = 6 }
local FOLGA_PROCESSADOR = 11 -- e do processador, para qualquer nível
local OCUPADO = 12 -- lento, mas com menos trabalho que isto: não são os gráficos (limite de quadros, internet)
local TENTATIVAS = 4 -- medidas ruins já no mapa antes de desistir de subir
local PESADAS = 4 -- medidas lentas seguidas para descer (as muito lentas contam por duas)

local jogador = Players.LocalPlayer

local ordem: { string } = {}
for _, nivel in Preferencias.NIVEIS do
	table.insert(ordem, nivel.id)
end
local function posicao(id: string): number
	return table.find(ordem, id) :: number
end

local toque = UserInputService.PreferredInput == Enum.PreferredInput.Touch
local atual = posicao(if toque then "Baixo" else "Medio")
Ajustes.medir(ordem[atual])

-- Celular não passa do médio sozinho (esquenta e gasta bateria), e quem baixou os gráficos do próprio Roblox à mão
-- já disse que quer leveza
local function limite(): number
	local maximo = if toque then posicao("Medio") else #ordem
	local ok, doRoblox = pcall(function()
		return (UserSettings():GetService("UserGameSettings") :: UserGameSettings).SavedQualityLevel.Value
	end)
	if ok and doRoblox > 0 then
		maximo = math.min(maximo, posicao(if doRoblox <= 3 then "Baixo" elseif doRoblox <= 6 then "Medio" else "Ultra"))
	end
	return maximo
end

local naJanela = true
local quadros: { number } = {}
local soma, placa, processador = 0, 0, 0
local pausa = ASSENTAR
local lentas = 0
local decidido, tentativas = false, 0

local function recomecar(segundos: number)
	table.clear(quadros)
	soma, placa, processador, pausa = 0, 0, 0, segundos
end

local function trocar(novo: number)
	atual = novo
	lentas = 0
	Ajustes.medir(ordem[atual])
	recomecar(ASSENTAR)
end

-- Zeros = o Roblox não informou
local function doQuadro(): (number, number)
	local ok, gpu, cpu = pcall(function()
		return Stats.RenderGPUFrameTime * 1000, Stats.RenderCPUFrameTime * 1000
	end)
	return if ok then gpu else 0, if ok then cpu else 0
end

local function julgar()
	table.sort(quadros)
	-- Pela metade e não pela média: um engasgo sozinho, carregando algo, não conta
	local quadro = quadros[(#quadros + 1) // 2]
	local gpu, cpu = placa / #quadros, processador / #quadros
	local ms = math.max(gpu, cpu)
	recomecar(0)

	if atual > limite() then
		trocar(limite())
		return
	end
	if quadro > LENTO and (ms == 0 or ms > OCUPADO) then
		lentas += if quadro > MUITO_LENTO then 2 else 1
		if lentas >= PESADAS and atual > 1 then
			decidido = true
			trocar(atual - 1)
		end
		return
	end
	lentas = 0
	if decidido then
		return
	end
	if quadro < LISO and cpu < FOLGA_PROCESSADOR then
		-- Direto para o nível mais alto que cabe, em vez de um degrau de cada vez
		decidido = true
		local novo = atual
		for nivel = atual + 1, limite() do
			if gpu < FOLGA[ordem[nivel]] then
				novo = nivel
			end
		end
		if novo ~= atual then
			trocar(novo)
		end
	elseif jogador:GetAttribute("NoMenu") == false then
		tentativas += 1
		decidido = tentativas >= TENTATIVAS
	end
end

RunService.PreRender:Connect(function(dt)
	if not naJanela or Ajustes.valor("Graficos") ~= "Automatico" then
		return
	end
	if pausa > 0 then
		pausa -= math.min(dt, 0.1)
		return
	end
	table.insert(quadros, dt)
	soma += dt
	local gpu, cpu = doQuadro()
	placa += gpu
	processador += cpu
	if soma >= JANELA then
		julgar()
	end
end)

-- Fora da janela o Roblox desacelera de propósito
UserInputService.WindowFocusReleased:Connect(function()
	naJanela = false
end)
UserInputService.WindowFocused:Connect(function()
	naJanela = true
	recomecar(1)
end)
jogador:GetAttributeChangedSignal("NoMenu"):Connect(function()
	recomecar(ASSENTAR * 2)
end)
