--!nonstrict
--[[
	ExtractionService — Last Light, the extraction at the end of the final wave.

	Forty seconds before the round ends a road flare is lit on one of the map's
	supply-drop pads, far enough from the team that getting there is a
	decision; its red pillar goes up, and the arrow every survivor already
	follows reads EVAC. At fifteen seconds the horde turns toward the light. At
	ten a searchlight drops onto the pad out of the dark. When the clock hits
	zero, everybody inside the circle, on their feet or downed, is EXTRACTED.
	Everybody else who held out HELD THE LINE and wins exactly as they always
	did: this is a bonus, never a second way to lose.

	── WHERE IT HOOKS IN ─────────────────────────────────────────────────────
	RoundService calls resolve() inside endRound, on a Victory, BEFORE the
	RoundEnded remote goes out, so the results poster can say which of the two a
	player got; ProgressionService asks wasExtracted() for the XP. The pads are
	the map's own Events/SupplyDrops parts (Support.dropPoints), so no map work
	is needed.

	The arrow is shared with the puzzle rooms (PuzzleService), so this only ever
	clears an arrow it put up itself.

	── WHAT IS ON THE GROUND ───────────────────────────────────────────────────
	The flare itself, burning where it lies with its tip over the pad's centre,
	and a red band round it whose outer edge is the circle's, so a team running
	in can see where the light counts before the searchlight shows them; with
	nothing on the ground, the edge of the circle was a guess until the HUD
	lit. Above them it is light and sound: the pillar, the smoke, and at ten
	seconds the searchlight. There is no helicopter, which is cheaper on a phone
	and scarier in the dark. All of it is parts, particles, beams, lights and
	one adornment built in this file, so there is no asset to upload or to go
	missing.

	── WHO IS IN THE LIGHT, BEFORE THE BELL ────────────────────────────────────
	The circle used to be asked about exactly once, at zero, and the answer was
	a line on the results poster: a team ran at a flare for forty seconds with
	no way to know whether where they stood would count. So from the flare on,
	the same test resolve() uses is asked five times a second for every
	survivor still in the fight, and the answer is published on each of them as
	Attributes.Player.InLight — written only when it flips. The HUD draws IN
	THE LIGHT from it (LastLightController) and the countdown's caption reads
	it; neither measures anything itself, so the box can never light for
	somebody the bell is about to call HELD THE LINE. It goes back to false the
	moment the round ends, the map changes or the server returns to the lobby.

	Numbers in GameModeConfig.Extraction. Off in Versus and in Campaign.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityConfig = require(Shared.Config.AbilityConfig)
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local RigUtil = require(Shared.Util.RigUtil)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local Support = require(script.Parent.Parent.Events.Support)

local CONFIG = GameModeConfig.Extraction
local GA = Attributes.Game
local PA = Attributes.Player

--[[ How often the circle is asked about once the flare is down: five times a
     second, so a survivor who steps over the line sees the box answer inside a
     fifth of a second plus the trip to their screen. A handful of distance
     checks and one survivor list per tick — the list is the only allocation,
     and it is the same call resolve() makes once. ]]
local LIGHT_INTERVAL = 0.2

local FLARE_COLOR = Color3.fromRGB(255, 70, 50)
local SEARCHLIGHT_COLOR = Color3.fromRGB(235, 242, 255)
local PILLAR_HEIGHT = 140
--[[ Low enough to reach the pad: Roblox clamps every Light's Range to 60
     studs and the light is gone at its range, so a head 60 up lit nothing. ]]
local SEARCHLIGHT_HEIGHT = 36
--[[ The searchlight's cone: its SpotLight's Angle (the whole cone, so a half
     angle of 22.5 degrees, which lights a circle about as wide as the
     extraction's on the pad), and where the visible shaft of it ends, this
     far over the pad. Not on the pad: the shaft is a camera-facing Beam, a
     flat ribbon turned toward each viewer, and run down to the floor it was
     as wide as the circle there and stood between every survivor in the
     circle and the flare, a flat see-through sheet across the ground, the
     horde and the team, turning as they turned. Ending it over the head of
     anybody the circle counts (RadiusHeight over the pad, plus a tall
     avatar's eye) keeps it a shaft of light coming down out of the dark;
     the light itself still reaches the pad, and the pool it throws there is
     what shows where it lands. ]]
local SEARCHLIGHT_ANGLE = 45
local SEARCHLIGHT_SHAFT_END = CONFIG.RadiusHeight + 7

--[[ The road flare, as lengths of cylinder laid end to end, in studs along it
     from the middle of its burning tip toward the cap: the Neon tip, the red
     stick, and a black cap sleeved over the far end, 1.3 studs in all. Longer
     than a real flare beside a survivor, because this is the length that still
     reads as one from a few strides off. ]]
local FLARE_RODS = table.freeze({
	table.freeze({
		name = "Tip",
		from = -0.06,
		to = 0.06,
		width = 0.17,
		color = Color3.fromRGB(255, 176, 150),
		material = Enum.Material.Neon,
	}),
	table.freeze({
		name = "Stick",
		from = 0.06,
		to = 1.12,
		width = 0.2,
		color = Color3.fromRGB(190, 32, 28),
		material = Enum.Material.SmoothPlastic,
	}),
	table.freeze({
		name = "Cap",
		from = 1.08,
		to = 1.24,
		width = 0.24,
		color = Color3.fromRGB(34, 32, 32),
		material = Enum.Material.SmoothPlastic,
	}),
})
--[[ How far off the floor the flare's axis lies: the cap's radius, so the
     widest piece rests on the floor and no piece is sunk into it. ]]
local FLARE_AXIS = 0.12
--[[ How far over the tip the red light hangs: in the middle of the flame,
     where the light of a real flare comes from. Down on the floor its light
     would only graze the floor, and ShadowMap lights a surface by how squarely
     the light falls on it, so the red pool round the flare would all but
     vanish. With FLARE_AXIS it puts the light 0.57 over the floor. It used to
     hang 0.6 over the pad's centre, which on a pad laid flush is half the
     pad's thickness lower, so on a thick pad the pool is a little brighter
     than it was. ]]
local FLAME_LIFT = 0.45
--[[ Where the pillar's foot stands, over the burning tip: at the top of the
     flame's licks rather than on the tip itself. The pillar is a wide,
     additive ribbon that always faces the camera, and standing on the tip it
     laid a red glow over the whole flare whenever the flare pointed away from
     the viewer; up here the flame fills the gap, so it still reads as rising
     out of the fire. Its foot is narrower than the searchlight's for the same
     reason. ]]
local PILLAR_FOOT = 1
local PILLAR_FOOT_WIDTH = 1.4
--[[ And its width at the top, where it has faded out. Wider than the foot on
     purpose: a beam's width runs straight from one end to the other, so
     narrowing only the foot thinned the whole 140 studs, and the beacon read
     about 40 percent fainter from across the map. Its area weighted by how
     opaque it is (the beam fades from 0.35 see-through at the foot to clear at
     the top), 0.65 x 140 x (2 x 1.4 + 2.7) / 6 = 83.4 square studs, is the old
     2.5-to-0.5 pillar's again; narrowed at the foot alone it was 50.1. It is
     fainter than the old one for the first third of the way up, over the
     flare, and stronger above that. ]]
local PILLAR_TOP_WIDTH = 2.7

--[[ The floor under the pad is searched for from this far over the pad's
     centre down to this far under it. The rise is small on purpose: an awning
     or a balcony over the pad must never answer, and RaycastUtil.groundAt's
     own default starts ten studs up, higher than a shop awning. ]]
local FLOOR_RISE = 3
local FLOOR_DEPTH = 6
--[[ The steepest floor a flare lies along (the floor normal's Y): about 37
     degrees. Anything steeper reads as level, so a flare never lies up a
     wall or a step's edge. ]]
local FLOOR_UP = 0.8

--[[ The band on the ground that marks the circle: this wide inward from the
     circle's edge, this thick and lifted this far off the floor so it never
     flickers into it (the light tower ring's thickness and lift), and this
     see-through. ]]
local BAND_WIDTH = 0.8
local BAND_HEIGHT = 0.12
local BAND_LIFT = 0.15
local BAND_TRANSPARENCY = 0.4

-- Engine textures, which ship with every client and cannot fail to load mid-round.
local FIRE_TEXTURE = "rbxasset://textures/particles/fire_main.dds"
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

local ExtractionService = {}

local serviceTrove = Trove.new()
local random = Random.new()

--[[ The final wave's extraction, from the flare to the result. Reset per round. ]]
local state = {
	armed = false, -- in the final wave of a co-op round
	pad = nil :: Vector3?,
	flared = false,
	lured = false,
	lit = false,
	effects = nil :: any, -- a Trove of the flare, its circle and the searchlight
	extracted = {} :: { [Player]: boolean },
	happened = false, -- a flare went up this round
	lightAt = 0, -- os.clock() of the next InLight pass
}

--[[ The survivors this service has published InLight = true on, and the pass
     each one was last seen alive in. A survivor who dies in the circle drops
     out of getAliveSurvivors, so they are never asked about again — `seen`
     going stale is how their light is put out rather than left burning on a
     body. Both keyed by Player and emptied when they leave. ]]
local lit: { [Player]: boolean } = {}
local seen: { [Player]: number } = {}
local pass = 0

--[[
	A Studio test run (ExtractionService:debugRun, set off by FL_DebugTest
	"LastLight"), or nil.

	It borrows `state` and step() whole, so what a tester sees is the real
	sequence from the real code. This holds only what a test run cannot take
	from the round: its own clock in place of FL_RoundEndsAt (`endsAt`, held
	through a pause from `steppedAt`), the pad it chose up front so it could
	say where, and the arrow it found up (`arrow`, `arrowLabel`) so it can put
	that back. While it is set, resolve() and wasExtracted() answer nobody.
]]
local testRun: any = nil

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[ExtractionService] " .. message)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function say(text: string, duration: number?)
	local round = Registry.find("RoundService")
	if round and typeof(round.announce) == "function" then
		round:announce("RADIO", text, duration)
	end
end

local function setWaypoint(position: Vector3?)
	if position then
		Workspace:SetAttribute(GA.WaypointPosition, position)
		Workspace:SetAttribute(GA.WaypointLabel, CONFIG.Label)
	elseif Workspace:GetAttribute(GA.WaypointLabel) == CONFIG.Label then
		-- Only our own arrow comes down; a puzzle room's is the puzzle's.
		Workspace:SetAttribute(GA.WaypointPosition, nil)
		Workspace:SetAttribute(GA.WaypointLabel, "")
	end
end

local function clearEffects()
	if state.effects then
		state.effects:destroy()
		state.effects = nil
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  The circle
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Whether `player` is standing in the light over `pad`: within Radius of its
	centre across the ground and RadiusHeight of it up or down. On their feet or
	on the floor, it is the same question — carrying a friend into the beam is
	what this exists for, and a downed body's root is where the body is.

	The ONE test. resolve() asks it at the bell and the InLight pass asks it
	five times a second before that, so what the box says and what the poster
	says cannot disagree. No character, no root: not in the light.
]]
local function inLight(player: Player, pad: Vector3): boolean
	local character = player.Character
	local root = character and RigUtil.getRoot(character)
	if not root then
		return false
	end
	local offset = root.Position - pad
	-- Across the ground only; the height has its own, looser limit.
	local flat = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
	return flat <= CONFIG.Radius and math.abs(offset.Y) <= CONFIG.RadiusHeight
end

--[[ Publishes one survivor's answer, only when it is not already the answer
     published. True is remembered in `lit` so it can be put out later. ]]
local function setInLight(player: Player, value: boolean)
	if (lit[player] == true) == value then
		return
	end
	lit[player] = if value then true else nil
	player:SetAttribute(PA.InLight, value)
end

--[[ One pass: every survivor still in the fight is asked, and anybody lit on an
     earlier pass who is no longer in the fight — dead in the circle, or gone to
     spectating — goes dark. ]]
local function refreshLight(pad: Vector3)
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getAliveSurvivors) ~= "function" then
		return
	end
	pass += 1
	for _, player in survivors:getAliveSurvivors() do
		seen[player] = pass
		setInLight(player, inLight(player, pad))
	end
	-- Clearing a key while walking the table is the one write Lua allows mid-walk.
	for player in lit do
		if seen[player] ~= pass then
			setInLight(player, false)
		end
	end
end

--[[ Every light out. Walks the whole server rather than only `lit`, so a player
     somehow left showing true — whatever wrote it — is put back as well: false
     for everybody is what the round ending, a map change and the lobby all
     promise. A handful of reads, a few times a round. ]]
local function clearLight()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(PA.InLight) == true then
			player:SetAttribute(PA.InLight, false)
		end
	end
	table.clear(lit)
	table.clear(seen)
	state.lightAt = 0
end

local function reset()
	testRun = nil -- a test run ends here with the rest, and endDebug comes through here too
	clearEffects()
	clearLight()
	if state.flared then
		setWaypoint(nil)
	end
	state.armed = false
	state.pad = nil
	state.flared = false
	state.lured = false
	state.lit = false
	state.happened = false
	table.clear(state.extracted)
end

--[[ A test run's clock: the end it counts down to, held while the round is
     paused the way RoundService holds FL_RoundEndsAt for the real one, by
     adding each paused step back on. ]]
local function debugClock(run: any): number
	local now = serverNow()
	if Workspace:GetAttribute(GA.Paused) == true then
		run.endsAt += math.max(now - run.steppedAt, 0)
	end
	run.steppedAt = now
	return run.endsAt
end

--[[
	Calls off a test run's lure, for every infected still walking to `pad`.

	InfectedService:lure hands each body in range the pad and a deadline
	(InfectedBrain:lureTo), and nothing takes that back early. A run cut short
	after its lure would leave them walking to the light for the rest of it,
	into whatever cut the run short: the final wave starting, or the round
	ending.

	Only a body whose point IS the pad is touched. One that was never lured
	has no point, and one a pipe bomb or a Witch has called since has that
	point instead, so both are left exactly as they are. The deadline goes to
	zero and nothing else changes: each brain's next think takes its own
	expiry path, the one a lure that runs out takes, and picks a survivor as
	it would have done when the lure ran out.
]]
local function unlure(pad: Vector3)
	local infected = Registry.find("InfectedService")
	if not infected or typeof(infected.getAlive) ~= "function" or typeof(infected.getBrain) ~= "function" then
		return
	end
	for _, model in infected:getAlive() do
		local brain = infected:getBrain(model)
		if brain and brain.lurePosition == pad then
			brain.lureUntil = 0
		end
	end
end

--[[
	Ends a test run, at its zero or early, and puts back all it borrowed.

	reset() takes it all down, exactly as for a map change: the flare and the
	searchlight, everybody's InLight, the EVAC arrow, and every field of
	`state` step() wrote, including any added later. `extracted` is emptied
	with them and holds nothing here: resolve() fills it only at a Victory,
	never while a test run is on, and wave 1 has emptied it since the last.

	Cut short after its lure (`why` given, `state.lured` set), the horde it
	called goes back to hunting as well (unlure), asked before reset() clears
	the flag. At its zero there is nothing to call off: the lure was set for
	the time that was left, so it runs out with the run.

	Then the arrow goes back to what it pointed at before the run (a loot room,
	say) when `restoreArrow` is set, which is whenever the round goes on. When
	the round has ended it only comes down, as the real one's does:
	PuzzleService has cleared its own arrow by then, and putting a room back
	would point the scoreboard at it.
]]
local function endDebug(restoreArrow: boolean, why: string?)
	local run = testRun
	if not run then
		return
	end
	local lured = why ~= nil and state.lured
	reset()
	if lured then
		unlure(run.pad)
	end
	if
		restoreArrow
		and typeof(run.arrow) == "Vector3"
		and run.arrowLabel ~= CONFIG.Label
		and Workspace:GetAttribute(GA.WaypointPosition) == nil
	then
		Workspace:SetAttribute(GA.WaypointPosition, run.arrow)
		Workspace:SetAttribute(GA.WaypointLabel, tostring(run.arrowLabel or ""))
	end
	if why then
		print(
			string.format(
				"[ExtractionService] FL_DebugTest LastLight: ended early, %s; nothing was recorded%s and "
					.. "everything is put back",
				why,
				if lured then ", the horde it lured is let go" else ""
			)
		)
	end
end

--[[ A test run's zero. Who the bell WOULD call, by the same test resolve()
     asks, said in the Output and nowhere else: EXTRACTED for each survivor in
     the light, HELD THE LINE for every other player, which is what each one's
     results poster would read on a Victory. Then everything is put back. ]]
local function finishDebug(pad: Vector3)
	local survivors = Registry.find("SurvivorService")
	local alive = if survivors and typeof(survivors.getAliveSurvivors) == "function"
		then survivors:getAliveSurvivors()
		else {}
	local extracted, held = {}, {}
	for _, player in Players:GetPlayers() do
		if table.find(alive, player) and inLight(player, pad) then
			table.insert(extracted, player.Name)
		else
			table.insert(held, player.Name)
		end
	end
	print(
		string.format(
			"[ExtractionService] FL_DebugTest LastLight: zero. Would be EXTRACTED: %s. Would have HELD THE "
				.. "LINE: %s. A test run records nothing (no extraction, no XP, nothing in the results), "
				.. "and everything is put back",
			if #extracted > 0 then table.concat(extracted, ", ") else "nobody",
			if #held > 0 then table.concat(held, ", ") else "nobody"
		)
	)
	endDebug(true, nil)
end

-- ════════════════════════════════════════════════════════════════════════════
--  The pad, the flare, its circle and the searchlight
-- ════════════════════════════════════════════════════════════════════════════

--[[ A supply-drop pad in the distance band, at random so the same map does not
     always send the team the same way. With none in the band, the farthest pad
     there is: a long run is still a run. Nil on a map with no pads at all. ]]
local function pickPad(): Vector3?
	local pads = Support.dropPoints()
	if #pads == 0 then
		warnOnce("nopads", "this map has no Events/SupplyDrops parts; no extraction this round")
		return nil
	end
	local centre = Support.teamCentre()
	if not centre then
		return nil
	end
	local inBand: { Vector3 } = {}
	local nearest, nearestMiss = nil, math.huge
	for _, part in pads do
		local distance = (part.Position - centre).Magnitude
		if distance >= CONFIG.MinDistance and distance <= CONFIG.MaxDistance then
			table.insert(inBand, part.Position)
		end
		local miss = math.abs(distance - math.clamp(distance, CONFIG.MinDistance, CONFIG.MaxDistance))
		if miss < nearestMiss then
			nearest, nearestMiss = part.Position, miss
		end
	end
	if #inBand > 0 then
		return inBand[random:NextInteger(1, #inBand)]
	end
	--[[ None in the band: the pad that misses it by least, but not one so far
	     off it that the run is either impossible in forty seconds or free. ]]
	if nearest and nearestMiss <= CONFIG.MinDistance * 0.5 then
		return nearest
	end
	warnOnce(
		"band",
		"no supply-drop pad on this map is a fair run from where the team stood; no extraction this round"
	)
	return nil
end

--[[ Every part Last Light puts in the world: anchored, and it never collides,
     never answers a raycast and never registers a touch, because all of it
     sits in the middle of the last fight of the round. A flare a survivor
     stubs a foot on, a holder that stops a shot meant for the zombie behind
     it, or a touch that lands on it instead of on a body would each be a bug
     nobody could see the cause of. No shadow: every piece is small, and it is
     drawn on every phone in the server. ]]
local function piece(name: string, size: Vector3, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = cframe
	return part
end

--[[ An invisible one, for lights and effects: it hangs in the middle of the
     fight, so nothing may stand on it, shoot it or touch it. ]]
local function holder(name: string, position: Vector3, parent: Instance): Part
	local part = piece(name, Vector3.new(0.2, 0.2, 0.2), CFrame.new(position))
	part.Transparency = 1
	part.Parent = parent
	return part
end

--[[
	The floor under the pad, for the flare to lie on and the band to sit on.

	Not the pad's own centre: a pad laid flush with the ground has its centre
	half its thickness under the floor, and one left a little proud floats. So
	the floor is found straight down from FLOOR_RISE over the pad, and with
	nothing there before FLOOR_DEPTH under it, the pad's centre is the answer.

	Bodies are not floor. Every character, the horde (alive and dead) and the
	gore are left out, or the flare could come down on a corpse's back; so is
	this service's own folder, though nothing in it answers a raycast anyway.

	Returns the point and the floor's normal, with any floor steeper than
	FLOOR_UP read as level.
]]
local function floorUnder(pad: Vector3, folder: Instance): (Vector3, Vector3)
	local ignore: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	--[[ Asked of GoreService rather than found by name, as EnchantService does,
	     so renaming the folder cannot quietly let bodies back in. ]]
	local gore = Registry.find("GoreService")
	if gore and typeof(gore._folder) == "Instance" then
		table.insert(ignore, gore._folder)
	end
	--[[ Nor is anything lying on the pad. Every pickup's visible parts answer a
	     raycast (the TAKE prompt needs them to), so a dropped gun or a thrown
	     Wally at the pad's centre would carry the flare, and the band with it,
	     up onto its back for the whole forty seconds; a placed turret the same. ]]
	for _, tag in { Attributes.PickupTag, AbilityConfig.TurretTag } do
		for _, item in CollectionService:GetTagged(tag) do
			table.insert(ignore, item)
		end
	end
	local floor, normal = RaycastUtil.groundAt(pad, FLOOR_DEPTH, ignore, FLOOR_RISE)
	if not floor then
		return pad, Vector3.yAxis
	end
	if not normal or normal.Y < FLOOR_UP then
		normal = Vector3.yAxis
	end
	return floor, normal
end

--[[ The frame a lying flare is built in: X along it from the burning tip
     toward the cap, Y out of the floor, the origin on the floor under the tip.
     `heading` turns it about the floor's normal. The heading is laid along the
     floor before it is used, and on a floor no steeper than FLOOR_UP what is
     left of it is never shorter than 0.8, so it always points somewhere. ]]
local function lyingFrame(floor: Vector3, normal: Vector3, heading: number): CFrame
	local flat = Vector3.new(math.cos(heading), 0, math.sin(heading))
	local along = (flat - normal * flat:Dot(normal)).Unit
	return CFrame.fromMatrix(floor, along, normal)
end

local function beam(from: Attachment, to: Attachment, color: Color3, width0: number, width1: number): Beam
	local b = Instance.new("Beam")
	b.Attachment0 = from
	b.Attachment1 = to
	b.Color = ColorSequence.new(color)
	b.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Width0 = width0
	b.Width1 = width1
	b.FaceCamera = true
	b.Segments = 1
	b.Parent = from.Parent
	return b
end

--[[
	The flare, and the circle it marks, in Workspace.FL_Extraction.

	A road flare thrown down on the pad, burning: a red stick with a black cap
	on one end and a Neon tip on the other, lying on the floor under the pad
	at any heading, its tip over the pad's centre so that the pillar, the band
	and the searchlight all share one middle. Sparks spit off the tip and a
	small flame stands on it. The red light hangs in the flame (FLAME_LIFT)
	and the smoke rises from the tip. The pillar rises from just over the
	flame (PILLAR_FOOT above the tip) and reads through fog from across the
	map.

	Round it, a red band on the ground whose outer edge is exactly Radius from
	the pad's centre. Both stay until clearEffects. Shadows off throughout: one
	light, about forty seconds, on every phone in the server.
]]
local function lightFlare(pad: Vector3)
	clearEffects()
	local trove = Trove.new()
	state.effects = trove

	local folder = Instance.new("Folder")
	folder.Name = "FL_Extraction"
	folder.Parent = Workspace
	trove:add(folder)

	local floor, normal = floorUnder(pad, folder)

	local flare = Instance.new("Model")
	flare.Name = "Road Flare"
	local frame = lyingFrame(floor, normal, random:NextNumber(0, math.pi * 2))
	for _, rod in FLARE_RODS do
		local part = piece(
			rod.name,
			Vector3.new(rod.to - rod.from, rod.width, rod.width),
			frame * CFrame.new((rod.from + rod.to) * 0.5, FLARE_AXIS, 0)
		)
		-- A Roblox cylinder's round faces are the ends of its X: here, along the flare.
		part.Shape = Enum.PartType.Cylinder
		part.Color = rod.color
		part.Material = rod.material
		part.Parent = flare
	end

	--[[ The holder hangs straight over the tip, upright whatever the floor is
	     doing, so its Top is the sky's: the flame and the smoke climb and the
	     pillar stands straight up. ]]
	local tip = frame * Vector3.new(0, FLARE_AXIS, 0)
	local flame = holder("Flame", tip + Vector3.new(0, FLAME_LIFT, 0), flare)
	local light = Instance.new("PointLight")
	light.Color = FLARE_COLOR
	light.Range = 26
	light.Brightness = 3
	light.Shadows = false
	light.Parent = flame

	-- Where the fire, the sparks and the smoke start: on the tip itself.
	local burn = Instance.new("Attachment")
	burn.Name = "Burn"
	burn.Position = Vector3.new(0, -FLAME_LIFT, 0)
	burn.Parent = flame

	--[[ A ParticleEmitter rather than a Fire: a Fire's Size stops at 2, a
	     bonfire on a stick this long. Quick, bright licks that climb about a
	     stud off the tip at most, white at the root and red at the top. ]]
	local fire = Instance.new("ParticleEmitter")
	fire.Name = "Fire"
	fire.Texture = FIRE_TEXTURE
	fire.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 226, 206)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 110, 80)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 30, 24)),
	})
	fire.LightEmission = 1
	fire.LightInfluence = 0
	fire.Size = NumberSequence.new(0.5, 0.12)
	fire.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.6, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	fire.Lifetime = NumberRange.new(0.22, 0.4)
	fire.Rate = 30
	fire.Speed = NumberRange.new(1.2, 2.4)
	fire.Acceleration = Vector3.new(0, 3, 0)
	fire.SpreadAngle = Vector2.new(8, 8)
	fire.Rotation = NumberRange.new(0, 360)
	fire.RotSpeed = NumberRange.new(-90, 90)
	--[[ Drawn a little toward the camera, so the flame shows in front of the
	     tip it starts inside, and less of its root is lost in the floor. ]]
	fire.ZOffset = 0.2
	fire.Parent = burn

	--[[ Sparks spat off the tip that fall back round it, as a flare's do: a
	     fountain about a stud high that lands within about two studs. ]]
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Texture = SPARK_TEXTURE
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 236, 214), Color3.fromRGB(255, 110, 70))
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Size = NumberSequence.new(0.14, 0)
	sparks.Lifetime = NumberRange.new(0.25, 0.55)
	sparks.Rate = 30
	sparks.Speed = NumberRange.new(5, 10)
	sparks.SpreadAngle = Vector2.new(50, 50)
	sparks.Acceleration = Vector3.new(0, -35, 0)
	sparks.Drag = 2
	sparks.Parent = burn

	--[[ Smoke with the smoke texture: an emitter given none draws the sparkle
	     star. Thin and small where it leaves the tip, so it never hides the
	     flare it comes from, then thick as it climbs. ]]
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = SMOKE_TEXTURE
	smoke.Color = ColorSequence.new(Color3.fromRGB(255, 120, 100), Color3.fromRGB(90, 40, 40))
	smoke.LightEmission = 0.4
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.25, 2),
		NumberSequenceKeypoint.new(1, 6),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.2, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(3, 5)
	smoke.Rate = 10
	smoke.Speed = NumberRange.new(3, 5)
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Parent = burn

	--[[ The pillar, from just over the flame (PILLAR_FOOT) into the sky. A
	     camera-facing ribbon, so from inside it, standing on the flare, it is
	     a red sheet across the lens: every screen fades it, and the
	     searchlight's shaft, where its own camera stands in or beside them
	     (client Effects/LastLightBeams), and this is built the same for
	     everybody. ]]
	local foot = Instance.new("Attachment")
	foot.Name = "PillarFoot"
	foot.Position = burn.Position + Vector3.new(0, PILLAR_FOOT, 0)
	foot.Parent = flame
	local sky = Instance.new("Attachment")
	sky.Name = "Sky"
	sky.Position = foot.Position + Vector3.new(0, PILLAR_HEIGHT, 0)
	sky.Parent = flame
	local pillar = beam(foot, sky, FLARE_COLOR, PILLAR_FOOT_WIDTH, PILLAR_TOP_WIDTH)
	pillar.Name = "Pillar"

	flare.Parent = folder

	--[[
		The circle, on the ground. Its OUTER edge is the line: inLight measures
		where a survivor's root is, and a root over any part of the band is
		within Radius, so standing on the band is standing in the light. Built
		as the light tower's ring is (Towers): one cylinder adornment on an
		invisible holder, a band rather than a disc, laid flat, a hair off the
		floor, and hidden by whatever stands in front of it (AlwaysOnTop off),
		so it reads as paint on the ground rather than a ring on the screen.
		Centred on the pad itself, the very point inLight measures from.
	]]
	local circle = holder("Circle", Vector3.new(pad.X, floor.Y, pad.Z), folder)
	local band = Instance.new("CylinderHandleAdornment")
	band.Name = "Band"
	band.Adornee = circle
	band.Radius = CONFIG.Radius
	-- A band, not a disc. Guarded: on an engine without it the band is a disc, not a missing circle.
	pcall(function()
		band.InnerRadius = math.max(CONFIG.Radius - BAND_WIDTH, 0)
	end)
	band.Height = BAND_HEIGHT
	-- A handle cylinder's axis is its Z; a quarter turn about X lays it flat.
	band.CFrame = CFrame.new(0, BAND_LIFT, 0) * CFrame.Angles(math.rad(90), 0, 0)
	band.Color3 = FLARE_COLOR
	band.Transparency = BAND_TRANSPARENCY
	band.AlwaysOnTop = false
	band.ZIndex = 0
	--[[ Never culled for distance: the team reads it while running in from as
	     far as MaxDistance, and a band that popped in at the last stretch would
	     tell them nothing they could still act on. Guarded, like InnerRadius. ]]
	pcall(function()
		band.AdornCullingMode = Enum.AdornCullingMode.Never
	end)
	band.Parent = circle
end

--[[ A cone of white light onto the pad from above, as if from something
     hovering in the dark that nobody ever sees. ]]
local function dropSearchlight(pad: Vector3)
	local trove = state.effects
	local folder = Workspace:FindFirstChild("FL_Extraction")
	if not trove or not folder then
		return
	end
	local head = holder("Searchlight", pad + Vector3.new(0, SEARCHLIGHT_HEIGHT, 0), folder)
	-- Straight down, with an up vector that is not parallel to it.
	head.CFrame = CFrame.lookAt(head.Position, pad, Vector3.zAxis)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Color = SEARCHLIGHT_COLOR
	-- Wide enough that the lit circle covers the extraction radius: a half
	-- angle of atan(14 / 36) is about 21 degrees.
	spot.Angle = SEARCHLIGHT_ANGLE
	spot.Range = 60
	spot.Brightness = 6
	spot.Shadows = false
	spot.Parent = head

	local from = Instance.new("Attachment")
	from.Parent = head
	--[[ Parented BEFORE the world position is set. An attachment with no parent
	     stores a world position as its local one, and the beam then ended the
	     pad's coordinates away in the head's rotated space, hundreds of studs
	     underground. ]]
	local to = Instance.new("Attachment")
	to.Parent = head
	--[[ The shaft ends SEARCHLIGHT_SHAFT_END over the pad (see there), as wide
	     there as the cone it draws is, and fades out on its way down to it. ]]
	to.WorldPosition = pad + Vector3.new(0, SEARCHLIGHT_SHAFT_END, 0)
	local spread = math.tan(math.rad(SEARCHLIGHT_ANGLE / 2))
	local shaft =
		beam(from, to, SEARCHLIGHT_COLOR, 3, 2 * (SEARCHLIGHT_HEIGHT - SEARCHLIGHT_SHAFT_END) * spread)
	shaft.Name = "Searchlight Shaft"
end

-- ════════════════════════════════════════════════════════════════════════════
--  The final wave's clock
-- ════════════════════════════════════════════════════════════════════════════

local function step()
	if not state.armed then
		return
	end
	local endsAt = if testRun then debugClock(testRun) else Attributes.get(Workspace, GA.RoundEndsAt, 0)
	if typeof(endsAt) ~= "number" or endsAt <= 0 then
		return
	end
	local remaining = endsAt - serverNow()
	-- A test run's zero is its own to call; the real one's is the round ending.
	if testRun and remaining <= 0 then
		finishDebug(testRun.pad)
		return
	end

	if not state.flared and remaining <= CONFIG.FlareAt then
		state.flared = true
		local pad = if testRun then testRun.pad else pickPad()
		if not pad then
			state.armed = false
			return
		end
		state.pad = pad
		state.happened = true
		lightFlare(pad)
		setWaypoint(pad)
		local audio = Registry.find("AudioService")
		if audio then
			audio:play("WeaponFire", Enums.Weapon.FlareGun, pad)
		end
		Support.play("Radio", pad)
		say(
			string.format(
				"We see your light. Get to the flare: %d seconds, then we're gone.",
				math.floor(math.max(remaining, 0))
			),
			4
		)
	end

	local pad = state.pad
	if not pad then
		return
	end

	-- Who is in the light, five times a second from the flare to the bell.
	local clock = os.clock()
	if clock >= state.lightAt then
		state.lightAt = clock + LIGHT_INTERVAL
		refreshLight(pad)
	end

	if not state.lured and remaining <= CONFIG.LureAt then
		state.lured = true
		local infected = Registry.find("InfectedService")
		if infected and typeof(infected.lure) == "function" then
			infected:lure(pad, CONFIG.LureRadius, CONFIG.LureAt)
		end
	end

	if not state.lit and remaining <= CONFIG.SearchlightAt then
		state.lit = true
		dropSearchlight(pad)
		Support.play("Siren", pad)
		say("Ten seconds! Get in the light!", 3)
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  API
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Who made it into the light. Called by RoundService inside endRound, on a
	Victory, before the result goes out; anything later is too late for the
	poster. Upright and downed both count: carrying a friend into the beam is
	the moment this exists for. Returns the extracted players' names, and
	whether an extraction happened at all this round.
]]
function ExtractionService:resolve(): ({ string }, boolean)
	local names: { string } = {}
	local pad = state.pad
	-- A Studio test run extracts nobody, whoever asks while one is on.
	if testRun or not state.armed or not pad then
		return names, false
	end
	local survivors = Registry.find("SurvivorService")
	if survivors and typeof(survivors.getAliveSurvivors) == "function" then
		for _, player in survivors:getAliveSurvivors() do
			if inLight(player, pad) then
				state.extracted[player] = true
				table.insert(names, player.Name)
			end
		end
	end
	return names, state.happened
end

function ExtractionService:wasExtracted(player: Player): boolean
	return testRun == nil and state.extracted[player] == true
end

--[[
	Runs Last Light now, on its own clock, for a tester in Studio: the flare,
	the EVAC arrow, InLight, the lure at 15 s and the searchlight at 10 s, all
	from the real step(). At its zero it prints who WOULD have been EXTRACTED
	and who HELD THE LINE, then puts everything back. Nothing is recorded: no
	extraction, no XP, nothing in the round's results, and the round clock
	does not move, so the final wave still gets its own Last Light. A run the
	final wave would start inside is refused up front; one that wave starts on
	anyway (a hitch, a frame) is ended there, first, lure and all. Returns
	whether it started, and what to tell the tester either way. TestSwitches
	is the only caller (FL_DebugTest).

	The pad is the real pick, so the tester sees the choice a final wave from
	here would make. With no pad a fair run away, a real final wave would put
	up no flare at all; the test says so and uses the nearest pad instead.
]]
function ExtractionService:debugRun(): (boolean, string)
	if not RunService:IsStudio() then
		return false, "a test run of Last Light is Studio only"
	end
	if testRun then
		local left = math.max(testRun.endsAt - serverNow(), 0)
		return false, string.format("a test run is already on; it ends in %d s", math.ceil(left))
	end
	if not CONFIG.Enabled then
		return false, "GameModeConfig.Extraction.Enabled is off, so Last Light never runs"
	end
	local round = Registry.find("RoundService")
	local survivors = Registry.find("SurvivorService")
	if
		not round
		or not survivors
		or typeof(survivors.getAliveSurvivors) ~= "function"
		or Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress
		or #survivors:getAliveSurvivors() == 0
	then
		return false, "no round is in progress with a survivor up; start one and wait for wave 1"
	end
	local current = if typeof(round.getMode) == "function" then round:getMode() else ""
	if current == GameModeConfig.Modes.Versus or current == GameModeConfig.Modes.Campaign then
		return false, string.format("this is a %s round, and Last Light never runs in %s", current, current)
	end
	local wave = if typeof(round.getWaveIndex) == "function" then round:getWaveIndex() else 0
	if state.armed or wave >= GameModeConfig.getWaveCount() then
		return false,
			string.format(
				"this is the final wave, whose own Last Light owns the flare (%d s before the end)",
				CONFIG.FlareAt
			)
	end
	--[[ Nor one the final wave would cut short. Its start ends a run still
	     going, and a run cut short after its lure used to leave the horde
	     walking to the pad into the real final wave. Asked of RoundService's
	     own clock: the schedule offset of the last wave, less the round's
	     elapsed time, which a pause and the ready gate hold still together,
	     exactly as RoundService compares them to start that wave. ]]
	if typeof(round.getElapsed) == "function" then
		local untilFinal = GameModeConfig.getWaveStartTime(GameModeConfig.getWaveCount()) - round:getElapsed()
		if untilFinal <= CONFIG.FlareAt then
			return false,
				string.format(
					"the final wave starts in %d s, before a test run would end; wait for it",
					math.max(math.ceil(untilFinal), 0)
				)
		end
	end
	local pads = Support.dropPoints()
	if #pads == 0 then
		return false,
			"this map has no Events/SupplyDrops pads, so there is nowhere to put the flare "
				.. "(a real final wave here has no Last Light either)"
	end
	local centre = Support.teamCentre()
	if not centre then
		return false, "no survivor has a character to measure the run from; set it again in a moment"
	end

	--[[ pickPad warns once a server, and says there is no extraction this
	     round, when no pad is a fair run. Neither is true of a test, and the
	     warning is the real final wave's to give, so it is held for this one
	     call and the test says it in its own words below. ]]
	local bandWarned = warned.band
	warned.band = true
	local pad = pickPad()
	warned.band = bandWarned

	local where
	if pad then
		local distance = (pad - centre).Magnitude
		local inBand = distance >= CONFIG.MinDistance and distance <= CONFIG.MaxDistance
		where = string.format(
			"%d studs from the team%s",
			math.floor(distance),
			if inBand
				then string.format(" (in the %d-%d band)", CONFIG.MinDistance, CONFIG.MaxDistance)
				else string.format(
					" (no pad is in the %d-%d band; this one misses it by least, as the real pick allows)",
					CONFIG.MinDistance,
					CONFIG.MaxDistance
				)
		)
	else
		local nearest, best = pads[1].Position, math.huge
		for _, part in pads do
			local distance = (part.Position - centre).Magnitude
			if distance < best then
				nearest, best = part.Position, distance
			end
		end
		pad = nearest
		where = string.format(
			"%d studs from the team: no pad is a fair run (%d-%d studs), so a real final wave from here "
				.. "would put up no flare; this test uses the nearest pad instead",
			math.floor(best),
			CONFIG.MinDistance,
			CONFIG.MaxDistance
		)
	end

	--[[ From nothing, as the final wave's starts. Wave 1's reset() has already
	     run; it runs again so a run can never inherit a flare that is "already
	     up" and skip straight to the searchlight. step() does the rest, from
	     the flare on its next frame. ]]
	reset()
	local now = serverNow()
	testRun = {
		endsAt = now + CONFIG.FlareAt,
		steppedAt = now,
		pad = pad,
		arrow = Workspace:GetAttribute(GA.WaypointPosition),
		arrowLabel = Workspace:GetAttribute(GA.WaypointLabel),
	}
	state.armed = true
	return true,
		string.format(
			"flare at (%d, %d, %d), %s; ends in %d s",
			math.round(pad.X),
			math.round(pad.Y),
			math.round(pad.Z),
			where,
			CONFIG.FlareAt
		)
end

function ExtractionService:init()
	reset()
end

function ExtractionService:start()
	local round = Registry.find("RoundService")
	if not round then
		warnOnce("noround", "RoundService is not registered; no extraction")
		return
	end

	if round.waveChanged then
		serviceTrove:add(round.waveChanged:connect(function(index: number)
			if index == 1 then
				reset()
			end
			if not CONFIG.Enabled or index ~= GameModeConfig.getWaveCount() then
				return
			end
			--[[ A Studio test run still going ends here, first, and puts back
			     what it borrowed: the final wave's Last Light is the round's
			     own and starts from nothing. ]]
			endDebug(true, "the final wave has started, and its own Last Light owns the flare")
			--[[ Off in Versus, and off in Campaign, whose finale's last wave
			     publishes this same index as its stage but ends in the
			     helicopter rather than on the clock. ]]
			local current = if typeof(round.getMode) == "function" then round:getMode() else ""
			if current == GameModeConfig.Modes.Versus or current == GameModeConfig.Modes.Campaign then
				return
			end
			state.armed = true
		end))
	end

	--[[ The round is over either way. The light and the arrow come down, and so
	     does everybody's InLight — resolve() has already asked its question by
	     the time this runs (endRound calls it before firing roundEnded). Who
	     got out is kept until the next round starts, because the payout reads
	     it after this handler has run. ]]
	if round.roundEnded then
		serviceTrove:add(round.roundEnded:connect(function()
			-- A test run cut short by a wipe: everything back, the arrow only down.
			endDebug(false, "the round ended")
			state.armed = false
			clearEffects()
			clearLight()
			if state.flared then
				setWaypoint(nil)
			end
		end))
	end

	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		serviceTrove:add(maps.mapChanged:connect(reset))
	end

	--[[ And whenever the server goes back to the lobby. A server that emptied
	     during the final forty seconds returns there without a roundEnded, and
	     the flare's pillar stood in the lobby and through the next prep. The
	     payout has long since read who got out by the time this fires. ]]
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if Workspace:GetAttribute(GA.RoundState) == Enums.RoundState.Lobby then
			reset()
		end
	end)

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		state.extracted[player] = nil
		lit[player] = nil
		seen[player] = nil
	end)

	serviceTrove:connect(RunService.Heartbeat, step)
end

function ExtractionService:destroy()
	serviceTrove:destroy()
	reset()
end

Registry.register("ExtractionService", ExtractionService)

return ExtractionService
