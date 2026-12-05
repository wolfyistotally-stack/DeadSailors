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

	-- Phase 2A: loot that prefabs' Loot / Fuel / Valuable markers will hold (the loot system arrives in Phase 2B+).
	-- Same physical item architecture: drag, rotate, lash. Selling and burning are not implemented yet.
	Sack = {
		Id = "Sack",
		DisplayName = "Grain Sack",
		Category = "Cargo",
		Size = Vector3.new(1.8, 2.4, 1.4),
		Mass = 18,
		Attachable = true,
		Tags = { "Cargo", "Fuel" },
		FuelValue = 6,
		Value = 6,
		Rarity = "Common",
		Model = "Sack",
	},
	CoalSack = {
		Id = "CoalSack",
		DisplayName = "Sack of Coal",
		Category = "Fuel",
		Size = Vector3.new(2, 2.2, 1.6),
		Mass = 30,
		Attachable = true,
		Tags = { "Fuel" },
		FuelValue = 40,
		Value = 10,
		Rarity = "Common",
		Model = "CoalSack",
	},
	Driftwood = {
		Id = "Driftwood",
		DisplayName = "Driftwood",
		Category = "Fuel",
		Size = Vector3.new(5, 0.9, 0.9),
		Mass = 8,
		Attachable = true,
		Tags = { "Fuel" },
		FuelValue = 12,
		Value = 1,
		Rarity = "Common",
		Model = "Driftwood",
	},
	Firewood = {
		Id = "Firewood",
		DisplayName = "Bundle of Firewood",
		Category = "Fuel",
		Size = Vector3.new(2.6, 1.6, 1.6),
		Mass = 12,
		Attachable = true,
		Tags = { "Fuel" },
		FuelValue = 20,
		Value = 3,
		Rarity = "Common",
		Model = "Firewood",
	},
	OilCan = {
		Id = "OilCan",
		DisplayName = "Can of Lamp Oil",
		Category = "Fuel",
		Size = Vector3.new(1.4, 2, 1.4),
		Mass = 10,
		Attachable = true,
		Tags = { "Fuel", "Flammable", "Sellable" },
		FuelValue = 35,
		Value = 12,
		Rarity = "Uncommon",
		Model = "OilCan",
	},
	GoldBar = {
		Id = "GoldBar",
		DisplayName = "Gold Bar",
		Category = "Treasure",
		Size = Vector3.new(2.4, 0.8, 1.2),
		Mass = 25,
		Attachable = true,
		Tags = { "Valuable", "Sellable" },
		Value = 60,
		Rarity = "Uncommon",
		Model = "GoldBar",
	},
	Silverware = {
		Id = "Silverware",
		DisplayName = "Bundle of Silverware",
		Category = "Treasure",
		Size = Vector3.new(2, 0.6, 1.4),
		Mass = 4,
		Attachable = true,
		Tags = { "Valuable", "Sellable" },
		Value = 20,
		Rarity = "Common",
		Model = "Silverware",
	},
	Jewelry = {
		Id = "Jewelry",
		DisplayName = "Jewellery Box",
		Category = "Treasure",
		Size = Vector3.new(1.6, 1, 1.2),
		Mass = 3,
		Attachable = true,
		Tags = { "Valuable", "Sellable" },
		Value = 45,
		Rarity = "Uncommon",
		Model = "Jewelry",
	},
	Goblet = {
		Id = "Goblet",
		DisplayName = "Silver Goblet",
		Category = "Treasure",
		Size = Vector3.new(0.9, 1.4, 0.9),
		Mass = 2,
		Attachable = true,
		Tags = { "Valuable", "Sellable" },
		Value = 30,
		Rarity = "Uncommon",
		Model = "Goblet",
	},
	Painting = {
		Id = "Painting",
		DisplayName = "Oil Painting",
		Category = "Treasure",
		Size = Vector3.new(3.6, 2.8, 0.3),
		Mass = 8,
		Attachable = true,
		Tags = { "Valuable", "Sellable", "Fuel" },
		FuelValue = 8,
		Value = 40,
		Rarity = "Uncommon",
		Model = "Painting",
	},
	Idol = {
		Id = "Idol",
		DisplayName = "Strange Idol",
		Category = "Treasure",
		Size = Vector3.new(1.4, 2.6, 1.2),
		Mass = 15,
		Attachable = true,
		Tags = { "Valuable", "Sellable", "Cursed" },
		Value = 200,
		Rarity = "Cursed",
		Model = "Idol",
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
