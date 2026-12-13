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
	The one setting with a server side, and the only one that leaves this
	machine. The client says what it wants; the server validates it against the
	same SettingsConfig table and applies it to damage arriving at that player
	and nothing else. It cannot make anybody stronger — see SettingsConfig's
	header.

	── REBINDING ───────────────────────────────────────────────────────────────
	A keybind row captures the next input and hands it to InputController:rebind,
	preserving the keys of the OTHER families: rebinding RELOAD to T must not
	silently take the gamepad's X button away from it. A key already spoken for
	is refused with the name of the verb that owns it rather than being stolen,
	because stealing it can leave that verb with nothing bound to it at all.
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
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local SettingsConfig = require(Shared.Config.SettingsConfig)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.GamepadFocus)
local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)
local FreeCursor = require(script.Parent.FreeCursor)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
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
local TAB_HEIGHT = PANEL.TabHeight
local FOOTER_HEIGHT = PANEL.FooterHeight

local ROW_HEIGHT = PANEL.RowHeight
local ROW_HEIGHT_TOUCH = PANEL.RowHeightTouch

local STEP_BUTTON = 30
local STEP_BUTTON_TOUCH = 40

--[[ How many presses it takes to cross a slider end to end. Twenty is fine
     enough that nobody feels the steps and coarse enough that a volume can be
     set with a thumb in about a second. ]]
local SLIDER_STEPS = 20

-- How long a refusal or a hint stays in a row before the row goes back to
-- showing its value.
local FLASH_SECONDS = 1.6

--[[ Inputs arriving within this long of a capture starting are the CLICK that
     started it, not the key being bound. Without it, opening the capture with
     the mouse instantly binds mouse 1. ]]
local CAPTURE_GRACE = 0.2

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
	--[[ REDUCE MOTION has no saved answer and follows Roblox's own switch. Set
	     by init and by RESET DEFAULTS, cleared by the row's first change. ]]
	followsRoblox = false,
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

local function isTouch(): boolean
	local input = Registry.find("InputController")
	if not input or typeof(input.isTouchScheme) ~= "function" then
		return false
	end
	local ok, touch = pcall(input.isTouchScheme, input)
	return ok and touch == true
end

local function rowHeight(): number
	return if isTouch() then ROW_HEIGHT_TOUCH else ROW_HEIGHT
end

--[[ The tallest category, which is what the panel sizes itself to hold. Counted
     once rather than per resize: the config is frozen. ]]
local function tallestCategory(): number
	local most = 0
	for _, category in SettingsConfig.Categories do
		most = math.max(most, #SettingsConfig.inCategory(category))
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
	local wanted = chrome + tallestCategory() * rowHeight()
	local ceiling = if viewport then viewport.Y * PANEL.HeightScale else wanted

	panel.Size = UDim2.fromOffset(width, math.min(wanted, ceiling))
end

-- ── persistence ─────────────────────────────────────────────────────────────

--[[
	Preferences with no data store and no server round trip.

	TeleportService's teleport settings are client-side and survive a teleport,
	which is exactly the lifetime that matters: this game moves players between
	servers to fill a round, and a sensitivity that reset every time the
	matchmaker did its job would read as the game forgetting.

	They do NOT survive rejoining from the website, which is the honest limit of
	doing this without a DataStore. Every touch is wrapped because the API throws
	rather than returning nil in contexts where it is unavailable; the in-memory
	table is the real store either way.
]]
local function loadSetting(key: string, default: any): any
	local ok, value = pcall(TeleportService.GetTeleportSetting, TeleportService, SETTING_PREFIX .. key)
	if ok and typeof(value) == typeof(default) then
		return value
	end
	return default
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

--[[ What a keybind row shows: the key a keyboard-and-mouse player would press.
     A row whose verb is gamepad-only prints its pad button instead of a dash,
     because "nothing" and "not on this device" are different answers. ]]
local function boundKeyText(action: string): string
	local binding = bindingFor(action)
	if not binding then
		return "—"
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

--[[ The verb a key is already spoken for by, or "". Used to refuse a rebind
     rather than steal the key — stealing it can leave the other verb with
     nothing bound at all, which is a worse outcome than "that one is taken". ]]
local function actionUsingKey(key: any, exceptAction: string): string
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
					return binding.action
				end
			end
		end
	end
	return ""
end

-- ── applying ────────────────────────────────────────────────────────────────

--[[
	The gore budget, from the two settings that feed it.

	Quality is the player's ceiling on particle count; gore is whether bodies
	come apart at all. LOW gore halves the particles as well as keeping the
	limbs on, because "less gore" that sprays the same amount of blood is not
	less gore.

	Debris takes the quality and nothing else. A window breaking is not gore,
	and a player who turned the blood off has not asked for glass that breaks
	into nothing — so neither GORE setting touches it, and there is no switch
	that turns it off: EFFECT QUALITY's LOW thins it to the fewest pieces that
	still read as a break.
]]
local function applyGoreBudget()
	local quality = SettingsConfig.Quality[values.quality] or 1
	local scale = quality
	if values.gore == "LOW" then
		scale *= 0.5
	end
	callController("GoreController", "setEnabled", values.gore ~= "OFF")
	callController("GoreController", "setGibs", values.gore == "FULL")
	callController("GoreController", "setQuality", scale)
	--[[ And the lens, which is drawn by OverlayController rather than by the gore
	     controller — it owns the layer the vignette composites on. Without this
	     the setting takes the gibs away and leaves the player looking through the
	     blood. ]]
	callController("OverlayController", "setBloodEnabled", values.gore ~= "OFF")
	callController("DebrisController", "setQuality", quality)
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
	"CodesController",
	"ShopController",
	"LoadoutController",
	"CareerController",
	"PlayController",
	"BackpackController",
	"RequisitionController",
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
	elseif key == "screenShake" then
		callController("CameraController", "setShakeEnabled", value == true)
		--[[ And the interface's own jolts — a panel knocked by a Tank punch, the
		     results slamming down. A player who turned the camera kick off has
		     said what they think of the screen moving under them, and a HUD that
		     kept shaking would be the same complaint in a different place.
		     Called directly rather than through callController: UiMotion is a
		     module this file requires, not a controller that might be missing. ]]
		UiMotion.setShake(value == true)
	elseif key == "reduceMotion" then
		--[[ The only writer. Everything that animates reads it back through
		     UiMotion.isReduced(), so no feature has to know this file exists. ]]
		UiMotion.setReduced(value == true)
	elseif key == "damageNumbers" then
		callController("HitmarkerController", "setDamageNumbersEnabled", value == true)
	elseif key == "showOrders" then
		callController("OrdersController", "setEnabled", value == true)
	elseif key == "nametags" then
		--[[ FULL, COMPACT or OFF, already coerced to one of the three. Replayed
		     by start() with every other setting, so a saved OFF is in force
		     before the first prep rather than after the panel is opened. ]]
		callController("NametagController", "setMode", value)
	elseif key == "masterVolume" then
		callController("MainMenuController", "setMasterVolume", value)
	elseif key == "musicVolume" then
		callController("MusicController", "setVolume", value)
		--[[ Silence stops the cue machine as well as muting it. A mixer running
		     at zero volume is a stack of streaming sounds nobody can hear, which
		     on a phone is bandwidth and CPU spent on nothing. ]]
		callController("MusicController", "setEnabled", value > 0)
	elseif key == "sensitivity" then
		UserInputService.MouseDeltaSensitivity = math.clamp(value, 0.05, 10)
	elseif key == "toggleSprint" then
		callController("InputController", "setSprintToggle", value == true)
	elseif key == "toggleCrouch" then
		callController("InputController", "setCrouchToggle", value == true)
	elseif key == "subtitles" then
		callController("SubtitleController", "setEnabled", value == true)
	elseif key == "difficulty" then
		--[[ The only setting that leaves this machine. The server validates it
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
	elseif definition.key == "sensitivity" then
		return string.format("%.2f", value)
	end
	return string.format("%d%%", math.floor(value * 100 + 0.5))
end

local function refreshRow(row: any)
	local definition = row.definition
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
		row.fill.Size = UDim2.new(math.clamp(alpha, 0, 1), 0, 1, 0)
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

local function setValue(key: string, raw: any, silent: boolean?)
	local value = SettingsConfig.coerce(key, raw)
	if value == nil or values[key] == value then
		return
	end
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
	if not silent then
		UiSound.play(AudioConfig.UI.MenuHover)
	end
	SettingsController.changed:fire(key, value)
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

local function stepValue(definition: any, direction: number)
	local min = definition.min or 0
	local max = definition.max or 1
	local step = (max - min) / SLIDER_STEPS
	setValue(definition.key, math.clamp(values[definition.key] + step * direction, min, max), true)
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

	The two refusals are deliberate. Escape belongs to Roblox — binding it means
	losing the platform menu — and a key another verb already owns is refused
	with that verb's name rather than taken, because taking it can leave that
	verb unbound entirely.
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

	local owner = actionUsingKey(key, action)
	if owner ~= "" then
		state.capturing = nil
		flashRow(row, string.upper(owner) .. " HAS IT", COLOR.Danger)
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

local function buildRow(definition: any, index: number): any
	local height = rowHeight()
	local holder = Widgets.button(list, definition.key)
	--[[ Short of the full width by the scrollbar, so a value hard against the
	     right edge is not half-covered by it on the categories that scroll. ]]
	holder.Size = UDim2.new(1, -(PANEL.ScrollBarWidth + LAYOUT.ElementGap), 0, height)
	holder.LayoutOrder = index

	local label = Widgets.label(holder, "Label", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	label.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 0)

	--[[ A row with a line of explanation stacks; one without centres. Two layouts
	     rather than one with an empty second line, because a label floating above
	     the space where a blurb would have been reads as a rendering fault. ]]
	local blurbLabel: TextLabel? = nil
	if definition.blurb then
		label.Size = UDim2.new(0.55, 0, 0, TEXT.Large + 4)
		label.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 4)

		local blurb = Widgets.label(holder, "Blurb", FONT.Body, TEXT.Tiny, COLOR.TextDim)
		blurb.Position = UDim2.fromOffset(LAYOUT.PanelPadding, TEXT.Large + 2)
		blurb.Size = UDim2.new(0.62, 0, 0, TEXT.Body)
		blurb.Text = definition.blurb
		blurbLabel = blurb
	else
		label.Size = UDim2.new(0.55, 0, 1, 0)
	end
	label.Text = definition.label

	local value = Widgets.label(holder, "Value", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 0)
	value.Size = UDim2.new(0.3, 0, 1, 0)
	value.TextXAlignment = Enum.TextXAlignment.Right

	local rule = Widgets.frame(holder, "Rule", COLOR.Border, 0.4)
	rule.AnchorPoint = Vector2.new(0, 1)
	rule.Position = UDim2.new(0, 0, 1, 0)
	rule.Size = UDim2.new(1, 0, 0, LAYOUT.BorderThickness)

	local row = {
		definition = definition,
		button = holder,
		value = value,
		blurb = blurbLabel,
		fill = nil,
		flashUntil = nil,
	}

	if definition.kind == "slider" then
		--[[
			Two buttons and a bar, rather than a draggable track.

			A track you drag is a mouse widget. On a phone it fights the list's own
			scroll for the same gesture, and on a controller there is nothing to
			drag WITH — the pad can select a button and press it, which is the
			whole interaction model. Stepping works identically on all three, and
			twenty steps is fine enough that nobody feels them.
		]]
		local buttonSize = if isTouch() then STEP_BUTTON_TOUCH else STEP_BUTTON
		value.Position = UDim2.new(1, -(LAYOUT.PanelPadding + buttonSize * 2 + LAYOUT.ElementGap * 2), 0, 0)
		value.Size = UDim2.new(0, 70, 1, 0)

		local track = Widgets.frame(holder, "Track", COLOR.Border, 0.2)
		if definition.blurb then
			--[[ Under the value and its step buttons when the row has a blurb:
			     the left column holds the blurb, and the bar drew through it. ]]
			track.AnchorPoint = Vector2.new(1, 1)
			track.Position = UDim2.new(1, -LAYOUT.PanelPadding, 1, -3)
			track.Size =
				UDim2.fromOffset(70 + buttonSize * 2 + LAYOUT.ElementGap * 2, LAYOUT.BorderThickness * 2)
		else
			track.Position = UDim2.fromOffset(LAYOUT.PanelPadding, height - 10)
			track.Size = UDim2.new(0.55, 0, 0, LAYOUT.BorderThickness * 2)
		end
		row.fill = Widgets.frame(track, "Fill", COLOR.Accent, 0)
		row.fill.Size = UDim2.new(0, 0, 1, 0)

		local function stepButton(name: string, text: string, offsetFromRight: number, direction: number)
			local step = Widgets.button(holder, name)
			step.AnchorPoint = Vector2.new(1, 0.5)
			step.Position = UDim2.new(1, -offsetFromRight, 0.5, 0)
			step.Size = UDim2.fromOffset(buttonSize, buttonSize)
			step.BackgroundColor3 = COLOR.PanelRaised
			step.BackgroundTransparency = PANEL.RaisedFill
			--[[ Outlined, like every other raised surface in this interface. It
			     used to be an opaque tile with no border, which was the only
			     pressable thing in the game drawn that way — and at the shared
			     fill an unbordered tile is nearly invisible against the panel. The
			     border is what says "button" at 30 pixels square. ]]
			Widgets.outlineHover(rowTrove, step, Widgets.stroke(step, COLOR.Border))
			step.Font = FONT.Heading
			step.TextSize = TEXT.Large
			step.TextColor3 = COLOR.TextPrimary
			step.Text = text
			rowTrove:connect(step.Activated, function()
				stepValue(definition, direction)
			end)
			return step
		end

		stepButton("Down", "−", LAYOUT.PanelPadding + buttonSize + LAYOUT.ElementGap, -1)
		stepButton("Up", "+", LAYOUT.PanelPadding, 1)

		--[[ The row itself is not a button for a slider: there is no sensible
		     answer to "the player pressed the volume". Selection lands on the two
		     step buttons instead, which is also what a controller wants. ]]
		holder.Selectable = false
	elseif definition.kind == "keybind" then
		rowTrove:connect(holder.Activated, function()
			beginCapture(row)
		end)
	else
		rowTrove:connect(holder.Activated, function()
			cycleValue(definition)
		end)
	end

	Widgets.rowHover(rowTrove, holder)

	refreshRow(row)
	return row
end

local function releaseRows()
	rowTrove:clean()
	for _, row in rows do
		row.button:Destroy()
	end
	table.clear(rows)
	firstRowButton = nil
end

local function renderCategory(category: string)
	state.category = category
	endCapture()
	releaseRows()

	for index, definition in SettingsConfig.inCategory(category) do
		local row = buildRow(definition, index)
		table.insert(rows, row)
		--[[ A slider row is not itself selectable — its two step buttons are —
		     so the pad's landing spot is the first row that can take it. ]]
		if not firstRowButton and row.button.Selectable then
			firstRowButton = row.button
		end
	end
	if not firstRowButton and rows[1] then
		firstRowButton = rows[1].button:FindFirstChild("Down") :: TextButton?
	end

	list.CanvasPosition = Vector2.zero
	list.CanvasSize = UDim2.fromOffset(0, #rows * rowHeight())
	--[[ Row height follows the input scheme, so the panel that holds them has to
	     be re-fitted whenever they are rebuilt. ]]
	refreshPanelSize()

	for _, tab in tabs do
		local selected = tab.category == category
		tab.label.TextColor3 = if selected then COLOR.AccentBright else COLOR.TextSecondary
		tab.underline.BackgroundTransparency = if selected then 0 else 1
	end

	hint.Text = if category == "CONTROLS"
		then "SELECT A ROW, THEN PRESS THE KEY YOU WANT"
		else "CHANGES APPLY IMMEDIATELY"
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
	--[[ Rebuilt on every open rather than once at boot: the row heights and the
	     step buttons are sized for the scheme the player is using, and somebody
	     who picked up a controller between two openings should get the bigger
	     targets without having to rejoin. ]]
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

--[[ Everything back to the shipped defaults except the keymap — see below.
     Applied through the same path as a click, so nothing can be reset in the
     store and left running in the game. ]]
function SettingsController:resetDefaults()
	for _, definition in SettingsConfig.Definitions do
		if definition.kind == "keybind" then
			--[[ A keybind's default is the empty string, which means "whatever
			     InputController shipped with" — and that is a keymap this file
			     cannot reconstruct, because the row it replaced is gone. Left
			     alone rather than pretended about. ]]
			continue
		end
		if definition.key == "reduceMotion" then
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
			continue
		end
		setValue(definition.key, definition.default, true)
	end
	renderCategory(state.category)
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

-- ── build ───────────────────────────────────────────────────────────────────

local function buildTab(category: string, index: number, total: number)
	local holder = Widgets.button(tabHolder, category)
	holder.Size = UDim2.new(1 / total, 0, 1, 0)
	holder.Position = UDim2.new((index - 1) / total, 0, 0, 0)

	local label = Widgets.label(holder, "Label", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = category

	local underline = Widgets.frame(holder, "Underline", COLOR.Accent, 1)
	underline.AnchorPoint = Vector2.new(0.5, 1)
	underline.Position = UDim2.new(0.5, 0, 1, 0)
	underline.Size = UDim2.new(0.7, 0, 0, LAYOUT.BorderThickness * 2)

	local tab = { category = category, label = label, underline = underline, button = holder }
	trove:connect(holder.Activated, function()
		if state.category ~= category then
			renderCategory(category)
			UiSound.play(AudioConfig.UI.MenuHover)
		end
	end)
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

	list = Widgets.scroller(panel, "Rows")
	list.Position = UDim2.fromOffset(0, HEADER_HEIGHT + TAB_HEIGHT + 6)
	list.Size = UDim2.new(1, 0, 1, -(HEADER_HEIGHT + TAB_HEIGHT + FOOTER_HEIGHT + 8))
	Widgets.list(list)

	--[[ The footer, drawn the way the shop's is: a hairline across the panel, a
	     hint on the left, one action on the right. Both were floating against the
	     bottom edge with nothing separating them from the last row. ]]
	local footRule = Widgets.frame(panel, "FootRule", COLOR.Border, 0)
	footRule.AnchorPoint = Vector2.new(0, 1)
	footRule.Position = UDim2.new(0, 0, 1, -FOOTER_HEIGHT)
	footRule.Size = UDim2.new(1, 0, 0, LAYOUT.BorderThickness)

	hint = Widgets.label(panel, "Hint", FONT.Body, TEXT.Small, COLOR.TextDim)
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.new(0, LAYOUT.PanelPadding, 1, 0)
	hint.Size = UDim2.new(0.62, 0, 0, FOOTER_HEIGHT)
	hint.Text = ""

	local reset = Widgets.button(panel, "Reset")
	reset.AnchorPoint = Vector2.new(1, 1)
	reset.Position = UDim2.new(1, -LAYOUT.PanelPadding, 1, 0)
	reset.Size = UDim2.fromOffset(140, FOOTER_HEIGHT)
	local resetLabel = Widgets.label(reset, "Label", FONT.Body, TEXT.Small, COLOR.TextDim)
	resetLabel.Size = UDim2.fromScale(1, 1)
	resetLabel.TextXAlignment = Enum.TextXAlignment.Right
	resetLabel.Text = "RESET DEFAULTS"
	Widgets.hover(trove, reset, resetLabel, COLOR.Accent)
	trove:connect(reset.Activated, function()
		SettingsController:resetDefaults()
	end)

	refreshPanelSize()
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function SettingsController:init()
	build()
	for _, definition in SettingsConfig.Definitions do
		values[definition.key] =
			SettingsConfig.coerce(definition.key, loadSetting(definition.key, definition.default))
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

		Asked of TeleportService directly rather than through loadSetting, which
		cannot tell "nothing saved" from "saved false" — and that difference is the
		whole point. Both reads are pcall'd: the teleport store throws where it is
		unavailable, and so may the switch (robloxReducedMotion).
	]]
	local savedOk, saved =
		pcall(TeleportService.GetTeleportSetting, TeleportService, SETTING_PREFIX .. "reduceMotion")
	if not (savedOk and typeof(saved) == "boolean") then
		state.followsRoblox = true
		values.reduceMotion = robloxReducedMotion()
	end
end

function SettingsController:start()
	--[[ Applied once here as well as on every change, so a preference restored
	     from the last server is in force before the first shot rather than the
	     first time the panel is opened. ]]
	for _, definition in SettingsConfig.Definitions do
		applySetting(definition.key, values[definition.key])
	end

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

	--[[
		Opening it mid-round.

		O rather than Escape, which belongs to Roblox and cannot be taken without
		taking the platform menu with it. The view/select button is the pad's
		equivalent and is the one face button Roblox leaves alone — Start is its
		own menu.
	]]
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		--[[ A capture has to see the key BEFORE the processed check: the panel is
		     focused while it is up, so every press arrives marked processed, and
		     honouring that would mean nothing could ever be bound. ]]
		if state.capturing then
			if os.clock() - state.captureAt < CAPTURE_GRACE then
				return
			end
			if input.KeyCode == Enum.KeyCode.Escape then
				endCapture()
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

		--[[ B closes it, which is what B does on every console screen there has
		     ever been. Checked before the processed guard because the panel is
		     focused while it is up, so its own presses arrive marked processed —
		     and a pad player who cannot back out of a menu is stuck in it. ]]
		if state.open and input.KeyCode == Enum.KeyCode.ButtonB then
			SettingsController:close()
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
				     other full panel up already owns the screen. ]]
				for _, name in COVERING_PANELS do
					local controller = Registry.find(name)
					if controller and typeof(controller.isOpen) == "function" then
						local ok, open = pcall(controller.isOpen, controller)
						if ok and open == true then
							return
						end
					end
				end
				local pause = Registry.find("PauseController")
				if pause and typeof(pause.isOpen) == "function" and pause:isOpen() then
					pcall(pause.close, pause)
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
