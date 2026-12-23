--!strict
--[[
	SlideTackle — the Commons a slide goes through, as its own player sees it.

	Zombies and survivors stop each other, so a slide into a crowd would end at the
	first of them. This looks down the line the slide is on, picks the Commons standing
	on it, never more than GameConfig.Slide.TackleMax in one slide, and tells the server
	who they are. MeleeService:tackle looks at each and knocks them aside the way a
	shove does.

	That takes a round trip, and a slide is on them sooner than that. So it looks as far
	ahead as the slide will have got by then, up to TackleReach; and until they have been
	knocked clear the two bodies pass through each other, on this machine only. Theirs
	goes into the group a pinning Hunter has (Pinner), which meets no survivor and stops
	every shot.

	Anything bigger than a Common is not looked at, and neither is the fifth one. Those
	are run into, and that is the end of the slide. A Tank is too tall to be run into, so
	SlideController ends it at his feet, and it looks no further than that.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)

local IA = Attributes.Infected
local SLIDE = GameConfig.Slide

local OWN_GROUP = "Infected"
local PASSING = "Pinner"

-- A body on another floor is on another line.
local TALL = 4
--[[ Clear of them, once this far apart from middle to middle. And no body is left
     passing through people for longer than PASS_TIME, whatever became of the knock. ]]
local CLEAR = 4.5
local PASS_TIME = 1.5
--[[ What going through one feels like: a knock, down and away from the side it was
     on, in degrees, and how fast it settles. SCREEN SHAKE has the last word on it. ]]
local BUMP = Vector3.new(-0.9, 0, 1.3)
local BUMP_DECAY = 11

type Struck = { model: Model, root: BasePart, parts: { BasePart }, ends: number, felt: boolean }

local SlideTackle = {}

local struck: { Struck } = {}
local seen: { [Model]: boolean } = {} -- the ones this slide has been through
local left = 0 -- how many more it may
local line: Vector3? = nil -- the way the slide is going, while there is one

function SlideTackle.start()
	table.clear(seen)
	left = SLIDE.TackleMax
end

function SlideTackle.over()
	left = 0
	line = nil
end

-- Where `at` lies from the slide: how far along its line, and how far off it, right being more than 0.
local function lie(from: Vector3, at: Vector3, heading: Vector3): (number, number)
	local x, z = at.X - from.X, at.Z - from.Z
	return x * heading.X + z * heading.Z, z * heading.X - x * heading.Z
end

local function bump(across: number)
	local camera = Registry.find("CameraController")
	if camera and typeof(camera.impulse) == "function" then
		camera:impulse(nil, Vector3.new(BUMP.X, BUMP.Y, if across > 0 then BUMP.Z else -BUMP.Z), BUMP_DECAY)
	end
end

local function letThrough(model: Model, root: BasePart)
	local parts = {}
	for _, part in RigUtil.getBodyParts(model) do
		if part.CollisionGroup == OWN_GROUP then
			part.CollisionGroup = PASSING
			table.insert(parts, part)
		end
	end
	table.insert(struck, {
		model = model,
		root = root,
		parts = parts,
		ends = os.clock() + PASS_TIME,
		felt = false,
	})
end

--[[ One frame of a slide. `ahead` is how far off to look, in studs. ]]
function SlideTackle.step(root: BasePart, heading: Vector3, ahead: number)
	line = heading
	local horde = if left > 0 then Workspace:FindFirstChild("Infected") else nil
	if not horde then
		return
	end
	local from = root.Position
	local reach = math.min(ahead, SLIDE.TackleReach)
	local found: { { model: Model, root: BasePart, along: number } }? = nil
	for _, model in horde:GetChildren() do
		if
			not model:IsA("Model")
			or seen[model]
			or model:GetAttribute(IA.Kind) ~= Enums.Infected.Common
			or model:GetAttribute(IA.IsDead) == true
		then
			continue
		end
		local other = model:FindFirstChild("HumanoidRootPart")
		if not other or not other:IsA("BasePart") or math.abs(other.Position.Y - from.Y) > TALL then
			continue
		end
		local along, across = lie(from, other.Position, heading)
		if along > 0 and along <= reach and math.abs(across) <= SLIDE.TackleWidth then
			found = found or {}
			table.insert(found :: any, { model = model, root = other, along = along })
		end
	end
	if not found then
		return
	end

	-- The nearest first: with one left to spend, it is the one that would stop them.
	table.sort(found, function(a, b)
		return a.along < b.along
	end)
	local told: { Model } = {}
	for index = 1, math.min(#found, left) do
		local row = found[index]
		seen[row.model] = true
		letThrough(row.model, row.root)
		table.insert(told, row.model)
	end
	left -= #told
	Remotes.Event.SlideTackle:FireServer(told)
end

--[[ Every frame, slide or no slide: gives bodies back what they had, as soon as they
     are clear of ours. Only what is still as it was left here: a zombie that died in
     the meantime is a corpse, and the server has put it with the corpses. ]]
function SlideTackle.tidy(root: BasePart?, now: number)
	for index = #struck, 1, -1 do
		local row = struck[index]
		local clear = now >= row.ends or not root or not row.root.Parent
		if root and not clear then
			local heading = line
			local gap = row.root.Position - root.Position
			local apart = math.sqrt(gap.X * gap.X + gap.Z * gap.Z)
			if heading then
				local along, across = lie(root.Position, row.root.Position, heading)
				-- Still in front of them, so still to come.
				clear = apart > CLEAR and along < 0
				if along < 1.5 and not row.felt then
					row.felt = true
					if apart < CLEAR then
						bump(across)
					end
				end
			else
				clear = apart > CLEAR
			end
		end
		if clear then
			table.remove(struck, index)
			for _, part in row.parts do
				if part.CollisionGroup == PASSING then
					part.CollisionGroup = OWN_GROUP
				end
			end
		end
	end
end

return SlideTackle
