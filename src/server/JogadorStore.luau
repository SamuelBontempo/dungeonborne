--!strict
-- JogadorStore: guarda um dado por jogador em um DataStore próprio. Usado pelo visual e pelo
-- inventário. Os status do RPG têm o DataService deles.

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local TENTATIVAS = 3

export type Loja = {
	carregar: (userId: number) -> (boolean, any), -- (true, dado ou nil) se leu; (false, erro) se não
	salvar: (userId: number, dado: any) -> (boolean, any),
}

local JogadorStore = {}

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

-- "campo" é onde o dado fica dentro do registro salvo
function JogadorStore.nova(nome: string, campo: string): Loja
	-- No Studio usa outro DataStore para não misturar com os dados reais
	local nomeReal = if RunService:IsStudio() then nome .. "_Studio" else nome
	local loja: DataStore? = nil
	pcall(function()
		loja = DataStoreService:GetDataStore(nomeReal)
	end)

	return {
		carregar = function(userId)
			local loja = loja
			if not loja then
				return false, "DataStore indisponível"
			end
			return tentar(function()
				local dados = loja:GetAsync(chave(userId))
				return if type(dados) == "table" then dados[campo] else nil
			end)
		end,
		salvar = function(userId, dado)
			local loja = loja
			if not loja then
				return false, "DataStore indisponível"
			end
			return tentar(function()
				return loja:UpdateAsync(chave(userId), function()
					return { Version = 1, [campo] = dado, UpdatedAt = os.time() }, { userId }
				end)
			end)
		end,
	}
end

return JogadorStore
