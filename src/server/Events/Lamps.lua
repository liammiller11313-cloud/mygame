--!nonstrict
--[[
	Lamps — the lights a blackout takes on a map whose Events folder has none.

	A plain module, not a service: nothing runs when it is required, so
	studio-scripts/MapAudit requires it read-only, the way it requires
	Campaign's ModelKit, and counts a map's lamps in Edit mode with `survey`:
	the same walk and the same filter, so the audit and a round cannot
	disagree about the rules. Support is its only caller in the game.

	── ONE LIST PER MAP, BUILT AT PREP ─────────────────────────────────────────
	Every Light object in the live map is written down once per map, by a walk
	that takes EventConfig.Fallback.SliceSize instances a frame and waits for
	the next frame between slices. It is started at the round's prep and when a
	map loads (Support.warm, from RandomEventDirector), never from the director's
	Heartbeat tick, and only one walk makes progress at a time: starting another
	(a new map) leaves the old one to find its generation stale and stop at its
	next slice. Until the list exists `ready` is false and Blackout is not
	offered. The same map stays loaded across rounds, so a replay pays nothing.

	The walk also notes the map's Events folder, the first Folder or Model of
	that name in the order Support's findFolder meets them, so Support can cache
	that answer instead of walking the whole map on every draw.

	── ONE FILTER, RUN AT USE ──────────────────────────────────────────────────
	`find` runs the filter over the list each time it is asked, and never
	yields: Blackout's supported() and its start() ask in the same tick and get
	the same answer, so no banner announces a blackout with nothing in it.
	Tags, attributes and parents are read then, not at the walk: Campaign tags
	its radio mast at prep, a puzzle tags its props when it arms, a lamp can be
	shot out. Only the fire test is worked out at the walk (a fire does not
	start or stop being one mid-round), because it needs a model's bounding box.
	`survey` (MapAudit's) runs the same walk unsliced and the same filter.

	What the filter takes is written out in EventConfig.Fallback's header. In
	short: a Light that is on, in a part or an attachment of the live map, not
	broken, not named FL_, not a fire, and with nothing from itself up to the
	map's root that is tagged to keep it (DENY_TAG), called "Finale Beacon"
	(the radio mast, in every mode) or an Events folder. Never by a puzzle's
	object names: "Door", "Gate" and "Light" would match half of every map.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local DestructionConfig = require(Shared.Config.DestructionConfig)
local EventConfig = require(Shared.Config.EventConfig)
local MapConfig = require(Shared.Config.MapConfig)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local Registry = require(Shared.Util.Registry)

local FALLBACK = EventConfig.Fallback
local EVENTS_FOLDER = EventConfig.MapFolders.Root
local MAST = CampaignConfig.Models.FinaleBeacon
local CAMPAIGN_FOLDER = CampaignConfig.Models.WorldFolder
local BROKEN = Attributes.Destruction.Broken

--[[ A tag anywhere from the light up to the map's root keeps it lit.
     DestructionConfig.ProtectedTags already lists the puzzle props, the
     pickups, the ammo crates, the level's markers and Campaign's props;
     the rest are Campaign's towers and mast and the person's own FL_KeepLit.
     Every PuzzleConfig key ending in Tag is read, so a new puzzle tag is
     covered the day it is added. ]]
local DENY_TAG: { [string]: boolean } = {}
for _, tag in DestructionConfig.ProtectedTags do
	DENY_TAG[tag] = true
end
for _, tag in
	{
		Attributes.LightTowerTag,
		Attributes.CampaignPropTag,
		Attributes.CampaignBeaconTag,
		Attributes.CampaignRedLightTag,
		Attributes.PickupTag,
		MapConfig.AmmoCrates.Tag,
		Attributes.KeepLitTag,
	}
do
	DENY_TAG[tag] = true
end
for key, value in PuzzleConfig do
	if typeof(key) == "string" and string.sub(key, -3) == "Tag" and typeof(value) == "string" then
		DENY_TAG[value] = true
	end
end
table.freeze(DENY_TAG)

local FIRE_WORD: { [string]: boolean } = {}
for _, word in FALLBACK.FireWords do
	FIRE_WORD[word] = true
	FIRE_WORD[word .. "s"] = true
	FIRE_WORD[word .. "es"] = true
end
local NOT_FIRE_AFTER: { [string]: boolean } = {}
for _, word in FALLBACK.NotFireAfter do
	NOT_FIRE_AFTER[word] = true
end

local Lamps = {}

-- The finished list for one map: { root, lights, fires, events }.
local built: any = nil
-- The map a walk is working through right now, and the stamp that walk holds.
local building: Instance? = nil
local generation = 0

-- Per name string: a name never changes what it folds to, so each is worked out once.
local mastNames: { [string]: boolean } = {}
local eventsNames: { [string]: boolean } = {}
local fireNames: { [string]: boolean } = {}

local function isMastName(name: string): boolean
	local known = mastNames[name]
	if known == nil then
		known = MapConfig.folderMatches(name, MAST)
		mastNames[name] = known
	end
	return known
end

local function isEventsName(name: string): boolean
	local known = eventsNames[name]
	if known == nil then
		known = MapConfig.folderMatches(name, EVENTS_FOLDER)
		eventsNames[name] = known
	end
	return known
end

--[[ Whether a name says fire: one of FireWords (or its plural) as a whole
     word, camelCase and digits split ("BonFire_2" is bon + fire), or the
     whole name run together ("Bon Fire" is bonfire). A fire word followed
     by one of NotFireAfter is a thing ABOUT fire, not one: "Fire Station",
     "Fire Exit", "Fire Alarm". Substrings never count: "Firestone" is not
     on fire. ]]
function Lamps.nameIsFire(name: string): boolean
	local known = fireNames[name]
	if known ~= nil then
		return known
	end
	local spaced = string.gsub(name, "(%l)(%u)", "%1 %2")
	local words = {}
	for word in string.gmatch(string.lower(spaced), "%a+") do
		table.insert(words, word)
	end
	local result = false
	for index, word in words do
		if FIRE_WORD[word] and not NOT_FIRE_AFTER[words[index + 1] or ""] then
			result = true
			break
		end
	end
	if not result and #words > 1 and FIRE_WORD[table.concat(words)] then
		result = true
	end
	fireNames[name] = result
	return result
end

--[[ The part a light shines from: its parent, or its attachment's part. Nil
     for a Light that sits in a Model or a Folder, which lights nothing. ]]
function Lamps.partOf(light: Instance): BasePart?
	local parent = light.Parent
	if parent and parent:IsA("BasePart") then
		return parent
	end
	if parent and parent:IsA("Attachment") then
		local holder = parent.Parent
		if holder and holder:IsA("BasePart") then
			return holder
		end
	end
	return nil
end

--[[ A part DestructionService has hidden (a lamp shot out). Its own answer
     when it is running, else the attribute it writes on every hidden part. ]]
function Lamps.isBroken(part: Instance): boolean
	local destruction = Registry.find("DestructionService")
	if destruction and typeof(destruction.isBroken) == "function" then
		local ok, broken = pcall(destruction.isBroken, destruction, part)
		if ok then
			return broken == true
		end
	end
	return part:GetAttribute(BROKEN) == true
end

local function hasDenyTag(node: Instance): boolean
	for _, tag in node:GetTags() do
		if DENY_TAG[tag] then
			return true
		end
	end
	return false
end

local function holdsFlame(instance: Instance): boolean
	return instance:FindFirstChildWhichIsA("Fire", true) ~= nil
		or instance:FindFirstChildWhichIsA("Smoke", true) ~= nil
		or instance:FindFirstChildWhichIsA("ParticleEmitter", true) ~= nil
end

-- The first Model above the part, short of the map's own root (which is no fixture).
local function nearestModel(part: Instance, root: Instance): Model?
	local node = part.Parent
	while node and node ~= root do
		if node:IsA("Model") then
			return node
		end
		node = node.Parent
	end
	return nil
end

--[[ A fire's light, which a power cut does not put out: the light's own part
     holds a Fire, Smoke or ParticleEmitter or is named for one, or its
     nearest Model is fixture-sized (FireModelSize) and holds one or is named
     for one. Only the part and that one model: a lamp model inside a "Fire
     Station" building is still a lamp, and so is a lamp hanging straight in a
     building called "Fire Dept", whose size says it is no campfire. `models`
     keeps each model's answer for the rest of the walk. ]]
local function isFire(light: Instance, root: Instance, models: { [Instance]: boolean }): boolean
	local part = Lamps.partOf(light)
	if not part then
		return false
	end
	if Lamps.nameIsFire(part.Name) or holdsFlame(part) then
		return true
	end
	local model = nearestModel(part, root)
	if not model then
		return false
	end
	local known = models[model]
	if known == nil then
		local ok, _, size = pcall(model.GetBoundingBox, model)
		known = ok
			and size ~= nil
			and math.max(size.X, size.Y, size.Z) <= FALLBACK.FireModelSize
			and (Lamps.nameIsFire(model.Name) or holdsFlame(model))
		models[model] = known
	end
	return known
end

--[[ The walk. Depth first, children in their own order, so the first Events
     folder it meets is the one root:GetDescendants() would list first. An
     Events folder is noted and not entered: nothing in it is ever the search's
     (an authored Lights folder is read by Support.lights directly).

     `pause` runs between slices of SliceSize instances and says whether to go
     on: Lamps.build's waits a frame and stops when the walk was overtaken
     (forget, or a newer walk) or the map went away meanwhile, and then this
     returns nil. Without one the whole map is walked at once, which only
     `survey` asks for, in Studio's Edit mode. ]]
local function walk(root: Instance, pause: (() -> boolean)?): any
	local slice = math.max(math.floor(FALLBACK.SliceSize), 1)
	local lights: { Instance } = {}
	local events: Instance? = nil
	local stack: { Instance } = {}
	local function push(node: Instance)
		local children = node:GetChildren()
		for index = #children, 1, -1 do
			table.insert(stack, children[index])
		end
	end

	push(root)
	local work = 0
	while #stack > 0 do
		local node = table.remove(stack) :: Instance
		if node.Parent ~= nil then
			if node:IsA("Light") then
				table.insert(lights, node)
			elseif (node:IsA("Folder") or node:IsA("Model")) and isEventsName(node.Name) then
				events = events or node
			else
				push(node)
			end
		end
		work += 1
		if pause and work % slice == 0 and not pause() then
			return nil
		end
	end

	-- The fire test, in slices too: it reads models' bounding boxes.
	local fires: { [Instance]: boolean } = {}
	local models: { [Instance]: boolean } = {}
	for index, light in lights do
		if light.Parent ~= nil and isFire(light, root, models) then
			fires[light] = true
		end
		if pause and index % slice == 0 and not pause() then
			return nil
		end
	end

	return { root = root, lights = lights, fires = fires, events = events }
end

--[[ Starts the list for `root` unless it is built or being built. `onDone`
     gets the root and its Events folder (or nil) once the list is whole. ]]
function Lamps.build(root: Instance?, onDone: ((Instance, Instance?) -> ())?)
	if not root or building == root or (built and built.root == root) then
		return
	end
	generation += 1
	local mine = generation
	building = root
	task.defer(function()
		local ok, result = pcall(walk, root, function(): boolean
			task.wait()
			return generation == mine and root.Parent ~= nil
		end)
		if generation ~= mine then
			return -- forgotten or overtaken: the newer state is not this walk's to touch
		end
		building = nil
		if not ok then
			warn("[RandomEvents] the light list for " .. root.Name .. " failed: " .. tostring(result))
			return
		end
		if not result then
			return
		end
		built = result
		if onDone then
			onDone(root, result.events)
		end
	end)
end

-- Everything known about the last map, and any walk still going stops at its next slice.
function Lamps.forget()
	generation += 1
	built = nil
	building = nil
end

function Lamps.ready(root: Instance?): boolean
	return root ~= nil and built ~= nil and built.root == root
end

function Lamps.isBuilding(root: Instance?): boolean
	return root ~= nil and building == root
end

-- How many Light objects the walk wrote down for `root`, or 0 before it has.
function Lamps.candidates(root: Instance?): number
	return if Lamps.ready(root) then #built.lights else 0
end

--[[ The filter, once over a walked list: every lamp a blackout would take
     right now. Never yields. One run shares each ancestor's verdict between
     every light under it, so four hundred ceiling lights in one building cost
     one walk up that building.

     `alsoKept` is MapAudit's alone (see `survey`): the things a round tags as
     it arms them, which in Edit mode carry no tag yet. The game never passes
     it. ]]
local function filter(list: any, root: Instance, alsoKept: { [Instance]: boolean }?): { Light }
	local out: { Light } = {}
	local campaign = Workspace:FindFirstChild(CAMPAIGN_FOLDER)
	local verdicts: { [Instance]: boolean } = {}

	-- Whether something from `node` up to the root keeps what is below it lit.
	-- Off the map altogether (no root above it) counts as kept.
	local function kept(node: Instance): boolean
		local known = verdicts[node]
		if known ~= nil then
			return known
		end
		local result: boolean
		if node == root then
			result = hasDenyTag(node)
		else
			local parent = node.Parent
			result = parent == nil
				or kept(parent)
				or hasDenyTag(node)
				or isMastName(node.Name)
				or ((node:IsA("Folder") or node:IsA("Model")) and isEventsName(node.Name))
				or (alsoKept ~= nil and alsoKept[node] == true)
		end
		verdicts[node] = result
		return result
	end

	for _, light in list.lights do
		if light.Parent == nil or not light.Enabled or list.fires[light] then
			continue
		end
		if string.sub(light.Name, 1, 3) == "FL_" then
			continue
		end
		local part = Lamps.partOf(light)
		if not part or Lamps.isBroken(part) then
			continue
		end
		if campaign and light:IsDescendantOf(campaign) then
			continue
		end
		if kept(light) then
			continue
		end
		table.insert(out, light)
	end
	return out
end

-- Every lamp a blackout would take right now; empty before the list for `root` is built.
function Lamps.find(root: Instance?): { Light }
	if not Lamps.ready(root) then
		return {}
	end
	return filter(built, root :: Instance, nil)
end

--[[ studio-scripts/MapAudit's count, in Edit mode, where no round has built
     a list: the same walk, all at once (the command bar has no frame to wait
     for), and the same filter, with `alsoKept` standing in for the tags a
     round adds as it arms (pickups, ammo crates, the puzzle's props). Returns
     the lamps and how many Light objects the walk found. Only reads. The game
     never calls it: a whole map walked in one go is the hitch the sliced
     build exists to avoid. ]]
function Lamps.survey(root: Instance, alsoKept: { [Instance]: boolean }?): ({ Light }, number)
	local list = walk(root, nil)
	return filter(list, root, alsoKept), #list.lights
end

return Lamps
