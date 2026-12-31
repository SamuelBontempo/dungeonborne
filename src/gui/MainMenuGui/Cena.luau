--!strict
-- Base dos cenários do menu (portão e taverna): blocos, luzes, fogo e a cópia do personagem.
-- Tudo existe só no cliente, longe do mapa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rosto = require(ReplicatedStorage:WaitForChild("Rosto")) :: any

local CHAMA_CLARA = Color3.fromHex("FFAE42")
local CHAMA_ESCURA = Color3.fromHex("E2431B")
local JUNTAS = {
	"Neck", "Left Shoulder", "Right Shoulder", "Left Hip", "Right Hip",
	"Left Elbow", "Right Elbow", "Left Knee", "Right Knee",
	"Left Forearm", "Right Forearm", "Left Shin", "Right Shin",
}

type Fogo = {
	cubos: { Part },
	posicao: Vector3,
	escala: number,
	luz: PointLight?,
	brilho: number,
	acendeEm: number?, -- instante do relógio em que acende; nil = ainda apagado
}

local Cena = {}
Cena.__index = Cena

function Cena.iniciar(classe: any, nome: string, origem: Vector3, semente: number): any
	local self = setmetatable({}, classe) :: any
	self.rng = Random.new(semente)
	self.origem = origem
	self.relogio = 0
	self.fogos = {} :: { Fogo }
	self.pasta = Instance.new("Folder")
	self.pasta.Name = nome
	return self
end

function Cena:_bloco(tamanho: Vector3, posicao: Vector3, cor: Color3, material: Enum.Material?): Part
	local parte = Instance.new("Part")
	parte.Anchored = true
	parte.CanCollide = false
	parte.CanTouch = false
	parte.CanQuery = false
	parte.TopSurface = Enum.SurfaceType.Smooth
	parte.BottomSurface = Enum.SurfaceType.Smooth
	parte.Size = tamanho
	parte.Position = self.origem + posicao
	parte.Color = cor
	parte.Material = material or Enum.Material.SmoothPlastic
	parte.CastShadow = parte.Material ~= Enum.Material.Neon
	parte.Parent = self.pasta
	return parte
end

function Cena:_luz(posicao: Vector3, cor: Color3, brilho: number, alcance: number, sombra: boolean?): PointLight
	local suporte = self:_bloco(Vector3.one * 0.2, posicao, cor)
	suporte.Transparency = 1
	suporte.CastShadow = false
	local luz = Instance.new("PointLight")
	luz.Color = cor
	luz.Brightness = brilho
	luz.Range = alcance
	luz.Shadows = sombra == true
	luz.Parent = suporte
	return luz
end

-- alcance 0 = chama sem luz própria (velas)
function Cena:_fogo(posicao: Vector3, escala: number, brilho: number, alcance: number, quantos: number?, apagado: boolean?): Fogo
	local cubos = {}
	for _ = 1, quantos or 8 do
		table.insert(cubos, self:_bloco(Vector3.one * 0.05, posicao, CHAMA_CLARA, Enum.Material.Neon))
	end
	local luz = if alcance > 0
		then self:_luz(posicao + Vector3.new(0, escala, escala * 0.8), Color3.fromHex("FF9A4A"), 0, alcance)
		else nil
	if luz then
		luz:AddTag("LuzComSombra")
	end
	local fogo: Fogo = {
		cubos = cubos,
		posicao = self.origem + posicao,
		escala = escala,
		luz = luz,
		brilho = brilho,
		acendeEm = if apagado then nil else -1,
	}
	table.insert(self.fogos, fogo)
	return fogo
end

-- Avança o relógio e as chamas
function Cena:passarTempo(dt: number)
	self.relogio += dt
	local t: number = self.relogio
	for indice, fogo: Fogo in self.fogos do
		local forca = if fogo.acendeEm then math.clamp((t - fogo.acendeEm) / 0.35, 0, 1) else 0
		local e = fogo.escala * forca
		for i, parte in fogo.cubos do
			local fase = (t * 0.8 + i / #fogo.cubos + indice * 0.21) % 1
			local giro = i * 2.4 + indice
			local raio = 0.45 * e * (1 - fase)
			parte.Transparency = if forca > 0 then 0 else 1
			parte.Size = Vector3.one * math.max(0.05, (1 - fase) * 0.95 * e)
			parte.CFrame = CFrame.new(fogo.posicao + Vector3.new(math.cos(giro) * raio, fase * 2.6 * e, math.sin(giro) * raio))
			parte.Color = CHAMA_CLARA:Lerp(CHAMA_ESCURA, fase)
		end
		if fogo.luz then
			fogo.luz.Brightness = forca * fogo.brilho * (0.88 + 0.12 * math.noise(t * 3, indice * 7) * 2)
		end
	end
end

-- Põe no cenário uma cópia do personagem, sem scripts nem Humanoid. Devolve false se não deu.
function Cena:copiarHeroi(personagem: Model, base: CFrame): boolean
	local arquivavel = personagem.Archivable
	personagem.Archivable = true
	local copia = personagem:Clone()
	personagem.Archivable = arquivavel
	local torso = copia and copia:FindFirstChild("Torso") :: BasePart?
	if not copia or not torso then
		return false
	end
	-- A arma, a bainha e o escudo do jogo (Porte) não entram: no portão a espada já está fincada ao lado
	for _, nome in { "Arma", "Bainha", "Escudo", "Arco", "Flecha", "Aljava" } do
		local modelo = copia:FindFirstChild(nome)
		if modelo then
			modelo:Destroy()
		end
	end
	for _, item in copia:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Humanoid") or item:IsA("ForceField") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = item == torso
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
			item.Massless = true
		end
	end
	copia.Name = "Heroi"
	copia.Parent = self.pasta

	self.heroi = copia
	self.heroiBase = base
	self.heroiTorso = torso
	self.heroiJuntas = {}
	for _, junta in copia:GetDescendants() do
		if junta:IsA("Motor6D") and table.find(JUNTAS, junta.Name) then
			junta.Transform = CFrame.identity
			self.heroiJuntas[junta.Name] = { junta = junta, c0 = junta.C0 }
		end
	end
	return true
end

-- Gira a junta em eixos do Torso, qualquer que seja a orientação do C0
function Cena:girarJunta(nome: string, rx: number, ry: number, rz: number)
	local dados = self.heroiJuntas[nome]
	if dados then
		local c0: CFrame = dados.c0
		dados.junta.C0 = CFrame.new(c0.Position) * CFrame.Angles(rx, ry, rz) * c0.Rotation
	end
end

-- Dobra um cotovelo (para a frente) ou um joelho (para trás). O do meio gira metade e a peça de baixo, o resto
function Cena:dobrar(lado: string, cotovelo: number, joelho: number)
	self:girarJunta(lado .. " Elbow", cotovelo / 2, 0, 0)
	self:girarJunta(lado .. " Forearm", cotovelo / 2, 0, 0)
	self:girarJunta(lado .. " Knee", -joelho / 2, 0, 0)
	self:girarJunta(lado .. " Shin", -joelho / 2, 0, 0)
end

-- O herói pisca
function Cena:animarRosto(dt: number)
	if self.heroi then
		Rosto.atualizar(self.heroi, nil, 10, dt)
	end
end

-- Ponto do cenário em coordenadas do mundo
function Cena:ponto(p: Vector3): Vector3
	return self.origem + p
end

-- Escondido, o cenário continua montado mas não é desenhado
function Cena:mostrar(visivel: boolean)
	self.pasta.Parent = if visivel then workspace else nil
end

function Cena:destruir()
	self.pasta:Destroy()
end

return Cena
