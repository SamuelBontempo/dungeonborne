--!strict
-- Guarda o visual escolhido por cada jogador (separado dos status do RPG).

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

-- Igual aos status: no Studio usa outro DataStore para não misturar com os dados reais
local NOME = if RunService:IsStudio() then "PlayerAppearance_v1_Studio" else "PlayerAppearance_v1"
local TENTATIVAS = 3

local AparenciaStore = {}

local loja: DataStore? = nil
pcall(function()
	loja = DataStoreService:GetDataStore(NOME)
end)

local function chave(userId: number): string
	return "Player_" .. tostring(userId)
end

-- Studio sem acesso ao DataStore: nem adianta tentar de novo
local function semAcesso(erro: any): boolean
	return string.find(tostring(erro), "Studio", 1, true) ~= nil
end

local function tentar(acao: () -> any): (boolean, any)
	local ok, resultado = false, "DataStore indisponível" :: any
	for tentativa = 1, TENTATIVAS do
		ok, resultado = pcall(acao)
		if ok or semAcesso(resultado) then
			break
		end
		if tentativa < TENTATIVAS then
			task.wait(tentativa)
		end
	end
	return ok, resultado
end

-- (true, visual ou nil) se leu; (false, erro) se não conseguiu
function AparenciaStore.carregar(userId: number): (boolean, any)
	local loja = loja
	if not loja then
		return false, "DataStore indisponível"
	end
	return tentar(function()
		local dados = loja:GetAsync(chave(userId))
		return if type(dados) == "table" then dados.Visual else nil
	end)
end

function AparenciaStore.salvar(userId: number, visual: { [string]: string }): (boolean, any)
	local loja = loja
	if not loja then
		return false, "DataStore indisponível"
	end
	return tentar(function()
		return loja:UpdateAsync(chave(userId), function()
			return { Version = 1, Visual = visual, UpdatedAt = os.time() }, { userId }
		end)
	end)
end

return AparenciaStore
