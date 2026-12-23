--!nonstrict
--[[
	TurretSeat — what the one who sits in a turret sees of themselves, and the line
	that says how to get out.

	── YOUR OWN HEAD ────────────────────────────────────────────────────────────
	The camera hangs behind a gunner and Roblox points it at their head, so whatever
	is on that head has the crosshair on it: a helmet, a hat, hair, and on a phone it
	is most of what there is to aim at. So the head goes, with everything that is worn
	and the gun on the back, for as long as they sit there. The rest of the body stays,
	but for any part of it the line of sight runs through, which is how it is when
	aiming up from low behind.

	For this player and nobody else: LocalTransparencyModifier is never replicated.
	Written every frame after the two others that write it, Roblox's own camera and
	ViewmodelController, because the last one wins.

	── THE WAY OUT ──────────────────────────────────────────────────────────────
	The tip about it is told until it has been learned. This is for the evening after:
	the key it is on, at the foot of the screen, under the captions and left of the
	item slots. Not with a finger, whose JUMP says GET OUT itself.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local KeyCap = require(script.Parent.KeyCap)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local LAYOUT = UITheme.Layout
local TEXT = UITheme.TextSize

local RENDER_NAME = "FL_TurretSeat"
-- ViewmodelController is Camera + 3, and shows the carried guns again in a turret.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 4

-- How often the body is gone over again for something put on meanwhile, in seconds.
local LOOK_AGAIN = 0.5
--[[ How far past a part's own edges, in studs, the line of sight still counts as running
     through it: about the crosshair's gap. The larger is for a part that is out already,
     so that one on the edge does not flicker. ]]
local CLEAR = 0.25
local CLEAR_OUT = 0.35

local CAP = 28
local GAP = 8

local player = Players.LocalPlayer

local TurretSeat = {}

local gui: ScreenGui
local row: Frame
local cap: any
local words: TextLabel

local state = {
	seated = false,
	cinematic = false,
	lookedAt = -math.huge,
	saidAt = -math.huge,
	body = nil :: Model?,
}

-- Always out while seated, and out only while in the way.
local worn: { Instance } = {}
local limbs: { BasePart } = {}
-- What this has out now.
local out: { [Instance]: boolean } = {}

-- ── the body ────────────────────────────────────────────────────────────────

local function goOver(character: Model)
	table.clear(worn)
	table.clear(limbs)
	state.body = character
	for _, child in character:GetChildren() do
		local isWorn = child:IsA("Accessory") or child.Name == "Head" or child.Name == "FL_CarriedBack"
		if isWorn then
			for _, item in child:GetDescendants() do
				-- A face is a Decal, and does not go with the head it is on.
				if item:IsA("BasePart") or item:IsA("Decal") then
					table.insert(worn, item)
				end
			end
		end
		if child:IsA("BasePart") then
			if isWorn then
				table.insert(worn, child)
			elseif child.Name ~= "HumanoidRootPart" then
				table.insert(limbs, child)
			end
		end
	end
end

-- Whether the line from `origin` along `way` runs through `part`, or passes it by less than `clear`.
local function runsThrough(part: BasePart, origin: Vector3, way: Vector3, clear: number): boolean
	local from = part.CFrame:PointToObjectSpace(origin)
	local along = part.CFrame:VectorToObjectSpace(way)
	local enter, leave = 0, math.huge
	for _, axis in { "X", "Y", "Z" } do
		local half = (part.Size :: any)[axis] / 2 + clear
		local at, slope = (from :: any)[axis], (along :: any)[axis]
		if math.abs(slope) < 1e-6 then
			if math.abs(at) > half then
				return false
			end
		else
			local one, two = (-half - at) / slope, (half - at) / slope
			enter = math.max(enter, math.min(one, two))
			leave = math.min(leave, math.max(one, two))
			if enter > leave then
				return false
			end
		end
	end
	return true
end

local function hide(item: Instance)
	out[item] = true;
	(item :: any).LocalTransparencyModifier = 1
end

--[[ How clear Roblox's camera has the body from where it is now: gone inside the head, which
     is where it goes as they get out, and there from two studs away. What is given back is
     given back at that, because it writes only as its own answer changes, and a plain 0
     after it had been in first person left them looking at the inside of their helmet. ]]
local function restingAt(): number
	local camera = Workspace.CurrentCamera
	if not camera then
		return 0
	end
	local arm = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	return if arm < 2 then math.clamp(1 - (arm - 0.5) / 1.5, 0, 1) else 0
end

local function giveBack()
	if next(out) == nil then
		return
	end
	local rest = restingAt()
	for item in out do
		(item :: any).LocalTransparencyModifier = rest
	end
	table.clear(out)
end

local function step()
	local character = player.Character
	local camera = Workspace.CurrentCamera
	if not state.seated or state.cinematic or not character or not camera then
		giveBack()
		return
	end
	local now = os.clock()
	if state.body ~= character or now - state.lookedAt >= LOOK_AGAIN then
		state.lookedAt = now
		goOver(character)
	end
	for _, item in worn do
		hide(item)
	end
	local origin, way = camera.CFrame.Position, camera.CFrame.LookVector
	for _, limb in limbs do
		if runsThrough(limb, origin, way, if out[limb] then CLEAR_OUT else CLEAR) then
			hide(limb)
		elseif out[limb] then
			out[limb] = nil
			limb.LocalTransparencyModifier = 0
		end
	end
end

-- ── the line ────────────────────────────────────────────────────────────────

-- The key as it is bound now, for what is in their hands now.
local function say()
	if not gui then
		return
	end
	local input = Registry.find("InputController")
	local scheme = if input then input:getScheme() else "Desktop"
	local sign = if scheme ~= "Touch" then KeyCap.of("Jump", scheme) else nil
	gui.Enabled = state.seated and not state.cinematic and sign ~= nil
	if not sign then
		return
	end
	local wide = cap:show(sign) + GAP
	words.Position = UDim2.fromOffset(wide, 0)
	row.Size = UDim2.fromOffset(wide + words.Size.X.Offset, CAP)
end

-- ── public ──────────────────────────────────────────────────────────────────

--[[ Whether the local player is in a turret's seat, told every frame by TurretController,
     which asks the seat itself: got out, thrown out, dead or with the turret gone, the
     answer is no on the next frame. ]]
function TurretSeat.set(seated: boolean)
	local changed = state.seated ~= seated
	state.seated = seated
	if changed or (seated and os.clock() - state.saidAt >= LOOK_AGAIN) then
		state.saidAt = os.clock()
		say()
	end
	if changed and not seated then
		giveBack()
	end
end

-- A film or a card has the screen: CutsceneController dresses this body itself then.
function TurretSeat.setCinematic(value: boolean)
	state.cinematic = value
	if value then
		giveBack()
	end
	say()
end

-- Returns what takes it all down again, for a Trove.
function TurretSeat.build(): () -> ()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_TurretSeat"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Hud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	row = Widgets.frame(ScaleLayer.new(gui, "Scaled"), "Row", COLOR.Background, 1)
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -LAYOUT.ScreenMargin)
	cap = KeyCap.new(row, CAP)
	words = Widgets.label(row, "Words", UITheme.Font.Heading, TEXT.Body, COLOR.TextSecondary)
	words.Size = UDim2.fromOffset(62, CAP)
	words.Text = "GET OUT"

	RunService:BindToRenderStep(RENDER_NAME, RENDER_PRIORITY, step)
	return function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
		giveBack()
		gui:Destroy()
	end
end

return TurretSeat
