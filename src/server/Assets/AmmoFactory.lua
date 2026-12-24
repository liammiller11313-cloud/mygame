--!nonstrict
--[[
	AmmoFactory — builds the casings, magazines and pickups from real dimensions.

	Rather than shipping a list of models for someone to make, this builds them.
	Every cartridge below is proportioned from its actual case drawing — a 5.56
	really is a slender bottleneck next to a 7.62, a .357 case really is that long
	and thin next to a .45, and a 12 gauge hull really is that fat. Those relative
	proportions are the entire reason a player can tell at a glance which gun just
	fired without reading anything.

	── SCALE ────────────────────────────────────────────────────────────────────
	Not literal. A stud is roughly 28cm, so a real 9mm case is 0.068 studs long —
	about three pixels at arm's length, and invisible the moment it leaves the
	frame. Everything is built into the bounding box AmmoConfig already declares,
	which runs roughly 1.3-1.6x life size. The PROPORTIONS inside that box are
	accurate; the box itself is sized to be seen.

	── IT ONLY EVER FILLS GAPS ──────────────────────────────────────────────────
	Anything already sitting in ReplicatedStorage.Assets.Ammo is left completely
	alone. Drop a hand-made `Mag_AK` in and it wins; delete it and this one comes
	back. That is the same contract as every other asset in the game.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AmmoConfig = require(Shared.Config.AmmoConfig)
local Registry = require(Shared.Util.Registry)

local TinyWally = require(script.Parent.TinyWally)

local AmmoFactory = {}

-- ── palette ─────────────────────────────────────────────────────────────────
--[[ What a body is made of comes out of AmmoConfig, so a stand-in and a supplied
     model that follows the config's colour are the same object at a glance. These
     are everything else: the metals, and the paint and print on them. ]]
local BRASS = Color3.fromRGB(196, 156, 74)
local BRASS_DARK = Color3.fromRGB(150, 116, 52)
local NICKEL = Color3.fromRGB(196, 198, 202)
local COPPER = Color3.fromRGB(172, 108, 60)
local HULL_RED = Color3.fromRGB(146, 32, 28)
local STEEL = Color3.fromRGB(48, 48, 52)
--[[ Steel where the finish has worn off: the lips, a rib, the edge of a floor
     plate. The bodies are near black, and this is the line that shows their shape
     in a dark room. ]]
local WORN = Color3.fromRGB(112, 114, 120)
local ALUMINIUM = Color3.fromRGB(176, 179, 184)
local RUBBER = Color3.fromRGB(30, 30, 32)
-- The inside of a fired case, seen down its open mouth.
local BORE = Color3.fromRGB(20, 18, 17)
local OLIVE_DARK = Color3.fromRGB(66, 72, 48)
-- The propellant tube on the rocket's tail is waxed card, not metal.
local KRAFT = Color3.fromRGB(150, 122, 80)
local BAND_YELLOW = Color3.fromRGB(206, 164, 44)
local PRINT_WHITE = Color3.fromRGB(228, 226, 216)
local PRINT_BLACK = Color3.fromRGB(26, 26, 24)
local CAN_GREEN = Color3.fromRGB(72, 82, 56)
local CARDBOARD = Color3.fromRGB(150, 120, 84)

-- ── primitives ──────────────────────────────────────────────────────────────

local function newPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

--[[
	A cylinder whose axis runs along the model's Z.

	Roblox's cylinder primitive puts its flat faces on the X faces, so a cylinder
	"pointing forward" is a part sized (length, diameter, diameter) rotated a
	quarter turn about Y. Getting this wrong is why hand-built casings so often
	come out as discs.
]]
local function cylinderZ(
	parent: Instance,
	name: string,
	length: number,
	diameter: number,
	z: number,
	color: Color3,
	material: Enum.Material
): BasePart
	local part = newPart(
		parent,
		name,
		Vector3.new(length, diameter, diameter),
		CFrame.new(0, 0, z) * CFrame.Angles(0, math.pi / 2, 0),
		color,
		material
	)
	part.Shape = Enum.PartType.Cylinder
	return part
end

--[[
	An ellipsoid filling `size`.

	A Ball part is only ever round, and a nose cone, a bullet or a warhead is not:
	it is longer than it is wide. A Sphere mesh takes the shape of its part's Size,
	which is still the box round it, so nothing that measures the part is misled.

	In SmoothPlastic, whatever it is part of: a part's Material may not show on a
	mesh like this one, so an oval asks for nothing but its colour.
]]
local function newOval(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): BasePart
	local part = newPart(parent, name, size, cf, color, Enum.Material.SmoothPlastic)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

--[[ One line of print on `face` of a part: its middle `share` of the way across
     and `high` of the way up. Lit by the world, because it is ink. ]]
local function print_(
	part: BasePart,
	face: Enum.NormalId,
	text: string,
	color: Color3,
	share: number,
	high: number
)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Print"
	gui.Face = face
	gui.LightInfluence = 1
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 1500
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(share, high)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.Parent = gui
	gui.Parent = part
end

local function newBox(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
): BasePart
	return newPart(parent, name, size, cf, color, material)
end

--[[ Wraps a set of parts into a Model, welds them to one of them, and makes that
     the PrimaryPart. Everything downstream — the brass pool, the magazine drop,
     the floor pickup — treats a model as one rigid body, so the welds have to
     exist before it is ever unanchored.

     The one is `core` when a builder names it, else the largest. It is the piece
     that collides with the floor and the one whose own axes the model is laid out
     by, so a builder whose largest piece is turned some odd way names another. ]]
local function finish(model: Model, core: BasePart?): Model
	local root: BasePart? = core
	local bestVolume = -1
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and not core then
			local volume = part.Size.X * part.Size.Y * part.Size.Z
			if volume > bestVolume then
				bestVolume = volume
				root = part
			end
		end
	end
	if not root then
		return model
	end

	model.PrimaryPart = root
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			--[[ Belt and braces, and one line. Every caller does reach here with
			     an unanchored model today -- AmmoFactory builds its own parts and
			     CarryVisualService tames before it places -- but that is a
			     contract held three functions away and written down nowhere. An
			     anchored part silently ignores the weld below, so the invariant
			     belongs where the weld is made. audit.py check 39 agrees. ]]
			part.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = root
		end
	end
	return model
end

-- ── casings ─────────────────────────────────────────────────────────────────

--[[
	A straight-walled pistol case: 9mm, .45 ACP, .357.

	`rimRatio` is how far the rim stands proud of the case wall. A .357 is a
	rimmed revolver cartridge and its rim is obvious; an autoloader's is no wider
	than the case, and what shows is the groove cut in front of it.
]]
local function buildStraightCase(name: string, box: Vector3, rimRatio: number, brass: Color3): Model
	local model = Instance.new("Model")
	model.Name = name

	local length = box.Z
	local diameter = box.X
	local metal = Enum.Material.Metal

	cylinderZ(model, "Case", length * 0.88, diameter * 0.94, -length * 0.06, brass, metal)
	-- The rim and its groove at the base (+Z is toward the shooter).
	cylinderZ(model, "Groove", length * 0.06, diameter * 0.82, length * 0.41, brass:Lerp(BORE, 0.35), metal)
	cylinderZ(model, "Rim", length * 0.07, diameter * rimRatio, length * 0.465, brass, metal)
	-- The primer, a shade darker so the base end reads as the base end.
	cylinderZ(model, "Primer", length * 0.03, diameter * 0.36, length * 0.49, BRASS_DARK, metal)
	--[[ And the other end is a hole. A fired case is empty, and one that is solid
	     at both ends is a rod. ]]
	cylinderZ(
		model,
		"Mouth",
		length * 0.03,
		diameter * 0.76,
		-length * 0.49,
		BORE,
		Enum.Material.SmoothPlastic
	)

	return finish(model)
end

--[[
	A bottleneck rifle case: 5.56 and 7.62.

	Three stages — body, shoulder, neck — because a real bottleneck is exactly
	that. The shoulder is an oval half sunk in the end of the body, so the taper
	is a curve and not a step. `neckRatio` is neck diameter over base diameter:
	0.67 for 5.56, 0.76 for 7.62x39, which is why the 5.56 looks so much more
	sharply waisted.

	The base is the end the shooter sees as it leaves the gun, so what is left of the
	five parts a case may have goes there: the groove, as a dark line round it, and
	the primer.
]]
local function buildBottleneckCase(name: string, box: Vector3, neckRatio: number, bodyFraction: number): Model
	local model = Instance.new("Model")
	local length = box.Z
	local diameter = box.X
	model.Name = name

	local bodyLength = length * bodyFraction
	local bodyZ = length * 0.5 - bodyLength * 0.5
	local front = length * 0.5 - bodyLength -- where the body ends and the shoulder begins
	local neckLength = front + length * 0.5
	local metal = Enum.Material.Metal

	cylinderZ(model, "Case", bodyLength, diameter * 0.96, bodyZ, BRASS, metal)
	newOval(
		model,
		"Shoulder",
		Vector3.new(diameter * 0.96, diameter * 0.96, length * 0.24),
		CFrame.new(0, 0, front),
		BRASS
	)
	cylinderZ(model, "Neck", neckLength, diameter * neckRatio, front - neckLength * 0.5, BRASS, metal)
	cylinderZ(
		model,
		"Groove",
		length * 0.045,
		diameter * 0.985,
		length * 0.445,
		BRASS_DARK:Lerp(BORE, 0.35),
		metal
	)
	cylinderZ(model, "Primer", length * 0.02, diameter * 0.34, length * 0.495, BRASS_DARK, metal)

	return finish(model)
end

--[[
	A shell: a plastic hull on a brass head, for the shotguns and, fatter, for the
	flare gun. The most recognisable piece of ammunition in any game, so it gets
	its own builder.

	`printed` is what separates the pair. A live round has its words on it and a
	folded mouth, because it is what the hand carries to the port; a fired one has
	no use for either, and is open and black where the fold was.
]]
local function buildShell(name: string, box: Vector3, hull: Color3, printed: { [string]: any }?): Model
	local model = Instance.new("Model")
	model.Name = name

	local length = box.Z
	local diameter = box.X
	local metal, plastic = Enum.Material.Metal, Enum.Material.Plastic

	local headFrom = length * 0.24
	-- The rim is the widest thing on a shell: it is what the gun pulls it out by.
	cylinderZ(model, "Rim", length * 0.05, diameter, length * 0.475, BRASS, metal)
	cylinderZ(
		model,
		"Head",
		length * 0.46 - headFrom,
		diameter * 0.95,
		(length * 0.46 + headFrom) * 0.5,
		BRASS,
		metal
	)
	cylinderZ(model, "Primer", length * 0.02, diameter * 0.32, length * 0.495, NICKEL, metal)

	if not printed then
		cylinderZ(
			model,
			"Hull",
			headFrom + length * 0.5,
			diameter * 0.91,
			(headFrom - length * 0.5) * 0.5,
			hull,
			plastic
		)
		cylinderZ(
			model,
			"Mouth",
			length * 0.02,
			diameter * 0.78,
			-length * 0.495,
			BORE,
			Enum.Material.SmoothPlastic
		)
		return finish(model)
	end

	local shoulder = -length * 0.45
	local body = cylinderZ(
		model,
		"Hull",
		headFrom - shoulder,
		diameter * 0.91,
		(headFrom + shoulder) * 0.5,
		hull,
		plastic
	)
	--[[ The mouth: the hull rolls over at the end, which is the oval, and its folds
	     meet in a flat star, which is the disc in the middle of it. ]]
	newOval(
		model,
		"Roll",
		Vector3.new(diameter * 0.91, diameter * 0.91, length * 0.11),
		CFrame.new(0, 0, shoulder),
		hull
	)
	local crimp = cylinderZ(
		model,
		"Crimp",
		length * 0.04,
		diameter * 0.68,
		-length * 0.48,
		hull:Lerp(PRINT_BLACK, 0.18),
		plastic
	)
	-- The front end of a cylinder laid along -Z is its own +X.
	local star = Instance.new("SurfaceGui")
	star.Name = "Folds"
	star.Face = Enum.NormalId.Right
	star.LightInfluence = 1
	star.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	star.CanvasSize = Vector2.new(100, 100)
	for index = 0, 2 do
		local fold = Instance.new("Frame")
		fold.AnchorPoint = Vector2.new(0.5, 0.5)
		fold.Position = UDim2.fromScale(0.5, 0.5)
		fold.Size = UDim2.fromScale(0.86, 0.06)
		fold.Rotation = index * 60 + 30
		fold.BackgroundColor3 = hull:Lerp(PRINT_BLACK, 0.7)
		fold.BorderSizePixel = 0
		fold.Parent = star
	end
	star.Parent = crimp

	-- A Cylinder's own -Z side is the shell's left, which is the side the hand shows the player.
	print_(body, Enum.NormalId.Front, printed.text, printed.color, 0.78, 0.3)

	return finish(model)
end

-- ── the rocket ──────────────────────────────────────────────────────────────

--[[
	A PG-7, the round an RPG-7 fires: a fat warhead with a long nose, a thin motor
	behind it, and a thinner propellant tube with the fins folded along it.

	Built rather than left to the block fallback because this is the one round in
	the game a player looks at for four seconds at arm's length — the launcher's
	whole reload is this object going down a tube. The nose and the back of the
	warhead are ovals, which is what makes it a warhead and not a stack of discs.

	Everything along its length is a share of the box AmmoConfig gives it. Front to
	back: name, length, width, where its middle is.
]]
local function buildRocket(name: string, box: Vector3, olive: Color3): Model
	local model = Instance.new("Model")
	model.Name = name

	local calibre = box.X
	local length = box.Z
	local metal = Enum.Material.Metal
	-- The warhead is ovals and rings of one paint, so the rings are in what the ovals are in.
	local paint = Enum.Material.SmoothPlastic

	local function oval(label: string, long: number, wide: number, at: number): BasePart
		return newOval(
			model,
			label,
			Vector3.new(calibre * wide, calibre * wide, length * long),
			CFrame.new(0, 0, length * at),
			olive
		)
	end
	local function ring(
		label: string,
		long: number,
		wide: number,
		at: number,
		color: Color3,
		material: Enum.Material
	): BasePart
		return cylinderZ(model, label, length * long, calibre * wide, length * at, color, material)
	end

	ring("Fuse Tip", 0.05, 0.13, -0.475, ALUMINIUM, metal)
	ring("Fuse", 0.05, 0.22, -0.43, STEEL, metal)
	--[[ Two ovals make the nose, there being no cone to build with. These sizes are the
	     pair whose outline, from the fuse to the belt, turns least where the one gives
	     way to the other (under ten degrees): a sharper turn is a step anybody sees. ]]
	oval("Nose", 0.425, 0.775, -0.2)
	oval("Shoulder", 0.489, 0.945, -0.154)
	-- The core, which the rest is welded to: the round is laid out on this piece's own axes.
	local warhead = oval("Warhead", 0.4, 0.97, -0.11)
	local belt = ring("Belt", 0.13, 0.985, -0.12, olive, paint)
	ring("Band", 0.02, 1, -0.045, BAND_YELLOW, paint)
	ring("Neck", 0.09, 0.5, 0.075, olive, paint)
	ring("Motor", 0.21, 0.37, 0.2, OLIVE_DARK, metal)
	ring("Nozzles", 0.03, 0.46, 0.15, STEEL, metal)
	ring("Hinge", 0.035, 0.44, 0.305, STEEL, metal)
	ring("Propellant", 0.19, 0.29, 0.385, KRAFT, Enum.Material.Cardboard)
	ring("Tail", 0.02, 0.38, 0.485, STEEL, metal)
	ring("Primer", 0.02, 0.15, 0.49, BRASS, metal)

	-- Four blades hinged at the front and lying back along the tube, not quite flat to it.
	for index = 0, 3 do
		local bearing = math.rad(45 + index * 90)
		newBox(
			model,
			"Fin" .. index,
			Vector3.new(calibre * 0.05, calibre * 0.15, length * 0.16),
			CFrame.Angles(0, 0, bearing)
				* CFrame.new(0, calibre * 0.215, length * 0.392)
				* CFrame.Angles(math.rad(-6), 0, 0),
			WORN,
			metal
		)
	end

	--[[ Turned about its own length so the words face up and to the left: the hand
	     holds the round on that side of the gun, and the player looks down at it. ]]
	belt.CFrame *= CFrame.Angles(math.rad(50), 0, 0)
	print_(belt, Enum.NormalId.Front, "PG-7V", PRINT_BLACK, 0.92, 0.2)

	return finish(model, warhead)
end

-- ── magazines ───────────────────────────────────────────────────────────────

--[[ What one family of box magazine looks like: how its body bends and what is
     pressed into it. Lengths are shares of its height, places are shares of it
     from the middle. ]]
type BoxLook = {
	pieces: number, -- how many the bending part is made of
	bend: number, -- how far they turn between them, in degrees
	straight: number, -- how much of the body, from the top, is straight before that
	ribs: { number }, -- ribs down the length of both sides, by where they are front to back
	round: boolean, -- a front edge rolled round, as a single stack's is
	holes: number, -- rounds seen through witness holes down the back
	floor: Color3, -- the floor plate, and how far its toe sticks out in front
	toe: number,
	lugs: { number }, -- the catches at the top: -1 on the front edge, 1 on the back
	nose: number, -- how much of the top round is bullet
}

--[[
	A box magazine: body, floor plate, feed lips, and the top round between them.

	It is deep and thin. X is front to back, with the front at -X, which is the way
	the rounds lie in it; Z is side to side. That is how AmmoConfig's sizes read (an
	AK's is 0.17 one way and 0.13 the other), and it is what puts the curve on the
	broad side, where a player sees it.

	The curve is the whole visual difference between a STANAG and an AK magazine at
	a glance, so it is a curve: enough pieces, each hung off the back edge of the
	one above, that the edge has no corner in it anybody can see. Each piece is a
	hair wider than the one above it, so no two sides lie in one plane.
]]
local function buildBoxMagazine(name: string, row: any, look: BoxLook): Model
	local model = Instance.new("Model")
	model.Name = name

	local box: Vector3 = row.size
	local color: Color3, material: Enum.Material = row.color, row.material
	local tall = box.Y
	local deep = box.X * 0.92
	local wide = box.Z * 0.82
	local metal = Enum.Material.Metal

	local plate = tall * 0.05
	local lips = tall * 0.055
	local height = tall - plate - lips
	local straight = height * look.straight

	--[[ Down the back edge from the top: each piece starts where the last one ended
	     and leans `lean` degrees further forward. What is pressed into the body is
	     hung on each piece in turn, so a rib follows the bend. ]]
	local rolled = if look.round then wide * 0.5 else 0
	-- Well worn: on a body this dark a rib a shade lighter is black on black from a step away.
	local pressed = color:Lerp(WORN, 0.75)
	local edge = Vector3.new(deep * 0.5, tall * 0.5 - lips, 0)
	local count = 0
	local function piece(long: number, lean: number): BasePart
		count += 1
		local girth = wide + count * box.Z * 0.012
		local turn = CFrame.Angles(0, 0, math.rad(lean))
		local down = -turn.UpVector
		local middle = turn + edge + down * (long * 0.5) - turn.RightVector * (deep * 0.5)
		edge += down * long
		local body = newBox(
			model,
			"Body" .. count,
			Vector3.new(deep - rolled, long, girth),
			middle * CFrame.new(rolled * 0.5, 0, 0),
			color,
			material
		)
		if look.round then
			local front = newPart(
				model,
				"Front" .. count,
				Vector3.new(long * 0.99, girth, girth),
				middle * CFrame.new(rolled - deep * 0.5, 0, 0) * CFrame.Angles(0, 0, math.rad(90)),
				color,
				material
			)
			front.Shape = Enum.PartType.Cylinder
		end
		-- The first piece's start below the lips, so there is a plain collar at the top.
		local collar = long * (if count == 1 then 0.12 else 0.02)
		for _, at in look.ribs do
			newBox(
				model,
				"Rib" .. count,
				Vector3.new(deep * 0.1, long - collar, girth + box.Z * 0.16),
				middle * CFrame.new(deep * at, -collar * 0.5, 0),
				pressed,
				material
			)
		end
		return body
	end

	local top: BasePart? = nil
	local core: BasePart? = nil
	if straight > 0 then
		top = piece(straight, 0)
		core = top
	end
	local last = top
	for index = 1, look.pieces do
		--[[ With no straight part the bend is laid out evenly either side of the
		     middle piece, which stands upright and is the core. ]]
		local share = if straight > 0 then index / look.pieces else (index - 1) / (look.pieces - 1) - 0.5
		last = piece((height - straight) / look.pieces, -look.bend * share)
		if not top then
			top = last
		end
		if not core and share >= 0 then
			core = last
		end
	end

	-- The floor plate, square to whatever the body ends at, and its toe.
	local foot = (last :: BasePart).CFrame
		* CFrame.new(-rolled * 0.5, -(last :: BasePart).Size.Y * 0.5 - plate * 0.5, 0)
	newBox(
		model,
		"Floorplate",
		Vector3.new(box.X * (1 + look.toe), plate, box.Z),
		foot * CFrame.new(-box.X * look.toe * 0.5, 0, 0),
		look.floor,
		material
	)

	local head = (top :: BasePart).CFrame * CFrame.new(-rolled * 0.5, (top :: BasePart).Size.Y * 0.5, 0)
	--[[ Feed lips: the back of the two side walls carried up past the top and worn
	     bright, with the round held between them. ]]
	for _, side in { -1, 1 } do
		newBox(
			model,
			if side < 0 then "LipL" else "LipR",
			Vector3.new(deep * 0.6, lips * 1.2, box.Z * 0.12),
			head * CFrame.new(deep * 0.17, lips * 0.15, side * wide * 0.4),
			color:Lerp(WORN, 0.6),
			metal
		)
	end
	for _, side in look.lugs do
		newBox(
			model,
			"Lug",
			Vector3.new(deep * 0.14, tall * 0.045, wide * 0.55),
			head * CFrame.new(side * deep * 0.54, -tall * 0.05, 0),
			color:Lerp(WORN, 0.6),
			metal
		)
	end

	--[[ The top cartridge. Small, but it is what makes a magazine read as loaded
	     rather than as a black rectangle. It lies front to back with its bullet
	     forward of the lips, where it can be seen. ]]
	local girth = math.min(wide * 0.64, lips * 1.7)
	local case = newPart(
		model,
		"TopRound",
		Vector3.new(deep * (0.96 - look.nose), girth, girth),
		head * CFrame.new(deep * look.nose * 0.5, lips * 0.42, 0),
		BRASS,
		metal
	)
	case.Shape = Enum.PartType.Cylinder
	newOval(
		model,
		"Bullet",
		Vector3.new(deep * look.nose * 2, girth * 0.86, girth * 0.86),
		head * CFrame.new(-deep * (0.48 - look.nose), lips * 0.42, 0),
		COPPER
	)

	for index = 1, look.holes do
		local hole = newPart(
			model,
			"Witness" .. index,
			Vector3.new(wide + box.Z * 0.05, deep * 0.13, deep * 0.13),
			(top :: BasePart).CFrame
				* CFrame.new(deep * 0.22, straight * (0.34 - (index - 1) * 0.17), 0)
				* CFrame.Angles(0, math.rad(90), 0),
			BRASS,
			metal
		)
		hole.Shape = Enum.PartType.Cylinder
	end

	return finish(model, core)
end

--[[
	The PPSh drum: a flat pan with ribs pressed into both faces, a winding key on
	one of them, and a short feed tower. Unmistakable, which is the point — the
	drum is half of what makes the PPSh the PPSh.

	No rotation: a cylinder's axis is already X, and a drum magazine hangs with
	its flat faces to the left and right, exactly as it sits on the gun. Rotating
	it would stand the pan on edge like a wheel. A bar run right through the pan
	stands proud of both faces, so one part is a rib on each.
]]
local function buildDrumMagazine(name: string, row: any): Model
	local model = Instance.new("Model")
	model.Name = name

	local box: Vector3 = row.size
	local color: Color3 = row.color
	local diameter = box.X
	local thickness = box.Z
	local metal = Enum.Material.Metal
	local rib = color:Lerp(WORN, 0.35)

	local function disc(label: string, long: number, wide: number, x: number, shade: Color3): BasePart
		local part = newPart(
			model,
			label,
			Vector3.new(thickness * long, diameter * wide, diameter * wide),
			CFrame.new(thickness * x, 0, 0),
			shade,
			metal
		)
		part.Shape = Enum.PartType.Cylinder
		return part
	end

	local pan = disc("Drum", 0.86, 0.9, 0, color)
	-- The rolled edges of the two halves: wider than the wall between them, and lower than the faces.
	disc("EdgeL", 0.13, 1, -0.31, rib)
	disc("EdgeR", 0.13, 1, 0.31, rib)
	for index = 0, 2 do
		newBox(
			model,
			"Rib" .. index,
			Vector3.new(thickness, diameter * 0.8, diameter * 0.075),
			CFrame.Angles(math.rad(index * 60 + 30), 0, 0),
			rib,
			metal
		)
	end
	disc("Hub", 1.08, 0.3, 0, color)
	--[[ The winding key, on the left face: the side the player sees. ]]
	disc("Key Stem", 0.4, 0.08, -0.66, WORN)
	newBox(
		model,
		"Key",
		Vector3.new(thickness * 0.13, diameter * 0.07, diameter * 0.3),
		CFrame.new(-thickness * 0.8, 0, 0) * CFrame.Angles(math.rad(35), 0, 0),
		WORN,
		metal
	)

	-- The feed tower on top, which is how a drum attaches to the receiver.
	newBox(
		model,
		"Tower",
		Vector3.new(thickness * 0.62, diameter * 0.26, diameter * 0.26),
		CFrame.new(0, diameter * 0.53, 0),
		color,
		metal
	)
	newBox(
		model,
		"Tower Lip",
		Vector3.new(thickness * 0.72, diameter * 0.05, diameter * 0.3),
		CFrame.new(0, diameter * 0.6, 0),
		WORN,
		metal
	)
	cylinderZ(model, "TopRound", diameter * 0.15, thickness * 0.36, diameter * 0.04, BRASS, metal).CFrame += Vector3.new(
		0,
		diameter * 0.655,
		0
	)
	newOval(
		model,
		"Bullet",
		Vector3.new(thickness * 0.32, thickness * 0.32, diameter * 0.18),
		CFrame.new(0, diameter * 0.655, -diameter * 0.03),
		COPPER
	)

	return finish(model, pan)
end

--[[ A revolver speedloader: six cartridges held by their rims in a ring, under a
     knob. Nickel cases, because that is the brass this gun throws. ]]
local function buildSpeedloader(name: string, row: any): Model
	local model = Instance.new("Model")
	model.Name = name

	local box: Vector3 = row.size
	local diameter = box.X
	local ring = diameter * 0.32
	local girth = diameter * 0.24
	local reach = box.Z -- the bullets end about this far ahead of the middle, and the knob as far behind
	local metal = Enum.Material.Metal

	for index = 1, 6 do
		local angle = (index - 1) * (math.pi * 2 / 6)
		local at = Vector3.new(math.cos(angle) * ring, math.sin(angle) * ring, 0)
		cylinderZ(model, "Round" .. index, reach * 1.04, girth, -reach * 0.12, NICKEL, metal).CFrame += at
		-- Half in the case, so what shows of it is the nose.
		newOval(
			model,
			"Bullet" .. index,
			Vector3.new(girth * 0.92, girth * 0.92, reach * 0.64),
			CFrame.new(at) * CFrame.new(0, 0, -reach * 0.63),
			COPPER
		)
	end

	local body = cylinderZ(model, "Body", reach * 0.42, diameter, reach * 0.5, row.color, metal)
	cylinderZ(model, "Knob", reach * 0.38, diameter * 0.46, reach * 0.79, WORN, metal)

	return finish(model, body)
end

-- ── pickups ─────────────────────────────────────────────────────────────────

--[[ A steel ammo can. Read from twenty studs away in a dark room by its
     silhouette — squat box, lid lip, folding handle — not by its detail. ]]
local function buildAmmoCan(name: string): Model
	local model = Instance.new("Model")
	model.Name = name

	newBox(model, "Body", Vector3.new(2.4, 1.5, 1.3), CFrame.new(0, 0.75, 0), CAN_GREEN, Enum.Material.Metal)
	newBox(model, "Lid", Vector3.new(2.5, 0.18, 1.4), CFrame.new(0, 1.58, 0), CAN_GREEN, Enum.Material.Metal)
	newBox(model, "Latch", Vector3.new(0.4, 0.3, 0.16), CFrame.new(1.0, 1.5, 0.7), STEEL, Enum.Material.Metal)
	-- The handle, folded flat the way one sits on a shelf.
	newBox(model, "Handle", Vector3.new(1.1, 0.1, 0.14), CFrame.new(0, 1.72, 0), STEEL, Enum.Material.Metal)
	newBox(
		model,
		"HandleL",
		Vector3.new(0.1, 0.1, 0.5),
		CFrame.new(-0.55, 1.68, 0),
		STEEL,
		Enum.Material.Metal
	)
	newBox(
		model,
		"HandleR",
		Vector3.new(0.1, 0.1, 0.5),
		CFrame.new(0.55, 1.68, 0),
		STEEL,
		Enum.Material.Metal
	)
	-- A stencilled panel, because every ammo can that ever existed has one.
	newBox(
		model,
		"Stencil",
		Vector3.new(1.3, 0.4, 0.04),
		CFrame.new(0, 0.85, 0.67),
		Color3.fromRGB(196, 190, 172),
		Enum.Material.SmoothPlastic
	)

	return finish(model)
end

--[[ The shared refill: several cans stacked badly, with loose boxes and a
     scatter of rounds. Deliberately untidy — a neat pile reads as scenery, and
     this is the thing everyone runs to. ]]
local function buildAmmoPile(name: string): Model
	local model = Instance.new("Model")
	model.Name = name

	newBox(model, "CanA", Vector3.new(2.3, 1.4, 1.25), CFrame.new(0, 0.7, 0), CAN_GREEN, Enum.Material.Metal)
	newBox(
		model,
		"CanB",
		Vector3.new(2.2, 1.35, 1.2),
		CFrame.new(0.45, 2.05, 0.25) * CFrame.Angles(0, math.rad(14), math.rad(4)),
		CAN_GREEN,
		Enum.Material.Metal
	)
	newBox(
		model,
		"BoxA",
		Vector3.new(1.1, 0.55, 0.75),
		CFrame.new(-1.5, 0.28, 0.5) * CFrame.Angles(0, math.rad(-22), 0),
		CARDBOARD,
		Enum.Material.Cardboard
	)
	newBox(
		model,
		"BoxB",
		Vector3.new(1.0, 0.5, 0.7),
		CFrame.new(-1.35, 0.8, 0.2) * CFrame.Angles(0, math.rad(9), math.rad(6)),
		CARDBOARD,
		Enum.Material.Cardboard
	)

	for index = 1, 5 do
		local angle = index * 1.7
		local round = newPart(
			model,
			"Loose" .. index,
			Vector3.new(0.34, 0.11, 0.11),
			CFrame.new(math.cos(angle) * 1.5, 0.06, math.sin(angle) * 1.1)
				* CFrame.Angles(0, angle, math.pi / 2),
			if index % 2 == 0 then BRASS else NICKEL,
			Enum.Material.Metal
		)
		round.Shape = Enum.PartType.Cylinder
	end

	return finish(model)
end

--[[ An open box of shotgun shells, seen from above: a grid of red tops. ]]
local function buildShellBox(name: string): Model
	local model = Instance.new("Model")
	model.Name = name

	newBox(
		model,
		"Box",
		Vector3.new(1.5, 0.62, 0.95),
		CFrame.new(0, 0.31, 0),
		CARDBOARD,
		Enum.Material.Cardboard
	)
	newBox(
		model,
		"Lid",
		Vector3.new(1.5, 0.5, 0.06),
		CFrame.new(0, 0.62, -0.55) * CFrame.Angles(math.rad(-58), 0, 0),
		CARDBOARD,
		Enum.Material.Cardboard
	)

	for row = 1, 2 do
		for column = 1, 5 do
			local shell = newPart(
				model,
				string.format("Shell%d_%d", row, column),
				Vector3.new(0.3, 0.24, 0.24),
				CFrame.new(-0.56 + (column - 1) * 0.28, 0.56, -0.2 + (row - 1) * 0.36)
					* CFrame.Angles(0, 0, math.pi / 2),
				HULL_RED,
				Enum.Material.Plastic
			)
			shell.Shape = Enum.PartType.Cylinder
		end
	end

	return finish(model)
end

-- ── assembly ────────────────────────────────────────────────────────────────

local function folder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = name
	created.Parent = parent
	return created
end

-- What `place` built because nobody had supplied it. See isBuiltIn.
local builtIn: { [Instance]: boolean } = {}

--[[ Places a model only if that name is free. This is what makes a hand-made
     asset always win over a generated one. ]]
local function place(parent: Folder, name: string, build: () -> Model?): boolean
	if parent:FindFirstChild(name) then
		return false
	end
	local model = build()
	if not model then
		return false
	end
	model.Name = name
	model.Parent = parent
	builtIn[model] = true
	return true
end

function AmmoFactory:build(): number
	local assets = folder(ReplicatedStorage, "Assets")
	local ammo = folder(assets, AmmoConfig.FolderName)
	local casings = folder(ammo, AmmoConfig.CasingFolder)
	local magazines = folder(ammo, AmmoConfig.MagazineFolder)
	local pickups = folder(ammo, AmmoConfig.PickupFolder)

	local built = 0
	local function count(made: boolean)
		if made then
			built += 1
		end
	end

	local C = AmmoConfig.Casings
	local M = AmmoConfig.Magazines

	-- Straight-walled pistol cases. The .357's rim really is that proud; the two
	-- autoloader cases have effectively none.
	count(place(casings, C["9mm"].model, function()
		return buildStraightCase("9mm", C["9mm"].size, 0.95, BRASS)
	end))
	count(place(casings, C["45acp"].model, function()
		return buildStraightCase("45", C["45acp"].size, 0.95, BRASS)
	end))
	count(place(casings, C["357"].model, function()
		return buildStraightCase("357", C["357"].size, 1.16, NICKEL)
	end))

	-- Bottlenecks. 5.56 necks down to about two thirds of its base diameter and
	-- 7.62x39 to about three quarters, which is why one looks sharply waisted
	-- and the other looks merely tapered.
	count(place(casings, C["556"].model, function()
		return buildBottleneckCase("556", C["556"].size, 0.67, 0.72)
	end))
	count(place(casings, C["762"].model, function()
		return buildBottleneckCase("762", C["762"].size, 0.76, 0.68)
	end))

	count(place(casings, C["12ga"].model, function()
		return buildShell("12ga", C["12ga"].size, HULL_RED)
	end))

	--[[ A flare shell is a shotgun hull that is fatter and shorter, so it is
	     built as one. The two are different objects a player sees at different
	     moments, in two folders: this one, scorched and open, comes out of the
	     gun, and the live one further down, orange and closed, goes in. The
	     colours are AmmoConfig's, which says why. ]]
	count(place(casings, C["flare"].model, function()
		return buildShell("FlareSpent", C["flare"].size, C["flare"].color)
	end))

	count(place(magazines, M.PistolMag.model, function()
		-- A pistol's: straight, round in front, a rubber pad on the bottom, and the
		-- holes down the back that say how many are left.
		return buildBoxMagazine("PistolMag", M.PistolMag, {
			pieces = 0,
			bend = 0,
			straight = 1,
			ribs = {},
			round = true,
			holes = 5,
			floor = RUBBER,
			toe = 0.14,
			lugs = {},
			nose = 0.36,
		})
	end))
	count(place(magazines, M.SmgMag.model, function()
		-- A stick: long, straight and plain but for the channels pressed down it.
		return buildBoxMagazine("SmgMag", M.SmgMag, {
			pieces = 0,
			bend = 0,
			straight = 1,
			ribs = { -0.27, 0.02, 0.31 },
			round = false,
			holes = 0,
			floor = WORN,
			toe = 0.06,
			lugs = {},
			nose = 0.34,
		})
	end))
	count(place(magazines, M.StanagMag.model, function()
		-- Straight for its upper half and leaning forward under it. Barely: any
		-- more bend than this would read as an AK.
		return buildBoxMagazine("Stanag", M.StanagMag, {
			pieces = 2,
			bend = 13,
			straight = 0.52,
			ribs = { -0.22, 0.18 },
			round = false,
			holes = 0,
			floor = STEEL,
			toe = 0.05,
			lugs = {},
			nose = 0.4,
		})
	end))
	count(place(magazines, M.AkMag.model, function()
		-- The banana. This curve is the single most recognisable magazine
		-- silhouette there is, so it is exaggerated rather than measured.
		return buildBoxMagazine("AkMag", M.AkMag, {
			pieces = 7,
			bend = 46,
			straight = 0,
			ribs = {},
			round = false,
			holes = 0,
			floor = STEEL,
			toe = 0.03,
			lugs = { -1, 1 },
			nose = 0.4,
		})
	end))
	count(place(magazines, M.MarksmanMag.model, function()
		-- A twenty round box: short for its depth, with a catch on its front edge.
		return buildBoxMagazine("Marksman", M.MarksmanMag, {
			pieces = 1,
			bend = 5,
			straight = 0.5,
			ribs = { -0.24, 0.24 },
			round = false,
			holes = 0,
			floor = WORN,
			toe = 0.04,
			lugs = { -1 },
			nose = 0.46,
		})
	end))
	count(place(magazines, M.DrumMag.model, function()
		return buildDrumMagazine("Drum", M.DrumMag)
	end))
	count(place(magazines, M.RevolverSpeedloader.model, function()
		return buildSpeedloader("Speedloader", M.RevolverSpeedloader)
	end))
	count(place(magazines, M.ShotgunShell.model, function()
		return buildShell("Round12ga", M.ShotgunShell.size, HULL_RED, {
			text = "12 GA  00 BUCK",
			color = PRINT_WHITE,
		})
	end))
	count(place(magazines, M.FlareShell.model, function()
		return buildShell("FlareRound", M.FlareShell.size, M.FlareShell.color, {
			text = "26.5 MM FLARE",
			color = PRINT_BLACK,
		})
	end))
	count(place(magazines, M.Rocket.model, function()
		return buildRocket("Rocket", M.Rocket.size, M.Rocket.color)
	end))
	count(place(magazines, M.WalrusRound.model, function()
		local wally = TinyWally.build(M.WalrusRound.size.Z)
		if wally then
			-- One that sits up is as wide as he is long: which way he lies is said, and not measured.
			wally:SetAttribute(AmmoConfig.NoseAttribute, true)
		end
		return wally
	end))

	count(place(pickups, AmmoConfig.Pickups.Box, function()
		return buildAmmoCan("AmmoBox")
	end))
	count(place(pickups, AmmoConfig.Pickups.Pile, function()
		return buildAmmoPile("AmmoPile")
	end))
	count(place(pickups, AmmoConfig.Pickups.ShellBox, function()
		return buildShellBox("ShellBox")
	end))

	return built
end

--[[ Whether a model in Assets.Ammo is one of these rather than one the user put
     there: afterward the two look alike from outside. Round/ModelLineup says
     which on its labels. ]]
function AmmoFactory:isBuiltIn(model: Instance): boolean
	return builtIn[model] == true
end

function AmmoFactory:init()
	local built = self:build()
	if built > 0 then
		print(
			string.format(
				"[AmmoFactory] built %d ammo model(s); any you supply yourself are left alone",
				built
			)
		)
	end
end

Registry.register("AmmoFactory", AmmoFactory)

return AmmoFactory
