--!nonstrict
--[[
	Lights Walk — the lamps go out one by one, toward you.

	Far down the street a lamp dies with a clack. Then the next, nearer. Eight seconds later the last
	one goes over your heads and it is dark and quiet for five. Then something comes from the end
	where it began, or nothing does. A little later the lamps come back, the near ones first.

	No banner, no siren and no line (`quiet` in EventConfig): the lamps say it. A drawn one happens in
	a round in three or four; one happens for certain in wave 13, THE LIGHTS ARE GOING (Events/DarkWave).

	── IT WAITS FOR ITS MOMENT ─────────────────────────────────────────────────
	It is nothing in the middle of a fight, in a break or with a boss up. Two draws in three land in one
	of those, so a drawn one that does is kept, not thrown away: `update` looks twice a second for a wave
	with time left and no wall coming, for up to WAIT_MOST seconds, and only then does it begin.

	── WHICH LAMPS ─────────────────────────────────────────────────────────────
	The ones a blackout would take (Support.mains), within REACH of the team, and from the side that
	has the most of them. Farthest first. What stands behind the team goes with the last step.

	── STEPS, NEVER A FLICKER ──────────────────────────────────────────────────
	Every lamp goes off once and comes on once. When anybody in the server has REDUCE MOTION on, they
	go and come in four groups instead of one after the other. It is the whole server's then, because
	the lamps are the map's and everybody sees the same ones.

	── EVERY LAMP IS WHAT IT WAS ───────────────────────────────────────────────
	The same rules as Blackout, and for the same reasons: what each light was is written down first, a
	lamp shot out meanwhile is left as DestructionService left it, and `held` tells that service what
	it was before. A neon lens stops glowing with its lamp, or a dark ceiling would still be a row of
	white panels; its material goes back as well, and only if it is still the one this put there.
	`stop` puts back whatever is still out, whenever it is called.

	── A MAP WITH NO LAMPS ─────────────────────────────────────────────────────
	Never drawn there. The certain one uses the sky: AtmosphereService's failure of the light, held.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local Registry = require(Shared.Util.Registry)

local Support = require(script.Parent.Parent.Support)

local FALLBACK = EventConfig.Fallback
local GA = Attributes.Game

local REACH = 200 -- studs from the team
local STOREY = 40 -- and this far up or down: not the lamps of a street under the bridge
local FEWEST = 5 -- fixtures in reach, or it is no walk
local AT_FEET = 14 -- the rest go together once it is this close

local WALK_SECONDS = 8
local MOST_STEPS = 18
local CALM_STEPS = 4 -- REDUCE MOTION
local DARK_SECONDS = 5 -- quiet, after the last one
local AFTER_SECONDS = 6 -- still dark while it comes
local HORDE_WAIT = 24 -- in wave 13 it stays dark for that wave's own horde to come into it, and waits this long for one
local BACK_SECONDS = 3.5
local MOST_BACK = 8 -- groups they come back in
local SKY_SECONDS = 4

-- What a wave has to have left for it, how long a drawn one waits for such a moment, and whether something comes at all.
local WAVE_LEFT = 25
local WAIT_MOST = 60
local COMES = 0.6
local SPECIAL = 0.3 -- of those, for two players and more
local SEND_RADIUS = 60

local PEAK = Enums.PacingState.SustainPeak -- a wall of them is coming in

-- What a neon lens is made of while its lamp is out. Not glass, which this game may take for a window.
local LENS_OFF = Enum.Material.SmoothPlastic

local random = Random.new()

type Fixture = { part: BasePart?, lights: { any }, at: Vector3, along: number, lens: boolean, off: boolean }

local LightsWalk = {}

LightsWalk.claims = { EventConfig.Id.LightsWalk }

local function alive(): number
	local survivors = Registry.find("SurvivorService")
	return if survivors and typeof(survivors.getAliveSurvivors) == "function"
		then #survivors:getAliveSurvivors()
		else 0
end

-- Whether anybody here has asked for a calmer screen. Only what they set in the game itself is known here.
local function wantsCalm(): boolean
	local store = Registry.find("SettingsStore")
	local survivors = Registry.find("SurvivorService")
	if not store or typeof(store.choiceOf) ~= "function" or not survivors then
		return false
	end
	for _, player in survivors:getAliveSurvivors() do
		if store:choiceOf(player, "reduceMotion") == true then
			return true
		end
	end
	return false
end

--[[ The lit fixtures round `centre` by the part they shine from, each with how far along the walk it
     stands: high is far off on the side it starts from. And which way that is. ]]
local function fixtures(centre: Vector3): ({ Fixture }, Vector3)
	local byPart: { [Instance]: Fixture } = {}
	local out: { Fixture } = {}
	for _, light in (Support.mains()) do
		local part = Support.lampPart(light)
		if not part or not light.Enabled or Support.isBroken(part) then
			continue
		end
		local offset = part.Position - centre
		if math.abs(offset.Y) > STOREY or Vector3.new(offset.X, 0, offset.Z).Magnitude > REACH then
			continue
		end
		local fixture = byPart[part]
		if not fixture then
			fixture = {
				part = part,
				lights = {},
				at = part.Position,
				along = 0,
				lens = part.Material == Enum.Material.Neon,
				off = false,
			}
			byPart[part] = fixture
			table.insert(out, fixture)
		end
		table.insert(fixture.lights, light)
	end

	--[[ The side: of eight, the one with the most lamps in a quarter turn, each counting by how far
	     off it is, so that a street running away from the team beats a cluster at its elbow. ]]
	local best, bestScore = Vector3.zAxis, -1
	local first = random:NextInteger(0, 7)
	for turn = 0, 7 do
		local angle = (first + turn) * math.pi / 4
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local score = 0
		for _, fixture in out do
			local offset = Vector3.new(fixture.at.X - centre.X, 0, fixture.at.Z - centre.Z)
			if offset.Magnitude > AT_FEET and offset.Unit:Dot(way) > 0.7 then
				score += offset.Magnitude
			end
		end
		if score > bestScore then
			best, bestScore = way, score
		end
	end
	for _, fixture in out do
		local offset = fixture.at - centre
		fixture.along = offset.X * best.X + offset.Z * best.Z
	end
	table.sort(out, function(a, b): boolean
		if a.along ~= b.along then
			return a.along > b.along
		end
		return a.at.X < b.at.X
	end)
	return out, best
end

--[[ The order cut into at most `most` steps, as even as they go: the ones ahead of the team one after
     the other, and with the last of those everything at its feet and behind it. ]]
function LightsWalk.steps(list: { Fixture }, most: number): { { Fixture } }
	local ahead, rest = {}, {}
	for _, fixture in list do
		table.insert(if fixture.along > AT_FEET then ahead else rest, fixture)
	end
	local out = {}
	local count = math.min(#ahead, math.max(most - (if #rest > 0 then 1 else 0), 1))
	local from = 1
	for step = 1, count do
		local to = math.floor(step * #ahead / count + 0.5)
		local group = {}
		for index = from, to do
			table.insert(group, ahead[index])
		end
		from = to + 1
		table.insert(out, group)
	end
	if #rest > 0 then
		table.insert(out, rest)
	end
	return out
end

local function usable(light: Instance, part: BasePart?): boolean
	return light.Parent ~= nil and not (part ~= nil and Support.isBroken(part))
end

local function putOut(fixture: Fixture)
	fixture.off = true
	for _, entry in fixture.lights do
		if usable(entry.light, fixture.part) then
			entry.light.Enabled = false
		end
	end
	if fixture.lens and fixture.part and fixture.part.Material == Enum.Material.Neon then
		fixture.part.Material = LENS_OFF
	end
end

local function bringBack(fixture: Fixture)
	if not fixture.off then
		return
	end
	fixture.off = false
	for _, entry in fixture.lights do
		if usable(entry.light, fixture.part) then
			entry.light.Enabled = entry.was
		end
	end
	-- The lens of a broken lamp as well: it is hidden, and the next round shows it again.
	if fixture.lens and fixture.part and fixture.part.Material == LENS_OFF then
		fixture.part.Material = Enum.Material.Neon
	end
end

-- One lamp of the group, the nearest to the team, is the one that is heard.
local function clack(group: { Fixture }, centre: Vector3)
	local near, gap = nil, math.huge
	for _, fixture in group do
		local distance = (fixture.at - centre).Magnitude
		if distance < gap then
			near, gap = fixture.at, distance
		end
	end
	if near then
		Support.play("LampOut", near)
	end
end

local function enough(): boolean
	local lights, searched = Support.mains()
	if #lights < (if searched then FALLBACK.MinLamps else 1) then
		return false
	end
	local centre = Support.teamCentre()
	return centre ~= nil and #(fixtures(centre)) >= FEWEST
end

function LightsWalk.supported(): boolean
	return enough()
end

-- Why supported() says no, for the Studio test trigger (RandomEventDirector).
function LightsWalk.explain(): string
	return string.format(
		"fewer than %d lit lamps within %d studs of the team; %s",
		FEWEST,
		REACH,
		Support.mainsReport()
	)
end

--[[ Something, out of the dark at the end where it began. Never a special for somebody who is alone:
     one that pins has nobody to be shot off by. ]]
local function send(from: Vector3)
	local director = Registry.find("DirectorService")
	if not director or typeof(director.sendFrom) ~= "function" then
		return
	end
	local team = alive()
	if team >= 2 and random:NextNumber() < SPECIAL then
		if director:sendFrom(from, Enums.Infected.Hunter, 1, SEND_RADIUS) > 0 then
			return
		end
	end
	director:sendFrom(from, Enums.Infected.Common, math.min(3 + team, 9), SEND_RADIUS)
end

-- Whether this is a moment for it: a wave with time left, no boss, and no wall of them coming in.
local function isMoment(): boolean
	local round = Registry.find("RoundService")
	if Workspace:GetAttribute(GA.WavePhase) ~= "Active" or Workspace:GetAttribute(GA.TankActive) == true then
		return false
	end
	if Workspace:GetAttribute(GA.PacingState) == PEAK then
		return false
	end
	if not round or round:getWaveIndex() == EventConfig.DarkWave then
		return false -- that wave has one of its own, which takes the place of this (RandomEventDirector:certain)
	end
	return round:getWaveTimeRemaining() >= WAVE_LEFT
end

-- `context` as the director makes it, with `certain` when a wave has promised it and nothing may be refused.
function LightsWalk.start(context: any)
	local state = context.state
	local centre = Support.teamCentre()
	if not centre then
		return false, "nobody is up"
	end
	state.waiting = not context.certain and not isMoment()
	context.wasted = state.waiting -- given back if it ends like this, as the frights that wait are (Moment)
	if state.waiting then
		if not enough() then
			return false, LightsWalk.explain()
		end
		context.endsAt = Workspace:GetServerTimeNow() + WAIT_MOST
		return
	end

	local list = if enough() then (fixtures(centre)) else {}
	if #list == 0 then
		if not context.certain then
			return false, LightsWalk.explain()
		end
		local atmosphere = Registry.find("AtmosphereService")
		if not atmosphere or typeof(atmosphere.failLight) ~= "function" then
			return false, "no lamps, and no sky to use instead"
		end
		atmosphere:failLight(SKY_SECONDS)
		local director = Registry.find("DirectorService")
		if director and typeof(director.hush) == "function" then
			director:hush(SKY_SECONDS)
		end
		-- Overhead, and one for everybody: it is the sky that fails.
		Support.play("LampOut", centre + Vector3.yAxis * 20)
		state.sky = true
		return
	end

	state.running = true
	state.generation = (state.generation or 0) + 1
	state.fixtures = list
	state.saved = {}
	for _, fixture in list do
		for index, light in fixture.lights do
			fixture.lights[index] = { light = light, was = light.Enabled }
			state.saved[light] = light.Enabled
		end
	end

	local calm = wantsCalm()
	local steps = LightsWalk.steps(list, if calm then CALM_STEPS else MOST_STEPS)
	local farEnd = list[1].at
	local comes = context.certain == true or random:NextNumber() < COMES
	local after = AFTER_SECONDS + (if context.certain then HORDE_WAIT else 0)
	local mine = state.generation
	context.endsAt = Workspace:GetServerTimeNow() + WALK_SECONDS + DARK_SECONDS + after + BACK_SECONDS + 2

	-- Whether this walk is still on. Holds still while the round is paused.
	local function rest(seconds: number): boolean
		local left = seconds
		while left > 0 do
			local slept = task.wait(math.min(left, 0.1))
			if state.generation ~= mine or not state.running then
				return false
			end
			if Workspace:GetAttribute(GA.Paused) ~= true then
				left -= slept
			end
		end
		return true
	end

	local director = Registry.find("DirectorService")
	if director and typeof(director.hush) == "function" then
		director:hush(WALK_SECONDS + DARK_SECONDS)
	end

	--[[ On a thread of its own because it sleeps. stop() moves the generation on, and the next rest
	     says so before anything else is written. ]]
	task.spawn(function()
		Support.setWeather("Blackout") -- the sky sags as they go, over the same few seconds
		for index, group in steps do
			for _, fixture in group do
				putOut(fixture)
			end
			clack(group, centre)
			if index < #steps and not rest(WALK_SECONDS / math.max(#steps - 1, 1)) then
				return
			end
		end
		if not rest(DARK_SECONDS) then
			return
		end
		if comes then
			send(farEnd)
		end
		if context.certain then
			local waited = 0
			while waited < HORDE_WAIT and Workspace:GetAttribute(GA.PacingState) ~= PEAK do
				if not rest(0.5) then
					return
				end
				waited += 0.5
			end
		end
		if not rest(AFTER_SECONDS) then
			return
		end
		Support.setWeather(nil)
		local back = LightsWalk.backSteps(list, if calm then CALM_STEPS else MOST_BACK)
		for index, group in back do
			for _, fixture in group do
				bringBack(fixture)
			end
			if index < #back and not rest(BACK_SECONDS / math.max(#back - 1, 1)) then
				return
			end
		end
	end)
	return
end

-- A drawn one that is waiting: begun at the first moment for it. Over by itself when none comes.
function LightsWalk.update(context: any)
	if context.state.waiting and isMoment() then
		if LightsWalk.start(context) == false then
			context.state.waiting = false
			context.endsAt = 0
		end
	end
end

-- The way back: from the team outward, in at most `most` even groups.
function LightsWalk.backSteps(list: { Fixture }, most: number): { { Fixture } }
	local out = {}
	local count = math.min(#list, most)
	local from = #list
	for step = 1, count do
		local to = #list - math.floor(step * #list / count + 0.5) + 1
		local group = {}
		for index = from, to, -1 do
			table.insert(group, list[index])
		end
		from = to - 1
		table.insert(out, group)
	end
	return out
end

--[[ DestructionService, through RandomEventDirector:heldLight, as a part breaks: what this light was
     before the walk, or nil for one it never touched. ]]
function LightsWalk.held(context: any, light: Instance): boolean?
	local state = context.state
	if not state.running or not state.saved then
		return nil
	end
	return state.saved[light]
end

function LightsWalk.stop(context: any)
	local state = context.state
	if state.sky then
		return -- the sky comes back by itself
	end
	state.running = false
	state.generation = (state.generation or 0) + 1
	for _, fixture in state.fixtures or {} do
		bringBack(fixture)
	end
	if state.fixtures then
		Support.setWeather(nil)
	end
end

return LightsWalk
