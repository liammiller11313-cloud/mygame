--!nonstrict
--[[
	Supply Drop — something worth crossing the map for, somewhere the map chose.

	── THE MAP SAYS WHERE, THE GAME SAYS WHEN ──────────────────────────────────
	A map puts parts in Events/SupplyDrops and this picks one. It has no idea
	what those places are — a rooftop, a parking lot, a back alley — and it does
	not need to: the designer who put the part there knew, and that is the whole
	contract. A map with no drop points never sees this event.

	Which one is rolled fresh every time, so the same map does not train players
	to run to the same corner.

	── IT MAKES NOTHING NEW ────────────────────────────────────────────────────
	The pile is built by ItemPlacer, out of the same pickups the level already
	scatters, and it is picked up through the ordinary floor-pickup path. There is
	no new item, no new currency, no reward table of its own — a supply drop is
	the map restocking somewhere unusual at a time nobody expected, and that is
	worth more than an invented prize because a player already knows exactly what
	a medkit on the floor is worth to them right now.

	── AND IT EXPIRES ──────────────────────────────────────────────────────────
	What is left when the event ends is removed, because a drop that stays is
	just a stash, and the decision the event is FOR — go now, or hold the line —
	only exists while there is a clock on it. Anything already picked up is gone
	from the world and cannot be taken back.

	── NEVER INSIDE A LIGHT TOWER ──────────────────────────────────────────────
	Campaign puts its light towers on the same pads (its sites read
	Support.dropPoints too), so a drop point within a tower's ring, the pile's
	spread and EventConfig.Drops.TowerMargin of a light tower or any other
	Campaign prop's bounding box is skipped, by `supported` and by `start`
	alike. With no point left, start DECLINES (returns false and why): the
	director then shows no banner and spends no cooldown, where a throw would
	print a stack trace and still count as the event having run.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local Registry = require(Shared.Util.Registry)

local Support = require(script.Parent.Parent.Support)

local DROPS = EventConfig.Drops

--[[
	What lands, in order.

	Fixed rather than rolled, and generous rather than random: this is the one
	event a team can choose to walk toward, and the walk has to be worth it every
	time. A drop that rolls badly is a team that crossed a map under fire for two
	pain pills, and they will not go for the next one.

	A medkit is the anchor — it is the item this game's economy of health is
	built around — with a throwable and pills to make the trip pay even for a
	team already at full strength.
]]
local CONTENTS = table.freeze({
	table.freeze({ slot = Enums.Slot.Health, item = Enums.HealthItem.Medkit }),
	table.freeze({ slot = Enums.Slot.Health, item = Enums.HealthItem.Medkit }),
	table.freeze({ slot = Enums.Slot.Throwable, item = Enums.Throwable.PipeBomb }),
	table.freeze({ slot = Enums.Slot.Throwable, item = Enums.Throwable.Molotov }),
	table.freeze({ slot = Enums.Slot.Pills, item = Enums.PillItem.PainPills }),
})

--[[ How far apart the pieces sit, and how high above the marker's top they
     stand. Spread so the pile reads as a pile rather than as one item. Barely
     lifted: ItemPlacer.spawnPickup already rests each pickup's bottom on the
     point it is given (it lifts the model by half its own height), and every
     pickup is anchored, so a bigger lift left the pile hanging in the air over
     a marker laid flush with the ground, as the docs ask for. ]]
local SPREAD = 3.2
local LIFT = 0.05

--[[ How near a light tower or a Campaign prop's bounding box a drop point may
     be: the tower's ring (the pile must not land in it), the pile's own
     spread, and a margin. ]]
local CLEARANCE = CampaignConfig.Towers.Radius + SPREAD + DROPS.TowerMargin

-- Words a drop point's name can be made of and still say nothing about where it is.
local GENERIC: { [string]: boolean } = {}
for _, word in DROPS.GenericWords do
	GENERIC[word] = true
end

local random = Random.new()

local SupplyDrop = {}

SupplyDrop.claims = { EventConfig.Id.SupplyDrop }

-- Every drop point clear of the light towers and the other Campaign props.
local function clearPoints(): { BasePart }
	local boxes = Support.campaignBoxes()
	local out = {}
	for _, point in Support.dropPoints() do
		local clear = true
		for _, box in boxes do
			if Support.boxDistance(point.Position, box.frame, box.size) < CLEARANCE then
				clear = false
				break
			end
		end
		if clear then
			table.insert(out, point)
		end
	end
	return out
end

--[[ A name that says nothing about a place: every word one of GenericWords
     (camelCase split, a plural "s" forgiven: "Part", "MeshPart", "Pad 3",
     "SupplyDrops"), or no word at all ("7"). "Rooftop" and "Back Alley" are
     places, and the radio reads them out. ]]
function SupplyDrop.isGenericName(name: string): boolean
	local spaced = string.gsub(name, "(%l)(%u)", "%1 %2")
	for word in string.gmatch(string.lower(spaced), "%a+") do
		local single = if #word > 1 and string.sub(word, -1) == "s" then string.sub(word, 1, -2) else word
		if not GENERIC[word] and not GENERIC[single] then
			return false
		end
	end
	return true
end

--[[ The radio's line. The part's own name when it names a place; otherwise
     how far the drop is from the team, in Drops.CloseBy / FarOut bands,
     rather than "near the Part". ]]
function SupplyDrop.radioLine(marker: BasePart, centre: Vector3?): string
	if not SupplyDrop.isGenericName(marker.Name) then
		return string.format("Drop is down near the %s. It will not sit there long.", marker.Name)
	end
	local where = "somewhere out there"
	if centre then
		local distance = (marker.Position - centre).Magnitude
		where = if distance < DROPS.CloseBy
			then "close by"
			elseif distance < DROPS.FarOut then "a fair way out"
			else "across the map"
	end
	return string.format("Drop is down %s. It will not sit there long.", where)
end

function SupplyDrop.supported(): boolean
	if #clearPoints() == 0 then
		return false
	end
	local placer = Registry.find("ItemPlacer")
	return placer ~= nil and typeof(placer.spawnPickup) == "function"
end

-- Why supported() says no, for the Studio test trigger (RandomEventDirector).
function SupplyDrop.explain(): string
	local all = #Support.dropPoints()
	if all == 0 then
		return "no parts in the map's Events/SupplyDrops folder (the tester places them; see docs/RANDOM_EVENTS.md)"
	end
	if #clearPoints() == 0 then
		return string.format(
			"all %d drop point(s) are within %.0f studs of a light tower or a Campaign prop",
			all,
			CLEARANCE
		)
	end
	return "no ItemPlacer to build the pile"
end

function SupplyDrop.start(context: any)
	local points = clearPoints()
	if #points == 0 then
		return false, SupplyDrop.explain()
	end
	local placer = Registry.find("ItemPlacer")
	if not placer or typeof(placer.spawnPickup) ~= "function" then
		return false, "no ItemPlacer to build the pile"
	end
	local marker = points[random:NextInteger(1, #points)]

	local origin = marker.Position + Vector3.new(0, marker.Size.Y * 0.5 + LIFT, 0)
	local spawned = {}

	for index, entry in CONTENTS do
		--[[ Laid out on a ring rather than in a line, so the pile looks the same
		     from whichever side the team arrives — which, on a map this code has
		     never seen, could be any of them. ]]
		local angle = (index / #CONTENTS) * math.pi * 2
		local offset = Vector3.new(math.cos(angle) * SPREAD, 0, math.sin(angle) * SPREAD)
		local ok, model = pcall(placer.spawnPickup, placer, entry.slot, entry.item, origin + offset)
		if ok and typeof(model) == "Instance" then
			table.insert(spawned, model)
		end
	end

	context.state.spawned = spawned
	context.state.marker = marker
	--[[ Nothing landed (every pickup failed to build): a drop announced over
	     an empty pad is worse than none, so it declines. ]]
	if #spawned == 0 then
		return false, "ItemPlacer built none of the pile"
	end

	--[[ Said rather than marked on a HUD. The team has to find it, and the
	     finding is the event — a waypoint would turn a search into a walk. The
	     part's own name is the direction, which is why a designer naming these
	     "Rooftop" and "Back Alley" is doing something useful; a part left as
	     "Part" gets a distance instead (radioLine). ]]
	Support.say("RADIO", SupplyDrop.radioLine(marker, Support.teamCentre()))
	Support.play("Radio", marker.Position)
end

function SupplyDrop.stop(context: any)
	--[[ Only what is still there. A pickup somebody took was destroyed by
	     InventoryService when they took it, and the reference here is to an
	     instance that no longer has a parent — checking is cheaper than being
	     wrong about which. ]]
	for _, model in context.state.spawned or {} do
		if model.Parent then
			model:Destroy()
		end
	end
	context.state.spawned = nil
end

return SupplyDrop
