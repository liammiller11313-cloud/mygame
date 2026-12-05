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

	To audit one map, set ONLY to its name, e.g. local ONLY = "Clinton".
	CHECK_IMAGES asks Roblox who owns each vote-card image and whether it is an
	Image or a Decal (one web request per map). Set it to false to stay offline.
]]

local ONLY = nil -- nil = every map
local CHECK_IMAGES = true

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local MapConfig = config("MapConfig")
local PuzzleConfig = config("PuzzleConfig")
local EventConfig = config("EventConfig")
local DestructionConfig = config("DestructionConfig")
local BarricadeConfig = config("BarricadeConfig")
local GameModeConfig = config("GameModeConfig")
if not MapConfig then
	return
end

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

-- PuzzleService.findNamed: the puzzle folder's children first, then anything
-- anywhere in the map.
local function findNamed(scope: Instance?, root: Instance, wanted: string): Instance?
	if scope then
		for _, child in scope:GetChildren() do
			if matches(child.Name, wanted) then
				return child
			end
		end
	end
	for _, descendant in root:GetDescendants() do
		if matches(descendant.Name, wanted) then
			return descendant
		end
	end
	return nil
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

-- BarricadeService.qualifies, minus the "is it a destructible" clause, which is
-- checked separately below.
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

	local function need(wanted: string, label: string): Instance?
		local found = findNamed(folder, root, wanted)
		if found then
			ok(string.format("%s %q -> %s", label, wanted, found:GetFullName()))
		else
			todo(string.format("%s %q not found anywhere in %s", label, wanted, id))
		end
		return found
	end

	-- A prop the service prints on needs a PrimaryPart, or the text lands on
	-- whichever part the tree returns first.
	local function surfaceCheck(found: Instance?, what: string, suppliedLabelWins: boolean)
		if not found or not found:IsA("Model") or found.PrimaryPart then
			return
		end
		if suppliedLabelWins then
			local gui = found:FindFirstChildWhichIsA("SurfaceGui", true)
			if gui and gui:FindFirstChildWhichIsA("TextLabel", true) then
				return
			end
		end
		todo(
			string.format(
				"%q has no PrimaryPart, so its %s goes on whichever part comes first. Set PrimaryPart to the face you want it on.",
				found.Name,
				what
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
		local keypad = need(definition.keypad, "keypad")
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
			need(PuzzleConfig.generatorName(definition.generators, order), "generator")
		end
	elseif kind == PuzzleConfig.Kind.Fuses then
		for order = 1, definition.fuses.count do
			local box = need(PuzzleConfig.fuseName(definition.fuses, order), "fuse box")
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
			local beacon = need(PuzzleConfig.beaconName(definition.beacons, order), "beacon")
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
			local found = need(clue.object, string.format("clue %d", clue.order))
			surfaceCheck(found, "document text", true)
		end
	end

	local room: Instance? = nil
	if definition.gate then
		room = need(definition.gate.room, "loot room")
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
		if definition.loot.stockpile then
			need(definition.loot.stockpile.object, "cash pile")
		end
	end
end

local function auditEvents(root: Model, lightsInMap: number)
	if not EventConfig then
		return
	end
	local names = EventConfig.MapFolders
	local events = findFolder(root, names.Root)
	if not events then
		todo(
			string.format(
				"no %q folder: no Blackout, no Power Failure, no Supply Drop and NO Last Light extraction on this map",
				names.Root
			)
		)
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
	if not mains then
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
				"%s/%s holds %d part(s) and no PointLight/SpotLight/SurfaceLight, so a blackout turns nothing off",
				names.Root,
				names.Lights,
				mainParts
			)
		)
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
		todo(
			string.format(
				"no parts in %s/%s: no supply drops and NO Last Light extraction (the flare needs a pad)",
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
				'%d pad(s) have a default name; the radio reads the name out ("Drop is down near the %s"), so name each for its place',
				generic,
				"Part"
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
				if child:IsA("Model") or child:IsA("BasePart") then
					count += 1
				end
			end
			if count == 0 then
				todo(string.format("%q folder is empty", family.folderName))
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

	-- What breaks.
	info(string.format("%d glass pane(s) will shatter", glassBreaks))
	for why, count in glassMiss do
		info(string.format("  %d Glass/Ice part(s) will NOT break: %s", count, why))
	end
	if BarricadeConfig then
		local folder = findFolder(root, BarricadeConfig.FolderName)
		local wood = 0
		for _, part in partsOf(folder or root) do
			if folder then
				if part.Anchored and part.CanCollide then
					wood += 1
				end
			elseif isBarricadeWood(part) and not part:HasTag("FL_Destructible") then
				wood += 1
			end
		end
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
	end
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

for _, model in maps do
	local okAudit, err = pcall(auditMap, model)
	if not okAudit then
		warn(string.format("[MapAudit] %s: the audit stopped early: %s", model.Name, tostring(err)))
	end
end

print("")
print(string.format("[MapAudit] done: %d map(s), %d TODO line(s)", #maps, problems))
print(string.rep("=", 72))
