--!strict
--[[
	TeamLasers — the lasers under the guns of everybody else, on this player's screen.

	Whose gun has one is in what the server says of them: the line of the build is an attribute, like the
	gun's id. So nothing is sent for it, and one who joins late sees them at once.

	Cheap, because there can be seven: a cast each some fifteen times a second and none beyond FAR, two
	steps of line at the lens and the dot. The gun moves with the arm of whoever holds it, so the lens end
	of the line is set every frame.

	NEVER IN ANYBODY'S EYES. One that points at this player's own view is not drawn at all, neither the
	line nor a dot in front of their face.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GunBuild = require(Shared.Util.GunBuild)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local SmithPieces = require(Shared.Util.SmithPieces)

local LaserSight = require(script.Parent.Parent.Weapon.Guns.LaserSight)

local TeamLasers = {}

local LA, PA = Attributes.Loadout, Attributes.Player
local STATE = Enums.SurvivorState

local HANDS = "FL_CarriedHands" -- CarryVisualService's
local EVERY = 1 / 15
local FAR, REACH = 110, 160
-- How much of the line is seen, in studs, from the lens on.
local LONG = 5
-- A line that comes nearer than this to the way back to the eye, as a cosine, is one that shines into it.
local INTO_THE_EYE = math.cos(math.rad(9))
local NEAR_THE_EYE = 5

type Entry = {
	laser: LaserSight.LaserSight,
	mount: Instance?,
	lens: Attachment?,
	muzzle: Attachment?,
	-- What the line was when it was last looked up, and whether that gun has one.
	line: string,
	has: boolean,
	there: Vector3,
	normal: Vector3?,
}

local entries: { [Player]: Entry } = {}
local rays = RaycastUtil.excluding({})
local nextAt = 0

-- The gun in their hands as the server has it, by its line, or "".
local function lineOf(other: Player): string
	local slot = other:GetAttribute(LA.ActiveSlot)
	local name = if slot == Enums.Slot.Primary
		then LA.PrimaryBuild
		elseif slot == Enums.Slot.Secondary then LA.SecondaryBuild
		else nil
	local line = if name then other:GetAttribute(name) else nil
	return if typeof(line) == "string" then line else ""
end

local function has(line: string): boolean
	local weaponId = string.match(line, "^(%w+)|.")
	local definition: any = if weaponId then GunBuild.definition(weaponId, line) else nil
	return definition ~= nil and definition.laser == true
end

local function isBusy(other: Player): boolean
	local state = other:GetAttribute(PA.State)
	return (state ~= STATE.Healthy and state ~= STATE.Hurt)
		or other:GetAttribute(LA.IsReloading) == true
		or other:GetAttribute(PA.IsSprinting) == true
		or other:GetAttribute(PA.IsWalrus) == true
		or other:GetAttribute(PA.ManningTurret) == true
		-- (Their gun is out of sight then: Effects/HealProps.)
		or (other:GetAttribute(PA.Healing) or "") ~= ""
end

local function drop(other: Player)
	local entry = entries[other]
	if entry then
		entry.laser:destroy()
		entries[other] = nil
	end
end

-- Where one ends now. False when it is not to be seen.
local function look(other: Player, entry: Entry, eye: Vector3): boolean
	local character = other.Character
	local mount = character and character:FindFirstChild(HANDS)
	if not character or not mount then
		return false
	end
	if mount ~= entry.mount or not entry.lens or not entry.lens.Parent then
		entry.mount = mount
		entry.lens = SmithPieces.point(mount, SmithPieces.Lens)
		entry.muzzle = SmithPieces.point(mount, "Muzzle")
	end
	local lens, muzzle = entry.lens, entry.muzzle
	if not lens or not muzzle then
		return false
	end
	local from = lens.WorldPosition
	if (from - eye).Magnitude > FAR then
		return false
	end
	-- (The front of the gun says which way it points. The lens has a frame of its own maker's.)
	local way = muzzle.WorldCFrame.LookVector
	rays.FilterDescendantsInstances = { character }
	local far, hit = RaycastUtil.solidAhead(from, way, REACH, rays)
	entry.there = from + way * (far or REACH)
	entry.normal = if hit then hit.Normal else nil
	local back = eye - from
	if back.Magnitude > 1e-3 and way:Dot(back.Unit) > INTO_THE_EYE then
		return false
	end
	return not hit or (entry.there - eye).Magnitude > NEAR_THE_EYE
end

--[[ Once a frame, from Effects/ImpactController. `folder` is where they are kept, and `on` is false while
     effects are switched off. ]]
function TeamLasers.step(folder: Instance, now: number, on: boolean)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	if now >= nextAt then
		nextAt = now + EVERY
		for _, other in Players:GetPlayers() do
			if other == Players.LocalPlayer then
				continue
			end
			local line = lineOf(other)
			local entry = entries[other]
			if not entry then
				if not has(line) then
					continue
				end
				entry = {
					laser = LaserSight.new(folder, LaserSight.Theirs),
					mount = nil,
					lens = nil,
					muzzle = nil,
					line = line,
					has = true,
					there = Vector3.zero,
					normal = nil,
				}
				entries[other] = entry
			elseif entry.line ~= line then
				entry.line = line
				entry.has = has(line)
			end
			if on and entry.has and not isBusy(other) and look(other, entry, eye) then
				entry.laser.shown = true
			else
				entry.laser:hide()
			end
		end
	end
	for _, entry in entries do
		if entry.laser.shown then
			local lens = entry.lens
			if lens and lens.Parent then
				entry.laser:show(lens.WorldPosition, entry.there, entry.normal, eye, LONG)
			else
				entry.laser:hide()
			end
		end
	end
end

function TeamLasers.leave(other: Player)
	drop(other)
end

function TeamLasers.clear()
	for other in entries do
		drop(other)
	end
end

return TeamLasers
