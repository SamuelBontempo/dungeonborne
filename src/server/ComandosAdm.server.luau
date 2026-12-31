--!strict
-- ComandosAdm: os comandos de chat dos ADMs, que valem em si mesmo ou em outros jogadores ("/nivel 20", "/nivel fulano 20",
-- "/curar todos"). No jogo só quem está em ADMS usa; no Studio qualquer um, para testar.
-- A resposta vai só para quem digitou, pelo RemoteEvent "AdmEvent" (o ComandosAdm do cliente escreve no chat).
-- ADM novo = uma linha em ADMS. Comando novo = uma chamada de "comando" no fim do arquivo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Iluminacao = require(ReplicatedStorage:WaitForChild("Iluminacao")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local RPGConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RPGConfig")) :: any
local InventarioService = require(script.Parent:WaitForChild("InventarioService")) :: any
local StatusService = require(script.Parent:WaitForChild("RPG"):WaitForChild("StatusService")) :: any

-- UserId do Roblox
local ADMS: { [number]: boolean } = {
	[4118546444] = true, -- Samuel
}

local LADO = 5 -- studs entre quem foi teleportado e o destino
local ESPERA_MAPA = 2 -- segundos, no máximo, esperando o mapa do destino carregar

local evento = Instance.new("RemoteEvent")
evento.Name = "AdmEvent"
evento.Parent = ReplicatedStorage

local function ehAdm(jogador: Player): boolean
	return RunService:IsStudio() or ADMS[jogador.UserId] == true
end

-- O cliente lê o Attribute para mostrar os comandos ao digitar "/". Quem decide é sempre o ehAdm
local function entrar(jogador: Player)
	jogador:SetAttribute("Adm", ehAdm(jogador))
end
Players.PlayerAdded:Connect(entrar)
for _, jogador in Players:GetPlayers() do
	entrar(jogador)
end

--------------------------------------------------------------------------------
-- QUEM
--------------------------------------------------------------------------------

-- "eu", "todos" ou o começo do nome (de usuário ou de exibição). Sem ninguém, devolve o motivo
local function achar(texto: string, adm: Player): ({ Player }, string)
	local buscado = string.lower(texto)
	if buscado == "eu" then
		return { adm }, ""
	elseif buscado == "todos" then
		return Players:GetPlayers(), ""
	end
	buscado = string.gsub(buscado, "^@", "")
	if buscado == "" then
		return {}, "Falta o nome do jogador."
	end
	local parecidos: { Player } = {}
	for _, jogador in Players:GetPlayers() do
		local nome, exibicao = string.lower(jogador.Name), string.lower(jogador.DisplayName)
		if nome == buscado then
			return { jogador }, ""
		elseif string.sub(nome, 1, #buscado) == buscado or string.sub(exibicao, 1, #buscado) == buscado then
			table.insert(parecidos, jogador)
		end
	end
	if #parecidos > 1 then
		local nomes = {}
		for _, jogador in parecidos do
			table.insert(nomes, jogador.Name)
		end
		return {}, `Mais de um jogador começa com "{texto}": {table.concat(nomes, ", ")}.`
	end
	return parecidos, `Nenhum jogador se chama "{texto}".`
end

local function nomes(lista: { Player }): string
	local textos = {}
	for _, jogador in lista do
		table.insert(textos, jogador.Name)
	end
	return table.concat(textos, ", ")
end

local function semMim(lista: { Player }, adm: Player): { Player }
	local outros = {}
	for _, jogador in lista do
		if jogador ~= adm then
			table.insert(outros, jogador)
		end
	end
	return outros
end

-- Humanoid de quem está vivo e já saiu do menu inicial
local function vivo(jogador: Player): (Humanoid?, Model?)
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and not jogador:GetAttribute("NoMenu") then
		return humanoid, personagem
	end
	return nil, nil
end

-- Leva o jogador para perto de outro. "giro" espalha quando vão vários
local function levar(jogador: Player, destino: Player, giro: number): boolean
	local _, alvo = vivo(destino)
	if not vivo(jogador) or not alvo then
		return false
	end
	local lugar = alvo:GetPivot() * CFrame.Angles(0, giro, 0) * CFrame.new(0, 0, LADO)
	task.spawn(function()
		pcall(function()
			jogador:RequestStreamAroundAsync(lugar.Position, ESPERA_MAPA)
		end)
		local _, personagem = vivo(jogador)
		if personagem then
			personagem:PivotTo(lugar)
		end
	end)
	return true
end

--------------------------------------------------------------------------------
-- COMANDOS
--------------------------------------------------------------------------------

local ajuda: { string } = {}

-- "fazer" recebe o ADM e as palavras depois do comando, e devolve a resposta
local function comando(nome: string, uso: string, fazer: (Player, { string }) -> string)
	table.insert(ajuda, `/{nome} {uso}`)
	local novo = Instance.new("TextChatCommand")
	novo.Name = `Adm_{nome}`
	novo.PrimaryAlias = `/{nome}`
	novo.AutocompleteVisible = false -- o cliente de cada ADM liga para si
	novo.Triggered:Connect(function(origem: TextSource, texto: string)
		local adm = Players:GetPlayerByUserId(origem.UserId)
		if not adm or not ehAdm(adm) then
			return
		end
		local palavras = string.split((string.gsub(string.match(texto, "^%S+%s+(.-)%s*$") or "", "%s+", " ")), " ")
		if palavras[1] == "" then
			palavras = {}
		end
		evento:FireClient(adm, fazer(adm, palavras))
	end)
	novo.Parent = TextChatService
end

-- Comando que vale para cada jogador escolhido. "fazer" devolve se deu certo; "poupaMim" tira o ADM do "todos"
local function emCada(adm: Player, quem: string?, feito: string, poupaMim: boolean, fazer: (Player, number) -> boolean): string
	local lista, motivo = achar(quem or "eu", adm)
	if poupaMim and quem and string.lower(quem) == "todos" then
		lista, motivo = semMim(lista, adm), "Não há outros jogadores no servidor."
	end
	if #lista == 0 then
		return motivo
	end
	local certos, errados = {}, {}
	for i, jogador in lista do
		table.insert(if fazer(jogador, i / #lista * math.pi * 2) then certos else errados, jogador)
	end
	local partes = {}
	if #certos > 0 then
		table.insert(partes, `{feito}: {nomes(certos)}.`)
	end
	if #errados > 0 then
		table.insert(partes, `Não deu agora (no menu, morto ou carregando): {nomes(errados)}.`)
	end
	return table.concat(partes, " ")
end

-- Lê "[jogador] número"
local function quemENumero(palavras: { string }): (string?, number?)
	local numero = palavras[#palavras]
	if #palavras > 2 or not numero or not string.match(numero, "^%d+$") then
		return nil, nil
	end
	return if #palavras == 2 then palavras[1] else nil, tonumber(numero)
end

comando("nivel", "[jogador] 20", function(adm, palavras)
	local quem, nivel = quemENumero(palavras)
	if not nivel then
		return "Use /nivel 20 ou /nivel jogador 20."
	end
	nivel = math.clamp(nivel, 1, RPGConfig.NivelMaximo)
	return emCada(adm, quem, `Nível {nivel}, com os pontos devolvidos`, false, function(jogador)
		return StatusService.Set(jogador, "EXP", 0)
			and StatusService.Set(jogador, "LVL", nivel)
			and StatusService.Redistribuir(jogador)
	end)
end)

comando("exp", "[jogador] 500", function(adm, palavras)
	local quem, quanto = quemENumero(palavras)
	if not quanto or quanto < 1 then
		return "Use /exp 500 ou /exp jogador 500."
	end
	return emCada(adm, quem, `+{quanto} de EXP`, false, function(jogador)
		return StatusService.AddExp(jogador, quanto)
	end)
end)

-- Lê "nome do item [qualidade]"
local function lerItem(pedido: string): (string?, number?)
	local nome, qualidade = string.match(pedido, "^(.-)%s+(%d+)%%?$")
	return Itens.procurar(nome or pedido), tonumber(qualidade)
end

comando("item", "[jogador] nome do item [qualidade]", function(adm, palavras)
	local quem: string? = nil
	local id, qualidade = lerItem(table.concat(palavras, " "))
	if not id and #palavras > 1 then
		quem = palavras[1]
		id, qualidade = lerItem(table.concat(palavras, " ", 2))
	end
	if not id then
		return `Nenhum item se chama "{table.concat(palavras, " ")}".`
	end
	local cheios = {}
	local resposta = emCada(adm, quem, `Item {Itens.obter(id).nome}`, false, function(jogador)
		if InventarioService.dar(jogador, id, 1, qualidade) > 0 then
			table.insert(cheios, jogador)
			return false
		end
		return true
	end)
	return if #cheios > 0 then resposta .. " A mochila pode estar cheia." else resposta
end)

comando("curar", "[jogador]", function(adm, palavras)
	return emCada(adm, palavras[1], "Vida, SP e mana cheios", false, function(jogador)
		if not vivo(jogador) then
			return false
		end
		for _, nome in { "HP", "SP", "MP" } do
			StatusService.Set(jogador, nome, StatusService.GetStat(jogador, `Max{nome}`) or 0)
		end
		return true
	end)
end)

-- O Combate lê o Attribute: o golpe acerta, mas não tira vida
comando("imortal", "[jogador] (de novo desliga)", function(adm, palavras)
	local lista, motivo = achar(palavras[1] or "eu", adm)
	if #lista == 0 then
		return motivo
	end
	-- Em vários, todos ficam iguais
	local liga = not lista[1]:GetAttribute("Imortal")
	for _, jogador in lista do
		jogador:SetAttribute("Imortal", if liga then true else nil)
	end
	return `Imortal {if liga then "ligado" else "desligado"}: {nomes(lista)}.`
end)

comando("matar", "jogador", function(adm, palavras)
	if not palavras[1] then
		return "Use /matar jogador."
	end
	return emCada(adm, palavras[1], "Morto", true, function(jogador)
		local humanoid = vivo(jogador)
		if humanoid then
			humanoid.Health = 0
		end
		return humanoid ~= nil
	end)
end)

comando("ir", "jogador", function(adm, palavras)
	local lista, motivo = achar(palavras[1] or "", adm)
	local destino = lista[1]
	if not destino then
		return motivo
	elseif #lista > 1 or destino == adm then
		return "Escolha um outro jogador."
	end
	return if levar(adm, destino, 0) then `Indo até {destino.Name}.` else `Não deu agora: você ou {destino.Name} está no menu ou morto.`
end)

comando("trazer", "jogador", function(adm, palavras)
	if not palavras[1] then
		return "Use /trazer jogador."
	end
	return emCada(adm, palavras[1], "Trazendo", true, function(jogador, giro)
		return jogador ~= adm and levar(jogador, adm, giro)
	end)
end)

comando("expulsar", "jogador [motivo]", function(adm, palavras)
	if not palavras[1] then
		return "Use /expulsar jogador."
	end
	local motivo = table.concat(palavras, " ", 2)
	return emCada(adm, palavras[1], "Expulso", true, function(jogador)
		jogador:Kick(if motivo ~= "" then `Você foi expulso por um ADM: {motivo}` else "Você foi expulso por um ADM.")
		return true
	end)
end)

-- Muda o horário do mapa para todos. Quem acerta a luz é o Iluminacao, em cada cliente
comando("hora", "22 ou 6:30 (sozinho volta ao normal)", function(_adm, palavras)
	local horas, minutos = string.match(palavras[1] or "", "^(%d+)[:h]?(%d*)$")
	if palavras[1] and not horas then
		return "Use /hora 22 ou /hora 6:30."
	end
	workspace:SetAttribute(Iluminacao.HORA, if horas
		then ((tonumber(horas) :: number) + (tonumber(minutos) or 0) / 60) % 24
		else nil)
	return if horas then `Horário: {palavras[1]}.` else "Horário normal."
end)

comando("adm", "(esta lista)", function()
	return `Comandos de ADM. Jogador = começo do nome, "eu" ou "todos".\n{table.concat(ajuda, "\n")}`
end)
