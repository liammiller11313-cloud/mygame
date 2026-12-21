--!nonstrict
--[[
	ItemPlacer — what the Director decides you find.

	This is the quietest difficulty adjustment in the whole design and probably
	the most effective one. A team that is hurting finds pills in the next room;
	a team that is fine finds another gun and some ammo. Nobody notices it
	happening, everybody notices that the game seems to know when they are in
	trouble.

	The roll is a cascade of independent gates rather than a partition, because
	`DirectorConfig.ItemPlacement`'s base chances add up to more than one: each
	number is "the chance THIS spawn is a health item / pills / a throwable",
	tested in that order, and anything that falls through all three becomes a
	weapon — which is the ammo case. The hurt bonus is added to the first gate
	only, per its name, and pills sitting second in the cascade means a hurt team
	that missed the medkit roll still has a very good chance at the next best
	thing.

	Placement itself is dumb on purpose: FL_ItemSpawn parts are placed by hand by
	whoever built the map, and an item that appears somewhere a level designer
	did not put a pad is an item nobody finds.

	In wave mode there are no sections to walk into, so the BREATHER is when the
	map restocks. That timing is if anything better than the campaign one: the
	roll reads the team's health immediately after the wave that just hurt them,
	so what appears on the pads answers the fight they actually had rather than
	the one they are about to have.

	The entry point for that is LevelService:restockItems, which finds the
	sections the team has reached or is about to (a container of pads, or one
	stretch of a container that runs along the route) and hands each one here,
	through populateSection. This module used to carry a second
	one of its own — restockForBreather, scanning the whole Workspace for free
	pads — that nothing ever called: a complete, documented, plausible-looking
	path to the same place, which is the worst kind of dead code to leave lying
	about, because the header pointed readers straight at it.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local DirectorConfig = require(Shared.Config.DirectorConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local Registry = require(Shared.Util.Registry)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local PLACEMENT = DirectorConfig.ItemPlacement

local ITEM_SPAWN_TAG = "FL_ItemSpawn"
local SLOT_ATTRIBUTE = "FL_Slot"

--[[ How many times the slot cascade repeats when weapons are switched off. Four
     passes leaves under a one-in-a-thousand chance of reaching the forced case,
     so the configured weights survive essentially intact. ]]
local CONSUMABLE_REROLLS = 4

--[[
	Team health at or below this fraction earns the full HurtTeamHealthItemBonus,
	and the bonus ramps in linearly from full health. Derived from the game's own
	definition of "hurt" rather than invented: below GameConfig's HurtThreshold a
	survivor limps and every infected can hear them, so a team averaging that is
	exactly the team the config means by "the team average is low".
]]
local HURT_FRACTION = GameConfig.Survivor.HurtThreshold / GameConfig.Survivor.MaxHealth

local ItemPlacer = {}

local random = Random.new()

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[ItemPlacer] " .. message)
end

local function pick<T>(list: { T }): T?
	local count = #list
	if count == 0 then
		return nil
	end
	return list[random:NextInteger(1, count)]
end

--[[
	Pad -> the pickup model currently sitting on it. A pad whose item has been
	taken is free again, so re-entering a section (or a level that repopulates at
	a checkpoint) never stacks two medkits on one shelf.

	Module state rather than an init() field on purpose: LevelService builds the
	map during its own lifecycle, which runs BEFORE this module's would, and a
	populateSection call from there must not find a half-built service.
]]
local occupied: { [BasePart]: Model } = {}

--[[ Pads another service has claimed for the round (WallyService's home pad).
     Kept out of every restock until released, and NOT cleared by clearPlaced:
     the claim is made between clearPlaced and the prep restock on purpose. ]]
local reserved: { [BasePart]: boolean } = {}

-- ════════════════════════════════════════════════════════════════════════════
--  Weapon classes
--
--  Picking uniformly from every id in a slot is what put four rifles in a row
--  on a map. The Primary slot holds five rifles, five SMGs, two marksman rifles
--  and exactly one shotgun, so a uniform roll is a rifle 38% of the time and
--  the shotgun — a whole class carried by one gun — shows up on one pad in
--  thirteen.
--
--  So the roll draws a CLASS first, from a deck dealt without replacement. Over
--  any four Primary placements the map offers a shotgun, an SMG, a rifle and a
--  marksman rifle in some order, and the team gets a choice of weapon types
--  instead of a choice of rifles. The classes themselves are discovered from
--  WeaponConfig, so a new class is placeable the moment it is defined.
-- ════════════════════════════════════════════════════════════════════════════

local classesBySlot: { [string]: { string } } = {}
local idsBySlotClass: { [string]: { [string]: { string } } } = {}

do
	local seen: { [string]: { [string]: boolean } } = {}
	for _, definition in WeaponConfig.all() do
		--[[ Skipped before its class is even registered. A class whose only
		     member is unplaceable must not enter the deck at all — a dealt class
		     with no ids behind it is a placement that silently produces nothing,
		     and the pad it was for stays empty for the rest of the level. ]]
		if definition.placeable == false then
			continue
		end
		local slot = definition.slot
		local slotSeen = seen[slot]
		if not slotSeen then
			slotSeen = {}
			seen[slot] = slotSeen
			classesBySlot[slot] = {}
			idsBySlotClass[slot] = {}
		end
		if slotSeen[definition.class] then
			continue
		end
		slotSeen[definition.class] = true
		table.insert(classesBySlot[slot], definition.class)

		-- idsForClass allocates and sorts. WeaponConfig is frozen, so this runs
		-- once per class at load rather than on every placement roll. The slot
		-- filter matters for a class that could legally span two slots.
		local ids = {}
		for _, id in WeaponConfig.idsForClass(definition.class) do
			local candidate = WeaponConfig.get(id)
			if candidate and candidate.slot == slot and candidate.placeable ~= false then
				table.insert(ids, id)
			end
		end
		idsBySlotClass[slot][definition.class] = ids
	end

	-- Sorted so the deck is dealt from a stable list; the shuffle owns the order.
	for _, classes in classesBySlot do
		table.sort(classes)
	end
end

--[[ One deck per slot, reshuffled when it runs out. Module state for the same
     reason `occupied` is: a map may be stocked before this module's lifecycle
     would have run. ]]
local decks: { [string]: { string } } = {}

local function drawClass(slot: string): string?
	local classes = classesBySlot[slot]
	if not classes or #classes == 0 then
		return nil
	end

	local deck = decks[slot]
	if not deck or #deck == 0 then
		deck = table.clone(classes)
		for index = #deck, 2, -1 do
			local swap = random:NextInteger(1, index)
			deck[index], deck[swap] = deck[swap], deck[index]
		end
		decks[slot] = deck
	end
	return table.remove(deck)
end

-- ════════════════════════════════════════════════════════════════════════════
--  The roll
-- ════════════════════════════════════════════════════════════════════════════

--[[ 0 when the team is healthy, 1 once its average has fallen to the hurt
     threshold. Everything below that stays at 1: there is nothing more the
     Director can do for you than hand you the best item it has.

     The ROSTER read, not the upright one the Director paces on. A survivor on
     the floor is coming back up on a sliver of health and will want a kit more
     than anyone still standing, so they count here as the zero they are — which
     is what this asked for before the two readings were separated, and it must
     keep asking for it. See SurvivorService:getRosterHealthFraction. ]]
function ItemPlacer:_hurtFraction(): number
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getRosterHealthFraction) ~= "function" then
		return 0
	end
	local ok, fraction = pcall(survivors.getRosterHealthFraction, survivors)
	if not ok or typeof(fraction) ~= "number" then
		return 0
	end
	local span = 1 - HURT_FRACTION
	if span <= 0 then
		return if fraction <= HURT_FRACTION then 1 else 0
	end
	return math.clamp((1 - fraction) / span, 0, 1)
end

--[[ True when somebody is dead and waiting on a defibrillator. A team in that
     state finding a defib instead of a medkit is the single most valuable item
     swap the Director can make. ]]
local function someoneAwaitsRescue(): boolean
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getAwaitingRescue) ~= "function" then
		return false
	end
	local ok, waiting = pcall(survivors.getAwaitingRescue, survivors)
	return ok and typeof(waiting) == "table" and #waiting > 0
end

--[[ True for a slot that holds something bought from the shop rather than found
     on the floor. See DirectorConfig.ItemPlacement.PlaceWeapons. ]]
local WEAPON_SLOTS = table.freeze({
	[Enums.Slot.Primary] = true,
	[Enums.Slot.Secondary] = true,
	[Enums.Slot.Melee] = true,
})

--[[
	Which slot this pad should hold, weighted by how the team is doing.

	The cascade is three independent gates and a fall-through, and the
	fall-through is the WEAPON case — so with PlaceWeapons off it cannot simply
	return nothing, or every pad that missed all three rolls would be empty and
	the map would go from too generous to bare.

	Instead the cascade repeats. Health, pills and throwables keep their relative
	weights exactly as configured; the attempts that would have produced a gun are
	spent re-rolling among the three that remain, and the last one is forced so
	this always terminates. What changes is what is on the pads, not how many.
]]
function ItemPlacer:_rollSlot(hurt: number): string
	local attempts = if PLACEMENT.PlaceWeapons then 1 else CONSUMABLE_REROLLS

	for attempt = 1, attempts do
		if
			random:NextNumber()
			< PLACEMENT.BaseHealthItemChance + PLACEMENT.HurtTeamHealthItemBonus * hurt
		then
			return Enums.Slot.Health
		end
		if random:NextNumber() < PLACEMENT.BasePillChance then
			return Enums.Slot.Pills
		end
		if random:NextNumber() < PLACEMENT.BaseThrowableChance then
			return Enums.Slot.Throwable
		end
		--[[ Out of re-rolls with weapons off: take the throwable rather than
		     leave the pad bare. A throwable is the least consequential of the
		     three, which makes it the right thing to over-supply slightly. ]]
		if not PLACEMENT.PlaceWeapons and attempt == attempts then
			return Enums.Slot.Throwable
		end
	end

	return Enums.Slot.Primary
end

--[[ Which item within a slot. Weapons come from WeaponConfig so a new gun is
     placeable the moment it is defined, with no second list to keep in sync. ]]
function ItemPlacer:_rollItem(slot: string): string?
	if slot == Enums.Slot.Health then
		if someoneAwaitsRescue() then
			return Enums.HealthItem.Defibrillator
		end
		return Enums.HealthItem.Medkit
	elseif slot == Enums.Slot.Pills then
		return pick({ Enums.PillItem.PainPills, Enums.PillItem.Adrenaline })
	elseif slot == Enums.Slot.Throwable then
		--[[ Every throwable there is, off the enum rather than a copy of it. A
		     pad is meant to be able to offer any of them, and a hand-written
		     list is one an added item silently falls out of — the same list
		     existed in three files and two of them were already a version
		     behind. ]]
		local kinds: { string } = {}
		for _, id in Enums.Throwable do
			-- Except Wally: there is one of him a round, placed by WallyService.
			if id ~= Enums.Throwable.Wally then
				table.insert(kinds, id)
			end
		end
		table.sort(kinds)
		return pick(kinds)
	end

	-- Class first, then a gun inside it. See the Weapon classes section above.
	local class = drawClass(slot)
	local ids = class and idsBySlotClass[slot][class]
	if ids then
		return pick(ids)
	end
	-- A slot WeaponConfig has nothing for. Falling through to the flat list keeps
	-- a hand-authored FL_Slot from silently placing nothing.
	return pick(WeaponConfig.idsForSlot(slot))
end

-- ════════════════════════════════════════════════════════════════════════════
--  Placement
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Builds one pickup and puts it in the world.

	`position` is a point ON THE GROUND — the same convention InfectedService
	uses — and the model is lifted by half its own bounding box so it rests on
	the surface rather than sinking into it.

	The attributes written here are the entire pickup contract: SurvivorService
	recognises a pickup by `FL_Slot` alone, and InventoryService reads the id and
	the ammo off the model when someone takes it.
]]
function ItemPlacer:spawnPickup(slot: string, itemId: string, position: Vector3): Model?
	if typeof(slot) ~= "string" or Enums.Slot[slot] == nil then
		warnOnce("slot:" .. tostring(slot), string.format("spawnPickup: %q is not a slot", tostring(slot)))
		return nil
	end
	if typeof(itemId) ~= "string" or itemId == "" or typeof(position) ~= "Vector3" then
		return nil
	end

	local factory = Registry.find("PlaceholderFactory")
	if not factory then
		warnOnce("nofactory", "PlaceholderFactory is not registered; no pickups can be built")
		return nil
	end

	local ok, model = pcall(factory.buildPickup, factory, slot, itemId)
	if not ok or typeof(model) ~= "Instance" or not model:IsA("Model") then
		warnOnce(
			"build:" .. slot .. ":" .. itemId,
			string.format("buildPickup(%q, %q) failed: %s", slot, itemId, tostring(model))
		)
		return nil
	end

	Attributes.markPickup(model, slot, itemId)

	-- A placed weapon arrives full. Half a magazine on the floor is a rule that
	-- reads as a bug to everyone who has not seen the code.
	local weapon = WeaponConfig.get(itemId)
	if weapon then
		model:SetAttribute(Attributes.Pickup.Ammo, weapon.magSize)
		model:SetAttribute(Attributes.Pickup.Reserve, weapon.reserveMax)
	end

	local _, size = model:GetBoundingBox()
	model:PivotTo(CFrame.new(position + Vector3.new(0, size.Y * 0.5, 0)))
	model.Parent = Workspace

	return model
end

--[[ Whether a pad can take stock: claimed by nobody and holding nothing. A
     pad whose model was picked up or destroyed is free again, and forgotten
     here. ]]
local function takesStock(pad: BasePart): boolean
	if reserved[pad] then
		return false
	end
	local existing = occupied[pad]
	if existing then
		if existing.Parent then
			return false
		end
		occupied[pad] = nil
	end
	return true
end

--[[
	Every FL_ItemSpawn pad in a section, held or free, claimed or not.

	A section is either a container (every tagged pad inside it, which is how
	it has always been) or a list of pads: one stretch of a container that runs
	along a long part of the route, as LevelService cuts TagMap's FL_Nodes. A
	listed pad still has to be a tagged pad in the world, so a stale list can
	never stock a part that has been untagged or destroyed since it was made,
	and a pad listed twice is counted once.
]]
local function padsOf(section: Instance | { BasePart }): { BasePart }
	local pads = {}
	if typeof(section) == "table" then
		local seen: { [Instance]: boolean } = {}
		for _, pad in section :: { BasePart } do
			if
				typeof(pad) == "Instance"
				and not seen[pad]
				and pad:IsA("BasePart")
				and pad:IsDescendantOf(Workspace)
				and CollectionService:HasTag(pad, ITEM_SPAWN_TAG)
			then
				seen[pad] = true
				table.insert(pads, pad)
			end
		end
		return pads
	end

	local sectionFolder = section :: Instance
	for _, tagged in CollectionService:GetTagged(ITEM_SPAWN_TAG) do
		if not tagged:IsA("BasePart") then
			continue
		end
		if tagged ~= sectionFolder and not tagged:IsDescendantOf(sectionFolder) then
			continue
		end
		table.insert(pads, tagged)
	end
	return pads
end

--[[ Every FL_ItemSpawn pad in a section that can take stock now: claimed by
     nobody and not already holding an item. ]]
function ItemPlacer:_availablePads(section: Instance | { BasePart }): { BasePart }
	local pads = {}
	for _, pad in padsOf(section) do
		if takesStock(pad) then
			table.insert(pads, pad)
		end
	end
	return pads
end

--[[ Whether a pad holds nothing and is claimed by nobody. ]]
function ItemPlacer:isPadFree(pad: BasePart): boolean
	if reserved[pad] then
		return false
	end
	local existing = occupied[pad]
	return not (existing and existing.Parent)
end

--[[ Claims a pad for the round so no restock lands on it. Released by the
     claimant; see `reserved`. ]]
function ItemPlacer:reservePad(pad: BasePart)
	reserved[pad] = true
end

function ItemPlacer:releasePad(pad: BasePart)
	reserved[pad] = nil
end

--[[
	Whether a section (a container, or one stretch's list of pads, as
	populateSection takes) has a pad nobody has claimed for the round. A pad
	that is holding an item still counts: the section is stocked, and a later
	restock tops it up once the item is taken.

	LevelService:restockItems leaves a section out when this is false. Wally's
	pad, and in Campaign the pads under the light towers and at their puzzle
	spots, are claimed at prep, Wally's and the first tower's within about 160
	studs of the start of the route, so on a route cut into stretches they can
	be every pad of the team's own stretch. Offered anyway, that stretch took
	nothing but still counted as offered, so the fallback that stocks the
	nearest section when none was offered never ran, and the prep restock put
	out nothing at all.
]]
function ItemPlacer:hasUnreservedPad(section: Instance | { BasePart }): boolean
	if typeof(section) ~= "Instance" and typeof(section) ~= "table" then
		return false
	end
	for _, pad in padsOf(section) do
		if not reserved[pad] then
			return true
		end
	end
	return false
end

--[[
	What a section's pads hold right now, written into `detail`: `padCount`
	(every tagged pad in it), `claimed` (reserved for the round: Wally's, a
	light tower's, a puzzle prop's), `held` (still holding a pickup) and
	`free` (could take one now). Changes nothing, not even the forgetting of a
	taken pickup that takesStock does. The Restock test switch's report reads
	it, through populateSection or LevelService:restockItems.
]]
function ItemPlacer:describeSection(section: Instance | { BasePart }, detail: { [string]: any })
	local count, claimed, held = 0, 0, 0
	if typeof(section) == "Instance" or typeof(section) == "table" then
		for _, pad in padsOf(section) do
			count += 1
			if reserved[pad] then
				claimed += 1
			else
				local existing = occupied[pad]
				if existing and existing.Parent then
					held += 1
				end
			end
		end
	end
	detail.padCount = count
	detail.claimed = claimed
	detail.held = held
	detail.free = count - claimed - held
end

--[[
	Fills some of `pads`, returning how many pickups actually landed.

	How MANY is health-weighted too, not just what: the config's range is the
	whole span, and a hurt team's roll starts at the top of it. A healthy team
	rolls the full Min..Max, a team at the hurt threshold rolls Max..Max. Same
	idea as the item roll — the amount is as quiet a lever as the kind, and it
	costs no tuning number the config does not already carry.

	`detail`, when given, gets the roll (`rolled`, out of `rolledFrom` to
	`rolledTo`), what landed (`placed`) and what was rolled for a pad but
	never built (`failed`: no item for the slot, or a pickup PlaceholderFactory
	could not build, which it warns about once).
]]
function ItemPlacer:_stock(pads: { BasePart }, detail: { [string]: any }?): number
	-- Fisher-Yates: without it the first pads in tag order are stocked every
	-- time, and a replay of the same map puts every item back in the same room.
	for index = #pads, 2, -1 do
		local swap = random:NextInteger(1, index)
		pads[index], pads[swap] = pads[swap], pads[index]
	end

	local hurt = self:_hurtFraction()
	local span = PLACEMENT.MaxItemsPerSection - PLACEMENT.MinItemsPerSection
	local least = math.floor(PLACEMENT.MinItemsPerSection + span * hurt + 0.5)
	local wanted = random:NextInteger(least, PLACEMENT.MaxItemsPerSection)
	local count = math.min(wanted, #pads)
	local placed = 0
	local failed = 0

	for index = 1, count do
		local pad = pads[index]
		-- A pad may declare what it holds. A level designer who put a medkit
		-- shelf on a rooftop means it, and the Director does not argue.
		local declared = pad:GetAttribute(SLOT_ATTRIBUTE)
		local slot = if typeof(declared) == "string" and Enums.Slot[declared]
			then declared
			else self:_rollSlot(hurt)

		--[[ A hand-authored pad that names a weapon slot is redirected too. The
		     designer meant it, but "no guns on the floor" is a rule about the
		     ECONOMY rather than about this pad, and honouring the attribute here
		     would leave a rifle in a doorway that nothing else in the game agrees
		     should be there. Rolled rather than skipped, so the pad still holds
		     something. ]]
		if WEAPON_SLOTS[slot] and not PLACEMENT.PlaceWeapons then
			slot = self:_rollSlot(hurt)
		end

		local itemId = self:_rollItem(slot)
		local model: Model? = nil
		if itemId then
			-- The pad's top surface, so an item on a table is on the table.
			local top = pad.Position + Vector3.new(0, pad.Size.Y * 0.5, 0)
			model = self:spawnPickup(slot, itemId, top)
		end
		if model then
			occupied[pad] = model
			placed += 1
		else
			failed += 1
		end
	end

	if detail then
		detail.rolled = wanted
		detail.rolledFrom = least
		detail.rolledTo = PLACEMENT.MaxItemsPerSection
		detail.placed = placed
		detail.failed = failed
	end
	return placed
end

--[[
	Stocks one section of the level, and returns how many pickups landed.

	Called by whoever owns level flow when the team commits to a new section, so
	the roll reflects how the team is doing NOW rather than how they were doing
	when the map loaded. That timing is the entire point of routing item choice
	through the Director instead of baking items into the map.

	`section` is a container, whose tagged pads are found here as they always
	were, or a list of pads: what LevelService:getItemSections hands out for one
	stretch of a container that runs along a long part of the route. Either way
	it is one section, and gets one section's Min..MaxItemsPerSection.

	`detail`, when given, is filled in for the Restock test switch: what the
	pads held before (describeSection's counts) and the roll, what landed and
	what failed (_stock's). A section with no free pad rolls nothing, and says
	0 for all three.
]]
function ItemPlacer:populateSection(section: Instance | { BasePart }, detail: { [string]: any }?): number
	if typeof(section) ~= "Instance" and typeof(section) ~= "table" then
		return 0
	end
	if detail then
		self:describeSection(section, detail)
		detail.rolled = 0
		detail.placed = 0
		detail.failed = 0
	end

	local pads = self:_availablePads(section)
	if #pads == 0 then
		return 0
	end
	return self:_stock(pads, detail)
end

--[[
	Takes every pad pickup off the map: unclaimed shelf stock from the last
	round or the last map.

	Pad stock is parented to Workspace rather than into the map, so unloading a
	map destroyed the pads and left their items floating where the old map had
	been, inside the new one, glowing and pickable for the life of the server.
	InventoryService sweeps its own drops for exactly this reason. A pickup
	somebody already took is gone from Workspace and skipped. SupplyDrop's
	crates are its own and are not in this list.
]]
function ItemPlacer:clearPlaced()
	for _, model in occupied do
		if model.Parent then
			model:Destroy()
		end
	end
	table.clear(occupied)
end

function ItemPlacer:start()
	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		maps.mapChanged:connect(function()
			self:clearPlaced()
		end)
	end
end

Registry.register("ItemPlacer", ItemPlacer)

return ItemPlacer
