--!strict
--[[
	BenchRoom — how near something is to the gunsmith's workbench that stands in a round (Round/GunBench).

	It is ten studs long, so its middle says little: whoever stands at one end of it is far from that, and
	looks past it. What counts is the nearest point of the unseen box that is its body. The prompt asks from
	where a survivor stands (UI/PromptController), and the turret's preview from where it would be put
	(UI/AbilityController). The server knows where the bench goes before it stands, and asks GunBench.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Attributes = require(ReplicatedStorage:WaitForChild("Shared").Net.Attributes)

local BenchRoom = {}

-- The way from `from` to the nearest point of it. Nil while the bench is still on its way to this screen.
function BenchRoom.way(bench: Instance, from: Vector3): Vector3?
	local body = if bench:IsA("Model") then bench.PrimaryPart else nil
	if not body then
		return nil
	end
	local half = body.Size / 2
	local own = body.CFrame:PointToObjectSpace(from)
	return body.CFrame:PointToWorldSpace(own:Max(-half):Min(half)) - from
end

--[[ Whether nothing solid is between `from` and the bench. It stands at a wall, so whoever walks by behind that
     wall is as near to it as somebody before it, and cannot see it. Asked for the point over its front edge
     that is nearest to them and for the middle of that edge: a post before one of the two is no wall. Bodies
     are none either, or a team of four could not get at it. Prompt and server ask the same. ]]
function BenchRoom.isOpenTo(bench: Instance, from: Vector3): boolean
	local body = if bench:IsA("Model") then bench.PrimaryPart else nil
	if not body then
		return false
	end
	local bodies: { Instance } = { bench }
	-- The horde, and what is left of it: a dead one is solid too, and can lie over the edge that is looked at.
	for _, name in { "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(bodies, folder)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(bodies, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = bodies
	params.RespectCanCollide = true

	local half = body.Size / 2
	local own = body.CFrame:PointToObjectSpace(from)
	for _, x in { math.clamp(own.X, -half.X, half.X), 0 } do
		local to = body.CFrame:PointToWorldSpace(Vector3.new(x, half.Y + 0.3, half.Z))
		if not Workspace:Raycast(from, to - from, params) then
			return true
		end
	end
	return false
end

-- How far the nearest one is, math.huge when there is none.
function BenchRoom.gap(from: Vector3): number
	local nearest = math.huge
	for _, bench in CollectionService:GetTagged(Attributes.GunBenchTag) do
		local way = BenchRoom.way(bench, from)
		if way then
			nearest = math.min(nearest, way.Magnitude)
		end
	end
	return nearest
end

return table.freeze(BenchRoom)
