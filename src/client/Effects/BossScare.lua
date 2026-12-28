--!nonstrict
--[[
	BossScare — you turn a corner and he is there.

	The owner found a sound for that moment for their Bacteria Monster. It is not the
	monster's voice, which everybody hears from where he stands. It is what happens to one
	player, on their own screen, who has him in front of them and did not a moment ago: the
	sound is played flat, as music is, and the view starts.

	── WHEN ────────────────────────────────────────────────────────────────────
	  the first time   somebody meets this one: in the picture and in clear sight, no
	                   further than FIRST. Whoever has watched him come from the far end of a
	                   hall is not surprised by him, and is spared it
	  again            when he was out of their sight for LOST seconds and then stands no
	                   further than AGAIN from them, and never twice within GAP. Fright wears
	                   out, and in a long fight he is in the picture most of the time

	Nobody who is down, held or dead is frightened on top of it, nobody who sits in the
	menu, and nobody who is being shown a film.

	── WHO DECIDES ─────────────────────────────────────────────────────────────
	This screen alone. What is in somebody's picture is nothing the server knows, and nothing
	comes of it: no damage, no score, and nobody else hears it. It asks a few times a second,
	and only while such a monster lives.

	SCREEN SHAKE and REDUCE MOTION keep the view still (CameraController sees to that). The
	sound is on SOUND EFFECTS like every other sound of this client's own.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)

local SoundCut = require(script.Parent.Parent.Audio.SoundCut)

local IA = Attributes.Infected
local PA = Attributes.Player

-- Who frightens, and with what.
local SCARES = {
	[Enums.Infected.BacteriaMonster] = AudioConfig.Infected.BacteriaScare,
}

-- Studs from the eye, and seconds.
local FIRST = 75
local AGAIN = 35
local LOST = 12
local GAP = 40
-- Out of sight for less than this, round a pillar or behind a friend, and he was there all along.
local BLINK = 3
-- And from this far off nobody can say they saw him.
local FAR = 220

local LOOK_EVERY = 0.15
local FIND_EVERY = 1

-- What the view does with it: up and back, as a head does, and a shiver.
local START_BACK = Vector3.new(0, 0.12, 0.5)
local START_UP = Vector3.new(3.2, 1.4, 1.2)
local START_DECAY = 9
local START_TRAUMA = 0.42

local player = Players.LocalPlayer

type Met = { seenAt: number, scared: boolean }

local BossScare = {}

local trove = Trove.new()
local bodies: { [Model]: any } = {} -- each living one, and its sound's row
local met: { [Model]: Met } = setmetatable({} :: any, { __mode = "k" })
local lookIn, findIn = 0, 0
local lastScareAt = -math.huge
local sound: Sound? = nil

local function find()
	table.clear(bodies)
	local folder = Workspace:FindFirstChild("Infected")
	if not folder then
		return
	end
	for _, child in folder:GetChildren() do
		local row = SCARES[child:GetAttribute(IA.Kind) or ""]
		if row and child:IsA("Model") and RigUtil.isAlive(child) then
			bodies[child] = row
		end
	end
end

--[[ How far from the eye he is when he can be seen: some of him in the picture, with nothing in between. Nil when he
     cannot. The horde and the team are looked past: whoever stands in front of him does not hide him. ]]
local function sighted(model: Model, camera: Camera): number?
	local root = RigUtil.getRoot(model)
	if not root then
		return nil
	end
	local eye = camera.CFrame.Position
	local distance = (root.Position - eye).Magnitude
	if distance > FAR then
		return nil
	end
	local through = { Workspace:FindFirstChild("Infected") or model }
	for _, somebody in Players:GetPlayers() do
		if somebody.Character then
			table.insert(through, somebody.Character)
		end
	end
	for _, part in { model:FindFirstChild("Head"), root } do
		if part:IsA("BasePart") then
			local _, inPicture = camera:WorldToViewportPoint(part.Position)
			if inPicture and RaycastUtil.hasLineOfSight(eye, part.Position, through) then
				return distance
			end
		end
	end
	return nil
end

local function canBeFrightened(): boolean
	if
		Attributes.get(player, PA.State, "") ~= Enums.SurvivorState.Healthy
		or Attributes.get(player, PA.PinnedBy, "") ~= ""
	then
		return false
	end
	local menu = Registry.find("MainMenuController")
	if menu and menu:isOpen() then
		return false
	end
	local film = Registry.find("CutsceneController")
	return not (film and film:isRunning())
end

local function scare(row: any)
	if AudioConfig.isConfigured(row) then
		if not sound or not sound.Parent then
			sound = trove:add(Instance.new("Sound"))
			sound.Name = "FL_Scare"
			sound.Parent = SoundService
		end
		sound.SoundId = AudioConfig.pickId(row)
		sound.Volume = row.volume
		sound.PlaybackSpeed = row.pitchMin
		SoundCut.set(sound, row, row.pitchMin)
		sound:Play()
	end
	local camera = Registry.find("CameraController")
	if camera then
		camera:impulse(START_BACK, START_UP, START_DECAY)
		camera:addTrauma(START_TRAUMA)
	end
end

local function look(now: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	for model, row in bodies do
		if not model.Parent or not RigUtil.isAlive(model) then
			bodies[model] = nil
			continue
		end
		local distance = sighted(model, camera)
		if not distance then
			continue
		end
		local known = met[model]
		local away = if known then now - known.seenAt else math.huge
		local due = if known and known.scared
			then away >= LOST and distance <= AGAIN and now - lastScareAt >= GAP
			else away >= BLINK and distance <= FIRST
		if due and canBeFrightened() then
			met[model] = { seenAt = now, scared = true }
			lastScareAt = now
			scare(row)
		else
			met[model] = { seenAt = now, scared = known ~= nil and known.scared }
		end
	end
end

function BossScare:start()
	trove:connect(RunService.Heartbeat, function(dt: number)
		findIn -= dt
		if findIn <= 0 then
			findIn = FIND_EVERY
			find()
		end
		if next(bodies) == nil then
			return
		end
		lookIn -= dt
		if lookIn <= 0 then
			lookIn = LOOK_EVERY
			look(os.clock())
		end
	end)
end

function BossScare:destroy()
	trove:clean()
	table.clear(bodies)
	sound = nil
end

Registry.register("BossScare", BossScare)

return BossScare
