--!nonstrict
--[[
	HealProps — what a teammate who is healing has round them: the kit open on the floor,
	the roll in the hand, and the bandage growing on the arm.

	SurvivorPoseController poses the body (HealKneel, HealStand, HealFriend); this has the
	things. Both read the same two attributes the server writes (Healing, HealSeconds) and
	count the seconds for themselves, so nothing goes over the network for either.

	  * The kit on their back or in their hands is hidden while the one on the floor is
	    there, on this screen only, and with it whatever weapon they hold: both hands are
	    busy. The server's models are not touched, so everything is back where it was the
	    moment it is over, whichever way it ends.
	  * The kit stands to the right of where they knelt. Somebody who walks off while they
	    wrap leaves nothing behind: it is picked up when they are a few steps away.
	  * The bandage on the arm is a band for every turn, where the turns are in their own
	    hands' picture (Weapon/HealPose), and it goes with the kit. On a friend's medkit
	    there is the roll and no band: it goes on somebody else.

	Everybody else's body, never the player's own, which is first person (HealHands).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local HealPose = require(script.Parent.Parent.Weapon.HealPose)
local KitModel = require(script.Parent.Parent.Weapon.KitModel)

local PA = Attributes.Player
local STATE = Enums.SurvivorState

local KIT_WIDE = 1.5
-- To the right of the root and in front of it, and how far off it may be before it goes.
local BESIDE = Vector3.new(1.9, 0, -1.3)
local LEFT_BEHIND = 6
-- Farther off than this from the camera nobody can see what is in a hand.
local FAR = 140
-- How much wider than the arm a band is, and how wide along it.
local PROUD, BAND = 0.07, 0.15
local HOLD = { "FL_CarriedBack", "FL_CarriedHands" }

local me = Players.LocalPlayer
local trove = Trove.new()

local HealProps = {}

type Props = {
	player: Player,
	character: Model,
	since: number,
	seconds: number,
	friend: boolean,
	folder: Folder,
	kit: any,
	kitAt: CFrame?,
	roll: BasePart,
	bands: { BasePart },
	hidden: { [Instance]: any },
}

local props: { [Player]: Props } = {}

local function release(entry: Props)
	for item, was in entry.hidden do
		if item:IsA("Light") or item:IsA("SurfaceGui") then
			(item :: any).Enabled = was
		else
			(item :: any).Transparency = was
		end
	end
	entry.folder:Destroy()
	props[entry.player] = nil
end

--[[ By Transparency and not LocalTransparencyModifier, which could not be relied on for
     somebody else's body (SurvivorPoseController's applyEffects). Looked for again as it
     goes on, because the server may put another weapon in the hands meanwhile. ]]
local function hide(entry: Props)
	local function away(item: Instance)
		if entry.hidden[item] ~= nil then
			return
		end
		if item:IsA("BasePart") or item:IsA("Decal") then
			entry.hidden[item] = item.Transparency
			item.Transparency = 1
		elseif item:IsA("Light") or item:IsA("SurfaceGui") then
			-- (The name on a gun is a SurfaceGui, and one of those does not go with its part.)
			local shown = item :: any
			entry.hidden[item] = shown.Enabled
			shown.Enabled = false
		end
	end
	for _, child in entry.character:GetChildren() do
		if child:IsA("Tool") or table.find(HOLD, child.Name) then
			for _, item in child:GetDescendants() do
				away(item)
			end
		end
	end
end

local function begin(player: Player, character: Model)
	local folder = Instance.new("Folder")
	folder.Name = "FL_HealProps"
	folder.Parent = Workspace
	local friend = player:GetAttribute(PA.Healing) == "Friend"
	local kit = KitModel.new(KIT_WIDE)
	kit:takeRoll(false)
	local roll = KitModel.part(folder, "Roll", Vector3.one, KitModel.Gauze, nil, Enum.PartType.Cylinder)
	roll.Transparency = 1
	local bands = {}
	if not friend then
		for index = 1, HealPose.Turns do
			bands[index] = KitModel.part(folder, "Band", Vector3.one, KitModel.Gauze)
			bands[index].Transparency = 1
		end
	end
	props[player] = {
		player = player,
		character = character,
		since = os.clock(),
		seconds = math.max(tonumber(player:GetAttribute(PA.HealSeconds)) or 5, 0.05),
		friend = friend,
		folder = folder,
		kit = kit,
		kitAt = nil,
		roll = roll,
		bands = bands,
		hidden = {},
	}
end

--[[ The floor beside them, or nil where there is none within a step up or down. ]]
local function floorBeside(entry: Props, root: BasePart): CFrame?
	local at = root.CFrame * BESIDE
	-- The floor, and not somebody who stands on it.
	local bodies: { Instance } = { entry.folder }
	local infected = Workspace:FindFirstChild("Infected")
	if infected then
		table.insert(bodies, infected)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(bodies, player.Character)
		end
	end
	local found = Workspace:Raycast(at + Vector3.yAxis, Vector3.new(0, -7, 0), RaycastUtil.excluding(bodies))
	if not found then
		return nil
	end
	local foot = Vector3.new(at.X, found.Position.Y + entry.kit.tall * 0.5, at.Z)
	-- Its front to them.
	local look = root.Position * Vector3.new(1, 0, 1) + Vector3.new(0, foot.Y, 0)
	return CFrame.lookAt(foot, look) * CFrame.Angles(0, math.pi, 0)
end

local function step()
	local camera = Workspace.CurrentCamera
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		if player == me then
			continue
		end
		local entry = props[player]
		local character = player.Character
		local kind = player:GetAttribute(PA.Healing)
		local state = player:GetAttribute(PA.State)
		local on = character ~= nil
			and (kind == "Self" or kind == "Friend")
			and (state == STATE.Healthy or state == STATE.Hurt)
		if entry and (not on or entry.character ~= character or entry.friend ~= (kind == "Friend")) then
			release(entry)
			entry = nil :: any
		end
		if on and not entry then
			begin(player, character :: Model)
			entry = props[player]
		end
		if not entry then
			continue
		end
		local root = entry.character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or not camera or (camera.CFrame.Position - root.Position).Magnitude > FAR then
			entry.folder.Parent = nil
			continue
		end
		entry.folder.Parent = Workspace
		hide(entry)

		local share = math.clamp((now - entry.since) / entry.seconds, 0, 1)
		--[[ Put down as their hands get to it, and once: a body that turns on the spot does
		     not drag it round. ]]
		if entry.kitAt and (entry.kitAt.Position - root.Position).Magnitude > LEFT_BEHIND then
			entry.kitAt = nil
		end
		local v = root.AssemblyLinearVelocity
		if not entry.kitAt and share > 0.07 and v.X * v.X + v.Z * v.Z < 2 then
			entry.kitAt = floorBeside(entry, root)
		end
		entry.kit.model.Parent = if entry.kitAt then entry.folder else nil
		if entry.kitAt then
			entry.kit:takeRoll(share > 0.28)
			local open = HealPose.span(share, 0.19, 0.24)
			entry.kit:place(entry.kitAt, 86 * open * open)
		end

		local hand = (
			entry.character:FindFirstChild("RightHand") or entry.character:FindFirstChild("Right Arm")
		) :: BasePart?
		local turns = HealPose.turnsAt(share)
		local rolling = hand ~= nil and share > 0.28 and share < 0.83
		entry.roll.Transparency = if rolling then 0 else 1
		if hand and rolling then
			local wide = hand.Size.X
			local thick = wide * (0.32 + 0.3 * math.sqrt(1 - turns / HealPose.Turns))
			entry.roll.Size = Vector3.new(wide * 0.5, thick, thick)
			-- At the fingers' end, across the hand.
			entry.roll.CFrame = hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.5 - thick * 0.3, 0)
		end

		local fore = (
			entry.character:FindFirstChild("LeftLowerArm") or entry.character:FindFirstChild("Left Arm")
		) :: BasePart?
		for index, band in entry.bands do
			local shown = fore ~= nil and turns > index - 0.5
			band.Transparency = if shown then 0 else 1
			if fore and shown then
				local size = fore.Size
				-- From the wrist up. An R6 arm is all one, and its lower half is the forearm.
				local long = if fore.Name == "Left Arm" then size.Y * 0.5 else size.Y
				local tall = math.min(BAND, long * 0.2)
				band.Size = Vector3.new(size.X + PROUD, tall * 1.15, size.Z + PROUD)
					+ Vector3.new(index, 0, index) * 0.006
				band.CFrame = fore.CFrame
					* CFrame.new(0, -size.Y * 0.5 + long * 0.14 + tall * (index - 0.5), 0)
					* CFrame.Angles(0, 0, if index % 2 == 0 then 0.05 else -0.05)
			end
		end
	end
	for player, entry in props do
		if not player.Parent then
			release(entry)
		end
	end
end

function HealProps:init() end

function HealProps:start()
	-- After the poses of the frame, whose writes land before physics: the arm is where it will be drawn.
	trove:connect(RunService.RenderStepped, step)
end

function HealProps:destroy()
	for _, entry in props do
		release(entry)
	end
	trove:destroy()
end

Registry.register("HealProps", HealProps)

return HealProps
