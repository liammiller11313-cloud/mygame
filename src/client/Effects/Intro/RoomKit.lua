--!nonstrict
--[[
	RoomKit — the hands that build the house of THE LAST QUIET NIGHT (Room, Street and the
	files named after them): one part at a time, in the room's own frame.

	Everything is anchored and nothing of it can be bumped into, hit or asked for. What is built here
	has no mesh and no picture to load, so what looks soft is a ball drawn out of shape and what looks
	like cloth is a row of thin round folds.

	`within` gives a kit for something that has its own front and its own middle (a couch, a
	car), so that thing is written in its own numbers and stood where it belongs once.

	`thing` is how each piece of the household is built: in a model of its own under a plain name
	(Couch, TvBench, FrameA). When `pieces` has something under that name (RoomImported) it is stood
	there in place of the blocks, which then are not built at all.
	What glows or moves in a thing by itself (a lamp's shade, a clock's hands) is built outside of
	it, always, because Room lights and moves it. Where a mesh takes the place of that, it is asked for
	by hand: `has`, `stand` and `glow`, and `put` for what stands twice or drives (Street).
]]

local RoomKit = {}
RoomKit.__index = RoomKit

-- So many parts, and then the controller is let breathe.
local BREATH = 60

export type More = { clear: number?, shine: number?, shadow: boolean? }

--[[ `count` is shared by every kit made out of this one: how many parts there are, and the household by name. ]]
function RoomKit.new(parent: Instance, at: CFrame, breathe: () -> (), pieces: { [string]: any }?)
	local count = { parts = 0, breathe = breathe, room = at, pieces = pieces or {}, things = {} }
	return setmetatable({ parent = parent, at = at, count = count }, RoomKit)
end

function RoomKit:within(offset: CFrame, parent: Instance?)
	return setmetatable(
		{ parent = parent or self.parent, at = self.at * offset, count = self.count },
		RoomKit
	)
end

-- The same place, in a model of its own: something that moves or goes as one.
function RoomKit:group(name: string, offset: CFrame?)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = self.parent
	return self:within(offset or CFrame.identity, model), model
end

-- Whether there is a mesh of that name.
function RoomKit:has(name: string): boolean
	return self.count.pieces[name] ~= nil
end

local function counted(self, parts: { any }): { any }
	local count = self.count
	count.parts += #parts
	-- (A copy of a mesh takes longer than a part.)
	count.breathe()
	return parts
end

-- The mesh of that name where it belongs in the room, as { part }, or nil.
function RoomKit:stand(name: string, parent: Instance?): { any }?
	local piece = self.count.pieces[name]
	return piece and counted(self, piece:stand(self.count.room, parent or self.parent))
end

--[[ The mesh of that name with its own frame at `offset` in this kit's, for what stands in more than one place or goes
     somewhere: { part, offset }, or nil. With a material it has none of its pictures, but one color: a lamp, a pane. ]]
function RoomKit:put(name: string, offset: CFrame, material: Enum.Material?, color: Color3?): { any }?
	local piece = self.count.pieces[name]
	if not piece then
		return nil
	end
	local frame = self.at * offset
	return counted(
		self,
		if material
			then piece:plain(frame, self.parent, material, color or Color3.new())
			else piece:put(frame, self.parent)
	)
end

-- The same of one that glows: answers the parts whose color is its light, or nil.
function RoomKit:glow(name: string, color: Color3): { BasePart }?
	local piece = self.count.pieces[name]
	return piece and counted(self, piece:glow(self.count.room, self.parent, color))
end

--[[ `build` is handed a kit whose middle is `offset`, and is only called when there is no piece of that name. ]]
function RoomKit:thing(name: string, offset: CFrame, build: (any) -> ()): Model
	local own, model = self:group(name, offset)
	if not self:stand(name, model) then
		build(own)
	end
	self.count.things[name] = model
	return model
end

local function finish(
	self,
	part: BasePart,
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material,
	more: More?
)
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Size = size
	part.CFrame = self.at * at
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if more then
		part.Transparency = more.clear or 0
		part.Reflectance = more.shine or 0
		part.CastShadow = more.shadow ~= false
	end
	part.Parent = self.parent
	local count = self.count
	count.parts += 1
	if count.parts % BREATH == 0 then
		count.breathe()
	end
	return part
end

function RoomKit:box(
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?,
	more: More?
): Part
	return finish(self, Instance.new("Part"), name, size, at, color, material, more)
end

function RoomKit:ball(
	name: string,
	across: number,
	at: CFrame,
	color: Color3,
	material: Enum.Material?,
	more: More?
): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	return finish(self, part, name, Vector3.one * across, at, color, material, more)
end

-- A ball of any three sizes.
function RoomKit:egg(
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?,
	more: More?
): Part
	local part = finish(self, Instance.new("Part"), name, size, at, color, material, more)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- A cylinder lies along X.
function RoomKit:rod(
	name: string,
	long: number,
	across: number,
	at: CFrame,
	color: Color3,
	material: Enum.Material?,
	more: More?
): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	return finish(self, part, name, Vector3.new(long, across, across), at, color, material, more)
end

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

-- The same standing up: a disc, a can, a post.
function RoomKit:post(
	name: string,
	tall: number,
	across: number,
	at: CFrame,
	color: Color3,
	material: Enum.Material?,
	more: More?
): Part
	return self:rod(name, tall, across, at * UPRIGHT, color, material, more)
end

-- Its slope goes up toward +Z.
function RoomKit:wedge(
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?,
	more: More?
): WedgePart
	return finish(self, Instance.new("WedgePart"), name, size, at, color, material, more)
end

-- A round stick from one point to another: a wire, a branch, a leg that leans.
function RoomKit:run(
	name: string,
	from: Vector3,
	to: Vector3,
	across: number,
	color: Color3,
	material: Enum.Material?,
	more: More?
): Part
	local way = to - from
	local up = if math.abs(way.Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	return self:rod(
		name,
		way.Magnitude,
		across,
		CFrame.lookAt((from + to) / 2, to, up) * CFrame.Angles(0, math.pi / 2, 0),
		color,
		material,
		more
	)
end

--[[ A flat drawing on one face of a part. `draw` is handed the canvas and a brush:
     brush(x, y, w, h, color, turn?, round?), all in hundredths of the canvas, from its left top
     corner. Lit like the part it is on. ]]
function RoomKit:drawing(part: BasePart, face: Enum.NormalId, pixels: number, draw: (SurfaceGui, any) -> ())
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Drawing"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixels
	gui.LightInfluence = 1
	gui.ClipsDescendants = true
	local function brush(
		x: number,
		y: number,
		w: number,
		h: number,
		color: Color3,
		turn: number?,
		round: number?
	): Frame
		local mark = Instance.new("Frame")
		mark.BorderSizePixel = 0
		mark.BackgroundColor3 = color
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.Position = UDim2.fromScale((x + w / 2) / 100, (y + h / 2) / 100)
		mark.Size = UDim2.fromScale(w / 100, h / 100)
		mark.Rotation = turn or 0
		if round then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(round, 0)
			corner.Parent = mark
		end
		mark.Parent = gui
		return mark
	end
	draw(gui, brush)
	gui.Parent = part
	return gui
end

-- Words on a drawing, in hundredths as well.
function RoomKit.words(
	gui: SurfaceGui,
	text: string,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	font: Enum.Font?
)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(x / 100, y / 100)
	label.Size = UDim2.fromScale(w / 100, h / 100)
	label.Font = font or Enum.Font.Oswald
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
	return label
end

return RoomKit
