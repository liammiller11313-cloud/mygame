--!nonstrict
--[[
	Support — what every random event module needs and none of them should own.

	Two jobs: finding the objects a map offers an event, and the handful of
	services an event reaches for. Both are here rather than in each module
	because eight copies of "walk the map looking for a folder called Lights" is
	eight chances for one of them to fold a plural differently from the others.

	── THE MAP OFFERS, THE EVENT ASKS ──────────────────────────────────────────
	A map keeps what events need under one folder:

	    <Map>/Events/Lights
	    <Map>/Events/EmergencyLights
	    <Map>/Events/SupplyDrops

	Found by NAME, matched through MapConfig.folderMatches so case, spacing,
	punctuation and a trailing plural are all folded away — the same contract the
	medkits, the ammo crates, the vault props and the barricades already use. A
	map without one of these folders is not broken; the events that need it are
	simply never offered there, which is the whole point of the split.

	── AND WHEN IT HAS NO LIGHTS FOLDER ────────────────────────────────────────
	A blackout then takes the map's own lamps, found by the game (Lamps, and
	EventConfig.Fallback): `mains` is the one place that chooses, and an
	authored Events/Lights with a Light in it always wins. `lights` and
	`dropPoints` are exactly what they were, because Campaign's tower sites and
	helicopter landing read `dropPoints` and must never see anything else.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)

local Lamps = require(script.Parent.Lamps)
local ModelKit = require(script.Parent.Parent.Round.Campaign.ModelKit)

local FOLDERS = EventConfig.MapFolders
local FALLBACK = EventConfig.Fallback

--[[ What a supply drop keeps clear of: every light tower, and every other
     thing Campaign put up or borrowed (its props, the radio mast). Only
     Campaign sets either tag. And the workbench of a Classic or Campaign round
     (Round/GunBench), so in Versus this finds nothing. ]]
local KEPT_CLEAR = table.freeze({
	Attributes.LightTowerTag,
	Attributes.CampaignPropTag,
	Attributes.GunBenchTag,
})

--[[ The live map's Events folder, cached per map root while
     EventConfig.Fallback is on. NONE is the cached answer "this map has no
     Events folder": a miss is the expensive case (the whole map is walked to
     prove it), and it is the case on every map in the place today. Cleared
     when the map changes (forgetMap) or the root is not the one it was
     worked out for. An Events folder added during a play session is not seen
     until the map reloads; with Fallback off it is looked up on every call,
     as it always was. ]]
local NONE = table.freeze({})
local cachedRoot: Instance? = nil
local cachedEvents: any = nil

local Support = {}

--[[ One warning per problem per server, not one per round. These are authoring
     mistakes: the same folder is wrong every round until somebody fixes it, and
     seventeen copies of the message is how a log stops being read. ]]
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[RandomEvents] " .. message)
end

--[[ A named folder anywhere under `root`. Descendants rather than children
     because a designer's own organisation is theirs and the folder might be
     three deep. ]]
local function findFolder(root: Instance?, wanted: string): Instance?
	if not root then
		return nil
	end
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("Folder") or descendant:IsA("Model") then
			if MapConfig.folderMatches(descendant.Name, wanted) then
				return descendant
			end
		end
	end
	return nil
end

--[[ The live map, or nil. Every lookup below starts here, and nil is the honest
     answer during a swap rather than something to wait for. ]]
function Support.mapRoot(): Instance?
	local maps = Registry.find("MapService")
	return if maps then maps:getCurrentRoot() else nil
end

function Support.mapId(): string
	local maps = Registry.find("MapService")
	return if maps then maps:getCurrentId() else ""
end

--[[ The map's Events folder, which everything else hangs off. With
     EventConfig.Fallback off it is looked up fresh every time, as it always
     was. With it on it is cached per map ROOT, which answers the reason this
     used to give for not caching (the live map is destroyed on an unload, and
     an instance kept across that is a reference to nothing): a new root
     empties the cache, a cached folder must still be inside the root, and
     forgetMap clears it when MapService says the map changed. The list walk
     (warm) fills it at prep, so a draw never walks the map to find it. ]]
function Support.eventsFolder(): Instance?
	local root = Support.mapRoot()
	if not FALLBACK.Enabled then
		return findFolder(root, FOLDERS.Root)
	end
	if not root then
		return nil
	end
	if root ~= cachedRoot then
		cachedRoot = root
		cachedEvents = nil
	end
	local known = cachedEvents
	if known == NONE then
		return nil
	end
	if known and known.Parent ~= nil and known:IsDescendantOf(root) then
		return known
	end
	local found = findFolder(root, FOLDERS.Root)
	cachedEvents = if found then found else NONE
	return found
end

--[[ Forgets the map: the cached Events folder and the lamp list. MapService's
     mapChanged, through RandomEventDirector; the root check in eventsFolder
     catches a swap that has not been heard yet. ]]
function Support.forgetMap()
	cachedRoot = nil
	cachedEvents = nil
	Lamps.forget()
end

-- Whether the game's own lamp search is turned off here, and why; nil when it may run.
local function searchRefusal(): string?
	if not FALLBACK.Enabled then
		return "the game's own lamp search is off (EventConfig.Fallback.Enabled)"
	end
	if
		not FALLBACK.Versus
		and Workspace:GetAttribute(Attributes.Game.Mode) == GameModeConfig.Modes.Versus
	then
		return "the game's own lamp search is off in Versus (EventConfig.Fallback.Versus)"
	end
	if table.find(FALLBACK.SkipMaps, Support.mapId()) then
		return "this map is in EventConfig.Fallback.SkipMaps"
	end
	return nil
end

--[[ Starts the live map's lamp list, a slice a frame (see Lamps), unless it
     is built or being built. RandomEventDirector calls it at the round's prep
     and when a map loads, never from its tick. When the list is whole it fills
     the Events folder cache and says once, in the Output, what a blackout
     would take on this map. ]]
function Support.warm()
	if not FALLBACK.Enabled then
		return
	end
	local root = Support.mapRoot()
	if not root then
		return
	end
	Lamps.build(root, function(builtRoot: Instance, events: Instance?)
		if builtRoot ~= Support.mapRoot() then
			return
		end
		cachedRoot = builtRoot
		cachedEvents = if events then events else NONE
		print(string.format("[RandomEvents] %s: %s", builtRoot.Name, Support.mainsReport()))
	end)
end

--[[ The lights a Blackout or a Power Failure switches off, and whether they
     came from the game's own search (true) rather than the map's
     Events/Lights (false). An authored folder with at least one Light wins,
     in every mode and on every map. With EventConfig.Fallback on, nothing is
     offered until the map's list is built, so a draw never walks the map. ]]
function Support.mains(): ({ Light }, boolean)
	if not FALLBACK.Enabled then
		return Support.lights(FOLDERS.Lights), false
	end
	local root = Support.mapRoot()
	if not Lamps.ready(root) then
		return {}, false
	end
	local authored = Support.lights(FOLDERS.Lights)
	if #authored > 0 then
		return authored, false
	end
	if searchRefusal() then
		return {}, true
	end
	--[[ `lights` has just warned (once) that a Lights folder of bare parts
	     turns nothing off, which stopped being the whole story where the
	     search runs: it takes over. Said once, after it, so the Output is not
	     left wrong; and only past the refusal, because in Versus or on a
	     SkipMaps map that warning IS the whole story. ]]
	local events = Support.eventsFolder()
	if events and findFolder(events, FOLDERS.Lights) then
		warnOnce(
			"searchinstead:" .. Support.mapId(),
			"the map's Events/Lights has no Light objects, so Blackout and Power Failure use the game's "
				.. "own lamp search instead (EventConfig.Fallback) until it does"
		)
	end
	return Lamps.find(root), true
end

--[[ One sentence on what `mains` would give a blackout here and why: the
     list-built line in the Output, and the Studio test trigger's answer when
     it will not start one. ]]
function Support.mainsReport(): string
	local root = Support.mapRoot()
	if not root then
		return "no map is loaded"
	end
	if FALLBACK.Enabled and not Lamps.ready(root) then
		return "its light list is still being built (it takes a second or two at the round's prep)"
	end
	local authored = Support.lights(FOLDERS.Lights)
	if #authored > 0 then
		return string.format("Events/Lights holds %d light(s), and a blackout takes those", #authored)
	end
	local refusal = searchRefusal()
	if refusal then
		return "no Light in Events/Lights, and " .. refusal
	end
	local count = #Lamps.find(root)
	return string.format(
		"no Events/Lights; the game's own search finds %d lamp(s) a blackout would take, of %d Light object(s)%s",
		count,
		Lamps.candidates(root),
		if count >= FALLBACK.MinLamps
			then ""
			else string.format(
				", under MinLamps %d, so no Blackout or Power Failure here",
				FALLBACK.MinLamps
			)
	)
end

-- The part a light shines from (its parent, or its attachment's part), or nil.
function Support.lampPart(light: Instance): BasePart?
	return Lamps.partOf(light)
end

-- Whether DestructionService has this part broken (a lamp shot out).
function Support.isBroken(part: Instance): boolean
	return Lamps.isBroken(part)
end

--[[ Every light of a kind the map offers, or an empty list. Lights rather than
     parts: a designer points this at fixtures, and what a blackout turns off is
     the Light objects inside them — taking the PARTS away would delete the lamp
     posts along with the light. ]]
function Support.lights(kind: string): { Light }
	local events = Support.eventsFolder()
	local folder = findFolder(events, kind)
	local out: { Light } = {}
	if not folder then
		return out
	end
	local parts = 0
	for _, descendant in folder:GetDescendants() do
		if descendant:IsA("Light") then
			table.insert(out, descendant)
		elseif descendant:IsA("BasePart") then
			parts += 1
		end
	end

	--[[
		A folder of bare parts is the silent failure this event has.

		Only a Light can be switched — that is why the parts themselves are not
		collected, and why a designer who fills this folder with glowing NEON
		bricks gets a blackout that announces itself and turns nothing off. There
		is nothing to detect that at runtime except this, so it is said once, by
		name, where somebody can act on it.
	]]
	if #out == 0 and parts > 0 then
		warnOnce(
			"nolights:" .. kind,
			string.format(
				"the map's Events/%s folder has %d part(s) in it and no Light objects, "
					.. "so a blackout there would turn nothing off. Put a PointLight, "
					.. "SpotLight or SurfaceLight in each fixture.",
				kind,
				parts
			)
		)
	end
	return out
end

--[[ Every part a supply drop may land on. Parts rather than attachments so a
     designer can see where it will be from across the map. ]]
function Support.dropPoints(): { BasePart }
	local events = Support.eventsFolder()
	local folder = findFolder(events, FOLDERS.SupplyDrops)
	local out: { BasePart } = {}
	if not folder then
		return out
	end
	for _, descendant in folder:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(out, descendant)
		end
	end
	return out
end

--[[ The bounding box of every light tower, every other Campaign prop and the
     workbench standing right now (ModelKit.bounds: a model's box, a part's
     own, the box round a folder's parts). ]]
function Support.campaignBoxes(): { { frame: CFrame, size: Vector3 } }
	local boxes = {}
	local seen: { [Instance]: boolean } = {}
	for _, tag in KEPT_CLEAR do
		for _, instance in CollectionService:GetTagged(tag) do
			if not seen[instance] and instance.Parent ~= nil then
				seen[instance] = true
				local ok, frame, size = pcall(ModelKit.bounds, instance)
				if ok and frame and size then
					table.insert(boxes, { frame = frame, size = size })
				end
			end
		end
	end
	return boxes
end

-- How far `point` is from a box (0 inside it), however the box is turned.
function Support.boxDistance(point: Vector3, frame: CFrame, size: Vector3): number
	local offset = frame:PointToObjectSpace(point)
	local x = math.max(math.abs(offset.X) - size.X * 0.5, 0)
	local y = math.max(math.abs(offset.Y) - size.Y * 0.5, 0)
	local z = math.max(math.abs(offset.Z) - size.Z * 0.5, 0)
	return math.sqrt(x * x + y * y + z * z)
end

--[[ The sky. Every weather event drives it and none of them writes to Lighting:
     see AtmosphereService.setWeather, where a grade is a request that eases in
     and out rather than a value that has to be put back. ]]
function Support.setWeather(grade: string?)
	local atmosphere = Registry.find("AtmosphereService")
	if atmosphere and typeof(atmosphere.setWeather) == "function" then
		atmosphere:setWeather(grade)
	end
end

--[[ A sound, played for everybody, at a point or on a part. Silently does
     nothing without an AudioService, because a missing announcement must never
     be the thing that stops an event running. ]]
function Support.play(key: string, where: any)
	local audio = Registry.find("AudioService")
	if audio then
		audio:play("Event", key, where)
	end
end

--[[ The game's own voice, through the one service that owns it. RoundService is
     the sole producer of Subtitle — its header says so — and an event with
     something to say asks rather than firing the remote itself. ]]
function Support.say(speaker: string, text: string, duration: number?)
	local round = Registry.find("RoundService")
	if round and typeof(round.announce) == "function" then
		round:announce(speaker, text, duration)
	end
end

--[[ Roughly where the team is, for anything that has to happen NEAR them rather
     than at a fixed point. Nil when nobody is up, which is a real answer: an
     event that needs a team has no business running without one. ]]
function Support.teamCentre(): Vector3?
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getSurvivorCharacters) ~= "function" then
		return nil
	end
	local total, count = Vector3.zero, 0
	for _, character in survivors:getSurvivorCharacters() do
		local root = character.PrimaryPart or character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			total += root.Position
			count += 1
		end
	end
	return if count > 0 then total / count else nil
end

--[[ Whether this player is one of the people doing what the radio asks for: in the round, whatever
     state it has left them in. The dead wait for a breather and are paid with
     everybody else, and so is somebody whose connection dropped, who is back and
     waiting for theirs: what they did before it is in the count. Somebody who
     walked out to the menu is not, and neither is somebody who has only been
     watching. ]]
function Support.isTakingPart(player: Player): boolean
	if player:GetAttribute(Attributes.Player.LeftMatch) == true then
		return false
	end
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getState) ~= "function" then
		return false
	end
	if survivors:getState(player) ~= Enums.SurvivorState.Spectating then
		return true
	end
	local round = Registry.find("RoundService")
	return round ~= nil and typeof(round.isComingBack) == "function" and round:isComingBack(player)
end

return Support
