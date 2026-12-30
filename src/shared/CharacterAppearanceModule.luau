--!strict
-- CharacterAppearanceModule
-- Sistema modular para aplicar/trocar aparência de personagens usando os assets
-- organizados em ReplicatedStorage.CustomizationAssets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Articulacoes = require(ReplicatedStorage:WaitForChild("Articulacoes")) :: any
local Itens = require(ReplicatedStorage:WaitForChild("Itens")) :: any
local CustomizationAssets = ReplicatedStorage:WaitForChild("CustomizationAssets") :: Folder

export type ItemEntry = string | Instance | boolean
export type CategoryValue = ItemEntry | { ItemEntry }

export type AppearanceTable = {
	Shirt: CategoryValue?,
	Pants: CategoryValue?,
	Boots: CategoryValue?,
	Face: CategoryValue?,
	Hair: CategoryValue?,
	Accessories: CategoryValue?,
	-- Cores: a pele tinge cabeça, braços e rosto; o cabelo tinge o penteado e a sobrancelha.
	SkinColor: Color3?,
	HairColor: Color3?,
	[string]: any,
}

export type ApplyOptions = {
	clearUnspecified: boolean?,
}

local CharacterAppearanceModule = {}

-- Mapeamento entre as chaves aceitas em appearanceTable e as subpastas em CustomizationAssets.
local CATEGORY_KEY_TO_FOLDER: { [string]: string } = {
	Shirt = "Shirts",
	Shirts = "Shirts",
	Pants = "Pants",
	Boots = "Boots",
	Boot = "Boots",
	Face = "Faces",
	Faces = "Faces",
	Hair = "Hair",
	Accessory = "Accessories",
	Accessories = "Accessories",
}

-- Ordem determinística ao aplicar o visual completo.
local ORDERED_CATEGORIES: { string } = {
	"Shirt",
	"Pants",
	"Boots",
	"Face",
	"Hair",
	"Accessories",
}

-- Membros cujas cores/materiais são resetados para a pele base ao limpar Shirt/Pants.
local CATEGORY_DEFAULT_LIMBS: { [string]: { string } } = {
	Shirts = { "Torso" },
	Pants = { "Left Leg", "Right Leg" },
}

local ATTR_CATEGORY = "AppearanceCategory"
local ATTR_ITEM = "AppearanceItem"
local ATTR_TARGET_LIMB = "TargetLimb"
local ATTR_REL_CF = "RelativeCFrame"
local ATTR_CAPE = "Capa" -- no item: capa, manto ou cachecol que cobre a nuca
local ATTR_HIDE_WITH_CAPE = "SomeComCapa" -- na mecha: fica por dentro da capa
local ATTR_HIDE_WITH_ARMOR = "SomeComArmadura" -- na peça de roupa: volume que atravessaria o torso equipado
local ATTR_COVERED = "EquipamentoCobre" -- no personagem: categorias escondidas pelo equipamento
local ATTR_ORIGINAL_TRANSPARENCY = "TransparenciaOriginal"
local EQUIPMENT = "Equipamento" -- categoria das peças equipadas; não existe em CustomizationAssets
local ATTR_BASE_SKIN_COLOR = "BaseSkinColor"
local ATTR_BASE_SKIN_MATERIAL = "BaseSkinMaterial"
local OUTFIT_FOLDER_NAME = "Outfit"

-- Conjunto padrão que reproduz exatamente o StarterCharacter original.
CharacterAppearanceModule.DEFAULT_APPEARANCE = table.freeze({
	Shirt = "DefaultShirt",
	Pants = "DefaultPants",
	Boots = "DefaultBoots",
	Face = "DefaultFace",
	Hair = "DefaultHair",
	Accessories = table.freeze({ "DefaultBelt", "DefaultPouch" }),
}) :: AppearanceTable

local function resolveFolderName(categoryKey: string): string?
	local mapped = CATEGORY_KEY_TO_FOLDER[categoryKey]
	if mapped then
		return mapped
	end
	local directFolder = CustomizationAssets:FindFirstChild(categoryKey)
	if directFolder and directFolder:IsA("Folder") then
		return categoryKey
	end
	return nil
end

local function getBaseSkinStyle(character: Model): (Color3, Enum.Material)
	local skinColorAttr = character:GetAttribute(ATTR_BASE_SKIN_COLOR)
	local skinMatAttr = character:GetAttribute(ATTR_BASE_SKIN_MATERIAL)

	local skinColor: Color3
	if typeof(skinColorAttr) == "Color3" then
		skinColor = skinColorAttr
	else
		local head = character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			skinColor = head.Color
		else
			skinColor = Color3.fromRGB(222, 170, 130)
		end
	end

	local skinMaterial: Enum.Material = Enum.Material.SmoothPlastic
	if typeof(skinMatAttr) == "string" then
		local ok, mat = pcall(function()
			return (Enum.Material :: any)[skinMatAttr]
		end)
		if ok and typeof(mat) == "EnumItem" then
			skinMaterial = mat :: Enum.Material
		end
	else
		local head = character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			skinMaterial = head.Material
		end
	end

	return skinColor, skinMaterial
end

local function resetCategoryLimbs(character: Model, folderName: string)
	local limbs = CATEGORY_DEFAULT_LIMBS[folderName]
	if not limbs then
		return
	end
	local skinColor, skinMaterial = getBaseSkinStyle(character)
	for _, limbName in limbs do
		for _, part in Articulacoes.pecas(character, limbName) do
			part.Color = skinColor
			part.Material = skinMaterial
		end
	end
end

local function getOrCreateOutfitFolder(limb: BasePart): Folder
	local existing = limb:FindFirstChild(OUTFIT_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = OUTFIT_FOLDER_NAME
	folder.Parent = limb
	return folder
end

local function cleanupEmptyOutfitFolders(character: Model)
	for _, child in character:GetChildren() do
		if child:IsA("BasePart") then
			local outfit = child:FindFirstChild(OUTFIT_FOLDER_NAME)
			if outfit and outfit:IsA("Folder") and #outfit:GetChildren() == 0 then
				outfit:Destroy()
			end
		end
	end
end

--------------------------------------------------------------------------------
-- CORES DE PELE E CABELO
--------------------------------------------------------------------------------

local SKIN_LIMBS = { "Head", "Left Arm", "Right Arm" }
local ARMOR_COVER = "Volume" -- em ATTR_COVERED, quando há armadura no torso
local ORIGINAL_SKIN = Color3.fromRGB(222, 170, 130) -- pele para a qual os rostos foram pintados
local FACE_SKIN_DETAILS = { "Nose", "Lip_Shade", "Blush", "Freckle", "Wrinkle", "Bag", "Dimple" }

function CharacterAppearanceModule.SetSkinColor(character: Model, color: Color3)
	character:SetAttribute(ATTR_BASE_SKIN_COLOR, color)
	for _, limbName in SKIN_LIMBS do
		for _, part in Articulacoes.pecas(character, limbName) do
			part.Color = color
		end
	end
end

-- Nariz, bochechas e sardas acompanham o tom de pele. Recebe uma cópia recém-tirada do asset.
function CharacterAppearanceModule.TintFace(face: Instance, skinColor: Color3)
	for _, desc in face:GetDescendants() do
		if desc:IsA("GuiObject") then
			for _, prefix in FACE_SKIN_DETAILS do
				if string.find(desc.Name, prefix, 1, true) == 1 then
					local c = desc.BackgroundColor3
					desc.BackgroundColor3 = Color3.new(
						math.min(1, c.R * skinColor.R / ORIGINAL_SKIN.R),
						math.min(1, c.G * skinColor.G / ORIGINAL_SKIN.G),
						math.min(1, c.B * skinColor.B / ORIGINAL_SKIN.B)
					)
					break
				end
			end
		end
	end
end

local function brightness(color: Color3): number
	return color.R * 0.3 + color.G * 0.59 + color.B * 0.11
end

-- Peças de uma categoria que são fios: presilhas e amarras usam outros materiais e ficam como estão
local function strandsOf(character: Model, category: string): ({ BasePart }, number)
	local strands: { BasePart } = {}
	local total = 0
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") and desc.Material == Enum.Material.SmoothPlastic then
			local owner: Instance? = desc
			while owner and owner ~= character and owner:GetAttribute(ATTR_CATEGORY) ~= category do
				owner = owner.Parent
			end
			if owner and owner ~= character then
				table.insert(strands, desc)
				total += brightness(desc.Color)
			end
		end
	end
	return strands, math.max(total / math.max(#strands, 1), 0.01)
end

-- Pinta mantendo as mechas claras e escuras
local function tintStrands(strands: { BasePart }, average: number, color: Color3)
	for _, strand in strands do
		local factor = math.clamp(brightness(strand.Color) / average, 0.6, 1.35)
		strand.Color = if factor <= 1
			then Color3.new():Lerp(color, factor)
			else color:Lerp(Color3.new(1, 1, 1), (factor - 1) * 0.4)
	end
end

-- Troca a cor do cabelo, da barba e da sobrancelha. Sem cor escolhida o cabelo fica com a original e só a barba
-- muda, para combinar com ele (careca, ela fica como foi feita). Precisa rodar com as peças nas cores originais.
local function tintHair(character: Model, color: Color3?)
	local hair, hairAverage = strandsOf(character, "Hair")
	local beard, beardAverage = strandsOf(character, "Faces")
	local beardColor = color
	if color then
		tintStrands(hair, hairAverage, color)
	elseif #hair > 0 then
		local r, g, b = 0, 0, 0
		for _, strand in hair do
			r += strand.Color.R
			g += strand.Color.G
			b += strand.Color.B
		end
		beardColor = Color3.new(r / #hair, g / #hair, b / #hair)
	end
	if beardColor then
		tintStrands(beard, beardAverage, beardColor)
	end

	local head = character:FindFirstChild("Head")
	-- Rosto com barba: a sobrancelha acompanha
	local browColor = color or if #beard > 0 then beardColor else nil
	for _, desc in if head then head:GetDescendants() else {} do
		if desc:IsA("GuiObject") then
			if beardColor and string.find(desc.Name, "Beard", 1, true) == 1 then
				desc.BackgroundColor3 = Color3.new():Lerp(beardColor, 0.9)
			elseif browColor and string.find(desc.Name, "Brow", 1, true) then
				desc.BackgroundColor3 = Color3.new():Lerp(browColor, 0.7)
			end
		end
	end
end

-- Remove todos os itens equipados atualmente em uma categoria.
function CharacterAppearanceModule.ClearCategory(character: Model, categoryKey: string)
	local folderName = resolveFolderName(categoryKey)
	if not folderName then
		warn(string.format("[CharacterAppearanceModule] Categoria desconhecida: %s", tostring(categoryKey)))
		return
	end

	-- Remove instâncias marcadas com a categoria (parts, guis, decals, shirts, pants, accessories).
	local toDestroy: { Instance } = {}
	for _, desc in character:GetDescendants() do
		if desc:GetAttribute(ATTR_CATEGORY) == folderName then
			table.insert(toDestroy, desc)
		end
	end
	for _, inst in toDestroy do
		if inst.Parent then
			inst:Destroy()
		end
	end

	-- Limpezas extras de segurança para itens nativos não marcados.
	if folderName == "Shirts" then
		for _, child in character:GetChildren() do
			if child:IsA("Shirt") or child:IsA("ShirtGraphic") then
				child:Destroy()
			end
		end
	elseif folderName == "Pants" then
		for _, child in character:GetChildren() do
			if child:IsA("Pants") then
				child:Destroy()
			end
		end
	elseif folderName == "Faces" then
		local head = character:FindFirstChild("Head")
		if head then
			for _, child in head:GetChildren() do
				if (child:IsA("Decal") or child:IsA("SurfaceGui")) and string.lower(child.Name) == "face" then
					child:Destroy()
				end
			end
		end
	end

	resetCategoryLimbs(character, folderName)
	cleanupEmptyOutfitFolders(character)
end

local function tagInstance(inst: Instance, folderName: string, itemName: string)
	inst:SetAttribute(ATTR_CATEGORY, folderName)
	inst:SetAttribute(ATTR_ITEM, itemName)
end

local function applyLimbStyles(character: Model, stylesFolder: Folder)
	for _, styleEntry in stylesFolder:GetChildren() do
		for _, limb in Articulacoes.pecas(character, styleEntry.Name) do
			local colorAttr = styleEntry:GetAttribute("Color")
			if typeof(colorAttr) == "Color3" then
				limb.Color = colorAttr
			end
			local matAttr = styleEntry:GetAttribute("Material")
			if typeof(matAttr) == "string" then
				local ok, mat = pcall(function()
					return (Enum.Material :: any)[matAttr]
				end)
				if ok and typeof(mat) == "EnumItem" then
					limb.Material = mat :: Enum.Material
				end
			end
		end
	end
end

-- Solda com a posição escrita em C0. O WeldConstraint mede a posição só quando o modelo entra no
-- mundo: numa cópia do personagem no meio de uma animação, a peça ficava torta em relação ao membro.
local function weldTo(limb: BasePart, part: BasePart, relCF: CFrame)
	part.CFrame = limb.CFrame * relCF
	part.Anchored = false
	part.CanCollide = false
	part.Massless = true
	local weld = Instance.new("Weld")
	weld.Name = "Weld"
	weld.Part0 = limb
	weld.Part1 = part
	weld.C0 = relCF
	weld.Parent = part
end

local function attachPartToLimb(
	sourcePart: BasePart,
	targetLimb: BasePart,
	folderName: string,
	itemName: string
)
	local clone = sourcePart:Clone()

	-- Remove soldas antigas herdadas do template para evitar referências pendentes.
	for _, child in clone:GetChildren() do
		if child:IsA("WeldConstraint") or child:IsA("Weld") or child:IsA("Motor6D") then
			child:Destroy()
		end
	end

	local relAttr = sourcePart:GetAttribute(ATTR_REL_CF)
	local relCF = if typeof(relAttr) == "CFrame" then relAttr else CFrame.identity
	if typeof(relAttr) ~= "CFrame" then
		-- Fallback: alinhamento via Attachment de mesmo nome.
		for _, child in clone:GetChildren() do
			if child:IsA("Attachment") then
				local limbAttachment = targetLimb:FindFirstChild(child.Name, true)
				if limbAttachment and limbAttachment:IsA("Attachment") then
					relCF = targetLimb.CFrame:ToObjectSpace(limbAttachment.WorldCFrame * child.CFrame:Inverse())
					break
				end
			end
		end
	end

	tagInstance(clone, folderName, itemName)

	-- A peça é desenhada para o membro inteiro: com cotovelo e joelho ela vai para o lado certo da dobra, ou é cortada
	local pieces = Articulacoes.encaixar(targetLimb.Parent :: Instance, targetLimb.Name, sourcePart, relCF, folderName == EQUIPMENT)
	for i, piece in pieces do
		local copy: any = if i == #pieces then clone else clone:Clone()
		if piece.tamanho then
			copy.Size = piece.tamanho
		end
		if piece.cilindro then
			copy.Shape = Enum.PartType.Cylinder
		end
		weldTo(piece.peca, copy, piece.cf)
		copy.Parent = getOrCreateOutfitFolder(piece.peca)
	end
end

local function applySingleInstance(
	character: Model,
	inst: Instance,
	folderName: string,
	itemName: string,
	inheritedLimbName: string?
)
	if inst:IsA("Folder") and inst.Name == "LimbStyles" then
		applyLimbStyles(character, inst)
		return
	end

	if inst:IsA("Shirt") or inst:IsA("Pants") or inst:IsA("ShirtGraphic") then
		local clone = inst:Clone()
		tagInstance(clone, folderName, itemName)
		clone.Parent = character
		return
	end

	if inst:IsA("Accessory") then
		local clone = inst:Clone()
		tagInstance(clone, folderName, itemName)
		-- Encaixa peça por peça antes de entrar no personagem: o AddAccessory só leva o Handle e
		-- deixa para trás as mechas presas a ele por WeldConstraint (e não funciona nos bonecos do
		-- menu, que não têm Humanoid).
		local head = character:FindFirstChild("Head")
		local handle = clone:FindFirstChild("Handle")
		if head and head:IsA("BasePart") and handle and handle:IsA("BasePart") then
			local toHead = CFrame.new(0, 0.5, 0) * clone.AttachmentPoint:Inverse() * handle.CFrame:Inverse()
			for _, desc in clone:GetDescendants() do
				if desc:IsA("JointInstance") or desc:IsA("WeldConstraint") then
					desc:Destroy()
				end
			end
			for _, desc in clone:GetDescendants() do
				if desc:IsA("BasePart") then
					weldTo(head, desc, toHead * desc.CFrame)
				end
			end
		end
		clone.Parent = character
		return
	end

	if inst:IsA("SurfaceGui") or inst:IsA("Decal") then
		local limbNameAttr = inst:GetAttribute(ATTR_TARGET_LIMB)
		local targetLimbName = if typeof(limbNameAttr) == "string"
			then limbNameAttr
			else inheritedLimbName or "Head"
		local targetLimb = character:FindFirstChild(targetLimbName)
		if targetLimb and targetLimb:IsA("BasePart") then
			local clone = inst:Clone()
			tagInstance(clone, folderName, itemName)
			if folderName == "Faces" then
				CharacterAppearanceModule.TintFace(clone, (getBaseSkinStyle(character)))
			end
			clone.Parent = targetLimb
		else
			warn(string.format(
				"[CharacterAppearanceModule] Membro '%s' não encontrado para '%s' (%s).",
				targetLimbName,
				itemName,
				inst.Name
			))
		end
		return
	end

	if inst:IsA("BasePart") then
		local limbNameAttr = inst:GetAttribute(ATTR_TARGET_LIMB)
		local targetLimbName = if typeof(limbNameAttr) == "string"
			then limbNameAttr
			else inheritedLimbName
		if not targetLimbName then
			warn(string.format(
				"[CharacterAppearanceModule] Peça '%s' em '%s' não define TargetLimb.",
				inst.Name,
				itemName
			))
			return
		end
		local targetLimb = character:FindFirstChild(targetLimbName)
		if targetLimb and targetLimb:IsA("BasePart") then
			attachPartToLimb(inst, targetLimb, folderName, itemName)
		else
			warn(string.format(
				"[CharacterAppearanceModule] Membro '%s' não encontrado para peça '%s' (%s).",
				targetLimbName,
				itemName,
				inst.Name
			))
		end
		return
	end

	-- Folder ou Model intermediário (ex.: subpasta "Left Leg", "Torso", ou item completo).
	if inst:IsA("Folder") or inst:IsA("Model") then
		local nextLimb = inheritedLimbName
		if character:FindFirstChild(inst.Name) then
			nextLimb = inst.Name
		end
		for _, child in inst:GetChildren() do
			applySingleInstance(character, child, folderName, itemName, nextLimb)
		end
	end
end

local function applyResolvedItem(
	character: Model,
	categoryFolder: Folder,
	folderName: string,
	entry: ItemEntry
)
	if entry == false or entry == "" or entry == "None" then
		return
	end

	local itemAsset: Instance? = nil
	if typeof(entry) == "Instance" then
		itemAsset = entry
	elseif typeof(entry) == "string" then
		itemAsset = categoryFolder:FindFirstChild(entry)
		if not itemAsset then
			warn(string.format(
				"[CharacterAppearanceModule] Item '%s' não encontrado em CustomizationAssets.%s.",
				entry,
				folderName
			))
			return
		end
	else
		warn(string.format(
			"[CharacterAppearanceModule] Tipo inválido para item em '%s': %s.",
			folderName,
			typeof(entry)
		))
		return
	end

	if itemAsset then
		applySingleInstance(character, itemAsset, folderName, itemAsset.Name, nil)
	end
end

-- Esconde ou devolve uma peça do visual, lembrando a transparência que ela tinha
local function setHidden(part: BasePart, hidden: boolean)
	local original = part:GetAttribute(ATTR_ORIGINAL_TRANSPARENCY)
	if hidden and original == nil then
		part:SetAttribute(ATTR_ORIGINAL_TRANSPARENCY, part.Transparency)
		part.Transparency = 1
	elseif not hidden and type(original) == "number" then
		part.Transparency = original
		part:SetAttribute(ATTR_ORIGINAL_TRANSPARENCY, nil)
	end
end

-- O cabelo comprido entra por dentro da capa, senão os dois se atravessam nas costas. O
-- equipamento também esconde partes do visual: o elmo o cabelo e a barba em relevo (sobra a desenhada no
-- rosto), as grevas as botas, a armadura do torso os volumes da roupa.
local function refreshVisibility(character: Model)
	local accessories = CustomizationAssets:FindFirstChild("Accessories")
	local coveredAttr = character:GetAttribute(ATTR_COVERED)
	local covered = string.split(if type(coveredAttr) == "string" then coveredAttr else "", ",")
	local hasCape = false
	local parts: { BasePart } = {}
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") then
			local category = desc:GetAttribute(ATTR_CATEGORY)
			if
				desc:GetAttribute(ATTR_HIDE_WITH_CAPE)
				or desc:GetAttribute(ATTR_HIDE_WITH_ARMOR)
				or category == "Hair"
				or category == "Boots"
				or category == "Faces"
			then
				table.insert(parts, desc)
			elseif not hasCape and accessories and category == "Accessories" then
				local item = accessories:FindFirstChild(desc:GetAttribute(ATTR_ITEM) :: string)
				hasCape = item ~= nil and item:GetAttribute(ATTR_CAPE) == true
			end
		end
	end
	for _, part in parts do
		local category = part:GetAttribute(ATTR_CATEGORY) :: any
		local isCovered = table.find(covered, if category == "Faces" then "Hair" else category) ~= nil
			or (part:GetAttribute(ATTR_HIDE_WITH_ARMOR) == true and table.find(covered, ARMOR_COVER) ~= nil)
		setHidden(part, isCovered or (hasCape and part:GetAttribute(ATTR_HIDE_WITH_CAPE) == true))
	end
end

-- Veste os itens equipados ({ espaço = id do item }) por cima do visual, no lugar dos anteriores.
-- {} tira tudo. Armas da mão direita ficam de fora: quem põe na mão é o Saque.
function CharacterAppearanceModule.ApplyEquipment(character: Model, equipped: { [string]: string })
	local old: { Instance } = {}
	for _, desc in character:GetDescendants() do
		if desc:GetAttribute(ATTR_CATEGORY) == EQUIPMENT then
			table.insert(old, desc)
		end
	end
	for _, inst in old do
		inst:Destroy()
	end
	local models = ReplicatedStorage:FindFirstChild("Equipamentos")
	local covered: { string } = {}
	for _, id in equipped do
		local item = Itens.obter(id)
		if item and not item.arma and not item.escudo then
			local model = models and item.modelo and models:FindFirstChild(item.modelo)
			if model then
				applySingleInstance(character, model, EQUIPMENT, id, nil)
			end
			if item.espaco == "Torso" then
				table.insert(covered, ARMOR_COVER)
			end
			for _, category in item.cobre or {} do
				table.insert(covered, category)
			end
		end
	end
	character:SetAttribute(ATTR_COVERED, table.concat(covered, ","))
	cleanupEmptyOutfitFolders(character)
	refreshVisibility(character)
end

-- Aplica um ou mais itens em uma única categoria, limpando os antigos antes.
function CharacterAppearanceModule.ApplyCategory(
	character: Model,
	categoryKey: string,
	value: CategoryValue?
)
	local folderName = resolveFolderName(categoryKey)
	if not folderName then
		warn(string.format("[CharacterAppearanceModule] Categoria desconhecida: %s", tostring(categoryKey)))
		return
	end

	local categoryFolder = CustomizationAssets:FindFirstChild(folderName)
	if not categoryFolder or not categoryFolder:IsA("Folder") then
		warn(string.format("[CharacterAppearanceModule] Pasta CustomizationAssets.%s não encontrada.", folderName))
		return
	end

	CharacterAppearanceModule.ClearCategory(character, folderName)

	if typeof(value) == "table" then
		for _, entry in value do
			applyResolvedItem(character, categoryFolder, folderName, entry)
		end
	elseif value ~= nil then
		applyResolvedItem(character, categoryFolder, folderName, value)
	end

	refreshVisibility(character)
end

-- Aplica a tabela de aparência ao personagem.
-- Cada categoria presente em appearanceTable é limpa antes de receber os novos itens.
-- Para limpar uma categoria explicitamente, passe "", "None", false ou {}.
-- Passe options.clearUnspecified = true para limpar também as categorias omitidas.
function CharacterAppearanceModule.ApplyAppearance(
	character: Model,
	appearanceTable: AppearanceTable,
	options: ApplyOptions?
)
	if not character or not character:IsA("Model") then
		warn("[CharacterAppearanceModule] ApplyAppearance recebeu um personagem inválido.")
		return
	end

	local clearUnspecified = if options and options.clearUnspecified then true else false
	local appliedFolders: { [string]: boolean } = {}

	-- A pele vem antes: camisa, calça e rosto partem dela
	if appearanceTable.SkinColor then
		CharacterAppearanceModule.SetSkinColor(character, appearanceTable.SkinColor)
	end

	for _, key in ORDERED_CATEGORIES do
		local folderName = CATEGORY_KEY_TO_FOLDER[key]
		local value = appearanceTable[key]
		if value == nil and folderName ~= key then
			value = appearanceTable[folderName]
		end

		if value ~= nil then
			appliedFolders[folderName] = true
			CharacterAppearanceModule.ApplyCategory(character, folderName, value)
		elseif clearUnspecified and not appliedFolders[folderName] then
			appliedFolders[folderName] = true
			CharacterAppearanceModule.ClearCategory(character, folderName)
		end
	end

	-- Suporta eventuais categorias extras adicionadas no futuro dentro de CustomizationAssets.
	for key, value in appearanceTable do
		local folderName = resolveFolderName(key)
		if folderName and not appliedFolders[folderName] then
			appliedFolders[folderName] = true
			CharacterAppearanceModule.ApplyCategory(character, folderName, value)
		end
	end

	-- Só vale junto com Hair e Face, que devolvem o penteado e a barba às cores originais
	if appearanceTable.HairColor or appearanceTable.Face then
		tintHair(character, appearanceTable.HairColor)
	end
end

return CharacterAppearanceModule
