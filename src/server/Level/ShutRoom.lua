--!nonstrict
--[[
	ShutRoom — keeps a loot room shut that has other ways in besides its gate, until the gate goes.

	A plain module that PuzzleService owns. A map asks for it with `shut` in PuzzleConfig (GateSpec), and
	only Zombieville does: VOLT is a building with three doorways on each long side, one at the back and two
	upstairs, and whatever door there is in them stands open.

	── NOTHING OF THE MAP IS TOUCHED ───────────────────────────────────────────
	Every opening gets a roll-down shutter, in one model straight in Workspace beside the map, as the shop's
	furniture has (Level/LootRoomDressing). The doors, walls and windows stay as they are. What breaks a map's
	parts asks only those of the map, so nothing breaks a shutter.

	── MEASURED ────────────────────────────────────────────────────────────────
	Nobody types in where the doorways are. On every floor of the room's model a place with something of that
	model over it is inside, and one without is outside. Where a body gets from the one to the other there is an
	opening, and looks to all sides say how big it is and where it is narrowest: that is where the shutter
	goes. So it goes on fitting when the building is changed. The gate's own doorway is left to the gate.

	── NOBODY IS SHUT IN ───────────────────────────────────────────────────────
	  * A shutter comes down only when nobody is under it: no survivor, on their feet or down, and no infected.
	  * A survivor who is inside all the same (thrown in, or by a trick) is set down in front of the gate after
	    INSIDE_FOR seconds, whether on their feet or down: where the others can get to them.
	  * An infected is set down outside the nearest doorway, at once. The horde is not put in there in the first place:
	    `holds` answers for every point whether it is behind the shutters, and who places something asks it.

	── AND NOTHING THAT IS NEEDED ──────────────────────────────────────────────
	If one of the things that open the gate (`needs`) stands in the building, or up on it, the shutters would lock
	the way in behind itself. Then none comes down, and the Output says which thing it was.

	`open` is the moment the gate goes: all of them at once, passable from the first frame, as the gate is.
	`clear` takes everything away again.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local RoomMeasure = require(script.Parent.RoomMeasure)
local VoltShop = require(script.Parent.Parent.Assets.VoltShop)

local ShutRoom = {}

local UP = Vector3.yAxis

-- What may be spent of a frame, in seconds. All of it together is some ten thousand looks.
local SHARE = 0.003
local MOST_SHUTTERS = 14

-- The grid a floor is looked at by, and how far over a place its roof can be.
local CELL = 2
-- (So that no place of it lies right in the face of a wall that is built on whole studs.)
local ASKEW = 0.13
local ROOF = 44
-- Over the floor: at these heights a way out is looked for. The last is as high as somebody jumps.
local HEIGHTS = { 1.2, 3, 5, 7.2 }
-- Smaller than this nobody gets through, and bigger than that it is no doorway.
local LEAST_WIDE, LEAST_HIGH = 1.4, 1.8
local MOST_WIDE, MOST_HIGH = 16, 16
-- Another floor has this much of it, in square studs, and is this far from the others.
local LEAST_FLOOR, STOREY = 150, 4
-- So far over the building's lowest part one is no longer on the ground.
local UPSTAIRS = 7

local STEP = 0.3
local INSIDE_FOR = 1.2
-- How far round a shutter's own box nobody may be while it comes down.
local CLEAR = Vector3.new(0.4, 0, 1.6)
local BEFORE_GATE = { 7, 10, 5 }
local OUTSIDE = 4.5
local STAND = 3.2
local ROLL = 1.3
local MOST_SOUNDS, SOUNDS_APART = 3, 24

--[[ `frame` stands on the opening's floor in its middle: X along it, Y up, Z out of the building. ]]
export type Opening = { frame: CFrame, wide: number, high: number, thick: number, ground: boolean, made: any? }

type State = {
	mapId: string,
	room: Instance,
	gate: Instance?,
	frame: CFrame,
	low: Vector3,
	high: Vector3,
	params: RaycastParams,
	openings: { Opening },
	thread: thread?,
	measured: boolean,
	opened: boolean,
	model: Model,
	inside: { [Instance]: number },
	stepAt: number,
	trove: any,
}

local state: State? = nil
local due = math.huge

local function pause()
	if os.clock() >= due then
		coroutine.yield()
	end
end

-- ── looks ───────────────────────────────────────────────────────────────────

--[[ Whether something solid of the room's model is on the way, and where. Past what one walks through. ]]
local function look(mine: State, from: Vector3, way: Vector3): RaycastResult?
	pause()
	return Workspace:Raycast(
		mine.frame:PointToWorldSpace(from),
		mine.frame:VectorToWorldSpace(way),
		mine.params
	)
end

local function yOf(mine: State, hit: RaycastResult): number
	return mine.frame:PointToObjectSpace(hit.Position).Y
end

local function roofed(mine: State, x: number, y: number, z: number): boolean
	return look(mine, Vector3.new(x, y, z), UP * ROOF) ~= nil
end

--[[ The room's biggest part, upright: which way its walls run. ]]
local function frameOf(room: Instance): CFrame?
	local main: BasePart? = nil
	for _, part in room:GetDescendants() do
		if part:IsA("BasePart") and (not main or part.Size.Magnitude > main.Size.Magnitude) then
			main = part
		end
	end
	if not main then
		return nil
	end
	local flat: Vector3? = nil
	for _, way in { main.CFrame.XVector, main.CFrame.YVector, main.CFrame.ZVector } do
		local level = Vector3.new(way.X, 0, way.Z)
		if not flat and level.Magnitude > 0.9 then
			flat = level.Unit
		end
	end
	return if flat then CFrame.lookAlong(main.Position, flat) else nil
end

--[[ The floors of the building one could be on: how high each is. ]]
local function floorsOf(mine: State, near: Vector3?): { number }
	local floors: { number } = {}
	if near then
		local hit = look(mine, mine.frame:PointToObjectSpace(near) + UP * 1.5, UP * -14)
		if hit then
			table.insert(floors, yOf(mine, hit))
		end
	end
	local much: { [number]: number } = {}
	local wide = 5
	for x = mine.low.X + wide / 2, mine.high.X, wide do
		for z = mine.low.Z + wide / 2, mine.high.Z, wide do
			local y = mine.high.Y + 1
			for _ = 1, 8 do
				local hit = look(mine, Vector3.new(x, y, z), UP * (mine.low.Y - 1 - y))
				if not hit then
					break
				end
				y = yOf(mine, hit)
				if hit.Normal.Y > 0.95 and roofed(mine, x, y + 0.5, z) then
					local round = math.round(y * 2) / 2
					much[round] = (much[round] or 0) + wide * wide
				end
				-- (From inside what was hit, a look goes on to what is under it.)
				y -= 0.3
			end
		end
	end
	local order = {}
	for y in much do
		table.insert(order, y)
	end
	table.sort(order, function(a, b)
		return if much[a] ~= much[b] then much[a] > much[b] else a < b
	end)
	for _, y in order do
		local new = much[y] >= LEAST_FLOOR
		for _, other in floors do
			new = new and math.abs(other - y) >= STOREY
		end
		if new then
			table.insert(floors, y)
		end
	end
	return floors
end

--[[ The opening that `at` is in the middle of the air of: from there to both sides, up and down, at every depth
     along `out`. Where it is smallest is the wall it goes through. ]]
local function openingAt(mine: State, at: Vector3, out: Vector3, floor: number, ground: boolean): Opening?
	local side = UP:Cross(out)
	local found, least = {}, math.huge
	for deep = -1.6, 1.6 + 1e-3, 0.1 do
		local eye = at + out * deep
		local right, left = look(mine, eye, side * MOST_WIDE), look(mine, eye, -side * MOST_WIDE)
		local top = look(mine, eye, UP * MOST_HIGH)
		if right and left and top then
			local under = look(mine, eye, UP * (floor - 2 - eye.Y))
			local foot = if under then yOf(mine, under) else floor
			local wide, high = right.Distance + left.Distance, yOf(mine, top) - foot
			local one = {
				deep = deep,
				wide = wide,
				high = high,
				foot = foot,
				off = (right.Distance - left.Distance) / 2,
				area = wide * high,
			}
			table.insert(found, one)
			least = math.min(least, one.area)
		end
	end
	local first, last = nil, nil
	for _, one in found do
		if one.area <= least * 1.02 then
			first, last = first or one, one
		elseif first then
			break
		end
	end
	if not first or not last or first.wide > MOST_WIDE or first.high > MOST_HIGH then
		return nil
	end
	local middle = at + out * (first.deep + last.deep) / 2 + side * first.off
	local position = Vector3.new(middle.X, first.foot, middle.Z)
	return {
		frame = mine.frame * CFrame.fromMatrix(position, side, UP, out),
		wide = first.wide,
		high = first.high,
		thick = math.max(last.deep - first.deep, 0.3),
		ground = ground,
		made = nil,
	}
end

--[[ Whether a place is in an opening there is already, or in the gate's. ]]
local function known(mine: State, at: Vector3): boolean
	local point = mine.frame:PointToWorldSpace(at)
	for _, one in mine.openings do
		local own = one.frame:PointToObjectSpace(point)
		if
			math.abs(own.X) < one.wide / 2 + 0.5
			and own.Y > -1
			and own.Y < one.high + 0.5
			and math.abs(own.Z) < 3
		then
			return true
		end
	end
	local gate = RoomMeasure.boxIn(mine.frame, mine.gate)
	if gate then
		local low, high = gate.low - Vector3.new(1.6, 1, 1.6), gate.high + Vector3.new(1.6, 1, 1.6)
		return at:Max(low) == at and at:Min(high) == at
	end
	return false
end

local function openingsOn(mine: State, floor: number, ground: boolean)
	local low, high = mine.low, mine.high
	local wide, long = math.ceil((high.X - low.X) / CELL), math.ceil((high.Z - low.Z) / CELL)
	-- One row more all round: that is the street.
	local inside: { [number]: boolean } = {}
	local function key(ix: number, iz: number): number
		return ix * 4096 + iz
	end
	local function spot(ix: number, iz: number): (number, number)
		return low.X + (ix - 0.5) * CELL + ASKEW, low.Z + (iz - 0.5) * CELL + ASKEW
	end
	for ix = 1, wide do
		for iz = 1, long do
			local x, z = spot(ix, iz)
			inside[key(ix, iz)] = x < high.X and z < high.Z and roofed(mine, x, floor + 1.5, z)
		end
	end
	for ix = 1, wide do
		for iz = 1, long do
			if not inside[key(ix, iz)] then
				continue
			end
			local x, z = spot(ix, iz)
			for _, out in RoomMeasure.Ways do
				if inside[key(ix + out.X, iz + out.Z)] then
					continue
				end
				for _, up in HEIGHTS do
					local from = Vector3.new(x, floor + up, z)
					local at = from + out * CELL / 2
					if #mine.openings >= MOST_SHUTTERS then
						return
					end
					--[[ Both ways: a look that begins inside a wall does not see it. ]]
					if
						known(mine, at)
						or look(mine, from, out * CELL)
						or look(mine, from + out * CELL, -out * CELL)
					then
						continue
					end
					local opening = openingAt(mine, at, out, floor, ground)
					if opening and opening.wide >= LEAST_WIDE and opening.high >= LEAST_HIGH then
						table.insert(mine.openings, opening)
					end
				end
			end
		end
	end
end

-- ── who is where ────────────────────────────────────────────────────────────

local function rootOf(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

--[[ Whether a point is inside the building: within its box, and under its roof. ]]
local function within(mine: State, point: Vector3): boolean
	local at = mine.frame:PointToObjectSpace(point)
	-- (Whoever leans on the outside of a shutter stands in the doorway's own wall.)
	local low, high = mine.low + Vector3.new(0.9, -1, 0.9), mine.high - Vector3.new(0.9, 0, 0.9)
	if at:Max(low) ~= at or at:Min(high) ~= at then
		return false
	end
	local before = due
	due = math.huge
	local under = roofed(mine, at.X, at.Y + 0.2, at.Z)
	due = before
	return under
end

--[[ Whether a place is cut off by the shutters: inside, or up on the terraces and the roof, for the stairs to them are
     inside. Nothing that has to be reached belongs there, and none of the horde. False wherever nothing is shut. ]]
function ShutRoom.holds(point: Vector3): boolean
	local mine = state
	if not mine or mine.opened then
		return false
	end
	local at = mine.frame:PointToObjectSpace(point)
	local up = at.Y > mine.low.Y + UPSTAIRS
		and at.X > mine.low.X
		and at.X < mine.high.X
		and at.Z > mine.low.Z
		and at.Z < mine.high.Z
	return up or within(mine, point)
end

local function bodies(): ({ Model }, { Model })
	local survivors, infected = Registry.find("SurvivorService"), Registry.find("InfectedService")
	return if survivors and typeof(survivors.getSurvivorCharacters) == "function"
		then survivors:getSurvivorCharacters()
		else {},
		if infected and typeof(infected.getAlive) == "function" then infected:getAlive() else {}
end

local function underIt(opening: Opening, people: { Model }, horde: { Model }): boolean
	for _, list in { people, horde } do
		for _, body in list do
			local root = rootOf(body)
			if root then
				local at = opening.frame:PointToObjectSpace(root.Position)
				local wide = root.Size.X / 2 + 0.6
				if
					math.abs(at.X) < opening.wide / 2 + wide + CLEAR.X
					and math.abs(at.Z) < wide + CLEAR.Z
					and at.Y > -3
					and at.Y < opening.high + 4
				then
					return true
				end
			end
		end
	end
	return false
end

--[[ Free floor near `at` for a body: a place to stand, or nil. For a player not where another one stands:
     friends walk in together and are set down together. ]]
local function standAt(mine: State, at: Vector3, player: boolean?): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local people, horde = bodies()
	local past: { Instance } = table.clone(people) :: any
	table.move(horde, 1, #horde, #past + 1, past)
	params.FilterDescendantsInstances = past
	local floor = Workspace:Raycast(at + UP * 4, UP * -24, params)
	if not floor or floor.Normal.Y < 0.7 then
		return nil
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = past
	local middle = CFrame.new(floor.Position + UP * (STAND + 0.2))
	for _, part in Workspace:GetPartBoundsInBox(middle, Vector3.new(2.6, 4.6, 2.6), overlap) do
		if part.CanCollide then
			return nil
		end
	end
	local stand = floor.Position + UP * STAND
	for _, body in if player then people else {} do
		local root = rootOf(body)
		if root and (root.Position - stand).Magnitude < 2.5 then
			return nil
		end
	end
	return if within(mine, stand) then nil else stand
end

local function setDown(body: Model, at: Vector3, toward: Vector3, player: boolean)
	local root = rootOf(body)
	if not root then
		return
	end
	local humanoid = body:FindFirstChildWhichIsA("Humanoid")
	if humanoid and humanoid.SeatPart then
		humanoid.Sit = false
	end
	if player and not root.Anchored then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
		task.delay(0.5, function()
			if root.Parent and not root.Anchored then
				pcall(function()
					root:SetNetworkOwnershipAuto()
				end)
			end
		end)
	end
	local flat = Vector3.new(toward.X - at.X, 0, toward.Z - at.Z)
	body:PivotTo(CFrame.lookAt(at, at + (if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis)))
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	local whose = Players:GetPlayerFromCharacter(body)
	local moves = Registry.find("MoveWatch")
	if whose and moves then
		moves:excuse(whose, 2, "set down outside the loot room")
	end
end

--[[ In front of the gate, side by side. ]]
local function beforeGate(mine: State): (Vector3?, Vector3)
	local gate = RoomMeasure.boxIn(mine.frame, mine.gate)
	if not gate then
		return nil, Vector3.zero
	end
	local middle, size = (gate.low + gate.high) / 2, gate.high - gate.low
	local thin = if size.X < size.Z then Vector3.xAxis else Vector3.zAxis
	local center = (mine.low + mine.high) / 2
	local out = if (middle - center):Dot(thin) < 0 then -thin else thin
	local along = UP:Cross(out)
	local at = Vector3.new(middle.X, gate.low.Y, middle.Z)
	for _, off in BEFORE_GATE do
		for _, aside in { 0, 3, -3, 6, -6 } do
			local free = standAt(mine, mine.frame:PointToWorldSpace(at + out * off + along * aside), true)
			if free then
				return free, mine.frame:PointToWorldSpace(at)
			end
		end
	end
	return nil, Vector3.zero
end

local function atDoorway(mine: State, from: Vector3): (Vector3?, Vector3)
	local order = {}
	for _, opening in mine.openings do
		if opening.ground then
			table.insert(order, opening)
		end
	end
	table.sort(order, function(a, b)
		return (a.frame.Position - from).Magnitude < (b.frame.Position - from).Magnitude
	end)
	for _, opening in order do
		for _, aside in { 0, 3, -3 } do
			local free = standAt(mine, opening.frame * Vector3.new(aside, 0, OUTSIDE))
			if free then
				return free, opening.frame.Position
			end
		end
	end
	return beforeGate(mine)
end

-- ── the shutters ────────────────────────────────────────────────────────────

local function lower(mine: State, opening: Opening)
	local made = VoltShop.shutter(opening.frame, opening.wide, opening.high, opening.thick)
	made.model.Parent = mine.model
	opening.made = made
end

local function watch(mine: State)
	local now = os.clock()
	if now < mine.stepAt then
		return
	end
	mine.stepAt = now + STEP
	local people, horde = bodies()
	for _, opening in mine.openings do
		if not opening.made and not underIt(opening, people, horde) then
			lower(mine, opening)
		end
	end
	local still: { [Instance]: number } = {}
	for _, body in people do
		local root = rootOf(body)
		if root and within(mine, root.Position) then
			local since = mine.inside[body] or now
			still[body] = since
			if now - since >= INSIDE_FOR then
				local at, toward = beforeGate(mine)
				if not at then
					at, toward = atDoorway(mine, root.Position)
				end
				if at then
					setDown(body, at, toward, true)
					still[body] = nil
				end
			end
		end
	end
	mine.inside = still
	for _, body in horde do
		local root = rootOf(body)
		if root and within(mine, root.Position) then
			local at, toward = atDoorway(mine, root.Position)
			if at then
				setDown(body, at + UP * math.max(root.Size.Y / 2 - 1, 0), at * 2 - toward, false)
			end
		end
	end
end

local function measure(mine: State, near: Vector3?)
	local floors = floorsOf(mine, near)
	for index, floor in floors do
		openingsOn(mine, floor, index == 1)
	end
	mine.measured = true
	local told = {}
	for _, opening in mine.openings do
		table.insert(
			told,
			string.format(
				"%.1f x %.1f%s",
				opening.wide,
				opening.high,
				if opening.ground then "" else " upstairs"
			)
		)
	end
	print(
		string.format(
			"[LootRoom] %s: %s",
			mine.mapId,
			if #told == 0
				then "the loot room has no way in besides its gate, so there is nothing to shut"
				else string.format(
					"%d other ways into the loot room %s: %s",
					#told,
					if mine.opened then "stay open" else "are shut until the gate goes",
					table.concat(told, ", ")
				)
		)
	)
end

local function go(mine: State, seconds: number)
	local thread = mine.thread
	if not thread then
		return
	end
	due = os.clock() + seconds
	local ok, why = coroutine.resume(thread)
	due = math.huge
	if not ok then
		-- A room that could not be shut is open, and nothing in it can be taken before the gate goes.
		warn("[LootRoom] the other ways into the loot room could not be shut: " .. tostring(why))
		mine.measured = true
	end
	if coroutine.status(thread) == "dead" then
		mine.thread = nil
	end
end

-- ── for PuzzleService and the furniture ─────────────────────────────────────

--[[ Shuts the room: `ask` is the map (`mapId`, `root`), the room's model, its gate, something that lies in it, and the
     things that open the gate (`needs`). With `open` it only looks where the doorways are, for the furniture to keep out
     of them, and shuts none. ]]
function ShutRoom.shut(ask: any)
	ShutRoom.clear()
	local frame = if ask.room then frameOf(ask.room) else nil
	local box = if frame then RoomMeasure.boxIn(frame, ask.room) else nil
	if not frame or not box then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.RespectCanCollide = true
	local walls: { Instance } = {}
	for _, part in ask.room:GetDescendants() do
		if
			part:IsA("BasePart") and not (ask.gate and (part == ask.gate or part:IsDescendantOf(ask.gate)))
		then
			table.insert(walls, part)
		end
	end
	params.FilterDescendantsInstances = walls
	local model = Instance.new("Model")
	model.Name = "Volt Shutters"
	local mine: State = {
		mapId = ask.mapId,
		room = ask.room,
		gate = ask.gate,
		frame = frame,
		low = box.low,
		high = box.high,
		params = params,
		openings = {},
		thread = nil,
		measured = false,
		opened = ask.open == true,
		model = model,
		inside = {},
		stepAt = 0,
		trove = Trove.new(),
	}
	state = mine
	for _, thing: Instance in ask.needs or {} do
		if not mine.opened and thing:IsA("PVInstance") and ShutRoom.holds(thing:GetPivot().Position) then
			mine.opened = true
			warn(
				string.format(
					"[LootRoom] %s: %s stands inside the loot room's building and is needed to open the gate, so "
						.. "the other ways in stay open",
					mine.mapId,
					thing.Name
				)
			)
		end
	end
	model.Parent = Workspace
	mine.trove:add(model)
	local thing = ask.within
	local near = if thing and thing:IsA("PVInstance") then thing:GetPivot().Position else nil
	mine.thread = coroutine.create(function()
		measure(mine, near)
	end)
	local step: RBXScriptConnection
	step = mine.trove:connect(RunService.Heartbeat, function()
		if not mine.measured then
			go(mine, SHARE)
		elseif mine.opened then
			mine.trove:remove(step)
		else
			watch(mine)
		end
	end)
	mine.trove:connect(ask.root.AncestryChanged, function()
		if state == mine and not ask.root:IsDescendantOf(Workspace) then
			ShutRoom.clear()
		end
	end)
end

--[[ The openings, once they are known: nil while they are not, and when nothing is shut an empty list. `now` measures
     the rest of them in one go. ]]
function ShutRoom.openings(now: boolean?): { Opening }?
	local mine = state
	if not mine then
		return {}
	end
	if now and not mine.measured then
		-- (Whoever asks may be a thread with a share of its own.)
		go(mine, math.huge)
	end
	return if mine.measured then mine.openings else nil
end

--[[ The gate goes, and all of them with it. ]]
function ShutRoom.open()
	local mine = state
	if not mine or mine.opened then
		return
	end
	mine.opened = true
	local audio = Registry.find("AudioService")
	local sounding: { Vector3 } = {}
	for _, opening in mine.openings do
		local made = opening.made
		if not made then
			continue
		end
		local slab: BasePart, bar: BasePart = made.slab, made.bar
		slab.CanCollide = false
		slab.CanQuery = false
		local info = TweenInfo.new(ROLL, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		local size = Vector3.new(slab.Size.X, 0.1, slab.Size.Z)
		TweenService:Create(slab, info, {
			Size = size,
			CFrame = slab.CFrame + UP * (slab.Size.Y - size.Y) / 2,
		}):Play()
		TweenService:Create(bar, info, { CFrame = bar.CFrame + UP * (slab.Size.Y - 0.2) }):Play()
		mine.trove:add(task.delay(ROLL + 0.1, function()
			slab:Destroy()
			bar:Destroy()
		end))
		local at = opening.frame.Position
		local near = #sounding >= MOST_SOUNDS
		for _, other in sounding do
			near = near or (other - at).Magnitude < SOUNDS_APART
		end
		if not near and audio and typeof(audio.playOn) == "function" then
			table.insert(sounding, at)
			pcall(audio.playOn, audio, AudioConfig.Generator.Gate, made.box)
		end
	end
end

--[[ Takes them away: a round that ends, one that begins, a map that goes. ]]
function ShutRoom.clear()
	local mine = state
	if not mine then
		return
	end
	state = nil
	mine.thread = nil
	mine.trove:destroy()
end

return ShutRoom
