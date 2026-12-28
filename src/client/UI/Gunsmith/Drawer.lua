--!nonstrict
--[[
	Drawer — what slides out of the workbench: the real things, each in a compartment of its own.

	It holds six cans, or four of anything else, and never fewer than three compartments: one sight alone
	in eight studs of drawer looks like something is missing. The dividers are made once and moved.

	A thing in it lies the way the gun does, muzzle to the left, so that one that is taken out needs no
	turning on its way to its place, and as large as its compartment allows. A can lies on its side with a
	piece of painted tin beside it: what a pattern looks like cannot be told from a cap.

	`take` lifts one out, `back` lays it in again: the flight between them is the Scene's, the thing is the
	same all the way.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local SmithPieces = require(Shared.Util.SmithPieces)

local UiMotion = require(script.Parent.Parent.UiMotion)
local Ahead = require(script.Parent.Ahead)
local OnMat = require(script.Parent.OnMat)
local Pieces = require(script.Parent.Pieces)

local Drawer = {}
Drawer.__index = Drawer

-- Its front's back face, middle, shut; and how far it comes out.
local SHUT = Vector3.new(-0.35, -0.36, 2.44)
local OUT = 1.95
local WIDE = 7.84
local FLOOR = -0.215
-- Where in it the things lie, and where their tags do, behind the front.
local LIES = -1.2
local TAG = -0.34
local MOST = 6
local LEAST = 3
local SLIDE = 0.34

local ON_ITS_SIDE = CFrame.Angles(0, 0, math.rad(90))

function Drawer.new(parent: Instance, bench: CFrame)
	local self = setmetatable({
		parent = parent,
		bench = bench,
		front = Pieces.take("GS_DrawerFront", parent),
		box = Pieces.take("GS_DrawerBox", parent),
		dividers = {},
		items = {},
		-- What only the tags may hang over (fill).
		under = {},
		count = LEAST,
		-- 0 shut, 1 out.
		at = 0,
		want = 0,
		waiting = nil,
		dirty = true,
	}, Drawer)
	for _ = 1, MOST - 1 do
		table.insert(self.dividers, Pieces.take("GS_Divider", parent))
	end
	self:_write()
	return self
end

function Drawer._frame(self): CFrame
	return self.bench * CFrame.new(SHUT + Vector3.new(0, 0, OUT * UiMotion.ease.outCubic(self.at)))
end

-- The middle of a compartment, in the drawer's frame.
function Drawer._middle(self, index: number): number
	local cell = WIDE / self.count
	return -WIDE * 0.5 + cell * (index - 0.5)
end

-- ── what lies in it ─────────────────────────────────────────────────────────

local function flat(parent: Instance, size: Vector3, at: CFrame, color: Color3, metal: boolean?): Part
	local part = Instance.new("Part")
	part.Name = "Tin"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Material = if metal then Enum.Material.Metal else Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

local function spot(parent: Instance, across: number, tall: number, at: CFrame, color: Color3)
	local part = flat(parent, Vector3.new(0.012, across, tall), at * CFrame.Angles(0, 0, math.rad(90)), color)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- What camouflage is made of on a card: heaps of circles, in from the edge, and no two of them at one height,
-- where they would flicker into each other.
local BLOTCHES = {
	{ -0.25, -0.13, 0.12 },
	{ -0.19, -0.09, 0.16 },
	{ -0.11, -0.12, 0.1 },
	{ -0.26, 0.1, 0.1 },
	{ -0.21, 0.13, 0.12 },
	{ -0.02, 0.02, 0.14 },
	{ 0.05, 0.06, 0.1 },
	{ -0.07, 0.07, 0.08 },
	{ 0.04, -0.15, 0.08 },
	{ 0.1, -0.13, 0.12 },
	{ 0.24, -0.08, 0.14 },
	{ 0.27, -0.01, 0.09 },
	{ 0.15, 0.13, 0.12 },
	{ 0.22, 0.12, 0.1 },
}

-- These are light on a dark ground: the tin is the second color, and what is on it the first.
local LIT = { Rain = true, Static = true, Pools = true }

-- Paint that dried out: from x, z to x, z, and how wide the crack is.
local CRACKS = {
	{ -0.32, -0.06, -0.18, -0.02, 0.016 },
	{ -0.18, -0.02, -0.13, -0.2, 0.014 },
	{ -0.18, -0.02, -0.1, 0.09, 0.018 },
	{ -0.1, 0.09, -0.21, 0.2, 0.014 },
	{ -0.1, 0.09, 0.05, 0.05, 0.016 },
	{ 0.05, 0.05, 0.03, -0.09, 0.016 },
	{ 0.03, -0.09, -0.15, -0.12, 0.012 },
	{ 0.03, -0.09, 0.12, -0.2, 0.014 },
	{ 0.05, 0.05, 0.13, 0.2, 0.016 },
	{ 0.05, 0.05, 0.2, -0.02, 0.018 },
	{ 0.2, -0.02, 0.32, -0.08, 0.014 },
	{ 0.2, -0.02, 0.24, 0.1, 0.012 },
	{ 0.24, 0.1, 0.32, 0.14, 0.012 },
	{ -0.32, 0.1, -0.2, 0.08, 0.007 },
	{ -0.03, 0.07, -0.02, 0.2, 0.007 },
	{ 0.11, -0.19, 0.22, -0.12, 0.007 },
	{ 0.22, -0.12, 0.23, -0.04, 0.007 },
}

--[[ A tin plate with that paint on it, 0.66 by 0.42: the second color in a few shapes on the first. For a place
     without the cards that come with the bench's file, and for the paints that came after it. ]]
local function sample(parent: Instance, paint: any): Model
	local model = Instance.new("Model")
	model.Name = "Sample"
	local gold = paint.pattern == "Gold"
	flat(model, Vector3.new(0.7, 0.03, 0.46), CFrame.identity, Color3.fromRGB(150, 150, 148), true)
	flat(
		model,
		Vector3.new(0.64, 0.012, 0.4),
		CFrame.new(0, 0.018, 0),
		if LIT[paint.pattern] then paint.second else paint.first,
		gold
	)
	local up = 0.026
	local second = paint.second
	if paint.pattern == "Blotch" then
		for index, each in BLOTCHES do
			spot(model, each[3], each[3], CFrame.new(each[1], up + index * 0.0008, each[2]), second)
		end
	elseif paint.pattern == "Tiger" then
		for index = 0, 4 do
			local long = 0.24 + (index * 7 % 3) * 0.05
			flat(
				model,
				Vector3.new(0.055, 0.012, long),
				CFrame.new(-0.25 + index * 0.125, up, if index % 2 == 0 then -0.05 else 0.05)
					* CFrame.Angles(0, math.rad(24), 0),
				second
			)
		end
	elseif paint.pattern == "Wally" then
		for _, x in { -0.16, 0.16 } do
			spot(model, 0.2, 0.2, CFrame.new(x, up, -0.05), second)
			for _, side in { -0.045, 0.045 } do
				flat(
					model,
					Vector3.new(0.03, 0.014, 0.13),
					CFrame.new(x + side, up + 0.002, 0.075),
					Color3.fromRGB(250, 246, 232)
				)
				spot(model, 0.03, 0.03, CFrame.new(x + side, up + 0.008, -0.07), Color3.fromRGB(24, 20, 18))
			end
		end
	elseif paint.pattern == "Rain" then
		-- It runs down leaning, long and short, and between the threads hang drops.
		for index = 0, 10 do
			local long = 0.07 + (index * 7 % 5) * 0.035
			local z = -0.18 + long * 0.5 + (index * 5 % 7) / 6 * (0.32 - long)
			local lean = CFrame.new(-0.27 + index * 0.054, up, z) * CFrame.Angles(0, math.rad(12), 0)
			flat(model, Vector3.new(if index % 3 == 0 then 0.016 else 0.009, 0.01, long), lean, paint.first)
		end
		for index = 0, 6 do
			local z = ((index * 5 + 2) % 7) / 6 * 0.3 - 0.15
			spot(model, 0.018, 0.018, CFrame.new(-0.25 + index * 0.082, up, z), paint.first)
		end
	elseif paint.pattern == "Static" then
		-- Snow in level rows, and one band where the picture tears.
		for row = 0, 8 do
			local x, z = -0.31 + (row * 5 % 4) * 0.02, -0.176 + row * 0.044
			local index = row
			while x < 0.27 do
				local long = if row == 5 then 0.17 else 0.03 + (index * 7 % 4) * 0.018
				long = math.min(long, 0.31 - x)
				flat(
					model,
					Vector3.new(long, 0.01, if row == 5 then 0.036 else 0.024),
					CFrame.new(x + long * 0.5, up, z),
					paint.first
				)
				x += long + 0.024 + (index * 5 % 3) * 0.022
				index += 1
			end
		end
	elseif paint.pattern == "Cracks" then
		for _, line in CRACKS do
			local from, to = Vector3.new(line[1], up, line[2]), Vector3.new(line[3], up, line[4])
			flat(
				model,
				Vector3.new(line[5], 0.008, (to - from).Magnitude + line[5] * 0.6),
				CFrame.lookAt((from + to) * 0.5, to),
				second
			)
		end
	elseif paint.pattern == "Edition" then
		-- Three columns of a page: a headline in heavy bars, a picture, and rows of words.
		for column = 0, 2 do
			local x = -0.2 + column * 0.2
			local z = -0.16
			local function bar(wide: number, tall: number, left: number, after: number)
				local at = CFrame.new(x - 0.086 + left + wide * 0.5, up, z + tall * 0.5)
				flat(model, Vector3.new(wide, 0.008, tall), at, second)
				z += after
			end
			if column ~= 1 then
				bar(0.172, 0.03, 0, 0.042)
				bar(if column == 0 then 0.12 else 0.15, 0.03, 0, 0.05)
			else
				bar(0.172, 0.105, 0, 0.125)
			end
			local row = column
			while z < 0.165 do
				local cut = 0.05 + (row * 5 % 4) * 0.022
				bar(cut, 0.009, 0, 0)
				bar(if row % 5 == 4 then 0.03 else 0.16 - cut, 0.009, cut + 0.012, 0.024)
				row += 1
			end
		end
	elseif paint.pattern == "Drips" then
		-- The wax is the first color, so the ground under it is laid over the tin, and the runs over that.
		flat(model, Vector3.new(0.64, 0.004, 0.28), CFrame.new(0, up, 0.06), second)
		for index = 0, 7 do
			local wide = 0.034 + (index * 5 % 3) * 0.009
			local long = 0.05 + (index * 11 % 7) * 0.032
			local x = -0.275 + index * 0.079
			flat(
				model,
				Vector3.new(wide, 0.006, long),
				CFrame.new(x, up + 0.003, -0.08 + long * 0.5),
				paint.first
			)
			spot(model, wide * 1.3, wide * 1.5, CFrame.new(x, up + 0.002, -0.08 + long), paint.first)
		end
	elseif paint.pattern == "Pools" then
		-- Round light, softer outward in three steps, a hard core, and its shine in the wet road under it.
		for index, x in { -0.21, 0, 0.21 } do
			local z = if index == 2 then -0.1 else -0.06
			for step, across in { 0.19, 0.12, 0.066 } do
				spot(
					model,
					across,
					across,
					CFrame.new(x, up + step * 0.0012, z),
					second:Lerp(paint.first, step * 0.2)
				)
			end
			spot(model, 0.03, 0.03, CFrame.new(x, up + 0.006, z), paint.first)
			for row = 0, 3 do
				local wide = 0.085 - math.abs(row - 1) * 0.02
				local at = CFrame.new(x + (row % 2) * 0.008, up, z + 0.125 + row * 0.03)
				flat(model, Vector3.new(wide, 0.008, 0.013), at, second:Lerp(paint.first, 0.55 - row * 0.1))
			end
		end
	end
	model.WorldPivot = CFrame.identity
	-- Paint on paint throws no shadow.
	Pieces.shadow(model, false)
	model.Parent = parent
	return model
end

-- The card that shows what that paint looks like: the real one if it was imported.
local function cardOf(parent: Instance, paint: any): PVInstance
	local name = SmithPieces.Bench .. "Card_" .. paint.id
	return if SmithPieces.find(name) then Pieces.take(name, parent) else sample(parent, paint)
end

--[[ One thing with everything that belongs to it, as { piece, at } in its own frame, and how much room it
     takes: wide and deep, as it lies. ]]
local function make(parent: Instance, id: string, kind: string)
	if kind == "Paint" then
		local paint = GunsmithConfig.Paints[id]
		local can, band = Pieces.take("GS_Can", parent), Pieces.take("GS_CanBand", parent)
		Pieces.tint(band, paint.first, if paint.pattern == "Gold" then Enum.Material.Metal else nil)
		-- The can on its side behind its sample, cap to the left.
		local lies = CFrame.new(0.5, 0.21, -0.32) * ON_ITS_SIDE
		return {
			pieces = {
				{ piece = can, at = lies },
				{ piece = band, at = lies },
			},
			-- What it looks like stays where it is while the can is at work.
			stays = { { piece = cardOf(parent, paint), at = CFrame.new(0, 0.03, 0.18) } },
			wide = 1.0,
			deep = 0.98,
		}
	end
	local name = (if kind == "Charm" then SmithPieces.Charm else SmithPieces.Part) .. id
	local piece = Pieces.take(name, parent)
	local lying = Pieces.Lying[name]
	if lying then
		Pieces.resize(piece, lying)
	end
	local low, high = Pieces.box(piece)
	local size = high - low
	local middle = (low + high) * 0.5
	if kind == "Charm" then
		-- On its back, its loop away from whoever looks.
		return {
			pieces = {
				{
					piece = piece,
					at = CFrame.new(0, size.Z * 0.5, 0) * CFrame.Angles(math.rad(-90), 0, 0) * CFrame.new(
						-middle
					),
				},
			},
			wide = math.max(size.X, 0.2),
			deep = math.max(size.Y, 0.2),
		}
	end
	return {
		pieces = { { piece = piece, at = CFrame.new(0, size.X * 0.5, 0) * OnMat.Lie * CFrame.new(-middle) } },
		wide = math.max(size.Z, 0.2),
		deep = math.max(size.Y, 0.2),
	}
end

local NOTHING = {}

local function empty(self)
	for _, item in self.items do
		for _, list in { item.pieces, item.stays or NOTHING } do
			for _, each in list do
				each.piece:Destroy()
			end
		end
	end
	table.clear(self.items)
	table.clear(self.under)
end

-- What lies under the tags is there as long as they are: not while the drawer slides without them.
local function tagged(self, there: boolean)
	for _, square in self.under do
		square.Parent = if there then self.parent else nil
	end
end

local function fill(self, list: { { id: string, kind: string, weaponId: string? } })
	empty(self)
	self.count = math.clamp(#list, LEAST, MOST)
	local cell = WIDE / self.count
	for index, entry in list do
		local item = make(self.parent, entry.id, entry.kind)
		item.id = entry.id
		item.kind = entry.kind
		local most = if entry.kind == "Charm" then 3.2 else 2.3
		item.size = math.min((cell - 0.46) / item.wide, 1.12 / item.deep, most)
		item.home = Vector3.new(self:_middle(index), FLOOR, LIES)
		item.out = false
		for _, pieces in { item.pieces, item.stays or NOTHING } do
			for _, each in pieces do
				Pieces.resize(each.piece, Vector3.one * item.size)
				each.at = CFrame.new(each.at.Position * item.size) * each.at.Rotation
			end
		end
		table.insert(self.items, item)
	end
	-- The coats this gun can have, small, where the tags hang over them: so that they are there when one sprays.
	local first = list[1]
	if first and first.kind == "Paint" and first.weaponId then
		local here = {}
		for _, entry in list do
			table.insert(here, entry.id)
		end
		-- Two to a tag: more of them would look out from under it.
		for index, square in Ahead.coats(first.weaponId, here, #self.items * 2) do
			local item = self.items[(index - 1) % #self.items + 1]
			table.insert(self.under, square)
			table.insert(item.stays, {
				piece = square,
				at = CFrame.new((math.ceil(index / #self.items) - 1) * 0.08, 0.04, TAG - LIES),
			})
		end
	end
end

-- ── moving it ───────────────────────────────────────────────────────────────

--[[ Pulls it out with those in it, or shuts it with nil. One that is out already goes in first, so that
     what is in it is changed out of sight. ]]
function Drawer.set(self, list: { any }?, still: boolean?)
	if list == nil then
		self.want = 0
		self.waiting = nil
	elseif self.at > 0.02 and not still then
		self.want = 0
		self.waiting = list
	else
		fill(self, list)
		self.want = 1
		self.waiting = nil
	end
	if still then
		self.at = self.want
		if self.want == 0 then
			empty(self)
		end
	end
	tagged(self, self:isOut())
	self.dirty = true
end

function Drawer.item(self, id: string): any
	for _, item in self.items do
		if item.id == id then
			return item
		end
	end
	return nil
end

-- Whether it is standing open, with what was asked for in it.
function Drawer.isOut(self): boolean
	return self.at >= 1 and self.want == 1
end

function Drawer.isMoving(self): boolean
	return self.at ~= self.want or self.waiting ~= nil
end

--[[ The four corners of a compartment's opening as it stands open, in the world: far left, far right,
     near right, near left. And where the tag of what is in it lies. ]]
function Drawer.compartment(self, index: number): ({ Vector3 }, Vector3)
	local frame = self.bench * CFrame.new(SHUT + Vector3.new(0, 0, OUT))
	local cell = WIDE / self.count
	local x = self:_middle(index)
	local top = 0.18
	return {
		frame * Vector3.new(x - cell * 0.5, top, -1.92),
		frame * Vector3.new(x + cell * 0.5, top, -1.92),
		frame * Vector3.new(x + cell * 0.5, top, -0.02),
		frame * Vector3.new(x - cell * 0.5, top, -0.02),
	},
		frame * Vector3.new(x, FLOOR + 0.02, TAG)
end

-- Where a thing's own frame is while it lies in its compartment.
function Drawer.homeOf(self, item: any): CFrame
	return self:_frame() * CFrame.new(item.home)
end

-- A thing with all that belongs to it, its own frame at `frame`.
function Drawer.lay(_self, item: any, frame: CFrame)
	for _, each in item.pieces do
		Pieces.put(each.piece, frame * each.at)
	end
end

function Drawer._write(self)
	local frame = self:_frame()
	Pieces.put(self.front, frame)
	Pieces.put(self.box, frame)
	local cell = WIDE / self.count
	for index, divider in self.dividers do
		-- What is not needed stands in the wall of the box.
		local x = if index < self.count then -WIDE * 0.5 + cell * index else WIDE * 0.5 + 0.02
		Pieces.put(divider, frame * CFrame.new(x, FLOOR, -0.98))
	end
	for _, item in self.items do
		local home = frame * CFrame.new(item.home)
		if not item.out then
			self:lay(item, home)
		end
		for _, each in item.stays or NOTHING do
			Pieces.put(each.piece, home * each.at)
		end
	end
	self.dirty = false
end

-- One frame. Answers "out" or "shut" in the frame it gets there.
function Drawer.step(self, dt: number, reduced: boolean): string?
	local said = nil
	if self.at ~= self.want then
		local by = if reduced then 1 else dt / SLIDE
		if self.want > self.at then
			self.at = math.min(self.at + by, 1)
			said = if self.at >= 1 then "out" else nil
			tagged(self, said ~= nil)
		else
			-- Shut quicker than out: nobody waits to see it.
			self.at = math.max(self.at - by * 1.7, 0)
			if self.at <= 0 then
				said = "shut"
				if self.waiting then
					fill(self, self.waiting)
					self.waiting = nil
					self.want = 1
				else
					empty(self)
				end
			end
		end
		self.dirty = true
	end
	if self.dirty then
		self:_write()
	end
	return said
end

function Drawer.destroy(self)
	empty(self)
	self.front:Destroy()
	self.box:Destroy()
	for _, divider in self.dividers do
		divider:Destroy()
	end
end

return Drawer
