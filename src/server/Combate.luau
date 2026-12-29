--!strict
-- Combate: todo dano de golpe passa por aqui, para o bloqueio valer.
-- O que os clientes animam sai em Attributes do alvo: "ImpactoBloqueio", "DefesaQuebrada" e
-- "Atingido" são contadores, cada mudança é uma reação.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Armadura = require(ReplicatedStorage:WaitForChild("Armadura")) :: any
local CustosVigor = require(ReplicatedStorage:WaitForChild("CustosVigor")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local Status = require(ReplicatedStorage:WaitForChild("Status")) :: any
local Andamentos = require(script.Parent:WaitForChild("Andamentos")) :: any
local InventarioService = require(script.Parent:WaitForChild("InventarioService")) :: any
local Lutador = require(script.Parent:WaitForChild("Lutador"))
local VidaService = require(script.Parent:WaitForChild("VidaService")) :: any
local VigorService = require(script.Parent:WaitForChild("VigorService")) :: any

local Combate = {}

local REDUCAO_BLOQUEIO = 0.8 -- parte do dano que o bloqueio segura
local ANGULO_BLOQUEIO = 75 -- graus para cada lado da frente do personagem
local ATORDOADO = 0.85 -- segundos sem agir depois que a defesa quebra

export type Resultado = "Nada" | "Normal" | "Bloqueado" | "Quebrou"

local function somar(alvo: Model, atributo: string)
	alvo:SetAttribute(atributo, ((alvo:GetAttribute(atributo) :: number?) or 0) + 1)
end

-- O golpe vem de "origem". De costas ou muito de lado o bloqueio não pega
function Combate.bloqueia(alvo: Model, origem: Vector3): boolean
	local root = alvo:FindFirstChild("HumanoidRootPart")
	if alvo:GetAttribute("Bloqueando") ~= true or not root or not root:IsA("BasePart") then
		return false
	end
	local ate = (origem - root.Position) * Vector3.new(1, 0, 1)
	local olhar = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if ate.Magnitude < 0.05 or olhar.Magnitude < 0.05 then
		return true
	end
	return ate.Unit:Dot(olhar.Unit) >= math.cos(math.rad(ANGULO_BLOQUEIO))
end

-- O jogador paga em SP o golpe que segurou. Devolve false se o SP não deu para segurar inteiro
local function pagarBloqueio(jogador: Lutador.Quem?, dano: number, atacante: Lutador.Quem?): boolean
	if not jogador then
		return true -- bonecos não têm SP
	end
	local equipados = if jogador:IsA("Player") then InventarioService.equipados(jogador) else nil
	local custo = dano * CustosVigor.doBloqueio(equipados) * Armadura.vezes(jogador, "bloqueio")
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
function Combate.causarDano(alvo: Model, dano: number, origem: Vector3, pesado: boolean?, tranco: number?, atacante: Lutador.Quem?): (number, Resultado)
	local humanoid = alvo:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or dano <= 0 then
		return 0, "Nada"
	end
	local jogador = Lutador.de(alvo)
	if jogador and jogador:GetAttribute("NoMenu") then
		return 0, "Nada" -- ainda no menu inicial
	end
	VidaService.lutou(jogador)
	local resultado: Resultado = "Normal"
	if Combate.bloqueia(alvo, origem) then
		local aguentou = pesado or pagarBloqueio(jogador, dano, atacante)
		if not pesado then
			local corpo = atacante and Lutador.corpo(atacante)
			local atravessa = Status.marco(atacante, "INT", 30) and Status.magica(corpo and Itens.obter(corpo:GetAttribute("Arma")))
			dano *= 1 - (if atravessa then Status.BLOQUEIO_ATRAVESSADO else REDUCAO_BLOQUEIO)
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
	if resultado ~= "Bloqueado" then
		local root = alvo:FindFirstChild("HumanoidRootPart")
		local para = if root and root:IsA("BasePart") then (root.Position - origem) * Vector3.new(1, 0, 1) else Vector3.zero
		alvo:SetAttribute("AtingidoDe", if para.Magnitude > 0.05 then para.Unit else Vector3.zAxis)
		alvo:SetAttribute("AtingidoForte", pesado == true)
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
	humanoid:TakeDamage(dano)
	return dano, resultado
end

return Combate
