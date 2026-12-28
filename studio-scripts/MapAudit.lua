--!nonstrict
--[[
	MapAudit — paste into the Roblox Studio COMMAND BAR and press Enter.
	Edit mode is fine; you do not have to press Play.

	READ-ONLY. It writes no property, moves nothing, tags nothing and deletes
	nothing. It walks every map model in ServerStorage.Maps (and Workspace.Maps,
	if a map is still sitting there) and prints, per map, what the game's level
	systems will find when that map loads. Every name is matched with the game's
	own forgiving matcher (MapConfig.folderMatches) and every list comes from the
	synced configs, so this cannot disagree with the server about a name.

	Lines that start with "  ok" are fine. Lines printed in yellow are things to
	build or fix, and each one names what the game looks for.

	STALE CODE: in Edit mode the command bar keeps the modules it first
	required until the place is reopened, so after Rojo syncs new code it can
	go on auditing the old. When the BuildStamp in GameConfig's synced source
	is not the one require() returned, the very first line says so, and
	everything after it describes the older build.

	BARRICADES: the count is what a round arms, by BarricadeService's own
	tests: everything solid in the map's Barricades folder, and with no folder
	nothing at all unless BarricadeConfig.ArmByMaterial is on (and nothing
	anywhere with BarricadeConfig.Enabled off). With no folder, the lines under
	the count list what the material rule would arm, by Parent > Name, and
	every model whose wood it leaves out, whether ArmByMaterial is on or not
	(with BarricadeConfig.Enabled on).
	That rule never arms wood inside anything DestructionService keeps whole
	by name (the objective, the protected folders, the item folders; its
	protectedNameList, copied here name for name), nor a designer
	destructible.

	CAMPAIGN: each map's Campaign lines come from Campaign's own finders
	(Server.Round.Campaign.ModelKit and Campaign/Cutscene, required read-only),
	so the radio mast, its red lights, its switch, the markers, the pads and
	the light tower and helicopter named here are the ones a round takes. The
	maps sit in ServerStorage, where no ray reaches, so whether a body can
	reach the switch, the floor under a Light Tower Spot and the landing tests
	are the round's to say in the Output when it gets there (docs/CAMPAIGN.md,
	4). The floor under a Light Tower Puzzle Spot is worked out here from the
	boxes of the parts below it, which is close but not exact; the round
	checks it again.

	EVENTS: on a map with no Light in Events/Lights, Blackout and Power
	Failure use the game's own lamp search (EventConfig.Fallback), and the
	count here comes from that search itself (Server.Events.Lamps, required
	read-only; its survey only reads), with the same rules and numbers: the
	radio mast never counts. What a round tags as it arms (map items, ammo
	crates, the puzzle's props) carries no tag in Edit mode, so those are
	found the way the round finds them and left out here too. The round's own
	[RandomEvents] line at prep gives the live count.

	ITEM PADS: how many FL_ItemSpawn pads the team can use near where it starts,
	by the rule the game lays its own pads by (Server.Level.StartPads, required
	read-only: what is asked of it here only adds up), and with too few what part
	the team starts on; then where the pads sit along the route, and any that are
	up on something. Measured along the
	FL_FlowNode chain as the restock measures it, from the spawn the first
	survivor is given. What a pad or a spawn stands on is worked out from the boxes
	of the parts below it, as for a Light Tower Puzzle Spot; the round casts a ray.

	WORKBENCH: how many parts named MapConfig.GunBench.PartName the map has, and
	which way the front of the one a round takes looks. The floor under it, and the
	game's own search on a map with none, are the round's to say: its [GunBench]
	line in the Output.

	To audit one map, set ONLY to its name, e.g. local ONLY = "Clinton".
	CHECK_IMAGES asks Roblox who owns each vote-card image and whether it is an
	Image or a Decal (one web request per map). Set it to false to stay offline.
]]

local ONLY = nil -- nil = every map
local CHECK_IMAGES = true

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local shared = ReplicatedStorage:FindFirstChild("Shared")
local configs = shared and shared:FindFirstChild("Config")
if not configs then
	warn("[MapAudit] ReplicatedStorage.Shared.Config is missing. Start Rojo and connect it in Studio first.")
	return
end

local function config(name: string): any
	local module = configs:FindFirstChild(name)
	if not module then
		warn("[MapAudit] there is no Shared.Config." .. name)
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok then
		warn(string.format("[MapAudit] could not read Shared.Config.%s: %s", name, tostring(result)))
		return nil
	end
	return result
end

--[[ Is this the code that was synced? In Edit mode the command bar keeps the
     first copy of every module it required until the place is reopened, so
     after Rojo syncs new files require() goes on handing back the old code,
     and every line below would describe a build nobody is playing any more.
     GameConfig.BuildStamp is bumped on every push: the stamp require()
     returns and the stamp written in GameConfig's synced Source differ
     exactly when that has happened. Checked before anything else is printed,
     and silent when the Source cannot be read. ]]
local GameConfig = config("GameConfig")
do
	local module = configs:FindFirstChild("GameConfig")
	local readable, source = pcall(function()
		return module.Source
	end)
	local synced = if readable and typeof(source) == "string"
		then string.match(source, 'GameConfig%.BuildStamp%s*=%s*"([^"]*)"')
		else nil
	local running = if GameConfig then GameConfig.BuildStamp else nil
	if synced and typeof(running) == "string" and running ~= synced then
		warn(
			string.format(
				"[MapAudit] !!! STALE CODE !!! Studio is running an older copy of the game's code (build %s) "
					.. "than the synced files (build %s), so every line below describes build %s. Reopen the "
					.. "place, or run MapAudit from the Server command bar of a Play session, to audit build %s.",
				running,
				synced,
				running,
				synced
			)
		)
	end
end

local MapConfig = config("MapConfig")
local PuzzleConfig = config("PuzzleConfig")
local EventConfig = config("EventConfig")
local DestructionConfig = config("DestructionConfig")
local BarricadeConfig = config("BarricadeConfig")
local ClassicConfig = config("ClassicConfig")
local GameModeConfig = config("GameModeConfig")
local CampaignConfig = config("CampaignConfig")
local DirectorConfig = config("DirectorConfig")
if not MapConfig then
	return
end

-- Campaign's own finders (see the top). Neither changes anything when required.
local function campaignModule(name: string): any
	local server = ServerScriptService:FindFirstChild("Server")
	local round = server and server:FindFirstChild("Round")
	local folder = round and round:FindFirstChild("Campaign")
	local module = folder and folder:FindFirstChild(name)
	if not (module and module:IsA("ModuleScript")) then
		warn("[MapAudit] there is no Server.Round.Campaign." .. name .. "; the Campaign lines are skipped")
		return nil
	end
	local loaded, result = pcall(require, module)
	if not loaded then
		warn(string.format("[MapAudit] could not read Server.Round.Campaign.%s: %s", name, tostring(result)))
		return nil
	end
	return result
end

local ModelKit = campaignModule("ModelKit")
local CampaignCutscene = campaignModule("Cutscene")

-- The game's own blackout lamp search (see the top). Nothing runs when it is required.
local function eventsModule(name: string): any
	local server = ServerScriptService:FindFirstChild("Server")
	local folder = server and server:FindFirstChild("Events")
	local module = folder and folder:FindFirstChild(name)
	if not (module and module:IsA("ModuleScript")) then
		warn("[MapAudit] there is no Server.Events." .. name .. "; the blackout lamp counts are skipped")
		return nil
	end
	local loaded, result = pcall(require, module)
	if not loaded then
		warn(string.format("[MapAudit] could not read Server.Events.%s: %s", name, tostring(result)))
		return nil
	end
	return result
end

local Lamps = eventsModule("Lamps")

-- The rule the game lays its own item pads by (see the top). Nothing runs when it is required.
local function levelModule(name: string): any
	local server = ServerScriptService:FindFirstChild("Server")
	local folder = server and server:FindFirstChild("Level")
	local module = folder and folder:FindFirstChild(name)
	if not (module and module:IsA("ModuleScript")) then
		warn("[MapAudit] there is no Server.Level." .. name .. "; the item pad distances are skipped")
		return nil
	end
	local loaded, result = pcall(require, module)
	if not loaded then
		warn(string.format("[MapAudit] could not read Server.Level.%s: %s", name, tostring(result)))
		return nil
	end
	return result
end

local StartPads = levelModule("StartPads")

-- ── output ──────────────────────────────────────────────────────────────────

local problems = 0

local function ok(text: string)
	print("  ok    " .. text)
end

local function todo(text: string)
	problems += 1
	warn("  TODO  " .. text)
end

local function info(text: string)
	print("  ..    " .. text)
end

-- ── the game's own matching rules ───────────────────────────────────────────

local function matches(name: string, wanted: string): boolean
	return MapConfig.folderMatches(name, wanted)
end

-- First Folder or Model anywhere under `root` with this name. How the item,
-- crate, puzzle, barricade and event folders are found.
local function findFolder(root: Instance?, wanted: string): Instance?
	if not root then
		return nil
	end
	for _, descendant in root:GetDescendants() do
		if (descendant:IsA("Folder") or descendant:IsA("Model")) and matches(descendant.Name, wanted) then
			return descendant
		end
	end
	return nil
end

-- PuzzleService.insideFamily: the member of `family` (the objective's props,
-- PuzzleService.propFamily) that `instance` sits inside below `root`, if any.
-- A family name the instance answers to itself is skipped, and only a Model or
-- a Part ancestor counts: a Folder named like a prop is filing, never a prop.
local function insideFamily(instance: Instance, root: Instance?, family: { string }?): Instance?
	if not family then
		return nil
	end
	local ancestor = instance.Parent
	while ancestor and ancestor ~= root do
		if ancestor:IsA("Model") or ancestor:IsA("BasePart") then
			for _, name in family do
				if matches(ancestor.Name, name) and not matches(instance.Name, name) then
					return ancestor
				end
			end
		end
		ancestor = ancestor.Parent
	end
	return nil
end

-- PuzzleService.findNamed, rule for rule. Every match is weighed: never a part
-- inside ANOTHER of the objective's props (`family`); the puzzle folder's own
-- children first; a Model inside another prop only when nothing else answers;
-- then a Model over a Part over anything else, then the first in the tree. So
-- two copies of the same class are decided by tree order, as they always were.
-- Returns the pick and every match, each with the prop it sits inside
-- (`owner`), so a line can say what was passed over and why.
local function weighNamed(
	scope: Instance?,
	root: Instance,
	wanted: string,
	family: { string }?
): (any, { any })
	local all, seen, verdicts = {}, {}, {}
	local function consider(instance: Instance, tier: number)
		local name = instance.Name
		if verdicts[name] == nil then
			verdicts[name] = matches(name, wanted)
		end
		if seen[instance] or not verdicts[name] then
			return
		end
		seen[instance] = true
		local owner = insideFamily(instance, root, family)
		-- A prop lookup takes only what can be a prop, as the game does: never a
		-- Folder, a GUI or a value that happens to have the name.
		local unusable = family ~= nil and not (instance:IsA("Model") or instance:IsA("BasePart"))
		table.insert(all, {
			instance = instance,
			tier = tier,
			nested = if owner then 1 else 0,
			class = if instance:IsA("Model") then 0 elseif instance:IsA("BasePart") then 1 else 2,
			order = #all + 1,
			owner = owner,
			unusable = unusable,
			-- a part (or anything but a Model) inside another prop, or something
			-- that can't be a prop at all: never taken
			barred = unusable or (owner ~= nil and not instance:IsA("Model")),
		})
	end
	if scope then
		for _, child in scope:GetChildren() do
			consider(child, 0)
		end
	end
	for _, descendant in root:GetDescendants() do
		consider(descendant, 1)
	end
	local function beats(a: any, b: any): boolean
		for _, key in { "tier", "nested", "class" } do
			if a[key] ~= b[key] then
				return a[key] < b[key]
			end
		end
		return a.order < b.order
	end
	local best = nil
	for _, entry in all do
		if not entry.barred and (best == nil or beats(entry, best)) then
			best = entry
		end
	end
	return best, all
end

local function findNamed(scope: Instance?, root: Instance, wanted: string, family: { string }?): Instance?
	local best = weighNamed(scope, root, wanted, family)
	return best and best.instance
end

-- PuzzleService.findWithin: inside one assembly and nowhere else.
local function findWithin(scope: Instance, wanted: string): Instance?
	for _, descendant in scope:GetDescendants() do
		if matches(descendant.Name, wanted) then
			return descendant
		end
	end
	return nil
end

local function partsOf(instance: Instance): { BasePart }
	local parts = {}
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

-- ── the geometry rules, copied from the services so this needs no server ────

local GLASS = DestructionConfig and DestructionConfig.Glass

-- The reason a Glass or Ice part will NOT break, or nil if it will.
-- DestructionService.isPane, in the same order.
local function paneProblem(part: BasePart): string?
	if not GLASS then
		return "no DestructionConfig"
	end
	if not part.Anchored or not part.CanCollide then
		return "not Anchored + CanCollide"
	end
	if part.Transparency > GLASS.MaxTransparency then
		return string.format("too clear (Transparency over %.2f)", GLASS.MaxTransparency)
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
		return string.format("too thick (over %.1f studs, or a block rather than a pane)", GLASS.MaxThickness)
	end
	local face = middle * long
	if face < GLASS.MinFaceArea or face > GLASS.MaxFaceArea then
		return string.format("face area outside %.1f-%d studs²", GLASS.MinFaceArea, GLASS.MaxFaceArea)
	end
	local thinnest, axis = size.X, Vector3.xAxis
	if size.Y < thinnest then
		thinnest, axis = size.Y, Vector3.yAxis
	end
	if size.Z < thinnest then
		axis = Vector3.zAxis
	end
	if math.abs(part.CFrame:VectorToWorldSpace(axis).Y) >= GLASS.FloorNormalDot then
		return "lying flat (skylight or floor)"
	end
	return nil
end

-- BarricadeService.qualifies: the wood tests. Who else owns the wood (the
-- objective, a destructible) is BarricadeService.claimedBy, mirrored below.
local function isBarricadeWood(part: BasePart): boolean
	if not BarricadeConfig or not BarricadeConfig.Materials[part.Material] then
		return false
	end
	if not part.Anchored or not part.CanCollide or part.Transparency >= 1 then
		return false
	end
	local size = part.Size
	local volume = size.X * size.Y * size.Z
	if volume < BarricadeConfig.MinVolume or volume > BarricadeConfig.MaxVolume then
		return false
	end
	local thinnest, axis = size.X, Vector3.xAxis
	if size.Y < thinnest then
		thinnest, axis = size.Y, Vector3.yAxis
	end
	if size.Z < thinnest then
		thinnest, axis = size.Z, Vector3.zAxis
	end
	local others = (size.X + size.Y + size.Z - thinnest) * 0.5
	if others > 0 and thinnest / others <= BarricadeConfig.SlabRatio then
		if math.abs(part.CFrame:VectorToWorldSpace(axis).Y) >= BarricadeConfig.FloorNormalDot then
			return false -- a floor plank
		end
	end
	return true
end

-- DestructionService.protectedNameList for one map, name for name: the
-- protected folders, the item folders, MapConfig.Indestructible and what the
-- map's puzzle names. The vault's door and the gate's door are not on it on
-- purpose; they live inside the keypad assembly and the room, which are.
local function protectedNames(id: string): { string }
	local names: { string } = {}
	for _, name in if DestructionConfig then DestructionConfig.ProtectedFolders else {} do
		table.insert(names, name)
	end
	for _, family in MapConfig.MapItems do
		table.insert(names, family.folderName)
	end
	for _, name in MapConfig.Indestructible do
		table.insert(names, name)
	end
	local puzzle: any = PuzzleConfig and PuzzleConfig.forMap(id)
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
	return names
end

-- DestructionService.protectedByName, which BarricadeService's material scan
-- asks (ArmByMaterial on, no Barricades folder): the nearest of `part` and its ancestors, up to and including
-- the map, whose name is on `names`, or nil. `memo` remembers each name's answer.
local function protectedAncestor(
	part: Instance,
	root: Instance,
	names: { string },
	memo: { [string]: boolean }
): Instance?
	local node: Instance? = part
	while node do
		local name = node.Name
		local known = memo[name]
		if known == nil then
			known = false
			for _, wanted in names do
				if matches(name, wanted) then
					known = true
					break
				end
			end
			memo[name] = known
		end
		if known then
			return node
		end
		if node == root then
			return nil
		end
		node = node.Parent
	end
	return nil
end

local PROTECTED_TAG: { [string]: boolean } = {}
for _, tag in if DestructionConfig then DestructionConfig.ProtectedTags else {} do
	PROTECTED_TAG[tag] = true
end

-- A DestructionConfig.ProtectedTags tag on `node` or above it, up to the map.
-- Edit mode only sees the tags placed by hand (TagMap's included).
local function taggedProtected(node: Instance, root: Instance): boolean
	local current: Instance? = node
	while current do
		for _, tag in current:GetTags() do
			if PROTECTED_TAG[tag] then
				return true
			end
		end
		if current == root then
			return false
		end
		current = current.Parent
	end
	return false
end

-- DestructionService.isBreakable, for wood the objective did not claim: part of
-- a designer destructible (the outermost node tagged FL_Destructible or placed
-- directly in a Destructibles folder) that is not itself under a protected tag
-- and holds nothing that must never break. The game refuses a whole unit
-- holding one, so its wood goes back to being a barricade under the material
-- rule. `refused` memoises
-- that per unit.
local function destructibleWood(
	part: BasePart,
	root: Instance,
	names: { string },
	memo: { [string]: boolean },
	refused: { [Instance]: boolean }
): boolean
	local rules = DestructionConfig and DestructionConfig.Destructible
	if not (DestructionConfig and DestructionConfig.Enabled and rules and rules.Enabled) then
		return false
	end
	if taggedProtected(part, root) then
		return false
	end
	local unit: Instance? = nil
	local node: Instance? = part
	while node and node ~= root do
		local parent = node.Parent
		if
			(node:IsA("BasePart") or node:IsA("Model") or node:IsA("Folder"))
			and (
				node:HasTag(rules.Tag)
				or (
					parent ~= nil
					and (parent:IsA("Folder") or parent:IsA("Model"))
					and matches(parent.Name, rules.FolderName)
				)
			)
		then
			unit = node -- and keep climbing: the outermost marker is the unit
		end
		node = parent
	end
	if not unit then
		return false
	end
	if refused[unit] == nil then
		local bad = false
		for _, piece in partsOf(unit) do
			if
				piece:IsA("Terrain")
				or piece:IsA("SpawnLocation")
				or piece:IsA("TrussPart")
				or protectedAncestor(piece, root, names, memo) ~= nil
				or taggedProtected(piece, root)
			then
				bad = true
				break
			end
		end
		refused[unit] = bad
	end
	return not refused[unit]
end

-- ── the maps ────────────────────────────────────────────────────────────────

local function collectMaps(): { Model }
	local found = {}
	local containers = {}
	for _, service in { ServerStorage, Workspace } do
		local container = service:FindFirstChild(MapConfig.StorageFolder)
		if container then
			table.insert(containers, container)
		end
	end
	for _, container in containers do
		for _, child in container:GetChildren() do
			if child:IsA("Model") and (ONLY == nil or child.Name == ONLY) then
				table.insert(found, child)
			end
		end
	end
	return found
end

local LEVEL_TAGS = {
	{
		tag = "FL_FlowNode",
		want = 6,
		why = "the Director cannot tell which way is forward (run studio-scripts/TagMap.lua)",
	},
	{
		tag = "FL_SpawnNode",
		want = 6,
		why = "the horde spawns in rings around the team instead of from your alleys (TagMap.lua)",
	},
	{
		tag = "FL_ItemSpawn",
		want = 1,
		why = "no mid-round restock pads, Wally and sleeper nests have fewer places to go (TagMap.lua)",
	},
	{ tag = "FL_SurvivorSpawn", want = 0, why = "" },
	{ tag = "FL_BossZone", want = 0, why = "" },
	{ tag = "FL_PanicTrigger", want = 0, why = "" },
	{ tag = "FL_LedgeCatch", want = 0, why = "" },
	{ tag = "FL_RescueCloset", want = 0, why = "" },
	{ tag = "FL_Destructible", want = 0, why = "" },
}

local function auditPuzzle(root: Model, id: string)
	local definition = PuzzleConfig and PuzzleConfig.forMap(id)
	if not definition then
		info("no side objective is configured for this map (PuzzleConfig.Puzzles)")
		return
	end
	local kind = PuzzleConfig.kindOf(definition)
	local folder = findFolder(root, PuzzleConfig.FolderName)
	info(
		string.format(
			"side objective %s (%s); %s",
			definition.id,
			kind,
			if folder
				then string.format("puzzle folder %q", folder:GetFullName())
				else "no Puzzle folder, so every prop is searched for across the whole map"
		)
	)

	-- PuzzleService.propFamily: every name the objective takes as a prop (clues,
	-- generators, fuse boxes, beacons). A part inside one of these is a piece of
	-- it and never taken for another; the keypad, room and loot are not in it.
	local family = {}
	for _, clue in definition.clues or {} do
		table.insert(family, clue.object)
	end
	for _, numbered in
		{
			{ definition.generators, PuzzleConfig.generatorName },
			{ definition.fuses, PuzzleConfig.fuseName },
			{ definition.beacons, PuzzleConfig.beaconName },
		}
	do
		local set, nameOf = numbered[1], numbered[2]
		if set then
			for order = 1, set.count do
				table.insert(family, nameOf(set, order))
			end
		end
	end

	-- What else answers to the name, and why the game passed it over. A second
	-- copy that loses to the one taken is listed first, since that is the one
	-- worth a look; then a part of another prop. A piece of the one taken (a
	-- part inside it with its name) is the same prop and is not listed.
	local function passedOver(best: any, all: { any }, wanted: string)
		local copies, pieces = {}, {}
		for _, entry in all do
			local instance = entry.instance
			if entry == best or (best and instance:IsDescendantOf(best.instance)) then
				continue
			end
			if entry.unusable then
				table.insert(
					pieces,
					string.format(
						"%s (a %s, which can't be a prop)",
						instance:GetFullName(),
						instance.ClassName
					)
				)
				continue
			end
			if entry.barred then
				table.insert(
					pieces,
					string.format("%s (a part of %q, another prop)", instance:GetFullName(), entry.owner.Name)
				)
				continue
			end
			local why = "later in the map"
			if entry.owner then
				why = string.format("inside %q, another prop", entry.owner.Name)
			elseif best and entry.tier > best.tier then
				why = if folder and instance:IsDescendantOf(folder)
					then "deeper in the puzzle folder, not directly in it"
					else "outside the puzzle folder"
			elseif best and entry.class > best.class then
				why = string.format("a %s", instance.ClassName)
			end
			table.insert(copies, string.format("%s (a second copy, %s)", instance:GetFullName(), why))
		end
		local reasons = table.move(pieces, 1, #pieces, #copies + 1, copies)
		if #reasons == 0 then
			return
		end
		local shown = table.concat(reasons, "; ", 1, math.min(#reasons, 3))
		info(
			string.format(
				"  %d other(s) named %q passed over: %s%s",
				#reasons,
				wanted,
				shown,
				if #reasons > 3 then string.format("; and %d more", #reasons - 3) else ""
			)
		)
	end

	-- `asProp`: the game takes this one only as a Model or a Part (PuzzleService's
	-- asModel), and calls anything else, such as a Folder of parts, missing.
	-- `props`: `family`, for a clue, generator, fuse box or beacon, which the game
	-- never takes as a part of another of those (PuzzleService.findNamed).
	local function need(wanted: string, label: string, asProp: boolean?, props: { string }?): Instance?
		local best, all = weighNamed(folder, root, wanted, props)
		local found = best and best.instance
		if found and asProp and not (found:IsA("Model") or found:IsA("BasePart")) then
			todo(
				string.format(
					"%s %q is a %s; the game takes only a Model or a Part, so it reports it missing and that "
						.. "part of the objective is off. Group it into a Model named %q",
					label,
					wanted,
					found.ClassName,
					wanted
				)
			)
			passedOver(best, all, wanted)
			return nil
		end
		if found then
			ok(string.format("%s %q -> %s", label, wanted, found:GetFullName()))
			if best.owner then
				info(
					string.format(
						"  it sits inside %q, another prop; the game takes it only because nothing else is called %q",
						best.owner.Name,
						wanted
					)
				)
			end
		elseif #all > 0 then
			todo(
				string.format(
					"%s %q not found anywhere in %s: the %d thing(s) with that name are parts of other props "
						.. "(below), and the game never takes a part of one prop for another. Move it out of that "
						.. "prop, or group it into a Model of its own named %q, or add the real %q",
					label,
					wanted,
					id,
					#all,
					wanted,
					wanted
				)
			)
		else
			todo(string.format("%s %q not found anywhere in %s", label, wanted, id))
		end
		passedOver(best, all, wanted)
		return found
	end

	-- PuzzleService.surfaceOf's rule, exactly: a Model the service prints on (a
	-- clue's document, a fuse box's number, a beacon's column of light) with no
	-- PrimaryPart is drawn on whichever part the tree returns first, and the game
	-- warns, naming that part. A lone Part is wrapped with itself as the
	-- PrimaryPart, and a model with no part in it is never drawn on, so neither
	-- warns. A clue with its own SurfaceGui label is NOT spared: paint() asks
	-- surfaceOf for a surface before it looks for that label, so the game warns
	-- even though the label gets the text. `labelled` (a clue) only changes what
	-- the line says, using paint()'s own test for such a label: the first
	-- SurfaceGui in the model, with a TextLabel in it.
	local function surfaceCheck(found: Instance?, what: string, labelled: boolean)
		if not found or not found:IsA("Model") or found.PrimaryPart then
			return
		end
		local guess = found:FindFirstChildWhichIsA("BasePart", true)
		if not guess then
			return
		end
		local gui = if labelled then found:FindFirstChildWhichIsA("SurfaceGui", true) else nil
		if gui and gui.Name ~= "FL_Clue" and gui:FindFirstChildWhichIsA("TextLabel", true) then
			local holder = if gui.Adornee and gui.Adornee:IsA("BasePart") then gui.Adornee else gui.Parent
			todo(
				string.format(
					"%q has no PrimaryPart. Its own SurfaceGui label still gets the %s, but the game warns that it was drawn on %q. Set its PrimaryPart to %s.",
					found.Name,
					what,
					guess.Name,
					if holder and holder:IsA("BasePart")
						then string.format("%q, the part that label is on", holder.Name)
						else "the part that label is on"
				)
			)
			return
		end
		todo(
			string.format(
				"%q has no PrimaryPart, so its %s goes on %q, whichever part comes first, and the game warns about it. Set its PrimaryPart to the part you want it on.",
				found.Name,
				what,
				guess.Name
			)
		)
	end

	local function partNamedIn(model: Instance?, wanted: string?): number
		if not model or typeof(wanted) ~= "string" then
			return 0
		end
		local count = 0
		for _, part in partsOf(model) do
			if matches(part.Name, wanted) then
				count += 1
			end
		end
		return count
	end

	if kind == PuzzleConfig.Kind.Investigation then
		local keypad = need(definition.keypad, "keypad", true)
		if keypad then
			local door = findWithin(keypad, definition.door)
			if door then
				ok(string.format("vault door %q inside the keypad assembly", definition.door))
			else
				todo(string.format("no %q INSIDE %q; the vault cannot open", definition.door, keypad.Name))
			end
		end
	elseif kind == PuzzleConfig.Kind.Generators then
		for order = 1, definition.generators.count do
			need(PuzzleConfig.generatorName(definition.generators, order), "generator", true, family)
		end
	elseif kind == PuzzleConfig.Kind.Fuses then
		for order = 1, definition.fuses.count do
			local box = need(PuzzleConfig.fuseName(definition.fuses, order), "fuse box", true, family)
			surfaceCheck(box, "painted number", false)
			if box and partNamedIn(box, definition.fuses.indicator) == 0 then
				info(
					string.format(
						"  %q has no %q part; optional, the printed number still turns green",
						box.Name,
						tostring(definition.fuses.indicator)
					)
				)
			end
		end
	elseif kind == PuzzleConfig.Kind.Beacons then
		for order = 1, definition.beacons.count do
			local beacon = need(PuzzleConfig.beaconName(definition.beacons, order), "beacon", true, family)
			surfaceCheck(beacon, "column of light", false)
			if beacon and partNamedIn(beacon, definition.beacons.light) == 0 then
				info(
					string.format(
						"  %q has no %q part; optional, the column and glow still appear",
						beacon.Name,
						tostring(definition.beacons.light)
					)
				)
			end
		end
	end

	if definition.clues then
		for _, clue in definition.clues do
			local found = need(clue.object, string.format("clue %d", clue.order), true, family)
			surfaceCheck(found, "document text", true)
		end
	end

	local room: Instance? = nil
	if definition.gate then
		room = need(definition.gate.room, "loot room", true)
		if room then
			if findWithin(room, definition.gate.door) then
				ok(string.format("gate %q inside %q", definition.gate.door, room.Name))
			else
				todo(
					string.format(
						"no %q INSIDE %q; the objective will complete and open nothing",
						definition.gate.door,
						room.Name
					)
				)
			end
		end
	end

	if definition.doorways then
		for _, spec in definition.doorways do
			local door = if room then findWithin(room, spec.door) else findNamed(nil, root, spec.door)
			local target = if room then findWithin(room, spec.target) else findNamed(nil, root, spec.target)
			if door and target then
				ok(string.format("doorway %q -> %q", spec.door, spec.target))
			else
				todo(
					string.format(
						"doorway %q -> %q is missing %s",
						spec.door,
						spec.target,
						if door then "its target" else "its door"
					)
				)
			end
		end
	end

	if definition.loot then
		if definition.loot.weapon then
			need(definition.loot.weapon.object, "loot weapon on the floor")
		end
		local pile = definition.loot.stockpile
		if pile then
			-- By its name or any alias (the other spelling), as PuzzleService looks for it.
			local names = { pile.object }
			for _, alias in pile.aliases or {} do
				table.insert(names, alias)
			end
			local found: Instance? = nil
			for _, name in names do
				found = findNamed(folder, root, name)
				if found then
					ok(string.format("cash pile %q -> %s", found.Name, found:GetFullName()))
					break
				end
			end
			if not found then
				todo(
					string.format(
						"cash pile %s not found anywhere in %s",
						'"' .. table.concat(names, '" or "') .. '"',
						id
					)
				)
			end
		end
	end
end

--[[ What a round has tagged before any blackout can start, found the way each
     service finds it: MapItemService and AmmoCrateService take every child of
     their folders when the map loads, and PuzzleService, arming at the
     round's prep as a Classic round does, finds by name the keypad, the
     generators, fuse boxes or beacons, the clues and every doorway door that
     is not sealed. None carries its tag in Edit mode, and the lamp search
     leaves anything tagged lit. The loot and a sealed doorway are tagged only
     when the room opens, so a blackout before that takes their lights, and
     they are not here. One instance per name, the one PuzzleService takes,
     never every part sharing a name: "Door" on its own is half the map. ]]
local function taggedAtArm(root: Model, id: string): { [Instance]: boolean }
	local out: { [Instance]: boolean } = {}
	local function take(found: Instance?)
		if found and (found:IsA("Model") or found:IsA("BasePart")) then
			out[found] = true
		end
	end
	local function everyChild(folder: Instance?)
		for _, child in if folder then folder:GetChildren() else {} do
			take(child)
		end
	end
	everyChild(findFolder(root, MapConfig.AmmoCrates.FolderName))
	for _, family in MapConfig.MapItems do
		everyChild(findFolder(root, family.folderName))
	end

	local definition = PuzzleConfig and PuzzleConfig.forMap(id)
	if not definition then
		return out
	end
	local folder = findFolder(root, PuzzleConfig.FolderName)
	local kind = PuzzleConfig.kindOf(definition)
	if kind == PuzzleConfig.Kind.Investigation then
		take(findNamed(folder, root, definition.keypad))
	elseif kind == PuzzleConfig.Kind.Generators then
		for order = 1, definition.generators.count do
			take(findNamed(folder, root, PuzzleConfig.generatorName(definition.generators, order)))
		end
	elseif kind == PuzzleConfig.Kind.Fuses then
		for order = 1, definition.fuses.count do
			take(findNamed(folder, root, PuzzleConfig.fuseName(definition.fuses, order)))
		end
	elseif kind == PuzzleConfig.Kind.Beacons then
		for order = 1, definition.beacons.count do
			take(findNamed(folder, root, PuzzleConfig.beaconName(definition.beacons, order)))
		end
	end
	for _, clue in definition.clues or {} do
		take(findNamed(folder, root, clue.object))
	end
	local room = if definition.gate then findNamed(folder, root, definition.gate.room) else nil
	for _, spec in definition.doorways or {} do
		if not spec.sealed then
			take(if room then findWithin(room, spec.door) else findNamed(nil, root, spec.door))
		end
	end
	return out
end

local function auditEvents(root: Model, lightsInMap: number)
	if not EventConfig then
		return
	end
	local names = EventConfig.MapFolders
	--[[ With the game's own lamp search on (EventConfig.Fallback), a map with
	     no Light in Events/Lights still gets Blackout and Power Failure when
	     the search finds MinLamps lamps. With it off, the old lines. ]]
	local fallback = EventConfig.Fallback
	local searching = typeof(fallback) == "table" and fallback.Enabled == true

	-- What the search makes of this map, after `lead` ("no Events folder" ...).
	local function searchLine(lead: string)
		if table.find(fallback.SkipMaps, root.Name) then
			info(lead .. ", and this map is in EventConfig.Fallback.SkipMaps: no blackouts here")
			return
		end
		if not (Lamps and typeof(Lamps.survey) == "function") then
			todo(
				lead
					.. ": blackouts use the map's own lamps, but the game's lamp search (Server.Events.Lamps) could "
					.. "not be read to count them. Sync the game with Rojo and run this again"
			)
			return
		end
		local counted, lamps = pcall(Lamps.survey, root, taggedAtArm(root, root.Name))
		if not counted then
			todo(lead .. ": the lamp count stopped early: " .. tostring(lamps))
			return
		end
		if #lamps >= fallback.MinLamps then
			info(
				string.format(
					"%s: blackouts use the map's own %d lamps (the game's own search, EventConfig.Fallback; not in Versus)",
					lead,
					#lamps
				)
			)
			return
		end
		local mast = CampaignConfig and findFolder(root, CampaignConfig.Models.FinaleBeacon)
		info(
			string.format(
				"%s and only %d lamp(s)%s: no blackouts here (EventConfig.Fallback.MinLamps is %d)",
				lead,
				#lamps,
				if mast then " besides the radio mast" else "",
				fallback.MinLamps
			)
		)
	end

	local events = findFolder(root, names.Root)
	if not events then
		if searching then
			searchLine(string.format("no %s folder", names.Root))
			info(
				string.format(
					"no %s/%s: the game looks for open ground itself for the Supply Drop and Last Light's flare "
						.. "(not under a roof); optional: 6-8 plain, named Parts in %s/%s",
					names.Root,
					names.SupplyDrops,
					names.Root,
					names.SupplyDrops
				)
			)
		else
			todo(
				string.format(
					"no %q folder: no Blackout, no Power Failure on this map; the game finds its own ground for drops and Last Light",
					names.Root
				)
			)
		end
		info(string.format("  %d Light object(s) in the map; the finale is lit only by these", lightsInMap))
		return
	end

	local function lights(kind: string): (Instance?, number, number)
		local folder = findFolder(events, kind)
		local count, parts = 0, 0
		if folder then
			for _, descendant in folder:GetDescendants() do
				if descendant:IsA("Light") then
					count += 1
				elseif descendant:IsA("BasePart") then
					parts += 1
				end
			end
		end
		return folder, count, parts
	end

	local mains, mainCount, mainParts = lights(names.Lights)
	if not mains and searching then
		searchLine(string.format("no %s/%s", names.Root, names.Lights))
	elseif not mains then
		todo(
			string.format(
				"no %s/%s: Blackout and Power Failure are never offered here",
				names.Root,
				names.Lights
			)
		)
	elseif mainCount == 0 then
		todo(
			string.format(
				"%s/%s holds %d part(s) and no PointLight/SpotLight/SurfaceLight, so its fixtures switch nothing",
				names.Root,
				names.Lights,
				mainParts
			)
		)
		if searching then
			searchLine(string.format("  until it has one, it counts as no %s/%s", names.Root, names.Lights))
		end
	else
		ok(string.format("%s/%s: %d light(s) a blackout can switch off", names.Root, names.Lights, mainCount))
	end
	info(string.format("  %d Light object(s) in the whole map; the finale is lit only by these", lightsInMap))

	local emergency, emergencyCount = lights(names.EmergencyLights)
	if not emergency then
		info(
			string.format(
				"no %s/%s: optional; a power failure then just stays dark",
				names.Root,
				names.EmergencyLights
			)
		)
	elseif emergencyCount == 0 then
		todo(string.format("%s/%s has no Light objects in it", names.Root, names.EmergencyLights))
	else
		ok(
			string.format(
				"%s/%s: %d light(s) that come on 2.2 s after the mains die",
				names.Root,
				names.EmergencyLights,
				emergencyCount
			)
		)
	end

	local drops = findFolder(events, names.SupplyDrops)
	local pads = {}
	if drops then
		for _, descendant in drops:GetDescendants() do
			if descendant:IsA("BasePart") then
				table.insert(pads, descendant)
			end
		end
	end
	if #pads == 0 then
		info(
			string.format(
				"no parts in %s/%s: the game looks for open ground itself for supply drops and Last Light's flare",
				names.Root,
				names.SupplyDrops
			)
		)
		return
	end
	local labels, generic = {}, 0
	for _, pad in pads do
		table.insert(labels, pad.Name)
		if
			pad.Name == "Part"
			or pad.Name == "MeshPart"
			or pad.Name == "Union"
			or pad.Name == "UnionOperation"
		then
			generic += 1
		end
	end
	ok(string.format("%d drop/extraction pad(s): %s", #pads, table.concat(labels, ", ")))
	if generic > 0 then
		todo(
			string.format(
				'%d pad(s) have a default name (Part, MeshPart, Union); the radio cannot name the place and only says how far off the drop is ("Drop is down a fair way out"), so name each for its place',
				generic
			)
		)
	end
	if #pads > 12 then
		todo(
			string.format(
				"%d pads: every BasePart in the folder is a pad, so props built inside it each became one. Keep one plain part per site and put the dressing outside the folder",
				#pads
			)
		)
	end
	if GameModeConfig and GameModeConfig.Extraction and #pads >= 2 then
		local far = 0
		for i = 1, #pads do
			for j = i + 1, #pads do
				far = math.max(far, (pads[i].Position - pads[j].Position).Magnitude)
			end
		end
		info(
			string.format(
				"  widest spread between pads %.0f studs; the flare picks one %d-%d studs from the team",
				far,
				GameModeConfig.Extraction.MinDistance,
				GameModeConfig.Extraction.MaxDistance
			)
		)
	end
end

-- ── Campaign ────────────────────────────────────────────────────────────────

-- Case, spaces and punctuation folded: how the cutscene finds a helicopter's parts.
local function squashName(name: string): string
	return string.lower((string.gsub(name, "[^%w]", "")))
end

--[[ How many lights, markers or pads a Model taken as one of them holds
     itself: another Model of the name, or a part of the name with a number.
     Two or more is a group a round reads as ONE (ModelKit.findAll never
     looks inside what it takes); a light whose lens parts share its name is
     still one light. ]]
local function innerMatches(instance: Instance, base: string): number
	local count = 0
	for _, descendant in instance:GetDescendants() do
		local order = if descendant:IsA("Model") or descendant:IsA("BasePart")
			then ModelKit.numbered(descendant.Name, base)
			else nil
		if order and (descendant:IsA("Model") or order > 0) then
			count += 1
		end
	end
	return count
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

--[[ The light tower and the helicopter, which are the same on every map:
     found as the round finds them (ModelKit.suppliedEntry, and
     Campaign/Cutscene.helicopterIn, which is every client's rule). ]]
local function auditCampaignModels()
	if not (CampaignConfig and ModelKit) then
		return
	end
	local MODELS = CampaignConfig.Models
	print("")
	print(
		"── Campaign models (the same on every map) ─────────────────────────────"
	)

	local entry = if typeof(ModelKit.suppliedEntry) == "function"
		then ModelKit.suppliedEntry(MODELS.LightTower)
		else nil
	if not entry then
		info(
			string.format(
				"light tower: the built-in work-light trailer (no %q in ReplicatedStorage or ServerStorage > Assets > %s)",
				MODELS.LightTower,
				MODELS.Category
			)
		)
	else
		local tower = entry
		if entry:IsA("Folder") then
			for _, child in entry:GetChildren() do
				if child:IsA("Model") or child:IsA("Tool") then
					tower = child
					break
				end
			end
			info(
				string.format(
					"%s is a folder of versions; the round uses the first, %q",
					entry:GetFullName(),
					tower.Name
				)
			)
		end
		if #ModelKit.partsOf(tower) == 0 then
			todo(
				string.format(
					"light tower %s has no parts in it, so the built-in one is used. Put the tower's parts inside it, or delete it",
					tower:GetFullName()
				)
			)
		else
			local _, size = ModelKit.bounds(tower)
			ok(string.format("light tower %s, %.1f studs tall", tower:GetFullName(), size.Y))
			if size.Y < MODELS.TowerMinHeight or size.Y > MODELS.TowerMaxHeight then
				todo(
					string.format(
						"the light tower is not %d to %d studs tall, so the round scales it to %d",
						MODELS.TowerMinHeight,
						MODELS.TowerMaxHeight,
						MODELS.TowerTarget
					)
				)
			end
			local lamps = #ModelKit.childrenPrefixed(tower, MODELS.Lamp)
			if lamps == 0 then
				todo(
					string.format(
						"the light tower has no part named %s, so it gets an invisible lamp. Name its lens parts %s, %s 2 ...",
						MODELS.Lamp,
						MODELS.Lamp,
						MODELS.Lamp
					)
				)
			else
				info(string.format("  %d lamp lens part(s)", lamps))
			end
			for _, piece in { MODELS.Strobe, MODELS.Panel } do
				if not ModelKit.childNamed(tower, piece) then
					info(string.format("  no %s: optional (docs/CAMPAIGN.md, the light tower)", piece))
				end
			end
		end
	end

	if not (CampaignCutscene and typeof(CampaignCutscene.helicopterIn) == "function") then
		return
	end
	local shared, sharedOther = CampaignCutscene.helicopterIn(ReplicatedStorage)
	local stored, storedOther = CampaignCutscene.helicopterIn(ServerStorage)
	for _, other in { sharedOther, storedOther } do
		if other then
			todo(
				string.format(
					"%s is a %s, not a Model, so it is never flown. Select its parts, group them with Cmd+G and name that Model %s",
					other:GetFullName(),
					other.ClassName,
					MODELS.Helicopter
				)
			)
		end
	end
	local helicopter = shared or stored
	if not helicopter then
		info("helicopter: the built-in one")
		return
	end
	if shared and stored then
		info(
			string.format(
				"  %s is never copied across: the one in ReplicatedStorage is flown",
				stored:GetFullName()
			)
		)
	end
	if #ModelKit.partsOf(helicopter) == 0 then
		todo(
			string.format(
				"helicopter %s has no parts in it, so the built-in one flies instead. Put its parts inside it, or delete it",
				helicopter:GetFullName()
			)
		)
		return
	end
	local _, size = helicopter:GetBoundingBox()
	local longest = math.max(size.X, size.Y, size.Z)
	ok(
		string.format(
			"helicopter %s, %.0f studs long%s%s",
			helicopter:GetFullName(),
			longest,
			if shared then "" else " (copied to ReplicatedStorage when a Campaign round starts)",
			if helicopter:GetAttribute("FL_BuiltInFit") == true
				then ", fitted as the built-in (FL_BuiltInFit)"
				else ""
		)
	)
	if longest < MODELS.HelicopterMinLength or longest > MODELS.HelicopterMaxLength then
		todo(
			string.format(
				"the helicopter's longest side is not %d to %d studs, so the escape scales it to %d",
				MODELS.HelicopterMinLength,
				MODELS.HelicopterMaxLength,
				MODELS.HelicopterTarget
			)
		)
	end
	local missing = {}
	for _, piece in { "Base", "Main Rotor", "Tail Rotor", "Searchlight", "Door", "Cabin", "Seat 1", "Seat 2" } do
		local wanted, found = squashName(piece), false
		for _, descendant in helicopter:GetDescendants() do
			if squashName(descendant.Name) == wanted then
				found = true
				break
			end
		end
		if not found then
			table.insert(missing, piece)
		end
	end
	if #missing > 0 then
		info(
			string.format(
				"  the helicopter has no %s: the escape goes without what each does (docs/CAMPAIGN.md, the helicopter)",
				table.concat(missing, ", ")
			)
		)
	end
end

--[[ One map's Campaign: whether it hosts it (MapConfig), the radio mast a
     round takes (ModelKit.findBeacon), its red lights, its switch, the
     markers and the pads, each by ModelKit's own finder. What is measured is
     arithmetic on the parts: the finale site is the flat middle of the
     mast's upper half (Finale's columnFoot), and the mast's foot is under
     its highest red light (Landing.mastFoot), the two points the landing
     tests are measured from. ]]
--[[ How far a straight-down ray from `origin` goes before it meets `part`'s box, or nil:
     it never does within `length`, or it starts inside the part, which Workspace:Raycast
     never counts either. ]]
local function downTo(part: BasePart, origin: Vector3, length: number): number?
	local frame, half = part.CFrame, part.Size / 2
	local from = frame:PointToObjectSpace(origin)
	local way = frame:VectorToObjectSpace(Vector3.new(0, -1, 0))
	local near, far = -math.huge, math.huge
	for _, axis in { { from.X, way.X, half.X }, { from.Y, way.Y, half.Y }, { from.Z, way.Z, half.Z } } do
		local at, step, size = axis[1], axis[2], axis[3]
		if math.abs(step) < 1e-9 then
			if math.abs(at) > size then
				return nil
			end
		else
			local enter, leave = (-size - at) / step, (size - at) / step
			near = math.max(near, math.min(enter, leave))
			far = math.min(far, math.max(enter, leave))
		end
	end
	if near > far or near < 0 or near > length then
		return nil
	end
	return near
end

--[[ What something dropped from `origin` lands on within `length` studs, and how far down
     that is; nil when it is nothing. The maps sit in ServerStorage, where no ray reaches, so
     it is the nearest of the boxes of `solid`, the parts a body bumps into: exact for a block,
     close for a wedge, a ball or a mesh. Terrain is in the world, so that is a real ray. ]]
local function landsOn(solid: { BasePart }, origin: Vector3, length: number): (BasePart?, number)
	local best, bestPart = math.huge, nil
	for _, part in solid do
		local distance = downTo(part, origin, length)
		if distance and distance < best then
			best, bestPart = distance, part
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local ground = Workspace:Raycast(origin, Vector3.new(0, -length, 0), params)
	if ground and ground.Distance < best then
		return Workspace.Terrain, ground.Distance
	end
	return bestPart, best
end

local function auditCampaign(root: Model, id: string)
	if not (CampaignConfig and ModelKit and typeof(ModelKit.findBeacon) == "function") then
		info("Campaign: not checked (CampaignConfig or Campaign/ModelKit is not synced)")
		return
	end
	local MODELS = CampaignConfig.Models
	if not MapConfig.allowsMode(id, CampaignConfig.Mode) then
		info(string.format("Campaign: never played on %s (its MapConfig row says campaign = false)", id))
		return
	end
	ok(
		string.format(
			"Campaign: played on %s%s; light tower and helicopter as in Campaign models above",
			id,
			if CampaignConfig.Enabled
				then ""
				else " (but CampaignConfig.Enabled is false, so nobody can pick it)"
		)
	)
	local range = if GameConfig then GameConfig.Interaction.Range else 14

	-- The middle of a light or a pad as the round measures it (Landing's centreOf).
	local function centreOf(instance: Instance): Vector3?
		if instance:IsA("BasePart") then
			return instance.Position
		end
		local parts = ModelKit.partsOf(instance)
		if #parts == 0 then
			return nil
		end
		if instance:IsA("Model") then
			return (instance:GetBoundingBox()).Position
		end
		local sum = Vector3.zero
		for _, part in parts do
			sum += part.Position
		end
		return sum / #parts
	end

	local beacon, empty = ModelKit.findBeacon(root)
	local site: Vector3? = nil
	local foot: Vector3? = nil
	if not beacon then
		if empty then
			todo(
				string.format(
					"%s has no parts in it, so it is not the radio mast and the last light tower sends the signal. Put the mast's parts inside it, or delete it",
					empty:GetFullName()
				)
			)
		else
			info(
				string.format(
					"no %s: the last light tower sends the signal (optional; docs/CAMPAIGN.md, section 2)",
					MODELS.FinaleBeacon
				)
			)
		end
	else
		local masts = ModelKit.beaconsIn(root)
		ok(
			string.format(
				"radio mast %s (a %s, by %s)",
				beacon:GetFullName(),
				beacon.ClassName,
				if beacon.Name == MODELS.FinaleBeacon
					then "its exact name"
					else "a forgiving match of its name"
			)
		)
		if #masts > 1 then
			local names = {}
			for _, each in masts do
				table.insert(names, each:GetFullName())
			end
			todo(
				string.format(
					"%d models answer to %q (%s); a round uses the first, %s. Delete or rename the others",
					#masts,
					MODELS.FinaleBeacon,
					table.concat(names, ", "),
					beacon:GetFullName()
				)
			)
		end

		-- Its height and the finale site, as Finale's columnFoot works them out.
		local parts = ModelKit.partsOf(beacon)
		local low, high = math.huge, -math.huge
		for _, part in parts do
			local frame, half = part.CFrame, part.Size / 2
			local reach = math.abs(frame.RightVector.Y) * half.X
				+ math.abs(frame.UpVector.Y) * half.Y
				+ math.abs(frame.LookVector.Y) * half.Z
			low = math.min(low, frame.Position.Y - reach)
			high = math.max(high, frame.Position.Y + reach)
		end
		local sum, upper = Vector3.zero, 0
		for _, part in parts do
			if part.Position.Y > low + (high - low) * 0.5 then
				sum += part.Position
				upper += 1
			end
		end
		site = if upper > 0 then sum / upper else (ModelKit.bounds(beacon)).Position
		info(string.format("  %.0f studs from its lowest part to its top, %d part(s)", high - low, #parts))

		-- Its red lights (ModelKit.findAll, outermost only), and the top one the climb ends at.
		local lights = ModelKit.findAll(beacon, MODELS.RedBeaconLight)
		if #lights == 0 then
			todo(
				string.format(
					"no %q inside the mast, so a red ball is put up over its top instead. Name its aviation lights %q, %q ...",
					MODELS.RedBeaconLight,
					MODELS.RedBeaconLight,
					MODELS.RedBeaconLight .. " 2"
				)
			)
			foot = (ModelKit.bounds(beacon)).Position
		else
			local top: Vector3? = nil
			local topLight: Instance? = nil
			for _, found in lights do
				local light = found.instance
				local centre = centreOf(light)
				if centre and (not top or centre.Y > top.Y) then
					top, topLight = centre, light
				end
				local held = if light:IsA("Model") then innerMatches(light, MODELS.RedBeaconLight) else 0
				if held >= 2 then
					todo(
						string.format(
							"%s is one Model holding %d red lights: a round lights it as ONE light and takes its middle for the mast's top. Make it a Folder, so each is a light",
							light:GetFullName(),
							held
						)
					)
				end
				local visible, lens = 0, 0
				for _, part in ModelKit.partsOf(light) do
					if part.Transparency < 0.95 then
						visible += 1
						if part.Material == Enum.Material.Neon or part.Material == Enum.Material.Glass then
							lens += 1
						end
					end
				end
				if visible == 0 then
					todo(
						string.format(
							"%s has nothing visible (every part at Transparency 0.95 or more), so nothing of it lights",
							light:GetFullName()
						)
					)
				elseif lens == 0 then
					info(
						string.format(
							"  %s has no Neon or Glass part, so its largest visible part glows",
							light.Name
						)
					)
				end
			end
			foot = top
			if top and topLight and site then
				ok(
					string.format(
						"%d red light(s); the top one, %s, is %.0f studs up, %.0f studs off the middle of the mast's upper half",
						#lights,
						topLight.Name,
						top.Y - low,
						flatDistance(top, site)
					)
				)
			end
		end

		-- Its Power Switch (ModelKit.childNamed, inside the mast only).
		local switch = ModelKit.childNamed(beacon, MODELS.PowerSwitch)
		if switch and #ModelKit.partsOf(switch) == 0 then
			todo(
				string.format(
					"%s has no parts in it, so a switch box stands in at the mast's foot. Put the switch's parts inside it",
					switch:GetFullName()
				)
			)
		elseif switch then
			local point = if switch:IsA("BasePart") then switch.Position else switch:GetPivot().Position
			if switch:IsA("Model") then
				local frame, size = ModelKit.bounds(switch)
				local offset = frame:PointToObjectSpace(point)
				local half = size / 2
				local gap = (offset - Vector3.new(
					math.clamp(offset.X, -half.X, half.X),
					math.clamp(offset.Y, -half.Y, half.Y),
					math.clamp(offset.Z, -half.Z, half.Z)
				)).Magnitude
				if gap > range / 2 then
					todo(
						string.format(
							"%s is a Model whose pivot is %.1f studs from its parts, and the hold to POWER ON only starts within %d studs of that pivot: right-click it > Reset Pivot",
							switch:GetFullName(),
							gap,
							range
						)
					)
				end
			end
			ok(
				string.format(
					"power switch %s, %s %.1f studs over the mast's lowest part (a round checks the reach exactly as it starts; within about %d studs of the floor is right)",
					switch:GetFullName(),
					if switch:IsA("BasePart") then "its middle" else "its pivot",
					point.Y - low,
					range + 3
				)
			)
		else
			local folder = nil
			for _, descendant in beacon:GetDescendants() do
				if
					descendant:IsA("Folder")
					and ModelKit.fold(descendant.Name) == ModelKit.fold(MODELS.PowerSwitch)
				then
					folder = descendant
					break
				end
			end
			local elsewhere = ModelKit.findFirst(root, MODELS.PowerSwitch)
			if folder then
				todo(
					string.format(
						"%s is a Folder, which can never be the switch, so a switch box stands in. Select its parts, group them with Cmd+G and name that Model %q",
						folder:GetFullName(),
						MODELS.PowerSwitch
					)
				)
			elseif elsewhere then
				todo(
					string.format(
						"%s is outside the %s, so a round never uses it and a switch box stands in at the foot. Move it inside the mast's model",
						elsewhere:GetFullName(),
						MODELS.FinaleBeacon
					)
				)
			else
				todo(
					string.format(
						"no %q inside the mast, so a hazard-striped switch box stands in at its foot. Add a Part named %q at the hut door",
						MODELS.PowerSwitch,
						MODELS.PowerSwitch
					)
				)
			end
		end
	end

	-- The Light Tower Spot markers (ModelKit.findAll over the whole map).
	local towers = CampaignConfig.Towers
	local markers = ModelKit.findAll(root, MODELS.TowerSpot)
	if #markers == 0 then
		info(
			string.format(
				"no %s markers: a round places %d light towers itself (%d on a route of %d studs or more)",
				MODELS.TowerSpot,
				towers.Count,
				towers.LongRouteCount,
				towers.LongRoute
			)
		)
	else
		ok(
			string.format(
				"%d %s marker(s): one light tower each, numbered ones first",
				#markers,
				MODELS.TowerSpot
			)
		)
		if #markers > towers.MaxTowers then
			todo(string.format("%d markers; only the first %d are used", #markers, towers.MaxTowers))
		end
		local shown, numbers = {}, {}
		for _, marker in markers do
			local instance = marker.instance
			local held = if instance:IsA("Model") then innerMatches(instance, MODELS.TowerSpot) else 0
			if held >= 2 then
				todo(
					string.format(
						"%s is one Model holding %d markers: a round reads it as ONE marker. Make it a Folder",
						instance:GetFullName(),
						held
					)
				)
			end
			-- A Decal (or a Texture, or a gui) shows however see-through its part is.
			local seen = false
			for _, part in ModelKit.partsOf(instance) do
				seen = seen or part.Transparency < 1 or part.CanCollide
			end
			for _, descendant in instance:GetDescendants() do
				seen = seen
					or (descendant:IsA("Decal") and descendant.Transparency < 1)
					or (
						(descendant:IsA("SurfaceGui") or descendant:IsA("BillboardGui"))
						and descendant.Enabled
					)
			end
			if seen then
				table.insert(shown, instance.Name)
			end
			if marker.order > 0 then
				numbers[marker.order] = (numbers[marker.order] or 0) + 1
			end
		end
		if #shown > 0 then
			todo(
				string.format(
					"%d marker(s) can be seen or bumped into in Classic and Versus (%s): Campaign hides them only for its own rounds. Set Transparency 1 and CanCollide off, and take off any Decal once it has shown you the front",
					#shown,
					table.concat(shown, ", ")
				)
			)
		end
		for number, count in numbers do
			if count > 1 then
				info(
					string.format(
						"  %d markers are numbered %d; they go in order along the route",
						count,
						number
					)
				)
			end
		end
	end

	--[[ The Light Tower Puzzle Spot markers (Campaign/TowerPuzzleSpots' markerFor, ModelKit.findAll
	     over the whole map). "Light Tower Puzzle Spot n" puts light tower n's fuse, note or tag on
	     the floor under it, up to TowerPuzzles.MarkerDrop down; an unnumbered one goes to the
	     nearest tower when that is within MarkerReach. Towers 4 and 5 have a generator panel at
	     the junction box and nothing to find. The floor is worked out here without a ray, since
	     the map sits in ServerStorage where none reaches: the first part with CanCollide on
	     straight down from where the round's ray starts, measured on its box (so a wedge, a ball
	     or a mesh can pass here and still fail in the round, which then says so in the Output),
	     or Workspace's Terrain, with a real ray. Every marker is seen past, as a round hides them
	     all before it looks. ]]
	local puzzles = CampaignConfig.TowerPuzzles
	local spots = if puzzles and MODELS.PuzzleSpot then ModelKit.findAll(root, MODELS.PuzzleSpot) else {}
	if puzzles and #spots == 0 then
		info(
			string.format(
				"no %s markers: each light tower's fuse, note or tag goes where the game finds room, %d to %d studs out",
				MODELS.PuzzleSpot,
				puzzles.SpotMin,
				puzzles.SpotMax
			)
		)
	elseif puzzles then
		local RISE = 3 -- ModelKit.groundBelow starts its ray this far over the marker's middle
		local THINGS = { Fuse = "fuse", Code = "note", Switches = "switch tag" }
		local kinds = puzzles.Kinds
		local function thingFor(number: number): string?
			return THINGS[kinds[(number - 1) % #kinds + 1]]
		end

		--[[ The light towers this map's Light Tower Spot markers make (a round with markers uses
		     only them, up to MaxTowers), and the marker each one stands at: numbered markers
		     first, in number order (Sites.pickAuthored), so a gap in their numbers moves a tower
		     to the next marker. Known only while every numbered marker has its own number. ]]
		local towerCount = if #markers > 0 then math.min(#markers, towers.MaxTowers) else nil
		local numbered, distinct, seenNumbers = {}, true, {}
		for _, marker in markers do
			if marker.order > 0 then
				table.insert(numbered, marker)
				distinct = distinct and not seenNumbers[marker.order]
				seenNumbers[marker.order] = true
			end
		end
		table.sort(numbered, function(a, b)
			return a.order < b.order
		end)
		local towerAt: { [number]: any } = {}
		if distinct then
			for index, marker in numbered do
				towerAt[index] = marker
			end
		end

		-- The parts a round's floor ray can meet: CanCollide on, and no marker's.
		local solid: { BasePart }? = nil
		local function solidParts(): { BasePart }
			if solid then
				return solid
			end
			local skip = {}
			for _, base in { MODELS.TowerSpot, MODELS.PuzzleSpot } do
				for _, marker in ModelKit.findAll(root, base) do
					for _, part in ModelKit.partsOf(marker.instance) do
						skip[part] = true
					end
				end
			end
			local list = {}
			for _, descendant in root:GetDescendants() do
				if descendant:IsA("BasePart") and descendant.CanCollide and not skip[descendant] then
					table.insert(list, descendant)
				end
			end
			solid = list
			return list
		end

		-- The floor a round stands this marker's thing on (ModelKit.groundBelow's rule), or nil.
		local function floorUnder(marker: Instance): Vector3?
			local origin = (ModelKit.bounds(marker)).Position + Vector3.new(0, RISE, 0)
			local bestPart, best = landsOn(solidParts(), origin, RISE + puzzles.MarkerDrop)
			if not bestPart then
				return nil
			elseif bestPart:IsA("Terrain") then
				return origin - Vector3.new(0, best, 0)
			end
			-- Never a Roof, a Wall or a Ceiling, nor anything inside a model of that name.
			local node: Instance? = bestPart
			while node and node ~= root.Parent do
				if MapConfig.isNeverStandOn(node.Name) then
					return nil
				end
				node = node.Parent
			end
			return origin - Vector3.new(0, best, 0)
		end

		ok(
			string.format(
				"%d %s marker(s): number n puts light tower n's fuse, note or tag on the floor under it",
				#spots,
				MODELS.PuzzleSpot
			)
		)
		local shown, counts, highest = {}, {}, 0
		for _, spot in spots do
			local instance, number = spot.instance, spot.order
			local name = instance:GetFullName()
			local held = if instance:IsA("Model") then innerMatches(instance, MODELS.PuzzleSpot) else 0
			if held >= 2 then
				todo(
					string.format(
						"%s is one Model holding %d markers: a round reads it as ONE marker. Make it a Folder",
						name,
						held
					)
				)
			end
			local seen = false
			for _, part in ModelKit.partsOf(instance) do
				seen = seen or part.Transparency < 1 or part.CanCollide
			end
			for _, descendant in instance:GetDescendants() do
				seen = seen
					or (descendant:IsA("Decal") and descendant.Transparency < 1)
					or (
						(descendant:IsA("SurfaceGui") or descendant:IsA("BillboardGui"))
						and descendant.Enabled
					)
			end
			if seen then
				table.insert(shown, instance.Name)
			end

			-- Whose it is, and so whether a round ever uses it.
			local owner: string? = nil
			if number > 0 then
				counts[number] = (counts[number] or 0) + 1
				highest = math.max(highest, number)
				local thing = thingFor(number)
				if number > towers.MaxTowers then
					todo(
						string.format(
							"%s is numbered %d, but a round has at most %d light towers, so it is never used",
							name,
							number,
							towers.MaxTowers
						)
					)
				elseif not thing then
					todo(
						string.format(
							"%s: light tower %d's puzzle is a generator panel at its junction box, with nothing to find, so this marker is never used",
							name,
							number
						)
					)
				elseif towerCount and number > towerCount then
					todo(
						string.format(
							"%s: this map's %s markers make %d light tower(s), so there is no light tower %d and this marker is never used",
							name,
							MODELS.TowerSpot,
							towerCount,
							number
						)
					)
				else
					owner = string.format("light tower %d's %s", number, thing)
					local at = towerAt[number]
					local where = ""
					if at then
						local from = (ModelKit.bounds(instance)).Position
						local tower = (ModelKit.bounds(at.instance)).Position
						where =
							string.format(", %.0f studs from %s", flatDistance(from, tower), at.instance.Name)
						if at.order ~= number then
							where ..= string.format(
								" (light tower %d stands at %s: towers take the markers in number order)",
								number,
								at.instance.Name
							)
						end
					end
					ok(string.format("puzzle spot %s: %s%s", name, owner, where))
				end
			elseif #markers > 0 then
				local from = (ModelKit.bounds(instance)).Position
				local nearest, nearestDistance = nil, math.huge
				for _, marker in markers do
					local distance = flatDistance(from, (ModelKit.bounds(marker.instance)).Position)
					if distance < nearestDistance then
						nearest, nearestDistance = marker.instance, distance
					end
				end
				if nearest and nearestDistance <= puzzles.MarkerReach then
					owner = "its light tower's fuse, note or tag"
					ok(
						string.format(
							"puzzle spot %s (no number): the light tower at %s, %.0f studs away, takes it",
							name,
							nearest.Name,
							nearestDistance
						)
					)
				else
					todo(
						string.format(
							"%s has no number and no %s within %d studs, so no light tower takes it. Number it for its tower (%s 1, 2 or 3)",
							name,
							MODELS.TowerSpot,
							puzzles.MarkerReach,
							MODELS.PuzzleSpot
						)
					)
				end
			else
				owner = "its light tower's fuse, note or tag"
				info(
					string.format(
						"puzzle spot %s (no number): the light tower nearest it takes it, if one stands within %d studs of it",
						name,
						puzzles.MarkerReach
					)
				)
			end
			if owner and not floorUnder(instance) then
				todo(
					string.format(
						"%s has no floor within %d studs under it (nothing solid, or only a Roof, Wall or Ceiling), so %s goes on its junction box instead: stand the marker on the floor",
						name,
						puzzles.MarkerDrop,
						owner
					)
				)
			end
		end
		if #shown > 0 then
			todo(
				string.format(
					"%d puzzle spot marker(s) can be seen or bumped into in Classic and Versus (%s): Campaign hides them only for its own rounds. Set Transparency 1 and CanCollide off",
					#shown,
					table.concat(shown, ", ")
				)
			)
		end
		for number, count in counts do
			if count > 1 then
				todo(
					string.format(
						"%d markers are named %s %d: light tower %d takes the first one found and never the others. Delete the spares",
						count,
						MODELS.PuzzleSpot,
						number,
						number
					)
				)
			end
		end
		-- A gap in the numbers: that tower's thing goes where the game finds room.
		for number = 1, highest - 1 do
			local thing = thingFor(number)
			if thing and not counts[number] and (not towerCount or number <= towerCount) then
				info(
					string.format(
						"  no %s %d: light tower %d's %s goes where the game finds room for it (fine, if you meant that)",
						MODELS.PuzzleSpot,
						number,
						number,
						thing
					)
				)
			end
		end
	end

	-- The Helicopter Pads (ModelKit.findAll), against the two points the landing tests measure from.
	local landing, cutscene = CampaignConfig.Landing, CampaignConfig.Cutscene
	local pads = ModelKit.findAll(root, MODELS.HelicopterPad)
	if #pads == 0 then
		info(
			string.format(
				"no %s: the helicopter looks for its own spot, and the Output says so if it has to hover",
				MODELS.HelicopterPad
			)
		)
	end
	for _, found in pads do
		local pad = found.instance
		local centre = centreOf(pad)
		local held = if pad:IsA("Model") then innerMatches(pad, MODELS.HelicopterPad) else 0
		if held >= 2 then
			todo(
				string.format(
					"%s is one Model holding %d pads: a round reads it as ONE pad, at its middle. Make it a Folder",
					pad:GetFullName(),
					held
				)
			)
		end
		if centre and site and foot then
			local fromSite, fromFoot = flatDistance(centre, site), flatDistance(centre, foot)
			if fromSite > landing.SearchRadius then
				todo(
					string.format(
						"%s is %.0f studs from the finale site, more than %d, so it is never used. Move it within %d studs of the mast",
						pad:GetFullName(),
						fromSite,
						landing.SearchRadius,
						landing.SearchRadius
					)
				)
			elseif fromFoot < cutscene.LandingFromMast then
				todo(
					string.format(
						"%s is %.0f studs from the mast's foot (under its top red light) and must be at least %d, so it is passed over. Move it further out",
						pad:GetFullName(),
						fromFoot,
						cutscene.LandingFromMast
					)
				)
			else
				ok(
					string.format(
						"helicopter pad %s, %.0f studs from the mast's foot; its sky, level and height are tested when the last tower lights",
						pad:GetFullName(),
						fromFoot
					)
				)
			end
			if beacon and pad:IsDescendantOf(beacon) then
				info(
					string.format(
						"  it is inside the %s: on a deck or a roof of the mast, make the pad wider than %d studs",
						MODELS.FinaleBeacon,
						landing.Clearance * 2
					)
				)
			end
		elseif centre then
			info(
				string.format(
					"helicopter pad %s: with no radio mast it is used only within %d studs of the light tower that sends the signal",
					pad:GetFullName(),
					landing.SearchRadius
				)
			)
		end
	end
end

--[[ BarricadeService.arm, test for test. With BarricadeConfig.Enabled off
     nothing arms anywhere, and that one line is all it prints. Otherwise a
     Barricades folder arms what is in it (Anchored with CanCollide on) and
     nothing else, and without one nothing arms unless ArmByMaterial is on;
     then wood is armed by the material rule unless the objective or a
     destructible owns it. The count is the round's own. With no folder, the
     lines under it list what the material rule would arm, grouped, and every
     protected model whose wood it leaves out, whether ArmByMaterial is on or
     off: that is the list to pick a map's real barricades from. ]]
local function auditBarricades(root: Model, id: string)
	if not BarricadeConfig then
		return
	end
	--[[ BarricadeService.arm returns before it looks for a folder when the
	     whole feature is off, so no map arms anything, whatever is in it. ]]
	if not BarricadeConfig.Enabled then
		info("0 barricade(s): BarricadeConfig.Enabled is off")
		return
	end
	local folder = findFolder(root, BarricadeConfig.FolderName)
	local names, memo, refused = protectedNames(id), {}, {}
	local armed: { BasePart } = {}
	local owners: { any } = {} -- the protected models wood was left out for
	local ownerOf: { [Instance]: any } = {}
	local spared = 0
	for _, part in partsOf(folder or root) do
		if folder then
			if part.Anchored and part.CanCollide then
				table.insert(armed, part)
			end
		elseif isBarricadeWood(part) then
			local owner = protectedAncestor(part, root, names, memo)
			if owner then
				spared += 1
				local entry = ownerOf[owner]
				if not entry then
					entry = { node = owner, count = 0, via = {} }
					ownerOf[owner] = entry
					table.insert(owners, entry)
				end
				entry.count += 1
				-- what inside the model it was: the owner's child on the way down
				if owner ~= part then
					local via: Instance = part
					while via.Parent ~= owner do
						via = via.Parent
					end
					entry.via[via.Name] = (entry.via[via.Name] or 0) + 1
				end
			elseif not destructibleWood(part, root, names, memo, refused) then
				table.insert(armed, part)
			end
		end
	end
	local wood = #armed
	--[[ The game arms wood by material only with BarricadeConfig.ArmByMaterial
	     on; without a Barricades folder it otherwise arms nothing. A config
	     with no such field is an older build's, which always did. What the
	     material rule WOULD arm is still listed below, as the list to pick a
	     map's real barricades from. ]]
	local byMaterial = BarricadeConfig.ArmByMaterial ~= false
	if folder or byMaterial then
		info(
			string.format(
				"%d barricade(s) the horde can claw through (%s)",
				wood,
				if folder then "everything in the Barricades folder" else "wooden parts, found by material"
			)
		)
		if not folder and wood > 60 then
			todo("over 60 wooden parts would arm; put only the real barricades in a folder called Barricades")
		end
	else
		info(
			string.format(
				"0 barricade(s) the horde can claw through (no Barricades folder, and "
					.. "BarricadeConfig.ArmByMaterial is off); %d wooden part(s) would arm with it on",
				wood
			)
		)
	end

	-- Where it is, so the fix can be aimed: what would arm, grouped by
	-- Parent > Name, then every protected model whose wood stays out.
	local function biggestFirst(a: any, b: any): boolean
		if a.count ~= b.count then
			return a.count > b.count
		end
		return a.label < b.label
	end
	local function pathOf(node: Instance): string
		local steps = {}
		local current: Instance? = node
		while current and current ~= root do
			table.insert(steps, 1, current.Name)
			current = current.Parent
		end
		return if #steps > 0 then table.concat(steps, " > ") else node.Name
	end
	if not folder and wood > 0 then
		local groups, byLabel = {}, {}
		for _, part in armed do
			local label = string.format("%s > %s", part.Parent.Name, part.Name)
			local group = byLabel[label]
			if not group then
				group = { label = label, count = 0 }
				byLabel[label] = group
				table.insert(groups, group)
			end
			group.count += 1
		end
		table.sort(groups, biggestFirst)
		info(
			if #groups > 10
				then string.format(
					"  what %s, by Parent > Name (the 10 biggest of %d groups):",
					if byMaterial then "would arm" else "the material rule would arm",
					#groups
				)
				else string.format(
					"  what %s, by Parent > Name:",
					if byMaterial then "would arm" else "the material rule would arm"
				)
		)
		for index = 1, math.min(10, #groups) do
			info(string.format("    %s x %d", groups[index].label, groups[index].count))
		end
	end
	if not folder and spared > 0 then
		info(
			string.format("  %d more left out, in the objective or a protected folder (never armed):", spared)
		)
		for _, entry in owners do
			entry.label = pathOf(entry.node)
		end
		table.sort(owners, biggestFirst)
		-- Every one: the list is only as long as the map's protected names.
		for _, entry in owners do
			local inside = {}
			for name, count in entry.via do
				table.insert(inside, { label = name, count = count })
			end
			table.sort(inside, biggestFirst)
			local listed = {}
			for at = 1, math.min(3, #inside) do
				table.insert(listed, string.format("%s x %d", inside[at].label, inside[at].count))
			end
			if #inside > 3 then
				table.insert(listed, "...")
			end
			info(
				string.format(
					"    %s: %d wooden part(s)%s",
					entry.label,
					entry.count,
					if #listed > 0 then " (" .. table.concat(listed, ", ") .. ")" else ""
				)
			)
		end
	end
end

--[[ Level/WildWood, test for test: the map's own doors and fences a zombie that
     cannot get on would tear down in Classic with ClassicConfig.Wild on. It is
     off as the game ships, and this is the list to look at before it is
     switched on. The game asks two more things on the spot, whether a body fits
     through and whether there is a floor behind, so this is the most it could be. ]]
local function auditWildWood(root: Model, id: string)
	local wild = ClassicConfig and ClassicConfig.Wild
	if not wild or not wild.MinVolume or not BarricadeConfig then
		return
	end
	local folder = findFolder(root, BarricadeConfig.FolderName)
	local names, memo, refused = protectedNames(id), {}, {}

	local function isLoose(part: BasePart): boolean
		if not BarricadeConfig.Materials[part.Material] then
			return false
		end
		if not part.Anchored or not part.CanCollide or part.Transparency >= 0.98 then
			return false
		end
		local size = part.Size
		local volume = size.X * size.Y * size.Z
		if volume < wild.MinVolume or volume > wild.MaxVolume then
			return false
		end
		if math.max(size.X, size.Y, size.Z) > wild.Longest then
			return false
		end
		local thinnest, axis = size.X, Vector3.xAxis
		if size.Y < thinnest then
			thinnest, axis = size.Y, Vector3.yAxis
		end
		if size.Z < thinnest then
			thinnest, axis = size.Z, Vector3.zAxis
		end
		return thinnest <= wild.Thickest
			and math.abs(part.CFrame:VectorToWorldSpace(axis).Y) < BarricadeConfig.FloorNormalDot
	end
	local function isOwned(part: BasePart): boolean
		if folder and part:IsDescendantOf(folder) then
			return true -- a barricade already
		end
		if
			protectedAncestor(part, root, names, memo) or destructibleWood(part, root, names, memo, refused)
		then
			return true
		end
		local node: Instance? = part
		while node and node ~= root do
			for _, tag in node:GetTags() do
				if tag == wild.KeepTag or string.sub(tag, 1, 3) == "FL_" then
					return true
				end
			end
			if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
				return true
			end
			node = node.Parent
		end
		return part:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil
			or part:FindFirstChildWhichIsA("ClickDetector", true) ~= nil
	end

	local groups, byLabel, total = {}, {}, 0
	for _, part in partsOf(root) do
		if isLoose(part) and not isOwned(part) then
			total += 1
			local label = string.format("%s > %s", part.Parent.Name, part.Name)
			local group = byLabel[label]
			if not group then
				group = { label = label, count = 0 }
				byLabel[label] = group
				table.insert(groups, group)
			end
			group.count += 1
		end
	end
	info(
		string.format(
			"wood the horde could tear: %d (%s)",
			total,
			if wild.SkipMaps[id]
				then "never on this map: ClassicConfig.Wild.SkipMaps"
				elseif wild.Enabled then string.format(
					"ClassicConfig.Wild is on: up to %d of them a round",
					wild.Most
				)
				else "ClassicConfig.Wild is off, so none of it goes"
		)
	)
	if total == 0 then
		return
	end
	table.sort(groups, function(a, b)
		if a.count ~= b.count then
			return a.count > b.count
		end
		return a.label < b.label
	end)
	for index = 1, math.min(10, #groups) do
		info(string.format("    %s x %d", groups[index].label, groups[index].count))
	end
	info(string.format("  whatever should stay standing: tag it %s", wild.KeepTag))
end

-- ── item pads ───────────────────────────────────────────────────────────────

-- LevelService stands a survivor this far over the top of the spawn (SPAWN_ROOT_HEIGHT).
local SPAWN_LIFT = 6

-- The map's parts with a tag, in the order the game reads them: FL_Order, then name.
local function taggedInOrder(root: Instance, tag: string): { BasePart }
	local parts = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:HasTag(tag) then
			table.insert(parts, descendant)
		end
	end
	table.sort(parts, function(a, b)
		local left = tonumber(a:GetAttribute("FL_Order")) or math.huge
		local right = tonumber(b:GetAttribute("FL_Order")) or math.huge
		if left == right then
			return a.Name < b.Name
		end
		return left < right
	end)
	return parts
end

--[[ Where a round puts its first survivor: the first FL_SurvivorSpawn, or the
     first of the map's SpawnLocations by name (an enabled one before a disabled
     one). LevelService:getSurvivorSpawnCFrame's order, as far as a map in storage
     can answer it. ]]
local function firstSpawn(root: Instance): BasePart?
	local tagged = taggedInOrder(root, "FL_SurvivorSpawn")
	if tagged[1] then
		return tagged[1]
	end
	local on, off = {}, {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("SpawnLocation") then
			table.insert(if descendant.Enabled then on else off, descendant)
		end
	end
	local spawns = if #on > 0 then on else off
	table.sort(spawns, function(a, b)
		if a.Name ~= b.Name then
			return a.Name < b.Name
		elseif a.Position.X ~= b.Position.X then
			return a.Position.X < b.Position.X
		end
		return a.Position.Z < b.Position.Z
	end)
	return spawns[1]
end

-- How far along the route a point is (LevelService:getFlowDistance's sum), the
-- point of the route beside it, and how long the route is.
local function alongRoute(flow: { BasePart }, position: Vector3): (number, Vector3?, number)
	local along, beside, travelled = 0, nil, 0
	local best = math.huge
	for index = 1, #flow - 1 do
		local a = flow[index].Position
		local segment = flow[index + 1].Position - a
		local squared = segment:Dot(segment)
		local t = if squared > 1e-6 then math.clamp((position - a):Dot(segment) / squared, 0, 1) else 0
		local point = a + segment * t
		local off = (position - point).Magnitude
		if off < best then
			best, beside = off, point
			along = travelled + math.sqrt(squared) * t
		end
		travelled += math.sqrt(squared)
	end
	return along, beside, travelled
end

--[[
	How far a team has to go for its first item.

	A restock fills pads near the team and no others, so a map whose first pad is
	a few streets from the survivor spawn opens with nothing in reach. The game
	lays a few of its own there as the map loads, and this says so ahead of time,
	by the same rule. The other lines are what makes that happen: a route that
	runs over the top of the ceiling, where the first pad is, how long a stretch of
	the route has none, and any pad up on a roof, which nobody takes anything from.
]]
local function auditItemPads(root: Model)
	local rules = DirectorConfig and DirectorConfig.ItemPlacement.SpawnPads
	local spawn = firstSpawn(root)
	-- With no spawn in the map there is nothing to measure from; said above.
	if not rules or not StartPads or not spawn then
		return
	end
	local solid = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.CanCollide then
			table.insert(solid, descendant)
		end
	end
	local flow = taggedInOrder(root, "FL_FlowNode")
	local spawnTop = spawn.Position + Vector3.new(0, spawn.Size.Y / 2, 0)
	local stand = spawnTop + Vector3.new(0, SPAWN_LIFT, 0)
	local spawnFlow, spawnBeside, length = alongRoute(flow, stand)
	local under, down = landsOn(solid, stand, 20)
	local floor = if under then stand.Y - down else nil

	local alongs, pads = {}, {}
	for _, part in taggedInOrder(root, "FL_ItemSpawn") do
		local along, beside = alongRoute(flow, part.Position)
		table.insert(alongs, along)
		table.insert(pads, {
			top = part.Position + Vector3.new(0, part.Size.Y / 2, 0),
			flow = along,
			route = if beside then beside.Y else nil,
			name = part.Name,
		})
	end
	local count, nearest = StartPads.near(pads, {
		position = stand,
		flow = spawnFlow,
		floor = floor,
	}, function(pad): boolean
		local lies = landsOn(solid, pad.top + Vector3.new(0, 0.5, 0), 4.5)
		return not lies or not StartPads.nobodyStands(lies, root)
	end)

	if count >= rules.MinNear then
		ok(
			string.format(
				"%d item pads the team can use within %d studs of where it starts, the nearest %.0f off",
				count,
				rules.FarFromSpawn,
				nearest or 0
			)
		)
	else
		local why = StartPads.why(#pads, count, nearest)
		local own = string.format(
			"tag %d or more flat parts FL_ItemSpawn within %d studs of the spawn, along the route",
			rules.MinNear,
			rules.FarFromSpawn
		)
		if rules.Enabled then
			info(
				string.format(
					"%s, so the game lays up to %d of its own round the spawn when the map loads. To choose the "
						.. "spots yourself, %s",
					why,
					rules.Count,
					own
				)
			)
		else
			todo(string.format("%s, so the team starts with nothing to pick up: %s", why, own))
		end
		-- Half of why a start may have no room for them (StartPads' header).
		if under and not under:IsA("Terrain") then
			info(
				string.format(
					"  the team starts on %s%s",
					under:GetFullName(),
					if StartPads.nobodyStands(under, root)
						then ", which is called Roof, Wall or Ceiling"
						elseif not under.Anchored then ", which is not anchored"
						else ""
				)
			)
		end
	end

	-- The route itself up on the ceiling, and every pad and node with it.
	if floor and spawnBeside and spawnBeside.Y - floor > rules.Lofty then
		todo(
			string.format(
				"the FL_FlowNode route runs %.0f studs over the floor the team starts on, so it is on top of a "
					.. "ceiling or a roof, and what TagMap put along it is up there too. Name that part Ceiling or "
					.. "Roof and run studio-scripts/TagMap.lua again: it then looks underneath",
				spawnBeside.Y - floor
			)
		)
	end
	if length > 0 and #alongs > 0 then
		table.sort(alongs)
		local first, last = alongs[1], alongs[#alongs]
		local run = first
		for index = 2, #alongs do
			run = math.max(run, alongs[index] - alongs[index - 1])
		end
		info(
			string.format(
				"  %d item pads along a route of %.0f studs: the first at %.0f, the last at %.0f, and at most %.0f "
					.. "with none (a restock reaches about %d either side of a survivor)",
				#alongs,
				length,
				first,
				last,
				math.max(run, length - last),
				DirectorConfig.ItemPlacement.ItemSectionSpan
			)
		)
	end
	local lofty = {}
	for _, pad in pads do
		local close = StartPads.gap(pad.top, pad.flow, stand, spawnFlow) <= rules.FarFromSpawn
		if StartPads.lofty(pad.top.Y, pad.route, if close then floor else nil) then
			table.insert(lofty, pad.name)
		end
	end
	if #lofty > 0 then
		table.sort(lofty)
		info(
			string.format(
				"  %d item pad(s) stand more than %d studs over the route beside them, or over the floor the team "
					.. "starts on (%s%s): if that is a roof, a ceiling or a treetop, nobody can reach what is put "
					.. "there, so drag them down",
				#lofty,
				rules.Lofty,
				table.concat(lofty, ", ", 1, math.min(#lofty, 5)),
				if #lofty > 5 then ", ..." else ""
			)
		)
	end
end

--[[ The workbench of a Classic or Campaign round (Server.Round.GunBench): the author's part for it, if there
     is one. It is taken out of every running copy of the map, so how it looks says nothing. ]]
local function auditBench(root: Model)
	local rules = MapConfig.GunBench
	if not rules then
		return
	end
	local marks: { PVInstance } = {}
	local function visit(parent: Instance)
		for _, child in parent:GetChildren() do
			if
				(child:IsA("BasePart") or child:IsA("Model"))
				and MapConfig.folderMatches(child.Name, rules.PartName)
			then
				table.insert(marks, child)
			else
				visit(child)
			end
		end
	end
	visit(root)
	if #marks == 0 then
		info(
			string.format(
				"no part named %q: in Classic and Campaign the game stands the workbench against a wall near the start itself, and says where in the Output ([GunBench])",
				rules.PartName
			)
		)
		return
	end
	for _, mark in marks do
		local frame = mark:GetPivot()
		local front = Vector3.new(frame.LookVector.X, 0, frame.LookVector.Z)
		if front.Magnitude < 0.05 then
			todo(
				string.format(
					"%s lies on its back, so its front face looks up or down and says nothing about where one stands to work. Turn it upright",
					mark:GetFullName()
				)
			)
			continue
		end
		front = front.Unit
		ok(
			string.format(
				"%s: the workbench stands on the floor under it, and one works at it from the side toward %s%s",
				mark:GetFullName(),
				if math.abs(front.X) > math.abs(front.Z)
					then (if front.X > 0 then "+X" else "-X")
					else (if front.Z > 0 then "+Z" else "-Z"),
				if #marks > 1 then " (if this is the one)" else ""
			)
		)
	end
	if #marks > 1 then
		todo(
			string.format(
				"%d parts named %q, and a map has one workbench: a round takes the one nearest to the start. Delete the others",
				#marks,
				rules.PartName
			)
		)
	end
end

local function auditMap(root: Model)
	local id = root.Name
	local definition = MapConfig.get(id)
	print("")
	print(
		string.format(
			"── %s (%s) ─────────────────────────────",
			id,
			root:GetFullName()
		)
	)
	if not definition then
		todo(
			string.format(
				"%q is not in MapConfig.Maps, so it is never loaded or voted for. The model name must equal an id there.",
				id
			)
		)
	else
		ok(string.format("in MapConfig.Maps as %q", definition.displayName))
		if typeof(definition.image) ~= "string" or definition.image == "" then
			todo("no vote-card image (MapConfig image field); the card is a plain dark tile")
		elseif CHECK_IMAGES then
			local assetId = tonumber(string.match(definition.image, "%d+$"))
			local okInfo, product = pcall(function()
				return MarketplaceService:GetProductInfo(assetId, Enum.InfoType.Asset)
			end)
			if okInfo and typeof(product) == "table" then
				local creator = product.Creator and product.Creator.Name or "?"
				local typeId = product.AssetTypeId
				local line = string.format(
					"vote image %s: asset type %s, uploaded by %s",
					definition.image,
					tostring(typeId),
					tostring(creator)
				)
				if typeId == 1 then
					ok(line .. " (an Image, good)")
				else
					todo(line .. " (not type 1 Image; a Decal is 13 and will not draw)")
				end
			else
				info(
					string.format(
						"vote image %s: could not ask Roblox (%s)",
						definition.image,
						tostring(product)
					)
				)
			end
		else
			ok("vote image " .. definition.image)
		end
	end

	local descendants = root:GetDescendants()
	local tagCounts: { [string]: number } = {}
	local parts, unanchored, lights, stripped, neverStand = 0, 0, 0, 0, 0
	local spawnsOn, spawnsOff = 0, 0
	local glassBreaks, glassMiss = 0, {} :: { [string]: number }
	local closetModels = 0
	for _, descendant in descendants do
		for _, tag in descendant:GetTags() do
			tagCounts[tag] = (tagCounts[tag] or 0) + 1
		end
		if descendant:IsA("BasePart") then
			parts += 1
			if not descendant.Anchored then
				unanchored += 1
			end
			if DestructionConfig and DestructionConfig.kindFor(descendant.Material) == "Glass" then
				local why = paneProblem(descendant)
				if why then
					glassMiss[why] = (glassMiss[why] or 0) + 1
				else
					glassBreaks += 1
				end
			end
			if descendant:IsA("SpawnLocation") then
				if descendant.Enabled then
					spawnsOn += 1
				else
					spawnsOff += 1
				end
			end
		elseif descendant:IsA("Light") then
			lights += 1
		elseif
			descendant:IsA("LuaSourceContainer")
			or descendant:IsA("ClickDetector")
			or descendant:IsA("ProximityPrompt")
		then
			stripped += 1
		end
		if
			(descendant:IsA("BasePart") or descendant:IsA("Model"))
			and MapConfig.isNeverStandOn(descendant.Name)
		then
			neverStand += 1
		end
		if descendant:IsA("Model") and descendant:HasTag("FL_RescueCloset") then
			closetModels += 1
		end
	end
	info(string.format("%d parts (%d unanchored), %d Light objects", parts, unanchored, lights))

	-- Sky and music: a DIRECT child of the map model, nothing deeper.
	local sky, music = nil, nil
	for _, child in root:GetChildren() do
		if child:IsA("Sky") and not sky then
			sky = child
		elseif child:IsA("Sound") and not music then
			music = child
		end
	end
	if music then
		ok(
			string.format(
				"map music %q (%s)%s",
				music.Name,
				music.SoundId,
				if definition and definition.replacesMusic
					then ", replaces the wave soundtrack"
					else ", plays under the wave soundtrack"
			)
		)
	else
		info("no Sound directly under the map model; optional, the wave soundtrack plays alone")
	end
	info(
		if sky
			then string.format("own Sky %q replaces the place's while this map is loaded", sky.Name)
			else "no Sky directly under the map model; the place's own Sky is used"
	)
	if stripped > 0 then
		info(
			string.format(
				"%d script/ClickDetector/ProximityPrompt instance(s) will be deleted on load",
				stripped
			)
		)
	end

	-- Where survivors start.
	if (tagCounts.FL_SurvivorSpawn or 0) > 0 then
		ok(
			string.format(
				"%d FL_SurvivorSpawn part(s); these win over SpawnLocations",
				tagCounts.FL_SurvivorSpawn
			)
		)
	elseif spawnsOn + spawnsOff > 0 then
		ok(string.format("%d SpawnLocation(s) in the map (%d enabled)", spawnsOn + spawnsOff, spawnsOn))
	else
		todo(
			"no SpawnLocation and no FL_SurvivorSpawn in the map: the team starts wherever a fallback guesses"
		)
	end

	for _, entry in LEVEL_TAGS do
		if entry.tag == "FL_SurvivorSpawn" then
			continue
		end
		local count = tagCounts[entry.tag] or 0
		if entry.want > 0 and count < entry.want then
			todo(string.format("%s: %d tagged, wants %d+; %s", entry.tag, count, entry.want, entry.why))
		elseif count > 0 then
			ok(string.format("%s: %d", entry.tag, count))
		end
	end
	auditItemPads(root)
	auditBench(root)
	if (tagCounts.FL_RescueCloset or 0) > 0 and closetModels == 0 then
		todo(
			"FL_RescueCloset is only on parts; tag the closet MODEL too, its pivot is where a rescued survivor stands"
		)
	elseif closetModels == 0 then
		info("no FL_RescueCloset closet: the dead wait for the next breather")
	end

	-- Items and crates.
	for _, family in MapConfig.MapItems do
		local folder = findFolder(root, family.folderName)
		if not folder then
			todo(
				string.format(
					"no %q folder (models %q 1, 2, ...); there will be no %s",
					family.folderName,
					family.modelName,
					family.itemId
				)
			)
		else
			local count = 0
			for _, child in folder:GetChildren() do
				if child:IsA("BasePart") then
					count += 1
				elseif child:IsA("Model") then
					-- MapItemService skips a Model with no part in it: it is never a
					-- spawn point and never the item's look.
					if child:FindFirstChildWhichIsA("BasePart", true) then
						count += 1
					else
						local thing = string.lower(family.modelName)
						todo(
							string.format(
								"%s/%s has no parts; the game skips it (delete it, or put the %s parts in it)",
								folder.Name,
								child.Name,
								if string.sub(thing, -1) == "s" then thing .. "'" else thing .. "'s"
							)
						)
					end
				end
			end
			if count == 0 then
				todo(string.format("%q folder has no item with parts in it", family.folderName))
			else
				ok(string.format("%-18s %d", family.folderName, count))
			end
		end
	end
	local crateFolder = findFolder(root, MapConfig.AmmoCrates.FolderName)
	if crateFolder then
		local count = 0
		for _, child in crateFolder:GetChildren() do
			if child:IsA("Model") or child:IsA("BasePart") then
				count += 1
			end
		end
		ok(string.format("%-18s %d", MapConfig.AmmoCrates.FolderName, count))
	else
		todo(string.format("no %q folder: no ammo resupply on this map", MapConfig.AmmoCrates.FolderName))
	end

	auditPuzzle(root, id)
	auditEvents(root, lights)
	auditCampaign(root, id)

	-- What breaks.
	info(string.format("%d glass pane(s) will shatter", glassBreaks))
	for why, count in glassMiss do
		info(string.format("  %d Glass/Ice part(s) will NOT break: %s", count, why))
	end
	auditBarricades(root, id)
	auditWildWood(root, id)
	local destructibles = tagCounts.FL_Destructible or 0
	local destructibleFolder = DestructionConfig
		and findFolder(root, DestructionConfig.Destructible.FolderName)
	if destructibleFolder then
		destructibles += #destructibleFolder:GetChildren()
	end
	info(
		string.format(
			"%d designer destructible unit(s) (FL_Destructible tag or Destructibles folder)",
			destructibles
		)
	)
	info(
		string.format(
			"%d part(s)/model(s) named Ceiling/Celing/Roof/Wall, which nothing spawns on",
			neverStand
		)
	)

	for _, wanted in MapConfig.Indestructible do
		for _, descendant in descendants do
			if descendant.Name == wanted then
				ok(
					string.format(
						"%q found; it is anchored on load and no explosion can take it apart",
						wanted
					)
				)
				break
			end
		end
	end
end

-- ── run ─────────────────────────────────────────────────────────────────────

print(string.rep("=", 72))
print("[MapAudit] read-only; nothing in the place is changed")

local maps = collectMaps()
local present: { [string]: boolean } = {}
for _, model in maps do
	present[model.Name] = true
end
if ONLY == nil then
	for _, id in MapConfig.ids() do
		if not present[id] then
			warn(
				string.format(
					"  TODO  MapConfig lists %q but there is no model of that name in ServerStorage.%s",
					id,
					MapConfig.StorageFolder
				)
			)
			problems += 1
		end
	end
end
if #maps == 0 then
	warn(string.format("[MapAudit] no map models found in ServerStorage.%s", MapConfig.StorageFolder))
end

local okModels, whyModels = pcall(auditCampaignModels)
if not okModels then
	warn("[MapAudit] the Campaign models check stopped early: " .. tostring(whyModels))
end

for _, model in maps do
	local okAudit, err = pcall(auditMap, model)
	if not okAudit then
		warn(string.format("[MapAudit] %s: the audit stopped early: %s", model.Name, tostring(err)))
	end
end

print("")
print(string.format("[MapAudit] done: %d map(s), %d TODO line(s)", #maps, problems))
print(string.rep("=", 72))
