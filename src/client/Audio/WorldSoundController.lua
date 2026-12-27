--!nonstrict
--[[
	WorldSoundController — a teammate's gun, swing and reload, from where they are.

	The player who made one of those sounds played their own copy on the frame
	they pressed. Everybody else is sent a WorldSound by the server, which decides
	who is in earshot (AudioService:_playExcluding), and this plays it.

	── WHY THE CLIENT MAKES THE EMITTER ────────────────────────────────────────
	The server used to: a part with a Sound in it, inside each listener's
	PlayerGui, the one place it can put an instance for a single player. Roblox's
	reference says in one line that a Sound under any part plays from that part
	and in another that the part has to be in Workspace, so a teammate's rifle may
	have been at full volume with no direction from across the map. Only a second
	player could ever have heard it. A part this client makes in Workspace is a
	place in the world for certain, and it is not two new instances per round fired
	coming over the network either.

	── A FEW EMITTERS, USED AGAIN ──────────────────────────────────────────────
	Ten rounds a second for a whole fight. An emitter is made the first time one is
	needed and kept. Past POOL the one that started longest ago is taken, which is
	the quiet end of an old shot.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local SoundStart = require(Shared.Util.SoundStart)
local Trove = require(Shared.Util.Trove)

local Buses = require(script.Parent.Buses)
local Dull = require(script.Parent.Dull)

local POOL = 24

local EMITTER_SIZE = Vector3.new(0.2, 0.2, 0.2)

--[[ An emitter counts as busy for this long after Play whatever its Sound says:
     a sample still loading does not report itself playing, and two shots in one
     frame must not land on the same emitter. ]]
local JUST_STARTED = 0.2

--[[ One pair of hands is heard to do one thing at a time. A shell ends the one before it over
     HUSH, or a tube being filled is a row of recordings over each other. Two that arrive closer
     than APART were held up on the way and are one. ]]
local HUSH = 0.06
local APART = 0.1

type Emitter = {
	part: BasePart,
	sound: Sound,
	startedAt: number,
	turn: number, -- goes up with every use, so an old fade cannot stop a new sound
	fade: Tween?,
	hands: number?, -- whose reload it is a piece of, while it has not been ended by the next
}

local WorldSoundController = {}

local trove = Trove.new()
local emitters: { Emitter } = {}

local function build(): Emitter
	local part = Instance.new("Part")
	part.Name = "FL_WorldSound"
	part.Size = EMITTER_SIZE
	part.Anchored = true
	part.CanCollide = false
	-- An emitter that answers raycasts would stop the next bullet fired through
	-- the muzzle of the gun it stands in for.
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Locked = true

	local sound = Instance.new("Sound")
	sound.RollOffMode = Enum.RollOffMode.InverseTapered -- as AudioService's own
	sound.PlayOnRemove = false
	sound.Parent = part
	part.Parent = Workspace
	trove:add(part)

	return { part = part, sound = sound, startedAt = 0, turn = 0, fade = nil }
end

--[[ A quiet one already holding this sample, so a held trigger uses what is
     loaded; then any quiet one; then a new one; then the oldest. ]]
local function take(id: string, now: number): Emitter
	local quiet: Emitter? = nil
	local oldest: Emitter? = nil
	for _, emitter in emitters do
		if not emitter.sound.IsPlaying and now - emitter.startedAt > JUST_STARTED then
			if emitter.sound.SoundId == id then
				return emitter
			end
			quiet = quiet or emitter
		end
		if not oldest or emitter.startedAt < oldest.startedAt then
			oldest = emitter
		end
	end
	if quiet then
		return quiet
	end
	if #emitters < POOL then
		local made = build()
		table.insert(emitters, made)
		return made
	end
	return oldest :: Emitter
end

--[[ A trimmed sample (AudioConfig's `trimmed`), cut the way AudioService cuts its
     own: counted in the sample's seconds, a Quad Out fade over the last of them. ]]
local function scheduleCut(emitter: Emitter, length: number, fadeOut: number, pitch: number)
	local fade = math.clamp(fadeOut, 0, length)
	local speed = math.max(pitch, 0.01)
	local turn = emitter.turn
	task.delay((length - fade) / speed, function()
		if emitter.turn ~= turn or not emitter.sound.Parent then
			return
		end
		if fade > 0 then
			local tween = TweenService:Create(
				emitter.sound,
				TweenInfo.new(fade / speed, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Volume = 0 }
			)
			emitter.fade = tween
			tween:Play()
			tween.Completed:Wait()
			if emitter.turn ~= turn then
				return
			end
			emitter.fade = nil
		end
		emitter.sound:Stop()
	end)
end

-- The same piece of the same player's reload again: false when it is not to be heard twice.
local function takesOver(id: string, whose: number, now: number): boolean
	for _, emitter in emitters do
		if emitter.hands == whose and emitter.sound.SoundId == id then
			if now - emitter.startedAt < APART then
				return false
			end
			emitter.hands = nil
			emitter.turn += 1
			if emitter.fade then
				emitter.fade:Cancel()
				emitter.fade = nil
			end
			scheduleCut(emitter, HUSH, HUSH, 1)
		end
	end
	return true
end

--[[
	Plays one sound at one place in the world, for this player only.

	`near` and `far` are the definition's roll-off, sent with it so a teammate's gun
	carries as far here as a sound AudioService puts in the world for everybody.
]]
function WorldSoundController:play(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local id = payload.id
	local position = payload.position
	if typeof(id) ~= "string" or id == "" or typeof(position) ~= "Vector3" then
		return
	end

	local now = os.clock()
	local whose = tonumber(payload.hands)
	if whose and not takesOver(id, whose, now) then
		return
	end
	local emitter = take(id, now)
	emitter.hands = whose
	emitter.turn += 1
	emitter.startedAt = now
	if emitter.fade then
		emitter.fade:Cancel()
		emitter.fade = nil
	end

	local sound = emitter.sound
	local pitch = tonumber(payload.pitch) or 1
	sound:Stop()
	if sound.SoundId ~= id then
		sound.SoundId = id
	end
	--[[ In the group the server's own sounds play through, at the level the server
	     would have given it. This client only stands in for the emitter. ]]
	sound.Volume = (tonumber(payload.volume) or 1) * Buses:join(sound, "World")
	sound.PlaybackSpeed = pitch
	Dull.set(sound, payload.dull == true)
	sound.RollOffMinDistance = tonumber(payload.near) or 12
	sound.RollOffMaxDistance = tonumber(payload.far) or 200
	emitter.part.CFrame = CFrame.new(position)
	sound.TimePosition = 0
	SoundStart.set(sound, payload.from)
	sound:Play()

	local length = tonumber(payload.length)
	if length and length > 0 then
		scheduleCut(emitter, length, tonumber(payload.fadeOut) or 0, pitch)
	end
end

function WorldSoundController:start()
	trove:connect(Remotes.Event.WorldSound.OnClientEvent, function(payload: any)
		self:play(payload)
	end)
end

function WorldSoundController:destroy()
	trove:destroy()
	table.clear(emitters)
end

Registry.register("WorldSoundController", WorldSoundController)

return WorldSoundController
