--!nonstrict
--[[
	PromptController — "HOLD E — REVIVE Nick", and nothing at all otherwise.

	Two halves that have to agree:

	  1. FINDING THE TARGET. InputController deliberately does not send
	     BeginInteract, because that remote carries an Instance and picking it is
	     a presentation decision — you interact with what you are LOOKING at.
	     This controller casts one ray down the camera, falls back to a cone
	     check for a downed teammate lying at your feet (where a centre-screen
	     ray misses them), and sends the winner.

	  2. SHOWING THE HOLD. The server answers with InteractPromptChanged,
	     carrying the verb, the subject and the true duration — already scaled by
	     adrenaline, so the bar on screen and the clock on the server finish
	     together without a single progress packet crossing the wire. A hold on
	     somebody follows the stamp every other screen counts by (HelpClock): a
	     claw makes it stand still, in red, and it goes on from there.

	The local scan mirrors SurvivorService:_classify: revive, pull up, defib,
	heal, give, take, rescue. It is a PREDICTION of what the server will allow — if the
	two ever disagree the server simply refuses and the prompt clears, which is
	the correct failure and costs nothing.

	Nothing is on screen when there is nothing to interact with. The prompt is
	the only thing in the middle of the screen, so it is allowed to be the only
	thing the player sees there.

	── WHAT IT SAYS ────────────────────────────────────────────────────────────
	One set of words for a keyboard, a pad and a finger, and each line says what
	pressing will do. Things go by the names they are sold under (CalloutConfig,
	which names them for a ping too). Taking something into a slot that is full
	says what goes on the floor for it, on a smaller line underneath, and a boss's
	book says there that it needs a weapon in your hands. While a hold runs the
	words change to what is happening, REVIVING NICK, and a medkit on yourself says
	HEALING YOURSELF with no key beside it, because it needs none.

	One line is not about USE at all: SHOVE NICK FREE, for a friend an infected has
	hold of. It shows the shove's own key, and it never counts as something to use
	(see getVerb). And SHOVE is this file's as well while an infected has hold of YOU
	and nobody is left to come: every tap goes up from here (tearFree).

	GIVE PAIN PILLS TO NICK is one press, for what is in your hand and a friend who has
	none. Only with the crosshair on them, so that nothing is ever given by accident.

	And two are not about pressing anything: NEEDS A FUSE, at a Campaign light tower's
	box with nobody's fuse in hand, with where the fuse is on the smaller line, and
	WAIT FOR A QUIET MOMENT, at the workbench in a wave (Round/GunBench). They have
	no key and nothing to tap, and are only there when nothing else is. A used crate
	is a third, EMPTY · BACK IN 94, and gives way to those two.

	── NOT THROUGH A WALL, AND NOT WITHOUT A WORD ──────────────────────────────
	What the crosshair is on is offered as it is: the ray that found it met no wall.
	What is only near is asked about first (openTo, Util/ReachClear), so that a medkit
	in the next room does not offer itself. It leans towards yes, and whoever looks
	straight at a thing for two seconds is offered it whatever is said to be between:
	the maps were built by hand, and nothing in one may be impossible to take. The
	server asks the same, and gives in as well.

	A hold that something else broke off says so where its words were, for a second,
	with its bar in red where it had got to: TOO FAR AWAY, STOPPED BY A HIT. The next
	press takes the place at once. Both parts have a switch in GameConfig.Interaction.

	── UNDER A THUMB IT IS A BUTTON, AND SAYS SO ───────────────────────────────
	On touch the prompt is pressed, not read and answered with a key: a thumb's
	height, as wide as its own words and no wider, worded for a finger (TAP TO
	TAKE MEDKIT, HOLD TO REVIVE NICK), and never within a thumb's slip of another
	button. It was 460 wide whatever it said, over half of the pad's nearest one,
	so a thumb on that could pick a gun up. UI/TouchLayout says what room it has; a
	name too long for that is set smaller, never cut. While a placement is open it
	steps aside, because the placement's own bar is in its place
	(AbilityController). Not in the middle of a hold, though: a thumb is on it, and
	then it is the bar that gives way.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CalloutConfig = require(Shared.Config.CalloutConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local EnchantConfig = require(Shared.Config.EnchantConfig)
local Enums = require(Shared.Enums)
local MapConfig = require(Shared.Config.MapConfig)
local ModifierConfig = require(Shared.Config.ModifierConfig)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local GameConfig = require(Shared.Config.GameConfig)
local BenchRoom = require(Shared.Util.BenchRoom)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local ReachClear = require(Shared.Util.ReachClear)
local Registry = require(Shared.Util.Registry)
local Rivals = require(Shared.Util.Rivals)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local CalloutWheel = require(script.Parent.CalloutWheel)
local CampaignGuide = require(script.Parent.CampaignGuide)
local Glyph = require(script.Parent.Glyph)
local HelpClock = require(script.Parent.HelpClock)
local LifelineStamp = require(script.Parent.LifelineStamp)
local Refusal = require(script.Parent.Refusal)
local RoundBar = require(script.Parent.RoundBar)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local MOTION = UITheme.Motion
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local LA = Attributes.Loadout
local PA = Attributes.Player
local PICKUP = Attributes.Pickup
local ENCHANT_BOOK = Attributes.EnchantBook
local ENCHANT_BOOK_TAG = Attributes.EnchantBookTag
local WALLY_TAG = Attributes.WallyTag
local BENCH_TAG = Attributes.GunBenchTag
local WALLY_FOR = "A LAMP TO KEEP SAFE: TEAM BONUS"
local STATE = Enums.SurvivorState

local INTERACT_RANGE = GameConfig.Interaction.Range
local PICKUP_RANGE = GameConfig.Interaction.PickupRange
-- To the nearest point of the workbench: the server's own rule (Round/GunBench).
local BENCH_RANGE = MapConfig.GunBench.Reach
-- A friend is offered a medkit below this, or with a fall against them: SurvivorService's own rule.
local HEAL_BELOW = GameConfig.Survivor.HealAllyBelow
--[[ MeleeService's own reach and half-angle for a shove. It adds the width of the
     body to both, so a friend inside these is always one it would free. ]]
local SHOVE_RANGE = GameConfig.Shove.Range
local SHOVE_CONE = math.cos(math.rad(GameConfig.Shove.Arc / 2))

--[[ Two tags SurvivorService owns and documents for exactly this use: a dead
     survivor's body stays a defib target after its Humanoid stops mattering,
     and a rescue closet is any tagged model in the level. Tags replicate, so
     the client finds the same instances the server will accept, with no remote
     and no extra state. The strings are duplicated from that service because
     neither is in the shared layer; being wrong costs a prompt, never a crash. ]]
local BODY_TAG = "FL_SurvivorBody"
local AMMO_CRATE_TAG = MapConfig.AmmoCrates.Tag
local CRATE = Attributes.Crate
local GA = Attributes.Game
local PUZZLE = Attributes.Puzzle
local TA = Attributes.LightTower

--[[ Campaign's light tower puzzles: the fuse, the note or tag, and the
     junction box, each tagged by the server only while its puzzle is live. A
     press on any of them belongs to TowerPuzzleController (handlePuzzlePress),
     never to SurvivorService or PuzzleService. ]]
local TOWER_TAGS =
	table.freeze({ Attributes.TowerFuseTag, Attributes.TowerNoteTag, Attributes.TowerPanelTag })

--[[ Asks another controller to do something, if it is there. The puzzle screens
     are optional — a build with the vault turned off has no VaultController —
     so this must be a lookup that can come back empty rather than a require. ]]
local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end
local CLOSET_TAG = "FL_RescueCloset"

-- Ten scans a second. A prompt that appears a frame late is imperceptible; a
-- raycast plus a roster walk every frame during a horde is not. It also happens
-- to be SurvivorService's own interact rate limit, so a scan can never produce a
-- request the server will drop.
local SCAN_INTERVAL = 0.1

-- How long a held key waits before asking again. Comfortably longer than any
-- round trip, because a duplicate request restarts the hold server-side.
local RETRY_INTERVAL = 0.6

--[[ A downed teammate is on the floor and a centre-screen ray sails over them,
     so anything inside this cone and inside interact range also counts. Wide,
     because the alternative is a player crouching over a friend wondering why
     the game will not let them help. ]]
local FLOOR_CONE = math.cos(math.rad(55))

--[[ A ceiling on what the near sweep will look at. Standing in a cluttered room
     can put a lot of parts inside arm's reach, and this runs on a phone; the
     nearest handful is all that can plausibly be the answer, and an unbounded
     query is how a spatial call becomes the thing you are optimising. ]]
--[[ The broadphase returns the FIRST parts it finds, not the nearest, and floors
     and walls compete for the same slots, so 24 could leave the crate out of a
     detailed room. ]]
local NEAR_SWEEP_MAX = 96

--[[ Set by build(), called by update(). A forward declaration rather than a
     second Heartbeat connection: the stale-touch check below belongs to the
     tap button, which build() owns, and the frame loop that has to run it is
     already connected further down. ]]
local dropStaleTouch: (() -> ())? = nil

local PROMPT_WIDTH = 460
local PROMPT_HEIGHT = 46
-- The key's box, and the air either side of a key with a longer name than E.
local KEY_BOX = 26
local KEY_PAD = 6
-- The hold's bar, and how far it stands off the foot of the plate there is under a thumb.
local PROGRESS_HEIGHT = 4
local PROGRESS_FOOT = 7
--[[ The smaller line, by its middle: this far under the first line's. Under a
     thumb the first goes up by LOSS_LIFT to make room, so the two stand in the
     middle of the plate together. Anywhere else it stays where it always is. ]]
local LOSS_DROP = 20
local LOSS_LIFT = 8
-- On touch: the air either side of the words, and the smallest they may be set to fit a phone.
local TOUCH_PAD = 16
local TOUCH_TEXT_MIN = 11

--[[
	What a verb is called.

	Most verbs here are words already: TAKE, READ, LIGHT, RESCUE, RESUPPLY, REVIVE,
	PULL UP, HEAL. These are the ones that are not. KEYPAD SECURITY VAULT and POWER
	GENERATOR 3 are labels, and only somebody who knows the puzzle could say what
	pressing would do. The words alone change; everything that acts on a verb (the
	puzzles' presses, the pad's USE) goes on reading the one it always had.

	The light towers' four say what the Campaign's card says for the same job
	(CampaignConfig.Guide).
]]
local VERB: { [string]: string } = {
	POWER = "POWER UP",
	THROW = "SWITCH ON",
	KEYPAD = "UNLOCK",
	SWITCHES = "SET THE SWITCHES AT",
	ENTER = "GO THROUGH",
	FIT = "PUT IN THE",
	UNLOCK = "TYPE THE CODE AT",
	REWIRE = "FIX THE WIRES AT",
	REPEAT = "REPEAT THE SIGNAL AT",
	TUNE = "TUNE THE SIGNAL AT",
	START = "START THE GENERATOR AT",
	POUR = "POUR IN THE",
	["POWER ON"] = "SWITCH ON THE",
}

-- What a thing says that is short of something: there is nothing to press, and no target for a press to be about.
local NEEDS = "NEEDS"
-- And the workbench in a wave, for as long as that lasts.
local WAIT = "WAIT FOR"
-- And a crate that has nothing until it is back.
local EMPTY = "EMPTY"
local ONLY_WORDS: { [string]: boolean } = { [NEEDS] = true, [WAIT] = true, [EMPTY] = true }

-- What a hold says that was broken off, by the server's word for it, and for how long.
local BROKEN: { [string]: string } = { Far = "TOO FAR AWAY", Hit = "STOPPED BY A HIT" }
local BROKEN_FOR = 1
-- How near the crosshair has to pass the middle of a thing for its owner-to-be to be looking straight at it.
local STARE_WITHIN = 1.25

-- And what it turns into once the server says the hold has begun.
local DOING: { [string]: string } = {
	REVIVE = "REVIVING",
	["PULL UP"] = "PULLING UP",
	HEAL = "HEALING",
	RESCUE = "RESCUING",
	RESUPPLY = "RESUPPLYING",
	["POWER ON"] = "SWITCHING ON THE",
	POUR = "POURING IN THE",
}

-- The light towers' boards that are not about wires, by GeneratorConfig.Kind.
local BOARD_VERB: { [string]: string } = {
	Echo = "REPEAT",
	Dial = "TUNE",
	Crank = "START",
}

-- Where to read what is in a slot already, which is what taking another for it puts down.
local HELD: { [string]: string } = {
	[Enums.Slot.Primary] = LA.PrimaryId,
	[Enums.Slot.Secondary] = LA.SecondaryId,
	[Enums.Slot.Melee] = LA.MeleeId,
	[Enums.Slot.Throwable] = LA.ThrowableId,
	[Enums.Slot.Health] = LA.HealthItemId,
	[Enums.Slot.Pills] = LA.PillItemId,
}

-- What can be handed to a friend who has none: SurvivorService's own list.
local GIVEN: { [string]: boolean } = {
	[Enums.Slot.Health] = true,
	[Enums.Slot.Pills] = true,
	[Enums.Slot.Throwable] = true,
}

-- What can take a boss's book: the two guns and the melee weapon, and only the one in your hands.
local ENCHANTABLE: { [string]: boolean } = {
	[Enums.Slot.Primary] = true,
	[Enums.Slot.Secondary] = true,
	[Enums.Slot.Melee] = true,
}

local UPRIGHT: { [string]: boolean } = {
	[STATE.Healthy] = true,
	[STATE.Hurt] = true,
}

local PromptController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local gui: ScreenGui
-- The scaled content layer. See Client/UI/ScaleLayer.
local root: Frame
local panel: Frame
local keyBox: Frame
local keyLine: UIStroke
local keyLabel: TextLabel
--[[ The prompt itself, as a button, on a touchscreen only. See makeTappable. ]]
local tapButton: TextButton
local tapPlate: Frame
local tapLine: UIStroke
local textLabel: TextLabel
local loseLabel: TextLabel
local progressBar: Frame
local progressFill: Frame

local rayParams: RaycastParams
--[[ For the near sweep below. Built once and refiltered with the ray's, since
     both exclude exactly the same thing — the player's own character. ]]
local nearParams: OverlapParams
local filtered: Model? = nil
local filteredHorde: Instance? = nil
local input: any = nil

local state = {
	enabled = true,
	cinematic = false,

	-- What the local scan believes is interactable right now.
	target = nil :: Instance?,
	verb = "",
	subject = "",
	subjectColor = COLOR.TextPrimary,
	holdable = false,
	-- The line under it: what taking this would put on the floor, or what it needs first, or "".
	loses = "",
	-- A friend a shove from here would free. The verb is SHOVE then, and there is no target.
	pinned = nil :: Player?,

	-- What the server confirmed we are actually doing, and who or what to.
	serverVerb = "",
	heldSubject = "",
	heldColor = COLOR.TextPrimary,
	duration = 0,
	elapsed = 0,
	holding = false,
	-- Whom the hold is on, when it is on somebody, and whether a claw has it standing still.
	helped = nil :: Player?,
	heldUp = false,
	-- What broke the last hold off, in words, and until when that is said.
	broken = "",
	brokenUntil = 0,

	--[[ What the scan that is running has been told about walls, by thing, and since when
	     somebody has been looking straight at one that is said to be behind one. ]]
	asked = {} :: { [Instance]: boolean },
	stares = setmetatable({}, { __mode = "k" }) :: { [Instance]: { since: number, seen: number } },

	scanClock = 0,
	lastRequest = 0,
	--[[ The verb the in-flight request was made with and whether that is a hold,
	     for getVerb and holdingUse, and what it was made on, in the prompt's own
	     words: the server knows a crate only by the name of its model. ]]
	requestVerb = "",
	requestHold = false,
	requestSubject = "",
	requestColor = COLOR.TextPrimary,
	alpha = 0,
	-- What was last written: the words, the line under them and the key.
	shownText = "",
	shownLoses = "",
	shownKey = "",
	-- The same words without their colour tags, as last laid out. See layoutPrompt.
	plain = "",
	-- How many times as long as it is tall the hold's bar is, for RoundBar.
	barAspect = 1,
	interactKey = "E",
	shoveKey = "",
	--[[ Whether the player is on a touchscreen, from InputController's scheme
	     rather than from the device: a phone in a dock with a pad attached is a
	     gamepad player, and the prompt must say what they are holding. Refreshed
	     by readKeyGlyph, which schemeChanged also drives. ]]
	touch = false,
}

-- ── construction ────────────────────────────────────────────────────────────

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Prompt"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Prompt
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	root = ScaleLayer.new(gui, "Scaled")

	panel = Instance.new("Frame")
	panel.Name = "Prompt"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	-- Its place and its size are layoutPrompt's.
	panel.BackgroundTransparency = 1
	panel.Visible = false
	panel.Parent = root

	keyBox = Instance.new("Frame")
	keyBox.Name = "Key"
	keyBox.AnchorPoint = Vector2.new(0, 0.5)
	-- The panel's own left end, which is where the words are measured from, however wide it is.
	keyBox.Position = UDim2.fromScale(0, 0.5)
	-- As wide as the key's name needs, which is layoutPrompt's to say.
	keyBox.Size = UDim2.fromOffset(KEY_BOX, KEY_BOX)
	keyBox.BackgroundColor3 = COLOR.PanelRaised
	keyBox.BackgroundTransparency = 0.15
	keyBox.BorderSizePixel = 0
	keyBox.Parent = panel

	keyLine = Widgets.edge(keyBox, SHAPE.Piece, COLOR.Accent)

	keyLabel = Instance.new("TextLabel")
	keyLabel.Name = "Glyph"
	keyLabel.BackgroundTransparency = 1
	keyLabel.Size = UDim2.fromScale(1, 1)
	keyLabel.Font = FONT.Heading
	keyLabel.TextSize = TEXT.Body
	keyLabel.TextColor3 = COLOR.AccentBright
	keyLabel.Text = ""
	keyLabel.Parent = keyBox

	--[[
		THE PROMPT IS THE BUTTON, ON A PHONE.

		There has always been a USE button on the touch pad, in the bottom-right
		corner, appearing when there is something to use. It works and almost
		nobody finds it: the thing that tells you an action exists is in the middle
		of the screen and the thing that performs it is two hundred pixels away in
		the corner, and a player's thumb goes to what they are reading.

		So on touch the prompt draws itself as a panel and takes the tap. A press
		holds Interact down and a lift releases it, which is one behaviour covering
		both kinds of interaction — a tap picks a gun up and a held thumb revives a
		teammate, with the bar filling under the finger doing it.

		── AND IT ONLY EXISTS WHEN IT IS NEEDED ────────────────────────────────
		A GuiButton swallows the touch that starts on it, so this is a patch of
		screen the player cannot turn the camera from — which is why it is exactly
		the panel's own size, why the panel is no wider than its words, and why it
		is Visible only on touch AND only while there is something to interact
		with. That is a few seconds a minute, in a patch a sixth of the screen
		wide, at a moment when the player is looking at the thing rather than
		turning away from it.
	]]
	tapPlate = Instance.new("Frame")
	tapPlate.Name = "Plate"
	tapPlate.Size = UDim2.fromScale(1, 1)
	tapPlate.BackgroundColor3 = COLOR.PanelRaised
	tapPlate.BackgroundTransparency = 0.25
	tapPlate.BorderSizePixel = 0
	tapPlate.Visible = false
	--[[ Behind the text, which is built after it and therefore draws on top
	     under Sibling ZIndex ordering. ]]
	tapPlate.Parent = panel

	tapLine = Widgets.edge(tapPlate, SHAPE.Tile, COLOR.Accent)

	textLabel = Instance.new("TextLabel")
	textLabel.Name = "Text"
	-- Where it sits in the panel is layoutPrompt's, which knows whether there is a key beside it.
	textLabel.AnchorPoint = Vector2.new(0, 0.5)
	textLabel.BackgroundTransparency = 1
	textLabel.Font = FONT.Heading
	textLabel.TextSize = TEXT.Large
	textLabel.TextColor3 = COLOR.TextPrimary
	textLabel.TextXAlignment = Enum.TextXAlignment.Left
	textLabel.RichText = true
	textLabel.Text = ""
	textLabel.Parent = panel
	-- Only a thumb's prompt has a plate. Everybody else's is words on whatever is behind them.
	Widgets.outlined(textLabel)

	loseLabel = Instance.new("TextLabel")
	loseLabel.Name = "Loses"
	loseLabel.AnchorPoint = Vector2.new(0, 0.5)
	loseLabel.BackgroundTransparency = 1
	loseLabel.Font = FONT.Heading
	loseLabel.TextSize = TEXT.Small
	loseLabel.TextColor3 = COLOR.TextSecondary
	loseLabel.Text = ""
	loseLabel.Parent = panel
	Widgets.outlined(loseLabel)

	progressBar = Instance.new("Frame")
	progressBar.Name = "Progress"
	progressBar.AnchorPoint = Vector2.new(0.5, 1)
	-- Where it is and how long is layoutPrompt's.
	progressBar.BackgroundColor3 = COLOR.Background
	progressBar.BackgroundTransparency = 0.25
	progressBar.BorderSizePixel = 0
	progressBar.Visible = false
	progressBar.Parent = panel

	progressFill = RoundBar.fill(progressBar, "Fill", COLOR.Accent)

	--[[ Last, so it is the topmost sibling and the tap reaches it rather than
	     the labels. Transparent and text-free: the panel underneath is what the
	     player sees, and this is only the hit area over it. ]]
	tapButton = Instance.new("TextButton")
	tapButton.Name = "Tap"
	tapButton.Size = UDim2.fromScale(1, 1)
	tapButton.BackgroundTransparency = 1
	tapButton.Text = ""
	tapButton.AutoButtonColor = false
	--[[ Never a gamepad focus candidate. It is invisible off touch and Roblox does
	     not select invisible objects, but this is a button living in the HUD layer
	     rather than in a panel, and a controller landing on it would be a stuck
	     selection with nothing to explain it. ]]
	tapButton.Selectable = false
	tapButton.Visible = false
	tapButton.Parent = panel

	--[[
		Down and up rather than Activated, so a HOLD works: Activated only fires on
		release and would turn a five-second revive into a tap that does nothing.

		── AND THE FINGER OWNS IT, NOT THE BUTTON ──────────────────────────────
		The release used to be answered on MouseLeave as well, reaching for it as
		a safety net because a finger that slides off the button never sends
		MouseButton1Up. It is the wrong net, and it is the same one TouchController
		took out of the pad: a GuiObject raises MouseLeave when the touch LEAVES
		ITS BOUNDS, not when the finger lifts.

		This button is a thumb tall in the MIDDLE of the screen — which is exactly
		where the thumb that steers the camera lives. So on a phone, holding it
		for the several seconds a revive takes meant holding a thumb inside a
		56-pixel band while not moving it, and every drift out of that band sent
		CancelInteract. A player could stand over a downed teammate with the
		prompt on screen, hold USE, and simply never revive them.

		So the touch is remembered and released from UserInputService.InputEnded,
		which fires for that exact InputObject when the finger actually lifts,
		wherever it has wandered to by then. Identical to the pad's fix, for the
		identical reason — see newButton's note there.
	]]
	local heldInput: InputObject? = nil

	local function releaseTap()
		--[[ Only what a finger on the prompt is holding. The prompt goes off the
		     screen for reasons of its own, and USE can be down on the pad's button
		     or on a tablet's keyboard as it does. ]]
		if not heldInput then
			return
		end
		heldInput = nil
		if input and typeof(input.raise) == "function" then
			input:raise(input.Action.Interact, false)
		end
	end

	trove:connect(tapButton.InputBegan, function(inputObject: InputObject)
		if
			inputObject.UserInputType ~= Enum.UserInputType.Touch
			and inputObject.UserInputType ~= Enum.UserInputType.MouseButton1
		then
			return
		end
		-- Nor a thumb that is turning the view and runs over it. See TouchController's newButton.
		if inputObject.UserInputState ~= Enum.UserInputState.Begin then
			return
		end
		--[[ One finger at a time. A second touch landing on the prompt would
		     overwrite the InputObject being watched for, and the first finger's
		     lift would then never release the hold. ]]
		if heldInput then
			return
		end
		--[[ SHOVE NICK FREE is made the moment it is pressed. It goes down and up at
		     once, and there is nothing for the lift to let go of. ]]
		if state.pinned and not state.holding then
			if input and typeof(input.raise) == "function" and input:raise(input.Action.Shove, true) then
				input:raise(input.Action.Shove, false)
			end
			return
		end
		if input and typeof(input.raise) == "function" and input:raise(input.Action.Interact, true) then
			heldInput = inputObject
		end
	end)

	trove:connect(UserInputService.InputEnded, function(inputObject: InputObject)
		if heldInput == inputObject then
			releaseTap()
		end
	end)

	--[[ And the case InputEnded cannot cover: an InputObject that has already
	     finished without delivering one — a touch cancelled by the OS, a window
	     losing focus mid-hold. Checked from the frame loop this file already
	     runs rather than from a second one, because the cost of missing it is an
	     interact held for the rest of the round. ]]
	dropStaleTouch = function()
		local current = heldInput
		if
			current
			and (
				current.UserInputState == Enum.UserInputState.End
				or current.UserInputState == Enum.UserInputState.Cancel
			)
		then
			releaseTap()
		end
	end
	--[[ And when the prompt goes away under the finger — the teammate got up,
	     the crate emptied, somebody else took the gun. Nothing else would ever
	     send the release in that case. ]]
	trove:connect(tapButton:GetPropertyChangedSignal("Visible"), function()
		if not tapButton.Visible then
			releaseTap()
		end
	end)

	rayParams = RaycastUtil.excluding({})

	--[[ Exclude, like the ray, and RespectCanCollide so a decoration part or an
	     effect volume never answers the near sweep. Built once; the filter
	     contents are refreshed with the ray's whenever the character changes. ]]
	--[[ CanQuery decides, not CanCollide. Every pickup is built CanCollide
	     false on purpose (and CanQuery true), so respecting CanCollide meant the
	     near sweep could never find a medkit on the floor, which is the one
	     thing it exists for on a phone. ]]
	nearParams = OverlapParams.new()
	nearParams.FilterType = Enum.RaycastFilterType.Exclude
	nearParams.RespectCanCollide = false
	nearParams.MaxParts = NEAR_SWEEP_MAX
end

--[[ The panel for this scheme and, on touch, for these words, which are measured
     with their colours out of them. With a key or a button to press it is one box
     in one place, under the crosshair rather than on it, since the prompt must
     never sit on top of the thing you are about to shoot. That place is not far
     enough down on a phone, and that box is over the health bars, so a controller
     clipped to one gets it where a thumb would have it.

     The key's box goes when there is no key to show, on a phone and on a pad with
     nothing bound to this, where an empty box is a promise there is a button. The
     words are left-aligned from just past the box, so without it they close the
     gap and stand in the middle. ]]
local function layoutPrompt()
	local screen = TouchLayout.now()
	local left, right, top = TouchLayout.promptRoom(screen)
	local key, loses = state.shownKey, state.shownLoses
	local boxed = key ~= ""
	local box =
		math.max(math.ceil(TouchLayout.textWidth(key, TEXT.Body, FONT.Heading)) + KEY_PAD * 2, KEY_BOX)
	keyBox.Visible = boxed
	keyBox.Size = UDim2.fromOffset(box, KEY_BOX)

	local indent = if boxed then box + LAYOUT.ElementGap * 2 else 0
	local lift = if state.touch and loses ~= "" then LOSS_LIFT else 0
	local align = if boxed then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	textLabel.Position = UDim2.new(0, indent, 0.5, -lift)
	textLabel.Size = UDim2.new(1, -indent, 0, KEY_BOX)
	textLabel.TextXAlignment = align
	loseLabel.Position = UDim2.new(0, indent, 0.5, LOSS_DROP - lift)
	loseLabel.Size = UDim2.new(1, -indent, 0, TEXT.Small)
	loseLabel.TextXAlignment = align

	if not state.touch then
		--[[ The key and its words are in the middle together, and the hold's bar is as
		     long as the two of them. They hung from the left end of a box 460 wide,
		     so a short one was all to the left of the crosshair over a bar that ran
		     on far past it. ]]
		local size, most = TEXT.Large, math.huge
		if screen.short then
			most = math.min(PROMPT_WIDTH, right - left)
			size = TouchLayout.fitText(state.plain, FONT.Heading, most - indent, TEXT.Large, TEXT.Small)
		end
		local words = math.max(
			TouchLayout.textWidth(state.plain, size, FONT.Heading),
			TouchLayout.textWidth(loses, TEXT.Small, FONT.Heading)
		)
		local width = math.min(indent + math.ceil(words), most)
		textLabel.TextSize = size
		panel.AnchorPoint = Vector2.new(0.5, if screen.short then 0 else 0.5)
		panel.Position = if screen.short then UDim2.new(0.5, 0, 0, top) else UDim2.fromScale(0.5, 0.63)
		panel.Size = UDim2.fromOffset(width, PROMPT_HEIGHT)
		progressBar.Position = UDim2.fromScale(0.5, 1)
		progressBar.Size = UDim2.new(1, 0, 0, PROGRESS_HEIGHT)
		state.barAspect = width / PROGRESS_HEIGHT
		return
	end
	local room = right - left - TOUCH_PAD * 2
	local size = TouchLayout.fitText(state.plain, FONT.Heading, room, TEXT.Large, TOUCH_TEXT_MIN)
	local words = math.max(
		TouchLayout.textWidth(state.plain, size, FONT.Heading),
		TouchLayout.textWidth(loses, TEXT.Small, FONT.Heading)
	)
	local width = math.min(words, room) + TOUCH_PAD * 2
	-- In the middle if it fits there, and otherwise as near it as the pad allows.
	local middle = TouchLayout.middle(screen, left, right, width)
	textLabel.TextSize = size
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.fromOffset(middle, top)
	panel.Size = UDim2.fromOffset(width, TouchLayout.PromptHeight)
	-- Inside the plate, under the words and as wide as they are, clear of its round corners.
	progressBar.Position = UDim2.new(0.5, 0, 1, -PROGRESS_FOOT)
	progressBar.Size = UDim2.new(1, -TOUCH_PAD * 2, 0, PROGRESS_HEIGHT)
	state.barAspect = (width - TOUCH_PAD * 2) / PROGRESS_HEIGHT
end

-- `words` in a colour of their own, and nothing at all for none.
local function coloured(color: Color3, words: string): string
	if words == "" then
		return ""
	end
	return string.format(
		'<font color="#%02X%02X%02X">%s</font>',
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5),
		words
	)
end

--[[ What taking something for `slot` would cost. Whatever is in there already goes
     on the floor first, always (InventoryService's pickup). ]]
local function losesFor(slot: any): string
	local attribute = HELD[tostring(slot)]
	local held = if attribute then Attributes.get(player, attribute, "") else ""
	return if typeof(held) == "string" and held ~= ""
		then "DROPS YOUR " .. CalloutConfig.itemName(held)
		else ""
end

-- ── target scanning ─────────────────────────────────────────────────────────

local function survivorColor(target: Player): Color3
	local hud = Registry.find("HudController")
	if hud and typeof(hud.getSurvivorColor) == "function" then
		local ok, color = pcall(hud.getSurvivorColor, hud, target)
		if ok and typeof(color) == "Color3" then
			return color
		end
	end
	return COLOR.TextPrimary
end

--[[ The server offers RESCUE only while a teammate is dead and not out of lives
     for the round, and only when closets are on. Read from the attributes the
     server already replicates. ]]
local function someoneAwaitingRescue(): boolean
	if not GameConfig.RespawnClosetsEnabled then
		return false
	end
	for _, other in Players:GetPlayers() do
		if
			other ~= player
			and Attributes.get(other, PA.State, "") == STATE.Dead
			and Attributes.get(other, PA.Eliminated, false) ~= true
		then
			return true
		end
	end
	return false
end

--[[ What is in this player's hand that `other` has none of and could be given, or nil. Never
     Wally, who is everybody's. ]]
local function giftFor(other: Player): string?
	local slot = Attributes.get(player, LA.ActiveSlot, "")
	if
		not GIVEN[slot]
		or Attributes.get(player, PA.IsWalrus, false) == true
		or Attributes.get(other, PA.IsWalrus, false) == true
		or Attributes.get(player, PA.ManningTurret, false) == true
	then
		return nil
	end
	local itemId = Attributes.get(player, HELD[slot], "")
	if itemId == "" or itemId == Enums.Throwable.Wally or Attributes.get(other, HELD[slot], "") ~= "" then
		return nil
	end
	return itemId
end

--[[ What holding the key on this player would mean, mirroring the server's
     classification. Returns nil when the answer is "nothing". ]]
local function classifyPlayer(other: Player): (string?, boolean)
	if Rivals.isOn() then
		return nil, false
	end
	local otherState = Attributes.get(other, PA.State, STATE.Spectating)
	if otherState == STATE.Incapacitated then
		return "REVIVE", true
	elseif otherState == STATE.LedgeHanging then
		return "PULL UP", true
	elseif otherState == STATE.Dead then
		-- Out of lives this round: the server refuses the defib, so offer nothing.
		if Attributes.get(other, PA.Eliminated, false) == true then
			return nil, false
		end
		if Attributes.get(player, LA.HealthItemId, "") == Enums.HealthItem.Defibrillator then
			return "REVIVE", true
		end
		return nil, false
	elseif UPRIGHT[otherState] then
		if
			Attributes.get(player, LA.HealthItemId, "") == Enums.HealthItem.Medkit
			and (
				Attributes.get(other, PA.Health, HEAL_BELOW) < HEAL_BELOW
				or Attributes.get(other, PA.IncapCount, 0) > 0
			)
		then
			return "HEAL", true
		elseif giftFor(other) then
			return "GIVE", false
		end
	end
	return nil, false
end

--[[ What pressing on `instance` would do: the thing itself, the verb, what it is
     called, whether it is a hold, its colour, and the line under it: what taking it
     would cost, or what it needs first. ]]
local function classifyInstance(instance: Instance): (Instance?, string?, string?, boolean, Color3?, string?)
	local node: Instance? = instance
	while node and node ~= Workspace do
		--[[ Both, as the server asks for them: a map's own item pad may name its slot,
		     and with nothing on it there is nothing to take. ]]
		local slot, itemId = node:GetAttribute(PICKUP.Slot), node:GetAttribute(PICKUP.ItemId)
		if slot ~= nil and itemId ~= nil then
			local color = if node:GetAttribute(PICKUP.Gold) == true
				then COLOR.AccentBright
				else COLOR.TextPrimary
			return node, "TAKE", CalloutConfig.pickupName(node), false, color, losesFor(slot)
		end
		--[[
			An enchantment book, dropped by a boss.

			TAKE, and therefore a keypress, and that is worth being deliberate
			about — it was nearly a walk-over. An enchantment goes onto the weapon
			in your HANDS, so a book you collect by brushing past it is a boss
			reward spent on whatever you happened to be holding, which on the way
			out of a Tank fight is usually not what you wanted. A press is the
			difference between a reward and an accident.

			It also makes the prompt do the work it should: the name is readable
			from interact range, so "switch to the shotgun before you take it" is
			a play you can actually make.

			Named rather than called "BOOK" and no more, in the enchantment's own
			colour — the same colour the thing on the floor is glowing and the same
			one the HUD tile takes once it is on. Three places, one value, so they
			read as one object. The name is the one a ping gives it (CalloutConfig).

			With no weapon in hand there is nothing for it to go onto, and the server
			leaves the book where it is without a word (EnchantService:claimBook). The
			small line says what is missing before the press rather than after it.
		]]
		--[[ Wally. He rides the throwable slot, so he displaces what is in it the
		     way a pipe bomb would, and the prompt says so the same way: one that
		     quietly hit the floor would be a surprise somebody finds out about
		     in a horde. With nothing to lose, the line says what he is for. ]]
		if CollectionService:HasTag(node, WALLY_TAG) then
			local loses = losesFor(Enums.Slot.Throwable)
			return node, "TAKE", "WALLY", false, COLOR.AccentBright, if loses ~= "" then loses else WALLY_FOR
		end
		--[[ The workbench: one press, and it opens on this screen. Shut, in a wave, it says what it waits for
		     and offers no key, because a bench that said nothing would look like one that is broken. ]]
		if CollectionService:HasTag(node, BENCH_TAG) then
			if node:GetAttribute(Attributes.GunBench.Open) == true then
				return node, "USE", "THE WORKBENCH", false, COLOR.TextPrimary
			end
			return node, WAIT, "A QUIET MOMENT", false, COLOR.TextPrimary
		end
		if CollectionService:HasTag(node, ENCHANT_BOOK_TAG) then
			local enchant = EnchantConfig.get(node:GetAttribute(ENCHANT_BOOK.Id))
			if not enchant then
				return nil, nil, nil, false, nil
			end
			local inHand = Attributes.get(player, LA.ActiveSlot, "")
			local needs = if ENCHANTABLE[inHand] then "" else "TAKE OUT A WEAPON FIRST"
			return node, "TAKE", CalloutConfig.bookName(enchant.id), false, enchant.color, needs
		end
		--[[ POWER ON at Campaign's radio mast (or the light tower that sends
		     the signal): HOLD, the label the server published with it. The
		     server tags the target only while it can be pressed, so this never
		     offers a hold it will refuse, and in Classic and Versus nothing
		     carries the tag at all. ]]
		if CollectionService:HasTag(node, Attributes.CampaignPowerTag) then
			local label = Attributes.get(Workspace, GA.CampaignMastLabel, CampaignConfig.Copy.PromptMast)
			return node, CampaignConfig.Copy.PromptVerb, label, true, COLOR.Danger
		end
		--[[ Only while somebody is actually waiting to be rescued, the server's
		     own rule. Offered on every closet all round, the prompt never
		     cleared (a refusal sends no reply), and on a phone it turned the
		     PING button into a dead USE every time a closet was in view. ]]
		if CollectionService:HasTag(node, CLOSET_TAG) then
			if not someoneAwaitingRescue() then
				return nil, nil, nil, false, nil
			end
			return node, "RESCUE", "SURVIVOR", true, COLOR.TextPrimary
		end
		if CollectionService:HasTag(node, AMMO_CRATE_TAG) then
			--[[ A spent crate is not a prompt. The ghost stays visible so the spot
			     still reads as a resupply point, but offering a hold that the
			     server will refuse is worse than offering nothing. ]]
			if node:GetAttribute(CRATE.Spent) == true then
				if not GameConfig.Interaction.SayWhy then
					return nil, nil, nil, false, nil
				end
				--[[ But the ghost says what it is and when it is a crate again. Without a time
				     where the round's rule is that it never is. ]]
				local back = tonumber(node:GetAttribute(CRATE.RespawnAt)) or 0
				local left = math.ceil(back - Workspace:GetServerTimeNow())
				local when = if left > 0 and not ModifierConfig.blocksCrateRespawn(Workspace)
					then string.format("· BACK IN %d", left)
					else ""
				return node, EMPTY, when, false, COLOR.TextSecondary
			end
			return node, "RESUPPLY", "AMMO", true, COLOR.Accent
		end
		--[[ A Campaign light tower's puzzle, all presses (handlePuzzlePress
		     sends them to TowerPuzzleController). Here, after the crate and
		     before every PuzzleConfig tag, not beside POWER ON: only the props
		     Campaign builds carry these tags, and each node's tags are all asked
		     before the walk goes up to its parent, so nothing else here can be
		     shadowed by them. TAKE uses the pickup range below (the server
		     allows the fuse a little more). ]]
		if CollectionService:HasTag(node, Attributes.TowerFuseTag) then
			local thing = node:GetAttribute(TA.Thing)
			local copy = CampaignConfig.Copy
			local name = if thing == "Can"
				then copy.PromptCan
				elseif thing == "Key" then copy.PromptKey
				else copy.PromptFuse
			return node, "TAKE", name, false, COLOR.AccentBright
		end
		if CollectionService:HasTag(node, Attributes.TowerNoteTag) then
			return node, "READ", tostring(node:GetAttribute(PUZZLE.CluePrompt) or "NOTE"), false, COLOR.Accent
		end
		if CollectionService:HasTag(node, Attributes.TowerPanelTag) then
			--[[ The junction box. FIT only for whoever carries this tower's fuse or
			     its key, and POUR, which is held, only for whoever has a can: anybody
			     else would be offered a press the server refuses, and is told what it
			     is short of instead. ]]
			local index = math.floor(tonumber(node:GetAttribute(TA.Index)) or 0)
			local kind = node:GetAttribute(TA.Puzzle)
			-- The fuse is in: CONNECT, for anybody, until the wires behind it are joined.
			if kind == "Fuse" and node:GetAttribute(TA.PuzzleStep) == "Connect" then
				return node, "CONNECT", CampaignConfig.Copy.PromptConnect, false, COLOR.AccentBright
			end
			if kind == "Fuse" then
				if tonumber(Attributes.get(player, PA.CarryingFuse, 0)) ~= index then
					local where = CampaignGuide.atBox("Fuse", index)
					return node, NEEDS, CampaignConfig.Copy.PromptNoFuse, false, COLOR.AccentBright, where
				end
				return node, "FIT", CampaignConfig.Copy.PromptFuse, false, COLOR.AccentBright
			end
			if kind == "Fuel" or kind == "Key" then
				local copy, fuel = CampaignConfig.Copy, kind == "Fuel"
				if tonumber(Attributes.get(player, PA.CarryingFuse, 0)) ~= index then
					local where = CampaignGuide.atBox(kind, index)
					local missing = if fuel then copy.PromptNoCan else copy.PromptNoKey
					return node, NEEDS, missing, false, COLOR.AccentBright, where
				end
				if fuel then
					return node, "POUR", copy.PromptCan, true, COLOR.AccentBright
				end
				return node, "FIT", copy.PromptKey, false, COLOR.AccentBright
			end
			local verb = if kind == "Code"
				then "UNLOCK"
				elseif kind == "Switches" then "SWITCHES"
				elseif kind == "Panel" then BOARD_VERB[node:GetAttribute(TA.PuzzleBoard)] or "REWIRE"
				else nil
			if not verb then
				return nil, nil, nil, false, nil
			end
			-- The code or the order, or where it is, before anybody opens the box to find that out.
			local known = CampaignGuide.atBox(kind, index)
			return node,
				verb,
				string.format(CampaignConfig.Copy.ArrowTower, index),
				false,
				COLOR.Accent,
				known
		end
		--[[
			The vault puzzle: a keypad and four documents somebody left behind.

			Both are INSTANT and both are answered here rather than on the server,
			which is why neither has a branch in SurvivorService._classify. Reading
			a document and opening a number pad are things that happen on one
			player's screen; they grant nothing, move nothing and cost nothing, so
			there is nothing for a server to validate. The moment something is
			actually at stake — the code itself — it goes up as its own remote and
			PuzzleService is the only thing that decides.

			A solved vault stops prompting. The door is already open; offering to
			type a code into it would be offering to do nothing.
		]]
		if CollectionService:HasTag(node, PuzzleConfig.KeypadTag) then
			if Attributes.get(Workspace, GA.VaultSolved, false) == true then
				return nil, nil, nil, false, nil
			end
			return node, "KEYPAD", "SECURITY VAULT", false, COLOR.Accent
		end
		--[[ The cash in the vault. Tagged only once the door is open, so before
		     that it is scenery and there is nothing to offer. ]]
		if CollectionService:HasTag(node, PuzzleConfig.StockpileTag) then
			local label = tostring(node:GetAttribute(PUZZLE.CluePrompt) or "SUPPLIES")
			return node, "TAKE", label, false, COLOR.Accent
		end
		--[[ A generator, on the map that has them. Tagged only while it is the
		     objective and untagged the moment it powers, so a running machine
		     offers nothing at all — the same rule the spent ammo crate follows,
		     and for the same reason.

		     Instant like the two above it and answered the same way: pressing
		     interact asks the SERVER for a panel to draw. It is not opened here,
		     because whether this is the next generator in the order is a fact
		     only the server has, and a panel that opened and then told the player
		     it was the wrong machine would be a screen in front of somebody who
		     needs to be running. ]]
		if CollectionService:HasTag(node, PuzzleConfig.GeneratorTag) then
			local label = tostring(node:GetAttribute(PUZZLE.CluePrompt) or "GENERATOR")
			--[[ The next one in the order is lit; the rest are dim. Read off the
			     prop's own number against the team's count, so a player crossing
			     the map can tell at a glance which machine is theirs without
			     walking up to it and being refused. ]]
			local order = tonumber(node:GetAttribute(PUZZLE.GeneratorOrder)) or 0
			local held = tonumber(Attributes.get(Workspace, GA.CluesFound, 0)) or 0
			local colour = if order == held + 1 then COLOR.Accent else COLOR.TextDim
			return node, "POWER", label, false, colour
		end
		--[[
			A fuse box, on the map that has them.

			Every un-thrown box is lit the SAME, which is the one place this
			differs from the generator above it and the difference is the whole
			puzzle. A generator's order is public — it is painted on the side of
			five machines — so the prompt can helpfully dim the four that are not
			next. This order is the secret the objective is made of, and a prompt
			that brightened the correct box would hand the sequence to anybody
			who walked past it and hand it in a way that never reaches the server
			at all.

			A thrown box is untagged and prompts on nobody, so the only thing a
			player learns from the prompts is which boxes are left.
		]]
		if CollectionService:HasTag(node, PuzzleConfig.FuseTag) then
			local label = tostring(node:GetAttribute(PUZZLE.CluePrompt) or "FUSE BOX")
			return node, "THROW", label, false, COLOR.Accent
		end
		--[[
			A beacon, on the map that has them. One that burns is done, and offers
			nothing, like a generator that runs. It keeps its tag, because the guide
			counts them and nothing may be blown up or painted that has it.
		]]
		if CollectionService:HasTag(node, PuzzleConfig.BeaconTag) then
			if node:GetAttribute(PUZZLE.BeaconLit) == true then
				return nil, nil, nil, false, nil
			end
			local label = tostring(node:GetAttribute(PUZZLE.CluePrompt) or "BEACON")
			return node, "LIGHT", label, false, COLOR.Accent
		end
		--[[ A door that moves you. Tagged only while the server will honour it,
		     so the boarded one offers nothing until the boards are off — the same
		     rule the stockpile follows, and for the same reason: a prompt the
		     server is going to refuse is worse than no prompt. ]]
		if CollectionService:HasTag(node, PuzzleConfig.DoorwayTag) then
			local label = tostring(node:GetAttribute(PUZZLE.DoorwayPrompt) or "DOOR")
			return node, "ENTER", label, false, COLOR.Accent
		end
		if CollectionService:HasTag(node, PuzzleConfig.ClueTag) then
			local label = tostring(node:GetAttribute(PUZZLE.CluePrompt) or "DOCUMENT")
			--[[ A clue already in the team's hands is a document you re-read; one
			     that is not is a thing you pick up. Same key, same remote, and the
			     server decides which it actually was — this only changes the word,
			     so a player can tell at a glance what they have already been to. ]]
			--[[ Zero when the prop carries no order at all, which is how the
			     Backrooms' documents arrive: they are not a chain, so the server
			     deliberately does not publish a position for them. Without the
			     first half of this test every one of them would compare 0 against
			     a count of thrown FUSE BOXES, decide the player had already had
			     it, and draw four unread clues dimmed from the first second of
			     the round. ]]
			local order = tonumber(node:GetAttribute(PUZZLE.ClueOrder)) or 0
			local held = tonumber(Attributes.get(Workspace, GA.CluesFound, 0)) or 0
			local colour = if order > 0 and order <= held then COLOR.TextDim else COLOR.Accent
			return node, "READ", label, false, colour
		end
		--[[ Whatever else there is to work at in a round says so itself (Round/WorkHolds). With Waits it is only words,
		     like a shut workbench. ]]
		local work = node:GetAttribute(Attributes.Work.Verb)
		if typeof(work) == "string" and work ~= "" then
			local waits = node:GetAttribute(Attributes.Work.Waits) == true
			return node,
				if waits then WAIT else work,
				tostring(node:GetAttribute(Attributes.Work.Subject) or ""),
				not waits,
				COLOR.Accent,
				tostring(node:GetAttribute(Attributes.Work.Note) or "")
		end
		if CollectionService:HasTag(node, BODY_TAG) then
			-- A body is only a prompt while you are carrying the thing that
			-- answers it; without a defibrillator it is scenery.
			if Attributes.get(player, LA.HealthItemId, "") ~= Enums.HealthItem.Defibrillator then
				return nil, nil, nil, false, nil
			end
			--[[ The body goes by its owner's account name, and everything else on
			     the screen calls them by the name they show. ]]
			local owner = Players:FindFirstChild(node.Name)
			if not owner or not owner:IsA("Player") then
				return node, "REVIVE", string.upper(node.Name), true, COLOR.TextPrimary
			end
			if Attributes.get(owner, PA.Eliminated, false) == true then
				return nil, nil, nil, false, nil
			end
			return node, "REVIVE", string.upper(owner.DisplayName), true, survivorColor(owner)
		end
		local other = node:IsA("Model") and Players:GetPlayerFromCharacter(node) or nil
		if other and other ~= player then
			local verb, holdable = classifyPlayer(other)
			if verb then
				return node, verb, string.upper(other.DisplayName), holdable, survivorColor(other)
			end
			return nil, nil, nil, false, nil
		end
		node = node.Parent
	end
	return nil, nil, nil, false, nil
end

local function clearTarget()
	state.target = nil
	state.verb = ""
	state.subject = ""
	state.holdable = false
	state.loses = ""
	state.pinned = nil
end

--[[ The friend a shove from here would free, or nil: held by an infected, inside
     MeleeService's reach and cone, and with no wall in the way. Bodies never stop
     a shove. Nil in a turret and as a walrus, when there is none to give. ]]
local function pinnedFriend(origin: Vector3, look: Vector3): Player?
	if
		Rivals.isOn()
		or Attributes.get(player, PA.ManningTurret, false) == true
		or Attributes.get(player, PA.IsWalrus, false) == true
	then
		return nil
	end
	local best: Player? = nil
	local bestDistance = SHOVE_RANGE
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if other ~= player and root and Attributes.get(other, PA.State, "") == STATE.Pinned then
			local offset = (root :: BasePart).Position - origin
			local distance = offset.Magnitude
			if distance > 0 and distance <= bestDistance and offset.Unit:Dot(look) >= SHOVE_CONE then
				best = other
				bestDistance = distance
			end
		end
	end
	if not best then
		return nil
	end
	local bodies: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(bodies, other.Character)
		end
	end
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(bodies, horde)
	end
	local root = (best.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
	return if RaycastUtil.hasLineOfSight(origin, root.Position, bodies) then best else nil
end

--[[ Whether something that is only near, and not under the crosshair, may be offered: no wall between, or
     somebody who has been looking straight at it for long enough that they must know it is there. Asked
     once a scan for each thing, however many parts it has. ]]
local function openTo(thing: Instance): boolean
	local rule = GameConfig.Interaction
	if not rule.WallsClient then
		return true
	end
	local known = state.asked[thing]
	if known ~= nil then
		return known
	end
	local from, eyes = ReachClear.from(player.Character)
	local open = not from or not eyes or ReachClear.isOpen(from, eyes, thing)
	local camera, middle = Workspace.CurrentCamera, ReachClear.middle(thing)
	if not open and camera and middle then
		local now = os.clock()
		local way = middle - camera.CFrame.Position
		local along = way:Dot(camera.CFrame.LookVector)
		if along > 0 and (way - camera.CFrame.LookVector * along).Magnitude <= STARE_WITHIN then
			local stare = state.stares[thing]
			if not stare or now - stare.seen > SCAN_INTERVAL * 3 then
				stare = { since = now, seen = now }
				state.stares[thing] = stare
			end
			stare.seen = now
			open = now - stare.since >= rule.WallStare
		end
	end
	state.asked[thing] = open
	return open
end

-- And an opening that must not be boarded up (UI/BoardsController), which says why.
ONLY_WORDS["NO BOARDS"] = true

local function scan()
	table.clear(state.asked)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = Workspace.CurrentCamera
	if
		not (character and root and camera) or not UPRIGHT[Attributes.get(player, PA.State, STATE.Spectating)]
	then
		clearTarget()
		return
	end

	local horde = Workspace:FindFirstChild("Infected")
	if filtered ~= character or filteredHorde ~= horde then
		-- Rebuilt only when one of the two changes: this runs ten times a second
		-- and the tables are the only allocation in the scan.
		filtered, filteredHorde = character, horde
		rayParams.FilterDescendantsInstances = { character }
		--[[ The near sweep leaves the horde out. Nothing in that folder is ever a
		     prompt, and fourteen bodies round you filled NEAR_SWEEP_MAX on their own,
		     so the medkit at your feet could be missing from the answer. ]]
		nearParams.FilterDescendantsInstances = if horde then { character, horde } else { character }
	end
	local origin = camera.CFrame.Position
	local look = camera.CFrame.LookVector

	-- What something here is short of, said only if there turns out to be nothing to do here at all.
	local short: { verb: string, subject: string, color: Color3, where: string }? = nil

	-- What you are looking at wins. Range is the interact range; a pickup is
	-- re-checked against its own, shorter range below.
	local hit = Workspace:Raycast(origin, look * INTERACT_RANGE, rayParams)
	if hit then
		local target, verb, subject, holdable, color, loses = classifyInstance(hit.Instance)
		if target and verb then
			local limit = if verb == "TAKE" then PICKUP_RANGE else INTERACT_RANGE
			local reached = (hit.Position - root.Position).Magnitude <= limit
			if CollectionService:HasTag(target, BENCH_TAG) then
				local gap = BenchRoom.way(target, root.Position)
				reached = gap ~= nil
					and gap.Magnitude <= BENCH_RANGE
					and BenchRoom.isOpenTo(target, root.Position)
			end
			if reached and ONLY_WORDS[verb] then
				short = {
					verb = verb,
					subject = subject or "",
					color = color or COLOR.TextPrimary,
					where = loses or "",
				}
			elseif reached then
				state.target = target
				state.verb = verb
				state.subject = subject or ""
				state.holdable = holdable
				state.subjectColor = color or COLOR.TextPrimary
				state.loses = loses or ""
				state.pinned = nil
				return
			end
		end
	end

	--[[ Nothing to use under the crosshair. A friend with an infected on them
	     comes before anything that is only nearby, and takes the prompt from it:
	     USE does nothing for them, so nothing is offered for it. ]]
	clearTarget()
	local friend = pinnedFriend(origin, look)
	if friend then
		state.pinned = friend
		state.verb = "SHOVE"
		state.subject = string.upper(friend.DisplayName)
		state.subjectColor = survivorColor(friend)
		return
	end

	--[[ A teammate on the floor at your feet is the case that matters, so sweep
	     the roster for the ones inside the cone there is something to do for, and
	     take the closest: anybody who has to be got up before anybody who could
	     do with a medkit. ]]
	local best: Player? = nil
	local bestVerb, bestHoldable, bestUrgent = "", false, false
	local bestDistance = INTERACT_RANGE
	for _, other in Players:GetPlayers() do
		local otherRoot = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if other == player or not otherRoot then
			continue
		end
		local offset = (otherRoot :: BasePart).Position - root.Position
		local distance = offset.Magnitude
		if distance > INTERACT_RANGE or distance <= 0 or offset.Unit:Dot(look) < FLOOR_CONE then
			continue
		end
		local verb, holdable = classifyPlayer(other)
		--[[ Healing a friend you are not looking at is offered only with the kit
		     in your hand. A friend is a scratch short of full for most of a
		     round, so with a kit anywhere in the pack HEAL never left the
		     screen: it hid the crate and the pick-ups below, and on a phone it
		     held the button that would have been PING. Looking straight at them
		     still offers it, above. And that is the only way anything is given. ]]
		if
			verb == "GIVE"
			or (verb == "HEAL" and Attributes.get(player, LA.ActiveSlot, "") ~= Enums.Slot.Health)
		then
			verb = nil
		end
		if not verb then
			continue
		end
		local urgent = verb ~= "HEAL"
		if
			((urgent and not bestUrgent) or (urgent == bestUrgent and distance <= bestDistance))
			-- Whoever hangs from a ledge is behind it, and has to be got up all the same.
			and (verb == "PULL UP" or openTo(other.Character :: Model))
		then
			best = other
			bestVerb, bestHoldable, bestUrgent = verb, holdable, urgent
			bestDistance = distance
		end
	end

	if best then
		state.target = best.Character
		state.verb = bestVerb
		state.subject = string.upper(best.DisplayName)
		state.holdable = bestHoldable
		state.subjectColor = survivorColor(best)
		return
	end

	--[[
		The same courtesy, for things that are not people.

		A downed teammate at your feet has been findable without aiming at them
		since this was written; a medkit on the floor and an ammo crate you are
		standing against have not. That gap is a desktop-shaped assumption: a
		mouse puts the crosshair on a crate without thinking about it, and a thumb
		dragging to look does not. It is the whole of "I cannot use the ammo crate
		on my phone".

		Runs ONLY when the ray missed, at the 10Hz this scan already ticks at, so
		it costs one spatial query a tenth of a second in the case where the
		player is currently being told they can do nothing. Nothing to reclaim
		there.

		PICKUP_RANGE rather than INTERACT_RANGE: this is for something within
		arm's reach, and the wider range would have you resupplying from a crate
		across the room because it happened to be roughly ahead.
	]]
	local nearBest: Instance? = nil
	local nearVerb, nearSubject, nearHoldable, nearColor, nearLoses = nil, nil, false, nil, nil
	local nearDistance = PICKUP_RANGE
	--[[ The workbench, by the nearest point of it (BenchRoom), and it gives way to anything else there is: a
	     medkit at its foot has to be got at. Never through the wall it stands at. ]]
	local bench: Instance? = nil

	for _, part in Workspace:GetPartBoundsInRadius(root.Position, PICKUP_RANGE, nearParams) do
		local offset = part.Position - root.Position
		if part.Parent and CollectionService:HasTag(part.Parent, BENCH_TAG) then
			local gap = BenchRoom.way(part.Parent, root.Position)
			if gap and gap.Magnitude <= BENCH_RANGE then
				local way = if gap.Magnitude > 0.05 then gap else offset
				if way.Unit:Dot(look) >= FLOOR_CONE then
					bench = part.Parent
				end
			end
			continue
		end
		local distance = offset.Magnitude
		if distance <= 0 or distance > nearDistance then
			continue
		end
		--[[ Same cone as the teammate sweep. Without it you would resupply from a
		     crate behind you, and a prompt that appears for something you cannot
		     see reads as the game choosing for you. ]]
		if offset.Unit:Dot(look) < FLOOR_CONE then
			continue
		end
		--[[ Through classifyInstance, so a target is exactly as legal here as
		     under the crosshair — the spent-crate rule, the defibrillator rule and
		     the pickup labels are decided in one place and this cannot drift from
		     it. Players are skipped: the sweep above already had its say, with a
		     longer range and its own rules. ]]
		local target, verb, subject, holdable, color, loses = classifyInstance(part)
		local isCharacter = target ~= nil
			and target:IsA("Model")
			and Players:GetPlayerFromCharacter(target) ~= nil
		if target and verb and not isCharacter and not openTo(target) then
			continue
		end
		if target and verb and ONLY_WORDS[verb] then
			-- What a used crate has to say gives way to what something else is short of.
			if not short or (short.verb == EMPTY and verb ~= EMPTY) then
				short = {
					verb = verb,
					subject = subject or "",
					color = color or COLOR.TextPrimary,
					where = loses or "",
				}
			end
		elseif target and verb and not isCharacter then
			nearBest = target
			nearVerb = verb
			nearSubject = subject
			nearHoldable = holdable
			nearColor = color
			nearLoses = loses
			nearDistance = distance
		end
	end

	if bench and not nearBest and BenchRoom.isOpenTo(bench, root.Position) then
		local target, verb, subject, _, color = classifyInstance(bench)
		if target and verb and ONLY_WORDS[verb] then
			if not short or short.verb == EMPTY then
				short =
					{ verb = verb, subject = subject or "", color = color or COLOR.TextPrimary, where = "" }
			end
		elseif target and verb then
			nearBest, nearVerb, nearSubject, nearColor = target, verb, subject, color
		end
	end

	--[[ Work that has no thing to point at, at the place one stands (Round/WorkHolds): boards for the opening ahead.
	     Only where there is nothing else to do at all. ]]
	local boards = if nearBest then nil else Registry.find("BoardsController")
	local offer = if boards then boards:offer(root) else nil

	if nearBest and nearVerb then
		state.target = nearBest
		state.verb = nearVerb
		state.subject = nearSubject or ""
		state.holdable = nearHoldable
		state.subjectColor = nearColor or COLOR.TextPrimary
		state.loses = nearLoses or ""
	elseif offer then
		-- One that says why there can be none is only words, and nothing to press.
		state.target = if ONLY_WORDS[offer.verb] then nil else character
		state.verb = offer.verb
		state.subject = offer.subject
		state.holdable = state.target ~= nil
		state.subjectColor = COLOR.Accent
		state.loses = offer.note or ""
	elseif short then
		state.verb = short.verb
		state.subject = short.subject
		state.subjectColor = short.color
		state.loses = short.where
	end
end

-- ── input ───────────────────────────────────────────────────────────────────

--[[
	Whether this press was the puzzle's, in which case it never reaches the wire.

	The puzzle verbs open a screen, or ask the server for one, and nothing else.
	Sending BeginInteract for them would ask SurvivorService to classify an
	instance its own if-chain has never heard of, get refused, and clear the
	prompt the player is currently looking at — so the press is answered here and
	the remote is not fired.

	Returns true when it handled the press, so beginInteract can stop.
]]
local function handlePuzzlePress(): boolean
	local target = state.target
	-- A can of fuel is poured in for as long as USE is held, like a revive: the server's hold, not a press.
	if not target or state.verb == "POUR" then
		return false
	end
	--[[ A light tower's puzzle first, by its tags rather than its verb: its
	     READ is not CollectClue's, and its TAKE is not the stockpile's.
	     Tested here, because callController hands back no answer to ask it
	     with. ]]
	for _, tag in TOWER_TAGS do
		if CollectionService:HasTag(target, tag) then
			callController("TowerPuzzleController", "press", target)
			return true
		end
	end
	if state.verb == "KEYPAD" then
		callController("VaultController", "openKeypad", target)
		return true
	end
	--[[ TAKE is the pickup verb for a dropped weapon too, so the tag decides
	     rather than the word: only a stockpile answers here, and everything else
	     wearing TAKE falls through to the ordinary FL_Slot path on the server. ]]
	if state.verb == "TAKE" and CollectionService:HasTag(target, PuzzleConfig.StockpileTag) then
		Remotes.Event.ClaimStockpile:FireServer(target)
		return true
	end
	if state.verb == "POWER" then
		--[[ Asked, not opened. Same reason READ below is: the ORDER is the
		     server's and the panel it answers with is the only one that means
		     anything — including the refusal that names the generator they should
		     have found first. ]]
		Remotes.Event.OpenGenerator:FireServer(target)
		return true
	end
	if state.verb == "THROW" then
		--[[ Asked, not decided. Whether this is the next box in the sequence is
		     a fact only the server has — see PuzzleService — and a client that
		     worked it out locally would be a client that knows the answer. All
		     that comes back is whether anything happened. ]]
		Remotes.Event.PullFuse:FireServer(target)
		return true
	end
	if state.verb == "LIGHT" then
		-- Asked, not decided: whether it is lit, and whether it was the last, the server says.
		Remotes.Event.LightBeacon:FireServer(target)
		return true
	end
	if state.verb == "ENTER" then
		--[[ The server decides both whether the door is armed and where it lands.
		     No position goes up from here, so the worst this can do is use a door
		     the player is standing next to, which is what the door is for. ]]
		Remotes.Event.UseDoorway:FireServer(target)
		return true
	end
	if state.verb == "READ" then
		--[[ Asked rather than opened. Picking a clue up is ORDERED and the server
		     owns the order, so the document is shown by whatever comes back —
		     including the refusal that names the clue they should have found
		     first. Opening it here would show a page of redactions and no reason
		     for them. ]]
		Remotes.Event.CollectClue:FireServer(target)
		return true
	end
	return false
end

local function beginInteract()
	if not state.enabled or state.cinematic or not state.target then
		return
	end
	--[[ Stamped before the puzzle branch. Puzzle presses never get a hold
	     reply, so an unstamped one was re-fired on every scan while the key
	     was held. ]]
	state.lastRequest = os.clock()
	--[[ A boss's book with nothing in hand that could take it. The small line says so already, and nothing
	     goes up: the server would say no without a word. By the slot that was asked for last, because the
	     request for a gun is there before this one. ]]
	if
		GameConfig.Interaction.SayWhy
		and state.loses ~= ""
		and CollectionService:HasTag(state.target, ENCHANT_BOOK_TAG)
		and not ENCHANTABLE[(input and input:getAskedSlot()) or Attributes.get(player, LA.ActiveSlot, "")]
	then
		Refusal.sound()
		Refusal.jolt(loseLabel)
		return
	end
	state.brokenUntil = 0
	if handlePuzzlePress() then
		return
	end
	state.requestVerb = state.verb
	state.requestHold = state.holdable
	state.requestSubject = state.subject
	state.requestColor = state.subjectColor
	Remotes.Event.BeginInteract:FireServer(state.target)
end

--[[ SHOVE with something holding you and nobody left standing: the server says when it would do
     any good (Attributes.Player.TearFree) and counts the taps. WeaponController's own shove is
     nothing while you are held, and its cooldown would never let six of them through. ]]
local function tearFree()
	local camera = Workspace.CurrentCamera
	if state.cinematic or not camera or Attributes.get(player, PA.TearFree, 0) <= 0 then
		return
	end
	Remotes.Event.Shove:FireServer({
		origin = camera.CFrame.Position,
		direction = camera.CFrame.LookVector,
	})
end

local function cancelInteract()
	--[[ A request still in flight counts as a hold. Released before the
	     server's reply arrived (a quick tap, a slow connection), nothing was
	     cancelled and the server ran the HOLD to completion on its own, using
	     up a medkit or a defibrillator nobody was still holding for. ]]
	local inFlight = state.requestVerb ~= ""
	state.requestVerb = ""
	if state.holding or inFlight then
		Remotes.Event.CancelInteract:FireServer()
	end
end

--[[ Whether what is running is this player's medkit on themselves. One press
     started it and it goes on by itself: there is no key to hold, letting go does
     not stop it, and USE is free for something else. So the prompt says what is
     going on, and is not a button. ]]
local function healingSelf(): boolean
	return state.holding and string.upper(state.serverVerb) == "HEALING"
end

--[[ Whether USE is being held for something: the server is running it, or has been
     asked to and has not answered yet. ]]
local function holdingUse(): boolean
	if state.holding then
		return not healingSelf()
	end
	return state.requestVerb ~= "" and state.requestHold
end

--[[
	The glyph in the box is whatever Interact is actually bound to, read back from
	InputController rather than assumed, so a rebind relabels the prompt. The
	shove's is read with it, for the one prompt that is about that.

	── AND IT WAS WRONG ON BOTH DEVICES THAT ARE NOT A KEYBOARD ────────────────
	This walked the bound keys itself and took the first one in the ASCII letter
	range. Interact is bound to E and to a face button; E sorts first. So a phone
	player standing over a downed teammate was told, in a box, to press a key
	their device does not have — and so was every player on a controller, which is
	worse, because a controller HAS a button for it and this told them the wrong
	one.

	Glyph answers it now, for every scheme, once. Touch gets no box at all: the
	prompt itself is the button there — see makeTappable.
]]
local function readKeyGlyph()
	local controller = Registry.find("InputController")
	if not controller then
		return
	end
	local scheme = if typeof(controller.getScheme) == "function"
		then select(2, pcall(controller.getScheme, controller))
		else nil
	state.touch = scheme == "Touch"
	state.interactKey = Glyph.forAction("Interact", scheme, controller)
	state.shoveKey = Glyph.forAction("Shove", scheme, controller)
	layoutPrompt()
end

-- ── presentation ────────────────────────────────────────────────────────────

--[[ Whether the words of a hold that is running stay up under the message wheel,
     which then stands clear of them (UI/CalloutWheel). On a phone there is no room
     for both, and the wheel has the place until it is put away. ]]
local function staysUnderWheel(): boolean
	return state.holding and not TouchLayout.now().short
end

--[[ The prompt's words, with their colours and without: the second is what the
     touch prompt measures itself by. Then the key for its box, "" for no box, and
     the line underneath. No words at all is nothing to show. ]]
local function composeText(): (string, string, string, string)
	--[[ "PRESS" beside a key's box on a keyboard and a pad, and "TAP TO" on a
	     phone, where there is no key and "press" is not what anybody does. HOLD is
	     the same word on all three, because it is the same gesture. ]]
	local press, hold = "PRESS  ", "HOLD  "
	if state.touch then
		press, hold = "TAP TO ", "HOLD TO "
	end

	--[[ Nothing under the message wheel, whose plates come down over the prompt.
	     What is happening stays where there is room for both: the wheel can be
	     opened with a revive in the other hand, and moves up for its words. ]]
	if CalloutWheel.isUp() and not staysUnderWheel() then
		return "", "", state.shownKey, ""
	end

	if not state.holding and os.clock() < state.brokenUntil then
		return coloured(COLOR.Danger, state.broken), state.broken, "", ""
	end

	local prefix, verb, subject, after = "", "", "", ""
	local color, key, loses = state.subjectColor, state.interactKey, ""
	if state.holding then
		verb = string.upper(state.serverVerb)
		subject, color = state.heldSubject, state.heldColor
		if healingSelf() then
			subject, key = "YOURSELF", ""
		end
		verb = DOING[verb] or verb
		--[[ How long the hold still needs: REVIVING NICK · 3. Off the length the
		     server answered with, and never 0, because the last second stays up
		     until the server says it is done. ]]
		if state.duration > 0 then
			after = string.format(" · %d", math.max(math.ceil(state.duration - state.elapsed), 1))
		end
	else
		prefix = if state.holdable then hold else press
		verb, subject, loses = state.verb, state.subject, state.loses
		if ONLY_WORDS[verb] then
			prefix, key = "", ""
		elseif state.pinned then
			after, key = " FREE", state.shoveKey
		elseif verb == "ENTER" and string.sub(subject, 1, 7) == "RETURN " then
			-- A door that says what going through it does is already the end of the sentence.
			verb, subject = subject, ""
		elseif verb == "GIVE" then
			local other = state.target and Players:GetPlayerFromCharacter(state.target :: Model)
			local itemId = other and giftFor(other)
			if not itemId then
				return "", "", state.shownKey, ""
			end
			verb = string.format("GIVE %s TO", CalloutConfig.itemName(itemId))
		else
			verb = VERB[verb] or verb
		end
	end
	if verb == "" then
		return "", "", state.shownKey, ""
	end

	local text = coloured(COLOR.TextSecondary, prefix) .. coloured(COLOR.Accent, verb)
	local plain = prefix .. verb
	if subject ~= "" then
		text ..= " " .. coloured(color, subject)
		plain ..= " " .. subject
	end
	text ..= coloured(if state.holding then COLOR.TextSecondary else COLOR.Accent, after)
	-- The seconds are measured as a 0, the widest figure, so a touch prompt keeps its width as they go.
	plain ..= if state.holding and after ~= "" then " · 0" else after
	return text, plain, key, loses
end

--[[ Whether an ability's placement has the prompt's place. On touch and on a
     phone: anywhere else the placement's words are over the crosshair
     (AbilityController's isBarred). ]]
local function placing(): boolean
	if not state.touch and not TouchLayout.now().short then
		return false
	end
	local abilities = Registry.find("AbilityController")
	if not abilities or typeof(abilities.isAiming) ~= "function" then
		return false
	end
	local ok, aiming = pcall(abilities.isAiming, abilities)
	return ok and aiming == true
end

--[[ Whether SAVED and what it was worth have this place for the moment. Whoever you have just got
     up is hurt and right in front of you, so with a medkit on you HEAL was over the stamp
     before anybody had read it. Only what can wait gives way: somebody else on the floor cannot. ]]
local function stamped(): boolean
	return LifelineStamp.isActive() and not state.holding and (state.verb == "HEAL" or state.verb == "GIVE")
end

local function update(dt: number)
	--[[ Before anything else: a touch holding USE that has already ended without
	     delivering an InputEnded. See build's note on the tap button. ]]
	if dropStaleTouch then
		dropStaleTouch()
	end

	state.scanClock -= dt
	if state.scanClock <= 0 then
		state.scanClock = SCAN_INTERVAL
		if state.enabled and not state.cinematic then
			scan()
			--[[ Walking into range with the key ALREADY held has to work, or
			     every revive costs a re-press at the worst possible moment. The
			     retry is deliberately slow: the server restarts an interaction
			     it receives twice, so this must never outrun its own
			     confirmation on a bad connection. ]]
			if
				not state.holding
				and state.target
				and input
				and os.clock() - state.lastRequest > RETRY_INTERVAL
				and state.holdable
				-- A key still down from the revive is not somebody asking to spend a medkit.
				and not stamped()
				and input:isDown(input.Action.Interact)
			then
				beginInteract()
			end
		else
			clearTarget()
		end
	end

	if state.holding and state.duration > 0 then
		-- On somebody: the server's stamp, once it is here. On anything else nothing can make it wait.
		local left = if state.helped then HelpClock.left(state.helped) else nil
		state.elapsed = if left
			then math.clamp(state.duration - left, 0, state.duration)
			else math.min(state.elapsed + dt, state.duration)
		progressFill.Size = RoundBar.size(state.elapsed / state.duration, state.barAspect)
		local heldUp = left ~= nil and HelpClock.isHeldUp(state.helped :: Player)
		if state.heldUp ~= heldUp then
			state.heldUp = heldUp
			progressFill.BackgroundColor3 = if heldUp then COLOR.Danger else COLOR.Accent
		end
	end

	--[[ The placement's bar has this place, unless a hold does: a thumb may be on
	     the prompt, and its seconds are the ones being waited for. Then it is the
	     bar that gives way (AbilityController). ]]
	local barred = (placing() and not holdingUse()) or stamped()
	-- Not to somebody on the floor. What put them there is said in larger letters.
	local broken = not state.holding
		and os.clock() < state.brokenUntil
		and state.enabled
		and not state.cinematic
		and UPRIGHT[Attributes.get(player, PA.State, "")] == true
	if not broken then
		state.brokenUntil = 0
	end
	local wantVisible = (
		state.holding
		or broken
		or (state.verb ~= "" and state.enabled and not state.cinematic)
	) and not barred
	local text, plain, key, loses = "", "", state.shownKey, ""
	if wantVisible then
		text, plain, key, loses = composeText()
	end
	if text ~= state.shownText or key ~= state.shownKey or loses ~= state.shownLoses then
		state.shownText, state.shownKey, state.shownLoses = text, key, loses
		textLabel.Text = text
		loseLabel.Text = loses
		keyLabel.Text = key
		-- Not for the empty one: the box fades out at the size it was up at.
		if plain ~= "" then
			state.plain = plain
			layoutPrompt()
		end
	end

	-- The fade is the only easing on the prompt, and it is fast: a prompt that
	-- takes a third of a second to arrive is one the player already gave up on.
	local targetAlpha = if wantVisible and text ~= "" then 1 else 0
	local speed = if targetAlpha > state.alpha then MOTION.FastIn else MOTION.FastOut
	state.alpha += (targetAlpha - state.alpha) * math.min(dt / speed, 1)
	if math.abs(targetAlpha - state.alpha) < 0.01 then
		state.alpha = targetAlpha
	end
	-- At once for the bar: fading, this would be words on its words, and a tap target over its X.
	if barred then
		state.alpha = 0
	end

	local visible = state.alpha > 0.01
	if panel.Visible ~= visible then
		panel.Visible = visible
	end
	--[[ The tap target follows the PANEL rather than the fade, and it is armed
	     only while the prompt is genuinely up. See the tapButton comment in
	     build: this is a strip of screen a touch player cannot turn from, so it
	     must not outlive the thing it is for by even a fade. ]]
	local plated = visible and state.touch
	local tappable = plated
		and not healingSelf()
		and (state.holding or not ONLY_WORDS[state.verb])
		-- What broke off stands in the place of a prompt, and is one only if there is something to press.
		and (not broken or state.verb ~= "")
	if tapButton.Visible ~= tappable then
		tapButton.Visible = tappable
	end
	if tapPlate.Visible ~= plated then
		tapPlate.Visible = plated
	end
	if visible then
		local fade = 1 - state.alpha
		textLabel.TextTransparency = fade
		loseLabel.TextTransparency = fade
		keyLabel.TextTransparency = fade
		keyBox.BackgroundTransparency = 0.15 + fade * 0.85
		keyLine.Transparency = fade
		if plated then
			tapPlate.BackgroundTransparency = 0.25 + fade * 0.75
			tapLine.Transparency = fade
		end
		progressBar.Visible = (state.holding and state.duration > 0) or broken
		progressBar.BackgroundTransparency = 0.25 + fade * 0.75
		progressFill.BackgroundTransparency = fade
	end
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ The instance BeginInteract would be sent for right now, or nil. ]]
function PromptController:getTarget(): Instance?
	return state.target
end

--[[
	What the player can do right now, or is already doing.

	`serverVerb` while a hold is running, so the answer survives looking away —
	the server holds the target it was handed and does not care where the camera
	points afterwards.

	The third case is the one that matters on a phone. Between firing
	BeginInteract and the server answering there is a round trip in which
	`holding` is still false, so this fell back to the raycast verb. On a touch
	screen the thumb that presses USE is the same thumb that aims: pressing it
	moves the camera off the target, the verb goes empty, TouchController hides
	the contextual button — and hiding it RELEASES the action, cancelling the
	revive a tenth of a second after it started. On a desktop the mouse and the
	key are different hands and the window never opened.

	So an in-flight request keeps answering with the verb it was made with, until
	the server replies or the grace expires.
]]
local REQUEST_GRACE = 0.6

function PromptController:getVerb(): string
	if state.holding and not healingSelf() then
		return state.serverVerb
	end
	if state.requestVerb ~= "" and os.clock() - state.lastRequest < REQUEST_GRACE then
		return state.requestVerb
	end
	-- Neither SHOVE nor what is only words is something to use: the pad would put a USE up that does nothing for them.
	return if state.pinned or ONLY_WORDS[state.verb] then "" else state.verb
end

--[[ Whether a revive, a crate or anything else that takes holding is under way, or
     asked for. An ability's placement asks: the two share one place on a phone or
     a tablet, and a hold has the better claim to it. ]]
function PromptController:isHolding(): boolean
	return holdingUse()
end

function PromptController:setEnabled(value: boolean)
	state.enabled = value
end

function PromptController:setCinematic(value: boolean)
	state.cinematic = value
end

-- Whether there are words here that the message wheel must stand clear of: a hold's, or an ability's while a spot is picked.
function PromptController:staysUnderWheel(): boolean
	return staysUnderWheel() or (placing() and not TouchLayout.now().short)
end

--[[ Where the line and its bar are while they are up, in reference px: left, top, right and
     bottom, or nothing. What friends say keeps off it (CalloutController). ]]
function PromptController:getBox(): (number?, number?, number?, number?)
	if not panel.Visible then
		return nil, nil, nil, nil
	end
	local screen = TouchLayout.now()
	local at, size = panel.Position, panel.Size
	local left = at.X.Scale * screen.width + at.X.Offset - size.X.Offset / 2
	local top = at.Y.Scale * screen.height + at.Y.Offset - size.Y.Offset * panel.AnchorPoint.Y
	return left, top, left + size.X.Offset, top + size.Y.Offset
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function PromptController:init()
	build()
	readKeyGlyph()
end

function PromptController:start()
	readKeyGlyph()

	input = Registry.find("InputController")
	if input and typeof(input.onBegan) == "function" then
		trove:add(input:onBegan(input.Action.Interact):connect(beginInteract))
		trove:add(input:onEnded(input.Action.Interact):connect(cancelInteract))
		trove:add(input:onBegan(input.Action.Shove):connect(tearFree))
		--[[ Re-read when the player changes what they are holding. The glyph was
		     resolved exactly once at start, so a rebind relabelled nothing and a
		     phone player who had touched the screen after this ran was still being
		     shown a key. Every other glyph in the interface already follows the
		     scheme; this one did not. And the box follows the screen with it. ]]
		trove:add(TouchLayout.onChanged(readKeyGlyph))
		--[[ And when the key itself moves: on the settings screen, or a second into the
		     visit, when the server says what was chosen last time. ]]
		local settings = Registry.find("SettingsController")
		if settings and settings.changed then
			trove:add(settings.changed:connect(function(key: string)
				if string.sub(key, 1, 4) == "bind" then
					readKeyGlyph()
				end
			end))
		end
	else
		warn("[PromptController] no InputController; interact prompts will display but cannot be started")
	end

	--[[ The reply ends the grace above, whichever way it went: a hold that
	     started sets `holding`, and one the server refused must stop pretending. ]]
	trove:connect(Remotes.Event.InteractPromptChanged.OnClientEvent, function(payload: any)
		state.requestVerb = ""
		if typeof(payload) ~= "table" then
			return
		end
		if not payload.visible then
			--[[ My own medkit ending, with USE held on somebody by now: that hold goes on.
			     Taken for its end, the key still down began it again from nothing. ]]
			if payload.verb == "Healing" and state.holding and not healingSelf() then
				return
			end
			local why = if state.holding then BROKEN[tostring(payload.why)] else nil
			state.holding = false
			state.duration = 0
			state.elapsed = 0
			if why then
				-- The bar stays where it had got to, in red, for as long as the words do.
				state.broken, state.brokenUntil = why, os.clock() + BROKEN_FOR
				progressFill.BackgroundColor3 = COLOR.Danger
				Refusal.sound()
				return
			end
			progressFill.Size = UDim2.new()
			return
		end

		state.holding = true
		state.brokenUntil = 0
		-- As it starts, whatever color the last one ended in. A claw turns it red again within a frame.
		state.heldUp = false
		progressFill.BackgroundColor3 = COLOR.Accent
		state.serverVerb = tostring(payload.verb or "")
		state.duration = if typeof(payload.duration) == "number" then payload.duration else 0
		-- From where a hold let go of a moment ago had got to, if there was one.
		state.elapsed = if typeof(payload.elapsed) == "number" then payload.elapsed else 0
		local helped = payload.player
		state.helped = if typeof(helped) == "Instance" and helped:IsA("Player") then helped else nil
		progressFill.Size = UDim2.new()

		--[[ The server names a player by their account and everything else by its
		     model. A player gets the name and the colour the panel gives them;
		     the rest keeps what the prompt called it before the hold, so that
		     RESUPPLY AMMO does not turn into the name of a crate. ]]
		local named = string.upper(tostring(payload.subject or ""))
		state.heldSubject = named
		state.heldColor = COLOR.TextPrimary
		if named == "" then
			return
		end
		for _, other in Players:GetPlayers() do
			if string.upper(other.Name) == named or string.upper(other.DisplayName) == named then
				state.heldSubject = string.upper(other.DisplayName)
				state.heldColor = survivorColor(other)
				return
			end
		end
		if state.requestSubject ~= "" then
			state.heldSubject = state.requestSubject
			state.heldColor = state.requestColor
		end
	end)

	trove:connect(RunService.RenderStepped, update)
end

function PromptController:destroy()
	trove:destroy()
end

Registry.register("PromptController", PromptController)

return PromptController
