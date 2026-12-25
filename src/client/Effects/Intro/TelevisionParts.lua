--!nonstrict
--[[
	TelevisionParts: the few things every picture on the intro's TV is put together from:
	flat shapes and words on a canvas of 1280 by 720, and solid shapes in a ViewportFrame.

	── WHAT A VIEWPORTFRAME HAS NOT ────────────────────────────────────────────
	No lamps, no fog, no shadows and no glow. There is one ambient color, one light from one
	side, and Neon is only a flat color. So a scene here is lit by those two colors, its fog
	is a few big see-through sheets standing one behind the other, and what has to glow has a
	soft patch of light laid over the picture (`glow`). A SurfaceGui inside one is not drawn at
	all, so whatever is written in a scene lies over it.

	The color of the frame's own back is in the picture even where that back is clear: Roblox
	mixes it into the edge of everything solid, and into what is see-through. Its own is a light
	gray, which would be a pale line round a man before a dark wall. So a stage is told what is
	behind it (`stage`), and one that fills its picture has a back that is not clear.

	── WHERE WORDS MAY STAND ───────────────────────────────────────────────────
	A TV set hides the edge of the picture, and so do the film's own black bars. On a 4 by 3
	screen (iPad) the sides are gone as well. Every word stays inside `Safe`.
]]

local TelevisionParts = {}

TelevisionParts.Width = 1280
TelevisionParts.Height = 720
TelevisionParts.Safe = table.freeze({ left = 180, right = 1100, top = 100, bottom = 560 })

local HALF = Vector2.new(0.5, 0.5)

-- ── flat ────────────────────────────────────────────────────────────────────

-- A plain rectangle, by its left top corner and its size on the canvas.
function TelevisionParts.box(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	transparency: number?
): Frame
	local made = Instance.new("Frame")
	made.Name = name
	made.BorderSizePixel = 0
	made.BackgroundColor3 = color
	made.BackgroundTransparency = transparency or 0
	made.Position = UDim2.fromOffset(x, y)
	made.Size = UDim2.fromOffset(w, h)
	made.Parent = parent
	return made
end

-- One that fills what it is in, and can be seen only through what is put into it.
function TelevisionParts.layer(parent: Instance, name: string): Frame
	local made = TelevisionParts.box(parent, name, 0, 0, 0, 0, Color3.new(0, 0, 0), 1)
	made.Size = UDim2.fromScale(1, 1)
	return made
end

function TelevisionParts.words(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	text: string,
	size: number,
	color: Color3,
	font: Font | Enum.Font,
	align: Enum.TextXAlignment?
): TextLabel
	local made = Instance.new("TextLabel")
	made.Name = name
	made.BorderSizePixel = 0
	made.BackgroundTransparency = 1
	made.Position = UDim2.fromOffset(x, y)
	made.Size = UDim2.fromOffset(w, h)
	if typeof(font) == "EnumItem" then
		made.Font = font :: Enum.Font
	else
		made.FontFace = font :: Font
	end
	made.TextSize = size
	made.TextColor3 = color
	made.TextXAlignment = align or Enum.TextXAlignment.Left
	made.TextYAlignment = Enum.TextYAlignment.Center
	made.Text = text
	made.Parent = parent
	return made
end

function TelevisionParts.round(target: GuiObject, scale: number, offset: number?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(scale, offset or 0)
	corner.Parent = target
end

function TelevisionParts.edge(target: GuiObject, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = target
	return stroke
end

--[[ A fade along one side: `alphas` are { time, transparency } pairs and `colors` { time, Color3 } pairs. 0 runs from left
     to right, 90 from top to bottom. ]]
function TelevisionParts.fade(
	target: GuiObject,
	rotation: number,
	alphas: { { number } }?,
	colors: { { any } }?
): UIGradient
	local made = Instance.new("UIGradient")
	made.Rotation = rotation
	if alphas then
		local keys = table.create(#alphas)
		for _, key in alphas do
			table.insert(keys, NumberSequenceKeypoint.new(key[1], key[2]))
		end
		made.Transparency = NumberSequence.new(keys)
	end
	if colors then
		local keys = table.create(#colors)
		for _, key in colors do
			table.insert(keys, ColorSequenceKeypoint.new(key[1], key[2]))
		end
		made.Color = ColorSequence.new(keys)
	end
	made.Parent = target
	return made
end

--[[ How a soft light is laid out of sheets of one color, one inside the other, as large as each other's steps allow:
     nothing here can fade from a middle outward, so it goes up in steps too small to be seen as steps. `peak` is how
     thick it is in the middle, and no step is thicker than `step`; they lie close where the light falls fast and far
     apart where it hardly does, so every one of them is as faint as the next.
     Answers how large each sheet is, 0 to 1 of the whole, the largest first, and a function that says how clear each
     has to be for a strength from 0 to 1. ]]
function TelevisionParts.soft(
	peak: number,
	step: number,
	most: number?
): ({ number }, (number, number) -> number)
	local count = math.clamp(math.ceil(peak / step), 6, math.max(most or 100, 6))
	local sizes = table.create(count)
	for i = 1, count do
		-- The light at a distance r from the middle (1 at the rim) is (1 - r^2)^2 of the peak, turned round.
		sizes[i] = math.sqrt(1 - math.sqrt((i - 0.5) / count))
	end
	return sizes,
		function(i: number, strength: number): number
			-- What is under it covers so much already, and with it there has to be one step more.
			local under, with = strength * peak * (i - 1) / count, strength * peak * i / count
			return (1 - with) / (1 - under)
		end
end

-- How thick one step of a light may be: finer than the eye finds on a TV that fills the screen.
TelevisionParts.Step = table.freeze({ screen = 0.016, phone = 0.02 })

--[[ A soft patch of light over a picture. `set(strength)` turns it, 0 to 1, and `move(x, y)` puts its middle somewhere.
     `peak` is how much of its color covers the middle of it at full strength. A small one needs no more sheets than it
     has pixels for. ]]
function TelevisionParts.glow(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	radius: number,
	color: Color3,
	peak: number,
	phone: boolean?
)
	local step = if phone then TelevisionParts.Step.phone else TelevisionParts.Step.screen
	local sizes, clear = TelevisionParts.soft(peak, step, math.floor(radius / 3))
	local root = TelevisionParts.box(parent, name, x, y, radius * 2, radius * 2, color, 1)
	root.AnchorPoint = HALF
	local circles = table.create(#sizes)
	for i, size in sizes do
		local ring = TelevisionParts.box(root, "Ring", 0, 0, 0, 0, color, 1)
		ring.AnchorPoint = HALF
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(size, size)
		TelevisionParts.round(ring, 0.5)
		circles[i] = ring
	end
	local shown = -1
	local glow = { root = root }
	function glow.set(strength: number)
		local rounded = math.floor(math.clamp(strength, 0, 1) * 50 + 0.5) / 50
		if rounded == shown then
			return
		end
		shown = rounded
		root.Visible = rounded > 0
		if rounded > 0 then
			for i, ring in circles do
				ring.BackgroundTransparency = clear(i, rounded)
			end
		end
	end
	function glow.move(toX: number, toY: number)
		root.Position = UDim2.fromOffset(toX, toY)
	end
	glow.set(0)
	return glow
end

-- ── solid ───────────────────────────────────────────────────────────────────

export type Stage = { frame: ViewportFrame, world: Model, camera: Camera }

--[[ A ViewportFrame over the whole canvas. `behind` is about the color of what is seen past its solid things. With
     `filled` that is all there is behind them; without, it is clear, and a flat picture can lie under it. ]]
function TelevisionParts.stage(
	parent: Instance,
	name: string,
	ambient: Color3,
	light: Color3,
	from: Vector3,
	behind: Color3,
	filled: boolean
): Stage
	local frame = Instance.new("ViewportFrame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = behind
	frame.BackgroundTransparency = if filled then 0 else 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Ambient = ambient
	frame.LightColor = light
	frame.LightDirection = from
	local world = Instance.new("Model")
	world.Name = "World"
	world.Parent = frame
	-- It has to be inside the frame as well as named by it, or nothing is drawn.
	local camera = Instance.new("Camera")
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent
	return { frame = frame, world = world, camera = camera }
end

--[[ One solid shape. `shape` is "Block", "Egg" (a ball drawn out to any size), "Cylinder" (it lies along X) or "Wedge". ]]
function TelevisionParts.solid(
	parent: Instance,
	shape: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
): BasePart
	local part: any = Instance.new(if shape == "Wedge" then "WedgePart" else "Part")
	part.Name = shape
	if shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	elseif shape == "Egg" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = transparency or 0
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

-- A round post between two points.
function TelevisionParts.rod(
	parent: Instance,
	from: Vector3,
	to: Vector3,
	thick: number,
	color: Color3,
	material: Enum.Material?
): BasePart
	local along = to - from
	return TelevisionParts.solid(
		parent,
		"Cylinder",
		Vector3.new(along.Magnitude, thick, thick),
		CFrame.lookAt(
			(from + to) / 2,
			to,
			if math.abs(along.Unit.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis
		) * CFrame.Angles(0, math.pi / 2, 0),
		color,
		material
	)
end

--[[ Where on the canvas a point of a scene is seen, and how far from the camera it is. Behind the camera the last is below 0. ]]
function TelevisionParts.project(stage: Stage, point: Vector3): (number, number, number)
	local camera = stage.camera
	local seen = camera.CFrame:PointToObjectSpace(point)
	local far = -seen.Z
	if far < 0.05 then
		return 0, 0, -1
	end
	local focal = TelevisionParts.Height / 2 / math.tan(math.rad(camera.FieldOfView) / 2)
	return TelevisionParts.Width / 2 + focal * seen.X / far,
		TelevisionParts.Height / 2 - focal * seen.Y / far,
		far
end

-- ── time ────────────────────────────────────────────────────────────────────

-- 0 before `from`, 1 after `to`, and gently from the one to the other.
function TelevisionParts.ease(t: number, from: number, to: number): number
	local u = math.clamp((t - from) / (to - from), 0, 1)
	return u * u * (3 - 2 * u)
end

-- Up over `edge` seconds after `from`, and down again before `to`.
function TelevisionParts.pulse(t: number, from: number, to: number, edge: number): number
	return TelevisionParts.ease(t, from, from + edge) * (1 - TelevisionParts.ease(t, to - edge, to))
end

-- A number from 0 to 1 that is always the same for the same `n`.
function TelevisionParts.dice(n: number): number
	local v = math.sin(n * 127.1 + 311.7) * 43758.5453
	return v - math.floor(v)
end

return table.freeze(TelevisionParts)
