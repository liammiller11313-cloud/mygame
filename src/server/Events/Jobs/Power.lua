--!nonstrict
--[[
	THE POWER — start the generator before they find you in the dark (Events/JobService).

	From the prep on a yellow generator stands somewhere on the map, humming, with two floodlights on a mast. When the
	radio asks for it the hum chokes, the floodlights stutter and are out, and with them the sky's light sags and the
	map's own lamps go, those within REACH studs of it. At the generator one holds USE and pulls the cord: Seconds of
	it, a pull a second. Several do it together and are faster (Each, Fastest). Whoever lets go, is hit or walks off
	has not lost anything: what is done stays done. At each quarter it coughs and the lights try. Then it catches, all
	of the light comes back, and everybody within Ammo studs of it has full guns.

	── NOBODY IS LEFT IN THE DARK ──────────────────────────────────────────────
	However it ends, the light comes back: started, not started in time (it catches by itself, with a cough), the job
	thrown out, the round over, the map gone. `lightsBack` is the one way there, it can be called at any time and as
	often as one likes, and `clear` calls it as well.

	── WHO HAS THE LIGHTS ──────────────────────────────────────────────────────
	The map's lamps can only be one event's at a time. `dark` in this module and in the context tell JobService: this
	job is not begun while Blackout, Power Failure or the walking lamps are on, and none of them is drawn while it has
	the lamps out. What each lamp was is written down first and put back exactly; one that is shot out meanwhile stays
	as DestructionService left it, and `held` tells that service what it was before. It is not the event Blackout: the
	end of that one wakes every sleeping nest.
	The sky belongs to the weather. The dark is asked for while no weather is on, given up when rain or fog begins, and
	asked for again when it is over.

	Nothing here is timed by a thread or by the clock on the wall: `update` and `rest` get their ticks from JobService,
	which stops them in a pause. Of a client it takes one thing, that it holds USE, and SurvivorService measures that.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local Registry = require(Shared.Util.Registry)

local StationModel = require(script.Parent.Parent.Parent.Assets.StationModel)
local StationSpot = require(script.Parent.Parent.Parent.Level.StationSpot)
local Support = require(script.Parent.Parent.Support)
local WorkHolds = require(script.Parent.Parent.Parent.Round.WorkHolds)

local POWER = ClassicConfig.Jobs.Power
local ID = EventConfig.Id

local COPY = table.freeze({
	Down = "The generator is down. Somebody get it running before they find you in the dark.",
	Done = "It's running. Everybody next to it has full ammo.",
	Lost = "Forget it, it caught by itself. Lucky.",
	Verb = "PULL",
	Subject = "THE GENERATOR CORD",
	Note = "TWO PEOPLE ARE FASTER",
})

-- How far from the team it is put up. The nearest it may be is a walk, and the furthest one that a break covers half of.
local NEAR, FAR = 60, 140
local ROOM = 7
local TRIES = 3
-- And from where they are when the job is due it may be this far.
local TOO_FAR = 280

local REACH = 160 -- the map's lamps that hang on it
local STOREY = 60
local GROUPS, GROUP_EVERY = 4, 0.25 -- they come back from the generator outward

--[[ How it dies: seconds in, and whether the floodlights are on from then. Two stutters and out. For whoever has asked
     for a calmer screen (REDUCE MOTION) they go out once: it is the whole server's lamp, so one of them is enough. ]]
local DYING = table.freeze({ { 0.3, false }, { 0.5, true }, { 0.9, false }, { 1.1, true }, { 1.4, false } })
local OUT_AT = 1.4
local TRY = 0.2 -- how long the lights are on when it coughs
local AGAIN = 0.9 -- from the cough to the start, when it catches by itself

local RUNS_AT = 0.7 -- where the needle stands while it runs
local HUM_AGAIN = 5
local HELD = 0.25 -- somebody who has held it within this many seconds is at it
local CORD_EVERY = 0.05

-- The events that have the sky while they are on.
local WEATHER: { [string]: boolean } = {
	[ID.HeavyRain] = true,
	[ID.DenseFog] = true,
	[ID.Thunderstorm] = true,
	[ID.LightsWalk] = true,
}
for id in EventConfig.DarkEvents do
	WEATHER[id] = true
end
-- What a neon lens is made of while its lamp is out (as in Events/Events/LightsWalk).
local LENS_OFF = Enum.Material.SmoothPlastic

local random = Random.new()

--[[ `dark`: it wants the map's lamps, so it is not begun while an event has them. ]]
local Power = { id = "Power", dark = true }

-- The context whose generator can be started right now, for the holds, which come without one.
local now: any = nil

-- ── the lights ──────────────────────────────────────────────────────────────

local function wantsCalm(): boolean
	local store, survivors = Registry.find("SettingsStore"), Registry.find("SurvivorService")
	if store and typeof(store.choiceOf) == "function" and survivors then
		for _, player in survivors:getAliveSurvivors() do
			if store:choiceOf(player, "reduceMotion") == true then
				return true
			end
		end
	end
	return false
end

local function activeEvent(): string
	local director = Registry.find("RandomEventDirector")
	return if director then director:getActiveId() else ""
end

-- Whether this event is one that switches the map's lamps.
local function hasLamps(id: string): boolean
	return EventConfig.DarkEvents[id] == true or id == ID.LightsWalk
end

-- A lamp whose part has been shot out, or that went with its map, is nobody's to switch any more.
local function usable(entry: any): boolean
	return entry.light.Parent ~= nil and not (entry.part and Support.isBroken(entry.part))
end

local function lampsOut(state: any)
	local lamps = {}
	local at = state.station.frame.Position
	-- Never beside an event that has them: what it has put out already would be written down as dark.
	if not hasLamps(activeEvent()) then
		for _, light in (Support.mains()) do
			local part = Support.lampPart(light)
			local offset = if part then part.Position - at else nil
			if
				part
				and offset
				and light.Enabled
				and not Support.isBroken(part)
				and math.abs(offset.Y) <= STOREY
				and Vector3.new(offset.X, 0, offset.Z).Magnitude <= REACH
			then
				table.insert(lamps, {
					light = light,
					part = part,
					lens = part.Material == Enum.Material.Neon,
					away = offset.Magnitude,
				})
			end
		end
	end
	table.sort(lamps, function(a, b): boolean
		return a.away < b.away
	end)
	state.was = {}
	for _, entry in lamps do
		state.was[entry.light] = true
		entry.light.Enabled = false
		if entry.lens then
			entry.part.Material = LENS_OFF
		end
	end
	state.lamps = lamps
end

local function lampBack(state: any, entry: any)
	if state.was then
		state.was[entry.light] = nil
	end
	if usable(entry) then
		entry.light.Enabled = true
	end
	-- The lens of a broken lamp as well: it is hidden, and the next round shows it again.
	if entry.lens and entry.part.Material == LENS_OFF then
		entry.part.Material = Enum.Material.Neon
	end
end

-- The sky: ours while no weather is on. Asked ten times a second while it is dark.
local function holdSky(state: any)
	if WEATHER[activeEvent()] then
		state.sky = false
	elseif not state.sky then
		state.sky = true
		Support.setWeather("Blackout")
	end
end

local function freeSky(state: any)
	if state.sky and not WEATHER[activeEvent()] then
		Support.setWeather(nil)
	end
	state.sky = false
end

--[[ All of the light back: at once, or the lamps in GROUPS from the generator outward (`rest` goes on with them). ]]
local function lightsBack(context: any, slowly: boolean?)
	local state = context.state
	freeSky(state)
	if slowly and state.lamps and #state.lamps > 0 then
		state.back = { each = math.ceil(#state.lamps / GROUPS), left = 0 }
		return
	end
	for _, entry in state.lamps or {} do
		lampBack(state, entry)
	end
	state.lamps, state.was, state.back = nil, nil, nil
	context.dark = false
end

local function stepBack(context: any, dt: number)
	local state = context.state
	local back = state.back
	back.left -= dt
	if back.left > 0 then
		return
	end
	back.left = GROUP_EVERY
	-- A blackout somebody called for by name (a tester, the campaign's own) has the map now: its end is ours as well.
	if hasLamps(activeEvent()) then
		return
	end
	for _ = 1, math.min(back.each, #state.lamps) do
		lampBack(state, table.remove(state.lamps, 1))
	end
	if #state.lamps == 0 then
		lightsBack(context)
	end
end

-- ── the machine ─────────────────────────────────────────────────────────────

local function play(context: any, category: string, key: string): any
	local station = context.state.station
	return if station then context.play(category, key, station.body) else nil
end

local function hush(state: any)
	if state.hum then
		state.hum:Destroy()
		state.hum = nil
	end
end

-- The prompt over it, by the words on it; nothing to say while it runs.
local function offer(station: any, open: boolean)
	local WORK = Attributes.Work
	station.model:SetAttribute(WORK.Verb, if open then COPY.Verb else nil)
	station.model:SetAttribute(WORK.Subject, if open then COPY.Subject else nil)
	station.model:SetAttribute(WORK.Note, if open then COPY.Note else nil)
end

local function run(context: any)
	local state = context.state
	local station = state.station
	state.mode = "runs"
	state.share = 0
	state.holders = {}
	state.tryLeft = nil
	if now == context then
		now = nil
	end
	offer(station, false)
	StationModel.shine(station, true)
	StationModel.pilot(station, true)
	StationModel.smoke(station, true)
	StationModel.needle(station, RUNS_AT)
	StationModel.pull(station, 0)
	hush(state)
	state.hum = play(context, "Generator", "Run")
	state.humAt = 0
end

-- Dead: the hum is gone, the needle is down, and it can be worked at.
local function goOut(context: any)
	local state = context.state
	state.mode = "out"
	now = context
	hush(state)
	StationModel.shine(state.station, false)
	StationModel.needle(state.station, 0)
	StationModel.smoke(state.station, false)
	play(context, "Event", "LampOut")
	context.dark = true
	lampsOut(state)
	holdSky(state)
	offer(state.station, true)
end

local function restock(context: any)
	local inventory = Registry.find("InventoryService")
	if not inventory then
		return
	end
	local at = context.state.station.frame.Position
	for _, each in context.players() do
		if (each.root.Position - at).Magnitude <= POWER.Ammo then
			for _, slot in { Enums.Slot.Primary, Enums.Slot.Secondary } do
				inventory:restock(each.player, slot)
			end
		end
	end
end

--[[ It catches. `by` whoever pulled last, or by itself. Once: whoever else is holding it finds it running. ]]
local function catch(context: any)
	run(context)
	play(context, "Generator", "Start")
	play(context, "LootRoom", "TubeStrike")
	lightsBack(context, true)
end

-- ── holding USE at it ───────────────────────────────────────────────────────

local function contextOf(target: Instance): any
	local context = now
	local station = context and context.state.station
	return if station and station.model == target and context.state.mode == "out" then context else nil
end

local function hands(state: any): number
	local count = 0
	for player, at in state.holders do
		if player.Parent and os.clock() - at <= HELD then
			count += 1
		else
			state.holders[player] = nil
		end
	end
	return count
end

WorkHolds.offer(Attributes.JobStationTag, {
	verb = COPY.Verb,
	can = function(_, target: Instance): number?
		return if contextOf(target) then POWER.Seconds else nil
	end,
	share = function(_, target: Instance): number
		local context = contextOf(target)
		return if context then context.state.share else 0
	end,
	--[[ One share for all of them. Each hand adds its part of what they are worth together, every frame it holds. ]]
	step = function(player: Player, target: Instance, dt: number): number?
		local context = contextOf(target)
		if not context then
			return nil
		end
		local state = context.state
		if Workspace:GetAttribute(Attributes.Game.Paused) == true then
			return state.share
		end
		state.holders[player] = os.clock()
		local count = math.max(hands(state), 1)
		local rate = math.min(1 + POWER.Each * (count - 1), POWER.Fastest) / count
		state.share = math.min(state.share + dt * rate / POWER.Seconds, 1)
		-- Here and not on the job's tick, which is too slow for a hand that pulls: twenty times a second.
		if os.clock() - (state.cordAt or 0) >= CORD_EVERY then
			state.cordAt = os.clock()
			StationModel.pull(state.station, math.sin(state.share * POWER.Seconds % 1 * math.pi) ^ 2)
		end
		return state.share
	end,
	done = function(_, target: Instance)
		local context = contextOf(target)
		if context then
			context.state.started = true
			catch(context)
			restock(context)
		end
	end,
	stopped = function(player: Player, target: Instance)
		local context = contextOf(target)
		if context then
			context.state.holders[player] = nil
		end
	end,
})

-- The cord goes out and back once a second of work, and at each quarter it coughs and the lights try.
local function stepWork(context: any, dt: number)
	local state = context.state
	local station = state.station
	if state.tryLeft then
		state.tryLeft -= dt
		if state.tryLeft <= 0 then
			state.tryLeft = nil
			StationModel.shine(station, false)
		end
	end
	local pulls = state.share * POWER.Seconds
	local working = hands(state) > 0
	if working then
		local out = math.sin(pulls % 1 * math.pi) ^ 2
		StationModel.needle(station, 0.08 + (0.15 + 0.3 * state.share) * out)
		if math.floor(pulls + 0.3) ~= state.heard then
			state.heard = math.floor(pulls + 0.3)
			play(context, "TowerBoard", "Turn")
		end
	elseif state.working then
		StationModel.pull(station, 0)
		StationModel.needle(station, 0)
	end
	state.working = working
	local quarter = math.floor(state.share * 4)
	if quarter > state.quarter and quarter < 4 then
		state.quarter = quarter
		play(context, "TowerBoard", "Cough")
		if not state.calm then
			state.tryLeft = TRY
			StationModel.shine(station, true)
		end
	end
	context.count(math.floor(pulls + 0.001))
end

-- ── a place for it ──────────────────────────────────────────────────────────

local function find(context: any): (CFrame?, boolean)
	local centre = Support.teamCentre()
	if not centre then
		return nil, false
	end
	for _ = 1, TRIES do
		local floor = context.place(NEAR, FAR, ROOM)
		if context.over then
			return nil, false
		elseif not floor then
			break
		end
		local frame, low = StationSpot.on(floor, centre, StationSpot.loose())
		if frame then
			return frame, low
		end
	end
	return StationSpot.search(NEAR, FAR)
end

-- No item is laid under it later on. Given back in `clear`.
local function reservePads(state: any)
	local placer = Registry.find("ItemPlacer")
	state.pads = {}
	for _, pad in if placer then CollectionService:GetTagged("FL_ItemSpawn") else {} do
		if pad:IsA("BasePart") and (pad.Position - state.station.frame.Position).Magnitude < 6 then
			if placer:isPadFree(pad) then
				placer:reservePad(pad)
				table.insert(state.pads, pad)
			end
		end
	end
end

-- Puts it up, running, when there is a place. Yields.
local function putUp(context: any)
	local state = context.state
	if state.station or state.looking then
		return
	end
	state.looking = true
	local root = Support.mapRoot()
	local ok, frame, low = pcall(find, context)
	state.looking = false
	if not ok then
		warn("[Power] could not look for a place: " .. tostring(frame))
		return
	end
	if context.over or not frame or Support.mapRoot() ~= root then
		return
	end
	local station = StationModel.build(frame, low)
	for _, light in station.lights do
		if light:IsA("SpotLight") then
			light.Range = POWER.Light
		end
	end
	state.station = station
	CollectionService:AddTag(station.model, Attributes.JobStationTag)
	station.model.Parent = context.folder
	reservePads(state)
	run(context)
	print(
		string.format(
			"[Power] the generator stands at (%d, %d, %d)%s",
			frame.Position.X,
			frame.Position.Y,
			frame.Position.Z,
			if low then ", with the short mast" else ""
		)
	)
end

-- ── the job (see JobService's header) ───────────────────────────────────────

local function isOn(): boolean
	return ClassicConfig.isOn("Jobs") and ClassicConfig.Jobs.Power.Enabled
end

function Power.prep(context: any)
	if isOn() then
		putUp(context)
	end
end

function Power.supported(context: any): boolean
	if not isOn() then
		return false
	end
	-- There was no place at the prep, and they are somewhere else now.
	putUp(context)
	local station, centre = context.state.station, Support.teamCentre()
	return station ~= nil
		and station.model.Parent ~= nil
		and context.state.mode == "runs"
		and context.state.back == nil
		and centre ~= nil
		and (station.frame.Position - centre).Magnitude <= TOO_FAR
end

function Power.start(context: any): boolean?
	local state = context.state
	if not state.station or state.mode ~= "runs" then
		return false
	end
	state.mode = "dying"
	state.dying = 0
	state.stutter = 0
	state.calm = wantsCalm()
	state.share, state.quarter, state.heard = 0, 0, 0
	state.holders = {}
	state.started = false
	if state.hum then
		state.hum.PlaybackSpeed *= 0.62
	end
	StationModel.pilot(state.station, false)
	StationModel.needle(state.station, 0.25)
	context.goal(state.station.model)
	context.show("POWER", "PULLS", POWER.Seconds)
	context.say(COPY.Down)
	return nil
end

function Power.update(context: any, dt: number): string
	local state = context.state
	if not state.station or state.station.model.Parent == nil then
		return "lost"
	end
	if state.mode == "dying" then
		state.dying += dt
		local step = DYING[state.stutter + 1]
		if step and state.dying >= step[1] and state.dying < OUT_AT then
			state.stutter += 1
			if not state.calm then
				StationModel.shine(state.station, step[2])
			end
		end
		if state.dying >= OUT_AT then
			goOut(context)
		end
		return "going"
	end
	if state.started then
		return "done"
	end
	holdSky(state)
	stepWork(context, dt)
	return "going"
end

function Power.stop(context: any, why: string)
	local state = context.state
	if not state.station then
		lightsBack(context)
		return
	end
	if why == "done" then
		context.say(COPY.Done)
	elseif why == "over" then
		run(context)
		lightsBack(context)
	else
		-- Nobody came. A cough, and it catches by itself (`rest`), but the map has its light back now.
		if now == context then
			now = nil
		end
		offer(state.station, false)
		StationModel.pull(state.station, 0)
		state.mode = "alone"
		state.alone = AGAIN
		play(context, "TowerBoard", "Cough")
		lightsBack(context, true)
		context.say(COPY.Lost)
	end
end

function Power.rest(context: any, dt: number): boolean
	local state = context.state
	if not state.station then
		return state.looking == true
	end
	if state.back then
		stepBack(context, dt)
	end
	if state.mode == "alone" then
		state.alone -= dt
		if state.alone <= 0 then
			run(context)
			play(context, "Generator", "Start")
		end
	elseif state.mode == "runs" then
		-- The voices are counted, and one that got none asks again; and a needle that never moves is painted on.
		state.humAt += dt
		if state.humAt >= HUM_AGAIN then
			state.humAt = 0
			if not state.hum or state.hum.Parent == nil then
				state.hum = play(context, "Generator", "Run")
			end
		end
		state.needleIn = (state.needleIn or 0) - dt
		if state.needleIn <= 0 then
			state.needleIn = 0.4
			StationModel.needle(state.station, RUNS_AT + random:NextNumber(-0.03, 0.03))
		end
	end
	return true
end

function Power.clear(context: any)
	local state = context.state
	lightsBack(context)
	hush(state)
	if now == context then
		now = nil
	end
	local placer = Registry.find("ItemPlacer")
	for _, pad in if placer then state.pads or {} else {} do
		placer:releasePad(pad)
	end
	state.pads = nil
	if state.station then
		state.station.model:Destroy()
		state.station = nil
	end
end

--[[ DestructionService, through RandomEventDirector:heldLight and JobService, as a part breaks: what this light was
     before the generator died, or nil for one it never touched. ]]
function Power.held(context: any, light: Instance): boolean?
	return if context.state.was then context.state.was[light] else nil
end

return Power
