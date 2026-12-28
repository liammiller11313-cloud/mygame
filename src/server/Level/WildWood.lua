--!strict
--[[
	WildWood — the map's own loose wood, one door or one fence at a time.

	OFF as the game ships (ClassicConfig.Wild): it is the one thing here that takes apart what somebody built, and it
	waits until they have seen for each map what that would be (studio-scripts/MapAudit.lua lists it).

	BarricadeConfig.ArmByMaterial armed every wooden part of a map as the round began, a maze and the beds with it.
	This arms nothing at all until a zombie has walked on the spot for a while, and then only the wood it stands
	before, if ALL of this is true:

	  * it is a door, a panel or a few boards beside each other by size: upright, thin, no longer than a door is high;
	  * nobody else owns it: nothing of a puzzle or a loot room, no crate, nothing a designer marked to break, and
	    nothing with one of the game's own tags on it or above it. Whoever wants a part to stay tags it FL_Keep;
	  * with it gone a body gets through, and stands on a floor of about the same height behind it. Many a house is an
	    empty shell, and a hole into nothing would swallow a horde;
	  * there were fewer than ClassicConfig.Wild.Most of them this round.

	From then on it is a barricade like any other (BarricadeService:add): torn down, hidden, and back in the next round.

	A plain module with nothing to start. Infected/Tearing asks it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BarricadeConfig = require(Shared.Config.BarricadeConfig)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local Registry = require(Shared.Util.Registry)

local WildWood = {}

local WILD = ClassicConfig.Wild

-- As wide and high as a Common, so that what lets this through lets one through.
local BODY = Vector3.new(1.8, 4, 0.2)
-- How far ahead the wood may be, and how far behind it a body has to find its feet.
local AHEAD = 5
local PAST = 2.5
-- The root over the floor, and how much higher or lower the floor may be over there.
local ROOT_HEIGHT = 3
local STEP = 3
-- Boards narrower than a body stand in a row: so many of them make one hole.
local ROW = 3
-- Not the same place over and over: a refusal is believed for so long, within so many studs.
local BELIEVED = 8
local SAME_PLACE = 4

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
params.RespectCanCollide = true
params.CollisionGroup = "Infected"

local armed: { BasePart } = {}
local refusedAt: { Vector3 } = {}
local refusedWhen: { number } = {}

--[[ Whether a part is loose wood by its own properties. MapAudit has the same test, for the
     list it prints. ]]
function WildWood.isLoose(part: BasePart): boolean
	if not BarricadeConfig.Materials[part.Material] then
		return false
	end
	if not part.Anchored or not part.CanCollide or part.Transparency >= 0.98 then
		return false
	end
	local size = part.Size
	local volume = size.X * size.Y * size.Z
	if volume < WILD.MinVolume or volume > WILD.MaxVolume then
		return false
	end
	if math.max(size.X, size.Y, size.Z) > WILD.Longest then
		return false
	end
	local thinnest, axis = size.X, Vector3.xAxis
	if size.Y < thinnest then
		thinnest, axis = size.Y, Vector3.yAxis
	end
	if size.Z < thinnest then
		thinnest, axis = size.Z, Vector3.zAxis
	end
	if thinnest > WILD.Thickest then
		return false
	end
	return math.abs(part.CFrame:VectorToWorldSpace(axis).Y) < BarricadeConfig.FloorNormalDot
end

--[[ Whether it is anybody's. The names are DestructionService's list; the tags are all of the
     game's own, because every one of them says that this thing has a job. ]]
local function isOwned(part: BasePart, root: Instance): boolean
	local destruction: any = Registry.find("DestructionService")
	if not destruction then
		return true
	end
	if destruction:isProtectedByName(part) or destruction:isBreakable(part) then
		return true
	end
	local node: Instance? = part
	while node and node ~= root do
		for _, tag in node:GetTags() do
			if tag == WILD.KeepTag or string.sub(tag, 1, 3) == "FL_" then
				return true
			end
		end
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
			return true
		end
		node = node.Parent
	end
	return part:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil
		or part:FindFirstChildWhichIsA("ClickDetector", true) ~= nil
end

-- How many are this round's. A new round puts all of them back (BarricadeService:restore).
local function countArmed(): number
	for index = #armed, 1, -1 do
		local part = armed[index]
		if not part.Parent or part:GetAttribute(Attributes.Barricade.MaxHealth) == nil then
			table.remove(armed, index)
		end
	end
	return #armed
end

--[[ The wood between a body at `from` and a place behind it, or nil when it is not wood, not
     only wood, or there is nowhere to go behind it. ]]
local function find(from: Vector3, way: Vector3, root: Instance): { BasePart }?
	local found: { BasePart } = {}
	local ignore: { Instance } = {}
	local frame = CFrame.lookAlong(from, way)
	local reach = AHEAD
	while true do
		params.FilterDescendantsInstances = ignore
		local hit = Workspace:Blockcast(frame, BODY, way * reach, params)
		if not hit then
			break
		end
		local part = hit.Instance
		if
			#found >= ROW
			or not part:IsA("BasePart")
			or not part:IsDescendantOf(root)
			or not WildWood.isLoose(part)
			or isOwned(part, root)
		then
			return nil
		end
		if #found == 0 then
			-- Past the first of them by a body's length, whatever stands beside it.
			reach = hit.Distance + WILD.Thickest + PAST
		end
		table.insert(found, part)
		table.insert(ignore, part)
	end
	if #found == 0 then
		return nil
	end

	local down = Vector3.new(0, -(ROOT_HEIGHT + STEP), 0)
	local floor = Workspace:Raycast(from + way * reach, down, params)
	if not floor or math.abs(floor.Distance - ROOT_HEIGHT) > STEP then
		return nil
	end
	return found
end

--[[
	A Common at `from` cannot get on to `towards`. True when what holds it is wood it can tear
	at from now on.
]]
function WildWood.offer(from: Vector3, towards: Vector3): boolean
	if not ClassicConfig.isOn("Wild") or not BarricadeConfig.Enabled then
		return false
	end
	local barricades: any = Registry.find("BarricadeService")
	local maps: any = Registry.find("MapService")
	local root = maps and maps:getCurrentRoot()
	if not root or not barricades or typeof(barricades.add) ~= "function" then
		return false
	end
	if WILD.SkipMaps[maps:getCurrentId()] then
		return false
	end
	local flat = Vector3.new(towards.X - from.X, 0, towards.Z - from.Z)
	if flat.Magnitude < 0.5 then
		return false
	end

	local now = os.clock()
	for index = #refusedAt, 1, -1 do
		if now - refusedWhen[index] > BELIEVED then
			table.remove(refusedAt, index)
			table.remove(refusedWhen, index)
		elseif (refusedAt[index] - from).Magnitude < SAME_PLACE then
			return false
		end
	end

	local room = WILD.Most - countArmed()
	local wood = if room > 0 then find(from, flat.Unit, root) else nil
	if not wood or #wood > room then
		table.insert(refusedAt, from)
		table.insert(refusedWhen, now)
		return false
	end
	for _, part in wood do
		local size = part.Size
		local health = math.clamp(
			math.floor(size.X * size.Y * size.Z * BarricadeConfig.HealthPerStud),
			BarricadeConfig.MinHealth,
			BarricadeConfig.MaxHealth
		)
		barricades:add(part, health)
		table.insert(armed, part)
	end
	return true
end

return WildWood
