--!strict
--[[
	HitFeel: your own shot lands when you fire it.

	The flash, the kick and the tracer of a shot have always been there on the frame of the
	press. Everything that says it HIT waited for the server: a tenth of a second on a good
	line, a quarter on a bad one. This screen already works out what each pellet meets, to tell
	the server what it saw (WeaponController's sightings), so WeaponController hands the same
	thing in here, once per shot, and on that very frame

	  a body   gives a small puff (as much as the Teen switch and the GORE setting allow), a thud
	           and a jolt in the part that was hit (InfectedPoseController)
	  a wall   gives its sparks, its hole and its knock (ImpactController)

	── WHAT IT MAY NOT SAY ─────────────────────────────────────────────────────
	That it counted. The marker, the number, the fall, the points and the kill all wait for the
	server's word. A shot it refuses (one in several hundred) leaves a puff behind and no more.

	── THE ECHO ────────────────────────────────────────────────────────────────
	The server sends the same puff, sparks and thud to everybody near, the shooter among them.
	Its GoreEvent, ImpactEffect and HitConfirmed name the shooter and the shot, by the seed of
	the FireWeapon packet, and what was drawn here for that shot is left out. By the shot and
	not by "something a moment ago", so that it goes both ways: when this screen saw a miss and
	the server a hit, or the round met somebody else, nothing was drawn for that and the
	server's does show. A hit is never without anything at all.

	The sounds are the other way round. The server plays them to everybody BUT the shooter, and
	what was not heard as the shot was fired is played here from the server's word.

	The one thing left to guess at is the jolt, because what comes back for that is only the
	body's health: see `struck` in InfectedPoseController.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local HitFeelConfig = require(Shared.Config.HitFeelConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local OWN = HitFeelConfig.Own

local HitFeel = {}

export type BodyHit = {
	model: Model,
	part: BasePart,
	point: Vector3,
	normal: Vector3,
	direction: Vector3,
	pellets: number, -- how many of the shot went into it; the rest is the first one's
}

export type WallHit = {
	instance: BasePart,
	point: Vector3,
	normal: Vector3,
	material: Enum.Material?, -- what the cast said; without it the part's own
}

--[[ One trigger pull as this screen saw it. Kept for OWN.Kept seconds after it is handed in, so
     its tables are not to be used again by whoever made them. ]]
export type Shot = {
	definition: any,
	origin: Vector3,
	seed: number, -- the one in this shot's FireWeapon packet: the server's effects name it
	bodies: { BodyHit },
	walls: { WallHit },
}

local trove = Trove.new()

local drawn: { [number]: Shot } = {} -- by seed
-- The same ones in the order they were fired, each with when: how the old ones are found.
local order: { { seed: number, at: number } } = {}

-- When each sound last began, and what the next one is handed over in.
local heard: { [string]: number } = {}
local sound = { id = "", position = Vector3.zero, volume = 1, pitch = 1, near = 12, far = 200 } :: any

-- ── the sound ───────────────────────────────────────────────────────────────

--[[ One of AudioConfig.Impact at a place in the world, for this player only, the way the server
     would have played it. ]]
function HitFeel.play(name: string, position: Vector3)
	local definition = AudioConfig.Impact[name]
	local player: any = Registry.find("WorldSoundController")
	if not player or not AudioConfig.isConfigured(definition) then
		return
	end
	local now = os.clock()
	if now - (heard[name] or -1) < OWN.Again then
		return
	end
	heard[name] = now
	sound.id = AudioConfig.pickId(definition)
	sound.position = position
	sound.volume = definition.volume or 1
	sound.pitch = definition.pitchMin + (definition.pitchMax - definition.pitchMin) * math.random()
	sound.near = definition.rollOffMin or 12
	sound.far = definition.rollOffMax or 200
	sound.length = definition.length
	sound.fadeOut = definition.fadeOut
	sound.from = definition.from
	player:play(sound)
end

-- ── the shot ────────────────────────────────────────────────────────────────

local function remember(shot: Shot)
	local now = os.clock()
	while order[1] and now - order[1].at > OWN.Kept do
		drawn[order[1].seed] = nil
		table.remove(order, 1)
	end
	drawn[shot.seed] = shot
	table.insert(order, { seed = shot.seed, at = now })
end

--[[ About how much health a hit is worth, as DamageService works it out but for what the player
     has bought. Only ever for how hard a body jolts. ]]
local function worth(definition: any, hit: BodyHit, origin: Vector3): number
	local id = hit.model:GetAttribute(Attributes.Infected.Kind) :: any
	local kind = InfectedConfig.get(id)
	local regions = if kind and InfectedConfig.PeakBosses[id]
		then GameConfig.BossRegionMultipliers
		else GameConfig.HitRegionMultipliers
	return definition.damage
		* hit.pellets
		* (regions[RigUtil.getHitRegion(hit.part)] or 1)
		* WeaponConfig.getFalloffMultiplier(definition, (hit.point - origin).Magnitude)
		* (if kind then kind.damageResistance else 1)
end

--[[ The player here has just fired. Called once per shot, on the frame of it, for a gun whose
     rounds are rays. See Shot for what it is handed. ]]
function HitFeel.landed(shot: Shot)
	local definition = shot.definition
	if not OWN.Enabled or type(shot.seed) ~= "number" or not definition or definition.projectile then
		return
	end
	remember(shot)

	local gore: any = Registry.find("GoreController")
	local poses: any = Registry.find("InfectedPoseController")
	for index, hit in shot.bodies do
		local health = worth(definition, hit, shot.origin)
		--[[ A gun that sets alight draws no blood anywhere, and what it does to a body comes a
		     little at a time: that jolt stays with the fire's. ]]
		if not definition.ignites then
			if gore then
				local humanoid = hit.model:FindFirstChildOfClass("Humanoid")
				local most = if humanoid then math.max(humanoid.MaxHealth, 1) else 100
				gore:hitPuff(hit.point, hit.normal, hit.pellets, health / most)
			end
			if poses then
				poses:struck(hit.model, hit.part, hit.direction, health)
			end
		end
		if index <= OWN.Bodies then
			local head = RigUtil.getHitRegion(hit.part) == Enums.HitRegion.Head
			HitFeel.play(if head then "Bone" else "Flesh", hit.point)
		end
	end

	-- Whether paint sticks to a thing is for the server to say, and the splat with it.
	local impacts: any = if definition.paint then nil else Registry.find("ImpactController")
	if not impacts then
		return
	end
	local damageType = if definition.pellets > 1 then Enums.DamageType.Pellet else Enums.DamageType.Bullet
	for index = 1, math.min(#shot.walls, OWN.Walls) do
		local wall = shot.walls[index]
		local class =
			impacts:land(wall.point, wall.normal, wall.material or wall.instance.Material, damageType)
		HitFeel.play(class, wall.point)
	end
end

-- ── what has been drawn already ─────────────────────────────────────────────

-- Whether an effect the server sent is of a shot fired here.
function HitFeel.isMine(shooter: any): boolean
	local player = Players.LocalPlayer
	return player ~= nil and shooter == player.UserId
end

-- Whether this screen drew the hit of that shot on that body as it was fired.
function HitFeel.drewBody(shooter: any, seed: any, model: any): boolean
	local shot = if HitFeel.isMine(shooter) then drawn[seed] else nil
	if shot then
		for _, hit in shot.bodies do
			if hit.model == model then
				return true
			end
		end
	end
	return false
end

-- Whether it drew a mark of that shot at that place.
function HitFeel.drewWall(shooter: any, seed: any, position: any): boolean
	local shot = if HitFeel.isMine(shooter) then drawn[seed] else nil
	if shot and not shot.definition.paint and typeof(position) == "Vector3" then
		for index = 1, math.min(#shot.walls, OWN.Walls) do
			if (shot.walls[index].point - position).Magnitude < OWN.Near then
				return true
			end
		end
	end
	return false
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function HitFeel:start()
	-- A hit the server saw and this screen did not: its thud comes with the marker.
	trove:connect(Remotes.Event.HitConfirmed.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" or payload.shot == nil or typeof(payload.position) ~= "Vector3" then
			return
		end
		local shot = drawn[payload.shot]
		if shot and #shot.bodies > 0 then
			return
		end
		HitFeel.play(if payload.isHeadshot then "Bone" else "Flesh", payload.position)
	end)
end

function HitFeel:destroy()
	trove:destroy()
	table.clear(drawn)
	table.clear(order)
	table.clear(heard)
end

Registry.register("HitFeel", HitFeel)

return HitFeel
