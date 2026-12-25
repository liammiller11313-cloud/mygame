--!strict
--[[
	Fitted — what was put on a gun at the workbench, in the player's own hands.

	Util/GunParts puts it on, on the fresh copy, before anything of the gun is measured: from then on a
	sight is a place to look through, the front of a suppressor is the muzzle, and a part on a slide runs
	with the slide, all by what the gun says of itself. This file asks for that, and does the two things
	only first person has:

	THE DOT OF A SIGHT. The one modeled in the glass is for everybody else's eyes. Down the sights the
	true mark is the crosshair's to draw (UI/CrosshairController), because a shot goes where the aim is,
	and in a burst that is not the middle of the glass. For as long as that one is up this one is dark.

	THE LASER. It ends where the next shot goes, so it follows the aim and not the gun, which sways. It is
	off while the hands are busy, when running, and with the eye behind a sight of its own.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local GunParts = require(Shared.Util.GunParts)
local GunPieces = require(Shared.Util.GunPieces)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local SmithPieces = require(Shared.Util.SmithPieces)

local LaserSight = require(script.Parent.LaserSight)

local Fitted = {}

-- How far a laser is followed, in studs, and how much of one is seen that ends on nothing.
local REACH, INTO_NOTHING = 220, 30
-- With the gun this far up at the eye, from 0 to 1, a sight of its own is what one looks through.
local AT_THE_SIGHT = 0.4

local player = Players.LocalPlayer
local rays = RaycastUtil.excluding({})
local warned: { [string]: boolean } = {}

local state = {
	dots = {} :: { BasePart },
	dark = false,
	lens = nil :: Attachment?,
	laser = nil :: LaserSight.LaserSight?,
}

function Fitted.clear()
	table.clear(state.dots)
	state.dark = false
	state.lens = nil
	-- It hangs in the model, and goes with it.
	state.laser = nil
end

--[[ On a fresh copy at its full size. A part that cannot be put on costs the part and not the gun: a
     survivor with empty hands is worse than one without a sight. ]]
function Fitted.put(built: Model, weaponId: string, text: string?, tag: string?)
	Fitted.clear()
	local ok, why = pcall(GunParts.fit, built, weaponId, text, tag)
	if not ok and not warned[weaponId] then
		warned[weaponId] = true
		warn(string.format("[Fitted] the %s came up without all of its parts: %s", weaponId, tostring(why)))
	end
	for _, part in built:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute(GunParts.Dot) == true then
			table.insert(state.dots, part)
		end
	end
	-- (A gun of the owner's own takes no parts, and a laser that is only in its numbers comes from the front of it.)
	state.lens = SmithPieces.point(built, SmithPieces.Lens) or SmithPieces.point(built, "Muzzle")
end

--[[ The name on a gun that is otherwise the same. False when it has to be made anew to say so. A gun
     nothing can be put on has no plate, and there is nothing to say. ]]
function Fitted.rename(built: Model, tag: string): boolean
	if built:GetAttribute(GunPieces.Made) ~= true then
		return true
	end
	local retag = (GunParts :: any).retag
	return if typeof(retag) == "function" then retag(built, tag) == true else false
end

local function burns(definition: any, aimed: number, busy: boolean): boolean
	if not definition or definition.laser ~= true or busy then
		return false
	elseif definition.optic and aimed > AT_THE_SIGHT then
		return false
	end
	return Attributes.get(player, Attributes.Player.IsSprinting, false) ~= true
end

--[[ One frame, with the gun where it is. `aimed` is how far it is up at the eye, `marked` whether the
     crosshair draws the dot just now, and `busy` whether the hands are at something else. ]]
function Fitted.step(built: Model, definition: any, aimed: number, marked: boolean, busy: boolean)
	if state.dark ~= marked then
		state.dark = marked
		for _, dot in state.dots do
			dot.LocalTransparencyModifier = if marked then 1 else 0
		end
	end

	local laser = state.laser
	if not burns(definition, aimed, busy) then
		if laser then
			laser:hide()
		end
		return
	end
	local camera = Workspace.CurrentCamera
	local eye = Registry.find("CameraController")
	if not camera or not eye then
		return
	end
	if not laser then
		laser = LaserSight.new(built, LaserSight.Own)
		state.laser = laser
	end
	-- (Its own body moves every frame, and is looked past like the gun.)
	local character = player.Character
	rays.FilterDescendantsInstances = if character then { camera, character } else { camera }
	local aim: CFrame = eye:getAimCFrame()
	local far, hit = RaycastUtil.solidAhead(aim.Position, aim.LookVector, REACH, rays)
	local lens = if state.lens
		then state.lens.WorldPosition
		else (built:GetPivot() * CFrame.new(0, 0, -1)).Position
	local there = aim.Position + aim.LookVector * (far or INTO_NOTHING)
	if laser then
		laser:show(lens, there, if hit then hit.Normal else nil, camera.CFrame.Position)
	end
end

return Fitted
