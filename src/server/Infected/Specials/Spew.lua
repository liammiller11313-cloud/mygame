--!strict
--[[
	Spew — what comes out of a special: the Spitter's acid on its way to the
	floor, the Boomer's bile on its way to a face, and a Boomer bursting.

	── NOTHING HERE DECIDES ANYTHING ───────────────────────────────────────────
	Who is covered, where the acid lies and when it does are settled by the two
	creatures' own modules, by the same tests as before there was anything to
	see. This draws the answer. Nothing it makes is solid, can be hit by a ray,
	is touched, is tagged as ground worth pushing somebody onto, or is read back
	by anybody, and every function catches its own mistakes: a wind-up that could
	not be drawn still ends.

	── THE SPIT IS FLOWN ON EACH SCREEN, NOT FROM HERE ─────────────────────────
	A glob crosses sixty studs in a third of a second. Moved from the server it
	would arrive as six or seven positions and look like a slide show. So the
	server hangs one marker in the creature's mouth that says after whom and for
	how long, and every client flies its own from it: see
	client/Effects/HazardController.

	A marker rather than a remote, because the marker is also the answer to "and
	if it is cut short". It is a child of the body. A shove takes it away here;
	a death that takes the head, a despawn and the end of a round take it away by
	themselves; and a client whose marker has gone drops the glob on that frame.
	A remote would need a second one to call the first one back, sent from every
	place a body can leave the world.

	── AND IT CANNOT LAND WHERE THE POOL IS NOT ────────────────────────────────
	The pool is laid where the survivor stands when the wind-up ENDS, and while
	the glob is in the air nobody knows where that is. So the client steers at
	the survivor and holds the glob off the floor until `land` has said where the
	pool lies. A wind-up that lays no pool never says it.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local UITheme = require(Shared.Config.UITheme)

local Spew = {}

local SPIT = Attributes.Spit

-- An engine texture: it ships with every client and cannot fail to load.
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

-- The green the screen of a covered survivor turns, so the two are one thing.
local BILE = UITheme.Color.Bile
local BILE_DEEP = BILE:Lerp(Color3.new(0, 0, 0), 0.45)
local BILE_PALE = BILE:Lerp(Color3.new(1, 1, 1), 0.25)

--[[ How long a marker outlives its landing. The clients need the frame that
     says where; the rest is for one that hitched just then. ]]
local LANDED_SECONDS = 0.6

--[[ The heave: open for this long, at this many studs a second, and pulled down
     by this much on the way, so it leaves the mouth rising a little and comes
     down on what it is aimed at. All of it is over within half a second of the
     bile landing. The least is for one a step away, which is still a few frames. ]]
local STREAM_OPEN = 0.22
local STREAM_SPEED = 75
local STREAM_LEAST = 0.07
local STREAM_FALL = Vector3.new(0, -110, 0)

--[[ It reaches whoever it covers, on the chest and from this far in front of it.
     Under their eyes on purpose: their whole screen is about to be covered by
     the bile itself, and particles against the lens on top of that would be a
     second blindfold. ]]
local STREAM_SHORT = 1

-- One that covers nobody comes down this far under the mouth, short of its reach.
local MISS_DROP = 4
local MISS_SHARE = 0.85

--[[ The pop: how long it throws, and how long the last of it hangs. Nothing is
     left on the floor. A wet floor means acid in this game. ]]
local BURST_OPEN = 0.12
local BURST_LIFE = 0.42
local BURST_FALL = Vector3.new(0, -85, 0)
local BURST_MIST_LIFE = 0.7

local warned: { [string]: boolean } = {}
local function guarded(what: string, work: () -> ())
	local ok, problem = pcall(work)
	if not ok and not warned[what] then
		warned[what] = true
		warn(`[Spew] A {what} was not drawn: {problem}`)
	end
end

--[[ The part the mouth is on, and where the mouth is: the front of the head, a
     little under its middle. Which way is front is the BODY's business. A
     supplied head may be modelled lying on any side, so its size is measured
     along the way the creature faces rather than along its own Z. ]]
local function mouthOf(model: Model, root: BasePart): (BasePart, Vector3)
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return root, root.Position + root.CFrame.LookVector * 0.6 + Vector3.new(0, 1.4, 0)
	end
	local frame, size = head.CFrame, head.Size
	local function reach(along: Vector3): number
		return 0.5
			* (
				math.abs(frame.RightVector:Dot(along)) * size.X
				+ math.abs(frame.UpVector:Dot(along)) * size.Y
				+ math.abs(frame.LookVector:Dot(along)) * size.Z
			)
	end
	local facing = root.CFrame.LookVector
	return head, head.Position + facing * reach(facing) - Vector3.new(0, reach(Vector3.yAxis) * 0.35, 0)
end

local function keys(...: { number }): NumberSequence
	local points = {}
	for _, key in { ... } do
		table.insert(points, NumberSequenceKeypoint.new(key[1], key[2]))
	end
	return NumberSequence.new(points)
end

local function bileEmitter(name: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = SMOKE_TEXTURE
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-120, 120)
	-- Seen by its own light a little, so a stream in an unlit street is a tell.
	emitter.LightEmission = 0.15
	emitter.LightInfluence = 0.55
	return emitter
end

--[[ Shuts what is open after `open` seconds and takes `host` away once the last
     particle, `life` seconds old, has gone. ]]
local function shutAfter(host: Instance, flowing: { ParticleEmitter | Beam }, open: number, life: number)
	task.delay(open, function()
		for _, flow in flowing do
			(flow :: any).Enabled = false
		end
	end)
	Debris:AddItem(host, open + life + 0.2)
end

-- ── the spit ────────────────────────────────────────────────────────────────

--[[ The acid has left the mouth and lands in `seconds`. The attributes go on
     before the marker is in the world, so a client never sees one without. ]]
function Spew.spit(model: Model, root: BasePart, target: Player, seconds: number): Attachment?
	local made: Attachment? = nil
	guarded("spit", function()
		local host, at = mouthOf(model, root)
		local marker = Instance.new("Attachment")
		marker.Name = "FL_Spit"
		marker.Position = host.CFrame:PointToObjectSpace(at)
		marker:SetAttribute(SPIT.Target, target.UserId)
		marker:SetAttribute(SPIT.Flight, seconds)
		CollectionService:AddTag(marker, Attributes.SpitTag)
		marker.Parent = host
		made = marker
	end)
	return made
end

--[[ There is a pool and it lies at `at`. Said in the same breath as the pool is
     laid, so the two arrive on a screen together. ]]
function Spew.land(marker: Attachment?, at: Vector3)
	if marker then
		marker:SetAttribute(SPIT.Landed, at)
		Debris:AddItem(marker, LANDED_SECONDS)
	end
end

-- There will be no pool. Whatever is in the air on somebody's screen goes.
function Spew.swallow(marker: Attachment?)
	if marker then
		marker:Destroy()
	end
end

-- ── the bile ────────────────────────────────────────────────────────────────

--[[ One heave, from the mouth at `toward`, or at the floor ahead when it covered
     nobody. `range` is how far it can reach. It never goes further, never
     through a wall, and never into the face it is aimed at. ]]
function Spew.vomit(model: Model, root: BasePart, toward: Vector3?, range: number)
	guarded("heave", function()
		local host, from = mouthOf(model, root)
		local aimed = toward
			or from + root.CFrame.LookVector * (range * MISS_SHARE) - Vector3.new(0, MISS_DROP, 0)
		local way = if (aimed - from).Magnitude > 0.5 then (aimed - from).Unit else root.CFrame.LookVector
		local reach = math.min(range, (aimed - from).Magnitude - (if toward then STREAM_SHORT else 0))

		--[[ Other bodies are not walls: the horde it arrived with stands round it.
		     Nor is a part of the map that a body walks through. ]]
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { model.Parent or model }
		params.RespectCanCollide = true
		local wall = Workspace:Raycast(from, way * reach, params)
		if wall then
			reach = math.min(reach, wall.Distance)
		end
		reach = math.max(reach, 2)

		--[[ How long the way takes, and so how fast it has to leave to be there by
		     then however it falls: `leaving` at the mouth, `landing` at the end. ]]
		local seconds = math.max(reach / STREAM_SPEED, STREAM_LEAST)
		local leaving = way * (reach / seconds) - STREAM_FALL * (seconds * 0.5)
		local landing = leaving + STREAM_FALL * seconds
		-- A stream that has only a step to go has not spread yet.
		local full = math.clamp(reach / 12, 0.45, 1)

		-- An attachment in the head, its X (or its top, which is where an emitter
		-- points by itself) along `along`.
		local function pin(name: string, at: Vector3, along: Vector3, top: boolean): Attachment
			local x = along.Unit
			local aside = if math.abs(x.Y) > 0.99 then Vector3.xAxis else x:Cross(Vector3.yAxis).Unit
			local made = Instance.new("Attachment")
			made.Name = name
			made.CFrame = host.CFrame:ToObjectSpace(
				if top then CFrame.fromMatrix(at, aside, x) else CFrame.fromMatrix(at, x, aside)
			)
			return made
		end
		local mouth = pin("FL_Heave", from, leaving, true)
		local lip = pin("FL_HeaveRope", from, leaving, false)
		local chest = pin("FL_HeaveRope", from + way * reach, landing, false)

		--[[ The rope of it, along the same fall the particles have: a cubic whose
		     ends leave along the first and the last speed is that very arc. ]]
		local rope = Instance.new("Beam")
		rope.Name = "Rope"
		rope.Attachment0 = lip
		rope.Attachment1 = chest
		rope.CurveSize0 = leaving.Magnitude * seconds / 3
		rope.CurveSize1 = landing.Magnitude * seconds / 3
		rope.Width0 = 0.3
		rope.Width1 = 0.9 * full
		rope.Color = ColorSequence.new(BILE_PALE, BILE)
		rope.Transparency = NumberSequence.new(0, 0.2)
		rope.LightEmission = 0.1
		rope.LightInfluence = 0.55
		rope.FaceCamera = true
		rope.Segments = 8
		rope.Parent = mouth

		local stream = bileEmitter("Stream")
		stream.Color = ColorSequence.new(BILE_PALE, BILE)
		stream.Size = keys({ 0, 0.55 * full }, { 0.6, 1.15 * full }, { 1, 1.5 * full })
		stream.Transparency = keys({ 0, 0 }, { 0.75, 0.1 }, { 1, 0.8 })
		stream.Lifetime = NumberRange.new(seconds * 0.9, seconds)
		stream.Speed = NumberRange.new(leaving.Magnitude * 0.96, leaving.Magnitude)
		stream.SpreadAngle = Vector2.new(3, 3)
		stream.Acceleration = STREAM_FALL
		stream.Rate = 240
		stream.Parent = mouth

		-- What comes off it on the way, falling.
		local drops = bileEmitter("Drops")
		drops.Color = ColorSequence.new(BILE, BILE_DEEP)
		drops.Size = keys({ 0, 0.34 }, { 1, 0.16 })
		drops.Transparency = keys({ 0, 0 }, { 0.8, 0.1 }, { 1, 1 })
		drops.Lifetime = NumberRange.new(0.18, 0.34)
		drops.Speed = NumberRange.new(leaving.Magnitude * 0.35, leaving.Magnitude * 0.8)
		drops.SpreadAngle = Vector2.new(9, 9)
		drops.Acceleration = STREAM_FALL
		drops.Rate = 110
		drops.Parent = mouth

		-- And off what it lands on, thrown aside.
		local splash = bileEmitter("Splash")
		splash.Color = ColorSequence.new(BILE, BILE_DEEP)
		splash.Size = keys({ 0, 0.5 }, { 1, 0.2 })
		splash.Transparency = keys({ 0, 0 }, { 0.7, 0.1 }, { 1, 1 })
		splash.Lifetime = NumberRange.new(0.2, 0.34)
		splash.Speed = NumberRange.new(5, 13)
		splash.SpreadAngle = Vector2.new(180, 180)
		splash.Acceleration = STREAM_FALL
		splash.Rate = 110
		splash.Parent = chest

		mouth.Parent = host
		lip.Parent = host
		chest.Parent = host
		shutAfter(mouth, { rope, stream, drops }, STREAM_OPEN, 0.34)
		shutAfter(chest, { splash }, STREAM_OPEN, 0.34)
		Debris:AddItem(lip, STREAM_OPEN + 0.34 + 0.2)
	end)
end

--[[ One Boomer, everywhere. GoreService answers the same death with blood; this
     is the green that makes it a Boomer's. Thrown nearly as far as it covers
     people, so somebody who was just out of it can see that they were. ]]
function Spew.burst(at: Vector3, radius: number)
	guarded("burst", function()
		local host = Instance.new("Part")
		host.Name = "FL_BileBurst"
		host.Size = Vector3.new(1.5, 1.5, 1.5)
		host.Transparency = 1
		host.Anchored = true
		host.CanCollide = false
		host.CanQuery = false
		host.CanTouch = false
		host.CastShadow = false
		host.CFrame = CFrame.new(at)

		local speed = radius * 0.9 / BURST_LIFE
		-- Small, thick and quick to fall. Big pale ones that hang are soap bubbles.
		local spray = bileEmitter("Spray")
		spray.Color = ColorSequence.new(BILE, BILE_DEEP)
		spray.Size = keys({ 0, 0.95 }, { 0.4, 0.65 }, { 1, 0.28 })
		spray.Transparency = keys({ 0, 0 }, { 0.8, 0 }, { 1, 1 })
		spray.Lifetime = NumberRange.new(BURST_LIFE * 0.6, BURST_LIFE)
		spray.Speed = NumberRange.new(speed * 0.35, speed)
		spray.SpreadAngle = Vector2.new(180, 180)
		spray.Acceleration = BURST_FALL
		spray.Rate = 420
		spray.Parent = host

		local mist = bileEmitter("Mist")
		mist.Color = ColorSequence.new(BILE, BILE_DEEP)
		mist.Size = keys({ 0, 1.6 }, { 1, 4.6 })
		mist.Transparency = keys({ 0, 0.45 }, { 0.4, 0.7 }, { 1, 1 })
		mist.Lifetime = NumberRange.new(BURST_MIST_LIFE * 0.6, BURST_MIST_LIFE)
		mist.Speed = NumberRange.new(4, 9)
		mist.SpreadAngle = Vector2.new(180, 180)
		mist.Drag = 3
		mist.Rate = 90
		mist.Parent = host

		host.Parent = Workspace
		shutAfter(host, { spray, mist }, BURST_OPEN, BURST_MIST_LIFE)
	end)
end

return Spew
