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
	     together without a single progress packet crossing the wire.

	The local scan mirrors SurvivorService:_classify: revive, pull up, defib,
	heal, take, rescue. It is a PREDICTION of what the server will allow — if the
	two ever disagree the server simply refuses and the prompt clears, which is
	the correct failure and costs nothing.

	Nothing is on screen when there is nothing to interact with. The prompt is
	the only thing in the middle of the screen, so it is allowed to be the only
	thing the player sees there.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local EnchantConfig = require(Shared.Config.EnchantConfig)
local Enums = require(Shared.Enums)
local MapConfig = require(Shared.Config.MapConfig)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local GameConfig = require(Shared.Config.GameConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Glyph = require(script.Parent.Glyph)
local ScaleLayer = require(script.Parent.ScaleLayer)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local MOTION = UITheme.Motion
local TEXT = UITheme.TextSize

local LA = Attributes.Loadout
local PA = Attributes.Player
local PICKUP = Attributes.Pickup
local ENCHANT_BOOK = Attributes.EnchantBook
local ENCHANT_BOOK_TAG = Attributes.EnchantBookTag
local WALLY_TAG = Attributes.WallyTag
local STATE = Enums.SurvivorState

local INTERACT_RANGE = GameConfig.Interaction.Range
local PICKUP_RANGE = GameConfig.Interaction.PickupRange
local MAX_HEALTH = GameConfig.Survivor.MaxHealth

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
local KEY_BOX = 26
local PROGRESS_HEIGHT = 3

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
local keyLabel: TextLabel
--[[ The prompt itself, as a button, on a touchscreen only. See makeTappable. ]]
local tapButton: TextButton
local tapPlate: Frame
local textLabel: TextLabel
local progressBar: Frame
local progressFill: Frame

local rayParams: RaycastParams
--[[ For the near sweep below. Built once and refiltered with the ray's, since
     both exclude exactly the same thing — the player's own character. ]]
local nearParams: OverlapParams
local filtered: Model? = nil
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

	-- What the server confirmed we are actually doing.
	serverVerb = "",
	serverSubject = "",
	duration = 0,
	elapsed = 0,
	holding = false,

	scanClock = 0,
	lastRequest = 0,
	--[[ The verb the in-flight request was made with. See getVerb. ]]
	requestVerb = "",
	alpha = 0,
	shownText = "",
	interactKey = "E",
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
	-- Below the crosshair rather than under it: the prompt must never sit on
	-- top of the thing you are about to shoot.
	panel.Position = UDim2.fromScale(0.5, 0.63)
	panel.Size = UDim2.fromOffset(PROMPT_WIDTH, PROMPT_HEIGHT)
	panel.BackgroundTransparency = 1
	panel.Visible = false
	panel.Parent = root

	keyBox = Instance.new("Frame")
	keyBox.Name = "Key"
	keyBox.AnchorPoint = Vector2.new(0, 0.5)
	keyBox.Position = UDim2.new(0.5, -PROMPT_WIDTH * 0.5, 0.5, 0)
	keyBox.Size = UDim2.fromOffset(KEY_BOX, KEY_BOX)
	keyBox.BackgroundColor3 = COLOR.PanelRaised
	keyBox.BackgroundTransparency = 0.15
	keyBox.BorderSizePixel = 0
	keyBox.Parent = panel

	local keyCorner = Instance.new("UICorner")
	keyCorner.CornerRadius = UDim.new(0, LAYOUT.CornerRadius)
	keyCorner.Parent = keyBox

	local keyStroke = Instance.new("UIStroke")
	keyStroke.Color = COLOR.Accent
	keyStroke.Thickness = LAYOUT.BorderThickness
	keyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	keyStroke.Parent = keyBox

	keyLabel = Instance.new("TextLabel")
	keyLabel.Name = "Glyph"
	keyLabel.BackgroundTransparency = 1
	keyLabel.Size = UDim2.fromScale(1, 1)
	keyLabel.Font = FONT.Heading
	keyLabel.TextSize = TEXT.Body
	keyLabel.TextColor3 = COLOR.AccentBright
	keyLabel.Text = state.interactKey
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
		A GuiButton swallows the touch that starts on it, so this is a band of
		screen the player cannot turn the camera from — which is why it is exactly
		the panel's own size, and why it is Visible only on touch AND only while
		there is something to interact with. That is a few seconds a minute, in a
		strip a fifth of the screen wide, at a moment when the player is looking
		at the thing rather than turning away from it.
	]]
	tapPlate = Instance.new("Frame")
	tapPlate.Name = "Plate"
	tapPlate.AnchorPoint = Vector2.new(0.5, 0.5)
	tapPlate.Position = UDim2.fromScale(0.5, 0.5)
	tapPlate.Size = UDim2.fromOffset(PROMPT_WIDTH, PROMPT_HEIGHT)
	tapPlate.BackgroundColor3 = COLOR.PanelRaised
	tapPlate.BackgroundTransparency = 0.25
	tapPlate.BorderSizePixel = 0
	tapPlate.Visible = false
	--[[ Behind the text, which is built after it and therefore draws on top
	     under Sibling ZIndex ordering. ]]
	tapPlate.Parent = panel

	local plateCorner = Instance.new("UICorner")
	plateCorner.CornerRadius = UDim.new(0, LAYOUT.CornerRadius)
	plateCorner.Parent = tapPlate

	local plateStroke = Instance.new("UIStroke")
	plateStroke.Color = COLOR.Accent
	plateStroke.Thickness = LAYOUT.BorderThickness
	plateStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	plateStroke.Parent = tapPlate

	textLabel = Instance.new("TextLabel")
	textLabel.Name = "Text"
	textLabel.AnchorPoint = Vector2.new(0, 0.5)
	textLabel.Position = UDim2.new(0.5, -PROMPT_WIDTH * 0.5 + KEY_BOX + LAYOUT.ElementGap * 2, 0.5, 0)
	textLabel.Size = UDim2.fromOffset(PROMPT_WIDTH - KEY_BOX - LAYOUT.ElementGap * 2, KEY_BOX)
	textLabel.BackgroundTransparency = 1
	textLabel.Font = FONT.Heading
	textLabel.TextSize = TEXT.Large
	textLabel.TextColor3 = COLOR.TextPrimary
	textLabel.TextXAlignment = Enum.TextXAlignment.Left
	textLabel.RichText = true
	textLabel.Text = ""
	textLabel.Parent = panel

	progressBar = Instance.new("Frame")
	progressBar.Name = "Progress"
	progressBar.AnchorPoint = Vector2.new(0.5, 1)
	progressBar.Position = UDim2.new(0.5, 0, 1, 0)
	progressBar.Size = UDim2.fromOffset(PROMPT_WIDTH, PROGRESS_HEIGHT)
	progressBar.BackgroundColor3 = COLOR.Background
	progressBar.BackgroundTransparency = 0.25
	progressBar.BorderSizePixel = 0
	progressBar.Visible = false
	progressBar.Parent = panel

	progressFill = Instance.new("Frame")
	progressFill.Name = "Fill"
	progressFill.Size = UDim2.new(0, 0, 1, 0)
	progressFill.BackgroundColor3 = COLOR.Accent
	progressFill.BorderSizePixel = 0
	progressFill.Parent = progressBar

	--[[ Last, so it is the topmost sibling and the tap reaches it rather than
	     the labels. Transparent and text-free: the panel underneath is what the
	     player sees, and this is only the hit area over it. ]]
	tapButton = Instance.new("TextButton")
	tapButton.Name = "Tap"
	tapButton.AnchorPoint = Vector2.new(0.5, 0.5)
	tapButton.Position = UDim2.fromScale(0.5, 0.5)
	tapButton.Size = UDim2.fromOffset(PROMPT_WIDTH, PROMPT_HEIGHT)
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

		This button is 460 x 46 in the MIDDLE of the screen — which is exactly
		where the thumb that steers the camera lives. So on a phone, holding it
		for the several seconds a revive takes meant holding a thumb inside a
		46-pixel band while not moving it, and every drift out of that band sent
		CancelInteract. A player could stand over a downed teammate with the
		prompt on screen, hold USE, and simply never revive them.

		So the touch is remembered and released from UserInputService.InputEnded,
		which fires for that exact InputObject when the finger actually lifts,
		wherever it has wandered to by then. Identical to the pad's fix, for the
		identical reason — see newButton's note there.
	]]
	local heldInput: InputObject? = nil

	local function releaseTap()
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
		--[[ One finger at a time. A second touch landing on the prompt would
		     overwrite the InputObject being watched for, and the first finger's
		     lift would then never release the hold. ]]
		if heldInput then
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

local function hex(color: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

local function itemLabel(itemId: string): string
	local spaced = string.gsub(itemId, "(%l)(%u)", "%1 %2")
	return string.upper(spaced)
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

--[[ What holding the key on this player would mean, mirroring the server's
     classification. Returns nil when the answer is "nothing". ]]
local function classifyPlayer(other: Player): (string?, boolean)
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
			and Attributes.get(other, PA.Health, MAX_HEALTH) < MAX_HEALTH
		then
			return "HEAL", true
		end
	end
	return nil, false
end

local function classifyInstance(instance: Instance): (Instance?, string?, string?, boolean, Color3?)
	local node: Instance? = instance
	while node and node ~= Workspace do
		if node:GetAttribute(PICKUP.Slot) ~= nil then
			local itemId = tostring(node:GetAttribute(PICKUP.ItemId) or node.Name)
			return node, "TAKE", itemLabel(itemId), false, COLOR.TextPrimary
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

			Named rather than called "BOOK", in the enchantment's own colour —
			the same colour the thing on the floor is glowing and the same one the
			HUD tile takes once it is on. Three places, one value, so they read as
			one object.
		]]
		--[[ Wally. The prompt says what he displaces: he rides the throwable
		     slot, and a pipe bomb that quietly hit the floor would be a surprise
		     somebody finds out about in a horde. ]]
		if CollectionService:HasTag(node, WALLY_TAG) then
			local held = Attributes.get(player, LA.ThrowableId, "")
			local subject = if typeof(held) == "string" and held ~= ""
				then string.format("WALLY (drops %s)", itemLabel(held))
				else "WALLY"
			return node, "TAKE", subject, false, COLOR.AccentBright
		end
		if CollectionService:HasTag(node, ENCHANT_BOOK_TAG) then
			local enchant = EnchantConfig.get(node:GetAttribute(ENCHANT_BOOK.Id))
			if not enchant then
				return nil, nil, nil, false, nil
			end
			return node, "TAKE", enchant.displayName, false, enchant.color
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
				return nil, nil, nil, false, nil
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
			return node, "TAKE", CampaignConfig.Copy.PromptFuse, false, COLOR.AccentBright
		end
		if CollectionService:HasTag(node, Attributes.TowerNoteTag) then
			return node, "READ", tostring(node:GetAttribute(PUZZLE.CluePrompt) or "NOTE"), false, COLOR.Accent
		end
		if CollectionService:HasTag(node, Attributes.TowerPanelTag) then
			--[[ The junction box. FIT only for whoever carries this tower's fuse:
			     anybody else would be offered a press the server refuses. ]]
			local index = math.floor(tonumber(node:GetAttribute(TA.Index)) or 0)
			local kind = node:GetAttribute(TA.Puzzle)
			if kind == "Fuse" then
				if tonumber(Attributes.get(player, PA.CarryingFuse, 0)) ~= index then
					return nil, nil, nil, false, nil
				end
				return node, "FIT", CampaignConfig.Copy.PromptFuse, false, COLOR.AccentBright
			end
			local verb = if kind == "Code"
				then "UNLOCK"
				elseif kind == "Switches" then "SWITCHES"
				elseif kind == "Panel" then "REWIRE"
				else nil
			if not verb then
				return nil, nil, nil, false, nil
			end
			return node, verb, string.format(CampaignConfig.Copy.ArrowTower, index), false, COLOR.Accent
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
			A beacon, on the map that has them.

			Lit ones are DIMMED rather than untagged, which is the opposite of
			what a fuse box or a generator does — and the difference is that those
			are finished when they are done and this one is not. A burning beacon
			is going to go out, and running back to top it up is the objective
			being played correctly, so the prompt has to stay. What the colour
			says is "this one is handled, for now".
		]]
		if CollectionService:HasTag(node, PuzzleConfig.BeaconTag) then
			local label = tostring(node:GetAttribute(PUZZLE.CluePrompt) or "BEACON")
			local lit = node:GetAttribute(PUZZLE.BeaconLit) == true
			return node, "LIGHT", label, false, if lit then COLOR.TextDim else COLOR.Accent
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
		if CollectionService:HasTag(node, BODY_TAG) then
			-- A body is only a prompt while you are carrying the thing that
			-- answers it; without a defibrillator it is scenery.
			if Attributes.get(player, LA.HealthItemId, "") ~= Enums.HealthItem.Defibrillator then
				return nil, nil, nil, false, nil
			end
			local owner = Players:FindFirstChild(node.Name)
			if owner and owner:IsA("Player") and Attributes.get(owner, PA.Eliminated, false) == true then
				return nil, nil, nil, false, nil
			end
			local color = if owner and owner:IsA("Player") then survivorColor(owner) else COLOR.TextPrimary
			return node, "REVIVE", string.upper(node.Name), true, color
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
end

local function scan()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = Workspace.CurrentCamera
	if
		not (character and root and camera) or not UPRIGHT[Attributes.get(player, PA.State, STATE.Spectating)]
	then
		clearTarget()
		return
	end

	if filtered ~= character then
		-- Rebuilt only when the character changes: this runs ten times a second
		-- and the table is the only allocation in the scan.
		filtered = character
		local exclude = { character }
		rayParams.FilterDescendantsInstances = exclude
		nearParams.FilterDescendantsInstances = exclude
	end
	local origin = camera.CFrame.Position
	local look = camera.CFrame.LookVector

	-- What you are looking at wins. Range is the interact range; a pickup is
	-- re-checked against its own, shorter range below.
	local hit = Workspace:Raycast(origin, look * INTERACT_RANGE, rayParams)
	if hit then
		local target, verb, subject, holdable, color = classifyInstance(hit.Instance)
		if target and verb then
			local limit = if verb == "TAKE" then PICKUP_RANGE else INTERACT_RANGE
			if (hit.Position - root.Position).Magnitude <= limit then
				state.target = target
				state.verb = verb
				state.subject = subject or ""
				state.holdable = holdable
				state.subjectColor = color or COLOR.TextPrimary
				return
			end
		end
	end

	--[[ Nothing under the crosshair. A teammate on the floor at your feet is the
	     case that matters, so sweep the roster for one inside the cone and take
	     the closest. ]]
	local best: Player? = nil
	local bestDistance = INTERACT_RANGE
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local otherRoot = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			if otherRoot then
				local offset = (otherRoot :: BasePart).Position - root.Position
				local distance = offset.Magnitude
				if distance <= bestDistance and distance > 0 then
					if offset.Unit:Dot(look) >= FLOOR_CONE then
						best = other
						bestDistance = distance
					end
				end
			end
		end
	end

	if best then
		local verb, holdable = classifyPlayer(best)
		if verb then
			state.target = best.Character
			state.verb = verb
			state.subject = string.upper(best.DisplayName)
			state.holdable = holdable
			state.subjectColor = survivorColor(best)
			return
		end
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
	local nearVerb, nearSubject, nearHoldable, nearColor = nil, nil, false, nil
	local nearDistance = PICKUP_RANGE

	for _, part in Workspace:GetPartBoundsInRadius(root.Position, PICKUP_RANGE, nearParams) do
		local offset = part.Position - root.Position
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
		local target, verb, subject, holdable, color = classifyInstance(part)
		local isCharacter = target ~= nil
			and target:IsA("Model")
			and Players:GetPlayerFromCharacter(target) ~= nil
		if target and verb and not isCharacter then
			nearBest = target
			nearVerb = verb
			nearSubject = subject
			nearHoldable = holdable
			nearColor = color
			nearDistance = distance
		end
	end

	if nearBest and nearVerb then
		state.target = nearBest
		state.verb = nearVerb
		state.subject = nearSubject or ""
		state.holdable = nearHoldable
		state.subjectColor = nearColor or COLOR.TextPrimary
		return
	end

	clearTarget()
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
	if not target then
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
		--[[ Asked, not decided. The clock is the server's — when this fire goes
		     out, and whether four of them were burning at the same instant — and
		     neither is a number this side could be trusted with. ]]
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
	     was held: a lit beacon re-lit, and re-announced to the team, four
	     times a second. ]]
	state.lastRequest = os.clock()
	if handlePuzzlePress() then
		return
	end
	state.requestVerb = state.verb
	Remotes.Event.BeginInteract:FireServer(state.target)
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

--[[
	The glyph in the box is whatever Interact is actually bound to, read back from
	InputController rather than assumed, so a rebind relabels the prompt.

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
	local touch = scheme == "Touch"
	state.touch = touch

	local glyph = Glyph.forAction("Interact", scheme, controller)
	state.interactKey = glyph
	keyLabel.Text = glyph

	--[[ The box goes with the glyph rather than sitting there empty — on a phone,
	     which has no key, and on a pad with nothing bound to this verb, where an
	     empty box is a promise there is a button. And the text closes the gap it
	     leaves in BOTH cases: it is left-aligned from just past the box, so
	     hiding the box without moving the text would push the whole prompt a
	     key-width off centre. ]]
	local showBox = not touch and glyph ~= ""
	keyBox.Visible = showBox
	local indent = if showBox then KEY_BOX + LAYOUT.ElementGap * 2 else 0
	textLabel.Position = UDim2.new(0.5, -PROMPT_WIDTH * 0.5 + indent, 0.5, 0)
	textLabel.Size = UDim2.fromOffset(PROMPT_WIDTH - indent, KEY_BOX)
	textLabel.TextXAlignment = if showBox then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
end

-- ── presentation ────────────────────────────────────────────────────────────

local function composeText(): string
	local verb = if state.holding then state.serverVerb else state.verb
	local subject = if state.holding then state.serverSubject else state.subject
	if verb == "" then
		return ""
	end

	--[[ "PRESS E" on a keyboard, "PRESS X" on a pad, and "TAP" on a phone — where
	     there is no glyph after it and "press" is not what anybody does. HOLD is
	     the same word on all three, because it is the same gesture. ]]
	local prefix
	if state.holding or state.holdable then
		prefix = "HOLD"
	else
		prefix = if state.touch then "TAP" else "PRESS"
	end
	local subjectText = if subject ~= ""
		then string.format(' <font color="%s">%s</font>', hex(state.subjectColor), subject)
		else ""
	return string.format(
		'<font color="%s">%s</font>  <font color="%s">%s</font>%s',
		hex(COLOR.TextSecondary),
		prefix,
		hex(COLOR.Accent),
		string.upper(verb),
		subjectText
	)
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
				and input:isDown(input.Action.Interact)
			then
				beginInteract()
			end
		else
			clearTarget()
		end
	end

	if state.holding and state.duration > 0 then
		state.elapsed = math.min(state.elapsed + dt, state.duration)
		progressFill.Size = UDim2.new(state.elapsed / state.duration, 0, 1, 0)
	end

	local wantVisible = (state.holding or (state.verb ~= "" and state.enabled and not state.cinematic))
	local text = if wantVisible then composeText() else ""
	if text ~= state.shownText then
		state.shownText = text
		textLabel.Text = text
	end

	-- The fade is the only easing on the prompt, and it is fast: a prompt that
	-- takes a third of a second to arrive is one the player already gave up on.
	local targetAlpha = if wantVisible and text ~= "" then 1 else 0
	local speed = if targetAlpha > state.alpha then MOTION.FastIn else MOTION.FastOut
	state.alpha += (targetAlpha - state.alpha) * math.min(dt / speed, 1)
	if math.abs(targetAlpha - state.alpha) < 0.01 then
		state.alpha = targetAlpha
	end

	local visible = state.alpha > 0.01
	if panel.Visible ~= visible then
		panel.Visible = visible
	end
	--[[ The tap target follows the PANEL rather than the fade, and it is armed
	     only while the prompt is genuinely up. See the tapButton comment in
	     build: this is a strip of screen a touch player cannot turn from, so it
	     must not outlive the thing it is for by even a fade. ]]
	local tappable = visible and state.touch
	if tapButton.Visible ~= tappable then
		tapButton.Visible = tappable
	end
	if tapPlate.Visible ~= tappable then
		tapPlate.Visible = tappable
	end
	if visible then
		local fade = 1 - state.alpha
		textLabel.TextTransparency = fade
		keyLabel.TextTransparency = fade
		keyBox.BackgroundTransparency = 0.15 + fade * 0.85
		if tappable then
			tapPlate.BackgroundTransparency = 0.25 + fade * 0.75
		end
		progressBar.Visible = state.holding and state.duration > 0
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
	if state.holding then
		return state.serverVerb
	end
	if state.requestVerb ~= "" and os.clock() - state.lastRequest < REQUEST_GRACE then
		return state.requestVerb
	end
	return state.verb
end

function PromptController:setEnabled(value: boolean)
	state.enabled = value
end

function PromptController:setCinematic(value: boolean)
	state.cinematic = value
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function PromptController:init()
	build()
end

function PromptController:start()
	readKeyGlyph()

	input = Registry.find("InputController")
	if input and typeof(input.onBegan) == "function" then
		trove:add(input:onBegan(input.Action.Interact):connect(beginInteract))
		trove:add(input:onEnded(input.Action.Interact):connect(cancelInteract))
		--[[ Re-read when the player changes what they are holding. The glyph was
		     resolved exactly once at start, so a rebind relabelled nothing and a
		     phone player who had touched the screen after this ran was still being
		     shown a key. Every other glyph in the interface already follows the
		     scheme; this one did not. ]]
		if input.schemeChanged then
			trove:add(input.schemeChanged:connect(readKeyGlyph))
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
			state.holding = false
			state.duration = 0
			state.elapsed = 0
			progressFill.Size = UDim2.new(0, 0, 1, 0)
			return
		end

		state.holding = true
		state.serverVerb = tostring(payload.verb or "")
		state.serverSubject = string.upper(tostring(payload.subject or ""))
		state.duration = if typeof(payload.duration) == "number" then payload.duration else 0
		state.elapsed = 0
		progressFill.Size = UDim2.new(0, 0, 1, 0)

		-- The server names the subject as a raw player name; colour it as that
		-- survivor when we can match one, so the prompt and the panel agree.
		state.subjectColor = COLOR.TextPrimary
		for _, other in Players:GetPlayers() do
			if
				string.upper(other.Name) == state.serverSubject
				or string.upper(other.DisplayName) == state.serverSubject
			then
				state.serverSubject = string.upper(other.DisplayName)
				state.subjectColor = survivorColor(other)
				break
			end
		end
	end)

	trove:connect(RunService.RenderStepped, update)
end

function PromptController:destroy()
	trove:destroy()
end

Registry.register("PromptController", PromptController)

return PromptController
