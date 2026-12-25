--!nonstrict
--[[
	AlarmService — the parked cars that go off when somebody shoots one.

	A stray bullet hits a car with a small red light on its dash. Its lights blink, its horn goes for
	twenty-five seconds, and every Common in earshot walks to the CAR, not to the team. Get away from
	it, shoot it once more to shut it up, or use it: they are all standing round one spot, and there is
	a molotov in your hand.

	── NOTHING IS PLACED ───────────────────────────────────────────────────────
	The cars are the map's own, found by name as the map loads, a slice of it a frame as Events/Lamps
	does: a model with one of WORDS in its name as a whole word ("Police Car", "Truck2", "Old_Van", not
	"Cardboard" and not "Bus Stop": see NOT_AFTER) that is as long as a car. A map with no such model has
	shop alarms instead, a box over a window that the game may break, and at most MOST of them. With no
	such window either there are none. The Output says once per map what was found.

	── ARMED BY AN EVENT, SET OFF BY A SHOT ────────────────────────────────────
	Events/Events/CarAlarm is drawn like any event and asks `arm` for one near the team: the red light
	comes on and nobody is told. It stays armed for the rest of the round. At most MOST a round.

	Only a shot or a blow somebody aimed sets one off: DestructionService hears every bullet and every
	swing that meets the world and tells this file about the parts it `watch`es. The turret's shots, a
	Tank's rock, a Charger and every blast go elsewhere or carry another cause, and do nothing.

	── AND THEY GO TO THE CAR ──────────────────────────────────────────────────
	As to a pipe bomb (InfectedBrain:lureTo), but each to a place beside the car where a body can stand:
	its middle is inside it, and nobody can walk there. No specials and no sleepers. When it stops they
	are let go at once and come for the nearest survivor. In a wave a few more hear it and come
	(DirectorService:sendFrom).

	The red light, the blinking ones and the box stand in Workspace.FL_Alarms and not in the map, whose
	own parts are never written to. Everything goes when the round does.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)

local ModelKit = require(script.Parent.Parent.Round.Campaign.ModelKit)

local GA = Attributes.Game

-- ── what a car is ───────────────────────────────────────────────────────────

local WORDS = {
	car = true,
	truck = true,
	van = true,
	taxi = true,
	bus = true,
	police = true,
	ambulance = true,
	jeep = true,
	sedan = true,
	suv = true,
	pickup = true,
	-- Not all of them take a plain s.
	buses = true,
}
--[[ A car word with one of these right after it is a thing ABOUT cars: "Bus Stop", "Police Station",
     "Car Park". ]]
local NOT_AFTER = {}
for word in
	string.gmatch(
		"stop station park parking lot wash sign door doors key seat seats wheel wheels tire tires tyre garage shop "
			.. "dealer dealership bench tape line lines barrier barricade cone light lights shelter officer badge radio "
			.. "road lane ramp port crate box bay depot dock poster zone department spawn spawner node part parts",
		"%a+"
	)
do
	NOT_AFTER[word] = true
end
local LONG_MIN, LONG_MAX = 8, 34 -- studs, its longest side along the ground
local WIDE_MIN = 3
local HIGH_MIN, HIGH_MAX = 2.5, 16

local SLICE = 300 -- instances of the map looked at in a frame

-- ── the alarm ───────────────────────────────────────────────────────────────

local MOST = 2 -- armed in one round
local NEAR, FAR = 30, 180 -- studs from the team it is armed at
local AMONG = 4 -- one of the so many nearest

local HORN_SECONDS = 25
local HONK_EVERY, HONK_LONG = 0.9, 0.45
local DEAF_SECONDS = 2 -- the rest of the burst that set it off does not silence it

local EARSHOT = 150
local CALL_EVERY = 0.4
local CALLED_BASE, CALLED_EACH, CALLED_MOST = 6, 4, 24 -- of the horde, by how many are playing
local MORE_BASE, MORE_MOST = 2, 6 -- and new ones, in a wave
local MORE_RADIUS = 90

local STAND_OUT = 3.5 -- how far off the car's side they stand
local STAND_STEP = 5 -- no further up or down than this from the car's own floor
local STANDS_LEAST = 3 -- with fewer places round it, it stands in a wall or out of the map

local RED = Color3.fromRGB(255, 40, 30)
local AMBER = Color3.fromRGB(255, 170, 60)
-- As bright as it can be and still be amber on the wall beside it (docs/LOOK.md, "Light, drops and screens").
local AMBER_BRIGHT = 1.2
local BOX_COLOR = Color3.fromRGB(150, 32, 28)
local LINE = "Car alarm! They're going for it."
local LINE_SHOP = "Shop alarm! They're going for it."

type Host = {
	kind: string, -- "Car" | "Shop"
	name: string,
	body: Instance, -- the car, or the pane
	state: string, -- "Free" | "Armed" | "Sounding" | "Done"
	at: Vector3,
	rig: any,
	stands: { Vector3 },
}

local AlarmService = {}

local serviceTrove = Trove.new()
local random = Random.new()

local hosts: { Host } = {}
local hostsOf: Instance? = nil -- the map they are on
local generation = 0
local armedCount = 0
-- The one that is going off, with its clocks; one at a time.
local going: any = nil

-- ── finding them ────────────────────────────────────────────────────────────

--[[ Whether a name says car, one of WORDS as a whole word: camelCase and digits split ("PoliceCar2"),
     a plural s forgiven, and not when the next word makes it a thing about cars. ]]
function AlarmService.namesCar(name: string): boolean
	local spaced = string.gsub(name, "(%l)(%u)", "%1 %2")
	local words = {}
	for word in string.gmatch(string.lower(spaced), "%a+") do
		table.insert(words, word)
	end
	for index, word in words do
		local single = if string.sub(word, -1) == "s" then string.sub(word, 1, -2) else word
		if (WORDS[word] or WORDS[single]) and not NOT_AFTER[words[index + 1] or ""] then
			return true
		end
	end
	return false
end

type Box = { at: Vector3, along: Vector3, across: Vector3, long: number, wide: number, high: number }

--[[ The box round something as it stands in the world: its middle, its two level sides with the longer
     one first, and its height. A model from the toolbox may lie on any of its own axes, so its up is
     whichever of them points up the most. ]]
local function boxOf(instance: Instance): Box
	local frame, size = ModelKit.bounds(instance)
	local sides = {
		{ way = frame.RightVector, reach = size.X },
		{ way = frame.UpVector, reach = size.Y },
		{ way = frame.LookVector, reach = size.Z },
	}
	table.sort(sides, function(a, b): boolean
		return math.abs(a.way.Y) > math.abs(b.way.Y)
	end)
	local up, along, across = sides[1], sides[2], sides[3]
	if across.reach > along.reach then
		along, across = across, along
	end
	local function level(way: Vector3, other: Vector3): Vector3
		local flat = Vector3.new(way.X, 0, way.Z)
		return if flat.Magnitude > 0.2 then flat.Unit else other
	end
	local first = level(along.way, Vector3.xAxis)
	return {
		at = frame.Position,
		along = first,
		across = level(across.way, Vector3.new(-first.Z, 0, first.X)),
		long = along.reach,
		wide = across.reach,
		high = up.reach,
	}
end

-- As long, as wide and as high as something people drive.
local function sizedLikeCar(instance: Instance): boolean
	local ok, box = pcall(boxOf, instance)
	return ok
		and box.long >= LONG_MIN
		and box.long <= LONG_MAX
		and box.wide >= WIDE_MIN
		and box.high >= HIGH_MIN
		and box.high <= HIGH_MAX
end

local function newHost(kind: string, body: Instance): Host
	return {
		kind = kind,
		name = body.Name,
		body = body,
		state = "Free",
		at = (ModelKit.bounds(body)).Position,
		rig = nil,
		stands = {},
	}
end

--[[ The walk: cars, and the glass a map without cars makes do with. `goOn` runs between slices and says
     whether to go on. A car is not looked into: its own "Car Door" and "Car Glass" are its. ]]
local function walk(root: Instance, goOn: () -> boolean): ({ Host }?, { BasePart })
	local cars: { Host }, panes: { BasePart } = {}, {}
	local stack = root:GetChildren()
	local seen = 0
	while #stack > 0 do
		local node = table.remove(stack) :: Instance
		seen += 1
		if seen % SLICE == 0 and not goOn() then
			return nil, panes
		end
		if
			(node:IsA("Model") or node:IsA("MeshPart"))
			and AlarmService.namesCar(node.Name)
			and sizedLikeCar(node)
		then
			table.insert(cars, newHost("Car", node))
			continue
		end
		if node:IsA("BasePart") and node.Material == Enum.Material.Glass then
			table.insert(panes, node)
		end
		for _, child in node:GetChildren() do
			table.insert(stack, child)
		end
	end
	return cars, panes
end

-- "Police Car, Van x2": what the Output calls them.
local function listed(found: { Host }): string
	local count, order = {}, {}
	for _, host in found do
		if not count[host.name] then
			table.insert(order, host.name)
		end
		count[host.name] = (count[host.name] or 0) + 1
	end
	table.sort(order)
	local out = {}
	for index, name in order do
		if index > 12 then
			table.insert(out, "...")
			break
		end
		table.insert(out, if count[name] > 1 then string.format("%s x%d", name, count[name]) else name)
	end
	return table.concat(out, ", ")
end

--[[ Looks the live map over, unless that is done or being done. Called at a round's prep and when a
     map loads. ]]
function AlarmService:warm()
	local maps = Registry.find("MapService")
	local root = maps and maps:getCurrentRoot()
	if not root or hostsOf == root then
		return
	end
	hostsOf = root
	table.clear(hosts)
	generation += 1
	local mine = generation
	task.defer(function()
		local function nextFrame(): boolean
			task.wait()
			return generation == mine and root.Parent ~= nil
		end
		local cars, panes = walk(root, nextFrame)
		if not cars or generation ~= mine then
			return
		end
		if #cars > 0 then
			table.move(cars, 1, #cars, 1, hosts)
			print(
				string.format(
					"[AlarmService] %s: %d car(s) can have an alarm: %s",
					root.Name,
					#cars,
					listed(cars)
				)
			)
			return
		end
		local destruction = Registry.find("DestructionService")
		for index, pane in panes do
			if index % SLICE == 0 and not nextFrame() then
				return
			end
			if pane.Parent and destruction and destruction:isBreakable(pane) then
				table.insert(hosts, newHost("Shop", pane))
			end
		end
		print(
			if #hosts > 0
				then string.format(
					"[AlarmService] %s: no car by name, so shop alarms: %d window(s) can have one",
					root.Name,
					#hosts
				)
				else string.format(
					"[AlarmService] %s: no car by name and no window that breaks, so no alarms here",
					root.Name
				)
		)
	end)
end

-- ── what stands on them ─────────────────────────────────────────────────────

local function folderNow(): Folder
	local folder = Workspace:FindFirstChild("FL_Alarms")
	if folder and folder:IsA("Folder") then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "FL_Alarms"
	made.Parent = Workspace
	return made
end

-- A small part to look at: nothing walks into it, and no ray but the box's finds it.
local function trinket(name: string, size: Vector3, frame: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function lightOn(part: BasePart, color: Color3, range: number, brightness: number): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Enabled = false
	light.Parent = part
	return light
end

local function glow(entry: { part: BasePart, light: PointLight? }, on: boolean)
	entry.part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if entry.light then
		entry.light.Enabled = on
	end
end

--[[ Where bodies can stand round it: floor within a step of its own, not in anything, twelve places at
     the most. ]]
local function standsRound(host: Host, box: Box): { Vector3 }
	local along, across, long, wide = box.along, box.across, box.long, box.wide
	local bottom = box.at.Y - box.high / 2
	local out = {}
	local function offer(a: number, b: number)
		local point = box.at + along * a + across * b
		local floor =
			ModelKit.groundBelow(Vector3.new(point.X, bottom + 2, point.Z), { host.body }, STAND_STEP + 2)
		if not floor or math.abs(floor.Y - bottom) > STAND_STEP then
			return
		end
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = { Workspace:FindFirstChild("Infected") or host.body }
		overlap.RespectCanCollide = true
		if
			#Workspace:GetPartBoundsInBox(
				CFrame.new(floor + Vector3.yAxis * 3.4),
				Vector3.new(2, 4, 2),
				overlap
			) == 0
		then
			table.insert(out, floor + Vector3.yAxis * 3)
		end
	end
	local a, b = long / 2 + STAND_OUT, wide / 2 + STAND_OUT
	for _, share in { -0.66, -0.22, 0.22, 0.66 } do
		offer(share * long / 2, b)
		offer(share * long / 2, -b)
	end
	offer(a, wide / 4)
	offer(a, -wide / 4)
	offer(-a, wide / 4)
	offer(-a, -wide / 4)
	return out
end

--[[ A car's lights: two amber ones a side of each end, on whatever the ray meets there, and the small
     red one on top of the lower end, which is the hood or near enough, by the windshield. ]]
local function dressCar(host: Host, box: Box, folder: Instance)
	local rig = host.rig
	local along, across, long, wide = box.along, box.across, box.long, box.wide
	local params = RaycastUtil.including({ host.body })
	local lowest: Vector3? = nil
	for _, sign in { -1, 1 } do
		local out = along * sign
		for _, side in { -1, 1 } do
			local from = box.at
				+ out * (long / 2 + 3)
				+ across * (side * wide * 0.32)
				- Vector3.yAxis * box.high * 0.12
			local hit = Workspace:Raycast(from, -out * (long / 2 + 2), params)
			local at = if hit then hit.Position else from - out * 3
			local lamp = trinket(
				"AlarmBlinker",
				Vector3.new(0.8, 0.4, 0.2),
				CFrame.lookAt(at, at + out),
				AMBER,
				folder
			)
			-- One light an end does for both.
			table.insert(rig.amber, {
				part = lamp,
				light = if side == 1 then lightOn(lamp, AMBER, 22, AMBER_BRIGHT) else nil,
			})
		end
		local over = box.at + out * long * 0.24 + Vector3.yAxis * (box.high / 2 + 2)
		local top = Workspace:Raycast(over, -Vector3.yAxis * (box.high + 2), params)
		if top and (not lowest or top.Position.Y < lowest.Y) then
			lowest = top.Position
		end
	end
	local dash = (lowest or box.at + Vector3.yAxis * box.high / 2) + Vector3.yAxis * 0.12
	local red = trinket("AlarmLight", Vector3.new(0.35, 0.24, 0.35), CFrame.new(dash), RED, folder)
	rig.red = { part = red, light = lightOn(red, RED, 7, 1.4) }
end

--[[ A shop's: a red box on the wall over its window, on the side with more room in front of it. The box
     is what is shot to stop it, for the window is gone by then, so rays find it. ]]
local function dressShop(host: Host, folder: Instance)
	local rig = host.rig
	local pane = host.body :: BasePart
	local size, frame = pane.Size, pane.CFrame
	-- The way it faces: its thinnest side.
	local face = if size.X <= size.Y and size.X <= size.Z
		then frame.RightVector
		elseif size.Z <= size.Y then frame.LookVector
		else frame.UpVector
	face = Vector3.new(face.X, 0, face.Z)
	face = if face.Magnitude > 0.1 then face.Unit else Vector3.zAxis
	local params = RaycastUtil.excluding({ pane })
	local function room(way: Vector3): number
		local hit = Workspace:Raycast(frame.Position, way * 60, params)
		return if hit then hit.Distance else 60
	end
	if room(-face) > room(face) then
		face = -face
	end
	local half = math.abs(frame.RightVector.Y) * size.X / 2
		+ math.abs(frame.UpVector.Y) * size.Y / 2
		+ math.abs(frame.LookVector.Y) * size.Z / 2
	local over = frame.Position + Vector3.yAxis * (half + 1)
	local wall = Workspace:Raycast(over + face * 4, -face * 6, params)
	local at = if wall then wall.Position else over
	local box = trinket(
		"AlarmBox",
		Vector3.new(1.3, 1.1, 0.7),
		CFrame.lookAt(at + face * 0.3, at + face * 2),
		BOX_COLOR,
		folder
	)
	box.CanQuery = true
	rig.box = box
	local red = trinket(
		"AlarmLight",
		Vector3.new(0.35, 0.35, 0.2),
		CFrame.lookAt(at + face * 0.72, at + face * 2),
		RED,
		folder
	)
	rig.red = { part = red, light = lightOn(red, RED, 8, 1.4) }
	local lamp = trinket(
		"AlarmBlinker",
		Vector3.new(0.9, 0.3, 0.3),
		CFrame.lookAt(at + face * 0.4 + Vector3.yAxis * 0.7, at + face * 2 + Vector3.yAxis * 0.7),
		AMBER,
		folder
	)
	table.insert(rig.amber, { part = lamp, light = lightOn(lamp, AMBER, 24, AMBER_BRIGHT) })
	host.at = at
end

local function eachBody(host: Host, visit: (BasePart) -> ())
	if host.rig and host.rig.box then
		visit(host.rig.box)
	end
	if host.body:IsA("BasePart") then
		visit(host.body)
	end
	for _, part in host.body:GetDescendants() do
		if part:IsA("BasePart") then
			visit(part)
		end
	end
end

local function unwatch(host: Host)
	local destruction = Registry.find("DestructionService")
	if destruction and typeof(destruction.watch) == "function" then
		eachBody(host, function(part)
			destruction:watch(part, nil)
		end)
	end
end

-- Quiet, dark and forgotten: its things come off it, and it will not go off again this round.
local function strip(host: Host)
	unwatch(host)
	if host.rig then
		host.rig.folder:Destroy()
		host.rig = nil
	end
	host.state = "Done"
end

-- ── going off ───────────────────────────────────────────────────────────────

--[[ Lets go of everybody it called and of nobody else, and sends each at the nearest survivor. A body
     whose lure merely runs out only looks about, and beside a car it sees nobody: half a wave stood
     there for good. The hold on a forced target is short (InfectedBrain:setTarget); then it decides for
     itself again. One that something else has called since keeps that. ]]
local function letGo(run: any)
	local infected = Registry.find("InfectedService")
	local survivors = Registry.find("SurvivorService")
	if not infected or not survivors then
		return
	end
	local people = survivors:getSurvivorCharacters()
	for model, spot in run.called do
		local brain = infected:getBrain(model)
		local root = RigUtil.getRoot(model)
		if not brain or not root or (brain.lurePosition ~= nil and brain.lurePosition ~= spot) then
			continue
		end
		brain.lureUntil = 0
		local best, gap = nil, math.huge
		for _, character in people do
			local body = RigUtil.getRoot(character)
			local distance = if body then (body.Position - root.Position).Magnitude else math.huge
			if distance < gap then
				best, gap = character, distance
			end
		end
		if best then
			brain:setTarget(best)
		end
	end
end

local function finish()
	local run = going
	if not run then
		return
	end
	going = nil
	letGo(run)
	strip(run.host)
end

--[[ Calls the nearest Commons in earshot to the places round it. One that has got there is called again,
     or it would turn round and go for somebody. One that something else has called, a pipe bomb or the
     Witch, is left to it. ]]
local function call(run: any)
	local infected = Registry.find("InfectedService")
	if not infected then
		return
	end
	local host = run.host
	local near = {}
	for _, model in infected:getAlive(Enums.Infected.Common) do
		local root = RigUtil.getRoot(model)
		if root and not infected:isDormant(model) then
			local distance = (root.Position - host.at).Magnitude
			if distance <= EARSHOT then
				table.insert(near, { model = model, root = root, distance = distance })
			end
		end
	end
	table.sort(near, function(a, b): boolean
		return a.distance < b.distance
	end)
	local left = HORN_SECONDS - run.gone
	for index = 1, math.min(#near, run.limit) do
		local entry = near[index]
		local brain = infected:getBrain(entry.model)
		if not brain then
			continue
		end
		local spot = run.called[entry.model]
		if not spot then
			-- The nearest place, one in for each body that has it already.
			local best = math.huge
			for place, at in host.stands do
				local score = (at - entry.root.Position).Magnitude + (run.taken[place] or 0) * 7
				if score < best then
					best, spot = score, at
					run.place = place
				end
			end
			run.taken[run.place] = (run.taken[run.place] or 0) + 1
			run.called[entry.model] = spot
		end
		if brain.lurePosition == nil then
			brain:lureTo(spot, left)
		end
	end
end

local function setOff(host: Host)
	if going or host.state ~= "Armed" then
		return
	end
	host.state = "Sounding"
	local survivors = Registry.find("SurvivorService")
	local team = if survivors then #survivors:getAliveSurvivors() else 1
	going = {
		host = host,
		gone = 0,
		nextHonk = 0,
		quietAt = 0,
		nextCall = 0,
		lit = nil,
		called = {},
		taken = {},
		place = 1,
		limit = math.min(CALLED_BASE + CALLED_EACH * team, CALLED_MOST),
	}
	glow(host.rig.red, true)
	local round = Registry.find("RoundService")
	if round then
		round:announce("", if host.kind == "Car" then LINE else LINE_SHOP)
	end
	local director = Registry.find("DirectorService")
	if
		director
		and typeof(director.sendFrom) == "function"
		and Workspace:GetAttribute(GA.WavePhase) == "Active"
	then
		director:sendFrom(host.at, Enums.Infected.Common, math.min(MORE_BASE + team, MORE_MOST), MORE_RADIUS)
	end
	print(string.format("[AlarmService] the alarm on %s has been set off", host.name))
end

-- A bullet or a blow on one of its parts (DestructionService:watch).
local function struck(host: Host)
	if host.state == "Armed" then
		setOff(host)
	elseif going and going.host == host and going.gone >= DEAF_SECONDS then
		finish()
	end
end

-- ── API ─────────────────────────────────────────────────────────────────────

-- The ones that could be armed for a team at `centre`, the nearest first.
local function free(centre: Vector3): { Host }
	local out = {}
	local destruction = Registry.find("DestructionService")
	for _, host in hosts do
		local gap = (host.at - centre).Magnitude
		if
			host.state == "Free"
			and host.body.Parent ~= nil
			and gap >= NEAR
			and gap <= FAR
			and (host.kind == "Car" or (destruction ~= nil and destruction:isBreakable(host.body)))
		then
			table.insert(out, host)
		end
	end
	table.sort(out, function(a, b): boolean
		return (a.at - centre).Magnitude < (b.at - centre).Magnitude
	end)
	return out
end

function AlarmService:canArm(centre: Vector3): boolean
	return armedCount < MOST and #free(centre) > 0
end

--[[ Arms one near `centre` and says whether it did: its light comes on, and from now on a shot sets it
     off. One of the nearest few, so the same car is not the one every time. ]]
function AlarmService:arm(centre: Vector3): boolean
	local destruction = Registry.find("DestructionService")
	if armedCount >= MOST or not destruction or typeof(destruction.watch) ~= "function" then
		return false
	end
	local pool = free(centre)
	while #pool > 0 do
		local host = table.remove(pool, random:NextInteger(1, math.min(AMONG, #pool))) :: Host
		local box = boxOf(host.body)
		if host.kind == "Shop" then
			-- A window sits up in its wall: they stand under it, inside and out.
			local floor = ModelKit.groundBelow(box.at + box.across * STAND_OUT, { host.body }, 16)
				or ModelKit.groundBelow(box.at - box.across * STAND_OUT, { host.body }, 16)
			if floor then
				box.high = math.max((box.at.Y - floor.Y) * 2, box.high)
			end
		end
		host.at = box.at
		local stands = standsRound(host, box)
		if #stands >= STANDS_LEAST then
			host.stands = stands
			local folder = Instance.new("Folder")
			folder.Name = host.name
			folder.Parent = folderNow()
			host.rig = { folder = folder, amber = {}, red = nil, box = nil }
			if host.kind == "Car" then
				dressCar(host, box, folder)
			else
				dressShop(host, folder)
			end
			host.state = "Armed"
			armedCount += 1
			eachBody(host, function(part)
				destruction:watch(part, function()
					struck(host)
				end)
			end)
			print(
				string.format(
					"[AlarmService] the alarm on %s at (%d, %d, %d) is armed, %d studs from the team",
					host.name,
					math.round(host.at.X),
					math.round(host.at.Y),
					math.round(host.at.Z),
					math.floor((host.at - centre).Magnitude)
				)
			)
			return true
		end
		host.state = "Done" -- walled in, or out of the map: not this one, all round
	end
	return false
end

-- How many of each: what the map has, what is armed, and whether one is going off. For tests and the Output.
function AlarmService:tally(): (number, number, boolean)
	return #hosts, armedCount, going ~= nil
end

-- Everything off and every car free again.
function AlarmService:reset()
	finish()
	for _, host in hosts do
		if host.state == "Armed" then
			strip(host)
		end
		host.state = "Free"
	end
	armedCount = 0
	local folder = Workspace:FindFirstChild("FL_Alarms")
	if folder then
		folder:Destroy()
	end
end

-- ── the clock ───────────────────────────────────────────────────────────────

local blinkClock = 0

local function step(dt: number)
	if armedCount == 0 or Workspace:GetAttribute(GA.Paused) == true then
		return
	end

	-- The red light, one short blink every second and a half.
	blinkClock = (blinkClock + dt) % 1.5
	for _, host in hosts do
		if host.state == "Armed" then
			if
				host.body.Parent == nil
				or (host.kind == "Shop" and host.body:GetAttribute(Attributes.Destruction.Broken) == true)
			then
				-- Gone, or a blast nobody aimed at it took the window: then there is nothing to set off.
				strip(host)
			else
				local on = blinkClock < 0.3
				if host.rig.on ~= on then
					host.rig.on = on
					glow(host.rig.red, on)
				end
			end
		end
	end

	local run = going
	if not run then
		return
	end
	run.gone += dt
	if run.gone >= HORN_SECONDS or run.host.body.Parent == nil then
		finish()
		return
	end
	if run.gone >= run.nextHonk then
		run.nextHonk += HONK_EVERY
		run.quietAt = run.gone + HONK_LONG
		local audio = Registry.find("AudioService")
		if audio then
			audio:play("Event", "CarHorn", run.host.at)
		end
	end
	-- With the horn, a little over once a second: slower than anything that can hurt somebody's eyes.
	local lit = run.gone < run.quietAt
	if run.lit ~= lit then
		run.lit = lit
		for _, entry in run.host.rig.amber do
			glow(entry, lit)
		end
	end
	if run.gone >= run.nextCall then
		run.nextCall = run.gone + CALL_EVERY
		call(run)
	end
end

function AlarmService:start()
	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		serviceTrove:add(maps.mapChanged:connect(function()
			self:reset()
			hostsOf = nil
			table.clear(hosts)
			generation += 1
			self:warm()
		end))
	end
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		local state = Workspace:GetAttribute(GA.RoundState)
		if state ~= Enums.RoundState.InProgress then
			self:reset()
		end
		if state == Enums.RoundState.Starting then
			self:warm()
		end
	end)
	serviceTrove:connect(RunService.Heartbeat, step)
end

function AlarmService:destroy()
	serviceTrove:destroy()
	self:reset()
end

Registry.register("AlarmService", AlarmService)

return AlarmService
