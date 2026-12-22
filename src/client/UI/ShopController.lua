--!nonstrict
--[[
	ShopController — the shop, and the only place Dollars are spent.

	Three tabs down the top, a list of what is in the tab down the left, and one
	big panel on the right holding a rotating 3D weapon, its price, and its
	numbers. Pick a row, look at it, buy it.

	── TWO FAMILIES OF STATS ────────────────────────────────────────────────────
	A gun is compared against guns and a melee against melee, on different rows.
	Sharing one set and one normalisation was wrong in both directions: a machete
	drew MAGAZINE empty and ACCURACY, CONTROL and RELOAD all FULL, while the fire
	axe's 420 damage set a ceiling that collapsed every gun's damage bar into the
	bottom fifth of it. See GUN_STATS and MELEE_STATS.

	── WHY THE STATS ARE BARS AND NOT NUMBERS ───────────────────────────────────
	"28 damage, 750 RPM, 2.5° hip spread" is four facts nobody can compare. The
	same four as bars against the best in the roster is one picture that answers
	the only question being asked, which is "is this better than what I have".

	Every bar is normalised against the extremes of the whole roster rather than
	against an absolute, so a full bar means "the best there is" rather than "an
	arbitrary number I hit". Recoil and spread are INVERTED — less is better, and
	a bar that grew as a gun got worse would read backwards.

	── THE RELOAD BAR IS FLATTER THAN IT WAS, ON PURPOSE ────────────────────────
	Adding the two machine guns took the reload range from 0.7-3.0 seconds to
	0.7-5.0, so every other gun now draws inside the top half of that bar — an
	existing weapon keeps about 53% of the span it used to have.

	That is the honest result rather than a regression to fix. A five-second belt
	change IS the slowest reload in the game, and against a roster that contains
	one, a 2.5-second rifle reload genuinely is fast. The alternative was trimming
	the M60E4's reload to protect a bar, which is designing the weapon around the
	readout instead of the other way round.

	Worth knowing if the roster ever grows a weapon slower still: past about seven
	seconds this bar stops distinguishing anything that is not a machine gun, and
	the answer then is a separate family, the way melee and the launcher already
	are — not a shorter reload.

	── WHY COMING-SOON ENTRIES ARE SHOWN ────────────────────────────────────────
	The three specials have no model, no stats and no behaviour. They are drawn
	anyway, greyed and unbuyable, because a SPECIALS tab that is empty reads as
	broken while one holding three greyed rockets reads as a plan. It also means a
	model dropped into the Assets folder later has an obvious place to land.

	The melee placeholders that used to sit beside them are gone: all five melee
	weapons are real now, with models, stats and a slot of their own.

	── WHAT THIS SCREEN NEVER DOES ──────────────────────────────────────────────
	It never decides whether a purchase is allowed, never prices anything from
	its own arithmetic, and never moves the balance itself. It sends an id and
	draws what comes back. See ProfileController.

	── THE SHOP FLOOR ───────────────────────────────────────────────────────────
	This is the screen a player comes back to with money in their pocket, so it
	is the one panel that puts on a show, and every part of the show is the
	answer to a question they are already asking:

	  * The door. The shop opens behind a roller shutter that flies up into the
	    header (Widgets.panel's "shutter" door — this is the only screen that
	    asks for one), and the stat bars fill from empty once it is up.
	  * The bars ease to every new selection instead of jumping, and a bar that
	    beats the gun you were just looking at flashes. "Is this better than
	    what I have" is the whole job of the column; the flash says yes.
	  * OWNED. Buying something stamps an OWNED chip into the corner of the
	    picture, whips the gun round an extra turn, and rolls the balance down
	    to what is left. The chip stays as a quiet corner mark whenever an owned
	    thing is selected, and it never sits on the gun.

	None of it decides anything or waits for anything: the bars land on the
	numbers they always drew, the chip follows the same ownership the row
	already shows, the roll ends on the server's balance, and every control is
	live the whole time. Under Reduce Motion all of it simply arrives.

	── SAVE FOR IT ──────────────────────────────────────────────────────────────
	A gun the player cannot afford yet is still a choice they can make, so its
	button offers SAVE FOR IT and names the gap rather than sitting dead. That
	pins it as the one thing they are saving for (ProfileController:setGoal;
	the server checks it and never flushes for it), and the menu's wallet line
	and the debrief follow it from then on — GoalBook says what they say. The
	footer counts the roster the way scripts/economy.py does, and the purchase
	that completes it, or that lands the pinned gun, says so in words.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local PassConfig = require(Shared.Config.PassConfig)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local GoalBook = require(script.Parent.GoalBook)
local ImageCheck = require(script.Parent.ImageCheck)
local ScaleLayer = require(script.Parent.ScaleLayer)
local ShopFloor = require(script.Parent.ShopFloor)
local UiSound = require(script.Parent.UiSound)
local WeaponPreview = require(script.Parent.WeaponPreview)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local SHOP_FX = UITheme.ShopFx
local TEXT = UITheme.TextSize

local player = Players.LocalPlayer

-- ── layout, in reference pixels ─────────────────────────────────────────────
--[[ Only the two numbers that are genuinely this screen's: how wide two columns
     of weapon want to be, and how tall it is worth growing on a big display.
     Header, tabs, footer, scrim, rows and panel treatment all come from
     UITheme.Panel, which is what makes this look like the same game as the
     settings panel next to it. ]]
local PANEL_WIDTH = 860
local PANEL_MAX_HEIGHT = 620

local HEADER_HEIGHT = PANEL.HeaderHeight
local TAB_HEIGHT = if UserInputService.TouchEnabled then PANEL.TabHeightTouch else PANEL.TabHeight
local FOOTER_HEIGHT = PANEL.FooterHeight

--[[ Everything above and below the list-and-detail body, which is the panel's
     height minus this. One sum, read by build() to size the body and by
     layoutDetail to know how tall it is — see layoutDetail for why it no longer
     asks the engine. ]]
local BODY_INSET = HEADER_HEIGHT + TAB_HEIGHT + FOOTER_HEIGHT + 10

--[[ The list on the left and the detail on the right. A fraction rather than an
     offset so the split holds on a phone, where the whole panel is narrower. ]]
local LIST_WIDTH = 0.36

local ROW_HEIGHT = PANEL.RowHeight
local ROW_HEIGHT_TOUCH = PANEL.RowHeightTouch

--[[ How tall the 3D preview is, as a fraction of the detail column. The rest is
     price, name, stats and the buy button — and the weapon is the reason the
     player is here, so it gets the largest single piece. ]]
local PREVIEW_HEIGHT = 0.42

--[[ Which numbers are drawn, in this order, and how each one is normalised.

     `invert` marks the ones where less is better. Without it a bar for recoil
     would fill up as a gun got harder to control, which is exactly backwards
     and is the kind of thing nobody notices until they have bought the wrong
     gun twice. ]]
local GUN_STATS = {
	{ key = "damage", label = "DAMAGE" },
	{ key = "rpm", label = "FIRE RATE" },
	{ key = "magSize", label = "MAGAZINE" },
	{ key = "spreadHip", label = "ACCURACY", invert = true },
	{ key = "recoilVertical", label = "CONTROL", invert = true },
	{ key = "reloadTime", label = "RELOAD", invert = true },
}

--[[
	Melee gets its own four, because it does not have the other two.

	A machete has a magazine of 0, a spread of 0, a recoil of 0 and a reload time
	of 0. Drawn against the gun stats those become MAGAZINE empty and ACCURACY,
	CONTROL and RELOAD all FULL — every melee reading as the most accurate,
	most controllable, fastest-reloading thing in the game, which is nonsense
	dressed as data.

	These four are the numbers the melee roster was actually balanced around, and
	`penetration` is the one that separates them from each other — MeleeService
	reads it as how many bodies one arc goes through.
]]
local MELEE_STATS = {
	{ key = "damage", label = "DAMAGE" },
	{ key = "rpm", label = "SWING RATE" },
	{ key = "maxRange", label = "REACH" },
	{ key = "penetration", label = "TARGETS" },
}

--[[ Rows are built once, for whichever set is longer; a weapon whose set is
     shorter hides the rest. See refreshStats. ]]
local STAT_ROWS = math.max(#GUN_STATS, #MELEE_STATS)

--[[ Row height, and the shorter one a cramped column falls back to. Declared
     here rather than beside layoutDetail, which is where they used to live and
     120 lines BELOW the buildStatRow call that reads STAT_HEIGHT — a nil that
     made the whole detail column throw while it was being built. ]]
local STAT_HEIGHT = 22
local STAT_HEIGHT_COMPACT = 17

--[[ How far the pass art reaches from the middle of the picture, as a fraction
     of its height: it is square and fitted, so half. A gun's reach is the
     preview's to say — see WeaponPreview.reach — and both are what the OWNED
     chip keeps clear of. ]]
local ART_REACH = 0.5

local function isMelee(definition: any): boolean
	return definition ~= nil and definition.class == "Melee"
end

--[[
	A launcher is not a gun for the purposes of this screen.

	Not a style call — it is the same bug the header describes, arriving from the
	other direction. The RPG-7's numbers are outliers in every column: 6.5 recoil
	against a roster whose worst was 3.4, a 4.5-second reload against 2.5, 40 RPM
	against 220, a magazine of one. Left in the gun family it would have widened
	every range it touched and squashed eighteen real guns' CONTROL, RELOAD and
	FIRE RATE bars into the top of a scale it alone occupies the bottom of.

	So it is excluded from the extremes and still DRAWN against them. Its own bars
	then clamp empty, which is not a bug and is not a shrug: it genuinely has the
	worst control, the slowest reload and the lowest rate of fire of anything in
	the game. What the bars cannot say is why anybody would buy it — the blast is
	not one of these six numbers — so it is the one real weapon in the catalogue
	that carries a blurb.
]]
local function isLauncher(definition: any): boolean
	return definition ~= nil and definition.class == "Launcher"
end

local function statsFor(definition: any)
	return if isMelee(definition) then MELEE_STATS else GUN_STATS
end

-- How long a refusal stays under the buy button before the button comes back.
local MESSAGE_SECONDS = 3.0

--[[ The footer's promise. It follows the roster count (see footerText), and
     stands alone until the profile has arrived to count from. ]]
local PERMANENT = "EVERYTHING YOU BUY IS YOURS PERMANENTLY."

local ShopController = {}

local trove = Trove.new()
local rowTrove = Trove.new()

local gui: ScreenGui
local panel: Frame
local balanceLabel: TextLabel
local warningLabel: TextLabel
local hintLabel: TextLabel
local tabHolder: Frame
local list: ScrollingFrame
local detail: Frame
local preview: WeaponPreview.Preview
local previewMissing: TextLabel
--[[ A pass has no model to rotate, so it borrows the preview's slot for its
     512x512 art and its contents list borrows the stat rows'. Only one of the
     two families is ever visible; see showPass. ]]
local passImage: ImageLabel
local grantsLabel: TextLabel
local nameLabel: TextLabel
local classLabel: TextLabel
local blurbLabel: TextLabel
local priceLabel: TextLabel
local buyButton: TextButton
local buyLabel: TextLabel
local messageLabel: TextLabel
local statRows: { any } = {}
--[[ The OWNED chip in the picture's corner, and the header balance as a number
     that can roll. See ShopFloor for both, and refreshOwned and refreshBalance
     for when each moves. ]]
local owned: ShopFloor.Owned
local balance: ShopFloor.Roll

local tabs: { any } = {}
local rows: { any } = {}

local state = {
	open = false,
	suppressed = false,
	category = EconomyConfig.Categories[1],
	selected = "",
	messageUntil = 0,
	firstRow = nil :: TextButton?,
	--[[ How many stat rows the column is tall enough for. Set by layoutDetail,
	     read by refreshStats — see both. ]]
	visibleStats = STAT_ROWS,
	--[[ Whether the column is tall enough to draw a picture at all. Same shape
	     and the same reason: layoutDetail decides it, and showPass needs it to
	     put the preview back when a weapon is selected after a pass. ]]
	previewRoom = true,
	--[[ True for the length of open(): the bars start empty and wait for the
	     shutter, and nothing is "better than the last gun" — there was no last
	     gun on screen. ]]
	statsFromOpen = false,
	--[[ The picture's size in reference pixels, as layoutDetail last laid it
	     out: what the OWNED chip measures its room beside the gun against. ]]
	pictureWidth = 0,
	pictureHeight = 0,
	--[[ The id of a purchase in flight that was the pinned goal when BUY was
	     pressed, or "". Remembered at the press because the server clears the
	     pin as it grants the item, and the sync saying so lands before the
	     answer — so by then the profile can no longer say it was being saved
	     for. Read once, by the answer, for SAVED FOR IT. ]]
	savedFor = "",
}

-- ── the roster's extremes, computed once ────────────────────────────────────

--[[
	The highest and lowest each stat reaches — WITHIN A FAMILY, not across both.

	This was one table over every weapon in the game, and melee getting real
	weapons broke it outright. A fire axe does 420 damage where the hardest-
	hitting gun does 88, so the damage bar's ceiling became 420 and every gun
	collapsed into the bottom fifth of it: the M1A EBR, the best there is, drew
	an 18% bar. The comparison the whole screen exists for stopped working the
	day the melee roster landed.

	Two tables now. A gun is compared against guns and a melee against melee,
	which is also the only comparison a player is ever making — nobody is
	deciding between a machete and a marksman rifle, they occupy different slots.

	Computed at require rather than per draw: it never changes at runtime, and
	doing it per selection would be the same arithmetic for every row clicked.
]]
--[[ The number a bar should stand for, which is not always the raw field. A
     shell-by-shell gun's reloadTime is only the tail after the last shell, so
     the pump shotguns drew the best RELOAD bar in the game for a four-second
     reload; and a shotgun's damage is per pellet, so the gore weapon drew a
     near-empty DAMAGE bar. ]]
local function statValue(definition: any, key: string): number?
	local value = definition[key]
	if typeof(value) ~= "number" then
		return nil
	end
	if key == "reloadTime" then
		local perShell = tonumber(definition.reloadPerShell) or 0
		local magSize = tonumber(definition.magSize) or 0
		if perShell > 0 and magSize > 0 then
			return magSize * perShell + value
		end
	elseif key == "damage" and not isMelee(definition) then
		local pellets = tonumber(definition.pellets) or 1
		return value * math.max(pellets, 1)
	end
	return value
end

local function extremesOf(stats: any, wantMelee: boolean): { [string]: { min: number, max: number } }
	local out: { [string]: { min: number, max: number } } = {}
	for _, stat in stats do
		out[stat.key] = { min = math.huge, max = -math.huge }
	end
	--[[ Over what the shop SELLS, not every weapon in the game. Vault specials
	     and pass-only classics set ranges nothing for sale approaches, and the
	     hardest-hitting gun on the shelf drew a two-thirds DAMAGE bar. ]]
	for _, entry in EconomyConfig.Catalogue do
		local definition = if entry.soon then nil else WeaponConfig.get(entry.id)
		--[[ Neither family. A weapon that sets a range nothing else can approach
		     is a weapon that has redefined the scale for everybody else. ]]
		if definition and not isLauncher(definition) and isMelee(definition) == wantMelee then
			for _, stat in stats do
				--[[ A multi-pellet gun's damage is a per-trigger total, and
				     letting it set the DAMAGE scale emptied every rifle's bar.
				     It is left out, so it simply draws full. ]]
				if stat.key == "damage" and (tonumber(definition.pellets) or 1) > 1 then
					continue
				end
				local value = statValue(definition, stat.key)
				if typeof(value) == "number" then
					local range = out[stat.key]
					range.min = math.min(range.min, value)
					range.max = math.max(range.max, value)
				end
			end
		end
	end
	return out
end

local GUN_EXTREMES = extremesOf(GUN_STATS, false)
local MELEE_EXTREMES = extremesOf(MELEE_STATS, true)

--[[ Where a weapon sits between its own family's worst and best for one stat,
     0-1. Inverted stats are flipped so a full bar always means "good". ]]
local function statFraction(definition: any, stat: any): number
	local value = statValue(definition, stat.key)
	local range = (if isMelee(definition) then MELEE_EXTREMES else GUN_EXTREMES)[stat.key]
	if typeof(value) ~= "number" or not range or range.max <= range.min then
		return 0
	end
	--[[ Clamped, because a weapon can now sit OUTSIDE the range it is drawn
	     against — see isLauncher. Without this an inverted stat past the maximum
	     produces a negative fraction and a bar with a negative size. ]]
	local alpha = math.clamp((value - range.min) / (range.max - range.min), 0, 1)
	return if stat.invert then 1 - alpha else alpha
end

-- ── small helpers ───────────────────────────────────────────────────────────

local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

local function profile(): any
	return Registry.find("ProfileController")
end

--[[ Which tab draws from PassConfig instead of the Dollars catalogue. Named
     rather than compared inline, so the tab can be renamed in EconomyConfig
     without the shop quietly falling back to an empty list. ]]
local PASS_CATEGORY = EconomyConfig.PassCategory

local function passes(): any
	return Registry.find("PassController")
end

--[[ The PassConfig entry `state.selected` names, or nil for a weapon. One
     lookup, so nothing else in the file has to know that the two catalogues
     share an id space by not overlapping. ]]
local function selectedPass(): any
	return PassConfig.get(state.selected)
end

--[[
	What a pass row or button says, and why.

	Three states, not two. PassService's ownership check is a web call that can
	throw, and until it has answered the honest word is not a price — offering to
	sell somebody a pass they already own is the one outcome worth going out of
	the way to avoid. So an unknown answer draws CHECKING… and refuses the sale
	until it resolves.
]]
local function passStatus(pass: any): (string, Color3, boolean)
	local store = passes()
	if not store then
		return "CHECKING…", COLOR.TextDim, false
	end
	if store:owns(pass.id) then
		return "OWNED", COLOR.TextSecondary, false
	end
	if not store:isKnown(pass.id) then
		return "CHECKING…", COLOR.TextDim, false
	end
	return PassConfig.format(pass.robux), COLOR.Accent, true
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

--[[ The name to print for a catalogue entry: the weapon's own if it is real,
     the placeholder's if it is not. Two copies of a weapon's name is one copy
     too many, so a real entry never carries one. The rule itself lives in
     GoalBook.nameOf, so the menu's wallet line and the debrief name a gun
     exactly as its row here does. ]]
local function displayNameOf(entry: any): string
	return GoalBook.nameOf(entry)
end

--[[ Swaps the detail column between the two families. Everything a weapon draws
     is hidden for a pass and the other way round, in one place, so no state can
     leave half of one showing over the other. ]]
local function showPass(pass: any?)
	local isPass = pass ~= nil

	--[[ state.previewRoom, not the frame's own Visible. Reading the current
	     value back and AND-ing it is how this was first written and it was a
	     one-way door: a pass set the preview false, and coming back to a weapon
	     computed `true and false` and left it hidden until something else
	     resized the panel. Whether the picture FITS is layoutDetail's answer and
	     it is kept in state so both directions can ask for it. ]]
	preview.frame.Visible = not isPass and state.previewRoom
	passImage.Visible = isPass and state.previewRoom
	grantsLabel.Visible = isPass

	if isPass then
		previewMissing.Visible = false
		passImage.Image = pass.image
		--[[ A pass whose art does not load is a blank rectangle above a real
		     name, a real price and a working buy button — which looks deliberate
		     enough that nobody would ever report it, on the one screen in the
		     game that asks for money. ImageCheck says so in the output once per
		     id. Same reason the map cards call it. ]]
		ImageCheck.verify(pass.image, string.format("the %s pass image", pass.displayName))
		grantsLabel.Text = "INCLUDES\n• " .. table.concat(pass.grants, "\n• ")
		--[[ The bars belong to a weapon. refreshStats hides them for a nil
		     definition too, but it only runs on a relayout, and a tab switch is
		     not one. A pass is also nothing for the next gun's bars to be
		     "better" than, so what they last stood for is forgotten. ]]
		for _, row in statRows do
			row.holder.Visible = false
			ShopFloor.forget(row.bar)
		end
	end
end

--[[ What a row says on its right-hand side: OWNED, a price, or SOON. This is
     the only thing on the row that changes after it is built. ]]
local function rowStatus(entry: any): (string, Color3)
	--[[ A pass row asks a different question of a different currency, and its
	     answer has a third state the Dollars rows do not. ]]
	local pass = PassConfig.get(entry.id)
	if pass then
		local text, color = passStatus(pass)
		return text, color
	end
	if entry.soon then
		return "SOON", COLOR.TextDim
	end
	local store = profile()
	if store and store:owns(entry.id) then
		return "OWNED", COLOR.TextSecondary
	end
	if entry.price <= 0 then
		return "FREE", COLOR.TextSecondary
	end
	local affordable = store and store:canAfford(entry.id)
	--[[ The one row being saved for says so from the list, in the colour a
	     price you can pay is drawn in: it is the row the player chose to come
	     back to. Once it is affordable it reads as any affordable price. ]]
	if not affordable and store and store:getGoal() == entry.id then
		return "SAVING " .. EconomyConfig.format(entry.price), COLOR.Accent
	end
	return EconomyConfig.format(entry.price), if affordable then COLOR.Accent else COLOR.TextDim
end

-- ── drawing ─────────────────────────────────────────────────────────────────

--[[ A colour as RichText wants it. One place, so the header caption cannot end
     up a different grey from the theme's. ]]
local function hex(color: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

--[[ The word BALANCE in small dim type ahead of the number, as one RichText
     string so the number's right edge never moves. Built once: it never
     changes, and a roll writes the label up to sixty times a second. ]]
local BALANCE_CAPTION =
	string.format('<font size="%d" color="%s">BALANCE  </font>', TEXT.Small, hex(COLOR.TextDim))

-- The header's text for a balance. Also the format a roll counts through.
local function balanceText(dollars: number): string
	return BALANCE_CAPTION .. EconomyConfig.format(dollars)
end

local function dollarsNow(): number
	local store = profile()
	return if store then store:getDollars() else 0
end

--[[ What the footer says when nothing is wrong: how much of the roster is this
     player's, then the promise that it stays theirs. The count is GoalBook's,
     which is scripts/economy.py's "purchasable" set — the same 32 the pacing
     report is written about, so a weapon added to the shop moves both. Once
     every one is theirs, the line says only that. ]]
local function footerText(): string
	local store = profile()
	if not store or not store:isReady() then
		return PERMANENT
	end
	local owned, total = GoalBook.ownedCount()
	if owned >= total then
		return "ROSTER COMPLETE"
	end
	return string.format("%d OF %d OWNED · %s", owned, total, PERMANENT)
end

local function refreshBalance()
	local store = profile()
	--[[ Held while a purchase is in flight. The server takes the money (the
	     attribute moves) a moment before it answers, and writing the lower
	     number then would leave nothing for the roll that starts on the answer.
	     So the roll runs from the number the player last read down to the
	     server's, and this screen never does the subtraction itself — the rule
	     in the header, kept. A refusal or a timeout ends the purchase, and the
	     redraw that follows writes whatever is true. ]]
	if not (store and store:isPending() and balance:shown() ~= nil) then
		balance:write(dollarsNow())
	end

	local degraded = store and store:isDegraded()
	warningLabel.Visible = degraded == true
	warningLabel.Text = if degraded then "OFFLINE — NOTHING BOUGHT NOW WILL BE SAVED" else ""
	hintLabel.Visible = not degraded
	hintLabel.Text = footerText()
end

local function refreshRows()
	for _, row in rows do
		local text, color = rowStatus(row.entry)
		row.status.Text = text
		row.status.TextColor3 = color

		local selected = state.selected == row.entry.id
		row.bar.BackgroundTransparency = if selected then 0 else 1
		row.name.TextColor3 = if row.entry.soon
			then COLOR.TextDim
			elseif selected then COLOR.AccentBright
			else COLOR.TextPrimary
		row.button.BackgroundTransparency = if selected then 0.9 else 1
	end
end

--[[ The buy button, which is four different buttons depending on what is
     selected. Kept in one function so they cannot drift: every path sets both
     the text and whether it is pressable. ]]
local function refreshBuy()
	local pass = selectedPass()
	if pass then
		--[[ Robux, so nothing here consults the Dollars balance: Roblox decides
		     whether they can afford it, on its own prompt, with its own money. ]]
		buyButton.Visible = true
		local text, color, pressable = passStatus(pass)
		buyLabel.Text = if pressable then "BUY  " .. text else text
		buyLabel.TextColor3 = if pressable then COLOR.AccentBright else color
		buyButton.Selectable = pressable
		buyButton.BackgroundTransparency = if pressable then 0.15 else 0.6
		buyButton.Active = pressable
		return
	end

	local entry = EconomyConfig.get(state.selected)
	local store = profile()
	if not entry or not store then
		buyButton.Visible = false
		return
	end

	buyButton.Visible = true
	local pressable = false
	local text, color = "", COLOR.TextPrimary

	if entry.soon then
		text, color = "COMING SOON", COLOR.TextDim
	elseif store:owns(entry.id) then
		text, color = "OWNED", COLOR.TextSecondary
	elseif store:isPending(entry.id) then
		text, color = "BUYING…", COLOR.Accent
	elseif not store:isReady() then
		text, color = "LOADING…", COLOR.TextDim
	elseif store:canAfford(entry.id) then
		text, color, pressable = "BUY  " .. EconomyConfig.format(entry.price), COLOR.AccentBright, true
	else
		--[[ Short of it: the button offers to SAVE for it rather than sitting
		     dead, and names the gap rather than the price, because the gap is
		     the number that changes as the player earns. Pressing it pins the
		     item (ProfileController:setGoal) and the menu follows it from then
		     on; pressing SAVING takes the pin off. canPin is the server's rule,
		     so an owner, or anything the server would refuse, is never offered
		     the button and keeps the old dead NEED line. ]]
		local short = EconomyConfig.format(entry.price - store:getDollars()) .. " SHORT"
		if store:getGoal() == entry.id then
			text, color, pressable = "SAVING · " .. short, COLOR.Accent, true
		elseif store:canPin(entry.id) then
			text, color, pressable = "SAVE FOR IT · " .. short, COLOR.TextPrimary, true
		else
			text, color = "NEED " .. EconomyConfig.format(entry.price), COLOR.TextDim
		end
	end

	buyLabel.Text = text
	buyLabel.TextColor3 = color
	buyButton.Selectable = pressable
	buyButton.BackgroundTransparency = if pressable then 0.15 else 0.6
	buyButton.Active = pressable
end

-- ── OWNED ───────────────────────────────────────────────────────────────────

--[[ Whether the selected thing is already this player's: a weapon in the
     profile, or a pass Roblox says they hold.

     A weapon whose purchase is still in flight answers no, even once the
     server's sync has listed it. The answer that follows is what STAMPS the
     chip, and a chip that appeared quietly a frame early would then visibly
     jump back up to twice its size to be stamped. ]]
local function selectedOwned(): boolean
	local pass = selectedPass()
	if pass then
		local passStore = passes()
		return passStore ~= nil and passStore:owns(pass.id) == true
	end
	local entry = EconomyConfig.get(state.selected)
	local store = profile()
	if not entry or entry.soon or not store then
		return false
	end
	return store:owns(entry.id) and not store:isPending(entry.id)
end

--[[
	How far the chip may reach to the right of its corner before it meets what
	is on show, in reference pixels.

	The preview frames a gun inside a circle around the middle of the picture
	(WeaponPreview.reach says how big), and a pass's art is a fitted square; the
	chip hangs off the left edge, so its room is the gap between the corner and
	the left of that circle or square. Every landscape layout this column is
	drawn at — a phone's included — leaves it well over what the chip needs, at
	rest and mid-stamp. A window dragged tall and narrow is the one place it can
	run short, and there the chip stays out rather than land on the gun: the row
	and the buy button still say OWNED.
]]
local function ownedRoom(): number
	local reach = if selectedPass() then ART_REACH else WeaponPreview.reach()
	return state.pictureWidth * 0.5 - reach * state.pictureHeight - SHOP_FX.OwnedPad
end

--[[ OWNED as a quiet corner mark: up while an owned thing is selected and the
     picture has room for it, gone otherwise. Never stamps — stampOwned does
     that, once, for the purchase itself. ]]
local function refreshOwned()
	owned:show(state.previewRoom and selectedOwned(), ownedRoom())
end

--[[ The purchase: OWNED stamped into the corner, with UI.Stamp on top of the
     WaveCleared the purchase already plays. Only onto a picture that is there
     to be stamped. ]]
local function stampOwned()
	if state.previewRoom then
		owned:stampIn(ownedRoom())
	end
end

-- ── the stat bars ───────────────────────────────────────────────────────────

local function refreshStats(definition: any)
	local stats = statsFor(definition)
	for index, row in statRows do
		local stat = stats[index]
		--[[ Three reasons a row is not drawn: this family has no such row at all
		     (melee shows four where a gun shows six), this weapon has no such
		     number, or the column is too short to hold the row. See layoutDetail. ]]
		local has = stat ~= nil
			and definition ~= nil
			and typeof(definition[stat.key]) == "number"
			and index <= state.visibleStats
		row.holder.Visible = has
		if has then
			--[[ The label is written here rather than at build, because which stat
			     row three IS depends on what is selected: MAGAZINE for a gun,
			     REACH for a machete. ]]
			row.label.Text = stat.label
			--[[ Eased rather than set, flashing where it beats the gun selected
			     just before — and left alone when it is the same gun redrawn by
			     a relayout. See ShopFloor.draw. ]]
			ShopFloor.draw(row.bar, index, stat.key, statFraction(definition, stat), state.statsFromOpen)
		else
			-- Nothing on this row for the next selection to be better than.
			ShopFloor.forget(row.bar)
		end
	end
end

local function select(itemId: string)
	local pass = PassConfig.get(itemId)
	if pass then
		state.selected = itemId
		showPass(pass)
		nameLabel.Text = pass.displayName
		classLabel.Text = "GAME PASS · PERMANENT"
		blurbLabel.Text = pass.blurb
		priceLabel.Text = PassConfig.format(pass.robux)
		refreshRows()
		refreshBuy()
		refreshOwned()
		return
	end

	local entry = EconomyConfig.get(itemId)
	if not entry then
		return
	end
	state.selected = itemId
	showPass(nil)

	local definition = WeaponConfig.get(itemId)
	nameLabel.Text = displayNameOf(entry)
	classLabel.Text = if definition
		then string.format("%s · %s", string.upper(definition.class), string.upper(definition.slot))
		else "NOT YET AVAILABLE"
	blurbLabel.Text = entry.blurb or ""

	local price = EconomyConfig.priceOf(itemId)
	priceLabel.Text = if price == nil
		then ""
		elseif price <= 0 then "INCLUDED"
		else EconomyConfig.format(price)

	local shown = preview:setWeapon(if entry.soon then nil else itemId)
	previewMissing.Visible = not shown
	previewMissing.Text = if entry.soon then "MODEL COMING SOON" else "NO MODEL SUPPLIED"

	refreshStats(definition)
	refreshRows()
	refreshBuy()
	--[[ The corner chip follows the selection: reselecting something owned
	     shows it at rest, with no stamp. ]]
	refreshOwned()
end

local function releaseRows()
	rowTrove:clean()
	for _, row in rows do
		row.button:Destroy()
	end
	table.clear(rows)
	state.firstRow = nil
end

local function buildRow(entry: any, index: number)
	local height = rowHeight()
	local button = Widgets.button(list, entry.id)
	button.Size = UDim2.new(1, -(PANEL.ScrollBarWidth + LAYOUT.ElementGap), 0, height)
	button.LayoutOrder = index
	button.BackgroundColor3 = COLOR.TextPrimary

	local bar = Widgets.frame(button, "Bar", COLOR.Accent, 1)
	bar.Size = UDim2.new(0, 3, 1, 0)

	local name = Widgets.label(button, "Name", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	name.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 0)
	name.Size = UDim2.new(0.62, 0, 1, 0)
	name.Text = displayNameOf(entry)

	local status = Widgets.label(button, "Status", FONT.Numeric, TEXT.Small, COLOR.TextSecondary)
	status.AnchorPoint = Vector2.new(1, 0)
	status.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 0)
	status.Size = UDim2.new(0.36, 0, 1, 0)
	status.TextXAlignment = Enum.TextXAlignment.Right

	local rule = Widgets.frame(button, "Rule", COLOR.Border, 0.5)
	rule.AnchorPoint = Vector2.new(0, 1)
	rule.Position = UDim2.new(0, 0, 1, 0)
	rule.Size = UDim2.new(1, 0, 0, LAYOUT.BorderThickness)

	local row = { entry = entry, button = button, name = name, status = status, bar = bar }
	--[[ refreshRows rather than a bare clear: a SELECTED row rests at 0.9, and
	     wiping it to transparent on mouse-leave would drop the selection
	     highlight until something else happened to redraw. ]]
	Widgets.rowHover(rowTrove, button, refreshRows)
	rowTrove:connect(button.Activated, function()
		if state.selected ~= entry.id then
			UiSound.play(AudioConfig.UI.MenuHover)
			select(entry.id)
		end
	end)
	table.insert(rows, row)
	state.firstRow = state.firstRow or button
end

local function renderCategory(category: string)
	state.category = category
	releaseRows()

	--[[ The one place the two catalogues meet. buildRow needs an `id` and a
	     `displayName` and a PassConfig entry has both, so a pass row is built by
	     the same function as a rifle's — only where the list comes from differs,
	     and rowStatus already knows how to price each. ]]
	local entries = if category == PASS_CATEGORY
		then PassConfig.Passes
		else EconomyConfig.inCategory(category)
	for index, entry in entries do
		buildRow(entry, index)
	end
	list.CanvasPosition = Vector2.zero
	list.CanvasSize = UDim2.fromOffset(0, #entries * rowHeight())

	for _, tab in tabs do
		local selected = tab.category == category
		tab.label.TextColor3 = if selected then COLOR.AccentBright else COLOR.TextSecondary
		tab.underline.BackgroundTransparency = if selected then 0 else 1
	end

	--[[ Selection follows the tab rather than persisting across it: a detail
	     panel showing a rifle while the MELEE list is on screen is a panel
	     nobody can explain. ]]
	if entries[1] then
		select(entries[1].id)
	end
end

-- ── buying ──────────────────────────────────────────────────────────────────

local function showMessage(text: string, color: Color3)
	messageLabel.Text = text
	messageLabel.TextColor3 = color
	state.messageUntil = os.clock() + MESSAGE_SECONDS
	task.delay(MESSAGE_SECONDS, function()
		if os.clock() >= state.messageUntil then
			messageLabel.Text = ""
		end
	end)
end

--[[
	What a purchase that went through says, and how it sounds.

	PURCHASED on the WaveCleared sting, as it always was, except for two
	purchases that are bigger than that and say so instead:
	  * the one that completes the roster — ROSTER COMPLETE · 32 OF 32, in
	    AccentBright and on UI.LevelUp rather than the shop's own sting,
	    because it ends a ladder about sixty-five won rounds long;
	  * the one that was pinned when BUY was pressed — SAVED FOR IT · THE M4A1
	    IS YOURS, the payoff for having said so in advance.
	The roster outranks the pin when one purchase is both. Words in a message,
	no motion, so Reduce Motion has nothing to take away.
]]
local function announcePurchase(itemId: string, wasPinned: boolean)
	local store = profile()
	local roster = GoalBook.inRoster(itemId)
	local owned, total = GoalBook.ownedCount()
	--[[ The server syncs the new unlock as it grants it and answers after, so
	     the gun is normally counted already. If the sync is behind the
	     answer, it is counted here, so the 32nd gun is never mistaken for the
	     31st. ]]
	if roster and store and not store:owns(itemId) then
		owned += 1
	end
	if roster and owned >= total then
		UiSound.play(AudioConfig.UI.LevelUp)
		showMessage(string.format("ROSTER COMPLETE · %d OF %d", total, total), COLOR.AccentBright)
	elseif wasPinned then
		UiSound.play(AudioConfig.UI.WaveCleared)
		showMessage("SAVED FOR IT · THE " .. GoalBook.nameOf(itemId) .. " IS YOURS", COLOR.Accent)
	else
		UiSound.play(AudioConfig.UI.WaveCleared)
		showMessage("PURCHASED", COLOR.Accent)
	end
end

local function attemptBuy()
	local pass = selectedPass()
	if pass then
		local passStore = passes()
		--[[ Asks the server for the prompt rather than calling
		     PromptGamePassPurchase here. Not a security boundary — a client can
		     prompt itself — but it keeps one place that knows which passes exist,
		     so a stale id is refused instead of opening Roblox's "item
		     unavailable" dialog. See PassService. ]]
		if passStore and passStore:promptPurchase(pass.id) then
			UiSound.play(AudioConfig.UI.MenuConfirm)
		end
		return
	end

	local store = profile()
	local entry = EconomyConfig.get(state.selected)
	if not store or not entry or entry.soon or store:owns(entry.id) then
		return
	end

	--[[ Short of it, the press pins or unpins instead of asking for a purchase
	     the server would only refuse. A preference rather than a sale, so it
	     is drawn at once (ProfileController predicts it, and the redraw rides
	     its `changed`). A purchase still in flight, or a profile still loading,
	     falls through to buy(), which refuses both as it always has. ]]
	if store:isReady() and not store:isPending(entry.id) and not store:canAfford(entry.id) then
		if store:getGoal() == entry.id then
			if store:setGoal("") then
				UiSound.play(AudioConfig.UI.MenuBack)
			end
		elseif store:setGoal(entry.id) then
			UiSound.play(AudioConfig.UI.MenuConfirm)
		end
		return
	end

	local pinned = store:getGoal() == entry.id
	if store:buy(entry.id) then
		state.savedFor = if pinned then entry.id else ""
		UiSound.play(AudioConfig.UI.MenuConfirm)
		refreshBuy()
	end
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

	trove:connect(holder.Activated, function()
		if state.category ~= category then
			UiSound.play(AudioConfig.UI.MenuHover)
			renderCategory(category)
		end
	end)
	table.insert(tabs, { category = category, label = label, underline = underline, button = holder })
end

local function buildStatRow(index: number, top: number, height: number)
	local holder = Widgets.frame(detail, "Stat" .. index, COLOR.Panel, 1)
	holder.Position = UDim2.new(0, 0, 0, top)
	holder.Size = UDim2.new(1, 0, 0, height)

	--[[ Text left blank: refreshStats writes it, because which stat a row shows
	     depends on the family of whatever is selected. ]]
	local label = Widgets.label(holder, "Label", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	label.Size = UDim2.new(0.34, 0, 1, 0)

	local track = Widgets.frame(holder, "Track", COLOR.Border, 0.4)
	track.AnchorPoint = Vector2.new(1, 0.5)
	track.Position = UDim2.new(1, 0, 0.5, 0)
	track.Size = UDim2.new(0.62, 0, 0, LAYOUT.BorderThickness * 3)

	local fill = Widgets.frame(track, "Fill", COLOR.Accent, 0)
	fill.Size = UDim2.new(0, 0, 1, 0)

	--[[ The fill is the bar ShopFloor moves; refreshStats says where to. ]]
	statRows[index] = { holder = holder, fill = fill, label = label, bar = ShopFloor.bar(fill, trove) }
end

local function buildDetail(parent: Frame)
	detail = Widgets.frame(parent, "Detail", COLOR.Panel, 1)
	detail.Position = UDim2.new(LIST_WIDTH, LAYOUT.ScreenMargin, 0, 0)
	detail.Size = UDim2.new(1 - LIST_WIDTH, -LAYOUT.ScreenMargin, 1, 0)

	preview = WeaponPreview.new(detail, "Preview")
	preview.frame.Size = UDim2.new(1, 0, PREVIEW_HEIGHT, 0)

	--[[ 512x512 art, fitted rather than stretched: the pass image is square and
	     the preview slot is not, and a stretched storefront image is the first
	     thing that reads as unfinished on a screen asking for money. ]]
	passImage = Instance.new("ImageLabel")
	passImage.Name = "PassImage"
	passImage.BackgroundTransparency = 1
	passImage.ScaleType = Enum.ScaleType.Fit
	passImage.Size = UDim2.new(1, 0, PREVIEW_HEIGHT, 0)
	passImage.Visible = false
	passImage.Parent = detail

	grantsLabel = Widgets.label(detail, "Grants", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	grantsLabel.TextYAlignment = Enum.TextYAlignment.Top
	grantsLabel.TextWrapped = true
	grantsLabel.Visible = false

	previewMissing = Widgets.label(detail, "NoModel", FONT.Body, TEXT.Small, COLOR.TextDim)
	previewMissing.AnchorPoint = Vector2.new(0.5, 0.5)
	previewMissing.Position = UDim2.new(0.5, 0, PREVIEW_HEIGHT * 0.5, 0)
	previewMissing.Size = UDim2.new(1, 0, 0, TEXT.Body)
	previewMissing.TextXAlignment = Enum.TextXAlignment.Center
	previewMissing.Visible = false

	nameLabel = Widgets.label(detail, "Name", FONT.Display, TEXT.Heading, COLOR.TextPrimary)
	nameLabel.Size = UDim2.new(0.66, 0, 0, TEXT.Heading + 4)

	priceLabel = Widgets.label(detail, "Price", FONT.Numeric, TEXT.Large, COLOR.Accent)
	priceLabel.AnchorPoint = Vector2.new(1, 0)
	priceLabel.Size = UDim2.new(0.34, 0, 0, TEXT.Heading)
	priceLabel.TextXAlignment = Enum.TextXAlignment.Right

	classLabel = Widgets.label(detail, "Class", FONT.Body, TEXT.Tiny, COLOR.TextSecondary)
	classLabel.Size = UDim2.new(1, 0, 0, TEXT.Body)

	blurbLabel = Widgets.label(detail, "Blurb", FONT.Body, TEXT.Small, COLOR.TextDim)
	blurbLabel.Size = UDim2.new(1, 0, 0, TEXT.Body)

	for index = 1, STAT_ROWS do
		buildStatRow(index, 0, STAT_HEIGHT)
	end

	buyButton = Widgets.button(detail, "Buy")
	buyButton.AnchorPoint = Vector2.new(1, 1)
	buyButton.Position = UDim2.new(1, 0, 1, 0)
	buyButton.Size = UDim2.fromOffset(220, 40)
	buyButton.BackgroundColor3 = COLOR.PanelRaised
	buyButton.BackgroundTransparency = PANEL.ActionFill

	Widgets.stroke(buyButton, COLOR.Border)
	buyLabel = Widgets.label(buyButton, "Label", FONT.Heading, TEXT.Body, COLOR.AccentBright)
	buyLabel.Size = UDim2.fromScale(1, 1)
	buyLabel.TextXAlignment = Enum.TextXAlignment.Center
	--[[ Scaled down, never up: Body unless a line does not fit, and never below
	     Small. Only one does not — SAVE FOR IT · $24,000 SHORT is about 187 px
	     at Body against the 170-px button a phone gets (layoutDetail's
	     compact), where it steps down to about 14. Padded so no state's text
	     ever runs into the button's stroke. ]]
	buyLabel.TextScaled = true
	local buyBounds = Instance.new("UITextSizeConstraint")
	buyBounds.MinTextSize = TEXT.Small
	buyBounds.MaxTextSize = TEXT.Body
	buyBounds.Parent = buyLabel
	local buyPadding = Instance.new("UIPadding")
	buyPadding.PaddingLeft = UDim.new(0, LAYOUT.ElementGap)
	buyPadding.PaddingRight = UDim.new(0, LAYOUT.ElementGap)
	buyPadding.Parent = buyLabel

	trove:connect(buyButton.Activated, attemptBuy)

	--[[ Wrapped, and sized by layoutDetail to the room left of the buy button.
	     SAVED FOR IT names the gun, and the longest of those lines (about 276
	     px) runs under the button in any window narrower than a phone held
	     sideways; a second line is better than text under a control. ]]
	messageLabel = Widgets.label(detail, "Message", FONT.Body, TEXT.Small, COLOR.Danger)
	messageLabel.AnchorPoint = Vector2.new(0, 1)
	messageLabel.Position = UDim2.new(0, 0, 1, 0)
	messageLabel.Size = UDim2.new(0.6, 0, 0, 40)
	messageLabel.TextWrapped = true

	--[[ OWNED, in the top-left corner of the picture — which is the column's own
	     top-left, because the picture starts there. A chip and never a
	     watermark: one word, beside the gun and never over it (see ownedRoom).
	     Built last so it draws over the picture and a pass's art, at the default
	     ZIndex like everything else here, because the shop's door has to cover
	     it too. ]]
	owned = ShopFloor.Owned.new(detail, trove)
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Shop"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Settings
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")

	--[[ The one panel with a door: a roller shutter over the body that flies up
	     on every open. Widgets.panel draws and plays it; nothing on this screen
	     may give itself a ZIndex, or it would come through the door. ]]
	local chrome = Widgets.panel(layer, trove, "SHOP", function()
		ShopController:close()
	end, { door = "shutter" })
	panel = chrome.frame

	local inner = Widgets.frame(panel, "Inner", COLOR.Panel, 1)
	inner.Position = UDim2.fromOffset(LAYOUT.PanelPadding, HEADER_HEIGHT + TAB_HEIGHT + 6)
	inner.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 1, -BODY_INSET)

	--[[ The balance sits in the header between the title and CLOSE, right-aligned
	     against the inside edge of the CLOSE button. It is the number a player
	     checks before every other decision on this screen, so it is the second
	     thing in reading order rather than something in a footer. ]]
	local balanceInset = LAYOUT.PanelPadding + PANEL.CloseWidth + LAYOUT.ElementGap
	balanceLabel = Widgets.label(panel, "Balance", FONT.Numeric, TEXT.Heading, COLOR.Accent)
	balanceLabel.AnchorPoint = Vector2.new(1, 0)
	balanceLabel.Position = UDim2.new(1, -balanceInset, 0, 0)
	balanceLabel.Size = UDim2.new(0.5, 0, 0, PANEL.HeaderHeight)
	balanceLabel.TextXAlignment = Enum.TextXAlignment.Right
	--[[ The word BALANCE rides in the same label rather than in one beside it,
	     because the number's width changes with the number and a separate caption
	     would have to be repositioned every time it did. RichText is one string
	     and one right edge. ]]
	balanceLabel.RichText = true
	balance = ShopFloor.Roll.new(balanceLabel, balanceText)

	--[[ In the footer, not stacked under the balance.

	     The panel has always reserved FOOTER_HEIGHT at the bottom and drawn
	     nothing in it, while this warning was crammed into the header where it
	     ran through the accent rule and over the tabs. A warning about the whole
	     screen belongs across the whole width of it. ]]
	local footRule = Widgets.frame(panel, "FootRule", COLOR.Border, 0)
	footRule.AnchorPoint = Vector2.new(0, 1)
	footRule.Position = UDim2.new(0, 0, 1, -FOOTER_HEIGHT)
	footRule.Size = UDim2.new(1, 0, 0, LAYOUT.BorderThickness)

	warningLabel = Widgets.label(panel, "Warning", FONT.Body, TEXT.Small, COLOR.Danger)
	warningLabel.AnchorPoint = Vector2.new(0, 1)
	warningLabel.Position = UDim2.new(0, LAYOUT.PanelPadding, 1, 0)
	warningLabel.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, FOOTER_HEIGHT)
	warningLabel.Visible = false

	--[[ What the footer says when there is nothing wrong. It occupies the same
	     line as the warning and gives way to it, because a player who is about to
	     lose a purchase does not also need to be told purchases are permanent.
	     refreshBalance puts the roster count in front of it (footerText). ]]
	hintLabel = Widgets.label(panel, "Hint", FONT.Body, TEXT.Small, COLOR.TextDim)
	hintLabel.AnchorPoint = Vector2.new(0, 1)
	hintLabel.Position = UDim2.new(0, LAYOUT.PanelPadding, 1, 0)
	hintLabel.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, FOOTER_HEIGHT)
	hintLabel.Text = PERMANENT

	tabHolder = Widgets.frame(panel, "Tabs", COLOR.Panel, 1)
	tabHolder.Position = UDim2.fromOffset(0, HEADER_HEIGHT + 2)
	tabHolder.Size = UDim2.new(1, 0, 0, TAB_HEIGHT)
	for index, category in EconomyConfig.Categories do
		buildTab(category, index, #EconomyConfig.Categories)
	end

	list = Widgets.scroller(inner, "List")
	list.Size = UDim2.new(LIST_WIDTH, 0, 1, 0)
	Widgets.list(list)

	buildDetail(inner)
end

--[[
	Lays the detail column out against the height it actually has.

	Everything under the preview was positioned as `PREVIEW_HEIGHT` (a fraction)
	plus a fixed offset, which is fine at the design height and wrong everywhere
	else: on a phone the panel is 430 reference pixels rather than 620, the
	column is 306, and 214 pixels of name-price-class-blurb-and-six-stat-bars
	starting 42% of the way down ran 80 pixels past the buy button and out of the
	panel entirely. It was invisible on every desktop and every tablet.

	So the fixed content is measured, the preview gets whatever is left, and
	below COMPACT the least useful rows go: the blurb (which is empty for all but
	real weapon anyway — only placeholders carry one) and then the stat rows
	shrink. The preview never goes below PREVIEW_MIN, because a shop with no
	picture of the thing is not a shop.
]]
local PREVIEW_MIN = 96
--[[ Below this there is no picture worth drawing, so the row goes entirely
     rather than showing a letterbox. Only reachable in a desktop window
     deliberately resized smaller than any device this game ships on. ]]
local PREVIEW_HIDE = 40
local BUY_HEIGHT = 40
local BUY_HEIGHT_COMPACT = 34

local function layoutDetail()
	if not detail then
		return
	end
	--[[ The column's height from the numbers that size it — the panel's own
	     height, which refreshPanelSize sets in reference pixels, less the body
	     inset — and not off AbsoluteSize as it used to be. Every panel now RISES
	     in on a UIScale (Widgets.panel), and AbsoluteSize includes that scale
	     while it plays: measured on open, the column was laid out for a panel 3%
	     shorter than the one it settles into, and stayed that way until the next
	     resize. This is also never a frame late, which AbsoluteSize after a
	     resize is — see refreshPanelSize. ]]
	local height = panel.Size.Y.Offset - BODY_INSET
	if height <= 0 then
		return
	end

	local compact = height < 380
	local statHeight = if compact then STAT_HEIGHT_COMPACT else STAT_HEIGHT
	local buyHeight = if compact then BUY_HEIGHT_COMPACT else BUY_HEIGHT
	local headBlock = TEXT.Heading + 6 + TEXT.Body + (if compact then 0 else TEXT.Body + 4)
	local statBlock = STAT_ROWS * statHeight
	local fixed = headBlock + statBlock + buyHeight + LAYOUT.ElementGap * 3

	local previewHeight = height - fixed
	local shown = STAT_ROWS

	--[[
		When even the minimum picture does not fit, stat rows come off rather than
		the column overflowing.

		The picture wins because it is what the player came to look at, and STATS
		is ordered by how much the answer matters — damage, then rate, then the
		rest — so the rows that go are the ones nobody
		decides on. Never below two: one bar compares nothing.
	]]
	if previewHeight < PREVIEW_MIN then
		local shortfall = PREVIEW_MIN - previewHeight
		shown -= math.clamp(math.ceil(shortfall / statHeight), 0, STAT_ROWS - 2)
		fixed = headBlock + shown * statHeight + buyHeight + LAYOUT.ElementGap * 3
		--[[ Whatever is left, and no floor this time. PREVIEW_MIN decided how many
		     bars to drop; it is not a promise the column can keep at every size,
		     and re-applying it here is what put a Roblox window resized down to
		     300 pixels back into overflow. Below PREVIEW_HIDE there is no picture
		     worth drawing and the row goes entirely. ]]
		previewHeight = math.max(height - fixed, 0)
	end
	state.visibleStats = shown

	local top = previewHeight + LAYOUT.ElementGap

	local hasRoom = previewHeight >= PREVIEW_HIDE
	state.previewRoom = hasRoom
	local pass = selectedPass()
	preview.frame.Visible = hasRoom and pass == nil
	preview.frame.Size = UDim2.new(1, 0, 0, previewHeight)
	previewMissing.Position = UDim2.new(0.5, 0, 0, previewHeight * 0.5)
	previewMissing.Visible = previewMissing.Visible and hasRoom and pass == nil

	-- The pass art takes the picture's slot, and its contents take the bars'.
	passImage.Size = UDim2.new(1, 0, 0, previewHeight)
	passImage.Visible = hasRoom and pass ~= nil

	--[[ The picture is the column's full width: the body, less the list's share
	     and the margin between them. Kept for the OWNED chip's room. ]]
	state.pictureWidth = (panel.Size.X.Offset - LAYOUT.PanelPadding * 2) * (1 - LIST_WIDTH)
		- LAYOUT.ScreenMargin
	state.pictureHeight = previewHeight
	refreshOwned()

	nameLabel.Position = UDim2.fromOffset(0, top)
	priceLabel.Position = UDim2.new(1, 0, 0, top + 2)
	classLabel.Position = UDim2.fromOffset(0, top + TEXT.Heading + 6)
	blurbLabel.Visible = not compact
	blurbLabel.Position = UDim2.fromOffset(0, top + TEXT.Heading + TEXT.Body + 8)

	local statTop = top + headBlock + LAYOUT.ElementGap
	for index, row in statRows do
		row.holder.Position = UDim2.fromOffset(0, statTop + (index - 1) * statHeight)
		row.holder.Size = UDim2.new(1, 0, 0, statHeight)
	end

	grantsLabel.Position = UDim2.fromOffset(0, statTop)
	grantsLabel.Size = UDim2.new(1, 0, 0, statBlock)
	--[[ Which rows exist is this function's answer; whether a given weapon HAS
	     that number is refreshStats'. Re-run so the two agree without either
	     needing to know the other's rule.

	     A pass resolves to nil here and refreshStats hides every bar for a nil
	     definition, which is the right answer for it as well — no third branch
	     needed. ]]
	refreshStats(WeaponConfig.get(state.selected))

	local buyWidth = if compact then 170 else 220
	buyButton.Size = UDim2.fromOffset(buyWidth, buyHeight)
	messageLabel.Size = UDim2.new(1, -(buyWidth + LAYOUT.ElementGap), 0, buyHeight)
end

--[[
	Fits the panel to the screen it is on.

	The same problem the settings panel has: everything inside is laid out in
	reference pixels and ScaleLayer keeps those honest, but the layer's WIDTH in
	reference pixels moves with the aspect ratio because the scale factor comes
	from height alone. A phone held upright is about 500 reference pixels across
	and a panel fixed at 860 would hang off both edges.
]]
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
	--[[ Deferred. This used to be because the column's AbsoluteSize lagged the
	     resize by a frame; layoutDetail no longer reads it, but it still runs
	     best once whatever else this frame changes has landed — an open's
	     selection included — so the column is laid out once, for what is on it. ]]
	task.defer(layoutDetail)
end

-- ── suppression ─────────────────────────────────────────────────────────────

local function menuIsOpen(): boolean
	local menu = Registry.find("MainMenuController")
	if not menu or typeof(menu.isOpen) ~= "function" then
		return false
	end
	local ok, open = pcall(menu.isOpen, menu)
	return ok and open == true
end

--[[ This panel's own hold on input and the cursor. It used to lean on whatever
     opened it, but a locked row in the round-start loadout editor opens it in
     prep with no menu up: the survivor stayed live and the pointer stayed
     pinned to the middle of a full-screen shop. Same pattern as the loadout
     editor, and close() hands back to a menu still up. ]]
local restore = {
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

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

-- ── public API ──────────────────────────────────────────────────────────────

function ShopController:isOpen(): boolean
	return state.open
end

--[[ `category` opens the shop ON a tab rather than on whichever one was last
     looked at. Used by the loadout picker, which sends a player here because
     they pressed a specific locked weapon and should land where that weapon is
     sold. Ignored if it names a tab that does not exist, so a bad caller opens
     the shop rather than nothing. ]]
function ShopController:open(category: string?, itemId: string?)
	if typeof(category) == "string" and table.find(EconomyConfig.Categories, category) then
		state.category = category
	end
	-- And on the row that was pressed, when the caller says which.
	local function focusItem()
		if typeof(itemId) == "string" and (EconomyConfig.get(itemId) or PassConfig.get(itemId)) then
			select(itemId)
		end
	end
	if state.open then
		--[[ Already open, and pointed at a different tab than it was: redraw it
		     there. Without this, opening the shop from a locked row while it is
		     somehow already up would silently ignore the request. ]]
		renderCategory(state.category)
		focusItem()
		return
	end
	state.open = true
	gui.Enabled = true
	setSuppressed(true)
	FreeCursor.take(restore)
	refreshPanelSize()
	--[[ For the rest of this call the bars start from empty and wait for the
	     shutter, whatever gets selected on the way — the tab's first row, and
	     then the item a caller asked for. ]]
	state.statsFromOpen = true
	renderCategory(state.category)
	focusItem()
	layoutDetail()
	state.statsFromOpen = false
	refreshBalance()
	preview:setTurning(true)
	GamepadFocus.capture(state.firstRow)
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

function ShopController:close()
	if not state.open then
		return
	end
	state.open = false
	gui.Enabled = false
	--[[ Anything still moving lands now, out of sight, so the next open starts
	     from what is true rather than from halfway through this one. ]]
	balance:finish()
	owned:settle()
	--[[ The viewport stops rendering the moment nobody is looking at it. A
	     ViewportFrame is a second render pass and a rotating gun behind a closed
	     menu is the definition of a frame spent on nothing. ]]
	preview:setTurning(false)
	GamepadFocus.release(state.firstRow)
	FreeCursor.giveBack(restore)
	setSuppressed(false)
	if menuIsOpen() then
		callController("MainMenuController", "reassertSuppression")
	end
	UiSound.play(AudioConfig.UI.MenuBack)
end

function ShopController:toggle()
	if state.open then
		self:close()
	else
		self:open()
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function ShopController:init()
	build()
end

function ShopController:start()
	WeaponPreview.awaitAssets()

	--[[ A round starting closes the shop. The lobby clock runs while it is
	     open, and the menu closing under it took nothing else down: the panel
	     sat over the spawn. ]]
	--[[ Not for a player who is not in the round, having left it or come too late to
	     be spawned with it: their menu stays up, and so may this. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		local now = Workspace:GetAttribute(Attributes.Game.RoundState)
		local watching = Enums.SurvivorState.Spectating
		if
			state.open
			and (now == Enums.RoundState.Starting or now == Enums.RoundState.InProgress)
			and Players.LocalPlayer:GetAttribute(Attributes.Player.LeftMatch) ~= true
			and Attributes.get(Players.LocalPlayer, Attributes.Player.State, watching) ~= watching
		then
			ShopController:close()
		end
	end)

	--[[ Robux ownership arrives on its own schedule and not with the profile.
	     PassService answers on join, retries a failed check, and writes straight
	     into its cache the moment PromptGamePassPurchaseFinished fires — so the
	     row that said CHECKING… becomes a price, and the price becomes OWNED,
	     without the player touching anything. Redrawn here rather than polled. ]]
	local passStore = passes()
	if passStore then
		--[[ Remembered so a purchase can be CELEBRATED rather than merely
		     redrawn. A Robux buy has no PurchaseResult to answer it — the money
		     changes hands at Roblox and PassService pushes the new ownership —
		     so without watching for the not-owned → owned edge, the only sign
		     anything happened is a button quietly relabelling itself. The
		     Dollars path says PURCHASED out loud; this should too. ]]
		--[[ Only an edge from a KNOWN not-owned counts. Ownership starts unknown
		     and a failed check retries later, so a pass bought last week used
		     to arrive as false -> true and play the PURCHASED fanfare. ]]
		local ownedBefore: { [string]: boolean } = {}
		local knownBefore: { [string]: boolean } = {}
		local function isKnown(id: string): boolean
			if typeof(passStore.isKnown) ~= "function" then
				return true
			end
			return passStore:isKnown(id) == true
		end
		for _, pass in PassConfig.Passes do
			ownedBefore[pass.id] = passStore:owns(pass.id)
			knownBefore[pass.id] = isKnown(pass.id)
		end

		trove:add(passStore.changed:connect(function()
			local bought = false
			local boughtSelected = false
			for _, pass in PassConfig.Passes do
				local now = passStore:owns(pass.id)
				if now and knownBefore[pass.id] and not ownedBefore[pass.id] then
					bought = true
					boughtSelected = boughtSelected or pass.id == state.selected
				end
				ownedBefore[pass.id] = now
				knownBefore[pass.id] = isKnown(pass.id)
			end

			--[[ The edge is tracked even with the shop shut, so the flags cannot
			     drift while it is closed and fire a stale PURCHASED on reopen. ]]
			if not state.open then
				return
			end
			if bought then
				UiSound.play(AudioConfig.UI.WaveCleared)
				showMessage("PURCHASED", COLOR.Accent)
			end
			refreshRows()
			refreshBuy()
			--[[ The pass on show just became theirs: the same stamp a gun gets.
			     No spin — a pass has art, not a turntable — and no roll, because
			     Robux never touch the Dollars balance. Anything else is redrawn. ]]
			if boughtSelected then
				stampOwned()
			else
				refreshOwned()
			end
		end))
	end

	local store = profile()
	if store then
		trove:add(store.changed:connect(function()
			if not state.open then
				return
			end
			refreshBalance()
			refreshRows()
			refreshBuy()
			--[[ Ownership can arrive without a purchase on this screen — the
			     profile landing after the shop opened, a code redeemed — and the
			     corner chip follows it like the row does. ]]
			refreshOwned()
		end))

		trove:add(store.purchaseAnswered:connect(function(itemId: string, ok: boolean, reason: string)
			--[[ Taken before the open check, so an answer that lands on a closed
			     shop still ends the purchase it was remembered for. ]]
			local savedFor = state.savedFor
			state.savedFor = ""
			if not state.open then
				return
			end
			if ok then
				announcePurchase(itemId, savedFor == itemId)
				--[[ Re-selected rather than merely redrawn: buying the thing you
				     are looking at changes its price line, its buy button and its
				     row all at once, and one path that does all three is one path
				     that cannot do two of them. ]]
				if state.selected == itemId then
					select(itemId)
					--[[ Then the payoff, for the thing on screen only: a gun
					     bought while the player had moved on to another row is
					     not the gun on the turntable. ]]
					stampOwned()
					preview:spin(SHOP_FX.SpinTurns)
				end
				--[[ Down from the number held while the purchase was in flight
				     to the one the server now reports. See refreshBalance. ]]
				balance:roll(dollarsNow())
			else
				UiSound.play(AudioConfig.UI.MenuBack)
				showMessage(reason, COLOR.Danger)
			end
			refreshBalance()
			refreshRows()
			refreshBuy()
		end))
	end

	--[[ Re-fitted on every viewport change and re-pointed when the camera is
	     replaced, which happens on death, on spectate and on rejoin. ]]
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
		end
	end)
	trove:connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), watchViewport)
	watchViewport()

	--[[ B backs out, which is what B does on every console screen there has ever
	     been. Checked before the processed guard because the panel is focused
	     while it is up and its own presses arrive marked processed. ]]
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if not state.open then
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonB then
			ShopController:close()
			return
		end
		if not processed and input.KeyCode == Enum.KeyCode.Escape then
			ShopController:close()
		end
	end)
end

function ShopController:destroy()
	rowTrove:destroy()
	if balance then
		balance:destroy()
	end
	if preview then
		preview:destroy()
	end
	-- A selection's fills are the one thing here not in a trove: made per click.
	for _, row in statRows do
		ShopFloor.halt(row.bar)
	end
	table.clear(tabs)
	table.clear(rows)
	table.clear(statRows)
	trove:destroy()
end

Registry.register("ShopController", ShopController)

return ShopController
