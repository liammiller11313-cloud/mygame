--[[
	BuildPowerSwitch — paste into the Roblox Studio COMMAND BAR and press Enter,
	in Edit mode (not during a playtest).

	Looks at the Power Switch of every map's Finale Beacon, the thing POWER ON is
	held at, and says what each one is. As it stands it CHANGES NOTHING: it is a
	list of what it would do, and why it would leave some alone.

	── SWAPPING THE PLAIN ONES ────────────────────────────────────────────────
	Set SWAP = true below and run it again. Each PLAIN switch, a handful of blocks
	(a plinth, a box, a cap, a dark face and a lever), makes way for the game's own
	model, the breaker cabinet in src/shared/Models/PowerSwitchModel.lua: on the
	same spot, with its lever toward the side the dark face was on, and its pivot
	as high as the old one's, which is what the game measures the hold from. It
	goes in the same place in the Explorer, named Power Switch.

	The old one is not deleted. It goes to ServerStorage > Parked Power Switches,
	renamed after its map and otherwise as it was. Set PUT_BACK = true (and SWAP
	back to false) to put every parked one where it was, under its old name, and
	take the new ones out. Ctrl+Z undoes a whole run as well.

	── WHAT IT LEAVES ALONE ───────────────────────────────────────────────────
	Anything it is not sure of, with the reason: a switch that is one lone Part (it
	has no front); one with a mesh, a picture, a light or a script in it, or with
	many parts (somebody made that); one that leans; one with no dark face, or with
	two; one whose pivot is nowhere near it; and one where the new model would
	stand into something the old one was clear of. Put right what it names and run
	it again, or leave that map's switch as it is: a plain one works as well as
	this one does.

	It looks in ServerStorage.Maps and Workspace.Maps, and picks the switch a round
	would (Campaign's own finder). It touches nothing else in a map.
]]

local SWAP = false
local PUT_BACK = false
-- A map's name, to look at that map and no other.
local ONLY: string? = nil

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local TAG = "[BuildPowerSwitch] "
local SWITCH_NAME = "Power Switch"
local PARKED = "Parked Power Switches"
-- What a parked switch carries, so it can go back: the thing it was in, and its name there.
local WAS_IN, WAS_NAMED = "Was In", "Was Named"

-- A plain switch has no fewer parts than this and no more (the ones in the maps have seven).
local FEW, MANY = 3, 12
-- How far a piece stands out of the box's side before it is a thing on that side.
local STANDS_OUT = 0.005
-- A dark face: how bright a colour may be, 0 to 1, and still be one, and how much of its side it covers.
local DARK, FACE_SHARE = 0.25, 0.2
-- The pivot's height over the foot, and how far to one side of it, that still make sense.
local PIVOT_HIGHEST, PIVOT_ASIDE = 8, 2

-- ── ready? ──────────────────────────────────────────────────────────────────

if RunService:IsRunning() then
	warn(TAG .. "stop the playtest first: anything changed during one is thrown away when it stops.")
	return
end
if SWAP and PUT_BACK then
	warn(TAG .. "SWAP and PUT_BACK are both true. Set one of them to false.")
	return
end

local function find(root: Instance, ...: string): Instance?
	local node: Instance? = root
	for _, name in { ... } do
		node = node and node:FindFirstChild(name)
	end
	return node
end

--[[ Campaign's own finders, so the switch looked at here is the one a round takes.
     Requiring them changes nothing. ]]
local kitSource = find(ServerScriptService, "Server", "Round", "Campaign", "ModelKit")
if not (kitSource and kitSource:IsA("ModuleScript")) then
	warn(
		TAG .. "ServerScriptService.Server.Round.Campaign.ModelKit is missing. Is Rojo connected and synced?"
	)
	return
end
local kitOk, ModelKit = pcall(require, kitSource)
if not kitOk then
	warn(TAG .. "ModelKit failed to load: " .. tostring(ModelKit))
	return
end

local PowerSwitchModel: any = nil
if SWAP then
	local source = find(ReplicatedStorage, "Shared", "Models", "PowerSwitchModel")
	if not (source and source:IsA("ModuleScript")) then
		warn(
			TAG
				.. "ReplicatedStorage.Shared.Models.PowerSwitchModel is missing. Is Rojo connected and synced?"
		)
		return
	end
	--[[ The command bar caches require() for the whole Studio session, so requiring
	     the module itself would keep handing back the first version even after
	     Rojo synced a newer one. A fresh clone is a fresh module; it is parented
	     for the moment it takes to require and then destroyed. ]]
	local copy = source:Clone()
	copy.Parent = ServerStorage
	local ok, result = pcall(require, copy)
	copy:Destroy()
	if not ok then
		warn(TAG .. "PowerSwitchModel failed to load: " .. tostring(result))
		return
	end
	PowerSwitchModel = result
end

-- ── geometry ────────────────────────────────────────────────────────────────

-- How far a part reaches from `from` along `way`.
local function reach(part: BasePart, from: Vector3, way: Vector3): number
	local frame, half = part.CFrame, part.Size / 2
	return (frame.Position - from):Dot(way)
		+ math.abs(frame.RightVector:Dot(way)) * half.X
		+ math.abs(frame.UpVector:Dot(way)) * half.Y
		+ math.abs(frame.LookVector:Dot(way)) * half.Z
end

--[[ Whether two boxes meet: no axis of either, nor any at right angles to one of
     each, keeps them apart. Maps wait in ServerStorage, where the Workspace's own
     box queries cannot see them. ]]
local function meet(a: CFrame, aSize: Vector3, b: CFrame, bSize: Vector3): boolean
	local mine = { a.RightVector, a.UpVector, a.LookVector }
	local theirs = { b.RightVector, b.UpVector, b.LookVector }
	local axes = { mine[1], mine[2], mine[3], theirs[1], theirs[2], theirs[3] }
	for _, one in mine do
		for _, other in theirs do
			local cross = one:Cross(other)
			if cross.Magnitude > 1e-3 then
				table.insert(axes, cross.Unit)
			end
		end
	end
	local function radius(frame: { Vector3 }, size: Vector3, axis: Vector3): number
		return (
			math.abs(frame[1]:Dot(axis)) * size.X
			+ math.abs(frame[2]:Dot(axis)) * size.Y
			+ math.abs(frame[3]:Dot(axis)) * size.Z
		) / 2
	end
	local gap = b.Position - a.Position
	for _, axis in axes do
		if math.abs(gap:Dot(axis)) > radius(mine, aSize, axis) + radius(theirs, bSize, axis) then
			return false
		end
	end
	return true
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- ── what a switch is ────────────────────────────────────────────────────────

-- The game's model already, whoever put it there.
local function isOurs(switch: Instance): boolean
	return switch:IsA("Model")
		and switch.PrimaryPart ~= nil
		and switch.PrimaryPart.Name == "Box"
		and switch:FindFirstChild("Quadrant") ~= nil
end

local PLAIN_CLASS = { Part = true, WedgePart = true, CornerWedgePart = true }
local HARMLESS = { Model = true, Folder = true, Weld = true, WeldConstraint = true }

--[[ Reads a plain switch: where its foot is, which way its front looks and how
     high its pivot is. Or nil, and why it is not one, in words. ]]
local function read(switch: Instance): (any, string?)
	if not switch:IsA("Model") then
		return nil, "it is one lone Part, and nothing on a lone part says which side is its front"
	end

	-- Plain parts and nothing else, a handful of them.
	local parts: { BasePart } = {}
	local marked: { Instance } = { switch }
	for _, inside in switch:GetDescendants() do
		if inside:IsA("BasePart") then
			if not PLAIN_CLASS[inside.ClassName] then
				return nil,
					string.format(
						"%q in it is a %s, so somebody made this one",
						inside.Name,
						inside.ClassName
					)
			end
			table.insert(parts, inside)
			table.insert(marked, inside)
		elseif not HARMLESS[inside.ClassName] then
			return nil,
				string.format(
					"there is a %s in it (%q), so it is more than plain blocks",
					inside.ClassName,
					inside.Name
				)
		end
	end
	if #parts < FEW or #parts > MANY then
		return nil, string.format("it has %d parts, and a plain one has %d to %d", #parts, FEW, MANY)
	end
	for _, instance in marked do
		local tag = CollectionService:GetTags(instance)[1]
		local attribute = next(instance:GetAttributes())
		if tag or attribute then
			return nil,
				string.format(
					"%q carries the %s %q, and what reads that is not known here",
					instance.Name,
					if tag then "tag" else "attribute",
					tostring(tag or attribute)
				)
		end
	end

	-- The box is the biggest part, and it stands up straight.
	local body = parts[1]
	local foot, lowest = nil, math.huge
	for _, part in parts do
		if part.Size.X * part.Size.Y * part.Size.Z > body.Size.X * body.Size.Y * body.Size.Z then
			body = part
		end
		lowest = math.min(lowest, -reach(part, Vector3.zero, -Vector3.yAxis))
	end
	local frame = body.CFrame
	local sides, standing = {}, false
	for _, axis in { frame.RightVector, frame.UpVector, frame.LookVector } do
		if math.abs(axis.Y) > 0.999 then
			standing = true
		elseif math.abs(axis.Y) < 0.04 then
			local level = flat(axis).Unit
			table.insert(sides, level)
			table.insert(sides, -level)
		end
	end
	if not standing or #sides ~= 4 then
		return nil, string.format("its biggest part, %q, does not stand up straight", body.Name)
	end

	--[[ The front is the side with the dark face: a dark plate, flat against the box and
	     a good part of it. A plinth or a cap stands out of all four sides or of none,
	     and a lever may be on the front or on a side next to it; but one on the far
	     side from the face, with nothing by the face, says the face is the back. ]]
	local faces, others = { {}, {}, {}, {} }, { {}, {}, {}, {} }
	for _, part in parts do
		local out, count = 0, 0
		for index, way in sides do
			if
				part ~= body
				and reach(part, frame.Position, way) - reach(body, frame.Position, way) > STANDS_OUT
			then
				out = index
				count += 1
			end
		end
		if count == 1 then
			local way = sides[out]
			local across = way:Cross(Vector3.yAxis)
			local function span(of: BasePart, along: Vector3): number
				return reach(of, of.Position, along) * 2
			end
			local wide, tall, thick = span(part, across), span(part, Vector3.yAxis), span(part, way)
			local color = part.Color
			local isFace = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B < DARK
				and thick < math.min(wide, tall) / 2
				and wide * tall > FACE_SHARE * span(body, across) * span(body, Vector3.yAxis)
			table.insert((if isFace then faces else others)[out], part.Name)
		end
	end
	local front, used = nil, 0
	for index, names in faces do
		if #names > 0 then
			used += 1
			front = index
		end
	end
	if not front then
		return nil, "it has no dark face on one side, so which side is its front is a guess"
	elseif used > 1 then
		return nil, "it has a dark face on more than one side, so which side is its front is a guess"
	end
	local behind = others[if front % 2 == 1 then front + 1 else front - 1]
	if #behind > 0 and #others[front] == 0 then
		return nil,
			string.format(
				"%s is on the far side from its dark face, so which side is its front is a guess",
				table.concat(behind, ", ")
			)
	end

	-- The spot is the middle of its lowest part, the plinth.
	local widest = -1
	for _, part in parts do
		if -reach(part, Vector3.zero, -Vector3.yAxis) < lowest + 0.05 then
			local wide = reach(part, part.Position, Vector3.xAxis) * reach(part, part.Position, Vector3.zAxis)
			if wide > widest then
				widest = wide
				foot = Vector3.new(part.Position.X, lowest, part.Position.Z)
			end
		end
	end
	local spot = foot :: Vector3
	local aside = flat(body.Position - spot).Magnitude
	if aside > 0.75 then
		return nil,
			string.format(
				"its box stands %.1f studs to one side of its plinth, so which marks the spot is a guess",
				aside
			)
	end

	local pivot = switch:GetPivot().Position
	local high, off = pivot.Y - spot.Y, flat(pivot - spot).Magnitude
	if off > PIVOT_ASIDE or high < 0 or high > PIVOT_HIGHEST then
		return nil,
			string.format(
				"its pivot is %.1f studs over its foot and %.1f to one side. Right-click it > Reset Pivot, then run this again",
				high,
				off
			)
	end

	local box, size = switch:GetBoundingBox()
	return {
		foot = spot,
		front = sides[front],
		pivotHeight = high,
		by = table.concat(faces[front], ", "),
		parts = #parts,
		box = box,
		size = size,
	},
		nil
end

--[[ The first thing in the map the new model would stand into that the old one was
     clear of, or nil. From a little over the floor up, so the floor and a kerb
     are not in the way, and nothing a player neither sees nor touches counts. ]]
local function inTheWay(map: Instance, switch: Instance, plan: any): BasePart?
	local base = CFrame.lookAt(plan.foot, plan.foot + plan.front)
	-- From the back of the foot to the grip of the lever, and up to the lamp.
	local room, size = base * CFrame.new(0, 2, -0.17), Vector3.new(1.9, 3.3, 1.5)
	for _, part in map:GetDescendants() do
		if
			part:IsA("BasePart")
			and not part:IsDescendantOf(switch)
			and (part.CanCollide or part.Transparency < 0.95)
			and (part.Position - room.Position).Magnitude < (part.Size.Magnitude + size.Magnitude) / 2
			and meet(room, size, part.CFrame, part.Size)
			and not meet(plan.box, plan.size, part.CFrame, part.Size)
		then
			return part
		end
	end
	return nil
end

-- A direction on the ground, in words short enough for one line. The 0 takes the sign off a -0.
local function facing(way: Vector3): string
	return string.format(
		"(%.2f, 0, %.2f)",
		math.round(way.X * 100) / 100 + 0,
		math.round(way.Z * 100) / 100 + 0
	)
end

-- ── putting back ────────────────────────────────────────────────────────────

local function many(count: number, what: string): string
	return string.format("%d %s%s", count, what, if count == 1 then "" else "es")
end

-- Does `work` as one undo step, and closes the step whatever happens in it.
local function recorded(name: string, work: () -> ())
	local recording = ChangeHistoryService:TryBeginRecording(name)
	if not recording then
		warn(TAG .. "Studio would not start an undo step, so Ctrl+Z may not undo this run in one go.")
	end
	local ok, why = pcall(work)
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	if not ok then
		warn(TAG .. "stopped half way: " .. tostring(why))
	end
end

if PUT_BACK then
	local shelf = ServerStorage:FindFirstChild(PARKED)
	local waiting = if shelf then shelf:GetChildren() else {}
	if #waiting == 0 then
		print(
			TAG .. "nothing is parked in ServerStorage > " .. PARKED .. ", so there is nothing to put back."
		)
		return
	end
	local back = 0
	recorded("BuildPowerSwitch put back", function()
		for _, old in waiting do
			local where, named = old:FindFirstChild(WAS_IN), old:FindFirstChild(WAS_NAMED)
			local home = if where and where:IsA("ObjectValue") then where.Value else nil
			if not (home and named and home:IsDescendantOf(game)) then
				warn(
					TAG
						.. old.Name
						.. ": LEFT PARKED, because the mast it was in is gone. Drag it where you want it."
				)
				continue
			end
			local new = nil
			for _, child in home:GetChildren() do
				if isOurs(child) then
					new = child
					break
				end
			end
			-- The two notes are this script's own: off, so `read` sees the plain blocks it knows.
			where.Parent, named.Parent = nil, nil
			local plan = read(old)
			local box = new and new.PrimaryPart
			local moved = if plan and box
				then (box.Position - Vector3.yAxis * (box.Size.Y / 2) - plan.foot).Magnitude
				else 0
			if moved > 0.5 then
				warn(
					string.format(
						"%s%s: LEFT PARKED, because the switch in the map has moved %.1f studs since. Drag it back by hand.",
						TAG,
						old.Name,
						moved
					)
				)
				where.Parent, named.Parent = old, old
				continue
			end
			if new then
				new:Destroy()
			end
			old.Name = named.Value
			where:Destroy()
			named:Destroy()
			old.Parent = home
			back += 1
			print(string.format("%sput back %s", TAG, old:GetFullName()))
		end
		if shelf and #shelf:GetChildren() == 0 then
			shelf:Destroy()
		end
	end)
	print(string.format("%s%s put back. Save the place to keep it.", TAG, many(back, "switch")))
	return
end

-- ── the maps ────────────────────────────────────────────────────────────────

local maps: { Instance } = {}
for _, service in { ServerStorage, workspace } do
	local folder = service:FindFirstChild("Maps")
	for _, map in if folder then folder:GetChildren() else {} do
		if map:IsA("Model") and (ONLY == nil or map.Name == ONLY) then
			table.insert(maps, map)
		end
	end
end
if #maps == 0 then
	warn(
		TAG
			.. "there is no map model"
			.. (if ONLY then string.format(" named %q", ONLY) else "")
			.. " in ServerStorage.Maps or Workspace.Maps."
	)
	return
end

--[[ Takes the old one out and puts the new one in. The new one is built, whole, before
     anything in the map is touched. ]]
local function swap(map: Instance, switch: Model, plan: any): Instance
	local new = PowerSwitchModel.build(CFrame.lookAt(plan.foot, plan.foot + plan.front), plan.pivotHeight)
	new.Name = SWITCH_NAME

	local shelf = ServerStorage:FindFirstChild(PARKED)
	if not shelf then
		shelf = Instance.new("Folder")
		shelf.Name = PARKED
		shelf.Parent = ServerStorage
	end
	local home = switch.Parent
	local where = Instance.new("ObjectValue")
	where.Name = WAS_IN
	where.Value = home
	local named = Instance.new("StringValue")
	named.Name = WAS_NAMED
	named.Value = switch.Name
	local label, tries = map.Name .. " Power Switch (old)", 1
	while shelf:FindFirstChild(label) do
		tries += 1
		label = string.format("%s Power Switch (old %d)", map.Name, tries)
	end

	switch.Name = label
	where.Parent = switch
	named.Parent = switch
	switch.Parent = shelf
	new.Parent = home
	return switch
end

local plain, left, ours, none = {}, 0, 0, 0
for _, map in maps do
	local beacon = ModelKit.findBeacon(map)
	local switch = beacon and ModelKit.childNamed(beacon, SWITCH_NAME)
	if not beacon then
		none += 1
		print(string.format("%s%s: no Finale Beacon in it.", TAG, map.Name))
	elseif not switch or #ModelKit.partsOf(switch) == 0 then
		none += 1
		print(
			string.format(
				"%s%s: no Power Switch in its Finale Beacon, so a round puts the game's own model up by itself.",
				TAG,
				map.Name
			)
		)
	elseif isOurs(switch) then
		ours += 1
		print(string.format("%s%s: has the game's own model already.", TAG, map.Name))
	else
		local plan, why = read(switch)
		local blocker = if plan then inTheWay(map, switch, plan) else nil
		if blocker then
			why = string.format(
				"the new one would stand into %s, which this one is clear of",
				blocker:GetFullName()
			)
			plan = nil
		end
		if plan then
			table.insert(plain, { map = map, switch = switch, plan = plan })
			print(
				string.format(
					"%s%s: a plain one, %d parts, %.1f studs tall. Its foot is at %.1f, %.1f, %.1f, its front looks %s (by %s), and its pivot is %.1f over its foot. %s",
					TAG,
					map.Name,
					plan.parts,
					plan.size.Y,
					plan.foot.X,
					plan.foot.Y,
					plan.foot.Z,
					facing(plan.front),
					plan.by,
					plan.pivotHeight,
					if SWAP then "Swapping it." else "SWAP would swap it."
				)
			)
		else
			left += 1
			warn(
				string.format("%s%s: LEFT ALONE. %s: %s.", TAG, map.Name, switch:GetFullName(), tostring(why))
			)
		end
	end
end

local swapped = 0
if SWAP and #plain > 0 then
	recorded("BuildPowerSwitch", function()
		for _, entry in plain do
			local ok, result = pcall(swap, entry.map, entry.switch, entry.plan)
			if ok then
				swapped += 1
				print(
					string.format(
						"%s%s: swapped. The old one is %s.",
						TAG,
						entry.map.Name,
						result:GetFullName()
					)
				)
			else
				warn(string.format("%s%s: could not swap it: %s", TAG, entry.map.Name, tostring(result)))
			end
		end
	end)
end

print(
	string.format(
		"%s%d map%s: %s, %s left alone, %d with the game's own already, %d with none. %s",
		TAG,
		#maps,
		if #maps == 1 then "" else "s",
		if SWAP then many(swapped, "switch") .. " swapped" else many(#plain, "plain switch"),
		many(left, "switch"),
		ours,
		none,
		if swapped > 0
			then "Save the place to keep it. PUT_BACK = true puts the old ones back."
			elseif SWAP then "Nothing was changed."
			else "Nothing was changed: set SWAP = true at the top to swap the plain ones."
	)
)
