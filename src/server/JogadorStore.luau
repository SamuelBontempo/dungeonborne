--!strict
-- JogadorStore: guarda um dado por jogador em um DataStore próprio. Usado pelo visual e pelo
-- inventário. Os status do RPG têm o DataService deles.

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local TENTATIVAS = 3
local AO_SALVAR = 5 -- insiste mais: quem está saindo não tem outra chance (uns 10 segundos)

-- Attribute do Player quando algum dado dele não carregou: joga com o padrão e nada é salvo por cima do que existe.
-- O AvisoSave (cliente) avisa na tela
local SEM_SAVE = "SemSave"

export type Loja = {
	carregar: (userId: number) -> (boolean, any), -- (true, dado ou nil) se leu; (false, erro) se não
	salvar: (userId: number, dado: any) -> (boolean, any),
}

local JogadorStore = {}
local salvando = 0 -- saves em andamento, de todas as lojas

local function chave(userId: number): string
	return "Player_" .. tostring(userId)
end

-- Studio sem acesso ao DataStore: nem adianta tentar de novo
local function semAcesso(erro: any): boolean
	return string.find(tostring(erro), "Studio", 1, true) ~= nil
end

local function tentar(acao: () -> any, vezes: number?): (boolean, any)
	local limite = vezes or TENTATIVAS
	local ok, resultado = false, "DataStore indisponível" :: any
	for tentativa = 1, limite do
		ok, resultado = pcall(acao)
		if ok or semAcesso(resultado) then
			break
		end
		if tentativa < limite then
			task.wait(tentativa)
		end
	end
	return ok, resultado
end

JogadorStore.tentar = tentar -- para quem tem DataStore próprio (guildas)
JogadorStore.SEM_SAVE = SEM_SAVE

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
			salvando += 1
			local ok, resultado = tentar(function()
				return loja:UpdateAsync(chave(userId), function()
					return { Version = 1, [campo] = dado, UpdatedAt = os.time() }, { userId }
				end)
			end, AO_SALVAR)
			salvando -= 1
			return ok, resultado
		end,
	}
end

-- Quem sai junto com o servidor começa a salvar no PlayerRemoving: sem esta espera o servidor
-- desligaria no meio e a última mudança se perderia
game:BindToClose(function()
	local limite = os.clock() + 25
	task.wait() -- os saves da saída começam neste mesmo instante
	while salvando > 0 and os.clock() < limite do
		task.wait(0.1)
	end
end)

return JogadorStore
