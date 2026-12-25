--!nonstrict
--[[
	Room — the house THE LAST QUIET NIGHT happens in, and everything in it and before it that
	moves or lights by itself. Built by RoomShell, RoomFurniture, RoomThings and Street;
	`step` is what happens to it.

	── ONE CLOCK ───────────────────────────────────────────────────────────────
	Every thing that moves is worked out from the film's time and nothing else: a screen that
	comes in late, or stood still for a second, finds the room as it is at that second and not
	as it would be if it had seen the way there. Nothing is remembered but what was last
	written, so that what has not changed is not written again.

	── THE LIGHTS ──────────────────────────────────────────────────────────────
	Nine, of which eight are on at the most, and two that throw shadows:
	    the bulb        over the table; with shadows. It and the three below sag with the power (Brownout)
	    the TV          as bright and in the color its picture says (`tv`)
	    the lamp        by the armchair. It goes out with the crash and stays out
	    the kitchen     goes out with the second blow on the door. Not counted while one looks out of the
	                    window, which it does not reach: the fire has its place then
	    the porch       goes out with the brownout
	    Wally           never
	    the street lamp with shadows, except while the road's light has them
	    the wash        what the siren and the crash leave on the walls beside the window's own shape: weak, in the
	                    room and without shadows. Only while there is a siren, and by then the porch is out.
	                    Again at the slam, for the face. In between, while one looks out at it, it is at the
	                    fire itself, for the pole, the car and the house behind them
	    the road        one light for whatever is out there: the siren, the crash, the fire. Behind
	                    the Backrooms' door it is what falls out of the hallway, which has two or three
	                    of its own by then
	So the house goes dark one light after another, and by the end he is the only one.
	What only has to look lit (a window across the road, a lamp's shade) is Neon and costs none.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	`options.reduced`: what flickers sinks and comes back instead, the siren changes from one
	color to the other slowly, and the crash is a glow and not a flash.
	With or without it nothing here goes on and off more than three times a second.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)
local SoftShaft = require(Shared.Util.SoftShaft)

local RoomFurniture = require(script.Parent.RoomFurniture)
local RoomHallway = require(script.Parent.RoomHallway)
local RoomKit = require(script.Parent.RoomKit)
local RoomShell = require(script.Parent.RoomShell)
local RoomThings = require(script.Parent.RoomThings)
local Street = require(script.Parent.Street)

local WHERE = IntroConfig.Room
local EVENTS = IntroConfig.Events
local C, A, V = CFrame.new, CFrame.Angles, Vector3.new
local rgb = Color3.fromRGB

local DARK = Color3.new()

-- The bulb, from full to a wire that is only just red.
local BULB_FULL = rgb(255, 200, 134)
local BULB_LOW = rgb(255, 128, 44)
local BULB_LAST = rgb(214, 44, 16)
local WIRE_FULL = rgb(255, 244, 214)

local SIREN_RED = rgb(255, 34, 26)
local SIREN_BLUE = rgb(40, 84, 255)
local FIRE = rgb(255, 126, 44)
local PALLOR = rgb(206, 220, 232)

--[[ How strong each lamp is and how far it reaches. Measured where this is played, out of real pictures of the film: a
     lamp of 1 makes what is white 1.75 times as bright as white can be, and keeps nearly all of that until four
     fifths of its Range, from where it falls to nothing. None throws a shadow there, whatever its Shadows say, so each
     shines through walls and through people. So what is white stays under 1 where several of them meet, and what hangs
     outside does not reach the house while one is in it. Where lamps do throw shadows it is the same film with
     more dark in it. ]]
local BULB, BULB_FAR = 0.52, 22
local LAMP, LAMP_FAR = 0.34, 9
local KITCHEN, KITCHEN_FAR = 0.36, 13
local PORCH, PORCH_FAR = 0.5, 9
local WALLY, WALLY_FAR = 0.2, 6
local ALONE, ALONE_FAR = 0.2, 5 -- as much more, once he is the only light there is
local TV, TV_FAR = 0.36, 26
local TV_ONLY = 0.42 -- as much more, once it is what everybody is seen by
local STREET, STREET_FAR = 0.33, 46 -- on the front of the house, for the first shot
local ROAD, ROAD_FAR = 0.5, 21 -- and on the road, from then on: it is 23 from the window
local SIREN, SIREN_WASH = 0.62, 0.16
local FLASH, BURNS = 1.5, 0.34 -- the crash, and the fire after it, in the room
local THERE = 0.5 -- the fire where it burns
local FACE = 0.6
local BEHIND = 0.5 -- the fire behind whoever is in the door
local HALL, HALL_FALLS = 0.34, 0.5 -- the hallway's lamps, and what falls out of it

-- After this the camera is in the house, and never sees the front of it again.
local INSIDE = IntroConfig.Shots[1].to
-- From here to the slam one looks at the street, and not at what comes in from it.
local LOOKING = 39.4
for _, shot in IntroConfig.Shots do
	if shot.name == "Window" then
		LOOKING = shot.from
	end
end
-- When the TV's clock says ten, the one on the wall does.
local TEN = 12.9
-- Where the wash hangs, in the room.
local WASH_AT = WHERE.Window + V(2.6, 2.6, 0)

local Room = {}
Room.__index = Room

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function light(
	class: string,
	name: string,
	on: BasePart,
	color: Color3,
	brightness: number,
	range: number,
	shadows: boolean?
)
	local made: any = Instance.new(class)
	made.Name = name
	made.Color = color
	made.Brightness = brightness
	made.Range = range
	made.Shadows = shadows == true
	made.Parent = on
	return made
end

--[[ Something that moves as one: where each of its parts is from its hinge is written down once, and each is put
     there anew every time. PivotTo moves a thing on from where it is, and a little is lost each time. ]]
local function hang(one)
	one.hung = {}
	for _, part in one.model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(one.hung, { part = part, from = one.at:ToObjectSpace(part.CFrame) })
		end
	end
end

local function swing(one, by: CFrame)
	if one.now == by then
		return
	end
	one.now = by
	local at = one.at * by
	for _, row in one.hung do
		row.part.CFrame = at * row.from
	end
end

function Room.build(options, breathe: () -> ())
	local model = Instance.new("Model")
	model.Name = "FL_IntroRoom"
	-- `pieces`: what of the household is there as a mesh (RoomKit). None is a house of blocks.
	local kit = RoomKit.new(model, WHERE.At, breathe, options.pieces)
	local out: any = {}
	RoomShell.build(kit, options, WHERE, out)
	RoomFurniture.build(kit, options, WHERE, out)
	RoomThings.build(kit, options, WHERE, out)
	Street.build(kit, options, WHERE, out)
	if options.wayOut then
		RoomHallway.build(kit, WHERE.Door, WHERE.Couch, options.phone, out)
		out.hallway.Parent = nil
	end

	local self = setmetatable({}, Room)
	self.model = model
	self.at = WHERE.At
	self.seats = out.seats
	self.glass = out.glass
	self.out = out
	self.reduced = options.reduced == true
	self.wayOut = options.wayOut == true
	self.things = kit.count.things -- the household by name, each a Model
	self.furnished = next(kit.count.pieces) ~= nil

	local function facing(from: Vector3, toward: Vector3): CFrame
		return WHERE.At * CFrame.lookAt(from, from + toward)
	end
	local under = WHERE.Street
	self.marks = {
		Under = facing(V(under.X, -0.6, under.Z), V(1, 0, 0)),
		Lawn = facing(V(-23.6, -0.5, -2.2), V(1, 0, -0.06)),
		Glass = facing(V(-15.2, -0.06, -3.35), V(1, 0, 0.02)),
		Behind = facing(V(WHERE.Door.X, 0, WHERE.Door.Z - 2), V(0, 0, 1)),
		Remote = out.remoteAt,
		Torch = out.torchAt,
	}

	-- What turns, turns round its own hinge.
	for _, one in { out.door, out.sash, out.patrol, out.patrolLights } do
		hang(one)
	end
	if out.wreck then
		hang(out.wreck)
	end
	-- (What is on the glass has no model of its own.)
	local glass = { at = WHERE.At, hung = {} }
	for _, list in { out.pane, out.cracks } do
		for _, part in list do
			table.insert(glass.hung, { part = part, from = glass.at:ToObjectSpace(part.CFrame) })
		end
	end
	out.pane = glass
	for _, one in out.curtains do
		hang(one)
	end

	local phone = options.phone
	local lights: any = {}
	lights.bulb = light("PointLight", "Bulb Light", out.globe, BULB_FULL, BULB, BULB_FAR, true)
	lights.tv = light("SurfaceLight", "TV Light", out.glass, Color3.new(1, 1, 1), 0, TV_FAR)
	lights.tv.Face = Enum.NormalId.Front
	lights.tv.Angle = 118
	if not phone then
		lights.lamp = light("PointLight", "Lamp Light", out.lampAt, rgb(255, 176, 98), LAMP, LAMP_FAR)
		lights.porch =
			light("PointLight", "Porch Light", out.porchLight, rgb(255, 190, 110), PORCH, PORCH_FAR)
	end
	lights.kitchen =
		light("PointLight", "Kitchen Light", out.kitchen, rgb(255, 196, 120), KITCHEN, KITCHEN_FAR)
	lights.wally = light("PointLight", "Wally's Light", out.wallyAt, rgb(255, 196, 120), WALLY, WALLY_FAR)
	lights.street =
		light("SpotLight", "Street Light", out.lampGlass, rgb(255, 204, 138), STREET, STREET_FAR, true)
	lights.street.Face = Enum.NormalId.Bottom
	lights.street.Angle = 146
	-- The road's light hangs on a part of its own, which goes where the light has to come from.
	self.roadLamp = kit:box(
		"Road Light",
		V(0.2, 0.2, 0.2),
		C(-34, 5, 20),
		DARK,
		Enum.Material.SmoothPlastic,
		{ clear = 1, shadow = false }
	)
	self.washAt = kit:box(
		"Siren Wash",
		V(0.2, 0.2, 0.2),
		C(WASH_AT),
		DARK,
		Enum.Material.SmoothPlastic,
		{ clear = 1, shadow = false }
	)
	lights.road = light("SpotLight", "Road Light", self.roadLamp, SIREN_RED, 0, 60)
	lights.road.Face = Enum.NormalId.Front
	lights.road.Angle = 74
	lights.wash = light("PointLight", "Siren Wash", self.washAt, SIREN_RED, 0, 26)
	self.lights = lights
	self:step(0, 0, nil)
	return self
end

-- ── how much of each is on ──────────────────────────────────────────────────

-- 1, and 0 while `t` is inside one of `gaps` ({ from, to }). Reduced: it sinks and comes back.
local function gapped(t: number, from: number, to: number, reduced: boolean): number
	if not reduced then
		return if t >= from and t < to then 0 else 1
	end
	local ends = math.max(to, from + 0.8)
	return 1 - 0.55 * smooth((t - from) / 0.35) * (1 - smooth((t - ends + 0.35) / 0.35))
end

local function flickers(t: number, reduced: boolean): number
	local level = 1
	for _, row in EVENTS.Flickers do
		level = math.min(level, gapped(t, row[1], row[1] + row[2], reduced))
	end
	return level
end

-- How far the bulb is on its way out: 0 before, 1 after.
local function dying(t: number): number
	return math.clamp((t - EVENTS.BulbDies[1]) / (EVENTS.BulbDies[2] - EVENTS.BulbDies[1]), 0, 1)
end

--[[ What the power gives every lamp in the house, 0 to 1: all of it, and from the brownout on so much of it. It goes
     down in two steps and comes back in one. ]]
local function power(t: number, reduced: boolean): number
	local low = EVENTS.Brownout
	local down = t - low.from
	if down <= 0 then
		return 1
	end
	local back = smooth((t - low.to) / (if reduced then 0.5 else 0.16))
	local sunk = if reduced
		then smooth(down / 1.2)
		else 0.55 * smooth(down / 0.09) + 0.45 * smooth((down - 0.42) / 0.12)
	return 1 - (1 - low.level) * sunk * (1 - back)
end

-- Goes out at `at`, for good, in a tenth of a second or gently.
local function until_(t: number, at: number, reduced: boolean): number
	return 1 - math.clamp((t - at) / (if reduced then 0.7 else 0.09), 0, 1)
end

-- ── writing only what has changed ───────────────────────────────────────────

local function put(part: Instance, property: string, value: any)
	local target = part :: any
	if target[property] ~= value then
		target[property] = value
	end
end

local function shine(one, brightness: number)
	if not one then
		return
	end
	local on = brightness > 0.004
	put(one, "Enabled", on)
	if on then
		one.Brightness = brightness
	end
end

-- ── one moment ──────────────────────────────────────────────────────────────

local function stepBulb(self, t: number)
	local out = self.out
	local gone = dying(t)
	local live = flickers(t, self.reduced)
	-- It gives less and less, and it gives in twice on the way.
	local left = (1 - gone) ^ 1.7
	if not self.reduced and gone > 0 then
		left *= gapped(gone, 0.16, 0.2, false) * 0.65 + 0.35
		left *= gapped(gone, 0.42, 0.45, false) * 0.5 + 0.5
	end
	local given = power(t, self.reduced)
	local color = if gone < 0.45
		then BULB_FULL:Lerp(BULB_LOW, math.max(gone / 0.45, 0.8 * (1 - given)))
		else BULB_LOW:Lerp(BULB_LAST, (gone - 0.45) / 0.55)
	local level = live * left * given
	shine(self.lights.bulb, BULB * level)
	self.lights.bulb.Color = color
	put(out.globe, "Color", DARK:Lerp(color, 0.25 + 0.75 * level))
	put(out.globe, "Transparency", 0.5 + 0.32 * (1 - level))
	for _, glow in out.glows do
		put(glow.part, "Color", color:Lerp(Color3.new(1, 1, 1), 0.35 * level))
		put(glow.part, "Transparency", 1 - (1 - glow.clear) * level)
	end
	-- The wire is the last of it: white, orange, red, and then only a wire.
	local wire = live * (1 - smooth((gone - 0.8) / 0.2))
	local hot = if gone < 0.3 then WIRE_FULL:Lerp(BULB_LOW, gone / 0.3) else color
	for _, part in out.wire do
		put(part, "Color", rgb(30, 24, 22):Lerp(hot, wire))
	end
end

local function stepLamps(self, t: number, tv)
	local out, lights, reduced = self.out, self.lights, self.reduced
	-- The third flicker is the one the lamp does not come back from.
	local lamp = math.min(
		flickers(math.min(t, EVENTS.Flickers[3][1]), reduced),
		until_(t, EVENTS.Flickers[3][1], reduced)
	)
	local given = power(t, reduced)
	lamp *= given
	shine(lights.lamp, LAMP * lamp)
	for _, ring in out.shade do
		put(ring, "Color", rgb(58, 46, 34):Lerp(rgb(255, 196, 118), lamp))
	end
	local kitchen = until_(t, EVENTS.Pounds[2], reduced) * given
	-- (It does not reach the window. While one looks out of that, the fire has its place among the lights.)
	local unseen = t >= LOOKING and t < EVENTS.Slam
	shine(lights.kitchen, if unseen then 0 else KITCHEN * kitchen)
	put(out.kitchen, "Color", rgb(60, 54, 44):Lerp(rgb(255, 206, 134), kitchen))
	-- The lantern over the door is the one that does not come back with the rest. It hangs on the other side of the TV's
	-- wall, which would not stop it.
	local porch = until_(t, EVENTS.Brownout.from, reduced)
	shine(lights.porch, if t < INSIDE then PORCH * porch else 0)
	put(out.porchLight, "Color", rgb(40, 38, 36):Lerp(rgb(255, 206, 130), porch))
	local fed = until_(t, EVENTS.BulbDies[2], reduced)
	put(
		out.standby,
		"Color",
		rgb(40, 10, 10):Lerp(rgb(214, 40, 32), if tv and tv.brightness > 0.05 then 0 else fed)
	)
	put(out.console, "Color", rgb(12, 16, 22):Lerp(rgb(70, 170, 255), fed))
	put(
		out.router,
		"Color",
		rgb(10, 24, 12):Lerp(rgb(96, 240, 120), if t * 2.3 % 1 < 0.3 and not reduced then fed * 0.4 else fed)
	)
	-- Wally, who stays on: a night-light looks brighter the darker it is round him.
	local alone = math.max(0.5 * (1 - given), smooth((t - EVENTS.BulbDies[1]) / 2))
	shine(lights.wally, (WALLY + ALONE * alone) * (1 + 0.05 * math.sin(t * 1.7)))
	lights.wally.Range = WALLY_FAR + ALONE_FAR * alone

	local shown = if tv then math.clamp(tv.brightness, 0, 1) else 0
	if shown > 0 then
		lights.tv.Color = tv.color
	end
	-- A picture is never quite still.
	local restless = if reduced then 1 else 1 + 0.12 * math.noise(t * 6, 3.3) + 0.08 * math.noise(t * 17, 8.1)
	-- With the lamps down it is what everybody is seen by.
	shine(lights.tv, (TV + TV_ONLY * (1 - given)) * shown * restless)
end

local function stepRoad(self, t: number)
	local out, lights, reduced = self.out, self.lights, self.reduced
	local near, crash, dies = EVENTS.SirenNear, EVENTS.Crash, EVENTS.SirenDies
	-- The one that comes until the crash, and from then on what is left of it (where both are meshes).
	local where, whole, wreck = Street.carsAt(t, near, crash, out.wreck ~= nil)
	swing(out.patrol, whole)
	swing(out.patrolLights, where)
	if out.wreck then
		swing(out.wreck, wreck)
	end

	-- One color swells as the other sinks, once a second each.
	local beat = math.sin(t * math.pi * 2 / (if reduced then 3 else 1))
	local red, blue = math.max(beat, 0), math.max(-beat, 0)
	local going = if t < near or t >= dies then 0 elseif t < crash then 1 else (dies - t) / (dies - crash)
	put(out.bar.red, "Color", rgb(50, 12, 12):Lerp(SIREN_RED, red * going))
	put(out.bar.blue, "Color", rgb(12, 16, 50):Lerp(SIREN_BLUE, blue * going))
	local driving = t >= near and t < crash
	for index, beam in out.beams do
		put(
			beam,
			"Color",
			if driving or (index == 1 and t >= crash and t < dies)
				then rgb(255, 240, 210)
				else rgb(52, 50, 48)
		)
	end

	local burning = t >= crash
	for _, emitter in out.fire do
		put(emitter, "Enabled", burning)
	end
	-- The heart of it, which is never as large twice.
	local lick = if reduced then 0.75 else 0.75 + 0.4 * math.noise(t * 7, 9.1) + 0.2 * math.noise(t * 19, 2.6)
	put(out.embers, "Transparency", if burning then math.clamp(0.72 - 0.5 * lick, 0.15, 0.7) else 1)
	local road = lights.road
	local source: Vector3
	local hung = WASH_AT
	local dark = smooth((t - EVENTS.BulbDies[1]) / 2)
	if burning then
		source = where * Street.HOOD
		road.Color = FIRE
		local flame = 1 + 0.2 * math.noise(t * 5, 1.7) + 0.12 * math.noise(t * 13, 5.2)
		local flash = if reduced
			then 0.3 * FLASH * math.exp(-(t - crash) * 1.4)
			else FLASH * math.exp(-(t - crash) * 3.2)
		shine(road, BURNS * (1 - 0.76 * dark) * (if reduced then 1 else flame) + flash)
		-- And at the slam it is what the room has left to show of whoever is at the glass.
		local face = smooth((t - EVENTS.Slam + 0.02) / 0.06) * (1 - smooth((t - EVENTS.Slam - 1.4) / 0.5))
		lights.wash.Color = if face > 0 then PALLOR else FIRE
		put(lights.wash, "Range", if face > 0 then 10 else 26)
		local there = face <= 0 and t >= LOOKING and t < EVENTS.Slam
		hung = if there then where * Street.BESIDE else WASH_AT
		shine(
			lights.wash,
			if face > 0
				then FACE * face
				elseif there then THERE * (if reduced then 1 else flame)
				else 0.2 * flash
		)
	else
		source = where.Position + V(0, 5.4, 0)
		road.Color = if beat >= 0 then SIREN_RED else SIREN_BLUE
		local far = (V(source.X, 0, source.Z) - WHERE.Window).Magnitude
		local close = math.clamp(1.2 - far / 150, 0, 1)
		shine(road, going * (red + blue) * SIREN * close)
		lights.wash.Color = road.Color
		shine(lights.wash, going * (red + blue) * SIREN_WASH * close)
	end
	put(self.washAt, "CFrame", self.at * C(hung))
	-- No light reaches over 60 studs, so it is brought along its own line to just outside the window. There it stands
	-- low, and what comes in goes up over the walls and the ceiling, above everybody's heads.
	local window = WHERE.Window
	local line = V(source.X - window.X, 0, source.Z - window.Z)
	local at = V(window.X, 2.6, window.Z) + line.Unit * math.min(line.Magnitude, 15)
	local toward = window + V(0, 0.6, 0)
	if t >= EVENTS.Burst and not self.wayOut then
		-- The door is down: now it stands behind whoever is in it.
		at, toward = WHERE.Door + V(-2.4, 7.4, -6), WHERE.Door + V(0.4, 0, 5)
		road.Color = FIRE
		road.Brightness = BEHIND
	end
	put(self.roadLamp, "CFrame", self.at * CFrame.lookAt(at, toward))
	-- Two throw shadows at once and no more.
	local taken = t >= near
	put(road, "Shadows", taken)

	local lamp = until_(t, EVENTS.HousesDark[#EVENTS.HousesDark], reduced)
	for _, row in EVENTS.LampOut do
		lamp = math.min(lamp, gapped(t, row[1], row[2], reduced))
	end
	shine(lights.street, (if t < INSIDE then STREET else ROAD) * lamp)
	put(lights.street, "Range", if t < INSIDE then STREET_FAR else ROAD_FAR)
	put(lights.street, "Shadows", not taken)
	put(out.lampGlass, "Color", rgb(44, 40, 34):Lerp(rgb(255, 214, 150), lamp))
	-- (The last of them is the one the others go with: Street.)
	local cone = out.cones[#out.cones]
	put(cone, "Enabled", lamp > 0.05)
	SoftShaft.follow(cone, out.cones)
	put(out.smear, "Transparency", 1 - 0.05 * lamp)

	-- The first of the houses is on the pole the car took down. The others go when the street does.
	for index, house in out.houses do
		local on = until_(t, if index == 1 then crash + 0.2 else EVENTS.HousesDark[index - 1], reduced)
		for _, window_ in house.lit do
			local color = window_.color
			if window_.tv then
				color = color:Lerp(
					rgb(190, 206, 236),
					math.clamp(0.4 + math.noise(t * 2.4, index * 7) * 0.9, 0, 1)
				)
			end
			put(window_.pane, "Color", rgb(12, 15, 22):Lerp(color, on))
		end
		put(house.glow, "Transparency", 1 - 0.025 * on)
	end
end

-- How far the glass gives, in studs, under each blow on it: it rings, and is still again.
local RINGS = { { at = EVENTS.Slam, by = 0.05 } }
for _, bang in EVENTS.Bangs do
	table.insert(RINGS, { at = bang.at, by = 0.05 * bang.hard })
end
local function rung(t: number): number
	local by = 0
	for _, blow in RINGS do
		local since = t - blow.at
		if since >= 0 and since < 0.35 then
			by += blow.by * (1 - since / 0.35) ^ 2 * math.cos(since * 70)
		end
	end
	return by
end

local function stepWindow(self, t: number)
	local out = self.out
	for _, drop in out.drops do
		-- It sits, it runs, it sits again.
		local go = ((t + drop.ahead) / drop.seconds) % 1
		local steps = go * 3
		local whole = math.floor(steps)
		local along = (whole + smooth((steps - whole) * 1.5 - 0.5)) / 3
		drop.part.CFrame = drop.at * C(0, drop.from + (drop.to - drop.from) * along, 0)
	end
	local cracked = t >= EVENTS.Slam
	for index, line in out.cracks do
		-- From where the hand is, outward.
		put(line, "Transparency", if cracked and (t - EVENTS.Slam) > index * 0.004 then 0.2 else 1)
	end
	-- Into the room first, and the cracks with it.
	local gives = if self.reduced then 0 else rung(t)
	swing(out.pane, C(gives, 0, 0))
	-- Somebody has opened it, or something has.
	local open = t >= EVENTS.TorchOn - 0.4
	local wind = if self.reduced then 0 else 1
	local sway = math.sin(t * 1.9) * 0.07 * wind
	local sash = if open then 1.2 + sway else gives * 0.3
	swing(out.sash, A(0, sash, 0))
	for index, one in out.curtains do
		-- The one that hangs, or the one that flies.
		for _, each in one.still do
			put(each.part, "Transparency", if open then 1 else 0)
		end
		for _, each in one.hung do
			put(each.part, "Transparency", if open then 0 else 1)
		end
		if open then
			local gust = 0.1 * math.sin(t * 2.3 - index * 0.8) + 0.05 * math.sin(t * 4.1 + index)
			swing(one, A(0, 0, gust * wind))
		end
	end
	for index, fold in out.folds do
		local blown = if open
			then (0.4 + (0.17 * math.sin(t * 2.3 - index * 0.55) + 0.08 * math.sin(t * 4.1 + index)) * wind)
				* (0.45 + 0.55 * fold.near)
			else 0.008 * math.sin(t * 0.9 + index * 0.6) * wind
		fold.part.CFrame = fold.top
			* A(-blown, 0, if open then 0.05 * wind * math.sin(t * 1.7 + index * 0.4) else 0)
			* C(0, -fold.long / 2, 0)
			* A(0, 0, math.pi / 2)
	end
end

local function stepDoor(self, t: number)
	local out = self.out
	local turn, jump = 0, 0
	for _, at in EVENTS.Pounds do
		local since = t - at
		if since >= 0 and since < 0.5 then
			local left = (1 - since / 0.5) ^ 2
			turn += 0.05 * left * math.abs(math.cos(since * 26))
			jump += 0.07 * left * math.cos(since * 38)
		end
	end
	local open = false
	if self.wayOut then
		-- Nobody pushes it. It starts so slowly that one is not sure.
		local from = EVENTS.TorchOn + 0.7
		if t >= from then
			open = true
			turn = 1.72 * smooth((t - from) / (EVENTS.Burst + 0.6 - from))
		end
	elseif t >= EVENTS.Burst then
		open = true
		local since = t - EVENTS.Burst
		turn = if since < 0.13
			then 1.95 * (since / 0.13)
			else 1.7 + 0.25 * math.exp(-(since - 0.13) * 5) * math.cos((since - 0.13) * 13)
	end
	local at = C(0, 0, jump) * A(0, turn, 0)
	if out.door.now ~= at then
		swing(out.door, at)
		for index, link in out.chain do
			if open then
				-- It hangs from the frame.
				local last = out.chain[#out.chain]
				link.part.CFrame = C(last.at.Position)
					* self.at.Rotation
					* C(0, -0.1 - (#out.chain - index) * 0.16, 0.06)
					* A(0, index % 2 * math.pi / 2, math.pi / 2)
			else
				link.part.CFrame = link.at
					+ (
						self.at:VectorToWorldSpace(
							V(
								0,
								math.abs(jump) * 1.6 * math.sin(link.along * math.pi),
								(jump + turn * 1.4) * (1 - link.along)
							)
						)
					)
			end
		end
	end
	if self.wayOut then
		local there = t >= EVENTS.BulbDies[2]
		local parent = if there then self.model else nil
		put(out.hallway, "Parent", parent)
		put(out.porch, "Parent", if there then nil else self.model)
		if out.house then
			-- The wall round the door, which the mesh of the house has and not the porch.
			put(out.house, "Parent", if there then nil else self.model)
		end
		-- One of its lamps is about to go, and will be for ever.
		local bad = if self.reduced then 0.8 else 0.7 + 0.3 * math.sign(math.noise(t * 2.2, 4.4) + 0.2)
		put(out.hallLamps[2], "Color", rgb(120, 112, 80):Lerp(rgb(255, 244, 196), bad))
		for _, glow in out.hallLights do
			shine(glow, if there and turn > 0.01 then HALL else 0)
		end
		if there then
			local road = self.lights.road
			road.Color = rgb(255, 232, 150)
			shine(road, HALL_FALLS * smooth(turn / 1.2))
			put(self.roadLamp, "CFrame", out.hallAt * CFrame.lookAt(V(0, 7.6, -9), V(0, 2.6, 4)))
		end
	end
end

local function stepClock(self, t: number)
	local hands = self.out.hands
	-- 9:58, 9:59 as the TV goes on, ten with the news. The seconds go by ticks.
	local minute, second
	if t < EVENTS.ClockMinute then
		minute, second = 58, 52 + math.floor(t)
	elseif t < TEN then
		minute, second = 59, math.floor(t - EVENTS.ClockMinute)
	else
		minute, second = 60, math.floor(t - TEN)
	end
	if self.second == second and self.minute == minute then
		return
	end
	self.second, self.minute = second, minute
	local at, whole = hands.at, math.pi * 2
	hands.second.CFrame = at * A(0, 0, -second / 60 * whole) * C(0, 0.22, 0.03)
	hands.minute.CFrame = at * A(0, 0, -(minute + second / 60) / 60 * whole) * C(0, 0.24, 0.015)
	hands.hour.CFrame = at * A(0, 0, -(9 + minute / 60) / 12 * whole) * C(0, 0.16, 0)
end

--[[ The house and the street at film time `t`. `tv` is what the TV gives: { brightness = 0..1, color }. ]]
function Room:step(t: number, _dt: number, tv)
	if self.done then
		return
	end
	if self.furnished then
		-- (With the household as meshes a phone gets by with few parts, and these are a tenth of them. The house itself
		-- stays where it is a mesh: it is one part, and the wall the front door is in.)
		put(self.out.houseFront, "Parent", if t < INSIDE then self.model else nil)
	end
	stepBulb(self, t)
	stepLamps(self, t, tv)
	stepRoad(self, t)
	stepWindow(self, t)
	stepDoor(self, t)
	stepClock(self, t)
end

function Room:destroy()
	if self.done then
		return
	end
	self.done = true
	-- These are out of the picture at times, and would be left over.
	if self.out.hallway then
		self.out.hallway:Destroy()
	end
	self.out.porch:Destroy()
	self.out.houseFront:Destroy()
	if self.out.house then
		self.out.house:Destroy()
	end
	self.model:Destroy()
end

return Room
