--!nonstrict
--[[
	TowerPuzzleProps — what a light tower's puzzle puts in the world: the
	junction box beside the tower's Panel and its looks, the fuse's case, what is
	carried (the fuse, a can of fuel, the key) on the floor and at a carrier's hip, the
	mark over the one who has the key, the note and the tag, and the amber marker (CampaignConfig.TowerPuzzles, names from CampaignConfig.
	Models). Every prop goes into the trove it is handed. None of them tags
	anything a player presses: Campaign/TowerPuzzles tags and untags those.
	The parts that are only there to be looked at come from TowerPuzzleModels and
	TowerPuzzleThings; the ones the game talks to, and every light, are made here.

	── EVERY PROP ──────────────────────────────────────────────────────────────
	Anchored (but what is at a carrier's hip and the mark), CanCollide and CanTouch off, no
	shadow, and CanQuery off but for the one part a player aims at: the
	junction box's front plate, the fuse's, the can's or the key's hit box and the
	note's or the tag's hit part, each the prop's PrimaryPart or plate, so the server's reach is
	measured from it (GetPivot). Each Model is tagged FL_CampaignProp, so
	destruction and paint leave it alone, and goes in Workspace.FL_Campaign.
	Props, outside the map, which every Campaign ray and floor test sees past;
	the carried fuse goes inside its carrier's character instead.

	── THE JUNCTION BOX ────────────────────────────────────────────────────────
	JunctionSize, a painted cabinet at plan.junction (its front, -Z, looking
	out), its door folded back off the side away from the tower's Panel. On its
	front a 1.8 x 1.6 plate, the only part of it a player can aim at, with a
	screen across its top that says what is wrong (Copy.Box*), and below the
	screen the kind's face: an empty fuse socket, a 3 x 4 keypad, a row of
	switch handles each named underneath, an open wiring bay, a filler neck, a lock,
	four lamps, a radio or a starter's cord. A lamp on its
	roof is red until the puzzle is done, then green; amber in between, while
	the fuse is in and its wires are not joined. A fitted fuse stays in its
	socket, its element dull until the current is in it. "Ground" boxes stand on
	two posts; "Plate" ones hang where they are, which is only ever a last
	resort. The box carries no light of its own beyond its lamp's: Blackout only
	touches the map's own lights, so it stays readable.

	── THE NOTE AND THE TAG ────────────────────────────────────────────────────
	A clipboard nailed to a stake (the note) or a manila tag wired to a survey
	stake (the tag), tilted back 15 degrees and facing the ring along the CFrame
	it is handed, lit by the lantern or the light stick that hangs on it.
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

local LightMarks = require(script.Parent.Parent.Parent.Assets.LightMarks)
local ModelKit = require(script.Parent.ModelKit)
local TowerPuzzleModels = require(script.Parent.TowerPuzzleModels)
local TowerPuzzleThings = require(script.Parent.TowerPuzzleThings)
local Types = require(script.Parent.Types)

type Tower = Types.Tower
type PuzzlePlan = Types.PuzzlePlan

local PUZZLES = CampaignConfig.TowerPuzzles
local MODELS = CampaignConfig.Models
local COPY = CampaignConfig.Copy
local PZ = Attributes.Puzzle

local MATERIAL = Enum.Material

-- A prop part, a SurfaceGui on one, and a label on that.
local piece, surface, words = TowerPuzzleModels.piece, TowerPuzzleModels.surface, TowerPuzzleModels.words

-- What setBox writes on the screen for each look.
local LOOKS = table.freeze({
	NoFuse = COPY.BoxNoFuse,
	Connect = COPY.BoxConnect,
	Locked = COPY.BoxLocked,
	SwitchFault = COPY.BoxSwitches,
	WiringFault = COPY.BoxWiring,
	Fuel = COPY.BoxFuel, -- with how many cans are in, of how many (setCount)
	NeedsKey = COPY.BoxKey,
	NoSignal = COPY.BoxEcho,
	OffAir = COPY.BoxDial,
	EngineOff = COPY.BoxCrank,
	Ready = COPY.BoxReady,
})

-- The box: its front plate (the screen and the kind's face), the screen's share of the plate's top, the lamp.
local PLATE_SIZE = Vector3.new(1.8, 1.6, 0.1)
local PLATE_Y = 0.35
local SCREEN_TOP = 0.04
local SCREEN_SHARE = 0.34
local LAMP_SIZE = 0.42
local LAMP_RISE = 0.27
local LAMP_RANGE = 6
-- The screen's resolution, and how far away it is drawn.
local SCREEN_PIXELS = 100
local SCREEN_DISTANCE = 60
-- flash(): this many instant sets, this far apart, ending on the box's own look.
local FLASH_STEPS = 4
local FLASH_STEP = 0.14

--[[ The switches: a lever's length, and how far it leans out of the box both
     up and thrown. Short and flat, with the names well below, so a thrown grip
     does not hide its name from a player looking down at it. ]]
local LEVER = 0.28
local LEAN = 26
-- Their names: how far the four plates reach across the box, how far below its lever each is, and the one text size.
local NAME_SPAN = 1.96
local NAME_DROP = 0.665
local NAME_PIXELS = 200
local NAME_TEXT = 19

-- The fuse: its hit box, and how near its case's floor point one is laid to go in the case.
local FUSE_HIT = Vector3.new(1.6, 1.0, 1.6)
local CAN_HIT = Vector3.new(1.8, 2.0, 1.8)
local CASE_REACH = 0.5
-- The fuse in the box once the current is in it: its light, and the sparks it throws as it takes.
local SEAT_RANGE = 7
local SPARKS = 18
-- The fuse at the hip: its light, and how far out from the torso's side and down from its middle it hangs.
local HIP_RANGE = 6
local HIP_OUT = 0.22
local HIP_TILT = 12
-- The can is carried smaller than it stands: whole, it would be in the way of every camera behind its carrier.
local CAN_CARRIED = 0.72
--[[ The key over the head of the one who has it: how far over his root, how wide in studs, how far off it
     is drawn, and its light. ]]
local MARK_RISE = 4.1
local MARK_SIZE = 2.3
local MARK_DISTANCE = 220
local MARK_RANGE = 9

-- The note and the tag: the hit part a player aims at, the tilt, and how high each paper's middle hangs.
local PAPER_HIT = Vector3.new(1.6, 2, 1.6)
local PAPER_TILT = 15
local NOTE_HEIGHT = 3
local TAG_HEIGHT = 2.4
-- Their light is this far in front of the lantern: level with the paper, it would leave the face of it dark.
local GLOW_OUT = 0.7
local PAPER_LIGHT = 0.8

-- The marker: its band, and the foot and width of its column, whose light is gone at its edges.
local BAND_WIDTH = 0.5
local BEAM_FOOT = 0.2
local BEAM_WIDTH = 0.7
-- Few of the steps a column's edge is made of: on one this thin more would not show.
local BEAM_STEPS = 8

local BOX_DARK = Color3.fromRGB(30, 32, 34)
local SCREEN_BACK = Color3.fromRGB(10, 14, 12)
local FAULT_RED = Color3.fromRGB(255, 72, 60)
local READY_GREEN = Color3.fromRGB(90, 255, 120)
local LAMP_RED = Color3.fromRGB(220, 40, 30)
local LAMP_GREEN = Color3.fromRGB(70, 255, 110)
local FLASH_WHITE = Color3.fromRGB(255, 236, 220)
local METAL = Color3.fromRGB(176, 179, 184)
local HANDLE_GREY = Color3.fromRGB(120, 116, 108)
local NAME_WHITE = Color3.fromRGB(236, 234, 228)
local AMBER = Color3.fromRGB(255, 170, 60)
local ELEMENT_COLD = Color3.fromRGB(74, 62, 50)
local SPARK_HOT = ColorSequence.new(Color3.fromRGB(255, 240, 196), Color3.fromRGB(255, 132, 44))
local PAPER_WHITE = Color3.fromRGB(236, 230, 214)
local MANILA = Color3.fromRGB(214, 186, 122)
local INK = Color3.fromRGB(28, 26, 24)

local TowerPuzzleProps = {}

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

-- The box's lamp, screen and light in one look: Ready green, Connect amber, else red; `bright` a flash's white-hot lamp.
local function paintBox(box: any, bright: boolean)
	local ready, halfway = box.look == "Ready", box.look == "Connect"
	local lamp, light, screen, back, status = box.lamp, box.light, box.screen, box.back, box.status
	local glow = if bright then FLASH_WHITE elseif ready then LAMP_GREEN elseif halfway then AMBER else LAMP_RED
	if lamp and lamp.Parent then
		lamp.Color = glow
	end
	if status and status.Parent then
		status.Color = glow
	end
	if light then
		light.Color = glow
		light.Brightness = if bright then 2.2 else 1
	end
	if screen then
		screen.Text = if box.look == "Fuel"
			then string.format(LOOKS.Fuel, box.have, box.want)
			else LOOKS[box.look] or ""
		screen.TextColor3 = if bright
			then SCREEN_BACK
			elseif ready then READY_GREEN
			elseif halfway then AMBER
			else FAULT_RED
	end
	if back then
		back.BackgroundColor3 = if bright then FAULT_RED else SCREEN_BACK
	end
end

-- One switch handle leaning out of the box (toward its front, local -Z): up, or thrown down.
local function poseSwitch(switch: any, thrown: boolean)
	local reach = switch.pivot * CFrame.Angles(math.rad(if thrown then LEAN - 180 else -LEAN), 0, 0)
	switch.stem.CFrame = reach * CFrame.new(0, LEVER / 2, 0)
	switch.cap.CFrame = reach * CFrame.new(0, LEVER, 0) * CFrame.Angles(0, 0, math.pi / 2)
end

--[[ The sparks a fuse throws as the current takes, off its socket (`at`, on the
     plate): built with the box, so every screen has the emitter before the
     burst (lightFuse). ]]
local function socketSparks(plate: BasePart, at: CFrame): ParticleEmitter
	local seat = Instance.new("Attachment")
	seat.Name = "Seat"
	seat.CFrame = at
	seat.Parent = plate
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Enabled = false
	sparks.Color = SPARK_HOT
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.12, 0)
	sparks.Lifetime = NumberRange.new(0.25, 0.6)
	sparks.Speed = NumberRange.new(4, 10)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Drag = 1
	sparks.Parent = seat
	return sparks
end

-- The switches kind's face: `count` handles on their collars, each with its name on a plate under it (setSwitches).
local function buildSwitches(box: any, model: Model, base: CFrame, count: number)
	local span = NAME_SPAN
	-- Four of them have room for grips as wide as a thumb; six have not.
	local tight = math.min(4 / count, 1)
	box.switches = {}
	for slot = 1, count do
		--[[ Slot 1 at the box's +X: that is the left of a player facing its
		     front (-Z), where the board draws its first tile, so the two read
		     left to right alike. ]]
		local x = span / 2 - span * (slot - 0.5) / count
		local mount = base * CFrame.new(x, 0.055, 0)
		local collar = piece(
			"Collar",
			Vector3.new(0.12, 0.27, 0.27),
			mount * CFrame.new(0, 0, -0.05) * CFrame.Angles(0, math.pi / 2, 0),
			METAL,
			MATERIAL.Metal
		)
		collar.Shape = Enum.PartType.Cylinder
		collar.Parent = model
		local pivot = mount * CFrame.new(0, 0, -0.06)
		local stem = piece("Handle", Vector3.new(0.09, LEVER, 0.09), pivot, METAL, MATERIAL.Metal)
		stem.Parent = model
		local cap =
			piece("Grip", Vector3.new(0.22 * tight, 0.19, 0.19), pivot, HANDLE_GREY, MATERIAL.SmoothPlastic)
		cap.Shape = Enum.PartType.Cylinder
		cap.Parent = model
		local name = piece(
			"Name",
			Vector3.new(span / count - 0.02, 0.19, 0.03),
			mount * CFrame.new(0, -NAME_DROP, -0.1),
			BOX_DARK,
			MATERIAL.SmoothPlastic
		)
		name.Parent = model
		local label = words(
			surface(name, NAME_PIXELS, SCREEN_DISTANCE),
			"",
			UDim2.fromScale(0.03, 0.05),
			UDim2.fromScale(0.94, 0.9),
			NAME_WHITE,
			Enum.Font.GothamBold
		)
		-- One size for all of them, the longest name's: scaled each to its own plate, RED would be twice YELLOW.
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = math.floor(NAME_TEXT * tight)
		limit.Parent = label
		local switch = { pivot = pivot, stem = stem, cap = cap, label = label }
		poseSwitch(switch, false)
		table.insert(box.switches, switch)
	end
end

-- The boards that have a face of their own on the box, by GeneratorConfig.Kind; any other has the wiring bay.
local BOARDS = table.freeze({
	Echo = TowerPuzzleThings.lamps,
	Dial = TowerPuzzleThings.radio,
	Crank = TowerPuzzleThings.starter,
})

--[[ The junction box at plan.junction (as plan.mount says), with plan.kind's
     face: a fuse socket, a keypad, the switch handles (`face.switches` of them, else
     SwitchCount), a filler neck, a lock, or `face.board`'s, which is a wiring bay for
     the generators' own. Returns its handle, {model: Model, plate: BasePart}, plus what setBox,
     flash, fitFuse and setSwitches need: the plate, the screen across its
     top, is the one part a player can aim at. Starts on its kind's fault
     look; TowerPuzzles sets it again as it pleases. ]]
function TowerPuzzleProps.junction(
	tower: Tower,
	plan: PuzzlePlan,
	trove: any,
	face: { board: string?, switches: number? }?
): any
	local board = if face then face.board else nil
	local boardFace = if board then (BOARDS :: any)[board] else nil
	local frame = plan.junction
	local size = PUZZLES.JunctionSize
	local model = Instance.new("Model")
	model.Name = string.format(MODELS.JunctionName, tower.index)

	-- The door folds back off the side away from the tower's own Panel, never over it.
	local panel = tower.panel
	local mirrored = panel ~= nil and frame:PointToObjectSpace(panel.Position).X > 0
	local drop = math.max(PUZZLES.JunctionHeight - size.Y / 2, 0)
	local body = TowerPuzzleModels.cabinet(
		model,
		frame,
		if boardFace then board :: string else plan.kind,
		plan.mount,
		tower.index,
		drop,
		mirrored
	)
	local front = -size.Z / 2 -- the box's front, toward its LookVector
	local plate = piece(
		"Plate",
		PLATE_SIZE,
		frame * CFrame.new(0, PLATE_Y, front - PLATE_SIZE.Z / 2),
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
		frame * CFrame.new(size.X / 2 - 0.4, size.Y / 2 + LAMP_RISE, 0),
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

	local box = {
		model = model,
		plate = plate,
		kind = plan.kind,
		lamp = lamp,
		light = light,
		screen = screen,
		back = back,
		look = "Ready",
		have = 0,
		want = 1,
		flashes = 0,
		socket = nil,
		outline = nil,
		switches = nil,
		status = nil,
		fitted = nil,
		sparks = nil,
		keyhole = nil,
		live = false,
	}
	-- The kind's face, centred on the plate under the screen (which starts SCREEN_TOP down from its top).
	local below = frame
		* CFrame.new(0, PLATE_Y - PLATE_SIZE.Y * (SCREEN_SHARE + SCREEN_TOP) / 2, front - PLATE_SIZE.Z)
	local look = "WiringFault"
	if plan.kind == "Fuse" then
		box.socket, box.outline = TowerPuzzleModels.socket(model, below)
		box.sparks = socketSparks(plate, plate.CFrame:ToObjectSpace(box.socket))
		look = "NoFuse"
	elseif plan.kind == "Code" then
		box.status = TowerPuzzleModels.keypad(model, below)
		look = "Locked"
	elseif plan.kind == "Switches" then
		local count = if face and face.switches then face.switches else PUZZLES.SwitchCount
		buildSwitches(box, model, below, math.max(count, 1))
		look = "SwitchFault"
	elseif plan.kind == "Fuel" then
		TowerPuzzleThings.filler(model, below)
		look = "Fuel"
	elseif plan.kind == "Key" then
		box.keyhole = TowerPuzzleThings.lock(model, below)
		look = "NeedsKey"
	elseif boardFace then
		boardFace(model, below)
	else
		TowerPuzzleModels.wiring(model, below)
	end
	model.PrimaryPart = body
	finish(model, propsFolder(), trove)
	TowerPuzzleProps.setBox(box, look)
	return box
end

--[[ The current in the fitted fuse, once: its element lit, a light in it and a
     throw of sparks off the socket. Nothing on a box with no fuse in it. ]]
local function lightFuse(box: any)
	local window = box.fitted
	if box.live or not window or not window.Parent then
		return
	end
	box.live = true
	window.Material = MATERIAL.Neon
	window.Color = AMBER
	local glow = Instance.new("PointLight")
	glow.Range = SEAT_RANGE
	glow.Brightness = 1.2
	glow.Shadows = false
	glow.Color = AMBER
	glow.Parent = window
	if box.sparks and box.sparks.Parent then
		box.sparks:Emit(SPARKS)
	end
end

--[[ The box's screen and lamp. `look`: "NoFuse" | "Connect" | "Locked" |
     "SwitchFault" | "WiringFault" | "Fuel" | "NeedsKey" | "NoSignal" | "OffAir" |
     "EngineOff" | "Ready", which also puts the current in a
     fuse that has been fitted. ]]
function TowerPuzzleProps.setBox(box: any, look: string)
	if typeof(box) ~= "table" or LOOKS[look] == nil then
		return
	end
	box.look = look
	box.flashes = (box.flashes or 0) + 1 -- a flash still running stops where it is
	paintBox(box, false)
	if look == "Ready" then
		lightFuse(box)
	end
end

-- How many cans are in it, of how many, on its screen for as long as it asks for them.
function TowerPuzzleProps.setCount(box: any, have: number, want: number)
	if typeof(box) == "table" then
		box.have, box.want = have, want
		paintBox(box, false)
	end
end

-- The key in the lock, turned. Once; nothing on a box without one.
function TowerPuzzleProps.turnKey(box: any)
	if typeof(box) == "table" and box.keyhole and box.model and box.model.Parent then
		TowerPuzzleThings.key(box.model, box.keyhole)
		box.keyhole = nil
	end
end

--[[ A Ready box once its tower is lit, and again when it has gone out: LIT, or
     READY to be lit again, under the same green lamp. ]]
function TowerPuzzleProps.showLit(box: any, lit: boolean)
	if typeof(box) == "table" and box.look == "Ready" and box.screen then
		box.screen.Text = if lit then COPY.BoxLit else COPY.BoxReady
	end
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

--[[ The fuse seated in the box's socket, over the print that asks for one, its
     element cold until the box is Ready. Once; nothing on a box with no socket. ]]
function TowerPuzzleProps.fitFuse(box: any)
	if typeof(box) ~= "table" or not box.socket or box.fitted or not box.model or not box.model.Parent then
		return
	end
	local window = TowerPuzzleModels.fuse(box.model, box.socket)
	window.Material = MATERIAL.SmoothPlastic
	window.Color = ELEMENT_COLD
	box.fitted = window
	if box.outline then
		box.outline.Visible = false
	end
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
     ring), for tower `index`: an olive transit case, open, its lid up at the
     back and SPARES stencilled on its front. Scenery, which stays until
     teardown. ]]
function TowerPuzzleProps.case(cframe: CFrame, index: number, trove: any): Model
	local model = Instance.new("Model")
	model.Name = string.format(MODELS.CaseName, index)
	model.PrimaryPart = TowerPuzzleModels.case(model, cframe)
	return finish(model, propsFolder(), trove)
end

--[[ How a fuse laid at `position` (a floor point) lies: in its slot when that
     is where tower `index`'s case stands, turned as the case is, else flat on
     the bare floor. ]]
local function restAt(position: Vector3, index: number): CFrame
	local case = propsFolder():FindFirstChild(string.format(MODELS.CaseName, index))
	local base = if case and case:IsA("Model") then case.PrimaryPart else nil
	if base then
		local slot, foot = TowerPuzzleModels.slotIn(base)
		if (foot - position).Magnitude <= CASE_REACH then
			return slot
		end
	end
	return CFrame.new(position + Vector3.yAxis * TowerPuzzleModels.FUSE_LIE)
end

--[[ The fuse on the floor at `position` (a floor point: in its case, or where
     it was dropped), for tower `index`. Its PrimaryPart is an invisible
     FUSE_HIT hit box a player aims at, its pivot at its middle; the
     cartridge lies in it with its element lit (ItemGlow). ]]
function TowerPuzzleProps.fuse(position: Vector3, index: number, trove: any): Model
	return TowerPuzzleProps.load("Fuse", position, index, trove)
end

--[[ How each thing that is carried is put on the floor: its name, its hit box, and the
     drawing of it, which returns the part that glows. ]]
local LAID = table.freeze({
	Fuse = {
		name = MODELS.FuseName,
		hit = FUSE_HIT,
		draw = function(model: Model, position: Vector3, index: number): BasePart
			return TowerPuzzleModels.fuse(model, restAt(position, index))
		end,
	},
	Can = {
		name = MODELS.CanName,
		hit = CAN_HIT,
		draw = function(model: Model, position: Vector3): BasePart
			return TowerPuzzleThings.can(
				model,
				CFrame.new(position + Vector3.yAxis * TowerPuzzleThings.CAN_STAND)
			)
		end,
	},
	Key = {
		name = MODELS.KeyName,
		hit = FUSE_HIT,
		draw = function(model: Model, position: Vector3): BasePart
			return TowerPuzzleThings.key(
				model,
				CFrame.new(position + Vector3.yAxis * TowerPuzzleThings.KEY_LIE)
			)
		end,
	},
})

--[[ A `what` ("Fuse", "Can" or "Key") on the floor at `position`, as TowerPuzzleProps.fuse
     says it of the fuse. ]]
function TowerPuzzleProps.load(what: string, position: Vector3, index: number, trove: any): Model
	local laid = LAID[what] or LAID.Fuse
	local size = laid.hit
	local model = Instance.new("Model")
	model.Name = string.format(laid.name, index)
	local hit =
		piece("Hit", size, CFrame.new(position + Vector3.yAxis * (size.Y / 2)), AMBER, MATERIAL.SmoothPlastic)
	hit.Transparency = 1
	hit.CanQuery = true
	hit.Parent = model
	local window = laid.draw(model, position, index)
	local glow = Instance.new("PointLight")
	glow.Range = PUZZLES.ItemGlow
	glow.Brightness = 1.2
	glow.Shadows = false
	glow.Color = AMBER
	glow.Parent = window
	model.PrimaryPart = hit
	return finish(model, propsFolder(), trove)
end

-- Every part of `model` onto `body` by welds: it rides along and weighs nothing.
local function weldTo(model: Model, body: BasePart)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = body
			weld.Part1 = part
			weld.Parent = part
		end
	end
end

--[[ What is carried at the carrier's hip, welded inside `character`: the fuse's
     cartridge, the key, or the can, smaller than it stands, hung at the left hip of the UpperTorso, else the Torso, else the
     HumanoidRootPart, unanchored and massless so it rides along and weighs
     nothing, with an amber light. Nil when there is nothing to weld to. ]]
function TowerPuzzleProps.carried(character: Model, trove: any, what: string?): Model?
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
	model.Name = if what == "Can"
		then MODELS.CarriedCanName
		elseif what == "Key" then MODELS.CarriedKeyName
		else MODELS.CarriedName
	local down = if torso.Name == "UpperTorso" then -(torso.Size.Y / 2 + 0.3) else -(torso.Size.Y / 2 - 0.45)
	local hip = torso.CFrame
		* CFrame.new(-(torso.Size.X / 2 + HIP_OUT), down, 0)
		* CFrame.Angles(0, 0, math.rad(90 - HIP_TILT))
	local window
	if what == "Can" then
		-- Upright and side on, by its grips: its middle hangs a little lower than the fuse's.
		local held = CFrame.new(hip.Position) * torso.CFrame.Rotation * CFrame.new(-0.12, -0.35, 0)
		window = TowerPuzzleThings.can(model, held * CFrame.Angles(0, math.rad(90), 0), CAN_CARRIED)
	elseif what == "Key" then
		window = TowerPuzzleThings.key(model, hip)
	else
		window = TowerPuzzleModels.fuse(model, hip)
	end
	weldTo(model, torso)
	local glow = Instance.new("PointLight")
	glow.Range = HIP_RANGE
	glow.Brightness = 1
	glow.Shadows = false
	glow.Color = AMBER
	glow.Parent = window
	model.PrimaryPart = window
	return finish(model, character, trove)
end

--[[ The mark of the one who has the key, over `body` (one of the horde): a key drawn in
     amber that faces whoever looks at it, and a little amber light, on an unseen speck
     welded to his root. It stands among Campaign's props and not in him: his model is
     the owner's. Nil when he has no root to hang it on. ]]
function TowerPuzzleProps.keyMark(body: Model, index: number, trove: any): Model?
	local root = body:FindFirstChild("HumanoidRootPart") or body.PrimaryPart
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = string.format(MODELS.KeyMarkName, index)
	local speck = piece(
		"Speck",
		Vector3.one * 0.2,
		CFrame.new(root.Position + Vector3.yAxis * MARK_RISE),
		AMBER,
		MATERIAL.SmoothPlastic
	)
	speck.Transparency = 1
	speck.Parent = model
	local gui = Instance.new("BillboardGui")
	gui.Name = "Key"
	gui.Adornee = speck
	gui.Size = UDim2.fromScale(MARK_SIZE, MARK_SIZE)
	gui.LightInfluence = 0
	gui.MaxDistance = MARK_DISTANCE
	gui.AlwaysOnTop = false
	TowerPuzzleThings.drawKey(gui)
	gui.Parent = speck
	local glow = Instance.new("PointLight")
	glow.Range = MARK_RANGE
	glow.Brightness = 1.4
	glow.Shadows = false
	glow.Color = AMBER
	glow.Parent = speck
	model.PrimaryPart = speck
	weldTo(model, root)
	return finish(model, propsFolder(), trove)
end

-- ── the note and the tag ────────────────────────────────────────────────────

--[[ The note (`kind` "Note") or the tag ("Tag") on its stake at `cframe` (on
     the floor point, looking flat at the ring's centre): `print` drawn on
     the paper's Front, and `page` set on the Model as FL_ClueText, with
     FL_CluePrompt and FL_ClueFont. `half`: it is one half of a torn note. Its
     PrimaryPart is the hit part a player aims at, round the paper. ]]
function TowerPuzzleProps.paper(
	kind: string,
	cframe: CFrame,
	index: number,
	print: string,
	page: string,
	trove: any,
	half: boolean?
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
	local lantern = if note
		then TowerPuzzleModels.note(model, cframe, sheet)
		else TowerPuzzleModels.tag(model, sheet)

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

	local glow = Instance.new("Attachment")
	glow.Name = "Glow"
	glow.CFrame = lantern.CFrame:ToObjectSpace(CFrame.new(lantern.Position + sheet.LookVector * GLOW_OUT))
	glow.Parent = lantern
	local lamp = Instance.new("PointLight")
	lamp.Range = PUZZLES.ItemGlow
	lamp.Brightness = PAPER_LIGHT
	lamp.Shadows = false
	lamp.Color = PAPER_WHITE
	lamp.Parent = glow

	model:SetAttribute(PZ.ClueText, page)
	model:SetAttribute(PZ.CluePrompt, if half then PUZZLES.Note.halfPrompt else spec.prompt)
	model:SetAttribute(PZ.ClueFont, spec.font)
	model.PrimaryPart = hit
	return finish(model, propsFolder(), trove)
end

-- ── the marker ──────────────────────────────────────────────────────────────

--[[ The amber circle of `radius` round `centre` (a floor point), and its
     column: an invisible holder with a round band on the ground, its outer
     edge exactly `radius` out, and a soft beam SearchBeam studs up, fading as
     it rises (Assets/LightMarks, which draws the tower's too). Steady, the same
     on every screen. The holder is named MarkerName without its number, which
     this call is not given. ]]
function TowerPuzzleProps.marker(centre: Vector3, radius: number, trove: any): Instance
	local holder = piece("Marker", Vector3.one * 0.2, CFrame.new(centre), AMBER, MATERIAL.SmoothPlastic)
	holder.Name = (string.gsub(MODELS.MarkerName, "%s*%%d", ""))
	holder.Transparency = 1
	holder.Locked = true

	LightMarks.ring("Circle", centre, Vector3.zAxis, {
		radius = radius,
		band = BAND_WIDTH,
		color = AMBER,
		clear = 0.5,
		ticks = 12,
	}, holder)

	local low = Instance.new("Attachment")
	low.Name = "Foot"
	low.Parent = holder
	low.Position = Vector3.new(0, BEAM_FOOT, 0)
	local high = Instance.new("Attachment")
	high.Name = "Top"
	high.Parent = holder
	high.Position = Vector3.new(0, PUZZLES.SearchBeam, 0)
	LightMarks.column(low, high, AMBER, BEAM_WIDTH, BEAM_WIDTH, BEAM_STEPS)

	CollectionService:AddTag(holder, Attributes.CampaignPropTag)
	holder.Parent = propsFolder()
	if trove then
		trove:add(holder)
	end
	return holder
end

return TowerPuzzleProps
