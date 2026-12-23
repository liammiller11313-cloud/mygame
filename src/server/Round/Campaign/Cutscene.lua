--!nonstrict
--[[
	Cutscene — the server side of the escape.

	The client half is built: CutsceneController flies the helicopter, the
	camera and the boarding on every screen, fitting the flight to what this
	module publishes itself, with its preview's own previewFrame. This module
	only feeds it, then ends the round on time. Every client is handed the
	same four things:

	  when         FL_CampaignCutsceneAt, the server time of the cutscene's
	               t = 0 (T0): the clock every screen plays from;
	  where        FL_CampaignLZ and FL_CampaignHover, where the helicopter
	               sets down (Landing, at unlock), and FL_CampaignBoard and
	               FL_CampaignLZFacing, the centre of the boarding and the nose
	               that turns the open door to it, written again here from
	               where the team stands;
	  who          FL_CampaignSeat on every player who boards, 1..n, the order
	               of every screen's boarders list; 0 for everybody else;
	  on its feet  the horde gone and every pin with it, the downed and the
	               hanging stood up, and the dead brought back FIRST, the
	               out-of-lives among them, with whoever's connection dropped
	               out of this round and who is back, so every screen has a body
	               to make each stand-in from and the whole team boards.

	── START (CampaignService:onFinaleSurvived, inside RoundService's hold) ────
	RoundService has stopped the Director, zeroed the budget, said Calm and
	stamped its hold, which suspends the wipe check and the schedule and arms
	its watchdog (the round ends Duration + Watchdog after the stamp, whatever
	happens). start() returns at once and does the rest on a thread of its
	own, since bringing the dead back waits for their bodies:
	  0. every screen in the round black first: CampaignService published
	     FL_CampaignState "Cutscene" as the hold began, each screen in the
	     round goes black on it and says so (CampaignBlack, noteBlack), and
	     nothing below starts until everybody in the round with a body or a
	     corpse has, or BlackWait has passed, so nobody sees the horde go or
	     the dead stand up;
	  1. the horde despawned: InfectedService's onDespawn hooks free every pin;
	  2. clearPinned as the backstop, and revive for the downed and the hanging;
	  3. the board: the living team's centre, half a stud over its floor (where
	     the preview puts its own), pulled in along the line to the landing
	     zone when it stands further than RunFromMax from it. Unlock's board
	     (the finale site) when nobody is standing, or when the team stands on
	     the landing zone itself (nearer than Landing.Clearance), so the nose is
	     never arbitrary. The nose worked out again from it (Landing.facing);
	  4. the dead first (BringBackDead): every dead player not in the menu,
	     out of lives or not, and every teammate back after a dropped
	     connection who has no body yet (needsBody), through SurvivorService's
	     own _releaseBody and _respawn (forCutscene), each on the respawn line
	     from the team toward the helicopter (SeatOffset, SeatSpacing,
	     SeatsPerColumn, SeatColumns), on a floor with room to stand; then a
	     wait, LateSeat at most, for their bodies, and for anybody still in the
	     air from a jump to land;
	  5. the seats: every player in the round with a body, the ones just
	     brought back included however late, in the server's player order;
	  6. held where they stand: each boarder's root taken from its client and
	     anchored, so a walk key moves nobody (a real run holds only the
	     client's input off); a body brought back is held the moment it
	     arrives, in the wait or after it, and a root another system lets go
	     of in the flight is taken straight back;
	  7. FL_CampaignBoard and FL_CampaignLZFacing, then FL_CampaignCutsceneAt
	     = T0, in that order and in one frame (LZ and Hover again only where
	     they no longer say what unlock chose).
	Nothing about the radio mast or the flight is published: every screen
	finds the mast and fits the ways in and out to these four itself.
	T0 comes at most BlackWait + LateSeat (2.5 s) after the hold, well inside
	Watchdog - ServerGrace (9 s); any later and the watchdog would cut the
	flight short.

	── THE END ─────────────────────────────────────────────────────────────────
	step() says to end the round at T0 + Duration + ServerGrace (31 s), and
	CampaignService then calls RoundService:endRound(Victory), whose resolve
	reads the seats: `escaped` is every seated player still in the server. A
	thread that fails before T0 has nothing to show, so step says so at once
	and the round ends on the results rather than holding for the watchdog.
	reset(), in every teardown of an armed Campaign round, puts it all back:
	the start time to 0, the board and nose cleared, every seat to 0, and every
	root it anchored let go.

	── THE TOP LIGHT ───────────────────────────────────────────────────────────
	ranksAbove is the one rule for which of Campaign's tagged red lights is the
	radio mast's top: the higher, to a tenth of a stud, then the one toward -X,
	then toward -Z. CollectionService hands the tagged lights to the server and
	to every client in an order nobody promises is the same, so the first of
	two equally high lights could be a different light on each. Every client's
	cutscene ranks them by CutsceneController.ranksAbove, the same rule (keep
	the two in step), and Landing.mastFoot, which keeps the landing zone off
	the mast's foot, ranks them by this one.

	── PREPARE ─────────────────────────────────────────────────────────────────
	Every client builds its own helicopter from ReplicatedStorage > Assets >
	Objectives > Helicopter, else the built-in HelicopterModel, and looks
	nowhere else. A Helicopter supplied only under ServerStorage > Assets >
	Objectives is copied there at prep, its scripts stripped (a client script
	in ReplicatedStorage would run on every client), once per server. Both
	sides find the folder and the model by one rule (helicopterIn, the
	client's findNamed word for word: case, spaces and punctuation folded,
	then one trailing "s" forgiven too), so a "Helicopters" kept in
	ServerStorage is copied across as one kept in ReplicatedStorage is flown.

	A plain module its owner requires, not a registered service. Nothing runs
	at require time. It does not require Landing at load, so that Landing may
	require it for ranksAbove; Landing.facing is required where it is used.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local MapConfig = require(Shared.Config.MapConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)

local ModelKit = require(script.Parent.ModelKit)
local Types = require(script.Parent.Types)

type Ctx = Types.Ctx
type Landing = Types.Landing

local CUT = CampaignConfig.Cutscene
local LANDING = CampaignConfig.Landing
local MODELS = CampaignConfig.Models
local GA = Attributes.Game
local PA = Attributes.Player
local STATE = Enums.SurvivorState
local UP = Vector3.yAxis

-- Where every client looks for a supplied helicopter (and PlaceholderFactory for any supplied model).
local ASSETS_FOLDER = "Assets"
--[[ How far under the team's roots the board is: the preview's own
     (previewFrame's root.Position - 2.5), about half a stud over the floor a
     body stands on, where the shot behind the team and its heads are
     measured from. BOARD_LIFT is the same half stud over a floor found. ]]
local BOARD_DROP = 2.5
local BOARD_LIFT = 0.5
--[[ A body brought back is put down with its root this far over the floor: a
     default rig's stand (R15's HipHeight of 2 and half its 2-stud root, R6's
     2-stud legs and the same), so the body held on arrival stands on the
     floor rather than dropping onto it from LevelService's 6. Corrected to
     the rig's own stand once it has arrived (standOnFloor). ]]
local STAND_HEIGHT = 3
-- A root further than this over its own stand is still in the air (a jump), and is waited for.
local FOOTING = 1
-- How often the wait for the brought-back and the airborne looks again.
local SETTLE_STEP = 0.05
--[[ A spot's floor is looked for from 3 studs over it (ModelKit.groundBelow's
     own rise, which it adds itself) down to SPOT_DROP under it, so a spot
     beside a car, a crate stack or a low wall finds the floor, not its top. ]]
local SPOT_DROP = 12
--[[ A spot off the respawn line (spotFor's last tries, to either side) is
     used only this near the board's own floor, up or down: a cross-slope
     6.4 studs out drops under 4 at 30 degrees, a balcony is a storey
     further, and a spot past its edge is no spot beside the team. ]]
local OFF_LINE_STEP = 4
--[[ Room for a body on a floor, the preview's own test (standNearMast): a
     box this big, this far up, with nothing solid in it. ]]
local ROOM_SIZE = Vector3.new(3, 5.2, 3)
local ROOM_LIFT = 3.3
-- A body brought back counts as put where it was sent once its root is this near the spot.
local PLACED = 4

local Cutscene = {}

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[Campaign.Cutscene] " .. message)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function serviceCall(name: string, method: string, ...: any): (boolean, any)
	local service = Registry.find(name)
	if not service or typeof(service[method]) ~= "function" then
		return false, nil
	end
	local ok, result = pcall(service[method], service, ...)
	if not ok then
		warnOnce(name .. ":" .. method, name .. ":" .. method .. " threw: " .. tostring(result))
	end
	return ok, result
end

-- Attributes replicate on write, so an unchanged value is never written.
local function setGame(name: string, value: any)
	if Workspace:GetAttribute(name) ~= value then
		Workspace:SetAttribute(name, value)
	end
end

-- Back to neutral, but only an attribute that was written: reset creates none.
local function clearGame(name: string, neutral: any)
	local value = Workspace:GetAttribute(name)
	if value ~= nil and value ~= neutral then
		Workspace:SetAttribute(name, neutral)
	end
end

local function stateOf(player: Player): string
	local ok, state = serviceCall("SurvivorService", "getState", player)
	return if ok and typeof(state) == "string" then state else STATE.Spectating
end

-- Sitting in the menu (RETURN TO MAIN MENU): not in the round, never boarding.
local function inMenu(player: Player): boolean
	return player:GetAttribute(PA.LeftMatch) == true
end

-- In the round with a life to board with: neither dead nor watching.
local function upright(state: string): boolean
	return state ~= STATE.Dead and state ~= STATE.Spectating
end

--[[ On the team, with nothing to board in: the dead, and whoever's connection
     dropped out of this round and who is back in the server. They wait for the
     next way onto the team (RoundService:letIn), and once the finale's last wave
     is running there is no other but this. They were the only ones the
     helicopter left behind, while a teammate who had died was stood up for it.
     Somebody who has not been in the round is a watcher, and stays one. ]]
local function needsBody(player: Player): boolean
	local state = stateOf(player)
	if state ~= STATE.Spectating then
		return state == STATE.Dead
	end
	local ok, back = serviceCall("RoundService", "isComingBack", player)
	return ok and back == true
end

--[[ Whether this player is out with the team when an escape ends: anybody on
     it, on their feet or not. Campaign/WayOut asks: its film shows a door and
     nobody is brought back for it. ]]
function Cutscene.boards(player: Player): boolean
	return not inMenu(player) and (upright(stateOf(player)) or needsBody(player))
end

local function rootOf(model: Model?): BasePart?
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

--[[ Landing.facing: the nose that turns the open LEFT door toward `board`,
     NaN-safe. Required here rather than at load: see the header. ]]
local function facingFor(lz: Vector3, board: Vector3, fallback: Vector3): Vector3
	local LandingModule = require(script.Parent.Landing)
	return LandingModule.facing(lz, board, fallback)
end

-- What the floor and footing rays see past: every character and the horde.
local function bodyIgnore(): { Instance }
	local ignore = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	for _, name in { "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	return ignore
end

local function footParams(): RaycastParams
	local params = RaycastUtil.excluding(bodyIgnore())
	params.RespectCanCollide = true
	return params
end

local function roomParams(): OverlapParams
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = bodyIgnore()
	params.RespectCanCollide = true
	return params
end

-- How far over its floor a body's root stands, by its own rig.
local function standHeight(body: Model, root: BasePart): number
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return STAND_HEIGHT
	end
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		return 2 + root.Size.Y / 2
	end
	return humanoid.HipHeight + root.Size.Y / 2
end

-- Whether a body is on its feet on something, rather than in the air.
local function grounded(body: Model, root: BasePart, params: RaycastParams): boolean
	return Workspace:Raycast(root.Position, -UP * (standHeight(body, root) + FOOTING), params) ~= nil
end

--[[ A body just brought back, stood on the floor under it at its own rig's
     height (it was put down at a default rig's). ]]
local function standOnFloor(body: Model, root: BasePart)
	local stand = standHeight(body, root)
	local hit = Workspace:Raycast(root.Position, -UP * (stand + FOOTING + STAND_HEIGHT), footParams())
	if not hit then
		return
	end
	local lift = hit.Position.Y + stand - root.Position.Y
	if math.abs(lift) > 0.05 and math.abs(lift) < STAND_HEIGHT then
		pcall(body.PivotTo, body, body:GetPivot() + UP * lift)
	end
end

-- ── the top light ───────────────────────────────────────────────────────────

--[[ Whether red light centre `a` is the radio mast's top light rather than
     `b`: the higher, heights read to a tenth of a stud; of two that high, the
     one further toward -X, then toward -Z, to the same tenth. See the header:
     CutsceneController.ranksAbove is the same rule, and Landing.mastFoot
     ranks Campaign's tagged lights by this. ]]
function Cutscene.ranksAbove(a: Vector3, b: Vector3): boolean
	local function tenth(value: number): number
		return math.floor(value * 10 + 0.5)
	end
	local ay, by = tenth(a.Y), tenth(b.Y)
	if ay ~= by then
		return ay > by
	end
	local ax, bx = tenth(a.X), tenth(b.X)
	if ax ~= bx then
		return ax < bx
	end
	return tenth(a.Z) < tenth(b.Z)
end

-- ── prepare: the helicopter every client builds from ────────────────────────

-- CutsceneController's foldName: case, spaces and punctuation folded.
local function foldName(name: string): string
	return (string.gsub(string.lower(name), "[^%w]", ""))
end

--[[ CutsceneController's findNamed, word for word: a child whose name folds
     to `name`'s, else any descendant; then, only when nothing matched so,
     the same with one trailing "s" forgiven as well (MapConfig.folderMatches),
     so a "Helicopters" or an "Objective" folder is found here exactly when
     every client finds it, and whatever matched without it still wins. ]]
local function findNamed(root: Instance?, name: string): Instance?
	if not root then
		return nil
	end
	local wanted = foldName(name)
	for _, child in root:GetChildren() do
		if foldName(child.Name) == wanted then
			return child
		end
	end
	local descendants = root:GetDescendants()
	for _, descendant in descendants do
		if foldName(descendant.Name) == wanted then
			return descendant
		end
	end
	for _, child in root:GetChildren() do
		if MapConfig.folderMatches(child.Name, name) then
			return child
		end
	end
	for _, descendant in descendants do
		if MapConfig.folderMatches(descendant.Name, name) then
			return descendant
		end
	end
	return nil
end

--[[ What is under `root` > Assets > Objectives answering to the helicopter's
     name, found the way every client finds it: the Model to fly, else nil
     and whatever was there instead (a Folder of its parts, a MeshPart), for
     the line in the Output. studio-scripts/MapAudit.lua asks this too. ]]
function Cutscene.helicopterIn(root: Instance): (Model?, Instance?)
	local folder = findNamed(root:FindFirstChild(ASSETS_FOLDER), MODELS.Category)
	local found = findNamed(folder, MODELS.Helicopter)
	if found and found:IsA("Model") then
		return found, nil
	end
	return nil, found
end

-- The copy this server put in ReplicatedStorage, once.
local copied: Model? = nil

--[[ Prep: a Helicopter supplied only under ServerStorage > Assets > Objectives
     is copied to ReplicatedStorage > Assets > Objectives, where every client
     builds its own copy from. Nothing to do when ReplicatedStorage already
     has one, or nobody supplied one (every client builds the built-in). A
     supplied model with no parts is not copied, so every client flies the
     built-in one instead of nothing. Never yields. ]]
function Cutscene.prepare(_ctx: Ctx)
	if (copied and copied.Parent) or Cutscene.helicopterIn(ReplicatedStorage) then
		return
	end
	local supplied, other = Cutscene.helicopterIn(ServerStorage)
	if not supplied then
		if other then
			warnOnce(
				"notModelHelicopter",
				other:GetFullName()
					.. " is a "
					.. other.ClassName
					.. ", not a Model, so every screen flies the built-in helicopter instead: select your "
					.. "helicopter's parts, group them with Cmd+G and name that Model "
					.. MODELS.Helicopter
			)
		end
		return
	end
	if #ModelKit.partsOf(supplied) == 0 then
		warnOnce(
			"emptyHelicopter",
			"ServerStorage > Assets > Objectives > Helicopter has no parts, so every screen flies the built-in helicopter"
		)
		return
	end
	local cloned, copy = pcall(supplied.Clone, supplied)
	if not cloned or not copy then
		warnOnce(
			"cloneHelicopter",
			"the supplied Helicopter could not be copied for the clients: " .. tostring(copy)
		)
		return
	end
	for _, descendant in copy:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
	copy.Name = MODELS.Helicopter
	local assets = ReplicatedStorage:FindFirstChild(ASSETS_FOLDER)
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = ASSETS_FOLDER
		assets.Parent = ReplicatedStorage
	end
	local folder = findNamed(assets, MODELS.Category)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = MODELS.Category
		folder.Parent = assets
	end
	copy.Parent = folder
	copied = copy
end

-- ── the escape ──────────────────────────────────────────────────────────────

--[[ The escape under way, or nil. One at a time, and only the round that
     started it may step or reset it:
       ctx, landing   what start was handed;
       cancelled      reset has run: the thread publishes and holds nothing more;
       failed         the thread threw;
       startedAt      T0 once published, 0 before;
       black          [player] = true: that screen has gone black (noteBlack);
       brought        [player] = { old = the corpse, if any, at = where it was sent };
       late           [player] = true: seated, body not held yet;
       anchored       [root] = true: anchored by this, let go by reset;
       kept           [root] = true: watched, and taken back if let go;
       connections    everything reset disconnects. ]]
local escape = nil

--[[ Step 6 for one root: taken back the moment anything lets it go in the
     flight (a spawn hold's release, say), and from then on this module's to
     let go at reset. ]]
local function keep(run, root: BasePart)
	if run.kept[root] then
		return
	end
	run.kept[root] = true
	table.insert(
		run.connections,
		root:GetPropertyChangedSignal("Anchored"):Connect(function()
			if run.cancelled or root.Anchored or not root.Parent then
				return
			end
			pcall(root.SetNetworkOwner, root, nil)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			root.Anchored = true
			run.anchored[root] = true
		end)
	)
end

--[[ Step 6: a boarder held where they stand, their root taken from their
     client (which can no longer move it) and anchored. A body brought back is
     held only once it is the new body, put where it was sent, and stood on
     the floor at its own height first. A root something else already holds
     (a spawn hold) is left anchored and watched. False while there is no body
     to hold yet. ]]
local function hold(run, player: Player): boolean
	local body = player.Character
	local root = rootOf(body)
	if not body or not root then
		return false
	end
	local entry = run.brought[player]
	if entry and (body == entry.old or (root.Position - entry.at).Magnitude > PLACED) then
		return false
	end
	if not root.Anchored then
		if entry then
			standOnFloor(body, root)
		end
		pcall(root.SetNetworkOwner, root, nil)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.Anchored = true
		run.anchored[root] = true
	end
	keep(run, root)
	return true
end

--[[ Step 3: the board and the nose, from where the team stands now. See the
     header. `standing` is the roots of everybody in the round on their feet. ]]
local function fitBoard(landing: Landing, standing: { BasePart }): (Vector3, Vector3)
	local lz, site = landing.position, landing.board
	local siteFacing = if typeof(landing.facing) == "Vector3"
		then landing.facing
		else facingFor(lz, site, site)
	if #standing == 0 then
		return site, siteFacing
	end
	local sum = Vector3.zero
	for _, root in standing do
		sum += root.Position
	end
	local board = sum / #standing - UP * BOARD_DROP
	local away = flat(board - lz).Magnitude
	if away > CUT.RunFromMax then
		--[[ Pulled in along the line to the landing zone, onto the floor there,
		     looked for as far down as the landing zone's own ground and
		     SPOT_DROP past it: a team on a roof or a ridge pulls the line in
		     high over open ground (on a 15-stud roof 60 studs out, 12.8 up),
		     and a board left in the air would hang the shot behind the team,
		     and every body brought back (spotFor), up there with it.
		     Looked for from the team's own height first when the line falls
		     toward the landing zone: lerped, the point is under the team's
		     floor, inside a building whose roof reaches out that far, and the
		     board would stand on a floor inside it (the Spotted shot and the
		     searchlight pointed into the building, the bodies brought back
		     in there with it). Only what collides stops either search: leaves
		     a body walks through do not, but a colliding canopy, awning or
		     van roof at the point does, and one standing between the team's
		     height and the line (a bush on the slope below a team on a hill)
		     is met from the team's height before the ground the line finds.
		     A surface groundBelow refuses (a part named Roof) falls back to
		     the search from the line. ]]
		local pulled = lz:Lerp(board, CUT.RunFromMax / away)
		local floor: Vector3? = nil
		if board.Y > pulled.Y then
			floor =
				ModelKit.groundBelow(Vector3.new(pulled.X, board.Y, pulled.Z), {}, board.Y - lz.Y + SPOT_DROP)
		end
		floor = floor or ModelKit.groundBelow(pulled, {}, math.max(pulled.Y - lz.Y, 0) + SPOT_DROP)
		board = if floor then floor + UP * BOARD_LIFT else pulled
	end
	if flat(board - lz).Magnitude < LANDING.Clearance then
		return site, siteFacing
	end
	return board, facingFor(lz, board, site)
end

--[[ Step 4's spot for the k-th body brought back (from 1): on the respawn
     line from the board toward the helicopter, SeatOffset out and SeatSpacing
     apart, SeatsPerColumn to a column and SeatColumns columns SeatSpacing to
     the side, dropped to the floor. A spot is used where its floor has room
     for a body, stays off the landing zone (Landing.Clearance) and is not
     somebody else's already; one that is blocked (a prop, a light tower's
     trailer under the team) is tried a spacing and two further along the
     line, and one with no floor collapses toward the board, then to either
     side of the slot and of the board (those to the side only on the
     board's own floor and in sight of it, see below). `taken` holds the
     spots already handed out, and `living` where the team on its feet
     stands: the room test sees through every character (a dead player's
     corpse included, which is about to go), so a body brought back keeps the
     same spacing off a teammate standing on the line as off another body
     brought back, rather than arriving inside them. With none of those
     usable, the first spot with room that is only too near a teammate on
     their feet (`beside`); else the first to the side refused only for
     being out of the board's sight (`unseen`, see below); else the first
     floor found, else the board's own. Either before the first floor,
     because the first floor is taken without the room test: with a car
     along the line and the team huddled behind it, every spot ahead is in
     the car and the board is among the team, and the first floor would put
     the body inside the car: embedded for the flight, or thrown out of it
     by the physics, and thrown further than PLACED it is never held. Two
     bodies too close are only shoved apart. ]]
local function spotFor(
	board: Vector3,
	lz: Vector3,
	k: number,
	room: OverlapParams,
	taken: { Vector3 },
	living: { Vector3 }
): Vector3
	local toward = flat(lz - board)
	toward = if toward.Magnitude > 1e-3 then toward.Unit else Vector3.xAxis
	local side = toward:Cross(UP)
	local perColumn = math.max(CUT.SeatsPerColumn, 1)
	local slot = (k - 1) % (perColumn * math.max(CUT.SeatColumns, 1))
	local along = CUT.SeatOffset + (slot % perColumn) * CUT.SeatSpacing
	local aside = (slot // perColumn) * CUT.SeatSpacing
	--[[ Along the line first, then collapsing toward the board, then the
	     board; and only then (from try OFF_LINE on) a spacing to either side
	     of the slot and of the board, then two either side of the board, for
	     a line a car or a trailer fills from end to end, where every spot on
	     it is in the prop or beside a body already placed (two spacings clear
	     a team huddled round the board). `side` is toward:Cross(UP), the
	     right hand of somebody at the board facing the helicopter, so the
	     second column stands to the right of the first, and a second-column
	     slot's spacing to the left is back on the first column's line. ]]
	local tries = {
		{ along, aside },
		{ along + CUT.SeatSpacing, aside },
		{ along + 2 * CUT.SeatSpacing, aside },
		{ along * 0.75, aside * 0.75 },
		{ along * 0.5, aside * 0.5 },
		{ along * 0.25, aside * 0.25 },
		{ 0, 0 },
		{ along, aside + CUT.SeatSpacing },
		{ along, aside - CUT.SeatSpacing },
		{ 0, CUT.SeatSpacing },
		{ 0, -CUT.SeatSpacing },
		{ 0, 2 * CUT.SeatSpacing },
		{ 0, -2 * CUT.SeatSpacing },
	}
	local OFF_LINE = 8
	--[[ A spot off the line also has to be on the board's own floor (to
	     OFF_LINE_STEP) and in sight of it: nothing solid between the team's
	     roots (the board, BOARD_DROP up) and where the body's root will
	     stand. The spots along the line have always been free to step down
	     a slope toward the helicopter, SPOT_DROP at most, and to stand past a
	     hut's wall on the way to it; a spot to the side is on the way to
	     nothing. Beside a walkway or a balcony it is the floor below, up to
	     SPOT_DROP under the team, and in a corridor it is the next room,
	     through the wall: a body brought back out of the team's sight, its
	     stand-in running to the door through that wall. Without this either
	     would beat `beside`, a spot with room on the team's own floor. A
	     spot that only the sight refused is still kept (`unseen`), for
	     after `beside` and before the first floor found: the board is the
	     team's centre, and for two standing either side of a van along the
	     line that is in the van's cabin, its panels between it and every
	     spot beside the van, while every spot on the line is in the van.
	     Room out of the centre's sight beats a body in the van. One ray
	     more, cast only for a spot to the side with room, off the landing
	     zone and every body already placed, and on the board's floor: six a
	     body at most. ]]
	local eye = board + UP * BOARD_DROP
	local sight: RaycastParams? = nil
	local fallback: Vector3? = nil
	local beside: Vector3? = nil
	local unseen: Vector3? = nil
	for index, try in tries do
		local point = board + toward * try[1] + side * try[2]
		local floor = ModelKit.groundBelow(point, {}, SPOT_DROP)
		if floor then
			fallback = fallback or floor
			local free = flat(floor - lz).Magnitude >= LANDING.Clearance
				and #Workspace:GetPartBoundsInBox(CFrame.new(floor + UP * ROOM_LIFT), ROOM_SIZE, room)
					== 0
			for _, other in taken do
				if free and flat(floor - other).Magnitude < CUT.SeatSpacing * 0.75 then
					free = false
				end
			end
			if free and index >= OFF_LINE then
				free = math.abs(floor.Y - (board.Y - BOARD_LIFT)) <= OFF_LINE_STEP
				if free then
					local stand = floor + UP * STAND_HEIGHT
					sight = sight or footParams()
					if Workspace:Raycast(eye, stand - eye, sight) ~= nil then
						free = false
						unseen = unseen or floor
					end
				end
			end
			-- Room, and off every other body brought back: the first of the last resorts.
			if free and not beside then
				beside = floor
			end
			for _, other in living do
				if free and flat(floor - other).Magnitude < CUT.SeatSpacing * 0.75 then
					free = false
				end
			end
			if free then
				return floor
			end
		end
	end
	return beside or unseen or fallback or (board - UP * BOARD_LIFT)
end

--[[ The thread start() spawns: steps 1 to 7 (see the header). Stops short,
     publishing and holding nothing more, once reset has cancelled it. ]]
local function begin(run)
	local ctx, landing = run.ctx, run.landing
	local lz = landing.position

	--[[ 0. Every screen in the round black first (see the header): waited
	     for until everybody in the round with a body or a corpse has said so,
	     or BlackWait, whichever comes first. A screen that never answers is
	     not waited for longer, and lifts its own black (Cutscene.BlackHold). ]]
	local blackBy = os.clock() + CUT.BlackWait
	while not run.cancelled and os.clock() < blackBy do
		local waiting = false
		for _, player in Players:GetPlayers() do
			if not run.black[player] and not inMenu(player) and stateOf(player) ~= STATE.Spectating then
				waiting = true
				break
			end
		end
		if not waiting then
			break
		end
		task.wait(SETTLE_STEP)
	end
	if run.cancelled then
		return
	end

	-- 1. The horde gone, and every pin with it (InfectedService's onDespawn hooks).
	serviceCall("InfectedService", "despawnAll")

	-- 2. On their feet: any pin cleared as the backstop, the downed and the hanging stood up.
	for _, player in Players:GetPlayers() do
		if not inMenu(player) and upright(stateOf(player)) then
			serviceCall("SurvivorService", "clearPinned", player)
			local state = stateOf(player)
			if state == STATE.Incapacitated or state == STATE.LedgeHanging then
				serviceCall("SurvivorService", "revive", player, nil)
			end
		end
	end

	-- 3. The board and the nose, from where the team stands now.
	local standing = {}
	for _, player in Players:GetPlayers() do
		local root = rootOf(player.Character)
		if root and not inMenu(player) and upright(stateOf(player)) then
			table.insert(standing, root)
		end
	end
	local board, facing = fitBoard(landing, standing)

	--[[ 4. The dead first, the out-of-lives with them, and whoever is back after a
	     dropped connection, on the line toward the helicopter. ]]
	local brought = run.brought
	local survivors = Registry.find("SurvivorService")
	if CUT.BringBackDead then
		if not survivors or typeof(survivors._respawn) ~= "function" then
			warnOnce("noRespawn", "SurvivorService has no _respawn, so the dead stay down and do not board")
		else
			local toward = flat(lz - board)
			toward = if toward.Magnitude > 1e-3 then toward.Unit else Vector3.xAxis
			local room = roomParams()
			local taken = {}
			local living = {}
			for _, root in standing do
				table.insert(living, root.Position)
			end
			for _, player in Players:GetPlayers() do
				if not inMenu(player) and needsBody(player) then
					local floor = spotFor(board, lz, #taken + 1, room, taken, living)
					table.insert(taken, floor)
					local stand = floor + UP * STAND_HEIGHT
					-- Facing the helicopter, which is where they are going.
					local cframe = CFrame.lookAt(stand, stand + toward)
					brought[player] = { old = player.Character, at = stand }
					task.spawn(function()
						if typeof(survivors._releaseBody) == "function" then
							pcall(survivors._releaseBody, survivors, player)
						end
						local ok, err =
							pcall(survivors._respawn, survivors, player, cframe, CUT.RespawnHealth, true)
						if not ok then
							warnOnce(
								"respawn",
								"a dead player could not be brought back to board: " .. tostring(err)
							)
						end
					end)
				end
			end
		end
	end

	--[[ Their bodies, and anybody still in the air from a jump: waited for,
	     LateSeat at most, so every screen has the bodies it makes stand-ins
	     from and nobody is held hanging in the air. A body brought back is
	     held (step 6) the moment it is the new body put where it was sent,
	     not once the wait is over: SurvivorService hands a fresh body back to
	     its client SPAWN_OWNERSHIP_TIME (0.5 s) after placing it unless it is
	     anchored by then, and one walked off its spot while a slower body was
	     waited for would never count as placed, so never be held. ]]
	local deadline = os.clock() + math.min(CUT.LateSeat, CUT.Watchdog - CUT.ServerGrace - CUT.BlackWait - 1)
	while not run.cancelled and os.clock() < deadline do
		local params = footParams()
		local settled = true
		for _, player in Players:GetPlayers() do
			if not inMenu(player) and upright(stateOf(player)) then
				local body = player.Character
				local root = rootOf(body)
				if brought[player] then
					if not hold(run, player) then
						settled = false
					end
				elseif body and root and not root.Anchored and not grounded(body, root, params) then
					settled = false
				end
			end
		end
		if settled then
			break
		end
		task.wait(SETTLE_STEP)
	end
	if run.cancelled then
		return
	end

	-- 5. The seats: everybody in the round with a body, the ones brought back however late.
	local seats, count = {}, 0
	for _, player in Players:GetPlayers() do
		local entry = brought[player]
		local body = player.Character
		local hasBody = rootOf(body) ~= nil and not (entry and body == entry.old)
		if not inMenu(player) and upright(stateOf(player)) and (hasBody or entry ~= nil) then
			count += 1
			seats[player] = count
		end
	end
	ctx.cutscene.seats = seats
	for _, player in Players:GetPlayers() do
		local seat = seats[player] or 0
		if player:GetAttribute(PA.CampaignSeat) ~= seat then
			player:SetAttribute(PA.CampaignSeat, seat)
		end
	end

	-- 6. Held where they stand; a body still to come, the moment it is here.
	for player in seats do
		if not hold(run, player) then
			run.late[player] = true
		end
	end
	if next(run.late) then
		local watch
		watch = RunService.Heartbeat:Connect(function()
			if run.cancelled then
				return
			end
			for player in run.late do
				if player.Parent ~= Players or hold(run, player) then
					run.late[player] = nil
				end
			end
			if not next(run.late) and watch then
				watch:Disconnect()
			end
		end)
		table.insert(run.connections, watch)
	end

	-- 7. The board and the nose, then the start time: in that order, in one frame.
	if typeof(lz) == "Vector3" then
		setGame(GA.CampaignLZ, lz)
	end
	setGame(GA.CampaignHover, tonumber(landing.hover) or 0)
	setGame(GA.CampaignBoard, board)
	setGame(GA.CampaignLZFacing, facing)
	local startedAt = serverNow()
	run.startedAt = startedAt
	ctx.cutscene.startedAt = startedAt
	ctx.cutscene.running = true
	setGame(GA.CampaignCutsceneAt, startedAt)
end

--[[ The finale survived: everybody standing, the dead brought back first, the
     seats, the board and the nose, then the start time (see the header). The
     state is the orchestrator's (it has already set "Cutscene"). Returns at
     once, true when it runs; false when it cannot (Cutscene.Enabled off, or
     no landing zone), and the orchestrator ends the round itself. ]]
function Cutscene.start(ctx: Ctx, landing: Landing): boolean
	if not CUT.Enabled then
		return false
	end
	if
		typeof(ctx) ~= "table"
		or typeof(landing) ~= "table"
		or typeof(landing.position) ~= "Vector3"
		or typeof(landing.board) ~= "Vector3"
	then
		warnOnce("noLanding", "the escape has no landing zone to fly to, so the round ends without it")
		return false
	end
	if escape and escape.ctx == ctx and not escape.cancelled then
		return true
	end
	if typeof(ctx.cutscene) ~= "table" then
		ctx.cutscene = { running = false, startedAt = 0, seats = {} }
	end
	ctx.state = "Cutscene"
	ctx.cutscene.running = true
	ctx.cutscene.startedAt = 0
	local run = {
		ctx = ctx,
		landing = landing,
		cancelled = false,
		failed = false,
		startedAt = 0,
		black = {},
		brought = {},
		late = {},
		anchored = {},
		kept = {},
		connections = {},
	}
	escape = run
	task.spawn(function()
		local ok, err = pcall(begin, run)
		if not ok then
			run.failed = true
			warnOnce("begin", "the escape stopped on an error: " .. tostring(err))
		end
	end)
	return true
end

-- From start until reset, for the round that started it.
function Cutscene.isRunning(ctx: Ctx): boolean
	local run = escape
	return run ~= nil and run.ctx == ctx and not run.cancelled
end

--[[ A screen in the round has gone black for the escape (CampaignBlack,
     through CampaignService). Counted only while this round's escape is
     still waiting to clear the board (step 0); anything else changes nothing. ]]
function Cutscene.noteBlack(ctx: Ctx, player: Player)
	local run = escape
	if
		run
		and run.ctx == ctx
		and not run.cancelled
		and run.startedAt <= 0
		and typeof(player) == "Instance"
	then
		run.black[player] = true
	end
end

--[[ True once it is time to end the round: T0 + Duration + ServerGrace. Also
     true at once when the thread failed before T0 went out, since nothing
     will play. ]]
function Cutscene.step(ctx: Ctx, now: number): boolean
	local run = escape
	if not run or run.ctx ~= ctx or run.cancelled then
		return false
	end
	if run.startedAt <= 0 then
		return run.failed
	end
	return (tonumber(now) or serverNow()) >= run.startedAt + CUT.Duration + CUT.ServerGrace
end

--[[ Round over (every teardown of an armed Campaign round): the start time
     back to 0, the board and the nose cleared, every seat to 0, and every root
     this anchored let go and handed back to its client. Safe with nothing
     running. ]]
function Cutscene.reset(ctx: Ctx)
	local run = escape
	escape = nil
	if run then
		run.cancelled = true
		for _, connection in run.connections do
			connection:Disconnect()
		end
		table.clear(run.connections)
		for root in run.anchored do
			if root.Parent and root.Anchored then
				root.Anchored = false
				root.AssemblyLinearVelocity = Vector3.zero
				pcall(root.SetNetworkOwnershipAuto, root)
			end
		end
	end
	clearGame(GA.CampaignCutsceneAt, 0)
	clearGame(GA.CampaignBoard, nil)
	clearGame(GA.CampaignLZFacing, nil)
	for _, player in Players:GetPlayers() do
		local seat = player:GetAttribute(PA.CampaignSeat)
		if seat ~= nil and seat ~= 0 then
			player:SetAttribute(PA.CampaignSeat, 0)
		end
	end
	if typeof(ctx) == "table" and typeof(ctx.cutscene) == "table" then
		ctx.cutscene.running = false
		ctx.cutscene.startedAt = 0
		ctx.cutscene.seats = {}
	end
end

return Cutscene
