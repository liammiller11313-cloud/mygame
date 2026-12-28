--!nonstrict
--[[
	Scene — the workbench itself: a real one, with a lamp over it, that this screen's camera looks at.

	It stands high over every map (GunsmithConfig.Bench.At), on this client and nowhere else, and only as
	long as somebody sits at it. UI/GunsmithController decides what happens, UI/Gunsmith/Glass writes on the
	glass in front of it, and this is everything that can be touched: the gun on the mat (OnMat), the drawer
	(Drawer), the lamp (Light), the camera (View), and the small things that make it somebody's bench.

	── ONE CLOCK ───────────────────────────────────────────────────────────────
	Everything that moves is moved by `step`, once a frame. Nothing is created in it. A flight, a turn of the
	key, a breath of paint: each is a row with a time in it, and one that is interrupted lands where it was
	going, so that whatever is asked for next starts from something that is true.

	── WITHOUT MOTION ──────────────────────────────────────────────────────────
	With less motion set (UiMotion.isReduced) nothing flies, glides, flickers or breathes: a part is in the
	drawer and then it is on the gun. What is heard stays.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local SmithPieces = require(Shared.Util.SmithPieces)
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.Parent.UiMotion)
local UiSound = require(script.Parent.Parent.UiSound)
local Drawer = require(script.Parent.Drawer)
local Light = require(script.Parent.Light)
local OnMat = require(script.Parent.OnMat)
local Pieces = require(script.Parent.Pieces)
local View = require(script.Parent.View)

local ease = UiMotion.ease
local SMITH = UITheme.Gunsmith

local Scene = {}
Scene.__index = Scene

-- ── where things are, in the bench's frame ──────────────────────────────────

--[[ The lamp hangs higher than it was modeled: from where one sits, its shade would hang in front of the
     shelf. ]]
local LAMP_UP = 3.3
local LAMP = Vector3.new(-0.4, 5.4 + LAMP_UP, 0.3)
-- What stands on the bench as it was modeled.
local STANDING = {
	"GS_Top",
	"GS_Mat",
	"GS_Shelf",
	"GS_Board",
	"GS_Face",
	"GS_Vise",
	"GS_ToolRoll",
	"GS_Mug",
	"GS_Radio",
	"GS_Oil",
	"GS_Rag",
	"GS_Jar",
	"GS_Brushes",
}
-- Of those, what loses its specks on a phone or a tablet while it is built out of blocks: large things with
-- lines, nails and holes in them. On a small one, as a walrus, a speck is an eye.
local LARGE = { GS_Top = true, GS_Mat = true, GS_Shelf = true, GS_Board = true, GS_Face = true }
-- And what stands somewhere else than it was modeled, so that it can be seen beside the clipboard: from, to, turn.
local MOVED = {
	GS_LabelMaker = { Vector3.new(3.0, 0.63, -2.72), Vector3.new(1.75, 0.63, -2.7), 6 },
	GS_Block = { Vector3.new(-2.2, 0, 1.87), Vector3.new(-1.95, 0, 1.87), 0 },
	GS_Wally = { Vector3.new(4.15, 0.63, -2.7), Vector3.new(2.75, 0, -1.82), -14 },
}
-- The holes of the block, from the first.
local HOLE = Vector3.new(-3.3, 0.07, 1.76)
local HOLE_ACROSS, HOLE_DEEP, HOLES_A_ROW = 0.3, 0.22, 10
--[[ The canvas that is let down in front of the tools while one looks for another gun: behind guns, the white
     outlines of the tools on the pegboard would be a second drawing. Its width, its top and its foot, and how
     far back it hangs, just before the board. ]]
local CANVAS = { wide = 15.7, top = 6.34, foot = 0.68, back = -3.33 }

local PLACES = {
	Paint = Vector3.new(-2.35, 0.52, -2.2),
	Charm = Vector3.new(0.05, 0.52, -2.2),
	Name = Vector3.new(1.95, 0.52, -2.2),
	Block = Vector3.new(-1.95, 0.1, 2.16),
	Strip = Vector3.new(-0.35, -0.3, 2.6),
	Mat = Vector3.new(-0.35, 0.05, 0),
}

-- ── how long things take ────────────────────────────────────────────────────

local GLIDE = 0.45
local FLY = 0.5
local HOME = 0.36
local ARC = 1.15
-- The key: down to its screw, three turns, away.
local KEY = { down = 0.2, turn = 0.17, turns = 3, up = 0.18 }
-- The can: up and over to the muzzle, shaken, along the gun, and home.
local SPRAY = { up = 0.32, shake = 0.34, along = 0.85, home = 0.34 }
local PUFFS = 10
local DROP = 0.2
local DROP_GAP = 0.13
-- The chain, and the lamp that does not catch at once.
local DARK = 0.32
local STRIKE = { 0.06, 0.08, 0.05, 0.1 }
local LEAST = 0.03
local DIP_EVERY = { 24, 38 }

local random = Random.new()

--[[ Somebody who goes through the paints hears the can once, and then a softer one for each that comes within
     AGAIN seconds of the last. One within a moment of it says nothing: it is still that can. ]]
local AGAIN, MOMENT = 4, 1
local SOFTER = 0.45

local function sound(cue: any, scale: number?)
	UiSound.play(cue, scale)
end

local function hiss(self)
	local since = self.clock - (self.sprayed or -math.huge)
	if since < MOMENT then
		return
	end
	self.sprayed = self.clock
	local cue = AudioConfig.UI.SprayPaint
	if since < AGAIN then
		cue = table.clone(cue)
		cue.volume *= SOFTER
	end
	sound(cue)
end

--[[ The key at a part, at its first, second or third turn. The recording plays once and goes on through all of
     them. Without it each turn clicks. ]]
local function ratchet(turn: number)
	local cue = AudioConfig.UI.Wrench
	if cue.refused then
		sound(cue, 0.9 + (turn - 1) * 0.06)
	elseif turn == 1 then
		sound(cue)
	end
end

-- ── building it ─────────────────────────────────────────────────────────────

local function slab(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Material = Enum.Material.WoodPlanks
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function stand(self)
	local bench, set = self.bench, self.set
	for _, name in STANDING do
		local piece = Pieces.take(name, set)
		if self.touch and LARGE[name] then
			Pieces.thin(piece)
		end
		Pieces.put(piece, bench)
		-- The light comes from behind the board: it lets it through.
		if name == "GS_Board" then
			Pieces.shadow(piece, false)
		end
	end
	for name, place in MOVED do
		local frame = bench
			* CFrame.new(place[2])
			* CFrame.Angles(0, math.rad(place[3]), 0)
			* CFrame.new(-place[1])
		local piece = Pieces.take(name, set)
		Pieces.put(piece, frame)
		self[name] = piece
	end
	-- (In front of the board, and not there until it is asked for.)
	self.canvas = slab(set, "Canvas", Vector3.one, bench, SMITH.Canvas)
	self.canvas.Material = Enum.Material.Fabric
	self.rail = slab(set, "Rail", Vector3.new(CANVAS.wide, 0.12, 0.09), bench, SMITH.Wood)
	self.canvas.Parent, self.rail.Parent = nil, nil
	self.tools = Pieces.take("GS_BoardTools", set)
	Pieces.put(self.tools, bench)
	Pieces.shadow(self.tools, false)
	local lamp = Pieces.take("GS_Lamp", set)
	Pieces.put(lamp, bench * CFrame.new(0, LAMP_UP, 0))
	Pieces.shadow(lamp, false)
	-- What glows in it, when it is of parts. A modeled one has its light in its picture.
	local bulbs = {}
	for _, part in Pieces.parts(lamp) do
		if part.Material == Enum.Material.Neon then
			table.insert(bulbs, part)
		end
	end
	-- The room round it: a floor and a wall in the dark, so that what is beside the bench is not the sky.
	slab(set, "Floor", Vector3.new(60, 0.4, 44), bench * CFrame.new(0, -3.45, 8), Color3.fromRGB(26, 19, 14))
	slab(set, "Wall", Vector3.new(60, 26, 0.4), bench * CFrame.new(0, 9, -3.85), Color3.fromRGB(44, 33, 25))

	-- Wally's head sits on his neck and turns by itself.
	local neck = SmithPieces.point(self.GS_Wally, "Neck")
	self.neck = if neck
		then bench:ToObjectSpace(neck.WorldCFrame).Position
		else MOVED.GS_Wally[2] + Vector3.new(0, 0.5, 0)
	self.head = Pieces.take("GS_WallyHead", set)

	--[[ Cans on the shelf, in the order they are sold in, in two rows with the back one between the front one. Those of
	     THE LONG NIGHT are not sold here and have no place on it: two rows are all the shelf holds. ]]
	local order = GunsmithConfig.PaintOrder
	for index, id in order do
		if GunsmithConfig.Paints[id].season then
			continue
		end
		local column, back = (index - 1) % 9, index > 9
		if back and self.phone then
			break
		end
		local at = bench
			* CFrame.new(
				-4.1 + column * 0.46 + (if back then 0.23 else 0),
				0.63,
				if back then -2.95 else -2.52
			)
			* CFrame.Angles(0, index * 1.7, 0)
		local can, band = Pieces.take("GS_Can", set), Pieces.take("GS_CanBand", set)
		local paint = GunsmithConfig.Paints[id]
		Pieces.tint(band, paint.first, if paint.pattern == "Gold" then Enum.Material.Metal else nil)
		Pieces.resize(can, Vector3.one * 0.92)
		Pieces.resize(band, Vector3.one * 0.92)
		Pieces.put(can, at)
		Pieces.put(band, at)
	end
	-- And a charm on every nail but the last two. (As many as there are to be bought: the street's hang on the street.)
	for index, id in GunsmithConfig.CharmOrder do
		if GunsmithConfig.Charms[id].season then
			continue
		end
		local charm = Pieces.take(SmithPieces.Charm .. id, set)
		Pieces.put(charm, bench * CFrame.new(-1.6 + (index - 1) * 0.36, 0.42, -2.08))
	end

	for index = 1, GunsmithConfig.MaxLevel do
		local round = Pieces.take("GS_Round", set)
		round.Parent = nil
		self.rounds[index] = round
	end
	self.hexKey = Pieces.take("GS_HexKey", set)
	Pieces.resize(self.hexKey, Vector3.one * 2)
	self.hexKey.Parent = nil
	for _ = 1, PUFFS do
		local puff = Instance.new("Part")
		puff.Name = "Mist"
		puff.Shape = Enum.PartType.Ball
		puff.Anchored = true
		puff.CanCollide = false
		puff.CanTouch = false
		puff.CanQuery = false
		puff.CastShadow = false
		puff.Material = Enum.Material.SmoothPlastic
		puff.Transparency = 1
		puff.Size = Vector3.one * 0.3
		table.insert(self.mist, { part = puff, life = 1 })
	end
	return bulbs
end

--[[ `phone` for a small screen, which gets half the cans and fewer guns side by side on the board, and `touch`
     for any that is touched. Built at once: the screen it is seen on opens in the dark. ]]
function Scene.new(parent: Instance, camera: Camera, phone: boolean, touch: boolean)
	local bench = GunsmithConfig.Bench.At
	local set = Instance.new("Folder")
	set.Name = "FL_GunsmithSet"
	local self = setmetatable({
		set = set,
		bench = bench,
		phone = phone,
		touch = touch,
		rounds = {},
		mist = {},
		flights = {},
		hung = {},
		hanging = {},
		-- The canvas over the tools: 0 rolled up, 1 all the way down.
		let = 0,
		clock = 0,
		-- The lamp.
		lamp = 0,
		lit = false,
		struck = 0,
		nextDip = random:NextNumber(DIP_EVERY[1], DIP_EVERY[2]),
		dipped = math.huge,
		-- The camera: from, to, how far, and what it was asked for.
		from = nil,
		to = nil,
		gone = 1,
		eye = nil,
		stationName = "",
		-- How far the light has come round to the front.
		front = 0,
		-- And whether what lies there is in gold, 0 to 1.
		gilt = 0,
		-- Wally.
		looks = nil,
		headYaw = 0,
		headPitch = 0,
		headDirty = true,
		-- Cartridges on their way down.
		level = 0,
		dropping = {},
		-- The key and the can, while they work.
		turning = nil,
		spraying = nil,
	}, Scene)
	local bulbs = stand(self)
	self.mat = OnMat.new(set, bench, function(what: string)
		sound(AudioConfig.WeaponReload.Cock, if what == "off" then 1.05 else 0.9)
	end)
	self.drawer = Drawer.new(set, bench)
	set.Parent = parent
	self.light = Light.new(set, camera, bench, LAMP)
	self.light:shine(bulbs)
	return self
end

-- ── the camera ──────────────────────────────────────────────────────────────

local function lookStation(self): any
	-- As close as this gun allows: a pistol held up is as large as a rifle, and a long muzzle is in the picture.
	local left, right, low, high = self.mat:reach()
	local across = math.max((right - left) * 0.05, 0.12)
	local middle = Vector3.new(-0.35, 2.05, 0.9)
	-- Room to be turned in, over and under it.
	low, high = math.min(low * 1.1, -0.9), math.max(high * 1.1, 0.8)
	return {
		points = {
			middle + Vector3.new(left - across, low, 0),
			middle + Vector3.new(right + across, low, 0),
			middle + Vector3.new(left - across, high, 0),
			middle + Vector3.new(right + across, high, 0),
		},
		pitch = 12,
	}
end

--[[ Looks at a station of View. `free` is what of the glass nothing lies on, and `wide` and `tall` all of it,
     in real pixels from its top left corner. `still` without the glide. ]]
function Scene.station(self, name: string, free: any, wide: number, tall: number, still: boolean?)
	local station = if name == "Look" then lookStation(self) else View.Stations[name]
	local goal = View.fit(station, free, wide, tall)
	local same = name == self.stationName
	self.stationName = name
	self.to = goal
	if still or not self.eye or same and self.gone >= 1 or UiMotion.isReduced() then
		self.from, self.eye, self.gone = goal, goal, 1
	else
		self.from, self.gone = self.eye, 0
	end
end

-- Whether the camera is on its way: what follows the bench on the glass is only placed anew while it is.
function Scene.isGliding(self): boolean
	return self.gone < 1
end

local function camera(self, dt: number, reduced: boolean)
	local seen = Workspace.CurrentCamera
	if not seen or not self.to then
		return
	end
	if self.gone < 1 then
		self.gone = math.min(self.gone + dt / GLIDE, 1)
		self.eye = self.from:Lerp(self.to, ease.outCubic(self.gone))
	else
		self.eye = self.to
	end
	local at = self.eye
	if not reduced and self.gone >= 1 then
		at *= CFrame.new(math.sin(self.clock * 0.61) * 0.008, math.sin(self.clock * 0.43) * 0.01, 0)
	end
	local world = self.bench * at
	seen.CameraType = Enum.CameraType.Scriptable
	seen.FieldOfView = View.FieldOfView
	seen.CFrame = world
	-- What the engine draws finely is what is near this.
	seen.Focus = self.bench * CFrame.new(PLACES.Mat)
end

-- ── the gun ─────────────────────────────────────────────────────────────────

-- Lays that gun on the mat with that on it. Answers false when there is no model of it.
function Scene.show(self, weaponId: string, text: string?, tag: string?): boolean
	self:settle()
	return self.mat:show(weaponId, text, tag)
end

function Scene.apart(self, open: boolean, still: boolean?)
	self.mat:apart(open, still or UiMotion.isReduced())
end

function Scene.raise(self, up: boolean)
	self.mat:raise(up, UiMotion.isReduced())
end

function Scene.turnBy(self, yaw: number, pitch: number)
	self.mat:turnBy(yaw, pitch)
end

-- Where something is, in the world: a place on the gun, or "Paint", "Charm", "Name", "Block", "Strip".
function Scene.point(self, name: string): Vector3
	local place = PLACES[name]
	if place then
		return self.bench * place
	end
	return self.mat:point(name)
end

function Scene.gunBox(self): (Vector3, Vector3)
	return self.mat:box()
end

-- ── what flies ──────────────────────────────────────────────────────────────

-- Every part of a thing out of the drawer gone, or there again.
local function present(self, item: any, there: boolean)
	for _, each in item.pieces do
		each.piece.Parent = if there then self.set else nil
	end
end

local function sizeTo(item: any, size: number)
	local now = item.now or item.size
	if math.abs(now - size) < 1e-4 then
		return
	end
	local by = size / now
	item.now = size
	for _, each in item.pieces do
		Pieces.resize(each.piece, Vector3.one * by)
		each.at = CFrame.new(each.at.Position * by) * each.at.Rotation
	end
end

local function land(self, flight: any)
	local item = flight.item
	if flight.home then
		sizeTo(item, item.size)
		item.out = false
		self.drawer.dirty = true
	else
		present(self, item, false)
		self.mat:reveal(flight.slot, true)
	end
	if flight.landed then
		flight.landed()
	end
end

local function fly(self, item: any, slot: string, home: boolean, landed: (() -> ())?)
	-- One thing is on one way at a time.
	for index = #self.flights, 1, -1 do
		if self.flights[index].item == item then
			table.remove(self.flights, index)
		end
	end
	present(self, item, true)
	item.out = true
	local on = CFrame.new(self.mat:point(slot))
	local flight = {
		item = item,
		slot = slot,
		home = home,
		from = if home then item.where or on else item.where or self.drawer:homeOf(item),
		to = on,
		big = item.now or item.size,
		small = self.mat:size(),
		t = 0,
		long = if home then HOME else FLY,
		landed = landed,
	}
	item.where = nil
	if home then
		flight.big, flight.small = item.size, item.now or item.size
	end
	if UiMotion.isReduced() then
		land(self, flight)
		return
	end
	table.insert(self.flights, flight)
end

--[[ Takes the thing with that id out of the drawer and puts it on the gun, which was just laid there with it
     on: what is on the gun is seen when this has arrived. `was` is what was in that place before and goes
     home. `landed` is called when it is on. ]]
function Scene.put(self, id: string?, slot: string, was: string?, landed: (() -> ())?)
	local old = if was then self.drawer:item(was) else nil
	if old then
		sizeTo(old, self.mat:size())
		fly(self, old, slot, true)
	end
	local item = if id then self.drawer:item(id) else nil
	if item then
		self.mat:reveal(slot, false)
		fly(self, item, slot, false, landed)
	elseif landed then
		landed()
	end
end

-- What is on the gun already is not in the drawer as well.
function Scene.absent(self, id: string?)
	for _, item in self.drawer.items do
		if item.id == id then
			item.out = true
			present(self, item, item.kind == "Paint")
			if item.kind == "Paint" then
				item.out = false
			end
		end
	end
end

--[[ In somebody's hand: that thing at a point of the world. `release` lets go of it: it goes home, unless
     `put` takes it from there. ]]
function Scene.carry(self, id: string, at: Vector3)
	local item = self.drawer:item(id)
	if not item then
		return
	end
	item.out = true
	item.where = CFrame.new(at)
	self.drawer:lay(item, item.where)
end

function Scene.release(self, id: string)
	local item = self.drawer:item(id)
	if item and item.where then
		fly(self, item, "", true)
	end
end

-- ── the drawer ──────────────────────────────────────────────────────────────

--[[ Out with those in it ({ id, kind }, six at the most), or shut with nil. What `on` names is on the gun and
     its compartment stays empty. ]]
function Scene.open(self, list: { any }?, on: string?)
	self:settle()
	self.on = on
	if list == nil and self.drawer.want == 1 or list ~= nil then
		sound(if list then AudioConfig.UI.DrawerOut else AudioConfig.UI.DrawerIn)
	end
	self.drawer:set(list, UiMotion.isReduced())
	self:absent(on)
end

function Scene.compartment(self, index: number): ({ Vector3 }, Vector3)
	return self.drawer:compartment(index)
end

function Scene.isDrawerOut(self): boolean
	return self.drawer:isOut()
end

-- ── the key ─────────────────────────────────────────────────────────────────

-- Screws on what is in that place, with three turns. `done` when the key is off it again.
function Scene.key(self, slot: string, done: (() -> ())?)
	if self.turning then
		self.turning = nil
	end
	if UiMotion.isReduced() then
		ratchet(1)
		self.hexKey.Parent = nil
		if done then
			done()
		end
		return
	end
	self.turning = { slot = slot, t = 0, clicks = 0, done = done }
	self.hexKey.Parent = self.set
end

local function turnKey(self, dt: number)
	local work = self.turning
	if not work then
		return
	end
	work.t += dt
	local t = work.t
	local all = KEY.down + KEY.turn * KEY.turns
	local on = self.mat:point(work.slot) + Vector3.new(0, 0.1, 0)
	local high, turn = 0, 0
	if t < KEY.down then
		high = 1.4 * (1 - ease.outCubic(t / KEY.down))
	elseif t < all then
		local step = (t - KEY.down) / KEY.turn
		local whole = math.floor(step)
		turn = whole + ease.outCubic(math.min((step - whole) / 0.8, 1))
		if work.clicks <= whole then
			work.clicks = whole + 1
			ratchet(whole + 1)
			if whole == KEY.turns - 1 then
				self:dip()
			end
		end
	else
		turn = KEY.turns
		high = 1.8 * ((t - all) / KEY.up) ^ 2
	end
	Pieces.put(
		self.hexKey,
		CFrame.new(on + Vector3.new(0, high, 0)) * CFrame.Angles(0, math.rad(40 - turn * 105), 0)
	)
	if t >= all + KEY.up then
		self.turning = nil
		self.hexKey.Parent = nil
		if work.done then
			work.done()
		end
	end
end

-- ── the can ─────────────────────────────────────────────────────────────────

--[[ Paints the gun: it is laid there with the new coat, and the can that is that paint's goes along it from
     the muzzle to the butt. ]]
function Scene.coat(self, weaponId: string, text: string?, tag: string?, id: string?, done: (() -> ())?)
	self:settle()
	local paint = if id then GunsmithConfig.Paints[id] else nil
	local still = UiMotion.isReduced() or not paint
	if not self.mat:show(weaponId, text, tag, not still) or still then
		if paint then
			hiss(self)
		end
		if done then
			done()
		end
		return
	end
	local item = self.drawer:item(id)
	self.spraying = {
		t = 0,
		item = item,
		from = if item then item.where or self.drawer:homeOf(item) else nil,
		color = paint.first,
		done = done,
		shaken = 0,
		hissed = false,
		next = 1,
	}
	if item then
		item.out = true
		item.where = nil
	end
	for _, puff in self.mist do
		puff.part.Color = paint.first
		puff.life = 1
		puff.part.Transparency = 1
		puff.part.Parent = self.set
	end
end

local function endSpray(self)
	local work = self.spraying
	if not work then
		return
	end
	self.spraying = nil
	self.mat:paint(1)
	if work.item then
		work.item.out = false
		self.drawer.dirty = true
	end
	for _, puff in self.mist do
		puff.part.Parent = nil
		puff.life = 1
	end
	if work.done then
		work.done()
	end
end

local function spray(self, dt: number)
	local work = self.spraying
	if not work then
		return
	end
	work.t += dt
	local t = work.t
	local high, low = self.mat:box()
	-- From just before the muzzle to just past the butt, over the gun and a little toward the player.
	local left, right = math.min(high.X, low.X) - 0.2, math.max(high.X, low.X) + 0.2
	local y, z = high.Y + 0.75, (high.Z + low.Z) * 0.5 + 0.1
	local begins = CFrame.new(left, y, z) * CFrame.Angles(0, 0, math.rad(-12))
	local along = SPRAY.up + SPRAY.shake
	local at = nil
	if t < SPRAY.up then
		local share = ease.outCubic(t / SPRAY.up)
		if work.from then
			at = work.from:Lerp(begins, share) + Vector3.new(0, math.sin(share * math.pi) * 0.7, 0)
		end
	elseif t < along then
		local shake = (t - SPRAY.up) / SPRAY.shake
		local beat = math.floor(shake * 4)
		if beat >= work.shaken then
			work.shaken = beat + 1
			-- The ball in the can.
			sound(AudioConfig.UI.CountTick, 1.1 + (beat % 2) * 0.2)
		end
		at = begins + Vector3.new(0, math.sin(shake * math.pi * 8) * 0.12, 0)
	elseif t < along + SPRAY.along then
		local share = (t - along) / SPRAY.along
		if not work.hissed then
			work.hissed = true
			hiss(self)
		end
		at = begins + Vector3.new((right - left) * share, 0, 0)
		self.mat:paint(share)
		-- A breath every so often, out of the ones there are.
		work.since = (work.since or 0) + dt
		if work.since > SPRAY.along / 16 then
			work.since = 0
			local puff = self.mist[work.next]
			work.next = work.next % PUFFS + 1
			puff.life = 0
			puff.at = Vector3.new(at.X + 0.15, y - 0.45, z + random:NextNumber(-0.25, 0.25))
			puff.way = Vector3.new(
				random:NextNumber(-0.3, 0.5),
				random:NextNumber(-0.25, 0.2),
				random:NextNumber(-0.5, 0.5)
			)
		end
	else
		if self.mat.under then
			self.mat:paint(1)
		end
		local share = math.min((t - along - SPRAY.along) / SPRAY.home, 1)
		if work.item then
			local ends = begins + Vector3.new(right - left, 0, 0)
			at = ends:Lerp(self.drawer:homeOf(work.item), ease.outCubic(share))
		end
	end
	if work.item and at then
		self.drawer:lay(work.item, at)
	end
	for _, puff in self.mist do
		if puff.life < 1 then
			puff.life = math.min(puff.life + dt / 0.5, 1)
			puff.part.Transparency = 0.55 + 0.45 * puff.life
			puff.part.Size = Vector3.one * (0.22 + 0.5 * puff.life)
			puff.part.CFrame = CFrame.new(puff.at + puff.way * puff.life)
		end
	end
	if t >= along + SPRAY.along + SPRAY.home + 0.1 then
		endSpray(self)
	end
end

-- ── the block ───────────────────────────────────────────────────────────────

--[[ As many cartridges as the gun has levels. Those past `from` drop in one after the other. ]]
function Scene.levelTo(self, level: number, from: number?)
	self.level = level
	table.clear(self.dropping)
	local begins = if from and not UiMotion.isReduced() then from else level
	for index, round in self.rounds do
		round.Parent = if index <= level then self.set else nil
		local x, z = (index - 1) % HOLES_A_ROW, math.floor((index - 1) / HOLES_A_ROW)
		local rest = HOLE + Vector3.new(x * HOLE_ACROSS, 0, z * HOLE_DEEP)
		if index > begins and index <= level then
			table.insert(
				self.dropping,
				{ round = round, rest = rest, t = -(index - begins - 1) * DROP_GAP, told = false }
			)
			round.Parent = nil
		else
			Pieces.put(round, self.bench * CFrame.new(rest) * CFrame.Angles(0, index * 1.3, 0))
		end
	end
	if from and from < level and UiMotion.isReduced() then
		sound(AudioConfig.WeaponReload.ShellInsert)
	end
end

local function dropRounds(self, dt: number)
	for index = #self.dropping, 1, -1 do
		local each = self.dropping[index]
		each.t += dt
		if each.t >= 0 then
			each.round.Parent = self.set
			local share = math.min(each.t / DROP, 1)
			Pieces.put(
				each.round,
				self.bench * CFrame.new(each.rest + Vector3.new(0, 1.3 * (1 - share * share), 0))
			)
			if share >= 1 then
				sound(AudioConfig.WeaponReload.ShellInsert, 1.1)
				table.remove(self.dropping, index)
			end
		end
	end
end

function Scene.isDropping(self): boolean
	return #self.dropping > 0
end

-- ── the board ───────────────────────────────────────────────────────────────

-- How far over the middle of its place a gun hangs, for the tag under it, and how tall it may be.
local HANGS, TALL = 0.32, 1.3

--[[ Where the guns hang, for so many at a time, and how much room each has: { middle }, wide, tall. In the
     bench's frame. ]]
function Scene.hooks(self): ({ Vector3 }, number, number)
	local columns = if self.phone then 2 else 3
	local wide = 12.2 / columns
	local places = {}
	for row = 0, 1 do
		for column = 0, columns - 1 do
			table.insert(
				places,
				Vector3.new(-6.1 + wide * (column + 0.5), if row == 0 then 4.95 else 2.5, -3.3)
			)
		end
	end
	return places, wide, 2.45
end

--[[ Hangs those guns up, { id, text, tag }, or { id, missing } for the painted shape of one that is not there,
     one a frame. Nil takes them all down. ]]
function Scene.hang(self, list: { any }?)
	for _, gun in self.hung do
		gun:destroy()
	end
	table.clear(self.hung)
	table.clear(self.hanging)
	if list then
		local places, wide = self:hooks()
		for index, gun in list do
			if places[index] then
				table.insert(
					self.hanging,
					{ gun = gun, at = places[index] + Vector3.new(0, HANGS, 0), wide = wide * 0.84 }
				)
			end
		end
	end
end

local function hangOne(self)
	local next = table.remove(self.hanging, 1)
	if not next then
		return
	end
	local gun = next.gun
	local up = OnMat.hang(
		self.set,
		gun.id,
		gun.text,
		gun.tag,
		self.bench * CFrame.new(next.at),
		next.wide,
		TALL,
		if gun.missing then SMITH.Painted else nil
	)
	if up then
		table.insert(self.hung, up)
	end
end

-- The canvas comes down in front of the tools as the camera goes to the board, and goes up again with it.
local function letDown(self, dt: number, reduced: boolean)
	local want = if self.stationName == "Board" then 1 else 0
	if self.let == want then
		return
	end
	self.let = if reduced then want else self.let + math.clamp(want - self.let, -dt / GLIDE, dt / GLIDE)
	local there = if self.let > 0 then self.set else nil
	self.canvas.Parent, self.rail.Parent = there, there
	-- What stands out from the board would come through it.
	self.tools.Parent = if self.let > 0 then nil else self.set
	local long = math.max((CANVAS.top - CANVAS.foot) * ease.outCubic(self.let), 0.05)
	self.canvas.Size = Vector3.new(CANVAS.wide, long, 0.03)
	self.canvas.CFrame = self.bench * CFrame.new(0, CANVAS.top - long * 0.5, CANVAS.back - 0.015)
	self.rail.CFrame = self.bench * CFrame.new(0, CANVAS.top - long, CANVAS.back)
end

-- ── the lamp ────────────────────────────────────────────────────────────────

-- A hand on the chain. Before that it is dark.
function Scene.lightUp(self)
	self.lit = true
	self.struck = self.clock
	sound(AudioConfig.UI.PullChain)
end

-- The lamp sags for a moment: a turn of the key, or nothing at all.
function Scene.dip(self)
	self.dipped = self.clock
end

local function burn(self, reduced: boolean): number
	if not self.lit then
		return LEAST
	end
	if reduced then
		return 1
	end
	local since = self.clock - self.struck - DARK
	if since < 0 then
		return LEAST
	end
	local level, done = UiMotion.strikeAt(since, STRIKE)
	if not done then
		return math.max(level, LEAST)
	end
	if self.clock > self.nextDip then
		self.nextDip = self.clock + random:NextNumber(DIP_EVERY[1], DIP_EVERY[2])
		self.dipped = self.clock
	end
	local dip = self.clock - self.dipped
	if dip >= 0 and dip < 0.5 then
		-- Down at once and back over half a second, with one stumble.
		return 1 - 0.42 * (1 - dip / 0.5) * (if dip > 0.16 and dip < 0.22 then 0.3 else 1)
	end
	return 1
end

-- ── Wally ───────────────────────────────────────────────────────────────────

-- He looks at that point of the world, or at whoever sits there with nil.
function Scene.watch(self, at: Vector3?)
	self.looks = at
end

local function turnHead(self, dt: number, reduced: boolean)
	local neck = self.neck
	local toward = if self.looks
		then self.bench:PointToObjectSpace(self.looks) - neck
		else Vector3.new(-0.5, 0.9, 3)
	local flat = math.max(math.sqrt(toward.X * toward.X + toward.Z * toward.Z), 0.05)
	local yaw = math.clamp(math.atan2(toward.X, toward.Z), -1.25, 1.25)
	-- A little up at all times: whoever looks at him looks down, and sees his brow and not his eyes.
	local pitch = math.clamp(math.atan2(-toward.Y, flat) - 0.24, -0.62, 0.12)
	local share = if reduced then 1 else 1 - math.exp(-dt * 5)
	if math.abs(yaw - self.headYaw) + math.abs(pitch - self.headPitch) < 0.002 and not self.headDirty then
		return
	end
	self.headDirty = false
	self.headYaw += (yaw - self.headYaw) * share
	self.headPitch += (pitch - self.headPitch) * share
	Pieces.put(
		self.head,
		self.bench
			* CFrame.new(neck)
			* CFrame.Angles(0, self.headYaw, 0)
			* CFrame.Angles(self.headPitch, 0, 0)
	)
end

-- ── the frame ───────────────────────────────────────────────────────────────

local function flyAll(self, dt: number)
	for index = #self.flights, 1, -1 do
		local flight = self.flights[index]
		flight.t += dt / flight.long
		if flight.t >= 1 then
			table.remove(self.flights, index)
			land(self, flight)
		else
			local share = ease.outCubic(flight.t)
			local item = flight.item
			local to = if flight.home
				then self.drawer:homeOf(item)
				else CFrame.new(self.mat:point(flight.slot))
			sizeTo(
				item,
				if flight.home
					then flight.small + (flight.big - flight.small) * share
					else flight.big + (flight.small - flight.big) * share
			)
			self.drawer:lay(
				item,
				flight.from:Lerp(to, share) + Vector3.new(0, math.sin(share * math.pi) * ARC, 0)
			)
		end
	end
end

--[[ Whatever is on its way is there. Asked for before anything else is laid on the bench, and on the way
     out. ]]
function Scene.settle(self)
	local flights = self.flights
	self.flights = {}
	for _, flight in flights do
		flight.landed = nil
		land(self, flight)
	end
	if self.spraying then
		self.spraying.done = nil
		endSpray(self)
	end
	if self.turning then
		self.turning = nil
		self.hexKey.Parent = nil
	end
end

function Scene.isBusy(self): boolean
	return #self.flights > 0 or self.spraying ~= nil or self.turning ~= nil
end

function Scene.step(self, dt: number)
	dt = math.min(dt, 0.1)
	self.clock += dt
	local reduced = UiMotion.isReduced()
	camera(self, dt, reduced)
	self.mat:step(dt, reduced)
	if self.drawer:step(dt, reduced) == "out" then
		-- Against its stop.
		sound(AudioConfig.UI.Thud, 1.12)
	end
	if self.on and self.drawer:isMoving() then
		-- What is on the gun is not in the drawer, whatever that was filled with on the way.
		self:absent(self.on)
	end
	flyAll(self, dt)
	turnKey(self, dt)
	spray(self, dt)
	dropRounds(self, dt)
	hangOne(self)
	letDown(self, dt, reduced)
	turnHead(self, dt, reduced)
	local front = if self.stationName == "Look" or self.stationName == "Board" then 1 else 0
	self.front = if reduced
		then front
		else self.front + math.clamp(front - self.front, -dt / GLIDE, dt / GLIDE)
	local gilt = if self.mat:isGolden() then 1 else 0
	self.gilt = if reduced then gilt else self.gilt + math.clamp(gilt - self.gilt, -dt / GLIDE, dt / GLIDE)
	self.light:step(burn(self, reduced), self.front, self.gilt)
end

function Scene.destroy(self)
	self.light:destroy()
	self:hang(nil)
	self.mat:destroy()
	self.drawer:destroy()
	-- What is waiting to be seen is in no folder.
	for _, round in self.rounds do
		round:Destroy()
	end
	for _, puff in self.mist do
		puff.part:Destroy()
	end
	self.hexKey:Destroy()
	self.tools:Destroy()
	self.canvas:Destroy()
	self.rail:Destroy()
	self.set:Destroy()
end

return Scene
