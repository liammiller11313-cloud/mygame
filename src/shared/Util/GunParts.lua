--!strict
--[[
	GunParts — puts on a gun what its build says.

	Wherever a gun is seen it is a clone of one template: in the hands, on somebody else, on the floor, in
	the shop, on the workbench. `fit` is asked right after such a clone was made, at its full size and
	before anything of it is measured, and everything after it goes on as with any other gun.

	── WHERE A PART GOES ───────────────────────────────────────────────────────
	Config/GunSeats has a frame for each, in the gun's own space, and the attachment Grip is that space on
	every copy. The parts themselves lie ready in ReplicatedStorage (Util/SmithPieces), modeled or built out
	of blocks: which of the two it is makes no difference here.

	── WHAT IS NEVER DONE ──────────────────────────────────────────────────────
	Nothing of the gun is destroyed. A sight that comes off is made invisible: the reloads, the hands and
	the way a gun is held look for its pieces by name, and one that is gone changes them (GunPieces). And
	no added part gets GunPieces.Attribute, by which a gun is told what it can do; the charm is the one that
	does, because it swings by itself. What sits on a slide, a lid or a magazine says that it goes along
	(GunPieces.On), and the rest simply lies where the gun does.

	What came from the bench has SmithPieces.Mark. Whoever measures a gun leaves those out, or a pistol
	with a suppressor on it would be drawn smaller than one without.
]]

local RunService = game:GetService("RunService")

local GunBuild = require(script.Parent.GunBuild)
local GunPaint = require(script.Parent.GunPaint)
local GunPieces = require(script.Parent.GunPieces)
local GunSeats = require(script.Parent.Parent.Config.GunSeats)
local GunsmithConfig = require(script.Parent.Parent.Config.GunsmithConfig)
local ModelFacing = require(script.Parent.ModelFacing)
local SmithPieces = require(script.Parent.SmithPieces)
local WeaponConfig = require(script.Parent.Parent.Config.WeaponConfig)

type Seat = GunSeats.Seat
type Gun = {
	model: Model,
	seats: { [string]: Seat },
	-- The gun's own space, in the world.
	space: CFrame,
	-- A part of it, for what every part of it is alike in.
	host: BasePart,
	-- How the names of its meshes begin.
	called: string,
}

local GunParts = {}

-- The place of a part that has none of its own name in GunSeats.
local PLACES = table.freeze({
	Laser = "Side",
	Light = "Side",
	LongMag = "Mag",
	QuickMag = "Mag",
	ShellHolder = "Shells",
	ButtPad = "Butt",
	CheekRest = "Comb",
})

-- On what is not to be seen from a distance (Assets/WeaponModels.Detail, which the client has not got).
local DETAIL = "FL_Detail"
--[[ The glowing dot in a sight. It is for everybody else, and for the bench: whoever aims through it has one
     drawn by the crosshair, which goes where the round goes (UI/CrosshairController). ]]
GunParts.Dot = "FL_Dot"
--[[ An attachment in the magazine when something was put on its end: how far down it reaches now. The hand
     that brings a new one has its palm under that (Weapon/Guns/Magazine). ]]
GunParts.Foot = "Foot"

local DOTTED = table.freeze({ RedDot = true, Holo = true, Prism = true })
local DOT_WIDE = 0.016
local DOT_RED = Color3.fromRGB(255, 48, 36)
local WARM = Color3.fromRGB(255, 196, 96)
local BULB_WIDE = 0.2

-- How high the pieces are that go under another: a rail, and the foot of a ring that is 0.21 inside.
local RAIL_HIGH, RAIL_LONG = 0.07, 0.8
local RING, RING_FOOT = 0.21, 0.265
-- What is put round the end of a magazine: how high it is, and how much of that is round it.
local SLEEVE = table.freeze({ LongMag = { 0.36, 0.09 }, QuickMag = { 0.24, 0.08 } })
-- It is this much wider than what it is put round.
local ROUND_IT = 0.03
-- A cheek rest as it was modeled.
local PAD_HIGH, PAD_LONG = 0.16, 0.7
-- Where the middle of the palm is on a front grip, under the rail.
local PALM = table.freeze({ Vertical = Vector3.new(0, -0.3, 0), Angled = Vector3.new(0, -0.2, 0.04) })

-- Farther than this from the middle of a gun a charm hangs at the side of it, and this share of what of it
-- would be in the gun is how far it is hung out.
local BESIDE, HOOKED = 0.03, 0.72
local STEEL = Color3.fromRGB(96, 98, 102)

local TAPE = Color3.fromRGB(158, 30, 28)
local LETTERS = Color3.fromRGB(246, 240, 230)
local TAPE_THICK = 0.014
-- On the strip: how long it may be, as so many times its height.
local LONGEST = "FL_Longest"

--[[ What hangs at the side of a gun looks back past the hand that holds it, and a little out to the side: at
     its owner, and at whoever stands beside them. ]]
local CHARM_LOOKS = CFrame.Angles(0, math.rad(-40), 0)

-- ── small things ────────────────────────────────────────────────────────────

local function point(model: Instance, name: string): Attachment?
	for _, item in model:GetDescendants() do
		if item:IsA("Attachment") and item.Name == name then
			return item
		end
	end
	return nil
end

-- Puts one of the gun's own points somewhere else. It keeps the way it looks.
local function move(gun: Gun, name: string, to: Vector3)
	local found = point(gun.model, name)
	local host = found and found.Parent
	if found and host and host:IsA("BasePart") then
		local turn = found.CFrame.Rotation
		found.CFrame = CFrame.new(host.CFrame:PointToObjectSpace(gun.space * to)) * turn
	end
end

--[[ How long a piece is along the axes of its own frame, as a share of what it was. Its frame stays where it
     is, and what is in it goes along. (A part of it that lies across another axis has its sides the other
     way round.) ]]
local function stretch(piece: PVInstance, by: Vector3)
	local frame = piece:GetPivot()
	local parts: { BasePart } = {}
	if piece:IsA("BasePart") then
		table.insert(parts, piece)
	end
	for _, part in piece:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	for _, part in parts do
		local at = frame:ToObjectSpace(part.CFrame)
		local x, y, z = at.XVector:Abs(), at.YVector:Abs(), at.ZVector:Abs()
		local own = Vector3.new(
			x:Dot(by) / (x.X + x.Y + x.Z),
			y:Dot(by) / (y.X + y.Y + y.Z),
			z:Dot(by) / (z.X + z.Y + z.Z)
		)
		part.Size *= own
		for _, child in part:GetChildren() do
			if child:IsA("Attachment") then
				child.CFrame = CFrame.new(child.Position * own) * child.CFrame.Rotation
			end
		end
		local to = CFrame.new(at.Position * by) * at.Rotation
		if part == piece then
			part.PivotOffset = to:Inverse()
		end
		part.CFrame = frame * to
	end
end

-- What every part that was added is like: it is looked at and nothing else.
local function dress(gun: Gun, part: BasePart, slot: string, on: string?)
	part.Anchored = gun.host.Anchored
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.Locked = true
	part:SetAttribute(DETAIL, true)
	part:SetAttribute(SmithPieces.Mark, slot)
	part:SetAttribute(GunPieces.On, on)
	part.Parent = gun.model
	if not part.Anchored then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = gun.host
		weld.Part1 = part
		weld.Parent = part
	end
end

--[[ A piece of the bench on the gun, its frame at `frame` in the gun's space. Its parts lie in the gun as its
     own do, and not in a model of theirs. Nil when nobody has laid that piece out. ]]
local function add(
	gun: Gun,
	name: string,
	frame: CFrame,
	slot: string,
	on: string?,
	by: Vector3?
): { BasePart }?
	local piece = SmithPieces.take(name)
	if not piece then
		return nil
	end
	if by and by ~= Vector3.one then
		stretch(piece, by)
	end
	SmithPieces.put(piece, gun.space * frame)
	local parts: { BasePart } = {}
	if piece:IsA("BasePart") then
		table.insert(parts, piece)
	else
		for _, part in piece:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(parts, part)
			end
		end
	end
	for _, part in parts do
		part.Name = name
		dress(gun, part, slot, on)
	end
	if not piece:IsA("BasePart") then
		piece:Destroy()
	end
	return parts
end

--[[ A point of a piece that is on the gun, in the gun's space, and the point itself, for what is written on it. ]]
local function pointOf(gun: Gun, parts: { BasePart }, name: string): (Vector3?, Attachment?)
	for _, part in parts do
		local found = SmithPieces.point(part, name)
		if found then
			return gun.space:PointToObjectSpace(part.CFrame * found.Position), found
		end
	end
	return nil, nil
end

local function glow(gun: Gun, at: Vector3, wide: number, color: Color3, slot: string, on: string?): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * wide
	part.CFrame = gun.space * CFrame.new(at)
	part.Color = color
	part.Material = Enum.Material.Neon
	part.CastShadow = false
	part.Name = GunParts.Dot
	dress(gun, part, slot, on)
	return part
end

-- ── taking things off ───────────────────────────────────────────────────────

local function inside(part: BasePart, at: Vector3): boolean
	local off = part.CFrame:PointToObjectSpace(at):Abs() - part.Size / 2
	return math.max(off.X, off.Y, off.Z) <= 0
end

local function darken(part: BasePart)
	part.Transparency = 1
	-- One with a place in the order would be lit again by the next full magazine (Weapon/Guns/Lights).
	part:SetAttribute(GunPieces.Light, nil)
end

--[[ A piece of the gun that is in the way of what is put there. The lights that sit in it are parts of their
     own, and would be left in the air. ]]
local function hide(gun: Gun, name: string)
	local piece = gun.model:FindFirstChild(gun.called .. "_" .. name, true)
	if not piece or not piece:IsA("BasePart") then
		return
	end
	piece.Transparency = 1
	local moves = piece:GetAttribute(GunPieces.Attribute)
	for _, part in gun.model:GetDescendants() do
		if
			part:IsA("BasePart")
			and part ~= piece
			and part.Name == "FL_Light"
			and ((moves ~= nil and part:GetAttribute(GunPieces.On) == moves) or inside(piece, part.Position))
		then
			darken(part)
		end
	end
end

-- ── putting things on ───────────────────────────────────────────────────────

--[[ What goes between the gun and the part where the gun has nothing to put it on, and where the part goes
     then. `up` is 1 for what stands on it and -1 for what hangs from it. ]]
local function under(gun: Gun, seat: Seat, slot: string, up: number): CFrame
	local size = seat.size or 1
	if seat.clamp then
		local wide = seat.clamp / RING
		add(gun, SmithPieces.Part .. "Clamp", seat.at, slot, seat.on, Vector3.new(wide, wide, 1))
		return seat.at * CFrame.new(0, -RING_FOOT * wide, 0)
	elseif seat.base then
		local lies = if up > 0 then seat.at else seat.at * CFrame.Angles(0, 0, math.pi)
		local long = (seat.long or RAIL_LONG) / RAIL_LONG
		add(gun, SmithPieces.Part .. seat.base, lies, slot, seat.on, Vector3.new(size, size, long))
		return seat.at * CFrame.new(0, up * RAIL_HIGH * size, 0)
	end
	return seat.at
end

local function sight(gun: Gun, id: string, seat: Seat)
	local size = seat.size or 1
	local at = under(gun, seat, "Sight", 1)
	local parts = add(gun, SmithPieces.Part .. id, at, "Sight", seat.on, Vector3.one * size)
	if not parts then
		return
	end
	local line = pointOf(gun, parts, SmithPieces.Line) or (at * CFrame.new(0, 0.28 * size, 0)).Position
	move(gun, "Sight", Vector3.new(line.X, line.Y, seat.eye or line.Z))
	if DOTTED[id] then
		local dot = glow(gun, line, DOT_WIDE * math.max(size, 0.75), DOT_RED, "Sight", seat.on)
		dot:SetAttribute(GunParts.Dot, true)
	end
end

local function muzzle(gun: Gun, id: string, seat: Seat)
	local size = seat.size or 1
	local parts = add(gun, SmithPieces.Part .. id, seat.at, "Muzzle", seat.on, Vector3.one * size)
	if not parts then
		return
	end
	-- The flash and the round come out of the front of it.
	local front = 0
	local back = (gun.space * seat.at):Inverse()
	for _, part in parts do
		local at = back * part.CFrame
		local half = part.Size / 2
		local reach = at.XVector:Abs() * half.X + at.YVector:Abs() * half.Y + at.ZVector:Abs() * half.Z
		front = math.min(front, at.Position.Z - reach.Z)
	end
	move(gun, "Muzzle", seat.at * Vector3.new(0, 0, front - 0.01))
end

local function grip(gun: Gun, id: string, seat: Seat)
	local size = seat.size or 1
	local at = under(gun, seat, "Grip", -1)
	local parts = add(gun, SmithPieces.Part .. id, at, "Grip", seat.on, Vector3.one * size)
	if parts and PALM[id] then
		-- The left hand takes it. (It is a point in front of the palm, as on every gun.)
		move(gun, "Support", pointOf(gun, parts, SmithPieces.Hold) or at * (PALM[id] * size))
	end
end

local function magazine(gun: Gun, id: string, seat: Seat)
	local size = seat.size or 1
	local high, round = SLEEVE[id][1] * size, SLEEVE[id][2] * size
	local parts = add(
		gun,
		SmithPieces.Part .. id,
		seat.at * CFrame.new(0, round, 0),
		"Mag",
		seat.on,
		Vector3.new((seat.wide or 0.2) + ROUND_IT * size, high, (seat.deep or 0.5) + ROUND_IT * size)
	)
	local own = parts and gun.model:FindFirstChild(gun.called .. "_Mag", true)
	if own and own:IsA("BasePart") then
		local foot = Instance.new("Attachment")
		foot.Name = GunParts.Foot
		foot.CFrame = own.CFrame:ToObjectSpace(gun.space * seat.at * CFrame.new(0, round - high, 0))
		foot.Parent = own
	end
end

local function stock(gun: Gun, id: string, seat: Seat)
	local size = seat.size or 1
	local by = if id == "ButtPad"
		then Vector3.new((seat.wide or 0.2) + 0.02, (seat.high or 0.5) + 0.02, size)
		else Vector3.new(
			(seat.wide or 0.2) + 0.02,
			(seat.high or PAD_HIGH) / PAD_HIGH,
			(seat.long or PAD_LONG) / PAD_LONG * size
		)
	add(gun, SmithPieces.Part .. id, seat.at, "Stock", seat.on, by)
end

local function fitPart(gun: Gun, slot: string, id: string)
	local seat = gun.seats[id] or gun.seats[PLACES[id] or slot]
	if not seat then
		return -- Nothing of it is seen from outside: a spring, a trigger.
	end
	-- Before anything comes off: a gun nothing can be put on keeps its own sight.
	if not SmithPieces.find(SmithPieces.Part .. id) then
		return
	end
	for _, name in seat.hide or {} do
		hide(gun, name)
	end
	if slot == "Sight" then
		sight(gun, id, seat)
	elseif slot == "Muzzle" then
		muzzle(gun, id, seat)
	elseif slot == "Grip" then
		grip(gun, id, seat)
	elseif slot == "Stock" then
		stock(gun, id, seat)
	elseif SLEEVE[id] then
		magazine(gun, id, seat)
	else
		add(gun, SmithPieces.Part .. id, seat.at, slot, seat.on, Vector3.one * (seat.size or 1))
	end
end

--[[ It hangs from a cord and swings (Weapon/Guns/Charm), so of all that is added it is the one piece in its own
     right. Two guns come with one, and there is one hook. ]]
local function charm(gun: Gun, id: string)
	local seat = gun.seats.Charm
	if not seat or not SmithPieces.find(SmithPieces.Charm .. id) then
		return
	end
	for _, own in gun.model:GetDescendants() do
		if own:IsA("BasePart") and own:GetAttribute(GunPieces.Attribute) == GunPieces.Charm then
			own.Transparency = 1
			own:SetAttribute(GunPieces.Attribute, nil)
		end
	end
	local size = Vector3.one * (seat.size or 1)
	local parts = add(gun, SmithPieces.Charm .. id, seat.at * CHARM_LOOKS, "Charm", nil, size)
	if not parts then
		return
	end
	-- One at the side of a gun hangs a little out from it, on a hook, or half of it would be in the metal.
	local hung = seat.at
	if math.abs(seat.at.X) > BESIDE then
		local side = math.sign(seat.at.X)
		local inward = 0
		for _, one in parts do
			local at = gun.space:ToObjectSpace(one.CFrame)
			local half = at.XVector:Abs() * one.Size.X
				+ at.YVector:Abs() * one.Size.Y
				+ at.ZVector:Abs() * one.Size.Z
			inward = math.max(inward, half.X / 2 - (at.X - seat.at.X) * side)
		end
		local out = inward * HOOKED
		hung = CFrame.new(side * out, 0, 0) * seat.at
		for _, one in parts do
			one.CFrame = gun.space * CFrame.new(side * out, 0, 0) * gun.space:ToObjectSpace(one.CFrame)
		end
		local hook = Instance.new("Part")
		hook.Name = "FL_Hook"
		hook.Shape = Enum.PartType.Cylinder
		hook.Size = Vector3.new(out + 0.04, 0.022, 0.022)
		hook.CFrame = gun.space * CFrame.new(seat.at.Position + Vector3.xAxis * side * (out / 2 - 0.01))
		hook.Color = STEEL
		hook.Material = Enum.Material.Metal
		hook.CastShadow = false
		dress(gun, hook, "Charm", nil)
	end
	-- Of several parts the largest is the weight on the cord, and the others are on that.
	local body = parts[1]
	for _, one in parts do
		if one.Size.X * one.Size.Y * one.Size.Z > body.Size.X * body.Size.Y * body.Size.Z then
			body = one
		end
	end
	for _, one in parts do
		one:SetAttribute(GunPieces.On, if one == body then nil else GunPieces.Charm)
	end
	body:SetAttribute(GunPieces.Attribute, GunPieces.Charm)
	body:SetAttribute(GunPieces.Reach, 0)
	local axle = Instance.new("Attachment")
	axle.Name = GunPieces.Axle
	axle.CFrame = body.CFrame:ToObjectSpace(gun.space * hung)
	axle.Parent = body
	local bright, mark = pointOf(gun, parts, SmithPieces.Glow)
	if bright then
		-- The light bulb's, unless the charm says how wide it shines and in what color. One 0 wide has only the light.
		local wide = tonumber(mark and mark:GetAttribute(SmithPieces.Wide)) or BULB_WIDE
		local tone = mark and mark:GetAttribute(SmithPieces.Tone)
		local color = if typeof(tone) == "Color3" then tone else WARM
		-- Round the glass and not in it: nothing shines through a mesh.
		local shine = glow(gun, bright, math.max(wide, 0.02) * size.X, color, "Charm", GunPieces.Charm)
		shine.Name = "FL_Glow"
		shine.Transparency = if wide > 0 then 0.5 else 1
		--[[ And a little of it falls on the gun: on the one in one's own hands and on the bench, which each screen
		     builds for itself. The server's are everybody else's, and eight of those would be eight lights more. ]]
		if RunService:IsClient() then
			local light = Instance.new("PointLight")
			light.Color = color
			light.Range = 3
			light.Brightness = 0.16
			light.Shadows = false
			light.Parent = shine
		end
	end
end

--[[ The strip with those words on it. It is as long as they are, and one that would be longer than the
     place for it has narrower letters. ]]
local function write(strip: BasePart, face: SurfaceGui, words: TextLabel, tag: string)
	local high = strip.Size.Y
	local longest = tonumber(strip:GetAttribute(LONGEST)) or 4.5
	local long = math.min(longest, 0.62 * (utf8.len(tag) or #tag) + 0.9)
	strip.Size = Vector3.new(high * long, high, strip.Size.Z)
	face.CanvasSize = Vector2.new(math.round(long * 64), 64)
	words.Text = tag
end

--[[ The name its owner gave it, punched into a strip of red tape. (What is on a SurfaceGui does not draw in the
     window of a menu: there it is the strip alone.) ]]
local function plate(gun: Gun, tag: string)
	local seat = gun.seats.Plate
	if not seat then
		return
	end
	local high = seat.high or 0.13
	local strip = Instance.new("Part")
	strip.Name = "FL_Plate"
	strip.Size = Vector3.new(high, high, TAPE_THICK)
	strip.CFrame = gun.space * seat.at * CFrame.new(0, 0, -TAPE_THICK / 2)
	strip.Color = TAPE
	strip.Material = Enum.Material.SmoothPlastic
	strip.CastShadow = false
	strip:SetAttribute(LONGEST, (seat.wide or 0.62) / high)
	local face = Instance.new("SurfaceGui")
	face.Name = "Name"
	face.Face = Enum.NormalId.Front
	face.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	face.LightInfluence = 1
	face.MaxDistance = 40
	local words = Instance.new("TextLabel")
	words.Name = "Words"
	words.BackgroundTransparency = 1
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Position = UDim2.fromScale(0.5, 0.54)
	words.Size = UDim2.new(1, -14, 0.84, 0)
	words.Font = Enum.Font.SpecialElite
	words.TextColor3 = LETTERS
	words.TextScaled = true
	words.Parent = face
	face.Parent = strip
	write(strip, face, words, tag)
	dress(gun, strip, "Plate", seat.on)
end

--[[ Another name on a gun that is finished, whatever size it is drawn in by now. False when it has no strip to
     write that on, or one it should not have any more: then the gun has to be made anew. ]]
function GunParts.retag(model: Model, tag: string?): boolean
	local new = tag or ""
	local strip = model:FindFirstChild("FL_Plate", true)
	if not strip or not strip:IsA("BasePart") then
		return new == ""
	end
	local face = strip:FindFirstChildWhichIsA("SurfaceGui")
	local words = face and face:FindFirstChildWhichIsA("TextLabel")
	if new == "" or not face or not words then
		return false
	end
	write(strip, face, words, new)
	return true
end

-- ── paint ───────────────────────────────────────────────────────────────────

-- ── the gun ─────────────────────────────────────────────────────────────────

local function gunIn(model: Model, called: string, seats: { [string]: Seat }): Gun?
	local held = point(model, "Grip")
	local host = held and held.Parent
	if not held or not host or not host:IsA("BasePart") then
		return nil
	end
	return {
		model = model,
		seats = seats,
		space = host.CFrame * held.CFrame,
		host = host,
		called = called,
	}
end

--[[ On a fresh clone at size 1, before anything of it is measured or scaled: hides what is taken off,
     puts on the parts, the paint, the charm and the name. Does nothing to a gun that was not made for
     this game. ]]
function GunParts.fit(model: Model, weaponId: string, text: string?, tag: string?)
	local seats = GunSeats[weaponId]
	if not seats or model:GetAttribute(GunPieces.Made) ~= true then
		return
	end
	local build = GunBuild.decode(weaponId, text)
	local named = if tag and tag ~= "" then tag else nil
	if not build and not named then
		return
	end
	-- A pair is two guns, each in a model of its own. The right one has the charm and the name.
	local definition = WeaponConfig.get(weaponId)
	local halves = if definition and definition.dualWield then ModelFacing.halvesOf(model) else nil
	local whole, called = model, weaponId
	if halves then
		local right = halves[1]
		for _, half in halves do
			if half.model.Name == "FL_Right" or half.model.Name == weaponId .. "R" then
				right = half
			end
		end
		called = weaponId .. "R"
		whole = right.model
	end
	local gun = gunIn(whole, called, seats)
	if gun then
		if build and build.parts then
			for _, slot in GunsmithConfig.Slots do
				local id = build.parts[slot]
				if id then
					fitPart(gun, slot, id)
				end
			end
		end
		if build and build.charm then
			charm(gun, build.charm)
		end
		if named then
			plate(gun, named)
		end
	end
	if build and build.paint then
		GunPaint.apply(model, weaponId, build.paint)
	end
end

-- What a cache of finished guns goes by. "" for a plain one, whichever way its line says so.
function GunParts.key(weaponId: string, line: string?, tag: string?): string
	local text = GunBuild.encode(weaponId, GunBuild.decode(weaponId, line))
	if tag and tag ~= "" then
		return (if text == "" then weaponId .. "|" else text) .. "#" .. tag
	end
	return text
end

return table.freeze(GunParts)
