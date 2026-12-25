--!nonstrict
--[[
	StartPads — item pads the game lays itself, near a survivor spawn that has
	none to speak of.

	A plain module LevelService requires, not a registered service. Nothing runs
	at require time.

	── WHEN ────────────────────────────────────────────────────────────────────
	Once, as a map loads, and only when fewer than SpawnPads.MinNear of the map's
	own FL_ItemSpawn pads are near the survivor spawn (`near`; the numbers are
	DirectorConfig.ItemPlacement.SpawnPads'). LevelService asks that, lays the pads
	through `lay`, restocks them as one more section and says so in the Output. A
	map with its own pads near its spawn never gets one.

	Counted, not measured to the nearest: Wally takes one pad near the start every
	round and nothing is ever put on it, so a map with exactly one there opened
	most rounds with nothing in reach. And only pads somebody can take a thing
	from: one on top of a ceiling is ten studs from the team in a straight line
	and as good as not there.

	── WHAT THEY ARE ───────────────────────────────────────────────────────────
	Thin invisible parts let into the floor, in a folder inside the live map. The
	live map is a copy, so they go when it goes and the stored map never has them.

	They carry SpawnPads.Tag and NOT FL_ItemSpawn, and that is the whole of "no
	claim ever lands on one": Wally, the light towers, their puzzle spots and the
	sleeper nests all look for FL_ItemSpawn, so none of them can see these.
	ItemPlacer stocks either tag, and leaves one of these empty while something is
	standing on it: a light tower, a puzzle's prop or a turret can still be put
	down there, because nothing it looks at says the spot is spoken for.

	── WHERE ───────────────────────────────────────────────────────────────────
	On open floor a survivor can walk to. The search sets out from the floor under
	the first spawn and spreads over it a cell at a time, the way TagMap finds a
	map's walkable floor, but on foot: a step no higher than a kerb, a drop no
	deeper than a couple of stairs, and nothing at knee or chest height between
	one cell and the next. So it never looks at a roof, the far side of a wall, or
	a treetop, and it goes out through a gate rather than over the fence.

	Then the cells are tried, nearest PREFER studs out first, away from the pads
	already chosen, and before any that takes a walk round something to get to:
	the far side of the wall behind the team is ten studs off and a street away.
	One is taken when all of this holds (`testSpot`):
	  * it is the map's own floor, or terrain: anchored, and level for two studs
	    round, so nothing is laid on a crate, a car or the lip of a ledge;
	  * there is standing room over it, and it is not under water;
	  * nothing is in the way of an item: nothing solid, and nothing anybody can
	    see either, so not inside a bush, an ammo crate or one of the map's items;
	  * it is open: Campaign's tower sites ask for the same rays round a spot. At
	    least four of eight reach six studs;
	  * and it is not in a doorway, nor within half an item of one (`hemmedIn`):
	    nothing solid on both sides of it within DOORWAY studs of each other,
	    which a door frame, a gate and a narrow gap between two walls all are.
	A corridor is as narrow and is let off both of those, at a price: on a map
	that starts its team in one there may be nothing else. One the team can see
	from where it stands beats one it cannot, so what is behind a parked car is
	taken only when what is beside it will not do.

	── AND WHERE THERE IS NO SUCH FLOOR ────────────────────────────────────────
	A start can be good to stand on and fail all of that: bricks held by joints
	instead of anchored, a tower top with a drop all round it, a floor in a model
	called Wall, a stand for each spawn. Crossroads got no pads up to alpha63. So
	when that search lays none, looser ones follow (SEARCHES), until the start has
	MinNear:
	  * as a survivor's legs go, up a jump and down as much. What was wrong with a
	    spot is now its price (`roughSpot`), so the best there is goes first;
	  * closer: every few studs, and as near anybody's spawn as Closest. This is
	    the floor the team stands on, and it is good because the team stands on it;
	  * and what is left: the ground below, for spawns up on stands with room for
	    nobody else, and water to the chest. Last, because it is a drop nobody
	    climbs back up, and an item under water is hard to see.
	None of them goes where a body does not fit, so what is laid can be got at.
	`told` counts what the first search turned down, for the Output.

	── WHAT IS PURE ────────────────────────────────────────────────────────────
	`choose`, `gap`, `lofty`, `near`, `nobodyStands`, `told` and `why` read their
	arguments and nothing else, so studio-scripts/MapAudit.lua can ask them of a map
	that is still in storage, where no ray reaches. The rest looks at the world, and
	every floor it finds comes from `floorUnder`, which never answers with a Roof, a
	Wall or a Ceiling, unless there is nothing else under the team (`any`, in `lay`).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local DirectorConfig = require(Shared.Config.DirectorConfig)
local MapConfig = require(Shared.Config.MapConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)

local RULES = DirectorConfig.ItemPlacement.SpawnPads
local SITES = CampaignConfig.Sites

local UP = Vector3.yAxis

--[[ How far under a survivor's spawn point its floor may be: LevelService stands
     them six to ten studs over it. Looked for from the point itself and no higher:
     three studs over it is the far side of an indoor map's ceiling, where the
     floor to be found is the roof of the room the team is standing in. ]]
local SPAWN_DROP = 20
--[[ And how far over and under the top of one of the map's own pads what it lies
     on is looked for: enough for a pad sunk flush into the floor or hovering a
     little over it, and not enough to reach the shelf above. ]]
local PAD_RISE = 0.5
local PAD_DROP = 4
--[[ The walk: cells a doorway wide (TagMap's own pitch), a step up no higher
     than STEP_UP and down no deeper than STEP_DOWN between two of them, and
     nothing solid at KNEE or CHEST height on the way across. The heights are
     the ones a light tower's puzzle spots are walked to with. Each cell's floor is
     looked for from RISE over the last one, a little more than a step, so that
     something too high to step onto is met and turned down rather than looked
     straight through from inside. ]]
local CELL = 6
local RISE = 3
local STEP_UP = 2.5
local STEP_DOWN = 4
local KNEE = 1.5
local CHEST = 3.5
local NEIGHBOURS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
-- The furthest it walks, against Furthest in a straight line: six seconds on
-- foot. A cell further round than that is not near the spawn, whatever a map says.
local WALK_FACTOR = 2
--[[ And as a survivor's legs go, for the looser searches: up JUMP (a jump rises 6.4
     studs with Roblox's JumpPower, 7.2 with its JumpHeight) and down as much, so
     there is always a way back, or down FALL when nothing else will do: a fall
     hurts nobody here. What goes there is BODY, a survivor from the knee up, swept
     across at the height of the higher floor and BODY_HALF past the far end. ]]
local JUMP = 5
local FALL = 40
local BODY = Vector3.new(2, 3.5, 0.2)
local BODY_HALF = 1
local HEAD = KNEE + BODY.Y

-- How far out a pad is liked best, and how far from the others: nearer than
-- CROWD to one already chosen costs a cell a stud a stud.
local PREFER = 26
local CROWD = 36
-- An only fairly open spot (see testSpot) loses to an open one this much further
-- off, one out of sight of the spawn to one in sight of it, and one in a corridor
-- to nearly anything.
local CRAMPED = 12
local HIDDEN = 12
local TIGHT = 40
-- Most cells tried in one search (in a looser one, most that would do), so a crowded
-- spawn cannot make a map load hitch.
local BUDGET = 160

-- A spot: level to this much for this far round, with this much room over it.
local LEVEL_REACH = 2
local LEVEL_STEP = 0.75
local STANDING_ROOM = 7
-- The box an item takes up, held just clear of the floor so a kerb's edge or a
-- floor decal is not something standing in it.
local ITEM_BOX = Vector3.new(4, 4, 4)
local ITEM_LIFT = 0.25
-- No wall nearer than this, or half of an item would be in it.
local ELBOW = 3
--[[ Two walls this close together, one on each side of the spot, are a doorway,
     or a corridor when they are still there CORRIDOR studs further along: more
     than any wall is thick (hemmedIn). What looks for them is a thin plate as
     wide as an item, swept sideways; it sets out from SWEEP_BACK the other side
     of the spot, because a Blockcast sees nothing it starts in. ]]
local DOORWAY = 10
local CORRIDOR = 5
local WAYS = 8
local SWEEP = Vector3.new(ITEM_BOX.X, 1, 0.2)
local SWEEP_BACK = 1
-- Bigger than this and a part's box says little about where the part is (a
-- building in one piece, a union with a yard in it): the rays answer for those.
local BIG_PART = 30
-- A part all but invisible and not solid is a trigger or a zone, not a thing.
local INVISIBLE = 0.95

--[[ What the looser searches charge for what the first turns down (roughSpot): a
     floor that is not fixed to anything, each corner of an item over a step, a bush
     or shallow water round it, a doorway. HALF_ITEM is all the room they ask for:
     ItemPlacer takes an item to be three studs across. ]]
local HALF_ITEM = 1.5
local LOOSE = 6
local UNEVEN = 3
local GROWN = 25
local DOOR = 60

local PAD_THICKNESS = 0.2

--[[ One way of looking for places: how far apart the ones it looks at are, how
     near a spawn and how near each other pads may go, how far down it goes and how
     deep in water. The last two are nil for the first, which goes on foot and by
     the strict rules. ]]
type Search = { cell: number, nearest: number, apart: number, drop: number?, wade: number? }
local SEARCHES: { Search } = {
	{ cell = CELL, nearest = RULES.Nearest, apart = RULES.Apart },
	{ cell = CELL, nearest = RULES.Nearest, apart = RULES.Apart, drop = JUMP, wade = KNEE },
	{ cell = CELL / 2, nearest = RULES.Closest, apart = CELL, drop = JUMP, wade = KNEE },
	{ cell = CELL / 2, nearest = RULES.Closest, apart = CELL, drop = FALL, wade = CHEST },
}

--[[ One cell the walk reached: where it is on the grid, its floor, how far it
     is from the spawn across the ground, and how much longer than that the walk
     to it is, for going round things (0 across open ground). ]]
export type Cell = {
	ix: number,
	iz: number,
	floor: Vector3,
	part: BasePart,
	out: number,
	detour: number,
}
-- What a pad on a cell costs over one on open ground, or nil where none may go
-- and why (a key of REFUSED).
export type SpotTest = (Cell) -> (number?, string?)

--[[ What became of a search for places, for `told`. `search` is the one that laid
     the last pad, 0 when none did. The rest is the first one's: how many places it
     looked at, how many it turned down for each reason, and what the team starts
     on: its path in the map, and what is wrong with it if something is. ]]
export type Report = {
	search: number,
	looked: number,
	refused: { [string]: number },
	floor: string?,
	fault: string?,
}

-- Why a place was turned down, as `told` says it: "12 " and one of these.
local REFUSED = table.freeze({
	spawn = "too near a spawn",
	drop = "over a drop",
	high = "up a step too high",
	wall = "behind something",
	named = "called Roof, Wall or Ceiling",
	foreign = "not part of the map",
	loose = "not anchored",
	low = "too low to stand in",
	uneven = "not level",
	edge = "half over an edge",
	wet = "under water",
	taken = "taken up by something",
	tight = "against a wall",
	doorway = "in a doorway",
	boxed = "boxed in",
})

--[[ Where the team starts: the first survivor's spawn point, how far along the
     route it is, and the height of the floor under it (nil when there is none to
     be found). ]]
export type Start = { position: Vector3, flow: number, floor: number? }
--[[ One of the map's own item pads: the middle of its top, where an item rests,
     how far along the route it is, and the height of the route beside it (nil on
     a map with no route). ]]
export type MapPad = { top: Vector3, flow: number, route: number? }
-- Whether what a pad lies on is somewhere a body may stand.
export type PadTest = (MapPad) -> boolean

local StartPads = {}

-- ── what the map already has (pure) ─────────────────────────────────────────

--[[ How far a pad at `position` is from a team at `spawn`: along the route
     (`padFlow` and `spawnFlow`, LevelService:getFlowDistance of each) or as the
     crow flies, whichever is the longer. Both, because either alone calls the
     wrong pad near: the far end of a route that loops back beside its start is
     close and a whole round away, and a pad off down a side street can sit level
     with the spawn along the route and be out of sight of it. On a map with no
     route every flow is 0 and the straight line decides. ]]
function StartPads.gap(position: Vector3, padFlow: number, spawn: Vector3, spawnFlow: number): number
	return math.max(math.abs(padFlow - spawnFlow), (position - spawn).Magnitude)
end

--[[ Whether something whose top is at height `top` is up on something, out of a
     survivor's reach: more than SpawnPads.Lofty over the route beside it, or over
     the floor the team starts on. Either is enough, because each misses what the
     other sees. A roof in a dip below a spawn on a hill is no higher than the
     team; and on a map under one ceiling, TagMap used to put the whole route up on
     top of it along with the pads. Nil for one there is no answer to. ]]
function StartPads.lofty(top: number, route: number?, floor: number?): boolean
	return (route ~= nil and top - route > RULES.Lofty) or (floor ~= nil and top - floor > RULES.Lofty)
end

--[[
	How many of the map's own pads are near a team that starts at `start`, and how
	far off the nearest one is, near or not (nil when there is none). Fewer than
	SpawnPads.MinNear, and the start is as good as bare.

	Only pads the team can use count: one up on something (`lofty`) or lying on a
	part named as somewhere nobody stands does not. `standable(pad)` answers the
	second, by ray in a round and from the parts' boxes in MapAudit, and is asked
	only of pads it could make a difference to. The rule leans one way on purpose:
	a good pad left out, up a real flight of steps, costs the map a few pads more
	than it needed at its start, and a bad one counted leaves the start bare, which
	is the thing this is here to stop.
]]
function StartPads.near(pads: { MapPad }, start: Start, standable: PadTest): (number, number?)
	local count, nearest = 0, math.huge
	for _, pad in pads do
		local gap = StartPads.gap(pad.top, pad.flow, start.position, start.flow)
		local close = gap <= RULES.FarFromSpawn
		if not close and gap >= nearest then
			continue
		end
		-- Over the team's own floor only close by: a street is allowed to climb.
		if StartPads.lofty(pad.top.Y, pad.route, if close then start.floor else nil) then
			continue
		end
		if standable(pad) then
			nearest = math.min(nearest, gap)
			count += if close then 1 else 0
		end
	end
	return count, if nearest < math.huge then nearest else nil
end

--[[ What is wrong with the start of a map that `near` found too few pads at, in
     words: the first half of the line LevelService prints and MapAudit warns
     with. `total` is every pad the map has. ]]
function StartPads.why(total: number, count: number, nearest: number?): string
	if total == 0 then
		return "the map has no FL_ItemSpawn pads"
	elseif count > 0 then
		return string.format(
			"only %d of its item pads can be used within %d studs of where the team starts, and Wally takes one there most rounds",
			count,
			RULES.FarFromSpawn
		)
	elseif nearest then
		return string.format("its nearest item pad is %.0f studs from where the team starts", nearest)
	end
	return "every one of its item pads is up on a roof, a ceiling or a wall"
end

--[[ What the first search made of a start it could not lay every pad at, in
     words, for the same line: how many places it looked at and what was wrong with
     them, most of them first, then what the team starts on. ]]
function StartPads.told(report: Report): string
	local counts = {}
	for why, count in report.refused do
		table.insert(counts, { why = why, count = count })
	end
	table.sort(counts, function(a, b): boolean
		if a.count ~= b.count then
			return a.count > b.count
		end
		return a.why < b.why
	end)
	local parts = {}
	for _, entry in counts do
		table.insert(parts, string.format("%d %s", entry.count, REFUSED[entry.why] or entry.why))
	end
	local floor = if report.floor
		then string.format(
			"the team starts on %s%s",
			report.floor,
			if report.fault then ", which is " .. REFUSED[report.fault] else ""
		)
		else string.format("there is no floor within %d studs under the first spawn", SPAWN_DROP)
	if #parts == 0 then
		return floor
	end
	return string.format("%d places looked at: %s; %s", report.looked, table.concat(parts, ", "), floor)
end

--[[ Whether `part` is named as somewhere nobody stands (MapConfig.NeverStandOn):
     the part itself, or a model it sits inside, short of a Folder or a Model
     straight inside the map. That last is SpawnPlacement's rule rather than
     ModelKit's, and it matters: the Backrooms keeps its geometry in a model
     called Walls, which is how its author files the level and says nothing of
     any one face in it. Asked ModelKit's way that map has no floor anywhere, so
     it would have no pads near its spawn either, and it has none of its own.
     (On that map ModelKit goes by this rule too.) ]]
function StartPads.nobodyStands(part: Instance, root: Instance): boolean
	local node: Instance? = part
	while node and node ~= root and node ~= Workspace do
		if node.Parent == root and not node:IsA("BasePart") then
			return false
		end
		if MapConfig.isNeverStandOn(node.Name) then
			return true
		end
		node = node.Parent
	end
	return false
end

-- ── the choice (pure) ───────────────────────────────────────────────────────

--[[
	Up to `count` of `cells`, spread out. `test(cell)` says whether a cell can be
	used and what it costs over a perfect one (0 for an open spot), and is asked
	once a cell and only of cells that could still win.

	A cell costs how far it is from PREFER studs out, plus a stud for every stud
	of its detour and for every one it is inside CROWD of a pad already chosen,
	and is never taken inside `apart` of one. So on open ground four pads come out
	as four corners, and where one side is a wall they bunch as little as the room
	allows. Ties go to the first cell on the grid: the same map gets the same pads
	every time it loads, which is what lets a team learn them.

	`kept` is what an earlier search chose already: it stays, and counts.
]]
function StartPads.choose(
	cells: { Cell },
	count: number,
	apart: number,
	test: SpotTest,
	kept: { Cell }?
): { Cell }
	local answers: { [Cell]: number | false } = {}
	local chosen: { Cell } = if kept then table.clone(kept) else {}
	while #chosen < count do
		local open = {}
		for _, cell in cells do
			local cost = math.abs(cell.out - PREFER) + cell.detour
			local fits = answers[cell] ~= false
			for _, taken in chosen do
				local gap = (taken.floor - cell.floor).Magnitude
				fits = fits and gap >= apart
				cost += math.max(CROWD - gap, 0)
			end
			if fits then
				table.insert(open, { cell = cell, cost = cost })
			end
		end
		table.sort(open, function(a, b): boolean
			if a.cost ~= b.cost then
				return a.cost < b.cost
			elseif a.cell.ix ~= b.cell.ix then
				return a.cell.ix < b.cell.ix
			end
			return a.cell.iz < b.cell.iz
		end)

		local best, bestCost = nil, math.huge
		for _, entry in open do
			-- In cost order, and a test only ever adds: nothing after this can win.
			if entry.cost >= bestCost then
				break
			end
			local extra = answers[entry.cell]
			if extra == nil then
				extra = test(entry.cell) or false
				answers[entry.cell] = extra
			end
			if extra and entry.cost + extra < bestCost then
				best, bestCost = entry.cell, entry.cost + extra
			end
		end
		if not best then
			break
		end
		table.insert(chosen, best)
	end
	return chosen
end

-- ── the world ───────────────────────────────────────────────────────────────

-- What the tests see past: everybody, the horde, the gore, and anything Campaign built.
local function worldIgnore(): { Instance }
	local ignore: { Instance } = {}
	for _, name in { CampaignConfig.Models.WorldFolder, "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	return ignore
end

-- Only what a body bumps into and stands on, seen past all of that.
local function solidParams(ignore: { Instance }): RaycastParams
	local params = RaycastUtil.excluding(ignore)
	params.RespectCanCollide = true
	return params
end

--[[ The floor under `position`, from `rise` over it down to `drop` under it, and
     the part that is the floor. Nil when there is none, or when what is there is
     somewhere nobody stands, and then which of the two. With `any`, whatever is
     there is a floor (see lay). ]]
local function floorUnder(
	position: Vector3,
	rise: number,
	drop: number,
	root: Instance,
	params: RaycastParams,
	any: boolean?
): (Vector3?, BasePart?, string?)
	local hit = Workspace:Raycast(position + UP * rise, UP * -(rise + drop), params)
	if not hit then
		return nil, nil, "drop"
	elseif not any and StartPads.nobodyStands(hit.Instance, root) then
		return nil, nil, "named"
	end
	return hit.Position, hit.Instance, nil
end

local function ofTheMap(part: BasePart, root: Instance): boolean
	return part:IsA("Terrain") or part:IsDescendantOf(root)
end

--[[ The floor the team starts on: the one under `spawn`, as long as it is the
     map's own or terrain. A map with no spawn of its own can start them in the
     lobby, and nothing is ever laid there. ]]
local function startFloor(spawn: Vector3, root: Instance, params: RaycastParams): (Vector3?, BasePart?)
	local floor, part = floorUnder(spawn, 0, SPAWN_DROP, root, params)
	if not floor or not part or not ofTheMap(part, root) then
		return nil, nil
	end
	return floor, part
end

-- The height of the floor the team starts on, for `near`; nil when there is none.
function StartPads.floorHeight(root: Instance, spawn: Vector3): number?
	local floor = startFloor(spawn, root, solidParams(worldIgnore()))
	return if floor then floor.Y else nil
end

--[[ Whether what a pad with its top at `top` lies on is somewhere a body may
     stand: the question `near` asks, by ray. A pad with nothing under it is not
     lying on a roof, so that counts. ]]
function StartPads.standable(root: Instance, top: Vector3): boolean
	local hit =
		Workspace:Raycast(top + UP * PAD_RISE, UP * -(PAD_RISE + PAD_DROP), solidParams(worldIgnore()))
	return not hit or not StartPads.nobodyStands(hit.Instance, root)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

--[[ Whether a survivor's body gets from the floor at `from` to the one at `to`:
     headroom to come up to the higher of the two, and nothing in the way across
     at that height, for as wide and as tall as they are. ]]
local function fitsThrough(from: Vector3, to: Vector3, params: RaycastParams): boolean
	local level = math.max(from.Y, to.Y)
	if
		level > from.Y and Workspace:Raycast(from + UP * KNEE, UP * (level - from.Y + HEAD - KNEE), params)
	then
		return false
	end
	local at = Vector3.new(from.X, level + KNEE + BODY.Y / 2, from.Z)
	local toward = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	return Workspace:Blockcast(CFrame.lookAt(at, at + toward), BODY, toward + toward.Unit * BODY_HALF, params)
		== nil
end

--[[ One step of the walk: the floor a survivor on `from` gets to at `over`, which
     is beside them and level with them, and the part it is; or nil, and why not.
     On foot, for the first search: a step up or a couple down, and nothing at
     knee or chest height on the way. On their legs for the others: whatever they
     can jump up to, or down to, and fit. ]]
local function stepTo(
	from: Vector3,
	over: Vector3,
	drop: number?,
	root: Instance,
	params: RaycastParams,
	any: boolean?
): (Vector3?, BasePart?, string?)
	if drop then
		local whyNot: string? = nil
		-- From a step over the last floor first, so that a low roof is met from below.
		for _, rise in { RISE, JUMP + 1 } do
			local floor, part, why = floorUnder(over, rise, drop, root, params, any)
			if floor and part then
				if floor.Y - from.Y > JUMP then
					why = "high"
				elseif not any and not ofTheMap(part, root) then
					why = "foreign"
				elseif fitsThrough(from, floor, params) then
					return floor, part, nil
				end
			end
			whyNot = whyNot or why or "wall"
		end
		return nil, nil, whyNot
	end

	local floor, part, why = floorUnder(over, RISE, STEP_DOWN, root, params)
	if not floor then
		-- A ray does not see what it starts in: a wall, or a cliff going up, is no drop.
		local wall = why == "drop" and Workspace:Raycast(from + UP * KNEE, over - from, params) ~= nil
		return nil, nil, if wall then "wall" else why
	elseif floor.Y - from.Y > STEP_UP then
		return nil, nil, "high"
	end
	for _, height in { KNEE, CHEST } do
		if Workspace:Raycast(from + UP * height, floor - from, params) then
			return nil, nil, "wall"
		end
	end
	return floor, part, nil
end

--[[ Every cell within Furthest of `start` a survivor could walk to from it, in
     the order the walk reached them, which is nearest on foot first. Only the
     ones a pad may go on are of use, but the walk has to cross the rest. And why
     each place beside them that it never got to was turned down. ]]
local function walk(
	start: Vector3,
	startPart: BasePart,
	search: Search,
	root: Instance,
	params: RaycastParams,
	any: boolean?
): ({ Cell }, { [string]: string })
	local pitch = search.cell
	local cells: { Cell } = { { ix = 0, iz = 0, floor = start, part = startPart, out = 0, detour = 0 } }
	-- How many cells it took to reach each one, by the same index.
	local steps: { number } = { 0 }
	local seen: { [string]: boolean } = { ["0,0"] = true }
	local turned: { [string]: string } = {}
	local head = 1
	while head <= #cells do
		local from, walked = cells[head], steps[head]
		head += 1
		if walked * pitch >= RULES.Furthest * WALK_FACTOR then
			break
		end
		for _, offset in NEIGHBOURS do
			local ix, iz = from.ix + offset[1], from.iz + offset[2]
			local key = ix .. "," .. iz
			local across = Vector3.new(ix * pitch, 0, iz * pitch)
			if seen[key] or across.Magnitude > RULES.Furthest then
				continue
			end
			local over = Vector3.new(start.X + across.X, from.floor.Y, start.Z + across.Z)
			local floor, part, why = stepTo(from.floor, over, search.drop, root, params, any)
			if floor and part then
				seen[key] = true
				turned[key] = nil
				table.insert(steps, walked + 1)
				table.insert(cells, {
					ix = ix,
					iz = iz,
					floor = floor,
					part = part,
					out = across.Magnitude,
					detour = (walked + 1 - math.abs(ix) - math.abs(iz)) * pitch,
				})
			else
				-- Not marked as seen: it may still be reached from another side.
				turned[key] = why or "wall"
			end
		end
	end
	return cells, turned
end

-- How far apart the walls are across `at`, along `side`, by a ray each way of DOORWAY at most.
local function across(at: Vector3, side: Vector3, params: RaycastParams): number
	local width = 0
	for _, toward in { side, -side } do
		local hit = Workspace:Raycast(at, toward * DOORWAY, params)
		width += if hit then hit.Distance else DOORWAY
	end
	return width
end

--[[
	What a spot is hemmed in by, if anything: "Doorway", "Corridor", or nil in the
	open. `eye` is over the middle of the spot, at the height the openness rays are
	cast from. Hemmed in is something solid on both sides less than DOORWAY apart.

	── A PLATE, NOT A RAY ──────────────────────────────────────────────────────
	One as wide as an item is swept sideways, one way and then the other, across
	each of the WAYS somebody could be walking through (a building need not stand
	square to the grid). A ray from the middle of the spot is what used to be
	asked, and a door frame is only as thick as its wall: the ray met one when the
	spot was inside the wall itself, and a stud in front of the door it went
	straight past, for an item right on the threshold.

	── AND A CORRIDOR IS NOT A DOORWAY ─────────────────────────────────────────
	It is as narrow, but its walls go on. So where the walls the spot is between
	are still there CORRIDOR studs further along, one way or the other, and there
	is nothing narrower than them within the width of an item, it is a corridor,
	and a map that starts its team in one still gets its pads.
]]
local function hemmedIn(eye: Vector3, params: RaycastParams): string?
	local narrow, corridor = false, false
	for way = 1, WAYS do
		local bearing = (way - 1) * math.pi / WAYS
		local side = Vector3.new(math.cos(bearing), 0, math.sin(bearing))
		local width = 0
		for _, toward in { side, -side } do
			local from = eye - toward * SWEEP_BACK
			local hit = Workspace:Blockcast(
				CFrame.lookAt(from, from + toward),
				SWEEP,
				toward * (SWEEP_BACK + DOORWAY),
				params
			)
			-- From the spot to what the front of the plate met.
			width += if hit then math.max(hit.Distance + SWEEP.Z / 2 - SWEEP_BACK, 0) else DOORWAY
		end
		if width < DOORWAY then
			narrow = true
			local walls = across(eye, side, params)
			if walls < DOORWAY and width > walls - 1 then
				local along = Vector3.new(-side.Z, 0, side.X) * CORRIDOR
				for _, further in { eye + along, eye - along } do
					corridor = corridor or math.abs(across(further, side, params) - walls) < 1
				end
			end
		end
	end
	return if corridor then "Corridor" elseif narrow then "Doorway" else nil
end

--[[ How deep the water over `floor` is, 0 where it is dry. Terrain only, water seen:
     the floor test looks through a pond to its bed. Looked for from standing height
     over `level`, or over the floor itself when that is the higher. ]]
local function waterOver(floor: Vector3, level: number, water: RaycastParams): number
	local from = math.max(level, floor.Y) + STANDING_ROOM
	local splash = Workspace:Raycast(Vector3.new(floor.X, from, floor.Z), UP * (floor.Y + 0.05 - from), water)
	return if splash and splash.Material == Enum.Material.Water then splash.Position.Y - floor.Y else 0
end

--[[ Whether something stands where an item on `floor` would: solid, or only to be
     seen. By the boxes round things, so only for what is small enough for its box
     to say where it is. ]]
local function standsIn(floor: Vector3, part: BasePart, overlap: OverlapParams): boolean
	local box = CFrame.new(floor + UP * (ITEM_BOX.Y / 2 + ITEM_LIFT))
	for _, other in Workspace:GetPartBoundsInBox(box, ITEM_BOX, overlap) do
		local size = other.Size
		if
			other ~= part
			and not other:IsA("Terrain")
			and (other.CanCollide or other.Transparency < INVISIBLE)
			and math.max(size.X, size.Y, size.Z) <= BIG_PART
		then
			return true
		end
	end
	return false
end

--[[ Whether a pad may go on `cell` (see WHERE, in the header), and what it
     costs over an open spot in sight of `start`: CRAMPED where only four of the
     rays reach, TIGHT in a corridor, and HIDDEN on top where something stands
     between the two. Nil when it may not, and why. ]]
local function testSpot(
	cell: Cell,
	start: Vector3,
	root: Instance,
	params: RaycastParams,
	water: RaycastParams,
	overlap: OverlapParams
): (number?, string?)
	local floor, part = cell.floor, cell.part
	if not ofTheMap(part, root) then
		return nil, "foreign"
	elseif not part:IsA("Terrain") and not part.Anchored then
		return nil, "loose"
	end
	if Workspace:Raycast(floor + UP * 0.5, UP * STANDING_ROOM, params) then
		return nil, "low"
	end
	for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local at = floor + Vector3.new(corner[1] * LEVEL_REACH, 0, corner[2] * LEVEL_REACH)
		local under = floorUnder(at, RISE, LEVEL_STEP * 2, root, params)
		if not under or math.abs(under.Y - floor.Y) > LEVEL_STEP then
			return nil, "uneven"
		end
	end
	if waterOver(floor, floor.Y, water) > 0 then
		return nil, "wet"
	elseif standsIn(floor, part, overlap) then
		return nil, "taken"
	end

	local eye = floor + UP * SITES.OpenHeight
	local rays, reach = SITES.OpenRays, SITES.OpenStrict[2]
	local lengths = {}
	local open, fair = 0, 0
	for ray = 1, rays do
		local bearing = (ray - 1) * (math.pi * 2 / rays)
		local hit =
			Workspace:Raycast(eye, Vector3.new(math.cos(bearing), 0, math.sin(bearing)) * reach, params)
		lengths[ray] = if hit then hit.Distance else reach
		open += if lengths[ray] >= reach then 1 else 0
		fair += if lengths[ray] >= SITES.OpenRelaxed[2] then 1 else 0
	end
	local roomy = open >= SITES.OpenStrict[1] or fair >= SITES.OpenRelaxed[1]
	local narrow = false
	for ray = 1, rays do
		if lengths[ray] < ELBOW then
			return nil, "tight"
		end
		narrow = narrow or lengths[ray] + lengths[(ray - 1 + rays // 2) % rays + 1] < DOORWAY
	end
	-- With no room and no walls to be a corridor, it is a corner behind something.
	local hemmed = if roomy or narrow then hemmedIn(eye, params) else nil
	if hemmed == "Doorway" or (not hemmed and not roomy) then
		return nil, if hemmed then "doorway" else "boxed"
	end
	local cost = if hemmed then TIGHT elseif open >= SITES.OpenStrict[1] then 0 else CRAMPED
	if Workspace:Raycast(start + UP * SITES.OpenHeight, floor - start, params) then
		cost += HIDDEN
	end
	return cost, nil
end

--[[ testSpot for the looser searches: what is wrong with a spot is its price, and
     it is turned down only where nothing could be laid, or taken from. It has to
     be in water no deeper than `wade`, high enough to stand up in, floor for the
     whole of a pad, and clear of anything solid for half an item round. That by rays
     at the item's own height: the box round a rock is mostly air. ]]
local function roughSpot(
	cell: Cell,
	start: Vector3,
	wade: number,
	root: Instance,
	params: RaycastParams,
	water: RaycastParams,
	overlap: OverlapParams
): (number?, string?)
	local floor, part = cell.floor, cell.part
	if Workspace:Raycast(floor + UP * 0.5, UP * (HEAD - 0.5), params) then
		return nil, "low"
	end
	-- From over the team's level too: a ray that sets out inside a lake may not see it.
	local depth = math.max(waterOver(floor, floor.Y, water), waterOver(floor, start.Y, water))
	if depth > wade then
		return nil, "wet"
	end
	-- Off the level the team is on, a stud up or down costs what a stud away does.
	local cost = math.abs(floor.Y - start.Y) + if depth > 0 then GROWN else 0

	local rays, reach = SITES.OpenRays, SITES.OpenRelaxed[2]
	local eye = floor + UP * SITES.OpenHeight
	local open = 0
	for ray = 1, rays do
		local bearing = (ray - 1) * (math.pi * 2 / rays)
		local toward = Vector3.new(math.cos(bearing), 0, math.sin(bearing))
		if Workspace:Raycast(floor + UP * KNEE, toward * HALF_ITEM, params) then
			return nil, "taken"
		end
		local hit = Workspace:Raycast(eye, toward * reach, params)
		if hit and hit.Distance < HALF_ITEM then
			return nil, "tight"
		end
		open += if hit then 0 else 1
	end
	for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local toward = Vector3.new(corner[1], 0, corner[2])
		if not floorUnder(floor + toward, KNEE, STEP_UP, root, params, true) then
			return nil, "edge"
		end
		local under = floorUnder(floor + toward * LEVEL_REACH, KNEE, STEP_UP, root, params, true)
		cost += if under and math.abs(under.Y - floor.Y) <= LEVEL_STEP then 0 else UNEVEN
	end

	local hemmed = hemmedIn(eye, params)
	if hemmed then
		cost += if hemmed == "Doorway" then DOOR else TIGHT
	elseif open < SITES.OpenRelaxed[1] then
		cost += CRAMPED
	end

	-- Fixed to something that is anchored is as good as anchored.
	local assembly = part.AssemblyRootPart
	if not (part.Anchored or (assembly and assembly.Anchored)) then
		cost += LOOSE
	end
	if standsIn(floor, part, overlap) then
		cost += GROWN
	end
	if Workspace:Raycast(start + UP * SITES.OpenHeight, floor - start, params) then
		cost += HIDDEN
	end
	return cost, nil
end

-- Where something is inside the map ("Tower/Part"), or in the world when it is not in it.
local function pathIn(root: Instance, part: Instance): string
	if part:IsA("Terrain") or not part:IsDescendantOf(root) then
		return part:GetFullName()
	end
	local names = { part.Name }
	local node = part.Parent
	while node and node ~= root do
		table.insert(names, 1, node.Name)
		node = node.Parent
	end
	return table.concat(names, "/")
end

--[[ A survivor's feet on this map, for whoever has to walk further than the pads do (Campaign/Maze, Level/BenchSpot): the
     floor under the first spawn that has one, one step on foot from a floor to the place beside it (stepTo), and
     testSpot's word on a cell.

     `loosely`, for a start with no such floor: whatever the team stands on or falls to, as in `lay`, and `any` then says
     that its name and its owner are no argument here. Not a floor of somebody else's under spawns that are not the map's
     `own`: that is the lobby's. ]]
function StartPads.feet(root: Instance, spawns: { Vector3 }, loosely: boolean?, own: boolean?): any
	local ignore = worldIgnore()
	local params = solidParams(ignore)
	local water = RaycastParams.new()
	water.FilterType = Enum.RaycastFilterType.Include
	water.FilterDescendantsInstances = { Workspace.Terrain }
	water.IgnoreWater = false
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignore

	local function feetOn(start: Vector3, part: BasePart, any: boolean): any
		return {
			start = start,
			part = part,
			any = any,
			params = params,
			overlap = overlap,
			-- `over` is beside `from` and level with it.
			step = function(from: Vector3, over: Vector3): (Vector3?, BasePart?, string?)
				return stepTo(from, over, nil, root, params)
			end,
			-- The same on a survivor's legs: up a jump and down as much, or down `drop`.
			leap = function(from: Vector3, over: Vector3, drop: number?): (Vector3?, BasePart?, string?)
				return stepTo(from, over, drop or JUMP, root, params, any)
			end,
			spot = function(cell: any): (number?, string?)
				return testSpot(cell, start, root, params, water, overlap)
			end,
			-- "Doorway", "Corridor" or nil: what is at both sides of a place, `eye` being OpenHeight over it.
			hemmed = function(eye: Vector3): string?
				return hemmedIn(eye, params)
			end,
			-- How deep the water is over a floor, 0 where it is dry.
			depth = function(floor: Vector3): number
				return waterOver(floor, floor.Y, water)
			end,
		}
	end

	for _, spawn in spawns do
		local start, part = startFloor(spawn, root, params)
		if start and part then
			return feetOn(start, part, false)
		end
	end
	for _, drop in if loosely then { SPAWN_DROP, SPAWN_DROP + FALL } else {} do
		for _, spawn in spawns do
			local start, part = floorUnder(spawn, 0, drop, root, params, true)
			if start and part and (own or ofTheMap(part, root)) then
				return feetOn(start, part, not ofTheMap(part, root) or StartPads.nobodyStands(part, root))
			end
		end
	end
	return nil
end

--[[
	Lays the pads: up to SpawnPads.Count of them in a folder inside `root`, round
	`spawns` (every spot a survivor starts on, the first of them the one the search
	sets out from). `own` when those are the map's own spawns, and not a guess or the
	lobby's. Returns the pads, how far the furthest is from the first spawn, across
	the ground, and what became of the search, for `told`. An empty list, and nothing
	built, when there is nowhere to put one, or when spawns that are not the map's own
	stand on something that is not either (they can be in the lobby).

	The first search is by the strict rules, and one pad from it is enough. Only
	where it lays none do the looser ones follow, each adding to what the one before
	it found, until there are MinNear.

	`taken` says of a place that something is going to stand there which nobody can
	see yet: the workbench of a round (Round/GunBench).
]]
function StartPads.lay(
	root: Instance,
	spawns: { Vector3 },
	own: boolean?,
	taken: ((Vector3) -> boolean)?
): ({ BasePart }, number, Report)
	local report: Report = { search = 0, looked = 0, refused = {} }
	local first = spawns[1]
	if not first then
		return {}, 0, report
	end
	local ignore = worldIgnore()
	local params = solidParams(ignore)
	local water = RaycastParams.new()
	water.FilterType = Enum.RaycastFilterType.Include
	water.FilterDescendantsInstances = { Workspace.Terrain }
	water.IgnoreWater = false
	-- CanCollide not respected: a bush nobody bumps into still hides an item.
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignore

	--[[ Where the looser searches set out from: the floor of the first spawn that has
	     one, or that they all fall to when none does. `any` when that is called a
	     wall, or is no part of the map (a baseplate under all of them): the team
	     stands on it, so there the name and the owner say nothing against the floor
	     beside it either. ]]
	local ground: Vector3? = nil
	local groundPart: BasePart? = nil
	local any = false
	for _, drop in { SPAWN_DROP, SPAWN_DROP + FALL } do
		for index, spawn in spawns do
			if ground then
				break
			end
			local floor, part = floorUnder(spawn, 0, drop, root, params, true)
			if not floor or not part then
				continue
			end
			local foreign, named = not ofTheMap(part, root), StartPads.nobodyStands(part, root)
			if index == 1 and drop == SPAWN_DROP then
				local loose = not part:IsA("Terrain") and not part.Anchored
				report.floor = pathIn(root, part)
				report.fault = if foreign
					then "foreign"
					elseif named then "named"
					elseif loose then "loose"
					else nil
			end
			if own or not foreign then
				ground, groundPart, any = floor, part, foreign or named
			end
		end
	end

	local chosen: { Cell } = {}
	for index, search in SEARCHES do
		-- One from the first search is enough, as it always was.
		if #chosen >= (if index == 2 then 1 else RULES.MinNear) then
			break
		end
		local loosely = search.drop ~= nil
		local start, startPart = ground, groundPart
		if not loosely then
			start, startPart = startFloor(first, root, params)
		end
		if not start or not startPart then
			continue
		end

		local looked = 0
		local refused: { [string]: number } = {}
		local function refuse(why: string)
			looked += 1
			refused[why] = (refused[why] or 0) + 1
		end
		local reached, turned = walk(start, startPart, search, root, params, loosely and any)
		for _, why in turned do
			refuse(why)
		end
		local cells = {}
		for _, cell in reached do
			local clear = true
			for _, spawn in spawns do
				clear = clear and flatDistance(cell.floor, spawn) >= search.nearest
			end
			if not clear then
				refuse("spawn")
			elseif taken and taken(cell.floor) then
				refuse("taken")
			else
				table.insert(cells, cell)
			end
		end
		local budget = BUDGET
		local before = #chosen
		chosen = StartPads.choose(cells, RULES.Count, search.apart, function(cell: Cell): (number?, string?)
			if budget <= 0 then
				return nil, nil
			end
			local cost, why
			if search.wade then
				cost, why = roughSpot(cell, start, search.wade, root, params, water, overlap)
			else
				cost, why = testSpot(cell, start, root, params, water, overlap)
			end
			-- roughSpot turns one down for a few rays, so it may look at every place there is.
			budget -= if cost or not loosely then 1 else 0
			if why then
				refuse(why)
			else
				looked += 1
			end
			return cost, why
		end, chosen)
		if #chosen > before then
			report.search = index
		end
		if not loosely then
			report.looked, report.refused = looked, refused
		end
	end
	if #chosen == 0 then
		return {}, 0, report
	end

	local folder = Instance.new("Folder")
	folder.Name = RULES.Folder
	local pads: { BasePart } = {}
	local furthest = 0
	for index, cell in chosen do
		local pad = Instance.new("Part")
		pad.Name = "SpawnPad" .. index
		pad.Size = Vector3.new(2, PAD_THICKNESS, 2)
		-- Its top level with the floor: ItemPlacer rests an item on a pad's top.
		pad.CFrame = CFrame.new(cell.floor - UP * (PAD_THICKNESS / 2))
		pad.Anchored = true
		pad.CanCollide = false
		pad.CanQuery = false
		pad.CanTouch = false
		pad.CastShadow = false
		pad.Transparency = 1
		CollectionService:AddTag(pad, RULES.Tag)
		pad.Parent = folder
		table.insert(pads, pad)
		furthest = math.max(furthest, cell.out)
	end
	folder.Parent = root
	return pads, furthest, report
end

return StartPads
