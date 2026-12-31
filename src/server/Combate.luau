--!strict
-- Combate: todo dano de golpe passa por aqui, para o bloqueio valer.
-- O que os clientes animam sai em Attributes do alvo: "ImpactoBloqueio", "DefesaQuebrada" e
-- "Atingido" são contadores, cada mudança é uma reação. "Empurrao" é a velocidade (studs/s) com que quem
-- apanhou é jogado na direção de "AtingidoDe"; "Empurrado" conta os que ele segurou no bloqueio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Armadura = require(ReplicatedStorage:WaitForChild("Armadura")) :: any
local CustosVigor = require(ReplicatedStorage:WaitForChild("CustosVigor")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local Status = require(ReplicatedStorage:WaitForChild("Status")) :: any
local ZonaSegura = require(ReplicatedStorage:WaitForChild("ZonaSegura")) :: any
local Andamentos = require(script.Parent:WaitForChild("Andamentos")) :: any
local Lutador = require(script.Parent:WaitForChild("Lutador"))
local VidaService = require(script.Parent:WaitForChild("VidaService")) :: any
local VigorService = require(script.Parent:WaitForChild("VigorService")) :: any

local Combate = {}

-- Bloqueio sem escudo; com um, valem os números dele (campo "escudo" em Itens)
local REDUCAO_BLOQUEIO = 0.8 -- parte do dano que o bloqueio segura
local ANGULO_BLOQUEIO = 75 -- graus para cada lado da frente do personagem
local EMPURRAO = 9 -- studs/s de um golpe comum
local EMPURRAO_BLOQUEADO = 0.6 -- parte do empurrão que passa pela defesa
local PARA_PERTO, PUXAO = 3.2, 5.5 -- studs entre os dois no fim de um puxão, e studs/s por stud que falta
local ATORDOADO = 0.85 -- segundos sem agir depois que a defesa quebra

export type Resultado = "Nada" | "Normal" | "Bloqueado" | "Quebrou"

local function somar(alvo: Model, atributo: string)
	alvo:SetAttribute(atributo, ((alvo:GetAttribute(atributo) :: number?) or 0) + 1)
end

-- Números do escudo de quem apanha, ou nil. O Attribute vem do InventarioService (ou de quem monta o inimigo)
local function escudoDe(alvo: Model): any
	local item = Itens.naMao(alvo, "Escudo")
	return item and item.escudo
end

-- O golpe vem de "origem". De costas ou muito de lado o bloqueio não pega
function Combate.bloqueia(alvo: Model, origem: Vector3): boolean
	local root = alvo:FindFirstChild("HumanoidRootPart")
	local quem = Lutador.de(alvo)
	local defende = alvo:GetAttribute("Bloqueando") == true or (quem ~= nil and Andamentos.protegido(quem))
	if not defende or not root or not root:IsA("BasePart") then
		return false
	end
	local ate = (origem - root.Position) * Vector3.new(1, 0, 1)
	local olhar = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if ate.Magnitude < 0.05 or olhar.Magnitude < 0.05 then
		return true
	end
	local escudo = escudoDe(alvo)
	return ate.Unit:Dot(olhar.Unit) >= math.cos(math.rad(if escudo then escudo.angulo else ANGULO_BLOQUEIO))
end

-- O jogador paga em SP o golpe que segurou. Devolve false se o SP não deu para segurar inteiro
local function pagarBloqueio(jogador: Lutador.Quem?, alvo: Model, dano: number, atacante: Lutador.Quem?): boolean
	if not jogador then
		return true -- bonecos não têm SP
	end
	local custo = dano * CustosVigor.doBloqueio(Itens.naMao(alvo, "Escudo")) * Armadura.vezes(jogador, "bloqueio")
	if Status.marco(jogador, "END", 50) then
		custo *= Status.BLOQUEIO_BARATO
	end
	if Status.marco(atacante, "STR", 50) then
		custo *= Status.BLOQUEIO_CASTIGADO
	end
	local _, coube = VigorService.gastar(jogador, custo)
	return coube
end

-- Aplica o golpe. Um golpe pesado abre a defesa e acerta com o dano inteiro. Sem SP para segurar um
-- golpe comum o bloqueio ainda reduz o dano dele, mas a defesa abre.
-- "tranco" = segundos em que o golpe, se entrar, interrompe e segura o ataque de quem apanhou
-- "atacante" = quem bateu, para os marcos dos status dele; o dano já vem com a arma e os atributos (Ataques)
-- "repele" = studs/s com que o golpe joga quem apanhou para longe; negativo, puxa para perto de "origem"
function Combate.causarDano(alvo: Model, dano: number, origem: Vector3, pesado: boolean?, tranco: number?, atacante: Lutador.Quem?, repele: number?): (number, Resultado)
	local humanoid = alvo:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or dano <= 0 then
		return 0, "Nada"
	end
	local jogador = Lutador.de(alvo)
	if jogador and jogador:GetAttribute("NoMenu") then
		return 0, "Nada" -- ainda no menu inicial
	end
	if atacante and ZonaSegura.impede(Lutador.corpo(atacante), alvo) then
		return 0, "Nada" -- entre jogadores, na vila não
	end
	VidaService.lutou(jogador)
	local resultado: Resultado = "Normal"
	if Combate.bloqueia(alvo, origem) then
		local aguentou = pesado or pagarBloqueio(jogador, alvo, dano, atacante)
		if not pesado then
			local corpo = atacante and Lutador.corpo(atacante)
			local atravessa = Status.marco(atacante, "INT", 30) and Status.magica(Itens.naMao(corpo, "Arma"))
			local escudo = escudoDe(alvo)
			dano *= 1 - (if escudo then escudo.segura else REDUCAO_BLOQUEIO) + (if atravessa then Status.BLOQUEIO_ATRAVESSA else 0)
		end
		if pesado or not aguentou then
			resultado = "Quebrou"
			alvo:SetAttribute("Bloqueando", false)
			alvo:SetAttribute("Atordoado", true)
			somar(alvo, "DefesaQuebrada")
			local quebra = alvo:GetAttribute("DefesaQuebrada")
			task.delay(ATORDOADO, function()
				if alvo:GetAttribute("DefesaQuebrada") == quebra then
					alvo:SetAttribute("Atordoado", false)
				end
			end)
		else
			resultado = "Bloqueado"
			somar(alvo, "ImpactoBloqueio")
		end
	end
	local bloqueado = resultado == "Bloqueado"
	if not bloqueado or repele then
		local root = alvo:FindFirstChild("HumanoidRootPart")
		local para = if root and root:IsA("BasePart") then (root.Position - origem) * Vector3.new(1, 0, 1) else Vector3.zero
		local forca, sentido = repele or EMPURRAO, 1
		if forca < 0 then
			-- Puxado, ele para na frente de quem bateu, sem atravessar
			forca, sentido = math.clamp((para.Magnitude - PARA_PERTO) * PUXAO, 4, -forca), -1
		end
		alvo:SetAttribute("AtingidoDe", if para.Magnitude > 0.05 then para.Unit * sentido else Vector3.zAxis)
		alvo:SetAttribute("Empurrao", forca * (if bloqueado then EMPURRAO_BLOQUEADO else 1))
	end
	if bloqueado and repele then
		somar(alvo, "Empurrado")
	elseif not bloqueado then
		alvo:SetAttribute("AtingidoForte", pesado == true or repele ~= nil)
		local segura = if jogador and tranco and resultado == "Normal" then tranco else 0
		if segura > 0 then
			alvo:SetAttribute("TrancoDefesa", Andamentos.interromper(jogador, segura))
			alvo:SetAttribute("Bloqueando", false)
		end
		alvo:SetAttribute("Tranco", segura) -- vale para o "Atingido" que vem a seguir
		somar(alvo, "Atingido")
	end
	if humanoid.Health < humanoid.MaxHealth * Status.POUCA_VIDA and Status.marco(jogador, "VIT", 50) then
		dano *= Status.DANO_POUCA_VIDA
	end
	dano *= 1 - Armadura.efeito(jogador, "defesa")
	if jogador and jogador:GetAttribute("Imortal") then
		dano = 0 -- comando de ADM: o golpe acerta, mas não tira vida
	end
	humanoid:TakeDamage(dano)
	return dano, resultado
end

return Combate
