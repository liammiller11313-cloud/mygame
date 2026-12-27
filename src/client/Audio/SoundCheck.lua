--!nonstrict
--[[
	SoundCheck — did that cue actually arrive?

	The same job UI/ImageCheck does for pictures, for the largest asset bank in
	the game: every id in AudioConfig, about a hundred. AudioService warns when a
	row is EMPTY, which is a different question entirely — "did somebody paste an
	id" rather than "does the id resolve".

	── WHY AUDIO NEEDS ITS OWN, WHEN THE ENGINE ALREADY COMPLAINS ──────────────
	A Sound whose id cannot be fetched does produce an engine line, which an
	ImageLabel does not. That line is worth exactly nothing to whoever has to fix
	it: it names a bare number rather than the cue, it is not visible to script,
	and it appears only in the console of the player it failed for.

	That last part is the whole reason this file exists. Audio is licensed per
	place, so an id that is moderated, private, or uploaded under an account that
	does not own this experience fails PER CLIENT — it plays perfectly in Studio
	for whoever uploaded it and is silent for everybody else. The developer is
	the one person structurally guaranteed not to see it.

	── AND SILENCE IS A LEGITIMATE ANSWER HERE ─────────────────────────────────
	Which is what makes it worse than the image case. AudioConfig deliberately
	ships rows with empty ids, and EventController guards on one — so a cue that
	goes quiet reads as a row nobody has filled in yet rather than as a failure.
	A missing picture looks broken; a missing sound looks unfinished, and nobody
	files a bug against unfinished.

	── AS SOUNDS, AND NOT AS IDS ───────────────────────────────────────────────
	PreloadAsync used to be handed the bare id strings. A string does not say what
	kind of thing it names, and Roblox asked for the wrong kind: "Asset type does not
	match requested type", once for every id at every join, up to alpha63, with not
	one sound checked or loaded by it. So each id goes in as a Sound, which is what
	the game will play it with. (UI/ImageCheck made the same mistake with pictures.)

	── IT ALSO WARMS THE BANK, WHICH IS NOT A SIDE EFFECT ──────────────────────
	A Sound is fetched when it is first played, so the first shotgun blast of a
	round is the one that comes in late, unless something fetched it before. That
	is worth the round trip on its own, and it sets the order: guns, what they hit
	and the horde first (FIRST), the music last.

	── AND IT KEEPS OUT OF THE WAY ─────────────────────────────────────────────
	A join has pictures and a whole map to fetch, on an iPad's connection. So this
	waits for the first rush to pass, never longer than HOLD, and then has no more
	than AT_ONCE sounds on their way together. Nothing waits for it.

	── AND A NEW RECORDING THAT DOES NOT COME GIVES THE OLD ONE BACK ───────────
	A cue that was given a recording of its own keeps the one it borrowed before. If the
	new one is refused, Util/SoundStandIn puts the old one back, and the warning says so:
	the cue plays, but it wants another id.

	Runs once, on the client, at boot. Apart from that, nothing here changes what is heard.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Registry = require(Shared.Util.Registry)
local SoundStandIn = require(Shared.Util.SoundStandIn)

local SoundCheck = {}

local checked = false

--[[ The banks of AudioConfig a fight cannot do without, in the order they are
     fetched. Every other bank comes after these, and LAST after those: long
     recordings, which fade in anyway. ]]
local FIRST = {
	"WeaponFire",
	"Suppressed",
	"WeaponLoop",
	"WeaponVoice",
	"Impact",
	"Infected",
	"WeaponReload",
	"MeleeImpact",
	"WeaponLunge",
	"Gore",
	"Explosion",
	"Survivor",
}
local LAST = { "MenuOutside", "Music" }

-- Sounds on their way together: enough to be through the fight's in a few
-- seconds, and few enough to leave the line to the pictures.
local AT_ONCE = 4
--[[ How many others go before one of the fight's that did not come is asked for again, and how many
     seconds it is at least: a connection has to have the time to come back, and those others may fail
     at once. Not the whole list, though: until it is given up for good its cue is silent, and only
     then has its old sound (Util/SoundStandIn). ]]
local AGAIN_AFTER = 8
local AGAIN_WAIT = 3
-- How long it waits at most for the client to have nothing else to fetch, and
-- how often it looks. A fight is rarely that close to a join.
local HOLD = 15
local HOLD_POLL = 0.5

--[[ One id, every cue that names it, so a failure can say "the M4 shot" rather
     than a number, and its turn: the earliest of the banks it is in. One sample is
     shared by several cues on purpose — the reload's three phases all ride
     GunReload — so the names are a list. ]]
type Cue = { id: string, labels: { string }, turn: number, tried: boolean?, due: number? }

local function turnOf(category: string): number
	return table.find(FIRST, category) or (if table.find(LAST, category) then math.huge else #FIRST + 1)
end

local function collect(): ({ Cue }, number)
	local cues: { [string]: Cue } = {}
	local rows = 0

	local function note(id: any, label: string, turn: number)
		if typeof(id) ~= "string" or id == "" then
			return -- a deliberate blank. See the header.
		end
		local cue = cues[id]
		if not cue then
			cue = { id = id, labels = {}, turn = turn }
			cues[id] = cue
		end
		cue.turn = math.min(cue.turn, turn)
		if not table.find(cue.labels, label) then
			table.insert(cue.labels, label)
		end
	end

	--[[ Every bank in AudioConfig, walked rather than listed. A hand-kept list
	     here had fallen to half of what AudioService plays and skipped Music
	     entirely. Nested banks (weapon -> cue) are walked one level deeper. ]]
	local function visit(definition: any, label: string, turn: number)
		rows += 1
		note(definition.id, label, turn)
		if typeof(definition.ids) == "table" then
			for _, id in definition.ids do
				note(id, label, turn)
			end
		end
	end

	for category, bank in AudioConfig :: any do
		if typeof(category) ~= "string" or typeof(bank) ~= "table" then
			continue
		end
		local turn = turnOf(category)
		for key, entry in bank do
			if typeof(entry) ~= "table" then
				continue
			end
			local label = string.format("AudioConfig.%s.%s", category, tostring(key))
			if entry.id ~= nil or entry.ids ~= nil then
				visit(entry, label, turn)
			else
				for inner, definition in entry do
					if typeof(definition) == "table" and (definition.id ~= nil or definition.ids ~= nil) then
						visit(definition, label .. "." .. tostring(inner), turn)
					end
				end
			end
		end
	end

	-- By turn, and by id inside one: a table is walked in no order worth the name.
	local list: { Cue } = {}
	for _, cue in cues do
		table.insert(list, cue)
	end
	table.sort(list, function(a, b): boolean
		if a.turn ~= b.turn then
			return a.turn < b.turn
		end
		return a.id < b.id
	end)
	return list, rows
end

--[[ Typos, caught without a network. Deliberately the same rules UI/ImageCheck
     applies — they are facts about a content string and not about what it
     points at — and the shape gate has to come first there for the same reason
     it does here: PreloadAsync THROWS on a malformed one. ]]
local function shapeProblem(id: string): string?
	if id ~= (string.gsub(id, "%s", "")) then
		return "it contains whitespace"
	end
	if string.match(id, "^https?://") then
		return "it is a URL. Use rbxassetid:// and the bare number"
	end
	if string.match(id, "^rbxasset://") then
		return "rbxasset:// addresses a file inside Studio, not an upload"
	end
	local digits = string.match(id, "^rbxassetid://(%d+)$")
	if not digits then
		if string.match(id, "^%d+$") then
			return "it is a bare number, with no rbxassetid:// prefix"
		end
		return "it is not an rbxassetid:// content id"
	end
	if tonumber(digits) == 0 then
		return "id 0 is not an asset. Use an empty string for a deliberate silence"
	end
	return nil
end

--[[ Fetches one id the way the game will play it, and says why not when it does
     not come. Nil when it came, or when nothing was said about it either way. The
     Sound is only for asking with: what it fetched stays on this device after it
     is gone, and a hundred of them kept would each hold a recording in memory. ]]
local function fetch(id: string): string?
	local sound = Instance.new("Sound")
	sound.SoundId = id
	local status: any = nil
	ContentProvider:PreloadAsync({ sound }, function(_content: string, fetchStatus: any)
		status = fetchStatus
	end)
	local came = status == nil or status == Enum.AssetFetchStatus.Success or sound.IsLoaded
	sound:Destroy()
	return if came then nil else tostring(status)
end

--[[ Checks the whole bank once. Safe to call again; it does nothing the second
     time, because the answer cannot change for the life of the client. ]]
function SoundCheck.run()
	if checked then
		return
	end
	checked = true

	local cues, rows = collect()

	local pending: { Cue } = {}
	for _, cue in cues do
		local problem = shapeProblem(cue.id)
		if problem then
			warn(
				string.format(
					"[SoundCheck] %s will never play: %s (%s)",
					table.concat(cue.labels, ", "),
					problem,
					cue.id
				)
			)
		else
			table.insert(pending, cue)
		end
	end

	local total = #pending
	if total == 0 then
		return
	end

	local at, failed = 0, 0
	local lanes = AT_ONCE
	local stopped = false

	--[[ Takes the next one off the list until there are none. A sound that did not
	     come gets a second try before anything is said, soon for the fight's and
	     after all the others for the rest: a connection that dropped one is no
	     fault of the id. ]]
	local function lane()
		while at < #pending and not stopped do
			at += 1
			local cue = pending[at]
			if cue.due then
				task.wait(math.max(cue.due - os.clock(), 0))
			end
			local ok, why = pcall(fetch, cue.id)
			if not ok then
				if not stopped then
					stopped = true
					warn(string.format("[SoundCheck] could not check the sound bank: %s", tostring(why)))
				end
			elseif why and not cue.tried then
				cue.tried = true
				cue.due = os.clock() + AGAIN_WAIT
				local last = #pending + 1
				local soon = if cue.turn <= #FIRST then math.min(at + AGAIN_AFTER, last) else last
				table.insert(pending, soon, cue)
			elseif why then
				failed += 1
				local back = #SoundStandIn.refuse(cue.id)
				warn(
					string.format(
						"[SoundCheck] %s could not be fetched (%s). Audio is licensed per PLACE: an "
							.. "id that is moderated, private, or uploaded under an account that does "
							.. "not own this experience is silent for every player and still plays in "
							.. "Studio for whoever uploaded it.%s (%s)",
						table.concat(cue.labels, ", "),
						why,
						if back > 0
							then string.format(" %d cue(s) play their old sound instead.", back)
							else "",
						cue.id
					)
				)
			end
		end
		lanes -= 1
		if lanes == 0 and failed > 0 then
			warn(
				string.format(
					"[SoundCheck] %d of %d sound id(s) across %d cue(s) will not play on this client.",
					failed,
					total,
					rows
				)
			)
		end
	end

	task.spawn(function()
		local waited = 0
		repeat
			waited += task.wait(HOLD_POLL)
		until ContentProvider.RequestQueueSize == 0 or waited >= HOLD
		for _ = 1, AT_ONCE do
			task.spawn(lane)
		end
	end)
end

function SoundCheck:init() end

function SoundCheck:start()
	SoundCheck.run()
end

Registry.register("SoundCheck", SoundCheck)

return SoundCheck
