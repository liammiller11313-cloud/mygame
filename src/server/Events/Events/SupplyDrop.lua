--!nonstrict
--[[
	Supply Drop — something worth crossing the map for, somewhere the map chose.

	── THE MAP SAYS WHERE, THE GAME SAYS WHEN ──────────────────────────────────
	A map puts parts in Events/SupplyDrops and this picks one. It has no idea
	what those places are — a rooftop, a parking lot, a back alley — and it does
	not need to: the designer who put the part there knew, and that is the whole
	contract. On a map with no drop points it lands on open ground the game has
	found itself and that a path from the team has reached (Events/OpenGround);
	with none of that either, the map never sees this event.

	Which one is rolled fresh every time, so the same map does not train players
	to run to the same corner.

	── IT MAKES NOTHING NEW ────────────────────────────────────────────────────
	The pile is built by ItemPlacer, out of the same pickups the level already
	scatters, and it is picked up through the ordinary floor-pickup path. There is
	no new item, no new currency, no reward table of its own — a supply drop is
	the map restocking somewhere unusual at a time nobody expected, and that is
	worth more than an invented prize because a player already knows exactly what
	a medkit on the floor is worth to them right now.

	── AND THE CRATE IT CAME IN ────────────────────────────────────────────────
	What lands with it is a look and nothing else: a broken crate in the middle
	of the pile, its parachute out over the ground between two of the items
	(Assets/SupplyCrateModel, which also says why nobody bumps into it). The
	event is found by looking, so there is something to look for: cloth in two
	colors by day, a blinking strobe on the lid by night, and still no waypoint
	and no beam. It is put up last, once there is a pile to stand it in, and it
	goes with the pile. A crate that cannot be built costs the round nothing.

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

	Last Light lights its flare on one of these pads too, in a circle as big as
	a tower's ring, so while it burns it is kept clear of by the same distance.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityConfig = require(Shared.Config.AbilityConfig)
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)

local OpenGround = require(script.Parent.Parent.OpenGround)
local Support = require(script.Parent.Parent.Support)
local SupplyCrateModel = require(script.Parent.Parent.Parent.Assets.SupplyCrateModel)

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

--[[ The ground the crate and its parachute lie on. The pile rests on the
     marker's top; the crate is 2.6 studs of wood that would be seen to hang in
     the air, so it is stood on the floor a ray finds under the marker, from a
     little over its top to FLOOR_DEPTH under it. It stands upright on a slope
     too: leaned with the ground its lid would hang over an item.

     The canopy covers ten studs beyond that, on a map nobody here has seen. It
     is laid where five rays find ground no steeper than CANOPY_SLOPE, within
     CANOPY_WARP of flat, starting no more than CANOPY_RISE over the crate's
     floor or CANOPY_DROP under it, and with nothing standing between it and
     the crate at CANOPY_CLEAR over the ground.

     Five rays go past a lamp post and over a low wall, so a plate as wide as
     the canopy is then swept over its ground, and finds whatever stands there
     higher than CANOPY_STEP: a kerb may lie under the cloth. It sets out from
     CANOPY_SWEEP off the crate's middle, inside the ring of items, because a
     Blockcast sees nothing it starts in. A supplied turret (Turret,
     buildSupplied) answers no cast at all, so every turret is asked where it
     stands instead: nearer the cloth than CANOPY_TURRET, and it is in the way. ]]
local FLOOR_RISE = 1
local FLOOR_DEPTH = 4
local CANOPY_SLOPE = 0.3 -- a stud up for every three and a bit along
local CANOPY_WARP = 0.3
local CANOPY_RISE = 0.35
local CANOPY_DROP = 1
local CANOPY_CLEAR = 1.2
local CANOPY_STEP = 0.5
local CANOPY_SWEEP = 1
local CANOPY_TURRET = 2

--[[ How near a light tower or a Campaign prop's bounding box a drop point may
     be: the tower's ring (the pile must not land in it), the pile's own
     spread, and a margin. ]]
local CLEARANCE = CampaignConfig.Towers.Radius + SPREAD + DROPS.TowerMargin

--[[ How far from the team a drop on ground the game found may land, in studs: far enough to be a
     walk somebody has to decide on, and near enough to be back from before it is gone.
     ExtractionService asks for the ways to such places by the same two numbers. ]]
local GROUND_NEAR, GROUND_FAR = 60, 220
-- The part the pile lies on there. Its name says nothing about a place, so the radio gives a distance.
local GROUND_PAD = Vector3.new(4, 0.2, 4)

-- Words a drop point's name can be made of and still say nothing about where it is.
local GENERIC: { [string]: boolean } = {}
for _, word in DROPS.GenericWords do
	GENERIC[word] = true
end

local random = Random.new()

local SupplyDrop = {}

SupplyDrop.claims = { EventConfig.Id.SupplyDrop }

-- What ExtractionService marks its circle with: there only while the flare burns.
local function addFlare(boxes: { any })
	local flare = Workspace:FindFirstChild("FL_Extraction")
	local circle = flare and flare:FindFirstChild("Circle")
	if circle and circle:IsA("BasePart") then
		table.insert(boxes, { frame = circle.CFrame, size = Vector3.zero })
	end
end

-- Every drop point clear of the light towers, the other Campaign props and Last Light's burning flare.
local function clearPoints(): { BasePart }
	local boxes = Support.campaignBoxes()
	addFlare(boxes)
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

--[[ The same of the open ground the game found, on a map with no drop points at all (OpenGround has
     none on any other). Not in Versus, where both halves get what the map's author put down. ]]
local function clearGround(): { Vector3 }
	if Workspace:GetAttribute(Attributes.Game.Mode) == GameModeConfig.Modes.Versus then
		return {}
	end
	local boxes = Support.campaignBoxes()
	addFlare(boxes)
	local out = {}
	for _, spot in OpenGround.reached(GROUND_NEAR, GROUND_FAR) do
		local clear = true
		for _, box in boxes do
			if Support.boxDistance(spot, box.frame, box.size) < CLEARANCE then
				clear = false
				break
			end
		end
		if clear then
			table.insert(out, spot)
		end
	end
	return out
end

--[[ A pad of our own on one of those, for the pile to lie on; nil with nowhere to put it. In
     Workspace and not in the map, whose parts a joining player's screen counts. ]]
local function layPad(): BasePart?
	local spots = clearGround()
	if #spots == 0 then
		return nil
	end
	local pad = Instance.new("Part")
	pad.Name = "Drop"
	pad.Anchored = true
	pad.CanCollide = false
	pad.CanQuery = false
	pad.CanTouch = false
	pad.Transparency = 1
	pad.Size = GROUND_PAD
	pad.CFrame = CFrame.new(spots[random:NextInteger(1, #spots)] - Vector3.yAxis * GROUND_PAD.Y * 0.5)
	pad.Parent = Workspace
	return pad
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
	if #clearPoints() == 0 and #clearGround() == 0 then
		return false
	end
	local placer = Registry.find("ItemPlacer")
	return placer ~= nil and typeof(placer.spawnPickup) == "function"
end

-- Why supported() says no, for the Studio test trigger (RandomEventDirector).
function SupplyDrop.explain(): string
	local all = #Support.dropPoints()
	if all == 0 then
		return string.format(
			"no parts in the map's Events/SupplyDrops folder, and of the %d open place(s) the game found itself "
				.. "none is %d to %d studs from the team, clear, and reached by a path yet (it asks as each wave starts)",
			OpenGround.count(),
			GROUND_NEAR,
			GROUND_FAR
		)
	end
	if #clearPoints() == 0 then
		return string.format(
			"all %d drop point(s) are within %.0f studs of a light tower, a Campaign prop or Last Light's flare",
			all,
			CLEARANCE
		)
	end
	return "no ItemPlacer to build the pile"
end

--[[ What lies or stands on a pad and is not the ground: people, the horde, its
     dead, pickups (the pile itself among them) and turrets. And the marker, when
     it is one nobody can see: what stands on that is standing on air. ]]
local function notGround(marker: BasePart): { Instance }
	local out: { Instance } = CollectionService:GetTagged(Attributes.PickupTag)
	for _, turret in CollectionService:GetTagged(AbilityConfig.TurretTag) do
		table.insert(out, turret)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(out, player.Character)
		end
	end
	for _, name in { "Infected", "FL_Gore" } do
		local bodies = Workspace:FindFirstChild(name)
		if bodies then
			table.insert(out, bodies)
		end
	end
	if marker.Transparency > 0.95 then
		table.insert(out, marker)
	end
	return out
end

--[[ The ground the canopy would lie on, out from `floor` along `heading`, as
     the frame SupplyCrateModel.build wants: +X out along the ground, Y up out
     of it. Nil where it cannot lie (CANOPY_SLOPE and the rest, above). ]]
local function canopyGround(floor: Vector3, heading: number, ignore: { Instance }): CFrame?
	local reach = SupplyCrateModel.Canopy
	local out = Vector3.new(math.cos(heading), 0, math.sin(heading))
	local across = Vector3.new(-out.Z, 0, out.X)
	local middle = out * (reach.Near + reach.Far) * 0.5
	local side = across * reach.Side
	local spots = { out * reach.Near, out * reach.Far, middle + side, middle - side, middle }
	local heights = {}
	local clear = Vector3.new(0, CANOPY_CLEAR, 0)
	for index, spot in spots do
		local ground = RaycastUtil.groundAt(floor + spot, FLOOR_DEPTH, ignore, FLOOR_RISE + CANOPY_CLEAR)
		if not ground or not RaycastUtil.hasLineOfSight(floor + clear, ground + clear, ignore) then
			return nil
		end
		heights[index] = ground.Y - floor.Y
	end

	local near, far, left, right, centre = table.unpack(heights)
	local along = (far - near) / (reach.Far - reach.Near)
	local sideways = (left - right) / (reach.Side * 2)
	if
		near > CANOPY_RISE
		or near < -CANOPY_DROP
		or math.max(math.abs(along), math.abs(sideways)) > CANOPY_SLOPE
		or math.max(math.abs((near + far) * 0.5 - centre), math.abs((left + right) * 0.5 - centre))
			> CANOPY_WARP
	then
		return nil
	end
	local x = (out + Vector3.new(0, along, 0)).Unit
	local y = (across + Vector3.new(0, sideways, 0)):Cross(x).Unit
	local frame = CFrame.fromMatrix(floor + out * reach.Near + Vector3.new(0, near, 0) - x * reach.Near, x, y)

	local params = RaycastUtil.excluding(ignore)
	params.RespectCanCollide = true
	local plate = Vector3.new(0.2, 1, reach.Side * 2 + 0.2)
	local from = frame * CFrame.new(CANOPY_SWEEP, CANOPY_STEP + plate.Y * 0.5, 0)
	if Workspace:Blockcast(from, plate, x * (reach.Far - CANOPY_SWEEP), params) then
		return nil
	end
	local cloth = frame * CFrame.new((reach.Near + reach.Far) * 0.5, 0, 0)
	local size = Vector3.new(reach.Far - reach.Near, 4, reach.Side * 2)
	for _, turret in CollectionService:GetTagged(AbilityConfig.TurretTag) do
		if Support.boxDistance(turret:GetPivot().Position, cloth, size) < CANOPY_TURRET then
			return nil
		end
	end
	return frame
end

--[[ The crate, on the ground under the marker, with its parachute out through
     whichever gap in the ring has room for it: the five are tried from a
     random one on, so it does not lie the same way at every drop. With no room
     anywhere there is only the crate. ]]
local function putUpCrate(marker: BasePart): Model
	local ignore = notGround(marker)
	local top = marker.Position + Vector3.new(0, marker.Size.Y * 0.5, 0)
	local floor = RaycastUtil.groundAt(top, FLOOR_DEPTH, ignore, FLOOR_RISE) or top

	local first = random:NextInteger(1, #CONTENTS)
	local heading, canopy = 0, nil :: CFrame?
	for step = 1, #CONTENTS do
		-- Half a place on from an item is the middle of a gap.
		heading = (first + step + 0.5) / #CONTENTS * math.pi * 2
		canopy = canopyGround(floor, heading, ignore)
		if canopy then
			break
		end
	end

	local crate = SupplyCrateModel.build(CFrame.new(floor) * CFrame.Angles(0, -heading, 0), canopy)
	crate.Parent = Workspace
	return crate
end

--[[ `context` as the director makes it, or as EveryManService does, with two fields more: `marker`,
     the part the pile lies on in place of a drop point, and `quiet`, no word on the radio. ]]
function SupplyDrop.start(context: any)
	local points = if context.marker then { context.marker } else clearPoints()
	if #points == 0 then
		-- Ours to take away again, which stop does, also when this start declines further down.
		context.state.pad = layPad()
		points = { context.state.pad }
	end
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

	local built, crate = pcall(putUpCrate, marker)
	if built then
		context.state.crate = crate
	else
		warn("[RandomEvents] the supply drop has no crate, only the pile: " .. tostring(crate))
	end
	--[[ A round changes maps only after the director has stopped its event, but
	     a map can also be swapped by hand under one that is running. What was
	     put down on the old map's pad goes with it then, instead of hanging in
	     the new map until the clock runs out. ]]
	local ground = if context.state.pad then Support.mapRoot() or marker else marker
	context.state.padGone = ground.Destroying:Connect(function()
		SupplyDrop.stop(context)
	end)

	--[[ Said rather than marked on a HUD. The team has to find it, and the
	     finding is the event — a waypoint would turn a search into a walk. The
	     part's own name is the direction, which is why a designer naming these
	     "Rooftop" and "Back Alley" is doing something useful; a part left as
	     "Part" gets a distance instead (radioLine). ]]
	if not context.quiet then
		Support.say("RADIO", SupplyDrop.radioLine(marker, Support.teamCentre()))
	end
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
	if context.state.crate then
		context.state.crate:Destroy()
		context.state.crate = nil
	end
	if context.state.padGone then
		context.state.padGone:Disconnect()
		context.state.padGone = nil
	end
	if context.state.pad then
		context.state.pad:Destroy()
		context.state.pad = nil
	end
end

return SupplyDrop
