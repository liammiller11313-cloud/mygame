--!nonstrict
--[[
	SettingsController — the options panel, and the only owner of a player's
	preferences.

	One panel, reachable from both places a player might want it: the main menu
	before a round, and over the top of a live one. Same screen, same store, same
	code — a second in-game options screen that drifted from the menu's would be
	two answers to "what is my sensitivity".

	── WHAT LIVES WHERE ────────────────────────────────────────────────────────
	Shared/Config/SettingsConfig declares WHAT the options are: their names,
	kinds, ranges and defaults. This file decides how they are drawn, where they
	are stored, and what applying one means. Adding an option is a change to that
	file only — a new row appears here with no UI work, because nothing below
	names a specific setting except `applySetting`, which is the one place that
	has to know what a value MEANS.

	── APPLYING ────────────────────────────────────────────────────────────────
	Every value is pushed at whatever owns it through `callController`, so a
	client missing its gore controller still gets a working options screen. Every
	setting is applied once at start as well as on change, which is what makes a
	preference restored from a previous server take effect before the first shot
	rather than the first time the panel is opened.

	── HOW IT IS REACHED ───────────────────────────────────────────────────────
	From the main menu's SETTINGS entry, from the pause menu, and from `O` on a
	keyboard. It used to draw its own button in the top-right corner on phones;
	PauseController owns that corner now and settings is one press inside it, so
	there is one button there rather than two fighting over it. Not from any of
	them while the escape cutscene is playing: see cutsceneRunning.

	── PERSONAL DIFFICULTY ─────────────────────────────────────────────────────
	The one setting the server acts on; the rest it only keeps. The client says
	what it wants; the server validates it against the same SettingsConfig table
	and applies it to damage arriving at that player and nothing else. It cannot
	make anybody stronger — see SettingsConfig's header.

	── FROM ONE VISIT TO THE NEXT ──────────────────────────────────────────────
	A choice is carried from server to server by this client itself, and kept for
	the next evening by the server's SettingsStore, which is asked for it at start.
	Nothing waits for that answer: until it comes, and if it never does, the
	defaults or what a teleport brought are in force. When it comes it fills in
	only what has not been decided since, because what a player has just changed,
	or changed on the server before this one, is newer than anything written down.
	See `decided`. What they have been taught is put together with it instead, and
	never replaced: see addMark.

	── REBINDING ───────────────────────────────────────────────────────────────
	A keybind row captures the next input and hands it to InputController:rebind,
	preserving the keys of the OTHER families: rebinding RELOAD to T must not
	silently take the gamepad's Y button away from it. A key already spoken for
	is refused with the name of the verb that owns it rather than being stolen,
	because stealing it can leave that verb with nothing bound to it at all. So is
	a key that walking, the chat, the pause menu or this screen needs. RESET
	DEFAULTS puts every verb back on the keys it shipped with.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local FeedbackConfig = require(Shared.Config.FeedbackConfig)
local GoreConfig = require(Shared.Config.GoreConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local SettingsConfig = require(Shared.Config.SettingsConfig)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.GamepadFocus)
local Glyph = require(script.Parent.Glyph)
local KillTally = require(script.Parent.KillTally)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TabKeys = require(script.Parent.TabKeys)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)
local FreeCursor = require(script.Parent.FreeCursor)
local Rumble = require(script.Parent.Parent.Effects.Rumble)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local player = Players.LocalPlayer

-- ── layout, in reference pixels ─────────────────────────────────────────────
--[[ The only number that is this panel's own: how wide a label-and-control row
     wants to be. Everything else — header, tabs, footer, scrim, rows — is
     UITheme.Panel, shared with the shop and the loadout screen. This panel used
     to be six pixels shorter in the header and four in the footer than those
     two, which nobody could name and everybody could feel. ]]
local PANEL_WIDTH = 620

local HEADER_HEIGHT = PANEL.HeaderHeight
local TAB_HEIGHT = if UserInputService.TouchEnabled then PANEL.TabHeightTouch else PANEL.TabHeight
local FOOTER_HEIGHT = PANEL.FooterHeight
-- How far a finger reaches past a tab (Widgets.reach): to the first row, and into the header.
local TAB_DOWN = 7
local TAB_UP = if UserInputService.TouchEnabled then math.max(PANEL.Thumb - TAB_HEIGHT - TAB_DOWN, 0) else 0

local ROW_HEIGHT = PANEL.RowHeight
local ROW_HEIGHT_TOUCH = PANEL.RowHeightTouch

local STEP_BUTTON = 30
local STEP_GAP = LAYOUT.ElementGap
--[[ Under a thumb a step button is the whole height of its row, wider than a
     mouse's and further from the other: 36 points across and 5 apart, as they
     were on a tablet, was a pair nobody could be sure of hitting one of. What is
     drawn stops short of the row's edges, or the minus and the plus of four
     sliders in a row would run together into two tall bars.

     A phone held upright has a narrower panel than this was drawn for, and there
     the width goes back to the words beside the buttons, which need it. ]]
local STEP_WIDTH_TOUCH = 52
local STEP_WIDTH_NARROW = 40
local STEP_GAP_TOUCH = LAYOUT.ElementGap * 2
local STEP_PLATE_INSET = 7
-- And this far past its plate, into the space between the two.
local STEP_REACH = 2
-- What is left beside them for the number.
local VALUE_WIDTH = 70

--[[ A row runs from one side of the panel to the scroll bar, which stands clear of the
     panel's line, and its plate from the first of the title's letters to the last of
     CLOSE's. Its words start this far in from the ends of the row. ]]
local ROW_LEFT = LAYOUT.PanelPadding * 2
local PLATE_RIGHT = LAYOUT.PanelPadding - PANEL.ScrollBarWidth - LAYOUT.ElementGap
local ROW_RIGHT = PLATE_RIGHT + LAYOUT.PanelPadding
-- A slider's bar, and the room OFF takes to the right of its switch.
local BAR_HEIGHT = LAYOUT.BorderThickness * 2
local WORD_WIDTH = 34

-- Where the rows begin, under the tabs.
local LIST_TOP = HEADER_HEIGHT + TAB_HEIGHT + 6
--[[ How tall the crosshair's picture is. Two rows of a list, near enough. ]]
local PREVIEW_HEIGHT = 96

--[[ How many presses it takes to cross a slider end to end, for a row that does
     not name its own step. Twenty is fine enough that nobody feels the steps and
     coarse enough that a volume can be set with a thumb in about a second. ]]
local SLIDER_STEPS = 20

--[[ A step button held down goes on stepping: after HOLD_AFTER, long enough that
     a slow press is still one step, and then every HOLD_EVERY, which crosses most
     sliders in under two seconds and can still be let go of on the number that
     was wanted. ]]
local HOLD_AFTER = 0.35
local HOLD_EVERY = 0.08
--[[ Letting go of a button that has been stepping by itself is not one press
     more. The press arrives as the finger lifts, in the same frame or the next. ]]
local HOLD_SETTLES = 0.2

--[[ How long after the player picks up another input before the rows are drawn
     again for it. The press that made the change landed on one of the rows, and
     a row that is taken away under a finger never hears it lift. ]]
local SCHEME_SETTLES = 0.3

-- How long a refusal or a hint stays in a row before the row goes back to
-- showing its value.
local FLASH_SECONDS = 1.6

-- How long RESET DEFAULTS waits for its second press, and what it says at rest.
local RESET_ASKS = 3
local RESET_TEXT = "RESET DEFAULTS"

--[[ Inputs arriving within this long of a capture starting are the CLICK that
     started it, not the key being bound. Without it, opening the capture with
     the mouse instantly binds mouse 1. ]]
local CAPTURE_GRACE = 0.2

--[[ Between two tables sent to be kept. The first change goes at once and the rest
     of a run of them together, so a slider held down is two messages. What is still
     waiting as the screen closes goes then: see sendChoices. ]]
local KEEP_GAP = 2.5

local SETTING_PREFIX = "FL_Setting_"

--[[ What RESET DEFAULTS saves as REDUCE MOTION's answer: anything but a
     boolean, which init reads as "nothing saved" and seeds from Roblox's own
     switch again. A string rather than nil, because the teleport store takes
     any string — keybinds are saved as their names — and whether it takes nil
     or throws, inside the pcall, leaving the old false where it was, is not a
     thing to find out on a player's machine. ]]
local FOLLOWS_ROBLOX = "roblox"

local SettingsController = {}

--[[ Fires (key, value) after a setting is applied, and stored — all but REDUCE
     MOTION following Roblox's switch, which is applied and never stored. For
     anything that wants to react to a preference without polling this table. ]]
SettingsController.changed = Signal.new()

local trove = Trove.new()

--[[ The rows are torn down and rebuilt every time a tab is picked or the panel
     is reopened, so their connections cannot go in the trove above — fifty
     openings would leave fifty generations of dead handlers in it. This one is
     cleaned on every render. ]]
local rowTrove = Trove.new()

local gui: ScreenGui
local panel: Frame
local tabHolder: Frame
local list: ScrollingFrame
local hint: TextLabel

local tabs: { any } = {}
local rows: { any } = {}
local firstRowButton: TextButton? = nil

local values: { [string]: any } = SettingsConfig.defaults()

--[[ The settings whose value here is newer than anything SettingsStore can have:
     the player has changed them on this server, or on one they came from. ]]
local decided: { [string]: boolean } = {}

local state = {
	open = false,
	category = SettingsConfig.Categories[1],
	--[[ Whether WE took the game over. False when the menu is already up, which
	     has done it already — restoring from both would hand the player back a
	     camera the menu still wants suppressed. ]]
	suppressed = false,
	--[[ The keybind row waiting for an input, and when it started waiting. ]]
	capturing = nil :: any,
	captureAt = 0,
	-- When a waiting row last took a press, by os.clock(): the way back hears that press too.
	heardAt = -math.huge,
	--[[ REDUCE MOTION has no saved answer and follows Roblox's own switch. Set
	     by init and by RESET DEFAULTS, cleared by the row's first change. ]]
	followsRoblox = false,
	--[[ The way of playing the rows on screen were drawn for. ]]
	drawnFor = "",
	--[[ The press holding a step button down, or nil, and where the list was when
	     it began. And when a held button last stepped. See beginHold. ]]
	holding = nil :: any,
	heldStepAt = -math.huge,
	--[[ The server has said what was kept last time, so what is chosen now will be
	     kept as well. And the table on its way, if one is waiting for its turn. ]]
	kept = false,
	keepQueued = false,
	keptAt = -math.huge,
}

local restore = {
	--[[ Owned here, written by FreeCursor. These screens nest — this one can open
	     over a live round and the settings panel opens over this one — so a shared
	     slot would have the inner screen hand back the outer screen's camera. ]]
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ Calls a method on another controller if it exists, without caring whether it
     does. Every setting is presentation: a client missing its music controller
     must still be able to change its sensitivity. ]]
local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

--[[ How the player is playing right now, by InputController's names. A client
     with no input controller has a keyboard's rows, which is every row there is
     but a thumb's. ]]
local function currentScheme(): string
	local input = Registry.find("InputController")
	if input and typeof(input.getScheme) == "function" then
		local ok, scheme = pcall(input.getScheme, input)
		if ok and typeof(scheme) == "string" then
			return scheme
		end
	end
	return "Desktop"
end

local function isTouch(): boolean
	return currentScheme() == "Touch"
end

local function rowHeight(definition: any): number
	if definition.kind == "preview" then
		return PREVIEW_HEIGHT
	end
	return if isTouch() then ROW_HEIGHT_TOUCH else ROW_HEIGHT
end

--[[ What a tab lists: the rows that mean something for the way the player is
     playing. The one place that asks, so what is drawn and what the panel makes
     room for are the same rows. ]]
local function rowsOf(category: string): ({ any }, number)
	local definitions = {}
	local height = 0
	for _, definition in SettingsConfig.inCategory(category, currentScheme()) do
		if not definition.motor or Rumble.canBuzz() then
			table.insert(definitions, definition)
			height += rowHeight(definition)
		end
	end
	return definitions, height
end

--[[ The tallest category, which is what the panel sizes itself to hold, so it
     does not change size from one tab to the next. ]]
local function tallestCategory(): number
	local most = 0
	for _, category in SettingsConfig.Categories do
		local _, height = rowsOf(category)
		most = math.max(most, height)
	end
	return most
end

--[[
	Fits the panel to the screen it is actually on, in both directions.

	WIDTH: everything inside is laid out in reference pixels and ScaleLayer keeps
	those honest, but the layer's width in reference pixels varies with the
	ASPECT RATIO — the scale factor comes from height alone. A phone held upright
	is about 500 reference pixels across, and a panel fixed at 620 would hang off
	both edges of it. So the width is the smaller of the design width and what
	the screen actually has.

	HEIGHT: as much of the screen as it needs and no more. A fraction of the
	viewport alone gives a 620-by-1344 column on a 4K display — eleven rows of
	content in a panel with room for twenty-seven — so the fraction is a ceiling
	rather than the answer, and the longest category is the other one.
]]
local function refreshPanelSize()
	if not panel then
		return
	end
	local camera = Workspace.CurrentCamera
	local factor = ScaleLayer.getFactor()
	local viewport = if camera and factor > 0 then camera.ViewportSize / factor else nil

	local availableWidth = if viewport then viewport.X else PANEL_WIDTH
	local width = math.min(PANEL_WIDTH, math.max(availableWidth - LAYOUT.ScreenMargin * 2, 240))

	local chrome = HEADER_HEIGHT + TAB_HEIGHT + FOOTER_HEIGHT + 8
	local wanted = chrome + tallestCategory()
	local ceiling = if viewport then viewport.Y * PANEL.HeightScale else wanted

	panel.Size = UDim2.fromOffset(width, math.min(wanted, ceiling))
end

-- ── persistence ─────────────────────────────────────────────────────────────

--[[
	From one server to the next, with no server round trip.

	TeleportService's teleport settings are client-side and survive a teleport,
	and this game moves players between servers to fill a round: a sensitivity
	that reset every time the matchmaker did its job would read as the game
	forgetting. They are there before the first frame, and they are newer than
	anything a data store has, because the server being left is still writing
	that down.

	They end when the game is closed. The visit after that is SettingsStore's.
	Every touch is wrapped because the API throws rather than returning nil in
	contexts where it is unavailable; the in-memory table is the real store
	either way.
]]
local function loadSetting(key: string): any
	local ok, value = pcall(TeleportService.GetTeleportSetting, TeleportService, SETTING_PREFIX .. key)
	return if ok then value else nil
end

local function saveSetting(key: string, value: any)
	pcall(TeleportService.SetTeleportSetting, TeleportService, SETTING_PREFIX .. key, value)
end

-- ── keys, as text and back ──────────────────────────────────────────────────

--[[
	Which INPUT DEVICE a key belongs to.

	Rebinding replaces the keys of one family and leaves the others alone, which
	is what stops a keyboard player retyping RELOAD from taking the gamepad's X
	button away from it. Three families, because that is how many kinds of thing
	a row can hold.
]]
local function keyFamily(key: any): string
	if typeof(key) == "EnumItem" and key.EnumType == Enum.UserInputType then
		return "pointer"
	end
	local name = if typeof(key) == "EnumItem" then key.Name else ""
	if
		string.sub(name, 1, 6) == "Button"
		or string.sub(name, 1, 4) == "DPad"
		or string.sub(name, 1, 10) == "Thumbstick"
	then
		return "gamepad"
	end
	return "keyboard"
end

--[[ Names nobody would recognise from the enum. Everything else upper-cases
     cleanly enough to print as-is. ]]
local KEY_NAMES: { [string]: string } = {
	MouseButton1 = "MOUSE 1",
	MouseButton2 = "MOUSE 2",
	MouseButton3 = "MOUSE 3",
	LeftShift = "L SHIFT",
	RightShift = "R SHIFT",
	LeftControl = "L CTRL",
	RightControl = "R CTRL",
	LeftAlt = "L ALT",
	RightAlt = "R ALT",
	Space = "SPACE",
	Return = "ENTER",
	Backquote = "`",
	LeftBracket = "[",
	RightBracket = "]",
	Semicolon = ";",
	Quote = "'",
	Comma = ",",
	Period = ".",
	Slash = "/",
	BackSlash = "\\",
	Minus = "-",
	Equals = "=",
	ButtonA = "A BUTTON",
	ButtonB = "B BUTTON",
	ButtonX = "X BUTTON",
	ButtonY = "Y BUTTON",
	ButtonL1 = "LB",
	ButtonR1 = "RB",
	ButtonL2 = "LT",
	ButtonR2 = "RT",
	ButtonL3 = "L STICK",
	ButtonR3 = "R STICK",
	DPadUp = "D-PAD UP",
	DPadDown = "D-PAD DOWN",
	DPadLeft = "D-PAD LEFT",
	DPadRight = "D-PAD RIGHT",
}

local function keyText(key: any): string
	if typeof(key) ~= "EnumItem" then
		return "—"
	end
	return KEY_NAMES[key.Name] or string.upper(key.Name)
end

--[[ A key back out of a saved string. Stored as the enum's own name so a save
     stays readable and cannot be knocked out of step by an enum being
     renumbered. ]]
local function keyFromName(name: string): any
	if typeof(name) ~= "string" or name == "" then
		return nil
	end
	local ok, key = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	if ok and key then
		return key
	end
	ok, key = pcall(function()
		return (Enum.UserInputType :: any)[name]
	end)
	if ok and key then
		return key
	end
	return nil
end

--[[ The live binding row for an action, straight out of InputController. Read
     rather than remembered: the keymap is that controller's, and a copy here
     would be a second answer that could go stale. ]]
local function bindingFor(action: string): any
	local input = Registry.find("InputController")
	if not input or typeof(input.getBindings) ~= "function" then
		return nil
	end
	local ok, bindings = pcall(input.getBindings, input)
	if not ok or typeof(bindings) ~= "table" then
		return nil
	end
	for _, binding in bindings do
		if binding.action == action then
			return binding
		end
	end
	return nil
end

--[[ The abilities, the notes and who is here on a controller: the view button held, and another with it.
     InputController's ability layer, which is not in the keymap. ]]
local PAD_LAYER = { Ability1 = "VIEW+X", Ability2 = "VIEW+Y", Notes = "VIEW+▲", PlayerList = "VIEW+▼" }

--[[ What a keybind row shows: what this player would press. On a controller that is
     its button, as every prompt in the round names it, or a dash for a verb it has
     no button for. With a keyboard and mouse it is their key, and a verb only a
     controller has prints that button instead of a dash, because "nothing" and "not
     on this device" are different answers.

     MELEE has no button of its own on a controller either, and is not out of reach:
     its row names the two that go round the weapons. ]]
local function boundKeyText(action: string): string
	local binding = bindingFor(action)
	if not binding then
		return "—"
	end
	if currentScheme() == "Gamepad" then
		local button = PAD_LAYER[action] or Glyph.spelled(Glyph.forKeys(binding.keys, "Gamepad"))
		if button == "" and action == "Melee" then
			local before, after =
				Glyph.forAction("PreviousWeapon", "Gamepad"), Glyph.forAction("NextWeapon", "Gamepad")
			button = string.format("%s / %s", before, after)
		end
		return if button ~= "" then button else "—"
	end
	local fallback: any = nil
	for _, key in binding.keys do
		local family = keyFamily(key)
		if family == "keyboard" or family == "pointer" then
			return keyText(key)
		end
		fallback = fallback or key
	end
	return keyText(fallback)
end

--[[ The keys that do something no row here can say. Roblox walks and turns the view
     with these and opens its chat, P pauses, BACKSPACE goes back a screen
     (UI/WayBack), and O is this screen. A verb is asked before any of them and
     keeps the press to itself, so MELEE put on W swung, and nobody could walk
     forward. On a controller it is the two sticks, and the button that opens
     Roblox's own menu whatever else is on it. ]]
local SPOKEN_FOR: { [any]: string } = {
	[Enum.KeyCode.Thumbstick1] = "WALKING",
	[Enum.KeyCode.Thumbstick2] = "LOOKING",
	[Enum.KeyCode.ButtonStart] = "ROBLOX'S MENU",
	[Enum.KeyCode.W] = "WALKING",
	[Enum.KeyCode.A] = "WALKING",
	[Enum.KeyCode.S] = "WALKING",
	[Enum.KeyCode.D] = "WALKING",
	[Enum.KeyCode.Up] = "WALKING",
	[Enum.KeyCode.Down] = "WALKING",
	[Enum.KeyCode.Left] = "LOOKING",
	[Enum.KeyCode.Right] = "LOOKING",
	[Enum.KeyCode.Slash] = "CHAT",
	[Enum.KeyCode.P] = "PAUSE",
	[Enum.KeyCode.Backspace] = "GOING BACK",
	[Enum.KeyCode.O] = "SETTINGS",
}

--[[ A verb by the name on its row. One that has no row goes by the keymap's name for
     it, taken apart into words: SLOT 1, CYCLE WEAPON. ]]
local function verbName(action: string): string
	for _, definition in SettingsConfig.Definitions do
		if definition.action == action then
			return definition.label
		end
	end
	return string.upper((string.gsub(action, "(%l)([%u%d])", "%1 %2")))
end

--[[ What a key is already spoken for by, as this screen would say it, or "". Used to
     refuse a rebind rather than steal the key — stealing it can leave the other verb
     with nothing bound at all, which is a worse outcome than "that one is taken". ]]
local function ownerOf(key: any, exceptAction: string): string
	if SPOKEN_FOR[key] then
		return SPOKEN_FOR[key]
	end
	local input = Registry.find("InputController")
	if not input or typeof(input.getBindings) ~= "function" then
		return ""
	end
	local ok, bindings = pcall(input.getBindings, input)
	if not ok or typeof(bindings) ~= "table" then
		return ""
	end
	for _, binding in bindings do
		if binding.action ~= exceptAction then
			for _, existing in binding.keys do
				if existing == key then
					return verbName(binding.action)
				end
			end
		end
	end
	return ""
end

-- ── applying ────────────────────────────────────────────────────────────────

--[[
	The gore budget, from the two settings that feed it.

	Quality is the player's ceiling on how much is drawn; gore is what of it is.
	FULL is everything. LOW is half the blood, and no meat, wounds or bone. OFF is no
	blood at all, and takes away what is on the screen now. What comes off a body is
	the server's and the same for everybody, so neither keeps one whole; the server
	does that only when nobody here has gore on.

	What a player picked is then held under GoreConfig.Ceiling, which is this
	place's and not theirs. Under "Teen" the row is called BLOOD and is ON or OFF, bodies
	stay whole whatever it says, and OFF is no blood at all as ever.

	Debris takes the quality and nothing else. A window breaking is not gore,
	and a player who turned the blood off has not asked for glass that breaks
	into nothing — so neither GORE setting touches it, and there is no switch
	that turns it off: EFFECT QUALITY's LOW thins it to the fewest pieces that
	still read as a break.
]]
local function applyGoreBudget()
	local quality = SettingsConfig.Quality[values.quality] or 1
	local gore = GoreConfig.allowed(values.gore)
	callController("GoreController", "setEnabled", gore ~= "OFF")
	callController("GoreController", "setGibs", gore == "FULL")
	callController("GoreController", "setQuality", quality)
	--[[ And the lens, which is drawn by OverlayController rather than by the gore
	     controller — it owns the layer the vignette composites on. Without this
	     the setting takes the gibs away and leaves the player looking through the
	     blood. ]]
	callController("OverlayController", "setBloodEnabled", gore ~= "OFF", gore == "LOW")
	callController("DebrisController", "setQuality", quality)
	callController("LampFlames", "setQuality", quality)
	callController("Fireworks", "setQuality", quality)
end

--[[ Whether the camera may shake, from the two rows that have a say. REDUCE
     MOTION promises that nothing does, and it is not SCREEN SHAKE's to undo. The
     interface's jolts ask the same question of UiMotion.shakeAllowed. ]]
local function applyCameraShake()
	local allowed = values.screenShake == true and values.reduceMotion ~= true
	callController("CameraController", "setShakeEnabled", allowed)
end

--[[
	The volume groups, from the three rows that turn them. Audio/Buses says which
	group is whose, and works out all of them but one: FL_Master, this client's
	own effects, is the menu's to hold, and is handed its two rows multiplied.

	MUSIC is not here. It multiplies each track in MusicController, which also
	has to know when it is nothing at all; the quiet bed between waves is
	AMBIENCE's, and that controller is told of it for the same reason.
]]
local function applyMix()
	local master, ambience, effects = values.masterVolume, values.ambienceVolume, values.sfxVolume
	callController("MainMenuController", "setMasterVolume", master * effects)
	callController("Buses", "setLevels", master, effects, ambience)
	callController("MusicController", "setAmbience", ambience)
end

--[[ Pushes one setting at whatever owns it. The single place in this file that
     knows what a particular setting MEANS; everything else treats them as
     rows. ]]
--[[ The server drops a SetDifficulty inside a second of the last, and the row
     is a three-way cycle: two quick presses kept the second only here, and the
     server's difficulty and the row's disagreed for the session. The latest
     value is sent on a trailing edge that respects the window. ]]
-- Full panels that own the screen while up; the O hotkey leaves them alone.
local COVERING_PANELS = {
	"LeaderboardController",
	"PlayerListController",
	"BouncerPage",
	"CodesController",
	"ShopController",
	"LoadoutController",
	"InventoryController",
	"SeasonController",
	"GunsmithController",
	"CareerController",
	"PlayController",
	"BackpackController",
	"RequisitionController",
	"BriefController",
	"AbilityPanelController",
	"VaultController",
	"GeneratorController",
}

local DIFFICULTY_GAP = 1.05
local lastDifficultySent = -math.huge
local pendingDifficulty: any = nil
local difficultyQueued = false

local function sendDifficulty(value: any)
	pendingDifficulty = value
	if difficultyQueued then
		return
	end
	local wait = lastDifficultySent + DIFFICULTY_GAP - os.clock()
	if wait <= 0 then
		lastDifficultySent = os.clock()
		Remotes.Event.SetDifficulty:FireServer(pendingDifficulty)
		return
	end
	difficultyQueued = true
	task.delay(wait, function()
		difficultyQueued = false
		lastDifficultySent = os.clock()
		Remotes.Event.SetDifficulty:FireServer(pendingDifficulty)
	end)
end

local function applySetting(key: string, value: any)
	if key == "quality" or key == "gore" then
		applyGoreBudget()
	elseif key == "brightness" then
		callController("OverlayController", "setBrightness", value)
	elseif key == "fieldOfView" then
		callController("CameraController", "setFieldOfView", value)
	elseif key == "screenShake" then
		--[[ And the interface's own jolts — a panel knocked by a Tank punch, the
		     results slamming down. A player who turned the camera kick off has
		     said what they think of the screen moving under them, and a HUD that
		     kept shaking would be the same complaint in a different place.
		     Called directly rather than through callController: UiMotion is a
		     module this file requires, not a controller that might be missing. ]]
		UiMotion.setShake(value == true)
		applyCameraShake()
	elseif key == "reduceMotion" then
		--[[ The only writer. Everything that animates reads it back through
		     UiMotion.isReduced(), so no feature has to know this file exists. ]]
		UiMotion.setReduced(value == true)
		applyCameraShake()
	elseif key == "damageNumbers" then
		callController("HitmarkerController", "setDamageNumbersEnabled", value == true)
	elseif key == "showOrders" then
		callController("OrdersController", "setEnabled", value == true)
	elseif key == "killCounter" then
		KillTally.setEnabled(value == true)
	elseif key == "nametags" then
		--[[ FULL, COMPACT or OFF, already coerced to one of the three. Replayed
		     by start() with every other setting, so a saved OFF is in force
		     before the first prep rather than after the panel is opened. ]]
		callController("NametagController", "setMode", value)
	elseif key == "playerColors" then
		-- STANDARD or COLORBLIND. The HUD owns the colours, and everybody else asks it.
		callController("HudController", "setPlayerPalette", value)
	elseif key == "masterVolume" then
		applyMix()
	elseif key == "ambienceVolume" or key == "sfxVolume" then
		applyMix()
	elseif key == "musicVolume" then
		callController("MusicController", "setVolume", value, state.open)
	elseif key == "sensitivity" then
		UserInputService.MouseDeltaSensitivity = math.clamp(value, 0.05, 10)
	elseif key == "touchSensitivity" then
		callController("CameraController", "setTouchSensitivity", value)
	elseif key == "aimSensitivity" then
		callController("CameraController", "setAimSensitivity", value)
	elseif key == "aimHelp" then
		callController("CameraController", "setAimHelp", value == true)
	elseif key == "vibration" then
		Rumble.setEnabled(value == true)
	elseif key == "buttonNames" then
		callController("TouchController", "setNames", value)
	elseif string.sub(key, 1, 9) == "crosshair" then
		callController("CrosshairController", "setStyle", key, value)
	elseif key == "toggleSprint" then
		callController("InputController", "setSprintToggle", value == true)
	elseif key == "toggleCrouch" then
		callController("InputController", "setCrouchToggle", value == true)
	elseif key == "holdReload" then
		callController("WeaponController", "setHoldToReload", value == true)
	elseif key == "subtitles" then
		callController("SubtitleController", "setEnabled", value == true)
	elseif key == "callouts" then
		callController("CalloutController", "setAutoEnabled", value == true)
	elseif key == "infectedCaptions" then
		callController("SubtitleController", "setCuesEnabled", value == true)
	elseif key == "tips" then
		callController("LessonController", "setEnabled", value == true)
	elseif key == "difficulty" then
		--[[ The only setting the server does anything about. It validates it
		     again on arrival; this is a request, not an instruction. ]]
		sendDifficulty(value)
	elseif string.sub(key, 1, 4) == "bind" then
		local definition = SettingsConfig.get(key)
		local action = definition and definition.action
		local wanted = keyFromName(value)
		if not action or not wanted then
			return
		end
		local binding = bindingFor(action)
		if not binding then
			return
		end
		--[[ Restoring a saved bind is the same operation as making a new one:
		     replace this key's family, keep the others. ]]
		local family = keyFamily(wanted)
		local keys = { wanted }
		for _, existing in binding.keys do
			if keyFamily(existing) ~= family then
				table.insert(keys, existing)
			end
		end
		callController("InputController", "rebind", action, keys)
	end
end

-- ── the store ───────────────────────────────────────────────────────────────

local function valueText(definition: any, value: any): string
	if definition.kind == "toggle" then
		return if value then "ON" else "OFF"
	elseif definition.kind == "choice" then
		return tostring(value)
	elseif definition.kind == "keybind" then
		return boundKeyText(definition.action or "")
	elseif definition.kind == "action" then
		return "OPEN"
	elseif definition.unit == "times" then
		return string.format("%.2f", value)
	elseif definition.unit == "degrees" then
		return string.format("%d°", math.floor(value + 0.5))
	end
	return string.format("%d%%", math.floor(value * 100 + 0.5))
end

-- `still`: a row being drawn, whose switch is not to slide.
local function refreshRow(row: any, still: boolean?)
	local definition = row.definition
	-- A picture has nothing to say in words, and is drawn again by whoever draws it.
	if definition.kind == "preview" then
		return
	end
	local value = values[definition.key]

	if row.flashUntil and os.clock() < row.flashUntil then
		return
	end
	row.flashUntil = nil

	row.value.Text = valueText(definition, value)
	row.value.TextColor3 = COLOR.TextPrimary

	--[[ PERSONAL DIFFICULTY says what the chosen level does. Its levels carry
	     their own lines in SettingsConfig.Difficulty, which nothing showed, so
	     FORGIVING and RELAXED were just words. ]]
	if row.blurb and definition.key == "difficulty" then
		local level = SettingsConfig.Difficulty[value]
		-- The level's own line alone: both together overran the blurb column.
		row.blurb.Text = if level and level.blurb then level.blurb else definition.blurb
	end

	if row.fill then
		local span = (definition.max or 1) - (definition.min or 0)
		local alpha = if span > 0 then (value - (definition.min or 0)) / span else 0
		Widgets.setFill(row.fill, alpha, BAR_HEIGHT)
	end
	if row.switch then
		row.switch.set(value == true, still)
	end
end

--[[ Says something in a row's value slot for a moment, then lets it go back to
     showing the value. For a refused rebind and for the "press a key" prompt —
     both of which are about the row rather than about the whole panel, and a
     message in the footer is a message next to the wrong thing. ]]
local function flashRow(row: any, text: string, color: Color3?, seconds: number?)
	row.value.Text = text
	row.value.TextColor3 = color or COLOR.Accent
	row.flashUntil = if seconds and seconds <= 0 then nil else os.clock() + (seconds or FLASH_SECONDS)
	if row.flashUntil then
		local expected = row.flashUntil
		task.delay(seconds or FLASH_SECONDS, function()
			if row.flashUntil == expected then
				row.flashUntil = nil
				refreshRow(row)
			end
		end)
	end
end

--[[ Every choice there is to keep: what is not the default, because a default
     that is written down stops being one the day the game changes it. REDUCE
     MOTION is there once it has an answer, whichever it is, and not while it is
     following Roblox. ]]
local function chosen(): { [string]: any }
	local kept = {}
	for _, definition in SettingsConfig.Definitions do
		local key = definition.key
		if key == "reduceMotion" then
			if not state.followsRoblox then
				kept[key] = values[key]
			end
		elseif values[key] ~= definition.default then
			kept[key] = values[key]
		end
	end
	return kept
end

--[[ Sends the table that is waiting, if one is: when its turn comes, and at once when
     the player may be about to leave the game, by closing this screen or by opening
     Roblox's own menu over it. Whatever was still waiting then was forgotten. ]]
local function sendChoices()
	if not state.keepQueued then
		return
	end
	state.keepQueued = false
	state.keptAt = os.clock()
	Remotes.Event.SaveSettings:FireServer(chosen())
end

--[[ Has the server keep the player's choices. Not before it has said what it had:
     until then there is nothing to add them to, and a table sent now would be
     taken for all there is. ]]
local function keepChoices()
	if not state.kept or state.keepQueued then
		return
	end
	state.keepQueued = true
	task.delay(math.max(state.keptAt + KEEP_GAP - os.clock(), 0), sendChoices)
end

--[[ Puts a value in force: carried to the next server, applied, and shown if its
     row is on screen. ]]
local function take(key: string, value: any)
	values[key] = value
	saveSetting(key, value)
	if key == "reduceMotion" then
		-- An answer of the player's own, saved: Roblox's switch is not followed now.
		state.followsRoblox = false
	end
	applySetting(key, value)
	for _, row in rows do
		if row.definition.key == key then
			refreshRow(row)
		end
	end
	SettingsController.changed:fire(key, value)
end

local function setValue(key: string, raw: any, silent: boolean?)
	local value = SettingsConfig.coerce(key, raw)
	if value == nil or values[key] == value then
		return
	end
	decided[key] = true
	take(key, value)
	keepChoices()
	if not silent then
		UiSound.play(AudioConfig.UI.MenuHover)
	end
end

--[[
	Leaves out of `kept` every key its verb may not have back: one that is not a key
	at all, one that is SPOKEN_FOR, and one that another verb has. A row refuses that
	key when it is pressed, for the reason in the header, but a key from last time has
	had no row to refuse it: the player may have given it to something else since, or
	this version of the game may ship with something new on it (LB and RB, which were
	MELEE and SHOVE), and one press would do two things.

	What another verb has means what it will have once the rest of `kept` is in
	force, or two verbs that had swapped keys would each find the other in the way.
	A verb left out goes back to the key it shipped with, and that may be the one
	another was given last time, so this goes round until nobody shares.
]]
local function leaveOutTakenKeys(kept: { [string]: any })
	local input = Registry.find("InputController")
	local bindings = if input and typeof(input.getBindings) == "function" then input:getBindings() else {}
	local rowOf: { [string]: string } = {}
	for _, definition in SettingsConfig.Definitions do
		if definition.action then
			rowOf[definition.action] = definition.key
		end
	end

	-- The key a row of `kept` puts on its verb: none if it only says "as shipped".
	local function givenTo(row: string?): string?
		local name = if row and not decided[row] then kept[row] else nil
		return if name ~= "" then name else nil
	end

	local function willHave(binding: any, name: string): boolean
		local given = givenTo(rowOf[binding.action])
		if given == name then
			return true
		end
		-- The kept key takes the place of its own family's, and only of those.
		local replaced = if given then keyFamily(keyFromName(given)) else ""
		for _, key in binding.keys do
			if key.Name == name and keyFamily(key) ~= replaced then
				return true
			end
		end
		return false
	end

	local changed = true
	while changed do
		changed = false
		for _, definition in SettingsConfig.Definitions do
			local action, row = definition.action, definition.key
			local name = if action then givenTo(row) else nil
			if name then
				local key = keyFromName(name)
				local out = key == nil or SPOKEN_FOR[key] ~= nil
				for _, binding in bindings do
					out = out or (binding.action ~= action and willHave(binding, name))
				end
				if out then
					kept[row] = nil
					changed = true
				end
			end
		end
	end
end

--[[ The line under the rows. While the server has not said what it kept, what is
     changed now will not be kept either, a key as little as a volume, and that is
     said rather than left to be found out. After that CONTROLS says how a key is
     changed, and which one goes back, since that has no row; but only to somebody
     with keys: a touch screen has none, and every button on a controller has its
     verb already. ]]
local function refreshHint()
	local keys = state.category == "CONTROLS" and currentScheme() == "Desktop"
	hint.Text = if not state.kept
		then "CHANGES LAST UNTIL YOU LEAVE THE GAME"
		elseif keys then "SELECT A ROW, THEN PRESS A KEY · BACKSPACE (MAC: DELETE) GOES BACK"
		else "CHANGES APPLY IMMEDIATELY"
end

--[[ What was kept last time, whenever it comes. It fills in what has not been
     decided since, and if anything has, the whole is sent back to be kept. ]]
local function onKept(payload: any)
	local kept = SettingsConfig.clean(payload)
	leaveOutTakenKeys(kept)
	local mine = chosen()
	local newer = false
	for _, definition in SettingsConfig.Definitions do
		local key = definition.key
		local value = kept[key]
		if definition.kind == "marks" then
			local joined = SettingsConfig.joinMarks(value, values[key])
			newer = newer or joined ~= (value or "")
			if joined ~= values[key] then
				take(key, joined)
			end
		elseif decided[key] then
			newer = newer or mine[key] ~= value
		elseif value ~= nil then
			take(key, value)
		end
	end
	state.kept = true
	refreshHint()
	if newer then
		keepChoices()
	end
end

--[[ Roblox's own Reduced Motion switch. Pcall'd: failing to read the platform's
     switch must never cost the player anything worse than the default, and
     Studio reports false. ]]
local function robloxReducedMotion(): boolean
	local ok, system = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and system == true
end

--[[ REDUCE MOTION takes Roblox's switch as it is now: applied, its row
     redrawn, never saved — saving it would be an answer, and an answer stops
     the following. ]]
local function followRoblox()
	local value = robloxReducedMotion()
	if values.reduceMotion == value then
		return
	end
	values.reduceMotion = value
	applySetting("reduceMotion", value)
	for _, row in rows do
		if row.definition.key == "reduceMotion" then
			refreshRow(row)
		end
	end
	SettingsController.changed:fire("reduceMotion", value)
end

--[[ One press of a choice or a toggle. Wraps, because a list of three with no
     way back is a list you have to go round twice. ]]
local function cycleValue(definition: any)
	if definition.kind == "toggle" then
		setValue(definition.key, not values[definition.key])
		return
	end
	local options = definition.options or {}
	local index = table.find(options, values[definition.key]) or 0
	setValue(definition.key, options[(index % #options) + 1])
end

-- Clamped, and put back onto the row's own steps, by SettingsConfig.coerce.
local function stepValue(definition: any, direction: number)
	local span = (definition.max or 1) - (definition.min or 0)
	local step = definition.step or span / SLIDER_STEPS
	setValue(definition.key, values[definition.key] + step * direction, true)
end

--[[ Whether the press a held step button began with is still one: not ended, not
     taken away by the system, and the list not scrolled since. The last is a
     thumb that landed on a plus and turned out to be dragging the list, which
     carries the button along under it, so it never leaves the button at all. ]]
local function stillHeld(press: any): boolean
	local ended = press.input.UserInputState
	return state.holding == press
		and ended ~= Enum.UserInputState.End
		and ended ~= Enum.UserInputState.Cancel
		and list.CanvasPosition == press.canvas
end

--[[
	Steps for as long as a step button is held.

	The first step is still the press's own, taken as the finger lifts, so a thumb
	that lands on a button to drag the list has changed nothing. Only a press that
	is still down after HOLD_AFTER steps by itself.
]]
local function beginHold(input: InputObject, definition: any, direction: number)
	state.heldStepAt = -math.huge
	local press = { input = input, canvas = list.CanvasPosition }
	state.holding = press
	local function again()
		if not stillHeld(press) then
			if state.holding == press then
				state.holding = nil
			end
			return
		end
		state.heldStepAt = os.clock()
		stepValue(definition, direction)
		task.delay(HOLD_EVERY, again)
	end
	task.delay(HOLD_AFTER, again)
end

local function endHold(input: InputObject?)
	local press = state.holding
	if press and (input == nil or press.input == input) then
		state.holding = nil
	end
end

-- ── rebinding ───────────────────────────────────────────────────────────────

local function endCapture()
	local row = state.capturing
	state.capturing = nil
	if row then
		row.flashUntil = nil
		refreshRow(row)
	end
end

local function beginCapture(row: any)
	if state.capturing == row then
		endCapture()
		return
	end
	if state.capturing then
		endCapture()
	end
	state.capturing = row
	state.captureAt = os.clock()
	--[[ No timeout: the prompt holds until something is pressed or the row is
	     tapped again. A capture that expired on its own would do so exactly
	     while the player was looking at their keyboard for the key. ]]
	flashRow(row, "PRESS A KEY", COLOR.AccentBright, 0)
end

--[[
	Turns a captured input into a binding.

	The two refusals are deliberate. Escape opens Roblox's own menu whatever it is
	bound to, so it only ends the asking; and a key that already does something is
	refused with the name of what has it rather than taken: see ownerOf.
]]
local function completeCapture(key: any)
	local row = state.capturing
	if not row then
		return
	end
	local action = row.definition.action
	if not action then
		endCapture()
		return
	end

	local owner = ownerOf(key, action)
	if owner ~= "" then
		state.capturing = nil
		flashRow(row, owner .. " HAS IT", COLOR.Danger)
		return
	end

	local binding = bindingFor(action)
	if not binding then
		endCapture()
		return
	end

	local family = keyFamily(key)
	local keys = { key }
	for _, existing in binding.keys do
		if keyFamily(existing) ~= family then
			table.insert(keys, existing)
		end
	end

	state.capturing = nil
	row.flashUntil = nil
	callController("InputController", "rebind", action, keys)
	setValue(row.definition.key, key.Name)
	--[[ setValue is a no-op when the stored name has not changed — rebinding a
	     key back to the one it started on, say — so the row is refreshed here
	     rather than relying on it. ]]
	refreshRow(row)
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

-- ── rows ────────────────────────────────────────────────────────────────────

--[[ The crosshair as the rows under it have it, on the two grounds it has to be
     found against: near-black, which is most of this game, and pale stone in
     daylight. Drawn by CrosshairController with the code the real one is drawn
     with, which also draws it again on every change.

     Over the list and not in it. On a phone the last of the rows has to be scrolled
     to, and the picture went out of sight with the first of them just as the player
     was pressing something to see it change. ]]
local function buildPreview(definition: any): any
	local holder = Widgets.frame(panel, definition.key, COLOR.Background, 1)
	holder.Position = UDim2.fromOffset(LAYOUT.PanelPadding, LIST_TOP)
	holder.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, PREVIEW_HEIGHT - LAYOUT.ElementGap / 2)
	for side, ground in { UITheme.Crosshair.SampleDark, UITheme.Crosshair.SamplePale } do
		local half = Widgets.frame(holder, "Ground" .. side, ground, 0)
		half.AnchorPoint = Vector2.new(side - 1, 0)
		half.Position = UDim2.fromScale(side - 1, 0)
		half.Size = UDim2.new(0.5, -LAYOUT.ElementGap / 2, 1, 0)
		Widgets.edge(half, SHAPE.Tile)
		callController("CrosshairController", "sample", half)
	end
	return { definition = definition, button = holder }
end

local function buildRow(definition: any, index: number): any
	if definition.kind == "preview" then
		return buildPreview(definition)
	end
	local height = rowHeight(definition)
	local holder = Widgets.button(list, definition.key)
	--[[ Short of the full width by the scrollbar, so a value hard against the
	     right edge is not half-covered by it on the categories that scroll. ]]
	holder.Size = UDim2.new(1, -LAYOUT.ElementGap, 0, height)
	holder.LayoutOrder = index
	Widgets.round(holder, SHAPE.Row)
	local plate = Widgets.plate(holder, LAYOUT.PanelPadding, PLATE_RIGHT)

	local label = Widgets.label(holder, "Label", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	label.Position = UDim2.fromOffset(ROW_LEFT, 0)

	--[[ A row with a line of explanation stacks; one without centres. Two layouts
	     rather than one with an empty second line, because a label floating above
	     the space where a blurb would have been reads as a rendering fault. ]]
	local blurbLabel: TextLabel? = nil
	if definition.blurb then
		label.Size = UDim2.new(0.55, 0, 0, TEXT.Large + 4)
		label.Position = UDim2.fromOffset(ROW_LEFT, 4)

		local blurb = Widgets.label(
			holder,
			"Blurb",
			FONT.Body,
			if isTouch() then TEXT.Small else TEXT.Tiny,
			COLOR.TextDim
		)
		blurb.Position = UDim2.fromOffset(ROW_LEFT, TEXT.Large + 2)
		blurb.Size = UDim2.new(0.62, 0, 0, TEXT.Body)
		blurb.Text = definition.blurb
		blurbLabel = blurb
	else
		label.Size = UDim2.new(0.55, 0, 1, 0)
	end
	label.Text = definition.label

	local value = Widgets.label(holder, "Value", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, -ROW_RIGHT, 0, 0)
	value.Size = UDim2.new(0.3, 0, 1, 0)
	value.TextXAlignment = Enum.TextXAlignment.Right

	local row = {
		definition = definition,
		button = holder,
		value = value,
		blurb = blurbLabel,
		fill = nil,
		switch = nil :: Widgets.Switch?,
		flashUntil = nil,
	}

	if definition.kind == "slider" then
		--[[
			Two buttons and a bar, rather than a draggable track.

			A track you drag is a mouse widget. On a phone it fights the list's own
			scroll for the same gesture, and on a controller there is nothing to
			drag WITH — the pad can select a button and press it, which is the
			whole interaction model. Stepping works identically on all three, and
			twenty steps is fine enough that nobody feels them. Held down, a
			button goes on stepping: see beginHold.
		]]
		local touch = isTouch()
		local wide = panel.Size.X.Offset >= PANEL_WIDTH
		local buttonWidth = if not touch
			then STEP_BUTTON
			elseif wide then STEP_WIDTH_TOUCH
			else STEP_WIDTH_NARROW
		local buttonHeight = if touch then height else STEP_BUTTON
		local gap = if touch and wide then STEP_GAP_TOUCH else STEP_GAP
		-- From the row's right padding to the number: the pair, and the space before it.
		local pair = buttonWidth * 2 + gap + STEP_GAP
		value.Position = UDim2.new(1, -(ROW_RIGHT + pair), 0, 0)
		value.Size = UDim2.new(0, VALUE_WIDTH, 1, 0)

		local track = Widgets.frame(holder, "Track", COLOR.Border, 0.2)
		-- How far off the middle of the row the buttons are: up, where the bar is under them.
		local lift = 0
		if definition.blurb and not touch then
			lift = -3
			--[[ Under the value and its step buttons when the row has a blurb:
			     the left column holds the blurb, and the bar drew through it. A
			     touch row is taller, with room under the blurb and none under
			     buttons that are as tall as it is. ]]
			track.AnchorPoint = Vector2.new(1, 1)
			track.Position = UDim2.new(1, -ROW_RIGHT, 1, -4)
			track.Size = UDim2.fromOffset(VALUE_WIDTH + pair, BAR_HEIGHT)
		else
			track.Position = UDim2.fromOffset(ROW_LEFT, height - 12)
			track.Size = UDim2.new(0.55, 0, 0, BAR_HEIGHT)
		end
		Widgets.round(track)
		row.fill = Widgets.frame(track, "Fill", COLOR.Accent, 0)
		Widgets.round(row.fill)

		local function stepButton(name: string, text: string, offsetFromRight: number, direction: number)
			local step = Widgets.button(holder, name)
			step.AnchorPoint = Vector2.new(1, 0.5)
			step.Position = UDim2.new(1, -offsetFromRight, 0.5, lift)
			step.Size = UDim2.fromOffset(buttonWidth, buttonHeight)
			Widgets.reach(step, 0, 0, STEP_REACH, STEP_REACH)
			--[[ The plate is the button itself for a mouse, and a frame inside it
			     for a thumb: see STEP_WIDTH_TOUCH. ]]
			local plate: GuiObject = step
			if touch then
				plate = Widgets.frame(step, "Plate")
				plate.Position = UDim2.fromOffset(0, STEP_PLATE_INSET)
				plate.Size = UDim2.new(1, 0, 1, -STEP_PLATE_INSET * 2)
			end
			plate.BackgroundColor3 = COLOR.PanelRaised
			plate.BackgroundTransparency = PANEL.RaisedFill
			Widgets.round(step, SHAPE.Row)
			--[[ Outlined, like every other raised surface in this interface. It
			     used to be an opaque tile with no border, which was the only
			     pressable thing in the game drawn that way — and at the shared
			     fill an unbordered tile is nearly invisible against the panel. The
			     border is what says "button" at 30 pixels square. ]]
			Widgets.outlineHover(rowTrove, step, Widgets.edge(plate, SHAPE.Row))
			local sign = Widgets.label(step, "Sign", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
			sign.Size = UDim2.fromScale(1, 1)
			sign.TextXAlignment = Enum.TextXAlignment.Center
			sign.Text = text
			rowTrove:connect(step.Activated, function()
				if os.clock() - state.heldStepAt < HOLD_SETTLES then
					return
				end
				-- One press is heard, the steps of a held one are not, and neither is its end.
				Widgets.heard(AudioConfig.UI.MenuHover)
				stepValue(definition, direction)
			end)
			Widgets.silent(step)
			rowTrove:connect(step.InputBegan, function(input: InputObject)
				-- Not a finger that was scrolling the rows and ran over it. See TouchController's newButton.
				if input.UserInputState ~= Enum.UserInputState.Begin then
					return
				end
				if
					input.UserInputType == Enum.UserInputType.Touch
					or input.UserInputType == Enum.UserInputType.MouseButton1
					or input.KeyCode == Enum.KeyCode.ButtonA
				then
					beginHold(input, definition, direction)
				end
			end)
			--[[ Leaving the button ends a hold as surely as lifting does; the lift
			     itself is heard in start(), wherever on the screen it happens. ]]
			rowTrove:connect(step.MouseLeave, function()
				endHold()
			end)
			rowTrove:connect(step.SelectionLost, function()
				endHold()
			end)
			return step
		end

		stepButton("Down", "−", ROW_RIGHT + buttonWidth + gap, -1)
		stepButton("Up", "+", ROW_RIGHT, 1)

		--[[ The row itself is not a button for a slider: there is no sensible
		     answer to "the player pressed the volume". Selection lands on the two
		     step buttons instead, which is also what a controller wants. ]]
		holder.Selectable = false
		Widgets.still(holder)
		Widgets.silent(holder)
	elseif definition.kind == "keybind" then
		rowTrove:connect(holder.Activated, function()
			beginCapture(row)
		end)
	elseif definition.kind == "action" then
		--[[ HOW TO PLAY comes up in front of this screen, which is still there after it. TAKE THE
		     TOUR needs the menu, so this goes, or in a round the row says when it will come. ]]
		rowTrove:connect(holder.Activated, function()
			--[[ GOT A CODE? stands here while THE STREET has its place in the menu's row. This screen goes first:
			     the codes' panel hands the round's input back when it closes, and that has to be the last word. ]]
			if definition.key == "enterCode" then
				SettingsController:close()
				callController("CodesController", "open")
				return
			end
			if definition.key == "tellOwner" then
				callController("FeedbackController", "tell")
				return
			elseif definition.key == "playersSay" then
				callController("FeedbackPage", "open")
				return
			elseif definition.key ~= "takeTour" then
				callController("BriefController", "openHowTo")
				return
			end
			callController("TourController", "again")
			UiSound.play(AudioConfig.UI.MenuConfirm)
			local menu = Registry.find("MainMenuController")
			if menu and menu:page() ~= nil then
				SettingsController:close()
			else
				row.value.Text = "LATER, IN THE MENU"
			end
		end)
	else
		rowTrove:connect(holder.Activated, function()
			cycleValue(definition)
		end)
	end

	-- ON and OFF have a switch beside the word.
	if definition.kind == "toggle" then
		local switch = Widgets.switch(holder, "Switch")
		switch.slot.AnchorPoint = Vector2.new(1, 0.5)
		switch.slot.Position = UDim2.new(1, -ROW_RIGHT - WORD_WIDTH, 0.5, 0)
		row.switch = switch
	end

	Widgets.rowHover(rowTrove, holder, nil, plate)

	refreshRow(row, true)
	return row
end

local function releaseRows()
	endHold()
	rowTrove:clean()
	for _, row in rows do
		row.button:Destroy()
	end
	table.clear(rows)
	firstRowButton = nil
end

--[[ The list, from the tabs down to the footer, less what stands over it. ]]
local function placeList(above: number)
	list.Position = UDim2.fromOffset(0, LIST_TOP + above)
	list.Size = UDim2.new(1, -PANEL.ScrollBarWidth, 1, -(LIST_TOP + above + FOOTER_HEIGHT + 2))
end

--[[ `keepPlace` leaves the list where it was scrolled to: for rows drawn again
     under the player, not for a tab they have just picked. ]]
local function renderCategory(category: string, keepPlace: boolean?)
	local place = if keepPlace then list.CanvasPosition else Vector2.zero
	state.category = category
	state.drawnFor = currentScheme()
	endCapture()
	releaseRows()

	local definitions, height = rowsOf(category)
	local above = 0
	for index, definition in definitions do
		local row = buildRow(definition, index)
		table.insert(rows, row)
		if definition.kind == "preview" then
			above += PREVIEW_HEIGHT
		end
		--[[ A slider row is not itself selectable — its two step buttons are —
		     so the pad's landing spot is the first row that can take it. ]]
		if not firstRowButton and row.button.Selectable then
			firstRowButton = row.button
		end
	end
	if not firstRowButton and rows[1] then
		firstRowButton = rows[1].button:FindFirstChild("Down") :: TextButton?
	end

	placeList(above)
	list.CanvasSize = UDim2.fromOffset(0, height - above)
	-- After the size, which is what Roblox holds the position inside.
	list.CanvasPosition = place
	--[[ How tall a row is and which rows there are both follow the input scheme,
	     so the panel that holds them has to be re-fitted whenever they are
	     rebuilt. ]]
	refreshPanelSize()

	for _, tab in tabs do
		tab.choose(tab.category == category)
	end

	refreshHint()
end

--[[
	The rows again, for a player who has just picked up another input: a tablet
	with a keyboard gains its key rows, a controller put down for the mouse gains
	MOUSE SENSITIVITY.

	A moment later rather than at once: see SCHEME_SETTLES. And not from under a
	button that is being held or a row that is waiting for its key, since a click
	on a key row is itself how a controller's player gets here; those are asked
	again when they are done.
]]
local function followScheme()
	if not state.open or state.drawnFor == currentScheme() then
		return
	end
	task.delay(SCHEME_SETTLES, function()
		if not state.open or state.drawnFor == currentScheme() then
			return
		end
		if state.holding or state.capturing then
			followScheme()
			return
		end
		local selected = GuiService.SelectedObject
		renderCategory(state.category, true)
		--[[ A pad's highlight goes back onto the new rows only if it was on one of
		     the old ones, or on nothing: a player who has walked to CLOSE stays
		     there. ]]
		if selected == nil or selected.Parent == nil then
			GamepadFocus.capture(firstRowButton)
		end
	end)
end

-- ── suppression: what the panel does to the rest of the client ──────────────

--[[
	Frees the cursor so the panel can be clicked, and hands the game back on
	close.

	Only ever engages when the MENU is not already up. These four are plain
	booleans with no idea how many screens are open, so a second owner switching
	them back on when it closes would hand input and the HUD back over a menu
	that is still on screen.

	The CURSOR is not one of them — see claimCursor.
]]
local function setSuppressed(value: boolean)
	if state.suppressed == value then
		return
	end
	state.suppressed = value

	callController("InputController", "setEnabled", not value)
	callController("CrosshairController", "setVisible", not value)
	callController("PromptController", "setEnabled", not value)
	callController("TouchController", "setVisible", not value)
end

--[[
	The cursor, unconditionally, which is the opposite of the rule above.

	It used to ride inside setSuppressed and inherit its condition, so a panel
	opened over the main menu never claimed the mouse — the menu had it, and that
	looked like enough. It is not: the menu can close first, which hands the
	camera back to a live survivor and pins the cursor to the middle of a panel
	that is still up.

	Safe to do unconditionally exactly where the four above are not, because
	FreeCursor counts its holders: two screens can both hold the mouse and the
	camera only returns when the second one lets go, in either order.
]]
local function claimCursor(value: boolean)
	if value then
		FreeCursor.take(restore)
	else
		FreeCursor.giveBack(restore)
	end
end

local function menuIsOpen(): boolean
	local menu = Registry.find("MainMenuController")
	if not menu or typeof(menu.isOpen) ~= "function" then
		return false
	end
	local ok, open = pcall(menu.isOpen, menu)
	return ok and open == true
end

--[[ Whether the escape cutscene has the screen, asked exactly as the pause
     menu asks it. This panel does not open over one. It would draw over the
     shot, or, lifted out of PlayerGui by the cutscene with every other screen
     switched on during the flight, sit open where nobody can see it, holding
     the cursor and a gamepad's focus; and closing it would hand the gun its
     input back behind the camera and put the camera mode back mid-flight. ]]
local function cutsceneRunning(): boolean
	local cutscene = Registry.find("CutsceneController")
	if not cutscene or typeof(cutscene.isRunning) ~= "function" then
		return false
	end
	local ok, running = pcall(cutscene.isRunning, cutscene)
	return ok and running == true
end

-- ── public API ──────────────────────────────────────────────────────────────

function SettingsController:isOpen(): boolean
	return state.open
end

--[[ Refused while the escape cutscene runs, whoever asks (see
     cutsceneRunning). Closing is never refused. ]]
function SettingsController:open()
	if state.open or cutsceneRunning() then
		return
	end
	state.open = true
	gui.Enabled = true
	--[[ Rebuilt on every open rather than once at boot: which rows there are and
	     how big their buttons are both go by the scheme the player is using, and
	     somebody who picked up a controller between two openings should not have
	     to rejoin to get its rows. While the panel is up, followScheme does it. ]]
	renderCategory(state.category)
	setSuppressed(not menuIsOpen())
	claimCursor(true)
	GamepadFocus.capture(firstRowButton)
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

function SettingsController:close()
	if not state.open then
		return
	end
	endCapture()
	endHold()
	sendChoices()
	state.open = false
	gui.Enabled = false
	GamepadFocus.release(firstRowButton)
	setSuppressed(false)
	claimCursor(false)
	--[[ The menu can have been open underneath the panel the whole time, or have
	     opened while it was up — a round ending is the obvious way. Either way the
	     release above has just handed gamepad selection back to nothing, and the
	     restore may have handed input and the HUD back over a menu that is still
	     on screen. The menu puts both right. ]]
	if menuIsOpen() then
		callController("MainMenuController", "reassertSuppression")
	end
	UiSound.play(AudioConfig.UI.MenuBack)
end

function SettingsController:toggle()
	if state.open then
		self:close()
	else
		self:open()
	end
end

--[[ One setting's current value. For anything that wants to read a preference
     without owning a copy of it. ]]
function SettingsController:get(key: string): any
	return values[key]
end

--[[ Programmatic set, validated through SettingsConfig exactly as a click is.
     Returns false for a key that does not exist. ]]
function SettingsController:set(key: string, value: any): boolean
	if not SettingsConfig.get(key) then
		return false
	end
	setValue(key, value)
	return true
end

-- ── marks ───────────────────────────────────────────────────────────────────
--[[
	What the player has been taught, for UI/LessonController and UI/BriefController: a
	list that only grows, and not a choice (SettingsConfig.readMarks). It travels and is
	kept with the choices, but two of them are always put together, here as an answer
	comes and on the server as it writes, so nothing is taught twice for having been
	learned on the other device. RESET DEFAULTS leaves it alone.
]]

--[[ Whether the server has said what was kept. Until it has, a mark that is missing may
     only be late. ]]
function SettingsController:isKept(): boolean
	return state.kept
end

-- A copy of the list, and how often it has been begun again.
function SettingsController:getMarks(key: string): ({ [string]: boolean }, number)
	local again, marks = SettingsConfig.readMarks(values[key])
	return marks, again
end

function SettingsController:addMark(key: string, mark: string)
	local again, marks = SettingsConfig.readMarks(values[key])
	marks[mark] = true
	setValue(key, SettingsConfig.writeMarks(again, marks), true)
end

-- All of them, on every device: a list with the next number stands over any with this one.
function SettingsController:clearMarks(key: string)
	local again, marks = SettingsConfig.readMarks(values[key])
	-- That Wally has asked how a round was is no tip: he does not ask twice (UI/FeedbackController).
	local kept = {}
	for mark in marks do
		if string.find(mark, "^" .. FeedbackConfig.Mark .. "%d+$") then
			kept[mark] = true
		end
	end
	setValue(key, SettingsConfig.writeMarks(again + 1, kept), true)
end

--[[ Everything back to the shipped defaults, the keys with it. Applied through the
     same path as a click, so nothing can be reset in the store and left running in
     the game. ]]
function SettingsController:resetDefaults()
	for _, definition in SettingsConfig.Definitions do
		if definition.kind == "marks" then
			continue
		elseif definition.kind == "keybind" then
			--[[ A keybind's default is the empty string, which means "whatever
			     InputController shipped with", and only InputController still knows
			     what that was. A changed key is kept from one evening to the next, so
			     this is the way back: no row says what a verb used to be on. ]]
			if values[definition.key] ~= definition.default then
				callController("InputController", "restoreKeys", definition.action)
				take(definition.key, definition.default)
			end
			-- One that was left out at the start is still there to be carried on.
			saveSetting(definition.key, definition.default)
		elseif definition.key == "reduceMotion" then
			--[[ Back to following Roblox, which is what this row does until it is
			     touched; its `default` is only what that comes to where Roblox's
			     switch cannot be read. Setting the default saved false, and init
			     seeds from GuiService only while nothing boolean is saved — so one
			     press of this, to fix a sensitivity, turned every strike and shake
			     back on for good for exactly the players who had asked Roblox for
			     less motion. ]]
			saveSetting(definition.key, FOLLOWS_ROBLOX)
			state.followsRoblox = true
			followRoblox()
		else
			setValue(definition.key, definition.default, true)
		end
		-- Decided even where nothing moved, so that a late answer cannot undo this.
		decided[definition.key] = true
	end
	keepChoices()
	renderCategory(state.category)
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

-- ── build ───────────────────────────────────────────────────────────────────

local function buildTab(category: string, index: number, total: number)
	local tab: any = Widgets.tab(tabHolder, category, category, index, total)
	tab.category = category
	trove:connect(tab.button.Activated, function()
		if state.category ~= category then
			renderCategory(category)
			UiSound.play(AudioConfig.UI.MenuHover)
		end
	end)
	Widgets.reach(tab.button, TAB_UP, TAB_DOWN)
	table.insert(tabs, tab)
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Settings"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Settings
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")

	local chrome = Widgets.panel(layer, trove, "SETTINGS", function()
		SettingsController:close()
	end)
	panel = chrome.frame
	--[[ A real size arrives from refreshPanelSize at the bottom of this function;
	     this is only so the first frame is not zero-by-zero. ]]
	panel.Size = UDim2.new(0, PANEL_WIDTH, PANEL.HeightScale, 0)

	tabHolder = Widgets.frame(panel, "Tabs", COLOR.Panel, 1)
	tabHolder.Position = UDim2.fromOffset(0, HEADER_HEIGHT + 2)
	tabHolder.Size = UDim2.new(1, 0, 0, TAB_HEIGHT)
	for index, category in SettingsConfig.Categories do
		buildTab(category, index, #SettingsConfig.Categories)
	end
	-- From the first row up, so CLOSE ends where the last tab begins.
	Widgets.closeReach(chrome.close, math.min(HEADER_HEIGHT + 2 - TAB_UP, HEADER_HEIGHT))

	list = Widgets.scroller(panel, "Rows")
	placeList(0)
	Widgets.list(list)

	--[[ The footer, drawn the way the shop's is: a quiet line across the panel, a
	     hint on the left, one action on the right. Both were floating against the
	     bottom edge with nothing separating them from the last row. ]]
	local footRule = Widgets.glow(panel, "FootRule", COLOR.Border)
	footRule.AnchorPoint = Vector2.new(0, 1)
	footRule.Position = UDim2.new(0, 0, 1, -FOOTER_HEIGHT)

	hint = Widgets.label(panel, "Hint", FONT.Body, TEXT.Small, COLOR.TextDim)
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.new(0, LAYOUT.PanelPadding, 1, 0)
	hint.Size = UDim2.new(0.62, 0, 0, FOOTER_HEIGHT)
	hint.Text = ""

	local reset = Widgets.button(panel, "Reset")
	reset.AnchorPoint = Vector2.new(1, 1)
	reset.Position = UDim2.new(1, -LAYOUT.PanelPadding, 1, 0)
	reset.Size = UDim2.fromOffset(140, FOOTER_HEIGHT)
	-- Down over the edge of the panel: over it is the last row.
	Widgets.reach(reset, 0, math.max(PANEL.Thumb - FOOTER_HEIGHT, 0))
	Widgets.round(reset, SHAPE.Row)
	local resetLabel = Widgets.label(reset, "Label", FONT.Body, TEXT.Small, COLOR.TextDim)
	resetLabel.Size = UDim2.fromScale(1, 1)
	resetLabel.TextXAlignment = Enum.TextXAlignment.Right
	resetLabel.Text = RESET_TEXT
	Widgets.hover(trove, reset, resetLabel, COLOR.Accent)
	--[[ The first press only asks. What this throws away is kept from one evening to
	     the next, nothing brings it back, and on a tablet it is a thumb's width under
	     the last row. ]]
	local asking: any = nil
	trove:connect(reset.Activated, function()
		if asking then
			asking = nil
			resetLabel.Text = RESET_TEXT
			SettingsController:resetDefaults()
			return
		end
		local mine = {}
		asking = mine
		resetLabel.Text = if isTouch() then "TAP AGAIN TO RESET" else "PRESS AGAIN TO RESET"
		UiSound.play(AudioConfig.UI.MenuHover)
		task.delay(RESET_ASKS, function()
			if asking == mine then
				asking = nil
				resetLabel.Text = RESET_TEXT
			end
		end)
	end)

	refreshPanelSize()
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function SettingsController:init()
	build()
	local carried: { [string]: any } = {}
	for _, definition in SettingsConfig.Definitions do
		local value = loadSetting(definition.key)
		if value ~= nil and typeof(value) == typeof(definition.default) then
			carried[definition.key] = SettingsConfig.coerce(definition.key, value)
		end
	end
	-- The last server may have been running an older version of the game, with other keys.
	leaveOutTakenKeys(carried)
	for _, definition in SettingsConfig.Definitions do
		local key = definition.key
		if carried[key] ~= nil then
			values[key] = carried[key]
			decided[key] = true
		else
			values[key] = SettingsConfig.coerce(key, definition.default)
		end
	end

	--[[
		REDUCE MOTION starts from the player's own Roblox setting.

		Somebody who has told Roblox that motion makes them ill has already
		answered this question once, and asking them to find it again in a game's
		options — after the title has flickered at them — is asking too late. So
		until there is a saved choice HERE, the value comes from GuiService. It is
		not saved: a player who never touches the row keeps following Roblox's
		switch from one server to the next, and the first time they do touch it,
		setValue saves their answer and that is what they get from then on.
		RESET DEFAULTS puts it back to following, and while it follows, the switch
		flipped in Roblox's own menu mid-session is followed too — see start.

		RESET DEFAULTS on the last server is an answer too, though not a boolean:
		it means follow, whatever was kept before it.
	]]
	if not decided.reduceMotion then
		state.followsRoblox = true
		values.reduceMotion = robloxReducedMotion()
		decided.reduceMotion = loadSetting("reduceMotion") == FOLLOWS_ROBLOX
	end
end

function SettingsController:start()
	--[[ Applied once here as well as on every change, so a preference restored
	     from the last server is in force before the first shot rather than the
	     first time the panel is opened. ]]
	for _, definition in SettingsConfig.Definitions do
		applySetting(definition.key, values[definition.key])
	end

	-- After that, so that an answer has something to be put on top of.
	trove:connect(Remotes.Event.SettingsLoaded.OnClientEvent, onKept)
	Remotes.Event.RequestSettings:FireServer()
	-- The menu a player leaves the game by, perhaps with this screen still open under it.
	trove:connect(GuiService.MenuOpened, sendChoices)

	--[[ REDUCE MOTION's blurb says it follows Roblox until it is changed, and a
	     switch read once at init only follows Roblox to the next server: turned
	     on in Roblox's own menu mid-round, it was ignored until then. Guarded
	     the way OrdersController guards TopbarInset — a changed signal on a
	     property the running engine does not have throws — and losing it costs
	     only the mid-session follow, never the seed. ]]
	local ok, reducedChanged = pcall(function()
		return GuiService:GetPropertyChangedSignal("ReducedMotionEnabled")
	end)
	if ok and reducedChanged then
		trove:connect(reducedChanged, function()
			if state.followsRoblox then
				followRoblox()
			end
		end)
	end

	--[[ The rows follow the input while the panel is up, and a held step button
	     lets go when the finger lifts, wherever on the screen that happens:
	     UserInputService hears the end of the very press that began it, which the
	     button itself does not once the finger has slid off. ]]
	local input = Registry.find("InputController")
	if input and input.schemeChanged then
		trove:add(input.schemeChanged:connect(followScheme))
	end
	trove:connect(UserInputService.InputEnded, endHold)

	-- Not on the press a row was waiting for, whichever of the two listeners hears it first.
	trove:add(WayBack.on(gui, function()
		if not state.capturing and os.clock() - state.heardAt >= CAPTURE_GRACE then
			SettingsController:close()
		end
	end))
	trove:add(TabKeys.on(gui, tabHolder, function(step: number)
		-- Nor on that press: a row waiting for its key is to hear LB like any other.
		if state.capturing then
			return false
		end
		renderCategory(TabKeys.beside(SettingsConfig.Categories, state.category, step))
		UiSound.play(AudioConfig.UI.MenuHover)
		return firstRowButton
	end, LAYOUT.PanelPadding))

	--[[
		Opening it mid-round.

		O rather than Escape, which belongs to Roblox and cannot be taken. The
		view/select button is the pad's equivalent and is the one face button
		Roblox leaves alone — Start is its own menu.
	]]
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		--[[ A capture has to see the key BEFORE the processed check: the panel is
		     focused while it is up, so every press arrives marked processed, and
		     honouring that would mean nothing could ever be bound. ]]
		if state.capturing then
			if os.clock() - state.captureAt < CAPTURE_GRACE then
				return
			end
			state.heardAt = os.clock()
			if input.KeyCode == Enum.KeyCode.Escape then
				endCapture()
				return
			end
			-- A stick with a thumb resting on it is not somebody choosing a button.
			if input.KeyCode == Enum.KeyCode.Thumbstick1 or input.KeyCode == Enum.KeyCode.Thumbstick2 then
				return
			end
			if input.KeyCode ~= Enum.KeyCode.Unknown then
				completeCapture(input.KeyCode)
			elseif
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.MouseButton2
				or input.UserInputType == Enum.UserInputType.MouseButton3
			then
				completeCapture(input.UserInputType)
			end
			return
		end

		if processed then
			return
		end
		--[[ O only. The pad's View button opens the pause menu, whose SETTINGS
		     entry is the pad's way in; toggling here as well opened both
		     screens on one tap. ]]
		if input.KeyCode == Enum.KeyCode.O then
			if not state.open then
				--[[ Not over the escape cutscene, and before anything below is
				     touched: open() would refuse anyway, but only after this had
				     shut a pause menu still holding the solo pause. ]]
				if cutsceneRunning() then
					return
				end
				--[[ The pause menu's own SETTINGS entry closes it first; the
				     hotkey opened this UNDER it, and Resume then handed the
				     round its input back beneath an open settings panel. Any
				     other full panel up already owns the screen. Not REQUISITIONS
				     at the ready gate, or the page that is there in its place once:
				     they open by themselves there, and this comes up in front of
				     them, as it does from the pause menu. ]]
				local gate = Workspace:GetAttribute(Attributes.Game.ReadyHold) == true
				local brief = Registry.find("BriefController")
				for _, name in COVERING_PANELS do
					local passed = gate and name == "RequisitionController"
						or name == "BriefController" and brief ~= nil and brief:leavesControls()
					local controller = if passed then nil else Registry.find(name)
					if controller and typeof(controller.isOpen) == "function" then
						local ok, open = pcall(controller.isOpen, controller)
						if ok and open == true then
							return
						end
					end
				end
				local pause = Registry.find("PauseController")
				if pause and typeof(pause.isOpen) == "function" and pause:isOpen() then
					-- As SETTINGS on its list: the round stays stopped, and the list comes back.
					pcall(pause.choose, pause, "Settings")
					return
				end
			end
			SettingsController:toggle()
		end
	end)

	--[[
		CameraController re-applies LockFirstPerson every time the survivor state
		changes — on a death, on a revive, on a respawn — and LockFirstPerson pins
		the cursor to the middle of the screen, which used to make this panel
		unclickable when one of those landed while it was open.

		The old shape was a deferred re-take that raced CameraController's handler
		for the same signal and hoped to land second. CameraController now asks
		whether a screen is holding the mouse and leaves the camera alone while
		one is, so there is nothing to race.
	]]
	trove:connect(player:GetAttributeChangedSignal(Attributes.Player.State), function()
		if state.open then
			FreeCursor.take(restore)
		end
	end)

	--[[ Re-fitted on every viewport change, and re-POINTED rather than re-added
	     when the camera is replaced — which happens on death, on spectate and on
	     rejoin. Connecting a second time per camera would leave one live handler
	     per death by the end of a round. ]]
	local viewportConnection: RBXScriptConnection? = nil
	local function watchViewport()
		if viewportConnection then
			viewportConnection:Disconnect()
			viewportConnection = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshPanelSize)
		end
		refreshPanelSize()
	end
	trove:add(function()
		if viewportConnection then
			viewportConnection:Disconnect()
			viewportConnection = nil
		end
	end)
	trove:connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), watchViewport)
	watchViewport()
end

function SettingsController:destroy()
	setSuppressed(false)
	claimCursor(false)
	rowTrove:destroy()
	table.clear(tabs)
	table.clear(rows)
	trove:destroy()
end

Registry.register("SettingsController", SettingsController)

return SettingsController
