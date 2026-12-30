--!strict
-- Ajustes: as configurações e teclas deste jogador. Cada mudança vale na hora; o servidor só guarda
-- (PreferenciasHandler). O que existe para mudar está em Preferencias.

local ESPERA = 0.6 -- segundos sem mexer em nada antes de mandar salvar

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Preferencias = require(ReplicatedStorage:WaitForChild("Preferencias")) :: any

local jogador = Players.LocalPlayer

local Ajustes = {}

local dados = Preferencias.sanear(nil)
local mexeu = false -- o jogador já mudou algo: o que vier do servidor é mais velho
local pedido = 0
local ouvintes: { () -> () } = {}
local medido = "Medio" -- nível dos gráficos que o Desempenho achou para este aparelho

local opcoes: { [string]: any } = {}
for _, opcao in Preferencias.OPCOES do
	opcoes[opcao.id] = opcao
end

local function avisar()
	for _, ouvinte in ouvintes do
		ouvinte()
	end
end

local function mudou()
	mexeu = true
	avisar()
	pedido += 1
	local este = pedido
	task.delay(ESPERA, function()
		if este == pedido then
			(ReplicatedStorage:WaitForChild("SalvarPreferencias") :: RemoteEvent):FireServer(dados)
		end
	end)
end

-- Roda agora e sempre que qualquer configuração ou tecla mudar
function Ajustes.acompanhar(ouvinte: () -> ())
	table.insert(ouvintes, ouvinte)
	ouvinte()
end

-- Nível dos gráficos em uso: o escolhido ou, em "Automatico", o medido. "Personalizado" não é um nível
function Ajustes.nivel(): string
	local escolhido = dados.opcoes.Graficos
	return if escolhido == "Automatico" then medido else escolhido
end

-- Só o Desempenho chama. Não é escolha do jogador: não fica salvo, porque a conta pode abrir noutro aparelho
function Ajustes.medir(nivel: string)
	if nivel ~= medido then
		medido = nivel
		if dados.opcoes.Graficos == "Automatico" then
			avisar()
		end
	end
end

function Ajustes.valor(id: string): any
	if opcoes[id].doNivel then
		local pronto = Preferencias.nivel(Ajustes.nivel())
		if pronto then
			return pronto[id]
		end
	end
	return dados.opcoes[id]
end

function Ajustes.ligado(id: string): boolean
	return Ajustes.valor(id) == "Sim"
end

function Ajustes.mudar(id: string, valor: any)
	local novo = Preferencias.ajustar(opcoes[id], valor)
	if novo == Ajustes.valor(id) then
		return
	end
	-- Mexer num detalhe dos gráficos parte do que está na tela e vira "Personalizado"
	if opcoes[id].doNivel and dados.opcoes.Graficos ~= "Personalizado" then
		for outra, opcao in opcoes do
			if opcao.doNivel then
				dados.opcoes[outra] = Ajustes.valor(outra)
			end
		end
		dados.opcoes.Graficos = "Personalizado"
	end
	dados.opcoes[id] = novo
	mudou()
end

-- Nome do KeyCode ("" = sem tecla)
function Ajustes.tecla(acao: string): string
	return dados.teclas[acao]
end

-- Se a tecla já era de outra ação, as duas trocam. Devolve essa outra ação
function Ajustes.mudarTecla(acao: string, tecla: string): string?
	local antiga = dados.teclas[acao]
	if tecla == antiga or not Preferencias.teclaValida(tecla) then
		return nil
	end
	local trocada: string? = nil
	for outra, dela in dados.teclas do
		if dela == tecla then
			trocada = outra
		end
	end
	if trocada then
		dados.teclas[trocada] = antiga
	end
	dados.teclas[acao] = tecla
	mudou()
	return trocada
end

function Ajustes.restaurar(secao: string)
	local padrao = Preferencias.sanear(nil)
	if secao == "Teclas" then
		dados.teclas = padrao.teclas
	else
		for id, opcao in opcoes do
			if opcao.secao == secao then
				dados.opcoes[id] = padrao.opcoes[id]
			end
		end
	end
	mudou()
end

local function ler()
	local salvo = jogador:GetAttribute(Preferencias.ATRIBUTO)
	if mexeu or type(salvo) ~= "string" then
		return
	end
	local ok, lido = pcall(function()
		return HttpService:JSONDecode(salvo)
	end)
	if ok then
		dados = Preferencias.sanear(lido)
		avisar()
	end
end

jogador:GetAttributeChangedSignal(Preferencias.ATRIBUTO):Connect(ler)
ler()

return Ajustes
