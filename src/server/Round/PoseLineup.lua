--!nonstrict
--[[
	PoseLineup — the Poses test switch: stand-in survivors in every pose, and
	four switches that put a real survivor into one.

	── WHY ──────────────────────────────────────────────────────────────────────
	The survivor poses (downed, hanging off a ledge, pinned, dead, sliding) are
	drawn by each client on the OTHER survivors' bodies (SurvivorPoseController).
	Nobody ever sees their own, so a tester on their own sees none of them, and
	most of them need a special, a ledge or a second player to set up at all.
	This stands a mannequin in every pose, in every kind of rig, in front of the
	tester: a survivor body with no player, tagged Attributes.PoseMannequinTag,
	which the poser treats exactly like a teammate, reading the
	Attributes.PoseMannequin values off the model instead of a player's
	FL_State, FL_PinnedBy and the rest. Drivers on one Heartbeat keep them doing
	something: shooting, being revived, being clawed, being pulled up.

	The other four switches act on a REAL survivor through SurvivorService, the
	way the game would, so a second client can watch the real thing.

	── VALUES (everything after "Poses:", any case) ─────────────────────────────
	  (nothing)          the whole lineup, built again from scratch
	  off                everything this file made goes: the lineup, the test
	                     walls, the stand-in specials, a tongue end and a
	                     partner link it put on a player. Nobody's state is
	                     changed, but a pin whose stand-in goes is let go by
	                     SurvivorService's own check
	  cycle              every 4 s each column swaps between its state and
	                     Healthy (the Corpse column: Dead and Healthy; the Slide
	                     and Heal columns: at it and not), to show every way in and out;
	                     again to stop. Builds the lineup if there is none
	  <Column>           one column, every row (the names are in COLUMNS)
	  down:<name>        SurvivorService:incapacitate. Works under God; a third
	                     down kills, and the line says so before it happens
	  hang:<name>        a test wall four studs ahead and SurvivorService:
	                     ledgeHang off its top. Refused under God, which stands
	                     a caught survivor straight back on the lip
	  pin:<Kind>:<name>  a stand-in Hunter, Tongue (or Smoker), Charger or Jockey
	                     where the real one would be, named on their body by an
	                     FL_PosePartner link as a mannequin's partner is, and
	                     SurvivorService:setPinned with it
	  up:<name>          revive (down or hanging) or let go (pinned), and that
	                     player's test props go
	<name> is a Player.Name or DisplayName in any case; left out, it is the
	first player with a body. The real-player switches only show on ANOTHER
	client, so they want a Test with two players.

	── THE LINEUP ───────────────────────────────────────────────────────────────
	In front of the first player with a body, along the way they face. Five rows
	of rigs, 14 to 46 studs ahead: a copy of that player's own character (the
	real joint type and the real gun on the back and in the hands), their look
	rebuilt as R15 and as R6, and Roblox's plain block body as R15 and as R6.
	Twenty columns across: the fourteen floor, standing and pinned poses facing
	the player, then the six ledge columns side-on to their walls so the walls
	never hide the rows behind. Each mannequin's label reads
	"<column> · <row> · <joint type>".

	Nothing in it moves once it stands, the ridden column included. That one
	used to be walked round a circle by a CFrame write every Heartbeat, and these
	bodies are anchored. Its joints held (the alpha61 probe read every gap as 0.00,
	on the server and on the client), but a client drew its arms, legs and rifle
	trailing studs behind the trunk, which looks like a body torn apart and is not
	one. A rider's lean needs a moving body, so the poser makes one up for a
	mannequin (JockeyRide in SurvivorPoseSelect.build).

	Studio only: run() refuses anywhere else, and TestSwitches only ever calls
	it from a listener that exists only in Studio.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnimationCache = require(Shared.Util.AnimationCache)
local AnimationConfig = require(Shared.Config.AnimationConfig)
local Attributes = require(Shared.Net.Attributes)
local EngineCompat = require(Shared.Util.EngineCompat)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)
local SurvivorPoseConfig = require(Shared.Config.SurvivorPoseConfig)
local Trove = require(Shared.Util.Trove)

--[[ For Hunter.ridePose: the HunterFend column's Hunter, and a pin with the
     floor pin off, stand exactly where the real Hunter's ride puts it. ]]
local Hunter = require(script.Parent.Parent.Infected.Specials.Hunter)

local PM = Attributes.PoseMannequin
local PA = Attributes.Player
local STATE = Enums.SurvivorState
local KIND = Enums.Infected
local LINEUP = SurvivorPoseConfig.Lineup
local PIN = SurvivorPoseConfig.Hunter

local PoseLineup = {}

--[[ Where everything goes, in studs. Rows are measured ahead of the player
     who asked; columns run across, a step apart, with a wider gap before the
     ledge bank and extra room on the left of each Smoker column for its
     Smoker (see columnOffsets). A ledge mannequin's root is LedgeRootUp over
     its floor and its wall's top is LedgeWall.Y, which puts the lip 2.6 above
     the root, as MapConfig.Ledges.HangDrop does for a real catch. A cell's
     floor is looked for between FloorAbove over and FloorBelow under the
     player's own: a step or a slope is found, a table top is not. ]]
local LAYOUT = table.freeze({
	Rows = table.freeze({ 14, 22, 30, 38, 46 }),
	RowNames = table.freeze({ "Live", "Look R15", "Look R6", "Block R15", "Block R6" }),
	ColumnStep = 7,
	BankGap = 10,
	LedgeRootUp = 5,
	LedgeWall = Vector3.new(6, 7.6, 2),
	FloorAbove = 2.5,
	FloorBelow = 3.5,
	LabelUp = 3.6,
})

--[[ The Heartbeat drivers' clocks, in seconds: the cycle swap, the Corpse
     column's moment down before it dies and how long it then stays dead
     before it goes round again, the Downed column's shots (each with the next
     pitch in ShotPitches, degrees) and reloads, and the revive and the pull-up
     ramps (rise, then hold at full).

     ClockWrap is how far a plain Ledge or Downed column's PoseMannequin.Clock
     is wound back each time its time in state reaches it, so that time stays
     between 0 and ClockWrap however long the lineup stands. The poser counts
     a hang from LedgeHangTime - Ledge.LateBefore (45 s) on as LedgeLate, and
     a down from Downed.WeakFrom (90 s) on as weakening, so with the Clock
     left alone every plain ledge column went one-handed 45 s after a build,
     well inside the time it takes to look over the lineup, and the downed
     ones slumped from 90 s. Only the LedgeLate column is meant to look late. ]]
local DRIVE = table.freeze({
	CycleEvery = 4,
	CorpseAfter = 1.5,
	CorpseFor = 10,
	ClockWrap = 40,
	ShotEvery = 1.5,
	ShotPitches = table.freeze({ -20, 0, 25 }),
	ReloadEvery = 10,
	ReloadFor = 2,
	ReviveRise = 5,
	ReviveHold = 1,
	PullRise = 1,
	PullHold = 2,
	FullHealth = 100,
})

--[[ The hang switch's wall: Wall is width, height and depth, its near face
     Ahead studs in front of the player, and the survivor hangs Out studs off
     that face. Ramp is the wedge at its right-hand end (width, height, run),
     so a second player can walk up to the lip and do a real pull-up. ]]
local HANG = table.freeze({
	Wall = Vector3.new(10, 8, 2),
	Ahead = 4,
	Out = 1.2,
	Ramp = Vector3.new(4, 8, 12),
})

--[[ How far in front of a real survivor the pin switch stands a Smoker and a
     Charger. Six is the Smoker's own reel stop (Tongue.lua REEL_ARRIVE); three
     is where a Charger's slam leaves its victim (Charger.lua's landing). ]]
local PIN_AHEAD = table.freeze({
	Tongue = 6,
	Charger = 3,
})

--[[ The tongue, drawn as Tongue.lua drawLine draws it: from the Smoker's mouth
     to an attachment on the victim's root, dead straight, with Tongue.lua's
     attachment names (the poser finds a real Smoker by the beam's End).
     Thinner, so it reads as a stand-in. ]]
local TONGUE = table.freeze({
	From = Vector3.new(0, 1.2, -0.6),
	Width = 0.25,
	Color = Color3.fromRGB(150, 41, 44),
	Start = "FL_TongueFrom",
	End = "FL_TongueTo",
	Beam = "FL_Tongue",
})

--[[ The pistol in a Downed hand and the block on a lying back, built as
     CarryVisualService builds the real ones so they move, and the block hides,
     the same way: a gun at the hand's grip point, a little forward and turned
     4 degrees out (its HAND_OFFSET), in an FL_CarriedHands model; a kit on the
     back in an FL_CarriedBack model. ]]
local MOUNT = table.freeze({
	Pistol = Enums.Weapon.M1911A1,
	PistolClass = "Pistol",
	HandOffset = CFrame.new(0, 0, -0.25) * CFrame.Angles(0, math.rad(-4), 0),
	HandDrop = 0.5,
	Hands = "FL_CarriedHands",
	Back = "FL_CarriedBack",
	BackBlock = Vector3.new(1, 1, 0.5),
})

--[[ Where the specials put their victims, from the specials themselves: the
     carried survivor ahead of the Charger (SurvivorPoseConfig.Charger, the
     same numbers as Charger.lua CARRY_OFFSET), the slammed one dropped at its
     feet (Charger.lua's landing), and the Jockey on the shoulders
     (SurvivorPoseConfig.Jockey, Jockey.lua's ride). ]]
local CARRY_OFFSET = CFrame.new(table.unpack(SurvivorPoseConfig.Charger.VictimOffset))
local PUMMEL_LANDING = CFrame.new(0, -1, -3)
local RIDER_OFFSET = CFrame.new(table.unpack(SurvivorPoseConfig.Jockey.RiderOffset))

--[[ The kinds the pin switch takes, in lower case. "smoker" is the name most
     people will type for the Tongue. ]]
local PIN_KINDS = table.freeze({
	hunter = KIND.Hunter,
	tongue = KIND.Tongue,
	smoker = KIND.Tongue,
	charger = KIND.Charger,
	jockey = KIND.Jockey,
})

--[[ Which special a column's partner is. ]]
local PARTNER_KIND = table.freeze({
	Seat = KIND.Hunter,
	Ride = KIND.Hunter,
	Smoker = KIND.Tongue,
	Carry = KIND.Charger,
	Pummel = KIND.Charger,
	Jockey = KIND.Jockey,
})

--[[ One column, every field filled so a reader never meets a nil:
     key       the pose key, and what a single-column value is called
     label     what its mannequins' labels and names say
     state     the survivor state it shows
     pinnedBy  the pinning kind, "" for none (Struggle's unknown pin is "")
     variant   "Fend" to show a Hunter pin without the floor pin, "Slide" a
               slide and "Heal" and "HealFriend" a medkit, which are no state
               of their own
     partner   which stand-in special stands with it (PARTNER_KIND), or nil
     reach     how far to the mannequin's right its Smoker stands
     hit, hitEvery  health clawed off, and how often (the special's damage and
               cooldown, so the jolts land on the special's own rhythm)
     ledge, gap  a ledge column, and its wall's gap (nil: no wall, a free hang)
     clock     seconds already spent in the state (LedgeLate starts late)
     wraps     its Clock is wound back DRIVE.ClockWrap at a time (a ledge or
               downed column with no head start: see DRIVE)
     driver    "Downed", "Revive", "Pull" or "Corpse", or nil
     bank      1 for the floor and pin bank, 2 for the ledge bank
     single    whether a single-column value builds it
     floor     a pose that lies on the floor (a back kit is added)
     pistol    holds the pistol (the downed poses and the slide) ]]
local function column(fields: { [string]: any }): { [string]: any }
	local pose = SurvivorPoseConfig.Poses[fields.key]
	local clock = fields.clock or 0
	return table.freeze({
		key = fields.key,
		label = fields.label or fields.key,
		state = fields.state,
		pinnedBy = fields.pinnedBy or "",
		variant = fields.variant or "",
		partner = fields.partner,
		reach = fields.reach or 0,
		hit = fields.hit or 0,
		hitEvery = fields.hitEvery or 0,
		ledge = fields.ledge == true,
		gap = fields.gap,
		clock = clock,
		wraps = clock == 0 and (fields.ledge == true or fields.state == STATE.Incapacitated),
		driver = fields.driver,
		bank = fields.bank or 1,
		single = fields.single ~= false,
		floor = pose ~= nil and pose.anchor == "floor",
		pistol = fields.key == "Downed" or fields.key == "DownedRevive" or fields.key == "Slide",
	})
end

--[[ The twenty columns, left to right. The health ticks are each special's
     own damage and cooldown (InfectedConfig): a Hunter's 6 every 0.55 s, and
     so on. The Smoker stands 10 studs off for the drag and 6 for the hold,
     either side of SurvivorPoseConfig.Fit's 6.3, and to the mannequin's
     RIGHT, so the turn toward it is tested. The three Ledge gaps are the
     wall distances the pose was checked at; only the 1.2 one is built by a
     single "Ledge" value. ]]
local COLUMNS = {
	column({ key = "Downed", state = STATE.Incapacitated, driver = "Downed" }),
	column({ key = "DownedRevive", state = STATE.Incapacitated, driver = "Revive" }),
	column({
		key = "HunterPin",
		state = STATE.Pinned,
		pinnedBy = KIND.Hunter,
		partner = "Seat",
		hit = 6,
		hitEvery = 0.55,
	}),
	column({
		key = "HunterFend",
		state = STATE.Pinned,
		pinnedBy = KIND.Hunter,
		variant = "Fend",
		partner = "Ride",
		hit = 6,
		hitEvery = 0.55,
	}),
	column({
		key = "SmokerDrag",
		state = STATE.Pinned,
		pinnedBy = KIND.Tongue,
		partner = "Smoker",
		reach = 10,
	}),
	column({
		key = "SmokerHold",
		state = STATE.Pinned,
		pinnedBy = KIND.Tongue,
		partner = "Smoker",
		reach = 6,
		hit = 5,
		hitEvery = 0.8,
	}),
	column({ key = "ChargerCarry", state = STATE.Pinned, pinnedBy = KIND.Charger, partner = "Carry" }),
	column({
		key = "ChargerPummel",
		state = STATE.Pinned,
		pinnedBy = KIND.Charger,
		partner = "Pummel",
		hit = 11,
		hitEvery = 1.1,
	}),
	column({
		key = "JockeyRide",
		state = STATE.Pinned,
		pinnedBy = KIND.Jockey,
		partner = "Jockey",
		hit = 4,
		hitEvery = 0.7,
	}),
	column({ key = "Struggle", state = STATE.Pinned }),
	column({ key = "Corpse", state = STATE.Dead, driver = "Corpse" }),
	column({ key = "Slide", state = STATE.Healthy, variant = "Slide" }),
	column({ key = "HealKneel", state = STATE.Healthy, variant = "Heal" }),
	column({ key = "HealFriend", state = STATE.Healthy, variant = "HealFriend" }),
	column({
		key = "Ledge",
		label = "Ledge 0.4",
		state = STATE.LedgeHanging,
		ledge = true,
		gap = 0.4,
		bank = 2,
		single = false,
	}),
	column({
		key = "Ledge",
		label = "Ledge 1.2",
		state = STATE.LedgeHanging,
		ledge = true,
		gap = 1.2,
		bank = 2,
	}),
	column({
		key = "Ledge",
		label = "Ledge 2.5",
		state = STATE.LedgeHanging,
		ledge = true,
		gap = 2.5,
		bank = 2,
		single = false,
	}),
	column({ key = "LedgeFree", state = STATE.LedgeHanging, ledge = true, bank = 2 }),
	column({
		key = "LedgeLate",
		state = STATE.LedgeHanging,
		ledge = true,
		gap = 1.2,
		clock = 50,
		bank = 2,
	}),
	column({
		key = "LedgePull",
		state = STATE.LedgeHanging,
		ledge = true,
		gap = 1.2,
		driver = "Pull",
		bank = 2,
	}),
}

--[[ The single-column values, by lower-case key, and their names for the
     refusal that lists every value. ]]
local SINGLE: { [string]: any } = {}
local SINGLE_NAMES: { string } = {}
for _, spec in COLUMNS do
	if spec.single then
		SINGLE[string.lower(spec.key)] = spec
		table.insert(SINGLE_NAMES, spec.key)
	end
end

local NO_SURVIVORS = "SurvivorService is not registered, so there is no survivor to act on"

--[[ The lineup that stands now, or nil: { trove, entries, startedAt,
     cycleFrom, corpseFrom }. Each real player's test props live in their own
     trove, so a switch on one player never touches another's. ]]
local lineup = nil
local cycleOn = false
local building = false
local generation = 0
local playerTroves: { [Player]: any } = {}

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ SurvivorPoseConfig.standHeight with the root handed in: a body that is not
     in the world yet may not have its Humanoid.RootPart filled in, and these
     are measured before they are placed. The same formula, so a mannequin
     stands at exactly the height the poser expects it to. ]]
local function standOf(model: Model, root: BasePart): number
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return 3
	end
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		local leg = model:FindFirstChild("Left Leg")
		local legHeight = if leg and leg:IsA("BasePart") then leg.Size.Y else 2
		return math.max(legHeight + root.Size.Y / 2 + humanoid.HipHeight, 1)
	end
	return math.max(humanoid.HipHeight + root.Size.Y / 2, 1)
end

--[[ How far a special's root stands over its feet, measured off the rig as it
     was built. A supplied infected rig can report R6 while built with R15
     limb names, so its Humanoid's numbers are not trusted to stand it on the
     floor; its own feet are. ]]
local function restHeightOf(model: Model, root: BasePart): number
	local lowest = math.huge
	for _, part in RigUtil.getBodyParts(model) do
		local frame, size = part.CFrame, part.Size
		local below = math.abs(frame.RightVector.Y) * size.X / 2
			+ math.abs(frame.UpVector.Y) * size.Y / 2
			+ math.abs(frame.LookVector.Y) * size.Z / 2
		lowest = math.min(lowest, frame.Position.Y - below)
	end
	if lowest == math.huge then
		return 3
	end
	return math.max(root.Position.Y - lowest, 0.5)
end

local function flatOf(direction: Vector3): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
end

--[[ For every floor this file looks for: survivors, the horde and the
     mannequins and stand-ins are looked through, collidable things only. The
     test walls are NOT looked through, because they are floors too. ]]
local function floorParams(): RaycastParams
	local ignore: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	local folder = Workspace:FindFirstChild(LINEUP.Folder)
	if folder then
		for _, name in { LINEUP.Bodies, LINEUP.Partners } do
			local sub = folder:FindFirstChild(name)
			if sub then
				table.insert(ignore, sub)
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return params
end

local function floorBelow(position: Vector3, depth: number, params: RaycastParams): number?
	local hit = Workspace:Raycast(position, Vector3.new(0, -depth, 0), params)
	return if hit then hit.Position.Y else nil
end

--[[ The lineup's folder and one of its three subfolders, made on first use. ]]
local function subFolder(name: string): Folder
	local folder = Workspace:FindFirstChild(LINEUP.Folder)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = LINEUP.Folder
		folder.Parent = Workspace
	end
	local sub = folder:FindFirstChild(name)
	if not sub then
		sub = Instance.new("Folder")
		sub.Name = name
		sub.Parent = folder
	end
	return sub
end

--[[ A plain anchored prop: a test wall or a ramp. Collidable and queryable,
     so a survivor stands on it and the ledge pose's rays find it. ]]
local function prop(className: string, name: string, size: Vector3, frame: CFrame): BasePart
	local part = Instance.new(className)
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Anchored = true
	part.CanCollide = true
	part.CanQuery = true
	part.CanTouch = false
	part.Material = Enum.Material.Concrete
	part.Color = Color3.fromRGB(120, 118, 112)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

--[[ Every CollectionService tag off a copy. A character copied off a player
     would otherwise carry whatever marks a real survivor's body, and the
     systems that look for those would take a mannequin for one. ]]
local function stripTags(model: Model)
	for _, instance in model:GetDescendants() do
		for _, tag in CollectionService:GetTags(instance) do
			CollectionService:RemoveTag(instance, tag)
		end
	end
	for _, tag in CollectionService:GetTags(model) do
		CollectionService:RemoveTag(model, tag)
	end
end

--[[ Moves a whole model so its root lands on `target`. ]]
local function place(model: Model, root: BasePart, target: CFrame)
	model:PivotTo(target * root.CFrame:ToObjectSpace(model:GetPivot()))
end

-- ── stand-in specials ───────────────────────────────────────────────────────

--[[ A special's rig, as the factory builds it for a spawn, made inert: every
     part anchored, walked through and invisible to raycasts, so nothing can
     shoot it, bump it or be blocked by it. It is never in Workspace.Infected,
     so no service mistakes it for a live special; SurvivorService only needs
     it parented and with health, which is how its pin watchdog decides a pin
     still holds. ]]
local function buildPartner(factory: any, kind: string, name: string): (Model?, BasePart?)
	if not factory or typeof(factory.buildInfectedRig) ~= "function" then
		return nil, nil
	end
	local ok, model = pcall(factory.buildInfectedRig, factory, kind)
	if not ok or typeof(model) ~= "Instance" or not model:IsA("Model") then
		return nil, nil
	end
	local root = RigUtil.getRoot(model)
	if not root then
		model:Destroy()
		return nil, nil
	end
	model.Name = name
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
		elseif descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
	stripTags(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.BreakJointsOnDeath = false
		pcall(function()
			humanoid.EvaluateStateMachine = false
		end)
	end
	return model, root
end

--[[ A special standing on the floor at `spot`, facing `toward`. `spot` is
     given at floor height: the floor is looked for a little above and below
     it, and is taken to be at it when nothing is found. ]]
local function standingAt(
	model: Model,
	root: BasePart,
	spot: Vector3,
	toward: Vector3,
	params: RaycastParams
): CFrame
	local height = restHeightOf(model, root)
	local floorY = floorBelow(spot + Vector3.new(0, 4, 0), 10, params) or spot.Y
	local at = Vector3.new(spot.X, floorY + height, spot.Z)
	local facing = Vector3.new(toward.X, at.Y, toward.Z)
	if (facing - at).Magnitude < 1e-3 then
		return CFrame.new(at)
	end
	return CFrame.lookAt(at, facing)
end

--[[ The Smoker's tongue between a stand-in and a victim's root. The tongue end
     on the victim is handed back: on a real player it is this file's to
     remove, since it sits on their body rather than inside the stand-in. ]]
local function addTongue(smokerRoot: BasePart, victimRoot: BasePart): Attachment
	local from = Instance.new("Attachment")
	from.Name = TONGUE.Start
	from.Position = TONGUE.From
	from.Parent = smokerRoot

	local to = Instance.new("Attachment")
	to.Name = TONGUE.End
	to.Parent = victimRoot

	local beam = Instance.new("Beam")
	beam.Name = TONGUE.Beam
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Color = ColorSequence.new(TONGUE.Color)
	beam.Width0 = TONGUE.Width
	beam.Width1 = TONGUE.Width
	beam.CurveSize0 = 0
	beam.CurveSize1 = 0
	beam.Segments = 1
	beam.FaceCamera = true
	beam.Parent = from
	return to
end

-- ── the row rigs ────────────────────────────────────────────────────────────

local function cloneCharacter(character: Model): (Model?, string?)
	local archivable = character.Archivable
	character.Archivable = true
	local ok, copy = pcall(character.Clone, character)
	character.Archivable = archivable
	if not ok then
		return nil, tostring(copy)
	end
	if not copy then
		return nil, "Clone returned nothing"
	end
	return copy, nil
end

--[[ The idle clip Roblox's Animate script would play on this body, read
     before the script itself is stripped. ]]
local function idleIdOf(model: Model): string?
	local animate = model:FindFirstChild("Animate")
	local idle = animate and animate:FindFirstChild("idle")
	local animation = idle and idle:FindFirstChildOfClass("Animation")
	if animation and animation.AnimationId ~= "" then
		return animation.AnimationId
	end
	return nil
end

--[[ "AnimationConstraint" for a body on Roblox's avatar joint upgrade, where
     the joints are AnimationConstraints rather than Motor6Ds. The live row is
     the one that tells the tester which their own avatar is. ]]
local function jointTypeOf(model: Model): string
	for _, descendant in model:GetDescendants() do
		if
			descendant:IsA("AnimationConstraint") and not descendant:FindFirstAncestorWhichIsA("Accoutrement")
		then
			return "AnimationConstraint"
		end
	end
	return "Motor6D"
end

--[[
	Turns a fresh rig into a row's template, which every column then copies.

	Inert, the way a stand-in has to be: scripts gone (a copied character
	carries the player's Animate and Health scripts), a Tool gone (the engine
	holds one, not CarryVisualService's mount, so `carry` could not put it away
	on the ledges), sounds and a spawn force field gone (a copy of a body
	mid-round would otherwise play its sounds and wear its bubble eighteen
	times over), this file's own props gone (a copy of a player the pin switch
	holds carries its partner link and tongue end, and the poser would read that
	stale link before the column's own), tags gone, every part walked through
	and invisible to raycasts and massless, and only the root anchored, so the
	joints still move the limbs. The Humanoid shows no name or health bar, never
	breaks its joints, and runs no state machine, so it never tries to stand up,
	fall over or walk. An Animator is put back if the rig has none: the clips
	are played on the server so they replicate.
]]
local function prepareTemplate(
	name: string,
	model: Model,
	liveIdle: string?,
	liveKind: string?
): (any?, string?)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		model:Destroy()
		return nil, "it has no Humanoid or HumanoidRootPart"
	end
	local kind = RigUtil.rigTypeOf(model)
	--[[ Its own Animate's idle first; the live character's only on a body of
	     the same build, since an R15 clip moves nothing on an R6 rig. ]]
	local idle = idleIdOf(model) or (if kind == liveKind then liveIdle else nil)

	for _, descendant in model:GetDescendants() do
		if
			descendant:IsA("LuaSourceContainer")
			or descendant:IsA("Tool")
			or descendant:IsA("Sound")
			or descendant:IsA("ForceField")
			or (descendant:IsA("ObjectValue") and descendant.Name == LINEUP.PartnerLink)
			or (descendant:IsA("Attachment") and descendant.Name == TONGUE.End)
		then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = descendant == root
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.Massless = true
		end
	end
	stripTags(model)

	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.PlatformStand = false
	pcall(function()
		humanoid.EvaluateStateMachine = false
	end)
	if humanoid.MaxHealth > 0 then
		humanoid.Health = humanoid.MaxHealth
	end
	if not humanoid:FindFirstChildOfClass("Animator") then
		local animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	model.Name = name
	return { model = model, name = name, kind = kind, jointType = jointTypeOf(model), idle = idle }, nil
end

--[[ A rig from a HumanoidDescription, by the newest name this engine has for
     the call. It loads the avatar's assets, so it yields. ]]
local function fromDescription(description: Instance?, rigType: Enum.HumanoidRigType): (Model?, string?)
	if not description then
		return nil, "the anchor player has no applied HumanoidDescription"
	end
	local create = EngineCompat.method(
		Players,
		"CreateHumanoidModelFromDescriptionAsync",
		"CreateHumanoidModelFromDescription"
	)
	local ok, model = pcall(create, Players, description, rigType)
	if not ok then
		return nil, tostring(model)
	end
	if typeof(model) ~= "Instance" or not model:IsA("Model") then
		return nil, "no model came back"
	end
	return model, nil
end

--[[
	The five row templates, in LAYOUT.RowNames order, with a note for each row
	that could not be built. YIELDS: two of these load an avatar.

	The plain body is Instance.new("HumanoidDescription"), which is what
	HumanoidDescription.new() makes; the global itself is not one selene
	knows, and the instance is the same thing.
]]
local function buildTemplates(character: Model): ({ any }, { string })
	local templates, notes = {}, {}
	local names = LAYOUT.RowNames
	local liveIdle = idleIdOf(character)
	local liveKind = RigUtil.rigTypeOf(character)

	local function add(name: string, model: Model?, err: string?)
		if not model then
			table.insert(notes, string.format("%s skipped (%s)", name, err or "nothing was built"))
			return
		end
		local template, why = prepareTemplate(name, model, liveIdle, liveKind)
		if template then
			table.insert(templates, template)
		else
			table.insert(notes, string.format("%s skipped (%s)", name, why or "?"))
		end
	end

	add(names[1], cloneCharacter(character))

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local described = nil
	if humanoid then
		local ok, result = pcall(humanoid.GetAppliedDescription, humanoid)
		described = if ok then result else nil
	end
	add(names[2], fromDescription(described, Enum.HumanoidRigType.R15))
	add(names[3], fromDescription(described, Enum.HumanoidRigType.R6))

	local blank = Instance.new("HumanoidDescription")
	add(names[4], fromDescription(blank, Enum.HumanoidRigType.R15))
	add(names[5], fromDescription(blank, Enum.HumanoidRigType.R6))
	blank:Destroy()
	if described then
		described:Destroy()
	end
	return templates, notes
end

-- ── a mannequin ─────────────────────────────────────────────────────────────

--[[ Where a hand holds a gun, in the limb's own space: CarryVisualService
     handGrip, to the stud. ]]
local function gripOf(limb: BasePart): CFrame
	local attachment = limb:FindFirstChild("RightGripAttachment")
	if attachment and attachment:IsA("Attachment") then
		return attachment.CFrame * MOUNT.HandOffset
	end
	return CFrame.new(0, -limb.Size.Y * MOUNT.HandDrop, 0) * MOUNT.HandOffset
end

--[[
	Puts one part of a prop at `offset` in the limb's own space and holds it
	there: a Weld with the offset written in C0, as CarryVisualService holdAt
	does it, never a WeldConstraint. Unanchored, since an anchored part ignores
	its weld, and as inert as the body it hangs on.

	This is where the WeldConstraint went wrong, and the only place it did. These
	bodies are dressed before they enter the world, and their joints place them
	afresh as they enter it: a copy of a live character, say, drops the arm it was
	frozen holding out. The pistol had been lined up with the hand before that and
	the WeldConstraint took its offset after, so the gun kept to where the hand had
	been: two studs off in alpha61's Live row, beside the helmet, and exactly one
	along the hand in Look R15, the same on the server and on every client. An
	offset that is written down does not care when the body moves.
]]
local function holdAt(limb: BasePart, part: BasePart, offset: CFrame)
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CFrame = limb.CFrame * offset
	local weld = Instance.new("Weld")
	weld.C0 = offset
	weld.Part0 = limb
	weld.Part1 = part
	weld.Parent = part
end

--[[
	The pistol in the right hand. Whatever a live copy was holding goes first:
	a downed survivor holds their sidearm. Lined up the way CarryVisualService
	holdPose lines a gun up, by the "Grip" attachment the factory puts on every
	weapon (the middle of the model if there is none), then every part held to
	the hand (holdAt).
]]
local function mountPistol(model: Model, factory: any): boolean
	local limb = model:FindFirstChild("RightHand") or model:FindFirstChild("Right Arm")
	if not limb or not limb:IsA("BasePart") then
		return false
	end
	if not factory or typeof(factory.buildWeaponModel) ~= "function" then
		return false
	end
	local ok, weapon = pcall(factory.buildWeaponModel, factory, MOUNT.Pistol)
	if not ok or typeof(weapon) ~= "Instance" or not weapon:IsA("Model") then
		return false
	end
	local held = model:FindFirstChild(MOUNT.Hands)
	if held then
		held:Destroy()
	end
	weapon.Name = MOUNT.Hands

	local hold = weapon:GetBoundingBox()
	for _, descendant in weapon:GetDescendants() do
		if descendant:IsA("Attachment") and descendant.Name == "Grip" then
			local host = descendant.Parent
			if host and host:IsA("BasePart") then
				hold = host.CFrame * descendant.CFrame
			end
			break
		end
	end
	local toHand = gripOf(limb) * hold:Inverse()
	for _, descendant in weapon:GetDescendants() do
		if descendant:IsA("BasePart") then
			holdAt(limb, descendant, toHand * descendant.CFrame)
		end
	end
	weapon.Parent = model
	return true
end

--[[ A kit-sized block on the back of the chest, for the poses that lie on it.
     A live copy that is already wearing its real kit keeps that instead. ]]
local function mountBackBlock(model: Model)
	if model:FindFirstChild(MOUNT.Back) then
		return
	end
	local chest = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	if not chest or not chest:IsA("BasePart") then
		return
	end
	local mount = Instance.new("Model")
	mount.Name = MOUNT.Back
	local block = Instance.new("Part")
	block.Name = "FL_BackBlock"
	block.Size = MOUNT.BackBlock
	block.Color = Color3.fromRGB(150, 48, 44)
	block.Material = Enum.Material.Fabric
	block.Parent = mount
	holdAt(chest, block, CFrame.new(0, 0, chest.Size.Z / 2 + MOUNT.BackBlock.Z / 2))
	mount.Parent = model
end

local function addLabel(model: Model, root: BasePart, text: string)
	local gui = Instance.new("BillboardGui")
	gui.Name = "FL_PoseLabel"
	gui.Adornee = root
	gui.Size = UDim2.fromOffset(320, 26)
	gui.StudsOffsetWorldSpace = Vector3.new(0, LAYOUT.LabelUp, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Parent = gui
	gui.Parent = model
end

local function loopTrack(animator: Animator, id: any, priority: Enum.AnimationPriority)
	if not id then
		return
	end
	local track = AnimationCache.load(animator, id)
	if not track then
		return
	end
	track.Priority = priority
	track.Looped = true
	track:Play(0)
end

--[[ The clips a real survivor's body would be playing under the pose: the
     hold for what is in its hands at Action (the pistol's own idle for the
     poses that hold it, Roblox's generic one otherwise), and Animate's idle at
     Core. The poser replaces them on every joint it owns, and blends back to
     them when it lets go, so a mannequin with nothing playing would show a
     release landing on the rest pose instead. ]]
local function playTracks(model: Model, spec: any, template: any)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local hold = nil
	if spec.pistol then
		local set = AnimationConfig.forWeaponClass(MOUNT.PistolClass)
		hold = set and set.idle
	else
		hold = AnimationConfig.SurvivorHold[template.kind]
	end
	loopTrack(animator, hold, Enum.AnimationPriority.Action)
	loopTrack(animator, template.idle, Enum.AnimationPriority.Core)
end

--[[ Writes a mannequin attribute only when it changes. ]]
local function write(entry: any, name: string, value: any)
	if entry.written[name] ~= value then
		entry.written[name] = value
		entry.model:SetAttribute(name, value)
	end
end

--[[ What a mannequin holds in the state it is in: nothing while it hangs from
     a ledge, and its gun for the rest, as CarryVisualService wantedKeys has it
     for a real survivor. The gun is kept outside the model meanwhile, and its
     Welds put it back in the hand wherever that has got to. ]]
local function carry(entry: any, state: string)
	local gun = entry.gun
	local parent = if state == STATE.LedgeHanging then nil else entry.model
	if gun and gun.Parent ~= parent then
		gun.Parent = parent
	end
end

--[[
	Builds one mannequin and its stand-in into `context` and returns its
	driver entry. Placed before it is parented, so it never appears for a
	frame anywhere else, and its clips start once it is in the world, since
	an Animator outside the world cannot load one.

	Where the root goes depends on the column: a ledge column hangs it at its
	wall, the Charger columns put it where the Charger's own code puts its
	victim (carried ahead of it, or dropped at its feet facing the way a slam
	leaves the body), and everything else stands it on its floor facing the
	player. The Corpse column starts down, not dead: the poser only holds a
	corpse for a body it saw alive (and drive puts it down again every so
	often, for a client that missed the first time).
]]
local function buildMannequin(context: any, template: any, spec: any, x: number, ahead: number): any
	local model = template.model:Clone()
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	model.Name = string.format("%s · %s", spec.label, template.name)
	local stand = standOf(model, root)

	local frame = context.frame
	local point = (frame * CFrame.new(x, 0, -ahead)).Position
	local cellY = floorBelow(
		Vector3.new(point.X, context.floorY + LAYOUT.FloorAbove, point.Z),
		LAYOUT.FloorAbove + LAYOUT.FloorBelow,
		context.params
	) or context.floorY
	local cell = Vector3.new(point.X, cellY, point.Z)
	local toPlayer = -frame.LookVector
	local up = Vector3.yAxis

	local partner, partnerRoot = nil, nil
	if spec.partner then
		partner, partnerRoot = buildPartner(
			context.factory,
			PARTNER_KIND[spec.partner],
			string.format("%s · %s · %s", spec.label, template.name, PARTNER_KIND[spec.partner])
		)
	end

	local rootFrame
	local partnerFrame = nil
	if spec.ledge then
		local at = cell + up * LAYOUT.LedgeRootUp
		rootFrame = CFrame.lookAt(at, at + frame.RightVector)
	elseif spec.partner == "Carry" and partner then
		local spot = cell + toPlayer * CARRY_OFFSET.Position.Z
		partnerFrame = standingAt(partner, partnerRoot, spot, spot + toPlayer, context.params)
		rootFrame = partnerFrame * CARRY_OFFSET
	elseif spec.partner == "Pummel" and partner then
		local spot = cell + toPlayer * PUMMEL_LANDING.Position.Z
		partnerFrame = standingAt(partner, partnerRoot, spot, spot + toPlayer, context.params)
		local landing = (partnerFrame * PUMMEL_LANDING).Position
		rootFrame = CFrame.new(landing.X, cellY + stand, landing.Z)
	else
		local at = cell + up * stand
		rootFrame = CFrame.lookAt(at, at + toPlayer)
	end
	place(model, root, rootFrame)

	if partner and not partnerFrame then
		if spec.partner == "Seat" and PIN.FloorPin then
			partnerFrame = SurvivorPoseConfig.hunterSeat(rootFrame, cellY, stand / 3)
		elseif spec.partner == "Seat" or spec.partner == "Ride" then
			partnerFrame = Hunter.ridePose(rootFrame)
		elseif spec.partner == "Smoker" then
			local spot = cell + rootFrame.RightVector * spec.reach
			partnerFrame = standingAt(partner, partnerRoot, spot, rootFrame.Position, context.params)
		else
			partnerFrame = rootFrame * RIDER_OFFSET
		end
	end

	if spec.pistol then
		mountPistol(model, context.factory)
	end
	if spec.floor then
		mountBackBlock(model)
	end
	if spec.partner == "Carry" then
		--[[ What the poser reads as "being carried", as Charger.lua's
		     beginCarry sets it on a real victim. ]]
		humanoid.PlatformStand = true
	end

	local gun = model:FindFirstChild(MOUNT.Hands)
	if gun then
		-- On its own, because a gun that is away is not inside the model it goes with.
		context.trove:add(gun)
	end

	local entry = {
		model = model,
		spec = spec,
		gun = gun,
		written = {},
		stateAt = os.clock(), -- when its State last changed, for the Clock wrap
		health = DRIVE.FullHealth,
		nextHit = os.clock() + spec.hitEvery,
		shots = 0,
	}
	local first = spec.state
	if spec.driver == "Corpse" then
		first = STATE.Incapacitated
	end
	write(entry, PM.State, first)
	carry(entry, first)
	write(entry, PM.PinnedBy, spec.pinnedBy)
	write(entry, PM.Progress, 0)
	write(entry, PM.Clock, spec.clock)
	write(entry, PM.Reloading, false)
	write(entry, PM.Health, DRIVE.FullHealth)
	write(entry, PM.Shot, 0)
	write(entry, PM.ShotPitch, 0)
	write(entry, PM.Variant, spec.variant)

	--[[ The wall goes into the world before the body that hangs from it. The
	     poser looks for one as the hang starts and keeps its answer, so a wall
	     that reached a client a frame later was never found: the body hung in
	     the open, and at 0.4 half inside it. ]]
	if spec.gap then
		local wall = prop(
			"Part",
			string.format("%s · %s · wall", spec.label, template.name),
			LAYOUT.LedgeWall,
			rootFrame
				* CFrame.new(
					0,
					LAYOUT.LedgeWall.Y / 2 - LAYOUT.LedgeRootUp,
					-(spec.gap + LAYOUT.LedgeWall.Z / 2)
				)
		)
		context.trove:add(wall)
		wall.Parent = context.props
	end
	--[[ And the stand-in, so the mannequin never arrives on a client pointing at
	     a partner that has not. ]]
	if partner then
		place(partner, partnerRoot, partnerFrame)
		context.trove:add(partner)
		partner.Parent = context.partners
		if spec.partner == "Smoker" then
			addTongue(partnerRoot, root)
		end
	end
	local link = Instance.new("ObjectValue")
	link.Name = LINEUP.PartnerLink
	link.Value = partner
	link.Parent = model
	addLabel(model, root, string.format("%s · %s · %s", spec.label, template.name, template.jointType))
	CollectionService:AddTag(model, Attributes.PoseMannequinTag)

	context.trove:add(model)
	model.Parent = context.bodies
	playTracks(model, spec, template)
	return entry
end

-- ── the drivers ─────────────────────────────────────────────────────────────

--[[ 0 to 1 over `rise` seconds, held at 1 for `hold`, then again. ]]
local function progressAt(age: number, rise: number, hold: number): number
	return math.min((age % (rise + hold)) / rise, 1)
end

--[[ Whether the Corpse column is down rather than dead, `since` seconds into
     its run: down for CorpseAfter, dead for CorpseFor, and round again. The
     poser holds a corpse only for a body it saw alive, so a client that
     joined late, or was still loading the lineup's rigs when the column
     died, saw it dead first and left it standing for good; going round gives
     every client a moment of it alive and then the fall. Each time round the
     poser takes the corpse straight back to Downed along the floor
     (SurvivorPoseController's chooseKey), never up through a crouch. Once
     only in cycle mode, whose Healthy beats already show every client the
     body alive before each death. ]]
local function corpseDown(since: number, looping: boolean): boolean
	if not looping then
		return since < DRIVE.CorpseAfter
	end
	return since % (DRIVE.CorpseAfter + DRIVE.CorpseFor) < DRIVE.CorpseAfter
end

--[[ The Clock a wrapping column shows `inState` seconds after its State last
     changed: its head start, wound back ClockWrap each time the time in state
     passes another ClockWrap (see DRIVE). The poser reads the Clock every
     frame, so a wind-back takes at once. A client that started watching late
     counts from its own first look, so it lands below zero, which every one
     of the poser's thresholds reads as early in the state. ]]
local function wrappedClock(clock: number, inState: number): number
	return clock - DRIVE.ClockWrap * math.floor(inState / DRIVE.ClockWrap)
end

--[[
	The one Heartbeat while a lineup stands. Every value is worked out from
	the clock each frame and written only when it changes, so a frame that
	is late or skipped loses nothing.
]]
local function drive()
	local current = lineup
	if not current then
		return
	end
	local now = os.clock()
	local age = now - current.startedAt
	local resting = cycleOn and math.floor((now - current.cycleFrom) / DRIVE.CycleEvery) % 2 == 1
	for _, entry in current.entries do
		local spec = entry.spec
		local state = spec.state
		if spec.driver == "Corpse" and corpseDown(now - current.corpseFrom, not cycleOn) then
			state = STATE.Incapacitated
		end
		if resting then
			state = STATE.Healthy
		end
		if entry.written[PM.State] ~= state then
			entry.stateAt = now
		end
		write(entry, PM.State, state)
		carry(entry, state)
		if spec.variant ~= "" and spec.state == STATE.Healthy then
			write(entry, PM.Variant, if resting then "" else spec.variant)
		end
		if spec.wraps then
			write(entry, PM.Clock, wrappedClock(spec.clock, now - entry.stateAt))
		end

		if spec.driver == "Downed" then
			local shot = math.floor(age / DRIVE.ShotEvery)
			if shot > entry.shots then
				entry.shots = shot
				--[[ The pitch first, so the shot that reads it is already
				     carrying it. ]]
				write(entry, PM.ShotPitch, DRIVE.ShotPitches[(shot - 1) % #DRIVE.ShotPitches + 1])
				write(entry, PM.Shot, shot)
			end
			write(entry, PM.Reloading, age % DRIVE.ReloadEvery >= DRIVE.ReloadEvery - DRIVE.ReloadFor)
		elseif spec.driver == "Revive" then
			write(entry, PM.Progress, progressAt(age, DRIVE.ReviveRise, DRIVE.ReviveHold))
		elseif spec.driver == "Pull" then
			write(entry, PM.Progress, progressAt(age, DRIVE.PullRise, DRIVE.PullHold))
		end

		if spec.hit > 0 and now >= entry.nextHit then
			entry.nextHit = now + spec.hitEvery
			entry.health -= spec.hit
			if entry.health <= 0 then
				entry.health = DRIVE.FullHealth
			end
			write(entry, PM.Health, entry.health)
		end
	end
end

-- ── lifetimes ───────────────────────────────────────────────────────────────

local function clearLineup(): number
	local current = lineup
	lineup = nil
	if not current then
		return 0
	end
	current.trove:destroy()
	return #current.entries
end

--[[ One player's test props, made on first use. ]]
local function propsOf(player: Player): any
	local trove = playerTroves[player]
	if not trove then
		trove = Trove.new()
		playerTroves[player] = trove
	end
	return trove
end

local function clearPlayer(player: Player): boolean
	local trove = playerTroves[player]
	playerTroves[player] = nil
	if not trove then
		return false
	end
	trove:destroy()
	return true
end

--[[ Everything this file made, and any build still loading its avatars is
     told to stop. Returns the mannequins and the players' prop sets removed.

     The one-build-at-a-time lock goes too. An avatar load that never came
     back used to hold it until the server restarted, turning every later
     Poses away as "still loading"; the stale build, if it ever returns, sees
     the generation has moved on and throws its rigs away. ]]
local function clearAll(): (number, number)
	generation += 1
	building = false
	local bodies = clearLineup()
	local players = 0
	for _, trove in playerTroves do
		trove:destroy()
		players += 1
	end
	table.clear(playerTroves)
	cycleOn = false
	local folder = Workspace:FindFirstChild(LINEUP.Folder)
	if folder then
		folder:Destroy()
	end
	return bodies, players
end

--[[ Lateral offsets for `columns`, centred on the player. A Smoker column's
     gap on its left grows by its reach: its Smoker stands to the mannequin's
     right, which for a mannequin facing the player is the lineup's left, and
     it then stands where a column would have, a whole step from the next. ]]
local function columnOffsets(columns: { any }): { number }
	local offsets = {}
	local x = 0
	for index, spec in columns do
		if index > 1 then
			x += if spec.bank ~= columns[index - 1].bank
				then LAYOUT.BankGap
				else LAYOUT.ColumnStep + spec.reach
		end
		offsets[index] = x
	end
	local middle = (offsets[1] + offsets[#offsets]) / 2
	for index, offset in offsets do
		offsets[index] = offset - middle
	end
	return offsets
end

local function firstBody(): (Player?, BasePart?)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return player, root
		end
	end
	return nil, nil
end

--[[
	Builds the lineup (or one column of it) and swaps it in for any lineup
	already standing. The avatars load first, and those are the only yields:
	if `off` came in meanwhile the build gives up rather than putting a
	lineup back up nobody asked for, and the old lineup stays until the new
	one is ready to replace it in a single frame.
]]
local function buildLineup(only: any?): (string, string)
	local anchor, anchorRoot = firstBody()
	if not anchor or not anchorRoot then
		return "refused", "no player has a body with a HumanoidRootPart to stand the lineup in front of"
	end
	local character = anchor.Character
	local params = floorParams()
	local stand = standOf(character, anchorRoot)
	local floorY = floorBelow(anchorRoot.Position, stand + 4, params) or (anchorRoot.Position.Y - stand)
	local origin = Vector3.new(anchorRoot.Position.X, floorY, anchorRoot.Position.Z)
	local frame = CFrame.lookAt(origin, origin + flatOf(anchorRoot.CFrame.LookVector))

	local myGeneration = generation
	local templates, notes = buildTemplates(character)
	if generation ~= myGeneration then
		for _, template in templates do
			template.model:Destroy()
		end
		return "refused", "Poses:off came in while the lineup was loading, so it was not put up"
	end
	if #templates == 0 then
		return "refused", "no row could be built: " .. table.concat(notes, "; ")
	end

	clearLineup()
	local trove = Trove.new()
	local current = {
		trove = trove,
		entries = {},
		startedAt = os.clock(),
		cycleFrom = os.clock(),
		corpseFrom = os.clock(),
	}
	lineup = current
	local factory = Registry.find("PlaceholderFactory")
	local context = {
		trove = trove,
		frame = frame,
		floorY = floorY,
		params = params,
		factory = factory,
		bodies = subFolder(LINEUP.Bodies),
		partners = subFolder(LINEUP.Partners),
		props = subFolder(LINEUP.Props),
	}

	local columns = if only then { only } else COLUMNS
	local offsets = columnOffsets(columns)
	local failed, firstError = 0, nil
	for row, template in templates do
		local ahead = LAYOUT.Rows[table.find(LAYOUT.RowNames, template.name) or row]
		for index, spec in columns do
			local ok, result = pcall(buildMannequin, context, template, spec, offsets[index], ahead)
			if ok then
				table.insert(current.entries, result)
			else
				failed += 1
				firstError = firstError
					or string.format("%s / %s: %s", spec.label, template.name, tostring(result))
			end
		end
	end
	for _, template in templates do
		template.model:Destroy()
	end
	trove:connect(RunService.Heartbeat, drive)

	local live = nil
	for _, template in templates do
		if template.name == LAYOUT.RowNames[1] then
			live = template
		end
	end
	local text = string.format(
		"lineup: %d row%s x %d column%s%s, live row %s",
		#templates,
		if #templates == 1 then "" else "s",
		#columns,
		if #columns == 1 then "" else "s",
		if only then string.format(" (%s)", only.label) else "",
		if live then string.format("%s %s", live.kind, live.jointType) else "missing"
	)
	if #notes > 0 then
		text ..= "; " .. table.concat(notes, "; ")
	end
	if failed > 0 then
		text ..= string.format(
			"; %d mannequin%s failed (first: %s)",
			failed,
			if failed == 1 then "" else "s",
			firstError
		)
	end
	if not factory then
		text ..= "; no stand-in specials or pistols: PlaceholderFactory is not registered"
	end
	if cycleOn then
		text ..= "; cycle mode is on"
	end
	return "done", text
end

--[[ One build at a time: a second press while the avatars are loading is
     turned away rather than racing the first into the same folder. The lock
     is let go only by the build that still owns it: after Poses:off (which
     drops it, see clearAll) a newer build may hold it, and a stale one
     coming back late must not open it under that one. ]]
local function buildGuarded(only: any?): (string, string)
	if building then
		return "refused", "a lineup is still loading; wait for its line in the Output"
	end
	building = true
	local myGeneration = generation
	local ok, status, text = pcall(buildLineup, only)
	if generation == myGeneration then
		building = false
	end
	if not ok then
		return "refused", "the lineup build threw: " .. tostring(status)
	end
	return status, text
end

-- ── the real-player switches ────────────────────────────────────────────────

local function survivorService(): any
	local survivors = Registry.find("SurvivorService")
	if survivors and typeof(survivors.getState) == "function" then
		return survivors
	end
	return nil
end

--[[ God mode, asked as SurvivorService asks it: by name, at the moment. ]]
local function godIsOn(): boolean
	local switches = Registry.find("TestSwitches")
	return switches ~= nil and typeof(switches.isGod) == "function" and switches.isGod() == true
end

local function findPlayer(name: string?): (Player?, string?)
	if not name or name == "" then
		local player = firstBody()
		if player then
			return player, nil
		end
		return nil, "no player has a body right now"
	end
	local wanted = string.lower(name)
	local names = {}
	for _, player in Players:GetPlayers() do
		if string.lower(player.Name) == wanted or string.lower(player.DisplayName) == wanted then
			return player, nil
		end
		table.insert(names, player.Name)
	end
	return nil,
		string.format(
			"no player is called %q (by Name or DisplayName); the players are %s",
			name,
			if #names > 0 then table.concat(names, ", ") else "nobody"
		)
end

--[[ The player's body, when they are a survivor on their feet: what a catch
     and a pin both need. Nil and why otherwise. ]]
local function uprightBody(survivors: any, player: Player, doing: string): (Model?, BasePart?, string?)
	local state = survivors:getState(player)
	if state ~= STATE.Healthy and state ~= STATE.Hurt then
		return nil,
			nil,
			string.format(
				"%s is %s, and only a survivor on their feet can be %s; up:%s first",
				player.Name,
				tostring(state),
				doing,
				player.Name
			)
	end
	local character = player.Character
	local root = character and RigUtil.getRoot(character)
	if not character or not root then
		return nil, nil, string.format("%s has no body right now", player.Name)
	end
	return character, root, nil
end

local function downPlayer(name: string?): (string, string)
	local survivors = survivorService()
	if not survivors or typeof(survivors.incapacitate) ~= "function" then
		return "refused", NO_SURVIVORS
	end
	local player, why = findPlayer(name)
	if not player then
		return "refused", why
	end
	local state = survivors:getState(player)
	if state == STATE.Incapacitated then
		return "refused",
			string.format("%s is already down; up:%s stands them back up", player.Name, player.Name)
	end
	if state == STATE.Dead or state == STATE.Spectating then
		return "refused",
			string.format("%s is %s, so there is nobody up to put down", player.Name, tostring(state))
	end

	local downs = Attributes.get(player, PA.IncapCount, 0)
	local kills = downs >= GameConfig.Survivor.MaxIncapsBeforeDeath
	--[[ A stand-in special on them lets go as the real one would, and a hang
	     ends at its recovery point, off the wall. ]]
	clearPlayer(player)
	survivors:incapacitate(player)
	local after = survivors:getState(player)
	if kills then
		return "done",
			string.format(
				"this down kills %s (third down): they are %s now; a defibrillator or a rescue closet brings them back",
				player.Name,
				tostring(after)
			)
	end
	if after ~= STATE.Incapacitated then
		return "refused",
			string.format("SurvivorService:incapacitate left %s %s", player.Name, tostring(after))
	end
	return "done",
		string.format(
			"%s is down (down %d of %d; the next one after that kills)%s",
			player.Name,
			downs + 1,
			GameConfig.Survivor.MaxIncapsBeforeDeath,
			if godIsOn() then "; God is on, so they will not bleed out" else ""
		)
end

--[[
	Hangs a real survivor off a test wall built in front of them: 10 wide, 8
	tall and 2 deep, its face 4 studs ahead, with a wedge ramp up to its top at
	the right-hand end.

	The pose is the one LedgeService would give a survivor caught on that lip:
	HangDrop under it, Out off the face, facing the wall. The recovery point is
	worked out by LedgeService's own rule too (RecoveryInset back from the lip,
	then down to whatever is there, and 3 above it). This wall is only 2 deep,
	so that lands on the floor behind it, which is also why `up` can take the
	wall away without dropping anybody off it.
]]
local function hangPlayer(name: string?): (string, string)
	if godIsOn() then
		return "refused",
			"God is on, and under God SurvivorService:ledgeHang stands a caught survivor straight back on the "
				.. "lip instead of hanging them; God:off first"
	end
	local survivors = survivorService()
	if not survivors or typeof(survivors.ledgeHang) ~= "function" then
		return "refused", NO_SURVIVORS
	end
	local player, why = findPlayer(name)
	if not player then
		return "refused", why
	end
	local character, root, reason = uprightBody(survivors, player, "caught on a ledge")
	if not character or not root then
		return "refused", reason
	end

	clearPlayer(player)
	local params = floorParams()
	local stand = standOf(character, root)
	local floorY = floorBelow(root.Position, stand + 4, params) or (root.Position.Y - stand)
	local look = flatOf(root.CFrame.LookVector)
	local right = look:Cross(Vector3.yAxis)
	local face = Vector3.new(root.Position.X, floorY, root.Position.Z) + look * HANG.Ahead
	local top = floorY + HANG.Wall.Y
	local props = propsOf(player)
	local folder = subFolder(LINEUP.Props)

	local centre = face + look * (HANG.Wall.Z / 2) + Vector3.yAxis * (HANG.Wall.Y / 2)
	local wall =
		prop("Part", "FL_PoseHangWall " .. player.Name, HANG.Wall, CFrame.lookAt(centre, centre + look))
	props:add(wall)
	wall.Parent = folder

	--[[ A WedgePart's tall face is its back (+Z) and its slope runs down to the
	     front, so it faces away from the wall: back against the wall's end,
	     the low edge out along the face. ]]
	local foot = face + right * (HANG.Wall.X / 2) + look * (HANG.Wall.Z / 2)
	local rampCentre = foot + right * (HANG.Ramp.Z / 2) + Vector3.yAxis * (HANG.Ramp.Y / 2)
	local ramp = prop(
		"WedgePart",
		"FL_PoseHangRamp " .. player.Name,
		HANG.Ramp,
		CFrame.lookAt(rampCentre, rampCentre + right)
	)
	props:add(ramp)
	ramp.Parent = folder

	local ledges = MapConfig.Ledges
	local hang = Vector3.new(face.X, top - ledges.HangDrop, face.Z) - look * HANG.Out
	local pose = CFrame.lookAt(hang, hang + look)
	local lip = Vector3.new(face.X, top, face.Z)
	local probe = lip + look * ledges.RecoveryInset + Vector3.new(0, ledges.RecoveryRise, 0)
	local landing = floorBelow(probe, ledges.RecoveryRise + ledges.RecoveryProbe, params)
	local recovery = if landing
		then Vector3.new(probe.X, landing + 3, probe.Z)
		else lip + Vector3.new(0, 3, 0)

	survivors:ledgeHang(player, pose, recovery)
	local after = survivors:getState(player)
	if after ~= STATE.LedgeHanging then
		clearPlayer(player)
		return "refused", string.format("SurvivorService:ledgeHang left %s %s", player.Name, tostring(after))
	end
	return "done",
		string.format(
			"%s is hanging off a test wall %g studs ahead, facing it; walk up the ramp at its right-hand end to "
				.. "pull them up, or up:%s does it",
			player.Name,
			HANG.Ahead,
			player.Name
		)
end

--[[
	Pins a real survivor with a stand-in special, put where the real one
	would be: a Hunter on the floor seat (the old ride with the floor pin
	off), a Smoker 6 studs ahead with its tongue on them, a Charger 3 ahead
	where its slam would have dropped them, a Jockey on their shoulders.

	The stand-in stays where it was put. A pinned survivor cannot walk or
	turn, so it stays in place, except for the Jockey, whose real self steers
	them; this one does not. Being anchored, the Charger never carries
	anyone, so a Charger pin goes straight to the pummel.
]]
local function pinPlayer(kindName: string?, name: string?): (string, string)
	local kind = PIN_KINDS[string.lower(kindName or "")]
	if not kind then
		return "refused",
			"pin takes a kind and then a name: pin:Hunter:<name>, pin:Tongue:<name> (or Smoker), "
				.. "pin:Charger:<name> or pin:Jockey:<name>"
	end
	local survivors = survivorService()
	if not survivors or typeof(survivors.setPinned) ~= "function" then
		return "refused", NO_SURVIVORS
	end
	local player, why = findPlayer(name)
	if not player then
		return "refused", why
	end
	local character, root, reason = uprightBody(survivors, player, "pinned")
	if not character or not root then
		return "refused", reason
	end

	clearPlayer(player)
	local partner, partnerRoot =
		buildPartner(Registry.find("PlaceholderFactory"), kind, string.format("%s on %s", kind, player.Name))
	if not partner or not partnerRoot then
		return "refused", string.format("PlaceholderFactory built no %s rig to pin them with", kind)
	end
	local props = propsOf(player)
	props:add(partner)

	local params = floorParams()
	local rootFrame = root.CFrame
	local stand = standOf(character, root)
	local floorY = floorBelow(root.Position, stand + 4, params) or (root.Position.Y - stand)
	local feet = Vector3.new(root.Position.X, floorY, root.Position.Z)
	local look = flatOf(rootFrame.LookVector)
	local target, how
	if kind == KIND.Hunter then
		if PIN.FloorPin then
			target = SurvivorPoseConfig.hunterSeat(rootFrame, floorY, stand / 3)
			how = "on the floor seat, as the floor pin puts it"
		else
			target = Hunter.ridePose(rootFrame)
			how = "riding, as Hunter.lua does with the floor pin off"
		end
	elseif kind == KIND.Tongue then
		target = standingAt(partner, partnerRoot, feet + look * PIN_AHEAD.Tongue, root.Position, params)
		how = string.format("%g studs ahead with its tongue on them", PIN_AHEAD.Tongue)
	elseif kind == KIND.Charger then
		target = standingAt(partner, partnerRoot, feet + look * PIN_AHEAD.Charger, root.Position, params)
		how = string.format("%g studs ahead, where its slam drops a survivor", PIN_AHEAD.Charger)
	else
		target = rootFrame * RIDER_OFFSET
		how = "on their shoulders"
	end
	place(partner, partnerRoot, target)
	partner.Parent = subFolder(LINEUP.Partners)
	if kind == KIND.Tongue then
		props:add(addTongue(partnerRoot, root))
	end
	--[[ And the stand-in named on the real body, the way every mannequin names
	     its partner (Lineup.PartnerLink). A stand-in is never in
	     Workspace.Infected, where the poser looks for a real player's Smoker
	     or Charger, so without this a watching client found neither: the
	     Smoker pin stayed on the drag at an infinite distance and the Charger
	     pummel never turned to its Charger. The poser reads this link first
	     on any body. One of the player's props, so up, off, clear() and the
	     next switch on them take it away with the stand-in. ]]
	local link = Instance.new("ObjectValue")
	link.Name = LINEUP.PartnerLink
	link.Value = partner
	props:add(link)
	link.Parent = character

	if survivors:setPinned(player, partner, kind) ~= true then
		local state = survivors:getState(player)
		clearPlayer(player)
		return "refused",
			string.format("SurvivorService:setPinned refused %s (%s)", player.Name, tostring(state))
	end
	return "done",
		string.format(
			"%s is pinned by a stand-in %s %s; up:%s lets them go",
			player.Name,
			kind,
			how,
			player.Name
		)
end

local function upPlayer(name: string?): (string, string)
	local survivors = survivorService()
	if not survivors then
		return "refused", NO_SURVIVORS
	end
	local player, why = findPlayer(name)
	if not player then
		return "refused", why
	end
	local state = survivors:getState(player)
	local what
	if state == STATE.Incapacitated then
		survivors:revive(player)
		what = "is revived"
	elseif state == STATE.LedgeHanging then
		survivors:revive(player)
		what = "is pulled up"
	elseif state == STATE.Pinned then
		survivors:setPinned(player, nil)
		what = "is let go"
	else
		what = string.format("was not down, hanging or pinned (%s)", tostring(state))
	end
	local hadProps = clearPlayer(player)
	return "done",
		string.format(
			"%s %s, now %s%s",
			player.Name,
			what,
			tostring(survivors:getState(player)),
			if hadProps then "; their test props are gone" else ""
		)
end

-- ── the switch ──────────────────────────────────────────────────────────────

--[[
	What one Poses value asks for. `argument` is everything after "Poses:" (nil
	for a bare "Poses"); the first argument, the whole FL_DebugTest value, is
	TestSwitches' to print. Returns "done" or "refused" and the line to show.
]]
function PoseLineup.run(_value: string, argument: string?): (string, string)
	if not RunService:IsStudio() then
		return "refused", "the Poses switch only runs in Studio"
	end
	local parts = string.split(argument or "", ":")
	for index, part in parts do
		parts[index] = string.match(part, "^%s*(.-)%s*$") or ""
	end
	local head = string.lower(parts[1] or "")

	if head == "" then
		return buildGuarded(nil)
	end
	if head == "off" then
		local bodies, players = clearAll()
		if bodies == 0 and players == 0 then
			return "done", "nothing to clear"
		end
		return "done",
			string.format(
				"cleared %d mannequin%s and the test props of %d player%s; nobody's state was changed (a pin "
					.. "whose stand-in went is let go by SurvivorService's own check)",
				bodies,
				if bodies == 1 then "" else "s",
				players,
				if players == 1 then "" else "s"
			)
	end
	if head == "cycle" then
		cycleOn = not cycleOn
		if lineup then
			lineup.cycleFrom = os.clock()
			lineup.corpseFrom = os.clock()
			if cycleOn then
				return "done",
					"cycle mode ON: every 4 s each column swaps between its state and Healthy (the Corpse column "
						.. "between Dead and Healthy); Poses:cycle again stops it"
			end
			return "done", "cycle mode OFF: every column is back in its own state"
		end
		if not cycleOn then
			return "done", "cycle mode OFF"
		end
		--[[ No lineup to cycle yet: build one, which says cycle mode is on. ]]
		local status, text = buildGuarded(nil)
		if status ~= "done" then
			cycleOn = false
		end
		return status, text
	end
	if head == "down" then
		return downPlayer(parts[2])
	end
	if head == "hang" then
		return hangPlayer(parts[2])
	end
	if head == "pin" then
		return pinPlayer(parts[2], parts[3])
	end
	if head == "up" then
		return upPlayer(parts[2])
	end
	local spec = SINGLE[head]
	if spec then
		return buildGuarded(spec)
	end
	return "refused",
		string.format(
			"not a Poses value; they are Poses (the whole lineup), Poses:off, Poses:cycle, Poses:<column> (%s), "
				.. "Poses:down:<name>, Poses:hang:<name>, Poses:pin:<Hunter|Tongue|Charger|Jockey>:<name> and "
				.. "Poses:up:<name>",
			table.concat(SINGLE_NAMES, ", ")
		)
end

--[[ Everything this file made goes, silently. TestSwitches calls it as it is
     destroyed, so a Play session that ends leaves nothing behind. ]]
function PoseLineup.clear()
	clearAll()
end

return PoseLineup
