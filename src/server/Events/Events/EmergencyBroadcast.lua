--!nonstrict
--[[
	Emergency Broadcast — the world talking, and not to you.

	Half the time it does nothing. No lighting, no spawns, no items, no
	mechanical effect of any kind: a radio comes through, says three lines, and
	stops. It is here because a world that occasionally speaks is a world, and
	because the first time it happens nobody knows it is harmless — which is
	worth something on its own in a game where every other announcement means
	trouble.

	── ONCE A ROUND ────────────────────────────────────────────────────────────
	EventConfig marks it non-repeatable, and that is the whole design. A second
	transmission is a radio station; the first one is somebody out there.

	── AND IT ANSWERS NOTHING ──────────────────────────────────────────────────
	None of the lines resolves anything. The moment one does, this becomes a hint
	system, and every player who drew a different broadcast feels they got the
	wrong one. See EventConfig.Broadcasts.

	── AND THE OTHER HALF, IT CAN SEE YOU ──────────────────────────────────────
	The same blip, the same banner, and then a voice that is not the radio's says
	what is true: how many of you there are, whether one of you is far from the
	others (EventConfig.Watcher). Every line is worked out at the moment it is said.
	If it said that somebody is far off, and that player is still alone twelve
	seconds later, a Hunter goes for them, within what the wave allows of specials
	and not into a wall. One player alone hears lines of his own, and no Hunter.

	── NEVER OVER ANOTHER VOICE ────────────────────────────────────────────────
	Campaign's RADIO tells the team how to light a tower, and this used to begin a
	second after it. It declines while somebody has just spoken, and between its own
	lines it waits for whoever else has (RoundService:quietFor).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)

local Moment = require(script.Parent.Parent.Moment)
local Support = require(script.Parent.Parent.Support)

local WATCHER = EventConfig.Watcher

--[[ How long each line holds, and the gap after it. Slower than a combat
     callout: this is somebody reading, not somebody shouting over gunfire, and
     the pace is most of what tells them apart. ]]
local LINE_HOLD = 5.0
local LINE_GAP = 5.6

--[[ Before the first line. The blip lands, then a beat of nothing, then the
     voice — which is how a transmission opening actually sounds and stops the
     first line being swallowed by the noise announcing it. ]]
local OPENING_DELAY = 1.4

-- It does not begin when somebody has spoken in the last so many seconds, and never holds the band longer than this.
local QUIET_FIRST = 8
local LONGEST = 100

local random = Random.new()

local EmergencyBroadcast = {}

EmergencyBroadcast.claims = { EventConfig.Id.EmergencyBroadcast }

--[[ Needs nothing. No map support, no service, no objects — it is a few lines of
     text and it works on a map that is an empty baseplate, which is exactly what
     you want from the event that carries the world's voice. ]]
function EmergencyBroadcast.supported(): boolean
	return true
end

function EmergencyBroadcast.start(context: any)
	local round = Registry.find("RoundService")
	if not context.asked and round and round:quietFor() < QUIET_FIRST then
		return false, "somebody else has just spoken"
	end
	local centre = Support.teamCentre()
	if centre then
		--[[ Played at the team rather than positionally. A transmission arrives on a
		     radio somebody is carrying, not from a point in the map, and giving it a
		     location would have players turning to look for a speaker. ]]
		Support.play("Radio", centre)
	end
	--[[ The blip lands, then a beat of nothing, then the voice. That is how a
	     transmission opening actually sounds, and without the beat the first line
	     is swallowed by the noise announcing it. ]]
	local state = context.state
	state.line = 0
	state.nextLineAt = 0
	state.openingAt = OPENING_DELAY

	-- FL_DebugEvent "EmergencyBroadcast:sees" asks for this one and no other.
	if context.asked == "sees" or random:NextNumber() < WATCHER.Share then
		state.watching = true
		return
	end

	--[[ Never a script that says nobody is coming (deniesTransport) in
	     Campaign, the one mode where a chopper does. ]]
	local campaign = Workspace:GetAttribute(Attributes.Game.Mode) == CampaignConfig.Mode
	local pool = {}
	for _, message in EventConfig.Broadcasts do
		if not (campaign and message.deniesTransport) then
			table.insert(pool, message)
		end
	end
	if #pool == 0 then
		return
	end

	state.message = pool[random:NextInteger(1, #pool)]
end

-- ── the voice that can see ──────────────────────────────────────────────────

--[[ The survivor who is far from everybody: the one whose nearest friend is furthest off, if that is far enough to
     be alone. Nil when nobody is, and always when there is only one. Not somebody on the floor: they cannot come. ]]
local function whoIsAlone(): Player?
	local survivors = Registry.find("SurvivorService")
	local alive = if survivors then survivors:getAliveSurvivors() else {}
	local best, bestGap = nil, WATCHER.Apart
	for _, player in alive do
		local root = player.Character and RigUtil.getRoot(player.Character)
		local gap = math.huge
		for _, other in alive do
			local there = other ~= player and other.Character and RigUtil.getRoot(other.Character)
			if root and there then
				gap = math.min(gap, (there.Position - root.Position).Magnitude)
			end
		end
		local state = survivors:getState(player)
		local up = state == Enums.SurvivorState.Healthy or state == Enums.SurvivorState.Hurt
		if up and gap < math.huge and gap > bestGap then
			best, bestGap = player, gap
		end
	end
	return best
end

local function aliveCount(): number
	local survivors = Registry.find("SurvivorService")
	return if survivors then #survivors:getAliveSurvivors() else 0
end

-- Something about here and now that is so. The strangest thing first.
local function whatIsSo(): string
	local infected = Registry.find("InfectedService")
	local sleepers = Registry.find("SleeperService")
	if infected and #infected:getAlive(Enums.Infected.Witch) > 0 then
		return WATCHER.Crying
	elseif sleepers and sleepers:getNestCount() > 0 then
		return WATCHER.Asleep
	end
	local survivors = Registry.find("SurvivorService")
	for _, model in if infected then infected:getAlive() else {} do
		local root = RigUtil.getRoot(model)
		for _, character in if survivors then survivors:getSurvivorCharacters() else {} do
			local there = RigUtil.getRoot(character)
			if root and there and (root.Position - there.Position).Magnitude <= WATCHER.Near then
				return WATCHER.Close
			end
		end
	end
	return WATCHER.Clear
end

local function farLine(count: number): string
	return if count == 2 then WATCHER.FarOfTwo else WATCHER.Far
end

--[[ Its three lines: how many you are; what is so; and what to do about it. ]]
local function whatItSees(state: any): string
	local count = aliveCount()
	if state.line == 1 then
		return if count <= 1 then WATCHER.Alone else WATCHER.Count[math.min(count, #WATCHER.Count)]
	end
	local far = whoIsAlone()
	if state.line == 2 then
		state.far = far
		return if far then farLine(count) else whatIsSo()
	end
	if far and far == state.far then
		return WATCHER.Turn
	end
	state.far = far -- somebody else, or somebody only now; or they came back
	return if far then farLine(count) elseif count <= 1 then WATCHER.Moving else WATCHER.Together
end

--[[ Whoever it said was far off, if they are the same and still alone, meets a Hunter: near them and out of sight. ]]
local function sendHunter(who: Player, now: number)
	local director = Registry.find("DirectorService")
	local root = who.Character and RigUtil.getRoot(who.Character)
	if director and root and whoIsAlone() == who and not Moment.isFighting() and Moment.isCalmEnough(now) then
		director:sendFrom(root.Position, Enums.Infected.Hunter, 1, 90)
	end
end

local function watch(context: any, now: number)
	local state = context.state
	if state.line < 3 then
		state.line += 1
		state.nextLineAt = now + LINE_GAP
		state.saidAt = now
		local was = state.far
		Support.say(WATCHER.Speaker, whatItSees(state), LINE_HOLD)
		if state.far ~= was then
			state.hunterAt = if state.far then now + WATCHER.Grace else nil
		end
	end
	context.endsAt = math.max(context.endsAt, now + LINE_GAP)
end

--[[
	The lines, paced on the DIRECTOR'S tick rather than on a thread of its own.

	This was a task.spawn with task.wait between lines, and it worked — but a
	spawned thread keeps running through a pause, so a solo player who paused
	mid-transmission came back to a radio that had finished talking to an empty
	room. The director's tick is already frozen while the game is, so pacing here
	is paused for free and there is no thread to guard against a round ending
	underneath it either.

	`now` is server time and `state.startedAt` is stamped on the first tick rather
	than in start(), because start() is the frame the banner goes up and the
	opening beat should be measured from the sound, not from the schedule.
]]
function EmergencyBroadcast.update(context: any, now: number)
	local state = context.state
	local message = state.message
	if state.hunterAt and now >= state.hunterAt then
		state.hunterAt = nil
		sendHunter(state.far, now)
	end
	local lines = if state.watching then 3 elseif message then #message.lines else 0
	if state.line >= lines then
		if state.hunterAt then
			context.endsAt = math.max(context.endsAt, state.hunterAt + 1)
		end
		return
	end

	if not state.startedAt then
		state.startedAt = now
		state.saidAt = now -- the banner's own line
		state.nextLineAt = now + state.openingAt
		return
	end
	if now < state.nextLineAt then
		return
	end
	-- Somebody else has spoken since: not over them, and not on their heels.
	local round = Registry.find("RoundService")
	local quiet = if round then round:quietFor() else math.huge
	if now - quiet > state.saidAt + 0.1 and quiet < WATCHER.Quiet then
		if now - state.startedAt < LONGEST then
			context.endsAt = math.max(context.endsAt, now + LINE_GAP)
		end
		return
	end

	if state.watching then
		watch(context, now)
		return
	end
	state.line += 1
	state.nextLineAt = now + LINE_GAP
	state.saidAt = now
	Support.say(message.speaker, message.lines[state.line], LINE_HOLD)
	if state.line < lines then
		context.endsAt = math.max(context.endsAt, now + LINE_GAP)
	end
end

--[[ Nothing to stop. There is no thread and no world state — the last line
     either played or it did not, and a transmission cut short by a round ending
     is a transmission cut short, which is fine. ]]
function EmergencyBroadcast.stop(context: any)
	context.state.message = nil
	context.state.hunterAt = nil
end

return EmergencyBroadcast
