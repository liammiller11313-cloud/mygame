--!strict
--[[
	InputController — every binding in the game, in one table, and nothing else.

	This controller has exactly one opinion: which physical input means which
	verb. It never decides whether the verb is legal, never plays a sound, and
	never touches the camera. It answers "the player asked for X" and lets the
	system that owns X decide what that costs.

	Keeping it that thin is what makes rebinding a data change instead of a code
	change. BINDINGS below is the whole keymap; `InputController:rebind` swaps a
	row at runtime, which is all a future options menu needs.

		local input = Registry.get("InputController")
		input:onBegan(input.Action.Reload):connect(function() ... end)
		if input:isDown(input.Action.Aim) then ... end

	── WHAT THIS CONTROLLER SENDS ───────────────────────────────────────────────
	Three intents have no prediction to do and no owner other than the inventory,
	so they are forwarded straight from here: SwitchSlot, UseItem and ThrowItem.
	(A throw has the arm that throws, which goes on the press: WeaponController's onThrow
	is told in the same breath and draws it.)
	Everything with a predicted local consequence — firing, reloading, melee,
	shove, aim state — is WeaponController's, and it listens to the signals below
	rather than to the keyboard.

	BeginInteract is deliberately NOT sent here. That remote carries the target
	Instance, and choosing the target is PromptController's job; it listens for
	the Interact signal and supplies the subject. Nor is anything for Ping: how
	long it is held decides whether it was a ping or the message wheel, and that
	is UI/CalloutController's to say.
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AbilityConfig = require(Shared.Config.AbilityConfig)
local Enums = require(Shared.Enums)
local PlayerListConfig = require(Shared.Config.PlayerListConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)

type Binding = {
	action: string,
	keys: { any }, -- Enum.KeyCode | Enum.UserInputType, keyboard/mouse/gamepad alike
	slot: string?, -- set on the five slot actions; the slot they select
	pass: boolean?, -- let the input fall through to Roblox's own controls
	touch: string?, -- label for the on-screen button, when the verb earns one
}

--[[ Every verb the player can express. Compare against these, never against a
     string literal, so a rename stays a single-file change. ]]
local Action = table.freeze({
	Fire = "Fire",
	Aim = "Aim",
	Reload = "Reload",
	Shove = "Shove",
	Melee = "Melee",
	Sprint = "Sprint",
	Jump = "Jump",
	Crouch = "Crouch",
	Interact = "Interact",
	UseItem = "UseItem",
	--[[ The touch pad's one tap for a medkit or pills with a gun in the hands, and a second
	     one to stop. Only ever raised: the two other ways of playing have H, and the
	     D-pad. Which item it takes, and when the button is there, is Input/ItemUse. ]]
	Heal = "Heal",
	Throw = "Throw",
	--[[ Round the weapons a survivor carries, in the hotbar's order, one way and the
	     other: a controller's bumpers. See weaponBeside. ]]
	NextWeapon = "NextWeapon",
	PreviousWeapon = "PreviousWeapon",
	--[[ Primary <-> Secondary, for what turns or is tapped and is not a key: the mouse
	     wheel (see start) and the ammo counter under a thumb. ]]
	CycleWeapon = "CycleWeapon",
	--[[ Back to the weapon before this one, whichever of the three it was, or
	     from an item to the weapon that was put away for it. Keyboard only: a
	     pad has the two above. ]]
	LastWeapon = "LastWeapon",
	Slot1 = "Slot1",
	Slot2 = "Slot2",
	Slot3 = "Slot3",
	Slot4 = "Slot4",
	Slot5 = "Slot5",
	Ping = "Ping",
	--[[ Opens the backpack panel. A verb rather than a hard-coded key so it shows
	     up in the controls screen and can be rebound like every other one — a
	     readout nobody can find is a readout that does not exist. Keyboard only:
	     see the binding row. ]]
	Backpack = "Backpack",
	--[[ Opens the requisition panel. Same reasoning as Backpack: a verb rather
	     than a hard-coded key, so it shows in the controls screen and rebinds. ]]
	Requisitions = "Requisitions",
	--[[ The papers the team has read (UI/NotesController). A verb for the same
	     reasons, and one a controller has as well: see the ability layer. ]]
	Notes = "Notes",
	--[[ WHO IS HERE (UI/PlayerListController): everybody on this server. The one verb here that is only
	     watched (`pass`): it has to be heard in the menu as well, where this controller is off, and its key
	     is a look for as long as it is held. ]]
	PlayerList = "PlayerList",
	--[[ One per ability slot, named rather than generated because Action is a
	     frozen literal and a verb somebody rebinds has to have a stable name.
	     There are four because AbilityConfig.SlotCeiling is four; how many are
	     actually BOUND comes off AbilityConfig.MaxSlots below, so raising the
	     number of slots a player gets does not touch this table. ]]
	Ability1 = "Ability1",
	Ability2 = "Ability2",
	Ability3 = "Ability3",
	Ability4 = "Ability4",
	--[[
		The verb an ability gives you WHILE it is running, as opposed to the one
		that starts it.

		One verb for all of them rather than one per ability, because you can only
		be inside one at a time — BECOME WALRUS is the only one with a special
		today and a second would simply mean this key while that one is up.

		It exists because the walrus was reading the FIRE button, which cost the
		player their entire loadout for three minutes: a walrus could breathe fire
		or shoot a gun and there was one trigger for both, so it was always fire
		and never the gun. Two verbs need two buttons.
	]]
	Special = "Special",
})

--[[
	THE KEYMAP. One table, one row per verb, keyboard/mouse/gamepad in the same
	row because they are the same verb.

	── THE GAMEPAD LAYOUT ───────────────────────────────────────────────────────
	Fifteen buttons, and every one has its verb:

	  RT, LT        fire, aim
	  RB, LB        the next weapon, the one before
	  X, Y, A, B    use, reload, jump, crouch
	  L3, R3        sprint, shove
	  D-pad         ▲ pills, ▼ medkit, ► throwable, ◄ ping
	  View          the pause menu; held, the abilities, the notes and who is here; a walrus's SPECIAL

	The bumpers go round the weapons because that is what they do in Roblox's own
	hotbar and in other shooters that have one, and because no thumb leaves its stick
	for it. They were MELEE and SHOVE, and the two guns were swapped on the D-pad,
	for which the left thumb has to stop walking.

	SHOVE is the panic button, so it may not cost a thumb anything: it is the click
	of the stick the right one is on already, where most shooters have their melee
	attack. PING was there and could move, because nobody pings to stay alive, and
	because the message wheel, which is PING held, is pointed at with that stick. It
	was hard to push while it was being pressed in. Now the left thumb holds the
	wheel open and the right one points.

	The melee weapon has no button of its own. It is one of the three that the
	bumpers go round, so it is one press away from either gun: LB from the primary,
	RB from the pistol.

	The rest of the D-pad is the three CONSUMABLES, and not the 1-5 keys in order.
	With weapon slots on all four directions a pad player could carry a medkit and
	never use it, hold pills and never take them, and pick up a molotov they could
	not throw.

	── PRESS-AGAIN-TO-USE ───────────────────────────────────────────────────────
	Selecting a consumable that is ALREADY selected uses it. That is what makes
	the D-pad layout complete without a dedicated "use" button — one press equips,
	the next commits — and it is worth as much on a phone, where the hotbar slots
	are the buttons and there is no room for five more.

	── TOUCH ────────────────────────────────────────────────────────────────────
	`touch` is the label for the verbs that earn an on-screen button. Placement
	is TouchController's, keyed on the action name, because the arrangement is a
	thumb arc rather than a list and only the thing that knows where the HUD
	already sits can decide it. A screen covered in buttons is a screen you cannot
	see a Hunter through, so the pad is kept to the verbs that earn one. That is
	eight on a phone, where the eighth changes what it does rather than there being
	a ninth: it is USE when there is something to use and PING otherwise. A tablet
	has the room for the ninth, so there PING is always up and can point at the
	very thing USE would pick up.
]]
local BINDINGS: { Binding } = {
	{
		action = Action.Fire,
		keys = { Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2 },
		touch = "FIRE",
	},
	{
		action = Action.Aim,
		keys = { Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonL2 },
		touch = "AIM",
	},
	--[[ Y on a pad, not X. See Action.Interact below for why: X is the use
	     button on nearly every console shooter, and reload is what moves. ]]
	{
		action = Action.Reload,
		keys = { Enum.KeyCode.R, Enum.KeyCode.ButtonY },
		touch = "RELOAD",
	},
	-- The panic button. Mouse 3 rather than a letter because it has to be
	-- reachable without taking a finger off movement, and R3 for the same reason.
	{
		action = Action.Shove,
		keys = { Enum.UserInputType.MouseButton3, Enum.KeyCode.ButtonR3 },
		touch = "SHOVE",
	},
	--[[ Carries `slot` so the hotbar tile can draw the key that reaches it, the
	     way every other slot row does. The BEHAVIOUR is not the generic slot
	     switch though — see the Action.Melee branch in `forward`, which toggles
	     rather than selects, and which runs before the generic path. ]]
	{
		action = Action.Melee,
		keys = { Enum.KeyCode.V },
		touch = "MELEE",
		slot = Enums.Slot.Melee,
	},
	--[[ Nothing on a keyboard, which has a key for each slot. SETTINGS has a row
	     for both, for a player who wants them there. ]]
	{ action = Action.NextWeapon, keys = { Enum.KeyCode.ButtonR1 } },
	{ action = Action.PreviousWeapon, keys = { Enum.KeyCode.ButtonL1 } },
	{ action = Action.Sprint, keys = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 } },
	-- Passed through: Roblox's own control script owns the jump itself, and
	-- sinking Space would break jumping to fix nothing. We only want to know.
	--[[ Passed through: Roblox's own control script owns the jump itself, and
	     sinking Space would break jumping to fix nothing. We only want to know.

	     It still earns a touch button. Roblox draws its own on a phone, in the
	     bottom-RIGHT corner — which is exactly where the pad anchors, so the two
	     fought for the same thumb. TouchController.suppressRobloxJump takes
	     Roblox's away, and stepThumbJump does the jumping for ours. ]]
	{
		action = Action.Jump,
		keys = { Enum.KeyCode.Space, Enum.KeyCode.ButtonA },
		pass = true,
		touch = "JUMP",
	},
	{
		action = Action.Crouch,
		keys = { Enum.KeyCode.LeftControl, Enum.KeyCode.C, Enum.KeyCode.ButtonB },
		touch = "CROUCH",
	},
	--[[
		X, and this was Y.

		Left 4 Dead 2 on a 360 pad puts Use on X, and so does nearly every console
		shooter since — X is the button a player's thumb goes to when they want to
		pick a thing up, and they will find it there without reading anything. Y was
		simply wrong, and the prompt made it worse by drawing a keyboard E over it
		(see Glyph), so a controller player was told to press a key they do not have
		for a button they would not have guessed.

		Reload took Y.
	]]
	{
		action = Action.Interact,
		keys = { Enum.KeyCode.E, Enum.KeyCode.ButtonX },
		touch = "USE",
	},
	--[[ Keyboard-only, and they do not need a gamepad or touch key: on those two
	     schemes the consumable slots use themselves when re-selected, which is
	     what press-again-to-use is for. ]]
	{ action = Action.UseItem, keys = { Enum.KeyCode.H } },
	{ action = Action.Throw, keys = { Enum.KeyCode.G } },
	-- No key, as the next: a thumb's alone.
	{ action = Action.Heal, keys = {}, touch = "HEAL" },
	-- No key: it is raised (see `raise`) and never pressed.
	{ action = Action.CycleWeapon, keys = {} },
	{ action = Action.LastWeapon, keys = { Enum.KeyCode.Y } },

	--[[ The D-pad half of each row is not the 1-5 order: up pills, down medkit,
	     right throwable. See the header. ]]
	{ action = Action.Slot1, keys = { Enum.KeyCode.One }, slot = Enums.Slot.Primary },
	{ action = Action.Slot2, keys = { Enum.KeyCode.Two }, slot = Enums.Slot.Secondary },
	{
		action = Action.Slot3,
		keys = { Enum.KeyCode.Three, Enum.KeyCode.DPadRight },
		slot = Enums.Slot.Throwable,
	},
	{ action = Action.Slot4, keys = { Enum.KeyCode.Four, Enum.KeyCode.DPadDown }, slot = Enums.Slot.Health },
	{ action = Action.Slot5, keys = { Enum.KeyCode.Five, Enum.KeyCode.DPadUp }, slot = Enums.Slot.Pills },

	-- The message wheel with it, held. ◄ keeps the stick that points at the wheel free.
	{ action = Action.Ping, keys = { Enum.KeyCode.Q, Enum.KeyCode.DPadLeft }, touch = "PING" },
	--[[
		F and the pad's View button.

		F is free today and is the third entry in ABILITY_KEYS, which
		AbilityConfig.MaxSlots of 2 does not reach — so nothing is bound to it and
		nothing is displaced. audit.py check 32 knows about that overlap and says
		so the day somebody raises MaxSlots to three, which is the only way the
		two can ever meet.

		ButtonSelect because it is the last free button on the pad and this is the
		verb that can afford it: every other one is spoken for (see THE GAMEPAD
		LAYOUT). Select is reachable without moving a thumb off a stick, which
		matters for a verb you press while an animal the size of a car is being
		charged at.
	]]
	{
		action = Action.Special,
		keys = { Enum.KeyCode.F, Enum.KeyCode.ButtonSelect },
		touch = "SPECIAL",
	},

	--[[ Keyboard only, and no touch button. A pad has no free face or shoulder
	     button left — the view button opens the pause menu, which is where
	     BACKPACK sits for a controller and for a phone — and the touch pad is
	     deliberately small, because a screen covered in buttons is a screen you
	     cannot see a Hunter through. ]]
	{ action = Action.Backpack, keys = { Enum.KeyCode.B } },
	--[[ Keyboard only, for the same reasons BACKPACK is: no pad button is free
	     and the touch pad is already as wide as a phone can spare. Both panels
	     sit in the pause menu, which is how a controller and a phone reach
	     them. ]]
	{ action = Action.Requisitions, keys = { Enum.KeyCode.T } },
	--[[ N, and nothing on a pad here: there it is the view button held, and ▲
	     (LAYER_NOTES_KEY). A thumb has the tile beside the hotbar. ]]
	{ action = Action.Notes, keys = { Enum.KeyCode.N } },
}

--[[ Tab, where every shooter has it and where Roblox had its own list, which is off for good. Nothing on a pad here:
     there it is the view button held, and ▼ (LAYER_LIST_KEY). A thumb has a button beside PAUSE. ]]
if PlayerListConfig.Enabled then
	table.insert(BINDINGS, { action = Action.PlayerList, keys = { Enum.KeyCode.Tab }, pass = true })
end

--[[
	── THE ABILITY SLOTS ───────────────────────────────────────────────────────
	Appended rather than written out, so the number of ability keys is
	AbilityConfig.MaxSlots and not a number repeated here. Adding a third slot is
	that one config change plus a key on the end of this list.

	Keyboard only IN THIS TABLE, which is not the same as unreachable. Every
	gamepad button is spoken for — both triggers, both bumpers, all four face
	buttons, both stick clicks, all four D-pad directions and the view button —
	and Start belongs to Roblox, so nothing here is worth taking from a verb that
	already has it. A pad reaches abilities through the LAYER instead: hold the
	view button and press a face button. See LAYER_KEY, a few hundred lines down,
	which is where that lives and why the view button was the only honest donor.
	Touch gets real buttons: see `touch`, which TouchController draws.
]]
local ABILITY_KEYS = { Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.F, Enum.KeyCode.J }

for index = 1, math.min(AbilityConfig.MaxSlots, #ABILITY_KEYS) do
	table.insert(BINDINGS, {
		action = (Action :: any)["Ability" .. index],
		keys = { ABILITY_KEYS[index] },
		touch = "ABILITY " .. index,
	})
end

if AbilityConfig.MaxSlots > #ABILITY_KEYS then
	warn(
		string.format(
			"[InputController] AbilityConfig.MaxSlots is %d but only %d ability keys are listed — "
				.. "slots past %d have no default binding and can only be reached by rebinding",
			AbilityConfig.MaxSlots,
			#ABILITY_KEYS,
			#ABILITY_KEYS
		)
	)
end

-- CAS binds under one namespace so nothing here can collide with a Roblox
-- default binding or with another controller's.
local PREFIX = "FL_"

-- Above the default character controls, so a sunk binding actually wins. The
-- rows marked `pass` still fall through despite sitting up here.
local PRIORITY = Enum.ContextActionPriority.High.Value

local InputController = {}

--[[ Every action, as a fact rather than a keycode. Read InputController.Action
     at the call site instead of typing the string. ]]
InputController.Action = Action

--[[ Aggregate streams, for anything that wants the whole keymap at once (a
     rebinding UI, an input-echo debug overlay). Per-action signals are cheaper
     for a single consumer — see onBegan/onEnded. ]]

--[[
	Which kind of thing the player is holding.

	Not "what device is this" — a laptop with a touchscreen and a pad plugged in
	is all three at once, and a Windows handheld is a keyboard device that nobody
	is using a keyboard on. What the interface actually needs to know is which
	input the player is USING right now, so this follows their last deliberate
	press and changes under them when they pick something else up.

	Everything that draws a key glyph, sizes a tap target, or decides whether to
	put buttons on the screen reads this.
]]
local Scheme = table.freeze({
	Desktop = "Desktop",
	Touch = "Touch",
	Gamepad = "Gamepad",
})

InputController.Scheme = Scheme
InputController.schemeChanged = Signal.new() -- (scheme: string)
--[[ The player has asked for a slot: a key, the wheel, the counter, a tile. On the
     press, so a round trip before the server has put anything else in their hands. ]]
InputController.slotAsked = Signal.new() -- (slot: string)
--[[ And is not getting it: no answer came, or they went down first. What was drawn on
     the press goes back to what the server says. See getAskedSlot. ]]
InputController.slotDropped = Signal.new() -- ()

local trove = Trove.new()
local scheme = Scheme.Desktop
local down: { [string]: boolean } = {}
local beganSignals: { [string]: Signal.Signal } = {}
local endedSignals: { [string]: Signal.Signal } = {}
local bindingFor: { [string]: Binding } = {}
local enabled = true
local player = Players.LocalPlayer

--[[ JUMP under a thumb (stepThumbJump): how long one tap goes on asking, for feet
     that are not down yet, and until when the last one does. ]]
local JUMP_ASKS = 0.15
local jumpUntil = 0
local JUMP_NAME = "FL_ThumbJump"

--[[ The keys each verb shipped with. rebind puts another list in its row, so once a
     player has changed one, this is the only place the old ones are written. ]]
local shippedKeys: { [string]: { any } } = {}

for _, binding in BINDINGS do
	bindingFor[binding.action] = binding
	shippedKeys[binding.action] = binding.keys
end

-- ── signal plumbing ─────────────────────────────────────────────────────────

local function signalIn(store: { [string]: Signal.Signal }, action: string): Signal.Signal
	local existing = store[action]
	if existing then
		return existing
	end
	local created = Signal.new()
	store[action] = created
	return created
end

--[[ Fires when `action` is pressed. Safe to connect before start(). ]]
function InputController:onBegan(action: string): Signal.Signal
	return signalIn(beganSignals, action)
end

--[[ Fires when `action` is released, and also when input is disabled while it
     was held — a menu opening must never leave the trigger stuck down. ]]
function InputController:onEnded(action: string): Signal.Signal
	return signalIn(endedSignals, action)
end

function InputController:isDown(action: string): boolean
	return down[action] == true
end

--[[ Whether crouch is a tap or a hold. Off by default: holding is what a player
     who has never opened the settings expects, and it is what every prompt in
     the game says. ]]
local crouchToggle = false

--[[
	Sprint, which until now was not a control at all — the server granted sprint
	speed to anybody with stamina, so the key was bound, drawn on the controls
	card, and did nothing.

	The wish is tracked here rather than read back from an attribute (as crouch
	is) because the server publishes nothing for it: sprinting changes nothing
	anybody else can see, so there is no reason to spend a replicated property on
	it. That does mean this side owns the truth, which is why the default matches
	the server's and why assertSprintWish exists to re-state it whenever the rule
	changes underneath it.
]]
local sprintToggle = false
local sprintWish = true

local function setSprintWish(value: boolean)
	if sprintWish == value then
		return
	end
	sprintWish = value
	Remotes.Event.SetSprintState:FireServer(value)
end

local function isCrouching(): boolean
	return Attributes.get(player, Attributes.Player.IsCrouching, false) == true
end

-- `byThumb`: it is the touch pad's button, and not a key or something letting go for them.
local function setDown(action: string, isDown: boolean, byThumb: boolean?)
	if down[action] == isDown then
		return
	end
	down[action] = isDown

	--[[ Sprint, on the same down/up edge as crouch. In toggle mode only the press
	     speaks, and it says the opposite of what we are currently asking for. ]]
	if action == Action.Sprint then
		if sprintToggle then
			if isDown then
				setSprintWish(not sprintWish)
			end
		else
			setSprintWish(isDown)
		end
	end

	--[[ Crouch is a HELD state, not an event, so it rides the down/up edge
	     rather than forward(). The server owns whether it is granted; this only
	     reports that the button is down, and reports the release too — including
	     the release setEnabled() synthesises when a menu opens, which is what
	     stops a player being stuck crouched behind the scoreboard.

	     In TOGGLE mode only the press says anything, and what it says is the
	     opposite of what the server currently has. Asking the ATTRIBUTE rather
	     than remembering our own last request is what makes it self-heal: the
	     server drops crouch on its own whenever the body stops being upright, so
	     a client keeping its own flag would come back from a jump believing it
	     was still crouched and spend the next tap standing up from a stand. ]]
	if action == Action.Crouch then
		--[[ The press a slide came out of is a hold whatever the setting says, so
		     letting go of it always stands them up. And under a thumb a tap leaves them
		     crouched, whatever it says. SlideController knows both. ]]
		local slides = Registry.find("SlideController")
		local holds = slides and slides:holdsCrouch(isDown, byThumb)
		if holds == nil then
			holds = not crouchToggle
		end
		if holds then
			Remotes.Event.SetCrouchState:FireServer(isDown)
		elseif isDown then
			Remotes.Event.SetCrouchState:FireServer(not isCrouching())
		end
	end

	local perAction = if isDown then beganSignals[action] else endedSignals[action]
	if perAction then
		perAction:fire(action)
	end
end

-- ── which input the player is actually using ────────────────────────────────

--[[
	The scheme a given input type implies, or nil for one that implies nothing.

	MouseMovement is the notable exclusion. It fires continuously, and on a
	console with a virtual cursor it fires while the player is holding a
	controller — treating it as a deliberate press would flip a ten-foot
	interface back to keyboard glyphs every time the stick nudged the pointer.
	Focus and the motion sensors are excluded for the same reason: none of them
	is somebody choosing an input.

	── AND A CONSOLE IS NEVER A DESKTOP ────────────────────────────────────────
	Excluding MouseMovement was half the job. A PS5 drives a pointer with the
	DualSense touchpad, and CLICKING it arrives as MouseButton1 — a deliberate
	press by anybody's definition, so the guess above was right in general and
	wrong here. The console showed keyboard glyphs the first time a player
	tapped the touchpad, on hardware with no keyboard attached.

	IsTenFootInterface is definitive and does not change for the life of the
	session, so it is read once and it vetoes Desktop outright. A console player
	using the pointer is still a console player; the pointer is one of the ways
	that platform drives a UI, not a different platform.
]]
local IS_TEN_FOOT = (function(): boolean
	local ok, value = pcall(function()
		return GuiService:IsTenFootInterface()
	end)
	return ok and value == true
end)()

local function schemeFor(inputType: Enum.UserInputType): string?
	if inputType == Enum.UserInputType.Touch then
		return Scheme.Touch
	end
	if string.sub(inputType.Name, 1, 7) == "Gamepad" then
		return Scheme.Gamepad
	end
	if
		inputType == Enum.UserInputType.Keyboard
		or inputType == Enum.UserInputType.MouseButton1
		or inputType == Enum.UserInputType.MouseButton2
		or inputType == Enum.UserInputType.MouseButton3
		or inputType == Enum.UserInputType.MouseWheel
	then
		return if IS_TEN_FOOT then nil else Scheme.Desktop
	end
	return nil
end

local function setScheme(value: string)
	if scheme == value then
		return
	end
	scheme = value
	InputController.schemeChanged:fire(scheme)
end

--[[ The starting guess, from what the device HAS rather than from what has been
     pressed — nothing has been pressed yet, and a phone showing keyboard glyphs
     for the first second of a round is a worse first impression than one that is
     occasionally wrong on a hybrid. IsTenFootInterface is definitive for console
     and is checked first for that reason. ]]
local function initialScheme(): string
	if GuiService:IsTenFootInterface() then
		return Scheme.Gamepad
	end
	--[[ What has been used already goes before what there is. LastInputTypeChanged says
	     that the kind of input has changed, and not that there was some: a tablet in
	     its keyboard case, tapped once while the game was loading, had no pad for as
	     long as its player used nothing but fingers. Only these two, because it may
	     name a mouse before there has been any input at all. ]]
	local used = schemeFor(UserInputService:GetLastInputType())
	if used == Scheme.Touch or used == Scheme.Gamepad then
		return used
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return Scheme.Touch
	end
	if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		return Scheme.Gamepad
	end
	return Scheme.Desktop
end

-- ── intents this controller forwards itself ─────────────────────────────────

local function cameraRay(): (Vector3, Vector3)
	--[[ The aim, not the rendered camera, which carries screen shake and
	     explosion kicks: a pipe bomb thrown while a Tank stomped went wherever
	     the shake pointed the view rather than at the crosshair. ]]
	local aimer = Registry.find("CameraController")
	if aimer and typeof(aimer.getAimCFrame) == "function" then
		local ok, aim = pcall(aimer.getAimCFrame, aimer)
		if ok and typeof(aim) == "CFrame" then
			return aim.Position, aim.LookVector
		end
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return Vector3.zero, Vector3.zAxis
	end
	local cframe = camera.CFrame
	return cframe.Position, cframe.LookVector
end

local function activeSlot(): string
	return Attributes.get(player, Attributes.Loadout.ActiveSlot, Enums.Slot.Secondary)
end

--[[ Whether there is anything in a slot. Read off the loadout attributes the HUD
     already draws from, so this cannot disagree with the tile the player is
     looking at. ]]
local function slotHolds(slot: string): boolean
	local attribute = if slot == Enums.Slot.Health
		then Attributes.Loadout.HealthItemId
		elseif slot == Enums.Slot.Pills then Attributes.Loadout.PillItemId
		elseif slot == Enums.Slot.Throwable then Attributes.Loadout.ThrowableId
		elseif slot == Enums.Slot.Primary then Attributes.Loadout.PrimaryId
		elseif slot == Enums.Slot.Secondary then Attributes.Loadout.SecondaryId
		elseif slot == Enums.Slot.Melee then Attributes.Loadout.MeleeId
		else nil
	if not attribute then
		return false
	end
	return Attributes.get(player, attribute, "") ~= ""
end

--[[ Intents with no local prediction. Everything with a predicted consequence
     belongs to WeaponController, which listens to the signals instead. ]]
--[[ The slots whose whole purpose is to be spent. Selecting one of these when
     it is already selected uses it — see the keymap header. Primary and
     Secondary are absent on purpose: pressing 1 twice must never fire the gun. ]]
local CONSUMABLE_SLOTS: { [string]: boolean } = {
	[Enums.Slot.Throwable] = true,
	[Enums.Slot.Health] = true,
	[Enums.Slot.Pills] = true,
}

--[[ The slots holding something you can look at. Melee is here for completeness
     rather than reachability: the melee key is a toggle and returns above, so it
     never arrives at the slot branch. ]]
local WEAPON_SLOTS: { [string]: boolean } = {
	[Enums.Slot.Primary] = true,
	[Enums.Slot.Secondary] = true,
	[Enums.Slot.Melee] = true,
}
-- And in the order the hotbar has them, which is the order the bumpers go round them in.
local WEAPON_ORDER = { Enums.Slot.Primary, Enums.Slot.Secondary, Enums.Slot.Melee }

--[[
	Which slot the player has ASKED for, which is not the same as the one the
	server has confirmed.

	LA.ActiveSlot only moves once SwitchSlot has been there and back. Two quick
	presses on a bad connection would therefore both read the old slot, both send
	SwitchSlot, and nothing would ever be used — on precisely the platforms
	press-again-to-use exists for, which are also the ones most likely to be on a
	phone network. Remembering the request for a round trip's worth of time is
	the whole fix.

	The window is generous because being wrong is nearly free: the second press
	sends a UseItem for a slot the server may not agree is selected, and the
	server ignores it. A gun drawn on the press goes back when it is over.
]]
local SELECT_MEMORY = 1.0
local lastSelect = { slot = "", at = 0 }
-- Every request that has had no answer yet, oldest first; lastSelect is the last of them.
local unanswered: { string } = {}

--[[ What the melee was drawn OVER, by its own key or by Y, so pressing the melee
     key again puts that back. Empty when the player got to the melee some other
     way — a pickup, a respawn — in which case the key falls back to the gun last
     in hand, as it does when what it was drawn over has been thrown since. ]]
local meleeReturn = ""

--[[
	Which weapons have been in these hands: the last one, the one before it, and
	the last that was a gun. Weapon slots only, so a pipe bomb thrown a second ago
	is never the "last weapon" somebody asks for.

	Followed off the server's own attribute (noteSlot) rather than off the keys, so
	a slot the server changed by itself is remembered too: the gun it hands back
	after an item, a respawn.

	`chosen` is the one that is not behind the keys: the last weapon asked for,
	whether or not the server has answered.
]]
local held = { weapon = "", before = "", gun = Enums.Slot.Primary, chosen = "" }

local function noteSlot()
	local slot = activeSlot()
	--[[ The server has answered, so the request is not needed to stand in for it
	     any more. Kept for its whole second, it went on naming the bomb after the
	     bomb was thrown and the rifle was back, and a swap in that second was
	     worked out from a slot nobody was holding.

	     It answers in order, so this is for the oldest request for that slot, and any
	     before it were refused. There, back and there again is one slot twice: with the
	     first answer taken for the last, the second put the gun away for a moment. ]]
	for _ = 1, table.find(unanswered, slot) or 0 do
		table.remove(unanswered, 1)
	end
	if #unanswered == 0 then
		lastSelect.slot = ""
	end
	-- On the floor the pistol is the only choice, so it is not one to remember.
	local survivor = Attributes.get(player, Attributes.Player.State, "")
	if not WEAPON_SLOTS[slot] or slot == held.weapon or survivor == Enums.SurvivorState.Incapacitated then
		return
	end
	held.before = held.weapon
	held.weapon = slot
	if slot ~= Enums.Slot.Melee then
		held.gun = slot
	end
	-- Not if another weapon has been asked for since: the last of them is what was chosen.
	for _, asked in unanswered do
		if WEAPON_SLOTS[asked] and slotHolds(asked) then
			return
		end
	end
	held.chosen = slot
end

--[[ The slot asked for that the server has not answered for yet, or nil. Not a
     request for an empty slot. The server refuses those, so nothing would ever
     clear it (noteSlot), and for the rest of its second the wheel and Y worked from
     a bomb nobody was holding and asked for the gun already in hand. ]]
local function askedSlot(): string?
	if slotHolds(lastSelect.slot) and os.clock() - lastSelect.at < SELECT_MEMORY then
		return lastSelect.slot
	end
	return nil
end

local function selectedSlot(): string
	return askedSlot() or activeSlot()
end

--[[ On the floor, or over a ledge. The server refuses every slot from either. ]]
local function slotsLocked(): boolean
	local survivor = Attributes.get(player, Attributes.Player.State, "")
	return survivor == Enums.SurvivorState.Incapacitated or survivor == Enums.SurvivorState.LedgeHanging
end

-- The request is not going to be answered, and stands in for nothing any more.
local function dropAsked()
	table.clear(unanswered)
	if lastSelect.slot ~= "" then
		lastSelect.slot = ""
		held.chosen = held.weapon
		InputController.slotDropped:fire()
	end
end

--[[ Asks the server for a slot, and remembers having asked. Not while the slots are
     locked: a key pressed down there would still be standing in for the answer once
     the player was up again. And an empty slot does not take the place of one that is
     on its way. The server answers only the other, and the gun that is up for it
     already would go back until it did. ]]
local function askFor(slot: string)
	if not slotsLocked() and (slotHolds(slot) or not askedSlot()) then
		local now = os.clock()
		lastSelect.slot = slot
		lastSelect.at = now
		table.insert(unanswered, slot)
		if WEAPON_SLOTS[slot] and slotHolds(slot) then
			held.chosen = slot
		end
		task.delay(SELECT_MEMORY, function()
			-- Unless another press has been made since, which is then the one to wait for.
			if lastSelect.at == now then
				dropAsked()
			end
		end)
	end
	InputController.slotAsked:fire(slot)
	Remotes.Event.SwitchSlot:FireServer(slot)
end

--[[
	The weapon one step along from the one in hand, `step` being 1 or -1: round again
	at the end, past any slot with nothing in it. Nil when there is no other.

	One step from what was last ASKED for, so three quick presses are three steps
	however far away the server is. And from a bomb, a medkit or pills it is no step
	at all but the way back, whichever bumper it was: to the weapon that was put
	away for it, or if that is gone since, to the first there is.
]]
local function weaponBeside(step: number): string?
	local current, count = selectedSlot(), #WEAPON_ORDER
	local at = table.find(WEAPON_ORDER, current)
	if not at then
		if slotHolds(held.chosen) then
			return held.chosen
		end
		at, step = 0, 1
	end
	for far = 1, count do
		local slot = WEAPON_ORDER[(at - 1 + step * far) % count + 1]
		if slot ~= current and slotHolds(slot) then
			return slot
		end
	end
	return nil
end

--[[ Turns the weapon in hand over, for a press that asked for the one already there.
     Purely local: no remote, no server state. It is what the weapon looks like, and
     nobody else needs to be told. ]]
local function turnOver()
	local viewmodel = Registry.find("ViewmodelController")
	if viewmodel and typeof(viewmodel.inspect) == "function" then
		pcall(viewmodel.inspect, viewmodel)
	end
end

--[[ Uses the item in a slot. By way of ItemUse, which remembers what was asked for: the
     hands play a bottle or an injector when the slot comes back empty. ]]
local function useSlot(slot: string)
	local uses = Registry.find("ItemUse")
	if uses then
		uses:ask(slot)
	else
		Remotes.Event.UseItem:FireServer(slot)
	end
end

--[[ Throws what is in the throwable slot, where the player is looking. The hand goes now,
     on the press; the bomb when the server has it. ]]
local function throwBomb()
	-- Asked for first: a fault in how the arm looks must not cost the throw.
	local origin, direction = cameraRay()
	Remotes.Event.ThrowItem:FireServer({ origin = origin, direction = direction, power = 1 })
	local weapon = Registry.find("WeaponController")
	if weapon then
		weapon:onThrow()
	end
end

local function forward(action: string)
	local binding = bindingFor[action]

	--[[
		The melee key: draw it, or put it away.

		A toggle rather than a plain slot key, because a melee is something you
		dip into and come back from. Shoving a Common off you and then having to
		remember which number key your rifle was on is the kind of small friction
		that gets people killed, and "press it again" is the answer every shooter
		that has a melee key has landed on.

		It used to SWING instead — Action.Melee called swingMelee() on whatever was
		in your hands, so pressing V while holding a rifle sent the server a swing
		with a rifle's definition. Now the key changes what you are holding and the
		trigger swings it, which is the same two verbs on the two controls that
		already mean them.
	]]
	if action == Action.Melee then
		local current = selectedSlot()
		local target
		if current == Enums.Slot.Melee then
			--[[ Back to whatever the key interrupted. The gun last in hand is the
			     fallback, for the same reason CycleWeapon uses it: coming off
			     anything else, that is almost always what you wanted. ]]
			target = if slotHolds(meleeReturn) then meleeReturn else held.gun
			meleeReturn = ""
		else
			meleeReturn = current
			target = Enums.Slot.Melee
		end
		askFor(target)
		return
	end

	if binding and binding.slot then
		--[[
			Re-selecting a consumable commits it — but only where the player has
			no better way to say so.

			On a controller and on a phone this is the only way to use an item at
			all: the D-pad is full and there is no room on screen for five more
			buttons. On a desktop there is a dedicated key, and adding a hidden
			second meaning to the number row would mean a player who double-tapped
			4 to make sure it registered had just burned their medkit. Same rule,
			applied only where it is the difference between usable and not.
		]]
		-- The upvalue, not getScheme(): same answer, and it does not depend on a
		-- method that is assigned further down the file than this closure.
		local pressAgain = scheme == Scheme.Gamepad or scheme == Scheme.Touch
		if pressAgain and CONSUMABLE_SLOTS[binding.slot] and selectedSlot() == binding.slot then
			--[[ A throwable goes down the THROW path, not the use path, because
			     only one of the two aims.

			     UseItem sends no origin and no direction, so ProjectileService
			     falls back to the server's view of the character — a level
			     LookVector. That is what a controller and a phone got for every
			     throw they have ever made: a bomb aimed at the floor in front of
			     them however far up or down the player was looking, while a
			     desktop player's G sent a camera ray. Both schemes now throw
			     where they are looking, which is also what the fire button does
			     on all three. ]]
			if binding.slot == Enums.Slot.Throwable then
				throwBomb()
			else
				useSlot(binding.slot)
			end
			--[[ The request for the slot, if this came before its answer, still stands:
			     forgotten here, the tile of the gun lit up again until the item came.
			     A third press uses it again, which the server refuses. ]]
			return
		end

		--[[
			Re-selecting the weapon you are already holding turns it over in your
			hands. The same press-again rule as the line above, on every scheme
			rather than only the cramped ones.

			The restriction above exists because re-pressing a consumable SPENDS
			it, so a desktop player double-tapping 4 to make sure it registered
			would have burned their medkit. Looking at a gun costs nothing and is
			cancelled by anything that matters, so there is no such trap here and
			no reason to hide it from the players with a keyboard.
		]]
		if WEAPON_SLOTS[binding.slot] and selectedSlot() == binding.slot then
			turnOver()
			return
		end

		askFor(binding.slot)
		return
	end

	--[[ JUMP, from the pad's button: a key's never gets here (the row is `pass`).
	     The press only starts the asking. stepThumbJump does it, every frame the
	     thumb is down. ]]
	if action == Action.Jump then
		jumpUntil = os.clock() + JUMP_ASKS
		return
	end

	if action == Action.NextWeapon or action == Action.PreviousWeapon then
		local target = weaponBeside(if action == Action.NextWeapon then 1 else -1)
		if not target then
			-- The only weapon there is, all the way round: the press-again rule.
			turnOver()
			return
		end
		-- Drawn over what is in hand now, as the melee key would have it.
		if target == Enums.Slot.Melee then
			meleeReturn = selectedSlot()
		end
		askFor(target)
		return
	end

	if action == Action.CycleWeapon or action == Action.LastWeapon then
		--[[ The other gun. From anything that is not a gun it lands on the one last
		     in hand: coming off a medkit that is what you want back. It was always
		     the primary, which was the wrong gun for anybody who had been using
		     the other. ]]
		local current = selectedSlot()
		local target = if current == Enums.Slot.Primary
			then Enums.Slot.Secondary
			elseif current == Enums.Slot.Secondary then Enums.Slot.Primary
			else held.gun
		if action == Action.LastWeapon then
			--[[ The weapon before this one; or, from an item, the one put away
			     for it. That is also right for a second press before the server
			     has answered the first: what is in hand is not yet what was
			     asked for. With nothing before this one, or its slot empty, the
			     swap above is the answer. ]]
			local last = if current == held.weapon then held.before else held.weapon
			if last ~= "" and slotHolds(last) then
				target = last
			end
			-- Drawn over what is in hand now, as the melee key would have it.
			if target == Enums.Slot.Melee then
				meleeReturn = current
			end
		end
		askFor(target)
		return
	end

	if action == Action.Heal then
		local uses = Registry.find("ItemUse")
		if uses then
			uses:press()
		end
		return
	end

	if action == Action.UseItem then
		--[[ Under a thumb a second press stops a medkit, because the button says STOP by
		     then (TouchController). A key and a mouse go on doing nothing: neither says
		     so anywhere, and both are pressed twice by habit. ]]
		local uses = if scheme == Scheme.Touch then Registry.find("ItemUse") else nil
		if uses and uses:stop() then
			return
		end
		--[[
			THE HEAL KEY MEANS HEAL.

			It used to send selectedSlot() and nothing else, which is the slot you
			are HOLDING — so pressing it with a rifle out sent "Primary", the
			server found no consumable in that slot and returned false, and
			absolutely nothing happened. No sound, no message, no heal. The only
			way to use a medkit was to press 4 first and then this, and a player
			who does not know that reasonably concludes the game will not let them
			heal at all.

			So the selected slot is honoured only when it is something this key
			could actually spend; otherwise it falls back to what the key is
			named after. Health before Pills, because a medkit is the deliberate
			choice and pills are the panic one — and because spending pills by
			accident while a medkit sits unused is the one wrong answer here.

			selectedSlot rather than activeSlot for the first test, still, and for
			the original reason: LA.ActiveSlot only moves once SwitchSlot has been
			to the server and back, so "4 then H" quickly enough would otherwise
			read the slot the player was on BEFORE they selected the kit.
		]]
		local slot = selectedSlot()
		if not CONSUMABLE_SLOTS[slot] or not slotHolds(slot) then
			if slotHolds(Enums.Slot.Health) then
				slot = Enums.Slot.Health
			elseif slotHolds(Enums.Slot.Pills) then
				slot = Enums.Slot.Pills
			end
		end
		-- A bomb in the hand goes the way of every other throw, which has an aim.
		if slot == Enums.Slot.Throwable and activeSlot() == slot then
			throwBomb()
		else
			useSlot(slot)
		end
	elseif action == Action.Throw then
		throwBomb()
	elseif action == Action.Backpack then
		--[[ Opens only. Closing is the panel's own business: this binding is
		     unbound for as long as the panel is up — every screen in the game
		     suppresses InputController while it holds the cursor — so a toggle
		     here would be a key that opens and then cannot close. ]]
		local backpack = Registry.find("BackpackController")
		if backpack and typeof(backpack.open) == "function" then
			pcall(backpack.open, backpack)
		end
	elseif action == Action.Requisitions then
		-- Opens only, for the same reason. See above.
		local requisitions = Registry.find("RequisitionController")
		if requisitions and typeof(requisitions.open) == "function" then
			pcall(requisitions.open, requisitions)
		end
		return
	elseif action == Action.Notes then
		-- Opens only, for the same reason. NotesController hears the key again itself.
		local notes = Registry.find("NotesController")
		if notes and typeof(notes.open) == "function" then
			pcall(notes.open, notes)
		end
		return
	elseif action == Action.PlayerList then
		-- From a controller only: its key is watched and never gets here. Opens it, and puts it away again.
		local people = Registry.find("PlayerListController")
		if people and typeof(people.toggle) == "function" then
			pcall(people.toggle, people)
		end
		return
	end

	--[[ The ability slots, matched on the verb's NAME rather than with a branch
	     each. A fourth slot is a key in ABILITY_KEYS and nothing here — and this
	     controller stays ignorant of what an ability is: it forwards a slot
	     number, and AbilityController decides whether that means "fire it" or
	     "start choosing a spot". ]]
	local slot = tonumber(string.match(action, "^Ability(%d+)$"))
	if slot then
		local abilities = Registry.find("AbilityController")
		if abilities and typeof(abilities.press) == "function" then
			pcall(abilities.press, abilities, slot)
		end
	end
end

--[[
	JUMP under a thumb, the way Roblox's own button does it: it asks for a jump in
	every frame the thumb is down, and the body jumps in the ones it can.

	── WHY EVERY FRAME, AND WHY AFTER ROBLOX'S ─────────────────────────────────
	Roblox's control script writes Humanoid.Jump in every frame, from its own keys
	and its own button. Ours it knows nothing about, and theirs is hidden
	(TouchController.suppressRobloxJump), so on a phone it writes false: a true set
	once, on the press, was gone before the body could read it. Written in the same
	frame just after that script it stands.

	It was ChangeState(Jumping) for a while, which nobody overwrites. But that is a
	push and not a wish: it had to be refused with no floor under the feet, so a tap
	in the air or on the edge of a step was thrown away, holding the button was one
	jump, and in water it was none.

	── AND NEVER TWICE ─────────────────────────────────────────────────────────
	The body answers only where it can jump: on a floor, a ladder, in water, in a
	seat. In the air it does nothing, however long the thumb stays down. A tap asks
	for JUMP_ASKS on its own, so one a moment too soon still counts as the feet
	land, and stops asking once it has been answered. Pinned, down or hanging the
	server has taken the jump away (SurvivorService), and there it does not ask.
]]
local function stepThumbJump()
	-- By a thumb. Roblox's own script answers a key.
	local held = down[Action.Jump] == true and scheme == Scheme.Touch
	if not held and os.clock() >= jumpUntil then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local power = if humanoid.UseJumpPower then humanoid.JumpPower else humanoid.JumpHeight
	if power <= 0 then
		-- But it lets go of a turret's seat, whatever happened to them in it.
		if humanoid.Sit then
			humanoid.Sit = false
		end
		return
	end
	if humanoid:GetState() == Enum.HumanoidStateType.Jumping then
		jumpUntil = 0
	end
	humanoid.Jump = true
end

-- ── binding ─────────────────────────────────────────────────────────────────

--[[
	Verbs the game is currently refusing by name, as opposed to `enabled`, which
	refuses all of them.

	One screen needs this: the pre-round requisition window. It is open while the
	team decides what to buy, and the whole point of that window is that nobody
	is under pressure — so a player should be able to walk to a gun and pick it
	up while reading, which switching the controller off entirely would prevent.
	What they must NOT be able to do is empty a magazine into the floor by
	clicking a BUY button, so the trigger is muted and movement is not.

	Checked in BOTH paths a verb can arrive by — the ContextActionService handler
	below and `raise`, which is how the touch pad's buttons get here. Muting one
	and not the other would leave a phone player firing from a screen a desktop
	player could not fire from.
]]
local muted: { [string]: boolean } = {}

local function handle(binding: Binding)
	return function(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult?
		if binding.pass then
			-- Observe only. Sinking this would break the verb we are observing.
			if state == Enum.UserInputState.Begin then
				setDown(binding.action, true)
			elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				setDown(binding.action, false)
			end
			return Enum.ContextActionResult.Pass
		end

		if not enabled then
			return Enum.ContextActionResult.Pass
		end
		--[[ Only the PRESS is refused while somebody is typing. The release used
		     to be refused too, so letting go of the trigger after opening chat
		     left the gun firing through the whole magazine. ]]
		if state == Enum.UserInputState.Begin and UserInputService:GetFocusedTextBox() ~= nil then
			return Enum.ContextActionResult.Pass
		end

		--[[ The right mouse button is also how Roblox's own camera is turned,
		     and its camera script ignores a press that was sunk. In first person
		     the mouse is locked and the button only ever means AIM. In
		     CameraMode.Classic it is how a mouse player looks round: dead and
		     watching a teammate, sitting in a turret, playing an infected in
		     VERSUS, or walking about with REQUISITIONS open before a round. Sunk
		     there, the picture stood still and a turret kept pointing one way. ]]
		local turnsCamera = _input
			and _input.UserInputType == Enum.UserInputType.MouseButton2
			and player.CameraMode == Enum.CameraMode.Classic

		--[[ A muted verb still gets its RELEASE. Swallowing that would strand
		     whatever the press started — the same way the gamepad ability layer
		     used to strand a crouch — so only the Begin edge is refused. ]]
		if muted[binding.action] and state == Enum.UserInputState.Begin then
			return if turnsCamera then Enum.ContextActionResult.Pass else Enum.ContextActionResult.Sink
		end

		if state == Enum.UserInputState.Begin then
			setDown(binding.action, true)
			forward(binding.action)
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			setDown(binding.action, false)
		end
		--[[ The pad's View button is shared: the walrus's Special reads it, and
		     a tap of it opens the pause menu. Sinking it marked every press as
		     handled, PauseController ignores handled input, and a controller
		     player had no way into the pause menu at all. ]]
		if _input and _input.KeyCode == Enum.KeyCode.ButtonSelect then
			return Enum.ContextActionResult.Pass
		end
		return if turnsCamera then Enum.ContextActionResult.Pass else Enum.ContextActionResult.Sink
	end
end

--[[ `false` for the touch-button argument, always. ContextActionService draws
     its own round grey buttons at fixed pixel offsets from the bottom-right
     corner — which is exactly where the ammo counter and the hotbar live, so
     they landed on top of the HUD, and they ignore the theme and the viewport
     scale besides. TouchController draws the pad instead and calls raise(). ]]
local function bind(binding: Binding)
	-- One with no key is only ever raised.
	if #binding.keys == 0 then
		return
	end
	ContextActionService:BindActionAtPriority(
		PREFIX .. binding.action,
		handle(binding),
		false,
		PRIORITY,
		table.unpack(binding.keys)
	)
end

local function unbind(binding: Binding)
	if #binding.keys > 0 then
		ContextActionService:UnbindAction(PREFIX .. binding.action)
	end
end

-- ── the gamepad ability layer ───────────────────────────────────────────────

--[[
	Abilities on a controller, without taking a button from anything.

	Every gamepad input this game has is spoken for — both triggers, both
	bumpers, four face buttons, both stick clicks, four D-pad directions — and
	Start belongs to Roblox. So abilities get a LAYER instead: hold the view
	button and the face buttons become ability slots for as long as you hold it.

	── WHY THE VIEW BUTTON IS THE ONE THAT CAN AFFORD IT ───────────────────────
	Making a button a modifier means its own verb can no longer fire on press —
	it has to wait for the release to find out whether you were holding it. For
	SHOVE or the next weapon that is unacceptable: both are pressed in a panic and a
	fifth of a second of latency is a death. The view button opens the PAUSE MENU, which is
	the one thing on the pad where nobody can feel a delay, so it is the only
	honest donor.

	A tap still opens the pause menu, on release. A hold opens the layer and
	suppresses the tap, whether or not an ability was actually chosen — a player
	who held it, looked at their cards and let go had decided not to, and
	throwing a pause menu at them for that would be worse than doing nothing.

	── AND THE FACE BUTTONS ARE SUNK, NOT SHARED ───────────────────────────────
	These bind at a HIGHER ContextActionService priority than the ordinary
	keymap and return Pass while the layer is closed, so ButtonX is still USE and
	ButtonY is still reload for the whole time nobody is holding view. The instant
	the layer opens they return Sink, so holding view and pressing X fires an
	ability WITHOUT also picking up whatever you were standing over.
]]
local LAYER_KEY = Enum.KeyCode.ButtonSelect
local LAYER_FACE_KEYS = {
	Enum.KeyCode.ButtonX,
	Enum.KeyCode.ButtonY,
	Enum.KeyCode.ButtonA,
	Enum.KeyCode.ButtonB,
}

--[[ And ▲ for the papers the team has read (Action.Notes), by the same rule: pills
     without the view button, and never both. Not a face button, because all four of
     those are ability slots the day MaxSlots says so. ]]
local LAYER_NOTES_KEY = Enum.KeyCode.DPadUp
-- Its latch in sunkFace, whose other keys are the ability slots.
local NOTES_LATCH = 0

-- And ▼ for who is here (Action.PlayerList), a medkit without the view button.
local LAYER_LIST_KEY = Enum.KeyCode.DPadDown
local LIST_LATCH = -1

--[[ Above the ordinary bindings so the face buttons are seen first, and by
     enough that a future layer could sit between them. ]]
local LAYER_PRIORITY = PRIORITY + 100

--[[ How long the view button has to be down before it counts as a hold rather
     than a tap. Short enough that the layer feels instant, long enough that a
     deliberate tap on the pause menu is never mistaken for one. ]]
local LAYER_HOLD = 0.18

local layer = {
	down = false,
	downAt = 0,
	--[[ Set when the layer has done anything at all — opened, or fired — so the
	     release knows not to also open the pause menu. ]]
	consumed = false,
}

--[[ Which face buttons were sunk on their way DOWN, so their release can be
     answered the same way. See bindAbilityLayer: the layer can open or shut
     between the two edges, and a release answered differently from its press
     strands the action underneath it. ]]
local sunkFace: { [number]: boolean } = {}

--[[ Whether the modifier is being held long enough to count. Read on the face
     button PRESS rather than latched at the layer, so a press in the first
     fraction of a second still falls through to reload rather than being eaten
     by a layer the player has not opened yet. ]]
local function layerOpen(): boolean
	return layer.down and (os.clock() - layer.downAt) >= LAYER_HOLD
end

--[[
	True when the view button's release should be swallowed rather than opening
	the pause menu. PauseController asks this instead of opening on the PRESS,
	which is the whole of the coordination between the two.
]]
function InputController:consumedLayerTap(): boolean
	return layer.consumed
end

function InputController:isAbilityLayerOpen(): boolean
	return layerOpen()
end

--[[ One button of the layer: `action` while the view button is held, and what it always was otherwise. `always` for one
     that is heard while a screen has the controls as well. ]]
local function bindLayered(name: string, latch: number, key: Enum.KeyCode, action: string, always: boolean?)
	ContextActionService:BindActionAtPriority(
		PREFIX .. name,
		function(_: string, state: Enum.UserInputState): Enum.ContextActionResult?
			if state == Enum.UserInputState.Begin then
				--[[ Pass while the layer is shut, which is almost always. This
				     is what keeps ButtonX as USE and ButtonY as reload for every
				     player who never holds the view button. ]]
				if not layerOpen() then
					return Enum.ContextActionResult.Pass
				end
				--[[ LATCHED, and this is the whole reason the branch is on the
				     edge rather than on layerOpen() every time.

				     The layer can open or shut between a button going down and
				     coming back up, and re-asking would then answer the release
				     differently from the press. Both directions broke
				     something real: hold ButtonB to crouch, then hold view, and
				     the release was swallowed by a layer that was shut when the
				     press went through — leaving the player crouched at nine
				     studs a second with nothing holding the key. The same on
				     the USE button left a revive begun and never cancelled.

				     Whatever the press was answered with, the release gets the
				     same answer. ]]
				sunkFace[latch] = true
				layer.consumed = true
				if (enabled or always) and UserInputService:GetFocusedTextBox() == nil then
					forward(action)
				end
				return Enum.ContextActionResult.Sink
			end

			--[[ End and Cancel both settle the latch, so a button the game
			     never saw released — focus lost, controller unplugged — does
			     not leave it set for the next press. ]]
			if sunkFace[latch] then
				sunkFace[latch] = nil
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end,
		false,
		LAYER_PRIORITY,
		key
	)
end

local function bindAbilityLayer()
	ContextActionService:BindActionAtPriority(
		PREFIX .. "AbilityLayer",
		function(_name: string, state: Enum.UserInputState): Enum.ContextActionResult?
			if state == Enum.UserInputState.Begin then
				layer.down = true
				layer.downAt = os.clock()
				layer.consumed = false
			elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				--[[ A hold is consumed whether or not an ability was chosen. See
				     the header: letting go without picking one is a decision, and
				     answering it with a pause menu is the wrong answer. ]]
				if layerOpen() then
					layer.consumed = true
				end
				layer.down = false
			end
			--[[ Passed, always. PauseController still needs to see this button —
			     it is what opens the pause menu on a tap — and sinking it here
			     would leave a controller with no way into the menu at all. ]]
			return Enum.ContextActionResult.Pass
		end,
		false,
		LAYER_PRIORITY,
		LAYER_KEY
	)

	for index = 1, math.min(AbilityConfig.MaxSlots, #LAYER_FACE_KEYS) do
		bindLayered("AbilityFace" .. index, index, LAYER_FACE_KEYS[index], "Ability" .. index)
	end
	bindLayered("LayerNotes", NOTES_LATCH, LAYER_NOTES_KEY, Action.Notes)
	if PlayerListConfig.Enabled then
		bindLayered("LayerList", LIST_LATCH, LAYER_LIST_KEY, Action.PlayerList, true)
	end
end

local function unbindAbilityLayer()
	ContextActionService:UnbindAction(PREFIX .. "AbilityLayer")
	for index = 1, #LAYER_FACE_KEYS do
		ContextActionService:UnbindAction(PREFIX .. "AbilityFace" .. index)
	end
	ContextActionService:UnbindAction(PREFIX .. "LayerNotes")
	ContextActionService:UnbindAction(PREFIX .. "LayerList")
	--[[ Unbinding cancels nothing, so a button held through a scheme change
	     never delivers its release edge. Cleared here or the latch would answer
	     the NEXT press's release with the last one's decision. ]]
	table.clear(sunkFace)
	layer.down = false
	layer.consumed = false
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[
	Swaps the inputs behind one verb at runtime. `keys` is a list of KeyCode or
	UserInputType, exactly as the BINDINGS rows are written, so an options menu
	only ever has to hand back the same shape it read.
]]
function InputController:rebind(action: string, keys: { any }): boolean
	local binding = bindingFor[action]
	if not binding or #keys == 0 then
		return false
	end
	unbind(binding)
	binding.keys = keys
	setDown(action, false)
	bind(binding)
	return true
end

--[[ Puts one verb back on every key it shipped with, for RESET DEFAULTS. CROUCH has
     two on a keyboard, and a row takes one, so no row could give them both back. ]]
function InputController:restoreKeys(action: string): boolean
	local keys = shippedKeys[action]
	return keys ~= nil and self:rebind(action, keys)
end

--[[ The slot the player has asked for and the server has not answered for yet, or
     nil. Whoever draws which slot is chosen draws this one, from slotAsked until the
     answer or slotDropped: one that waits a round trip feels like a button that did
     not take, and with a bumper the next press counts on from it. ]]
function InputController:getAskedSlot(): string?
	return askedSlot()
end

--[[ And everything before it that has had no answer either, oldest first. For whoever
     draws the hands, which are not always at the last of them: a gun and then a medkit,
     asked for inside one round trip, is that gun until the kit is there. ]]
function InputController:getUnanswered(): { string }
	return if os.clock() - lastSelect.at < SELECT_MEMORY then unanswered else {}
end

--[[ The live keymap, for a rebinding UI to render. Rows are the live tables —
     edit them through :rebind, not by hand, or the CAS binding goes stale. ]]
function InputController:getBindings(): { Binding }
	return BINDINGS
end

--[[
	Expresses a verb from something that is not a key.

	An on-screen button is a GuiButton, not a bound input, so it cannot reach the
	ContextActionService handler that everything else goes through; nor can the
	mouse wheel, which is a turn and not a press. Routing them here rather than
	letting the touch layer fire remotes itself keeps ONE definition of what a
	verb costs — the disabled check, the held-state bookkeeping and the forward
	are the same code for a finger as for a trigger.

	Returns false when the verb was refused, so a button can decline to light up.
]]
function InputController:raise(action: string, isDown: boolean): boolean
	if not bindingFor[action] then
		return false
	end
	if isDown and (not enabled or muted[action] or UserInputService:GetFocusedTextBox() ~= nil) then
		return false
	end
	setDown(action, isDown, scheme == Scheme.Touch)
	if isDown then
		forward(action)
	end
	return true
end

--[[ Which input the player is using right now: one of InputController.Scheme.
     Anything drawing a key glyph or sizing a tap target reads this and listens
     to schemeChanged. ]]
function InputController:getScheme(): string
	return scheme
end

--[[ True on a phone or tablet, as distinct from a desktop that merely has a
     touchscreen. The distinction matters because only the former needs the
     on-screen pad. ]]
function InputController:isTouchScheme(): boolean
	return scheme == Scheme.Touch
end

--[[
	Suspends every gameplay binding, releasing anything held first. A menu that
	opens while the trigger is down must not leave WeaponController firing into
	the pause screen, which is what the explicit release below is for.
]]
function InputController:setEnabled(value: boolean)
	if enabled == value then
		return
	end
	enabled = value
	if not enabled then
		jumpUntil = 0
		for action, isDown in down do
			if isDown then
				setDown(action, false)
			end
		end
		--[[ And crouch specifically, which the loop above cannot reach in toggle
		     mode: the key was tapped and released long ago, so nothing is `down`
		     while the player is very much still crouched. Without this, opening
		     the scoreboard with toggle crouch on left them stuck at eight studs a
		     second — the exact bug the synthesised release exists to prevent,
		     walking back in through the new door.

		     Toggle mode ONLY. In hold mode the loop above already fired the
		     release, and the attribute it would be tested against has not made the
		     round trip yet — so this fired a second, identical remote every time a
		     menu opened while crouched. ]]
		if crouchToggle and isCrouching() then
			Remotes.Event.SetCrouchState:FireServer(false)
		end
	end
end

--[[ Set from the settings panel. Standing up on the way through: flipping the
     rule while crouched would otherwise leave a held-mode player crouched with
     nothing holding the key, and the release edge that would have freed them
     already happened. ]]
--[[
	Re-states what this client is asking for, whenever the rule underneath it
	changes: at start-up, when the scheme moves, and when the toggle setting does.

	TOUCH ALWAYS SPRINTS. The pad is eight buttons wide on a five-inch screen and
	there is no room for a ninth, so a phone keeps the behaviour the whole game
	had before sprint became a key. That is not a concession — it is the reason
	the server's default is true: nobody loses a control they had.

	Hold mode restates from the key, because the default is true and a desktop
	player who has not touched Shift should be walking. Toggle mode is left alone:
	it is a choice the player made and re-asserting it would undo it.
]]
local function assertSprintWish()
	if scheme == Scheme.Touch then
		setSprintWish(true)
	elseif not sprintToggle then
		setSprintWish(down[Action.Sprint] == true)
	end
end

--[[ Set from the settings panel. Re-states the wish, because the meaning of the
     key just changed under the player's hand. ]]
function InputController:setSprintToggle(value: boolean)
	if sprintToggle == value then
		return
	end
	sprintToggle = value == true
	assertSprintWish()
end

--[[ Whether the player is asking to run, as the server was last told: the key held down, or
     tapped on with TOGGLE SPRINT. By the time a press of SPRINT is heard it is counted in. ]]
function InputController:wantsSprint(): boolean
	return sprintWish
end

function InputController:setCrouchToggle(value: boolean)
	if crouchToggle == value then
		return
	end
	crouchToggle = value == true
	if isCrouching() then
		Remotes.Event.SetCrouchState:FireServer(false)
	end
end

function InputController:isEnabled(): boolean
	return enabled
end

--[[ Whether a press of `action` would be taken right now: no screen has the controls, and
     nobody is typing. For a press that is kept for a moment (WeaponController's trigger),
     which must be forgotten when one like it would not have been heard. ]]
function InputController:hears(action: string): boolean
	return enabled
		and not muted[action]
		and not GuiService.MenuIsOpen
		and UserInputService:GetFocusedTextBox() == nil
end

--[[
	Refuses a named set of verbs while leaving the rest alone.

	`actions` REPLACES the muted set rather than adding to it, so a screen that
	closes without cleaning up cannot leave the trigger dead for the rest of the
	round — passing nil or an empty list is how everything comes back, and that
	is the only call a caller has to remember.

	Anything already held goes down cleanly on the way in. A verb muted while its
	key is still pressed would otherwise never see its release.
]]
function InputController:setMuted(actions: { string }?)
	table.clear(muted)
	if actions then
		for _, action in actions do
			muted[action] = true
			if down[action] then
				setDown(action, false)
			end
		end
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function InputController:init()
	for _, binding in BINDINGS do
		bind(binding)
	end
	--[[ After the ordinary keymap, though the priority is what actually decides
	     the order — see LAYER_PRIORITY. Bound unconditionally rather than only on
	     a gamepad: a player who picks a controller up mid-round should find it
	     already working, and the layer costs nothing while the view button is
	     not being held. ]]
	bindAbilityLayer()
	trove:add(function()
		for _, binding in BINDINGS do
			unbind(binding)
		end
		unbindAbilityLayer()
	end)
end

--[[ A turn of the mouse wheel this soon after the last one is the same flick:
     one flick is several notches, and a trackpad or a free-spinning wheel sends
     dozens. ]]
local WHEEL_FLICK = 0.15
--[[ And this long after a shove it is the shove's own. SHOVE is a press of this
     same wheel, and pressing one, or letting it go, often turns it a notch. ]]
local WHEEL_QUIET = 0.4
--[[ A free-spinning wheel slows down by itself, and each notch then takes longer
     than the one before it, the very last up to 2.4 times as long. They still
     belong to the flick: one turn of such a wheel used to end in a swap for every
     slow notch it had left. A whole second later is a new flick all the same. ]]
local WHEEL_RUNDOWN = 2.5
local WHEEL_RUNDOWN_MAX = 1
--[[ The notch can come first, as the finger lands and before the button goes, so a
     flick waits this long for a shove before it is a swap. Taken at once, a shove
     in a panic changed the gun as well. ]]
local WHEEL_SETTLE = 0.08

function InputController:start()
	--[[
		A window that loses focus mid-firefight keeps its Begin but never delivers
		the End, so the player alt-tabs back into a gun that is still shooting.
		Releasing everything on focus loss is the entire fix.
	]]
	trove:connect(UserInputService.WindowFocusReleased, function()
		for action, isDown in down do
			if isDown then
				setDown(action, false)
			end
		end
	end)
	-- And when a text box takes the keyboard, for the same reason.
	trove:connect(UserInputService.TextBoxFocused, function()
		for action, isDown in down do
			if isDown then
				setDown(action, false)
			end
		end
	end)

	--[[ The scheme follows the player's last deliberate press. LastInputTypeChanged
	     rather than polling: it fires exactly when the answer changes, and the
	     answer changes about as often as somebody puts a controller down. ]]
	setScheme(initialScheme())
	--[[ And say what we want out of sprint, now that the scheme is known. Without
	     this a desktop player spawns sprinting — the server default is true, and
	     in hold mode nothing would contradict it until the first press. ]]
	assertSprintWish()
	trove:connect(UserInputService.LastInputTypeChanged, function(inputType: Enum.UserInputType)
		local implied = schemeFor(inputType)
		if implied then
			setScheme(implied)
			--[[ A player who picks up a controller or puts down a phone changes
			     which rule applies to them mid-round. ]]
			assertSprintWish()
		end
	end)

	-- One past the step Roblox's own control script writes the jump in.
	RunService:BindToRenderStep(JUMP_NAME, Enum.RenderPriority.Input.Value + 1, stepThumbJump)
	trove:add(function()
		RunService:UnbindFromRenderStep(JUMP_NAME)
	end)

	noteSlot()
	trove:connect(player:GetAttributeChangedSignal(Attributes.Loadout.ActiveSlot), noteSlot)
	-- Down with a request still on its way: the floor has the pistol, whatever was asked for.
	trove:connect(player:GetAttributeChangedSignal(Attributes.Player.State), function()
		if slotsLocked() then
			dropAsked()
		end
	end)

	--[[
		The mouse wheel swaps the two guns, whichever way it is turned: one flick,
		one swap.

		Only while the camera is locked in the player's own eyes. Everywhere else
		the wheel already has a job. With a screen open it scrolls the screen, and
		dead and watching a teammate, or behind a turret, it moves the camera in
		and out; CameraMode.Classic is all three (FreeCursor and CameraController).
		Roblox's own menu leaves the mode alone, so it is asked about by name.
	]]
	local wheelAt, wheelGap, wheelQuiet = 0, 0, 0
	local function shoved()
		wheelQuiet = os.clock() + WHEEL_QUIET
	end
	trove:add(InputController:onBegan(Action.Shove):connect(shoved))
	trove:add(InputController:onEnded(Action.Shove):connect(shoved))
	local function wheelBusy(): boolean
		return down[Action.Shove]
			or os.clock() < wheelQuiet
			or GuiService.MenuIsOpen
			or player.CameraMode == Enum.CameraMode.Classic
	end
	trove:connect(UserInputService.InputChanged, function(input: InputObject, processed: boolean)
		if input.UserInputType ~= Enum.UserInputType.MouseWheel then
			return
		end
		local now = os.clock()
		local gap = now - wheelAt
		local sameFlick = gap < math.max(WHEEL_FLICK, math.min(wheelGap * WHEEL_RUNDOWN, WHEEL_RUNDOWN_MAX))
		wheelAt = now
		wheelGap = if sameFlick then gap else 0
		if sameFlick or processed or wheelBusy() then
			return
		end
		task.delay(WHEEL_SETTLE, function()
			if not wheelBusy() then
				InputController:raise(Action.CycleWeapon, true)
				InputController:raise(Action.CycleWeapon, false)
			end
		end)
	end)
end

function InputController:destroy()
	trove:destroy()
end

Registry.register("InputController", InputController)

return InputController
