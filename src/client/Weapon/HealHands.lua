--!nonstrict
--[[
	HealHands — the hands that use a medkit, pills or adrenaline, in first person.

	A medkit takes five seconds, and for those five seconds the gun was in the picture as
	if nothing were going on, with a bar in the middle of the screen. Now the gun goes
	down, both hands bring the kit up, open it, wind a bandage round the other arm turn by
	turn and press the end down, and the gun comes back. Weapon/HealPose has where
	everything is at any moment; this file has the arms, the kit and the bandage, and
	decides when any of it is on the screen.

	── IT FOLLOWS THE USE, AND NEVER LEADS IT ──────────────────────────────────
	Input/ItemUse says that a use has begun, how far it is and that it is over, off the
	server's own two messages. The hands are drawn from how far it is and from nothing
	else, so adrenaline (a use twice as quick) only makes them quicker, and there is no
	way for them to go on without one: a cancel, a pin, a fall, a death or a connection
	that has dropped all end the use, and the hands go down and are taken away. They come
	apart from the picture, not just out of it: no use, no model.

	── THE GUN ─────────────────────────────────────────────────────────────────
	ViewmodelController poses the gun every frame and knows nothing of this. One step
	later in the same frame this lowers what it posed, by as much as is wanted, so the day
	this file is not here the gun simply stays where it is. A shot, a swing, a shove or a
	reload in the middle of a use is the player wanting their weapon, whether or not it
	ends the use on the server (a shot does, a shove does not), so the hands make way for
	it at once and come back if there is still something to do (makeWay).

	── WHOSE ARMS ──────────────────────────────────────────────────────────────
	The player's own, copied by ViewmodelArms the way the gun's are: three parts on an R15
	avatar, one on R6 (twice over, to have an elbow), and a plain pair until the avatar has loaded. All are brought to one
	thickness, and the forearm to one length, because the bandage has to fit round it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local Registry = require(Shared.Util.Registry)
local Spring = require(Shared.Util.Spring)
local Trove = require(Shared.Util.Trove)

local HealPose = require(script.Parent.HealPose)
local ItemIcon = require(script.Parent.Parent.UI.ItemIcon)
local KitModel = require(script.Parent.KitModel)
local SoundCut = require(script.Parent.Parent.Audio.SoundCut)
local UiMotion = require(script.Parent.Parent.UI.UiMotion)
local ViewmodelArms = require(script.Parent.ViewmodelArms)

-- After the gun has been posed (ViewmodelController, Camera + 3).
local RENDER_NAME = "FL_HealHands"
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 4

local KIT_WIDE = 0.62
-- How thick an arm is drawn, and how long the part of it past the elbow is.
local ACROSS = 0.25
local UPPER_LONG = 1.35
-- Where the shoulders are, off the foot of the picture.
local LEFT_SHOULDER = Vector3.new(-0.62, -1.35, 0.25)
local RIGHT_SHOULDER = Vector3.new(0.86, -1.3, 0.2)

--[[ Where the gun goes to be out of the picture: down past the foot of the screen, with its
     muzzle dropping. It is on a spring, both ways, so a shove in the middle turns it round
     without a jump, and it comes back a little past its place, as a thing with weight does. ]]
local GUN_DROP = Vector3.new(-0.12, -1.55, 0.25)
local GUN_TILT = math.rad(-38)
-- The hands going, when it is over and when it was cut short.
local HANDS_DOWN, HANDS_CUT = 0.3, 0.16
local HANDS_DROP = Vector3.new(0, -1.05, 0.2)

-- The field of view the poses were drawn at. A narrower one has everything farther off.
local POSE_TAN = math.tan(math.rad(70) * 0.5)
-- About where the hands are, which is what is pushed off.
local STAGE = 1.33
local SWAY, SWAY_MAX = 0.35, 0.05
local BOB = Vector3.new(0.012, 0.014, 0)

-- Pills and an injector: how tall.
local QUICK_TALL = 0.3
-- What takes the hands away again, and for how long.
local WAY = { Fire = 0.45, Reload = 1.2, Shove = 0.45 }

local GAUZE, GAUZE_EDGE = KitModel.Gauze, Color3.fromRGB(214, 210, 198)
local TAPE = Color3.fromRGB(226, 206, 170)

local player = Players.LocalPlayer
local trove = Trove.new()

local HealHands = {}

type Arm = {
	hand: BasePart,
	fore: BasePart?,
	upper: BasePart?,
	-- Whether the forearm is the stand-in, whose length runs along its Z.
	alongZ: boolean,
	left: boolean,
}

type Scene = {
	kind: string, -- "Self", "Friend" or "Quick"
	model: Model,
	left: Arm,
	right: Arm,
	since: number,
	seconds: number,
	share: number,
	-- 0 with the hands where they belong, 1 with them out of the picture, and once it is over
	-- how many seconds they have to get there.
	gone: number,
	leaving: number?,
	-- The last thing that was heard. See hear.
	heard: number,
	-- A medkit's: the case, the bandage, and half the left forearm's thickness each way.
	kit: any,
	roll: BasePart,
	core: BasePart,
	strip: BasePart,
	tape: BasePart,
	bands: { BasePart },
	halfX: number,
	halfZ: number,
	-- Pills' and an injector's.
	item: Model?,
	injector: boolean?,
}

local scene: Scene? = nil
-- How far the gun is down, 0 to 1, and until when the hands are to stay out of its way.
local gunDown = Spring.new(0, 13, 0.8)
local wayUntil = 0
local swayed = Spring.new(Vector3.zero, 11, 0.8)
local lastYaw, lastPitch = 0, 0
local bobbed = 0
local hiddenTool: { [BasePart]: boolean } = {}

-- ── sounds ──────────────────────────────────────────────────────────────────

local sounds: { Sound } = {}
local cursor = 0
local function play(definition: any)
	if not AudioConfig.isConfigured(definition) then
		return
	end
	cursor = cursor % 4 + 1
	local sound = sounds[cursor]
	if not sound or not sound.Parent then
		sound = Instance.new("Sound")
		sound.Name = "FL_HealSound"
		sound.Parent = SoundService
		sounds[cursor] = sound
		trove:add(sound)
	end
	sound.SoundId = AudioConfig.pickId(definition)
	sound.Volume = definition.volume
	sound.PlaybackSpeed = definition.pitchMin + math.random() * (definition.pitchMax - definition.pitchMin)
	SoundCut.set(sound, definition, sound.PlaybackSpeed)
	sound:Play()
end

--[[ The first aid itself: one recording that goes on while the use does and is let go with it,
     whether the kit was spent or not. ]]
local aid: Sound? = nil
local function hush()
	local sound = aid
	if not sound then
		return
	end
	aid = nil
	local fade = TweenService:Create(sound, TweenInfo.new(0.25), { Volume = 0 })
	fade.Completed:Once(function()
		sound:Destroy()
	end)
	fade:Play()
end

local function heal()
	hush()
	local definition = AudioConfig.Survivor.KitUse
	if not AudioConfig.isConfigured(definition) then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "FL_FirstAid"
	sound.SoundId = AudioConfig.pickId(definition)
	sound.Volume = definition.volume
	sound.Parent = SoundService
	sound:Play()
	aid = sound
end

-- ── the arms ────────────────────────────────────────────────────────────────

--[[ One of the player's own arms, brought to size. ViewmodelArms builds it along a gun that
     is not there; here every part of it is placed anew each frame. ]]
local function newArm(parent: Model, left: boolean): Arm
	local built = Instance.new("Model")
	ViewmodelArms.build(
		built,
		player.Character,
		CFrame.identity,
		Vector3.zero,
		Vector3.zAxis,
		if left then ViewmodelArms.LeftChain else ViewmodelArms.RightChain,
		if left then "Left Arm" else "Right Arm"
	)
	local chain = if left then ViewmodelArms.LeftChain else ViewmodelArms.RightChain
	local hand = built:FindFirstChild(chain[3]) :: BasePart?
	local fore = built:FindFirstChild(chain[2]) :: BasePart?
	local upper = built:FindFirstChild(chain[1]) :: BasePart?
	local alongZ = false
	local function size(part: BasePart, long: number)
		local scale = ACROSS / math.max(part.Size.X, part.Size.Z, 0.05)
		part.Size = Vector3.new(part.Size.X * scale, long, part.Size.Z * scale)
	end
	if hand or fore then
		hand = hand or fore
		if hand ~= fore then
			size(hand :: BasePart, HealPose.HandLong)
		end
		if fore then
			size(fore, HealPose.ForeLong)
		end
		if upper then
			size(upper, UPPER_LONG)
		end
	else
		local single = built:FindFirstChild(if left then "Left Arm" else "Right Arm") :: BasePart?
		if single then
			-- One piece from the fingers to the elbow.
			size(single, HealPose.HandLong + HealPose.ForeLong)
			hand, fore = single, nil
			upper = single:Clone()
			upper.Size = Vector3.new(single.Size.X, UPPER_LONG, single.Size.Z)
		else
			hand = built:FindFirstChild("FL_Hand") :: BasePart
			fore = built:FindFirstChild("FL_Forearm") :: BasePart
			alongZ = true
			hand.Size = Vector3.new(ACROSS, HealPose.HandLong, ACROSS)
			fore.Size = Vector3.new(ACROSS * 0.94, ACROSS * 0.94, HealPose.ForeLong)
			upper = fore:Clone()
			upper.Size = Vector3.new(ACROSS * 0.92, UPPER_LONG, ACROSS * 0.92)
		end
	end
	(hand :: BasePart).Parent = parent
	if fore then
		fore.Parent = parent
	end
	if upper then
		upper.Parent = parent
	end
	built:Destroy()
	return { hand = hand :: BasePart, fore = fore, upper = upper, alongZ = alongZ, left = left }
end

--[[ A part that lies along an arm: its own Y up the arm toward the shoulder, and the side
     its palm is on turned the way the palm looks, which is +X on a left arm and -X on a
     right one. ]]
local function lying(at: Vector3, up: Vector3, palm: Vector3, left: boolean): CFrame
	local side = if left then palm else -palm
	side = side - up * side:Dot(up)
	side = if side.Magnitude > 1e-3 then side.Unit else up:Cross(Vector3.zAxis).Unit
	return CFrame.fromMatrix(at, side, up, side:Cross(up))
end

local function layArm(arm: Arm, pose: any, stage: CFrame, shoulder: Vector3)
	local wrist = pose.at - pose.fingers * HealPose.HandLong * 0.5
	local elbow = wrist + pose.arm * HealPose.ForeLong
	if not arm.fore then
		-- One piece bends nowhere: it lies the way the forearm would, and its end is the hand.
		local whole = arm.hand.Size.Y
		local middle = pose.at + pose.arm * (whole * 0.5 - HealPose.HandLong * 0.5)
		arm.hand.CFrame = stage * lying(middle, pose.arm, pose.palm, arm.left)
	else
		if arm.hand ~= arm.fore then
			arm.hand.CFrame = stage * lying(pose.at, -pose.fingers, pose.palm, arm.left)
		end
		-- A little way into the hand, so that a bent wrist shows no gap.
		local fore = lying((wrist + elbow) * 0.5 - pose.arm * 0.02, pose.arm, pose.palm, arm.left)
		if arm.alongZ then
			fore *= CFrame.Angles(math.pi / 2, 0, 0)
		end
		arm.fore.CFrame = stage * fore
	end
	if arm.upper then
		local way = shoulder - elbow
		way = if way.Magnitude > 0.05 then way.Unit else -Vector3.yAxis
		arm.upper.CFrame = stage * lying(elbow + way * (UPPER_LONG * 0.5 - 0.06), way, pose.palm, arm.left)
	end
end

-- ── the bandage ─────────────────────────────────────────────────────────────

--[[ Four flat pieces a turn, one on each side of the arm, each growing from the corner the
     roll came round to the corner it goes to next. An arm here is square, and a bandage
     round it has corners; round a rounder one it stands off a little in the middle of
     none and is close at them. ]]
local function layBands(current: Scene, pose: any, stage: CFrame)
	local onTop = HealPose.Top
	local along, near = HealPose.Across, HealPose.Near
	local thick = HealPose.Thick
	for index, band in current.bands do
		local quarter = index - 1
		local turn, side = quarter // 4, quarter % 4
		local grown = math.clamp(pose.wound * 4 - quarter + 0.5, 0, 1)
		-- The first piece begins half way up: the roll starts on top of the arm, not at its corner.
		if grown <= 0.02 or pose.wound <= 0.01 then
			band.Transparency = 1
			continue
		end
		band.Transparency = 0
		local out = if side == 0 then onTop elseif side == 1 then -near elseif side == 2 then -onTop else near
		local on = if side == 0 then -near elseif side == 1 then -onTop elseif side == 2 then near else onTop
		local flat = side % 2 == 0
		local reach = if flat then current.halfZ else current.halfX
		local wide = (if flat then current.halfX else current.halfZ) + thick
		-- Every turn lies over half of the one before it, so it stands a layer prouder.
		local layer = reach + thick * (0.5 + turn * 0.55)
		local long = wide * 2 * grown
		local from = HealPose.WrapFrom + HealPose.WrapWide * 0.5 + HealPose.WrapStep * (quarter / 4)
		local middle = HealPose.onArm(pose.left, from) + out * layer + on * (long * 0.5 - wide)
		band.Size = Vector3.new(HealPose.WrapWide, thick, long)
		-- Tilted by as much as it climbs along the arm on this side.
		local climb = -along * (HealPose.WrapStep * 0.25 / (wide * 2)) + on
		climb = climb.Unit
		band.CFrame = stage * CFrame.fromMatrix(middle, out:Cross(climb), out, climb)
	end
	local taped = pose.pressed
	current.tape.Transparency = if taped > 0.02 then 0 else 1
	if taped > 0.02 then
		local from = HealPose.WrapFrom + HealPose.WrapWide * 0.5 + HealPose.WrapStep * (HealPose.Turns - 0.35)
		current.tape.Size = Vector3.new(0.05, thick * 0.6, 0.12)
		current.tape.CFrame = stage
			* CFrame.fromMatrix(
				HealPose.onArm(pose.left, from)
					+ onTop * (current.halfZ + thick * (HealPose.Turns * 0.55 + 0.6)),
				along,
				onTop,
				along:Cross(onTop)
			)
	end
end

local function layLoose(current: Scene, pose: any, stage: CFrame)
	local roll = pose.roll
	local out = if roll then 0 else 1
	current.roll.Transparency, current.core.Transparency = out, out
	if roll then
		local thick = HealPose.rollThick(pose.rollLeft)
		current.roll.Size = Vector3.new(HealPose.RollWide, thick, thick)
		current.core.Size = Vector3.new(HealPose.RollWide * 1.04, 0.045, 0.045)
		current.roll.CFrame = stage * roll
		current.core.CFrame = stage * roll
	end
	local ends = pose.strip
	current.strip.Transparency = if ends then 0 else 1
	if ends then
		local way = ends[2] - ends[1]
		-- Round one's own arm it is as wide as the arm is long; between two hands it hangs flat to the eye.
		local flat = if current.kind == "Friend" then Vector3.yAxis else HealPose.Across
		local side = flat - way.Unit * flat:Dot(way.Unit)
		side = side.Unit
		current.strip.Size = Vector3.new(HealPose.WrapWide * 0.96, HealPose.Thick * 0.7, way.Magnitude)
		current.strip.CFrame = stage
			* CFrame.fromMatrix((ends[1] + ends[2]) * 0.5, side, way.Unit:Cross(side), way.Unit)
	end
end

-- ── a scene ─────────────────────────────────────────────────────────────────

local function newScene(kind: string, model: Model, seconds: number): Scene
	model.Name = "FL_HealHands"
	return {
		kind = kind,
		model = model,
		left = newArm(model, true),
		-- Pills and an injector take one hand. The other has the gun.
		right = if kind == "Quick" then nil else newArm(model, false),
		since = os.clock(),
		seconds = seconds,
		share = 0,
		gone = 0,
		leaving = nil,
		heard = 0,
	} :: any
end

-- A medkit on oneself or on a friend.
local function build(kind: string, seconds: number?): Scene
	local model = Instance.new("Model")
	local made = newScene(kind, model, seconds or 5)
	local kit = KitModel.new(KIT_WIDE)
	kit.model.Parent = model
	made.kit = kit
	local cylinder = Enum.PartType.Cylinder
	made.roll = KitModel.part(model, "Roll", Vector3.one * 0.1, GAUZE, nil, cylinder)
	made.core = KitModel.part(model, "Core", Vector3.one * 0.1, KitModel.Core, nil, cylinder)
	made.strip = KitModel.part(model, "Strip", Vector3.one * 0.1, GAUZE)
	made.tape = KitModel.part(model, "Tape", Vector3.one * 0.1, TAPE)
	made.bands = {}
	for index = 1, HealPose.Turns * 4 do
		made.bands[index] = KitModel.part(
			model,
			"Band",
			Vector3.one * 0.05,
			GAUZE:Lerp(GAUZE_EDGE, if (index - 1) // 4 % 2 == 0 then 0 else 0.5)
		)
	end
	local around = made.left.fore or made.left.hand
	made.halfX = around.Size.X * 0.5
	made.halfZ = (if made.left.alongZ then around.Size.Y else around.Size.Z) * 0.5
	return made
end

-- Pills or an injector, off the same model as its tile.
local function buildQuick(itemId: string): Scene
	local model = Instance.new("Model")
	local made = newScene("Quick", model, HealPose.QuickSeconds)
	made.injector = itemId == Enums.PillItem.Adrenaline
	local item, centre = ItemIcon.modelOf(itemId, Enums.Slot.Pills)
	if item and centre then
		local pivot = item:GetPivot()
		item.PrimaryPart = nil
		item.WorldPivot = CFrame.new(centre) * pivot.Rotation
		local low, high = math.huge, -math.huge
		for _, part in item:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
				local at = pivot:PointToObjectSpace(part.Position).Y
				low, high =
					math.min(low, at - part.Size.Magnitude * 0.3),
					math.max(high, at + part.Size.Magnitude * 0.3)
			end
		end
		item:ScaleTo(item:GetScale() * QUICK_TALL / math.max(high - low, 0.05))
		item.Parent = model
		made.item = item
	end
	return made
end

local function lay(current: Scene, share: number, stage: CFrame)
	if current.kind == "Quick" then
		local left, item = HealPose.quick(share, current.injector, ACROSS * 0.5)
		layArm(current.left, left, stage, LEFT_SHOULDER)
		if current.item then
			current.item:PivotTo(stage * item)
		end
		return
	end
	local pose = HealPose.kit(share, math.max(current.halfX, current.halfZ), current.kind)
	current.kit:takeRoll(share >= 0.285)
	current.kit:place(stage * pose.kit, pose.open)
	layArm(current.left, pose.left, stage, LEFT_SHOULDER)
	layArm(current.right, pose.right, stage, RIGHT_SHOULDER)
	layBands(current, pose, stage)
	layLoose(current, pose, stage)
end

--[[ What is heard on the way, each once: the case, a pull of the bandage for every turn,
     and the end pressed down. The bandage's own long sound comes from the server when the
     kit is spent, for everybody. ]]
local function hear(current: Scene)
	local wanted = 0
	if current.kind ~= "Quick" then
		local share = current.share
		wanted = if share < 0.2
			then 0
			elseif share < 0.4 then 1
			else 1 + math.floor(math.min(HealPose.turnsAt(share) + 0.35, HealPose.Turns))
	end
	if wanted > current.heard then
		current.heard = wanted
		play(if wanted == 1 then AudioConfig.Survivor.KitOpen else AudioConfig.Survivor.BandageTurn)
	end
end

-- ── what else is in the picture ─────────────────────────────────────────────

local HANDS_MOUNT = "FL_CarriedHands"

--[[ A Classic weapon is a real Tool, and the medkit in the hands is a real model on the arm:
     both are seen in first person and neither is ViewmodelController's to lower. The kit
     it blanks anew every frame, so that one only has to be blanked after it; a Tool nobody
     else touches, so it is put back by hand. ]]
local function hideHeld(on: boolean)
	local character = player.Character
	if on and character then
		local mount = character:FindFirstChild(HANDS_MOUNT)
		if mount then
			for _, part in mount:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = 1
				end
			end
		end
		local tool = character:FindFirstChildOfClass("Tool")
		if tool then
			for _, part in tool:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = 1
					hiddenTool[part] = true
				end
			end
		end
	elseif next(hiddenTool) ~= nil then
		for part in hiddenTool do
			part.LocalTransparencyModifier = 0
		end
		table.clear(hiddenTool)
	end
end

local function drop()
	if scene then
		scene.model:Destroy()
		scene = nil
	end
	hideHeld(false)
end

local function lowerGun(view: any, camera: Camera, by: number)
	local gun = view:getModel()
	if not gun or by == 0 then
		return
	end
	local at = camera.CFrame:ToObjectSpace(gun:GetPivot())
	local turn = CFrame.new(at.Position + GUN_DROP * by) * CFrame.Angles(GUN_TILT * by, 0, 0) * at.Rotation
	gun:PivotTo(camera.CFrame * turn)
end

-- The hands are the player's: they lag a turn of the head and give with every step, as the gun does.
local function carriedAlong(dt: number): Vector3
	local cameraController = Registry.find("CameraController")
	if not cameraController then
		return Vector3.zero
	end
	local yaw, pitch = cameraController:getLookAngles()
	local across = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
	local over = pitch - lastPitch
	lastYaw, lastPitch = yaw, pitch
	swayed.target = Vector3.new(
		math.clamp(-across * SWAY / math.max(dt, 1 / 240) / 60, -SWAY_MAX, SWAY_MAX),
		math.clamp(-over * SWAY / math.max(dt, 1 / 240) / 60, -SWAY_MAX, SWAY_MAX),
		0
	)
	local offset = swayed:update(dt)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and not UiMotion.isReduced() then
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		bobbed += speed * dt * 0.55
		local much = math.clamp(speed / GameConfig.Survivor.SprintSpeed, 0, 1)
		offset += Vector3.new(BOB.X * math.sin(bobbed), -BOB.Y * math.abs(math.sin(bobbed * 2)), 0) * much
	end
	return offset
end

local function toward(from: number, to: number, step: number): number
	return if from < to then math.min(from + step, to) else math.max(from - step, to)
end

local function step(dt: number)
	local current = scene
	if not current and gunDown.position == 0 then
		return
	end
	local camera = Workspace.CurrentCamera
	local view = Registry.find("ViewmodelController")
	if not camera or not view then
		drop()
		gunDown:reset(0)
		return
	end
	local now = os.clock()
	local making = now < wayUntil

	if current then
		if current.kind == "Quick" then
			current.share = math.min((now - current.since) / current.seconds, 1)
			if current.share >= 1 or making then
				current.leaving = current.leaving or HANDS_CUT
			end
		elseif not current.leaving then
			local uses = Registry.find("ItemUse")
			local kind, gone, whole = nil, 0, 1
			if uses then
				kind, gone, whole = uses:getUse()
			end
			if kind == current.kind then
				current.share = math.max(current.share, gone / whole)
			else
				current.leaving = HANDS_CUT
			end
		end
		local out = if current.leaving or making then 1 else 0
		current.gone = toward(current.gone, out, dt / (current.leaving or HANDS_CUT))
		if current.leaving and current.gone >= 1 then
			drop()
			current = nil
		end
	end

	--[[ Up again as soon as the hands start to go, not when they have gone: a gun that is
	     wanted is wanted now, and the two pass each other on the way. ]]
	gunDown.target = if current and not current.leaving and not making then 1 else 0
	--[[ Put down without haste, and wanted back at once. For pills it has to be gone before the
	     bottle is there, or there are two left hands: the one with the bottle, and the gun's. ]]
	gunDown.speed = if gunDown.target == 0 then 13 elseif current and current.kind == "Quick" then 20 else 9
	gunDown:update(math.min(dt, 0.05))
	if gunDown.target == 0 and math.abs(gunDown.position) < 0.002 and math.abs(gunDown.velocity) < 0.02 then
		gunDown:reset(0)
	end
	lowerGun(view, camera, gunDown.position)

	if not current then
		return
	end
	--[[ Out of the world while there is no first person to be in: a menu, a camera that is
	     somewhere else, a film. The use may well be going on, so it is put back after. ]]
	if view:isHidden() then
		current.model.Parent = nil
		hideHeld(false)
		return
	end
	local k = math.clamp(POSE_TAN / math.tan(math.rad(camera.FieldOfView) * 0.5), 0.7, 2.4)
	local down = current.gone * current.gone
	local offset = carriedAlong(dt) + HANDS_DROP * down + Vector3.new(0, 0, -(k - 1) * STAGE)
	lay(current, current.share, camera.CFrame * CFrame.new(offset))
	if current.model.Parent ~= camera then
		current.model.Parent = camera
	end
	hideHeld(not making)
	if not current.leaving then
		hear(current)
	end
end

-- ── what the player wants instead ───────────────────────────────────────────

local function armed(): boolean
	local view = Registry.find("ViewmodelController")
	local character = player.Character
	return (view ~= nil and view:getModel() ~= nil)
		or (character ~= nil and character:FindFirstChildOfClass("Tool") ~= nil)
end

--[[ The weapon has the picture for so many seconds. The server may well have ended the use
     by then, and if it has not, the hands come back to where they would have been. ]]
function HealHands:makeWay(seconds: number)
	if scene and armed() then
		wayUntil = math.max(wayUntil, os.clock() + seconds)
	end
end

function HealHands:init() end

function HealHands:start()
	local uses = Registry.find("ItemUse")
	if uses then
		trove:add(uses.began:connect(function(kind: string, seconds: number)
			drop()
			wayUntil = 0
			scene = build(kind, seconds)
			ViewmodelArms.release(player.Character)
			heal()
		end))
		trove:add(uses.ended:connect(function(kind: string, done: boolean)
			hush()
			if scene and scene.kind == kind and not scene.leaving then
				scene.leaving = if done then HANDS_DOWN else HANDS_CUT
				if done then
					scene.share = 1
				end
			end
		end))
		trove:add(uses.taken:connect(function(itemId: string)
			-- Not over a medkit: those hands have something in them.
			if not scene or scene.leaving then
				drop()
				scene = buildQuick(itemId)
				ViewmodelArms.release(player.Character)
			end
		end))
	end

	local input = Registry.find("InputController")
	if input and typeof(input.onBegan) == "function" then
		for action, seconds in WAY do
			trove:add(input:onBegan(input.Action[action]):connect(function()
				HealHands:makeWay(seconds)
			end))
		end
	end

	RunService:BindToRenderStep(RENDER_NAME, RENDER_PRIORITY, function(dt: number)
		-- For as long as the trigger is held, not only for the first shot of it, and for as
		-- long as they look down the sights, which are on the gun.
		if scene and input then
			local weapon = Registry.find("WeaponController")
			local aims = weapon ~= nil and typeof(weapon.isAiming) == "function" and weapon:isAiming()
			if aims or input:isDown(input.Action.Fire) then
				HealHands:makeWay(WAY.Fire)
			end
		end
		step(dt)
	end)
	trove:add(function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)
end

-- Whether the hands are doing something, for whoever would draw over them.
function HealHands:isBusy(): boolean
	return scene ~= nil
end

function HealHands:destroy()
	drop()
	hush()
	trove:destroy()
end

-- For the pictures and the proofs, which lay any moment without a clock.
HealHands._build, HealHands._buildQuick, HealHands._lay = build, buildQuick, lay

Registry.register("HealHands", HealHands)

return HealHands
