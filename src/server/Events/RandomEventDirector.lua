--!nonstrict
--[[
	RandomEventDirector — the game deciding that something should happen.

	── THE GAME IS THE DIRECTOR ────────────────────────────────────────────────
	The map does not decide when a random event happens, or which one. This does.
	A map only provides the OBJECTS an event needs, and an event with nothing to
	work with on the current map is never offered — see each module's `supported`.

	That split is the whole architecture, and it is what makes the system global:
	adding a map costs nothing here, and adding an event costs a row in
	EventConfig plus a module in Events/. This file never changes for either.

	── IT DOES NOT ROLL EVERY FRAME ────────────────────────────────────────────
	It schedules. When a round starts, one random time inside the first-delay
	band is chosen and written down; when that moment arrives the pool is built,
	one event is drawn from it by weight, and a new time is scheduled after it
	ends. The tick is two number comparisons.

	That matters more than it sounds. A per-frame probability produces a
	geometric distribution — events clustering early, occasionally none at all —
	and no amount of tuning the probability fixes the shape. Scheduling gives a
	flat distribution inside a band that the config states plainly, which is both
	cheaper and the thing the design actually asked for.

	── WHAT IT REFUSES ─────────────────────────────────────────────────────────
	Eligibility is checked at the moment of the draw, never cached, because every
	term in it can have changed since the last one:

	  * the round has to be running, with survivors up
	  * the event's time and wave windows have to contain now
	  * a dark event has to be over before Classic's final wave starts
	  * its own cooldown has to have expired
	  * a non-repeatable event must not have run this round
	  * nothing conflicting may be active
	  * the module has to say the current map supports it
	  * it must not be a second heavy event in a row
	  * and a fright (EventConfig.Frights) needs everybody on their feet, no boss
	    who has only just come, and a while since the last one

	If the pool comes back empty the whole draw is skipped and rescheduled. A
	round where nothing qualifies is a round with no events, which is a legitimate
	round.

	── ONE AT A TIME ───────────────────────────────────────────────────────────
	There is deliberately no support for two events running at once, even
	non-conflicting ones. Two simultaneous events is one confused thing rather
	than two legible ones, the banner can only say one name, and the conflict
	table is then doing a job that "one at a time" does for free.

	── FAILURE IS NOT FATAL ────────────────────────────────────────────────────
	Every call into a module is wrapped. An event that throws on start is ended
	immediately and its stop is still called, because a module that failed
	halfway is exactly the one whose cleanup matters — and a random event, which
	nobody asked for, must never be the reason a round stops. A start may also
	DECLINE (return false and why) when it finds nothing to do; that costs the
	round nothing, and the draw goes to the next event instead (see begin).

	── A FRIGHT WAITS FOR ITS MOMENT ───────────────────────────────────────────
	The draw falls anywhere in a wave, and a surge or a knock belongs in one part of
	it. Such an event is `active` from the draw and does nothing until the wave has
	room for it (Moment, which the module asks). A wait that comes to nothing is
	given back: no count, no cooldown, and the next draw soon.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)

local Moment = require(script.Parent.Moment)
local Support = require(script.Parent.Support)

local GA = Attributes.Game
local FRIGHTS = EventConfig.Frights

local RandomEventDirector = {}

local serviceTrove = Trove.new()
local random = Random.new()

--[[ Half a second. This decides when an event starts and when it ends, and
     neither wants frame precision — a banner that lands 400ms late is a banner
     nobody can tell was late. ]]
local TICK_INTERVAL = 0.5
local accumulator = 0

--[[
	Everything the director knows, in one table.

	`active` is the running event or nil; `state` is a scratch table the running
	module owns outright and this file never reads into. `history` is per-round
	and cleared with it — a cooldown is a property of THIS round, the same rule
	the ability cooldowns follow.
]]
local active: any = nil
--[[ A moment the round has promised by name (see `certain`), running beside whatever was drawn. The
     same shape as `active`, and nil almost always. ]]
local promised: any = nil
local nextEventAt = 0
--[[ When the round was paused, or 0. See the tick: the deadlines above are
     absolute, so a pause has to be added back rather than waited out. ]]
local pausedSince = 0
local lastIntensity = 0
-- When the last fright ended (EventConfig.Frights), or -math.huge before the first.
local lastFrightAt = -math.huge
-- How many events have come and gone since then. See weightOf.
local quietEvents = 0
-- How often the draw that is due has been put off for them. See step.
local putOff = 0
--[[ The event that ran last, for the conflict rule. "" before the first one,
     and cleared with the round like everything else here. ]]
local lastId = ""
local history: { [string]: { lastEndedAt: number, count: number } } = {}

--[[ id -> module. Loaded once at boot from the folder beside this one, so a new
     event is a file rather than an edit here. ]]
local modules: { [string]: any } = {}

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function round(): any
	return Registry.find("RoundService")
end

--[[ Seconds since the round's prep window opened, or 0 outside one. The same
     clock every event window is written against. ]]
local function elapsed(): number
	local service = round()
	if not service or typeof(service.getElapsed) ~= "function" then
		return 0
	end
	return service:getElapsed()
end

local function waveIndex(): number
	local service = round()
	if not service or typeof(service.getWaveIndex) ~= "function" then
		return 0
	end
	return service:getWaveIndex()
end

--[[ Whether this is a Campaign round, which keeps events but plays them by
     its own rules (see `eligible` and `pool`). Every Campaign rule in this
     file is behind this, so Classic and Versus draw exactly as before. ]]
local function isCampaign(): boolean
	return Workspace:GetAttribute(GA.Mode) == CampaignConfig.Mode
end

--[[
	Whether a dark event (EventConfig.DarkEvents) starting now would still be
	running when Classic's final wave starts.

	The last wave, Last Light's run to the flare and the sleeper nests that
	wake when the lights come back (SleeperService) all belong to the end of
	the round, and none of them should happen in the dark. So a dark event
	may start only if its whole run, plus one tick for the director to notice
	it has ended, is over before the final wave begins: Blackout's 90 s and
	Power Failure's 120 s against the wave table's own start for the last
	wave (770 s today), not a number copied here. Classic only: Versus keeps
	its draws as they were, and Campaign's finale already refuses every event.
]]
local function darkIntoFinalWave(definition: any, seconds: number): boolean
	if not EventConfig.DarkEvents[definition.id] then
		return false
	end
	if Workspace:GetAttribute(GA.Mode) ~= GameModeConfig.Modes.Classic then
		return false
	end
	local finalWave = GameModeConfig.getWaveStartTime(GameModeConfig.getWaveCount())
	return seconds + definition.duration + TICK_INTERVAL > finalWave
end

--[[ Whether the round is in a state that can host an event at all. InProgress
     rather than isRunning: `Starting` is the prep window, and an event landing
     while the team is still reading a loadout screen is one nobody sees. ]]
local function roundIsLive(): boolean
	if Workspace:GetAttribute(GA.RoundState) ~= EventConfig.RunningState then
		return false
	end
	--[[ And somebody has to be up. A surge sent at an empty map, a broadcast
	     read to nobody: every event assumes a team, and the honest place to say
	     so once is here rather than in every module. ]]
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getAliveSurvivors) ~= "function" then
		return false
	end
	return #survivors:getAliveSurvivors() > 0
end

--[[ Published for every client, including one that joins mid-event. See the
     comment on Attributes.Game.EventId for why this is state and the banner is
     a remote. ]]
local function publish(definition: any, endsAt: number)
	Workspace:SetAttribute(GA.EventId, if definition then definition.id else "")
	Workspace:SetAttribute(GA.EventName, if definition then definition.displayName else "")
	Workspace:SetAttribute(GA.EventEndsAt, if definition then endsAt else 0)
end

local function record(id: string)
	local entry = history[id]
	if not entry then
		entry = { lastEndedAt = 0, count = 0 }
		history[id] = entry
	end
	return entry
end

-- ── eligibility ─────────────────────────────────────────────────────────────

--[[
	Whether one event could start right now.

	Every clause is checked at the moment of the draw and none is cached, because
	every one of them can have changed since the last draw — the wave has moved,
	a cooldown has expired, the map has been swapped.
]]
local function eligible(definition: any, now: number, seconds: number, wave: number): boolean
	-- EVERY MAN FOR THEMSELVES has drops of its own, and no team to surprise.
	if Rivals.isOn() then
		return false
	end
	if active then
		return false
	end

	--[[ Campaign's own refusals: none at all if Campaign's events are switched
	     off, and none that CampaignService turns down — after power-on, or a
	     heavy one while a light tower is being lit. ]]
	if isCampaign() then
		if not CampaignConfig.Events.Enabled then
			return false
		end
		local campaign = Registry.find("CampaignService")
		if campaign and typeof(campaign.refusesEvent) == "function" then
			local ok, refused = pcall(campaign.refusesEvent, campaign, definition.intensity)
			if ok and refused == true then
				return false
			end
		end
	end

	-- What the radio asks for in Classic (JobService) is one thing to do, and what would be a second waits.
	local jobs = Registry.find("JobService")
	if jobs and typeof(jobs.refuses) == "function" and jobs:refuses(definition) then
		return false
	end

	if seconds < definition.minTime or seconds > definition.maxTime then
		return false
	end
	if seconds > EventConfig.NoStartAfter then
		return false
	end
	if darkIntoFinalWave(definition, seconds) then
		return false
	end
	if wave < definition.minWave or wave > definition.maxWave then
		return false
	end

	local entry = history[definition.id]
	if entry then
		if not definition.repeatable and entry.count > 0 then
			return false
		end
		--[[ Zero cooldown means "as often as the director's own gap allows",
		     which is what the broadcast wants — it is non-repeatable anyway, and
		     a cooldown on top of that would be a second rule saying the same
		     thing. ]]
		if definition.cooldown > 0 and now - entry.lastEndedAt < definition.cooldown then
			return false
		end
		if definition.most and entry.count >= definition.most then
			return false
		end
	end

	-- Asked again by the ones that wait, when their moment has come.
	if definition.intensity >= FRIGHTS.Intensity then
		-- Somebody alone has the first waves in peace: what comes in them comes from one side.
		local director = Registry.find("DirectorService")
		if wave <= GameModeConfig.Alone.Early and director and director:isAlone() then
			return false
		end
		if now - lastFrightAt < FRIGHTS.Apart or not Moment.isCalmEnough(now) then
			return false
		end
	end

	--[[ Two heavy events in a row is a spike nobody configured. The guard only
	     looks at the LAST one, so it costs a round at most one surge and never
	     blocks the weather. ]]
	if lastIntensity >= EventConfig.HeavyIntensity and definition.intensity >= EventConfig.HeavyIntensity then
		return false
	end

	--[[
		And a conflicting event may not FOLLOW one either.

		Only one event runs at a time here, so a conflict can never be a genuine
		overlap — which nearly made the whole conflicts table dead configuration.
		The reading that keeps it meaningful is the one it was for: rain ending
		and a thunderstorm starting straight afterwards is one storm that appeared
		to restart, and a blackout chased by a power failure is the lights going
		out twice with an explanation in between. Both are exactly what somebody
		writing `ConflictsWith` wanted to prevent.
	]]
	if lastId ~= "" then
		local previous = EventConfig.get(lastId)
		if previous and EventConfig.conflict(previous, definition) then
			return false
		end
	end

	--[[ Last, because it is the only clause that touches the map. Everything
	     above is arithmetic; this walks a folder tree, and it is worth not doing
	     for an event three cheaper tests have already refused. ]]
	local module = modules[definition.id]
	if not module then
		return false
	end
	local ok, supported = pcall(module.supported, definition)
	if not ok or supported ~= true then
		return false
	end
	-- One that needs a certain part of a wave, and there is none of it for a while (Moment.isSoon).
	return module.soon == nil or module.soon() == true
end

--[[ What an event weighs in this draw. A fright weighs its own weight once more for every event since the last one
     that was none, so that a team does not go a whole round with rain, fog and a radio, which the dice alone would do to
     one in three. ]]
local function weightOf(definition: any): number
	local weight = math.max(definition.weight, 0)
	return if definition.intensity >= FRIGHTS.Intensity then weight * (1 + quietEvents) else weight
end

--[[ Everything that could happen right now, and the total weight of it. Both
     together because the caller needs both and building the list twice is how
     the two disagree. ]]
local function pool(now: number): ({ any }, number)
	local out, total = {}, 0
	local seconds = elapsed()
	--[[ A Campaign round has no fifteen minutes and can run well past them,
	     where every event's window has closed. Its event clock stops at
	     Events.ClockCap, just inside them all, so a long round keeps getting
	     events. ]]
	if isCampaign() then
		seconds = math.min(seconds, CampaignConfig.Events.ClockCap)
	end
	local wave = waveIndex()
	for _, definition in EventConfig.Definitions do
		if eligible(definition, now, seconds, wave) then
			table.insert(out, definition)
			total += weightOf(definition)
		end
	end
	return out, total
end

--[[ One event, drawn by weight. The standard walk: a point on the total, then
     forward through the list until it is spent. The final return is not a
     fallback for a bug — floating point can leave the accumulator a hair short
     of the roll — and it is the last entry, which is the one the roll was
     inside. ]]
local function draw(candidates: { any }, total: number): any
	if #candidates == 0 or total <= 0 then
		return nil
	end
	local roll = random:NextNumber() * total
	for _, definition in candidates do
		roll -= weightOf(definition)
		if roll <= 0 then
			return definition
		end
	end
	return candidates[#candidates]
end

-- ── running one ─────────────────────────────────────────────────────────────

local function schedule(now: number, first: boolean)
	local low = if first then EventConfig.FirstDelayMin else EventConfig.GapMin
	local high = if first then EventConfig.FirstDelayMax else EventConfig.GapMax
	nextEventAt = now + random:NextNumber(low, high)
end

local function finish(now: number)
	local running = active
	if not running then
		return
	end
	active = nil

	--[[ Cleared BEFORE stop is called. A module's stop can throw, and an event
	     that failed to clean up must still stop being the active event — the
	     alternative is a round with a banner it can never take down. ]]
	publish(nil, 0)

	local entry = record(running.definition.id)
	if running.wasted then
		-- Its moment never came (Moment). Nobody saw anything, so it has not been.
		entry.count -= 1
	else
		entry.lastEndedAt = now
		lastIntensity = running.definition.intensity
		lastId = running.definition.id
		if lastIntensity >= FRIGHTS.Intensity then
			lastFrightAt = now
			quietEvents = 0
		else
			quietEvents += 1
		end
	end

	local module = modules[running.definition.id]
	if module and typeof(module.stop) == "function" then
		local ok, err = pcall(module.stop, running)
		if not ok then
			warn(
				string.format("[RandomEventDirector] %s stop threw: %s", running.definition.id, tostring(err))
			)
		end
	end

	schedule(now, false)
	if running.wasted then
		print(
			string.format(
				"[RandomEventDirector] %s waited, and its moment did not come",
				running.definition.id
			)
		)
		nextEventAt = now + FRIGHTS.Again
	end
end

--[[
	Tells everybody what this is: the state for whoever joins, the banner and its
	sound, and the line. At the start of nearly every event. A module that begins with
	something else sets `context.tellLater` in its start and calls `context.tell()`
	when the time comes; until then nothing on any screen says what is going on.
]]
local function tell(context: any)
	local definition = context.definition
	publish(definition, context.endsAt)
	context.told = true

	Remotes.Event.RandomEvent:FireAllClients({
		id = definition.id,
		name = definition.displayName,
		endsAt = context.endsAt,
		-- False when the event has a warning of its own, and the siren would be over it.
		siren = context.siren,
	})

	local service = round()
	if service and typeof(service.announce) == "function" and not definition.quiet then
		local line = context.announcement
		service:announce(
			"",
			if typeof(line) == "string" and line ~= "" then line else definition.announcement,
			context.announceFor
		)
	end
end

-- The promised one over, or cut off. Its stop is called whatever happens, as every event's is.
local function finishPromised()
	local running = promised
	if not running then
		return
	end
	promised = nil
	local ok, err = pcall(modules[running.definition.id].stop, running)
	if not ok then
		warn(string.format("[RandomEventDirector] %s stop threw: %s", running.definition.id, tostring(err)))
	end
end

--[[
	Starts one event. Returns what happened: "started", "declined", "threw" or
	"missing" (no module claims the id).

	A module's start may DECLINE by returning false and a reason: it looked and
	found nothing it can do (a supply drop with no clear drop point, a blackout
	with no lamp). That is not a failure and costs the round nothing: no
	banner, no cooldown, no count, nothing published, and stop is still called
	so a module that half-began cleans up. A start may also set
	`context.announcement` to say something truer than the config's line, and
	`context.announceFor`, in seconds, when that is more than a glance to read.

	`asked` is for one a tester asked for (debugEvent): it does not wait for its moment,
	and "sees" after the id is EmergencyBroadcast's.
]]
local function begin(definition: any, now: number, asked: (boolean | string)?): string
	local module = modules[definition.id]
	if not module then
		return "missing"
	end
	-- Not a blackout over the promised lamps: it would find half of them out and the rest would come on in it.
	if promised and (EventConfig.DarkEvents[definition.id] or promised.definition.id == definition.id) then
		print(string.format("[RandomEventDirector] %s declined: the lights are going already", definition.id))
		return "declined"
	end

	local context = {
		definition = definition,
		endsAt = now + definition.duration,
		--[[ The module's own scratch space. Nothing in this file reads inside it;
		     it exists so an event can keep whatever it needs between start,
		     update and stop without a global of its own. ]]
		state = {},
		asked = asked,
	}
	context.tell = function()
		if active == context then
			tell(context)
		end
	end
	active = context

	local entry = record(definition.id)
	entry.count += 1

	local ok, started, why = pcall(module.start, context)
	if not ok then
		warn(string.format("[RandomEventDirector] %s start threw: %s", definition.id, tostring(started)))
		--[[ Ended immediately, and stop is still called: a module that failed
		     halfway through starting is exactly the one whose cleanup matters. ]]
		finish(now)
		return "threw"
	end
	if started == false then
		active = nil
		entry.count -= 1
		if typeof(module.stop) == "function" then
			local stopped, err = pcall(module.stop, context)
			if not stopped then
				warn(string.format("[RandomEventDirector] %s stop threw: %s", definition.id, tostring(err)))
			end
		end
		print(
			string.format(
				"[RandomEventDirector] %s declined to start: %s",
				definition.id,
				if typeof(why) == "string" and why ~= "" then why else "it found nothing to do"
			)
		)
		return "declined"
	end

	--[[ Published only once start has succeeded, so a start that declines or
	     throws never flickers FL_EventId: SleeperService reads a dark event
	     ENDING as the lights coming back, and would wake every nest for a
	     blackout that never happened. The banner the same: a player is never told
	     about an event that did not happen. ]]
	if not context.tellLater then
		tell(context)
	end

	--[[ The siren is NOT played here. EventController plays it on the remote
	     above (for every event but the bonus, which is not a warning), which is
	     the same event arriving at the same moment, and playing it from both ends
	     is how you get two sirens a frame apart — the banner's own sound and a
	     second copy nobody asked for. One producer per sound. ]]

	print(
		string.format(
			"[RandomEventDirector] %s for %ds at %ds into the round",
			definition.id,
			definition.duration,
			math.floor(elapsed())
		)
	)
	return "started"
end

-- ── the tick ────────────────────────────────────────────────────────────────

local function step(now: number)
	if promised and now >= promised.endsAt then
		finishPromised()
	end
	if active then
		local module = modules[active.definition.id]
		if module and typeof(module.update) == "function" then
			local ok, err = pcall(module.update, active, now)
			if not ok then
				warn(
					string.format(
						"[RandomEventDirector] %s update threw: %s",
						active.definition.id,
						tostring(err)
					)
				)
			end
		end
		if now >= active.endsAt then
			finish(now)
		end
		return
	end

	if now < nextEventAt then
		return
	end

	--[[ Rescheduled whatever happens next, including when nothing does. Without
	     this an ineligible moment would leave the deadline in the past and the
	     director would try again every tick until something qualified — which is
	     the per-frame roll this design exists to avoid. ]]
	schedule(now, false)

	if not roundIsLive() then
		return
	end
	--[[ Somebody is down, or a boss has just come, and the last event was no fright either: a little later, up to
	     a minute in all, rather than the weather again because it was the only thing left to draw. ]]
	if quietEvents > 0 and putOff * FRIGHTS.Again < FRIGHTS.Apart and not Moment.isCalmEnough(now) then
		putOff += 1
		nextEventAt = now + FRIGHTS.Again
		return
	end
	putOff = 0
	local candidates, total = pool(now)
	local chosen = draw(candidates, total)
	if chosen and begin(chosen, now) == "declined" then
		--[[ A declined start does not use up the draw: one more from what was
		     left, the same moment, the same pool. Only one, so a module that
		     declines everything can never turn the tick into a loop. ]]
		local index = table.find(candidates, chosen)
		if index then
			table.remove(candidates, index)
			total -= weightOf(chosen)
		end
		local second = draw(candidates, total)
		if second then
			begin(second, now)
		end
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

--[[ Everything back to nothing, and the running event stopped if there is one.
     Called when a round ends, which is also when a round is abandoned, wiped or
     replaced — all four are the same thing to this file. ]]
function RandomEventDirector:reset()
	finishPromised()
	if active then
		finish(serverNow())
	end
	table.clear(history)
	lastIntensity = 0
	lastFrightAt = -math.huge
	quietEvents, putOff = 0, 0
	Moment.forget()
	lastId = ""
	nextEventAt = 0
	pausedSince = 0
	publish(nil, 0)
end

function RandomEventDirector:getActiveId(): string
	return if active then active.definition.id else ""
end

-- Whether an event has run this round, or is running.
function RandomEventDirector:hasRun(id: string): boolean
	local entry = history[id]
	return entry ~= nil and entry.count > 0
end

--[[
	Starts an event the round has PROMISED, now, and says whether it did: wave 13's lamps
	(Events/DarkWave). It is not a draw. It asks for no window, no cooldown and no turn, and it runs
	beside a drawn event rather than waiting for it, because a promise kept a minute late is broken.
	That is only for an event with no banner (`quiet`), or the two would talk at once. What it does
	respect: a live round, Campaign's refusals, EVERY MAN FOR THEMSELVES, and the dark. While a
	blackout has the lamps there is nothing to put out, and the caller may ask again.

	Its module is told by `context.certain`. It counts as the event having run, so an event that is
	not repeatable is not drawn after it, and heldLight and reset know it as they know a drawn one.
]]
function RandomEventDirector:certain(id: string): boolean
	local definition = EventConfig.get(id)
	local module = modules[id]
	if not definition or not definition.quiet or not module or promised or not roundIsLive() then
		return false
	end
	if Rivals.isOn() or (active and EventConfig.DarkEvents[active.definition.id]) then
		return false
	end
	if isCampaign() then
		local campaign = Registry.find("CampaignService")
		if campaign and campaign:refusesEvent(0) then
			return false
		end
	end
	--[[ The dice had the same one. Under way, it is what was promised, and twice in one wave would be a mistake to look
	     at. Only waiting for its moment, it makes room: this is the moment. ]]
	if active and active.definition.id == id then
		if not active.wasted then
			return true
		end
		finish(serverNow())
	end
	local context = {
		definition = definition,
		endsAt = serverNow() + definition.duration,
		state = {},
		certain = true,
	}
	promised = context
	local ok, started, why = pcall(module.start, context)
	if not ok or started == false then
		warn(
			string.format(
				"[RandomEventDirector] %s was promised and did not start: %s",
				id,
				tostring(if ok then why else started)
			)
		)
		finishPromised()
		return false
	end
	record(id).count += 1
	print(
		string.format("[RandomEventDirector] %s, promised, at %ds into the round", id, math.floor(elapsed()))
	)
	return true
end

--[[ Starts an event by name, ignoring the schedule but NOT the module. For a
     developer testing one, and for nothing else — the eligibility rules are
     skipped deliberately so a wave-6 event can be seen without playing to wave
     six. One that waits for its moment still waits. ]]
function RandomEventDirector:forceEvent(id: string): boolean
	local definition = EventConfig.get(id)
	if not definition or active or not modules[id] then
		return false
	end
	return begin(definition, serverNow()) == "started"
end

--[[
	The Studio test trigger: Workspace's FL_DebugEvent, set by a tester from the
	command bar (Server view) during a Play session, starts that event once
	through the same begin() a draw uses. Unlike forceEvent it RESPECTS the
	module's supported(): the point is to see what a real round would do on
	this map. It does NOT ask the rest of eligible() (windows, cooldowns,
	Classic's final-wave cut-off, Campaign's refusals), and says so in the
	Output when a draw would have refused. Every refusal says why. Listened
	to only when RunService:IsStudio(), and the attribute is cleared as soon
	as it is read, so setting the same id again runs it again. One that waits
	for its moment (Moment) does not: it begins now. See
	docs/RANDOM_EVENTS.md.
]]
function RandomEventDirector:debugEvent(id: string): string
	local function refuse(why: string): string
		print(string.format("[RandomEventDirector] FL_DebugEvent %q not started: %s", id, why))
		return "refused"
	end
	local name, wish = string.match(id, "^(%w+):(%w+)$")
	local definition = EventConfig.get(name or id)
	if not definition then
		local ids = {}
		for _, known in EventConfig.Definitions do
			table.insert(ids, known.id)
		end
		return refuse("no event has that id; the ids are " .. table.concat(ids, ", "))
	end
	local module = modules[definition.id]
	if not module then
		return refuse("no module in server/Events/Events claims it")
	end
	if active then
		return refuse(active.definition.id .. " is running; set it again when that ends")
	end
	if not roundIsLive() then
		return refuse("no round is in progress with a survivor up; start one and wait for wave 1")
	end
	-- Not from the tick, so it may start the lamp list if nothing has yet.
	Support.warm()
	local ok, supported = pcall(module.supported, definition)
	if not ok or supported ~= true then
		local why = if ok
			then "its module says this map cannot host it"
			else "supported() threw: " .. tostring(supported)
		if typeof(module.explain) == "function" then
			local explained, text = pcall(module.explain)
			if explained and typeof(text) == "string" and text ~= "" then
				why = text
			end
		end
		return refuse(why)
	end
	--[[ Said, never obeyed: the trigger shows what an event does on this map,
	     not whether a round would start it now. Asked before begin, which
	     moves the last-event state the back-to-back rules read. ]]
	local seconds = elapsed()
	if isCampaign() then
		seconds = math.min(seconds, CampaignConfig.Events.ClockCap)
	end
	local drawable = eligible(definition, serverNow(), seconds, waveIndex())
	local status = begin(definition, serverNow(), wish or true)
	print(string.format("[RandomEventDirector] FL_DebugEvent %q: %s", id, status))
	if status == "started" and not drawable then
		print(
			string.format(
				"[RandomEventDirector] FL_DebugEvent %q: a draw would not pick it right now (its time or wave "
					.. "window, its cooldown, the once-a-round or back-to-back rules, Classic's final-wave "
					.. "cut-off or a Campaign refusal); the trigger skips those, as asked",
				id
			)
		)
	end
	return status
end

--[[ DestructionService, as a part breaks, about a light hanging off it: what
     the running event switched it from (true or false), or nil when no event
     holds it. A lamp shot out during a blackout is then written down as it
     was BEFORE the blackout, and the next round puts it back lit. ]]
function RandomEventDirector:heldLight(light: Instance): boolean?
	-- The promised one, then the drawn one. By number and not from a list: either may be nil.
	for slot = 1, 2 do
		local running = if slot == 1 then promised else active
		local module = running and modules[running.definition.id]
		if module and typeof(module.held) == "function" then
			local ok, was = pcall(module.held, running, light)
			if ok and typeof(was) == "boolean" then
				return was
			end
		end
	end
	-- And the radio's job, which may have the map's lamps out as well (Jobs/Power).
	local jobs = Registry.find("JobService")
	return if jobs and typeof(jobs.heldLight) == "function" then jobs:heldLight(light) else nil
end

function RandomEventDirector:init()
	--[[ Loaded from the folder rather than from a list here, so adding an event
	     is a file. A module that fails to load is reported by name and the event
	     it belongs to is simply never eligible — `eligible` refuses anything with
	     no module. ]]
	local folder = script.Parent:FindFirstChild("Events")
	if not folder then
		warn("[RandomEventDirector] no Events folder beside me; no random events will run")
		return
	end

	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			local ok, module = pcall(require, child)
			if not ok or typeof(module) ~= "table" then
				warn(
					string.format("[RandomEventDirector] %s failed to load: %s", child.Name, tostring(module))
				)
			else
				--[[ One module can serve several ids — the three weather events
				     share one file and so do the two blackouts — so the mapping is
				     from the CONFIG's ids to whatever claims them, not from a file
				     name to an event. `claims` is how a module says which. ]]
				local claims = module.claims
				if typeof(claims) == "table" then
					for _, id in claims do
						modules[id] = module
					end
				elseif typeof(module.id) == "string" then
					modules[module.id] = module
				end
			end
		end
	end

	--[[ An event in the config with nothing to run it is a silent hole: it would
	     be drawn, refused by `eligible`, and never explained. Said once at boot,
	     where somebody can act on it. ]]
	for _, definition in EventConfig.Definitions do
		if not modules[definition.id] then
			warn(
				string.format(
					"[RandomEventDirector] %q is in EventConfig but no module claims it; it will never run",
					definition.id
				)
			)
		end
	end

	publish(nil, 0)
end

function RandomEventDirector:start()
	if not EventConfig.Enabled then
		return
	end

	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		local state = Workspace:GetAttribute(GA.RoundState)
		if state == Enums.RoundState.Starting then
			self:reset()
			--[[ The first window is measured from the round STARTING, not from
			     the first wave. Prep is part of the round the player is in, and
			     starting the clock later would push every event in a short round
			     into its second half. ]]
			schedule(serverNow(), true)
			--[[ The map's lamp list, a slice a frame through the prep (Support
			     and Lamps). A no-op on a map whose list is already built, which
			     is every replay of the same map. ]]
			Support.warm()
		elseif state ~= EventConfig.RunningState then
			self:reset()
		end
	end)

	--[[ A new map: the cached Events folder and the lamp list described the
	     old one, which has been destroyed. Forgotten, and the new map's list
	     started at once (a map can change outside a round's prep). ]]
	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		serviceTrove:add(maps.mapChanged:connect(function()
			Support.forgetMap()
			Support.warm()
		end))
	end

	--[[ The Studio test trigger (debugEvent). Never connected in a live game.
	     A value left on Workspace from Edit mode is cleared first: it would
	     already be set, and setting the same id again would change nothing. ]]
	if RunService:IsStudio() then
		Workspace:SetAttribute(GA.DebugEvent, nil)
		serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.DebugEvent), function()
			local wanted = Workspace:GetAttribute(GA.DebugEvent)
			if wanted == nil or wanted == "" then
				return
			end
			Workspace:SetAttribute(GA.DebugEvent, nil)
			self:debugEvent(tostring(wanted))
		end)
	end

	serviceTrove:connect(RunService.Heartbeat, function(delta: number)
		accumulator += delta
		if accumulator < TICK_INTERVAL then
			return
		end
		accumulator = 0

		local now = serverNow()

		--[[
			A paused round takes this with it, and SHIFTS rather than just skips.

			Every deadline here is an absolute server-time stamp, so returning
			early is not enough on its own: a five-minute pause would come back to
			a scheduled event whose moment had passed, and to a running one that
			had "ended" while nobody was playing. So the paused span is added to
			both. The same rule the round's own schedule follows, for the same
			reason — see RoundService._stepPause.
		]]
		if Workspace:GetAttribute(GA.Paused) == true then
			pausedSince = if pausedSince > 0 then pausedSince else now
			return
		end
		if pausedSince > 0 then
			local shift = math.max(now - pausedSince, 0)
			pausedSince = 0
			nextEventAt += shift
			if promised then
				promised.endsAt += shift
			end
			if active then
				active.endsAt += shift
				--[[ Republished so the client's own countdown moves with it rather
				     than showing an event that ends in the past. ]]
				if active.told then
					publish(active.definition, active.endsAt)
				end
			end
		end

		Moment.watch(now)
		step(now)
	end)
end

function RandomEventDirector:destroy()
	serviceTrove:destroy()
	self:reset()
	table.clear(modules)
end

Registry.register("RandomEventDirector", RandomEventDirector)

return RandomEventDirector
