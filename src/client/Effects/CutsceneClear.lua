--!strict
--[[
	CutsceneClear — keeps the escape film's subject in sight: what of the map
	stands between the lens and the helicopter, the people or the mast's top
	light, or round the lens itself, is not drawn while it does.

	── WHY ─────────────────────────────────────────────────────────────────────
	The film's cameras are placed by arithmetic on the landing zone and the
	mast, and the map is whatever its author built. On a map full of big low
	trees the dust-off's camera stood under one: at the cut its way to the
	landing zone was clear, under the leaves, and as the helicopter rose the
	leaves were all there was to see, to the end of the film.

	── WHAT IT DOES ────────────────────────────────────────────────────────────
	Once at the start of each take (TAKES: the shots between two cuts), it
	flies that take ahead of time, as everything in it is a function of the
	clock (CutsceneTimeline), looks from each lens to the helicopter and the
	people, and hides whatever covers more than one point of them (ENOUGH),
	in the same frame as the cut. It stays hidden until the next take, so
	nothing comes or goes while a shot is on. What the plan could not know (a
	runner who took another way) is looked for with a ray a frame, and goes
	over FADE.

	Hidden means on this screen only: LocalTransparencyModifier, no shadow,
	and its lights, effects and signs off. Nothing is moved, and bodies and
	rays still meet it. Everything is put back as it was by stop(), which the
	film's trove calls however the film ends.

	── WHAT MAY GO ─────────────────────────────────────────────────────────────
	Whole things that stand on their own (`thingOf`): the model a part is in,
	or for loose parts the ones that touch it round the same axis, so a tree
	goes with its trunk and its neighbour stays. Only of the live map, no
	wider than WIDE and no taller than TALL. Never what somebody or the
	helicopter stands on, a floor, a wall or a building, behind which there
	may be nothing at all, unless the lens is inside it; and never what the
	Campaign is played with (KEEP) or the mast.

	Its queries are of the lines the take looks along, never of the whole
	map, but for one walk of it at the start, a few hundred parts a frame,
	for those no query can find (CanQuery off).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local MapConfig = require(Shared.Config.MapConfig)

local CutsceneTimeline = require(script.Parent.CutsceneTimeline)

local CUT = CampaignConfig.Cutscene
local MODELS = CampaignConfig.Models
local UP = Vector3.yAxis

-- The shots between two cuts. The Sighting looks round from where the climb ends, and the Fade is the Away shot's end.
local TAKES: { [string]: string } = {
	Dip = "Climb",
	Beacon = "Climb",
	Sighting = "Climb",
	Inbound = "Inbound",
	Spotted = "Spotted",
	Touchdown = "Touchdown",
	Boarding = "Boarding",
	DustOff = "DustOff",
	Away = "Away",
	Fade = "Away",
	Done = "Away",
}

-- Seconds between the moments of a take that are looked at: from a lens that moves, and from one that stands.
local STEP = 0.2
local STEP_STILL = 0.3
local QUERIES = 14 -- moments of a take its candidates are asked for at, at most
local ENOUGH = 2 -- points covered at one moment before a thing goes: less is a twig or a post
local LONG = 4 -- or as many over the whole take, one at a time
local LENS = 1.5 -- studs: a thing this near the lens is round it
local FADE = 0.3 -- seconds, for what goes in the middle of a take
local WIDE = 60
local TALL = 140
local MOST = 1500 -- instances in one thing
local WALK = 400 -- parts of the map looked at in a frame, for those no query finds
local PEOPLE = 45 -- studs from the landing zone or the team: nobody further is in these shots

-- Never hidden: the round's own things, by the names the map's author gives them (folded).
local KEEP = {}
for _, name in
	{
		MODELS.LightTower,
		MODELS.FinaleBeacon,
		MODELS.RedBeaconLight,
		MODELS.PowerSwitch,
		MODELS.HelicopterPad,
		MODELS.TowerSpot,
		MODELS.PuzzleSpot,
		MODELS.Helicopter,
	}
do
	table.insert(KEEP, (string.gsub(string.lower(name), "[^%a]", "")))
end

local LEAFY = {
	"tree",
	"leaf",
	"leaves",
	"foliage",
	"bush",
	"shrub",
	"branch",
	"trunk",
	"pine",
	"palm",
	"birch",
	"spruce",
	"willow",
}

type Box = { part: BasePart, cf: CFrame, half: Vector3, low: Vector3, high: Vector3 }

--[[ A thing that may go: the instances it is made of (what a ray is told to
     look at), its drawn parts, the box round them, and those no ray meets. ]]
type Thing = {
	roots: { Instance },
	boxes: { Box },
	low: Vector3,
	high: Vector3,
	blind: { Box },
	rays: RaycastParams,
	-- How gone it is, 0 to 1, whether it is going, and the instances it holds hidden.
	gone: number,
	going: boolean,
	held: { Instance }?,
	seenAt: number,
	seenPoint: number,
}

export type Spec = {
	frame: any, -- CutsceneTimeline.Frame
	model: Model,
	parts: any, -- resolveParts'
	airframe: { Vector3 }?, -- CutsceneClear.airframe of it, where it was taken before `model` was dressed in meshes
	mast: { Instance },
	boarders: { any },
	reduced: boolean,
	rays: () -> RaycastParams, -- a fresh one that sees the map and nothing that moves through it
	warn: (key: string, message: string) -> (),
}

export type Rig = {
	step: (t: number, dt: number, shot: string, lens: Vector3) -> (),
	past: (params: RaycastParams) -> RaycastParams,
	placing: (anchor: Vector3, position: Vector3, params: RaycastParams) -> RaycastParams,
	stop: () -> (),
}

local CutsceneClear = {}

local function fold(name: string): string
	return (string.gsub(string.lower(name), "[^%a]", ""))
end

local function boxOf(part: BasePart): Box
	local cf, half = part.CFrame, part.Size / 2
	local x, y, z = cf.XVector, cf.YVector, cf.ZVector
	local reach = Vector3.new(
		math.abs(x.X) * half.X + math.abs(y.X) * half.Y + math.abs(z.X) * half.Z,
		math.abs(x.Y) * half.X + math.abs(y.Y) * half.Y + math.abs(z.Y) * half.Z,
		math.abs(x.Z) * half.X + math.abs(y.Z) * half.Y + math.abs(z.Z) * half.Z
	)
	return { part = part, cf = cf, half = half, low = cf.Position - reach, high = cf.Position + reach }
end

--[[ How wide a box is on the level, the wider way and the narrower, along its
     own sides, and how tall. ]]
local function shapeOf(box: Box): (number, number, number)
	local size = box.half * 2
	local x, y, z = math.abs(box.cf.XVector.Y), math.abs(box.cf.YVector.Y), math.abs(box.cf.ZVector.Y)
	local a, b = size.X, size.Z
	if x > y and x > z then
		a, b = size.Y, size.Z
	elseif z > y then
		a, b = size.X, size.Y
	end
	return math.max(a, b), math.min(a, b), box.high.Y - box.low.Y
end

--[[ Whether the way from `from` to `to` goes through `box`, `pad` studs
     thicker all round. ]]
local function crosses(cf: CFrame, half: Vector3, from: Vector3, to: Vector3, pad: number): boolean
	local a = cf:PointToObjectSpace(from)
	local d = cf:PointToObjectSpace(to) - a
	local first, last = 0, 1
	for axis = 1, 3 do
		local at = if axis == 1 then a.X elseif axis == 2 then a.Y else a.Z
		local go = if axis == 1 then d.X elseif axis == 2 then d.Y else d.Z
		local reach = (if axis == 1 then half.X elseif axis == 2 then half.Y else half.Z) + pad
		if math.abs(go) < 1e-6 then
			if math.abs(at) > reach then
				return false
			end
		else
			local enter, leave = (-reach - at) / go, (reach - at) / go
			first = math.max(first, math.min(enter, leave))
			last = math.min(last, math.max(enter, leave))
			if first > last then
				return false
			end
		end
	end
	return true
end

--[[ Leaves or wood, by the name or by the color: green, on anything but a
     plain block (a green house is a house). ]]
local function leafy(part: BasePart, root: Instance): boolean
	local node: Instance? = part
	while node do
		local name = fold(node.Name)
		for _, word in LEAFY do
			if string.find(name, word, 1, true) and not string.find(name, "street", 1, true) then
				return true
			end
		end
		if node == root then
			break
		end
		node = node.Parent
	end
	local color = part.Color
	if color.G < color.R * 1.15 or color.G < color.B * 1.15 then
		return false
	end
	return not part:IsA("Part")
		or part.Shape ~= Enum.PartType.Block
		or part:FindFirstChildWhichIsA("DataModelMesh") ~= nil
		or part.Material == Enum.Material.Grass
		or part.Material == Enum.Material.LeafyGrass
end

-- Low and level under everything else: ground, a path, a base.
local function isSlab(box: Box): boolean
	local long, short, tall = shapeOf(box)
	return tall <= 4 and long >= 12 and short >= 8
end

local function isWall(box: Box): boolean
	local long, short, tall = shapeOf(box)
	if tall >= 7 and long >= 10 and short <= long * 0.3 then
		return true
	end
	return (tall >= 12 and short >= 12) or (tall <= 4 and short >= 12)
end

local function drawn(part: BasePart): boolean
	return part.Transparency < 0.95 and part.Size.Magnitude > 0.05
end

--[[ The box round the middles of the airframe's parts (its rotors left out),
     over its pivot: its low and its high corner, the low one above the high
     one where there are none. Meshes are few and their middles lie further
     in, so a helicopter that is to be dressed in them (CutsceneHelicopter)
     is asked before. ]]
function CutsceneClear.airframe(model: Model, parts: any): (Vector3, Vector3)
	local pivot = model:GetPivot()
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.9 and part ~= parts.blur then
			local rotor = (parts.mainRotor and part:IsDescendantOf(parts.mainRotor))
				or (parts.tailRotor and part:IsDescendantOf(parts.tailRotor))
			if not rotor then
				local at = pivot:PointToObjectSpace(part.Position)
				low, high = low:Min(at), high:Max(at)
			end
		end
	end
	return low, high
end

--[[ Set up for one film, before its first frame. Every function of the rig
     looks after its own errors: a fault puts everything back, is said once,
     and costs the film only this. ]]
function CutsceneClear.build(spec: Spec): Rig
	local frame = spec.frame
	local live = Workspace:FindFirstChild(MapConfig.LiveFolder)
	local broken = false
	local take: string? = nil
	local things: { [BasePart]: Thing | false } = {}
	local models: { [Instance]: { any } } = {} -- what `made` made of each model asked
	local hidden: { Thing } = {}
	local kept: { [Instance]: boolean } = {}
	local grounds: { [Instance]: boolean } = {}
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	local watch: RaycastParams? = nil -- what the ray a frame sees: the map but for what is hidden
	local pasts: { [RaycastParams]: RaycastParams } = {}
	local turn = 0

	-- ── the parts no query finds ───────────────────────────────────────────

	local unseen: { BasePart } = {}
	local walk = if live then live:GetDescendants() else {}
	local walked = 0
	local function walkOn(most: number)
		for _ = 1, most do
			walked += 1
			local instance = walk[walked]
			if not instance then
				walked = #walk
				return
			end
			if instance:IsA("BasePart") and not instance.CanQuery and drawn(instance) then
				table.insert(unseen, instance)
			end
		end
	end

	-- ── the things of the map ──────────────────────────────────────────────

	local function isKept(instance: Instance): boolean
		local known = kept[instance]
		if known ~= nil then
			return known
		end
		local name = fold(instance.Name)
		local answer = table.find(spec.mast, instance) ~= nil
		for _, word in KEEP do
			answer = answer or string.sub(name, 1, #word) == word
		end
		kept[instance] = answer
		return answer
	end

	--[[ The thing these instances make, if it is one that may go; whether it
	     is shaped as a tree, far wider above than where it stands; and
	     whether it is a building, which none of its parts leaves alone. ]]
	local function made(roots: { Instance }, root: Instance): (Thing?, boolean, boolean)
		local boxes, blind = {}, {}
		local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
		local count = 0
		for _, each in roots do
			local all = each:GetDescendants()
			table.insert(all, each)
			count += #all
			if count > MOST then
				return nil, false, false
			end
			for _, instance in all do
				if isKept(instance) or grounds[instance] then
					return nil, false, false
				end
				if instance:IsA("BasePart") and drawn(instance) then
					local box = boxOf(instance)
					table.insert(boxes, box)
					low, high = low:Min(box.low), high:Max(box.high)
				end
			end
		end
		-- The ground it was given stays drawn: gone, there might be a hole. It is not of the thing's shape either.
		local base = low.Y + math.max(4, (high.Y - low.Y) * 0.2)
		if #boxes > 1 then
			low, high = Vector3.one * math.huge, Vector3.one * -math.huge
			for index = #boxes, 1, -1 do
				local box = boxes[index]
				if isSlab(box) and box.high.Y <= base then
					table.remove(boxes, index)
				else
					low, high = low:Min(box.low), high:Max(box.high)
				end
			end
		end
		if #boxes == 0 then
			return nil, false, false
		end
		local size = high - low
		local wide = math.max(size.X, size.Z)
		if wide > WIDE or size.Y > TALL then
			return nil, false, false
		end
		local footLow, footHigh = Vector3.one * math.huge, Vector3.one * -math.huge
		for _, box in boxes do
			if box.low.Y <= low.Y + 1.5 then
				footLow, footHigh = footLow:Min(box.low), footHigh:Max(box.high)
			end
		end
		local foot = footHigh - footLow
		local treeShaped = size.Y >= 6
			and math.max(foot.X, foot.Z) <= 12
			and math.max(foot.X, foot.Z) <= wide * 0.5
		for _, box in boxes do
			if not treeShaped and (isWall(box) or isSlab(box)) and not leafy(box.part, root) then
				return nil, false, true
			end
			local file = box.part:FindFirstChildWhichIsA("FileMesh")
			if not box.part.CanQuery then
				table.insert(blind, box)
			elseif file and not (file :: any):IsA("BlockMesh") then
				--[[ A mesh put on a part is drawn at its own size, which no script
				     can ask: taken for a ball half as big again as the part. ]]
				local reach = math.max(box.half.X, box.half.Y, box.half.Z) * 1.5
				table.insert(blind, {
					part = box.part,
					cf = box.cf,
					half = Vector3.one * reach,
					low = box.cf.Position - Vector3.one * reach,
					high = box.cf.Position + Vector3.one * reach,
				})
				low, high = low:Min(blind[#blind].low), high:Max(blind[#blind].high)
			end
		end
		local rays = RaycastParams.new()
		rays.FilterType = Enum.RaycastFilterType.Include
		rays.FilterDescendantsInstances = roots
		return {
			roots = roots,
			boxes = boxes,
			low = low,
			high = high,
			blind = blind,
			rays = rays,
			gone = 0,
			going = false,
			held = nil,
			seenAt = -math.huge,
			seenPoint = 0,
		},
			treeShaped,
			false
	end

	--[[ The loose parts that make one thing with `part`: those that touch it,
	     and touch those, round the axis of the widest of them, so that of two
	     trees whose leaves meet only one is taken. Never the ground or a wall;
	     and whether they touch one, as what is part of a building does. ]]
	local function gathered(part: BasePart): ({ Instance }, boolean)
		local first = boxOf(part)
		local members: { Instance } = { part }
		local taken: { [BasePart]: boolean } = { [part] = true }
		local axis, widest = first.cf.Position, shapeOf(first)
		local reach = widest / 2
		local queue = { first }
		local walled = (isWall(first) or isSlab(first)) and not leafy(part, part)
		local at = 1
		while queue[at] and #members < 400 do
			local box = queue[at]
			at += 1
			local touching = Workspace:GetPartBoundsInBox(
				CFrame.new((box.low + box.high) / 2),
				box.high - box.low + Vector3.one,
				overlap
			)
			for _, other in unseen do
				local apart = other.Position - (box.low + box.high) / 2
				local reach = (other.Size.Magnitude + (box.high - box.low).Magnitude) / 2
				if not taken[other] and apart.Magnitude < reach then
					local next = boxOf(other)
					local low, high = next.low:Max(box.low - UP * 0.5), next.high:Min(box.high + UP * 0.5)
					if low.X <= high.X and low.Y <= high.Y and low.Z <= high.Z then
						table.insert(touching, other)
					end
				end
			end
			for _, other in touching do
				if not taken[other] and drawn(other) and not isKept(other) and not grounds[other] then
					local next = boxOf(other)
					local wide = shapeOf(next)
					local off = Vector3.new(next.cf.X - axis.X, 0, next.cf.Z - axis.Z).Magnitude
					-- The ground they stand on; a slab higher up is a roof.
					local level = isSlab(next) and next.high.Y <= math.min(first.high.Y, frame.lz.Y + 6)
					if (isWall(next) or isSlab(next)) and not level and not leafy(other, other) then
						walled = true
					elseif
						wide <= WIDE
						and off <= math.max(reach, wide / 2) + 1
						and not (level and not leafy(other, other))
						and live
						and other:IsDescendantOf(live)
					then
						taken[other] = true
						table.insert(members, other)
						table.insert(queue, next)
						if wide > widest then
							axis, widest = next.cf.Position, wide
						end
						reach = math.max(reach, off, wide / 2)
					end
				end
			end
		end
		return members, walled
	end

	--[[ What goes with `part` if it has to go: the smallest model it is in,
	     and any round that which is hardly wider (a tree's leaves in a model of
	     their own); or, where that is no thing by itself (a street, a grove in
	     one model), the parts that touch it. False for what stays: a wall, a
	     floor, or any part of a building. ]]
	local function thingOf(part: BasePart): Thing | false
		local known = things[part]
		if known ~= nil then
			return known
		end
		things[part] = false
		if not live or not part:IsDescendantOf(live) or part:IsA("Terrain") or not drawn(part) then
			return false
		end
		local ancestor: Instance? = part
		while ancestor and ancestor ~= live do
			if isKept(ancestor) then
				return false
			end
			ancestor = ancestor.Parent
		end
		local chosen: Thing? = nil
		local shaped, building = false, false
		local node = part.Parent
		while node and node ~= live and node.Parent ~= live do
			if node:IsA("Model") then
				local known = models[node]
				if not known then
					-- A quick word from the engine before the parts are gone through.
					local size = node:GetExtentsSize()
					known = { false, false, false }
					if math.max(size.X, size.Y, size.Z) <= TALL * 1.5 then
						local thing, isTree, isBuilding = made({ node }, node)
						known = { thing or false, isTree, isBuilding }
					end
					models[node] = known
				end
				local thing, isTree = known[1], known[2]
				building = building or (known[3] and not chosen)
				if not thing then
					break
				end
				local wide = math.max(thing.high.X - thing.low.X, thing.high.Z - thing.low.Z)
				if chosen then
					local was = math.max(chosen.high.X - chosen.low.X, chosen.high.Z - chosen.low.Z)
					if wide > was * 1.35 + 4 then
						break
					end
				end
				chosen, shaped = thing, isTree
			end
			node = node.Parent
		end
		if not shaped and (not chosen or #chosen.boxes > 2) then
			local members, walled = gathered(part)
			local loose, isTree = made(members, part)
			if loose and (isTree or not (chosen or building or walled)) then
				chosen = loose
			end
		end
		if not chosen then
			return false
		end
		for _, box in chosen.boxes do
			things[box.part] = chosen
		end
		things[part] = chosen
		return chosen
	end

	-- ── hiding, and putting back ───────────────────────────────────────────

	--[[ What every hidden instance was before, and how many hidden things it is
	     in: loose trees that have grown into each other can share a part, and
	     it comes back with the last of them, as it was before the first. ]]
	local before: { [Instance]: { holds: number, was: { [string]: any } } } = {}

	local function giveBack(instance: Instance)
		local row = before[instance]
		before[instance] = nil
		for property, value in if row then row.was else {} do
			-- What was destroyed meanwhile has nothing to be given back.
			pcall(function()
				(instance :: any)[property] = value
			end)
		end
	end

	local function show(thing: Thing)
		local held = thing.held
		thing.held, thing.gone, thing.going = nil, 0, false
		for _, instance in held or {} do
			local row = before[instance]
			if row then
				row.holds -= 1
				if row.holds <= 0 then
					giveBack(instance)
				end
			end
		end
	end

	-- `gone`: how much of it is not drawn. Its shadow and its lights go as it does.
	local function dim(thing: Thing, gone: number)
		local held = thing.held
		if not held then
			held = {} :: { Instance }
			thing.held = held
			local function keep(instance: any, properties: { string })
				local row = before[instance]
				if not row then
					row = { holds = 0, was = {} }
					for _, property in properties do
						row.was[property] = instance[property]
					end
					before[instance] = row
				end
				row.holds += 1
				table.insert(held, instance)
			end
			for _, box in thing.boxes do
				keep(box.part, { "LocalTransparencyModifier", "CastShadow" })
				for _, child in box.part:GetDescendants() do
					if child:IsA("Decal") then
						keep(child, { "LocalTransparencyModifier" })
					elseif
						child:IsA("Light")
						or child:IsA("ParticleEmitter")
						or child:IsA("Beam")
						or child:IsA("Trail")
						or child:IsA("Fire")
						or child:IsA("Smoke")
						or child:IsA("Sparkles")
						or child:IsA("LayerCollector")
						or child:IsA("Highlight")
					then
						keep(child, { "Enabled" })
					end
				end
			end
		end
		thing.gone = gone
		for _, instance in held do
			for property, value in before[instance].was do
				if property == "LocalTransparencyModifier" then
					local each = instance :: any
					each.LocalTransparencyModifier = math.max(value, gone, each.LocalTransparencyModifier)
				else
					(instance :: any)[property] = false
				end
			end
		end
	end

	local function changed()
		watch = nil
		table.clear(pasts)
	end

	-- ── what is looked at ──────────────────────────────────────────────────

	--[[ The helicopter as points over its pivot: along its middle from nose to
	     tail, its roof and its two sides, from its own airframe (its rotors
	     left out), and the places of its door's sitters. ]]
	local body: { Vector3 } = {}
	local sitters: { Vector3 } = {}
	local girth = 10
	do
		local box = spec.airframe or { CutsceneClear.airframe(spec.model, spec.parts) }
		local low, high = box[1], box[2]
		if low.X <= high.X then
			local size, middle = high - low, (low + high) / 2
			for _, along in { -0.45, -0.25, 0, 0.25, 0.45 } do
				table.insert(body, middle + Vector3.new(0, 0, along * size.Z))
			end
			for _, along in { -0.25, 0.05 } do
				table.insert(body, middle + Vector3.new(0, 0.4 * size.Y, along * size.Z))
				table.insert(body, middle + Vector3.new(0.4 * size.X, -0.2 * size.Y, along * size.Z))
				table.insert(body, middle + Vector3.new(-0.4 * size.X, -0.2 * size.Y, along * size.Z))
			end
			girth = size.Magnitude / 2
		else
			table.insert(body, spec.parts.centre)
		end
		for number = 1, math.min(2, #(spec.parts.seats or {})) do
			table.insert(sitters, spec.parts.seats[number].Position + UP * 1)
			table.insert(sitters, spec.parts.seats[number].Position + UP * 2.8)
		end
	end

	-- Where everybody boarding is, as far as they are in the film's place at all.
	local function people(): { Vector3 }
		local out = {}
		for _, boarder in spec.boarders do
			local root = if boarder.started and boarder.standIn
				then boarder.standIn.root
				else boarder.model and boarder.model:FindFirstChild("HumanoidRootPart")
			if root and root.Parent then
				local at = root.Position
				if (at - frame.lz).Magnitude < PEOPLE or (at - frame.board).Magnitude < PEOPLE then
					table.insert(out, at)
				end
			end
		end
		return out
	end

	--[[ What the picture is about at `t`, seen from `lens`: every point of it,
	     and round what the lines to them run (a middle and a reach). ]]
	local function subject(t: number, name: string, stood: { Vector3 }): ({ Vector3 }, Vector3, number)
		local points = {}
		local cf = CutsceneTimeline.helicopter(t, frame)
		if name == "Climb" then
			local shot = CutsceneTimeline.shotAt(t)
			local swing = CUT.Shots[2].from + CUT.SightingHold + 0.4
			if shot ~= "Sighting" or t < swing then
				for _, down in { -0.5, 0.5, 3, 7 } do
					table.insert(points, frame.beacon - UP * down)
				end
				return points, frame.beacon - UP * 3, 5
			end
		end
		for _, at in body do
			table.insert(points, cf:PointToWorldSpace(at))
		end
		local middle, reach = cf:PointToWorldSpace(spec.parts.centre), girth
		if name == "Away" or name == "Boarding" then
			for _, at in sitters do
				table.insert(points, cf:PointToWorldSpace(at))
			end
		end
		if name == "Spotted" or name == "Touchdown" or name == "Boarding" then
			local door = CutsceneTimeline.doorGround(frame) + UP * 3
			for _, at in stood do
				-- Twice each, a chest and a head: one person covered is enough.
				table.insert(points, at)
				table.insert(points, at + UP * 1.6)
				if name == "Boarding" then
					for _, along in { 0.3, 0.6 } do
						table.insert(points, at:Lerp(door, along))
						table.insert(points, at:Lerp(door, along) + UP * 1.6)
					end
				end
			end
		end
		return points, middle, reach
	end

	-- Those of `points` that a lens looking along `way` has in its picture, or nearly.
	local function inFront(points: { Vector3 }, lens: Vector3, way: Vector3): { Vector3 }
		local out = {}
		for _, point in points do
			local to = point - lens
			if to:Dot(way) > 0.6 * to.Magnitude * way.Magnitude then
				table.insert(out, point)
			end
		end
		return out
	end

	local function around(thing: Thing, lens: Vector3): boolean
		if
			lens.X < thing.low.X - LENS
			or lens.Y < thing.low.Y - LENS
			or lens.Z < thing.low.Z - LENS
			or lens.X > thing.high.X + LENS
			or lens.Y > thing.high.Y + LENS
			or lens.Z > thing.high.Z + LENS
		then
			return false
		end
		for _, box in thing.boxes do
			if crosses(box.cf, box.half, lens, lens, LENS) then
				return true
			end
		end
		return false
	end

	-- Whether `thing` stands between the lens and `point`, as rays meet it or, for what they cannot, as its box.
	local function covers(thing: Thing, lens: Vector3, point: Vector3): boolean
		local middle, half = (thing.low + thing.high) / 2, (thing.high - thing.low) / 2
		if not crosses(CFrame.new(middle), half, lens, point, 0) then
			return false
		end
		for _, box in thing.blind do
			if crosses(box.cf, box.half, lens, point, 0) then
				return true
			end
		end
		-- A ray only where it could meet a part of it: most lines pass between a tree's leaves and the ground.
		local near = #thing.boxes > 12
		for _, box in thing.boxes do
			near = near or crosses(box.cf, box.half, lens, point, 0)
		end
		if not near then
			return false
		end
		return Workspace:Raycast(lens, point - lens, thing.rays) ~= nil
	end

	-- ── one take ───────────────────────────────────────────────────────────

	local function plan(name: string, t: number, fixed: Vector3)
		local ends = t
		for _, shot in CUT.Shots do
			local of = TAKES[shot.name]
			if of == "Away" and not CutsceneTimeline.rides(shot.from, frame) then
				-- No ride beside the door: the dust-off's camera holds to the end.
				of = "DustOff"
			end
			if of == name then
				ends = math.max(ends, shot.to)
			end
		end
		overlap.FilterDescendantsInstances = spec.rays().FilterDescendantsInstances

		-- Who stands on what: that is ground, whatever it is made of.
		local down = spec.rays()
		local stood = people()
		for _, at in { frame.lz + UP * 0.5, frame.board + UP * 0.5, table.unpack(stood) } do
			local under = Workspace:Raycast(at, -UP * 12, down)
			if under and under.Instance:IsA("BasePart") and not things[under.Instance] then
				grounds[under.Instance] = true
				things[under.Instance] = false
			end
		end

		local moments = {}
		local step = if name == "Climb" or name == "Away" then STEP else STEP_STILL
		local count = math.max(math.ceil((ends - t) / step), 1)
		for index = 0, count do
			local at = t + (ends - t) * index / count
			local cf = CutsceneTimeline.helicopter(at, frame)
			local heli = cf:PointToWorldSpace(spec.parts.centre)
			local lens, look, _, _, moving = CutsceneTimeline.camera(at, frame, spec.reduced, heli)
			local points, middle, reach = subject(at, name, stood)
			lens = if moving then lens else fixed
			table.insert(moments, {
				lens = lens,
				points = inFront(points, lens, look - lens),
				middle = middle,
				reach = reach,
			})
		end

		local wanted: { [Thing]: boolean } = {}
		local candidates: { Thing } = {}
		local seen: { [BasePart]: boolean } = {}
		local walls: { Box } = {}
		local function consider(part: BasePart)
			if seen[part] then
				return
			end
			seen[part] = true
			local thing = thingOf(part)
			if thing then
				if not wanted[thing] then
					wanted[thing] = false
					table.insert(candidates, thing)
				end
			elseif live and part:IsDescendantOf(live) and not grounds[part] and drawn(part) then
				table.insert(walls, boxOf(part))
			end
		end
		local every = math.max(math.ceil(#moments / QUERIES), 1)
		for index, moment in moments do
			if index % every == 1 or every == 1 or index == #moments then
				local way = moment.middle - moment.lens
				if way.Magnitude > 0.5 then
					local across = 2 * moment.reach
					local along = CFrame.lookAt(moment.lens + way / 2, moment.middle)
					local size = Vector3.new(across, across, way.Magnitude + across)
					for _, part in Workspace:GetPartBoundsInBox(along, size, overlap) do
						consider(part)
					end
				end
			end
		end
		for _, part in unseen do
			consider(part)
		end

		local from: Vector3? = nil
		local sums: { [Thing]: number } = {}
		for _, moment in moments do
			for _, thing in candidates do
				if not wanted[thing] then
					local covered = if around(thing, moment.lens) then ENOUGH else 0
					for _, point in moment.points do
						if covered >= ENOUGH then
							break
						end
						if covers(thing, moment.lens, point) then
							covered += 1
						end
					end
					sums[thing] = (sums[thing] or 0) + covered
					wanted[thing] = covered >= ENOUGH or sums[thing] >= LONG
				end
			end
			--[[ A wall stays, but for one the lens is in, and that alone: never
			     the ground or the mast, which the lens is kept out of anyway. ]]
			local lens = moment.lens
			for index = if lens ~= from then #walls else 0, 1, -1 do
				local box = walls[index]
				local kin: Instance? = box.part
				if
					lens.X > box.low.X
					and lens.X < box.high.X
					and lens.Z > box.low.Z
					and lens.Z < box.high.Z
					and crosses(box.cf, box.half, lens, lens, 0)
				then
					while kin and kin ~= live and not isKept(kin) do
						kin = kin.Parent
					end
					if kin == live and not isSlab(box) then
						wanted[{
							roots = { box.part },
							boxes = { box },
							low = box.low,
							high = box.high,
							blind = {},
							rays = down,
							gone = 0,
							going = false,
							held = nil,
							seenAt = 0,
							seenPoint = 0,
						}] =
							true
					end
					table.remove(walls, index)
				end
			end
			from = lens
		end

		for index = #hidden, 1, -1 do
			if not wanted[hidden[index]] then
				show(hidden[index])
				table.remove(hidden, index)
			end
		end
		for thing, goes in wanted do
			if goes then
				if thing.gone < 1 or not thing.going then
					dim(thing, 1)
				end
				if not thing.going then
					thing.going = true
					table.insert(hidden, thing)
				end
			end
		end
		changed()
	end

	-- Hidden things a ray should pass, on top of what `params` already leaves out.
	local function without(params: RaycastParams, more: { Thing }): RaycastParams
		local list = table.clone(params.FilterDescendantsInstances)
		for _, thing in more do
			for _, root in thing.roots do
				table.insert(list, root)
			end
		end
		local out = RaycastParams.new()
		out.FilterType = Enum.RaycastFilterType.Exclude
		out.FilterDescendantsInstances = list
		out.IgnoreWater = params.IgnoreWater
		return out
	end

	--[[ One ray a frame from the lens as it really is to a point of what the
	     picture is really about, each in turn. Two different points covered by
	     the same thing within a second, and it goes. ]]
	local function look(t: number, name: string, lens: Vector3)
		if not watch then
			watch = without(spec.rays(), hidden)
		end
		local camera = Workspace.CurrentCamera
		local points = subject(t, name, people())
		if camera then
			points = inFront(points, lens, camera.CFrame.LookVector)
		end
		if #points == 0 then
			return
		end
		turn = turn % #points + 1
		local hit = Workspace:Raycast(lens, points[turn] - lens, watch)
		local thing = if hit and hit.Instance:IsA("BasePart") then thingOf(hit.Instance) else false
		if thing and not thing.going then
			if t - thing.seenAt < 1 and thing.seenPoint ~= turn then
				thing.going = true
				table.insert(hidden, thing)
				changed()
			else
				thing.seenAt, thing.seenPoint = t, turn
			end
		end
	end

	local rig = {} :: any

	function rig.stop()
		broken = true
		for instance in table.clone(before) do
			giveBack(instance)
		end
		table.clear(hidden)
		table.clear(things)
		table.clear(models)
		table.clear(pasts)
	end

	local function guarded(run: () -> ())
		if broken then
			return
		end
		local ok, why = pcall(run)
		if not ok then
			rig.stop()
			spec.warn("clear", "the film goes on with whatever stands in its way: " .. tostring(why))
		end
	end

	-- Every frame, once the camera is where it will be for it.
	function rig.step(t: number, dt: number, shot: string, lens: Vector3)
		guarded(function()
			local name = TAKES[shot] or "Away"
			if name == "Away" and not CutsceneTimeline.rides(t, frame) then
				name = "DustOff"
			end
			if walked < #walk then
				-- All of what is left at once only for a film that comes in after its opening.
				walkOn(if take == nil and name ~= "Climb" then #walk else WALK)
			end
			if name ~= take then
				take = name
				plan(name, t, lens)
				return
			end
			for _, thing in hidden do
				if thing.gone < 1 then
					dim(thing, math.min(thing.gone + dt / FADE, 1))
				end
			end
			look(t, name, lens)
		end)
	end

	-- `params` that see through what is hidden: the ground under a lens, the end of the searchlight's beam.
	function rig.past(params: RaycastParams): RaycastParams
		if broken or #hidden == 0 then
			return params
		end
		local seeing = pasts[params]
		if not seeing then
			seeing = without(params, hidden)
			pasts[params] = seeing
		end
		return seeing
	end

	--[[ `params` for placing a still camera: seeing through what may go of all
	     that stands between `anchor` and `position` or round it, so the camera
	     stands where the shot was composed from, and not up against a tree
	     that will not be drawn. ]]
	function rig.placing(anchor: Vector3, position: Vector3, params: RaycastParams): RaycastParams
		local out = params
		guarded(function()
			overlap.FilterDescendantsInstances = spec.rays().FilterDescendantsInstances
			local through: { Thing } = {}
			for _, part in Workspace:GetPartBoundsInRadius(position, 2, overlap) do
				local thing = thingOf(part)
				if thing and not table.find(through, thing) then
					table.insert(through, thing)
				end
			end
			for _ = 1, 12 do
				out = without(params, through)
				local hit = Workspace:Raycast(anchor, position - anchor, out)
				local thing = if hit and hit.Instance:IsA("BasePart") then thingOf(hit.Instance) else false
				if not thing or table.find(through, thing) then
					break
				end
				table.insert(through, thing)
			end
		end)
		return out
	end

	return rig :: Rig
end

return CutsceneClear
