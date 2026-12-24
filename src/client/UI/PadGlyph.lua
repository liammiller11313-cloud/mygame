--!nonstrict
--[[
	PadGlyph — the pictures on the touch pad, drawn from Frames.

	The pad's buttons said FIRE, RELOAD and CROUCH in words, which is a
	keyboard's idea of a button. A thumb reads a shape. Nobody can upload an
	image from where this game is built and the house style has none anyway
	(docs/LOOK.md), so every glyph here is made of the same few UI primitives
	the rest of the interface already uses:

	  bar   a filled rectangle, its corners just taken off, any rotation
	  pill  a rectangle with fully rounded ends (UICorner 0.5)
	  dot   a filled circle
	  ring  a circle outline: a Frame with a UIStroke, drawn outside it
	  arc   a ring with one side cut away by an unrotated, clipping Frame
	  dome  a pill with its bottom cut flat the same way

	All in a 100-unit box, origin top-left, y down, rotation in degrees
	clockwise (GuiObject.Rotation). Rotation only ever lands on a bar or a pill
	at the top of a glyph: a rotated child does not clip, so nothing rotated is
	ever put inside a clipping Frame.

	TouchController draws the pad with these. AbilityController borrows the X
	for the touch CANCEL under an ability placement, so the one other button a
	phone gets in a fight is drawn in the same hand. ItemIcon borrows the slot
	pictures (Shoot, Melee, Throw, Heal, Pills) as an empty hotbar tile's sign,
	drawn at 24 reference px, so a change to one of those shows on the hotbar
	too. And a ping's mark wears one of these at 22 (CalloutController), which is
	the smallest any of them is drawn: CalloutConfig says which goes on what.

	── THE RULES THE TABLE KEEPS ───────────────────────────────────────────────
	Strokes are 9 to 11 units; a fine line is 8 and nothing is under 6. On the
	smallest button on the smallest phone a unit is about 0.3 real pixels, so
	that is a 3-pixel stroke and a 2-pixel hairline at worst, and three quarters of
	that while a picture has its name under it (BUTTON NAMES). One colour per
	glyph, no cut-outs: a hole would have to be painted in the button's own
	fill, which is see-through, so it would show the world as a darker blob.

	── CHANGING ONE ────────────────────────────────────────────────────────────
	The table below is data. Render it before you ship it:
	`python3 scripts/pad_glyph_previz.py src/client/UI/PadGlyph.lua out.png`
	draws this file's table at phone and desktop size, idle, held, cooling and
	with a name, over a dark and a bright world, and fails on a malformed part.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local UITheme = require(Shared.Config.UITheme)

local ImageCheck = require(script.Parent.ImageCheck)

local PAD_ICON = UITheme.PadIcon
local SLOT = Enums.Slot
local ABILITY = Enums.Ability

--[[ The uploaded stand-ins, by glyph name. Read through the theme table when
     there is one, and an empty map when there is not: the drawings need
     nothing else from UITheme.PadIcon (the caller passes the size and the
     colour), so a build without that table still draws every glyph and only
     loses the overrides. ]]
local IMAGES: { [string]: string } = if PAD_ICON then PAD_ICON.Images else {}

--[[ { kind, x, y, ... } per part; see the header for each kind's fields:
       { "bar", x, y, w, h, rotation }     { "pill", x, y, w, h, rotation }
       { "dot", x, y, diameter }           { "ring", x, y, diameter, stroke }
       { "arc", x, y, diameter, stroke, side, keep }   side R/L/T/B is cut away
       { "dome", x, y, w, h, keep }        keep = share of the height left ]]
local GLYPHS: { [string]: { { any } } } = {
	--[[ The ones no button wears: what a tip and the HOW TO PLAY page point at
	     (UI/LessonController, UI/BriefController). Round ends throughout, as the cards
	     they are on have. First the two thumbs, or the two sticks: one pushed up, and one
	     that goes to both sides. ]]
	ThumbLeft = {
		{ "ring", 50, 58, 72, 8 },
		{ "dot", 50, 40, 38 },
	},
	ThumbRight = {
		{ "dot", 50, 50, 34 },
		{ "pill", 17, 43, 24, 9, -45 },
		{ "pill", 17, 57, 24, 9, 45 },
		{ "pill", 83, 43, 24, 9, 45 },
		{ "pill", 83, 57, 24, 9, -45 },
	},
	-- A light tower: a trailer on two wheels, its mast, its lamps.
	LightTower = {
		{ "pill", 50, 68, 64, 22, 0 },
		{ "pill", 13, 76, 18, 6, 0 },
		{ "dot", 36, 85, 18 },
		{ "dot", 64, 85, 18 },
		{ "bar", 50, 40, 7, 40, 0 },
		{ "pill", 32, 18, 24, 14, -14 },
		{ "pill", 68, 18, 24, 14, 14 },
		{ "pill", 50, 13, 16, 13, 0 },
	},
	-- The radio mast: two legs to a point, two braces, a wave either side of its tip.
	Mast = {
		{ "pill", 40, 62, 7, 74, 10 },
		{ "pill", 60, 62, 7, 74, -10 },
		{ "bar", 50, 48, 18, 6, 0 },
		{ "bar", 50, 68, 26, 6, 0 },
		{ "dot", 50, 20, 14 },
		{ "arc", 50, 20, 44, 6, "L", 0.28 },
		{ "arc", 50, 20, 44, 6, "R", 0.28 },
	},
	--[[ A light tower's puzzle: the fuse, the box it goes in, its wire going to a lamp,
	     the note, the keypad, the switches and the wires that have come off. ]]
	Fuse = {
		{ "bar", 50, 50, 44, 26, 0 },
		{ "pill", 23, 50, 12, 40, 0 },
		{ "pill", 77, 50, 12, 40, 0 },
	},
	FuseBox = {
		{ "pill", 50, 13, 80, 7, 0 },
		{ "pill", 50, 87, 80, 7, 0 },
		{ "pill", 13.5, 50, 7, 81, 0 },
		{ "pill", 86.5, 50, 7, 81, 0 },
		{ "bar", 50, 50, 34, 20, 0 },
		{ "pill", 29, 50, 9, 32, 0 },
		{ "pill", 71, 50, 9, 32, 0 },
	},
	Connect = {
		{ "dot", 16, 74, 22 },
		{ "pill", 34, 74, 40, 10, 0 },
		{ "pill", 49, 51, 10, 56, 0 },
		{ "pill", 58, 28, 28, 10, 0 },
		{ "ring", 82, 28, 32, 8 },
		{ "dot", 82, 28, 10 },
	},
	Note = {
		{ "pill", 50, 12, 64, 7, 0 },
		{ "pill", 50, 88, 64, 7, 0 },
		{ "pill", 21.5, 50, 7, 83, 0 },
		{ "pill", 78.5, 50, 7, 83, 0 },
		{ "pill", 50, 34, 36, 7, 0 },
		{ "pill", 50, 51, 36, 7, 0 },
		{ "pill", 43, 68, 22, 7, 0 },
	},
	Keypad = {
		{ "dot", 24, 24, 19 },
		{ "dot", 50, 24, 19 },
		{ "dot", 76, 24, 19 },
		{ "dot", 24, 50, 19 },
		{ "dot", 50, 50, 19 },
		{ "dot", 76, 50, 19 },
		{ "dot", 24, 76, 19 },
		{ "dot", 50, 76, 19 },
		{ "dot", 76, 76, 19 },
	},
	Switches = {
		{ "pill", 17, 53, 8, 66, 0 },
		{ "dot", 17, 28, 21 },
		{ "pill", 39, 53, 8, 66, 0 },
		{ "dot", 39, 76, 21 },
		{ "pill", 61, 53, 8, 66, 0 },
		{ "dot", 61, 28, 21 },
		{ "pill", 83, 53, 8, 66, 0 },
		{ "dot", 83, 76, 21 },
	},
	Wires = {
		{ "dot", 14, 24, 18 },
		{ "dot", 86, 24, 18 },
		{ "dot", 14, 50, 18 },
		{ "dot", 86, 50, 18 },
		{ "dot", 14, 76, 18 },
		{ "dot", 86, 76, 18 },
		{ "pill", 50, 37, 76, 8, 19 },
		{ "pill", 50, 37, 76, 8, -19 },
		{ "pill", 50, 76, 68, 8, 0 },
	},
	-- Three of them, together.
	Team = {
		{ "dot", 50, 27, 27 },
		{ "dome", 50, 74, 46, 56, 0.86 },
		{ "dot", 12, 41, 19 },
		{ "dome", 12, 77, 24, 38, 0.86 },
		{ "dot", 88, 41, 19 },
		{ "dome", 88, 77, 24, 38, 0.86 },
	},
	-- Something that hurts: an exclamation mark.
	Danger = {
		{ "pill", 50, 38, 16, 54, 0 },
		{ "dot", 50, 82, 18 },
	},
	-- FIRE with a gun up: a cartridge. Tip, a gap, the case, a gap, the rim.
	Shoot = {
		{ "dome", 50, 31, 34, 42, 0.62 },
		{ "bar", 50, 59, 34, 38, 0 },
		{ "bar", 50, 86.5, 46, 11, 0 },
	},
	-- AIM: a scope picture. Ring, hairline cross, centre dot.
	Aim = {
		{ "ring", 50, 50, 78, 9 },
		{ "bar", 50, 50, 8, 92, 0 },
		{ "bar", 50, 50, 92, 8, 0 },
		{ "dot", 50, 50, 18 },
	},
	--[[ RELOAD: an arrow going round, open on the right. Its head is solid and points the
	     way the ring turns there; two thin strokes pointing down read as a C and a tick. ]]
	Reload = {
		{ "arc", 47, 56, 74, 12, "R", 0.68 },
		{ "dot", 60, 83.8, 13 },
		{ "pill", 63.5, 36.5, 34, 13, -20 },
		{ "pill", 69.5, 24, 34, 13, 70 },
		{ "pill", 68, 31.5, 28, 18, 25 },
	},
	-- MELEE, and FIRE with the melee slot up: a knife, point up and right.
	Melee = {
		{ "bar", 58, 42, 58, 16, -45 },
		{ "bar", 77.5, 22.5, 11.5, 11.5, 0 },
		{ "bar", 79, 21, 13, 13, 45 },
		{ "bar", 33, 67, 34, 10, 45 },
		{ "bar", 24, 76, 24, 13, -45 },
	},
	-- SHOVE: an open palm.
	Shove = {
		{ "bar", 54, 64, 46, 34, 0 },
		{ "bar", 36, 36, 9, 30, 0 },
		{ "bar", 48, 33, 9, 36, 0 },
		{ "bar", 60, 33, 9, 36, 0 },
		{ "bar", 72, 37, 9, 28, 0 },
		{ "bar", 27, 64, 9, 26, -35 },
	},
	--[[ JUMP: a solid arrow up with a line under it, which is the sign on Roblox's own
	     jump button and so the one every phone player already knows. It was two
	     chevrons, which say "rank up". ]]
	Jump = {
		{ "pill", 37, 34, 54, 17, -45 },
		{ "pill", 63, 34, 54, 17, 45 },
		{ "bar", 50, 50, 28, 46, 0 },
		{ "pill", 50, 87, 30, 10, 0 },
	},
	-- CROUCH: somebody down on one knee, seen from the side.
	Crouch = {
		{ "dot", 60, 18, 22 },
		{ "pill", 49, 46, 18, 37, 28 },
		{ "pill", 70, 42, 30, 10, 14 },
		{ "pill", 56, 64, 37, 15, -8 },
		{ "pill", 70, 76, 13, 33, 6 },
		{ "pill", 33, 72, 14, 32, 24 },
		{ "pill", 23, 86, 28, 12, 0 },
	},
	-- SLIDE, which is CROUCH's button at a run: the same somebody leaning back, a leg out in front.
	Slide = {
		{ "dot", 26, 32, 21 },
		{ "pill", 42, 56, 18, 44, -44 },
		{ "pill", 74, 78, 50, 14, 6 },
		{ "pill", 65, 62, 32, 13, -28 },
		{ "pill", 79, 66, 13, 28, -16 },
		{ "pill", 22, 65, 11, 34, 12 },
		{ "pill", 50, 94, 92, 7, 0 },
	},
	-- USE: a hand, one finger up.
	Use = {
		{ "bar", 56, 68, 40, 34, 0 },
		{ "bar", 41.5, 34, 11, 46, 0 },
		{ "bar", 53, 50, 9, 10, 0 },
		{ "bar", 63, 50, 9, 10, 0 },
		{ "bar", 73, 51, 7, 8, 0 },
		{ "bar", 30, 66, 10, 24, 38 },
	},
	-- PING, and a ping of nothing in particular: a map pin.
	Ping = {
		{ "ring", 50, 36, 52, 11 },
		{ "bar", 39.6, 70, 11, 42, -27 },
		{ "bar", 60.4, 70, 11, 42, 27 },
	},
	-- FIRE with a throwable up: a lob, an arc with its head on the right.
	Throw = {
		{ "dot", 18, 70, 16 },
		{ "arc", 50, 66, 68, 10, "B", 0.52 },
		{ "bar", 77, 70, 22, 10, 45 },
		{ "bar", 89, 70, 22, 10, -45 },
	},
	-- FIRE with the health slot up: a bold cross.
	Heal = {
		{ "bar", 50, 50, 24, 74, 0 },
		{ "bar", 50, 50, 74, 24, 0 },
	},
	-- FIRE with the pills slot up: a capsule on the slant, in two halves.
	-- Each half is a pill with a bar squaring off its inner end; the gap
	-- between them is the capsule's seam, not a cut-out.
	Pills = {
		{ "pill", 67, 33, 40, 34, -45 },
		{ "bar", 60, 40, 20, 34, -45 },
		{ "pill", 33, 67, 40, 34, -45 },
		{ "bar", 40, 60, 20, 34, -45 },
	},
	--[[ The four a ping has that no button does (CalloutConfig). A gun on the
	     floor: a pistol, because a cartridge is what AMMO wears. ]]
	Gun = {
		{ "bar", 52, 32, 80, 22, 0 },
		{ "bar", 29, 62, 21, 46, 14 },
		{ "bar", 53, 52, 9, 18, 0 },
	},
	-- A door: its frame, standing on the floor, and the handle.
	Door = {
		{ "bar", 25, 50, 10, 84, 0 },
		{ "bar", 75, 50, 10, 84, 0 },
		{ "bar", 50, 13, 60, 10, 0 },
		{ "bar", 50, 91, 90, 10, 0 },
		{ "dot", 60, 53, 13 },
	},
	-- Something the team has to do: a flag on its pole.
	Flag = {
		{ "bar", 24, 50, 11, 92, 0 },
		{ "bar", 58, 28, 58, 42, 0 },
	},
	-- A teammate: head and shoulders.
	Person = {
		{ "dot", 50, 25, 36 },
		{ "dome", 50, 74, 76, 52, 0.86 },
	},
	-- FIRE while dead and watching a teammate: the spectate camera's next.
	Next = {
		{ "bar", 46, 50, 64, 11, 0 },
		{ "bar", 70, 39.5, 34, 11, 45 },
		{ "bar", 70, 60.5, 34, 11, -45 },
	},
	-- AIM while dead and watching a teammate: the spectate camera's back.
	Back = {
		{ "bar", 54, 50, 64, 11, 0 },
		{ "bar", 30, 39.5, 34, 11, -45 },
		{ "bar", 30, 60.5, 34, 11, 45 },
	},
	--[[ Not a pad button's: the ammo counter's on touch, which swaps the two guns
	     (HudController's buildAmmo, at 26 reference px). An arrow each way. ]]
	Swap = {
		{ "bar", 46, 33, 60, 10, 0 },
		{ "bar", 70, 25.5, 26, 10, 45 },
		{ "bar", 70, 40.5, 26, 10, -45 },
		{ "bar", 54, 67, 60, 10, 0 },
		{ "bar", 30, 59.5, 26, 10, -45 },
		{ "bar", 30, 74.5, 26, 10, 45 },
	},
	-- The touch CANCEL under an ability placement (AbilityController): an X.
	Cancel = {
		{ "bar", 50, 50, 92, 11, 45 },
		{ "bar", 50, 50, 92, 11, -45 },
	},
	-- SPECIAL (the walrus's flame): a fan of three jets from a core.
	Breath = {
		{ "bar", 30, 50, 22, 22, 45 },
		{ "bar", 58, 34, 40, 9, -16 },
		{ "bar", 62, 50, 48, 9, 0 },
		{ "bar", 58, 66, 40, 9, 16 },
	},
	-- ABILITY: Shield.
	Shield = {
		{ "bar", 50, 38, 56, 40, 0 },
		{ "bar", 50, 58, 39.6, 39.6, 45 },
	},
	-- ABILITY: Turret, a gun on a tripod.
	Turret = {
		{ "bar", 66, 30, 46, 9, 0 },
		{ "bar", 38, 32, 30, 22, 0 },
		{ "bar", 40, 50, 10, 16, 0 },
		{ "bar", 28, 72, 9, 34, 28 },
		{ "bar", 52, 72, 9, 34, -28 },
		{ "bar", 40, 74, 9, 30, 0 },
	},
	-- ABILITY: Field Medic, a cross in a ring.
	FieldMedic = {
		{ "ring", 50, 50, 86, 9 },
		{ "bar", 50, 50, 18, 50, 0 },
		{ "bar", 50, 50, 50, 18, 0 },
	},
	-- ABILITY: Cryo Blast, a six-armed star.
	CryoBlast = {
		{ "bar", 50, 50, 9, 84, 0 },
		{ "bar", 50, 50, 9, 84, 60 },
		{ "bar", 50, 50, 9, 84, -60 },
		{ "bar", 50, 50, 22, 22, 45 },
	},
	-- ABILITY: Airstrike, a jet seen from above.
	Airstrike = {
		{ "pill", 50, 20, 12, 18, 0 },
		{ "bar", 50, 52, 12, 64, 0 },
		{ "bar", 33, 52, 40, 13, -28 },
		{ "bar", 67, 52, 40, 13, 28 },
		{ "bar", 42, 82, 20, 9, -25 },
		{ "bar", 58, 82, 20, 9, 25 },
	},
	-- ABILITY: Become Walrus, a face with tusks and whiskers.
	Walrus = {
		{ "dome", 50, 32, 58, 40, 0.75 },
		{ "dot", 36, 52, 30 },
		{ "dot", 64, 52, 30 },
		{ "bar", 39, 80, 8, 32, 6 },
		{ "bar", 61, 80, 8, 32, -6 },
		{ "bar", 22, 50, 18, 6, -10 },
		{ "bar", 78, 50, 18, 6, 10 },
	},
}

--[[ Which glyph each pad verb shows. Ping is a tablet's own button, and what a
     phone's context button becomes when there is nothing to use
     (TouchController's CONTEXT_FALLBACK). CROUCH shows Slide while a press on it
     would be one (TouchController). The ability buttons are not here: they show the
     ability in their slot, see forAbility. ]]
local ACTION_GLYPH: { [string]: string } = {
	Fire = "Shoot",
	Aim = "Aim",
	Reload = "Reload",
	Shove = "Shove",
	Melee = "Melee",
	Jump = "Jump",
	Crouch = "Crouch",
	Interact = "Use",
	Ping = "Ping",
	Special = "Breath",
	Heal = "Heal",
}

--[[ What FIRE does with each slot up (docs/CONTROLS.md, "The trigger spends
     what is in your hand"), so the button says it before it is pressed. A gun
     slot, and anything not listed, shoots.

     Pills get their own capsule rather than the medkit's cross: they are a
     different item on a different tile, and the cross means the kit. The
     defibrillator rides the health slot as well and the trigger cannot use
     it, so TouchController greys the cross for it rather than this table
     choosing a picture per item. ]]
local FIRE_GLYPH: { [string]: string } = {
	[SLOT.Melee] = "Melee",
	[SLOT.Throwable] = "Throw",
	[SLOT.Health] = "Heal",
	[SLOT.Pills] = "Pills",
}

--[[ What FIRE and AIM become while you are dead and watching a teammate:
     SpectateController cycles the camera forward on FIRE and back on AIM, and
     the spectate card's touch hint names these arrows. AIM sits left of FIRE
     on the pad, so back points left and next points right. ]]
local WATCHING_GLYPH: { [string]: string } = {
	Fire = "Next",
	Aim = "Back",
}

local ABILITY_GLYPH: { [string]: string } = {
	[ABILITY.Shield] = "Shield",
	[ABILITY.Turret] = "Turret",
	[ABILITY.FieldMedic] = "FieldMedic",
	[ABILITY.CryoBlast] = "CryoBlast",
	[ABILITY.Airstrike] = "Airstrike",
	[ABILITY.BecomeWalrus] = "Walrus",
}

local PadGlyph = {}

local Glyph = {}
Glyph.__index = Glyph

-- ── building ────────────────────────────────────────────────────────────────

--[[ Places a centred child at (x, y), w by h units, inside the glyph's box —
     or inside a clipping Frame that covers `box` = { left, top, width, height }
     of it, in which case the numbers are converted to that Frame's own scale. ]]
local function place(frame: GuiObject, x: number, y: number, w: number, h: number, box: { number }?)
	local left, top, width, height = 0, 0, 100, 100
	if box then
		left, top, width, height = box[1], box[2], box[3], box[4]
	end
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale((x - left) / width, (y - top) / height)
	frame.Size = UDim2.fromScale(w / width, h / height)
end

local function solid(parent: Instance, x: number, y: number, w: number, h: number, box: { number }?): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Part"
	frame.BorderSizePixel = 0
	place(frame, x, y, w, h, box)
	frame.Parent = parent
	return frame
end

--[[ How far a bar's corners are taken off, in units. About a real pixel on a phone:
     too little to see as a shape, and enough that nothing on the pad has a hard edge. ]]
local BAR_CORNER = 3

-- `share` of the shorter side; a half, which is all the way round, for a pill and the circles.
local function round(frame: Frame, share: number?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(share or 0.5, 0)
	corner.Parent = frame
end

--[[ How far a clipping Frame reaches past the sides it is NOT cutting, in
     units. Only the cut side should cut. A clip laid exactly on a shape's
     outer edge leaves no room for rounding: wherever the clip lands a
     fraction of a pixel inside the stroke's own edge, it shaves the ring
     flat at its widest point, and on a 30-pixel button that flat shows.
     Four units is over a real pixel on the smallest phone, and the clip
     holds nothing else, so the slack can never uncover anything. ]]
local CLIP_SLACK = 4

local function clip(parent: Instance, box: { number }): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Clip"
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true
	frame.Position = UDim2.fromScale(box[1] / 100, box[2] / 100)
	frame.Size = UDim2.fromScale(box[3] / 100, box[4] / 100)
	frame.Parent = parent
	return frame
end

--[[ A circle outline whose OUTER diameter is d: the Frame is d - 2t across and
     the stroke is drawn t thick outside it. Thickness is in the pad's own
     reference pixels, which the scale layer's UIScale carries to the screen. ]]
local function ring(
	parent: Instance,
	x: number,
	y: number,
	d: number,
	t: number,
	boxPx: number,
	box: { number }?
): UIStroke
	local frame = solid(parent, x, y, d - 2 * t, d - 2 * t, box)
	frame.BackgroundTransparency = 1
	round(frame)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = t * boxPx / 100
	stroke.Parent = frame
	return stroke
end

--[[ The part of a ring's outer box left standing when `side` is cut away,
     with CLIP_SLACK added on the three sides that are kept. ]]
local function arcBox(x: number, y: number, d: number, side: string, keep: number): { number }
	local left, top, s = x - d / 2, y - d / 2, CLIP_SLACK
	if side == "L" then
		return { left + d * (1 - keep), top - s, d * keep + s, d + 2 * s }
	elseif side == "T" then
		return { left - s, top + d * (1 - keep), d + 2 * s, d * keep + s }
	elseif side == "B" then
		return { left - s, top - s, d + 2 * s, d * keep + s }
	end
	return { left - s, top - s, d * keep + s, d + 2 * s }
end

--[[
	A glyph, built hidden inside `parent` (a square Frame: the button's icon
	box), `boxPx` reference pixels across. Nil for a name with no drawing,
	which the caller answers by showing its word instead.

	An id in UITheme.PadIcon.Images replaces the drawing with that picture
	(see IMAGES).
]]
function PadGlyph.build(parent: GuiObject, name: string, boxPx: number)
	local parts = GLYPHS[name]
	local imageId = IMAGES[name]
	local hasImage = typeof(imageId) == "string" and imageId ~= ""
	if not parts and not hasImage then
		return nil
	end

	local root = Instance.new("Frame")
	root.Name = "Glyph" .. name
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false

	local fills: { Frame } = {}
	local strokes: { UIStroke } = {}
	local weights: { number } = {} -- each stroke's thickness, in units
	local images: { ImageLabel } = {}

	if hasImage then
		ImageCheck.verify(imageId, string.format("the %s pad icon", name))
		local image = Instance.new("ImageLabel")
		image.Name = "Picture"
		image.BackgroundTransparency = 1
		image.BorderSizePixel = 0
		image.Size = UDim2.fromScale(1, 1)
		image.ScaleType = Enum.ScaleType.Fit
		image.Image = imageId
		image.Parent = root
		table.insert(images, image)
	else
		for _, part in parts do
			local kind, x, y = part[1], part[2], part[3]
			if kind == "bar" or kind == "pill" then
				local frame = solid(root, x, y, part[4], part[5])
				frame.Rotation = part[6]
				local taken = if kind == "bar" then BAR_CORNER / math.min(part[4], part[5]) else 0.5
				round(frame, math.min(taken, 0.5))
				table.insert(fills, frame)
			elseif kind == "dot" then
				local frame = solid(root, x, y, part[4], part[4])
				round(frame)
				table.insert(fills, frame)
			elseif kind == "ring" then
				table.insert(strokes, ring(root, x, y, part[4], part[5], boxPx))
				table.insert(weights, part[5])
			elseif kind == "arc" then
				local box = arcBox(x, y, part[4], part[6], part[7])
				table.insert(strokes, ring(clip(root, box), x, y, part[4], part[5], boxPx, box))
				table.insert(weights, part[5])
			elseif kind == "dome" then
				local w, h = part[4], part[5]
				-- Its top `keep`, with CLIP_SLACK on every side but the cut.
				local s = CLIP_SLACK
				local box = { x - w / 2 - s, y - h / 2 - s, w + 2 * s, h * part[6] + s }
				local frame = solid(clip(root, box), x, y, w, h, box)
				round(frame)
				table.insert(fills, frame)
			end
		end
	end

	root.Parent = parent
	return setmetatable({
		frame = root,
		fills = fills,
		strokes = strokes,
		weights = weights,
		images = images,
		color = nil :: Color3?,
		clear = 0,
	}, Glyph)
end

function Glyph:setColor(color: Color3)
	if self.color == color then
		return
	end
	self.color = color
	for _, frame in self.fills do
		frame.BackgroundColor3 = color
	end
	for _, stroke in self.strokes do
		stroke.Color = color
	end
	for _, image in self.images do
		image.ImageColor3 = color
	end
end

--[[ How see-through the whole picture is, 0 for solid. For one that comes and
     goes with the thing it is on, a ping's mark; a button's never does. ]]
function Glyph:setFade(clear: number)
	if self.clear == clear then
		return
	end
	self.clear = clear
	for _, frame in self.fills do
		frame.BackgroundTransparency = clear
	end
	for _, stroke in self.strokes do
		stroke.Transparency = clear
	end
	for _, image in self.images do
		image.ImageTransparency = clear
	end
end

--[[ For a box that is another size now. A ring's stroke is the one thing in pixels;
     the rest is in shares of the box and follows by itself. ]]
function Glyph:setBox(boxPx: number)
	for index, stroke in self.strokes do
		stroke.Thickness = self.weights[index] * boxPx / 100
	end
end

function Glyph:setVisible(visible: boolean)
	self.frame.Visible = visible
end

function Glyph:destroy()
	self.frame:Destroy()
end

-- ── which one ───────────────────────────────────────────────────────────────

function PadGlyph.has(name: string?): boolean
	return name ~= nil and (GLYPHS[name] ~= nil or (IMAGES[name] or "") ~= "")
end

function PadGlyph.forAction(action: string): string?
	return ACTION_GLYPH[action]
end

--[[ The picture a pad verb shows while its player is dead and watching a
     teammate, or nil for a verb that does not change then. ]]
function PadGlyph.forWatching(action: string): string?
	return WATCHING_GLYPH[action]
end

function PadGlyph.forFireSlot(slot: string?): string
	return (slot and FIRE_GLYPH[slot]) or "Shoot"
end

function PadGlyph.forAbility(abilityId: string?): string?
	return if abilityId then ABILITY_GLYPH[abilityId] else nil
end

return PadGlyph
