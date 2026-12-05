--!strict
-- Every physical object players can drag, carry and lash. One entry per item id.
-- Phase 1 uses the physical fields (Size, Mass, Attachable...). The economy fields (FuelValue, Value, Rarity) are
-- declared now so the furnace, shops and loot tables of later phases read the same definitions.

export type Equipment = {
	Kind: string, -- "Turret" | "Harpoon" | "Cannon" | "Barricade" | "Searchlight" | "Storage" ...
	Functional: boolean, -- false = placeholder (Phase 1); true when a system drives it
	MountFacing: string?, -- "Any" (default) or "Outboard": a hint for future aiming arcs
}

export type ItemDefinition = {
	Id: string,
	DisplayName: string,
	Category: string, -- Cargo | Fuel | Treasure | Furniture | Material | Defense
	Size: Vector3, -- collision box (studs); the model's Root part has exactly this size
	Mass: number, -- in Roblox mass units; heavier items lag behind the cursor and slow the carrier
	Attachable: boolean,
	Tags: { string }, -- shown on the hover label
	FuelValue: number?, -- seconds of steam when burned (Phase 2 furnace)
	Value: number?, -- sale price (Phase 2 shops)
	Rarity: string?, -- Common | Uncommon | Rare | Cursed
	Equipment: Equipment?,
	Model: string, -- ItemModels builder name
}

local ItemDefinitions = {}

local defs: { [string]: ItemDefinition } = {
	Crate = {
		Id = "Crate",
		DisplayName = "Wooden Crate",
		Category = "Cargo",
		Size = Vector3.new(3, 3, 3),
		Mass = 30,
		Attachable = true,
		Tags = { "Cargo", "Fuel" },
		FuelValue = 25,
		Value = 10,
		Rarity = "Common",
		Model = "Crate",
	},
	Barrel = {
		Id = "Barrel",
		DisplayName = "Barrel",
		Category = "Cargo",
		Size = Vector3.new(2.6, 3.4, 2.6),
		Mass = 45,
		Attachable = true,
		Tags = { "Cargo", "Fuel" },
		FuelValue = 30,
		Value = 12,
		Rarity = "Common",
		Model = "Barrel",
	},
	TreasureChest = {
		Id = "TreasureChest",
		DisplayName = "Treasure Chest",
		Category = "Treasure",
		Size = Vector3.new(3.6, 2.6, 2.4),
		Mass = 60,
		Attachable = true,
		Tags = { "Treasure", "Sellable" },
		Value = 150,
		Rarity = "Rare",
		Model = "TreasureChest",
	},
	Plank = {
		Id = "Plank",
		DisplayName = "Wooden Plank",
		Category = "Material",
		Size = Vector3.new(1.2, 0.35, 7),
		Mass = 6,
		Attachable = true,
		Tags = { "Material", "Fuel" },
		FuelValue = 10,
		Value = 2,
		Rarity = "Common",
		Model = "Plank",
	},
	Chair = {
		Id = "Chair",
		DisplayName = "Old Chair",
		Category = "Furniture",
		Size = Vector3.new(2.2, 4, 2.2),
		Mass = 14,
		Attachable = true,
		Tags = { "Furniture", "Fuel" },
		FuelValue = 18,
		Value = 5,
		Rarity = "Common",
		Model = "Chair",
	},
	Table = {
		Id = "Table",
		DisplayName = "Galley Table",
		Category = "Furniture",
		Size = Vector3.new(5, 2.8, 3.2),
		Mass = 35,
		Attachable = true,
		Tags = { "Furniture", "Fuel" },
		FuelValue = 35,
		Value = 8,
		Rarity = "Common",
		Model = "Table",
	},
	Barricade = {
		Id = "Barricade",
		DisplayName = "Plank Barricade",
		Category = "Defense",
		Size = Vector3.new(6, 4, 0.8),
		Mass = 40,
		Attachable = true,
		Tags = { "Defense", "Fuel" },
		FuelValue = 30,
		Value = 6,
		Rarity = "Common",
		Equipment = { Kind = "Barricade", Functional = false },
		Model = "Barricade",
	},
	DeckGun = {
		Id = "DeckGun",
		DisplayName = "Deck Gun (placeholder)",
		Category = "Defense",
		Size = Vector3.new(3.4, 3.6, 3.4),
		Mass = 120,
		Attachable = true,
		Tags = { "Defense", "Heavy" },
		Value = 300,
		Rarity = "Uncommon",
		Equipment = { Kind = "Turret", Functional = false, MountFacing = "Any" },
		Model = "DeckGun",
	},
}

function ItemDefinitions.get(id: string): ItemDefinition?
	return defs[id]
end

function ItemDefinitions.all(): { [string]: ItemDefinition }
	return defs
end

-- The hover label's second line: category tags, then any state (Lashed is added by the client).
function ItemDefinitions.describe(def: ItemDefinition): string
	local bits = table.clone(def.Tags)
	if def.Equipment and not def.Equipment.Functional then
		table.insert(bits, "Not functional yet")
	end
	return table.concat(bits, "  ·  ")
end

return ItemDefinitions
