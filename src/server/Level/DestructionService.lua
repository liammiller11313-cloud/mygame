--!strict
--[[
	DestructionService — windows that shatter, crates that splinter, and the
	blast that throws the furniture across the room.

	DestructionConfig's header is the design and this file does not repeat it:
	what breaks (glass panes on every map, designer destructibles, and — through
	BarricadeService — barricades), what never does, and what a break looks
	like. This is the plumbing under that, and the decisions the plumbing had to
	make for itself.

	Everything that breaks the world comes through here, and every caller finds
	this service by registry name at call time behind a guard, so a missing
	DestructionService costs the broken glass and never the shot:

	    hit      BallisticsService (pellets), ProjectileService (contact rounds),
	             MeleeService (the wall a swing meets), the Charger and the Tank
	    watch    AlarmService: a part it wants to hear about when a bullet or a
	             blow somebody aimed meets it, whether or not it can break
	    blast    DamageService:applyExplosion — every explosion in the game
	    restore  RoundService.startRound, right after maps:ensure

	── IT HIDES, IT DOES NOT DESTROY ────────────────────────────────────────────
	Same lesson BarricadeService paid for: MapService:ensure is a no-op when the
	team replays the map it is on, so a destroyed window would still be gone next
	round — and the join handshake counts the map's parts, so a destroyed one
	leaves a late joiner waiting on a part that is never coming. A broken part is
	made invisible, intangible and unqueryable where it stands, with everything it
	looked like written down first — its own properties and every decal, light,
	gui, emitter and prompt hanging off it — and restoreAll puts all of it back.

	── A WALL COSTS ONE TABLE READ ──────────────────────────────────────────────
	`hit` sits inside BallisticsService's pellet loop: eighty-odd shots a second,
	ten pellets to a shotgun shell, and nearly every one of them lands on
	something that can never break. So "can this break?" is worked out once per
	part and remembered in a weak-keyed table, exactly as PaintService remembers
	whether a part may take paint, and a wall answers `false` from that table
	before anything else is asked. The breakable path allocates — a breaking pane
	builds an event — and the unbreakable one never does.

	── PROTECTED BY NAME, AND WHY NOT ONLY BY INSTANCE ──────────────────────────
	Tags alone do not protect a puzzle. PuzzleService strips a generator's tag
	once it is running, tags the exit door only after the puzzle is solved,
	never tags the gate or the room at all, and REBUILDS the loot weapon from a
	stashed copy in every round after it was picked up — a set of instances
	resolved once would hold the copy that no longer exists. So the walk up a
	part's ancestry asks each ancestor's NAME as well as its tags: against
	everything PuzzleConfig names for this map, the protected folders and the
	item folders, folded the way every map name in this game is folded
	(MapConfig.folderMatches). Both halves are memoised — per name STRING, since
	a map has thousands of parts called "Part" and only a few hundred distinct
	names, and per ANCESTOR, since a building's windows share one walk to the
	root.

	Wrong in that direction costs a window that does not break. Wrong in the
	other costs a keypad, a beacon or the loot room's wall, which is a round
	nobody can finish.

	── WOOD IS ASKED ABOUT TWICE ────────────────────────────────────────────────
	With BarricadeConfig.ArmByMaterial on, BarricadeService arms wood by
	MATERIAL on a map with no Barricades folder, so a wooden crate a designer
	tagged as a destructible would also be a barricade — and a barricade is
	something bullets deliberately cannot hurt. The tag is the more deliberate
	of the two statements, so that scan asks `isBreakable` and leaves alone
	what this service owns. Before that it asks `isProtectedByName`, and leaves
	alone everything the names above keep whole: a horde that could claw
	through the Backrooms' boards would open the loot room before a fuse was
	thrown. With ArmByMaterial off, as the game ships, only a map's Barricades
	folder arms anything and neither question is asked. Anything in that
	folder is the barricade's, whatever this service would have said about it,
	and this service skips it.

	── THE RESET IS ON THE ROUND, NOT ON THE ROUND-STATE ATTRIBUTE ─────────────
	RoundService calls restoreAll right after maps:ensure, before a survivor is
	placed. FL_RoundState Starting fires AFTER survivors spawn, which is fine for
	wood that only ever stops the horde and wrong for a crate that turns solid
	again: a survivor placed where its pieces were would be inside it. The same
	call forgets every answer worked out last round, because those answers lean
	on things a round changes — tags that come and go, barricades that re-arm, a
	loot weapon that is a new instance.

	── THE PIECES ARE NOT HERE ──────────────────────────────────────────────────
	One reliable WorldBroken event per break, and one per blast however much it
	broke; the clients throw their own pooled fragments from it (DebrisController).
	Nothing this file makes ever flies. The loose props a blast throws are the
	map's OWN parts, owned by the server for their flight so every client sees
	the same arc, flown through bodies rather than into them, and put back
	where they started at the next round. Where each one stood rides along in
	the blast's event, so the marks on it come down with it.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BarricadeConfig = require(Shared.Config.BarricadeConfig)
local DestructionConfig = require(Shared.Config.DestructionConfig)
local MapConfig = require(Shared.Config.MapConfig)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local BA = Attributes.Barricade
local DA = Attributes.Destruction

local GLASS = DestructionConfig.Glass
local DESTRUCTIBLE = DestructionConfig.Destructible
local BLAST = DestructionConfig.Blast
local PROPS = DestructionConfig.Props
local NETWORK = DestructionConfig.Network
local SOUND = DestructionConfig.Sound
local POWER = DestructionConfig.Power

-- Indexed by a cause name the CALLER passes, so typed loosely on purpose.
local DAMAGE_SCALE: { [string]: number } = DestructionConfig.DamageScale :: any
local POWER_BY_CAUSE: { [string]: number } = DestructionConfig.Power :: any

local DestructionService = {}

--[[ One part of the map that can break, as far as this file is concerned.
     A glass pane is the shared PANE verdict; every part of one designer
     destructible shares its unit's. ]]
type Unit = {
	root: Instance, -- the tagged part/model/folder; its health attributes live here
	parts: { BasePart }, -- every BasePart in it, largest first
	health: number,
	maxHealth: number,
	broken: boolean,
	-- What it sounds like breaking: its largest VISIBLE part's debris kind.
	kind: string,
	verdict: Verdict?,
}

type Verdict = {
	pane: boolean,
	unit: Unit?,
}

-- One property of one thing hanging off a broken part, and what it was.
type Look = {
	instance: Instance,
	property: string,
	value: any,
}

--[[ What a part looked like before it broke. CFrame and Anchored are only
     put back when this file anchored the part itself (a loose part of a
     destructible would otherwise fall through the floor while it is hidden). ]]
type Snapshot = {
	part: BasePart,
	transparency: number,
	canCollide: boolean,
	canQuery: boolean,
	canTouch: boolean,
	castShadow: boolean,
	collisionGroup: string,
	anchored: boolean,
	cframe: CFrame,
	looks: { Look },
}

--[[ Where a thrown prop's assembly started the round, and the collision group
     each of its parts had before it first flew. See shove. ]]
type Home = {
	cframe: CFrame,
	anchored: boolean,
	groups: { [BasePart]: string },
}

-- The box a thrown assembly filled a moment before it was thrown. See boxOf.
type Moved = {
	cframe: CFrame,
	size: Vector3,
}

-- One row of a WorldBroken event. See Remotes' manifest for the contract.
type Entry = {
	part: BasePart,
	position: Vector3,
	direction: Vector3,
	kind: string,
	power: number,
	seed: number,
	transparency: number,
}

-- Something in a blast's reach worth doing anything to.
type Candidate = {
	part: BasePart,
	closest: Vector3,
	distance: number,
	verdict: Verdict?,
	barricade: boolean,
	prop: BasePart?,
}

local PANE: Verdict = table.freeze({ pane = true })

local SHATTERED_GROUP = "Shattered"

--[[ What a thrown prop flies as: the world and nothing else, the same group
     corpses and gibs use and for the same reason (the server bootstrap's
     COLLISION_RULES). A chair launched at seventy studs a second by a server
     that owns it gives a survivor it meets the whole of that contact, and
     the Metallic's pound goes off right beside the team. See shove. ]]
local THROWN_GROUP = "Debris"

--[[ The most one blast may break: its own cap, and never more than one
     WorldBroken event has rows for. Every break needs a row of its own — a
     client only takes the holes and the blood off a part it was told about
     (DebrisController) — so a blast must never break what it cannot report.
     See emit. ]]
local MAX_BREAKS = math.min(BLAST.MaxBreaksPerBlast, NETWORK.MaxEntriesPerEvent)

-- GoreService's seed range, for the same reason: any positive 31-bit integer.
local SEED_MAX = 2 ^ 31 - 1

local EPSILON = 1e-3

--[[ At or past this, a part of a destructible is a collision box or a hidden
     root rather than something anybody can see. It is still hidden and put
     back with the rest, but it throws no pieces and adds no health — a crate
     with an invisible bounding box around it is one crate, not two. ]]
local INVISIBLE = 0.98

--[[ How far above the engine's FallenPartsDestroyHeight a thrown prop is
     caught and put back. The engine DELETES a part that falls past that
     height, and a map part that no longer exists is one the join handshake
     waits for and restoreAll can never return. Forty studs is a couple of
     frames of free fall at any speed a blast can produce. ]]
local VOID_MARGIN = 40

--[[ The second origin a blast's sightline is tried from. A pipe bomb lies on
     the floor and an airstrike lands on the street, and a ray from a point ON
     the ground to a crate twenty studs away skims every kerb and floor seam on
     the way. DamageService gives its bodies the same second chance from a
     head-height offset. ]]
local SIGHT_LIFT = Vector3.new(0, 2.5, 0)

--[[ The children of a broken part that would otherwise go on drawing, lighting
     or prompting in mid-air, switched off by `Enabled`. Decals and textures are
     hidden by Transparency instead and are handled on their own. ]]
local SWITCHED_OFF = table.freeze({
	"SurfaceGui",
	"BillboardGui",
	"Light",
	"ParticleEmitter",
	"Beam",
	"Trail",
	"Fire",
	"Smoke",
	"Sparkles",
	"ProximityPrompt",
})

local PROTECTED_TAG: { [string]: boolean } = {}
for _, tag in DestructionConfig.ProtectedTags do
	PROTECTED_TAG[tag] = true
end
table.freeze(PROTECTED_TAG)

-- The one protected tag every armed barricade carries. See barricadeProtected.
local BARRICADE_TAG = BarricadeConfig.Tag

local serviceTrove = Trove.new()
local random = Random.new()

--[[ The O(1) answer: a Verdict, or false for "never". Weak-keyed so a part
     destroyed mid-round — a gibbed limb a Tank's probe touched, a pooled
     effect — drops out on its own. Cleared every round; see the header. ]]
local decided = (setmetatable({}, { __mode = "k" }) :: any) :: { [Instance]: Verdict | false }

-- Per ancestor: protected, and the outermost destructible unit it belongs to.
local nodeProtected = (setmetatable({}, { __mode = "k" }) :: any) :: { [Instance]: boolean }
local nodeUnit = (setmetatable({}, { __mode = "k" }) :: any) :: { [Instance]: Instance | false }

-- Unit root -> its Unit, or false when it may not break at all.
local units: { [Instance]: Unit | false } = {}

-- Per name string. Folding is the slow half of protection; see the header.
local nameMemo: { [string]: boolean } = {}
local folderMemo: { [string]: boolean } = {}
local protectedNames: { string }? = nil

-- Who wants to hear of a hit on a part, and nothing else: see watch.
local watched = (setmetatable({}, { __mode = "k" }) :: any) :: { [BasePart]: () -> () }

-- Everything currently hidden, by part, and every thrown prop's start.
local broken: { [BasePart]: Snapshot } = {}
local homes: { [BasePart]: Home } = {}

-- Props the server is flying, and when each is handed back to the engine.
local flights: { [BasePart]: number } = {}
local flightConnection: RBXScriptConnection? = nil

local lastSoundAt = (setmetatable({}, { __mode = "k" }) :: any) :: { [Instance]: number }
local warned: { [string]: boolean } = {}

local knownRoot: Instance? = nil
local knownMapId = ""

-- Whether the "Shattered" collision group could be assigned. Nil until a pane
-- first breaks; see joinShattered.
local shatteredReady: boolean? = nil

--[[ One OverlapParams for every blast and one RaycastParams for every blast
     sightline, both filtered to the live map and re-pointed only when the map
     changes. FilterDescendantsInstances copies its array on assignment, so
     setting it per blast would be an allocation per blast for nothing. ]]
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include

local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Include
sightParams.IgnoreWater = true
-- A part nothing can walk into does not stop a blast either: trigger boxes,
-- leaves and decoration are not cover.
sightParams.RespectCanCollide = true

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[DestructionService] " .. message)
end

local function isFiniteNumber(value: any): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- A direction, or `fallback` for anything that is not one. A zero-length Unit
-- is NaN, and a NaN direction reaches every client as pieces flying nowhere.
local function unitOr(vector: any, fallback: Vector3): Vector3
	if typeof(vector) ~= "Vector3" then
		return fallback
	end
	local magnitude = vector.Magnitude
	if magnitude < EPSILON or magnitude ~= magnitude then
		return fallback
	end
	return vector / magnitude
end

local function stopFlights()
	if flightConnection then
		flightConnection:Disconnect()
		flightConnection = nil
	end
	table.clear(flights)
end

--[[ Everything this file worked out during a round. Nothing is put back
     here: restoreAll does that first, and a map change has destroyed the
     parts these tables describe. ]]
local function forgetRound()
	table.clear(decided)
	table.clear(nodeProtected)
	table.clear(nodeUnit)
	table.clear(units)
	table.clear(broken)
	table.clear(homes)
	table.clear(lastSoundAt)
	stopFlights()
end

-- And the per-map half: the names depend on which map's puzzle is live.
local function forgetMap()
	forgetRound()
	table.clear(nameMemo)
	protectedNames = nil
	knownRoot = nil
	knownMapId = ""
end

--[[ The live map's root, and the one place a change of map is noticed even if
     mapChanged has not been heard yet: a root that is not the one these tables
     were built against means every answer in them is about a destroyed clone. ]]
local function liveRoot(): Instance?
	local maps: any = Registry.find("MapService")
	local root: Instance? = if maps then maps:getCurrentRoot() else nil
	if root ~= knownRoot then
		forgetMap()
		knownRoot = root
		knownMapId = if root and maps then maps:getCurrentId() else ""
		local filter: { Instance } = if root then { root } else {}
		-- The boards the team nails up stand outside of the map (Level/BoardService), and a blast takes them too.
		local put = Workspace:FindFirstChild("FL_Classic")
		local boards = put and put:FindFirstChild("Boards")
		if boards then
			table.insert(filter, boards)
		end
		overlapParams.FilterDescendantsInstances = filter
		sightParams.FilterDescendantsInstances = filter
	end
	return root
end

--[[
	Every name that puts a subtree out of reach on the live map.

	The protected folders, the item folders (their models are borrowed as spawn
	nodes and as item art), MapConfig.Indestructible, and the map's puzzle:
	the keypad assembly, every clue, every numbered generator, fuse box and
	beacon, the gate's room, both ends of every doorway, and the loot.

	Two names PuzzleConfig carries are deliberately NOT here, because they are
	only ever looked up INSIDE something already on this list: the vault's
	`door` lives in the keypad assembly and the gate's `door` lives in its room.
	Listed on their own they would be "Door" and "Gate" across the whole map —
	every glass door on Clinton made unbreakable to protect one that already is.
]]
local function protectedNameList(): { string }
	local cached = protectedNames
	if cached then
		return cached
	end

	local names: { string } = {}
	for _, name in DestructionConfig.ProtectedFolders do
		table.insert(names, name)
	end
	for _, family in MapConfig.MapItems do
		table.insert(names, family.folderName)
	end
	for _, name in MapConfig.Indestructible do
		table.insert(names, name)
	end

	local puzzle: any = PuzzleConfig.forMap(knownMapId)
	if puzzle then
		local wanted: { any } = { puzzle.keypad }
		for _, clue in puzzle.clues or {} do
			table.insert(wanted, clue.object)
		end
		for _, set in { puzzle.generators, puzzle.fuses, puzzle.beacons } do
			for order = 1, math.max(math.floor(tonumber(set.count) or 0), 0) do
				table.insert(wanted, PuzzleConfig.numberedName(set, order))
			end
		end
		if puzzle.gate then
			table.insert(wanted, puzzle.gate.room)
		end
		for _, doorway in puzzle.doorways or {} do
			table.insert(wanted, doorway.door)
			table.insert(wanted, doorway.target)
		end
		if puzzle.loot then
			if puzzle.loot.weapon then
				table.insert(wanted, puzzle.loot.weapon.object)
			end
			if puzzle.loot.stockpile then
				table.insert(wanted, puzzle.loot.stockpile.object)
				-- Either spelling is the pile (PuzzleConfig aliases), so either is protected.
				for _, alias in puzzle.loot.stockpile.aliases or {} do
					table.insert(wanted, alias)
				end
			end
		end
		for _, name in wanted do
			if typeof(name) == "string" and name ~= "" then
				table.insert(names, name)
			end
		end
	end

	protectedNames = names
	return names
end

local function nameIsProtected(name: string): boolean
	local known = nameMemo[name]
	if known ~= nil then
		return known
	end
	local result = false
	for _, wanted in protectedNameList() do
		if MapConfig.folderMatches(name, wanted) then
			result = true
			break
		end
	end
	nameMemo[name] = result
	return result
end

local function isDestructiblesFolder(node: Instance): boolean
	if not (node:IsA("Folder") or node:IsA("Model")) then
		return false
	end
	local name = node.Name
	local known = folderMemo[name]
	if known == nil then
		known = MapConfig.folderMatches(name, DESTRUCTIBLE.FolderName)
		folderMemo[name] = known
	end
	return known == true
end

--[[ GetTags rather than one HasTag per protected tag: nearly every ancestor in
     a map has no tags at all, and that is one call returning an empty list
     instead of twenty-six asking the same question. ]]
local function hasProtectedTag(node: Instance): boolean
	for _, tag in node:GetTags() do
		if PROTECTED_TAG[tag] then
			return true
		end
	end
	return false
end

-- Whether this node starts a designer destructible: tagged, or sitting
-- directly inside a Destructibles folder.
local function isUnitMarker(node: Instance, parent: Instance?): boolean
	if not DESTRUCTIBLE.Enabled then
		return false
	end
	if not (node:IsA("BasePart") or node:IsA("Model") or node:IsA("Folder")) then
		return false
	end
	if CollectionService:HasTag(node, DESTRUCTIBLE.Tag) then
		return true
	end
	return parent ~= nil and isDestructiblesFolder(parent)
end

--[[
	Whether a node is out of reach, and which designer destructible it is part
	of, from the node up to the live map's root.

	Memoised per node and worked out from the parent's answer, so the first part
	of a building pays for the walk and its other thousand parts pay one table
	read each. Protection is inherited: a tag or a name anywhere above puts the
	whole subtree out of reach. A unit is the OUTERMOST marker — a tagged model
	breaks as a whole, so a tagged part inside it is just one of its parts.

	Only ever called with something already known to be under the live root.
]]
local function classify(node: Instance): (boolean, Instance?)
	local known = nodeProtected[node]
	if known ~= nil then
		local unitRoot = nodeUnit[node]
		return known, if unitRoot then unitRoot else nil
	end

	local parent = node.Parent
	local protected: boolean = false
	local unitRoot: Instance? = nil
	if node ~= knownRoot and parent ~= nil then
		protected, unitRoot = classify(parent)
	end
	if not protected then
		protected = hasProtectedTag(node) or nameIsProtected(node.Name)
	end
	if unitRoot == nil and node ~= knownRoot and isUnitMarker(node, parent) then
		unitRoot = node
	end

	nodeProtected[node] = protected
	nodeUnit[node] = unitRoot or false
	return protected, unitRoot
end

--[[
	Whether a node, or anything above it in the live map, carries a name that
	puts it out of reach: the half of classify that reads names and never tags.

	BarricadeService's material scan (BarricadeConfig.ArmByMaterial on, on a
	map with no Barricades folder) asks this before it arms any wood
	(isProtectedByName, below), so that scan never hands the horde a puzzle's
	gate, the vault door, a beacon or the loot room's walls, and a pipe bomb
	never eats them as barricades. A part a designer puts in a Barricades
	folder is armed whatever its name. Names only, for two reasons. Tags change while a round is
	arming: PuzzleService tags its props when it arms, on the same round-state
	change the barricade scan arms on, and neither can count on going first. A
	name gives the same answer either way. And FL_Barricade, which every armed
	part wears, is itself a protected tag, so a rule that read tags would refuse
	the scan's own wood.

	Not memoised per node the way classify is, because that memo holds the tag
	answers too. The scan only asks about wood that passed every cheaper test,
	and each walk is a handful of name lookups that ARE memoised.
]]
local function protectedByName(node: Instance): boolean
	local current: Instance? = node
	while current do
		if nameIsProtected(current.Name) then
			return true
		end
		if current == knownRoot then
			return false
		end
		current = current.Parent
	end
	return false
end

--[[
	Whether an armed barricade is out of a blast's reach anyway.

	The barricade scan never arms wood this file protects by name
	(protectedByName), but it does arm wood protected only by a TAG, like a
	wooden table somebody tagged as an item pad, and everything a designer put
	in an explicit Barricades folder, a puzzle's boards included. A blast is the
	one thing here that hurts barricades, and every rule that keeps a window or
	a crate in one piece applies to them too.

	Not classify(part): FL_Barricade is a protected tag itself, and every armed
	part wears it, so that would answer "protected" for all of them. Its
	ancestry, its own name and its OTHER tags are what count.
]]
local function barricadeProtected(part: BasePart): boolean
	local parent = part.Parent
	if parent and classify(parent) then
		return true
	end
	if nameIsProtected(part.Name) then
		return true
	end
	for _, tag in part:GetTags() do
		if PROTECTED_TAG[tag] and tag ~= BARRICADE_TAG then
			return true
		end
	end
	return false
end

--[[ A barricade by either test. The attribute outlives the tag — a broken
     barricade keeps it until BarricadeService restores — and the service's own
     answer covers the instant between it arming a part and writing to it. ]]
local function isBarricadePart(part: BasePart): boolean
	if part:GetAttribute(BA.MaxHealth) ~= nil then
		return true
	end
	local barricades: any = Registry.find("BarricadeService")
	return barricades ~= nil
		and typeof(barricades.isBarricade) == "function"
		and barricades:isBarricade(part) == true
end

--[[ BarricadeService's floor test, with glass's own threshold. A skylight, a
     glass floor and a display-case lid are thin VERTICALLY, and none of them
     is a window anybody means to shoot out. The slab test BarricadeService
     runs first is already part of isPane, so it is not repeated here. ]]
local function isFloorLike(part: BasePart): boolean
	local size = part.Size
	local thinnest, axis = size.X, Vector3.xAxis
	if size.Y < thinnest then
		thinnest, axis = size.Y, Vector3.yAxis
	end
	if size.Z < thinnest then
		axis = Vector3.zAxis
	end
	local worldAxis = part.CFrame:VectorToWorldSpace(axis)
	return math.abs(worldAxis.Y) >= GLASS.FloorNormalDot
end

-- Every DestructionConfig.Glass rule, in order of cost.
local function isPane(part: BasePart): boolean
	if not GLASS.Enabled or DestructionConfig.kindFor(part.Material) ~= "Glass" then
		return false
	end
	if not part.Anchored or not part.CanCollide or part.Transparency > GLASS.MaxTransparency then
		return false
	end

	local size = part.Size
	local thin, middle, long = size.X, size.Y, size.Z
	if thin > middle then
		thin, middle = middle, thin
	end
	if middle > long then
		middle, long = long, middle
	end
	if thin > middle then
		thin, middle = middle, thin
	end

	if thin > GLASS.MaxThickness or middle <= 0 or thin / middle > GLASS.SlabRatio then
		return false
	end
	local face = middle * long
	if face < GLASS.MinFaceArea or face > GLASS.MaxFaceArea then
		return false
	end
	return not isFloorLike(part)
end

local function volumeOf(part: BasePart): number
	local size = part.Size
	return size.X * size.Y * size.Z
end

--[[
	A designer destructible, put together the first time anything asks about it.

	ALL of it or none of it: a unit that holds something that must never break
	— a puzzle prop, a barricade, a spawn, a ladder — does not break at all,
	because the alternative is a keypad left hanging in the air where the shop
	around it used to be. That is said out loud, once, because from Studio it
	looks exactly like the tag not working.

	Health is the one the unit was armed with, else the designer's own
	FL_DestructibleHealth, else its visible volume priced by HealthPerStud3.
	The first is what makes a designer's number survive the round that wrote
	over it, since this file forgets its units every round.
]]
local function buildUnit(unitRoot: Instance): Unit?
	local parts: { BasePart } = {}
	if unitRoot:IsA("BasePart") then
		table.insert(parts, unitRoot :: BasePart)
	end
	for _, descendant in unitRoot:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant :: BasePart)
		end
	end
	if #parts == 0 then
		return nil
	end

	local volume = 0
	for _, part in parts do
		local refusal: string? = nil
		if part:IsA("Terrain") or part:IsA("SpawnLocation") or part:IsA("TrussPart") then
			refusal = "a " .. part.ClassName
		elseif isBarricadePart(part) then
			refusal = "a barricade"
		elseif classify(part) then
			refusal = "something that must never break"
		end
		if refusal then
			warnOnce(
				"unit:" .. unitRoot:GetFullName(),
				string.format(
					"%s is marked as a destructible but holds %s (%s), so none of it will break. "
						.. "Move that part out of it, or the tag off it.",
					unitRoot:GetFullName(),
					refusal,
					part:GetFullName()
				)
			)
			return nil
		end
		if part.Transparency < INVISIBLE then
			volume += volumeOf(part)
		end
	end

	table.sort(parts, function(a: BasePart, b: BasePart): boolean
		return volumeOf(a) > volumeOf(b)
	end)

	--[[ The sound of the thing a player was looking at: a wooden crate with a
	     metal hinge is a crate breaking, and an invisible collision box around
	     it is made of whatever the modeller left it as. ]]
	local kind = DestructionConfig.kindFor(parts[1].Material)
	for _, part in parts do
		if part.Transparency < INVISIBLE then
			kind = DestructionConfig.kindFor(part.Material)
			break
		end
	end

	local armed = unitRoot:GetAttribute(DA.MaxHealth)
	local designed = unitRoot:GetAttribute(DA.Health)
	local maxHealth: number
	if isFiniteNumber(armed) and armed > 0 then
		maxHealth = armed
	elseif isFiniteNumber(designed) and designed > 0 then
		maxHealth = designed
	else
		maxHealth = math.clamp(
			math.floor(volume * DESTRUCTIBLE.HealthPerStud3),
			DESTRUCTIBLE.MinHealth,
			DESTRUCTIBLE.MaxHealth
		)
	end
	unitRoot:SetAttribute(DA.MaxHealth, maxHealth)
	unitRoot:SetAttribute(DA.Health, maxHealth)

	local unit: Unit = {
		root = unitRoot,
		parts = parts,
		health = maxHealth,
		maxHealth = maxHealth,
		broken = false,
		kind = kind,
		verdict = nil,
	}
	unit.verdict = { pane = false, unit = unit }
	return unit
end

local function unitFor(unitRoot: Instance): Unit?
	local known = units[unitRoot]
	if known ~= nil then
		return if known then known else nil
	end
	local unit = buildUnit(unitRoot)
	units[unitRoot] = unit or false
	return unit
end

--[[ The full question, asked once per part per round. Cheapest refusals first:
     most parts a blast or a bullet asks about are walls in the live map, and
     a wall is refused by its class, its place or its material long before
     anything walks an ancestry. ]]
local function judge(part: BasePart): Verdict | false
	if not DestructionConfig.Enabled then
		return false
	end
	if part:IsA("Terrain") or part:IsA("SpawnLocation") or part:IsA("TrussPart") then
		return false
	end
	local root = liveRoot()
	if not root or not part:IsDescendantOf(root) then
		return false
	end
	if isBarricadePart(part) then
		return false
	end
	local protected, unitRoot = classify(part)
	if protected then
		return false
	end
	if unitRoot then
		local unit = unitFor(unitRoot)
		return if unit and unit.verdict then unit.verdict else false
	end
	return if isPane(part) then PANE else false
end

local function decide(part: Instance): Verdict | false
	if typeof(part) ~= "Instance" then
		return false
	end
	local known = decided[part]
	if known ~= nil then
		return known
	end
	local verdict: Verdict | false = false
	if part:IsA("BasePart") then
		verdict = judge(part :: BasePart)
	end
	decided[part] = verdict
	return verdict
end

-- The point on a part's box nearest to `point`, or `point` itself inside it.
local function closestPoint(part: BasePart, point: Vector3): Vector3
	local frame = part.CFrame
	local half = part.Size * 0.5
	local offset = frame:PointToObjectSpace(point)
	return frame:PointToWorldSpace(
		Vector3.new(
			math.clamp(offset.X, -half.X, half.X),
			math.clamp(offset.Y, -half.Y, half.Y),
			math.clamp(offset.Z, -half.Z, half.Z)
		)
	)
end

local function switchedOff(instance: Instance): boolean
	for _, className in SWITCHED_OFF do
		if instance:IsA(className) then
			return true
		end
	end
	return false
end

--[[ What a light was before a running Blackout or Power Failure switched it
     (RandomEventDirector:heldLight), or nil when no event holds it. Its
     current Enabled is the event's "off", and writing THAT down as its look
     would have restoreAll put the lamp back dark next round, and every round
     after on that map. ]]
local function heldByEvent(light: Instance): boolean?
	local director: any = Registry.find("RandomEventDirector")
	if not director or typeof(director.heldLight) ~= "function" then
		return nil
	end
	local ok, was = pcall(director.heldLight, director, light)
	return if ok and typeof(was) == "boolean" then was else nil
end

--[[ Writes down and hides everything hanging off a part that would otherwise
     go on being visible after it: a shop sign's SurfaceGui, a lamp's light, a
     poster decal, a prompt somebody could still press. Into attachments and
     folders, never into another BasePart — a part under a part is its own
     thing, and if it is breaking too it is snapshotted on its own. A light a
     blackout is holding off is written down as it was before the blackout
     (heldByEvent); the blackout leaves a broken lamp alone when it ends. ]]
local function collectLooks(node: Instance, looks: { Look })
	for _, child in node:GetChildren() do
		if child:IsA("BasePart") then
			continue
		end
		local anyChild: any = child
		if child:IsA("Decal") then
			table.insert(
				looks,
				{ instance = child, property = "Transparency", value = anyChild.Transparency }
			)
			anyChild.Transparency = 1
		elseif switchedOff(child) then
			local value = anyChild.Enabled
			if child:IsA("Light") then
				local held = heldByEvent(child)
				if held ~= nil then
					value = held
				end
			end
			table.insert(looks, { instance = child, property = "Enabled", value = value })
			anyChild.Enabled = false
		end
		collectLooks(child, looks)
	end
end

--[[ Moves a broken pane into the group that keeps bodies out and lets
     everything else through. The group is registered by the server bootstrap;
     if that failed, assigning it throws, and the answer is to let bodies
     through the hole instead — a window that walks like a doorway is a far
     smaller bug than an invisible one that stops bullets. Probed once, on the
     first pane, rather than at boot: by then the bootstrap has certainly run. ]]
local function joinShattered(part: BasePart): boolean
	if shatteredReady == nil then
		local ok = pcall(function()
			part.CollisionGroup = SHATTERED_GROUP
		end)
		shatteredReady = ok
		if not ok then
			warnOnce(
				"shattered",
				'the "Shattered" collision group could not be assigned, so broken windows '
					.. "let bodies through instead of keeping them out. See COLLISION_GROUPS "
					.. "in the server bootstrap."
			)
		end
		return ok
	end
	if shatteredReady then
		part.CollisionGroup = SHATTERED_GROUP
		return true
	end
	return false
end

--[[
	Hides one part, after writing down everything about it that hiding changes.

	`keepsBodiesOut` is a broken window that still stops survivors and infected
	(DestructionConfig.Glass): it stays CanCollide in a group that only bodies
	collide with, so bullets, sightlines and blasts go through the hole and
	nobody walks into a building interior that was never built. Everything else
	is opened fully.

	A loose part of a destructible is anchored where it stands: hidden and
	non-colliding, it would otherwise fall through the floor and be deleted by
	the engine on the way down.
]]
local function hidePart(part: BasePart, keepsBodiesOut: boolean)
	local looks: { Look } = {}
	collectLooks(part, looks)
	broken[part] = {
		part = part,
		transparency = part.Transparency,
		canCollide = part.CanCollide,
		canQuery = part.CanQuery,
		canTouch = part.CanTouch,
		castShadow = part.CastShadow,
		collisionGroup = part.CollisionGroup,
		anchored = part.Anchored,
		cframe = part.CFrame,
		looks = looks,
	}

	if not part.Anchored then
		part.Anchored = true
	end
	part.Transparency = 1
	part.CastShadow = false
	part.CanTouch = false
	if not (keepsBodiesOut and joinShattered(part)) then
		part.CanCollide = false
		part.CanQuery = false
	end
	part:SetAttribute(DA.Broken, true)
end

local function restorePart(snapshot: Snapshot)
	local part = snapshot.part
	if not part.Parent then
		return
	end
	if part.Anchored ~= snapshot.anchored then
		part.CFrame = snapshot.cframe
		part.Anchored = snapshot.anchored
		part.AssemblyLinearVelocity = Vector3.zero
		part.AssemblyAngularVelocity = Vector3.zero
	end
	-- The group before the collision flag, so a pane is never solid in the
	-- wrong group for a frame.
	part.CollisionGroup = snapshot.collisionGroup
	part.CanCollide = snapshot.canCollide
	part.CanQuery = snapshot.canQuery
	part.CanTouch = snapshot.canTouch
	part.CastShadow = snapshot.castShadow
	part.Transparency = snapshot.transparency
	part:SetAttribute(DA.Broken, nil)

	for _, look in snapshot.looks do
		if look.instance.Parent then
			local anyInstance: any = look.instance
			anyInstance[look.property] = look.value
		end
	end
end

--[[ One row of the event, for a part that has just been hidden.

     `transparency` rides along beyond the {part, position, direction, kind,
     power, seed} contract, and it is there for a reason the contract does not
     show: by the time any client reads this row the part's OWN Transparency has
     already replicated as 1, so a client copying the look of the broken part
     would copy "invisible". This is what it looked like a moment ago. ]]
local function entryFor(part: BasePart, position: Vector3, direction: Vector3, power: number): Entry
	local snapshot = broken[part]
	return {
		part = part,
		position = position,
		direction = direction,
		kind = DestructionConfig.kindFor(part.Material),
		power = power,
		seed = random:NextInteger(1, SEED_MAX),
		transparency = if snapshot then snapshot.transparency else part.Transparency,
	}
end

--[[ One event, in range of where it happened. Reliable: this is rare, and it
     is the whole of what makes a part vanishing read as a break.

     Past Network.MaxEntriesPerEvent rows are dropped, and what may be dropped
     is decided before this is called. A row is not only pieces: it is the one
     thing that tells a client to take the bullet holes, the paint and the
     blood off a part (DebrisController), so a break with no row at all leaves
     them hanging where it was. A blast therefore puts every break's FIRST row
     ahead of any crate's second (see blast), and never breaks more than there
     are rows for (MAX_BREAKS): what goes past the cap is only a crate's extra
     pieces, and the client clears the rest of that crate from the one row it
     gets.

     `moved` is the boxes of the props a blast threw (see boxOf), sent with
     the breaks so their marks come down too. A blast that only threw things
     still sends. ]]
local function emit(entries: { Entry }, position: Vector3, moved: { Moved }?)
	local count = #entries
	local thrown = if moved and #moved > 0 then moved else nil
	if count == 0 and not thrown then
		return
	end
	for index = count, NETWORK.MaxEntriesPerEvent + 1, -1 do
		entries[index] = nil
	end
	Remotes.fireInRange("WorldBroken", position, NETWORK.CullDistance, { breaks = entries, moved = thrown })
end

-- The break's sound, at the break. Never twice from one thing inside
-- Sound.MinInterval, whatever asks.
local function playBreak(key: Instance, kind: string, position: Vector3)
	local now = os.clock()
	local last = lastSoundAt[key]
	if last and now - last < SOUND.MinInterval then
		return
	end
	lastSoundAt[key] = now
	local audio: any = Registry.find("AudioService")
	if audio then
		audio:play("Destruction", kind, position)
	end
end

-- Away from a blast's centre, leaning up. See Blast.UpwardBias.
local function blastHeading(centre: Vector3, closest: Vector3, part: BasePart): Vector3
	local away = closest - centre
	if away.Magnitude < EPSILON then
		away = part.Position - centre
	end
	return unitOr(unitOr(away, Vector3.yAxis) + Vector3.yAxis * BLAST.UpwardBias, Vector3.yAxis)
end

--[[
	Breaks a whole designer destructible. Every part is hidden; only the
	largest visible MaxDebrisParts throw pieces, each from the point on it
	nearest the hit, because a crate made of forty slats would otherwise be
	forty rows in one event and the client's whole fragment budget.

	`radial` is a blast, whose pieces leave each part away from the centre
	rather than along one shot's line.

	`extras`, when a blast passes one, takes every row after the first: the
	first is the one that clears the whole unit's marks on every client, and
	the rest are only more pieces. See emit.
]]
local function breakUnit(
	unit: Unit,
	position: Vector3,
	direction: Vector3,
	power: number,
	entries: { Entry },
	radial: boolean,
	extras: { Entry }?
)
	unit.broken = true
	unit.health = 0
	if unit.root.Parent then
		unit.root:SetAttribute(DA.Health, 0)
	end

	local thrown = 0
	for _, part in unit.parts do
		--[[ Asked again at the moment of hiding: since this unit was put
		     together, a part may have gone, or BarricadeService may have armed
		     it, and a barricade is that service's to hide and to put back. ]]
		if not part.Parent or broken[part] or isBarricadePart(part) then
			continue
		end
		local visible = part.Transparency < INVISIBLE
		hidePart(part, false)
		if visible and thrown < DESTRUCTIBLE.MaxDebrisParts then
			thrown += 1
			local at = closestPoint(part, position)
			local heading = if radial then blastHeading(position, at, part) else direction
			local rows = if extras and thrown > 1 then extras else entries
			table.insert(rows, entryFor(part, at, heading, power))
		end
	end
end

-- Whether a part sits inside something with a Humanoid: a mannequin, an NPC.
-- A blast throwing half of one across the room is a body coming apart, and
-- bodies are GoreService's business.
local function insideCharacter(part: BasePart, root: Instance): boolean
	local node: Instance? = part.Parent
	while node and node ~= root do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
			return true
		end
		node = node.Parent
	end
	return false
end

--[[ The assembly a blast would throw if it threw this part, or nil. Every
     Props rule: loose, light enough, nobody's body, nobody's seat, not out of
     reach, not already hidden. ]]
local function propRootOf(part: BasePart, root: Instance): BasePart?
	if not PROPS.Enabled or part.Anchored then
		return nil
	end
	if part:IsA("Seat") or part:IsA("VehicleSeat") then
		return nil
	end
	local assembly = part.AssemblyRootPart
	if not assembly or assembly.Anchored or assembly:IsA("Seat") or assembly:IsA("VehicleSeat") then
		return nil
	end
	if assembly.AssemblyMass > PROPS.MaxMass then
		return nil
	end
	if broken[part] or broken[assembly] then
		return nil
	end
	if assembly ~= part and not assembly:IsDescendantOf(root) then
		return nil
	end
	if insideCharacter(part, root) or (assembly ~= part and insideCharacter(assembly, root)) then
		return nil
	end
	if classify(part) or (assembly ~= part and classify(assembly)) then
		return nil
	end
	return assembly
end

-- Every part that flies with an assembly's root: the ones welded or jointed to it.
local function assemblyOf(root: BasePart): { BasePart }
	local parts = { root }
	for _, member in root:GetConnectedParts(true) do
		if member ~= root then
			table.insert(parts, member)
		end
	end
	return parts
end

--[[ The box an assembly fills, in its root's frame: every part's own box
     measured along the root's axes. A thrown prop's bullet holes, paint and
     blood are discs fixed in world space, and the gibs and pieces resting on
     it are anchored where they settled, so every client takes them down from
     this box (DebrisController) as it does from a broken part's — or they
     would hang in the air where the prop stood. ]]
local function boxOf(root: BasePart, parts: { BasePart }): Moved
	local frame = root.CFrame
	local low = Vector3.one * math.huge
	local high = -low
	for _, part in parts do
		local relative = frame:ToObjectSpace(part.CFrame)
		local half = part.Size * 0.5
		local x, y, z = relative.XVector, relative.YVector, relative.ZVector
		local reach = Vector3.new(
			math.abs(x.X) * half.X + math.abs(y.X) * half.Y + math.abs(z.X) * half.Z,
			math.abs(x.Y) * half.X + math.abs(y.Y) * half.Y + math.abs(z.Y) * half.Z,
			math.abs(x.Z) * half.X + math.abs(y.Z) * half.Y + math.abs(z.Z) * half.Z
		)
		low = low:Min(relative.Position - reach)
		high = high:Max(relative.Position + reach)
	end
	return { cframe = frame * CFrame.new((low + high) * 0.5), size = high - low }
end

-- A thrown prop's parts back in the groups they had before it first flew.
local function regroup(home: Home)
	for part, group in home.groups do
		if part.Parent then
			part.CollisionGroup = group
		end
	end
end

--[[ While anything thrown is still in the air: catch what is about to fall out
     of the world, and hand each one back to the engine when its time is up.
     Connected only while there is something to watch. ]]
local function stepFlights()
	local now = os.clock()
	local floor = Workspace.FallenPartsDestroyHeight + VOID_MARGIN
	for root, returnAt in flights do
		if not root.Parent or not knownRoot or not root:IsDescendantOf(knownRoot) then
			flights[root] = nil
			continue
		end

		local due = now >= returnAt
		if root.Position.Y < floor then
			local home = homes[root]
			if home then
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				root.CFrame = home.cframe
			end
			due = true
		end

		if due then
			flights[root] = nil
			-- Landed: furniture again, solid to bodies and cover to bullets.
			local home = homes[root]
			if home then
				regroup(home)
			end
			if not root.Anchored then
				pcall(function()
					root:SetNetworkOwnershipAuto()
				end)
			end
		end
	end
	if next(flights) == nil then
		stopFlights()
	end
end

local function trackFlight(root: BasePart)
	flights[root] = os.clock() + PROPS.OwnershipSeconds
	if not flightConnection then
		flightConnection = RunService.Heartbeat:Connect(stepFlights)
	end
end

--[[
	Throws one loose assembly away from a blast.

	Its starting place is written down the FIRST time it is thrown in a round,
	not every time: a chair blown across a room and then blown back should go
	home to where the round found it, not to wherever the second bomb did.

	Server-owned for its flight. Left to the default it belongs to whoever is
	nearest, every other client sees that machine's guess at the arc, and the
	velocity set here argues with a simulation it does not own.

	And it flies in THROWN_GROUP, which meets the world and no body, until
	stepFlights hands it back: server-owned at that speed, anything it hit on
	the way would be flung, survivors first. Each part's own group is written
	down the first time, like its place, and put back when it lands.

	Where it stood goes into `moved`; see boxOf.
]]
local function shove(root: BasePart, from: Vector3, falloff: number, moved: { Moved })
	local parts = assemblyOf(root)
	local home = homes[root]
	if not home then
		home = { cframe = root.CFrame, anchored = root.Anchored, groups = {} }
		homes[root] = home
	end
	table.insert(moved, boxOf(root, parts))
	for _, part in parts do
		if home.groups[part] == nil then
			home.groups[part] = part.CollisionGroup
		end
		part.CollisionGroup = THROWN_GROUP
	end

	local canOwn = root:CanSetNetworkOwnership()
	if canOwn then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end

	local away = unitOr(root.Position - from, Vector3.yAxis)
	local heading = unitOr(away + Vector3.yAxis * PROPS.UpwardBias, Vector3.yAxis)
	root.AssemblyLinearVelocity += heading * (PROPS.Speed * falloff)

	local axis = unitOr(
		Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)),
		Vector3.xAxis
	)
	root.AssemblyAngularVelocity += axis * (random:NextNumber(0, PROPS.Spin) * falloff)

	trackFlight(root)
end

--[[ One sightline from a blast to a part. Clear when it reaches the part, or
     when the first thing in the way is loose (props shield nothing, any more
     than bodies do) or another part of the same destructible.

     Loose by its ASSEMBLY, as propRootOf judges it, not by its own Anchored:
     a part welded or jointed to an anchored one reads Anchored = false and
     cannot move an inch. Crossroads is built that way (see the header of
     MapConfig.Indestructible), and so is many a free-model building, and
     their walls have to shield like any other.

     Cast to the part's centre and no further. A part that does not collide is
     never hit by this ray at all, and one that went on past it would be
     "shielded" by the wall standing behind it. ]]
local function inSight(from: Vector3, part: BasePart, unit: Unit?): boolean
	local delta = part.Position - from
	if delta.Magnitude < EPSILON then
		return true
	end
	local result = Workspace:Raycast(from, delta, sightParams)
	if not result then
		return true
	end
	local struck = result.Instance
	local assembly = struck.AssemblyRootPart
	if struck == part or not (assembly and assembly.Anchored) then
		return true
	end
	if unit then
		local verdict = decided[struck]
		return verdict ~= nil and verdict ~= false and verdict.unit == unit
	end
	return false
end

local function exposed(from: Vector3, part: BasePart, unit: Unit?): boolean
	return inSight(from, part, unit) or inSight(from + SIGHT_LIFT, part, unit)
end

local function nearestFirst(a: Candidate, b: Candidate): boolean
	return a.distance < b.distance
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[
	One hit on one part of the world.

	`cause` is a DestructionConfig.DamageScale key — Bullet, Melee, Blast or
	Crush — and scales the damage before it lands. Returns whether THIS call
	broke something, and whether what broke was a glass pane: the one break a
	round can carry on through (BallisticsService), and the one that may still
	keep bodies out (the Charger asks the part itself).

	The first two lines are the whole cost for a wall. See the header.
]]
function DestructionService:hit(
	part: BasePart,
	position: Vector3,
	direction: Vector3,
	damage: number,
	cause: string
): (boolean, boolean)
	local listener = watched[part]
	if listener and (cause == "Bullet" or cause == "Melee") then
		listener()
	end
	local verdict = decided[part]
	if verdict == false then
		return false, false
	end
	if verdict == nil then
		verdict = decide(part)
	end
	if not verdict or broken[part] then
		return false, false
	end
	if not isFiniteNumber(damage) or damage <= 0 then
		return false, false
	end
	local scaled = damage * (DAMAGE_SCALE[cause] or 1)
	if scaled <= 0 then
		return false, false
	end

	local at = if typeof(position) == "Vector3" then position else part.Position
	local heading = unitOr(direction, Vector3.yAxis)
	local power = POWER_BY_CAUSE[cause] or POWER.Bullet

	if verdict.pane then
		--[[ Asked again rather than trusted from the cache: a glass part in an
		     explicit Barricades folder is a barricade from the moment the round
		     arms, and that can be after this pane was first asked about. ]]
		if isBarricadePart(part) then
			return false, false
		end
		local entries: { Entry } = {}
		hidePart(part, GLASS.KeepsBodiesOut)
		table.insert(entries, entryFor(part, at, heading, power))
		emit(entries, at)
		playBreak(part, DestructionConfig.kindFor(part.Material), at)
		return true, true
	end

	local unit = verdict.unit
	if not unit or unit.broken then
		return false, false
	end
	unit.health = math.max(unit.health - scaled, 0)
	if unit.health > 0 then
		if unit.root.Parent then
			unit.root:SetAttribute(DA.Health, unit.health)
		end
		return false, false
	end

	local entries: { Entry } = {}
	breakUnit(unit, at, heading, power, entries, false)
	emit(entries, at)
	playBreak(unit.root, unit.kind, at)
	return true, false
end

--[[
	The world's half of an explosion: every window in reach blown out, every
	destructible damaged, every barricade hit, every loose prop thrown — nearest
	first, with at most MAX_BREAKS breaks and Props.MaxPerBlast throws, and ONE
	WorldBroken event for all of it.

	Called by DamageService AFTER its bodies, so a window still shields what is
	behind it from this blast's own damage before this blast breaks it. And,
	when Blast.RequireSight is on, a wall shields the props and destructibles
	behind it from this half too; see that key for why, and for why windows and
	barricades are not asked.
]]
function DestructionService:blast(position: Vector3, radius: number, damage: number)
	if not DestructionConfig.Enabled or not BLAST.Enabled then
		return
	end
	if typeof(position) ~= "Vector3" or not isFiniteNumber(radius) or radius <= 0 then
		return
	end
	local strength = if isFiniteNumber(damage) and damage > 0 then damage else 0
	local root = liveRoot()
	if not root then
		return
	end
	local reach = radius * BLAST.ReachScale
	if not isFiniteNumber(reach) or reach <= 0 then
		return
	end

	local barricades: any = Registry.find("BarricadeService")
	local hitsWood = barricades ~= nil
		and typeof(barricades.isBarricade) == "function"
		and typeof(barricades.damage) == "function"
		and BLAST.BarricadeScale > 0
		and strength > 0

	-- ── what is in reach ─────────────────────────────────────────────────────
	local candidates: { Candidate } = {}
	for _, part in Workspace:GetPartBoundsInRadius(position, reach, overlapParams) do
		if broken[part] then
			continue
		end
		--[[ A protected barricade falls through to decide(), which refuses
		     every barricade, and so is left alone. ]]
		local barricade = hitsWood and barricades:isBarricade(part) == true and not barricadeProtected(part)
		local verdict: Verdict? = nil
		if not barricade then
			local decision = decide(part)
			if decision then
				verdict = decision
			end
		end
		local prop = propRootOf(part, root)
		if not barricade and not verdict and not prop then
			continue
		end
		--[[ GetPartBoundsInRadius answers for bounding boxes, so a long wall can
		     come back while its nearest point is outside the reach. ]]
		local closest = closestPoint(part, position)
		local distance = (closest - position).Magnitude
		if distance > reach then
			continue
		end
		table.insert(candidates, {
			part = part,
			closest = closest,
			distance = distance,
			verdict = verdict,
			barricade = barricade,
			prop = prop,
		})
	end
	if #candidates == 0 then
		return
	end
	table.sort(candidates, nearestFirst)

	-- ── nearest first ────────────────────────────────────────────────────────
	local entries: { Entry } = {}
	-- A crate's rows after its first, which go to the back of the event (emit).
	local extras: { Entry } = {}
	local moved: { Moved } = {}
	local cues: { { key: Instance, kind: string, position: Vector3 } } = {}
	local heard: { [string]: boolean } = {}
	local struckUnits: { [Unit]: boolean } = {}
	local thrownRoots: { [BasePart]: boolean } = {}
	local breaks, throws, checks = 0, 0, 0
	local edge = math.clamp(BLAST.EdgeFalloff, 0, 1)

	for _, candidate in candidates do
		local part = candidate.part
		-- Hidden by a nearer candidate in this same blast: another part of a
		-- crate that has already come apart. Nothing left to break or throw.
		if broken[part] then
			continue
		end
		local verdict = candidate.verdict
		local unit = if verdict then verdict.unit else nil

		local wantsBreak = (candidate.barricade or verdict ~= nil)
			and breaks < MAX_BREAKS
			and not (unit and struckUnits[unit])
		local prop = candidate.prop
		local wantsThrow = prop ~= nil and throws < PROPS.MaxPerBlast and not thrownRoots[prop]
		if not wantsBreak and not wantsThrow then
			continue
		end

		--[[ Sight, for what stands IN a room: the props and the destructibles.
		     Windows and barricades are part of the walls and take every blast in
		     reach, and they have to — a rocket goes off ON the brickwork it hit,
		     and a line from there to the window beside it runs along that wall
		     and would call it hidden. Nothing to check either when the blast is
		     touching the thing. ]]
		local isWall = candidate.barricade or (verdict ~= nil and verdict.pane)
		if BLAST.RequireSight and not isWall and candidate.distance > EPSILON then
			if checks >= BLAST.MaxSightChecks then
				continue
			end
			checks += 1
			if not exposed(position, part, unit) then
				continue
			end
		end

		local falloff = 1 - (1 - edge) * math.clamp(candidate.distance / reach, 0, 1)

		if wantsBreak then
			if candidate.barricade then
				--[[ The barricade's own break: its splinters, its sound, and its
				     planks added to THIS event rather than sent in one of their
				     own. Planks fly away from the centre. ]]
				local left =
					barricades:damage(part, strength * falloff * BLAST.BarricadeScale, position, entries)
				if left == 0 then
					breaks += 1
				end
			elseif verdict and verdict.pane then
				if not isBarricadePart(part) then
					hidePart(part, GLASS.KeepsBodiesOut)
					table.insert(
						entries,
						entryFor(
							part,
							candidate.closest,
							blastHeading(position, candidate.closest, part),
							POWER.Blast * falloff
						)
					)
					breaks += 1
					local kind = DestructionConfig.kindFor(part.Material)
					if not heard[kind] then
						heard[kind] = true
						table.insert(cues, { key = part, kind = kind, position = candidate.closest })
					end
				end
			elseif unit and not unit.broken then
				struckUnits[unit] = true
				unit.health = math.max(unit.health - strength * falloff * (DAMAGE_SCALE.Blast or 1), 0)
				if unit.health > 0 then
					if unit.root.Parent then
						unit.root:SetAttribute(DA.Health, unit.health)
					end
				else
					breakUnit(unit, position, Vector3.yAxis, POWER.Blast * falloff, entries, true, extras)
					breaks += 1
					if not heard[unit.kind] then
						heard[unit.kind] = true
						table.insert(
							cues,
							{ key = unit.root, kind = unit.kind, position = candidate.closest }
						)
					end
				end
			end
		end

		-- After the break, so a loose crate that just came apart is not also thrown.
		if wantsThrow and prop and not broken[part] and not broken[prop] then
			thrownRoots[prop] = true
			throws += 1
			shove(prop, position, falloff, moved)
		end

		if breaks >= MAX_BREAKS and throws >= PROPS.MaxPerBlast then
			break
		end
	end

	--[[ Every break's own row first — one each for a pane, a barricade and a
	     crate, and at most MAX_BREAKS of them — then the rest of the crates'
	     pieces in whatever room is left. emit keeps the first
	     Network.MaxEntriesPerEvent, so a crowded blast loses only pieces,
	     never the row that takes a broken thing's marks down. ]]
	table.move(extras, 1, #extras, #entries + 1, entries)
	emit(entries, position, moved)

	--[[ One crash per KIND of thing, nearest first, up to Sound.MaxPerBlast: a
	     row of windows is one window breaking, loudly, and a shop front going
	     with its door is glass and wood rather than glass twelve times. ]]
	for index, cue in cues do
		if index > SOUND.MaxPerBlast then
			break
		end
		playBreak(cue.key, cue.kind, cue.position)
	end
end

--[[
	Everything back the way the round found it: every broken part from its
	snapshot, every destructible's health refilled, every thrown prop home and
	at rest and back in the engine's hands. Then every answer is forgotten,
	because the next round may not agree with them — see the header.

	Called by RoundService.startRound right after maps:ensure, before anybody is
	placed. A part whose Parent is nil is skipped: something else took it, and
	putting properties back on a destroyed instance changes nothing.
]]
function DestructionService:restoreAll()
	local parts, props = 0, 0

	for _, snapshot in broken do
		if snapshot.part.Parent then
			restorePart(snapshot)
			parts += 1
		end
	end

	for _, unit in units do
		if unit and unit.root.Parent then
			unit.root:SetAttribute(DA.Health, unit.maxHealth)
		end
	end

	--[[ Props LAST: a loose part of a destructible that broke after being
	     thrown is put back where it broke, and then its assembly is put back
	     where the round found it. ]]
	stopFlights()
	for root, home in homes do
		-- Before the root's own check: a part torn off the assembly still flew.
		regroup(home)
		if not root.Parent then
			continue
		end
		root.Anchored = home.anchored
		root.CFrame = home.cframe
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		if not root.Anchored then
			pcall(function()
				root:SetNetworkOwnershipAuto()
			end)
		end
		props += 1
	end

	--[[ Said once a round, only when there was something to say: the count is
	     how anybody can tell from the output that a replayed map really did get
	     its windows back. ]]
	if parts + props > 0 then
		print(
			string.format(
				"[DestructionService] put back %d broken part(s) and %d thrown prop(s) in %s",
				parts,
				props,
				if knownMapId ~= "" then knownMapId else "the map"
			)
		)
	end

	forgetRound()
end

--[[ Calls `listener` whenever a bullet or a swing meets `part`: Level/AlarmService's cars. nil ends it.
     Only those two causes. The Charger and the Tank come here as Crush, a blast goes to `blast`, and
     the turret's shots never touch the world at all. ]]
function DestructionService:watch(part: BasePart, listener: (() -> ())?)
	watched[part] = listener
end

-- Hidden by this service right now, until the next round puts it back.
function DestructionService:isBroken(part: Instance): boolean
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then
		return false
	end
	return broken[part :: BasePart] ~= nil
end

--[[ Glass or part of a designer destructible, and still standing — something
     a hit could break. Also what BarricadeService's material scan asks
     (ArmByMaterial on, no Barricades folder), to leave this service's wood
     alone. ]]
function DestructionService:isBreakable(part: Instance): boolean
	local verdict = decide(part)
	if not verdict or broken[part :: BasePart] then
		return false
	end
	local unit = verdict.unit
	return verdict.pane or (unit ~= nil and not unit.broken)
end

--[[ Hides what hangs on a part somebody else hides (BarricadeService's wood), and gives back
     what it takes to show it again. ]]
function DestructionService:hideLooks(part: Instance): { Look }
	local looks: { Look } = {}
	collectLooks(part, looks)
	return looks
end

function DestructionService:showLooks(looks: { Look })
	for _, look in looks do
		if look.instance.Parent then
			local anyInstance: any = look.instance
			anyInstance[look.property] = look.value
		end
	end
end

--[[ Inside something this service protects by NAME, on the live map: the
     protected folders, the item folders, MapConfig.Indestructible and every
     name the map's puzzle lists. See protectedByName. BarricadeService's
     material scan (ArmByMaterial on, no Barricades folder) asks it, so that
     scan never arms the objective; a part in a Barricades folder is armed
     whatever its name. Not
     switched off with DestructionConfig.Enabled: a puzzle's gate has to stay
     shut whether or not windows can break. ]]
function DestructionService:isProtectedByName(part: Instance): boolean
	if typeof(part) ~= "Instance" then
		return false
	end
	local root = liveRoot()
	if not root or not part:IsDescendantOf(root) then
		return false
	end
	return protectedByName(part)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function DestructionService:init() end

function DestructionService:start()
	--[[ A new map is a new world. The clone everything here describes has been
	     destroyed (MapService.unload), so there is nothing to put back — only
	     answers about parts that no longer exist, and they are dropped. ]]
	local maps: any = Registry.find("MapService")
	if maps and maps.mapChanged then
		serviceTrove:add(maps.mapChanged:connect(function()
			forgetMap()
		end))
	end
end

function DestructionService:destroy()
	serviceTrove:destroy()
	self:restoreAll()
	forgetMap()
end

Registry.register("DestructionService", DestructionService)

return DestructionService
