--!nonstrict
--[[
	LoadoutController — the three kits you keep, and the one you spawn with.

	Two screens in one file because they are two views of one thing:

	  THE PANEL   opened from the main menu, and ALSO from the round-start
	              picker's EDIT button — which is why it claims the cursor and
	              suppresses the round on open. Mid-round there is no menu
	              holding either, and a full-screen editor over a locked
	              first-person camera is one nobody can click. Three loadouts
	              down the left, the
	              selected one's three slots on the right — primary, sidearm and
	              melee — and a weapon picker that takes over the right-hand side
	              when you change one.
	  THE PICKER  a strip along the bottom while a round is starting. Three
	              buttons, no editing. It is the answer to "which one am I taking
	              in" asked at the only moment it matters.

	── AND IT HANGS IN INVENTORY ────────────────────────────────────────────────
	From the menu the editor is the first page of UI/InventoryController: what is
	in the panel here (`hung.body`) is taken out of it and hung in that page, and
	put back when the page goes (`hang`, `takeDown`). It is the same editor, so
	everything below is true of both. EDIT at the start of a round still opens it
	in its own panel, and so does the menu's row with InventoryConfig switched off.

	── WHY THE PICKER IS NOT A MODAL ────────────────────────────────────────────
	A round starting is not a good moment to cover the screen. The strip sits at
	the bottom, takes no input away from anything, and goes when the round starts
	or when you have chosen — so a player who ignores it entirely loses nothing
	and spawns with whatever they had.

	── THE LIST SHOWS WHAT YOU CANNOT AFFORD ────────────────────────────────────
	Every weapon in the roster appears in the slot picker, with what you have not
	bought greyed and priced. A list that hid them would never tell anybody what
	to save for, and the shop is one button away.

	── NOTHING IS EDITED IN PLACE ───────────────────────────────────────────────
	Changing a slot builds a COPY of the loadout, sends it, and waits for the
	sync. ProfileController's table is never written to by this file, so a screen
	closed halfway through an edit leaves nothing half-changed behind it.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AbilityConfig = require(Shared.Config.AbilityConfig)
local AudioConfig = require(Shared.Config.AudioConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local GunBuild = require(Shared.Util.GunBuild)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local LoadoutConfig = require(Shared.Config.LoadoutConfig)
local PassConfig = require(Shared.Config.PassConfig)
local Registry = require(Shared.Util.Registry)
local Signal = require(Shared.Util.Signal)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local Covering = require(script.Parent.Covering)
local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local ScaleLayer = require(script.Parent.ScaleLayer)
local SmithStore = require(script.Parent.SmithStore)
local TabKeys = require(script.Parent.TabKeys)
local TopStack = require(script.Parent.TopStack)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local WeaponPreview = require(script.Parent.WeaponPreview)
local TouchLayout = require(script.Parent.TouchLayout)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize
local ROUND = Enums.RoundState

local player = Players.LocalPlayer

-- ── layout, in reference pixels ─────────────────────────────────────────────
--[[ The two numbers that are this screen's own: three cards beside a preview
     column, and how tall that is worth growing. The chrome around them comes
     from UITheme.Panel. ]]
local PANEL_WIDTH = 820
local PANEL_MAX_HEIGHT = 520

local HEADER_HEIGHT = PANEL.HeaderHeight

local CARD_WIDTH = 0.32
local CARD_HEIGHT = 96
local CARD_GAP = 10
-- The line under the three cards that LB and RB stand at the ends of on a controller.
local CARD_KEYS_HEIGHT = 20

--[[ The ACTIVE badge's width. A constant because the card title has to reserve
     it: the title is left-aligned and the badge is right-aligned inside the same
     card, and a title sized as though the badge were 18px wide draws straight
     through it — which is how card one read "LOADOUTACTIVE". ]]
local BADGE_WIDTH = 46

local SLOT_HEIGHT = 52
--[[ Between two slot rows. A constant now rather than a 6 written into the
     position expression, because the canvas the rows scroll inside has to add
     it up and a gap that lives in two places is a gap that stops matching. ]]
local ROW_GAP = 6
local ACTIVE_HEIGHT = 38
local PICK_ROW_HEIGHT = 38
--[[
	The touch sizes on this screen, measured rather than guessed.

	The whole panel is drawn at ScaleLayer's 0.75 floor on a phone, so a
	reference pixel is three quarters of a real one and PANEL.RowHeightTouch —
	the standard four other panels use — works out to 42 real pixels.

	Editing a loadout means hitting four controls in sequence, and only the
	loadout card cleared that. 50 was already a touch size somebody had thought
	about; it is 38 real and still short. BACK was never given one at all: at 22
	reference pixels it is SIXTEEN real, so a player could open the weapon picker
	on a phone and then struggle to get out of it.
]]
local PICK_ROW_HEIGHT_TOUCH = PANEL.RowHeightTouch
local SLOT_HEIGHT_TOUCH = PANEL.RowHeightTouch
local BACK_HEIGHT_TOUCH = PANEL.RowHeightTouch
local ACTIVE_HEIGHT_TOUCH = PANEL.RowHeightTouch

--[[
	How tall the weapon preview is, as a fraction of the right-hand column.

	Cut from 0.44 when melee became a third slot. Three 52-pixel slot rows are
	168 pixels rather than 110, and on a phone — where the panel is 430 reference
	pixels rather than 520 — the bottom row landed exactly on the SET ACTIVE
	button. The picture gives up the difference because it is the thing that
	degrades most gracefully.
]]
local PREVIEW_HEIGHT = 0.38

--[[
	The round-start picker: how long it stays up. How big it is and where it goes
	are UI/TouchLayout's (loadout), which knows what else is on the screen then.

	It used to be a 640×74 strip of three unlabelled cards with a two-digit clock
	in the corner, clickable and nothing else. On a controller or a phone there
	was no way to answer it at all, and on a keyboard the fastest way to change
	loadout was to ignore it and open the full screen. A question nobody can
	answer is worse than no question.

	It is now a card with real presence, a timer you can see running out, number
	keys, gamepad focus, and a way through to the full editor. It still does NOT
	block input: the round is starting, players are moving around the safe room,
	and a modal that traps them there would be the wrong trade for a convenience.
]]
local PICKER_SECONDS = 14
-- The gap the two footer labels keep between them.
local FOOTER_GAP = 16
--[[ What a line of it is allowed for over its measure. A phone draws the type at
     three quarters of the size it was measured at, and so small it can come out a
     little wider than its share: TAP TO CHOOSE, in a box of exactly its measured
     width, lost its last word. ]]
local TYPE_SLACK = 1.06
-- What the right one says, the most that fits first.
local PICKER_HINTS = table.freeze({
	finger = table.freeze({ "TAP TO CHOOSE" }),
	keys = table.freeze({ "◄ ►  CHOOSE      ENTER  CONFIRM", "ENTER  CONFIRM" }),
})
--[[ Under this much of the window left, the bar and the clock turn to the danger
     colour. A quarter is late enough to mean something and early enough to still
     act on. ]]
local PICKER_URGENT = 0.25
--[[ How long the card stays up after the player answers, showing that it took
     the press. ]]
local PICKER_HOLD = 0.7

--[[
	Answering the picker from a keyboard: arrows to move, Enter to take it.

	NOT the number keys, which is the obvious design and the wrong one — 1, 2 and
	3 are already bound to the weapon slots (see InputController's DEFAULT_BINDINGS)
	and the picker is deliberately non-blocking, so a player pressing 2 in the safe
	room means "draw my pistol". Binding the same keys here would have done both
	things at once, every time, and the loadout half would have been invisible.

	Arrows are unbound during play and read as "move along a row" without being
	told. The cursor only appears once one is pressed: a mouse player never sees a
	highlight they did not ask for, and the moment somebody reaches for the
	keyboard the card row starts behaving like a keyboard control.
]]
local PICKER_STEP: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.Left] = -1,
	[Enum.KeyCode.Right] = 1,
}
local PICKER_CONFIRM: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Return] = true,
	[Enum.KeyCode.KeypadEnter] = true,
}

local LoadoutController = {}

--[[ Fires the moment the round-start loadout picker leaves the screen, whether
     the player chose, ran out the clock, or hit EDIT. RequisitionController
     waits on it: see setPickerVisible. ]]
LoadoutController.pickerClosed = Signal.new()

local trove = Trove.new()
local rowTrove = Trove.new()

local gui: ScreenGui
local panel: Frame
local right: Frame
local preview: WeaponPreview.Preview
local previewMissing: TextLabel
local slotRows: { any } = {}
--[[ The rows scroll.

     Three weapon slots fitted under the preview with the SET ACTIVE button
     below them, and the comment on PREVIEW_HEIGHT records how tight that
     already was on a phone — the bottom row "landed exactly on the SET ACTIVE
     button" when melee made it three. Abilities make it five, and no amount of
     shaving the picture makes five rows fit a 430-pixel panel.

     So the rows live in a scroller sized to whatever space there is. It costs
     one frame and stops this being a question every time the game grows another
     thing worth carrying. ]]
local slotScroll: ScrollingFrame
local cards: { any } = {}
local cardKeys: Frame
local pickList: ScrollingFrame
local pickTitle: TextLabel
local pickBack: TextButton
local activeButton: TextButton
-- To the workbench, with the gun in the window.
local smithButton: TextButton
local activeLabel: TextLabel

local pickerGui: ScreenGui
local pickerButtons: { any } = {}
local pickerClock: TextLabel
local pickerRoot: Frame
local pickerBarFill: Frame
local pickerFoot: TextLabel
local pickerHint: TextLabel
--[[ The heading, and EDIT: a word in it, or for a finger a cell of its own at the
     end of the cards (refreshPickerSize). ]]
local pickerHead: { title: TextLabel, edit: TextButton, word: TextLabel, edge: UIStroke }

--[[ The editor in a page of INVENTORY. `leave` is how that screen goes away when something here leads
     somewhere else; it is nil while the editor is in its own panel. ]]
local hung = {
	body = nil :: any,
	left = nil :: any,
	keys = nil :: any,
	place = nil :: any,
	size = nil :: any,
	leave = nil :: ((after: () -> ()) -> ())?,
}

local state = {
	open = false,
	-- Whether this panel has the round turned off. See setSuppressed.
	suppressed = false,
	--[[ Which of the three the panel is showing. Not the same as the ACTIVE one:
	     you edit one loadout while spawning with another, which is most of the
	     point of having three. ]]
	editing = 1,
	--[[ The slot whose weapon list is on screen, or "" when the two slot rows
	     are. The right-hand column is one of those two things and never both. ]]
	choosing = "",
	-- The gun in the window.
	shown = "",
	pickerUntil = 0,
	--[[ The full window, kept so the bar knows what fraction is left. Separate
	     from PICKER_SECONDS because opening the editor extends the deadline. ]]
	pickerWindow = PICKER_SECONDS,
	--[[ Set once the player answers. The card stays up for a beat afterwards
	     saying so, and a second press in that beat must not re-arm the timer. ]]
	pickerLocked = false,
	-- Whether the picker has been on top since it opened; see the countdown.
	pickerShown = false,
	-- EDIT opened the editor over the picker: pickerClosed waits for its close.
	deferPickerClosed = false,
	--[[ Where the keyboard cursor is, or 0 for "the keyboard has not been used".
	     Zero is not index 1: a mouse player must never see a highlight they did
	     not ask for, and the card row only starts looking like a keyboard control
	     once somebody presses an arrow. ]]
	pickerCursor = 0,
	--[[ Where the picker is (TouchLayout.loadout), and the two things that can move
	     under it on a phone, as they were then: the foot of the strip and the top of
	     the health bars. ]]
	pickerPlace = nil :: TouchLayout.Loadout?,
	pickerAbove = -1,
	pickerBelow = -1,
	firstCard = nil :: TextButton?,
}

-- ── small helpers ───────────────────────────────────────────────────────────

local function profile(): any
	return Registry.find("ProfileController")
end

--[[ What loadout `index` is called: the player's own name for it, or LOADOUT n
     until they give it one. Every place this screen prints a loadout's name goes
     through here, so a rename lands on the card, on the picker row and on the
     picker's footer at once. ]]
local function nameFor(index: number): string
	local store = profile()
	if store and typeof(store.getLoadoutName) == "function" then
		local ok, name = pcall(store.getLoadoutName, store, index)
		if ok and typeof(name) == "string" and name ~= "" then
			return name
		end
	end
	return LoadoutConfig.defaultName(index)
end

--[[ Which of the three is currently armed. Its own function because four places
     ask, and every one of them has to cope with a profile that has not loaded —
     defaulting to 1 rather than nil-indexing a card. ]]
local function activeIndex(): number
	local store = profile()
	return if store then store:getActiveIndex() else 1
end

local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

-- To another screen, out of whichever of the two places the editor is in.
local function goTo(name: string, ...: any)
	local words = table.pack(...)
	local function go()
		callController(name, "open", table.unpack(words, 1, words.n))
	end
	if hung.leave then
		hung.leave(go)
	else
		LoadoutController:close()
		go()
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

--[[ Which input the player is on right now, as InputController spells it. Empty
     when that controller is not up yet, which callers read as "not a gamepad" —
     the safe answer, since it costs a hint nobody needed rather than hiding one
     somebody did. ]]
local function scheme(): string
	local input = Registry.find("InputController")
	if not input or typeof(input.getScheme) ~= "function" then
		return ""
	end
	local ok, value = pcall(input.getScheme, input)
	return if ok and typeof(value) == "string" then value else ""
end

local function weaponName(weaponId: string?): string
	local definition = if typeof(weaponId) == "string" then WeaponConfig.get(weaponId) else nil
	return if definition then string.upper(definition.displayName) else "—"
end

--[[ What a slot is called on screen. A table rather than a chain of ifs now
     that there are three of them — the two-slot version returned "SIDEARM" for
     everything that was not a primary, which would have labelled the new melee
     row a sidearm. ]]
local SLOT_LABEL = {
	[Enums.Slot.Primary] = "PRIMARY",
	[Enums.Slot.Secondary] = "SIDEARM",
	[Enums.Slot.Melee] = "MELEE",
}

--[[
	Every row in the right-hand column, weapons then abilities.

	One descriptor list rather than two loops, because a row is a row: the same
	button, the same chevron, the same picker taking over the column when it is
	pressed. What differs is where the id comes from and what the picker lists,
	and that is two branches rather than a second half of this screen.

	Abilities last and labelled by number. They are the part of a kit you choose
	after the guns — and, unlike the guns, a slot is allowed to be empty.
]]
local ROWS: { { key: string, ability: number? } } = {}
for _, slot in LoadoutConfig.Slots do
	table.insert(ROWS, { key = slot, ability = nil })
end
for index, key in LoadoutConfig.AbilitySlots do
	table.insert(ROWS, { key = key, ability = index })
	SLOT_LABEL[key] = string.format("ABILITY %d", index)
end

--[[ The descriptor for a row key, or nil. The picker holds a KEY in
     state.choosing and has to get back from it to what kind of thing it is
     choosing. ]]
local function rowFor(key: string): any
	for _, entry in ROWS do
		if entry.key == key then
			return entry
		end
	end
	return nil
end

--[[ What an empty ability slot reads as. Not "NONE" on its own: a row that says
     nothing looks broken rather than available, and the whole point of showing
     an empty slot is that it is an invitation. ]]
local EMPTY_ABILITY = "— EMPTY —"

local function slotLabel(slot: string): string
	return SLOT_LABEL[slot] or string.upper(slot)
end

--[[ The loadout the panel is currently editing, as it exists on the server.
     Read fresh every time rather than cached: a sync can land between two
     draws, and a stale copy is how a screen shows a weapon you just replaced. ]]
local function editing(): LoadoutConfig.Loadout
	local store = profile()
	return if store then store:getLoadout(state.editing) else LoadoutConfig.sanitise(nil, nil)
end

-- ── drawing: the three cards ────────────────────────────────────────────────

local function refreshCards()
	local store = profile()
	local active = if store then store:getActiveIndex() else 1

	for index, card in cards do
		local loadout = if store then store:getLoadout(index) else LoadoutConfig.sanitise(nil, nil)
		card.primary.Text = weaponName(loadout[Enums.Slot.Primary])
		card.secondary.Text = weaponName(loadout[Enums.Slot.Secondary])
		card.melee.Text = weaponName(loadout[Enums.Slot.Melee])

		local isActive = index == active
		local isEditing = index == state.editing
		card.badge.Visible = isActive
		card.stroke.Color = if isEditing
			then COLOR.Accent
			elseif isActive then COLOR.BorderBright
			else COLOR.Border
		card.stroke.Thickness = if isEditing then SHAPE.Edge + 1 else SHAPE.Edge
		card.title.TextColor3 = if isEditing then COLOR.AccentBright else COLOR.TextPrimary
		--[[ Not while the player is inside the box. A refresh lands on every
		     profile sync, and rewriting the field under a cursor would delete
		     half a name somebody is in the middle of typing. ]]
		if not card.title:IsFocused() then
			local wanted = nameFor(index)
			if card.title.Text ~= wanted then
				card.title.Text = wanted
			end
		end
		if card.called then
			card.called.Text = card.title.Text
			card.called.Visible = not isEditing
			card.title.Visible = isEditing
		end
	end

	local isActive = state.editing == active
	activeLabel.Text = if isActive then "SPAWNING WITH THIS" else "SPAWN WITH THIS"
	activeLabel.TextColor3 = if isActive then COLOR.TextSecondary else COLOR.AccentBright
	activeButton.Selectable = not isActive
	activeButton.BackgroundTransparency = if isActive then 0.7 else 0.15
end

-- ── drawing: the two slot rows ──────────────────────────────────────────────

--[[ Not at the ready gate: this editor opens there over a round that waits for whoever is in it, and what
     closes it there goes on to REQUISITIONS. ]]
local function refreshSmith()
	local menu = Registry.find("MainMenuController")
	local up = menu ~= nil and typeof(menu.isOpen) == "function" and menu:isOpen() == true
	local store = profile()
	smithButton.Visible = up
		and state.choosing == ""
		and GunsmithConfig.takes(state.shown)
		and store ~= nil
		and store:owns(state.shown)
end

-- The gun as it is carried: with what was done to it at the workbench.
local function showPreviewFor(weaponId: string?)
	local gun = if weaponId then SmithStore:gun(weaponId) else nil
	local shown = preview:setWeapon(weaponId, gun and gun.text, gun and gun.tag)
	state.shown = weaponId or ""
	refreshSmith()
	previewMissing.Visible = not shown
	previewMissing.Text = "NO MODEL SUPPLIED"
end

local function refreshSlots()
	local loadout = editing()
	for _, row in slotRows do
		if row.ability then
			--[[ An ability row shows its cooldown rather than its damage. That is
			     the number a player is actually choosing between: what an ability
			     does is one word they already know, and how often they get it is
			     the decision. ]]
			local id = loadout[row.slot]
			local definition = if typeof(id) == "string" and id ~= "" then AbilityConfig.get(id) else nil
			row.value.Text = if definition then definition.displayName else EMPTY_ABILITY
			row.value.TextColor3 = if definition then COLOR.TextPrimary else COLOR.TextDim
			row.detail.Text = if definition
				then string.format("%d MIN COOLDOWN", math.max(definition.cooldown // 60, 1))
				else "NOTHING EQUIPPED"
		else
			local weaponId = loadout[row.slot]
			row.value.Text = weaponName(weaponId)
			row.value.TextColor3 = COLOR.TextPrimary
			local definition = GunBuild.definition(weaponId, SmithStore:gun(weaponId).text)
			row.detail.Text = if definition
				then string.format(
					"%s · %d DMG · %d RPM",
					string.upper(definition.class),
					definition.damage,
					math.floor(GunBuild.rate(definition) + 0.5)
				)
				else ""
		end
	end
	--[[ The primary is what the preview shows by default: it is the weapon a
	     player spends the round holding, and a sidearm in the window while the
	     rifle line sits above it reads as the wrong one being highlighted. ]]
	showPreviewFor(loadout[Enums.Slot.Primary])
end

-- ── drawing: the weapon picker ──────────────────────────────────────────────

local function releasePickRows()
	rowTrove:clean()
	for _, child in pickList:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
end

--[[ Writes one slot of the loadout being edited and sends the whole thing.
     A copy, never the stored table — see the header. ]]
local function chooseWeapon(slot: string, weaponId: string)
	local store = profile()
	if not store or not store:owns(weaponId) then
		return
	end
	--[[ Every key copied, not just the weapon slots. A loadout carries its two
	     abilities in the same flat table, and a rebuild that walked only
	     LoadoutConfig.Slots would send a loadout with no abilities in it — which
	     sanitise would accept, and which would silently unequip both of them
	     every time somebody changed a gun. ]]
	local next_: LoadoutConfig.Loadout = table.clone(editing())
	next_[slot] = weaponId

	store:setLoadout(state.editing, next_)
	UiSound.play(AudioConfig.UI.MenuConfirm)
	LoadoutController:_closePicker()
end

--[[ The same job as chooseWeapon for the other half of a kit. withAbility owns
     the copy and the move-rather-than-duplicate rule, so this is only the
     ownership check and the send. "" is always allowed: clearing a slot is not
     equipping anything and needs nothing to be owned. ]]
local function chooseAbility(slot: number, abilityId: string)
	local store = profile()
	if not store then
		return
	end
	if abilityId ~= LoadoutConfig.NoAbility and not store:ownsAbility(abilityId) then
		return
	end

	store:setLoadout(state.editing, LoadoutConfig.withAbility(editing(), slot, abilityId))
	UiSound.play(AudioConfig.UI.MenuConfirm)
	LoadoutController:_closePicker()
end

--[[
	One row of the ability picker.

	Deliberately the same shape as the weapon row above it — name on the left,
	state on the right, a locked row that opens the shop — because they are the
	same question asked about a different noun, and a player who has learned one
	list should not have to learn the other.

	The blurb is the detail line rather than the price, because five abilities is
	a short enough list to explain itself and a player choosing between SHIELD
	and CRYO BLAST is choosing between two sentences.
]]
local function buildAbilityPickRow(slot: number, abilityId: string, index: number)
	local store = profile()
	local empty = abilityId == LoadoutConfig.NoAbility
	local definition = if empty then nil else AbilityConfig.get(abilityId)
	local owned = empty or (store ~= nil and store:ownsAbility(abilityId))
	local height = if isTouch() then PICK_ROW_HEIGHT_TOUCH else PICK_ROW_HEIGHT

	local button = Widgets.button(pickList, if empty then "None" else abilityId)
	button.Size = UDim2.new(1, -(PANEL.ScrollBarWidth + LAYOUT.ElementGap), 0, height)
	button.LayoutOrder = index
	button.Selectable = owned == true
	Widgets.round(button, SHAPE.Row)
	local plate = Widgets.plate(button)

	local name = Widgets.label(button, "Name", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	name.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 0)
	name.Size = UDim2.new(0.42, 0, 1, 0)
	name.Text = if definition then definition.displayName else EMPTY_ABILITY
	name.TextColor3 = if owned then COLOR.TextPrimary else COLOR.TextDim

	local status = Widgets.label(button, "Status", FONT.Body, TEXT.Small, COLOR.TextDim)
	status.AnchorPoint = Vector2.new(1, 0)
	status.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 0)
	status.Size = UDim2.new(0.56, 0, 1, 0)
	status.TextXAlignment = Enum.TextXAlignment.Right
	status.TextTruncate = Enum.TextTruncate.AtEnd
	--[[ The empty row never says EQUIPPED, even when the slot is empty and it
	     technically is. "— EMPTY —  EQUIPPED" is a sentence that stops a player
	     mid-scroll to work out what it means, and the row is an ACTION — the one
	     that clears the slot — so it says what pressing it does. ]]
	if not definition then
		status.Text = "Carry nothing in this slot"
	elseif not owned then
		status.Text = "LOCKED · " .. EconomyConfig.format(definition.price)
	elseif editing()[LoadoutConfig.AbilitySlots[slot]] == abilityId then
		status.Text = "EQUIPPED"
		status.TextColor3 = COLOR.Accent
	else
		status.Text = definition.blurb
	end

	rowTrove:connect(button.Activated, function()
		if owned then
			chooseAbility(slot, abilityId)
		else
			--[[ Abilities are bought on their own panel, not in the weapon shop.
			     Sending a player to the shop for one would be sending them to a
			     screen that does not sell it. ]]
			UiSound.play(AudioConfig.UI.MenuBack)
			goTo("AbilityPanelController")
		end
	end)
	if owned then
		Widgets.rowHover(rowTrove, button, nil, plate)
	end
end

local function buildPickRow(slot: string, weaponId: string, index: number)
	local store = profile()
	local owned = store and store:owns(weaponId)
	local price = EconomyConfig.priceOf(weaponId)
	--[[ The other currency. A pack weapon has no catalogue row, so `price` is
	     nil for it and the row used to say a flat "LOCKED" — no cost, no way to
	     get it, and a press that opened a tab which does not stock it. Four
	     weapons behind a hundred Robux, drawn as four weapons behind nothing. ]]
	local pass = PassConfig.forWeapon(weaponId)
	local height = if isTouch() then PICK_ROW_HEIGHT_TOUCH else PICK_ROW_HEIGHT

	local button = Widgets.button(pickList, weaponId)
	button.Size = UDim2.new(1, -(PANEL.ScrollBarWidth + LAYOUT.ElementGap), 0, height)
	button.LayoutOrder = index
	button.Selectable = owned == true
	Widgets.round(button, SHAPE.Row)
	local plate = Widgets.plate(button)

	local name = Widgets.label(button, "Name", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	name.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 0)
	name.Size = UDim2.new(0.6, 0, 1, 0)
	name.Text = weaponName(weaponId)
	name.TextColor3 = if owned then COLOR.TextPrimary else COLOR.TextDim

	local status = Widgets.label(button, "Status", FONT.Numeric, TEXT.Small, COLOR.TextDim)
	status.AnchorPoint = Vector2.new(1, 0)
	status.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 0)
	status.Size = UDim2.new(0.38, 0, 1, 0)
	status.TextXAlignment = Enum.TextXAlignment.Right
	if owned then
		local current = editing()[slot] == weaponId
		status.Text = if current
			then "EQUIPPED"
			elseif pass then (if pass.weapon then "YOUR PASS" else "YOUR PACK")
			else ""
		status.TextColor3 = if current then COLOR.Accent else COLOR.TextDim
	elseif pass then
		local passStore = Registry.find("PassController")
		status.Text = "PASS · " .. (if passStore then passStore:priceText(pass.id) else "ROBUX")
	else
		status.Text = if price then "LOCKED · " .. EconomyConfig.format(price) else "LOCKED"
	end

	rowTrove:connect(button.Activated, function()
		if owned then
			chooseWeapon(slot, weaponId)
		else
			--[[ A locked row is not a dead row. Pressing it opens the shop on
			     the thing you just tried to equip, which is the only useful
			     thing it could do — and on the TAB that actually sells it,
			     because the two catalogues do not live under the same one. A
			     pack weapon sent somebody to PRIMARY, which stocks none of
			     them. ]]
			UiSound.play(AudioConfig.UI.MenuBack)
			-- The Dollars weapons too: nil left them on whatever tab was last
			-- looked at. And the row itself is selected, not the tab's first.
			local entry = EconomyConfig.get(weaponId)
			goTo(
				"ShopController",
				if pass then EconomyConfig.PassCategory elseif entry then entry.category else nil,
				if pass then pass.id else weaponId
			)
		end
	end)
	--[[ Only what can be picked lights up. A LOCKED row that highlights under the
	     cursor is a row promising something it will not do. It still updates the
	     preview, because seeing what you have not bought yet is the point. ]]
	if owned then
		Widgets.rowHover(rowTrove, button, nil, plate)
	end
	rowTrove:connect(button.MouseEnter, function()
		showPreviewFor(weaponId)
	end)
	--[[
		And on the PRESS, which is the half a finger has.

		The preview above is hover, and hover is a thing a mouse does. Whether
		Roblox synthesises MouseEnter from a tap is not something this code should
		be resting on either way — so the press says it outright, and a phone gets
		the same 3D model a desktop gets by pointing at the row.

		It also gives touch a way to LOOK without committing, which it did not
		have: press a row to see the weapon, slide the thumb off to cancel, lift
		on it to equip. Activated only fires when the finger comes up inside the
		button, so the escape is real.

		Harmless on a mouse, where hover has already drawn this exact weapon by
		the time a button goes down on it.
	]]
	rowTrove:connect(button.InputBegan, function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			showPreviewFor(weaponId)
		end
	end)
end

function LoadoutController:_openPicker(slot: string)
	state.choosing = slot
	releasePickRows()

	local entry = rowFor(slot)
	local count = 0
	--[[ Read once for both branches. Nil while the profile is still loading,
	     which correctly lists nothing code-only rather than guessing — see the
	     weapon branch below, which has always said so. ]]
	local store = profile()
	if entry and entry.ability then
		--[[ Empty first, because it is the only row that is always available and
		     because a player opening this to UNequip something should not have to
		     scroll past five things they are not choosing. ]]
		buildAbilityPickRow(entry.ability, LoadoutConfig.NoAbility, 1)
		count = 1
		for _, definition in AbilityConfig.Definitions do
			--[[ A code-only ability is drawn only to somebody who holds it, which
			     is the rule LoadoutConfig.candidates already follows for a
			     code-only weapon and the one AbilityPanelController follows for
			     this same row.

			     Without it a stranger reads "BECOME WALRUS — LOCKED · $0", taps
			     it, and is sent to the ability panel to buy a thing that panel
			     deliberately does not list. Every other locked row here is a
			     PRICE and a price is a promise; this one had no promise to make
			     and was quoting zero. ]]
			if definition.codeOnly and not (store ~= nil and store:ownsAbility(definition.id)) then
				continue
			end
			count += 1
			buildAbilityPickRow(entry.ability, definition.id, count)
		end
	else
		--[[ The unlock set goes in, for the one weapon that is listed only to the
		     account that holds it — see LoadoutConfig.candidates. Nil while the
		     profile is still loading, which correctly lists nothing code-only
		     rather than guessing. ]]
		local candidates = LoadoutConfig.candidates(slot, if store then store:getOwned() else nil)
		-- A pass that is off sale is not offered: nor are its weapons, to somebody who does not have them.
		local passStore = Registry.find("PassController")
		for index = #candidates, 1, -1 do
			local pass = PassConfig.forWeapon(candidates[index])
			if pass and passStore and not passStore:isOffered(pass.id) then
				if not (store and store:owns(candidates[index])) then
					table.remove(candidates, index)
				end
			end
		end
		--[[ What is yours comes first, and before that what came with a game pass. Those four have no
		     row in the shop's catalogue, so they stood at the very end, under thirty locked guns, and
		     whoever had paid for them looked for them in vain. ]]
		local place: { [string]: number } = {}
		for index, weaponId in candidates do
			local yours = store ~= nil and store:owns(weaponId)
			place[weaponId] = index
				+ (if not yours then 2000 elseif PassConfig.forWeapon(weaponId) then 0 else 1000)
		end
		table.sort(candidates, function(one: string, other: string)
			return place[one] < place[other]
		end)
		for index, weaponId in candidates do
			buildPickRow(slot, weaponId, index)
		end
		count = #candidates
	end

	local height = if isTouch() then PICK_ROW_HEIGHT_TOUCH else PICK_ROW_HEIGHT
	pickList.CanvasPosition = Vector2.zero
	pickList.CanvasSize = UDim2.fromOffset(0, count * height)
	--[[ "AN ABILITY 1", "A PRIMARY". One line rather than the two it took to
	     write, because the second was overwriting the first and the pair read as
	     a bug even though it was not. ]]
	pickTitle.Text = (if entry and entry.ability then "CHOOSE AN " else "CHOOSE A ") .. slotLabel(slot)

	pickList.Visible = true
	pickTitle.Visible = true
	pickBack.Visible = true
	--[[ The scroller goes, not just its rows: a hidden row inside a visible
	     ScrollingFrame leaves an empty scrollbar down the side of the picker. ]]
	slotScroll.Visible = false
	activeButton.Visible = false
	smithButton.Visible = false

	--[[
		The pad has to be sent somewhere, because where it WAS just disappeared.

		Opening the picker hides every slot row, and the row the player pressed to
		get here is the one the controller had selected. Roblox does not rehome a
		selection off a hidden button — it simply stops being anywhere, and the
		panel becomes answerable only with a mouse, which on a console is the same
		as not being answerable at all.

		That is the exact failure the round-start picker's own comment describes
		and fixes. The panel had the same hole and did not.

		The first OWNED weapon, not the first row: an unowned one is Selectable =
		false, so landing on it would be landing on nothing.
	]]
	for _, child in pickList:GetChildren() do
		if child:IsA("TextButton") and child.Selectable then
			GamepadFocus.capture(child)
			break
		end
	end
end

function LoadoutController:_closePicker()
	--[[ Read before it is cleared: the slot we were editing is where the pad goes
	     back to, and `state.choosing` is the only record of which one that was. ]]
	local leaving = state.choosing
	state.choosing = ""
	releasePickRows()
	pickList.Visible = false
	pickTitle.Visible = false
	pickBack.Visible = false
	slotScroll.Visible = true
	activeButton.Visible = true
	refreshSmith()

	--[[ And back again, to the slot that was being edited rather than to nowhere.
	     Backing out of the picker with B and finding the selection gone is the
	     same dead end as arriving with it gone. ]]
	local landing = nil
	for _, row in slotRows do
		if row.slot == leaving then
			landing = row.button
			break
		end
		landing = landing or row.button
	end
	if landing then
		GamepadFocus.capture(landing)
	end

	refreshSlots()
	refreshCards()
end

-- ── the round-start picker ──────────────────────────────────────────────────

--[[ Starts under BACK at whatever height BACK is. On touch BACK is 56 tall and
     the list started 28 under its top, so the lower half of BACK equipped the
     first row. ]]
local function placePickList(touch: boolean)
	if not pickList then
		return
	end
	local backHeight = if touch then BACK_HEIGHT_TOUCH else TEXT.Large
	pickList.Position = UDim2.new(0, 0, PREVIEW_HEIGHT, backHeight + 6)
	pickList.Size = UDim2.new(1, 0, 1 - PREVIEW_HEIGHT, -(backHeight + 6))
end

local function lineWidth(text: string, size: number, font: Enum.Font): number
	return TouchLayout.textWidth(text, size, font) * TYPE_SLACK
end

--[[
	The lines of one card, from its top: what it is called, the weapon, the pistol
	and the melee. The last two share a line where one holds both. A weapon too
	long for its line is set smaller, and then on as many lines as it takes where
	there is height for them. What a low card has no room for is left off, from
	the bottom.
]]
local function layoutPickerCard(entry: any, place: TouchLayout.Loadout, small: number)
	local room = place.cardWidth - place.gap * 2
	local y = place.first
	-- `under` is what the line after this one takes, for one that is not to push it off.
	local function line(
		label: TextLabel,
		words: string,
		tall: number,
		largest: number,
		wide: number,
		under: number
	)
		local least = math.min(largest, TEXT.Small)
		local size = TouchLayout.fitText(words, label.Font, wide / TYPE_SLACK, largest, least)
		-- A name the player gave it stays on its one line, however long: it is not to push the weapon off.
		local rows = if label == entry.title
			then 1
			else TouchLayout.textRows(words, size, label.Font, wide / TYPE_SLACK)
		local left = place.cardHeight - y
		if size * rows > left or (size * rows + under > left and tall + under <= left) then
			-- The weapon has whatever lines there are. The other two are cut to one, so that both can be there.
			rows = if label == entry.name then math.max(left // size, 1) else 1
		end
		local high = math.max(size * rows, tall)
		label.Text = words
		label.TextSize = size
		label.TextWrapped = rows > 1
		label.Position = UDim2.fromOffset(place.gap, y)
		-- Taller than its lines are where there is more than one, for none to be lost to rounding.
		label.Size = UDim2.fromOffset(wide, high + (if rows > 1 then 2 else 0))
		label.Visible = high <= left
		y += high
	end

	-- ACTIVE is said only beside a whole name. The card it is about is lit either way.
	local called = entry.title.Text
	entry.badged = lineWidth(called, small, FONT.Body) + CARD_GAP + BADGE_WIDTH <= room
	entry.key.TextSize = small
	entry.key.Position = UDim2.new(1, -place.gap, 0, y)
	entry.key.Size = UDim2.fromOffset(BADGE_WIDTH, place.title)
	line(
		entry.title,
		called,
		place.title,
		small,
		if entry.badged then room - CARD_GAP - BADGE_WIDTH else room,
		0
	)
	line(entry.name, entry.name.Text, place.weapon, TEXT.Body, room, 0)
	local both = string.format("%s   ·   %s", entry.sidearm, entry.melee)
	if lineWidth(both, TEXT.Small, FONT.Body) <= room then
		line(entry.sub, both, place.other, TEXT.Small, room, 0)
		entry.last.Visible = false
	else
		line(entry.sub, entry.sidearm, place.other, TEXT.Small, room, place.other)
		line(entry.last, entry.melee, place.other, TEXT.Small, room, 0)
	end

	-- LOCKED IN is at the foot of the card, or where its name was if there is no line left there.
	local foot = place.cardHeight - place.first - place.other
	entry.apart = y <= foot
	entry.chosen.TextSize = small
	entry.chosen.Position = UDim2.fromOffset(place.gap, if entry.apart then foot else place.first)
	entry.chosen.Size = UDim2.fromOffset(room, place.other)
end

local function refreshPickerCards()
	local store = profile()
	local active = activeIndex()
	local small = TouchLayout.smallText(TouchLayout.now())
	for index, entry in pickerButtons do
		local loadout = if store then store:getLoadout(index) else LoadoutConfig.sanitise(nil, nil)
		entry.name.Text = weaponName(loadout[Enums.Slot.Primary])
		--[[ Both of the other two as well. The picker is where the choice is
		     actually made and it was summarising two slots out of three — a card
		     that does not mention the melee is a card you have to leave to find
		     out what you are picking. ]]
		entry.sidearm = weaponName(loadout[Enums.Slot.Secondary])
		entry.melee = weaponName(loadout[Enums.Slot.Melee])
		local selected = index == active
		--[[ Two different states on the same row, so they must not look alike.
		     ACTIVE is the one you spawn with and it FILLS; the keyboard cursor is
		     where the arrows have got to and it OUTLINES. A player arrowing across
		     can see both at once, which is the whole point of having a cursor. ]]
		local under = index == state.pickerCursor
		entry.stroke.Color = if under
			then COLOR.AccentBright
			elseif selected then COLOR.Accent
			else COLOR.Border
		entry.stroke.Thickness = if under or selected then SHAPE.Edge + 1 else SHAPE.Edge
		entry.title.TextColor3 = if selected then COLOR.AccentBright else COLOR.TextSecondary
		-- The lines under the weapon as well: the gray they are in elsewhere is lost on the fill.
		for _, label in { entry.sub, entry.last } do
			label.TextColor3 = if selected then COLOR.TextPrimary else COLOR.TextDim
		end
		--[[ And its name, kept current here rather than only at build. The picker
		     is built once and shown at the start of every round, so a loadout
		     renamed between two of them would otherwise still be showing the name
		     it had the first time this screen was made. ]]
		entry.title.Text = nameFor(index)
		--[[ The selected card fills. A stroke alone is a one-pixel difference
		     read at a glance in a safe room with a horde arriving — which is to
		     say, not read. ]]
		--[[ Three depths, not two. A card you could pick is barely there; the one
		     you spawn with is lit; and the one you just locked in goes brighter
		     still, which is what makes "LOCKED IN" — drawn in the background
		     colour on top of it — legible rather than a dark word on a dim
		     orange. ]]
		entry.button.BackgroundColor3 = if selected then COLOR.Accent else COLOR.Panel
		entry.button.BackgroundTransparency = if selected and state.pickerLocked
			then 0.2
			elseif selected then 0.55
			else 0.94
		if state.pickerPlace then
			layoutPickerCard(entry, state.pickerPlace, small)
		end
		local chosen = selected and state.pickerLocked
		entry.key.Visible = selected and not chosen and entry.badged
		entry.chosen.Visible = chosen
		entry.title.Visible = entry.apart or not chosen
	end
end

--[[ A line of the picker's own: under the cards, or in the heading where there is
     no room under them. ]]
local function sayInPicker(text: string, color: Color3)
	local below = pickerFoot.Visible
	pickerFoot.Text = text
	pickerFoot.TextColor3 = color
	pickerHead.title.Text = if below then "PICK A LOADOUT" else text
	pickerHead.title.TextColor3 = if below then COLOR.TextPrimary else color
end

local function refreshPickerWords()
	--[[ What happens if nobody presses anything. Stated rather than left to be
	     discovered, because the whole point of a default is that it is fine —
	     and a countdown with an unnamed consequence reads as a threat. Not in
	     the heading, which has the question itself to ask. ]]
	local name = string.upper(nameFor(activeIndex()))
	if state.pickerLocked then
		sayInPicker(name .. " LOCKED IN", COLOR.Accent)
	elseif pickerFoot.Visible then
		sayInPicker("KEEPING " .. name .. " IF YOU DO NOT CHOOSE", COLOR.TextDim)
	else
		sayInPicker("PICK A LOADOUT", COLOR.TextPrimary)
	end
end

local function refreshPickerButtons()
	refreshPickerCards()
	refreshPickerWords()
end

--[[
	Answers the picker.

	Shared by the mouse, the number keys and the gamepad, which is the reason it
	exists: three call sites that each did their own `setActive` plus their own
	close is how one of them ends up not refreshing.
]]
local function choosePicker(index: number)
	if state.pickerUntil <= 0 or state.pickerLocked then
		return
	end

	--[[
		A pick is only confirmed if the server can actually be told about it.

		ProfileController.setActive returns early when the profile has not loaded
		yet, and this used to lock in and draw LOCKED IN regardless — which was
		worse than it sounds. refreshPickerButtons puts that badge on whichever
		card is ACTIVE, and with the change refused the active one had not moved,
		so the confirmation landed on the card the player did not choose.

		A profile that has not arrived is a real state on a cold server or a slow
		DataStore, so it says so and stays open rather than pretending.
	]]
	local store = profile()
	if not store or typeof(store.isReady) ~= "function" or not store:isReady() then
		sayInPicker("STILL LOADING YOUR LOADOUTS", COLOR.Danger)
		UiSound.play(AudioConfig.UI.MenuBack)
		return
	end

	local wanted = LoadoutConfig.clampIndex(index)
	store:setActive(wanted)
	state.pickerLocked = true
	UiSound.play(AudioConfig.UI.MenuConfirm)
	refreshPickerButtons()
	--[[ Held for a beat rather than closed on the press. The card says LOCKED IN
	     and then goes: a strip that vanishes the instant you click it leaves you
	     unsure whether it registered, which is the one thing a confirmation is
	     for.

	     Done by shortening the deadline rather than with a task.delay, so the
	     countdown loop stays the single thing that decides when the picker goes.
	     Two owners of that is how a picker ends up closing during the beat and
	     reopening for the rest of its window. ]]
	state.pickerUntil = os.clock() + PICKER_HOLD
end

local pickerObscured: () -> boolean
local refreshPickerSize: () -> ()

local function setPickerVisible(visible: boolean)
	if not pickerGui then
		return
	end
	local was = pickerGui.Enabled
	pickerGui.Enabled = visible
	if visible then
		state.pickerLocked = false
		state.pickerCursor = 0
		-- What is round it on a phone is not what was there at the start of the last round.
		refreshPickerSize()
		state.pickerWindow = PICKER_SECONDS
		state.pickerUntil = os.clock() + PICKER_SECONDS
		if pickerBarFill then
			pickerBarFill.Size = UDim2.fromScale(1, 1)
			pickerBarFill.BackgroundColor3 = COLOR.Accent
		end
		refreshPickerButtons()
		--[[ A pad lands on the first card rather than nowhere. Without this the
		     picker was answerable only with a mouse, which on a console is the
		     same as not being answerable. ]]
		--[[ Only when it is actually on top. Hidden behind another screen it
		     took that screen's selection onto an invisible card; the countdown
		     loop captures on the edge where it comes back into view. ]]
		local first = pickerButtons[1]
		state.pickerShown = false
		if first and not pickerObscured() then
			state.pickerShown = true
			GamepadFocus.capture(first.button)
		end
	else
		state.pickerUntil = 0
		state.pickerLocked = false
		--[[ Only the picker's own selection. release(nil) wiped whatever panel
		     a pad player had open over it when the team readied up. ]]
		local first = pickerButtons[1]
		if first then
			GamepadFocus.release(first.button)
		end
	end

	--[[ Announced so the screen that comes NEXT knows when it may. The pre-round
	     requisition window opens on the same round-state edge this does, and two
	     full-screen panels arriving on the same frame is one of them landing
	     behind the other. Fired on the edge only, so a repeated hide is silent. ]]
	if was and not visible and not state.deferPickerClosed then
		LoadoutController.pickerClosed:fire()
	end
end

--[[ Three loadouts with the same things in them, which is what everybody begins with. The
     first thing a new player saw of a round was a choice between three cards that said
     the same. Only when the profile is here to say so. ]]
local function nothingToPick(): boolean
	local store = profile()
	if not store or not store:isReady() then
		return false
	end
	for index = 2, LoadoutConfig.MaxLoadouts do
		if not LoadoutConfig.equal(store:getLoadout(1), store:getLoadout(index)) then
			return false
		end
	end
	return true
end

--[[ As a round starts. What waits for the picker to be gone hears that it is, either way. Not under
     the film before a Campaign round: this asks again as that ends (see start). ]]
local function offerPicker()
	local film = Registry.find("IntroController")
	if film and film:holds() then
		return
	end
	if nothingToPick() then
		task.defer(function()
			LoadoutController.pickerClosed:fire()
		end)
	else
		setPickerVisible(true)
	end
end

-- ── build: the panel ────────────────────────────────────────────────────────

local function buildCard(index: number, parent: Frame)
	local button = Widgets.button(parent, "Card" .. index)
	button.Position = UDim2.new(0, 0, 0, (index - 1) * (CARD_HEIGHT + CARD_GAP))
	button.Size = UDim2.new(1, 0, 0, CARD_HEIGHT)
	button.BackgroundColor3 = COLOR.PanelRaised
	button.BackgroundTransparency = PANEL.RaisedFill
	local stroke = Widgets.edge(button, SHAPE.Tile)

	--[[ Reserves the badge beside it, for the reason the picker card does: both
	     are a left-aligned title and a right-aligned ACTIVE inside one row, and a
	     title sized to the full width draws through the badge on any row narrow
	     enough for the two to meet. ]]
	--[[
		A TEXTBOX, so the player can call this one what it is.

		"LOADOUT 2" tells you nothing about the three guns underneath it, and a
		player with a close-quarters set, a boss set and whatever they are saving
		for has to read all three cards every time to tell them apart. Naming them
		is the difference between choosing and checking.

		In place rather than behind a rename button: the field is already a title
		in the right position at the right size, so a click into it is the whole
		interaction and there is nothing new on the card to explain.

		ClearTextOnFocus is off — renaming is almost always editing what is
		already there — and the length cap is the server's own, so what the box
		refuses is exactly what the server would have trimmed. The box is a
		courtesy; LoadoutConfig.sanitiseName is the rule.
	]]
	local title = Instance.new("TextBox")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.BorderSizePixel = 0
	title.Font = FONT.Heading
	title.TextSize = TEXT.Body
	title.TextColor3 = COLOR.TextPrimary
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ClearTextOnFocus = false
	title.MultiLine = false
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.TextEditable = true
	title.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 4)
	title.Size = UDim2.new(1, -(LAYOUT.PanelPadding * 2 + BADGE_WIDTH + CARD_GAP), 0, TEXT.Large)
	title.Text = nameFor(index)
	title.Parent = button
	--[[ For a finger the box is as tall as one needs, and there only on the card that is picked:
	     a press on any other card picks it, wherever it lands, and does not bring up the keys. ]]
	local called: TextLabel? = nil
	if UserInputService.TouchEnabled and PANEL.Thumb > 0 then
		called = Widgets.label(button, "Called", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
		called.Position, called.Size = title.Position, title.Size
		called.TextTruncate = Enum.TextTruncate.AtEnd
		-- And up into the gap over the card, so that it ends above the card's middle: a press there is for the card.
		local up = title.Position.Y.Offset + CARD_GAP - 1
		Widgets.reach(title, up, PANEL.Thumb - up - TEXT.Large)
	end
	--[[ Renameable on a controller. The box sits inside the loadout card, so a
	     pad could select the CARD and never the name in it — see
	     GamepadFocus.field. ]]
	GamepadFocus.field(title)

	--[[ Committed on the way OUT of the box rather than per keystroke: the
	     rename remote is throttled with the other loadout edits, and a field that
	     sent on every character would spend that throttle on the first three and
	     drop the rest of the word.

	     `enterPressed` is not tested. Clicking away is a commit as much as
	     pressing Enter is, and treating one as a cancel is how a player loses a
	     name they had finished typing. ]]
	trove:connect(title.FocusLost, function()
		local store = profile()
		if store and typeof(store.setLoadoutName) == "function" then
			store:setLoadoutName(index, title.Text)
		end
		--[[ Redrawn from the store rather than left as typed, so whatever the
		     sanitiser did to it — a trim, a cut, an empty name becoming LOADOUT 2
		     — is visible immediately instead of on the next sync. ]]
		title.Text = nameFor(index)
	end)

	local badge = Widgets.label(button, "Badge", FONT.Body, TEXT.Tiny, COLOR.Accent)
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 6)
	badge.Size = UDim2.fromOffset(BADGE_WIDTH, TEXT.Body)
	badge.TextXAlignment = Enum.TextXAlignment.Right
	badge.Text = "ACTIVE"
	badge.Visible = false

	local primary = Widgets.label(button, "Primary", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	primary.Position = UDim2.fromOffset(LAYOUT.PanelPadding, TEXT.Large + 8)
	primary.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, TEXT.Body)

	local secondary = Widgets.label(button, "Secondary", FONT.Body, TEXT.Small, COLOR.TextDim)
	secondary.Position = UDim2.fromOffset(LAYOUT.PanelPadding, TEXT.Large + TEXT.Body + 10)
	secondary.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, TEXT.Body)

	--[[ The third line, added with the melee slot. A card that summarises two of
	     the three things in a loadout is a card you have to open to trust. ]]
	local melee = Widgets.label(button, "Melee", FONT.Body, TEXT.Small, COLOR.TextDim)
	melee.Position = UDim2.fromOffset(LAYOUT.PanelPadding, TEXT.Large + TEXT.Body * 2 + 12)
	melee.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, TEXT.Body)

	cards[index] = {
		button = button,
		stroke = stroke,
		title = title,
		called = called,
		badge = badge,
		primary = primary,
		secondary = secondary,
		melee = melee,
	}
	state.firstCard = state.firstCard or button

	trove:connect(button.Activated, function()
		if state.editing == index then
			return
		end
		state.editing = index
		UiSound.play(AudioConfig.UI.MenuHover)
		LoadoutController:_closePicker()
	end)
end

--[[ The loadout before or after the one on show, for a controller's bumpers: the cards
     are this screen's tabs, down its side. The highlight stays on the row it was on, so
     that the pistols of all three can be looked through with one thumb, and out of a
     weapon list it goes back to the row that list was for. ]]
local function stepCard(step: number): GuiObject?
	local at, choosing = GuiService.SelectedObject, state.choosing ~= ""
	state.editing = (state.editing - 1 + step) % LoadoutConfig.MaxLoadouts + 1
	UiSound.play(AudioConfig.UI.MenuHover)
	LoadoutController:_closePicker()
	for _, row in slotRows do
		if row.button == at then
			return row.button
		end
	end
	return if choosing then nil else cards[state.editing].button
end

local function buildSlotRow(index: number, entry: any)
	local slot = entry.key
	local button = Widgets.button(slotScroll, "Slot" .. slot)
	--[[ Offset only. The rows are inside a scroller now, so their y is measured
	     from the top of the canvas rather than from a fraction of the column. ]]
	button.Position = UDim2.fromOffset(0, (index - 1) * (SLOT_HEIGHT + ROW_GAP))
	button.Size = UDim2.new(1, 0, 0, if isTouch() then SLOT_HEIGHT_TOUCH else SLOT_HEIGHT)
	button.BackgroundColor3 = COLOR.PanelRaised
	button.BackgroundTransparency = PANEL.RaisedFill
	local stroke = Widgets.edge(button, SHAPE.Row)

	local label = Widgets.label(button, "Label", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	label.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 4)
	label.Size = UDim2.new(0.5, 0, 0, TEXT.Body)
	label.Text = slotLabel(slot)

	local value = Widgets.label(button, "Value", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	value.Position = UDim2.fromOffset(LAYOUT.PanelPadding, TEXT.Body + 2)
	value.Size = UDim2.new(0.7, 0, 0, TEXT.Large)

	local detail = Widgets.label(button, "Detail", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	detail.AnchorPoint = Vector2.new(1, 1)
	detail.Position = UDim2.new(1, -(LAYOUT.PanelPadding + 22), 1, -6)
	detail.Size = UDim2.new(0.6, 0, 0, TEXT.Body)
	detail.TextXAlignment = Enum.TextXAlignment.Right

	local chevron = Widgets.label(button, "Chevron", FONT.Heading, TEXT.Large, COLOR.TextDim)
	chevron.AnchorPoint = Vector2.new(1, 0.5)
	chevron.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0.5, 0)
	chevron.Size = UDim2.fromOffset(16, if isTouch() then SLOT_HEIGHT_TOUCH else SLOT_HEIGHT)
	chevron.TextXAlignment = Enum.TextXAlignment.Right
	chevron.Text = ">"

	slotRows[index] = {
		slot = slot,
		ability = entry.ability,
		button = button,
		value = value,
		detail = detail,
		stroke = stroke,
	}

	trove:connect(button.Activated, function()
		UiSound.play(AudioConfig.UI.MenuHover)
		LoadoutController:_openPicker(slot)
	end)
	Widgets.outlineHover(trove, button, stroke)
	--[[ Only a weapon row drives the preview. An ability has no model in
	     Assets/Weapons, and asking for one would blank the window a player was
	     using to look at the gun they had just picked. ]]
	if not entry.ability then
		trove:connect(button.MouseEnter, function()
			showPreviewFor(editing()[slot])
		end)
	end
end

local function buildPanel(layer: Frame)
	local chrome = Widgets.panel(layer, trove, "LOADOUTS", function()
		LoadoutController:close()
	end)
	panel = chrome.frame

	local body = Widgets.frame(panel, "Body", COLOR.Panel, 1)
	body.Position = UDim2.fromOffset(LAYOUT.PanelPadding, HEADER_HEIGHT + LAYOUT.PanelPadding)
	body.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 1, -(HEADER_HEIGHT + LAYOUT.PanelPadding * 2))
	hung.body, hung.place, hung.size = body, body.Position, body.Size

	local left = Widgets.frame(body, "Cards", COLOR.Panel, 1)
	left.Size = UDim2.new(CARD_WIDTH, 0, 1, 0)
	for index = 1, LoadoutConfig.MaxLoadouts do
		buildCard(index, left)
	end
	hung.left = left
	--[[ In a frame of their own, with the two signs that stand at their ends: in INVENTORY the bumpers
	     go through that screen's pages, and nothing here may say otherwise. ]]
	hung.keys = Widgets.frame(left, "KeyRow", COLOR.Panel, 1)
	hung.keys.Position = UDim2.fromOffset(0, LoadoutConfig.MaxLoadouts * (CARD_HEIGHT + CARD_GAP))
	hung.keys.Size = UDim2.new(1, 0, 0, CARD_KEYS_HEIGHT)
	cardKeys = Widgets.frame(hung.keys, "Keys", COLOR.Panel, 1)
	cardKeys.Size = UDim2.fromScale(1, 1)

	right = Widgets.frame(body, "Right", COLOR.Panel, 1)
	right.Position = UDim2.new(CARD_WIDTH, LAYOUT.ScreenMargin, 0, 0)
	right.Size = UDim2.new(1 - CARD_WIDTH, -LAYOUT.ScreenMargin, 1, 0)

	preview = WeaponPreview.new(right, "Preview")
	preview.frame.Size = UDim2.new(1, 0, PREVIEW_HEIGHT, 0)

	previewMissing = Widgets.label(right, "NoModel", FONT.Body, TEXT.Small, COLOR.TextDim)
	previewMissing.AnchorPoint = Vector2.new(0.5, 0.5)
	previewMissing.Position = UDim2.new(0.5, 0, PREVIEW_HEIGHT * 0.5, 0)
	previewMissing.Size = UDim2.new(1, 0, 0, TEXT.Body)
	previewMissing.TextXAlignment = Enum.TextXAlignment.Center
	previewMissing.Visible = false

	--[[ Sized to whatever is left between the preview and SET ACTIVE, and given a
	     canvas the height of the rows themselves. Five rows do not fit a phone
	     and the scroller is what makes that a scroll rather than a row drawn
	     underneath a button. ]]
	slotScroll = Widgets.scroller(right, "Slots")
	Widgets.lineRoom(slotScroll)
	slotScroll.Position = UDim2.new(0, 0, PREVIEW_HEIGHT, 0)
	slotScroll.Size = UDim2.new(
		1,
		0,
		1 - PREVIEW_HEIGHT,
		-((if isTouch() then ACTIVE_HEIGHT_TOUCH else ACTIVE_HEIGHT) + LAYOUT.ElementGap)
	)

	for index, entry in ROWS do
		buildSlotRow(index, entry)
	end

	activeButton = Widgets.button(right, "SetActive")
	activeButton.AnchorPoint = Vector2.new(1, 1)
	activeButton.Position = UDim2.new(1, 0, 1, 0)
	activeButton.Size = UDim2.fromOffset(230, if isTouch() then ACTIVE_HEIGHT_TOUCH else 38)
	activeButton.BackgroundColor3 = COLOR.PanelRaised
	activeButton.BackgroundTransparency = PANEL.ActionFill
	Widgets.edge(activeButton, SHAPE.Row)
	activeLabel = Widgets.label(activeButton, "Label", FONT.Heading, TEXT.Body, COLOR.AccentBright)
	activeLabel.Size = UDim2.fromScale(1, 1)
	activeLabel.TextXAlignment = Enum.TextXAlignment.Center
	trove:connect(activeButton.Activated, function()
		local store = profile()
		if store and store:getActiveIndex() ~= state.editing then
			store:setActive(state.editing)
			UiSound.play(AudioConfig.UI.MenuConfirm)
			refreshCards()
		end
	end)

	smithButton = Widgets.button(right, "Gunsmith")
	smithButton.AnchorPoint = Vector2.new(0, 1)
	smithButton.Position = UDim2.fromScale(0, 1)
	smithButton.Size = UDim2.fromOffset(200, if isTouch() then ACTIVE_HEIGHT_TOUCH else ACTIVE_HEIGHT)
	smithButton.BackgroundColor3 = COLOR.PanelRaised
	smithButton.BackgroundTransparency = PANEL.ActionFill
	local smithEdge = Widgets.edge(smithButton, SHAPE.Row)
	Widgets.outlineHover(trove, smithButton, smithEdge)
	local smithLabel = Widgets.label(smithButton, "Label", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	smithLabel.Size = UDim2.fromScale(1, 1)
	smithLabel.TextXAlignment = Enum.TextXAlignment.Center
	smithLabel.Text = "GUNSMITH"
	trove:connect(smithButton.Activated, function()
		local weaponId = state.shown
		UiSound.play(AudioConfig.UI.MenuConfirm)
		goTo("GunsmithController", weaponId, if hung.leave then "inventory" else "loadout")
	end)

	-- The slot picker, which takes over the right column when a slot is pressed.
	pickTitle = Widgets.label(right, "PickTitle", FONT.Heading, TEXT.Body, COLOR.AccentBright)
	pickTitle.Position = UDim2.new(0, 0, PREVIEW_HEIGHT, 0)
	pickTitle.Size = UDim2.new(0.6, 0, 0, TEXT.Large)
	pickTitle.Visible = false

	pickBack = Widgets.button(right, "PickBack")
	pickBack.AnchorPoint = Vector2.new(1, 0)
	pickBack.Position = UDim2.new(1, 0, PREVIEW_HEIGHT, 0)
	--[[ Wider as well as taller on a phone. This is the way out of the picker and
	     the only one a finger has: a controller presses B and a keyboard presses
	     BACKSPACE, and touch has neither. ]]
	pickBack.Size = if isTouch()
		then UDim2.fromOffset(120, BACK_HEIGHT_TOUCH)
		else UDim2.fromOffset(70, TEXT.Large)
	pickBack.Visible = false
	Widgets.round(pickBack, SHAPE.Row)
	local backLabel = Widgets.label(pickBack, "Label", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	backLabel.Size = UDim2.fromScale(1, 1)
	backLabel.TextXAlignment = Enum.TextXAlignment.Right
	backLabel.Text = "BACK"
	Widgets.hover(trove, pickBack, backLabel)
	trove:connect(pickBack.Activated, function()
		UiSound.play(AudioConfig.UI.MenuBack)
		LoadoutController:_closePicker()
	end)

	pickList = Widgets.scroller(right, "PickList")
	placePickList(isTouch())
	pickList.Visible = false
	Widgets.list(pickList)
end

-- ── build: the round-start picker ───────────────────────────────────────────

local function buildPicker()
	pickerGui = Instance.new("ScreenGui")
	pickerGui.Name = "FL_LoadoutPicker"
	pickerGui.ResetOnSpawn = false
	pickerGui.IgnoreGuiInset = true
	--[[ The vote's layer. They never appear together — a map vote runs at the end
	     of a round and this runs at the start of one — and both want to be above
	     the HUD and below a teleport fade. ]]
	pickerGui.DisplayOrder = UITheme.DisplayOrder.Vote
	pickerGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pickerGui.Enabled = false
	pickerGui.Parent = player:WaitForChild("PlayerGui")
	trove:add(pickerGui)

	local layer = ScaleLayer.new(pickerGui, "Scaled")

	--[[ A real card, not a floating row of buttons. It has a background and an
	     outline for one reason: this appears over a lit safe room with survivors
	     moving through it, and the old transparent strip was regularly unreadable
	     against a wall. It does NOT get a scrim — see PICKER_SECONDS. Where it is,
	     how big, and where everything in it goes, is refreshPickerSize's. ]]
	local root = Widgets.frame(layer, "Root", COLOR.Panel, PANEL.Transparency)
	Widgets.edge(root, SHAPE.Card)
	pickerRoot = root

	--[[ The deadline, as a bar along the top edge, from corner to corner. The digit beside the title
	     stays as well: the bar is what gets noticed and the number is what gets
	     read, and neither does the other one's job. ]]
	local barTrack = Widgets.frame(root, "BarTrack", COLOR.Background, 0.4)
	barTrack.Position = UDim2.fromOffset(SHAPE.Card, 0)
	barTrack.Size = UDim2.new(1, -SHAPE.Card * 2, 0, TouchLayout.PickerBar)
	Widgets.round(barTrack)
	pickerBarFill = Widgets.frame(barTrack, "Fill", COLOR.Accent, 0)
	Widgets.round(pickerBarFill)
	pickerBarFill.Size = UDim2.fromScale(1, 1)

	local title = Widgets.label(root, "Title", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	title.Text = "PICK A LOADOUT"

	pickerClock = Widgets.label(root, "Clock", FONT.Numeric, TEXT.Large, COLOR.TextSecondary)
	pickerClock.AnchorPoint = Vector2.new(1, 0)
	pickerClock.TextXAlignment = Enum.TextXAlignment.Right

	--[[ The way through to the full editor, for the player whose answer is "none
	     of these three". Without it the picker was a dead end: the only way to
	     change what was in a loadout was to let the timer run out, die, and go
	     back to the menu. ]]
	local edit = Widgets.button(root, "Edit")
	edit.AnchorPoint = Vector2.new(1, 0)
	local editLabel = Widgets.label(edit, "Label", FONT.Body, TEXT.Small, COLOR.TextDim)
	editLabel.Size = UDim2.fromScale(1, 1)
	editLabel.Text = "EDIT"
	pickerHead = { title = title, edit = edit, word = editLabel, edge = Widgets.edge(edit, SHAPE.Tile) }
	Widgets.hover(trove, edit, editLabel)
	trove:connect(edit.Activated, function()
		UiSound.play(AudioConfig.UI.MenuConfirm)
		--[[ The picker goes rather than sitting behind the panel counting down.
		     A deadline running while the player is three clicks deep in an editor
		     is a deadline that expires on them mid-decision. ]]
		--[[ Announced when the EDITOR closes instead. Announcing now opened the
		     pre-round requisition panel on this same frame, underneath the
		     editor, two modals fighting for the cursor and the pad. ]]
		state.deferPickerClosed = true
		setPickerVisible(false)
		LoadoutController:open()
	end)

	for index = 1, LoadoutConfig.MaxLoadouts do
		local button = Widgets.button(root, "Pick" .. index)
		button.BackgroundColor3 = COLOR.Panel
		button.BackgroundTransparency = 0.94
		local stroke = Widgets.edge(button, SHAPE.Tile)
		-- Hover-out restores from state: the plain helper wiped the ACTIVE and
		-- cursor outlines this same stroke carries.
		trove:connect(button.MouseEnter, function()
			stroke.Color = COLOR.BorderBright
		end)
		trove:connect(button.MouseLeave, function()
			-- The outline only, from state; a full redraw also rewrote the
			-- footer and wiped a refusal the player had not read yet.
			local active = activeIndex()
			local under = index == state.pickerCursor
			local selected = index == active
			stroke.Color = if under then COLOR.AccentBright elseif selected then COLOR.Accent else COLOR.Border
		end)

		-- Truncated, because a name the player typed can be longer than its card.
		local label = Widgets.label(button, "Title", FONT.Body, TEXT.Tiny, COLOR.TextSecondary)
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.Text = nameFor(index)

		--[[ The ACTIVE badge, on whichever card the player spawns with. It is the
		     one fact a glance has to return, so it is a word rather than a
		     difference in border colour. ]]
		local key = Widgets.label(button, "Badge", FONT.Body, TEXT.Tiny, COLOR.Accent)
		key.AnchorPoint = Vector2.new(1, 0)
		key.TextXAlignment = Enum.TextXAlignment.Right
		key.Text = "ACTIVE"
		key.Visible = false

		--[[ Truncated, not clipped. Nothing here clips its children, so a line still
		     too long for its card would be drawn straight across the one beside it. ]]
		local name = Widgets.label(button, "Name", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
		name.TextTruncate = Enum.TextTruncate.AtEnd

		-- The pistol and the melee, on one line or on these two: see layoutPickerCard.
		local sub = Widgets.label(button, "Sub", FONT.Body, TEXT.Small, COLOR.TextDim)
		sub.TextTruncate = Enum.TextTruncate.AtEnd
		local last = Widgets.label(button, "Last", FONT.Body, TEXT.Small, COLOR.TextDim)
		last.TextTruncate = Enum.TextTruncate.AtEnd

		--[[ The confirmation, sitting on the card that was chosen rather than
		     somewhere else on screen. Hidden until the press lands. ]]
		local chosen = Widgets.label(button, "Chosen", FONT.Heading, TEXT.Tiny, COLOR.Background)
		chosen.Text = "LOCKED IN"
		chosen.Visible = false

		pickerButtons[index] = {
			button = button,
			stroke = stroke,
			title = label,
			name = name,
			sub = sub,
			last = last,
			key = key,
			chosen = chosen,
			sidearm = "",
			melee = "",
			-- Whether there is room for ACTIVE beside the name, and a line of its own for LOCKED IN.
			badged = false,
			apart = true,
		}

		trove:connect(button.Activated, function()
			choosePicker(index)
		end)
	end

	--[[ The two halves of the footer. Both are sized in refreshPickerSize from
	     what their text actually measures rather than from a fixed fraction of
	     the panel — see there. ]]
	pickerFoot = Widgets.label(root, "Foot", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	pickerFoot.AnchorPoint = Vector2.new(0, 1)
	pickerFoot.TextTruncate = Enum.TextTruncate.AtEnd

	pickerHint = Widgets.label(root, "Hint", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	pickerHint.AnchorPoint = Vector2.new(1, 1)
	pickerHint.TextXAlignment = Enum.TextXAlignment.Right
end

--[[
	Puts the picker where there is room for it (UI/TouchLayout.loadout, which says
	where that is and why) and everything in it where that leaves it. On a phone it
	goes by what is over it and under it, so the loop in `start` asks again when
	either has moved.
]]
function refreshPickerSize()
	if not pickerRoot then
		return
	end
	local screen = TouchLayout.now()
	local small = TouchLayout.smallText(screen)
	local above, below = TopStack.bottom(), TouchLayout.columnFloor()
	state.pickerAbove, state.pickerBelow = above, below
	-- The wave block by itself is narrow this far down, and the picker starts beside its last line.
	local reach =
		TopStack.beside(TouchLayout.cardTop(screen) - LAYOUT.ElementGap - LAYOUT.BorderThickness, above)
	local place = TouchLayout.loadout(screen, #pickerButtons, if reach > 0 then above else 0, below)
	state.pickerPlace = place
	pickerRoot.Position = UDim2.fromOffset(place.left, place.top)
	pickerRoot.Size = UDim2.fromOffset(place.width, place.height)
	-- Solid on a phone, where it is over two cards with words on them.
	pickerRoot.BackgroundTransparency = if screen.short then 0 else PANEL.Transparency

	local headed = place.header > 0
	pickerHead.title.Visible = headed
	pickerHead.title.Position = UDim2.fromOffset(place.gap, TouchLayout.PickerBar)
	pickerHead.title.Size = UDim2.new(0.6, 0, 0, place.header)
	pickerClock.Visible = headed
	pickerClock.Position = UDim2.new(1, -place.gap, 0, TouchLayout.PickerBar)
	pickerClock.Size = UDim2.fromOffset(48, place.header)

	local cell = place.edit > 0
	local edit = pickerHead.edit
	pickerHead.edge.Enabled = cell
	pickerHead.word.TextXAlignment = if cell then Enum.TextXAlignment.Center else Enum.TextXAlignment.Right
	edit.Position = if cell
		then UDim2.new(1, -place.gap, 0, place.cardTop)
		else UDim2.new(1, -(place.gap + 56), 0, TouchLayout.PickerBar)
	edit.Size = if cell
		then UDim2.fromOffset(place.edit, place.cardHeight)
		else UDim2.fromOffset(90, place.header)

	for index, entry in pickerButtons do
		local across = place.gap + (index - 1) * (place.cardWidth + place.gap)
		entry.button.Position = UDim2.fromOffset(across, place.cardTop)
		entry.button.Size = UDim2.fromOffset(place.cardWidth, place.cardHeight)
	end
	refreshPickerCards()

	--[[
		The key hint, only where those keys exist. A finger is told to tap and a
		pad is told nothing, because a pad player is already moving a highlight
		they can see.

		It is there only beside the whole of the other half, which says what
		happens if you do nothing and is what a player who is out of room most
		needs. The whole of it is its longest phrasing and not its current one, or
		the two would run into each other when the wording changes, with the widest
		name a player can have typed: M is the widest glyph in the face.
	]]
	local room = place.width - place.gap * 2
	local longest =
		string.format("KEEPING %s IF YOU DO NOT CHOOSE", string.rep("M", LoadoutConfig.MaxNameLength))
	local free = room - lineWidth(longest, small, FONT.Body) - FOOTER_GAP
	local hint, hintWidth = "", 0
	if place.footer > 0 and scheme() ~= "Gamepad" then
		for _, words in if isTouch() then PICKER_HINTS.finger else PICKER_HINTS.keys do
			local wide = lineWidth(words, small, FONT.Body)
			if hint == "" and wide <= free then
				-- With the gap in its box, where nothing else is.
				hint, hintWidth = words, wide + FOOTER_GAP
			end
		end
	end
	pickerHint.Text = hint
	pickerHint.TextSize = small
	pickerHint.Position = UDim2.new(1, -place.gap, 1, 0)
	pickerHint.Size = UDim2.fromOffset(hintWidth, place.footer)
	pickerFoot.TextSize = small
	pickerFoot.Position = UDim2.new(0, place.gap, 1, 0)
	pickerFoot.Size = UDim2.fromOffset(room - hintWidth, place.footer)
	if pickerFoot.Visible ~= (place.footer > 0) then
		pickerFoot.Visible = place.footer > 0
		refreshPickerWords()
	end
end

--[[ Fits the panel to the screen. Same reasoning as the shop and the settings
     panel: the layer's width in reference pixels moves with the aspect ratio. ]]
local function refreshPanelSize()
	if not panel then
		return
	end
	local camera = Workspace.CurrentCamera
	local factor = ScaleLayer.getFactor()
	local viewport = if camera and factor > 0 then camera.ViewportSize / factor else nil
	local width = math.min(
		PANEL_WIDTH,
		math.max((if viewport then viewport.X else PANEL_WIDTH) - LAYOUT.ScreenMargin * 2, 280)
	)
	local height =
		math.min(PANEL_MAX_HEIGHT, (if viewport then viewport.Y else PANEL_MAX_HEIGHT) * PANEL.HeightScale)
	panel.Size = UDim2.fromOffset(width, height)
end

local function menuIsOpen(): boolean
	local menu = Registry.find("MainMenuController")
	if not menu or typeof(menu.isOpen) ~= "function" then
		return false
	end
	local ok, open = pcall(menu.isOpen, menu)
	return ok and open == true
end

--[[
	Whether the picker is behind something.

	Used by BOTH the countdown loop and the arrow keys, which is the point: the
	loop already hid the card behind the main menu and the loadout panel, and the
	keyboard did not — so arrows pressed while the pause menu was up still moved a
	cursor on a card nobody could see.

	EVERY panel on the Settings layer draws above the picker, which sits on Vote,
	and the list this file used to keep named three of the eight. The five that
	were missing are not edge cases — the backpack, requisitions, career,
	abilities and play are the screens a player actually opens during the pick
	window, each with its own full-screen scrim, and every one of them left the
	picker taking gamepad input underneath it.

	That list now lives in UI/Covering, because the orders card has to ask the
	same question before it lights a moment, and two copies of a list of panels
	is how the first one ended up three names long. This panel is asked first,
	from its own state, and the main menu through Covering's `includeMenu`, so
	the answer is the one this function always gave.
]]
function pickerObscured(): boolean
	return state.open or Covering.anyOpen(true)
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ Re-sizes the controls that are built once, for the scheme in use right now.
     The picker's rows already adapt because _openPicker rebuilds them; these
     three do not, so a player who picks the game up on a phone after playing it
     on a desktop would otherwise get desktop-sized targets until they rejoin. ]]
local function applyTouchSizing()
	local touch = isTouch()
	local rowHeight = if touch then SLOT_HEIGHT_TOUCH else SLOT_HEIGHT
	local activeHeight = if touch then ACTIVE_HEIGHT_TOUCH else ACTIVE_HEIGHT

	for index, row in slotRows do
		row.button.Size = UDim2.new(1, 0, 0, rowHeight)
		--[[ Re-POSITIONED as well as re-sized. The rows are laid out by offset
		     from the top of the canvas, so a taller touch row that is not moved
		     down is a row overlapping the one above it — which the three-row
		     version got away with because 52 and 56 both fit inside the 58 it was
		     spacing them by, and which stops being true the moment either number
		     is touched. ]]
		row.button.Position = UDim2.fromOffset(0, (index - 1) * (rowHeight + ROW_GAP))
		local chevron = row.button:FindFirstChild("Chevron")
		if chevron and chevron:IsA("GuiObject") then
			chevron.Size = UDim2.fromOffset(16, rowHeight)
		end
	end

	--[[ And the canvas the rows scroll inside, which is the sum of them and has
	     to be recomputed whenever either the count or the height changes. ]]
	if slotScroll then
		slotScroll.Size = UDim2.new(1, 0, 1 - PREVIEW_HEIGHT, -(activeHeight + LAYOUT.ElementGap))
		slotScroll.CanvasSize = UDim2.fromOffset(
			0,
			#slotRows * rowHeight + math.max(#slotRows - 1, 0) * ROW_GAP + Widgets.LineRoom * 2
		)
	end

	if activeButton then
		activeButton.Size = UDim2.fromOffset(230, activeHeight)
		smithButton.Size = UDim2.fromOffset(200, activeHeight)
	end
	if pickBack then
		pickBack.Size = if touch
			then UDim2.fromOffset(120, BACK_HEIGHT_TOUCH)
			else UDim2.fromOffset(70, TEXT.Large)
	end
	placePickList(touch)
end

--[[ Whether the round-start picker is on screen right now. Asked by anything
     that must not open over it — see `pickerClosed`. ]]
function LoadoutController:isPickerOpen(): boolean
	return pickerGui ~= nil and pickerGui.Enabled
end

function LoadoutController:isOpen(): boolean
	return state.open
end

--[[
	Owned here, written by FreeCursor. See PauseController's copy of this: these
	screens nest, so a shared slot would have the inner one hand back the outer
	one's camera.
]]
local restore = {
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

--[[ Suppress the round while this is up, unless the main menu already has.
     Without it W/A/S/D still walks the survivor around the safe room and the
     number keys still swap weapons behind a full-screen panel.

     The same four controllers PauseController turns off, and for the same
     reason: input alone leaves a crosshair and interaction prompts drawn over
     a menu, which reads as a screen you can shoot through. ]]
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
	The mouse, and why this panel needs to ask for it now when it never used to.

	This file's header said "opened from the main menu", and while that was the
	only way in it was true and this was unnecessary: the menu already holds the
	cursor and the input lock. The round-start picker's EDIT button is a second
	entrance, and it opens the same panel mid-round with no menu anywhere —
	where CameraController has the survivor in LockFirstPerson and Roblox welds
	the pointer to the middle of the screen.

	A full-screen editor nobody can click a single control in is what that
	produced: CLOSE, the loadout cards, the slot rows, SET ACTIVE and the rename
	box all unreachable. That is the exact case FreeCursor was written for.
]]
-- What it shows when it comes up, in either place: the kit one spawns with, and no list.
local function begin()
	applyTouchSizing()
	local store = profile()
	state.editing = if store then store:getActiveIndex() else 1
	LoadoutController:_closePicker()
	preview:setTurning(true)
end

function LoadoutController:open()
	if state.open then
		return
	end
	if hung.leave then
		-- It is in INVENTORY, over which nothing asks for it here. Wherever that came from, it is one editor.
		callController("InventoryController", "close")
		self:takeDown()
	end
	state.open = true
	gui.Enabled = true
	--[[ Always, even over the menu. Opened from the menu's LOADOUTS, the lobby
	     clock could start the round underneath: the menu closed, handed input,
	     crosshair and the touch pad back, and the survivor could walk and fire
	     behind the editor. close() already hands back to a menu still up. ]]
	setSuppressed(true)
	FreeCursor.take(restore)
	refreshPanelSize()
	begin()
	GamepadFocus.capture(state.firstCard)
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

function LoadoutController:close()
	if not state.open then
		return
	end
	state.open = false
	gui.Enabled = false
	preview:setTurning(false)
	GamepadFocus.release(state.firstCard)
	FreeCursor.giveBack(restore)
	setSuppressed(false)
	if menuIsOpen() then
		callController("MainMenuController", "reassertSuppression")
	end
	UiSound.play(AudioConfig.UI.MenuBack)
	if state.deferPickerClosed then
		state.deferPickerClosed = false
		LoadoutController.pickerClosed:fire()
	end
end

function LoadoutController:toggle()
	if state.open then
		self:close()
	else
		self:open()
	end
end

-- ── in INVENTORY ────────────────────────────────────────────────────────────

--[[ Hangs the editor in `parent`, a page of UI/InventoryController. `leave` closes that screen and then does what
     it is given. The page has the cursor, the input and the way back; this has none of them while it hangs. ]]
function LoadoutController:hang(parent: GuiObject, leave: (after: () -> ()) -> ())
	if state.open then
		self:close()
	end
	hung.leave = leave
	hung.keys.Visible = false
	hung.body.Parent = parent
	hung.body.Position = UDim2.new()
	hung.body.Size = UDim2.fromScale(1, 1)
	begin()
end

--[[ How large that page is. Beside each other as in the panel; on a screen that stands upright the three cards
     are over the rest, lower and as wide as the page. ]]
function LoadoutController:hangAt(wide: number, tall: number)
	if not hung.leave then
		return
	end
	applyTouchSizing()
	local upright = wide < 520
	local high = if upright then 88 else CARD_HEIGHT
	local gap = if upright then 6 else CARD_GAP
	for index, card in cards do
		card.button.Size = UDim2.new(1, 0, 0, high)
		card.button.Position = UDim2.fromOffset(0, (index - 1) * (high + gap))
	end
	local over = if upright then #cards * (high + gap) + 4 else 0
	local left = if upright then wide else wide * CARD_WIDTH
	local beside = if upright then 0 else left + LAYOUT.ScreenMargin
	hung.left.Size = UDim2.fromOffset(left, if upright then over else tall)
	right.Position = UDim2.fromOffset(beside, over)
	right.Size = UDim2.fromOffset(wide - beside, tall - over)
	-- The two at the foot are beside each other, however narrow it is.
	local room = wide - beside
	if room < 440 then
		local height = activeButton.Size.Y.Offset
		smithButton.Size = UDim2.fromOffset(room * 0.36 - 4, height)
		activeButton.Size = UDim2.fromOffset(room * 0.64 - 4, height)
	end
end

function LoadoutController:takeDown()
	if not hung.leave then
		return
	end
	self:_closePicker()
	hung.leave = nil
	preview:setTurning(false)
	hung.keys.Visible = true
	hung.body.Position, hung.body.Size = hung.place, hung.size
	hung.body.Parent = panel
	for index, card in cards do
		card.button.Size = UDim2.new(1, 0, 0, CARD_HEIGHT)
		card.button.Position = UDim2.fromOffset(0, (index - 1) * (CARD_HEIGHT + CARD_GAP))
	end
	hung.left.Size = UDim2.new(CARD_WIDTH, 0, 1, 0)
	right.Position = UDim2.new(CARD_WIDTH, LAYOUT.ScreenMargin, 0, 0)
	right.Size = UDim2.new(1 - CARD_WIDTH, -LAYOUT.ScreenMargin, 1, 0)
	applyTouchSizing()
	-- A controller must not stay on a row that has gone home into a panel that is shut.
	GamepadFocus.release(state.firstCard)
end

-- Where a controller stands when the page comes up: on the kit that is on show.
function LoadoutController:hangsOn(): GuiObject?
	local card = cards[state.editing]
	return if card then card.button else nil
end

-- One step back inside it: out of a list. False when there is nothing to go back from.
function LoadoutController:hangBack(): boolean
	if state.choosing == "" then
		return false
	end
	self:_closePicker()
	return true
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function LoadoutController:init()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Loadouts"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Settings
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")
	buildPanel(layer)
	buildPicker()
end

function LoadoutController:start()
	WeaponPreview.awaitAssets()

	local store = profile()
	if store then
		trove:add(store.changed:connect(function()
			if state.open or hung.leave then
				refreshCards()
				if state.choosing == "" then
					refreshSlots()
				end
			end
			if pickerGui and pickerGui.Enabled then
				refreshPickerButtons()
				-- They came while it was up, and there was nothing to ask.
				if not state.pickerLocked and nothingToPick() then
					setPickerVisible(false)
				end
			end
		end))
	end

	--[[
		The picker appears when a round is STARTING.

		Not during the lobby: the main menu is what a player is looking at then,
		and it has a LOADOUTS entry of its own. Starting is the window between
		the countdown firing and the first Common — the one moment the question
		is live and the menu is not on screen to answer it.
	]]
	trove:connect(Remotes.Event.RoundStateChanged.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		if payload.state == ROUND.Starting then
			offerPicker()
		elseif payload.state ~= ROUND.Lobby then
			setPickerVisible(false)
		end
	end)

	--[[ And on the attribute, whichever lands first. The one that opens REQUISITIONS
	     is written right after it and asks whether this is up: with the message
	     behind them both, the shop opened over the picker and the picker came up
	     after READY. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		if Attributes.get(Workspace, Attributes.Game.RoundState, ROUND.Lobby) == ROUND.Starting then
			offerPicker()
		end
	end)

	local film = Registry.find("IntroController")
	if film then
		trove:add(film.ended:connect(function()
			local starting = Attributes.get(Workspace, Attributes.Game.RoundState, ROUND.Lobby)
				== ROUND.Starting
			-- It ends as well for somebody who walks out of the round, and has the menu in front of them.
			if starting and player:GetAttribute(Attributes.Player.LeftMatch) ~= true then
				offerPicker()
			end
		end))
	end

	--[[ And for a client that finished booting DURING the start window, which is
	     every client on a fresh server: the state change above already fired, into
	     a listener that did not exist yet. The attribute is the same fact without
	     the race. ]]
	if Attributes.get(Workspace, Attributes.Game.RoundState, ROUND.Lobby) == ROUND.Starting then
		offerPicker()
	end

	--[[
		Both panels size themselves from the viewport, so both have to hear about
		it changing — and a camera swap is NOT that event. CurrentCamera changes
		on a respawn or a spectate; ViewportSize changes when the window is
		resized or a phone is turned, which is the case that actually moves the
		layout. Watching only the first meant a resized window kept a layout
		measured against the old one until the player next died.

		The viewport connection is re-pointed on each camera rather than added
		to, for the reason ScaleLayer gives: a camera is replaced often enough
		that one connection per camera is a leak.
	]]
	local viewportTrove = trove:add(Trove.new())
	local function watchViewport()
		viewportTrove:clean()
		refreshPanelSize()
		refreshPickerSize()
		local camera = Workspace.CurrentCamera
		if camera then
			viewportTrove:connect(camera:GetPropertyChangedSignal("ViewportSize"), function()
				refreshPanelSize()
				refreshPickerSize()
			end)
		end
	end

	trove:connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), watchViewport)
	watchViewport()

	--[[ The number-key hints appear and disappear with the keyboard. A player who
	     picks up a controller mid-round should not be looking at a "2" they
	     cannot press. ]]
	local input = Registry.find("InputController")
	if input and input.schemeChanged then
		trove:add(input.schemeChanged:connect(refreshPickerSize))
	end

	--[[ One loop for the picker's countdown, and only while it is up. A second
	     RenderStepped for a bar that moves a few pixels a second would be a frame
	     cost for nothing; a tenth of a second is well under what anybody reads as
	     a step. ]]
	trove:add(task.spawn(function()
		while true do
			local waited = task.wait(0.1)
			if state.pickerUntil <= 0 then
				continue
			end
			--[[
				A deadline nobody can see must not expire.

				The main menu, the full loadout panel, the shop and the pause menu
				all draw over this, and a player who opened one of them has not
				declined to answer — they are doing something else. The card hides
				and the clock holds until it is back on screen.
			]]
			local obscured = pickerObscured()
			pickerRoot.Visible = not obscured
			if obscured then
				-- By the time actually waited: a fixed tenth let the clock run on.
				state.pickerUntil += waited
				state.pickerShown = false
				continue
			end
			-- Back on top: a pad needs somewhere to be.
			if not state.pickerShown then
				state.pickerShown = true
				if not state.pickerLocked then
					local entry = pickerButtons[activeIndex()] or pickerButtons[1]
					if entry then
						GamepadFocus.capture(entry.button)
					end
				end
			end

			-- A warning came up over it, or somebody joined and has a health bar under it.
			if TopStack.bottom() ~= state.pickerAbove or TouchLayout.columnFloor() ~= state.pickerBelow then
				refreshPickerSize()
			end

			local remaining = state.pickerUntil - os.clock()
			if remaining <= 0 then
				setPickerVisible(false)
				continue
			end
			--[[ Once the player has answered, the deadline is only the beat the
			     confirmation is held for. Running the bar and the clock down
			     through it would show a two-second panic on a decision that has
			     already been made. ]]
			if state.pickerLocked then
				continue
			end

			local fraction = math.clamp(remaining / state.pickerWindow, 0, 1)
			pickerBarFill.Size = UDim2.fromScale(fraction, 1)
			pickerClock.Text = string.format("%d", math.ceil(remaining))

			local urgent = fraction <= PICKER_URGENT
			pickerBarFill.BackgroundColor3 = if urgent then COLOR.Danger else COLOR.Accent
			pickerClock.TextColor3 = if urgent then COLOR.Danger else COLOR.TextSecondary
		end
	end))

	--[[
		Answering the picker without a mouse.

		Arrows move the cursor, Enter takes what it is on. On a pad none of this
		runs: GamepadFocus already owns the selection and ButtonA already activates
		it, which is why setPickerVisible captures the first card.

		`processed` is respected throughout, so an arrow key going into the chat
		box is not also a loadout change.
	]]
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if processed or state.pickerUntil <= 0 or state.pickerLocked or pickerObscured() then
			return
		end

		local step = PICKER_STEP[input.KeyCode]
		if step then
			--[[ The first arrow press starts the cursor on whatever is ACTIVE
			     rather than on card one, so the common case — nudge one across
			     from what you already run — is a single key. ]]
			local from = if state.pickerCursor > 0 then state.pickerCursor else activeIndex()
			state.pickerCursor = LoadoutConfig.clampIndex(from + step)
			UiSound.play(AudioConfig.UI.MenuHover)
			refreshPickerButtons()
			return
		end

		if PICKER_CONFIRM[input.KeyCode] then
			--[[ Enter with no cursor confirms what is already active. That is not
			     a no-op: it dismisses the card, which is exactly what a player who
			     is happy with their loadout wants from it. ]]
			choosePicker(if state.pickerCursor > 0 then state.pickerCursor else activeIndex())
		end
	end)

	-- The weapon list is over the rest of the panel, so it is the first to go.
	trove:add(WayBack.on(gui, function()
		if state.choosing ~= "" then
			LoadoutController:_closePicker()
		else
			LoadoutController:close()
		end
	end))
	trove:add(TabKeys.on(gui, cardKeys, stepCard))
end

function LoadoutController:destroy()
	rowTrove:destroy()
	if preview then
		preview:destroy()
	end
	table.clear(cards)
	table.clear(slotRows)
	table.clear(pickerButtons)
	trove:destroy()
end

Registry.register("LoadoutController", LoadoutController)

return LoadoutController
