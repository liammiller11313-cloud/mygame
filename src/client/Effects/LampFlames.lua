--!strict
--[[
	LampFlames — every flame the Lamplighter has tossed, and the flare that stays burning.

	The server has one small part for each that nobody sees (Attributes.FlameTag): it flies, sticks to a wall or
	to a limb, and is gone when the fire is. This puts the fire on it. In the air it is a drop with its tail
	behind it; on a wall it stands up, off the wall; on somebody who runs it leans back in the wind of that,
	and follows them down when they fall. When it lands it flares, in its last second it dies down, and when the
	part goes it draws in, with a breath of smoke. A wall keeps a small burnt spot for a while.

	── ONE'S OWN ───────────────────────────────────────────────────────────────
	A flame the server throws comes back a moment after the trigger. One's own flies here at once, by the same
	arc, out of the lantern (`toss`), and the server's part is taken over for it when it has landed.

	── MANY AT ONCE ────────────────────────────────────────────────────────────
	Thirty can burn. The fire of all of them is seen, because it says where nobody should walk. Only the nearest
	few have a light, those that stand together share it, and none gets brighter for being right before the
	eye: so a doorway with ten in it is a warm doorway and not a white one. Embers are for the nearest too.
	What is further off than CLOSE and does not move is moved ten times a second.

	Everything is made as it is first needed and lent out again.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Device = require(Shared.Util.Device)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local Client = script.Parent.Parent
local UiMotion = require(Client.UI.UiMotion)
local LampFire = require(script.Parent.LampFire)
local SpecialCarriers = require(script.Parent.SpecialCarriers)
local SpecialSound = require(script.Parent.SpecialSound)

local LampFlames = {}

local FA = Attributes.Flame

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local AWAY = CFrame.new(0, -4000, 0)

-- How large the fire is: in the air, on a wall, on somebody. And a flare's.
local IN_AIR = Vector3.new(0.36, 0.8, 0.36)
local ON_WALL = Vector3.new(0.52, 1.2, 0.52)
local ON_BODY = Vector3.new(0.46, 1, 0.46)
local FLARE = Vector3.new(0.4, 0.6, 0.4)

-- What flares up as it lands, and how soon that is over; how long it takes to die, and to be gone after the part.
local LANDS, CALMS = 0.55, 4
local DIES, GOES = 1, 0.35
-- How soon one that began beside its way is on it, in seconds.
local JOINS = 0.18
-- Further off than this, in studs, it has no embers, and stands still between ten steps a second.
local CLOSE = 60
local LAZY = 1 / 10
-- What wind there is of running, as a share of its height for a stud a second, and the most of that.
local WIND, MOST_WIND = 0.045, 0.9

-- Its light: the lamp's and the flare's. How soon it is there, and gone. How often it is looked who has one.
local LIGHT, REACH = 1.5, 15
local FLARE_LIGHT, FLARE_REACH = 2.4, 22
local LIGHTS_UP, LIGHTS_DOWN = 9, 5
local CHOOSES = 0.2
-- Those within this many studs share a light, and nearer to the eye than this it gets no brighter.
local TOGETHER, SPARED = 9, 7

-- The burnt spots: how many, how wide, how long they stay, and how long of that they fade.
local SCORCHES, SCORCH_WIDE = 24, 1.05
--[[ Each is soot in three thin rounds, one on the other: how wide, how high and how far up the wall, as shares,
     and how clear. A single round with one dark edge looked like a hole. A weak device leaves out the middle one. ]]
local SOOT = {
	{ wide = 1, high = 1.3, up = 0.58, clear = 0.82 },
	{ wide = 0.7, high = 0.98, up = 0.46, clear = 0.74 },
	{ wide = 0.4, high = 0.54, up = 0.34, clear = 0.62 },
}
-- How soon after it landed there is one: its place comes over later than the word that it has landed.
local SCORCHED = 0.35
local SCORCH_STAYS, SCORCH_FADES = 14, 6

-- One's own that the server never sent back is over after this.
local FORGOTTEN = 0.9

type Kind = "lamp" | "flare"

type Flame = {
	fire: LampFire.Fire,
	embers: ParticleEmitter,
	smoke: ParticleEmitter,
	-- What it is on: the server's part, once there is one.
	part: BasePart?,
	heard: { RBXScriptConnection },
	kind: Kind,
	size: Vector3,
	on: string?,
	-- One's own, that flies here.
	own: boolean,
	way: Vector3,
	landed: boolean,
	-- Where it is, how fast that goes, the way out of what it is on.
	at: Vector3,
	speed: Vector3,
	out: Vector3,
	beside: Vector3,
	joined: number,
	born: number,
	flare: number,
	level: number,
	-- When it leaves its burnt spot, or 0.
	burns: number,
	-- When the part went, or 0.
	over: number,
	away: number,
	steppedAt: number,
	lit: boolean,
}

-- `soot` is its row in SOOT.
type Round = { part: Part, soot: number }
type Lamp = { part: Part, light: PointLight, flame: Flame?, bright: number }
type Scorch = { rounds: { Round }, at: Vector3, host: BasePart?, from: number, step: number }

local trove = Trove.new()
local folder: Folder? = nil
local flames: { Flame } = {}
local idle: { Flame } = {}
local byPart: { [Instance]: Flame } = {}
local lamps: { Lamp } = {}
local scorches: { Scorch } = {}
local scorchCursor = 0
local chooseAt = 0
local quality = 1
local near: { Flame } = {}

local function weak(): boolean
	return Device.pick({ Mobile = true, Tablet = true }, false) == true or quality < 0.6
end

local function mostLights(): number
	local most = Device.pick({ Mobile = 4, Tablet = 4 }, 8)
	return if quality < 0.6 then math.min(most, 4) else most
end

-- ── made once ───────────────────────────────────────────────────────────────

local function keys(list: { { number } }): NumberSequence
	local all = {}
	for _, key in list do
		table.insert(all, NumberSequenceKeypoint.new(key[1], key[2]))
	end
	return NumberSequence.new(all)
end

local function newFlame(): Flame
	local fire = LampFire.new(folder :: Folder, "FL_LampFire", nil, ON_WALL)
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "Embers"
	embers.Texture = SPARK
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 214, 130), Color3.fromRGB(255, 92, 24))
	embers.Size = keys({ { 0, 0.16 }, { 0.6, 0.1 }, { 1, 0 } })
	embers.Lifetime = NumberRange.new(0.4, 0.9)
	embers.Speed = NumberRange.new(1, 2.6)
	embers.Acceleration = Vector3.new(0, 3.5, 0)
	embers.SpreadAngle = Vector2.new(40, 40)
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Rate = 4
	embers.Enabled = false
	embers.Parent = fire.outer
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new(Color3.fromRGB(120, 112, 108), Color3.fromRGB(62, 60, 64))
	smoke.Size = keys({ { 0, 0.3 }, { 1, 1.5 } })
	smoke.Transparency = keys({ { 0, 0.8 }, { 0.2, 0.7 }, { 1, 1 } })
	smoke.Lifetime = NumberRange.new(0.8, 1.5)
	smoke.Speed = NumberRange.new(0.8, 1.6)
	smoke.Acceleration = Vector3.new(0, 1.4, 0)
	smoke.SpreadAngle = Vector2.new(20, 20)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.LightInfluence = 1
	smoke.Rate = 5
	smoke.Enabled = false
	smoke.Parent = fire.inner
	return {
		fire = fire,
		embers = embers,
		smoke = smoke,
		part = nil,
		heard = {},
		kind = "lamp" :: Kind,
		size = IN_AIR,
		on = nil,
		own = false,
		way = Vector3.zero,
		landed = false,
		at = Vector3.zero,
		speed = Vector3.zero,
		out = Vector3.yAxis,
		beside = Vector3.zero,
		joined = 0,
		born = 0,
		flare = 0,
		level = 0,
		burns = 0,
		over = 0,
		away = 0,
		steppedAt = 0,
		lit = false,
	}
end

local function lend(kind: Kind, at: Vector3, now: number): Flame
	local flame = table.remove(idle) or newFlame()
	flame.part = nil
	flame.kind = kind
	flame.on = nil
	flame.own = false
	flame.landed = false
	flame.at = at
	flame.speed = Vector3.zero
	flame.out = Vector3.yAxis
	flame.beside = Vector3.zero
	flame.joined = 0
	flame.born = now
	flame.flare = 0
	flame.level = 0.7
	flame.over = 0
	flame.burns = 0
	flame.away = 0
	flame.steppedAt = 0
	flame.lit = false
	flame.size = if kind == "flare" then FLARE else IN_AIR
	LampFire.wear(flame.fire, kind == "flare")
	table.insert(flames, flame)
	return flame
end

-- Nobody listens to its part any more.
local function deafen(flame: Flame)
	for _, connection in flame.heard do
		connection:Disconnect()
	end
	table.clear(flame.heard)
end

-- Back to the ones that are lent out: nothing of it is seen.
local function giveBack(flame: Flame)
	LampFire.hide(flame.fire)
	flame.fire.outer.CFrame = AWAY
	flame.fire.inner.CFrame = AWAY
	flame.embers.Enabled = false
	flame.smoke.Enabled = false
	deafen(flame)
	if flame.part then
		byPart[flame.part] = nil
		flame.part = nil
	end
	local found = table.find(flames, flame)
	if found then
		table.remove(flames, found)
	end
	table.insert(idle, flame)
end

-- ── the burnt spot ──────────────────────────────────────────────────────────

local function scorch(part: BasePart, at: Vector3, out: Vector3, now: number)
	local host: BasePart? = nil
	for _, joint in part:GetChildren() do
		if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
			local other = if joint.Part0 == part then joint.Part1 else joint.Part0
			host = if other and other:IsA("BasePart") then other else host
		end
	end
	if not host then
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { part, folder :: Folder }
		local hit = Workspace:Raycast(at + out * 0.5, out * -1, params)
		host = if hit and hit.Instance:IsA("BasePart") then hit.Instance else nil
	end
	-- (Nothing on a thing that moves by itself, and nothing on what one sees through.)
	if not host or not host.Anchored or host.Transparency > 0.4 or not folder then
		return
	end
	-- A second flame in the same spot burns the same mark. One upon another they would be a black hole.
	for _, mark in scorches do
		if mark.host == host and (mark.at - at).Magnitude < SCORCH_WIDE * 0.5 then
			mark.from = now
			mark.step = -1
			return
		end
	end
	local most = if weak() then math.floor(SCORCHES / 2) else SCORCHES
	scorchCursor = scorchCursor % most + 1
	local mark = scorches[scorchCursor]
	if not mark then
		mark = { rounds = {}, at = at, host = nil, from = 0, step = -1 }
		for i in SOOT do
			if i ~= 2 or not weak() then
				local disc = Instance.new("Part")
				LampFire.plain(disc, "FL_LampScorch")
				disc.Material = Enum.Material.SmoothPlastic
				disc.Color = Color3.fromRGB(24, 19, 17)
				disc.Transparency = 1
				-- (A cylinder part is always round. This can be an oval.)
				local oval = Instance.new("SpecialMesh")
				oval.MeshType = Enum.MeshType.Cylinder
				oval.Parent = disc
				disc.Parent = folder
				table.insert(mark.rounds, { part = disc, soot = i })
			end
		end
		scorches[scorchCursor] = mark
	end
	-- Up the wall, as the fire went. On a floor or a ceiling there is no up, and any way will do.
	local flat = math.abs(out.Y) > 0.9
	local up = if flat then Vector3.xAxis else Vector3.yAxis
	up = (up - out * up:Dot(out)).Unit
	-- (A cylinder lies along its own X.)
	local lies = CFrame.fromMatrix(at, out, up, out:Cross(up))
		* CFrame.Angles(if flat then math.random() * math.pi * 2 else 0, 0, 0)
	local wide = SCORCH_WIDE * (0.85 + 0.35 * math.random())
	for i, round in mark.rounds do
		local soot, disc = SOOT[round.soot], round.part
		local across = wide * soot.wide * (0.92 + 0.16 * math.random())
		disc.Size =
			Vector3.new(0.03, across * (if flat then 0.8 + 0.3 * math.random() else soot.high), across)
		disc.CFrame = lies
			* CFrame.new(0.004 * i, if flat then 0 else wide * soot.up, wide * 0.08 * (math.random() - 0.5))
			* CFrame.Angles((math.random() - 0.5) * 0.5, 0, 0)
	end
	mark.host = host
	mark.at = at
	mark.from = now
	mark.step = -1
end

local function hideScorch(mark: Scorch)
	mark.host = nil
	for _, round in mark.rounds do
		round.part.Transparency = 1
		round.part.CFrame = AWAY
	end
end

local function stepScorches(now: number)
	for _, mark in scorches do
		local host = mark.host
		if not host then
			continue
		end
		local age = now - mark.from
		-- It goes with the wall, when that is broken or gone.
		if
			age > SCORCH_STAYS
			or not host:IsDescendantOf(Workspace)
			or host.Transparency > 0.4
			or not host.Anchored
		then
			hideScorch(mark)
			continue
		end
		local gone = math.clamp((age - (SCORCH_STAYS - SCORCH_FADES)) / SCORCH_FADES, 0, 1)
		local step = math.floor(gone * 8)
		if step ~= mark.step then
			mark.step = step
			for _, round in mark.rounds do
				local clear = SOOT[round.soot].clear
				round.part.Transparency = clear + (1 - clear) * step / 8
			end
		end
	end
end

local function wipe()
	for _, mark in scorches do
		hideScorch(mark)
	end
end

-- ── one's own ───────────────────────────────────────────────────────────────

local throw = WeaponConfig.get(Enums.Weapon.Lamplighter)
local THROWN = if throw and throw.projectile then throw.projectile.speed else 110
local WEIGHT = if throw and throw.flame then throw.flame.weight or 1 else 0.5

local flying = RaycastParams.new()
flying.FilterType = Enum.RaycastFilterType.Exclude

--[[ The trigger was pulled: a flame leaves the lantern at once, `direction` from the eye, as the server will throw
     it. `origin` is the eye: what flies begins there for the server, and beside it for whoever looks. ]]
function LampFlames:toss(origin: Vector3, direction: Vector3)
	if not folder or direction.Magnitude < 1e-3 then
		return
	end
	local me = Players.LocalPlayer
	local now = os.clock()
	local flame = lend("lamp", origin, now)
	flame.own = true
	flame.way = direction.Unit * THROWN
	flame.speed = flame.way
	local mouth = SpecialCarriers.mouthOf(if me then me.UserId else nil)
	if mouth and (mouth - origin).Magnitude < 8 then
		flame.beside = mouth - origin
	end
	flame.joined = now
	-- (Through whoever is on the same side, as the server has it.)
	local through: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(through, player.Character)
		end
	end
	flying.FilterDescendantsInstances = through
end

-- The oldest of one's own that flies without a part of the server's.
local function waiting(): Flame?
	local first: Flame? = nil
	for _, flame in flames do
		if flame.own and not flame.part and flame.over == 0 and (not first or flame.born < first.born) then
			first = flame
		end
	end
	return first
end

-- It flies by itself, until something is in its way: there it waits for the server to say so.
local function fly(flame: Flame, dt: number)
	if flame.landed then
		return
	end
	local step = math.min(dt, 1 / 15)
	flame.way -= Vector3.new(0, Workspace.Gravity * WEIGHT * step, 0)
	local go = flame.way * step
	local hit = Workspace:Raycast(flame.at, go, flying)
	if hit then
		flame.at = hit.Position
		flame.out = hit.Normal
		flame.landed = true
		flame.speed = Vector3.zero
	else
		flame.at += go
		flame.speed = flame.way
	end
end

-- ── the server's ────────────────────────────────────────────────────────────

local function stuck(flame: Flame, on: string, now: number)
	local part = flame.part
	if not part then
		return
	end
	flame.on = on
	flame.flare = 1
	flame.size = if flame.kind == "flare" then FLARE elseif on == "body" then ON_BODY else ON_WALL
	local out = part:GetAttribute(FA.Normal)
	flame.out = if typeof(out) == "Vector3" and out.Magnitude > 0.1 then out.Unit else Vector3.yAxis
	-- From wherever it was seen to where it is.
	local seen = flame.at + flame.beside
	local beside = seen - part.Position
	flame.beside = if beside.Magnitude < 12 then beside else Vector3.zero
	flame.joined = now
	flame.own = false
	flame.at = part.Position
	flame.speed = Vector3.zero
	flame.burns = if on == "wall" then now + SCORCHED else 0
	SpecialSound.play("LampStick", part.Position)
end

local function changed(part: BasePart)
	local flame = byPart[part]
	if not flame or flame.over > 0 then
		return
	end
	local on = part:GetAttribute(FA.On)
	if typeof(on) == "string" then
		if flame.on ~= on then
			stuck(flame, on, os.clock())
		end
	elseif flame.on then
		-- What it hung on is gone, and it falls on.
		flame.on = nil
		flame.size = if flame.kind == "flare" then FLARE else IN_AIR
	end
end

local function began(part: Instance)
	if not part:IsA("BasePart") or byPart[part] or not folder then
		return
	end
	part.Transparency = 1
	local now = os.clock()
	local kind: Kind = if part:GetAttribute(FA.Kind) == "flare" then "flare" else "lamp"
	local by = part:GetAttribute(FA.By)
	local me = Players.LocalPlayer
	local flame = if kind == "lamp" and me and by == me.UserId then waiting() else nil
	if not flame then
		flame = lend(kind, part.Position, now)
		local mouth = SpecialCarriers.mouthOf(if typeof(by) == "number" then by else nil)
		if kind == "lamp" and mouth and part:GetAttribute(FA.On) == nil then
			local beside = mouth - part.Position
			flame.beside = if beside.Magnitude < 14 then beside else Vector3.zero
			flame.joined = now
		end
	end
	local mine = flame :: Flame
	mine.part = part
	byPart[part] = mine
	deafen(mine)
	mine.heard = {
		part:GetAttributeChangedSignal(FA.On):Connect(function()
			changed(part)
		end),
		part:GetAttributeChangedSignal(FA.Wet):Connect(function()
			if byPart[part] == mine and part:GetAttribute(FA.Wet) == true then
				SpecialSound.play("LampOut", mine.at)
			end
		end),
	}
	changed(part)
end

local function ended(part: Instance)
	local flame = byPart[part]
	if flame then
		byPart[part] = nil
		deafen(flame)
		flame.part = nil
		flame.over = os.clock()
		flame.own = false
		if flame.away < CLOSE then
			flame.smoke:Emit(if weak() then 2 else 4)
		end
	end
end

-- ── one frame ───────────────────────────────────────────────────────────────

local function put(flame: Flame, now: number, dt: number)
	local part = flame.part
	if part and not (flame.own and not flame.on) then
		local at = part.Position
		if flame.on == "wall" then
			flame.speed = Vector3.zero
		else
			local speed = if dt > 1e-4 then (at - flame.at) / dt else Vector3.zero
			speed = if speed.Magnitude > 160 then speed.Unit * 160 else speed
			flame.speed = flame.speed:Lerp(speed, math.min(dt * 12, 1))
		end
		flame.at = at
	elseif flame.own and flame.over == 0 then
		fly(flame, dt)
		if not part and now - flame.born > FORGOTTEN then
			flame.over = now
		end
	end

	-- ── how much of it there is ─────────────────────────────────────────────
	local ends = if part then part:GetAttribute(FA.Ends) else nil
	local want = 1
	if flame.over > 0 then
		want = 0
	elseif flame.on and typeof(ends) == "number" then
		local left = ends - Workspace:GetServerTimeNow()
		want = math.clamp(left / DIES, 0, 1)
	end
	local quick = if flame.over > 0 then 3 / GOES else 12
	if flame.burns > 0 and now >= flame.burns and part then
		flame.burns = 0
		scorch(part, part.Position, flame.out, now)
	end
	flame.level += (want - flame.level) * math.min(dt * quick, 1)
	flame.flare *= math.exp(-CALMS * dt)
	local calm = if UiMotion.isReduced() then 0.3 else 1
	local level = flame.level + LANDS * calm * flame.flare

	-- ── which way it stands ─────────────────────────────────────────────────
	local join = math.clamp((now - flame.joined) / JOINS, 0, 1)
	local over = 1 - join * join * (3 - 2 * join)
	local at = flame.at + flame.beside * over
	local up = Vector3.yAxis
	local lean = Vector3.zero
	if not flame.on and flame.speed.Magnitude > 20 then
		-- A drop with its tail behind it.
		up = (Vector3.yAxis * 0.25 - flame.speed.Unit).Unit
		lean = Vector3.new(0, flame.size.Y * 0.5, 0)
	elseif flame.on == "wall" then
		local out = flame.out
		up = if out.Y < -0.3
			then (out + Vector3.new(out.X, 0, out.Z) * 0.5).Unit
			else (Vector3.yAxis + out * 0.28).Unit
		at += out * (flame.size.X * 0.3)
	else
		local wind = -flame.speed * WIND
		wind = if wind.Magnitude > MOST_WIND then wind.Unit * MOST_WIND else wind
		up = (Vector3.yAxis + wind).Unit
		at += Vector3.new(0, -flame.size.Y * 0.12, 0)
	end
	local right = up:Cross(if math.abs(up.Z) > 0.9 then Vector3.xAxis else Vector3.zAxis).Unit
	flame.fire.size = flame.size
	LampFire.put(
		flame.fire,
		CFrame.fromMatrix(at, right, up, right:Cross(up)),
		level,
		0,
		now,
		if flame.away < 2.5 then math.clamp(1 - flame.away / 2.5, 0, 1) else 0,
		lean
	)

	-- ── what flies off it ───────────────────────────────────────────────────
	local close = flame.away < CLOSE and flame.over == 0 and level > 0.3
	local sparks = close and (flame.kind == "flare" or flame.lit)
	if flame.embers.Enabled ~= sparks then
		flame.embers.Rate = (if flame.kind == "flare" then 14 else 4) * (if weak() then 0.5 else 1)
		flame.embers.Enabled = sparks
	end
	local smokes = close and flame.kind == "flare"
	if flame.smoke.Enabled ~= smokes then
		flame.smoke.Rate = if weak() then 3 else 6
		flame.smoke.Enabled = smokes
	end
end

-- ── light ───────────────────────────────────────────────────────────────────

-- Who has one of the lights: the nearest, and a flare before a flame that is as near.
local function choose()
	table.clear(near)
	for _, flame in flames do
		flame.lit = false
		if flame.over == 0 then
			table.insert(near, flame)
		end
	end
	table.sort(near, function(a, b)
		local first = a.away - (if a.kind == "flare" then 40 else 0)
		local second = b.away - (if b.kind == "flare" then 40 else 0)
		return if first == second then a.born < b.born else first < second
	end)
	local most = mostLights()
	for i = 1, math.min(most, #near) do
		near[i].lit = true
	end
	-- One that has a light and keeps it, and then the rest of them on those that are free.
	for _, lamp in lamps do
		if lamp.flame and (not lamp.flame.lit or lamp.flame.over > 0) and lamp.bright <= 0.02 then
			lamp.flame = nil
		end
	end
	for i = 1, math.min(most, #near) do
		local flame = near[i]
		local has, free: Lamp? = false, nil
		for _, lamp in lamps do
			has = has or lamp.flame == flame
			free = if lamp.flame then free else free or lamp
		end
		if has then
			continue
		end
		if not free and #lamps < most and folder then
			local holder = Instance.new("Part")
			LampFire.plain(holder, "FL_LampLight")
			holder.Size = Vector3.new(0.2, 0.2, 0.2)
			holder.Transparency = 1
			holder.CFrame = AWAY
			holder.Parent = folder
			local light = Instance.new("PointLight")
			light.Shadows = false
			light.Brightness = 0
			light.Enabled = false
			light.Parent = holder
			local lamp: Lamp = { part = holder, light = light, flame = nil, bright = 0 }
			table.insert(lamps, lamp)
			free = lamp
		end
		if free then
			free.flame = flame
			free.bright = 0
			free.light.Color = if flame.kind == "flare" then LampFire.FLARE else LampFire.LIGHT
			free.light.Range = if flame.kind == "flare" then FLARE_REACH else REACH
		end
	end
end

local function light(now: number, dt: number)
	for _, lamp in lamps do
		local flame = lamp.flame
		if not flame then
			if lamp.light.Enabled then
				lamp.light.Enabled = false
			end
			continue
		end
		local want = 0
		if flame.lit and flame.over == 0 then
			-- Those that stand together are one fire.
			local others = 0
			for _, other in lamps do
				if other.flame and other ~= lamp and (other.flame.at - flame.at).Magnitude < TOGETHER then
					others += 1
				end
			end
			want = if flame.kind == "flare" then FLARE_LIGHT else LIGHT
			want *= LampFire.bright(flame.fire, math.min(flame.level + 0.25 * flame.flare, 1.2), 0, now)
			want *= math.clamp(flame.away / SPARED, 0.3, 1) / (1 + 0.55 * others)
		end
		local quick = if want > lamp.bright then LIGHTS_UP else LIGHTS_DOWN
		lamp.bright += (want - lamp.bright) * math.min(dt * quick, 1)
		-- (Off whatever it is on, or the light lies in the wall.)
		local join = math.clamp((now - flame.joined) / JOINS, 0, 1)
		lamp.part.CFrame =
			CFrame.new(flame.at + flame.beside * (1 - join) + flame.out * 1.3 + Vector3.new(0, 0.3, 0))
		lamp.light.Brightness = lamp.bright
		lamp.light.Enabled = lamp.bright > 0.02
		if lamp.bright <= 0.02 and (flame.over > 0 or not flame.lit) then
			lamp.flame = nil
		end
	end
end

local function update(dt: number)
	local now = os.clock()
	local home = folder
	if not home then
		return
	end
	SpecialCarriers.step(home, now, dt)
	if #flames > 0 then
		local camera = Workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		for i = #flames, 1, -1 do
			local flame = flames[i]
			if flame.over > 0 and now - flame.over > GOES then
				giveBack(flame)
				continue
			end
			flame.away = (flame.at - eye).Magnitude
			local lazy = flame.away > CLOSE and flame.on == "wall" and flame.over == 0
			local gone = if flame.steppedAt == 0 then dt else now - flame.steppedAt
			if not lazy or gone >= LAZY then
				flame.steppedAt = now
				put(flame, now, gone)
			end
		end
	end
	if now >= chooseAt then
		chooseAt = now + CHOOSES
		choose()
		stepScorches(now)
	end
	if #lamps > 0 then
		light(now, dt)
	end
end

-- ── what is asked from outside ──────────────────────────────────────────────

-- EFFECT QUALITY, from SettingsController.
function LampFlames:setQuality(value: number)
	quality = math.clamp(tonumber(value) or 1, 0, 1)
end

-- What is in the picture just now, for a test and for a look at what it costs.
function LampFlames:getCounts(): {
	flames: number,
	lights: number,
	scorches: number,
	emitters: number,
	parts: number,
	bright: number,
}
	local counts = { flames = 0, lights = 0, scorches = 0, emitters = 0, parts = 0, bright = 0 }
	for _, flame in flames do
		if flame.fire.shown then
			counts.flames += 1
		end
		counts.emitters += (if flame.embers.Enabled then 1 else 0) + (if flame.smoke.Enabled then 1 else 0)
	end
	for _, lamp in lamps do
		if lamp.light.Enabled then
			counts.lights += 1
			counts.bright += lamp.light.Brightness
		end
	end
	for _, mark in scorches do
		counts.scorches += if mark.host then 1 else 0
	end
	counts.parts = if folder then #folder:GetChildren() else 0
	return counts
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function LampFlames:init()
	local made = Instance.new("Folder")
	made.Name = "FL_LampFlames"
	made.Parent = Workspace
	folder = trove:add(made)
end

function LampFlames:start()
	trove:connect(CollectionService:GetInstanceAddedSignal(Attributes.FlameTag), began)
	trove:connect(CollectionService:GetInstanceRemovedSignal(Attributes.FlameTag), ended)
	for _, part in CollectionService:GetTagged(Attributes.FlameTag) do
		began(part)
	end
	trove:connect(RunService.RenderStepped, update)
	-- A round that is over leaves no burnt spots for the next one.
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		if Workspace:GetAttribute(Attributes.Game.RoundState) ~= Enums.RoundState.InProgress then
			wipe()
		end
	end)
end

function LampFlames:destroy()
	for _, flame in flames do
		deafen(flame)
	end
	trove:destroy()
	SpecialCarriers.clear()
	folder = nil
	table.clear(flames)
	table.clear(idle)
	table.clear(byPart)
	table.clear(lamps)
	table.clear(scorches)
end

Registry.register("LampFlames", LampFlames)

return LampFlames
