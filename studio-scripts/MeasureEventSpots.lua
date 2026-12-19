--!nonstrict
--[[
	MeasureEventSpots — READ-ONLY. Paste into the Studio command bar (Edit mode
	is fine), or run it through the Studio MCP. It writes no property, parent,
	tag or attribute and creates no instance: it reads the maps and prints.

	Per map (ServerStorage.Maps, plus Workspace.Maps and Workspace.CurrentMap if
	a map sits there) it prints what a random-event fallback would have to work
	with on a map that has no Events folder:
	  * Light objects by class, on/off, shadows, and where they sit: the top 15
	    parent models, the top 15 groups under the map, how many are in
	    lamp-like / sign-like / fire-like models, how many are red, and how many
	    sit inside item folders, ammo crates, puzzle props, the radio mast or an
	    Events folder (the ones a fallback blackout would leave on)
	  * the FL_ tags the spot finder reads, the route length, map items, ammo
	    crates, spawn points, and how many candidate spots lie in the supply
	    drop band (60-220 studs) and the flare band (80-320) from the start
	  * how long one full walk of the map takes: what each event draw pays today
	    on a map with no Events folder (up to three walks per draw)
	  * how many candidate spots have no part overhead within 40 studs (the Last
	    Light searchlight sits 36 up). Worked out from part boxes, because no ray
	    reaches ServerStorage: close, not exact.
]]

local ONLY = nil -- nil = every map, or a name such as "Clinton"
local TOP = 15
local SKY_SAMPLES = 40 -- spots tested for a roof overhead; 0 skips it (the slowest part)
local SKY_HEIGHT = 40
local DROP_BAND = { 60, 220 }
local FLARE_BAND = { 80, 320 }

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

-- ── the game's own names, when Rojo has synced them (read-only requires) ──────

local function config(name)
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local folder = shared and shared:FindFirstChild("Config")
	local module = folder and folder:FindFirstChild(name)
	if not (module and module:IsA("ModuleScript")) then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok then result else nil
end

local MapConfig = config("MapConfig")
local PuzzleConfig = config("PuzzleConfig")
local EventConfig = config("EventConfig")

-- MapConfig.folderMatches' fold: case, spaces, punctuation and one trailing "s".
local function fold(name)
	local folded = string.lower((string.gsub(tostring(name), "[^%w]", "")))
	if #folded > 1 and string.sub(folded, -1) == "s" then
		folded = string.sub(folded, 1, -2)
	end
	return folded
end

-- "Generator 3" -> "generator", "Fuse Box_2" -> "fusebox": a numbered set's base name.
local function baseFold(name)
	local stem = string.match(tostring(name), "^(.-)[%s%p]*%d+[%s%p]*$")
	return fold(if stem and stem ~= "" then stem else name)
end

local ITEM_FOLDERS = {}
if MapConfig and MapConfig.MapItems then
	for _, family in MapConfig.MapItems do
		ITEM_FOLDERS[fold(family.folderName)] = true
	end
else
	for _, name in
		{ "Medkits", "Pain Pills", "Adrenaline Shots", "Molotovs", "Pipe Bombs", "Hazardous Wastes" }
	do
		ITEM_FOLDERS[fold(name)] = true
	end
end
local CRATE_FOLDER =
	fold(MapConfig and MapConfig.AmmoCrates and MapConfig.AmmoCrates.FolderName or "Ammo Crate")
local EVENTS_FOLDER = fold(EventConfig and EventConfig.MapFolders and EventConfig.MapFolders.Root or "Events")
local BEACON = fold("Finale Beacon")

local LAMP_WORDS = {
	"lamp",
	"lantern",
	"bulb",
	"fixture",
	"chandelier",
	"sconce",
	"flood",
	"fluorescent",
	"streetlight",
	"lightpost",
	"neon",
	"spotlight",
	"ceilinglight",
}
local SIGN_WORDS = { "sign", "billboard", "exit" }
local FIRE_WORDS = { "fire", "flame", "torch", "candle", "bonfire", "barrel", "brazier", "burn" }

local function anyWord(folded, words)
	for _, word in words do
		if string.find(folded, word, 1, true) then
			return true
		end
	end
	return false
end

-- Every object name the map's puzzle reads (keypad, door, room, clue objects, fuses, beacons...).
local NAME_KEYS = { object = true, room = true, door = true, keypad = true, target = true }
-- Bare words a puzzle may use ("Door", "Gate") match every door or gate on the map, and "Light" every
-- folder of lamps, so they never count as a puzzle's name here (DestructionService leaves them out too).
local GENERIC_NAMES = { door = true, gate = true, light = true }
local function puzzleNames(mapId)
	local names, rooms = {}, {}
	local definition = nil
	if PuzzleConfig and typeof(PuzzleConfig.forMap) == "function" then
		local ok, found = pcall(PuzzleConfig.forMap, mapId)
		definition = if ok then found else nil
	end
	local function visit(value, depth)
		if typeof(value) ~= "table" or depth > 6 then
			return
		end
		for key, inner in value do
			if typeof(inner) == "string" and NAME_KEYS[key] and not GENERIC_NAMES[baseFold(inner)] then
				names[baseFold(inner)] = true
				if key == "room" then
					rooms[fold(inner)] = true
				end
			elseif key == "aliases" and typeof(inner) == "table" then
				for _, alias in inner do
					if typeof(alias) == "string" and not GENERIC_NAMES[baseFold(alias)] then
						names[baseFold(alias)] = true
					end
				end
			elseif typeof(inner) == "table" then
				visit(inner, depth + 1)
			end
		end
	end
	visit(definition, 0)
	return names, rooms
end

-- ── helpers ──────────────────────────────────────────────────────────────────

local function collectMaps()
	local found, seen = {}, {}
	local function take(model)
		if model:IsA("Model") and not seen[model] and (ONLY == nil or model.Name == ONLY) then
			seen[model] = true
			table.insert(found, model)
		end
	end
	for _, container in { ServerStorage:FindFirstChild("Maps"), Workspace:FindFirstChild("Maps") } do
		if container then
			for _, child in container:GetChildren() do
				take(child)
			end
		end
	end
	local live = Workspace:FindFirstChild("CurrentMap")
	if live then
		for _, child in live:GetChildren() do
			take(child)
		end
	end
	return found
end

local function tally(counts, key)
	counts[key] = (counts[key] or 0) + 1
end

local function topOf(counts, limit)
	local rows = {}
	for key, count in counts do
		table.insert(rows, { key = key, count = count })
	end
	table.sort(rows, function(a, b)
		if a.count == b.count then
			return a.key < b.key
		end
		return a.count > b.count
	end)
	local out = {}
	for index = 1, math.min(limit, #rows) do
		table.insert(out, string.format("%s x%d", rows[index].key, rows[index].count))
	end
	return table.concat(out, ", ")
end

local function tagged(tag, root)
	local out = {}
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsA("BasePart") and instance:IsDescendantOf(root) then
			table.insert(out, instance)
		end
	end
	return out
end

local function positionOf(instance)
	if instance:IsA("BasePart") then
		return instance.Position
	end
	if instance:IsA("Model") then
		local primary = instance.PrimaryPart or instance:FindFirstChildWhichIsA("BasePart", true)
		if primary then
			return primary.Position
		end
	end
	return nil
end

-- A part's world-aligned box, however it is turned.
local function boxOf(part)
	local frame, half = part.CFrame, part.Size / 2
	local right, up, look = frame.RightVector, frame.UpVector, frame.LookVector
	local reach = Vector3.new(
		math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z,
		math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(look.Y) * half.Z,
		math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
	)
	return frame.Position - reach, frame.Position + reach
end

-- ── one map ──────────────────────────────────────────────────────────────────

local summary = {}

local function measure(root)
	local id = root.Name
	print("")
	print(string.format("── %s (%s) ──", id, root:GetFullName()))

	-- What one event draw pays today with no Events folder: a full walk per supported() call.
	local started = os.clock()
	local descendants = root:GetDescendants()
	local walkMs = (os.clock() - started) * 1000
	started = os.clock()
	local again = root:GetDescendants()
	local events = nil
	local containers = 0
	for _, descendant in again do
		if descendant:IsA("Folder") or descendant:IsA("Model") then
			containers += 1
			if not events and fold(descendant.Name) == EVENTS_FOLDER then
				events = descendant
			end
		end
	end
	local lookupMs = (os.clock() - started) * 1000

	local okBox, _, size = pcall(function()
		return root:GetBoundingBox()
	end)
	print(
		string.format(
			"  %s; %d descendants (%d Folder/Model); GetDescendants %.1f ms, an Events lookup %.1f ms (today: up to 3 per event draw on a map without one)",
			if okBox and size
				then string.format("%.0f x %.0f x %.0f studs", size.X, size.Y, size.Z)
				else "size unknown",
			#descendants,
			containers,
			walkMs,
			lookupMs
		)
	)
	if events then
		local kinds = {}
		for _, child in events:GetChildren() do
			local lights, parts = 0, 0
			for _, inner in child:GetDescendants() do
				if inner:IsA("Light") then
					lights += 1
				elseif inner:IsA("BasePart") then
					parts += 1
				end
			end
			table.insert(kinds, string.format("%s (%d light(s), %d part(s))", child.Name, lights, parts))
		end
		print(
			"  Events folder: "
				.. events:GetFullName()
				.. " -> "
				.. (if #kinds > 0 then table.concat(kinds, "; ") else "empty")
		)
	else
		print("  Events folder: none")
	end

	-- ── lights ──
	local names, rooms = puzzleNames(id)
	local byClass, byModel, byGroup = {}, {}, {}
	local total, off, shadows, mute = 0, 0, 0, 0
	local lamp, sign, fire, red, beacon = 0, 0, 0, 0, 0
	local gameNamed, inItems, inPuzzle, inEvents = 0, 0, 0, 0
	local take = 0
	for _, light in descendants do
		if not light:IsA("Light") then
			continue
		end
		total += 1
		tally(byClass, light.ClassName)
		if not light.Enabled then
			off += 1
		end
		if light.Shadows then
			shadows += 1
		end
		local parent = light.Parent
		local emits = parent ~= nil and (parent:IsA("BasePart") or parent:IsA("Attachment"))
		if not emits then
			mute += 1
		end

		local isLamp, isSign, isFire = false, false, false
		local items, puzzle, inside, mast = false, false, false, false
		local nearestModel, group = nil, nil
		local node = parent
		while node and node ~= root do
			local folded = fold(node.Name)
			if not nearestModel and node:IsA("Model") then
				nearestModel = node.Name
			end
			if node.Parent == root then
				group = node.Name
			end
			isLamp = isLamp or anyWord(folded, LAMP_WORDS)
			isSign = isSign or anyWord(folded, SIGN_WORDS)
			isFire = isFire or anyWord(folded, FIRE_WORDS)
			items = items or ITEM_FOLDERS[folded] == true or folded == CRATE_FOLDER
			puzzle = puzzle or names[baseFold(node.Name)] == true
			inside = inside or folded == EVENTS_FOLDER
			mast = mast or folded == BEACON
			node = node.Parent
		end
		if parent and parent:FindFirstChildWhichIsA("Fire") then
			isFire = true
		end
		local named = string.sub(light.Name, 1, 3) == "FL_"
		local color = light.Color
		local isRed = color.R >= 0.6 and color.G <= 0.4 and color.B <= 0.4

		tally(byModel, nearestModel or ("(part) " .. (if parent then parent.Name else "?")))
		tally(byGroup, group or "(directly in the map)")
		if isLamp then
			lamp += 1
		end
		if isSign then
			sign += 1
		end
		if isFire then
			fire += 1
		end
		if isRed then
			red += 1
		end
		if mast then
			beacon += 1
		end
		if named then
			gameNamed += 1
		end
		if items then
			inItems += 1
		end
		if puzzle then
			inPuzzle += 1
		end
		if inside then
			inEvents += 1
		end
		if emits and not (named or items or puzzle or inside or isFire) then
			take += 1
		end
	end

	print(
		string.format(
			"  lights: %d (%s); off %d; shadows on %d; not in a part or attachment (emit nothing) %d",
			total,
			topOf(byClass, 3),
			off,
			shadows,
			mute
		)
	)
	print(
		string.format(
			"    a fallback blackout would take about %d; left on: %d game-named (FL_), %d in item/crate folders, %d in puzzle props, %d in an Events folder, %d fire-like",
			take,
			gameNamed,
			inItems,
			inPuzzle,
			inEvents,
			fire
		)
	)
	print(
		string.format(
			"    lamp-like %d, sign-like %d, fire-like %d, red %d (emergency candidates), inside a Finale Beacon %d (left on in Campaign)",
			lamp,
			sign,
			fire,
			red,
			beacon
		)
	)
	if total > 0 then
		print("    top parent models: " .. topOf(byModel, TOP))
		print("    top groups under the map: " .. topOf(byGroup, TOP))
	end

	-- ── tags, route, items, crates, spawns ──
	local pads = tagged("FL_ItemSpawn", root)
	local flow = tagged("FL_FlowNode", root)
	local spawnNodes = tagged("FL_SpawnNode", root)
	local survivorSpawns = tagged("FL_SurvivorSpawn", root)
	table.sort(flow, function(a, b)
		local left = tonumber(a:GetAttribute("FL_Order")) or math.huge
		local right = tonumber(b:GetAttribute("FL_Order")) or math.huge
		if left == right then
			return a.Name < b.Name
		end
		return left < right
	end)
	local route = 0
	for index = 1, #flow - 1 do
		route += (flow[index + 1].Position - flow[index].Position).Magnitude
	end
	local padNames = {}
	for _, pad in pads do
		tally(padNames, pad.Name)
	end
	print(
		string.format(
			"  tags: FL_ItemSpawn %d, FL_FlowNode %d (route %.0f studs), FL_SpawnNode %d, FL_SurvivorSpawn %d",
			#pads,
			#flow,
			route,
			#spawnNodes,
			#survivorSpawns
		)
	)
	if #pads > 0 then
		print("    pad names: " .. topOf(padNames, 8))
	end

	local itemSpots, crateSpots, itemCounts = {}, {}, {}
	local spawnLocations = {}
	for _, descendant in descendants do
		if descendant:IsA("SpawnLocation") then
			table.insert(spawnLocations, descendant)
		end
		if descendant:IsA("Folder") or descendant:IsA("Model") then
			local folded = fold(descendant.Name)
			local isItems, isCrates = ITEM_FOLDERS[folded] == true, folded == CRATE_FOLDER
			if isItems or isCrates then
				local count = 0
				for _, child in descendant:GetChildren() do
					local where = positionOf(child)
					if where then
						count += 1
						table.insert(
							if isItems then itemSpots else crateSpots,
							{ position = where, instance = child }
						)
					end
				end
				itemCounts[descendant.Name] = (itemCounts[descendant.Name] or 0) + count
			end
		end
	end
	local itemLine = {}
	for name, count in itemCounts do
		table.insert(itemLine, string.format("%s %d", name, count))
	end
	table.sort(itemLine)
	print(
		string.format(
			"  item and crate folders: %s; SpawnLocations %d",
			if #itemLine > 0 then table.concat(itemLine, ", ") else "none",
			#spawnLocations
		)
	)

	-- ── candidate spots ──
	local spots = {}
	for _, node in flow do
		table.insert(spots, { position = node.Position, source = "flow", instance = node })
	end
	for _, pad in pads do
		table.insert(spots, { position = pad.Position, source = "pad", instance = pad })
	end
	for _, entry in itemSpots do
		table.insert(spots, { position = entry.position, source = "item", instance = entry.instance })
	end
	for _, entry in crateSpots do
		table.insert(spots, { position = entry.position, source = "crate", instance = entry.instance })
	end

	local looted = 0
	for _, spot in spots do
		local node = spot.instance
		while node and node ~= root do
			if rooms[fold(node.Name)] then
				looted += 1
				break
			end
			node = node.Parent
		end
	end

	local start = (survivorSpawns[1] and survivorSpawns[1].Position)
		or (spawnLocations[1] and spawnLocations[1].Position)
		or root:GetPivot().Position
	local inDrop, inFlare, widest = 0, 0, 0
	for index, spot in spots do
		local distance = (spot.position - start).Magnitude
		if distance >= DROP_BAND[1] and distance <= DROP_BAND[2] then
			inDrop += 1
		end
		if distance >= FLARE_BAND[1] and distance <= FLARE_BAND[2] then
			inFlare += 1
		end
		if index <= 400 then
			for other = index + 1, math.min(#spots, 400) do
				widest = math.max(widest, (spot.position - spots[other].position).Magnitude)
			end
		end
	end
	print(
		string.format(
			"  candidate spots: %d (flow %d, pads %d, items %d, crates %d); %d inside a puzzle loot room; widest spread %.0f studs",
			#spots,
			#flow,
			#pads,
			#itemSpots,
			#crateSpots,
			looted,
			widest
		)
	)
	print(
		string.format(
			"    from the start: %d at %d-%d studs (drop band), %d at %d-%d (flare band)",
			inDrop,
			DROP_BAND[1],
			DROP_BAND[2],
			inFlare,
			FLARE_BAND[1],
			FLARE_BAND[2]
		)
	)

	-- ── open sky over the spots (part boxes, not rays) ──
	local sky, tested = 0, 0
	if SKY_SAMPLES > 0 and #spots > 0 then
		local roofs = {}
		for _, part in descendants do
			if part:IsA("BasePart") and part.Transparency < 0.9 then
				local low, high = boxOf(part)
				if (high.X - low.X) * (high.Z - low.Z) >= 4 then
					table.insert(roofs, { low = low, high = high, part = part })
				end
			end
		end
		local step = math.max(1, math.floor(#spots / SKY_SAMPLES))
		for index = 1, #spots, step do
			if tested >= SKY_SAMPLES then
				break
			end
			local spot = spots[index]
			local at = spot.position
			tested += 1
			local covered = false
			for _, roof in roofs do
				--[[ Anything whose box reaches into the column from 3 to SKY_HEIGHT
				     studs over the spot: a roof slab, or a one-piece building shell
				     the spot stands inside. Not the spot's own part or model. ]]
				if
					roof.high.Y > at.Y + 3
					and roof.low.Y < at.Y + SKY_HEIGHT
					and at.X >= roof.low.X
					and at.X <= roof.high.X
					and at.Z >= roof.low.Z
					and at.Z <= roof.high.Z
					and roof.part ~= spot.instance
					and not roof.part:IsDescendantOf(spot.instance)
				then
					covered = true
					break
				end
			end
			if not covered then
				sky += 1
			end
		end
		print(
			string.format(
				"    open sky over %d of %d sampled spots (no part box within %d studs overhead)",
				sky,
				tested,
				SKY_HEIGHT
			)
		)
	end

	table.insert(
		summary,
		string.format(
			"%-12s lights %4d (take ~%d, red %d) | pads %3d flow %3d items %3d crates %2d | drop band %3d flare band %3d | sky %d/%d | walk %.1f ms",
			id,
			total,
			take,
			red,
			#pads,
			#flow,
			#itemSpots,
			#crateSpots,
			inDrop,
			inFlare,
			sky,
			tested,
			lookupMs
		)
	)
end

print(string.rep("=", 72))
print("[MeasureEventSpots] read-only; nothing in the place is changed")
local maps = collectMaps()
if #maps == 0 then
	warn("[MeasureEventSpots] no map models in ServerStorage.Maps, Workspace.Maps or Workspace.CurrentMap")
end
for _, root in maps do
	local ok, err = pcall(measure, root)
	if not ok then
		warn(string.format("[MeasureEventSpots] %s: stopped early: %s", root.Name, tostring(err)))
	end
end
print("")
print("[MeasureEventSpots] summary")
for _, line in summary do
	print("  " .. line)
end
print(string.rep("=", 72))
