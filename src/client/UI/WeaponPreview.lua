--!nonstrict
--[[
	WeaponPreview — a weapon, in 3D, turning slowly, inside a rectangle of UI.

	The shop and the loadout screen both need one, and it is fiddly enough that
	two copies would diverge within a week. Everything about making a
	ViewportFrame look like it was meant is in here.

	── HOW A VIEWPORT ACTUALLY WORKS ────────────────────────────────────────────
	A ViewportFrame renders its own little world with its own Camera and no
	connection to Lighting, Workspace, or anything else. That means:

	  * a model inside it is invisible until a Camera is assigned to
	    ViewportFrame.CurrentCamera AND that camera is a CHILD of the frame. Both.
	    Assigning a camera that lives elsewhere renders nothing and reports no
	    error, which is the single most common way this is got wrong;
	  * there is no light in there. `LightColor` and `Ambient` on the frame are
	    the whole lighting model, so a model that looks right in the world reads
	    as a black silhouette until they are set;
	  * a WorldModel child is needed for anything that expects to be in a world.
	    Without one the parts render but nothing is simulated — which is what we
	    want here — but with one, `Model:GetBoundingBox` and pivots behave the way
	    they do everywhere else, which is worth the instance.

	── FRAMING ──────────────────────────────────────────────────────────────────
	The camera distance is DERIVED from the model's bounding box and the camera's
	FOV rather than tuned per weapon. A Machete and an M1A EBR differ by a factor
	of four in length, and any fixed distance is either a machete lost in the
	middle of the frame or a rifle with its barrel out of shot.

	── COST ─────────────────────────────────────────────────────────────────────
	A ViewportFrame is a second render pass, so there is exactly one of these per
	screen and it is emptied the moment the screen closes. The turn runs off the
	frame loop only while something is in it.

	── LYING ON THE COUNTER ───────────────────────────────────────────────────
	The shop asks for its gun `onCounter`, and that is four differences. All of
	them are the shop's: the loadout screen's preview is what it always was.

	  * It fills the width. The camera above stands far enough back for a ball
	    round the whole gun, so a rifle in a wide low picture was a third as big
	    as there was room for. On the counter it is fitted to the picture's own
	    shape: as near as it allows the way the gun lies now, and no nearer.
	  * It lingers. The turn slows as the gun comes side on, where it is a gun,
	    and hurries past end on, where it is a dot.
	  * The lamp hangs over the counter and not over the turntable: the light
	    stays above the viewer's side while the gun turns under it, and `light`
	    says how bright the bulb is this moment (ShopRoom).
	  * It can be turned by hand (`turnBy`), and carries on by itself after.

	── THE ONE FLOURISH ─────────────────────────────────────────────────────────
	`spin` throws the turntable round an extra turn that slows back into the idle
	turn — the shop's "it's yours" for a gun just bought. It is part of the turn
	itself rather than something laid over it: the loop below is the only writer
	of the yaw and the camera, and an effect that tweened either would fight it
	every frame.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunParts = require(Shared.Util.GunParts)
local ModelFacing = require(Shared.Util.ModelFacing)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local UiMotion = require(script.Parent.UiMotion)

local COLOR = UITheme.Color
local SHOP_FX = UITheme.ShopFx

--[[ Where the user's models live, and where PlaceholderFactory publishes a
     prepared one when the user has not supplied a reachable copy. See `park`
     in that file. ]]
local ASSETS_FOLDER = "Assets"
local WEAPONS_FOLDER = "Weapons"

--[[ How long to wait for the assets folder at boot. The server builds it during
     its own start-up, so a client that boots first would otherwise decide there
     are no models a fraction of a second before there are. ]]
local ASSET_WAIT = 10

local FIELD_OF_VIEW = 28

--[[ How much room to leave around the weapon, as a multiple of what would
     exactly fill the frame. Above 1 or the longest weapon touches both edges. ]]
local FRAMING_MARGIN = 1.35

--[[ Looking slightly down and from the front-left. Straight on makes every gun
     a rectangle; this is the three-quarter view a catalogue photograph uses,
     and it is what makes a stock and a magazine readable at a glance. ]]
local PITCH = math.rad(14)
local YAW_START = math.rad(-28)

local TURN_SPEED = math.rad(22) -- degrees a second, and it is slow on purpose

--[[ On the counter (see the header). It starts nearly side on, muzzle to the
     right, the way the rack beside it shows every gun. MARGIN is over what fits
     exactly. ]]
local COUNTER_YAW = math.rad(66)
local COUNTER_PITCH = math.rad(9)
local COUNTER_MARGIN = 1.06
--[[ The turn's speed side on and end on, as shares of TURN_SPEED. ]]
local LINGER_SIDE = 0.4
local LINGER_END = 2.2
-- The way the lamp's light travels, in the camera's own axes: right, up, toward the viewer.
local LAMP_WAY = Vector3.new(0.25, -1, -0.62)
local LAMP_COLOR = UITheme.Shop.GunLight
local LAMP_AMBIENT = UITheme.Shop.GunShade
-- What is left of both with the bulb out: a shape in the dark, not a hole in it.
local LAMP_LOWEST = 0.22

--[[ The extra turn's curve. Cubic out leaves at three times its average speed —
     about 1800 degrees a second for one turn over ShopFx.SpinDecay — so it reads
     as a whip, and arrives with no speed of its own left, so the idle turn
     simply carries on underneath it without a hitch. ]]
local SPIN_EASE = UiMotion.ease.outCubic

local WeaponPreview = {}
WeaponPreview.__index = WeaponPreview

export type Preview = typeof(setmetatable(
	{} :: {
		frame: ViewportFrame,
		world: WorldModel,
		camera: Camera,
		model: Model?,
		weaponId: string?,
		-- What is on it from the workbench, as GunParts.key says it. "" for a gun as it was made.
		look: string,
		radius: number,
		yaw: number,
		connection: RBXScriptConnection?,
		--[[ An extra turn in progress: its whole angle, how far through its
		     time it is, and how much of the angle the yaw has had so far. A
		     spinTotal of 0 is no spin. ]]
		spinTotal: number,
		spinElapsed: number,
		spinApplied: number,
		-- Set for a gun on the shop's counter: the box round it as it stands, half of each side.
		onCounter: boolean,
		half: Vector3,
		-- Held by a hand: no turning by itself meanwhile.
		held: boolean,
		resize: RBXScriptConnection?,
	},
	WeaponPreview
))

-- ── finding a model ─────────────────────────────────────────────────────────

local assetsFolder: Folder? = nil

local function weaponsFolder(): Folder?
	if assetsFolder and assetsFolder.Parent then
		return assetsFolder
	end
	local assets = ReplicatedStorage:FindFirstChild(ASSETS_FOLDER)
	local folder = assets and assets:FindFirstChild(WEAPONS_FOLDER)
	assetsFolder = if folder and folder:IsA("Folder") then folder else nil
	return assetsFolder
end

--[[
	The model for a weapon id, or nil.

	The same name order PlaceholderFactory and ViewmodelController use, and for
	the same reason: the real models are called "(71 Mag) PPSh-41" and "Mk 18
	CQBR", which are neither our enum key nor its display name. `modelName` is
	the artist's own name and the only key guaranteed to match it; the id is what
	a published grey-box is parked under.

	A Folder of variants resolves to its first Model, which is how the infected
	rigs are supplied and costs nothing to support here.
]]
local function findTemplate(weaponId: string): Model?
	local folder = weaponsFolder()
	if not folder then
		return nil
	end
	local definition = WeaponConfig.get(weaponId)

	local names = { weaponId }
	if definition then
		table.insert(names, 1, definition.modelName)
		table.insert(names, definition.displayName)
	end

	for _, name in names do
		local entry = if typeof(name) == "string" then folder:FindFirstChild(name) else nil
		if entry then
			if entry:IsA("Model") then
				return entry
			end
			if entry:IsA("Folder") then
				local first = entry:FindFirstChildWhichIsA("Model")
				if first then
					return first
				end
			end
		end
	end
	return nil
end

--[[ Makes a cloned template safe to sit in a viewport: nothing scripted,
     nothing simulated, nothing that can reach out of the frame. A viewport does
     not run physics, but a supplied model routinely arrives with a Script and a
     ProximityPrompt attached and neither belongs in a shop window. ]]
local STRIPPED =
	{ "LuaSourceContainer", "BodyMover", "ProximityPrompt", "ClickDetector", "Sound", "Fire", "Smoke" }

local function tame(model: Model)
	for _, descendant in model:GetDescendants() do
		for _, className in STRIPPED do
			if descendant:IsA(className) then
				descendant:Destroy()
				break
			end
		end
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
		end
	end
end

-- ── the preview ─────────────────────────────────────────────────────────────

--[[
	Builds an empty preview inside `parent`.

	The frame is returned unsized and unpositioned: where a preview sits is the
	screen's business, and the two screens that use this put it in different
	places. `onCounter` is the shop's: see the header.
]]
function WeaponPreview.new(parent: Instance, name: string?, onCounter: boolean?): Preview
	local frame = Instance.new("ViewportFrame")
	frame.Name = name or "Preview"
	frame.BackgroundColor3 = COLOR.Background
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	--[[ The whole lighting model. A viewport has no connection to Lighting, so
	     without these a weapon renders as a black silhouette — which reads as a
	     model that failed to load rather than as a lighting mistake. ]]
	frame.LightColor = Color3.fromRGB(255, 246, 232)
	frame.LightDirection = Vector3.new(-0.4, -1, -0.6)
	frame.Ambient = Color3.fromRGB(96, 92, 88)
	frame.Parent = parent

	local world = Instance.new("WorldModel")
	world.Parent = frame

	--[[ A CHILD of the frame, and assigned to CurrentCamera. Both are required
	     and neither errors when it is missing — a viewport with a camera that
	     lives anywhere else renders nothing at all, silently. ]]
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.Parent = frame
	frame.CurrentCamera = camera

	local self: Preview = setmetatable({
		frame = frame,
		world = world,
		camera = camera,
		model = nil,
		look = "",
		radius = 1,
		yaw = YAW_START,
		connection = nil,
		spinTotal = 0,
		spinElapsed = 0,
		spinApplied = 0,
		onCounter = onCounter == true,
		half = Vector3.one,
		held = false,
		resize = nil,
	}, WeaponPreview)
	if self.onCounter then
		-- The picture's shape decides how near the camera stands, so a new shape asks again.
		self.resize = frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			self:aim()
		end)
		self:light(1)
	end
	return self
end

--[[
	How far back the camera stands for a gun on the counter, as it lies this
	moment: the least that keeps every corner of its box in the picture.

	Asked for the turn it is at and not for the worst of the whole round. End on, a
	rifle's muzzle comes a yard nearer and needs the camera a third further back;
	stood there for the whole turn, the gun side on was two thirds of the size
	there is room for, and side on is how it lies most of the time. So the camera
	gives way as the muzzle comes round and leans in again, which nobody sees as
	anything but a gun turning.

	`toward` is how much nearer a corner is than the middle, `side` and `rise` how
	far off it across and up, as a camera looking a little down sees them.
]]
function WeaponPreview.reachFor(self: Preview, yaw: number): number
	local size = self.frame.AbsoluteSize
	local aspect = if size.Y > 0 then size.X / size.Y else 2
	local tan = math.tan(math.rad(FIELD_OF_VIEW) * 0.5) / COUNTER_MARGIN
	local cos, sin = math.cos(COUNTER_PITCH), math.sin(COUNTER_PITCH)
	local turnCos, turnSin = math.cos(yaw), math.sin(yaw)
	local half = self.half
	local best = 0.5
	for index = 0, 7 do
		local x = if index % 2 == 0 then half.X else -half.X
		local y = if index % 4 < 2 then half.Y else -half.Y
		local z = if index < 4 then half.Z else -half.Z
		local ahead = x * turnSin + z * turnCos
		local side = math.abs(x * turnCos - z * turnSin)
		local toward = ahead * cos + y * sin
		local rise = math.abs(y * cos - ahead * sin)
		best = math.max(best, toward + math.max(rise / tan, side / (tan * aspect)))
	end
	return best
end

--[[ How bright the bulb over the counter is, 0 to 1 and a little over for a
     flare. Nothing for a preview that is not on it. ]]
function WeaponPreview.light(self: Preview, level: number)
	if not self.onCounter then
		return
	end
	local share = math.clamp(LAMP_LOWEST + (1 - LAMP_LOWEST) * level, 0, 1)
	self.frame.LightColor = Color3.new():Lerp(LAMP_COLOR, share)
	self.frame.Ambient = Color3.new():Lerp(LAMP_AMBIENT, share)
end

--[[ A hand on the gun: `yaw` radians further round, now. `held` true stops the
     turning by itself until it is called with false. ]]
function WeaponPreview.turnBy(self: Preview, yaw: number, held: boolean)
	self.held = held
	if yaw ~= 0 then
		self.yaw += yaw
		self:aim()
	end
end

--[[ Points the camera at the model from `self.yaw`, at a distance that frames
     whatever size it turned out to be. Called every frame while turning. ]]
function WeaponPreview.aim(self: Preview)
	if not self.model then
		return
	end

	--[[ Derived from the box and the FOV rather than tuned: a Machete and an M1A
	     EBR differ by a factor of four in length, and any fixed distance loses
	     one of them. ]]
	local distance = if self.onCounter
		then self:reachFor(self.yaw)
		else (self.radius * FRAMING_MARGIN) / math.tan(math.rad(FIELD_OF_VIEW) * 0.5)
	local pitch = if self.onCounter then COUNTER_PITCH else PITCH
	--[[ The origin, because setWeapon put the model's bounding box there. Orbiting
	     a fixed point rather than tracking the model means the framing cannot
	     drift as the yaw comes round. ]]
	local direction = CFrame.fromEulerAnglesYXZ(-pitch, self.yaw, 0).LookVector
	local cframe = CFrame.lookAt(-direction * distance, Vector3.zero)
	self.camera.CFrame = cframe
	if self.onCounter then
		self.frame.LightDirection = cframe:VectorToWorldSpace(LAMP_WAY).Unit
	end
end

--[[
	Puts a weapon in the frame, or empties it.

	Passing nil, or an id with no model anywhere, leaves the viewport empty
	rather than erroring — the shop draws a placeholder line over the top for
	that case, because "no model yet" is a real and expected state for every
	coming-soon entry in the catalogue.

	`text` is the line of a build (Util/GunBuild) and `tag` the gun's name. The shop
	gives neither: what is for sale is the gun as it was made.

	Returns whether anything is now on show.
]]
function WeaponPreview.setWeapon(self: Preview, weaponId: string?, text: string?, tag: string?): boolean
	--[[ The same gun is left turning. Every profile change (a rename, a sync,
	     a Dollars tick) asks again, and rebuilding snapped the turntable back to
	     its start angle each time. One with another part on it than before is
	     built again, and goes on turning from where it was. ]]
	local look = if typeof(weaponId) == "string" then GunParts.key(weaponId, text, tag) else ""
	local again = self.model ~= nil and weaponId == self.weaponId
	if again and self.model.Parent and look == self.look then
		return true
	end
	if self.model then
		self.model:Destroy()
		self.model = nil
	end
	self.weaponId = nil
	self.look = ""

	local template = if typeof(weaponId) == "string" then findTemplate(weaponId) else nil
	if not template then
		self:setTurning(false)
		return false
	end

	local model = template:Clone()
	if look ~= "" then
		local ok, why = pcall(GunParts.fit, model, weaponId, text, tag)
		if not ok then
			warn(
				string.format(
					"[WeaponPreview] the %s is shown without all of its parts: %s",
					weaponId,
					tostring(why)
				)
			)
		end
	end
	tame(model)
	model.Parent = self.world

	--[[
		Centred on the origin, so the camera has something predictable to look at.

		The BOUNDING BOX centre, not the pivot: a template is parked wherever it
		was built, and its pivot is its PrimaryPart — which on a weapon is the
		grip, at one end of it. Pivoting the grip to the origin and then orbiting
		the origin would swing the whole gun around its handle and put the barrel
		out of frame for half of every turn.

		Expressed as the rigid transform that takes the box centre to the origin,
		applied to the pivot — the same shape as holding a weapon by its grip in
		CarryVisualService, for the same reason.

		By the gun alone. With a suppressor counted in, the gun hopped to one side as
		it was put on; the camera stands back for it instead, below.
	]]
	local box, size = ModelFacing.ownBox(model)

	--[[ Barrel level and top up, by the answer the hotbar and both hands use. In
	     its own pivot's axes a gun built along Y stood on its muzzle here. A pair
	     goes by its first gun, and the Classic Tools by the turn their hotbar
	     pictures have, because Roblox holds those itself. That turn was read off
	     the Tool: with no Tool in the place this is the server's own grey shape,
	     which is already the right way round. ]]
	local definition: any = WeaponConfig.get(weaponId)
	local rotation = if definition then definition.modelRotation else nil
	local pair = if definition and definition.dualWield then ModelFacing.halvesOf(model) else nil
	local reading = if pair
		then ModelFacing.read(pair[1].model, rotation, pair[1].handle)
		else ModelFacing.read(model, rotation, nil, ModelFacing.isMelee(definition))
	if reading then
		local turn =
			ModelFacing.turn(if definition and template:IsA("Tool") then definition.iconRotation else nil)
		box = CFrame.new(box.Position) * reading.frame.Rotation * turn
	end
	model:PivotTo(box:Inverse() * model:GetPivot())

	self.model = model
	self.weaponId = weaponId
	self.look = look
	self.radius = math.max(size.Magnitude * 0.5, 0.5)
	if look ~= "" then
		-- Room for whatever stands out of it, as far as that is from the middle it turns about.
		local low, high = ModelFacing.extents(model, CFrame.identity)
		self.radius = math.max(self.radius, low:Abs():Max(high:Abs()).Magnitude)
	end
	if not again then
		self.yaw = if self.onCounter then COUNTER_YAW else YAW_START
	end
	if self.onCounter then
		--[[ Asked again, because the box above lay in the model's own axes and
		     the gun has been turned since: half of each side as the camera has
		     it, whichever way the box itself lies. ]]
		local at, whole = model:GetBoundingBox()
		local right, up, back = at.RightVector, at.UpVector, at.LookVector
		self.half = Vector3.new(
			math.abs(right.X) * whole.X + math.abs(up.X) * whole.Y + math.abs(back.X) * whole.Z,
			math.abs(right.Y) * whole.X + math.abs(up.Y) * whole.Y + math.abs(back.Y) * whole.Z,
			math.abs(right.Z) * whole.X + math.abs(up.Z) * whole.Y + math.abs(back.Z) * whole.Z
		) * 0.5
		if look ~= "" then
			local low, high = ModelFacing.extents(model, CFrame.identity)
			self.half = low:Abs():Max(high:Abs())
		end
	end
	-- A new gun starts on its own turn, not on the last one's flourish.
	self.spinTotal = 0
	self:aim()
	self:setTurning(true)
	return true
end

--[[ How far the extra turn moves the yaw this frame, in radians. 0 with no spin
     running — and from the frame Reduce Motion comes on, when the rest of the
     turn is simply dropped: jumping the gun to where the spin would have ended
     is a bigger lurch than the spin was. ]]
local function spinStep(self: Preview, dt: number): number
	if self.spinTotal == 0 then
		return 0
	end
	if UiMotion.isReduced() then
		self.spinTotal = 0
		return 0
	end
	self.spinElapsed += dt
	local a = UiMotion.alpha(self.spinElapsed, SHOP_FX.SpinDecay)
	local reached = self.spinTotal * SPIN_EASE(a)
	local step = reached - self.spinApplied
	self.spinApplied = reached
	if a >= 1 then
		self.spinTotal = 0
	end
	return step
end

--[[ Starts or stops the slow turn. Off while the screen is closed: a viewport
     is a second render pass and there is no reason to pay for one nobody is
     looking at. ]]
function WeaponPreview.setTurning(self: Preview, turning: boolean)
	if turning and self.model then
		if not self.connection then
			self.connection = RunService.RenderStepped:Connect(function(dt: number)
				local speed = TURN_SPEED
				if self.onCounter then
					-- Side on the camera looks along X, and the cosine is nothing.
					local along = math.cos(self.yaw)
					speed *= LINGER_SIDE + (LINGER_END - LINGER_SIDE) * along * along
				end
				self.yaw += (if self.held then 0 else speed * dt) + spinStep(self, dt)
				self:aim()
			end)
		end
	elseif self.connection then
		self.connection:Disconnect()
		self.connection = nil
		--[[ A spin cut off by the screen closing is not owed on the next open:
		     it belonged to the moment it was for. ]]
		self.spinTotal = 0
	end
end

--[[
	`turns` extra turns on top of the idle one, slowing over ShopFx.SpinDecay
	back into it. A spin during a spin starts over from where the gun now is,
	which is a second whip rather than a jump.

	Only while the turntable is actually turning a model: with nothing on show
	there is nothing to throw, and a spin stored for later would go off on some
	unrelated open. Nothing at all under Reduce Motion.
]]
function WeaponPreview.spin(self: Preview, turns: number)
	if UiMotion.isReduced() or not self.connection or not self.model or turns <= 0 then
		return
	end
	self.spinTotal = turns * 2 * math.pi
	self.spinElapsed = 0
	self.spinApplied = 0
end

--[[ Whether a model exists for this weapon at all, without building one. The
     shop asks before it draws, so a coming-soon entry can say so rather than
     showing an empty box. ]]
function WeaponPreview.hasModel(weaponId: string): boolean
	return typeof(weaponId) == "string" and findTemplate(weaponId) ~= nil
end

function WeaponPreview.destroy(self: Preview)
	self:setTurning(false)
	if self.resize then
		self.resize:Disconnect()
		self.resize = nil
	end
	if self.model then
		self.model:Destroy()
		self.model = nil
	end
	self.frame:Destroy()
end

--[[
	Warms the reference to ReplicatedStorage.Assets.Weapons, in the background.

	The server populates that folder during its own start-up, so the first client
	into a fresh server can easily beat it and would otherwise resolve nothing —
	`weaponsFolder` caches only a folder it actually found, so a later lookup
	still succeeds, but the first shop opened would show empty boxes.

	It MUST NOT yield the caller. The client bootstrap runs every controller's
	start() sequentially in one loop, so a WaitForChild here would hold up every
	controller after it — including MainMenuController, whose start() is what
	puts the menu on screen. Two of these, at ten seconds each, is a twenty-second
	black screen if the folder never appears.
]]
function WeaponPreview.awaitAssets()
	task.spawn(function()
		local assets = ReplicatedStorage:WaitForChild(ASSETS_FOLDER, ASSET_WAIT)
		if assets then
			assets:WaitForChild(WEAPONS_FOLDER, ASSET_WAIT)
		end
		weaponsFolder()
	end)
end

return WeaponPreview
