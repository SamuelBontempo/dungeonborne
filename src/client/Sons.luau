--!strict
-- Sons: toca os sons do combate. Os áudios e as variações vêm do SonsLista (escrito por sons/gera.py); aqui ficam o
-- volume de cada um e a escolha pelo material (espada, madeira, punho, escudo) de quem bate e de quem apanha.
-- Quem percebe os momentos é o SonsCombate; os acertos vêm do Impactos.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Armadura = require(ReplicatedStorage:WaitForChild("Armadura")) :: any
local Golpes = require(ReplicatedStorage:WaitForChild("Golpes")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local Lista = require(ReplicatedStorage:WaitForChild("SonsLista")) :: any
local Golpe = require(script.Parent:WaitForChild("Golpe")) :: any

local PERTO, LONGE = 14, 95 -- studs: até onde o som sai inteiro e onde some
local VARIA_TOM, VARIA_VOLUME = 0.05, 0.12
local PESADA = -0.07 -- só um torso pesado barateia o bloqueio mais que isto (Armadura)

-- Todos os áudios têm a mesma força; a mistura é aqui
local VOLUME: { [string]: number } = {
	CorteLeve = 0.3, CorteForte = 0.48, Estocada = 0.3, VentoMadeira = 0.32, VentoSoco = 0.26, VentoEscudo = 0.4,
	AcertoLamina = 0.75, AcertoLaminaForte = 1, AcertoMadeira = 0.7, AcertoMadeiraForte = 0.95,
	AcertoPunho = 0.62, AcertoPunhoForte = 0.95, AcertoCouraca = 0.5, AcertoBoneco = 0.7,
	EscudadaMadeira = 0.85, EscudadaMetal = 0.85,
	BloqueioEspada = 0.7, BloqueioEscudoMetal = 0.8, BloqueioMadeira = 0.8, BloqueioPunho = 0.65, QuebraDefesa = 1.1,
	Sacar = 0.3, Guardar = 0.32, SacarMadeira = 0.25, GuardarMadeira = 0.3, Punhos = 0.22, PegarEscudo = 0.28, ErguerGuarda = 0.22,
	Carga = 0.2, CargaCheia = 0.32, Passo = 0.34, Rolamento = 0.42, Queda = 0.6, Folego = 0.22,
	FogoAcende = 0.5, FogoChama = 0.3, FogoLanca = 0.6, FogoExplode = 1.15,
	ArcoPuxa = 0.3, ArcoSolta = 0.55, FlechaAcerta = 0.75, FlechaCrava = 0.5,
	CirculoArcano = 0.55, FogoPilar = 1.25,
}

export type Ajuste = { volume: number?, tom: number?, pula: number? } -- "pula" = segundos do começo que já passaram

local Sons = {}

local ultima: { [string]: number } = {}

-- Uma variação que não seja a que acabou de tocar
local function sortear(familia: string, quantas: number): number
	local i = math.random(quantas)
	if quantas > 1 and i == ultima[familia] then
		i = i % quantas + 1
	end
	ultima[familia] = i
	return i
end

local function volumeEfeitos(): SoundGroup?
	local geral = SoundService:FindFirstChild("Geral")
	return geral and geral:FindFirstChild("Efeitos") :: SoundGroup?
end

-- Segundos entre o começo do som e a hora em que ele bate
function Sons.pico(familia: string): number
	return Lista[familia].pico
end

-- Toca uma variação da família, presa a uma peça ou parada num ponto do mundo
function Sons.tocar(familia: string, onde: BasePart | Vector3, ajuste: Ajuste?): Sound?
	local dados = Lista[familia]
	if not dados or dados.id == 0 then
		return nil
	end
	local extra: Ajuste = ajuste or {}
	local parte = dados.partes[sortear(familia, #dados.partes)]
	local tom = (extra.tom or 1) * (1 + (math.random() * 2 - 1) * VARIA_TOM)
	local comeco = math.min(parte[1] + (extra.pula or 0), parte[2] - 0.02)

	local lugar: Attachment
	if typeof(onde) == "Vector3" then
		lugar = Instance.new("Attachment")
		lugar.Name = "Som"
		lugar.Position = onde
		lugar.Parent = workspace.Terrain
	end
	local som = Instance.new("Sound")
	som.Name = familia
	som.SoundId = `rbxassetid://{dados.id}`
	som.Volume = VOLUME[familia] * (extra.volume or 1) * (1 - math.random() * VARIA_VOLUME)
	som.PlaybackSpeed = tom
	som.PlaybackRegionsEnabled = true
	som.PlaybackRegion = NumberRange.new(comeco, parte[2])
	som.RollOffMode = Enum.RollOffMode.InverseTapered
	som.RollOffMinDistance = PERTO
	som.RollOffMaxDistance = LONGE
	som.SoundGroup = volumeEfeitos()
	som.Parent = if typeof(onde) == "Vector3" then lugar else onde
	som:Play()
	Debris:AddItem(if typeof(onde) == "Vector3" then lugar else som, (parte[2] - comeco) / tom + 0.5)
	return som
end

-- Cala um som sem estalo
function Sons.calar(som: Sound?, tempo: number)
	if som and som.Parent then
		TweenService:Create(som, TweenInfo.new(tempo), { Volume = 0 }):Play()
		Debris:AddItem(som, tempo)
	end
end

--------------------------------------------------------------------------------
-- Materiais
--------------------------------------------------------------------------------

-- "madeira" ou "aco" do que está na mão; nil = nada
function Sons.material(personagem: Instance?, mao: string): string?
	local item = personagem and Itens.obter(personagem:GetAttribute(mao))
	return item and (item.som or "aco")
end

-- O que o golpe usa para bater: "aco", "madeira", "punho", "escudoAco" ou "escudoMadeira"
function Sons.batedor(personagem: Model?, golpe: any): string
	if golpe and golpe.bate then
		return if Sons.material(personagem, "Escudo") == "madeira" then "escudoMadeira" else "escudoAco"
	elseif golpe and golpe.punho then
		return "punho"
	end
	return Sons.material(personagem, "Arma") or "punho"
end

local ACERTO = {
	aco = { "AcertoLamina", "AcertoLaminaForte" },
	madeira = { "AcertoMadeira", "AcertoMadeiraForte" },
	flecha = { "FlechaAcerta", "FlechaAcerta" },
	punho = { "AcertoPunho", "AcertoPunhoForte" },
	escudoAco = { "EscudadaMetal", "EscudadaMetal" },
	escudoMadeira = { "EscudadaMadeira", "EscudadaMadeira" },
}

local function bloqueio(batedor: string, alvo: Model, ponto: Vector3)
	local escudo = if alvo:GetAttribute("Treino") then "madeira" else Sons.material(alvo, "Escudo")
	local guarda = escudo or Sons.material(alvo, "Arma")
	if batedor == "punho" then
		Sons.tocar("BloqueioPunho", ponto)
		if guarda == "madeira" then
			Sons.tocar("BloqueioMadeira", ponto, { volume = 0.45 })
		elseif escudo then
			Sons.tocar("BloqueioEscudoMetal", ponto, { volume = 0.35 })
		end
	elseif not guarda then
		Sons.tocar("BloqueioPunho", ponto, { volume = 1.2 })
	elseif guarda == "madeira" then
		Sons.tocar("BloqueioMadeira", ponto)
	else
		local mole = batedor == "madeira" or batedor == "flecha" or batedor == "escudoMadeira"
		Sons.tocar(if escudo or batedor == "escudoAco" then "BloqueioEscudoMetal" else "BloqueioEspada", ponto,
			{ volume = if mole then 0.4 else 1 })
		if mole then
			Sons.tocar("BloqueioMadeira", ponto, { volume = 0.8 })
		end
	end
end

-- Um golpe encostou em alguém
function Sons.impacto(atacante: Model?, alvo: Model, ponto: Vector3, pesado: boolean, bloqueado: boolean, flecha: boolean?)
	local golpe = nil :: any
	if atacante and not flecha then
		local _, atual = Golpe.atual(atacante)
		golpe = atual
	end
	local batedor = if flecha then "flecha" else Sons.batedor(atacante, golpe)
	if bloqueado then
		bloqueio(batedor, alvo, ponto)
		return
	end
	local forte = pesado or (golpe ~= nil and (golpe.fecha or golpe.aereo) == true)
	if alvo:GetAttribute("Treino") then
		Sons.tocar("AcertoBoneco", ponto, { volume = if forte then 1.25 else 1, tom = if forte then 0.88 else 1 })
		Sons.tocar(ACERTO[batedor][1], ponto, { volume = 0.35 })
		return
	end
	local grave = forte and ACERTO[batedor][1] == ACERTO[batedor][2] -- sem versão própria: a mesma, mais funda
	Sons.tocar(ACERTO[batedor][if forte then 2 else 1], ponto, { volume = if grave then 1.2 else 1, tom = if grave then 0.86 else 1 })
	if Armadura.efeito(Players:GetPlayerFromCharacter(alvo) or alvo, "bloqueio") < PESADA then
		Sons.tocar("AcertoCouraca", ponto, { volume = if forte then 1.2 else 1, tom = if batedor == "punho" then 0.85 else 1 })
	end
end

-- O vento do golpe, pelo que está na mão
function Sons.doVento(personagem: Model, golpe: any): (string, number)
	local batedor = Sons.batedor(personagem, golpe)
	local forte = golpe.pesado or golpe.fecha or golpe.aereo
	if golpe == Golpes.FoiceEstocada then
		return "Estocada", 0.85
	elseif golpe.foice then
		return if forte or golpe.giro then "CorteForte" else "CorteLeve", if golpe.pesado then 0.78 else 0.85 -- lâmina maior, mais lenta
	elseif golpe.bate then
		return "VentoEscudo", if forte then 0.85 else 1
	elseif batedor == "punho" then
		return "VentoSoco", if forte then 0.8 else 1
	elseif batedor == "madeira" then
		return "VentoMadeira", if forte then 0.82 else 1
	elseif golpe == Golpes.Estocada or golpe == Golpes.Escudo1 or golpe == Golpes.EscudoCorrida then
		return "Estocada", 1
	end
	return if forte then "CorteForte" else "CorteLeve", 1
end

-- Um exemplar de cada som fica guardado o tempo todo: sem nenhum, o Roblox descarrega o audio e o
-- proximo toque sai uns 350 ms atrasado
task.spawn(function()
	local guardados = Instance.new("Folder")
	guardados.Name = "SonsCombate"
	local pedidos = {}
	for familia, dados in Lista do
		if dados.id ~= 0 then
			local som = Instance.new("Sound")
			som.Name = familia
			som.SoundId = `rbxassetid://{dados.id}`
			som.Parent = guardados
			table.insert(pedidos, som)
		end
	end
	guardados.Parent = SoundService
	ContentProvider:PreloadAsync(pedidos)
end)

return Sons
