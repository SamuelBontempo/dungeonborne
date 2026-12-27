--!strict
-- CharacterAppearanceModule
-- Sistema modular para aplicar/trocar aparência de personagens usando os assets
-- organizados em ReplicatedStorage.CustomizationAssets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
	[string]: CategoryValue?,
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
		local limb = character:FindFirstChild(limbName)
		if limb and limb:IsA("BasePart") then
			limb.Color = skinColor
			limb.Material = skinMaterial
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
		local limb = character:FindFirstChild(styleEntry.Name)
		if limb and limb:IsA("BasePart") then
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

	local relCF = sourcePart:GetAttribute(ATTR_REL_CF)
	if typeof(relCF) == "CFrame" then
		clone.CFrame = targetLimb.CFrame * relCF
	else
		-- Fallback: alinhamento via Attachment de mesmo nome.
		local matched = false
		for _, child in clone:GetChildren() do
			if child:IsA("Attachment") then
				local limbAttachment = targetLimb:FindFirstChild(child.Name, true)
				if limbAttachment and limbAttachment:IsA("Attachment") then
					clone.CFrame = limbAttachment.WorldCFrame * child.CFrame:Inverse()
					matched = true
					break
				end
			end
		end
		if not matched then
			clone.CFrame = targetLimb.CFrame
		end
	end

	clone.Anchored = false
	clone.CanCollide = false
	clone.Massless = true
	tagInstance(clone, folderName, itemName)

	local outfitFolder = getOrCreateOutfitFolder(targetLimb)
	clone.Parent = outfitFolder

	local weld = Instance.new("WeldConstraint")
	weld.Name = "Weld"
	weld.Part0 = targetLimb
	weld.Part1 = clone
	weld.Parent = clone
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
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:AddAccessory(clone)
		else
			clone.Parent = character
		end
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

	if value == nil or value == false or value == "" or value == "None" then
		return
	end

	if typeof(value) == "table" then
		for _, entry in value do
			applyResolvedItem(character, categoryFolder, folderName, entry)
		end
	else
		applyResolvedItem(character, categoryFolder, folderName, value)
	end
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
end

return CharacterAppearanceModule
