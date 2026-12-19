--!nonstrict
--[[
	Blackout — the lights the map offers, turned off. And POWER FAILURE, which is
	the same thing done slowly.

	Two events, one module, for the same reason the three weather events share
	one: a power failure IS a blackout with a flicker in front of it and a
	staggered recovery behind it. They conflict with each other in EventConfig
	precisely because they are the same idea at two speeds, so a round never sees
	both at once and this file never has to reconcile them.

	── THE MAP OWNS THE LIGHTS ─────────────────────────────────────────────────
	Nothing here knows what a Clinton light is. The map puts fixtures in
	Events/Lights and the few that should come ON in Events/EmergencyLights.
	A map with no Events/Lights gets the game's own search instead (Support.mains
	and EventConfig.Fallback): its lamps, never the radio mast, the light
	towers, a puzzle's props, a pickup or a fire, and only if there are
	Fallback.MinLamps of them. `supported` and `start` read the same list in
	the same tick, which is what stops the global system announcing a blackout
	on a map with nothing to black out.

	── ENABLED, NOT DESTROYED ──────────────────────────────────────────────────
	A Light is switched with its Enabled property and the fixture it lives in is
	never touched. Deleting or hiding the parts would take the lamp posts with
	the light, and a round that ends mid-blackout would leave a map missing its
	street furniture. Every light this touches is recorded with what it was, so
	stop() puts back exactly what it found rather than "on" — a fixture the
	designer deliberately left dark stays dark, and so does one in the flicker.

	── A LAMP SHOT OUT IN THE DARK ─────────────────────────────────────────────
	A light whose part DestructionService has broken is left alone, here and in
	stop(): turning it back on would light an invisible, shattered lens. And
	DestructionService writes down what a breaking lamp looked like so the next
	round can put it back; asked through `held` (RandomEventDirector:heldLight),
	this hands it the state from BEFORE the blackout, or the next round would
	put the lamp back dark, and keep it dark every round after on that map.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.Config.EventConfig)

local Support = require(script.Parent.Parent.Support)

local FALLBACK = EventConfig.Fallback
local FOLDERS = EventConfig.MapFolders
local ID = EventConfig.Id

--[[ The flicker that opens a power failure: how many times the lights stutter
     before they give up, and how long each stutter is. The blackout proper has
     none of this — it just goes dark, which is the difference between the two
     events in one number. ]]
local FLICKER_COUNT = 5
local FLICKER_MIN = 0.06
local FLICKER_MAX = 0.22

--[[ How long the emergency set waits before coming on. A gap is the whole point:
     the moment of complete dark between the mains going and the emergency
     lighting arriving is the only part of this event anybody remembers. ]]
local EMERGENCY_DELAY = 2.2

local random = Random.new()

local Blackout = {}

--[[ Both ids. A power failure is this event with a flicker in front of it; they
     conflict in EventConfig so a round never sees the two at once. ]]
Blackout.claims = { ID.Blackout, ID.PowerFailure }

--[[ Offered only where there is something to turn off. From an authored
     Events/Lights one light is enough — a map with a single street lamp gets
     a smaller blackout, which is honest. From the game's own search it takes
     Fallback.MinLamps: one lamp and a radio mast is not a blackout. A map with
     none gets no blackout at all, which is the alternative to announcing an
     event that does nothing. ]]
function Blackout.supported(): boolean
	local lights, searched = Support.mains()
	return #lights >= (if searched then FALLBACK.MinLamps else 1)
end

-- Why supported() says no, for the Studio test trigger (RandomEventDirector).
function Blackout.explain(): string
	return Support.mainsReport()
end

--[[ Records every light with the state it was ALREADY in, and the part it
     shines from. Returning the record rather than storing it here is what lets
     one module serve two events without either one being able to see the
     other's. ]]
local function capture(lights: { Light }): { { light: Light, was: boolean, part: BasePart? } }
	local out = {}
	for _, light in lights do
		table.insert(out, { light = light, was = light.Enabled, part = Support.lampPart(light) })
	end
	return out
end

--[[ Destroyed lights are skipped rather than written to: the map is rebuilt
     between rounds and an event that outlives one would otherwise throw on the
     first fixture that went with it. A broken lamp is skipped too (see the
     header). ]]
local function usable(entry: any): boolean
	return entry.light.Parent ~= nil and not (entry.part ~= nil and Support.isBroken(entry.part))
end

local function switch(record: { any }, on: boolean)
	for _, entry in record do
		if usable(entry) then
			entry.light.Enabled = on
		end
	end
end

-- Back to what was FOUND, not to on.
local function putBack(record: { any })
	for _, entry in record do
		if usable(entry) then
			entry.light.Enabled = entry.was
		end
	end
end

--[[ The searched lamps that stutter in a power failure: those within
     Fallback.FlickerRadius of the team, nearest first, at most FlickerMax.
     Four hundred ceiling lights all flickering is four thousand writes in a
     second and a half, and a stutter at the far end of the map is one nobody
     sees; the rest just go dark when it fails. ]]
local function nearTeam(record: { any }): { any }
	local centre = Support.teamCentre()
	if not centre then
		return {}
	end
	local near = {}
	for _, entry in record do
		if entry.part then
			local distance = (entry.part.Position - centre).Magnitude
			if distance <= FALLBACK.FlickerRadius then
				table.insert(near, { entry = entry, distance = distance })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.distance < b.distance
	end)
	local out = {}
	for index = 1, math.min(#near, math.max(math.floor(FALLBACK.FlickerMax), 0)) do
		out[index] = near[index].entry
	end
	return out
end

function Blackout.start(context: any)
	local state = context.state
	local lights, searched = Support.mains()
	--[[ Nothing to switch off: declined (RandomEventDirector), so no banner
	     says LIGHTS OUT over a lit map and the event's cooldown is not spent.
	     A drawn blackout never gets here, because supported() read the same
	     list in the same tick; a forced one can. ]]
	if #lights == 0 then
		return false, Support.mainsReport()
	end

	--[[ Set FIRST, before anything schedules itself against it. Every delayed
	     step below checks it, and setting it further down meant the plain
	     blackout — which does not go through the flicker loop that used to set
	     it — scheduled its emergency lights against a false and never turned
	     them on. ]]
	state.running = true
	state.mains = capture(lights)
	state.emergency = capture(Support.lights(FOLDERS.EmergencyLights))
	-- What every light was before this event, for DestructionService (see `held`).
	state.saved = {}
	for _, entry in state.mains do
		state.saved[entry.light] = entry.was
	end
	for _, entry in state.emergency do
		state.saved[entry.light] = entry.was
	end
	state.generation = (state.generation or 0) + 1
	local mine = state.generation

	--[[ A power failure promises EMERGENCY LIGHTING ONLY, which is a lie on a
	     map with no emergency set: the director says the definition's other
	     line instead (context.announcement). ]]
	if #state.emergency == 0 and context.definition.announcementNoEmergency then
		context.announcement = context.definition.announcementNoEmergency
	end

	--[[ Emergency lighting is forced OFF first, whatever the designer left it
	     at. It is the light that means "the mains have failed", and one that was
	     already on before the failure says nothing. ]]
	switch(state.emergency, false)

	local slow = context.definition.id == ID.PowerFailure

	local function fail()
		--[[ The sky sags at the moment the lights actually go, not when the event
		     starts. For a plain blackout those are the same instant; for a power
		     failure the flicker comes first, and darkening the whole scene before
		     the first stutter gave the ending away — the player saw the world dim
		     and then watched the lights pretend to fight it. ]]
		Support.setWeather("Blackout")
		switch(state.mains, false)
		task.delay(EMERGENCY_DELAY, function()
			--[[ The generation check is the whole safety story for these delayed
			     steps. An event can end — a round wipe, a map swap — between the
			     schedule and the fire, and without this the emergency lights come
			     on two seconds into the NEXT round. ]]
			if state.generation == mine and state.running then
				switch(state.emergency, true)
			end
		end)
	end

	if not slow then
		fail()
		return
	end

	-- Every authored light stutters; of the searched ones, the few round the team.
	local flicker = if searched then nearTeam(state.mains) else state.mains

	--[[ The flicker, on its own thread because it sleeps. Nothing waits for it:
	     the event is already running, and a stutter that fails to finish leaves
	     the lights wherever it got to until stop() puts them back. Each "on"
	     puts back what the light WAS, so a fixture left dark never flashes. ]]
	task.spawn(function()
		for _ = 1, FLICKER_COUNT do
			if state.generation ~= mine or not state.running then
				return
			end
			switch(flicker, false)
			task.wait(random:NextNumber(FLICKER_MIN, FLICKER_MAX))
			if state.generation ~= mine or not state.running then
				return
			end
			putBack(flicker)
			task.wait(random:NextNumber(FLICKER_MIN, FLICKER_MAX))
		end
		if state.generation == mine and state.running then
			fail()
		end
	end)
end

--[[ DestructionService, through RandomEventDirector:heldLight, as a part
     breaks: what this light was before the event switched it, or nil for a
     light it never touched. ]]
function Blackout.held(context: any, light: Instance): boolean?
	local state = context.state
	if not state.running or not state.saved then
		return nil
	end
	return state.saved[light]
end

function Blackout.stop(context: any)
	local state = context.state
	state.running = false
	--[[ Bumped so anything still sleeping — a flicker mid-loop, the emergency
	     delay — finds a number that is not its own and returns without writing.
	     Cheaper and more certain than cancelling threads, and it cannot miss
	     one. ]]
	state.generation = (state.generation or 0) + 1

	--[[ Back to what was FOUND, not to on. A fixture the designer left dark is
	     part of how the map looks and this event does not get to relight it,
	     and a lamp broken since stays as DestructionService left it. ]]
	putBack(state.mains or {})
	putBack(state.emergency or {})

	Support.setWeather(nil)
end

return Blackout
