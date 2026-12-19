--!nonstrict
--[[
	Preflight — is this place actually ready to press Play?

	Paste into the Roblox Studio COMMAND BAR and press Enter. It CHANGES
	NOTHING; it only reads and prints.

	── WHAT IT IS FOR ──────────────────────────────────────────────────────────
	Everything this game needs from the PLACE rather than from the code: assets
	in the right folders, the map tagged, the rigs rigged, the services enabled.
	Every one of these has already been the cause of a real bug in this project
	at least once, and each time the symptom was something that looked like a
	code failure:

	  * untagged flow nodes  -> the Director spawns the horde behind the team,
	                            and logs a warning nobody reads
	  * a rig with no Motor6D -> the body slides around rigid and no amount of
	                            animation configuration changes it
	  * API services off      -> every animation silently fails to load

	It does NOT check animation asset ids. That needs the network and its own
	rig tests, and it lives in CheckAnimations.lua next to this file. Run that
	one too.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local problems, warnings, notes = {}, {}, {}

local function fail(line: string)
	table.insert(problems, line)
end
local function warnAbout(line: string)
	table.insert(warnings, line)
end
local function note(line: string)
	table.insert(notes, line)
end

local function child(parent: Instance?, name: string): Instance?
	return if parent then parent:FindFirstChild(name) else nil
end

print("── Fading Light preflight ──")
print("")

-- ── 1. did Rojo sync ────────────────────────────────────────────────────────
-- Everything below assumes the code is in the place. If it is not, every other
-- check would report a content problem that is really a sync problem.
local shared = child(ReplicatedStorage, "Shared")
local server = child(ServerScriptService, "Server")
local scripts = child(StarterPlayer, "StarterPlayerScripts")
local client = child(scripts, "Client")

if not shared or not server or not client then
	print("  CODE           NOT SYNCED")
	print("")
	print("Rojo has not put the code into this place. Start the server and connect:")
	print("    ./scripts/dev.sh          (then Rojo > Connect in Studio)")
	print("Nothing else here is worth reading until that is done.")
	return
end
print("  code           synced")

--[[ Read straight from the synced config so this script cannot drift from the
     game. A hand-copied folder name here would be a second source of truth and
     would eventually disagree with the first. ]]
local okConfig, MapConfig = pcall(require, shared.Config.MapConfig)
if not okConfig then
	fail("could not read Shared.Config.MapConfig: " .. tostring(MapConfig))
	MapConfig = nil
end

-- ── 2. API services, which animations need ─────────────────────────────────
--[[ There is no property that reports this directly, so it is probed: a
     DataStore request throws a specific error when the setting is off. Wrapped
     because in a published place with it ON this is a real network call. ]]
local okApi = pcall(function()
	game:GetService("DataStoreService"):GetDataStore("FL_Preflight"):GetAsync("probe")
end)
if okApi then
	print("  API services   enabled")
else
	warnAbout(
		"Studio Access to API Services looks OFF. Animations will not load and profiles "
			.. "will not save. Game Settings > Security > Enable Studio Access to API Services."
	)
end

-- ── 3. assets ───────────────────────────────────────────────────────────────
local assets = child(ReplicatedStorage, "Assets")
if not assets then
	warnAbout(
		"No ReplicatedStorage.Assets folder. The game builds greybox stand-ins for every "
			.. "weapon and every infected, so it RUNS — it just looks like boxes. "
			.. "studio-scripts/OrganizeAssets.lua sorts supplied models into place."
	)
else
	for _, name in { "Weapons", "Viewmodels", "Infected" } do
		local folder = child(assets, name)
		local count = if folder then #folder:GetChildren() else 0
		if count == 0 then
			note(string.format("Assets.%s is empty — those fall back to greybox models", name))
		else
			print(string.format("  Assets.%-9s %d model(s)", name, count))
		end
	end
end

-- ── 4. the maps' own folders ───────────────────────────────────────────────
--[[ Where the maps are while you edit: ServerStorage.Maps (and Workspace.Maps,
     or Workspace.CurrentMap during Play). Not all of Workspace, which holds
     no map in Edit mode, so every line below read "missing" on a place that
     had them all. Matched as the game matches (MapConfig.folderMatches:
     case, spaces, punctuation and a trailing "s"). studio-scripts/MapAudit.lua
     says the same per map, and much more. ]]
local mapRoots: { Instance } = {}
if MapConfig then
	for _, container in
		{
			ServerStorage:FindFirstChild(MapConfig.StorageFolder),
			Workspace:FindFirstChild(MapConfig.StorageFolder),
			Workspace:FindFirstChild(MapConfig.LiveFolder),
		}
	do
		for _, map in container and container:GetChildren() or {} do
			if map:IsA("Model") then
				table.insert(mapRoots, map)
			end
		end
	end
end

local function findMapFolder(name: string): (number, number)
	local maps, filled = 0, 0
	for _, map in mapRoots do
		maps += 1
		for _, descendant in map:GetDescendants() do
			if
				(descendant:IsA("Folder") or descendant:IsA("Model"))
				and MapConfig.folderMatches(descendant.Name, name)
				and #descendant:GetChildren() > 0
			then
				filled += 1
				break
			end
		end
	end
	return maps, filled
end

if MapConfig then
	if #mapRoots == 0 then
		warnAbout(
			string.format(
				"no map models in ServerStorage.%s: put your maps there, named as MapConfig.Maps names them",
				MapConfig.StorageFolder
			)
		)
	end
	local families = { ammo = MapConfig.AmmoCrates.FolderName }
	for _, family in MapConfig.MapItems do
		families[string.lower(family.key)] = family.folderName
	end
	for label, name in families do
		local maps, filled = findMapFolder(name)
		if maps > 0 and filled < maps then
			warnAbout(
				string.format(
					'%d of %d map(s) have no "%s" folder with anything in it, so there will be no %s there '
						.. "(MapAudit.lua says which)",
					maps - filled,
					maps,
					name,
					label
				)
			)
		elseif maps > 0 then
			print(string.format("  %-14s in all %d map(s)", label, maps))
		end
	end
end

-- ── 5. map tags ─────────────────────────────────────────────────────────────
--[[ These are what the level system runs on. Untagged is not fatal — every one
     has a fallback — but the fallbacks are all "spawn by raw distance", which
     is the difference between a designed level and a shooting gallery.
     Counted per map, in the maps above. ]]
local TAGS: { { tag: string, need: number, why: string } } = {
	{
		tag = "FL_SurvivorSpawn",
		need = 1,
		why = "the team spawns wherever the fallback picks instead of where a round should start",
	},
	{
		tag = "FL_SpawnNode",
		need = 6,
		why = "the Director samples rings around the players instead of using places you chose",
	},
	{
		tag = "FL_FlowNode",
		need = 6,
		why = "nothing knows what is AHEAD of the team, so the horde arrives from behind as often as in front",
	},
	{ tag = "FL_ItemSpawn", need = 1, why = "pickups scatter instead of stocking the route" },
}

print("")
for _, entry in TAGS do
	local short = {}
	for _, map in mapRoots do
		local count = 0
		for _, instance in CollectionService:GetTagged(entry.tag) do
			if instance:IsDescendantOf(map) then
				count += 1
			end
		end
		if count < entry.need then
			table.insert(short, string.format("%s %d", map.Name, count))
		end
	end
	if #short > 0 then
		warnAbout(
			string.format(
				"%s: wants at least %d per map (%s) — %s",
				entry.tag,
				entry.need,
				table.concat(short, ", "),
				entry.why
			)
		)
	elseif #mapRoots > 0 then
		print(string.format("  %-18s every map", entry.tag))
	end
end

-- ── 5b. Campaign ────────────────────────────────────────────────────────────
--[[ The switches a published game should not ship with, and where the light
     tower and the helicopter come from. MapAudit.lua checks each map's radio
     mast, markers and pads, and the two models in detail. ]]
local okCampaign, CampaignConfig = pcall(require, shared.Config.CampaignConfig)
if okCampaign then
	print("")
	print(
		string.format("  campaign       %s", if CampaignConfig.Enabled then "on the menu" else "switched off")
	)
	local debug = CampaignConfig.Debug
	-- SkipPuzzles: no light tower asks for its puzzle, which is a playtest's shortcut and never the game.
	for _, name in { "QuickTest", "DrawSites", "SkipPuzzles" } do
		if debug[name] == true then
			warnAbout(string.format("CampaignConfig.Debug.%s is on: turn it off before you publish", name))
		end
	end
	if debug.PreviewCutscene == true then
		note(
			"CampaignConfig.Debug.PreviewCutscene is on: it plays only in Studio, but turn it off before you publish"
		)
	end
	local objectives = nil
	for _, root in { ReplicatedStorage, ServerStorage } do
		local folder = root:FindFirstChild("Assets")
		for _, child in folder and folder:GetChildren() or {} do
			if MapConfig and MapConfig.folderMatches(child.Name, CampaignConfig.Models.Category) then
				objectives = objectives or child
			end
		end
	end
	print(
		string.format(
			"  objectives     %s",
			if objectives
				then objectives:GetFullName()
					.. " (MapAudit.lua says which light tower and helicopter a round uses)"
				else "none: the built-in light tower and helicopter"
		)
	)
else
	fail("could not read Shared.Config.CampaignConfig: " .. tostring(CampaignConfig))
end
-- ── 6. rigs ─────────────────────────────────────────────────────────────────
--[[ The check that has caught the most. A supplied model with no Motor6D is
     animated by nothing — not by a clip, and not by the procedural fallback,
     which stands down for any body with tracks playing. It slides around rigid
     and looks exactly like an animation bug. ]]
local infectedAssets = child(assets, "Infected")
if infectedAssets then
	print("")
	for _, kind in infectedAssets:GetChildren() do
		local model = if kind:IsA("Model") then kind else kind:FindFirstChildOfClass("Model")
		if not model then
			continue
		end
		local motors, parts = 0, 0
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("Motor6D") then
				motors += 1
			elseif descendant:IsA("BasePart") then
				parts += 1
			end
		end
		local rig = if model:FindFirstChild("UpperTorso", true) then "R15" else "R6"
		if motors == 0 and parts > 1 then
			fail(
				string.format(
					"the %s rig has %d parts and NO Motor6D joints — nothing can animate it and "
						.. "nothing can dismember it. Open it in Studio and check the limbs are "
						.. "JOINED to the torso with Motor6D rather than welded.",
					kind.Name,
					parts
				)
			)
		else
			print(string.format("  rig %-12s %s, %d joints, %d parts", kind.Name, rig, motors, parts))
		end
	end
end

-- ── 7. lighting the game will overwrite ─────────────────────────────────────
--[[ Not a problem, a surprise: AtmosphereService drives Lighting from wave one
     and ends the round in the dark. An editor set up bright reads as the game
     ignoring it. ]]
if Lighting.ClockTime < 16 then
	note(
		string.format(
			"Lighting.ClockTime is %.1f in the editor; the game sets it from AtmosphereService "
				.. "at round start and ramps toward dark. ResetEditorLighting.lua puts the "
				.. "editor back if it looks wrong between runs.",
			Lighting.ClockTime
		)
	)
end

-- ── report ──────────────────────────────────────────────────────────────────
print("")
if #problems > 0 then
	warn(string.format("[Preflight] %d PROBLEM(S) — these break something:", #problems))
	for _, line in problems do
		warn("    " .. line)
	end
end
if #warnings > 0 then
	warn(string.format("[Preflight] %d thing(s) the game will work around:", #warnings))
	for _, line in warnings do
		warn("    " .. line)
	end
end
if #notes > 0 then
	print(string.format("[Preflight] %d note(s):", #notes))
	for _, line in notes do
		print("    " .. line)
	end
end

if #problems == 0 and #warnings == 0 then
	print("[Preflight] nothing to fix. Run CheckAnimations.lua as well — animation ids")
	print("            need the network and are not covered here.")
else
	print("")
	print("[Preflight] a warning is playable; a PROBLEM is not. Fix problems first.")
	print("            Then run CheckAnimations.lua for the animation half.")
end
