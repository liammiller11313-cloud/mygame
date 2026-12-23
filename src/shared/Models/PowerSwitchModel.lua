--!nonstrict
--[[
	PowerSwitchModel — the radio mast's main breaker: what POWER ON is held at.

	A knife-switch cabinet of the light tower's family: a safety amber steel box
	under a rain hood, bolted to a concrete foot, with a big red lever in a slotted
	quadrant, a lit MAIN BREAKER sign on the door over a screen that says POWER OFF,
	hinges down one side of it and a padlocked hasp on the other, a band of hazard
	stripes along the bottom, the conduit up one flank and a red pilot lamp in a
	cage on the roof. The sign, the screen and the lamp are what find it at night.
	throw() is POWER ON: the lever up at ON, the screen saying so, the lamp green.

	Two things build it: Campaign's Finale, on a map whose Finale Beacon has no
	Power Switch of its own, and studio-scripts/BuildPowerSwitch.lua, which can put
	it in place of the plain one a map does have. One shape for both.

	── WHAT OTHER CODE RELIES ON ──────────────────────────────────────────────
	  Box      the PrimaryPart: the plain 2 x 3 x 1 box the switch has always been,
	           standing on the floor. It is all a body ever bumps into, and all a ray
	           or a bullet meets until the finale unlocks. From then on every part
	           answers a ray, as every part of any power target does (Finale.unlock).
	           It cannot be seen: the cabinet is drawn a little inside it, with the
	           foot and the hood out to its edges.
	  pivot    the middle of the Box, 1.5 over the floor (or the height build is
	           given): the POWER ON hold's reach is measured from it.
	  roof     3 studs up over the Box's middle, flat enough to stand a pole on
	           (Finale stands its signal pole there).
	And throw() finds the lever's own parts, their Hub, the Screen and the Pilot
	Lamp by name. Nothing else is named for code.

	The front is -Z. At most 60 parts, no light, all of it inside the 2 x 2 studs and
	5 up that Finale's placeSwitch keeps clear, and all of it anchored. Nothing runs
	at require time. build() returns a fresh, unparented Model.
]]

local PowerSwitchModel = {}

PowerSwitchModel.Name = "Power Switch"
-- The Box, and where a switch's pivot is when nobody asks for another height.
PowerSwitchModel.Size = Vector3.new(2, 3, 1)
PowerSwitchModel.PivotHeight = 1.5

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

--[[ Position, then rotation in DEGREES, applied as CFrame.Angles does. ]]
local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	local frame = CFrame.new(x, y, z)
	if rx or ry or rz then
		frame *= CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
	end
	return frame
end

-- The light tower's own colours (LightTowerModel), so the two are plainly one crew's work.
local PAINT = rgb(226, 148, 44)
local PAINT_DIM = rgb(132, 84, 24)
local FRAME = rgb(50, 51, 54)
local STEEL = rgb(118, 120, 124)
local ALUMINIUM = rgb(176, 179, 184)
local DARK = rgb(34, 34, 36)
local BLACK = rgb(22, 22, 24)
local CHROME = rgb(198, 200, 204)
local HAZARD = rgb(236, 190, 36)
local RED = rgb(168, 30, 26)
local WHITE = rgb(228, 228, 228)
-- And what a switch has that the tower has not.
local CONCRETE = rgb(138, 136, 130)
local BRASS = rgb(186, 146, 70)
local RUST = rgb(112, 62, 36)
local EARTH = rgb(62, 112, 60)
local PILOT = rgb(255, 36, 26)
-- The junction box's screens (TowerPuzzleProps), for the same kind of screen.
local SCREEN_BACK = rgb(10, 14, 12)
local OFF_RED = rgb(255, 72, 60)
local ON_GREEN = rgb(90, 255, 120)
-- The sign on the door, lit from behind.
local SIGN_LIT = rgb(250, 232, 190)

local M = Enum.Material

--[[ One row per part: name, size, where, colour, material, flags.
       cyl / ball   the part's shape (a Cylinder lies along its own X axis)
       shadow       it casts one; only the big pieces do
       print=<key>  carries that print from PRINT, on its front
       back         that print is on its back instead
       lit          and it lights itself, so it is read in the dark ]]
local PARTS: { { any } } = {
	-- The foot: a slab, and the steel channel the cabinet is bolted down through.
	{ "Foot", V(2, 0.24, 1.24), at(0, 0.12, 0), CONCRETE, M.Concrete, "shadow" },
	{ "Channel", V(1.8, 0.14, 1), at(0, 0.3, 0.02), FRAME, M.Metal },
	{ "Anchor", V(0.1, 0.1, 0.1), at(0.8, 0.27, -0.54, 0, 0, 90), CHROME, M.Metal, "cyl" },
	{ "Anchor", V(0.1, 0.1, 0.1), at(-0.8, 0.27, -0.54, 0, 0, 90), CHROME, M.Metal, "cyl" },

	-- The cabinet and its door.
	{ "Cabinet", V(1.72, 2.5, 0.88), at(0, 1.61, 0.02), PAINT, M.Metal, "shadow print=wear back" },
	{ "Hazard", V(1.6, 0.26, 0.04), at(0, 0.56, -0.43), HAZARD, M.SmoothPlastic, "print=stripes" },
	{ "Door Seal", V(1.5, 1.94, 0.04), at(0, 1.74, -0.42), BLACK, M.Rubber },
	{ "Door", V(1.4, 1.84, 0.06), at(0, 1.74, -0.455), PAINT, M.Metal },
	{ "Hinge", V(0.3, 0.1, 0.1), at(0.76, 1.05, -0.45, 0, 0, 90), FRAME, M.Metal, "cyl" },
	{ "Hinge", V(0.3, 0.1, 0.1), at(0.76, 1.74, -0.45, 0, 0, 90), FRAME, M.Metal, "cyl" },
	{ "Hinge", V(0.3, 0.1, 0.1), at(0.76, 2.43, -0.45, 0, 0, 90), FRAME, M.Metal, "cyl" },

	-- What it says.
	{ "Main Breaker", V(1.1, 0.22, 0.03), at(0, 2.5, -0.5), WHITE, M.SmoothPlastic, "print=breaker lit" },
	{ "Screen", V(1.1, 0.24, 0.03), at(0, 2.21, -0.5), BLACK, M.SmoothPlastic, "print=screen lit" },

	-- The lever, out through the slot and down: OFF.
	{ "Quadrant", V(0.9, 1.1, 0.04), at(0, 1.48, -0.5), DARK, M.Metal, "print=quadrant" },
	{ "Bolt", V(0.05, 0.07, 0.07), at(0.38, 1.96, -0.51, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Bolt", V(0.05, 0.07, 0.07), at(-0.38, 1.96, -0.51, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Bolt", V(0.05, 0.07, 0.07), at(0.38, 1, -0.51, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Bolt", V(0.05, 0.07, 0.07), at(-0.38, 1, -0.51, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Hub", V(0.3, 0.26, 0.26), at(0, 1.5, -0.52), STEEL, M.Metal, "cyl" },
	{ "Lever", V(0.1, 0.56, 0.1), at(0, 1.292, -0.707, 42), ALUMINIUM, M.Metal },
	{ "Grip", V(0.6, 0.17, 0.17), at(0, 1.1, -0.88), RED, M.SmoothPlastic, "cyl" },
	{ "Grip Cap", V(0.06, 0.2, 0.2), at(0.32, 1.1, -0.88), BLACK, M.Rubber, "cyl" },
	{ "Grip Cap", V(0.06, 0.2, 0.2), at(-0.32, 1.1, -0.88), BLACK, M.Rubber, "cyl" },

	-- The lock, on the side away from the hinges.
	{ "Staple", V(0.09, 0.14, 0.12), at(-0.8, 1.74, -0.465), STEEL, M.Metal },
	{ "Hasp", V(0.3, 0.1, 0.03), at(-0.7, 1.74, -0.502), STEEL, M.Metal },
	{ "Shackle", V(0.12, 0.16, 0.035), at(-0.79, 1.66, -0.55), CHROME, M.Metal },
	{ "Padlock", V(0.2, 0.2, 0.09), at(-0.79, 1.51, -0.55), BRASS, M.Metal },

	-- The hood: pitched to the front, on a neck that keeps the rain off the seam.
	{ "Neck", V(1.5, 0.16, 0.76), at(0, 2.9, 0.02), FRAME, M.Metal },
	{ "Hood", V(2, 0.1, 1.36), at(0, 2.97, -0.02, -6), FRAME, M.Metal, "shadow" },
	{ "Hood Lip", V(2, 0.13, 0.05), at(0, 2.88, -0.7, -6), FRAME, M.Metal },
	{ "Hood Seam", V(0.06, 0.05, 1.3), at(0.34, 3.035, -0.02, -6), DARK, M.Metal },
	{ "Hood Seam", V(0.06, 0.05, 1.3), at(-0.34, 3.035, -0.02, -6), DARK, M.Metal },

	-- The pilot lamp, seen from every side: at night it is what finds the switch.
	{ "Lamp Base", V(0.1, 0.52, 0.52), at(-0.58, 3.07, 0, 0, 0, 90), DARK, M.Metal, "cyl" },
	{ "Pilot Lamp", V(0.42, 0.42, 0.42), at(-0.58, 3.33, 0), PILOT, M.Neon, "ball" },
	{ "Cage", V(0.04, 0.5, 0.04), at(-0.35, 3.36, 0), DARK, M.Metal },
	{ "Cage", V(0.04, 0.5, 0.04), at(-0.81, 3.36, 0), DARK, M.Metal },
	{ "Cage", V(0.04, 0.5, 0.04), at(-0.58, 3.36, 0.23), DARK, M.Metal },
	{ "Cage", V(0.04, 0.5, 0.04), at(-0.58, 3.36, -0.23), DARK, M.Metal },
	{ "Cage Cap", V(0.05, 0.54, 0.54), at(-0.58, 3.61, 0, 0, 0, 90), DARK, M.Metal, "cyl" },

	-- Power in, up the hinge side: conduit into an elbow box, and a lighter cable by it.
	{ "Conduit", V(2.1, 0.13, 0.13), at(0.925, 1.15, 0.12, 0, 0, 90), STEEL, M.Metal, "cyl" },
	{ "Conduit Box", V(0.14, 0.32, 0.22), at(0.925, 2.28, 0.12), STEEL, M.Metal },
	{ "Conduit Strap", V(0.15, 0.07, 0.26), at(0.924, 0.75, 0.12), FRAME, M.Metal },
	{ "Conduit Strap", V(0.15, 0.07, 0.26), at(0.924, 1.7, 0.12), FRAME, M.Metal },
	{ "Cable", V(1.1, 0.08, 0.08), at(0.9, 0.7, -0.16, 0, 0, 90), BLACK, M.Rubber, "cyl" },
	{ "Gland", V(0.13, 0.14, 0.14), at(0.91, 1.28, -0.16, 0, 0, 90), DARK, M.Metal, "cyl" },

	-- The other flank: louvres, and the earth down to the slab.
	{ "Louvre", V(0.05, 0.07, 0.56), at(-0.865, 2.5, 0.05, 0, 0, 25), FRAME, M.Metal },
	{ "Louvre", V(0.05, 0.07, 0.56), at(-0.865, 2.34, 0.05, 0, 0, 25), FRAME, M.Metal },
	{ "Louvre", V(0.05, 0.07, 0.56), at(-0.865, 2.18, 0.05, 0, 0, 25), FRAME, M.Metal },
	{ "Earth Lug", V(0.05, 0.12, 0.12), at(-0.875, 0.7, 0.2), BRASS, M.Metal, "cyl" },
	{ "Earth", V(0.5, 0.06, 0.06), at(-0.91, 0.46, 0.2, 0, 0, 90), EARTH, M.SmoothPlastic, "cyl" },

	-- What weather and boots have done: rust run down from the louvres, paint off an edge.
	{ "Rust", V(0.04, 0.46, 0.07), at(-0.86, 1.92, 0.22), RUST, M.CorrodedMetal },
	{ "Chip", V(0.05, 0.2, 0.05), at(-0.851, 1, -0.411, 0, 0, 4), STEEL, M.Metal },

	-- The back: the two steel channels it is hung on, a vent, and the sign for whoever comes round it.
	{ "Back Rail", V(0.18, 2.42, 0.07), at(0.63, 1.58, 0.49), FRAME, M.Metal },
	{ "Back Rail", V(0.18, 2.42, 0.07), at(-0.63, 1.58, 0.49), FRAME, M.Metal },
	{ "Vent", V(0.92, 0.46, 0.03), at(0, 2.42, 0.47), DARK, M.Metal },
	{ "Louvre", V(0.82, 0.07, 0.05), at(0, 2.52, 0.485, 25), FRAME, M.Metal },
	{ "Louvre", V(0.82, 0.07, 0.05), at(0, 2.32, 0.485, 25), FRAME, M.Metal },
	{ "Danger Plate", V(0.92, 0.56, 0.03), at(0, 1.7, 0.47), WHITE, M.SmoothPlastic, "print=danger back" },
	{ "Data Plate", V(0.56, 0.26, 0.03), at(0, 1.18, 0.47), ALUMINIUM, M.Metal, "print=data back" },
}
--[[ The lever's swing: from as far under its hub as it hangs at OFF to as far over it, at
     ON. And what goes with it, by name. ]]
local SWING = CFrame.Angles(math.rad(96), 0, 0)
local THROWN = { Lever = true, Grip = true, ["Grip Cap"] = true }

-- ── what is printed ─────────────────────────────────────────────────────────

-- One line of lettering, in shares of the plate: its middle and its size.
local function line(
	gui: SurfaceGui,
	text: string,
	color: Color3,
	x: number,
	y: number,
	wide: number,
	high: number,
	font: Enum.Font?
)
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(x, y)
	label.Size = UDim2.fromScale(wide, high)
	label.BackgroundTransparency = 1
	label.Font = font or Enum.Font.Oswald
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.Parent = gui
end

-- A flat block of one colour, by its top left corner and its size, in shares of the plate.
local function block(gui: Instance, x: number, y: number, wide: number, high: number, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Position = UDim2.fromScale(x, y)
	frame.Size = UDim2.fromScale(wide, high)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = gui
	return frame
end

-- The same in rust, fading out downward, or upward when it `rises` (dirt splashed up a foot).
local function stain(gui: SurfaceGui, x: number, y: number, wide: number, high: number, rises: boolean?)
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = if rises then NumberSequence.new(1, 0.4) else NumberSequence.new(0.3, 1)
	fade.Parent = block(gui, x, y, wide, high, RUST)
end

-- The screw at each end of a plate: too small to be worth a part of its own.
local function screws(gui: SurfaceGui)
	for _, x in { 0.05, 0.95 } do
		local screw = Instance.new("Frame")
		screw.AnchorPoint = Vector2.new(0.5, 0.5)
		screw.Position = UDim2.fromScale(x, 0.5)
		screw.Size = UDim2.fromOffset(12, 12)
		screw.BackgroundColor3 = STEEL
		screw.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = screw
		screw.Parent = gui
	end
end

local PRINT: { [string]: (SurfaceGui) -> () } = {
	breaker = function(gui)
		block(gui, 0, 0, 1, 1, SIGN_LIT)
		screws(gui)
		line(gui, "MAIN BREAKER", BLACK, 0.5, 0.5, 0.8, 0.94)
	end,
	-- How the switch stands, in words the lever is never in front of. throw() changes it.
	screen = function(gui)
		block(gui, 0, 0, 1, 1, SCREEN_BACK)
		line(gui, "POWER OFF", OFF_RED, 0.5, 0.5, 0.88, 0.8, Enum.Font.Arcade)
	end,
	danger = function(gui)
		block(gui, 0, 0, 1, 0.46, RED)
		line(gui, "DANGER", WHITE, 0.5, 0.23, 0.8, 0.4)
		line(gui, "HIGH VOLTAGE", BLACK, 0.5, 0.73, 0.86, 0.4)
	end,
	data = function(gui)
		line(gui, "480 V  3 PHASE", BLACK, 0.5, 0.32, 0.86, 0.4)
		line(gui, "400 A  60 HZ", BLACK, 0.5, 0.7, 0.86, 0.4)
	end,
	-- The cabinet's bare back: the seam of its cover, rust run down from the vent, dirt up from the foot.
	wear = function(gui)
		block(gui, 0, 0.66, 1, 0.012, PAINT_DIM)
		stain(gui, 0.3, 0.27, 0.05, 0.34)
		stain(gui, 0.62, 0.27, 0.035, 0.24)
		stain(gui, 0.47, 0.67, 0.04, 0.2)
		stain(gui, 0, 0.84, 1, 0.16, true)
	end,
	--[[ The slot the lever comes out of, and what each end of it does, on both sides
	     of it: the lever stands well out of the plate, so from one side of the switch
	     it hides the words on the other. ]]
	quadrant = function(gui)
		local slot = Instance.new("Frame")
		slot.AnchorPoint = Vector2.new(0.5, 0.5)
		slot.Position = UDim2.fromScale(0.5, 0.48)
		slot.Size = UDim2.fromScale(0.19, 0.84)
		slot.BackgroundColor3 = Color3.new(0, 0, 0)
		slot.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = slot
		local edge = Instance.new("UIStroke")
		edge.Color = STEEL
		edge.Thickness = 4
		edge.Parent = slot
		slot.Parent = gui
		for _, x in { 0.2, 0.8 } do
			line(gui, "ON", WHITE, x, 0.32, 0.3, 0.18)
			line(gui, "OFF", WHITE, x, 0.67, 0.32, 0.18)
		end
	end,
	--[[ Hazard stripes, as one gradient turned on its side with hard edges to its
	     bands: nine of them, which is as many as a gradient's twenty keys allow. ]]
	stripes = function(gui)
		local band = Instance.new("Frame")
		band.Size = UDim2.fromScale(1, 1)
		band.BackgroundColor3 = Color3.new(1, 1, 1)
		band.BorderSizePixel = 0
		local keys = {}
		local bands = 9
		for index = 1, bands do
			local color = if index % 2 == 1 then BLACK else HAZARD
			local from = (index - 1) / bands
			table.insert(keys, ColorSequenceKeypoint.new(if index == 1 then 0 else from + 0.001, color))
			table.insert(
				keys,
				ColorSequenceKeypoint.new(if index == bands then 1 else from + 1 / bands, color)
			)
		end
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(keys)
		gradient.Rotation = 45
		gradient.Parent = band
		band.Parent = gui
	end,
}

-- Ink on a plate takes the light of the scene like everything round it; `lit` print makes its own.
local function print_(part: BasePart, key: string, face: Enum.NormalId, lit: boolean)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Print"
	gui.Face = face
	gui.LightInfluence = if lit then 0 else 1
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 200
	PRINT[key](gui)
	gui.Parent = part
end

-- ── build ───────────────────────────────────────────────────────────────────

local function newPart(
	name: string,
	size: Vector3,
	frame: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function dress(model: Model, floor: CFrame)
	for _, row in PARTS do
		local flags: string = row[6] or ""
		local part = newPart(row[1], row[2], floor * row[3], row[4], row[5])
		if string.find(flags, "cyl", 1, true) then
			part.Shape = Enum.PartType.Cylinder
		elseif string.find(flags, "ball", 1, true) then
			part.Shape = Enum.PartType.Ball
		end
		part.CastShadow = string.find(flags, "shadow", 1, true) ~= nil
		local key = string.match(flags, "print=(%w+)")
		if key then
			local behind = string.find(flags, "back", 1, true) ~= nil
			local lit = string.find(flags, " lit", 1, true) ~= nil
			print_(part, key, if behind then Enum.NormalId.Back else Enum.NormalId.Front, lit)
		end
		part.Parent = model
	end
end

--[[ A switch standing on `floor` (its position is the point on the ground, and it
     looks the way the front should face), pivoted `pivotHeight` over it.

     The Box is made first and the look after it, behind a guard: the round is won at
     this thing, so a fault in a plate or a stripe may cost the switch its looks and
     never the switch. ]]
function PowerSwitchModel.build(floor: CFrame?, pivotHeight: number?): Model
	local ground = floor or CFrame.identity
	local model = Instance.new("Model")
	model.Name = PowerSwitchModel.Name

	local size = PowerSwitchModel.Size
	local box = newPart("Box", size, ground * CFrame.new(0, size.Y / 2, 0), FRAME, M.Metal)
	box.CanCollide = true
	box.CanQuery = true
	box.PivotOffset = CFrame.new(0, (pivotHeight or PowerSwitchModel.PivotHeight) - size.Y / 2, 0)
	box.Parent = model
	model.PrimaryPart = box

	local dressed, why = pcall(dress, model, ground)
	if dressed then
		box.Transparency = 1
	else
		warn("[PowerSwitchModel] the switch is a plain box this time: " .. tostring(why))
	end
	return model
end

--[[ POWER ON: the lever swung up to ON, the screen saying so and the lamp green. Every
     change is made by `set` (instance, property, value), the round's journal, so that
     the round takes it back. A switch without these parts, which is an owner's own, one
     that lost its look or no switch at all, is left as it is. ]]
function PowerSwitchModel.throw(switch: Instance, set: (Instance, string, any) -> any)
	local hub, lamp = switch:FindFirstChild("Hub"), switch:FindFirstChild("Pilot Lamp")
	local screen = switch:FindFirstChild("Screen")
	local words = screen and screen:FindFirstChildWhichIsA("TextLabel", true)
	if not (hub and hub:IsA("BasePart") and lamp and lamp:IsA("BasePart") and words) then
		return
	end
	for _, part in switch:GetChildren() do
		if THROWN[part.Name] and part:IsA("BasePart") then
			set(part, "CFrame", hub.CFrame * SWING * hub.CFrame:ToObjectSpace(part.CFrame))
		end
	end
	set(lamp, "Color", ON_GREEN)
	set(words, "Text", "POWER ON")
	set(words, "TextColor3", ON_GREEN)
end

return PowerSwitchModel
