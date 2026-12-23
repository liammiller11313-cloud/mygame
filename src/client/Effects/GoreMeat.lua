--!strict
--[[
	GoreMeat — the small loose pieces a body throws when something comes off it. They
	fly, land and stay.

	Each screen's own, from the kill's shared seed: the same pieces go the same way for
	everybody without one of them crossing the network. The head and the limbs are not
	here. Those are the zombie's own, and the server's.

	── A PIECE IS A PHYSICS BODY FOR HALF A SECOND ─────────────────────────────
	Then it lies still for a minute. So it is anchored the moment it has come to rest,
	and what a horde costs is the few that are in the air, not the many on the floor.
	One that has lain still for half a second is not going anywhere; the engine's own
	sleep is woken by everything that brushes past.
]]

local GoreConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.GoreConfig)

local GorePieces = require(script.Parent.GorePieces)
local GoreShapes = require(script.Parent.GoreShapes)

local GIBS = GoreConfig.Gibs
local INK = GoreShapes.Ink

local GoreMeat = {}

--[[ When a loose piece counts as lying still. Both are generous: one nudged along the
     floor by a passing Common is still moving, and stopping it there is the one way
     this could be seen. ]]
local SETTLE_SPEED = 1.5
local SETTLE_TIME = 0.5

--[[ The blood it draws behind it through the air, a second, and for how long. A piece that
     flies and leaves nothing reads as a prop being thrown; one that has landed is done. ]]
local TRAIL_RATE = 22
local TRAIL_SECONDS = 0.7
local TRAIL_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

-- A piece on a crate's lid lies half its own height over it, and the biggest is a stud.
local REST_MARGIN = 0.9

type Lump = {
	pieces: { GorePieces.Piece },
	used: number,
	live: boolean,
	at: Vector3,
	bornAt: number,
	goingAt: number,
	goingFor: number,

	trail: ParticleEmitter,
	trailUntil: number,
	loose: boolean,
	stillAt: number,
	marks: boolean,
	full: { Vector3 },
}

local folder: Instance
local detail = 3
local still = false
local lumps: GorePieces.Ring
local particles = 1

--[[ "Gib" is registered by the server and collides with Default only: a piece bounces off
     the floor and never shoves a survivor. Asked once, because naming a group nobody
     registered throws, and a client whose server never booted should lose its collisions
     and not its meat. ]]
local group: string? = nil
local groupAsked = false

local function gibGroup(): string?
	if not groupAsked then
		groupAsked = true
		local probe = Instance.new("Part")
		local ok = pcall(function()
			probe.CollisionGroup = "Gib"
		end)
		probe:Destroy()
		group = if ok then "Gib" else nil
	end
	return group
end

local function dropLump(lump: Lump)
	lump.live = false
	lump.loose = false
	lump.marks = false
	lump.trailUntil = 0
	lump.trail.Enabled = false
	local body = lump.pieces[1].part
	body.Anchored = true
	--[[ Not solid once spent. CanQuery = false only counts on a part that is not CanCollide
	     either, and unseen pieces used to go on stopping rays, with blood landing on them. ]]
	body.CanCollide = false
	for index = 1, lump.used do
		GorePieces.hide(lump.pieces[index])
	end
	lump.used = 0
end

local function newLump(): Lump
	local pieces = {}
	for index = 1, detail do
		pieces[index] = GorePieces.new(folder, "FL_Meat", index > 1)
	end
	local body = pieces[1].part
	local name = gibGroup()
	if name then
		body.CollisionGroup = name
	end
	local trail = Instance.new("ParticleEmitter")
	trail.Name = "Trail"
	trail.Texture = TRAIL_TEXTURE
	trail.Enabled = false
	trail.Rate = TRAIL_RATE
	trail.Color = ColorSequence.new(INK.Blood)
	trail.Size = NumberSequence.new(0.2, 0.04)
	trail.Transparency = NumberSequence.new(0.1, 0.8)
	trail.Lifetime = NumberRange.new(0.2, 0.4)
	trail.Speed = NumberRange.new(0, 1.5)
	trail.SpreadAngle = Vector2.new(180, 180)
	trail.Acceleration = Vector3.new(0, -70, 0)
	trail.Parent = body
	return {
		pieces = pieces,
		used = 0,
		live = false,
		at = Vector3.zero,
		bornAt = 0,
		goingAt = 0,
		goingFor = 1,
		trail = trail,
		trailUntil = 0,
		loose = false,
		stillAt = 0,
		marks = false,
		full = table.create(detail, Vector3.zero),
	}
end

--[[ Throws `count` pieces out of a body: up, and mostly the way the shot went. `size`
     multiplies them, for a body bigger than a Common. ]]
function GoreMeat.throw(at: Vector3, way: Vector3, count: number, size: number, seed: number)
	if lumps.limit <= 0 then
		return
	end
	local rng = Random.new(seed)
	local solid = gibGroup() ~= nil
	for _ = 1, count do
		-- Every number is drawn whether or not this device has a slot for the piece.
		local wide = rng:NextNumber(GIBS.SizeMin, GIBS.SizeMax) * size
		local rows = GoreShapes.meat(rng, wide, detail, INK.Bone)
		local spot = at
			+ Vector3.new(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.4, 0.7), rng:NextNumber(-0.5, 0.5))
		local turn = CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
		local scatter = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.2, 1), rng:NextNumber(-1, 1))
		local heading = way + scatter * 0.8 + Vector3.yAxis * GIBS.UpwardBias
		local speed = rng:NextNumber(GIBS.ImpulseMin, GIBS.ImpulseMax)
		local spin = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
		local marks = rng:NextNumber() < GIBS.LandMarkChance

		local lump: Lump? = GorePieces.take(lumps, spot)
		if not lump then
			return
		end
		local frame = CFrame.new(spot) * turn
		for index = 1, math.min(#rows, #lump.pieces) do
			lump.used = index
			lump.full[index] = rows[index].size
			GorePieces.draw(lump.pieces[index], rows[index], frame * rows[index].at)
		end
		local body = lump.pieces[1].part
		body.CanCollide = solid
		body.Anchored = false
		for index = 2, lump.used do
			GorePieces.wear(lump.pieces[index], body)
		end
		body.AssemblyLinearVelocity = (if heading.Magnitude > 1e-3 then heading.Unit else Vector3.yAxis)
			* speed
		body.AssemblyAngularVelocity = if still then Vector3.zero else spin * GIBS.SpinMax
		lump.at = spot
		lump.loose = true
		lump.stillAt = 0
		-- A splinter of bone leaves no smear, or it would be one more red thing.
		lump.marks = marks and not rows[1].bone
		lump.trailUntil = os.clock() + TRAIL_SECONDS
		lump.trail.Rate = TRAIL_RATE * particles * (if rows[1].bone then 0.35 else 1)
		lump.trail.Enabled = true
	end
end

--[[ Twenty times a second. `landed` is called once for each piece that has come to rest and
     bleeds on what it lies on. ]]
function GoreMeat.sweep(now: number, landed: (Vector3) -> ())
	for _, slot in lumps.slots do
		local lump = slot :: Lump
		if not lump.live then
			continue
		end
		if lump.trailUntil > 0 and now >= lump.trailUntil then
			lump.trailUntil = 0
			lump.trail.Enabled = false
		end
		local body = lump.pieces[1].part
		if body.Parent == nil then
			-- Fallen out of the world, and the engine has taken it: this slot is gone.
			lump.live = false
			lump.loose = false
			local fresh = newLump()
			lump.pieces, lump.trail = fresh.pieces, fresh.trail
			continue
		end
		if lump.goingAt > 0 then
			local left = 1 - (now - lump.goingAt) / lump.goingFor
			if left <= 0 then
				dropLump(lump)
				continue
			end
			for index = 1, lump.used do
				lump.pieces[index].part.Size = lump.full[index] * math.max(left, 0.05)
			end
			continue
		end
		if now - lump.bornAt > GIBS.Lifetime then
			lump.goingAt = now
			lump.goingFor = 2
			continue
		end
		if lump.loose then
			lump.at = body.Position
			if body.AssemblyLinearVelocity.Magnitude >= SETTLE_SPEED then
				lump.stillAt = 0
			elseif lump.stillAt == 0 then
				lump.stillAt = now + SETTLE_TIME
			elseif now >= lump.stillAt then
				lump.loose = false
				body.Anchored = true
				-- It needs no floor under it now, and a solid one would stop rays.
				body.CanCollide = false
				if lump.marks then
					lump.marks = false
					landed(body.Position)
				end
			end
		end
	end
end

--[[ Lets go of what lies on a part that has just broken: it falls to the floor and settles
     there, which is what anybody watching expects of it. ]]
function GoreMeat.release(cframe: CFrame, size: Vector3)
	local half = size * 0.5 + Vector3.one * REST_MARGIN
	for _, slot in lumps.slots do
		local lump = slot :: Lump
		if lump.live and not lump.loose then
			local offset = cframe:PointToObjectSpace(lump.at)
			if
				math.abs(offset.X) <= half.X
				and math.abs(offset.Y) <= half.Y
				and math.abs(offset.Z) <= half.Z
			then
				local body = lump.pieces[1].part
				body.CanCollide = gibGroup() ~= nil
				body.Anchored = false
				lump.loose = true
				lump.stillAt = 0
			end
		end
	end
end

function GoreMeat.empty()
	GorePieces.empty(lumps)
end

function GoreMeat.count(): number
	return GorePieces.count(lumps)
end

function GoreMeat.setStill(value: boolean)
	still = value
end

--[[ Below FULL there is no meat, and what lies there now goes. Its slots stay: GoreController
     decides who throws any, and a server that does not know GORE still counts on these to
     stand in for a body it has hidden. ]]
function GoreMeat.setShare(share: number, full: boolean, particleScale: number)
	particles = particleScale
	GorePieces.setLimit(lumps, math.max(math.floor(lumps.size * share), 2))
	if not full then
		GorePieces.empty(lumps)
	end
end

function GoreMeat.build(parent: Instance, slots: GoreConfig.Slots)
	folder = parent
	detail = slots.Detail
	lumps = GorePieces.ring(slots.Meat, newLump, dropLump)
end

function GoreMeat.fill(): boolean
	return GorePieces.fill(lumps, 1)
end

return GoreMeat
