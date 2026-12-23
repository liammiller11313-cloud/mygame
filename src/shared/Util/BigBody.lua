--!strict
--[[
	BigBody — where the legs of a Tank, a Metallic and a Bacteria Monster are.

	Only the root of an infected is solid (PlaceholderFactory), and on a body this size
	the root hangs over a survivor's head: there is nothing down there to run into. So
	who may be where is worked out from where they stand and how wide that is
	(InfectedConfig's legRadius), never from what somebody bumped into.

	Asked by SlideController and SurvivorService, which end a slide at one, by both
	halves of the tackle, which reaches nobody behind one, and by LegRoom, which keeps
	people from walking through.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local InfectedConfig = require(Shared.Config.InfectedConfig)

local IA = Attributes.Infected

-- Half of a survivor from side to side, less what a shoulder may brush past.
local SHOULDER = 0.8
-- From the middle of a rig to its feet, before it was made bigger.
local ROOT_TO_FEET = 3
-- And how far over his middle somebody can be and still meet him.
local OVER = 3

export type Legs = { root: BasePart, radius: number, below: number }

local BigBody = {}

--[[ The legs of `model`, or nil for a dead one and for everybody whose own body is low
     enough to stop people. `below` is how far under the root they reach. ]]
function BigBody.legs(model: Instance): Legs?
	local kind = model:GetAttribute(IA.Kind)
	local definition: any = if typeof(kind) == "string" then InfectedConfig.get(kind) else nil
	if not definition or not definition.legRadius or model:GetAttribute(IA.IsDead) == true then
		return nil
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	return { root = root, radius = definition.legRadius, below = definition.scale * ROOT_TO_FEET }
end

-- Whether somebody whose middle is at `at` is on the same floor as he is.
function BigBody.level(legs: Legs, at: Vector3): boolean
	local up = at.Y - legs.root.Position.Y
	return up < OVER and up > -(legs.below + 1)
end

--[[ How far a survivor at `from` can go along `heading` (level, a unit) before they are
     at somebody's legs. Nothing or less: they are there. ]]
function BigBody.ahead(from: Vector3, heading: Vector3): number
	local nearest = math.huge
	local horde = Workspace:FindFirstChild("Infected")
	if not horde then
		return nearest
	end
	for _, model in horde:GetChildren() do
		local legs = BigBody.legs(model)
		if not legs or not BigBody.level(legs, from) then
			continue
		end
		local x, z = legs.root.Position.X - from.X, legs.root.Position.Z - from.Z
		local along = x * heading.X + z * heading.Z
		local across = z * heading.X - x * heading.Z
		local wide = legs.radius + SHOULDER
		if along > 0 and math.abs(across) < wide then
			nearest = math.min(nearest, along - math.sqrt(wide * wide - across * across))
		end
	end
	return nearest
end

return table.freeze(BigBody)
