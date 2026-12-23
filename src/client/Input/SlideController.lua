--!strict
--[[
	SlideController — the slide, on the machine of whoever is sliding.

	CROUCH pressed at a run goes down on one leg and shoots forward, low, with a burst
	of speed that bleeds away. This decides when one starts, moves the body for as long
	as it lasts, and takes its hands off again however it ends. The numbers are
	GameConfig.Slide's, and what they come to on the floor is Shared/Util/SlideMotion's.

	── WHOSE BODY IT IS ────────────────────────────────────────────────────────
	The player's own: their client simulates it. So the slide starts here, on the frame
	the key goes down, and the server hears of it afterwards (SetSlideState). It agrees
	by setting FL_IsSliding, which is what everybody else's screen draws. If it does not,
	the player gets up again as soon as it is late.

	── WHAT MOVES IT ───────────────────────────────────────────────────────────
	A LinearVelocity in Plane mode. It holds the level half of the velocity and has no
	say over the rest, so gravity, stairs, the hip height and a jump all go on working.
	The Humanoid keeps walking underneath, at whatever speed the server last gave it,
	and loses: a Jockey steers somebody with the same thing at two and a half times
	their weight and is meant to be fought, and this one has FORCE_G. WalkSpeed is the
	server's, and is never touched.

	It is made for one slide and destroyed with it (`letGo`, which every ending goes
	through), so there is nothing to put back and nothing that could be left on.

	── WHAT HAPPENS TO THE CROUCH ──────────────────────────────────────────────
	A press that comes to a slide is a HOLD, whatever TOGGLE CROUCH says. Still down at
	the end, they are crouched, and let go of, they are up. One rule for all four ways
	the two toggles can be set, and none of them leaves anybody low with no key down:
	see holdsCrouch, which InputController asks.

	Under a thumb it is all a little different, because a thumb cannot stay on CROUCH and
	fire. There a short tap leaves them crouched and the next one gets them up. Never at a
	run, where the button is for sliding, and never past a jump, a menu or a new body:
	see standUp.

	── AND AFTER THE FLOOR ─────────────────────────────────────────────────────
	A jump out of it, or an edge, ends the slide and not the speed. The same mover
	carries them through the air, because the Humanoid would pull them back to the
	speed of a crouch within a few frames, and lets go as they land.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BigBody = require(Shared.Util.BigBody)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local SlideMotion = require(Shared.Util.SlideMotion)
local SurvivorPoseConfig = require(Shared.Config.SurvivorPoseConfig)
local Trove = require(Shared.Util.Trove)

local CalloutWheel = require(script.Parent.Parent.UI.CalloutWheel)
local FreeCursor = require(script.Parent.Parent.UI.FreeCursor)
local SlideDust = require(script.Parent.Parent.Effects.SlideDust)
local SlideTackle = require(script.Parent.SlideTackle)

local PA = Attributes.Player
local SLIDE = GameConfig.Slide
local STATE = Enums.SurvivorState
local WALK_OF_RUN = GameConfig.Survivor.NormalWalkSpeed / GameConfig.Survivor.SprintSpeed

--[[ What the mover may pull with, in weights of the body: far more than a Humanoid
     walks with, and still something a wall wins against. ]]
local FORCE_G = 12

--[[ A wall. The body going less than this much of the speed it was asked for, the way
     it was asked to go, for this long: three frames, because the first step of a
     staircase takes one. ]]
local BLOCKED_SHARE = 0.5
local BLOCKED_TIME = 0.05
--[[ And a wall only brushed: the body goes along it, slower and another way, and the
     slide goes along with the body. From this much of a turn that nobody steered (its
     cosine, about six degrees), and this much of the speed gone with it. ]]
local BRUSHED = 0.994
local BRUSH_COST = 0.985

--[[ How long the floor may be gone before it is really gone. A body going down a slope
     at this speed is off the ground for moments at a time, and what is under it then is
     still the slope: within NEAR_FLOOR of its feet, and no longer than HOP_TIME. ]]
local OFF_FLOOR_TIME = 0.12
local HOP_TIME = 0.4
local NEAR_FLOOR = 2.5
-- Upward, in studs a second: a jump. Stairs throw a body up by 25 at the very most.
local JUMP_SPEED = 30

-- Further than this in one frame, and somebody has put the body somewhere else.
local MOVED = 15

--[[ How far ahead of a slide the Commons in its way are looked for: where it will be by
     the time the server has knocked one aside and this screen has heard, and a body's
     width more. ]]
local LOOK_TIME = 0.1
local LOOK_EXTRA = 3

-- The slope is the body's own rise over its run, over about this long: it knows stairs too.
local GRADE_TIME = 0.1
local GRADE_MAX = 0.8

--[[ How long the server has to agree, on top of the round trip. After that it has
     refused: no wind, or it never saw them run. ]]
local ANSWER_TIME = 0.3
-- And what an attribute takes on top of it: a frame of the server's, and its turn to be sent.
local SETTLE_TIME = 0.1

--[[ A thumb off CROUCH again this soon has tapped it, and any later has held it. ]]
local TAP_TIME = 0.35
--[[ How long a tap is believed with no word from the server yet. Longer than a round trip
     should ever be: two quick taps on a phone with a bad signal are still down and up. ]]
local TAP_BELIEVED = 1

--[[ Slower than this when they land, or in the wait for a slide that could not start
     yet, there is nothing to slide with: a wall got them. ]]
local STOPPED = 4

--[[ States with feet on the floor. FloorMaterial alone goes on naming the floor for a
     moment after a jump has left it. ]]
local ON_FEET = table.freeze({
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Landed] = true,
	[Enum.HumanoidStateType.GettingUp] = true,
})
-- And the ones that are simply being off it. In any other (a ladder, water, a seat) there is no slide.
local IN_AIR = table.freeze({
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Freefall] = true,
})

type Body = { character: Model, humanoid: Humanoid, root: BasePart }

type Slide = {
	body: Body,
	motion: SlideMotion.Motion,
	attachment: Attachment,
	mover: LinearVelocity,
	burst: number, -- the speed it began at
	lean: number, -- which way the view leans: 1 left, -1 right
	beganAt: number,
	asked: boolean, -- a frame has gone by with the mover on, so the body can be held to it
	position: Vector3,
	grade: number,
	blocked: number, -- seconds
	offFloor: number, -- seconds
	flying: boolean, -- the slide is over and its speed is not
	agreed: boolean, -- FL_IsSliding has been seen for this one
	stale: boolean, -- it was still set from the last one when this began
}

local SlideController = {}

-- Whether a press on CROUCH would now start one, each time that changes.
SlideController.readyChanged = Signal.new() -- (ready: boolean)

local player = Players.LocalPlayer
local trove = Trove.new()
local input: any = nil
local weapon: any = nil

local body: Body? = nil
local slide: Slide? = nil
local ready = false
local readyAt = 0 -- os.clock() of the end of the wait between two

--[[ The run a slide would come out of. ]]
local run = {
	at = -math.huge, -- when they were last really running
	speed = 0, -- and how fast
	leftAt = nil :: number?, -- since when there has been no floor, while there is none
}

--[[ The press of CROUCH that is waited on, or held. ]]
local press = {
	at = 0,
	lasts = 0, -- until when it is still worth a slide; 0 for nothing waiting
	ours = false, -- it came to a slide or is a thumb's, so it is a hold
	thumb = false, -- it is the touch pad's
	tap = false, -- and leaves them crouched, if the thumb is soon off it again
	stays = false, -- as the last one did
	--[[ What the server was told about crouching last, for as long as FL_IsCrouching may
	     still be answering something older. See isCrouched. ]]
	told = nil :: boolean?,
	toldAt = 0,
}

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.CollisionGroup = "Survivor"
floorParams.RespectCanCollide = true

-- ── the body, and whether it is free to ─────────────────────────────────────

local function currentBody(): Body?
	local character = player.Character
	local known = body
	if known and known.character == character and known.humanoid.Parent and known.root.Parent then
		return known
	end
	body = nil
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and humanoid and root and root:IsA("BasePart") then
		body = { character = character, humanoid = humanoid, root = root }
	end
	return body
end

local function tell(crouched: boolean)
	press.told = crouched
	press.toldAt = os.clock()
end

local function planar(velocity: Vector3): Vector3
	return Vector3.new(velocity.X, 0, velocity.Z)
end

--[[ On their feet, or on their way back to them: not down, pinned, dead or watching,
     which is also what an infected player in Versus is, not a walrus, and not sitting
     in anything. ]]
local function free(b: Body): boolean
	local state = Attributes.get(player, PA.State, "")
	if state ~= STATE.Healthy and state ~= STATE.Hurt then
		return false
	end
	if
		Attributes.get(player, PA.IsWalrus, false) == true
		or Attributes.get(player, PA.ManningTurret, false) == true
	then
		return false
	end
	local humanoid = b.humanoid
	return humanoid.Health > 0 and not humanoid.Sit and not humanoid.PlatformStand and not b.root.Anchored
end

local function typing(): boolean
	return (TextChatService :: any).ChatInputBarConfiguration.IsFocused == true
end

--[[ And somebody is playing. Every menu, the shop, the solo pause and a cutscene switch
     InputController off; the shop before a round leaves the feet alone and takes the
     mouse; Roblox's own menu and its chat say nothing to anybody. ]]
local function attended(): boolean
	if
		not input
		or not input:isEnabled()
		or FreeCursor.isHeld()
		or CalloutWheel.isUp()
		or GuiService.MenuIsOpen
	then
		return false
	end
	if UserInputService:GetFocusedTextBox() then
		return false
	end
	-- A place without the chat's own bar has nothing to be typing in.
	local ok, busy = pcall(typing)
	return not (ok and busy)
end

local function onFloor(b: Body): boolean
	return b.humanoid.FloorMaterial ~= Enum.Material.Air and ON_FEET[b.humanoid:GetState()] == true
end

--[[ How fast is running: clearly more than they would walk at just now. WalkSpeed is what
     the server gave them for a run, with adrenaline, the gun's weight and whatever is
     dragging on their legs already in it, so a walk is its share of that. Aiming is the
     one thing a walk does not have: down the sights of a rifle nobody is running, and
     the key crouches. ]]
local function runningSpeed(b: Body): number
	local walk = b.humanoid.WalkSpeed * WALK_OF_RUN
	if weapon and weapon:isAiming() then
		local definition = weapon:getDefinition()
		if definition and definition.aimWalkSpeedScale > 0 then
			walk *= definition.walkSpeedScale / definition.aimWalkSpeedScale
		end
	end
	return walk * SLIDE.RunMargin
end

--[[ Keeps `run` up to date. In the air they are as good as running for as long as they
     were when they left the floor, and touching down says so again. ]]
local function follow(b: Body, now: number)
	if onFloor(b) then
		local leftAt = run.leftAt
		run.leftAt = nil
		if leftAt and leftAt - run.at <= SLIDE.RunMemory and now - leftAt <= SLIDE.AirMemory then
			run.at = now
		end
		if Attributes.get(player, PA.IsSprinting, false) == true then
			local speed = planar(b.root.AssemblyLinearVelocity).Magnitude
			if speed >= runningSpeed(b) then
				run.at = now
				run.speed = speed
			end
		end
	elseif not run.leftAt then
		-- Off a ladder or out of the water is not out of a run.
		local state = b.humanoid:GetState()
		run.leftAt = if IN_AIR[state] or ON_FEET[state] then now else -math.huge
	end
end

-- Whether a press on CROUCH, now, would come to a slide.
local function couldSlide(now: number): boolean
	local b = currentBody()
	if slide or now < readyAt or not b then
		return false
	end
	local since = run.leftAt or now
	if since - run.at > SLIDE.RunMemory or now - since > SLIDE.AirMemory then
		return false
	end
	return Attributes.get(player, PA.SlideWind, false) == true and free(b) and attended()
end

--[[ Whether CROUCH under a thumb, now, is for sliding: they are, or a press would start
     one, or they are pushing on and only the wait between two is against it, or their
     wind, or a long way down. ]]
local function atRun(now: number): boolean
	if slide or couldSlide(now) then
		return true
	end
	local b = currentBody()
	return b ~= nil
		and b.humanoid.MoveDirection.Magnitude > WALK_OF_RUN
		and (now < readyAt or (run.leftAt or now) - run.at <= SLIDE.RunMemory)
end

local function roundTrip(): number
	local ok, ping = pcall((player :: any).GetNetworkPing, player)
	return if ok and typeof(ping) == "number" then math.clamp(ping, 0, 1) else 0
end

--[[ Up from a crouch that a tap left them in, with nothing holding it. For whatever ends
     one without another tap: a jump, a menu, the app going away, another body, another
     kind of input. What the server drops by itself (going down) it has dropped already. ]]
local function standUp()
	if press.stays then
		press.stays = false
		Remotes.Event.SetCrouchState:FireServer(false)
		tell(false)
	end
end

-- ── the end of one ──────────────────────────────────────────────────────────

local function footsteps()
	local controller = Registry.find("FootstepController")
	if controller and typeof(controller.refresh) == "function" then
		controller:refresh()
	end
end

--[[ No longer sliding, whatever the body does next. ]]
local function getUp(s: Slide)
	SlideTackle.over()
	SlideDust.set(player, false)
	Remotes.Event.SetSlideState:FireServer(false)
	footsteps()
end

--[[ Hands off. ]]
local function letGo()
	local s = slide
	if not s then
		return
	end
	slide = nil
	s.mover:Destroy()
	s.attachment:Destroy()
	readyAt = os.clock() + SLIDE.Cooldown
	if not s.flying then
		getUp(s)
	end
end

-- Off the floor with everything they have. What is left is flight, and no slide.
local function takeOff(s: Slide, jumped: boolean)
	SlideMotion.leave(s.motion, jumped)
	s.flying = true
	s.blocked = 0
	getUp(s)
end

-- ── the start of one ────────────────────────────────────────────────────────

local function begin(b: Body, going: Vector3, now: number)
	local root = b.root
	local motion = SlideMotion.begin(going.Unit * math.max(going.Magnitude, run.speed))

	--[[ At the middle of the weight, not of the root: a pull beside it would tip the
	     body, and a rifle and a kit on somebody's back are enough to move it. ]]
	local attachment = Instance.new("Attachment")
	attachment.Name = "FL_Slide"
	attachment.Position = root.CFrame:PointToObjectSpace(root.AssemblyCenterOfMass)
	attachment.Parent = root

	local mover = Instance.new("LinearVelocity")
	mover.Name = "FL_Slide"
	mover.Attachment0 = attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	mover.PrimaryTangentAxis = Vector3.xAxis
	mover.SecondaryTangentAxis = Vector3.zAxis
	mover.PlaneVelocity = Vector2.new(motion.heading.X, motion.heading.Z) * motion.speed
	mover.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	mover.ForceLimitsEnabled = true
	mover.MaxForce = root.AssemblyMass * Workspace.Gravity * FORCE_G
	mover.Parent = root

	local held = input:isDown(input.Action.Crouch)
	press.lasts = 0
	press.ours = held
	press.tap = false
	press.stays = false
	slide = {
		body = b,
		motion = motion,
		attachment = attachment,
		mover = mover,
		burst = motion.speed,
		-- Away from the leg that is out in front, unless they are going the other way.
		lean = if motion.heading:Dot(root.CFrame.RightVector) < -0.35 then -1 else 1,
		beganAt = now,
		asked = false,
		position = root.Position,
		grade = 0,
		blocked = 0,
		offFloor = 0,
		flying = false,
		agreed = false,
		stale = Attributes.get(player, PA.IsSliding, false) == true,
	}

	Remotes.Event.SetSlideState:FireServer(true)
	--[[ Said again, as the hold that it is now. With TOGGLE CROUCH on the press may have
	     been the second tap of two in the air, and with either it may have been let go
	     of while it waited for them to land. ]]
	Remotes.Event.SetCrouchState:FireServer(held)
	tell(held)
	SlideTackle.start()
	SlideDust.set(player, true)
	footsteps()
end

--[[ Starts the slide a press asked for, as soon as there can be one and for as long as
     the press is worth it. ]]
local function answer(now: number)
	if press.lasts <= 0 then
		return
	end
	local b = currentBody()
	if not b or slide then
		press.lasts = 0
		return
	end
	--[[ Held down through the air it goes on counting until just after they land. ]]
	if run.leftAt and input:isDown(input.Action.Crouch) and now - press.at <= SLIDE.AirMemory then
		press.lasts = math.max(press.lasts, now + BLOCKED_TIME)
	end
	if now > press.lasts then
		press.lasts = 0
		return
	end
	if run.leftAt or not couldSlide(now) then
		return
	end
	local going = planar(b.root.AssemblyLinearVelocity)
	if going.Magnitude < STOPPED then
		press.lasts = 0
		return
	end
	begin(b, going, now)
end

local function onPress()
	local now = os.clock()
	local s = slide
	if s and not s.flying then
		press.ours = true -- pressed again on the way: see holdsCrouch
		tell(true)
		return
	end
	press.at = now
	press.lasts = now + SLIDE.PressMemory
	press.ours = press.thumb
	press.told = nil
	if press.thumb then
		local b = currentBody()
		if b and free(b) then
			tell(true)
		end
		--[[ The button said CROUCH when it was pressed, and that is what it does. ]]
		if not atRun(now) then
			press.lasts = 0
		end
	end
	answer(now)
end

local function onRelease()
	if press.ours then
		press.ours = false
		tell(false)
	end
end

-- ── one frame of one ────────────────────────────────────────────────────────

--[[ Whether something solid is close under the feet, for a body the engine says is on
     no floor. Asked only then. ]]
local function floorBelow(b: Body): boolean
	local ignore: { Instance } = { b.character }
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	floorParams.FilterDescendantsInstances = ignore
	local reach = SurvivorPoseConfig.standHeight(b.character) + NEAR_FLOOR
	return Workspace:Raycast(b.root.Position, Vector3.new(0, -reach, 0), floorParams) ~= nil
end

--[[ Holds the body to what it was asked for, and says whether it is getting nowhere. ]]
local function heldUp(s: Slide, dt: number): boolean
	if not s.asked then
		s.asked = true
		return false
	end
	local motion = s.motion
	local real = planar(s.body.root.AssemblyLinearVelocity)
	if real:Dot(motion.heading) < motion.speed * BLOCKED_SHARE then
		s.blocked += dt
		return s.blocked >= BLOCKED_TIME
	end
	s.blocked = 0
	local speed = real.Magnitude
	if speed < motion.speed * BRUSH_COST and real:Dot(motion.heading) < speed * BRUSHED then
		motion.heading = real / speed
		motion.speed = speed
	end
	return false
end

--[[ Whether the server still has them sliding. Until it has answered once it is given
     its time, and after that its word ends it. ]]
local function refused(s: Slide, now: number): boolean
	if Attributes.get(player, PA.IsSliding, false) == true then
		s.agreed = s.agreed or not s.stale
		return false
	end
	s.stale = false
	return s.agreed or now - s.beganAt > roundTrip() + ANSWER_TIME
end

local function onTheFloor(s: Slide, dt: number, now: number)
	local b = s.body
	local position = b.root.Position
	local moved = position - s.position
	s.position = position
	local distance = planar(moved).Magnitude
	if distance > MOVED or refused(s, now) or heldUp(s, dt) then
		letGo()
		return
	end

	if onFloor(b) then
		s.offFloor = 0
	else
		local state = b.humanoid:GetState()
		if not IN_AIR[state] and not ON_FEET[state] then
			letGo()
			return
		end
		s.offFloor += dt
		if state == Enum.HumanoidStateType.Jumping or b.root.AssemblyLinearVelocity.Y > JUMP_SPEED then
			takeOff(s, true)
			return
		end
		if s.offFloor > HOP_TIME or (s.offFloor > OFF_FLOOR_TIME and not floorBelow(b)) then
			takeOff(s, false)
			return
		end
	end

	if distance > 0.05 then
		local grade = math.clamp(moved.Y / distance, -GRADE_MAX, GRADE_MAX)
		s.grade += (grade - s.grade) * math.min(dt / GRADE_TIME, 1)
	end
	SlideMotion.step(s.motion, dt, s.grade, b.humanoid.MoveDirection)
	if SlideMotion.over(s.motion, input:isDown(input.Action.Crouch)) then
		letGo()
		return
	end
	--[[ A Tank ends it where he stands: over a body this low there is nothing of him to
	     run into. And nobody behind him is in the way. ]]
	local open = BigBody.ahead(b.root.Position, s.motion.heading)
	if open <= s.motion.speed * dt then
		letGo()
		return
	end
	local ahead = s.motion.speed * (roundTrip() + LOOK_TIME) + LOOK_EXTRA
	SlideTackle.step(b.root, s.motion.heading, math.min(ahead, open))
end

local function inTheAir(s: Slide, dt: number)
	SlideMotion.glide(s.motion, dt, s.body.humanoid.MoveDirection)
	-- The floor it has only just left still counts as one for a frame or two.
	local landed = s.motion.age > OFF_FLOOR_TIME and onFloor(s.body)
	if landed or s.motion.age >= SLIDE.AirTime or heldUp(s, dt) then
		letGo()
	end
end

local function step(dt: number)
	local now = os.clock()
	local b = currentBody()
	local s = slide
	if s then
		if not b or b.character ~= s.body.character or not free(b) or not attended() then
			letGo()
		elseif s.flying then
			inTheAir(s, dt)
		else
			onTheFloor(s, dt, now)
		end
	end
	s = slide
	if s then
		-- Written the frame it was worked out, before the body is moved by it.
		s.mover.PlaneVelocity = Vector2.new(s.motion.heading.X, s.motion.heading.Z) * s.motion.speed
	end
	SlideTackle.tidy(b and b.root, now)
	if press.stays and not (input:isEnabled() and input:isTouchScheme()) then
		standUp()
	end
	if b and not slide then
		follow(b, now)
		answer(now)
	end

	local could = couldSlide(now)
	if could ~= ready then
		ready = could
		SlideController.readyChanged:fire(ready)
	end
end

-- ── what the rest of the client asks ────────────────────────────────────────

--[[ Whether this player is sliding, on the floor. Not from the attribute: that comes a
     round trip after the key. ]]
function SlideController:isSliding(): boolean
	return slide ~= nil and not slide.flying
end

--[[ Whether a press on CROUCH right now would start one. ]]
function SlideController:canSlide(): boolean
	return couldSlide(os.clock())
end

--[[
	Whether they are crouched, as the server will have it by the time anything sent now
	gets there.

	FL_IsCrouching is a round trip behind the key, and the cone of a shot is worked out
	on both machines (WeaponController, BallisticsService). CROUCH let go of as they jump
	out of a slide left this one drawing a crouch's cone while the server fired a wider
	one. So for the press a slide came out of, what the server was told goes for the
	round trip, and the attribute after that. Not until the two agree: while the answer
	to the press is still on its way they do, and then it comes.
]]
function SlideController:isCrouched(): boolean
	if press.told ~= nil then
		if os.clock() - press.toldAt <= roundTrip() + SETTLE_TIME then
			return press.told
		end
		press.told = nil
	end
	return Attributes.get(player, PA.IsCrouching, false) == true
end

--[[
	How CROUCH works for this edge of it. True: as a hold, so the server hears what the
	button did, down or up. False: it hears nothing. Nil: as TOGGLE CROUCH says.
	InputController asks, before it tells anybody that the button has moved.

	On a key it is a hold for the press a slide came out of, and for one in the middle of a
	slide, which means stay down. `byThumb` is the pad's own button, really pressed or
	really let go of. There it always is a hold, but for a short tap: that leaves them
	crouched, unless they were already, or are at a run. A menu that lets go of the button
	for them is not a tap.
]]
function SlideController:holdsCrouch(isDown: boolean, byThumb: boolean?): boolean?
	local now = os.clock()
	if isDown then
		press.thumb = byThumb == true
		press.tap = false
		if press.thumb and not atRun(now) then
			local b = currentBody()
			local low = self:isCrouched() or (press.stays and now - press.toldAt < TAP_BELIEVED)
			press.tap = b ~= nil and free(b) and not low
		end
		press.stays = false
		return if press.thumb or self:isSliding() then true else nil
	end
	if press.tap then
		press.tap = false
		if byThumb and now - press.at <= TAP_TIME then
			press.ours = false
			press.stays = true
			return false
		end
	end
	return if press.ours then true else nil
end

--[[ For the view and the gun: how much of the burst is left, 1 as it starts and 0 as it
     ends, and which way to lean (1 left, -1 right). 0 when there is no slide. ]]
function SlideController:getRush(): (number, number)
	local s = slide
	if not s or s.flying then
		return 0, 1
	end
	local rest = s.motion.run * SLIDE.EndsAt
	return math.clamp((s.motion.speed - rest) / math.max(s.burst - rest, 1), 0, 1), s.lean
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function SlideController:start()
	input = Registry.find("InputController")
	weapon = Registry.find("WeaponController")
	if not input then
		warn("[SlideController] no InputController; nobody here can slide")
		return
	end
	trove:add(input:onBegan(input.Action.Crouch):connect(onPress))
	trove:add(input:onEnded(input.Action.Crouch):connect(onRelease))

	trove:add(input:onBegan(input.Action.Jump):connect(standUp))
	trove:add(input:onBegan(input.Action.Sprint):connect(standUp))

	-- What nothing can be asked about afterwards. The rest is looked at every frame.
	for _, gone in { UserInputService.WindowFocusReleased, player.CharacterRemoving } do
		trove:connect(gone, letGo)
		trove:connect(gone, standUp)
	end

	SlideDust.start(trove)
	--[[ Before the body is moved, so what is asked of it this frame is what it does. ]]
	trove:connect(RunService.PreSimulation, step)
end

function SlideController:destroy()
	letGo()
	SlideTackle.tidy(nil, math.huge)
	trove:destroy()
end

Registry.register("SlideController", SlideController)

return SlideController
