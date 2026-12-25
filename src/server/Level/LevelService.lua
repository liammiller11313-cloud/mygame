--!nonstrict
--[[
	LevelService — everything the game knows about the shape of the map.

	── THE POINT OF THIS MODULE ─────────────────────────────────────────────────
	Not one coordinate in this file. Every single thing the level does is
	discovered from CollectionService tags and Instance attributes, so a
	hand-built map — the user's own "Zombieville", or anything else dragged into
	Workspace — drops in and works with ZERO code changes. Build a level that
	carries these tags and this service will run it:

	    FL_FlowNode       a point on the level spline; ordered by its FL_Order
	                      attribute (any numbers, they only have to sort)
	    FL_SurvivorSpawn  where survivors start the round; its rotation is the
	                      direction they face. More than one is a fine idea —
	                      they are handed out round-robin
	    FL_SpawnNode      a legal infected spawn point
	    FL_ItemSpawn      a pickup pad; optional FL_Slot attribute forces its type
	    FL_PanicTrigger   a volume; walking into it starts a crescendo, once
	    FL_BossZone       an arena a Tank or a Witch may be placed in

	One tag is the game's own and never an author's: FL_SpawnPad, on the item pads
	this service lays near the spawn of a map with too few there (layStartPads).

	There are no safe rooms and no chapters. A round is fifteen waves on a fixed
	clock and RoundService owns that clock; this module owns geometry, and the two
	never write the same attribute.

	── FLOW DISTANCE ────────────────────────────────────────────────────────────
	The flow nodes form a polyline, and `getFlowDistance` projects a point onto it
	and returns the arc length to that projection. That number is the backbone of
	the Director: what counts as "ahead of the team", whether a spawn point is in
	front of the survivors or behind them, and which boss zone is the next one.
	It is a scalar for a 3D world, and it is the reason a directed map feels
	directed rather than random.

	── WHEN THE MAP IS NOT TAGGED YET ───────────────────────────────────────────
	Every discovery in here degrades to something playable and says so LOUDLY,
	once, naming the tag that is missing and what it does. A map with no flow
	nodes still spawns survivors and still runs a round; it just cannot tell the
	Director which way is forward. Silence would be the actual failure: it is why
	an untagged map used to drop everybody at the world origin.

	Tags are watched, not sampled: a map that streams in, or an author adding a
	node in Studio during a playtest, invalidates the cache and it rebuilds on the
	next question.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Attributes = require(Shared.Net.Attributes)
local DirectorConfig = require(Shared.Config.DirectorConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local StartPads = require(script.Parent.StartPads)

local TAG_FLOW = "FL_FlowNode"
local TAG_SPAWN = "FL_SpawnNode"
local TAG_ITEM = "FL_ItemSpawn"
local TAG_PANIC = "FL_PanicTrigger"
local TAG_BOSS = "FL_BossZone"
local TAG_SURVIVOR_SPAWN = "FL_SurvivorSpawn"

local ATTR_ORDER = "FL_Order"

--[[ 5Hz. The only spatial question left in this module is whether one of four
     characters has walked into a panic volume, and that cannot change
     meaningfully inside 200ms. ]]
local TICK_INTERVAL = 0.2

--[[ getSurvivorFlow is asked for by the Director, by SpawnPlacement and by this
     module's own tick, several times per second each, and the answer cannot
     change much in a tenth of a second at survivor walking speed. ]]
local FLOW_CACHE_TIME = 0.1

--[[ Items are stocked this far ahead of the team. Borrowed from the Director's
     own spawn window on purpose: it is already the distance at which the game
     considers something "coming up", so items and infected agree about where the
     front of the level is. ]]
local POPULATE_LOOKAHEAD = DirectorConfig.Spawning.MaxFlowAhead

--[[ How much of the route one restock section covers, for a container whose
     pads run along more of it than that. See rebuildSections. ]]
local SECTION_SPAN = DirectorConfig.ItemPlacement.ItemSectionSpan

-- The pads the game lays itself near a bare spawn. See layStartPads.
local SPAWN_PADS = DirectorConfig.ItemPlacement.SpawnPads

--[[ A character's root part sits about this far above the floor on both R6 and
     R15 rigs. Spawning at the floor point itself drops half a survivor through
     it and lets Roblox resolve the overlap, which it does by launching them. ]]
--[[ How far above the ground a survivor's root is placed. A HumanoidRootPart
     already sits about three studs up, so this is clearance ON TOP of that: a
     ground ray that lands on a thin ledge or a sloped mesh can be off by a stud
     or so, and spawning even slightly inside geometry is what the solver
     resolves by flinging the body out of it. ]]
local SPAWN_ROOT_HEIGHT = 6
--[[ What a survivor looks at as they are put down (facingOut), in studs: their eyes over
     the floor, a wall this near ahead, and how far is far enough. ]]
local EYE_HEIGHT = 4.5
local WALL_AHEAD = 9
local VIEW_FAR = 60
local VIEW_SPREAD = math.rad(12)

--[[ How far apart survivors stand in a fallback spawn ring. Wide enough that
     four characters do not resolve their collisions by shoving each other off a
     ledge, tight enough that the team starts as a team. ]]
local SPAWN_RING_RADIUS = 6

--[[ How far up and down a spawn point looks for a floor. Generous because the
     anchor may be a flow node hanging in the air over a stairwell. ]]
local GROUND_SEARCH = 120

-- Objective copy for the panic window. Strings, not tuning — no config owns copy.
local TEXT_PANIC = "Survive the horde"

local LevelService = {}

local serviceTrove = Trove.new()

-- ── flow spline ─────────────────────────────────────────────────────────────
local flowPoints: { Vector3 } = {}
local flowStart: { number } = {} -- arc length at the start of segment i
local flowSegment: { number } = {} -- length of segment i
local flowTotal = 0
local flowDirty = true

local cachedSurvivorFlow = 0
local cachedSurvivorFlowAt = -math.huge

-- ── tagged instances ────────────────────────────────────────────────────────
local spawnNodes: { BasePart } = {}
local spawnDirty = true
--[[ True when spawnNodes came from borrowedSpawnNodes rather than from tags.
     Borrowed nodes are live pickups, and a pickup is destroyed the moment
     somebody takes it, with no tag signal to say so. ]]
local spawnBorrowed = false

local bossZones: { BasePart } = {}
local bossDirty = true

local survivorSpawns: { BasePart } = {}
local survivorSpawnDirty = true

local panicTriggers: { [BasePart]: boolean } = {} -- part -> already fired
local panicDirty = true

--[[ Where one stretch sits in its container's cut: its place (`index` of
     `count`, in route order), the flow it covers (`from` to `to`), and the
     cut's own start and stretch length, which say which stretch any point of
     the route falls in. `leads` when the container holds the first pad on the
     whole map, and `trails` when it holds the last: beyond those ends there is
     nothing else a team could be near (stretchAt). restockItems reads it; see
     cutAlongRoute. ]]
type Stretch = {
	index: number,
	count: number,
	from: number,
	to: number,
	low: number,
	width: number,
	leads: boolean,
	trails: boolean,
}

--[[ One restock section: a container of pads, or one stretch of a container
     that runs along a long part of the route. `pads` and `stretch` are nil
     for a whole container, whose pads ItemPlacer finds for itself exactly as
     it always has, and the stretch's own pads and place otherwise. `ours` on
     the one section made of the pads this service laid itself (layStartPads):
     an area like any other, except that nothing about the map's own pads is
     ever decided by it. ]]
type Section = {
	container: Instance,
	flow: number,
	pads: { BasePart }?,
	stretch: Stretch?,
	ours: boolean?,
}
local sections: { Section } = {}
local sectionsDirty = true
-- What rebuildSections cut, one line per container, for the rebuild banner.
local sectionCuts: { string } = {}

-- The pads this service laid near the live map's spawn, if any, and the map it
-- last asked whether they were needed on. See layStartPads.
local startPads: { BasePart } = {}
local startPadsAsked: Instance? = nil

-- ── objective ───────────────────────────────────────────────────────────────
local objectiveText = ""
local accumulator = 0

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[LevelService] " .. message)
end

-- ════════════════════════════════════════════════════════════════════════════
--  Tag caches
-- ════════════════════════════════════════════════════════════════════════════

local function taggedParts(tag: string): { BasePart }
	local parts = {}
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsA("BasePart") and instance:IsDescendantOf(Workspace) then
			table.insert(parts, instance)
		end
	end
	return parts
end

--[[ A stable order for anything a level author might reasonably expect to be
     ordered: FL_Order if it has one, then name. Without it the round-robin of
     survivor spawns changes every time the map reloads. ]]
local function sortTagged(parts: { BasePart })
	table.sort(parts, function(a, b)
		local left = tonumber(a:GetAttribute(ATTR_ORDER)) or math.huge
		local right = tonumber(b:GetAttribute(ATTR_ORDER)) or math.huge
		if left == right then
			return a.Name < b.Name
		end
		return left < right
	end)
end

--[[
	Rebuilds the polyline from FL_FlowNode parts, ordered by FL_Order.

	A node with no FL_Order sorts to the end rather than being dropped: a half
	tagged map should still produce a usable spline, because "the Director stopped
	working" is a far worse failure than "one node is in the wrong place".
]]
local function rebuildFlow()
	flowDirty = false
	table.clear(flowPoints)
	table.clear(flowStart)
	table.clear(flowSegment)
	flowTotal = 0

	local nodes = taggedParts(TAG_FLOW)
	sortTagged(nodes)

	for _, node in nodes do
		table.insert(flowPoints, node.Position)
	end

	for index = 1, #flowPoints - 1 do
		local length = (flowPoints[index + 1] - flowPoints[index]).Magnitude
		flowStart[index] = flowTotal
		flowSegment[index] = length
		flowTotal += length
	end

	if #flowPoints < 2 then
		warnOnce(
			"noflow",
			string.format(
				"the map has %d %s part(s). Tag a chain of parts with %s and give each an %s "
					.. "attribute (1, 2, 3 …) to define the level spline. Until then flow distance is 0 "
					.. "everywhere: the Director cannot tell what is ahead of the team, so spawns fall "
					.. "back to distance-from-survivor only and boss zones are picked at random.",
				#flowPoints,
				TAG_FLOW,
				TAG_FLOW,
				ATTR_ORDER
			)
		)
	end
end

--[[
	Spawn candidates borrowed from the map's own item spots.

	A map with no FL_SpawnNode parts is the normal case rather than the excep-
	tion — tagging is deliberate work in Studio, and every map in this build has
	had none. The Director still works: SpawnPlacement falls back to sampling a
	ring around the survivors, which is honest and which its own warning
	describes as "works but ignores your doorways and alleys". It is the weaker
	half of the feature, and every map was running on it.

	The item folders are a free answer to that. MapItemService already places
	medkits, pills and throwables all over a level, and a designer put every one
	of those where a thing can sit on the floor — which is the same question a
	spawn node answers. Forty-odd points, spread through the map, on walkable
	ground, at no cost to anybody.

	── THEY ARE CANDIDATES, NOT PERMISSION ─────────────────────────────────────
	Nothing here bypasses a rule. Every point still goes through SpawnPlacement's
	whole filter — the distance band, the flow window, the camera cone AND the
	line-of-sight ray, the ground test and the volume test — so a borrowed node
	in a bad place is rejected exactly like a tagged one in a bad place. The only
	thing this changes is that the Director has somewhere in the LEVEL to try
	before it falls back to sampling around the team.

	Tagged nodes still win outright when a map has them: this runs only when
	there are none, and the warning still asks for them, because a person who
	knows which alley the horde should come out of will always beat a heuristic.
]]
local function borrowedSpawnNodes(): { BasePart }
	local out: { BasePart } = {}
	local mapService = Registry.find("MapService")
	local root = mapService
		and typeof(mapService.getCurrentRoot) == "function"
		and mapService:getCurrentRoot()
	if typeof(root) ~= "Instance" then
		return out
	end

	for _, family in MapConfig.MapItems do
		local folder: Instance? = nil
		for _, child in root:GetChildren() do
			if
				(child:IsA("Folder") or child:IsA("Model"))
				and MapConfig.folderMatches(child.Name, family.folderName)
			then
				folder = child
				break
			end
		end
		if folder then
			for _, child in folder:GetChildren() do
				--[[ The part a body would stand next to. A lone Part answers for
				     itself; a Model answers with whatever it is built around,
				     which is close enough — a spawn point is a place, and every
				     rule that matters is applied to it afterwards. ]]
				local part: BasePart? = if child:IsA("BasePart")
					then child
					elseif child:IsA("Model") then (child.PrimaryPart or child:FindFirstChildWhichIsA(
						"BasePart",
						true
					))
					else nil
				if part then
					table.insert(out, part)
				end
			end
		end
	end

	return out
end

local function rebuildSpawnNodes()
	spawnDirty = false
	spawnNodes = taggedParts(TAG_SPAWN)
	spawnBorrowed = false
	if #spawnNodes == 0 then
		spawnNodes = borrowedSpawnNodes()
		spawnBorrowed = #spawnNodes > 0
	end
	if #spawnNodes == 0 then
		warnOnce(
			"nospawnnodes",
			string.format(
				"no %s parts in the map and no item folders to borrow from. Infected placement falls "
					.. "back to sampling the space around the survivors, which works but ignores your "
					.. "doorways and alleys — tag a few parts out of sight of the play space to "
					.. "control where the horde comes from.",
				TAG_SPAWN
			)
		)
	end
end

local function rebuildBossZones()
	bossDirty = false
	bossZones = taggedParts(TAG_BOSS)
	sortTagged(bossZones)
end

local function rebuildSurvivorSpawns()
	survivorSpawnDirty = false
	survivorSpawns = taggedParts(TAG_SURVIVOR_SPAWN)
	sortTagged(survivorSpawns)
end

local function rebuildPanicTriggers()
	panicDirty = false
	local seen: { [BasePart]: boolean } = {}
	for _, part in taggedParts(TAG_PANIC) do
		seen[part] = true
		if panicTriggers[part] == nil then
			panicTriggers[part] = false
		end
	end
	for part in panicTriggers do
		if not seen[part] then
			panicTriggers[part] = nil
		end
	end
end

--[[
	Groups FL_ItemSpawn pads into the containers a level designer already put them
	in — each pad's own ancestor that is a direct child of the map root — and
	records the flow distance of each group.

	ItemPlacer's populateSection wants "the part of the map the team is fighting
	in", and this derives that from the tags already in the map rather than
	demanding yet another tag. A container is one area on a hand-built map, and
	stocks as a whole.

	A container whose pads run along a long part of the route, more of them
	than one restock can fill, is cut into stretches of it: see cutAlongRoute
	below. That is every map TagMap has tagged, because it puts all of its pads
	in FL_Nodes. "Along the route" is flow, so it also takes in one
	building that two parts of the route pass, such as one between a loop's
	start and end: its pads by each pass restock with that pass.
]]
local function sectionContainerFor(pad: Instance): Instance?
	if not pad:IsDescendantOf(Workspace) then
		return nil
	end

	--[[
		Measured from the LIVE MAP'S ROOT when the pad is inside it.

		The walk below finds the topmost ancestor under Workspace and then the
		pad's ancestor directly beneath THAT — which is right for a map parented
		straight into Workspace and wrong for every map this game loads, because
		MapService parents the live map into the Workspace.CurrentMap folder.
		The topmost ancestor was therefore always the folder, the child beneath
		it was always the map clone, and every pad on the map reported the same
		container: one section, the whole map. restockItems' "stock the section
		the team is in" placed its two to five items on pads shuffled across the
		entire level instead.
	]]
	local mapService = Registry.find("MapService")
	local mapRoot = if mapService and typeof(mapService.getCurrentRoot) == "function"
		then mapService:getCurrentRoot()
		else nil
	if mapRoot and pad:IsDescendantOf(mapRoot) then
		local section: Instance = pad
		while section.Parent and section.Parent ~= mapRoot do
			section = section.Parent
		end
		return section
	end

	local root: Instance = pad
	while root.Parent and root.Parent ~= Workspace do
		root = root.Parent
	end
	if root == pad then
		return pad
	end
	local child: Instance = pad
	while child.Parent and child.Parent ~= root do
		child = child.Parent
	end
	return child
end

--[[
	One container's pads, cut into stretches of route about SECTION_SPAN studs
	of flow long, or nil when the container is compact enough to stay one
	section, which it then does exactly as it always has.

	── WHY ───────────────────────────────────────────────────────────────────
	A restock stocks Min..MaxItemsPerSection items PER SECTION, in the sections
	near the team (see restockItems). TagMap writes every pad into one folder,
	so on a map it has tagged the whole route was one section ("1 item
	sections" on Crossroads): two to five items a restock for the entire map,
	shuffled over eighteen pads spread along 800 studs of it, so most of what a
	breather put out landed far from the team. Cut into stretches, each stretch
	near the team gets the two to five instead.

	── HOW ───────────────────────────────────────────────────────────────────
	Equal lengths of flow between the first pad and the last, as many as the
	span holds SECTION_SPAN to the nearest whole number, so a container must
	run along one and a half of them (240 studs, at 160) before it is cut at
	all. A map with no route, where every pad is at flow 0, never is.

	Nor is a container with no more pads than MaxItemsPerSection, however far
	along the route they run: one restock can fill every one of them, so it is
	an area, not a route's worth of pads in one folder. Most hand-built areas
	are far shorter than 240 studs anyway, but not one the route bends through
	or runs the length of: the built-in test map's RailYard holds four pads
	along 246 studs of its route, and stays one section.

	A stretch with no pad in it is no section; each one's flow is the mean of
	its own pads', the same figure a whole container is given, and each one
	also carries its place in the cut (a Stretch), which is what restockItems
	measures the team against. `mapLow` and `mapHigh` are the flows of the first
	and last pad on the whole map, whichever containers they are in.

	Also returns the span the pads cover and the length of one stretch, for the
	line the rebuild prints about it.
]]
local function cutAlongRoute(
	pads: { BasePart },
	flows: { number },
	mapLow: number,
	mapHigh: number
): ({ { pads: { BasePart }, flow: number, stretch: Stretch } }?, number, number)
	if #pads <= DirectorConfig.ItemPlacement.MaxItemsPerSection then
		return nil, 0, 0
	end

	local low, high = math.huge, -math.huge
	for _, flow in flows do
		low = math.min(low, flow)
		high = math.max(high, flow)
	end
	local span = high - low
	if not (SECTION_SPAN > 0) or not (span > 0) then
		return nil, 0, 0
	end
	local count = math.floor(span / SECTION_SPAN + 0.5)
	if count <= 1 then
		return nil, span, span
	end

	local width = span / count
	local stretches: { [number]: { pads: { BasePart }, total: number } } = {}
	for index, pad in pads do
		local slot = math.min(math.floor((flows[index] - low) / width) + 1, count)
		local stretch = stretches[slot]
		if not stretch then
			stretch = { pads = {}, total = 0 }
			stretches[slot] = stretch
		end
		table.insert(stretch.pads, pad)
		stretch.total += flows[index]
	end

	local out = {}
	for slot = 1, count do
		local stretch = stretches[slot]
		if stretch then
			table.insert(out, {
				pads = stretch.pads,
				flow = stretch.total / #stretch.pads,
				stretch = {
					index = slot,
					count = count,
					from = low + (slot - 1) * width,
					to = low + slot * width,
					low = low,
					width = width,
					leads = low <= mapLow,
					trails = high >= mapHigh,
				},
			})
		end
	end
	return out, span, width
end

local function rebuildSections()
	sectionsDirty = false
	table.clear(sections)
	table.clear(sectionCuts)

	local byContainer: { [Instance]: { BasePart } } = {}
	for _, pad in taggedParts(TAG_ITEM) do
		local container = sectionContainerFor(pad)
		if not container then
			continue
		end
		local pads = byContainer[container]
		if not pads then
			pads = {}
			byContainer[container] = pads
		end
		table.insert(pads, pad)
	end

	-- Every pad's place first: a container has to know whether it holds the
	-- first or the last of them all before it can be cut (Stretch).
	local flowsOf: { [Instance]: { number } } = {}
	local mapLow, mapHigh = math.huge, -math.huge
	for container, pads in byContainer do
		local flows: { number } = {}
		for index, pad in pads do
			local flow = LevelService:getFlowDistance(pad.Position)
			flows[index] = flow
			mapLow = math.min(mapLow, flow)
			mapHigh = math.max(mapHigh, flow)
		end
		flowsOf[container] = flows
	end

	for container, pads in byContainer do
		local flows = flowsOf[container]
		local total = 0
		for _, flow in flows do
			total += flow
		end

		local stretches, span, width = cutAlongRoute(pads, flows, mapLow, mapHigh)
		if not stretches then
			table.insert(sections, {
				container = container,
				flow = total / math.max(#pads, 1),
			})
			continue
		end

		for _, stretch in stretches do
			table.insert(sections, {
				container = container,
				flow = stretch.flow,
				pads = stretch.pads,
				stretch = stretch.stretch,
			})
		end
		table.insert(
			sectionCuts,
			string.format(
				"%q holds %d item pads along %.0f studs of the route, so it restocks as %d sections "
					.. "of about %.0f studs (DirectorConfig.ItemPlacement.ItemSectionSpan is %.0f)",
				container.Name,
				#pads,
				span,
				#stretches,
				width,
				SECTION_SPAN
			)
		)
	end
	local authored = #sections

	--[[ And the pads this service laid itself, as one more area. Given as a
	     list, because they do not carry the map's own tag (layStartPads). They
	     are not in byContainer above, so they never move the map's first pad
	     or stand in for a section of its own. ]]
	local laidIn = if startPads[1] then startPads[1].Parent else nil
	if laidIn and laidIn:IsDescendantOf(Workspace) then
		local total = 0
		for _, pad in startPads do
			total += LevelService:getFlowDistance(pad.Position)
		end
		table.insert(sections, {
			container = laidIn,
			flow = total / #startPads,
			pads = table.clone(startPads),
			ours = true,
		})
	end
	table.sort(sections, function(a, b)
		return a.flow < b.flow
	end)
	-- The containers came out of a hash; the log should not shuffle between loads.
	table.sort(sectionCuts)

	if authored == 0 then
		--[[
			── THIS WARNING USED TO BE FALSE, AND FALSE IN THE WORST DIRECTION ──
			It said: "no pills, medkits, throwables or ammo will ever appear."

			On Crossroads that is simply untrue. MapItemService found 47 spawn
			points in it and AmmoCrateService armed 6 crates, because those two
			read the map's own NAMED FOLDERS — Medkits, Pain Pills, Molotovs —
			and have nothing to do with this tag. FL_ItemSpawn is the SECOND item
			system: the pads ItemPlacer restocks mid-round, on the Director's
			timing, ahead of where the team is fighting.

			So a map with no pads and full folders has items and cannot be
			restocked, which is a real thing to know and a small thing to lose. A
			map with neither has no items at all, which is an emergency. Telling
			somebody the second when they have the first sends them into Studio
			to fix a map that is working — it is exactly what it did here.

			Counted rather than assumed. `borrowedSpawnNodes` already reads those
			folders one screen up, so this is the same answer the spawn nodes are
			already built from and cannot disagree with it.

			Said even when this service has laid pads near the spawn: those stock
			the start and nowhere else, so the rest of the map is as this says.
		]]
		local fromFolders = #borrowedSpawnNodes()
		if fromFolders > 0 then
			warnOnce(
				"noitems",
				string.format(
					"no %s parts in the map. Its own item folders still work — %d point(s) are placed "
						.. "at the start of the round and refill as they are used — but ItemPlacer has "
						.. "no pads along the route, so the Director cannot stock the part of the map the "
						.. "team is fighting in partway through a wave. Tag a few flat surfaces (shelves, "
						.. "crates, counters) with %s to turn that on; an optional FL_Slot attribute "
						.. "forces what a pad holds.",
					TAG_ITEM,
					fromFolders,
					TAG_ITEM
				)
			)
		else
			warnOnce(
				"noitems",
				string.format(
					"no %s parts in the map AND no item folders in it either, so no pills, medkits, "
						.. "throwables or ammo will appear at all. Either name some folders after the "
						.. "families in MapConfig.MapItems, or tag a few flat surfaces (shelves, "
						.. "crates, counters) with %s; an optional FL_Slot attribute forces what a pad "
						.. "holds.",
					TAG_ITEM,
					TAG_ITEM
				)
			)
		end
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Flow
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Arc length along the level spline of the closest point on it to `position`.

	Degenerate maps answer 0 rather than erroring: no nodes, one node, or two
	nodes in the same place are all things a half-built level does, and the
	Director asking a question the level cannot answer must never take a spawn
	tick down with it.
]]
function LevelService:getFlowDistance(position: Vector3): number
	if flowDirty then
		rebuildFlow()
	end
	local count = #flowPoints
	if count < 2 or typeof(position) ~= "Vector3" then
		return 0
	end

	local bestOffset = math.huge
	local bestFlow = 0

	for index = 1, count - 1 do
		local origin = flowPoints[index]
		local segment = flowPoints[index + 1] - origin
		local lengthSquared = segment:Dot(segment)
		local alpha = 0
		if lengthSquared > 1e-6 then
			alpha = math.clamp((position - origin):Dot(segment) / lengthSquared, 0, 1)
		end
		local delta = position - (origin + segment * alpha)
		local offset = delta:Dot(delta)
		if offset < bestOffset then
			bestOffset = offset
			bestFlow = flowStart[index] + flowSegment[index] * alpha
		end
	end

	return bestFlow
end

--[[ How far the FURTHEST-AHEAD living survivor has got. That is the number the
     Director steers by: the team's progress is set by whoever is pushing, not by
     the average, or a scout would never trigger anything. ]]
function LevelService:getSurvivorFlow(): number
	local now = os.clock()
	if now - cachedSurvivorFlowAt < FLOW_CACHE_TIME then
		return cachedSurvivorFlow
	end
	cachedSurvivorFlowAt = now

	local survivors = Registry.find("SurvivorService")
	if not survivors then
		cachedSurvivorFlow = 0
		return 0
	end

	local best = 0
	for _, character in survivors:getSurvivorCharacters() do
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local flow = self:getFlowDistance(root.Position)
			if flow > best then
				best = flow
			end
		end
	end

	cachedSurvivorFlow = best
	return best
end

--[[ Total arc length of the spline. Zero on a map with no flow nodes, so every
     caller has to treat it as "unknown" rather than dividing by it blind. ]]
function LevelService:getFlowLength(): number
	if flowDirty then
		rebuildFlow()
	end
	return flowTotal
end

--[[ The point on the level spline `distance` studs along it from its first
     node: getFlowDistance the other way round. Clamped to the spline, so a
     distance past either end answers that end. Nil on a map with no route
     (fewer than two flow nodes, or all of them in one place), which every
     caller has to read as "unknown" rather than as the origin. Campaign's
     light towers use it to look for sites at the points along the route the
     towers are meant to stand at. ]]
function LevelService:getPointAtFlow(distance: number): Vector3?
	if flowDirty then
		rebuildFlow()
	end
	local count = #flowPoints
	if count < 2 or flowTotal <= 0 or typeof(distance) ~= "number" or distance ~= distance then
		return nil
	end
	local along = math.clamp(distance, 0, flowTotal)
	for index = 1, count - 1 do
		local length = flowSegment[index]
		if along <= flowStart[index] + length or index == count - 1 then
			local alpha = if length > 1e-6 then math.clamp((along - flowStart[index]) / length, 0, 1) else 0
			return flowPoints[index]:Lerp(flowPoints[index + 1], alpha)
		end
	end
	return flowPoints[count]
end

-- ════════════════════════════════════════════════════════════════════════════
--  Tagged geometry the Director asks for
-- ════════════════════════════════════════════════════════════════════════════

function LevelService:getSpawnNodes(): { BasePart }
	--[[ A borrowed list goes stale on its own. Each node is a part of a map item,
	     InventoryService destroys the model when it is picked up, and the ghost
	     or refill that MapItemService puts back is a new instance. SpawnPlacement
	     skips anything no longer in the world, so without this every pickup
	     quietly removed one place the horde could come from, for as long as the
	     map stayed loaded. Borrowing again finds the ghost or the refill
	     standing in the same spot. ]]
	if not spawnDirty and spawnBorrowed then
		for _, node in spawnNodes do
			if not node:IsDescendantOf(Workspace) then
				spawnDirty = true
				break
			end
		end
	end
	if spawnDirty then
		rebuildSpawnNodes()
	end
	-- A copy: this list is the Director's spawn table and a caller that sorted or
	-- shuffled it in place would quietly reorder the level's own cache.
	return table.clone(spawnNodes)
end

--[[ Arenas a Tank or a Witch may be placed in, in flow order. A map with none
     still gets bosses; they just arrive wherever the ordinary spawn rules allow
     rather than in the room that was built for them. ]]
function LevelService:getBossZones(): { BasePart }
	if bossDirty then
		rebuildBossZones()
	end
	return table.clone(bossZones)
end

-- ════════════════════════════════════════════════════════════════════════════
--  Items
-- ════════════════════════════════════════════════════════════════════════════

--[[ The restock sections of the map, ordered by flow. Each entry is what
     ItemPlacer:populateSection takes: the container itself for a whole one,
     or a copy of the list of its pads for one stretch of a container that
     runs along a long part of the route (see rebuildSections), or for the
     pads this service laid itself. Nothing calls this today; it is the
     read-only view of what restockItems walks. ]]
function LevelService:getItemSections(): { Instance | { BasePart } }
	if sectionsDirty then
		rebuildSections()
	end
	local out: { Instance | { BasePart } } = {}
	for _, section in sections do
		if section.container.Parent then
			local pads = section.pads
			table.insert(out, if pads then table.clone(pads) else section.container)
		end
	end
	return out
end

--[[
	Re-arms every panic trigger for a new round.

	Each one fires once and then latches, which is correct inside a round. Nothing
	ever un-latched them: rebuildPanicTriggers only initialises entries it has
	never seen (`== nil`), MapService deliberately does not reload a map that has
	not changed, so the parts survive the round boundary carrying their fired
	flag — and the level's only authored set piece worked on the first round after
	a server booted and never again.

	Deliberately NOT folded into rebuildPanicTriggers. That function's preserve
	behaviour is load-bearing: it runs whenever the tag set changes, including mid
	round, and re-arming there would hand a second crescendo to anybody who edited
	a tag while the round was live.

	Mirrors AmmoCrateService.resetAll, and is called from the same place for the
	same reason: a new round must not open with half the level still spent.
]]
function LevelService:resetTriggers(): number
	local rearmed = 0
	for part, fired in panicTriggers do
		if fired then
			panicTriggers[part] = false
			rearmed += 1
		end
	end
	return rearmed
end

--[[ Where every survivor still in the fight is along the route: the same
     characters getSurvivorFlow takes the furthest of, downed included. Empty
     when there is nobody. ]]
local function survivorFlows(): { number }
	local flows: { number } = {}
	local survivors = Registry.find("SurvivorService")
	if not survivors then
		return flows
	end
	for _, character in survivors:getSurvivorCharacters() do
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(flows, LevelService:getFlowDistance(root.Position))
		end
	end
	return flows
end

--[[ Which stretch of its container's cut the point `flow` along the route
     falls in, counting on past either end of the cut in stretches of the
     same length: 0 or less short of the first pad, more than `count` past
     the last.

     Up to POPULATE_LOOKAHEAD short of the first pad counts as the first
     stretch, and up to that far past the last pad as the last. No further
     than that for a container in the middle of the map: one is cut whenever
     it holds more than MaxItemsPerSection pads along more than 240 studs, so
     a hand-built street of six pads along 300 studs, halfway along the route,
     is cut too, and a team at the spawn is nowhere near its first stretch.
     Clamped with no limit, a restock from anywhere on the map would stock
     that street's two end stretches every time.

     The ends of the MAP are the exception, and there is no limit there. A
     survivor short of the first pad on the whole map has every pad there is
     ahead of them, so the first stretch is the one they are walking toward
     however far it is, and one past the last pad is still nearest the last.
     TagMap puts every pad in one folder, and on Zombieville its first is 468
     studs along the route: a team that had not left the spawn counted as some
     stretches short of it, so every restock fell through to the nearest-section
     fallback and stocked one stretch where Crossroads got two, and a Classic
     round there still had three items out at wave 4. ]]
local function stretchAt(stretch: Stretch, flow: number): number
	local index = math.floor((flow - stretch.low) / stretch.width) + 1
	if index < 1 and (stretch.leads or stretch.low - flow <= POPULATE_LOOKAHEAD) then
		return 1
	end
	local high = stretch.low + stretch.count * stretch.width
	if index > stretch.count and (stretch.trails or flow - high <= POPULATE_LOOKAHEAD) then
		return stretch.count
	end
	return index
end

--[[
	Stocks the part of the map the team is fighting in, through ItemPlacer.

	Called by RoundService when a breather's itemDropChance roll comes up, and
	once during prep so there is something on the shelves to start with. The
	timing matters: ItemPlacer weights its roll by how the team is doing RIGHT
	NOW, so a map stocked at load would hand a healthy team the medkit a hurt team
	needed twelve minutes later.

	Re-stocking the same section is safe and is the point — ItemPlacer skips pads
	that are still holding something, so a breather tops up exactly what the team
	picked up during the wave.

	Which sections count as the part the team is fighting in depends on the kind:

	  A whole container, one area of a hand-built map, is stocked when it is
	  behind the furthest-ahead survivor or up to POPULATE_LOOKAHEAD ahead of
	  them, as it always has been.

	  A stretch of a long container (see rebuildSections) is stocked when SOME
	  survivor is in it or in the stretch next to it, ahead or behind, and gets
	  its own two to five. A survivor up to POPULATE_LOOKAHEAD short of the
	  container's first pad counts as in its first stretch, and one up to that
	  far past its last pad as in its last; at the two ends of the map, however
	  far (stretchAt says why).
	  Not "everything behind the furthest one", because a route can double
	  back on itself: Crossroads' starts by the Tower and ends by Black Rock
	  about 160 studs away, so one survivor who walked over to Black Rock read
	  as some 800 studs along, every stretch was behind them, and every
	  restock filled the whole route.

	── WHY A STRETCH IS COUNTED IN STRETCHES, NOT STUDS ───────────────────────
	It used to be stocked when a survivor was within POPULATE_LOOKAHEAD (240)
	studs of its MEAN flow. A stretch is about 160 studs long, and 240 is one
	and a half of that, which reaches the stretch either side of a survivor
	standing in the middle of one. But the team starts every round at the very
	beginning of the route, short of the first pad, where the second stretch's
	mean is about one and a half stretches PLUS that gap away: past 240 on a
	160-stud cut, and on Crossroads' 153-stud one whenever the first pad is
	more than 10 studs along, which TagMap's pads almost always are. So most
	prep restocks, and every breather restock for a team holding near the
	spawn, stocked the first stretch alone, and the first stretch is where
	Wally's pad and the first light tower's are claimed. Crossroads opened a
	Campaign round with one item on its eighteen pads, and a Classic round on
	Zombieville still had three at wave 4. Counting stretches gives a team at
	the spawn the first two and a team further along the one it is in and
	both neighbours, wherever in a stretch it stands, which is what the
	restock was meant to do.

	The pads this service laid itself near a bare spawn (layStartPads) are one
	area more, at the start of the route, so every restock tops them up: a
	survivor who died comes back at the spawn in Classic, on whatever health a
	breather gives, and that is where they need something to pick up. What they
	get is always on top. They are never the nearest section below, and they do
	not count when it asks whether anything near the team was stocked, so the
	map's own pads are given exactly what they would be without them.

	A section whose every pad is claimed for the round (ItemPlacer's
	hasUnreservedPad) is left out altogether, neither offered nor taken as the
	nearest, so the fallback below still stocks a section that can take
	something.

	`report`, when given, is filled in for the Restock test switch: `sections`,
	one row per section in flow order with what the choice saw (`near`, `gap`
	studs from the nearest survivor along the route, a stretch's `apart`
	stretches from the nearest survivor's own and its `stretch` place, a whole
	container's `ahead` of the furthest survivor, `allClaimed`, `offered`,
	`fallback`) and what its pads held and took (ItemPlacer:describeSection's
	and populateSection's counts); `flows`, every survivor's flow; and
	`window`, POPULATE_LOOKAHEAD.

	Returns the number of sections offered to ItemPlacer.
]]
function LevelService:restockItems(report: { [string]: any }?): number
	-- The workbench's place first: it can move the game's own pads (clearStartPads), and must not under this loop.
	local bench = Registry.find("GunBench")
	if bench and typeof(bench.settle) == "function" then
		bench:settle()
	end
	if sectionsDirty then
		rebuildSections()
	end
	local placer = Registry.find("ItemPlacer")
	local rows: { { [string]: any } } = {}
	if report then
		report.sections = rows
		report.window = POPULATE_LOOKAHEAD
		report.flows = {}
	end
	if not placer or #sections == 0 then
		return 0
	end

	local teamFlow = self:getSurvivorFlow()
	-- With nobody to measure from, a stretch is measured from teamFlow, which
	-- is 0 then, the same as a whole container.
	local flows = survivorFlows()
	if #flows == 0 then
		flows = { teamFlow }
	end
	if report then
		report.flows = table.clone(flows)
	end
	local checksClaims = typeof(placer.hasUnreservedPad) == "function"
	-- The sections offered, and how many of them were the map's own.
	local stocked, authored = 0, 0
	local nearest: Section? = nil
	local nearestRow: { [string]: any }? = nil
	local nearestGap = math.huge
	-- Each report row's section, for describing the ones never offered. Kept
	-- here rather than in the row: the pad list is this module's own.
	local offerOf: { [{ [string]: any }]: Instance | { BasePart } } = {}

	for _, section in sections do
		if not section.container.Parent then
			continue
		end
		local offer = section.pads or section.container
		local stretch = section.stretch
		local row: { [string]: any }? = nil
		if report then
			row = {
				name = section.container.Name,
				flow = section.flow,
				stretch = if stretch then table.clone(stretch) else nil,
			}
			table.insert(rows, row)
			offerOf[row] = offer
		end

		local gap: number
		local wanted: boolean
		if stretch then
			-- A stretch: the one each survivor is in, and the one either side.
			gap = math.huge
			local apart = math.huge
			for _, at in flows do
				gap = math.min(gap, math.max(stretch.from - at, at - stretch.to, 0))
				apart = math.min(apart, math.abs(stretchAt(stretch, at) - stretch.index))
			end
			wanted = apart <= 1
			if row then
				row.apart = apart
			end
		else
			-- Behind the team is still worth stocking: in a hold-out round the
			-- team doubles back constantly, and a map with no flow nodes reports
			-- every section at 0 anyway.
			gap = math.abs(section.flow - teamFlow)
			wanted = section.flow - teamFlow <= POPULATE_LOOKAHEAD
			if row then
				row.ahead = section.flow - teamFlow
			end
		end
		if row then
			row.gap = gap
			row.near = wanted
		end

		if checksClaims and not placer:hasUnreservedPad(offer) then
			if row then
				row.allClaimed = true
			end
			continue
		end
		if gap < nearestGap and not section.ours then
			nearestGap = gap
			nearest = section
			nearestRow = row
		end
		if wanted then
			if row then
				row.offered = true
			end
			placer:populateSection(offer, row)
			stocked += 1
			if not section.ours then
				authored += 1
			end
		end
	end

	-- None of the map's own sections is near enough to stock: stock the closest
	-- one rather than nothing, because an empty map is not a difficulty setting.
	--
	-- Closest by each kind's own gap: a stretch's from the nearest survivor
	-- to its edge, an area's from the furthest one to its pads' mean, as an
	-- area's always was. So on a map with both, a stretch can beat an area
	-- whose pads are as near, by up to a stretch's length (about half that
	-- when its pads are spread evenly). Left so: only this fallback weighs
	-- one kind against the other, and measuring areas a new way would change
	-- which area a map of nothing but areas stocks here.
	if authored == 0 and nearest then
		if nearestRow then
			nearestRow.offered = true
			nearestRow.fallback = true
		end
		placer:populateSection(nearest.pads or nearest.container, nearestRow)
		stocked += 1
	end

	-- What the pads of every section that was not offered hold, for the report.
	if report and typeof(placer.describeSection) == "function" then
		for _, row in rows do
			if not row.offered then
				placer:describeSection(offerOf[row], row)
			end
		end
	end

	return stocked
end

-- ════════════════════════════════════════════════════════════════════════════
--  Survivor spawn placement
--
--  This used to require a safe room, which is exactly why an untagged map put
--  everybody at the world origin on empty terrain. It now falls back three
--  times before it gives up, and says which tag would have fixed it.
-- ════════════════════════════════════════════════════════════════════════════

--[[ Drops a point onto whatever floor is under it and lifts it to root height.
     Falls through to the point itself when nothing is below — a spawn hanging in
     the air is recoverable, a spawn inside the floor is not. ]]
--[[ Whether this surface, or any model it sits inside, is named as somewhere
     nothing may be placed. Walks the ancestors for the reason SpawnPlacement's
     copy does: a map keeps its geometry in a model called Walls holding models
     called section, and the parts underneath are named whatever the artist
     liked. Stops at the live map folder rather than at Workspace, so nothing
     outside the map can accidentally answer for it. ]]
local function blockedSurface(part: BasePart?): boolean
	if not part then
		return false
	end
	local stop = Workspace:FindFirstChild(MapConfig.LiveFolder)
	local node: Instance? = part
	while node and node ~= stop and node ~= Workspace do
		if MapConfig.isNeverStandOn(node.Name) then
			return true
		end
		node = node.Parent
	end
	return false
end

local function standOn(point: Vector3): Vector3
	--[[ Characters and debris are excluded from the cast. A ray that lands on a
	     teammate's head would place the next survivor standing on them, and the
	     two of them are then resolved apart at speed. ]]
	local ignore = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	for _, name in { "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end

	local ground, _normal, floor = RaycastUtil.groundAt(point, GROUND_SEARCH, ignore)
	--[[ And not onto a ceiling or a wall. Survivors reach this through the ring
	     that spreads a crew wider than the map has pads, and a ring point beside
	     a pad in a corridor lands on top of the wall as readily as on the floor —
	     the top of a wall being the best-looking floor in any map. The point it
	     came from is the fallback, which is a pad somebody chose.

	     By NAME, from MapConfig.NeverStandOn, which is the same answer
	     SpawnPlacement gives the horde. Two spawners, one rule, stated once. ]]
	if ground and not blockedSurface(floor) then
		return Vector3.new(ground.X, ground.Y + SPAWN_ROOT_HEIGHT, ground.Z)
	end
	return point + Vector3.new(0, SPAWN_ROOT_HEIGHT, 0)
end

--[[ A slot's position on a ring around a centre, so four survivors do not spawn
     inside one another and spend the first second of the round being pushed
     apart by the physics solver. ]]
local function ringPoint(centre: Vector3, slot: number): Vector3
	local count = math.max(GameConfig.MaxSurvivors, 1)
	local bearing = ((slot - 1) % count) * (math.pi * 2 / count)
	return centre
		+ Vector3.new(math.cos(bearing) * SPAWN_RING_RADIUS, 0, math.sin(bearing) * SPAWN_RING_RADIUS)
end

--[[
	Every SpawnLocation inside the map that is actually loaded.

	Cached against the root it was built from, so it rebuilds by itself the
	moment a different map is underneath it and needs no signal to tell it — a
	map swap replaces the root, the comparison fails, and the next ask walks the
	new one. A round asks this a handful of times, so a descendants walk on a
	miss is not worth a subscription.

	Disabled ones are skipped, because that is what the property means and a
	designer who switched one off has said something.

	Sorted by name so the round-robin below is STABLE. GetDescendants order is
	whatever the file happened to be saved in, and six survivors who each get a
	different spawn every round is a team that cannot agree where "the start" is.
]]
local mapSpawnRoot: Instance? = nil
local mapSpawns: { SpawnLocation } = {}

local function mapSpawnPoints(): { SpawnLocation }
	local mapService = Registry.find("MapService")
	local root = mapService
		and typeof(mapService.getCurrentRoot) == "function"
		and mapService:getCurrentRoot()
	if typeof(root) ~= "Instance" then
		mapSpawnRoot = nil
		table.clear(mapSpawns)
		return mapSpawns
	end
	if root == mapSpawnRoot then
		--[[ Re-verified rather than trusted: a designer deleting a spawn mid-
		     session, or a map that streams its geometry in, would otherwise leave
		     a destroyed instance in this list forever. ]]
		for index = #mapSpawns, 1, -1 do
			if not mapSpawns[index].Parent then
				table.remove(mapSpawns, index)
			end
		end
		if #mapSpawns > 0 then
			return mapSpawns
		end
	end

	mapSpawnRoot = root
	table.clear(mapSpawns)

	--[[
		ENABLED IS A PREFERENCE, NOT A FILTER, AND THAT DISTINCTION WAS A BUG.

		This used to require `descendant.Enabled`, which reads as obviously
		correct and quietly discards the pads a CAREFUL author places. Setting
		Enabled = false on a map's SpawnLocations is the normal way to stop
		Roblox's own automatic spawning fighting a game that positions its own
		survivors — which is exactly what this game does, three lines later, with
		a PivotTo. So the better the map was authored, the more likely every one
		of its pads was skipped here.

		And skipping them all is not a small failure. With no map spawns, the
		branch below hunts Workspace for ANY SpawnLocation, finds the lobby's, and
		starts the round with the team standing outside the level. Everything
		downstream inherits that: the Director samples spawn candidates around the
		survivors, so the horde and the boss are placed around wherever the team
		actually is — which is how a Tank ends up on the roof of the Backrooms.
		One bug, three symptoms.

		So: enabled pads win if there are any, because disabling a few is how an
		author takes them out of rotation and that intention is real. If they are
		ALL disabled, they are still the map's spawn points and still beat
		anything outside the map.
	]]
	local disabled: { SpawnLocation } = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("SpawnLocation") then
			if descendant.Enabled then
				table.insert(mapSpawns, descendant)
			else
				table.insert(disabled, descendant)
			end
		end
	end
	if #mapSpawns == 0 and #disabled > 0 then
		mapSpawns = disabled
		--[[ A note rather than a warning: this is a correct way to author a map
		     and the round is about to work. It is said once because "the team
		     started somewhere strange" is a question somebody will ask about this
		     map eventually, and this is the line that answers it. ]]
		warnOnce(
			"disabledspawns",
			"every SpawnLocation in the loaded map has Enabled = false, so they are being used "
				.. "anyway — this game positions survivors itself and does not need Roblox's "
				.. "automatic spawning, which is presumably why they were switched off. Nothing to "
				.. "fix; said once so it is not a mystery later."
		)
	end
	table.sort(mapSpawns, function(a: SpawnLocation, b: SpawnLocation): boolean
		if a.Name == b.Name then
			--[[ Six children all called "SpawnLocation" is the normal case, and
			     names alone cannot order them. Position does, and any consistent
			     answer is the whole requirement. ]]
			local left, right = a.Position, b.Position
			if left.X == right.X then
				return left.Z < right.Z
			end
			return left.X < right.X
		end
		return a.Name < b.Name
	end)
	return mapSpawns
end

local function flatLook(direction: Vector3): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 1e-3 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

--[[ The centre of the flow spline, and the direction it runs. The last-but-one
     fallback: a map with a spline has told us where the play space is even if
     nobody tagged a spawn. ]]
local function flowAnchor(): (Vector3?, Vector3?)
	if flowDirty then
		rebuildFlow()
	end
	if #flowPoints == 0 then
		return nil, nil
	end
	local sum = Vector3.zero
	for _, point in flowPoints do
		sum += point
	end
	local centre = sum / #flowPoints
	local direction = if #flowPoints > 1 then flowPoints[#flowPoints] - flowPoints[1] else nil
	return centre, direction
end

--[[
	Where survivor `slot` starts the round.

	In order of preference: a part tagged FL_SurvivorSpawn (handed out round-robin
	so one part works and four parts work better, and its rotation is the way the
	survivor faces), THE LOADED MAP'S OWN SpawnLocations on the same round-robin,
	a SpawnLocation anywhere in Workspace, the middle of the flow spline, and
	finally the ground under the world origin — which is a bad answer and says so
	in the log rather than pretending.

	── THE MAP'S OWN SPAWNS ARE A REAL ANSWER, NOT A FALLBACK ──────────────────
	The second branch used to be the third one, and it was wrong twice over.

	It searched the WHOLE of Workspace and took the first SpawnLocation it found.
	On a game that swaps maps in and out of Workspace, and that has other things
	parked beside them, "first" is descendant order — which is to say arbitrary,
	and routinely a spawn belonging to a map that is not loaded. That is a team
	starting the round outside the level, which is exactly how it was reported.

	And it used only ONE of them. A designer who places six SpawnLocations around
	a map has said where the six of them are; ringing everybody around whichever
	one came first throws away five of those decisions.

	So the map's own spawns are now their own branch, handed out round-robin like
	the tagged parts, each survivor standing on their own pad and facing the way
	it points. FL_SurvivorSpawn still wins when it is present, because tagging a
	part is a deliberate override of a native one — but a map with SpawnLocations
	in it and nothing tagged is a map that has answered the question, and it no
	longer gets warned at for it.
]]
--[[
	Where survivors will actually start, in words, for the boot banner.

	The banner used to print `#survivorSpawns`, which counts only TAGGED parts —
	and no map in this build has any, so it read "0 survivor spawns" on a map
	with six perfectly good SpawnLocations in it and told nobody anything. The
	number was true and the sentence was useless: it looked like the thing was
	broken when it was working, and it would have looked identical on the day it
	genuinely was.

	So it names the source that getSurvivorSpawnCFrame will actually reach, in
	the same order that function tries them. Checking that the team starts inside
	the level is now reading one line at boot rather than playing a round.
]]
local function survivorSpawnSummary(): string
	--[[ Before anything else, because at BOOT there is usually no map: they are
	     loaded per round, and this line runs from start() as well as from
	     rebuild(). Without this the banner reads "NONE anywhere — falling back to
	     the flow spline", which is an alarm about a situation that has not
	     happened yet, on every server, every time. A line that cries wolf at boot
	     is a line nobody reads at the one moment it is telling the truth. ]]
	local mapService = Registry.find("MapService")
	local loaded = mapService
		and typeof(mapService.getCurrentRoot) == "function"
		and mapService:getCurrentRoot()
	if typeof(loaded) ~= "Instance" then
		return "no map loaded yet"
	end

	if survivorSpawnDirty then
		rebuildSurvivorSpawns()
	end
	if #survivorSpawns > 0 then
		return string.format("%d tagged %s", #survivorSpawns, TAG_SURVIVOR_SPAWN)
	end
	local placed = mapSpawnPoints()
	if #placed > 0 then
		return string.format("%d SpawnLocation(s) in the map", #placed)
	end
	if Workspace:FindFirstChildWhichIsA("SpawnLocation", true) then
		return "NONE in the map — falling back to a SpawnLocation elsewhere in Workspace"
	end
	if #flowPoints >= 2 then
		return string.format("NONE anywhere — falling back to the middle of the %s spline", TAG_FLOW)
	end
	--[[ Named rather than lumped into "the map's centre", because they are not
	     the same place and the difference is the whole reason the branch exists:
	     the item spread is inside the level and the bounding box need not be. A
	     summary that calls both "the centre" cannot tell a person which one they
	     got, on the one line written for them to check exactly that. ]]
	if #borrowedSpawnNodes() > 0 then
		return "NONE anywhere — falling back to the middle of the map's item spread"
	end
	return "NONE anywhere, and no items to borrow from — falling back to the map's bounding box"
end

--[[
	One survivor, standing on one pad.

	── WHY THIS IS NOT JUST "THE PAD'S POSITION" ───────────────────────────────
	Both pad branches wrapped with `((index - 1) % count) + 1` and stopped there,
	which is correct until there are more survivors than pads. Then the fifth
	player is handed pad one — the EXACT CFrame the first player already has —
	and two characters are spawned inside each other. Roblox resolves that
	overlap the only way it can, by ejecting one at speed, and on a map whose
	floor is thin that is straight through it.

	That is the whole of "in other maps I spawn under or away, but when I test on
	my own I spawn fine": alone nobody ever shares a pad, so the bug cannot
	happen, and the more people are in the round the likelier it is.

	So a survivor who is not the first on their pad is placed AROUND it instead of
	on it, using the same ring the untagged fallbacks already use, and dropped
	onto whatever floor is actually there — a ring point over a stairwell is a
	worse answer than the pad it came from, and standOn is what turns it back
	into a place a person can stand.
]]
local function padCFrame(pad: BasePart, index: number, count: number): CFrame
	local top = pad.Position + Vector3.new(0, pad.Size.Y * 0.5 + SPAWN_ROOT_HEIGHT, 0)
	local facing = flatLook(pad.CFrame.LookVector)
	--[[ Which time around the pads this is. Zero for everybody while there are
	     enough to go round, which is the ordinary case and costs nothing. ]]
	if index > count then
		--[[ From the pad's own height: standOn lifts it to a body's. Handed the
		     lifted point it lifted that again, and under a low ceiling (the
		     Backrooms, with six spawns) the seventh and eighth player were put
		     up in it. ]]
		top = standOn(ringPoint(top - Vector3.new(0, SPAWN_ROOT_HEIGHT, 0), index))
	end
	return CFrame.lookAt(top, top + facing)
end

--[[ How far somebody standing there can see along `look`: the nearest thing in three
     looks close together, because a lamp post in front of a street is not a wall. ]]
local function openTo(eye: Vector3, look: Vector3, params: RaycastParams): number
	local nearest = 0
	for _, turn in { -VIEW_SPREAD, 0, VIEW_SPREAD } do
		local along = CFrame.Angles(0, turn, 0):VectorToWorldSpace(look)
		local hit = Workspace:Raycast(eye, along * VIEW_FAR, params)
		nearest = math.max(nearest, if hit then hit.Distance else VIEW_FAR)
	end
	return nearest
end

--[[ The way the map says a survivor looks as they are put down, unless that is a wall
     right in front of them: then the side with the most room, and of two alike the one
     nearer to the map's own. ]]
local function facingOut(frame: CFrame): CFrame
	local ignore: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true

	local eye = frame.Position - Vector3.new(0, SPAWN_ROOT_HEIGHT - EYE_HEIGHT, 0)
	local look = flatLook(frame.LookVector)
	local best = openTo(eye, look, params)
	if best >= WALL_AHEAD then
		return frame
	end
	local turned = look
	for _, degrees in { 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180 } do
		local side = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(look)
		local room = openTo(eye, side, params)
		if room > best + 1 then
			best = room
			turned = side
		end
	end
	return CFrame.lookAt(frame.Position, frame.Position + turned)
end

function LevelService:getSurvivorSpawnCFrame(slot: number): CFrame
	return facingOut(self:_spawnFrame(slot))
end

function LevelService:_spawnFrame(slot: number): CFrame
	if survivorSpawnDirty then
		rebuildSurvivorSpawns()
	end
	local index = math.max(math.floor(tonumber(slot) or 1), 1)

	if #survivorSpawns > 0 then
		local count = #survivorSpawns
		return padCFrame(survivorSpawns[((index - 1) % count) + 1], index, count)
	end

	--[[ The map's own, one survivor per pad, on top of it and facing the way it
	     points — the same treatment a tagged part gets, because a SpawnLocation
	     the author placed is the same statement. No warning: this is a correct
	     way to author a map, not a thing to be nagged out of. ]]
	local placed = mapSpawnPoints()
	if #placed > 0 then
		local count = #placed
		return padCFrame(placed[((index - 1) % count) + 1], index, count)
	end

	--[[ Anywhere at all, and now genuinely a last resort before the spline. The
	     map has none of its own, so this is a spawn belonging to something else
	     in Workspace — worth using rather than dropping somebody in the void, and
	     worth saying out loud, because it is almost certainly not where the
	     author meant. ]]
	local spawnLocation = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawnLocation then
		warnOnce(
			"nosurvivorspawn",
			string.format(
				"the loaded map contains no %s part and no SpawnLocation of its own, so survivors "
					.. "are starting at %q, which is somewhere else in Workspace. Put a SpawnLocation "
					.. "in the map, or tag a part with %s — either answers this, and its rotation is "
					.. "the direction the team faces.",
				TAG_SURVIVOR_SPAWN,
				spawnLocation:GetFullName(),
				TAG_SURVIVOR_SPAWN
			)
		)
		local point = standOn(ringPoint(spawnLocation.Position, index))
		return CFrame.lookAt(point, point + flatLook(spawnLocation.CFrame.LookVector))
	end

	local centre, direction = flowAnchor()
	if centre then
		warnOnce(
			"nosurvivorspawn",
			string.format(
				"no %s part and no SpawnLocation anywhere, so survivors are starting in the middle "
					.. "of the %s spline. Put a SpawnLocation in the map or tag a part with %s where "
					.. "you want the team to begin.",
				TAG_SURVIVOR_SPAWN,
				TAG_FLOW,
				TAG_SURVIVOR_SPAWN
			)
		)
		local point = standOn(ringPoint(centre, index))
		return CFrame.lookAt(point, point + flatLook(direction or Vector3.new(0, 0, -1)))
	end

	--[[
		── THE MIDDLE OF THE ITEM SPREAD, NOT THE MIDDLE OF THE BOUNDING BOX ────
		Crossroads reaches here: no tagged part, no SpawnLocation of its own, no
		SpawnLocation anywhere, and no flow spline either. Every branch above
		needs the author to have marked something — a tagged part, a pad, or the
		chain of flow nodes — and the branch below measures the map's bounding
		box and drops the team into the centre of it.

		A bounding box is the wrong shape to ask. It is the extent of every part
		in the model — skybox shells, kill floors, the terrain apron, a roof —
		so its centre is a point in the map's ENVELOPE and need not be anywhere
		a person can stand, or even inside the level. That is the difference
		between the team starting in the street and the team starting in the
		rock under it.

		The item folders answer the same question much better, and they are
		already read for exactly this reason one screen up: a designer put every
		medkit, bottle and pipe bomb somewhere a thing can sit on the floor. The
		point of that spread nearest its own centroid is therefore both central
		to the PLAYABLE space and known to be standable, which is two properties
		the bounding-box centre has neither of.

		One point for the whole team, deliberately. The borrowed nodes are handed
		out round-robin where they are used as INFECTED spawns, because the horde
		wants to come from everywhere; survivors want the opposite, and dealing
		four players onto four different medkits would start the round with the
		team spread across the map and no way to find each other. So: one anchor,
		and the same ring every other untagged branch here uses.

		Still warned about, in the same breath, because a heuristic that lands
		somewhere sensible is not the same as being told where the team begins.
	]]
	local borrowed = borrowedSpawnNodes()
	if #borrowed > 0 then
		local sum = Vector3.zero
		for _, node in borrowed do
			sum += node.Position
		end
		local centroid = sum / #borrowed
		local anchor = borrowed[1]
		local best = math.huge
		for _, node in borrowed do
			local distance = (node.Position - centroid).Magnitude
			--[[ Ties broken by name so the team starts in the same place every
			     time this map loads. GetTagged and GetChildren order is not
			     promised to be stable, and a spawn that wanders between rounds
			     is a bug nobody can reproduce. ]]
			if distance < best or (distance == best and node.Name < anchor.Name) then
				best = distance
				anchor = node
			end
		end
		warnOnce(
			"nosurvivorspawn",
			string.format(
				"no %s part, no SpawnLocation and no %s parts, so survivors are starting at the "
					.. "middle of the map's own item spread — next to %q, which is at least somewhere "
					.. "a designer decided the floor was. Tag ONE part with %s where you want the team "
					.. "to begin; its rotation is the direction they face.",
				TAG_SURVIVOR_SPAWN,
				TAG_FLOW,
				anchor:GetFullName(),
				TAG_SURVIVOR_SPAWN
			)
		)
		local point = standOn(ringPoint(anchor.Position, index))
		return CFrame.lookAt(point, point + flatLook(anchor.CFrame.LookVector))
	end

	--[[
		Nothing in the map says where to stand, so stand on the map itself.

		This is the case that matters most in practice: a map that has been
		dropped in but not tagged yet. Every earlier branch needs the author to
		have marked something, and until they do, the old behaviour was to spawn
		at the world origin — which for a map built anywhere else is empty space,
		and presents as being flung off the world the instant a round starts.

		Measuring the loaded map's own bounding box and dropping the team onto the
		middle of it makes an untagged map playable immediately. It is not where
		the author would have chosen, and the warning says so, but it is on solid
		ground and that is the difference between "not tagged yet" and "broken".
	]]
	local mapService = Registry.find("MapService")
	local root = mapService and mapService:getCurrentRoot()
	if root then
		local ok, boxCFrame, size = pcall(function()
			return root:GetBoundingBox()
		end)
		if ok and boxCFrame and size and size.Magnitude > 1 then
			warnOnce(
				"nosurvivorspawn",
				string.format(
					"the map carries no %s part, no SpawnLocation and no %s parts, so survivors are "
						.. "being dropped onto the middle of the map's own geometry. Tag ONE part "
						.. "with %s where you want the team to begin — its rotation is the direction "
						.. "they face.",
					TAG_SURVIVOR_SPAWN,
					TAG_FLOW,
					TAG_SURVIVOR_SPAWN
				)
			)
			-- From above the box, so the ground cast lands on the highest surface
			-- rather than starting inside a building and finding its floor.
			local above = boxCFrame.Position + Vector3.new(0, size.Y * 0.5 + 8, 0)
			local point = standOn(ringPoint(above, index))
			return CFrame.lookAt(point, point + Vector3.new(0, 0, -1))
		end
	end

	warnOnce(
		"nosurvivorspawn",
		string.format(
			"the map carries no %s part, no SpawnLocation and no %s parts, and no map is loaded, so "
				.. "there is nothing that says where the team should stand. Survivors are being "
				.. "dropped onto whatever is under the world origin. Tag ONE part in your map with "
				.. "%s to fix this.",
			TAG_SURVIVOR_SPAWN,
			TAG_FLOW,
			TAG_SURVIVOR_SPAWN
		)
	)
	local point = standOn(ringPoint(Vector3.zero, index))
	return CFrame.lookAt(point, point + Vector3.new(0, 0, -1))
end

--[[ Every place a survivor starts from, and whether they are the map's own rather
     than a guess or the lobby's. One for every spawn the map has, since a server
     holds more survivors than one team, and at least a team's worth where it has
     fewer or none. ]]
function LevelService:getStarts(): ({ Vector3 }, boolean)
	local placed = if #survivorSpawns > 0 then #survivorSpawns else #mapSpawnPoints()
	local spawns: { Vector3 } = {}
	for slot = 1, math.max(GameConfig.MaxSurvivors, placed, 1) do
		table.insert(spawns, self:getSurvivorSpawnCFrame(slot).Position)
	end
	return spawns, placed > 0
end

--[[ Hands every player their spawn point. Called by RoundService before it
     spawns the team, and on join so the bootstrap's own spawnSurvivor has a
     CFrame to use. ]]
function LevelService:placeSurvivors()
	local survivors = Registry.find("SurvivorService")
	if not survivors then
		return
	end
	local slot = 0
	for _, player in Players:GetPlayers() do
		slot += 1
		survivors:setSpawnCFrame(player, self:getSurvivorSpawnCFrame(slot))
	end
	--[[ And the workbench of a Classic or Campaign round, measured from the same
	     spawns. Now, because Wally, the light towers and the shelves are filled in
	     the preparation that follows, and each of them keeps off it. ]]
	local bench = Registry.find("GunBench")
	if bench and typeof(bench.place) == "function" then
		local ok, why = pcall(bench.place, bench)
		if not ok then
			warnOnce("gunbench", "GunBench:place failed, so this round has no workbench: " .. tostring(why))
		end
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Objective
-- ════════════════════════════════════════════════════════════════════════════

local function playUi(definition)
	local audio = Registry.find("AudioService")
	if not audio then
		return
	end
	for _, player in Players:GetPlayers() do
		audio:playForPlayer(player, definition)
	end
end

--[[ Writes the objective attribute and announces it once. Attribute AND remote
     on purpose: the attribute is the state a late joiner reads, the remote is
     the event a HUD animates. RoundService supplies the words — the round knows
     what the team is meant to be doing; the level knows where it is. ]]
function LevelService:setObjective(text: string)
	if typeof(text) ~= "string" or text == objectiveText then
		return
	end
	objectiveText = text
	Workspace:SetAttribute(Attributes.Game.ObjectiveText, text)

	local length = self:getFlowLength()
	local progress = if length > 0 then math.clamp(self:getSurvivorFlow() / length, 0, 1) else 0
	Remotes.Event.ObjectiveChanged:FireAllClients({ text = text, progress = progress })
	playUi(AudioConfig.UI.ObjectiveChange)
end

function LevelService:getObjective(): string
	return objectiveText
end

-- ════════════════════════════════════════════════════════════════════════════
--  The shared tick
-- ════════════════════════════════════════════════════════════════════════════

local function pointInside(box: CFrame, size: Vector3, position: Vector3): boolean
	local localPoint = box:PointToObjectSpace(position)
	return math.abs(localPoint.X) <= size.X * 0.5
		and math.abs(localPoint.Y) <= size.Y * 0.5
		and math.abs(localPoint.Z) <= size.Z * 0.5
end

--[[ Every survivor still in the fight, and where they are. Built once per tick
     into a reused table, because the tick runs five times a second forever and a
     fresh table each time is garbage the horde has to pay for later. ]]
local tickPositions: { Vector3 } = {}

local function gatherSurvivorPositions(): number
	table.clear(tickPositions)
	local survivors = Registry.find("SurvivorService")
	if not survivors then
		return 0
	end
	for _, character in survivors:getSurvivorCharacters() do
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(tickPositions, root.Position)
		end
	end
	return #tickPositions
end

function LevelService:_checkPanic()
	if panicDirty then
		rebuildPanicTriggers()
	end
	if #tickPositions == 0 then
		return
	end

	-- A trigger arms once and only once, so it must not be burned by somebody
	-- wandering over it during the lobby or the prep window. The round state is
	-- read from the attribute rather than from RoundService, because geometry
	-- should not need to know which service is running the round.
	if Attributes.get(Workspace, Attributes.Game.RoundState, "") ~= Enums.RoundState.InProgress then
		return
	end

	for part, fired in panicTriggers do
		if fired or not part.Parent then
			continue
		end
		local hit = false
		for _, position in tickPositions do
			if pointInside(part.CFrame, part.Size, position) then
				hit = true
				break
			end
		end
		if not hit then
			continue
		end

		--[[ Armed once and once only WITHIN A ROUND. A crescendo that re-fires
		     every time somebody walks back over the generator is not a crescendo,
		     it is a spawn tap — but see resetTriggers: "once" used to mean once
		     per SERVER, because nothing ever put this back. ]]
		panicTriggers[part] = true

		-- find(), not get(): a level with a panic trigger and no Director should
		-- still be walkable, and this runs inside the shared loop where a throw
		-- would take the rest of the tick down with it.
		local director = Registry.find("DirectorService")
		if director then
			director:triggerPanicEvent(part.Position)
		else
			warnOnce("nodirector", "a panic trigger fired but DirectorService is not registered")
		end

		local restore = objectiveText
		self:setObjective(TEXT_PANIC)
		task.delay(DirectorConfig.PanicEvent.Duration, function()
			-- Only if nothing else has claimed the line since — RoundService
			-- rewrites it on every wave edge and the round outranks a trigger.
			if objectiveText == TEXT_PANIC then
				self:setObjective(restore)
			end
		end)
	end
end

function LevelService:_step()
	gatherSurvivorPositions()
	self:_checkPanic()
end

-- ════════════════════════════════════════════════════════════════════════════
--  Lifecycle
-- ════════════════════════════════════════════════════════════════════════════

function LevelService:init()
	-- Tags are watched rather than polled, so a level that streams in, or an
	-- author dragging a new flow node around in a live playtest, is picked up on
	-- the next question instead of never.
	for tag, invalidate in
		{
			[TAG_FLOW] = function()
				flowDirty = true
				sectionsDirty = true
			end,
			[TAG_SPAWN] = function()
				spawnDirty = true
			end,
			[TAG_ITEM] = function()
				sectionsDirty = true
			end,
			[TAG_PANIC] = function()
				panicDirty = true
			end,
			[TAG_BOSS] = function()
				bossDirty = true
			end,
			[TAG_SURVIVOR_SPAWN] = function()
				survivorSpawnDirty = true
			end,
		}
	do
		serviceTrove:connect(CollectionService:GetInstanceAddedSignal(tag), invalidate)
		serviceTrove:connect(CollectionService:GetInstanceRemovedSignal(tag), invalidate)
	end
end

--[[ One line per container rebuildSections cut along the route, under the
     banner, so a map that reports more item sections than it has areas says
     why. ]]
local function printSectionCuts()
	for _, line in sectionCuts do
		print("[LevelService] " .. line)
	end
end

--[[
	Lays item pads of the game's own near the survivor spawn of a map that has too
	few there, and returns the one line that says what came of it: how many it laid,
	or that it found nowhere to. Nil when the map needs none, or the switch is off.

	The rule is DirectorConfig.ItemPlacement.SpawnPads' and the search is
	StartPads'. What belongs here is what only this service knows: where the team
	starts, and where every pad of the map's own is along the same route and by the
	same measure the restock uses. A map with no pads at all is as bare as one
	whose first is a street away.

	Asked once a map, when it loads. Every spawn is passed, so no pad is laid by
	any of them, and the first is where the search sets out from, as Wally's pad
	and Campaign's towers are measured from it.

	The pads live in the live map, which is a copy, so a map swap takes them with
	it. The server's own start() reads the first map a second time, right after
	MapService has loaded it: whatever was decided then stands, and is not said
	twice.
]]
local function findStartPads(taken: ((Vector3) -> boolean)?): string?
	local mapService = Registry.find("MapService")
	local root = if mapService and typeof(mapService.getCurrentRoot) == "function"
		then mapService:getCurrentRoot()
		else nil
	if root and root == startPadsAsked then
		return nil
	end
	table.clear(startPads)
	startPadsAsked = root
	if typeof(root) ~= "Instance" or not SPAWN_PADS.Enabled then
		return nil
	end

	local spawns, ownSpawns = LevelService:getStarts()
	local own: { StartPads.MapPad } = {}
	for _, pad in taggedParts(TAG_ITEM) do
		local flow = LevelService:getFlowDistance(pad.Position)
		local beside = LevelService:getPointAtFlow(flow)
		table.insert(own, {
			top = pad.Position + Vector3.new(0, pad.Size.Y / 2, 0),
			flow = flow,
			route = if beside then beside.Y else nil,
		})
	end
	local near, nearest = StartPads.near(own, {
		position = spawns[1],
		flow = LevelService:getFlowDistance(spawns[1]),
		floor = StartPads.floorHeight(root, spawns[1]),
	}, function(pad: StartPads.MapPad): boolean
		return StartPads.standable(root, pad.top)
	end)
	if near >= SPAWN_PADS.MinNear then
		return nil
	end

	local pads, furthest, report = StartPads.lay(root, spawns, ownSpawns, taken)
	for _, pad in pads do
		table.insert(startPads, pad)
	end
	local why = StartPads.why(#own, near, nearest)
	local byHand = string.format(
		"tag %d or more flat parts %s within %d studs of the spawn, along the route",
		SPAWN_PADS.MinNear,
		TAG_ITEM,
		SPAWN_PADS.FarFromSpawn
	)
	if #pads == 0 then
		return string.format(
			"%s: %s, and the game found nowhere within %d studs of the spawn to lay any (%s). So that the "
				.. "team starts near something, %s",
			root.Name,
			why,
			SPAWN_PADS.Furthest,
			StartPads.told(report),
			byHand
		)
	end
	--[[ What the first search turned down, wherever it could not lay them all: on a
	     map nobody can see from here, this line is the only way to learn why. ]]
	local refusals = ""
	if #pads < SPAWN_PADS.Count or report.search > 1 then
		refusals = string.format(
			"%s (%s). ",
			if report.search > 1
				then "There was no open, level, anchored floor for them, so they are on the best there is"
				else "There was room for no more",
			StartPads.told(report)
		)
	end
	return string.format(
		"%s: %s, so the game laid %d automatic pad%s round the spawn, up to %.0f studs out (%s). That does the "
			.. "job. %sTo choose the spots yourself instead, %s. %s",
		root.Name,
		why,
		#pads,
		if #pads == 1 then "" else "s",
		furthest,
		SPAWN_PADS.Folder,
		refusals,
		byHand,
		if #own > 0
			then "Running studio-scripts/TagMap.lua again puts some there as well, but it replaces the FL_Nodes "
				.. "folder, and the map then has fewer items out in all"
			else "studio-scripts/TagMap.lua puts some there and along the whole route"
	)
end

-- findStartPads, guarded: a few more item pads are not worth a map that will not
-- load, and MapService loads one through rebuild().
local function layStartPads(taken: ((Vector3) -> boolean)?): string?
	local ok, line = pcall(findStartPads, taken)
	if ok then
		return line
	end
	table.clear(startPads)
	warn("[LevelService] could not lay item pads near the spawn: " .. tostring(line))
	return nil
end

--[[ Moves the pads this service laid itself out of the way of something that is going to stand
     among them: the workbench (Round/GunBench), whose place is looked for once they lie. `taken`
     says whether a point is in its way. They are laid anew, as if it had been there; where none
     of them is in the way, or the map needed none, nothing happens. Before a round has stocked
     them, or an item would be left lying where no pad is. ]]
function LevelService:clearStartPads(taken: (Vector3) -> boolean)
	local met = false
	for _, pad in startPads do
		met = met or (pad.Parent ~= nil and taken(pad.Position))
	end
	if not met then
		return
	end
	local folder = startPads[1].Parent
	if folder then
		folder:Destroy()
	end
	startPadsAsked = nil
	layStartPads(taken)
	sectionsDirty = true
	print(
		string.format(
			"[LevelService] the automatic pads round the spawn are laid again, clear of the workbench: %d of them",
			#startPads
		)
	)
end

--[[
	Re-reads the whole level from tags.

	MapService calls this the moment a map finishes loading, and it is not
	optional: without it the service keeps the PREVIOUS map's flow spline, spawn
	nodes and survivor spawn CFrames after a swap. Those point at instances that
	have been destroyed, so the Director spawns into nothing and survivors get
	placed at coordinates belonging to a map that no longer exists — which
	presents as being flung off the world the instant a round starts.

	Marking every cache dirty rather than rebuilding inline lets the existing lazy
	rebuilds do the work at the next question, which is also the only path that is
	safe to call while the level loop is mid-tick.
]]
function LevelService:rebuild()
	flowDirty = true
	spawnDirty = true
	sectionsDirty = true
	panicDirty = true
	bossDirty = true
	survivorSpawnDirty = true

	rebuildFlow()
	rebuildSpawnNodes()
	rebuildBossZones()
	rebuildSurvivorSpawns()
	rebuildPanicTriggers()
	-- After the spawns and the route it is measured by, before the sections it is one of.
	local laid = layStartPads()
	rebuildSections()

	print(
		string.format(
			"[LevelService] rebuilt for the new map: %d flow nodes over %.0f studs, "
				.. "%d spawn nodes, %d boss zones, %d item sections; survivors start from %s",
			#flowPoints,
			flowTotal,
			#spawnNodes,
			#bossZones,
			#sections,
			survivorSpawnSummary()
		)
	)
	printSectionCuts()
	if laid then
		print("[LevelService] " .. laid)
	end
end

function LevelService:start()
	rebuildFlow()
	rebuildSpawnNodes()
	rebuildBossZones()
	rebuildSurvivorSpawns()
	rebuildPanicTriggers()
	local laid = layStartPads()
	rebuildSections()

	-- One line, at boot, saying exactly what the map gave us. A map that is
	-- missing something should be obvious before the first zombie, not after
	-- twenty minutes of wondering why the Director is quiet.
	print(
		string.format(
			"[LevelService] %d flow nodes over %.0f studs, %d spawn nodes, %d boss zones, "
				.. "%d item sections, %d panic triggers; survivors start from %s",
			#flowPoints,
			flowTotal,
			#spawnNodes,
			#bossZones,
			#sections,
			#taggedParts(TAG_PANIC),
			survivorSpawnSummary()
		)
	)
	printSectionCuts()
	if laid then
		print("[LevelService] " .. laid)
	end

	-- Before the bootstrap's own PlayerAdded handler, which is connected after
	-- every start() has run — so the CFrame is in place by the time
	-- SurvivorService calls LoadCharacter for a joining player.
	serviceTrove:connect(Players.PlayerAdded, function(player)
		local survivors = Registry.find("SurvivorService")
		if survivors then
			survivors:setSpawnCFrame(player, self:getSurvivorSpawnCFrame(#Players:GetPlayers()))
		end
	end)
	self:placeSurvivors()

	-- THE loop. One connection for the whole level, throttled to TICK_INTERVAL:
	-- everything in it is a spatial test against four characters and none of it
	-- gets a better answer for being asked sixty times a second.
	serviceTrove:connect(RunService.Heartbeat, function(delta)
		accumulator += delta
		if accumulator < TICK_INTERVAL then
			return
		end
		accumulator = 0
		self:_step()
	end)
end

function LevelService:destroy()
	serviceTrove:destroy()
end

Registry.register("LevelService", LevelService)

return LevelService
