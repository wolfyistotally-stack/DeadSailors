--!nonstrict
-- Builds registry prefabs into the world. One call per placement:
--   PrefabService.spawn(id, cframe, opts) -> record { Id, Model, CFrame, Entry, Terrain, Stats }
-- The builder (Entry.Builder = "Module.function", server/World/Prefabs/Locations/<Module>) writes parts, markers and
-- terrain operations through a Kit; terrain is stamped here in world space (TerrainStamp) and remembered so the area
-- can be cleared again (reset / despawn). The Phase 2B generator calls exactly this.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PrefabRegistry = require(ReplicatedStorage.Shared.World.PrefabRegistry)

local Prefabs = script.Parent.Prefabs
local Kit = require(Prefabs.Kit)
local Styles = require(Prefabs.Styles)
local TerrainStamp = require(script.Parent.TerrainStamp)

local PrefabService = {}

local builders: { [string]: any } = {}
for _, m in Prefabs.Locations:GetChildren() do
	if m:IsA("ModuleScript") then
		builders[m.Name] = require(m) :: any
	end
end

export type Record = {
	Id: string,
	Model: Model,
	CFrame: CFrame,
	Entry: any,
	Terrain: { any },
	Stats: { Parts: number, Lights: number, Instances: number, BuildSeconds: number },
	Options: any,
}

local function resolve(builder: string)
	local mod, fn = string.match(builder, "^(%w+)%.(%w+)$")
	local m = mod and builders[mod]
	return m and m[fn]
end

-- opts: Variant (merged over Entry.Variant), Seed, Parent, Terrain (false = skip terrain), Name
function PrefabService.spawn(id: string, cframe: CFrame, opts: any?): Record?
	opts = opts or {}
	local entry = PrefabRegistry.get(id)
	if not entry then
		warn(`[PrefabService] unknown prefab {id}`)
		return nil
	end
	local fn = resolve(entry.Builder)
	if not fn then
		warn(`[PrefabService] no builder {entry.Builder} for {id}`)
		return nil
	end
	local t0 = os.clock()
	local variant = table.clone(entry.Variant or {})
	for k, v in opts.Variant or {} do
		variant[k] = v
	end
	local model = Instance.new("Model")
	model.Name = opts.Name or id
	local seed = opts.Seed or (#id * 7919 + string.byte(id, 1))
	local kit = Kit.new(model, cframe, seed, Styles.get(variant.Style))
	local ok, err = pcall(fn, kit, variant, entry)
	if not ok then
		warn(`[PrefabService] {id} failed to build: {err}`)
	end
	model.WorldPivot = cframe
	model:SetAttribute("PrefabId", id)
	model:SetAttribute("Category", entry.Category)
	model:SetAttribute("DisplayName", entry.DisplayName)
	model:SetAttribute("BoundsCenter", entry.Center or Vector3.new(0, entry.Size.Y / 2 - 4, 0))
	model:SetAttribute("BoundsSize", entry.Size)
	model:SetAttribute("BuildOk", ok)
	if entry.Vessel then
		model:SetAttribute("VesselState", entry.Vessel.State)
		model:SetAttribute("Capturable", entry.Vessel.Capturable)
	end
	CollectionService:AddTag(model, "Prefab")
	if opts.Terrain ~= false and #kit.shared.terrain > 0 then
		TerrainStamp.apply(kit.shared.terrain, cframe)
	end
	local instances = #model:GetDescendants()
	model.Parent = opts.Parent or workspace
	return {
		Id = id,
		Model = model,
		CFrame = cframe,
		Entry = entry,
		Terrain = kit.shared.terrain,
		Stats = { Parts = kit.shared.parts, Lights = kit.shared.lights, Instances = instances, BuildSeconds = os.clock() - t0 },
		Options = opts,
	}
end

-- Removes the model and returns its area to open sea.
function PrefabService.despawn(record: Record, clearTerrain: boolean?)
	if record.Model then
		record.Model:Destroy()
	end
	if clearTerrain ~= false and #record.Terrain > 0 then
		local e = record.Entry
		local center = e.Center or Vector3.new(0, e.Size.Y / 2 - 4, 0)
		TerrainStamp.clear(record.CFrame, center, e.Size + Vector3.new(60, 0, 60), Config.Showcase.OceanDepth)
	end
end

-- Rebuilds a prefab in place (admin "Reset prefab"): fresh model, terrain cleared and re-stamped.
function PrefabService.rebuild(record: Record): Record?
	local parent = record.Model and record.Model.Parent
	PrefabService.despawn(record, true)
	local opts = table.clone(record.Options or {})
	opts.Parent = parent
	return PrefabService.spawn(record.Id, record.CFrame, opts)
end

-- World-space inspection CFrame of a placed prefab.
function PrefabService.inspectCFrame(record: Record): CFrame
	return record.CFrame * record.Entry.Inspect
end

return PrefabService
