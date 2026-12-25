--!nonstrict
--[[
	Target — a paper target with ten holes in it: where ten shots of the gun as it lies there would land at
	forty studs, aimed and with the trigger held.

	The holes come out of the gun's real numbers: how wide it shoots, how much each shot opens it up and how
	fast it closes again, how far it climbs and how fast it comes back. Which way each shot strays is
	drawn once for a gun and stays: so a sight that is put on moves the ten holes one has just seen closer
	together, and does not deal ten others. While something is tried on, the holes of before stay as pencil
	marks.

	A shotgun fires one shot at it. A launcher makes one hole, and that is the end of the target.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local Widgets = require(script.Parent.Parent.Widgets)

local SMITH = UITheme.Gunsmith
local FONT = UITheme.Font

local Target = {}
Target.__index = Target

local HOLES = 10
local AWAY = 40
-- What of a kick the aim follows, and a finger's fastest, in seconds.
local FOLLOW = 0.6
local FINGER = 0.125
local RINGS = 4
-- The paper round the rings, and how far over its middle they are: a line stands under them.
local EDGE, UP = 38, 7

-- Whatever number a gun's name makes, the same every time.
local function seedOf(weaponId: string): number
	local seed = 7
	for index = 1, #weaponId do
		seed = (seed * 31 + string.byte(weaponId, index)) % 100003
	end
	return seed
end

--[[ The holes, in studs from where it was aimed at: right and up. ]]
function Target.holes(weaponId: string, gun: any): { Vector2 }
	local random = Random.new(seedOf(weaponId))
	local holes = {}
	local pellets = math.max(gun.pellets or 1, 1)
	local shots = if pellets > 1 or (gun.blastRadius or 0) > 0 then 1 else HOLES
	local every = 60 / math.max(gun.rpm, 1)
	if gun.fireMode ~= "Auto" then
		every = math.max(every, FINGER)
	end
	local bloom, up, side = 0, 0, 0
	for shot = 1, shots do
		local wide = math.min(gun.spreadAim + bloom, gun.spreadMax)
		for _ = 1, math.min(pellets, HOLES) do
			local turn, far = random:NextNumber(0, math.pi * 2), math.sqrt(random:NextNumber(0.02, 1))
			local x = side + math.cos(turn) * far * wide * 0.5
			local y = up + math.sin(turn) * far * wide * 0.5
			table.insert(holes, Vector2.new(math.tan(math.rad(x)) * AWAY, math.tan(math.rad(y)) * AWAY))
		end
		local back = math.exp(-gun.recoilRecovery * every)
		up = (up + gun.recoilVertical * FOLLOW) * back
		side = (side + gun.recoilHorizontal * FOLLOW * random:NextNumber(-1, 1)) * back
		bloom = math.max(bloom + gun.bloomPerShot - gun.bloomRecovery * every, 0)
		if shot == shots then
			break
		end
	end
	return holes
end

-- How many studs from the middle to the edge of the paper, for a gun as it came: every build of it is drawn to that.
local function reachOf(holes: { Vector2 }, low: number): number
	local most = 0.35
	for _, at in holes do
		most = math.max(most, math.abs(at.X), math.abs(at.Y - low))
	end
	return most * 1.12
end
-- Whoever knows that a gun climbs aims a little low with it: by most of what it does as it came.
local AIMS_LOW = 0.75
local function lowFor(holes: { Vector2 }): number
	local sum = 0
	for _, at in holes do
		sum += at.Y
	end
	return sum / math.max(#holes, 1) * AIMS_LOW
end

function Target.new(parent: Instance)
	local paper = Widgets.frame(parent, "Target", SMITH.Paper, 0)
	paper.AnchorPoint = Vector2.new(0.5, 0)
	paper.ClipsDescendants = false
	local age = Instance.new("UIGradient")
	age.Rotation = 90
	age.Color = ColorSequence.new(Color3.new(1, 1, 1), SMITH.PaperFoot)
	age.Parent = paper
	local self =
		setmetatable({ paper = paper, rings = {}, old = {}, holes = {}, square = 0, shown = nil }, Target)
	for index = 1, RINGS do
		local ring = Widgets.frame(
			paper,
			"Ring",
			if index == RINGS then SMITH.Ink else SMITH.Paper,
			if index == RINGS then 0.1 else 1
		)
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.new(0.5, 0, 0.5, -UP)
		Widgets.round(ring)
		if index < RINGS then
			local line = Widgets.stroke(ring, SMITH.Pencil, if index == 1 then 2 else 1.5)
			line.Transparency = 0.35
		end
		self.rings[index] = ring
	end
	for index = 1, HOLES do
		local old = Widgets.frame(paper, "Pencil", SMITH.PencilOld, 1)
		old.AnchorPoint = Vector2.new(0.5, 0.5)
		old.ZIndex = 2
		Widgets.round(old)
		Widgets.stroke(old, SMITH.PencilOld, 1.5)
		self.old[index] = old
		local hole = Widgets.frame(paper, "Hole", SMITH.Shadow, 0)
		hole.AnchorPoint = Vector2.new(0.5, 0.5)
		hole.ZIndex = 3
		Widgets.round(hole)
		local torn = Widgets.stroke(hole, SMITH.Paper, 1.5)
		torn.Transparency = 0.15
		self.holes[index] = hole
	end
	self.foot = Widgets.label(paper, "Foot", FONT.Body, 12, SMITH.InkSoft)
	self.foot.AnchorPoint = Vector2.new(0, 1)
	self.foot.Position = UDim2.new(0, 0, 1, -3)
	self.foot.Size = UDim2.new(1, 0, 0, 15)
	self.foot.TextXAlignment = Enum.TextXAlignment.Center
	self.foot.ZIndex = 4
	return self
end

-- So large, in reference pixels.
function Target.layout(self, square: number)
	self.square = square
	self.paper.Size = UDim2.fromOffset(square, square)
	local inside = square - EDGE
	for index, ring in self.rings do
		local across = math.floor(inside * (if index == RINGS then 0.13 else 1 - (index - 1) * 0.3))
		ring.Size = UDim2.fromOffset(across, across)
	end
	if self.shown then
		self:draw(table.unpack(self.shown))
	end
end

--[[ `now` is the gun as it would be, `before` as it is, `plain` as it came: that one says how large the
     paper is. ]]
function Target.draw(self, weaponId: string, plain: any, before: any, now: any)
	self.shown = { weaponId, plain, before, now }
	if self.square <= 0 then
		return
	end
	local came = Target.holes(weaponId, plain)
	local low = lowFor(came)
	local reach = reachOf(came, low)
	local half = (self.square - EDGE) * 0.5
	local size = math.max(self.square * 0.036, 7)
	local function lay(marks, holes: { Vector2 }, shown: boolean)
		for index, mark in marks do
			local at = holes[index]
			mark.Visible = shown and at ~= nil
			if at then
				local x, y =
					math.clamp(at.X / reach, -1.04, 1.04), math.clamp((at.Y - low) / reach, -1.04, 1.04)
				mark.Position =
					UDim2.new(0.5, math.floor(x * half + 0.5), 0.5, math.floor(-y * half + 0.5) - UP)
				mark.Size = UDim2.fromOffset(size, size)
			end
		end
	end
	lay(self.old, Target.holes(weaponId, before), before ~= now)
	lay(self.holes, Target.holes(weaponId, now), true)
	local one = #Target.holes(weaponId, now)
	self.foot.Text = if (now.pellets or 1) > 1
		then "ONE SHOT, 40 STUDS"
		elseif one == 1 then "ONE IS ENOUGH"
		else "TEN SHOTS, 40 STUDS"
end

function Target.destroy(self)
	self.paper:Destroy()
end

return Target
