--!nonstrict
--[[
	MapService — loading, unloading and swapping maps.

	The whole design goal here is that the swap between rounds is FAST, because
	it happens while eight people are staring at a scoreboard waiting for it.
	Three things make it fast:

	  1. MAPS LIVE IN ServerStorage, ASSEMBLED. Nothing is built at swap time; the
	     replacement already exists as a finished model. Loading is one reparent.

	  2. THE LIVE MAP IS A CLONE, NEVER THE ORIGINAL. Unloading destroys the
	     clone rather than trying to put a mutated map back — a map that has been
	     shot at, set on fire and had its crates emptied is not something you want
	     to reuse, and repairing it would cost more than rebuilding it.

	  3. THE CLONE IS PREPARED IN ADVANCE. `prewarm` clones the next map into
	     ServerStorage while the previous round is still running, so the swap
	     itself is a reparent of an already-cloned model. That turns a visible
	     hitch into an imperceptible one.

	Everything that reads the map — LevelService's flow spline, the Director's
	spawn nodes, the ammo crates — rebuilds from tags after `mapChanged` fires.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)

local RedCross = require(script.Parent.RedCross)

local MapService = {}

MapService.mapChanged = Signal.new() -- (mapId: string, root: Model)

local serviceTrove = Trove.new()
local currentId = ""
local currentRoot: Model? = nil
local prewarmed: { [string]: Model } = {}

local PREWARM_FOLDER = "FL_Prewarm"

--[[
	A map's own sky and its own music.

	Both are things a level author naturally drops INSIDE their map model, and
	both do absolutely nothing there:

	  * Roblox only renders a Sky parented to Lighting. One sitting in a Model in
	    Workspace is inert — no error, no warning, no sky. It is the single most
	    confusing thing about authoring a map, because everything looks right in
	    the explorer.
	  * A Sound plays, but the client only looks for a map's track under
	    SoundService (MusicController), and every other sound in a map is its
	    ambience (`load`, below). Music left in the map would play on through a
	    Tank's theme, and answer to the wrong volume setting.

	So both are lifted out on load and put where the engine expects them, and
	both are put back exactly as they were on unload.

	── HOW ONE IS RECOGNISED ───────────────────────────────────────────────────
	A DIRECT child of the map model, and nothing deeper. That is not a shortcut,
	it is the distinction itself: a Sound attached to a part is positional
	ambience that belongs to that part and must stay there, and a Sound hanging
	off the model root is 2D by definition — it is already global, so it can only
	have been authored as the map's own track. Same for a Sky, which has nowhere
	else meaningful to be.

	No naming convention, deliberately. "CrossroadsSky" and "Crossroads Music"
	are perfectly good names and so is anything else somebody picks; a rule that
	depended on the words would fail silently the first time it did not.
]]
local AMBIENCE_STASH = "FL_DisplacedSky"

--[[ What we put into Lighting and SoundService, so unload can take it back out
     again. The map clone is destroyed wholesale, and these two are no longer
     inside it by then — without holding them they would simply leak. ]]
local installedSky: Sky? = nil
local installedMusic: Sound? = nil

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[MapService] " .. message)
end

local function storage(): Folder
	local existing = ServerStorage:FindFirstChild(MapConfig.StorageFolder)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = MapConfig.StorageFolder
	created.Parent = ServerStorage
	return created
end

local function prewarmFolder(): Folder
	local existing = ServerStorage:FindFirstChild(PREWARM_FOLDER)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = PREWARM_FOLDER
	created.Parent = ServerStorage
	return created
end

local function liveFolder(): Folder
	local existing = Workspace:FindFirstChild(MapConfig.LiveFolder)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = MapConfig.LiveFolder
	created.Parent = Workspace
	return created
end

--[[
	Everything in a supplied map that must not come into the world with it.

	The same argument PlaceholderFactory makes about rigs, for the same reason: a
	map downloaded from the Toolbox is somebody else's code, and a Script inside
	it runs on OUR server with full permissions the moment it is parented. It does
	not have to be malicious to be a problem — the Zombieville build shipped with
	a `GM.Script` whose first line waits forever on a child that does not exist,
	which is a thread hung for the life of the server.

	Deliberately NARROWER than the rig rule. That one also strips Sounds, because
	forty-six rigs each carrying a looping moan blows the voice budget on its own;
	a map's sounds are authored ambience and are left alone. What goes is
	behaviour that either endangers the server or competes with a system this game
	already owns:

	  * every kind of script — the security case, and the hang above
	  * ProximityPrompt and ClickDetector — the game has its own interact system,
	    and a second one on the same geometry is a prompt the player can press
	    that nothing is listening to
]]
local MAP_STRIPPED = { "LuaSourceContainer", "ProximityPrompt", "ClickDetector" }

local function sanitise(root: Instance, mapId: string)
	local removed = 0
	local names: { string } = {}

	for _, descendant in root:GetDescendants() do
		for _, className in MAP_STRIPPED do
			if descendant:IsA(className) then
				if #names < 6 then
					--[[ ClassName as well as path. The first run reported
					     "PackageLink, TextureConfiguration", which reads as though
					     it removed something it should not have, and the line gave
					     no way to tell whether those were genuinely scripts or a
					     class that inherits from one. The class name answers that
					     without another playtest. ]]
					table.insert(
						names,
						string.format("%s (%s)", descendant:GetFullName(), descendant.ClassName)
					)
				end
				descendant:Destroy()
				removed += 1
				break
			end
		end
	end

	--[[ Printed rather than silent. Somebody who put a script in their map on
	     purpose should find out from the game rather than from it not working,
	     and the names are what turn "something was removed" into "that one". ]]
	if removed > 0 then
		print(
			string.format(
				"[MapService] stripped %d script/prompt instance(s) from %s: %s%s",
				removed,
				mapId,
				table.concat(names, ", "),
				if removed > #names then string.format(" (+%d more)", removed - #names) else ""
			)
		)
	end
end

--[[
	Finds a map's source model.

	Also looks in Workspace.Maps, because that is where a level designer
	naturally leaves one while building it. A map found there is MOVED into
	ServerStorage rather than copied: leaving the original in Workspace would
	mean the world contains two of every map, which is both a rendering cost and
	a very confusing thing to debug.
]]
local function findSource(mapId: string): Model?
	local store = storage()
	local direct = store:FindFirstChild(mapId)
	if direct and direct:IsA("Model") then
		return direct
	end

	local workspaceMaps = Workspace:FindFirstChild(MapConfig.StorageFolder)
	if workspaceMaps then
		local stray = workspaceMaps:FindFirstChild(mapId)
		if stray and stray:IsA("Model") then
			stray.Parent = store
			print(
				string.format(
					"[MapService] moved map %q out of Workspace.Maps into ServerStorage.Maps",
					mapId
				)
			)
			return stray
		end
	end

	return nil
end

--[[ Clones a map ahead of time so the swap itself is a reparent. Safe to call
     repeatedly; a map already prepared is left alone. ]]
function MapService:prewarm(mapId: string): boolean
	if mapId == "" or prewarmed[mapId] then
		return prewarmed[mapId] ~= nil
	end
	local source = findSource(mapId)
	if not source then
		return false
	end
	local clone = source:Clone()
	clone.Name = mapId
	clone.Parent = prewarmFolder()
	prewarmed[mapId] = clone
	return true
end

function MapService:getCurrentId(): string
	return currentId
end

function MapService:getCurrentRoot(): Model?
	return currentRoot
end

--[[ Every map id that actually has a model behind it. The vote only ever offers
     these, so a roster entry with no model can never win and strand a round. ]]
function MapService:getAvailableIds(): { string }
	local available = {}
	for _, id in MapConfig.ids() do
		if findSource(id) then
			table.insert(available, id)
		end
	end
	return available
end

--[[ Where a sky that was already in Lighting waits out the round. Parked rather
     than destroyed: it is the place's own sky, not ours, and a map that borrows
     the view has to give it back. ]]
local function skyStash(): Folder
	local existing = ServerStorage:FindFirstChild(AMBIENCE_STASH)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = AMBIENCE_STASH
	folder.Parent = ServerStorage
	return folder
end

--[[ Lifts a map's sky and music out of the model and into the services that can
     actually use them. See the note on AMBIENCE_STASH for why either has to
     move at all. ]]
--[[ The attribute that says "this Sound is the map's". Declared here because
     this is the only thing that sets it; MusicController reads the same string
     from MapConfig so the two cannot drift. ]]
local MAP_MUSIC_ATTRIBUTE = MapConfig.MusicAttribute

local function installAmbience(clone: Model, definition: any)
	for _, child in clone:GetChildren() do
		if child:IsA("Sky") and not installedSky then
			--[[ Anything already up there steps aside first. Two Skies in Lighting
			     is not a blend, it is a coin toss — and the one that wins is not
			     the map's. ]]
			for _, existing in Lighting:GetChildren() do
				if existing:IsA("Sky") then
					existing.Parent = skyStash()
				end
			end
			child.Parent = Lighting
			installedSky = child
		elseif child:IsA("Sound") and not installedMusic then
			--[[ Looped without asking. A background track that plays once and
			     stops leaves the rest of a seventeen-minute round in silence,
			     which is never what a map's music was for. ]]
			child.Looped = true

			--[[ And scaled, when the map asks for it. Volume used to be left
			     exactly as authored on the argument that the mix was the author's
			     decision — which is right in isolation and wrong in a round: a
			     track written on its own has never been heard under a horde, a
			     Tank and thirty gunshots. MapConfig.musicVolume is where that gets
			     reconciled, as a SCALE, so the author's own choices survive it and
			     a map that does not ask is untouched. ]]
			local scale = definition and definition.musicVolume
			if typeof(scale) == "number" and scale >= 0 then
				child.Volume *= scale
			end

			--[[ Marked so the client can find it. MusicController ducks this
			     under a boss theme on a map that declares replacesMusic, and a
			     Sound it does not own is a Sound it cannot find by any other
			     means — the name belongs to whoever built the map. ]]
			child:SetAttribute(MAP_MUSIC_ATTRIBUTE, true)

			child.Parent = SoundService
			child:Play()
			installedMusic = child
		end
	end
end

--[[ Puts the view and the mixer back the way they were. Called before the map
     clone is destroyed, though the order does not matter: neither instance is
     inside the clone any more, which is exactly why this has to exist. ]]
local function removeAmbience()
	if installedSky then
		installedSky:Destroy()
		installedSky = nil
	end
	if installedMusic then
		installedMusic:Destroy()
		installedMusic = nil
	end
	local stash = ServerStorage:FindFirstChild(AMBIENCE_STASH)
	if stash then
		for _, sky in stash:GetChildren() do
			sky.Parent = Lighting
		end
	end
end

function MapService:unload()
	--[[ Before the early return, not after. A map can install a sky and then fail
	     to leave a currentRoot behind — and a game running the last map's sky over
	     no map at all is a bug that survives every subsequent round. ]]
	removeAmbience()

	if not currentRoot then
		currentId = ""
		return
	end

	--[[ Cleared with the map, before the phase changes. A stale count against no
	     map is a client waiting to receive parts of something that is being
	     destroyed. ]]
	Workspace:SetAttribute(Attributes.Game.MapParts, 0)
	Workspace:SetAttribute(Attributes.Game.MapPhase, "Unload")
	Remotes.Event.MapLoading:FireAllClients({ mapId = currentId, phase = "Unload" })

	--[[ Destroy rather than reparent back. A played map has burned crates, blood
	     decals, broken props and a hundred gore parts welded into it; putting
	     that back in storage would poison every future round with it. ]]
	currentRoot:Destroy()
	currentRoot = nil
	currentId = ""
end

--[[
	Swaps to a map. Returns false and changes nothing when the map has no model,
	which is what stops a bad vote from leaving the game with no world at all.
]]
--[[
	Anchors anything named in MapConfig.Indestructible, so an explosion cannot
	take it apart. See that list for why it is anchoring and not something
	cleverer.

	Searched by descendant rather than by direct child: a loot room is a model
	inside a model inside the map on every level anybody actually builds, and a
	rule that only looked one deep would find nothing and say nothing.

	Reports what it did, and — the half worth having — what it did NOT find. A
	name in that list matching nothing in the map is the failure mode with no
	symptom: the room is exactly as destructible as before, the list looks right,
	and the only way to learn otherwise is to blow the room up in a live round.
]]
local function protectIndestructible(root: Instance, mapId: string)
	for _, wanted in MapConfig.Indestructible do
		local found = 0
		local parts = 0
		for _, descendant in root:GetDescendants() do
			if descendant.Name ~= wanted then
				continue
			end
			if not (descendant:IsA("Model") or descendant:IsA("BasePart") or descendant:IsA("Folder")) then
				continue
			end
			found += 1
			if descendant:IsA("BasePart") then
				descendant.Anchored = true
				parts += 1
			else
				for _, part in descendant:GetDescendants() do
					if part:IsA("BasePart") then
						part.Anchored = true
						parts += 1
					end
				end
			end
		end
		if found > 0 then
			print(
				string.format(
					"[MapService] %q is indestructible in %s — %d part(s) anchored across %d match(es)",
					wanted,
					mapId,
					parts,
					found
				)
			)
		else
			--[[ Said once per map load rather than warnOnce'd, because the answer
			     is per map: a name absent from Clinton and present in Crossroads
			     is correct, and a warning that fired only the first time would
			     have described whichever map happened to load first. ]]
			print(
				string.format(
					"[MapService] %q is listed as indestructible and is not in %s — nothing anchored. "
						.. "That is expected if the model belongs to another map, and a typo if it does not.",
					wanted,
					mapId
				)
			)
		end
	end
end

function MapService:load(mapId: string): boolean
	local source = findSource(mapId)
	if not source then
		warnOnce(
			"nomap:" .. mapId,
			string.format("no model named %q in ServerStorage.%s", mapId, MapConfig.StorageFolder)
		)
		return false
	end

	self:unload()

	Workspace:SetAttribute(Attributes.Game.MapPhase, "Load")
	Remotes.Event.MapLoading:FireAllClients({ mapId = mapId, phase = "Load" })

	-- Prepared in advance if prewarm ran; cloned now if it did not.
	local clone = prewarmed[mapId]
	if clone and clone.Parent then
		prewarmed[mapId] = nil
	else
		clone = source:Clone()
	end
	clone.Name = mapId
	--[[ Before it is parented, not after. A Script runs the instant it enters the
	     world, so stripping afterwards is a race this would sometimes lose. ]]
	sanitise(clone, mapId)
	--[[ And so are the things of its loot room, for a loose one starts to fall the
	     moment it is in. See PuzzleService:holdStill. Guarded, because the last map is
	     gone by now: a prop somebody built in a way nobody thought of must not leave
	     the round without one. ]]
	local puzzles = Registry.find("PuzzleService")
	if puzzles and typeof(puzzles.holdStill) == "function" then
		local ok, why = pcall(puzzles.holdStill, puzzles, mapId, clone)
		if not ok then
			warnOnce(
				"still:" .. mapId,
				string.format("the loot room of %s was not held still: %s", mapId, tostring(why))
			)
		end
	end
	--[[ And the part that says where the workbench goes (MapConfig.GunBench). It is a
	     mark and no part of the map, so it comes out before anybody sees it or counts it. ]]
	local bench = Registry.find("GunBench")
	if bench and typeof(bench.adopt) == "function" then
		local ok, why = pcall(bench.adopt, bench, mapId, clone)
		if not ok then
			warnOnce(
				"bench:" .. mapId,
				string.format("%s has no workbench: its mark could not be read: %s", mapId, tostring(why))
			)
		end
	end
	clone.Parent = liveFolder()
	--[[ A red cross is an emblem the law protects, and none of them is in this game: see
	     Level/RedCross. In the world already, because it feels for a union's shape with rays; and
	     before anybody is told that the map is there, or copies a medkit out of it. Guarded for the
	     same reason as the two above. ]]
	local seen, why = pcall(RedCross.clear, clone, mapId)
	if not seen then
		warnOnce(
			"cross:" .. mapId,
			string.format("%s was not looked over for red crosses: %s", mapId, tostring(why))
		)
	end
	--[[ After parenting, so the sky and the music are lifted out of a model that
	     is already live rather than out of one still being assembled. ]]
	--[[ The definition rides along so the map's own mix preferences — currently
	     just musicVolume — are applied at the moment its Sound is adopted, rather
	     than needing a second pass that would have to find it again. ]]
	installAmbience(clone, MapConfig.get(mapId))
	--[[ And after the music is out, so that it is not taken with them: the sounds
	     still on the map's parts go into the group the AMBIENCE setting turns. In
	     none, no volume would reach them at all. ]]
	local audio = Registry.find("AudioService")
	if audio and typeof(audio.adopt) == "function" then
		audio:adopt(clone, "Ambience")
	end

	currentRoot = clone
	currentId = mapId

	--[[
		Counted once, here, and published for the clients to measure themselves
		against.

		This is the number a joining player's client waits to reach before it says
		it can see the map — see Attributes.Game.MapParts and the confirmation in
		the client boot. Counted AFTER sanitise and installAmbience have run, so
		it describes the map that actually exists rather than the one that was
		cloned: a count taken a moment earlier would be a target the client can
		never quite hit and a wait that always runs to its timeout.
	]]
	local partCount = 0
	for _, descendant in clone:GetDescendants() do
		if descendant:IsA("BasePart") then
			partCount += 1
		end
	end

	Workspace:SetAttribute(Attributes.Game.CurrentMap, mapId)
	Workspace:SetAttribute(Attributes.Game.MapParts, partCount)
	Workspace:SetAttribute(Attributes.Game.MapPhase, "Ready")
	Remotes.Event.MapLoading:FireAllClients({ mapId = mapId, phase = "Ready" })

	--[[ The first line of the handshake's story, and the one every later line is
	     measured against: this is the moment the clients were told, and this is
	     the number they are trying to reach. Same tag as the hold's own lines in
	     SurvivorService, so one grep gets the whole round. ]]
	if MapConfig.Handshake.Trace then
		print(string.format('[MapHandshake] server published "%s" with %d parts', mapId, partCount))
	end

	--[[ Before anything downstream sees the map, because it changes the map
	     itself rather than reading it, and every rebuild below should be looking
	     at the finished article. ]]
	protectIndestructible(clone, mapId)

	--[[ Everything downstream rebuilds from tags rather than being told what
	     changed: the flow spline, the spawn nodes, the item spots and the ammo
	     crates all rediscover themselves. That is what lets a hand-built map drop
	     in with no code changes. ]]
	MapService.mapChanged:fire(mapId, clone)

	local level = Registry.find("LevelService")
	if level and typeof(level.rebuild) == "function" then
		level:rebuild()
	end

	return true
end

--[[ Loads a map only if it is not already the live one. Used at round start,
     where re-loading the same map would throw away a perfectly good world and
     cost a visible hitch for nothing. ]]
function MapService:ensure(mapId: string): boolean
	if currentId == mapId and currentRoot and currentRoot.Parent then
		return true
	end
	return self:load(mapId)
end

--[[ Copies of guns for taking pictures of, which a script of ours puts up in Studio
     (studio-scripts/GunPhotos.lua) and which were saved with the place. They stand eight
     hundred studs up, where nobody sees them, and every player had to load them. The first
     version of it put them straight into the Workspace, each by the name the folder has now:
     so by that name, and by nothing else. They go from the running game only. ]]
local PHOTOS = "GunPhotos"

local function clearPhotos()
	local gone = 0
	for _, child in Workspace:GetChildren() do
		if child.Name == PHOTOS then
			gone += if child:IsA("Folder") then math.max(#child:GetChildren(), 1) else 1
			child:Destroy()
		end
	end
	if gone > 0 then
		print(
			string.format(
				"[MapService] %d copies that studio-scripts/GunPhotos.lua left in the Workspace are not in this game. "
					.. "To take them out of the place, enter this in the command bar and save: "
					.. 'for _, x in workspace:GetChildren() do if x.Name == "%s" then x:Destroy() end end',
				gone,
				PHOTOS
			)
		)
	end
end

function MapService:init()
	clearPhotos()

	-- Adopt anything a designer left in Workspace before the game ever ran, so a
	-- freshly opened place with a map sitting in the world still plays.
	local live = liveFolder()
	if #live:GetChildren() == 0 then
		local workspaceMaps = Workspace:FindFirstChild(MapConfig.StorageFolder)
		if workspaceMaps then
			for _, child in workspaceMaps:GetChildren() do
				if child:IsA("Model") and MapConfig.get(child.Name) then
					child.Parent = storage()
				end
			end
		end
	end

	local available = self:getAvailableIds()
	if #available == 0 then
		warnOnce(
			"empty",
			string.format(
				"no maps found. Put your map models in ServerStorage.%s, named to match "
					.. "MapConfig.Maps (%s).",
				MapConfig.StorageFolder,
				table.concat(MapConfig.ids(), ", ")
			)
		)
	else
		print(
			string.format("[MapService] %d map(s) available: %s", #available, table.concat(available, ", "))
		)
	end
end

--[[
	Puts a world up as soon as the server is running, before any round exists.

	Without this the place is empty until the first round starts, which is fine
	for a full server (everybody is looking at the menu) and awful for a developer
	pressing Play alone and finding a void. The map vote still runs and still
	swaps this out — loading the default here only guarantees there is always
	SOMETHING to swap from.
]]
function MapService:start()
	if currentRoot and currentRoot.Parent then
		return
	end

	local available = self:getAvailableIds()
	if #available == 0 then
		return
	end

	local first = if table.find(available, MapConfig.DefaultMap) then MapConfig.DefaultMap else available[1]
	self:load(first)
end

function MapService:destroy()
	serviceTrove:destroy()
	for _, clone in prewarmed do
		clone:Destroy()
	end
	table.clear(prewarmed)
end

Registry.register("MapService", MapService)

return MapService
