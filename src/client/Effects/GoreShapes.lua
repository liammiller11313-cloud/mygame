--!strict
--[[
	GoreShapes — what blood, wounds, cut ends and meat are made of, as lists of shapes.

	Nothing in here makes a part or asks the world anything. A function is handed a
	stream of random numbers (out of the kill's shared seed, so every screen draws
	the same thing) and says which ovals to draw, how big, where in the frame of
	whatever they belong to, in which color and how wet. GorePieces has the parts,
	GoreMarks lays them on the world and GoreWounds on a body.

	── EVERYTHING WET IS AN OVAL ───────────────────────────────────────────────
	A Sphere mesh pressed flat. It can be any oval, it is thickest in the middle and
	it takes the light the way a drop does. The marks before these were Cylinder
	parts, which are always round (their width is the smaller of Y and Z), so the
	stretch they were given never showed, and a flat disc has no shine. No picture
	and no asset id is needed for any of it.

	── THE FIRST ROWS ARE THE SHAPE ────────────────────────────────────────────
	A list comes in the order it can be cut short: a phone draws the first few rows,
	a tablet more, a computer all of them. The numbers are drawn in that order too,
	so what a phone shows is the same splat with less round it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GoreConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.GoreConfig)

local INK = GoreConfig.palette()
local WET = GoreConfig.Blood.Wet
-- A pool is deep, so it is darker than a splat from the start.
local POOL = INK.Fresh:Lerp(INK.Blood, 0.55)
local DAMP = 0.06

local BALL = Enum.MeshType.Sphere
local SLAB = Enum.MeshType.Brick
local ROD = Enum.MeshType.Cylinder -- along its own X

export type Row = {
	mesh: Enum.MeshType,
	size: Vector3,
	at: CFrame, -- in the frame of the thing it belongs to: Y out of the surface, -Z ahead
	color: Color3,
	shine: number,
	-- On the rows of a pool: when this one starts to spread, 0 to 1.
	from: number?,
	-- What LOW, and a palette without it, leave out.
	bone: boolean?,
}

local GoreShapes = {}

GoreShapes.Ink = INK

local function row(mesh: Enum.MeshType, size: Vector3, at: CFrame, color: Color3, shine: number): Row
	return { mesh = mesh, size = size, at = at, color = color, shine = shine }
end

--[[ A frame lying on a surface: Y straight out of it, -Z running `along` it. Anything
     may be asked for, straight into the wall included. ]]
function GoreShapes.lay(position: Vector3, normal: Vector3, along: Vector3): CFrame
	local flat = along - normal * along:Dot(normal)
	if flat.Magnitude < 1e-3 then
		flat = if math.abs(normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis:Cross(normal)
	end
	local back = -flat.Unit
	return CFrame.fromMatrix(position, normal:Cross(back), normal, back)
end

-- ── on the world ────────────────────────────────────────────────────────────

-- How many of a splat's rows each detail draws.
GoreShapes.SplatRows = table.freeze({ 4, 7, 16 })
GoreShapes.PoolRows = table.freeze({ 4, 8, 11 })

--[[
	A splat. `size` is how wide its wet middle is, and `power` how hard it was thrown,
	0 for a drip and 1 for a blast: the harder, the longer, and the more of it lies
	ahead in drops, each smaller, longer and further out than the last.

	`spread` is how far round the drops fan, in radians. Blood that comes in flat goes
	on the way it was going; blood that hits a wall head-on goes everywhere.
]]
function GoreShapes.splat(rng: Random, size: number, power: number, spread: number, detail: number): { Row }
	local rows: { Row } = {}
	local long = size * (1 + 0.7 * power)
	local lift = 0.012

	local function wet(x: number, z: number, wide: number, deep: number, turn: number, thick: number)
		lift += 0.0015
		table.insert(
			rows,
			row(
				BALL,
				Vector3.new(wide, thick, deep),
				CFrame.new(x, lift, z) * CFrame.Angles(0, turn, 0),
				INK.Fresh,
				WET
			)
		)
	end
	-- A lobe breaks the outline: without them it is an egg.
	local function lobe(index: number)
		local side = if index % 2 == 0 then 1 else -1
		local wide = rng:NextNumber(0.3, 0.62) * size
		wet(
			side * size * rng:NextNumber(0.28, 0.46),
			long * rng:NextNumber(-0.34, 0.3),
			wide,
			wide * rng:NextNumber(1, 1.7),
			side * rng:NextNumber(0.1, 0.7),
			0.07
		)
	end
	local function drop(index: number)
		local fan = rng:NextNumber(-spread, spread)
		local far = long * (0.5 + 0.17 * index * (0.45 + power)) * rng:NextNumber(0.7, 1.3)
		local wide = size * rng:NextNumber(0.07, 0.24) * (1 - 0.055 * index)
		wet(
			math.sin(fan) * far,
			-math.cos(fan) * far,
			math.max(wide, 0.05),
			math.max(wide, 0.05) * (1.4 + 2.4 * power),
			-fan,
			0.05
		)
	end

	wet(0, 0, size, long, rng:NextNumber(-0.2, 0.2), 0.08)
	lobe(1)
	drop(1)
	drop(2)
	if detail > 1 then
		lobe(2)
		drop(3)
		drop(4)
	end
	if detail > 2 then
		lobe(3)
		for index = 5, 12 do
			drop(index)
		end
	end
	return rows
end

--[[ Blood running down a wall: a thread that gets thinner on its way, and the bead that
     pulls it, a little wider than the thread is by then. (One nearly twice as wide as the
     whole thread made a spoon of it.) How long both are and where, `grown` of the way (0 to
     1) down `length`, in a frame at its top with -Z straight down. `under` is how far the
     thread goes on up, beneath the splat it comes out of. ]]
function GoreShapes.run(
	length: number,
	width: number,
	grown: number,
	under: number
): (Vector3, CFrame, Vector3, CFrame)
	local long = math.max(length * grown, width)
	local up = math.min(under, long * 0.6)
	local whole = long + up
	local half = math.clamp(whole * 0.1, width, width * 4)
	return Vector3.new(width, 0.035, whole),
		CFrame.new(0, 0, up - whole / 2),
		Vector3.new(width * 1.2, 0.055, half * 1.9),
		CFrame.new(0, 0, half - long)
end

GoreShapes.RunColor = INK.Fresh
GoreShapes.PoolColor = POOL

--[[ A pool: a middle, and lobes round it that each start to spread at a moment of
     their own (`from`). The rows are where it all is in the end. ]]
function GoreShapes.pool(rng: Random, size: number, detail: number, color: Color3?, shine: number?): { Row }
	local rows: { Row } = {}
	local lift = 0.01
	local function lobe(x: number, z: number, wide: number, deep: number, turn: number, from: number)
		lift += 0.0015
		local made = row(
			BALL,
			Vector3.new(wide, 0.07, deep),
			CFrame.new(x, lift, z) * CFrame.Angles(0, turn, 0),
			color or POOL,
			shine or WET
		)
		made.from = from
		table.insert(rows, made)
	end

	lobe(0, 0, size * 0.72, size * 0.86, 0, 0)
	local around = if detail > 2 then 7 elseif detail > 1 then 5 else 3
	for index = 1, around do
		local angle = (index + rng:NextNumber(-0.3, 0.3)) / around * math.pi * 2
		local far = size * rng:NextNumber(0.24, 0.4)
		local wide = size * rng:NextNumber(0.26, 0.5)
		lobe(
			math.sin(angle) * far,
			math.cos(angle) * far,
			wide,
			wide * rng:NextNumber(1, 1.5),
			angle,
			rng:NextNumber(0.05, 0.35)
		)
	end
	-- And drops that never ran in.
	if detail > 1 then
		for _ = 1, detail do
			local angle = rng:NextNumber(0, math.pi * 2)
			local far = size * rng:NextNumber(0.55, 0.72)
			local wide = size * rng:NextNumber(0.05, 0.1)
			lobe(math.sin(angle) * far, math.cos(angle) * far, wide, wide * 1.3, angle, 0.4)
		end
	end
	return rows
end

-- ── on a body ───────────────────────────────────────────────────────────────

--[[ The way "down" runs across the skin a frame lies on, as a turn about its Y that
     points -Z there; nil on skin that faces straight up or down. ]]
local function runs(down: Vector3?): CFrame?
	if not down then
		return nil
	end
	local flat = Vector3.new(down.X, 0, down.Z)
	if flat.Magnitude < 0.3 then
		return nil
	end
	return CFrame.Angles(0, math.atan2(-flat.X, -flat.Z), 0)
end

--[[ How many of a wound's rows one mark holds, on each detail. The rows come in the order
     that matters, so a phone's hole is a stain and a hole, and the same ones. ]]
GoreShapes.WoundRows = table.freeze({ 2, 3, 5 })

--[[ The blood soaked into the cloth round a hole: one oval of a few that each lie off to a
     side of it. A single round one with the hole in its middle was a button. ]]
local function soaked(rng: Random, wide: number, off: number, angle: number, lift: number): Row
	local turn = angle + rng:NextNumber(-0.6, 0.6)
	return row(
		BALL,
		Vector3.new(wide, 0.02, wide * rng:NextNumber(1.15, 1.6)),
		CFrame.new(math.sin(angle) * off, lift, math.cos(angle) * off) * CFrame.Angles(0, turn, 0),
		INK.Soaked,
		0.03
	)
end

--[[ What has run out of a hole, `down` across the skin when there is such a way. As flat as
     the stain it lies on: a wet spot that stood out from the skin was a red bead. ]]
local function trickle(rng: Random, wide: number, long: number, way: CFrame?): Row
	return row(
		BALL,
		Vector3.new(wide, 0.02, long),
		(way or CFrame.Angles(0, rng:NextNumber(0, 6), 0))
			* CFrame.new(rng:NextNumber(-0.4, 0.4) * wide, 0.0055, -long * 0.48),
		INK.Blood,
		WET
	)
end

--[[ A bullet's way in: a small dark hole in a stain, a wet edge to it, and what ran out of
     it toward `down` (in the frame's own space). Dark first: a bright ring round a dark
     spot reads as an eye. ]]
function GoreShapes.hole(rng: Random, size: number, down: Vector3?): { Row }
	local turn = rng:NextNumber(0, 6)
	local way = runs(down)
	local rows = {
		soaked(rng, size * rng:NextNumber(0.66, 0.8), size * rng:NextNumber(0.1, 0.2), turn, 0),
		row(
			BALL,
			Vector3.new(size * 0.34, 0.024, size * 0.42),
			CFrame.new(0, 0.0075, 0) * CFrame.Angles(0, turn, 0),
			INK.Hole,
			0
		),
		soaked(rng, size * rng:NextNumber(0.5, 0.66), size * rng:NextNumber(0.2, 0.32), turn + 2.4, 0.0015),
	}
	if way then
		table.insert(rows, trickle(rng, size * 0.15, size * rng:NextNumber(1.6, 3.6), way))
	else
		table.insert(rows, soaked(rng, size * 0.5, size * 0.3, turn + 4.3, 0.003))
	end
	-- Over the lower edge of the hole, where the trickle starts.
	table.insert(
		rows,
		row(
			BALL,
			Vector3.new(size * 0.17, 0.014, size * 0.3),
			(way or CFrame.Angles(0, turn, 0))
				* CFrame.new(size * rng:NextNumber(-0.1, 0.1), 0.0125, -size * 0.2)
				* CFrame.Angles(0, rng:NextNumber(-0.7, 0.7), 0),
			INK.Fresh:Lerp(INK.Blood, 0.4),
			WET
		)
	)
	return rows
end

--[[ What a shotgun, or a bomb, leaves: a soaked patch with `count` holes in it, close
     enough together to be one shot, and what runs out of two of them. ]]
function GoreShapes.pellets(rng: Random, size: number, count: number, down: Vector3?): { Row }
	local turn = rng:NextNumber(0, 6)
	local way = runs(down)
	local rows = { soaked(rng, 0.62, 0.06, turn, 0) }
	local holes: { CFrame } = {}
	for index = 1, count do
		local angle = turn + index / count * math.pi * 2 + rng:NextNumber(-0.5, 0.5)
		local far = if index == 2 then 0.04 else rng:NextNumber(0.16, 0.34)
		local wide = size * rng:NextNumber(0.34, 0.56)
		holes[index] = CFrame.new(math.sin(angle) * far, 0, math.cos(angle) * far)
		table.insert(
			rows,
			row(
				BALL,
				Vector3.new(wide, 0.024, wide * rng:NextNumber(1.1, 1.5)),
				holes[index] * CFrame.new(0, 0.0075, 0) * CFrame.Angles(0, angle, 0),
				INK.Hole,
				0
			)
		)
	end
	table.insert(rows, soaked(rng, 0.46, 0.2, turn + 2.2, 0.0015))
	table.insert(rows, soaked(rng, 0.4, 0.24, turn + 4.4, 0.003))
	for index = 1, 2 do
		local from = holes[math.min(index * 2 - 1, count)]
		local spill = trickle(rng, size * rng:NextNumber(0.16, 0.24), size * rng:NextNumber(1.6, 3.4), way)
		spill.at = from * spill.at
		table.insert(rows, spill)
	end
	return rows
end

-- A blade's: long, narrow and open, along the frame's Z.
function GoreShapes.slash(length: number): { Row }
	return {
		row(BALL, Vector3.new(length * 0.2, 0.02, length * 1.08), CFrame.new(), INK.Soaked, 0.03),
		row(
			BALL,
			Vector3.new(length * 0.1, 0.034, length),
			CFrame.new(0, 0.004, 0) * CFrame.Angles(0, 0.03, 0),
			INK.Fresh,
			WET
		),
		row(
			BALL,
			Vector3.new(length * 0.045, 0.034, length * 0.8),
			CFrame.new(0, 0.01, 0) * CFrame.Angles(0, -0.03, 0),
			INK.Hole,
			0
		),
	}
end

-- A bat's: the skin split over a dark swelling, and no hole.
function GoreShapes.bruise(rng: Random, size: number): { Row }
	local turn = CFrame.Angles(0, rng:NextNumber(0, 3), 0)
	return {
		row(BALL, Vector3.new(size * 1.3, 0.05, size), turn, INK.Soaked, 0.03),
		row(
			BALL,
			Vector3.new(size * 0.55, 0.06, size * 0.4),
			turn * CFrame.new(size * 0.1, 0.004, 0),
			INK.Deep,
			DAMP
		),
		row(
			BALL,
			Vector3.new(size * 0.13, 0.05, size * 0.46),
			turn * CFrame.new(size * 0.08, 0.014, 0) * CFrame.Angles(0, 0.6, 0),
			INK.Fresh:Lerp(INK.Blood, 0.4),
			WET
		),
	}
end

--[[ How a cut end is shaped. x and z are how wide and deep the limb is there. ]]
export type Cut = {
	x: number,
	z: number,
	--[[ A neck, and anything else that is not a block. Its dark plug is wider than the
	     limb and deep, because an owner's mesh limb is a shell that is open where it was
	     joined, and the plug is what fills the opening. ]]
	round: boolean,
	shell: boolean,
	torn: boolean,
	skin: Color3?,
}

--[[ How many of a cut end's rows each detail draws: the plate, the flesh and its middle,
     the bone; then the ragged edge and the threads. ]]
GoreShapes.CutRows = table.freeze({ 3, 4, 17 })

--[[ What a blade leaves: flat. Flesh from edge to edge in darker bundles, the bone cut level
     with it, and a little blood over the rim. ]]
local function sliced(rng: Random, shape: Cut, scale: number, detail: number): { Row }
	local x, z = shape.x, shape.z
	local rows: { Row } = {}
	local plump = if shape.shell then 0.4 else 0.1
	if shape.round or shape.shell then
		table.insert(
			rows,
			row(BALL, Vector3.new(x * 1.1, 0.08 * scale, z * 1.06), CFrame.new(0, 0.01, 0), INK.Soaked, 0.03)
		)
	else
		table.insert(
			rows,
			row(SLAB, Vector3.new(x * 0.98, 0.05, z * 0.98), CFrame.new(0, 0.01, 0), INK.Soaked, 0.03)
		)
	end
	table.insert(
		rows,
		row(BALL, Vector3.new(x * 0.98, plump * scale, z * 0.96), CFrame.new(0, 0.02, 0), INK.Meat, WET)
	)
	table.insert(
		rows,
		row(
			BALL,
			Vector3.new(x * 0.6, (plump + 0.03) * scale, z * 0.44),
			CFrame.new(-x * 0.14, 0.022, z * 0.14) * CFrame.Angles(0, rng:NextNumber(0.2, 0.9), 0),
			INK.Deep,
			DAMP
		)
	)
	if detail > 1 then
		local bone = row(
			ROD,
			Vector3.new((plump + 0.06) * scale, math.min(x, z * 1.3) * 0.24, math.min(x, z * 1.3) * 0.24),
			CFrame.new(x * 0.08, 0.02, -z * 0.06) * CFrame.Angles(0, 0, math.rad(90)),
			INK.BoneColor:Lerp(INK.Fat, 0.25),
			0
		)
		bone.bone = true
		table.insert(rows, bone)
	end
	if detail > 2 then
		for index = 1, 4 do
			local angle = index / 4 * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
			table.insert(
				rows,
				row(
					BALL,
					Vector3.new(
						x * rng:NextNumber(0.2, 0.34),
						(plump + 0.036) * scale,
						z * rng:NextNumber(0.12, 0.2)
					),
					CFrame.new(math.sin(angle) * x * 0.29, 0.022, math.cos(angle) * z * 0.29)
						* CFrame.Angles(0, angle, 0),
					if index % 2 == 0 then INK.Deep else INK.Blood,
					WET
				)
			)
		end
		for index = 1, 3 do
			local angle = rng:NextNumber(0, math.pi * 2)
			table.insert(
				rows,
				row(
					BALL,
					Vector3.new(x * rng:NextNumber(0.1, 0.18), 0.12 * scale, z * rng:NextNumber(0.2, 0.34)),
					CFrame.Angles(0, angle, 0)
						* CFrame.new(0, 0.02, -0.44 * z)
						* CFrame.Angles(0, 0, 0.1 * index),
					INK.Fresh,
					WET
				)
			)
		end
	end
	return rows
end

--[[
	A cut end, looking out along the frame's Y. The limb's own end stays where it is, so
	nothing shows inside it: this is what sits on it.

	A blade's cut is flat and clean; anything else tears, and the edge is flaps of skin
	and flesh in turn with a few threads hanging out of the middle.
]]
function GoreShapes.cut(rng: Random, shape: Cut, detail: number): { Row }
	local x, z = shape.x, shape.z
	-- Everything about it grows with the limb: a Tank's shoulder is not a wrist.
	local scale = math.clamp(math.min(x, z) / 0.95, 0.4, 4)
	local rows: { Row } = {}

	if not shape.torn then
		return sliced(rng, shape, scale, detail)
	end
	if shape.round or shape.shell then
		table.insert(
			rows,
			row(BALL, Vector3.new(x * 1.16, 0.06 * scale, z * 1.1), CFrame.new(0, 0.01, 0), INK.Soaked, 0.03)
		)
	else
		table.insert(
			rows,
			row(SLAB, Vector3.new(x * 0.97, 0.05, z * 0.97), CFrame.new(0, 0.01, 0), INK.Soaked, 0.03)
		)
	end
	local fill = if shape.shell then 1.04 else 0.84
	table.insert(
		rows,
		row(
			BALL,
			Vector3.new(x * fill, (if shape.shell then 0.5 else 0.3) * scale, z * fill),
			CFrame.new(0, 0.03 * scale, 0),
			INK.Deep,
			DAMP
		)
	)
	table.insert(
		rows,
		row(
			BALL,
			Vector3.new(x * 0.56, 0.36 * scale, z * 0.6),
			CFrame.new(-x * 0.12, 0.06 * scale, z * 0.08) * CFrame.Angles(0, 0.4, 0.12),
			INK.Meat,
			WET
		)
	)
	if detail > 1 then
		local bone = row(
			ROD,
			Vector3.new(0.52 * scale, x * 0.22, x * 0.22),
			CFrame.new(x * 0.1, 0.1 * scale, -z * 0.05)
				* CFrame.Angles(rng:NextNumber(-0.2, 0.2), 0, math.rad(90 + rng:NextNumber(-14, 14))),
			INK.BoneColor,
			0
		)
		bone.bone = true
		table.insert(rows, bone)
	end
	if detail > 2 then
		for index = 1, 9 do
			local angle = index / 9 * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
			local flap = CFrame.Angles(0, angle, 0)
				* CFrame.new(0, 0.05 * scale, -0.42 * z)
				* CFrame.Angles(math.rad(rng:NextNumber(10, 60)), 0, rng:NextNumber(-0.3, 0.3))
			table.insert(
				rows,
				row(
					BALL,
					Vector3.new(x * rng:NextNumber(0.11, 0.24), 0.06 * scale, z * rng:NextNumber(0.24, 0.52)),
					flap,
					if shape.skin and index % 2 == 0 then shape.skin:Lerp(INK.Blood, 0.35) else INK.Blood,
					WET
				)
			)
		end
		for _ = 1, 4 do
			local thread = CFrame.new(
				x * rng:NextNumber(-0.3, 0.3),
				0.16 * scale,
				z * rng:NextNumber(-0.3, 0.3)
			) * CFrame.Angles(math.rad(rng:NextNumber(50, 120)), rng:NextNumber(0, 6), 0)
			table.insert(
				rows,
				row(
					BALL,
					Vector3.new(0.05, 0.05, rng:NextNumber(0.24, 0.46)) * scale,
					thread,
					INK.Meat:Lerp(INK.Fat, rng:NextNumber(0, 0.5)),
					WET
				)
			)
		end
	end
	return rows
end

--[[ One loose piece, round its own middle: a torn lump, a strip, or a splinter of bone
     with some meat still on it. The first row is the one that falls and lands. ]]
function GoreShapes.meat(rng: Random, size: number, detail: number, bone: boolean): { Row }
	local tint = INK.Meat:Lerp(INK.Deep, rng:NextNumber(0, 0.7))
	local rows: { Row } = {}
	if bone and rng:NextNumber() < GoreConfig.Gibs.BoneShare then
		local pale = INK.BoneColor:Lerp(INK.Blood, rng:NextNumber(0.05, 0.3))
		local stick = row(ROD, Vector3.new(size * 1.1, size * 0.13, size * 0.13), CFrame.new(), pale, 0)
		stick.bone = true
		table.insert(rows, stick)
		if detail > 1 then
			table.insert(
				rows,
				row(
					BALL,
					Vector3.new(size * 0.62, size * 0.3, size * 0.34),
					CFrame.new(size * -0.2, 0, 0) * CFrame.Angles(0, 0.3, 0),
					tint,
					WET
				)
			)
		end
	elseif rng:NextNumber() < 0.42 then
		table.insert(
			rows,
			row(BALL, Vector3.new(size * 1.3, size * 0.2, size * 0.36), CFrame.new(), tint, WET)
		)
		if detail > 1 then
			table.insert(
				rows,
				row(
					BALL,
					Vector3.new(size * 0.9, size * 0.18, size * 0.26),
					CFrame.new(size * 0.62, -size * 0.02, size * 0.16) * CFrame.Angles(0, -0.7, -0.1),
					INK.Blood,
					WET
				)
			)
		end
	else
		table.insert(rows, row(BALL, Vector3.new(size, size * 0.5, size * 0.72), CFrame.new(), tint, WET))
		if detail > 1 then
			table.insert(
				rows,
				row(
					BALL,
					Vector3.new(size * 0.7, size * 0.42, size * 0.5),
					CFrame.new(size * 0.24, size * 0.05, size * 0.2) * CFrame.Angles(0.4, 0.9, 0.2),
					INK.Deep,
					WET
				)
			)
		end
		if detail > 2 then
			table.insert(
				rows,
				row(
					BALL,
					Vector3.new(size * 0.62, size * 0.12, size * 0.16),
					CFrame.new(-size * 0.1, size * 0.2, -size * 0.06) * CFrame.Angles(0.1, 0.5, 0.18),
					INK.Fat,
					DAMP
				)
			)
		end
	end
	return rows
end

return GoreShapes
