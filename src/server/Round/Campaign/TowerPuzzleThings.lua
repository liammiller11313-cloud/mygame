--!nonstrict
--[[
	TowerPuzzleThings — the shapes the ladder's newer puzzles put up: a can of fuel, the
	key and its mark over the head of whoever has it, and five more faces for the
	junction box (the filler of a dry generator, a lock, the four lamps, the radio and
	the starter's cord).

	TowerPuzzleModels' other half, by its rules: looks only, rows of parts read as that
	file's header says, -Z toward the reader and +X on the reader's LEFT, nothing here
	answers a ray, collides or casts a shadow, and Campaign/TowerPuzzleProps keeps the
	parts the game talks to and every light. A face is drawn on the plate's front with
	its origin in the middle of the room the screen leaves, about 1.7 by 0.95.

	The can and the key are meshes out of Blender where the place has them (TowerPuzzleMeshes): same middle,
	same size, and the band and the tag that glow are the same two parts to whoever asked.

	Nothing runs at require time but the tables.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GeneratorConfig = require(Shared.Config.GeneratorConfig)

local TowerPuzzleMeshes = require(script.Parent.TowerPuzzleMeshes)
local TowerPuzzleModels = require(script.Parent.TowerPuzzleModels)

local M = Enum.Material
local FONT = Enum.Font

local at, lay, run, block, surface, words =
	TowerPuzzleModels.at,
	TowerPuzzleModels.lay,
	TowerPuzzleModels.run,
	TowerPuzzleModels.block,
	TowerPuzzleModels.surface,
	TowerPuzzleModels.words

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local FRAME = rgb(50, 51, 54)
local STEEL = rgb(118, 120, 124)
local ALUMINIUM = rgb(176, 179, 184)
local BLACK = rgb(22, 22, 24)
local CHROME = rgb(198, 200, 204)
local BRASS = rgb(196, 160, 78)
local WHITE = rgb(228, 228, 228)
local INK = rgb(28, 26, 24)
local AMBER = rgb(255, 170, 60)
local FUEL_RED = rgb(176, 42, 30)
local FUEL_DARK = rgb(120, 26, 20)
local SPOUT = rgb(226, 186, 52)
local TAG_ORANGE = rgb(255, 122, 36)
local GLASS_GREEN = rgb(20, 44, 30)
local WAVE_GREEN = rgb(110, 255, 150)

local PRINT_PIXELS = 200
local PRINT_DISTANCE = 30

local TowerPuzzleThings = {}

-- `rows` at `k` times their size, about their own origin.
local function scaled(rows: { { any } }, k: number): { { any } }
	local out = {}
	for index, row in rows do
		local copy = table.clone(row)
		local where: CFrame = row[3]
		copy[2] = row[2] * k
		copy[3] = CFrame.new(where.Position * k) * where.Rotation
		out[index] = copy
	end
	return out
end

-- ── a can of fuel ───────────────────────────────────────────────────────────

--[[ A pressed-steel jerry can standing up, about its middle: three grips over it, a
     spout on the left with its cap wired on, two ribs down either side. The band round
     it glows, which is what is seen of it in the dark. ]]
local CAN = {
	{ "Can", V(1.12, 1.34, 0.5), at(0, -0.1, 0), FUEL_RED, M.Metal },
	{ "Can Shoulder", V(0.8, 0.2, 0.46), at(-0.1, 0.62, 0), FUEL_RED, M.Metal },
	{ "Can Edge", V(0.06, 1.3, 0.56), at(-0.55, -0.1, 0), FUEL_DARK, M.Metal },
	{ "Can Edge", V(0.06, 1.3, 0.56), at(0.55, -0.1, 0), FUEL_DARK, M.Metal },
	{ "Can Foot", V(1.16, 0.08, 0.54), at(0, -0.76, 0), FUEL_DARK, M.Metal },
	{ "Can Rib", V(0.1, 0.8, 0.56), at(-0.2, -0.2, 0), FUEL_DARK, M.Metal },
	{ "Can Rib", V(0.1, 0.8, 0.56), at(0.2, -0.2, 0), FUEL_DARK, M.Metal },
	{ "Can Band", V(1.15, 0.1, 0.53), at(0, 0.36, 0), AMBER, M.Neon },
	{ "Can Grip", V(0.56, 0.09, 0.09), at(-0.14, 0.86, -0.15), STEEL, M.Metal, "cyl" },
	{ "Can Grip", V(0.56, 0.09, 0.09), at(-0.14, 0.86, 0), STEEL, M.Metal, "cyl" },
	{ "Can Grip", V(0.56, 0.09, 0.09), at(-0.14, 0.86, 0.15), STEEL, M.Metal, "cyl" },
	{ "Can Post", V(0.08, 0.2, 0.42), at(-0.42, 0.78, 0), STEEL, M.Metal },
	{ "Can Post", V(0.08, 0.2, 0.42), at(0.14, 0.78, 0), STEEL, M.Metal },
	{ "Can Neck", V(0.24, 0.26, 0.26), at(0.42, 0.74, 0, 0, 0, 62), STEEL, M.Metal, "cyl" },
	{ "Can Cap", V(0.12, 0.34, 0.34), at(0.5, 0.88, 0, 0, 0, 62), SPOUT, M.SmoothPlastic, "cyl" },
}
-- How high its middle is when it stands on a bare floor.
TowerPuzzleThings.CAN_STAND = 0.8

-- The can on `frame` (its middle), `k` times its size. Returns its glowing band.
function TowerPuzzleThings.can(model: Model, frame: CFrame, k: number?): BasePart
	local made = TowerPuzzleMeshes.lay(model, frame, "Can", k)
		or lay(model, frame, if k then scaled(CAN, k) else CAN)
	return made["Can Band"]
end

-- ── the key ─────────────────────────────────────────────────────────────────

--[[ Along X, about its middle, its bow on -X: brass, big enough to be found in the
     grass, with an orange tag on its ring. ]]
local KEY = {
	{ "Key Bow", V(0.1, 0.52, 0.52), at(-0.42, 0, 0, 0, 0, 90), BRASS, M.Metal, "cyl" },
	{ "Key Bow Hole", V(0.12, 0.26, 0.26), at(-0.42, 0, 0, 0, 0, 90), INK, M.Metal, "cyl" },
	{ "Key Collar", V(0.1, 0.17, 0.17), at(-0.13, 0, 0), BRASS, M.Metal, "cyl" },
	{ "Key Shaft", V(0.8, 0.1, 0.1), at(0.24, 0, 0), BRASS, M.Metal, "cyl" },
	{ "Key Bit", V(0.1, 0.08, 0.24), at(0.4, 0, -0.14), BRASS, M.Metal },
	{ "Key Bit", V(0.12, 0.08, 0.2), at(0.57, 0, -0.12), BRASS, M.Metal },
	{ "Key Tag", V(0.44, 0.06, 0.28), at(-0.78, 0, 0.12, 0, 32, 0), TAG_ORANGE, M.Neon },
}
-- How high its middle is when it lies on a bare floor.
TowerPuzzleThings.KEY_LIE = 0.09

-- The key along `frame`'s X. Returns its glowing tag.
function TowerPuzzleThings.key(model: Model, frame: CFrame): BasePart
	local made = TowerPuzzleMeshes.lay(model, frame, "Key") or lay(model, frame, KEY)
	return made["Key Tag"]
end

--[[ A key drawn flat into `gui`, amber on nothing with a dark edge round every piece of it,
     so it reads against a sky as well as against a wall. ]]
function TowerPuzzleThings.drawKey(gui: Instance)
	local function piece(x: number, y: number, w: number, h: number, round: boolean?): Frame
		local frame = block(gui, x, y, w, h, AMBER)
		local edge = Instance.new("UIStroke")
		edge.Color = INK
		edge.Thickness = 2
		edge.Parent = frame
		if round then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = frame
		end
		return frame
	end
	piece(0.56, 0.62, 0.1, 0.2)
	piece(0.74, 0.62, 0.1, 0.24)
	piece(0.3, 0.46, 0.62, 0.12)
	local bow = piece(0.05, 0.3, 0.44, 0.44, true)
	local hole = block(bow, 0.3, 0.3, 0.4, 0.4, INK)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = hole
end

-- ── the box's faces ─────────────────────────────────────────────────────────

-- The fuel's: the filler neck with its cap hanging off it, and a gauge that stands on E.
local FILLER = {
	{ "Filler Plate", V(1.66, 0.84, 0.06), at(0, 0, -0.03), STEEL, M.Metal },
	{ "Filler Neck", V(0.24, 0.62, 0.62), at(0.36, 0.03, -0.16, 0, 90, 0), FRAME, M.Metal, "cyl" },
	{ "Filler Lip", V(0.06, 0.7, 0.7), at(0.36, 0.03, -0.27, 0, 90, 0), SPOUT, M.Metal, "cyl" },
	{ "Filler Hole", V(0.08, 0.5, 0.5), at(0.36, 0.03, -0.275, 0, 90, 0), BLACK, M.SmoothPlastic, "cyl" },
	{ "Filler Chain", V(0.36, 0.035, 0.035), at(-0.02, -0.21, -0.12, 0, 0, 24), CHROME, M.Metal },
	{ "Filler Cap", V(0.14, 0.34, 0.34), at(-0.2, -0.26, -0.13, 0, 90, 0), FUEL_RED, M.SmoothPlastic, "cyl" },
	{ "Gauge Rim", V(0.08, 0.54, 0.54), at(-0.5, 0.11, -0.08, 0, 90, 0), BLACK, M.Metal, "cyl" },
	{ "Gauge Face", V(0.42, 0.42, 0.03), at(-0.5, 0.11, -0.13), WHITE, M.SmoothPlastic },
}

-- The filler on `base`. Returns nothing: what changes on it is the screen's count.
function TowerPuzzleThings.filler(model: Model, base: CFrame)
	local gui = surface(lay(model, base, FILLER)["Gauge Face"], PRINT_PIXELS, PRINT_DISTANCE)
	words(gui, "FUEL", UDim2.fromScale(0.18, 0.05), UDim2.fromScale(0.64, 0.22), INK, FONT.GothamBold)
	words(gui, "E", UDim2.fromScale(0.05, 0.3), UDim2.fromScale(0.24, 0.32), FUEL_RED, FONT.GothamBlack)
	words(gui, "F", UDim2.fromScale(0.71, 0.3), UDim2.fromScale(0.24, 0.32), INK, FONT.GothamBlack)
	local needle = block(gui, 0.2, 0.7, 0.42, 0.06, FUEL_RED)
	needle.Rotation = 24
end

-- The key's: one big lock, on a hasp plate held by four bolts.
local LOCK = {
	{ "Lock Plate", V(1.5, 0.84, 0.06), at(0, 0, -0.03), STEEL, M.Metal },
	{ "Lock Ring", V(0.14, 0.72, 0.72), at(0, 0, -0.1, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Lock Face", V(0.08, 0.54, 0.54), at(0, 0, -0.15, 0, 90, 0), BRASS, M.Metal, "cyl" },
	{ "Lock Eye", V(0.05, 0.17, 0.17), at(0, 0.07, -0.185, 0, 90, 0), INK, M.SmoothPlastic, "cyl" },
	{ "Lock Slot", V(0.075, 0.24, 0.05), at(0, -0.05, -0.185), INK, M.SmoothPlastic },
	{ "Lock Bolt", V(0.06, 0.12, 0.12), at(-0.62, 0.3, -0.07, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Lock Bolt", V(0.06, 0.12, 0.12), at(0.62, 0.3, -0.07, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Lock Bolt", V(0.06, 0.12, 0.12), at(-0.62, -0.3, -0.07, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Lock Bolt", V(0.06, 0.12, 0.12), at(0.62, -0.3, -0.07, 0, 90, 0), CHROME, M.Metal, "cyl" },
}
-- The key in it: its shaft into the plate, its bow out toward the reader, turned.
local LOCK_SEAT = at(0, 0.05, -0.42, 0, -90, 0)

-- The lock on `base`. Returns where a key sits in it.
function TowerPuzzleThings.lock(model: Model, base: CFrame): CFrame
	lay(model, base, LOCK)
	return base * LOCK_SEAT * CFrame.Angles(math.rad(90), 0, 0)
end

-- The four lamps of REPEAT THE SIGNAL, left to right as its board has them (GeneratorConfig.Wires' names).
local LAMPS = table.freeze({ "BLUE", "YELLOW", "RED", "GREEN" })
local LAMP_PLATE = {
	{ "Signal Plate", V(1.66, 0.7, 0.07), at(0, 0.03, -0.035), FRAME, M.Metal },
	{ "Signal Strip", V(1.5, 0.12, 0.04), at(0, -0.36, -0.05), BLACK, M.SmoothPlastic },
}
function TowerPuzzleThings.lamps(model: Model, base: CFrame)
	local rows = table.clone(LAMP_PLATE)
	for place, name in LAMPS do
		local color = STEEL
		for _, wire in GeneratorConfig.Wires do
			if wire.name == name then
				color = wire.color
			end
		end
		local x = 0.6 - (place - 1) * 0.4
		table.insert(rows, {
			"Signal Rim",
			V(0.08, 0.37, 0.37),
			at(x, 0.05, -0.09, 0, 90, 0),
			CHROME,
			M.Metal,
			"cyl",
		})
		table.insert(rows, {
			"Signal Lamp",
			V(0.29, 0.29, 0.29),
			at(x, 0.05, -0.13),
			color:Lerp(BLACK, 0.35),
			M.Glass,
			"ball",
		})
	end
	lay(model, base, rows)
end

-- The radio of TUNE THE SIGNAL: a small dark scope with a flat line on it, and a round knob.
local RADIO = {
	{ "Radio Plate", V(1.66, 0.84, 0.06), at(0, 0, -0.03), FRAME, M.Metal },
	{ "Radio Bezel", V(0.92, 0.66, 0.08), at(0.3, 0.03, -0.08), BLACK, M.SmoothPlastic },
	{ "Radio Screen", V(0.8, 0.54, 0.03), at(0.3, 0.03, -0.13), GLASS_GREEN, M.SmoothPlastic },
	{ "Radio Knob Rim", V(0.06, 0.54, 0.54), at(-0.48, 0.05, -0.08, 0, 90, 0), STEEL, M.Metal, "cyl" },
	{ "Radio Knob", V(0.18, 0.44, 0.44), at(-0.48, 0.05, -0.15, 0, 90, 0), BLACK, M.SmoothPlastic, "cyl" },
	{ "Radio Pointer", V(0.05, 0.19, 0.03), at(-0.56, 0.1, -0.25, 0, 0, 55), WHITE, M.SmoothPlastic },
}
function TowerPuzzleThings.radio(model: Model, base: CFrame)
	local gui = surface(lay(model, base, RADIO)["Radio Screen"], PRINT_PIXELS / 2, PRINT_DISTANCE)
	block(gui, 0, 0.49, 1, 0.02, rgb(44, 92, 62))
	block(gui, 0.49, 0, 0.02, 1, rgb(44, 92, 62))
	-- No station: a line that only shivers.
	for tooth = 0, 11 do
		block(gui, 0.04 + tooth * 0.078, 0.46 + (tooth * 7 % 5 - 2) * 0.025, 0.06, 0.035, WAVE_GREEN)
	end
end

-- The starter of START THE GENERATOR: a pull cord's drum, its grip hanging out on the cord.
local STARTER = {
	{ "Starter Plate", V(1.66, 0.84, 0.06), at(0, 0, -0.03), FRAME, M.Metal },
	{ "Starter Drum", V(0.2, 0.78, 0.78), at(0.34, 0, -0.14, 0, 90, 0), FUEL_RED, M.Metal, "cyl" },
	{ "Starter Hub", V(0.08, 0.3, 0.3), at(0.34, 0, -0.27, 0, 90, 0), ALUMINIUM, M.Metal, "cyl" },
	{ "Starter Slot", V(0.5, 0.05, 0.03), at(0.34, 0.24, -0.25), BLACK, M.SmoothPlastic },
	{ "Starter Slot", V(0.5, 0.05, 0.03), at(0.34, -0.24, -0.25), BLACK, M.SmoothPlastic },
	{ "Starter Grip", V(0.44, 0.13, 0.13), at(-0.5, -0.14, -0.36, 0, 12, 8), BLACK, M.Rubber, "cyl" },
	{ "Starter Gauge Rim", V(0.06, 0.4, 0.4), at(-0.52, 0.2, -0.07, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Starter Gauge", V(0.05, 0.33, 0.33), at(-0.52, 0.2, -0.085, 0, 90, 0), WHITE, M.SmoothPlastic, "cyl" },
	{ "Starter Needle", V(0.03, 0.15, 0.02), at(-0.47, 0.24, -0.115, 0, 0, -50), FUEL_RED, M.SmoothPlastic },
	run("Starter Cord", V(-0.02, -0.02, -0.2), V(-0.48, -0.13, -0.35), 0.05, WHITE, M.Fabric),
}
function TowerPuzzleThings.starter(model: Model, base: CFrame)
	lay(model, base, STARTER)
end

return TowerPuzzleThings
