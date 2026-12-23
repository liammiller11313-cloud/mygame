--!nonstrict
--[[
	ModelKit — how Campaign finds, places and borrows models.

	Every Campaign module that touches an instance goes through here: the light
	towers, the radio mast and its red lights, the power switch, the helicopter
	pad, the landing zone's ground. One copy of each rule, because two copies of
	a name match or a ground test drift, and when they drift one system finds the
	mast and another does not.

	A plain module, not a registered service. Nothing runs at require time; the
	folders below are made the first time somebody asks for them.

	── NAMES ───────────────────────────────────────────────────────────────────
	Matched the way a map's folders already are (MapConfig.folderMatches): case,
	whitespace and punctuation folded away and one trailing "s" dropped, so
	"Red Beacon Lights", "red beacon light" and "RedBeaconLight" are one name.
	Digits are KEPT: "Light Tower Spot 2" is not "Light Tower Spot". That is
	what `numbered` and `findAll` are for — a base name, or the base name and a
	number, which is how a map author numbers six of the same thing.

	An exact name always beats a forgiving one. A map with both a "Power Switch"
	and a "power_switch" means the first.

	── THE GROUND ──────────────────────────────────────────────────────────────
	`groundBelow` is the one floor test, and three rules make it one:
	  * it sees past Workspace.FL_Campaign (everything Campaign built), every
	    player's character, the horde and the gore, because none of those is a
	    floor;
	  * only what a body could stand on answers: CanCollide parts and terrain.
	    A marker part, a trigger box or a non-colliding prop never does;
	  * nothing named in MapConfig.NeverStandOn answers either — the part, or
	    any model it sits inside up to the live map, as LevelService's
	    blockedSurface asks. The top of a wall is the best-looking floor in any
	    map, and a light tower standing on one is a tower nobody can reach.
	A caller that sees past a whole model can still name what inside it is a
	floor (`keep`): the landing search sees past the Finale Beacon, all but
	the Helicopter Pads a map's author built into the mast's model.

	── THE SKY ─────────────────────────────────────────────────────────────────
	`overhang` is the other half: how much of the sky over a set of points is
	covered, between two heights. It is asked about a light tower's lamps
	(Sites and Towers), so it sees what the eye does rather than what a body
	bumps into: a tree's leaves count whether or not they collide, while
	invisible parts and wires do not.

	── SUPPLIED MODELS ─────────────────────────────────────────────────────────
	`suppliedEntry` finds ReplicatedStorage (then ServerStorage) > Assets >
	Objectives > <name> by the names rule above: the Objectives folder by its
	exact name first, then a forgiving one ("objectives", "Objective"), and in
	it an exact name, then one with case and punctuation folded, then one with
	the trailing "s" forgiven too, as every client finds the helicopter.
	`resolve` then asks PlaceholderFactory for that entry by the names it
	actually has: a sanitised clone of a cached template. A model with no parts
	in it is not a model, and the built-in one is used instead, with a warning,
	once.

	── THE JOURNAL ─────────────────────────────────────────────────────────────
	Campaign borrows the map's own geometry — it anchors the Finale Beacon,
	recolours its red lights, tags it — and every one of those changes has to be
	put back, or the next Classic round on the same map plays under a radio mast
	still glowing from the last Campaign. So no Campaign module writes to a map
	instance directly: it goes through a Journal, which remembers the first
	original of every property it touched, every tag it added and every
	instance it put inside the map, and `restore` undoes the lot, newest first.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityAssets = require(Shared.Util.AbilityAssets)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local MapConfig = require(Shared.Config.MapConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)

local MODELS = CampaignConfig.Models

-- Where PlaceholderFactory keeps supplied models, in both storage roots.
local ASSETS_FOLDER = "Assets"
-- What Workspace.FL_Campaign holds: the placed towers, the props Campaign puts
-- up itself, and Debug.DrawSites' markers.
local WORLD_CHILDREN = table.freeze({ "Towers", "Props", "Debug" })
-- Top-level folders whose contents are never ground: the horde and the gore.
local NOT_GROUND = table.freeze({ "Infected", "FL_Gore" })
--[[ How far above the point `groundBelow` starts. Enough that a point sunk
     into the surface it belongs to (a pad's top, a node pushed into the
     floor) still finds that surface, and far too little to reach a ceiling. ]]
local GROUND_RISE = 3

local ModelKit = {}

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[ModelKit] " .. message)
end

-- Case, whitespace and punctuation folded away; nothing dropped.
local function squash(name: string): string
	return string.lower((string.gsub(name, "[^%w]", "")))
end

-- What a name can be found as: a whole model, or a single part.
local function isAssembly(instance: Instance): boolean
	return instance:IsA("Model") or instance:IsA("BasePart")
end

local function childFolder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

--[[ Whether this surface, or any model it sits inside, is named as somewhere
     nothing may be placed. Stops at the live map, as LevelService's
     blockedSurface does, so nothing outside the map can answer for it. ]]
local function blockedSurface(part: Instance): boolean
	local stop = Workspace:FindFirstChild(MapConfig.LiveFolder)
	local node: Instance? = part
	while node and node ~= stop and node ~= Workspace do
		-- A folder or model straight under the Backrooms is how the level is filed (its floor is in "Walls"): SpawnPlacement.isFloorSurface.
		if
			node.Parent
			and node.Parent.Parent == stop
			and not node:IsA("BasePart")
			and CampaignConfig.wayOut()
		then
			return false
		end
		if MapConfig.isNeverStandOn(node.Name) then
			return true
		end
		node = node.Parent
	end
	return false
end

-- Scales a model so `measured` becomes `target`, only when it is outside the band.
local function fitTo(model: Model, measured: number, min: number, max: number, target: number): number
	if measured <= 0 or (measured >= min and measured <= max) then
		return 1
	end
	local factor = target / measured
	local ok, err = pcall(model.ScaleTo, model, model:GetScale() * factor)
	if not ok then
		warnOnce("scale:" .. model.Name, string.format("could not scale %q: %s", model.Name, tostring(err)))
		return 1
	end
	return factor
end

--[[ Whether a supplied entry is one PlaceholderFactory can build from: a
     Model or a Tool, or a Folder with one in it (its suppliedEntry's
     `usable`). ]]
local function buildable(entry: Instance): boolean
	if entry:IsA("Model") or entry:IsA("Tool") then
		return true
	end
	if not entry:IsA("Folder") then
		return false
	end
	for _, child in entry:GetChildren() do
		if child:IsA("Model") or child:IsA("Tool") then
			return true
		end
	end
	return false
end

local function suppliedModel(name: string): Model?
	local factory = Registry.find("PlaceholderFactory")
	if not factory or typeof(factory.buildSuppliedModel) ~= "function" then
		return nil
	end
	local entry = ModelKit.suppliedEntry(name)
	local folder = entry and entry.Parent
	if not entry or not folder then
		return nil
	end
	-- By the names it actually has, which the factory's exact match then finds.
	local ok, model = pcall(factory.buildSuppliedModel, factory, folder.Name, entry.Name)
	return if ok and model then model else nil
end

-- ── names ───────────────────────────────────────────────────────────────────

-- MapConfig's fold: case, whitespace, punctuation and one trailing "s"; digits kept.
function ModelKit.fold(name: string): string
	if typeof(name) ~= "string" then
		return ""
	end
	local folded = squash(name)
	if #folded > 1 and string.sub(folded, -1) == "s" then
		folded = string.sub(folded, 1, -2)
	end
	return folded
end

function ModelKit.matches(name: string, wanted: string): boolean
	return MapConfig.folderMatches(name, wanted)
end

--[[ "Light Tower Spot 3" -> 3, "Light Tower Spot" -> 0, anything else -> nil.
     The number is the run of digits at the end, after any space or
     punctuation: "Lamp2", "Lamp 2" and "Lamp_02" are all lamp 2. ]]
function ModelKit.numbered(name: string, base: string): number?
	if typeof(name) ~= "string" or typeof(base) ~= "string" then
		return nil
	end
	local wanted = ModelKit.fold(base)
	if wanted == "" then
		return nil
	end
	if ModelKit.fold(name) == wanted then
		return 0
	end
	local stem, digits = string.match(name, "^(.-)[%s%p]*(%d+)[%s%p]*$")
	if stem and ModelKit.fold(stem) == wanted then
		return tonumber(digits)
	end
	return nil
end

--[[ The first Model or BasePart anywhere under `root` with this name: an exact
     match anywhere first, then a forgiving one. Descendants only. ]]
function ModelKit.findFirst(root: Instance, wanted: string): Instance?
	if typeof(root) ~= "Instance" or typeof(wanted) ~= "string" then
		return nil
	end
	local descendants = root:GetDescendants()
	for _, instance in descendants do
		if instance.Name == wanted and isAssembly(instance) then
			return instance
		end
	end
	local folded = ModelKit.fold(wanted)
	for _, instance in descendants do
		if isAssembly(instance) and ModelKit.fold(instance.Name) == folded then
			return instance
		end
	end
	return nil
end

--[[ Every Model or BasePart under `root` named `base`, or `base` and a number,
     in tree order, each with its number (0 when it has none). Once something
     matches, nothing inside it is looked at: a "Red Beacon Light" model with a
     part called "Red Beacon Light" in it is one light, not two. ]]
function ModelKit.findAll(root: Instance, base: string): { { instance: Instance, order: number } }
	local found = {}
	if typeof(root) ~= "Instance" or typeof(base) ~= "string" then
		return found
	end
	local function visit(parent: Instance)
		for _, child in parent:GetChildren() do
			local order = if isAssembly(child) then ModelKit.numbered(child.Name, base) else nil
			if order then
				table.insert(found, { instance = child, order = order })
			else
				visit(child)
			end
		end
	end
	visit(root)
	return found
end

--[[ Whether `instance` can be the radio mast: a lone Part, or a Model or a
     Folder with a part in it, the three the cutscene preview's
     findFinaleBeacon takes. A Folder is the mast's alone: findFirst stays
     Models and Parts for every other name. One with no part has nothing to
     anchor or light, and its box is a point (an empty Folder's at the
     world's origin) that would put the finale site, the switch box and the
     landing zone there. ]]
function ModelKit.mastShaped(instance: Instance): boolean
	if instance:IsA("BasePart") then
		return true
	end
	return (instance:IsA("Model") or instance:IsA("Folder"))
		and instance:FindFirstChildWhichIsA("BasePart", true) ~= nil
end

--[[ The map's Finale Beacon, in findFirst's order: the exact name anywhere
     first, then a forgiving one, over what mastShaped takes. The second
     value, when none is found, is the first Model or Folder of the name
     passed over for having no part in it, for the Output to name.
     Campaign/Finale.arm, and studio-scripts/MapAudit.lua, which requires
     this module to say which mast a round will take. ]]
function ModelKit.findBeacon(root: Instance): (Instance?, Instance?)
	local wanted = ModelKit.fold(MODELS.FinaleBeacon)
	local descendants = root:GetDescendants()
	local empty: Instance? = nil
	for pass = 1, 2 do
		for _, instance in descendants do
			local named = if pass == 1
				then instance.Name == MODELS.FinaleBeacon
				else ModelKit.fold(instance.Name) == wanted
			if named and ModelKit.mastShaped(instance) then
				return instance, nil
			elseif named and not empty and (instance:IsA("Model") or instance:IsA("Folder")) then
				empty = instance
			end
		end
	end
	return nil, empty
end

--[[ Every Finale Beacon in the map findBeacon could take, outermost only (a
     part of that name inside one is the same mast), in tree order. More than
     one is the warning Finale.arm prints. ]]
function ModelKit.beaconsIn(root: Instance): { Instance }
	local wanted = ModelKit.fold(MODELS.FinaleBeacon)
	local found = {}
	for _, instance in root:GetDescendants() do
		if ModelKit.fold(instance.Name) == wanted and ModelKit.mastShaped(instance) then
			local nested = false
			local parent = instance.Parent
			while parent and parent ~= root do
				if ModelKit.fold(parent.Name) == wanted then
					nested = true
					break
				end
				parent = parent.Parent
			end
			if not nested then
				table.insert(found, instance)
			end
		end
	end
	return found
end

--[[ A named piece of one assembly — a tower's Panel, the mast's Power Switch —
     looked for inside `scope` only and nearest its top first, so a part
     called Panel buried in some prop inside the model loses to the model's own.
     An exact name anywhere in it beats a forgiving one. Model or BasePart. ]]
function ModelKit.childNamed(scope: Instance, wanted: string): Instance?
	if typeof(scope) ~= "Instance" or typeof(wanted) ~= "string" then
		return nil
	end
	local folded = ModelKit.fold(wanted)
	local loose: Instance? = nil
	local queue = scope:GetChildren()
	local index = 1
	while index <= #queue do
		local child = queue[index]
		index += 1
		if isAssembly(child) then
			if child.Name == wanted then
				return child
			end
			if not loose and ModelKit.fold(child.Name) == folded then
				loose = child
			end
		end
		for _, inner in child:GetChildren() do
			table.insert(queue, inner)
		end
	end
	return loose
end

--[[ Every BasePart in `scope` whose name starts with `prefix`, folded: "Lamp",
     "Lamp 2", "lamp_3". Parts only — name the lens itself, not a model round
     it. In tree order. ]]
function ModelKit.childrenPrefixed(scope: Instance, prefix: string): { BasePart }
	local parts = {}
	if typeof(scope) ~= "Instance" or typeof(prefix) ~= "string" then
		return parts
	end
	local wanted = ModelKit.fold(prefix)
	if wanted == "" then
		return parts
	end
	for _, instance in scope:GetDescendants() do
		if instance:IsA("BasePart") and string.sub(squash(instance.Name), 1, #wanted) == wanted then
			table.insert(parts, instance)
		end
	end
	return parts
end

-- ── geometry ────────────────────────────────────────────────────────────────

-- The instance itself when it is a part, and every part under it.
function ModelKit.partsOf(instance: Instance): { BasePart }
	local parts = {}
	if typeof(instance) ~= "Instance" then
		return parts
	end
	if instance:IsA("BasePart") then
		table.insert(parts, instance)
	end
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	return parts
end

--[[ A model's GetBoundingBox, or a part's own CFrame and Size. Anything else
     (a Folder of parts) gets the world-aligned box round its parts, and an
     empty one a zero box at the origin. ]]
function ModelKit.bounds(instance: Instance): (CFrame, Vector3)
	if instance:IsA("Model") then
		return instance:GetBoundingBox()
	elseif instance:IsA("BasePart") then
		return instance.CFrame, instance.Size
	end
	local low: Vector3? = nil
	local high: Vector3? = nil
	for _, part in ModelKit.partsOf(instance) do
		local frame, half = part.CFrame, part.Size / 2
		local right, up, look = frame.RightVector, frame.UpVector, frame.LookVector
		local reach = Vector3.new(
			math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z,
			math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(look.Y) * half.Z,
			math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
		)
		low = if low then low:Min(frame.Position - reach) else frame.Position - reach
		high = if high then high:Max(frame.Position + reach) else frame.Position + reach
	end
	if not low or not high then
		return CFrame.identity, Vector3.zero
	end
	return CFrame.new((low + high) / 2), high - low
end

--[[ Stands a model on `floor` by its bounding box (AbilityAssets.seat), turned
     so its front, -Z, looks along `heading` — which puts a tower's Panel, on
     +Z, facing back the other way — and then slides it so the middle of the
     box, not its pivot, is over the point. A supplied model's pivot can be
     anywhere; its footprint is what has to land in the ring. ]]
function ModelKit.seatCentred(model: Model, floor: Vector3, heading: Vector3)
	AbilityAssets.seat(model, floor, heading)
	local box = model:GetBoundingBox()
	local offset = Vector3.new(floor.X - box.Position.X, 0, floor.Z - box.Position.Z)
	model:PivotTo(model:GetPivot() + offset)
end

--[[ Model:ScaleTo, only when the model's height is outside [min, max], and
     then to `target`. Returns the factor it applied: 1 when it left the model
     alone. ]]
function ModelKit.fitHeight(model: Model, min: number, max: number, target: number): number
	local _, size = model:GetBoundingBox()
	return fitTo(model, size.Y, min, max, target)
end

-- As fitHeight, measured along the model's longest side.
function ModelKit.fitLength(model: Model, min: number, max: number, target: number): number
	local _, size = model:GetBoundingBox()
	return fitTo(model, math.max(size.X, size.Y, size.Z), min, max, target)
end

--[[ The floor under `position`: from GROUND_RISE above it down to `drop`
     below it, and the part that is the floor. Nil when there is none, or when
     what is there is a surface nothing may stand on (see the header). `exclude`
     is anything else the ray should see past; the caller's list is not
     changed.

     `keep` is what inside `exclude` is a floor all the same: the Helicopter
     Pads inside a Finale Beacon, which the landing search otherwise sees
     straight through with the rest of the mast (Landing.gather lists them
     once a search). A second ray, along the same line, sees only those, by
     the same CanCollide rule, and whichever of the two meets something first
     is the floor. So a kept pad is stood on wherever it is the first thing a
     body coming down would land on, under anything else that is not seen
     past, and everything else in `exclude` (the mast's hut, legs and plinth)
     stays seen past. The NeverStandOn rule then asks of whichever won. Nil or
     empty: the one ray, as ever. ]]
function ModelKit.groundBelow(
	position: Vector3,
	exclude: { Instance },
	drop: number,
	keep: { Instance }?
): (Vector3?, BasePart?)
	local ignore = table.clone(exclude or {})
	local world = Workspace:FindFirstChild(MODELS.WorldFolder)
	if world then
		table.insert(ignore, world)
	end
	for _, name in NOT_GROUND do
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
	local params = RaycastUtil.excluding(ignore)
	params.RespectCanCollide = true
	local reach = GROUND_RISE + math.max(tonumber(drop) or 0, 0)
	local origin = position + Vector3.yAxis * GROUND_RISE
	local direction = Vector3.yAxis * -reach
	local result = Workspace:Raycast(origin, direction, params)
	if keep and #keep > 0 then
		local among = RaycastUtil.including(keep)
		among.RespectCanCollide = true
		local kept = Workspace:Raycast(origin, direction, among)
		if kept and (not result or kept.Distance < result.Distance) then
			result = kept
		end
	end
	if not result or blockedSurface(result.Instance) then
		return nil, nil
	end
	return result.Position, result.Instance
end

-- ── the sky over a point ────────────────────────────────────────────────────

--[[ What `overhang` sees past: anything all but invisible (a trigger box, a
     zone, a marker left in the map) and anything thinner than THIN_PART
     studs across both of its smaller sides (a power line, a guy wire, a lamp
     post's arm), since none of those hides a lamp; and never terrain, whose
     Size says nothing about it and whose overhang of rock is the worst cover
     there is. SEE_PAST is how many such things one column looks past before
     it stops looking. ]]
local INVISIBLE_PART = 0.95
local THIN_PART = 1
local SEE_PAST = 8

local function seenPast(instance: Instance): boolean
	if not instance:IsA("BasePart") or instance:IsA("Terrain") then
		return false
	end
	if instance.Transparency >= INVISIBLE_PART then
		return true
	end
	local size = instance.Size
	local middle = size.X
		+ size.Y
		+ size.Z
		- math.min(size.X, size.Y, size.Z)
		- math.max(size.X, size.Y, size.Z)
	return middle < THIN_PART
end

-- The first thing along the ray that is not seen past, adding what is to `seen`.
local function solidAlong(
	origin: Vector3,
	direction: Vector3,
	params: RaycastParams,
	seen: { Instance }
): Instance?
	for _ = 1, SEE_PAST do
		local hit = Workspace:Raycast(origin, direction, params)
		if not hit then
			return nil
		end
		if not seenPast(hit.Instance) then
			return hit.Instance
		end
		table.insert(seen, hit.Instance)
		params.FilterDescendantsInstances = seen
	end
	return nil
end

--[[
	How many of `columns` have something solid over them between the heights
	`low` and `high`, and the first such thing found (for the warning that
	names it). Each column is the vertical line through one point's X and Z
	(its Y is ignored), looked along both ways: up from `low`, which finds
	what hangs over it, and down from `high`, which finds a canopy the bottom
	of the column already starts inside (a ray never meets the part it starts
	in). Zero means open sky over every column. With `limit`, it stops
	counting once more than that many are covered (a search that only wants
	something better than it has, or only open sky, need not look further).

	Asked about a light tower's lamp heads, so it sees what the eye does, not
	what a body bumps into: a tree's leaves that a survivor walks through
	still hide a lamp, so CanCollide is not respected. What it cannot see is a
	part with CanQuery off, which no ray or query in Roblox can. It sees past
	what `groundBelow` does (Workspace.FL_Campaign, the characters, the horde
	and the gore), whatever is in `exclude`, and `seenPast`.
]]
function ModelKit.overhang(
	columns: { Vector3 },
	low: number,
	high: number,
	exclude: { Instance }?,
	limit: number?
): (number, Instance?)
	local rise = high - low
	if rise <= 0 then
		return 0, nil
	end
	local seen = table.clone(exclude or {})
	for _, name in { MODELS.WorldFolder, NOT_GROUND[1], NOT_GROUND[2] } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(seen, folder)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(seen, player.Character)
		end
	end
	local params = RaycastUtil.excluding(seen)
	local up = Vector3.yAxis * rise
	local blocked, first = 0, nil
	for _, point in columns do
		local bottom = Vector3.new(point.X, low, point.Z)
		local over = solidAlong(bottom, up, params, seen) or solidAlong(bottom + up, -up, params, seen)
		if over then
			blocked += 1
			first = first or over
			if limit and blocked > limit then
				break
			end
		end
	end
	return blocked, first
end

--[[ The columns `overhang` asks about round a point: the point itself and
     `bearings` points on each ring of `radii`, in that order, the first
     bearing along +X. ]]
function ModelKit.columnsAround(centre: Vector3, radii: { number }, bearings: number): { Vector3 }
	local columns = { centre }
	for _, radius in radii do
		for step = 0, bearings - 1 do
			local angle = step * (math.pi * 2 / bearings)
			table.insert(columns, centre + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius)
		end
	end
	return columns
end

-- ── models ──────────────────────────────────────────────────────────────────

--[[ The supplied Objectives model called `name`, as `resolve` takes it,
     without building it: in ReplicatedStorage, then ServerStorage > Assets >
     an Objectives folder (the exact name first, then any MapConfig
     .folderMatches takes: "objectives", "Objective") > `name`, matched
     exactly, then with case and punctuation folded, then with one trailing
     "s" forgiven as well, each across both roots before the next. Only an
     entry PlaceholderFactory can build from counts (a Model, a Tool, or a
     Folder with one in it): an empty folder is a folder waiting for a model.
     Nil when there is none. studio-scripts/MapAudit.lua asks this too. ]]
function ModelKit.suppliedEntry(name: string): Instance?
	if typeof(name) ~= "string" or name == "" then
		return nil
	end
	local folders = {}
	for _, root in { ReplicatedStorage, ServerStorage } do
		local assets = root:FindFirstChild(ASSETS_FOLDER)
		local exact = assets and assets:FindFirstChild(MODELS.Category)
		if exact then
			table.insert(folders, exact)
		end
		if assets then
			for _, child in assets:GetChildren() do
				if
					child ~= exact
					and child:IsA("Folder")
					and MapConfig.folderMatches(child.Name, MODELS.Category)
				then
					table.insert(folders, child)
				end
			end
		end
	end
	local squashed = squash(name)
	for tier = 1, 3 do
		for _, folder in folders do
			for _, child in folder:GetChildren() do
				local named = if tier == 1
					then child.Name == name
					elseif tier == 2 then squash(child.Name) == squashed
					else MapConfig.folderMatches(child.Name, name)
				if named and buildable(child) then
					return child
				end
			end
		end
	end
	return nil
end

--[[ The supplied Objectives model called `name`, or `build()` when there is
     none. The second value is true for a supplied one. A supplied model is a
     fresh clone, every part anchored; see the header for how it is found. ]]
function ModelKit.resolve(name: string, build: () -> Model): (Model, boolean)
	local supplied = suppliedModel(name)
	if supplied then
		local parts = ModelKit.partsOf(supplied)
		if #parts > 0 then
			for _, part in parts do
				part.Anchored = true
			end
			return supplied, true
		end
		supplied:Destroy()
		warnOnce(
			"empty:" .. name,
			string.format("the supplied %q has no parts in it; using the built-in one instead", name)
		)
	end
	return build(), false
end

-- Workspace.FL_Campaign, with its Towers, Props and Debug folders. Made on demand.
function ModelKit.worldFolder(): Folder
	local world = childFolder(Workspace, MODELS.WorldFolder)
	for _, name in WORLD_CHILDREN do
		childFolder(world, name)
	end
	return world
end

--[[ ReplicatedStorage.FL_CampaignRuntime. Made on demand, and nothing reads it
     today: every client builds its own helicopter from Assets. ]]
function ModelKit.runtimeFolder(): Folder
	return childFolder(ReplicatedStorage, MODELS.RuntimeFolder)
end

-- ── the journal ─────────────────────────────────────────────────────────────

local Journal = {}
Journal.__index = Journal

export type Journal = typeof(setmetatable(
	{} :: {
		_entries: { any },
		_seen: { [Instance]: { [string]: boolean } },
	},
	Journal
))

function Journal.new(): Journal
	return setmetatable({
		_entries = {},
		_seen = {},
	}, Journal) :: any
end

--[[ Sets a property, remembering what it was the FIRST time this instance's
     property was touched, so a light recoloured for standby and again for
     power goes back to the map's colour rather than to standby's. False when
     the instance has no such property, or refused the value. ]]
function Journal:set(instance: Instance, property: string, value: any): boolean
	if typeof(instance) ~= "Instance" or typeof(property) ~= "string" then
		return false
	end
	local seen = self._seen[instance]
	if not seen then
		seen = {}
		self._seen[instance] = seen
	end
	if not seen[property] then
		local read, original = pcall(function()
			return (instance :: any)[property]
		end)
		if not read then
			warnOnce(
				"property:" .. instance.ClassName .. "." .. property,
				string.format(
					"%s has no property %q; the journal left it alone",
					instance.ClassName,
					property
				)
			)
			return false
		end
		seen[property] = true
		table.insert(
			self._entries,
			{ kind = "set", instance = instance, property = property, value = original }
		)
	end
	local written = pcall(function()
		(instance :: any)[property] = value
	end)
	return written
end

--[[ Something Campaign made and put inside the map, destroyed on restore.
     Returns it, so it can be written inline. Anything that is not an
     Instance (a nil from a failed build) is handed back unrecorded, as set
     and tag refuse one: restore indexes what it holds before its pcall. ]]
function Journal:own(instance: Instance): Instance
	if typeof(instance) == "Instance" then
		table.insert(self._entries, { kind = "own", instance = instance })
	end
	return instance
end

--[[ Adds a tag, removed again on restore. A tag the map's author put there
     already is theirs: it is left on, and restore leaves it alone too. ]]
function Journal:tag(instance: Instance, tag: string)
	if typeof(instance) ~= "Instance" or CollectionService:HasTag(instance, tag) then
		return
	end
	CollectionService:AddTag(instance, tag)
	table.insert(self._entries, { kind = "tag", instance = instance, tag = tag })
end

--[[ Everything back as it was, newest first, and the journal empty again. Each
     step is guarded on its own: one instance destroyed underneath the journal
     must not leave the rest of the map changed. ]]
function Journal:restore()
	local entries = self._entries
	self._entries = {}
	self._seen = {}
	for index = #entries, 1, -1 do
		local entry = entries[index]
		local instance = entry.instance
		if entry.kind == "set" then
			pcall(function()
				(instance :: any)[entry.property] = entry.value
			end)
		elseif entry.kind == "tag" then
			pcall(CollectionService.RemoveTag, CollectionService, instance, entry.tag)
		elseif entry.kind == "own" then
			pcall(instance.Destroy, instance)
		end
	end
end

ModelKit.Journal = Journal

return ModelKit
