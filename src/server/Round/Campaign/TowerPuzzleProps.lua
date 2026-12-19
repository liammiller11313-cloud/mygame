--!nonstrict
--[[
	TowerPuzzleProps — what a light tower's puzzle puts in the world: the
	junction box beside the tower's Panel and its looks, the fuse's case, the
	fuse on the floor and at a carrier's hip, the note and the tag, and the
	amber marker (CampaignConfig.TowerPuzzles, names from CampaignConfig.
	Models). Every prop goes into the trove it is handed. None of them tags
	anything a player presses: Campaign/TowerPuzzles tags and untags those.

	── EVERY PROP ──────────────────────────────────────────────────────────────
	Anchored (but the fuse at a carrier's hip), CanCollide and CanTouch off, no
	shadow, and CanQuery off but for the one part a player aims at: the
	junction box's front plate, the fuse's hit box and the note's or the tag's
	hit part, each the prop's PrimaryPart or plate, so the server's reach is
	measured from it (GetPivot). Each Model is tagged FL_CampaignProp, so
	destruction and paint leave it alone, and goes in Workspace.FL_Campaign.
	Props, outside the map, which every Campaign ray and floor test sees past;
	the carried fuse goes inside its carrier's character instead.

	── THE JUNCTION BOX ────────────────────────────────────────────────────────
	JunctionSize, grey, at plan.junction (its front, -Z, looking out). On its
	front a 1.8 x 1.6 plate, the only part of it a player can aim at, with a
	screen across its top that says what is wrong (Copy.Box*), and below the
	screen the kind's face: a fuse socket, a 3 x 4 keypad, a row of switch
	handles each named underneath, or an open wiring hatch. A lamp on its roof
	is red until the puzzle is done, then green. "Ground" boxes stand on a
	post; "Plate" ones hang where they are, which is only ever a last resort.
	The box carries no light of its own beyond its lamp's: Blackout only
	touches the map's own lights, so it stays readable.

	── THE NOTE AND THE TAG ────────────────────────────────────────────────────
	A clipboard on a post (the note) or a manila tag on a stake (the tag),
	tilted back 15 degrees and facing the ring along the CFrame it is handed.
	What is drawn on the paper is the short print, scaled to fit (TextScaled,
	no bigger than the spec's textSize), on the paper's Front face; the whole
	page rides FL_ClueText on the Model, with FL_CluePrompt and FL_ClueFont,
	for VaultController's reader. PuzzleService.paint's "make one" branch,
	copied rather than called, so the 3,688-line service is never touched.

	A plain module its owner requires, not a registered service. Nothing runs
	at require time.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local GeneratorConfig = require(Shared.Config.GeneratorConfig)

local ModelKit = require(script.Parent.ModelKit)
local Types = require(script.Parent.Types)

type Tower = Types.Tower
type PuzzlePlan = Types.PuzzlePlan

local PUZZLES = CampaignConfig.TowerPuzzles
local MODELS = CampaignConfig.Models
local COPY = CampaignConfig.Copy
local PZ = Attributes.Puzzle

local MATERIAL = Enum.Material

-- What setBox writes on the screen for each look.
local LOOKS = table.freeze({
	NoFuse = COPY.BoxNoFuse,
	Locked = COPY.BoxLocked,
	SwitchFault = COPY.BoxSwitches,
	WiringFault = COPY.BoxWiring,
	Ready = COPY.BoxReady,
})

-- The box: its front plate (the screen and the kind's face), the screen's share of the plate's top, the lamp.
local PLATE_SIZE = Vector3.new(1.8, 1.6, 0.1)
local PLATE_Y = 0.35
local SCREEN_TOP = 0.04
local SCREEN_SHARE = 0.34
local LAMP_SIZE = 0.42
local LAMP_RANGE = 6
local POST_WIDTH = 0.3
-- The kind's face sits this far proud of the plate's front.
local FACE_PROUD = 0.04
-- The screen's resolution, and how far away it is drawn.
local SCREEN_PIXELS = 100
local SCREEN_DISTANCE = 60
-- flash(): this many instant sets, this far apart, ending on the box's own look.
local FLASH_STEPS = 4
local FLASH_STEP = 0.14

-- The fuse: its hit box, its cartridge (length with the caps, and across), and the case it lies in.
local FUSE_HIT = Vector3.new(1.6, 1.0, 1.6)
local FUSE_LENGTH = 1.2
local FUSE_WIDTH = 0.45
local FUSE_CAP = 0.12
local FUSE_WINDOW = 0.5
local CASE_SIZE = Vector3.new(1.7, 0.55, 1.7)
local CASE_WALL = 0.08
local CASE_FLOOR = 0.06
local CASE_LID_OPEN = 100
-- The fuse at the hip: its light, and how far out from the torso's side and down from its middle it hangs.
local HIP_RANGE = 6
local HIP_OUT = 0.22
local HIP_TILT = 12

-- The note and the tag: the hit part a player aims at, the tilt, and where each paper hangs on its post.
local PAPER_HIT = Vector3.new(1.6, 2, 1.6)
local PAPER_TILT = 15
local NOTE_HEIGHT = 3
local TAG_HEIGHT = 2.4
local PAPER_LIGHT = 0.8

-- The marker: band width and lift, as the tower ring's.
local BAND_WIDTH = 0.5
local BAND_HEIGHT = 0.12
local BAND_LIFT = 0.15
local BEAM_FOOT = 0.2
local BEAM_WIDTH = 0.5

local BOX_GREY = Color3.fromRGB(96, 100, 104)
local BOX_DARK = Color3.fromRGB(30, 32, 34)
local SCREEN_BACK = Color3.fromRGB(10, 14, 12)
local FAULT_RED = Color3.fromRGB(255, 72, 60)
local READY_GREEN = Color3.fromRGB(90, 255, 120)
local LAMP_RED = Color3.fromRGB(220, 40, 30)
local LAMP_GREEN = Color3.fromRGB(70, 255, 110)
local FLASH_WHITE = Color3.fromRGB(255, 236, 220)
local METAL = Color3.fromRGB(176, 179, 184)
local KEY_GREY = Color3.fromRGB(200, 200, 196)
local HANDLE_GREY = Color3.fromRGB(120, 116, 108)
local OLIVE = Color3.fromRGB(92, 104, 58)
local STENCIL = Color3.fromRGB(236, 206, 90)
local FUSE_BODY = Color3.fromRGB(58, 52, 44)
local AMBER = Color3.fromRGB(255, 170, 60)
local PAPER_WHITE = Color3.fromRGB(236, 230, 214)
local MANILA = Color3.fromRGB(214, 186, 122)
local INK = Color3.fromRGB(28, 26, 24)
local WOOD = Color3.fromRGB(110, 82, 54)
local CLIPBOARD = Color3.fromRGB(126, 92, 58)
local WIRE_COLOURS =
	{ Color3.fromRGB(214, 58, 46), Color3.fromRGB(66, 138, 226), Color3.fromRGB(226, 202, 62) }

local TowerPuzzleProps = {}

-- ── making things ───────────────────────────────────────────────────────────

-- A prop part: anchored, nothing collides with it, rays pass through it, no shadow.
local function piece(name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- A cylinder part whose axis is the frame's own X (a Roblox cylinder's).
local function rod(
	name: string,
	length: number,
	width: number,
	frame: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = piece(name, Vector3.new(length, width, width), frame, color, material)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- The Props folder in Workspace.FL_Campaign, made on demand.
local function propsFolder(): Instance
	local world = ModelKit.worldFolder()
	return world:FindFirstChild("Props") or world
end

-- Into `parent`, tagged like every Campaign prop, and into the trove.
local function finish(model: Model, parent: Instance, trove: any): Model
	CollectionService:AddTag(model, Attributes.CampaignPropTag)
	model.Parent = parent
	if trove then
		trove:add(model)
	end
	return model
end

-- Font by name, forgivingly (PuzzleService.fontFrom).
local function fontFrom(name: string?): Enum.Font
	if typeof(name) ~= "string" then
		return Enum.Font.Code
	end
	local font = (Enum.Font :: any)[name]
	return if typeof(font) == "EnumItem" then font else Enum.Font.Code
end

-- Face by name, forgivingly (PuzzleService.faceFrom).
local function faceFrom(name: string?): Enum.NormalId
	local face = if typeof(name) == "string" then (Enum.NormalId :: any)[name] else nil
	return if typeof(face) == "EnumItem" then face else Enum.NormalId.Front
end

-- A SurfaceGui on a part's Front face, unlit and never through walls.
local function surface(part: BasePart, pixels: number, distance: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixels
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = distance
	gui.Parent = part
	return gui
end

-- A text label filling `size` of `parent` at `position`, scaled to fit.
local function words(
	parent: Instance,
	text: string,
	position: UDim2,
	size: UDim2,
	color: Color3,
	font: Enum.Font
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Font = font
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.RichText = false
	label.Parent = parent
	return label
end

-- A Wires colour by its name, or nil.
local function wireNamed(name: string?): Color3?
	for _, wire in GeneratorConfig.Wires do
		if wire.name == name then
			return wire.color
		end
	end
	return nil
end

-- ── the junction box ────────────────────────────────────────────────────────

-- The box's lamp, screen and light in one look: `ready` green, else red; `bright` a flash's white-hot lamp.
local function paintBox(box: any, bright: boolean)
	local ready = box.look == "Ready"
	local lamp, light, screen, back = box.lamp, box.light, box.screen, box.back
	if lamp and lamp.Parent then
		lamp.Color = if bright then FLASH_WHITE elseif ready then LAMP_GREEN else LAMP_RED
	end
	if light then
		light.Color = if bright then FLASH_WHITE elseif ready then LAMP_GREEN else LAMP_RED
		light.Brightness = if bright then 2.2 else 1
	end
	if screen then
		screen.Text = LOOKS[box.look] or ""
		screen.TextColor3 = if bright then SCREEN_BACK elseif ready then READY_GREEN else FAULT_RED
	end
	if back then
		back.BackgroundColor3 = if bright then FAULT_RED else SCREEN_BACK
	end
end

-- A fuse cartridge along `frame`'s X: dark body, metal caps, an amber Neon window.
local function cartridge(model: Model, frame: CFrame): Part
	local body =
		rod("Cartridge", FUSE_LENGTH - FUSE_CAP * 2, FUSE_WIDTH * 0.93, frame, FUSE_BODY, MATERIAL.Glass)
	body.Parent = model
	for _, sign in { -1, 1 } do
		local cap = rod(
			"Cap",
			FUSE_CAP,
			FUSE_WIDTH,
			frame * CFrame.new(sign * (FUSE_LENGTH - FUSE_CAP) / 2, 0, 0),
			METAL,
			MATERIAL.Metal
		)
		cap.Parent = model
	end
	local window = rod("Window", FUSE_WINDOW, FUSE_WIDTH * 0.97, frame, AMBER, MATERIAL.Neon)
	window.Parent = model
	return window
end

-- The fuse kind's face: an empty socket with a clip either end.
local function buildSocket(box: any, model: Model, base: CFrame)
	local socket = piece("Socket", Vector3.new(1.3, 0.5, 0.05), base, BOX_DARK, MATERIAL.SmoothPlastic)
	socket.Color = Color3.fromRGB(12, 12, 12)
	socket.Parent = model
	for _, sign in { -1, 1 } do
		local clip = piece(
			"Clip",
			Vector3.new(0.1, 0.55, 0.14),
			base * CFrame.new(sign * 0.58, 0, -0.06),
			METAL,
			MATERIAL.Metal
		)
		clip.Parent = model
	end
	box.socket = base * CFrame.new(0, 0, -(FUSE_WIDTH / 2 + 0.03))
end

-- The code kind's face: a 3 x 4 keypad on its bezel.
local function buildKeypad(model: Model, base: CFrame)
	local bezel =
		piece("Keypad", Vector3.new(0.66, 0.86, 0.04), base, Color3.fromRGB(52, 54, 56), MATERIAL.Metal)
	bezel.Parent = model
	for row = 0, 3 do
		for column = 0, 2 do
			local key = piece(
				"Key",
				Vector3.new(0.16, 0.13, 0.05),
				base * CFrame.new((column - 1) * 0.2, (1.5 - row) * 0.19, -0.04),
				KEY_GREY,
				MATERIAL.SmoothPlastic
			)
			key.Parent = model
		end
	end
end

-- One switch handle leaning out of the box (toward its front, local -Z): up, or thrown down.
local function poseSwitch(switch: any, thrown: boolean)
	local reach = switch.pivot * CFrame.Angles(math.rad(if thrown then -160 else -20), 0, 0)
	switch.stem.CFrame = reach * CFrame.new(0, 0.15, 0)
	switch.cap.CFrame = reach * CFrame.new(0, 0.32, 0)
end

-- The switches kind's face: SwitchCount handles in slots, each named on the strip under it (setSwitches).
local function buildSwitches(box: any, model: Model, base: CFrame)
	local count = math.max(PUZZLES.SwitchCount, 1)
	local span = PLATE_SIZE.X - 0.3
	local strip = piece(
		"Names",
		Vector3.new(span, 0.2, 0.03),
		base * CFrame.new(0, -0.36, 0),
		BOX_DARK,
		MATERIAL.SmoothPlastic
	)
	strip.Parent = model
	local gui = surface(strip, SCREEN_PIXELS, SCREEN_DISTANCE)
	box.switches = {}
	for slot = 1, count do
		--[[ Slot 1 at the box's +X: that is the left of a player facing its
		     front (-Z), where the strip's Front-face gui draws the first name
		     and the board its first tile, so all three read left to right. ]]
		local x = span / 2 - span * (slot - 0.5) / count
		local pivot = base * CFrame.new(x, 0.08, -0.02)
		local slit = piece(
			"Slot",
			Vector3.new(0.09, 0.5, 0.03),
			pivot,
			Color3.fromRGB(8, 8, 8),
			MATERIAL.SmoothPlastic
		)
		slit.Parent = model
		local stem = piece("Handle", Vector3.new(0.07, 0.3, 0.07), pivot, METAL, MATERIAL.Metal)
		stem.Parent = model
		local cap = piece("Grip", Vector3.new(0.2, 0.2, 0.2), pivot, HANDLE_GREY, MATERIAL.SmoothPlastic)
		cap.Shape = Enum.PartType.Ball
		cap.Parent = model
		local label = words(
			gui,
			"",
			UDim2.fromScale((slot - 1) / count, 0),
			UDim2.fromScale(1 / count, 1),
			Color3.fromRGB(236, 234, 228),
			Enum.Font.GothamBold
		)
		local switch = { pivot = pivot, stem = stem, cap = cap, label = label }
		poseSwitch(switch, false)
		table.insert(box.switches, switch)
	end
end

-- The panel kind's face: an open hatch with the loom's ends hanging out of it.
local function buildHatch(model: Model, base: CFrame)
	local opening =
		piece("Hatch", Vector3.new(1.0, 0.62, 0.03), base, Color3.fromRGB(8, 8, 8), MATERIAL.SmoothPlastic)
	opening.Parent = model
	local door = piece(
		"Hatch Door",
		Vector3.new(1.0, 0.06, 0.62),
		base * CFrame.new(0, -0.34, -0.31),
		BOX_GREY,
		MATERIAL.Metal
	)
	door.Parent = model
	for index, color in WIRE_COLOURS do
		local wire = piece(
			"Wire",
			Vector3.new(0.05, 0.42, 0.05),
			base
				* CFrame.new((index - 2) * 0.24, -0.12, -0.12)
				* CFrame.Angles(math.rad(35), 0, math.rad((index - 2) * 18)),
			color,
			MATERIAL.SmoothPlastic
		)
		wire.Parent = model
	end
end

--[[ The junction box at plan.junction (as plan.mount says), with plan.kind's
     face: a fuse socket, a keypad, the switch handles or a wiring hatch.
     Returns its handle, {model: Model, plate: BasePart}, plus what setBox,
     flash, fitFuse and setSwitches need: the plate, the screen across its
     top, is the one part a player can aim at. Starts on its kind's fault
     look; TowerPuzzles sets it again as it pleases. ]]
function TowerPuzzleProps.junction(tower: Tower, plan: PuzzlePlan, trove: any): any
	local frame = plan.junction
	local size = PUZZLES.JunctionSize
	local model = Instance.new("Model")
	model.Name = string.format(MODELS.JunctionName, tower.index)

	local body = piece("Body", size, frame, BOX_GREY, MATERIAL.Metal)
	body.Parent = model
	local face = -size.Z / 2 -- the box's front, toward its LookVector
	local plate = piece(
		"Plate",
		PLATE_SIZE,
		frame * CFrame.new(0, PLATE_Y, face - PLATE_SIZE.Z / 2),
		BOX_DARK,
		MATERIAL.SmoothPlastic
	)
	plate.CanQuery = true
	plate.Parent = model

	local gui = surface(plate, SCREEN_PIXELS, SCREEN_DISTANCE)
	local back = Instance.new("Frame")
	back.Name = "Screen"
	back.BorderSizePixel = 0
	back.BackgroundColor3 = SCREEN_BACK
	back.Position = UDim2.fromScale(0.05, SCREEN_TOP)
	back.Size = UDim2.fromScale(0.9, SCREEN_SHARE)
	back.Parent = gui
	local screen =
		words(back, "", UDim2.fromScale(0.04, 0.08), UDim2.fromScale(0.92, 0.84), FAULT_RED, Enum.Font.Arcade)

	local lamp = piece(
		"Lamp",
		Vector3.one * LAMP_SIZE,
		frame * CFrame.new(size.X / 2 - 0.4, size.Y / 2 + LAMP_SIZE * 0.3, 0),
		LAMP_RED,
		MATERIAL.Neon
	)
	lamp.Shape = Enum.PartType.Ball
	lamp.Parent = model
	local light = Instance.new("PointLight")
	light.Range = LAMP_RANGE
	light.Brightness = 1
	light.Shadows = false
	light.Color = LAMP_RED
	light.Parent = lamp

	if plan.mount == "Ground" then
		local drop = math.max(PUZZLES.JunctionHeight - size.Y / 2, 0)
		local post = piece(
			"Post",
			Vector3.new(POST_WIDTH, drop, POST_WIDTH),
			frame * CFrame.new(0, -(size.Y / 2 + drop / 2), 0),
			BOX_GREY,
			MATERIAL.Metal
		)
		post.Parent = model
	end

	local box = {
		model = model,
		plate = plate,
		kind = plan.kind,
		lamp = lamp,
		light = light,
		screen = screen,
		back = back,
		look = "Ready",
		flashes = 0,
		socket = nil,
		switches = nil,
		fitted = nil,
	}
	-- The kind's face, centred on the plate under the screen (which starts SCREEN_TOP down from its top).
	local below = frame
		* CFrame.new(
			0,
			PLATE_Y - PLATE_SIZE.Y * (SCREEN_SHARE + SCREEN_TOP) / 2,
			face - PLATE_SIZE.Z - FACE_PROUD / 2
		)
	local look = "WiringFault"
	if plan.kind == "Fuse" then
		buildSocket(box, model, below)
		look = "NoFuse"
	elseif plan.kind == "Code" then
		buildKeypad(model, below)
		look = "Locked"
	elseif plan.kind == "Switches" then
		buildSwitches(box, model, below)
		look = "SwitchFault"
	else
		buildHatch(model, below)
	end
	model.PrimaryPart = body
	finish(model, propsFolder(), trove)
	TowerPuzzleProps.setBox(box, look)
	return box
end

-- The box's screen and lamp. `look`: "NoFuse" | "Locked" | "SwitchFault" | "WiringFault" | "Ready".
function TowerPuzzleProps.setBox(box: any, look: string)
	if typeof(box) ~= "table" or LOOKS[look] == nil then
		return
	end
	box.look = look
	box.flashes = (box.flashes or 0) + 1 -- a flash still running stops where it is
	paintBox(box, false)
end

--[[ A wrong answer: the lamp and the screen flash, by instant sets (no
     tween), ending on the box's own look. A flash on a Ready box, or one
     overtaken by setBox or another flash, stops at once. ]]
function TowerPuzzleProps.flash(box: any)
	if typeof(box) ~= "table" or box.look == "Ready" then
		return
	end
	box.flashes = (box.flashes or 0) + 1
	local token = box.flashes
	paintBox(box, true)
	for step = 1, FLASH_STEPS - 1 do
		task.delay(step * FLASH_STEP, function()
			if box.flashes == token and box.lamp and box.lamp.Parent then
				paintBox(box, step % 2 == 0)
			end
		end)
	end
end

-- The fuse seated in the box's socket. Once; nothing on a box with no socket.
function TowerPuzzleProps.fitFuse(box: any)
	if typeof(box) ~= "table" or not box.socket or box.fitted or not box.model or not box.model.Parent then
		return
	end
	box.fitted = cartridge(box.model, box.socket)
end

--[[ The box's switch handles in the bank's `colours`, left to right (a
     Wires name each, coloured and named under its handle), all thrown down
     or all up. Slots past the colours are hidden. ]]
function TowerPuzzleProps.setSwitches(box: any, colours: { string }, thrown: boolean)
	if typeof(box) ~= "table" or typeof(box.switches) ~= "table" or typeof(colours) ~= "table" then
		return
	end
	for slot, switch in box.switches do
		local name = colours[slot]
		local shown = typeof(name) == "string"
		poseSwitch(switch, thrown == true)
		switch.cap.Color = wireNamed(name) or HANDLE_GREY
		switch.stem.Transparency = if shown then 0 else 1
		switch.cap.Transparency = if shown then 0 else 1
		switch.label.Text = if shown then name else ""
	end
end

-- ── the fuse ────────────────────────────────────────────────────────────────

--[[ The fuse's case at `cframe` (on the floor point, its front looking at the
     ring), for tower `index`: an olive box, open, its lid up at the back and
     SPARES stencilled on its front. Scenery, which stays until teardown. ]]
function TowerPuzzleProps.case(cframe: CFrame, index: number, trove: any): Model
	local model = Instance.new("Model")
	model.Name = string.format(MODELS.CaseName, index)
	local width, height, depth = CASE_SIZE.X, CASE_SIZE.Y, CASE_SIZE.Z
	local base = piece(
		"Base",
		Vector3.new(width, CASE_FLOOR, depth),
		cframe * CFrame.new(0, CASE_FLOOR / 2, 0),
		OLIVE,
		MATERIAL.Metal
	)
	base.Parent = model
	local wallY = CASE_FLOOR + height / 2
	local walls = {
		{ Vector3.new(width, height, CASE_WALL), CFrame.new(0, wallY, -(depth - CASE_WALL) / 2) },
		{ Vector3.new(width, height, CASE_WALL), CFrame.new(0, wallY, (depth - CASE_WALL) / 2) },
		{
			Vector3.new(CASE_WALL, height, depth - CASE_WALL * 2),
			CFrame.new(-(width - CASE_WALL) / 2, wallY, 0),
		},
		{
			Vector3.new(CASE_WALL, height, depth - CASE_WALL * 2),
			CFrame.new((width - CASE_WALL) / 2, wallY, 0),
		},
	}
	local front = nil
	for index2, wall in walls do
		local part = piece("Wall", wall[1], cframe * wall[2], OLIVE, MATERIAL.Metal)
		part.Parent = model
		if index2 == 1 then
			front = part
		end
	end
	local hinge = cframe * CFrame.new(0, CASE_FLOOR + height, depth / 2)
	local lid = piece(
		"Lid",
		Vector3.new(width, CASE_FLOOR, depth),
		hinge * CFrame.Angles(math.rad(CASE_LID_OPEN), 0, 0) * CFrame.new(0, CASE_FLOOR / 2, -depth / 2),
		OLIVE,
		MATERIAL.Metal
	)
	lid.Parent = model
	if front then
		local gui = surface(front, SCREEN_PIXELS, SCREEN_DISTANCE)
		words(
			gui,
			"SPARES",
			UDim2.fromScale(0.1, 0.15),
			UDim2.fromScale(0.8, 0.7),
			STENCIL,
			Enum.Font.Michroma
		)
	end
	model.PrimaryPart = base
	return finish(model, propsFolder(), trove)
end

--[[ The fuse on the floor at `position` (a floor point: in its case, or where
     it was dropped), for tower `index`. Its PrimaryPart is an invisible
     FUSE_HIT hit box a player aims at, its pivot at its middle; the
     cartridge lies in it with its amber window lit (ItemGlow). ]]
function TowerPuzzleProps.fuse(position: Vector3, index: number, trove: any): Model
	local model = Instance.new("Model")
	model.Name = string.format(MODELS.FuseName, index)
	local hit = piece(
		"Hit",
		FUSE_HIT,
		CFrame.new(position + Vector3.yAxis * (FUSE_HIT.Y / 2)),
		AMBER,
		MATERIAL.SmoothPlastic
	)
	hit.Transparency = 1
	hit.CanQuery = true
	hit.Parent = model
	local window = cartridge(model, CFrame.new(position + Vector3.yAxis * (CASE_FLOOR + FUSE_WIDTH / 2)))
	local glow = Instance.new("PointLight")
	glow.Range = PUZZLES.ItemGlow
	glow.Brightness = 1.2
	glow.Shadows = false
	glow.Color = AMBER
	glow.Parent = window
	model.PrimaryPart = hit
	return finish(model, propsFolder(), trove)
end

--[[ The fuse at the carrier's hip, welded inside `character`: a cartridge
     hung at the left hip of the UpperTorso, else the Torso, else the
     HumanoidRootPart, unanchored and massless so it rides along and weighs
     nothing, with an amber light. Nil when there is nothing to weld to. ]]
function TowerPuzzleProps.carried(character: Model, trove: any): Model?
	if typeof(character) ~= "Instance" or not character:IsA("Model") then
		return nil
	end
	local torso = character:FindFirstChild("UpperTorso")
		or character:FindFirstChild("Torso")
		or character:FindFirstChild("HumanoidRootPart")
	if not torso or not torso:IsA("BasePart") then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = MODELS.CarriedName
	local down = if torso.Name == "UpperTorso" then -(torso.Size.Y / 2 + 0.3) else -(torso.Size.Y / 2 - 0.45)
	local hip = torso.CFrame
		* CFrame.new(-(torso.Size.X / 2 + HIP_OUT), down, 0)
		* CFrame.Angles(0, 0, math.rad(90 - HIP_TILT))
	local window = cartridge(model, hip)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = torso
			weld.Part1 = part
			weld.Parent = part
		end
	end
	local glow = Instance.new("PointLight")
	glow.Range = HIP_RANGE
	glow.Brightness = 1
	glow.Shadows = false
	glow.Color = AMBER
	glow.Parent = window
	model.PrimaryPart = window
	return finish(model, character, trove)
end

-- ── the note and the tag ────────────────────────────────────────────────────

--[[ The note (`kind` "Note") or the tag ("Tag") on its post at `cframe` (on
     the floor point, looking flat at the ring's centre): `print` drawn on
     the paper's Front, and `page` set on the Model as FL_ClueText, with
     FL_CluePrompt and FL_ClueFont. Its PrimaryPart is the hit part a player
     aims at, round the paper. ]]
function TowerPuzzleProps.paper(
	kind: string,
	cframe: CFrame,
	index: number,
	print: string,
	page: string,
	trove: any
): Model
	local spec = if kind == "Tag" then PUZZLES.Tag else PUZZLES.Note
	local note = kind ~= "Tag"
	local model = Instance.new("Model")
	model.Name = string.format(if note then MODELS.NoteName else MODELS.TagName, index)
	local size = spec.paper
	local height = if note then NOTE_HEIGHT else TAG_HEIGHT
	-- Tilted back about the paper's middle, its Front (along LookVector) toward the ring.
	local sheet = cframe * CFrame.new(0, height, 0) * CFrame.Angles(math.rad(PAPER_TILT), 0, 0)

	local hit =
		piece("Hit", PAPER_HIT, cframe * CFrame.new(0, height, 0), PAPER_WHITE, MATERIAL.SmoothPlastic)
	hit.Transparency = 1
	hit.CanQuery = true
	hit.Parent = model

	local paperPart =
		piece("Paper", size, sheet, if note then PAPER_WHITE else MANILA, MATERIAL.SmoothPlastic)
	paperPart.Parent = model
	if note then
		local board = piece(
			"Clipboard",
			Vector3.new(size.X + 0.12, size.Y + 0.2, 0.08),
			sheet * CFrame.new(0, -0.05, size.Z / 2 + 0.04),
			CLIPBOARD,
			MATERIAL.Wood
		)
		board.Parent = model
		-- Mostly above the paper, so it never hides the print's top line.
		local clip = piece(
			"Clip",
			Vector3.new(0.5, 0.16, 0.1),
			sheet * CFrame.new(0, size.Y / 2 + 0.03, -0.03),
			METAL,
			MATERIAL.Metal
		)
		clip.Parent = model
		local postHeight = height - size.Y / 2 + 0.2
		local post = piece(
			"Post",
			Vector3.new(0.3, postHeight, 0.3),
			cframe * CFrame.new(0, postHeight / 2, 0.35),
			WOOD,
			MATERIAL.Wood
		)
		post.Parent = model
	else
		local postHeight = height + size.Y / 2 + 0.4
		local stake = piece(
			"Stake",
			Vector3.new(0.25, postHeight, 0.25),
			cframe * CFrame.new(0, postHeight / 2, 0.3),
			WOOD,
			MATERIAL.Wood
		)
		stake.Parent = model
		local string_ = piece(
			"String",
			Vector3.new(0.03, 0.4, 0.03),
			sheet * CFrame.new(0, size.Y / 2 + 0.18, 0.1),
			INK,
			MATERIAL.Fabric
		)
		string_.Parent = model
	end

	-- PuzzleService.paint's "make one" branch: the print on the paper's Front.
	local gui = Instance.new("SurfaceGui")
	gui.Name = "FL_Clue"
	gui.Face = faceFrom(spec.face)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = spec.pixelsPerStud
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = 40
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = fontFrom(spec.font)
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = INK
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.RichText = false
	label.Text = print
	label.Parent = gui
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = spec.textSize
	limit.Parent = label
	local inset = Instance.new("UIPadding")
	inset.PaddingTop = UDim.new(0.06, 0)
	inset.PaddingLeft = UDim.new(0.06, 0)
	inset.PaddingRight = UDim.new(0.06, 0)
	inset.PaddingBottom = UDim.new(0.06, 0)
	inset.Parent = label
	gui.Parent = paperPart

	local lamp = Instance.new("PointLight")
	lamp.Range = PUZZLES.ItemGlow
	lamp.Brightness = PAPER_LIGHT
	lamp.Shadows = false
	lamp.Color = PAPER_WHITE
	lamp.Parent = paperPart

	model:SetAttribute(PZ.ClueText, page)
	model:SetAttribute(PZ.CluePrompt, spec.prompt)
	model:SetAttribute(PZ.ClueFont, spec.font)
	model.PrimaryPart = hit
	return finish(model, propsFolder(), trove)
end

-- ── the marker ──────────────────────────────────────────────────────────────

--[[ The amber circle of `radius` round `centre` (a floor point), and its
     column: an invisible holder with a flat band on the ground (the tower
     ring's recipe, BAND_WIDTH wide) and a Beam SearchBeam studs up, fading
     as it rises. Steady, the same on every screen. The holder is named
     MarkerName without its number, which this call is not given. ]]
function TowerPuzzleProps.marker(centre: Vector3, radius: number, trove: any): Instance
	local holder = piece("Marker", Vector3.one * 0.2, CFrame.new(centre), AMBER, MATERIAL.SmoothPlastic)
	holder.Name = (string.gsub(MODELS.MarkerName, "%s*%%d", ""))
	holder.Transparency = 1
	holder.Locked = true

	local band = Instance.new("CylinderHandleAdornment")
	band.Name = "Band"
	band.Adornee = holder
	band.Radius = radius
	-- A band, not a disc. Guarded: on an engine without it the circle is a disc, not a missing marker.
	pcall(function()
		band.InnerRadius = math.max(radius - BAND_WIDTH, 0)
	end)
	band.Height = BAND_HEIGHT
	-- A handle cylinder's axis is its Z; a quarter turn about X lays it flat.
	band.CFrame = CFrame.new(0, BAND_LIFT, 0) * CFrame.Angles(math.rad(90), 0, 0)
	band.Color3 = AMBER
	band.Transparency = 0.5
	band.AlwaysOnTop = false
	band.ZIndex = 0
	band.Parent = holder

	local low = Instance.new("Attachment")
	low.Name = "Foot"
	low.Parent = holder
	low.Position = Vector3.new(0, BEAM_FOOT, 0)
	local high = Instance.new("Attachment")
	high.Name = "Top"
	high.Parent = holder
	high.Position = Vector3.new(0, PUZZLES.SearchBeam, 0)
	local beam = Instance.new("Beam")
	beam.Name = "Column"
	beam.Attachment0 = low
	beam.Attachment1 = high
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Width0 = BEAM_WIDTH
	beam.Width1 = BEAM_WIDTH
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(AMBER)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = holder

	CollectionService:AddTag(holder, Attributes.CampaignPropTag)
	holder.Parent = propsFolder()
	if trove then
		trove:add(holder)
	end
	return holder
end

return TowerPuzzleProps
