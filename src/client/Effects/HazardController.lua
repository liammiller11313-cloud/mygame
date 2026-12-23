--!strict
--[[
	HazardController — what moves about a hazard on the floor and only a screen can
	move smoothly: a Spitter's glob on its way down, its pool simmering, and a
	Bacteria Monster's colony throbbing.

	None of it is where the hazard IS. The pool and the colony are parts the
	server lays, measures from and takes away, and nothing here touches their
	discs, their places or their lives. Switch this file off and the same people
	are burned at the same moment in the same circle.

	── THE GLOB ────────────────────────────────────────────────────────────────
	The server hangs a marker in the Spitter's mouth a third of a second before
	the pool appears (Specials/Spew) and says on it after whom. From there this
	is on its own: a glob and a tail on an arc, steered at that survivor's feet
	as they move, because the pool is laid where they stand at the end and not
	where they stood at the start.

	Where that is, nobody knows until it happens. So the glob is held just short
	of the floor until the marker says where the pool lies, and only then comes
	down, on that spot. A marker that goes without saying it was cut short, by a
	shove or a bullet or its target leaving, and the glob goes on the same frame.

	Both arrive late by the same trip over the network, so they still arrive a
	third of a second apart, and the glob comes down as the pool appears
	whatever the player's connection is like.

	── WHAT IT COSTS ───────────────────────────────────────────────────────────
	Nothing while no acid is in the air: the frame loop is connected by the first
	marker and disconnected by the last glob. In flight it is five parts, the four
	beams that join them and one thin emitter for a third of a second, every
	thirteen seconds a Spitter lives.
	The bubbles and the blisters are tweens, which the engine runs, and they end
	with what they are on: eight for a pool, three for a colony.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)

local SPIT = Attributes.Spit

-- An engine texture: it ships with every client and cannot fail to load.
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

-- The pool's own film (server Assets/PuddleModel), and what a beam of it looks
-- like: Neon shows brighter than the color it is given, and a beam does not.
local BRIGHT = Color3.fromRGB(138, 166, 46)
local BRIGHT_BEAM = Color3.fromRGB(178, 212, 60)

--[[ The glob: how far across each ball of it is and how far it hangs behind the
     first one. A beam as wide as the balls joins each to the next, so all of it
     is one thing with a tail, drawn out along the arc. ]]
local GLOB = {
	{ across = 1.8, behind = 0 },
	{ across = 1.5, behind = 1 },
	{ across = 1.05, behind = 2.3 },
	{ across = 0.6, behind = 4.2 },
	{ across = 0.25, behind = 6.6 },
}

-- From the front of it to the last drop behind.
local TAIL = GLOB[#GLOB].behind

--[[ How much of the way it goes on its own, how gently it stops there, and how
     long the rest takes once there is somewhere to land. It is an arc, so at
     nine tenths of the way it is still a stud or two up. The tail follows it
     down, so there is something to see for a frame or two more. ]]
local HELD = 0.93
local EASE = 0.12
local LANDING_SECONDS = 0.05

-- How high it is thrown for how far, and the least and the most of it.
local RISE = 0.1
local RISE_LEAST, RISE_MOST = 1, 8

-- From a survivor's root to the floor under their boots.
local FEET = Vector3.new(0, -3, 0)

--[[ A pool's bubbles: how much one swells, how long that takes, and how long to
     keep at it, which is the pool's life and a little over. ]]
local SWELL = 1.28
local SWELL_SECONDS = NumberRange.new(0.6, 1.3)
local SIMMER_SECONDS = 10

--[[ A colony's blisters: how long the light in them takes to sink and how far, all
     of them together, because it is one thing and it is alive. For a colony's
     life and a little over. It has no tag of its own (the server asks nobody
     about it), so it is known by the name it has in Workspace. ]]
local COLONY = "FL_Bacteria"
local THROB_SECONDS = 1.1
local THROB_DIM = 0.55
local THROB_FOR = 36

local HazardController = {}

local trove = Trove.new()
local random = Random.new()
local folder: Folder?

type Flight = {
	target: Player?,
	from: Vector3,
	to: Vector3,
	rise: number,
	seconds: number,
	-- 0 at the mouth, 1 on the floor, and past it until the tail is down too.
	flown: number,
	-- Shares a second once it may land, and whether the first of it has.
	landing: number?,
	down: boolean,
	pieces: { BasePart },
	nozzle: BasePart,
	steam: ParticleEmitter,
}

local flights: { [Attachment]: Flight } = {}
local stepping: RBXScriptConnection? = nil

local function decorate(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = folder
end

local function keys(...: { number }): NumberSequence
	local points = {}
	for _, key in { ... } do
		table.insert(points, NumberSequenceKeypoint.new(key[1], key[2]))
	end
	return NumberSequence.new(points)
end

local function nozzleAt(name: string, position: Vector3): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(0.4, 0.4, 0.4)
	part.Transparency = 1
	part.CFrame = CFrame.new(position)
	decorate(part)
	return part
end

-- ── the glob ────────────────────────────────────────────────────────────────

local function feetOf(player: Player?): Vector3?
	local character = if player then player.Character else nil
	local root = if character then RigUtil.getRoot(character) else nil
	return if root then root.Position + FEET else nil
end

local function pointAt(flight: Flight, share: number): Vector3
	return flight.from:Lerp(flight.to, share) + Vector3.new(0, flight.rise * 4 * share * (1 - share), 0)
end

local function pose(flight: Flight)
	local length = math.max((flight.to - flight.from).Magnitude, 1)
	for index, row in GLOB do
		local piece = flight.pieces[index]
		local share = math.clamp(flight.flown - row.behind / length, 0, 1)
		local at = pointAt(flight, share)
		local along = pointAt(flight, share + 0.02) - pointAt(flight, share - 0.02)
		if along.Magnitude > 0.001 then
			piece.CFrame = CFrame.lookAt(at, at + along)
		else
			piece.CFrame = CFrame.new(at)
		end
	end
	flight.nozzle.CFrame = flight.pieces[1].CFrame
end

--[[ Off this screen. The steam it left behind is allowed to finish; the rest
     goes now. ]]
local function retire(flight: Flight)
	for _, piece in flight.pieces do
		piece:Destroy()
	end
	flight.steam.Enabled = false
	Debris:AddItem(flight.nozzle, 0.7)
end

-- Where it came down: a few drops thrown up and gone in half a second.
local function splash(at: Vector3)
	local nozzle = nozzleAt("FL_SpitSplash", at + Vector3.new(0, 0.3, 0))
	local drops = Instance.new("ParticleEmitter")
	drops.Name = "Drops"
	drops.Texture = SMOKE_TEXTURE
	drops.Color = ColorSequence.new(BRIGHT)
	drops.Size = keys({ 0, 0.8 }, { 1, 0.25 })
	drops.Transparency = keys({ 0, 0 }, { 0.7, 0.15 }, { 1, 1 })
	drops.Lifetime = NumberRange.new(0.3, 0.5)
	drops.Speed = NumberRange.new(9, 22)
	drops.SpreadAngle = Vector2.new(65, 65)
	drops.Acceleration = Vector3.new(0, -60, 0)
	drops.LightEmission = 0.4
	drops.LightInfluence = 0.4
	drops.Rate = 260
	drops.Parent = nozzle
	task.delay(0.07, function()
		drops.Enabled = false
	end)
	Debris:AddItem(nozzle, 0.8)
end

local function step(delta: number)
	-- The server's own clock is stopped, so the pool is not coming either.
	if Workspace:GetAttribute(Attributes.Game.Paused) == true then
		return
	end
	for marker, flight in flights do
		-- Asked before whether it is still there: it can be told and gone in one frame.
		local landed = marker:GetAttribute(SPIT.Landed)
		if typeof(landed) == "Vector3" then
			flight.landing = flight.landing
				or math.max((1 - flight.flown) / LANDING_SECONDS, 1 / flight.seconds)
			flight.to = landed
		elseif not marker:IsDescendantOf(Workspace) then
			flights[marker] = nil
			retire(flight)
			continue
		else
			flight.to = feetOf(flight.target) or flight.to
		end

		if flight.landing then
			flight.flown += delta * flight.landing
		else
			local room = math.clamp((HELD - flight.flown) / EASE, 0, 1)
			flight.flown = math.min(HELD, flight.flown + delta / flight.seconds * room)
		end
		pose(flight)

		if flight.flown >= 1 and not flight.down then
			flight.down = true
			splash(flight.to)
		end
		if flight.flown >= 1 + TAIL / math.max((flight.to - flight.from).Magnitude, 1) then
			flights[marker] = nil
			retire(flight)
		end
	end

	if next(flights) == nil and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

local function launch(marker: Instance)
	if not marker:IsA("Attachment") or flights[marker] or not folder then
		return
	end
	local id = marker:GetAttribute(SPIT.Target)
	local target = if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
	local from = marker.WorldPosition
	local to = feetOf(target)
	if not to then
		return
	end
	local seconds = marker:GetAttribute(SPIT.Flight)

	local pieces = {}
	local ahead: Attachment? = nil
	for index, row in GLOB do
		local piece = Instance.new("Part")
		piece.Name = "FL_SpitGlob"
		piece.Shape = Enum.PartType.Ball
		piece.Size = Vector3.one * row.across
		piece.Color = BRIGHT
		piece.Material = Enum.Material.Neon
		local middle = Instance.new("Attachment")
		middle.Parent = piece
		if ahead then
			local join = Instance.new("Beam")
			join.Attachment0 = ahead
			join.Attachment1 = middle
			join.Width0 = GLOB[index - 1].across
			join.Width1 = row.across
			join.Color = ColorSequence.new(BRIGHT_BEAM)
			join.Transparency = NumberSequence.new(0)
			join.LightInfluence = 0
			join.FaceCamera = true
			join.Segments = 1
			join.Parent = piece
		end
		ahead = middle
		decorate(piece)
		pieces[index] = piece
	end

	local nozzle = nozzleAt("FL_SpitSteam", from)
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "Steam"
	steam.Texture = SMOKE_TEXTURE
	steam.Color = ColorSequence.new(Color3.fromRGB(196, 214, 118))
	steam.Size = keys({ 0, 0.7 }, { 1, 1.7 })
	steam.Transparency = keys({ 0, 0.55 }, { 1, 1 })
	steam.Lifetime = NumberRange.new(0.3, 0.5)
	steam.Speed = NumberRange.new(0, 1)
	steam.Rate = 45
	steam.LightEmission = 0.35
	steam.LightInfluence = 0.4
	steam.Parent = nozzle

	local flight: Flight = {
		target = target,
		from = from,
		to = to,
		rise = math.clamp((to - from).Magnitude * RISE, RISE_LEAST, RISE_MOST),
		seconds = if typeof(seconds) == "number" then math.max(seconds, 0.05) else 0.33,
		flown = 0,
		landing = nil,
		down = false,
		pieces = pieces,
		nozzle = nozzle,
		steam = steam,
	}
	flights[marker] = flight
	pose(flight)
	if not stepping then
		stepping = RunService.RenderStepped:Connect(step)
	end
end

-- ── what lies on the floor ──────────────────────────────────────────────────

-- The disc can be told of before the parts laid on it have come.
local function eachOn(disc: Instance, answer: (Instance) -> ())
	disc.ChildAdded:Connect(answer)
	for _, child in disc:GetChildren() do
		answer(child)
	end
end

--[[ Bubbles swell and sink, each in its own time. It is the part of the acid that
     moves on a screen with the color taken out. ]]
local function simmer(disc: Instance)
	local function swell(child: Instance)
		if child.Name ~= "Bubble" or not child:IsA("BasePart") then
			return
		end
		local seconds = random:NextNumber(SWELL_SECONDS.Min, SWELL_SECONDS.Max)
		local info = TweenInfo.new(
			seconds,
			Enum.EasingStyle.Sine,
			Enum.EasingDirection.InOut,
			math.ceil(SIMMER_SECONDS / (seconds * 2)),
			true
		)
		TweenService:Create(child, info, { Size = child.Size * SWELL }):Play()
	end
	eachOn(disc, swell)
end

--[[ The light under a blister's skin sinks and comes back. Only its color, which
     the server gives it once: its size and its place are the server's to move
     for as long as the colony grows. ]]
local function throb(disc: Instance)
	if disc.Name ~= COLONY then
		return
	end
	local info = TweenInfo.new(
		THROB_SECONDS,
		Enum.EasingStyle.Sine,
		Enum.EasingDirection.InOut,
		math.ceil(THROB_FOR / (THROB_SECONDS * 2)),
		true
	)
	eachOn(disc, function(child: Instance)
		if child.Name == "Blister" and child:IsA("BasePart") and child.Material == Enum.Material.Neon then
			local sunk = child.Color:Lerp(Color3.new(0, 0, 0), THROB_DIM)
			TweenService:Create(child, info, { Color = sunk }):Play()
		end
	end)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

local function follow(tag: string, answer: (Instance) -> ())
	trove:connect(CollectionService:GetInstanceAddedSignal(tag), answer)
	for _, instance in CollectionService:GetTagged(tag) do
		answer(instance)
	end
end

function HazardController:init()
	local made = Instance.new("Folder")
	made.Name = "FL_HazardEffects"
	made.Parent = Workspace
	trove:add(made)
	folder = made
end

function HazardController:start()
	follow(Attributes.SpitTag, launch)
	follow(InfectedConfig.HazardTag, simmer)
	trove:connect(Workspace.ChildAdded, throb)
	for _, child in Workspace:GetChildren() do
		throb(child)
	end
end

function HazardController:destroy()
	if stepping then
		stepping:Disconnect()
		stepping = nil
	end
	table.clear(flights)
	trove:destroy()
	folder = nil
end

Registry.register("HazardController", HazardController)

return HazardController
