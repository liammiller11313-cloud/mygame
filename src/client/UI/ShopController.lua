--!nonstrict
--[[
	ShopController — the shop, and the only place Dollars are spent.

	A gun counter at night. The wall of guns is on the left, each on its hook with
	a paper price or a stamp; the one that was picked lies under the lamp on the
	right, turning, and under it stand its numbers beside the numbers of the gun
	you carry. This file is the shopkeeper: it knows the catalogue, the money and
	what is whose. What it all looks like is five files of their own:

	  UI/ShopRoom    the wall, the counter, the bulb and what the light does
	  UI/ShopRack    the guns on their hooks, and their pictures
	  UI/ShopTag     paper on a string, and the stamp
	  UI/ShopShells  the numbers, as shells, against the gun you carry
	  UI/GunOutline  the painted shape of a gun with no model

	── WHY IT IS A ROOM AND NOT A PANEL ─────────────────────────────────────────
	It was a panel: a list of words, an empty box and six thin bars, between a
	main menu that is a place and a map vote that is a table of photographs. The
	owner called it bland, and beside those two it was. So it fills the screen as
	they do, it is lit by the same bulb, and what is for sale is seen before it is
	read. One thing is the brightest at any time: the gun under the lamp.

	A room has no outside to click on, so the way out is CLOSE, and the same back
	button as everywhere (WayBack). And it hides what is behind it, which a panel
	did not: while a map vote is waiting back there, CLOSE is lit and says VOTE NOW.

	── IS IT BETTER THAN MINE ───────────────────────────────────────────────────
	The one question anybody has at a counter. Every number is drawn against the
	gun in the same slot of the loadout you spawn with: shells you would gain are
	bright, shells you would lose are hollow, and the two numbers stand side by
	side (UI/ShopShells). `lineFor` says how a number becomes shells.

	── TWO FAMILIES OF STATS ────────────────────────────────────────────────────
	A gun is compared against guns and a melee against melee, on different rows.
	Sharing one set and one normalisation was wrong in both directions: a machete
	drew MAGAZINE empty and ACCURACY, CONTROL and RELOAD all FULL, while the fire
	axe's 420 damage set a ceiling that collapsed every gun's damage into the
	bottom fifth of it. See GUN_STATS and MELEE_STATS.

	── WHERE TEN SHELLS IS ──────────────────────────────────────────────────────
	Ten is the best there is for sale and one is the worst, never an arbitrary
	number. Recoil, spread and reload are INVERTED — less is better, and a row
	that grew as a gun got worse would read backwards.

	The two machine guns stretch RELOAD to six seconds, so every other gun stands
	in the upper half of that row. That is the honest result: a belt change IS the
	slowest reload in the game, and against it a rifle's genuinely is fast.

	── A GUN WITH NO MODEL, AND ONE THAT IS COMING ──────────────────────────────
	Both are the painted outline of their kind of gun, on the rack and under the
	lamp, with a word that says which it is. An entry marked `soon` hangs with a
	SOON tag and cannot be bought: a plan, and not a hole.

	── WHAT THIS SCREEN NEVER DOES ──────────────────────────────────────────────
	It never decides whether a purchase is allowed, never prices anything from
	its own arithmetic, and never moves the balance itself. It sends an id and
	draws what comes back. See ProfileController.

	── A SALE ───────────────────────────────────────────────────────────────────
	The answer comes back yes: the tag is torn off its string and falls, the stamp
	lands where it hung, the light jumps, the gun whips round once more and the
	balance rolls down to what is left. None of it decides or waits for anything,
	and every control is live the whole time. Under Reduce Motion the stamp is
	there and the light swells once.

	── AND THEN IT IS IN YOUR HANDS ─────────────────────────────────────────────
	The button that said BUY says CARRY THIS, and one press puts the gun into the
	loadout you spawn with. It used to say OWNED and be dead, and getting a gun
	you had just bought into your hands meant closing the shop, opening LOADOUTS,
	the slot, and finding it again in a list.

	── SAVE FOR IT ──────────────────────────────────────────────────────────────
	A gun the player cannot afford yet is still a choice they can make, so its
	button offers SAVE FOR IT, and the line over it says how much is missing and
	about how many rounds that is. That pins it as the one thing they are saving
	for (ProfileController:setGoal; the server checks it and never flushes for
	it), and the menu's wallet line and the debrief follow it from then on —
	GoalBook says what they say. The count under the balance is the roster's, the
	way scripts/economy.py counts it, and the purchase that completes it, or that
	lands the pinned gun, says so in words.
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
local GameModeConfig = require(Shared.Config.GameModeConfig)
local GunBuild = require(Shared.Util.GunBuild)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local NewGuns = require(Shared.Util.NewGuns)
local PassConfig = require(Shared.Config.PassConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local Covering = require(script.Parent.Covering)
local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local GoalBook = require(script.Parent.GoalBook)
local GunOutline = require(script.Parent.GunOutline)
local ImageCheck = require(script.Parent.ImageCheck)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local ShopFloor = require(script.Parent.ShopFloor)
local ShopRack = require(script.Parent.ShopRack)
local ShopRoom = require(script.Parent.ShopRoom)
local ShopShells = require(script.Parent.ShopShells)
local ShopTag = require(script.Parent.ShopTag)
local TabKeys = require(script.Parent.TabKeys)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local WeaponPreview = require(script.Parent.WeaponPreview)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FACE = UITheme.Face
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local SHOP = UITheme.Shop
local SHOP_FX = UITheme.ShopFx
local TEXT = UITheme.TextSize

local player = Players.LocalPlayer

local TAB_HEIGHT = if UserInputService.TouchEnabled then PANEL.TabHeightTouch else PANEL.TabHeight

--[[ Which numbers are drawn, in this order, and how each one is normalised.

     `invert` marks the ones where less is better. Without it a row for recoil
     would fill up as a gun got harder to control, which is exactly backwards
     and is the kind of thing nobody notices until they have bought the wrong
     gun twice.

     `ratio` marks the one that is measured in times and not in steps. A rifle that
     hits for 28 and one for 34 are a fifth apart, which is a zombie less in every
     magazine; between a machine pistol's 16 and a marksman rifle's 100 both stood
     at two shells, and looked like the same gun. ]]
local GUN_STATS = {
	{ key = "damage", label = "DAMAGE", ratio = true },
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
	{ key = "damage", label = "DAMAGE", ratio = true },
	{ key = "rpm", label = "SWING RATE" },
	{ key = "maxRange", label = "REACH" },
	{ key = "penetration", label = "TARGETS" },
}

local STAT_ROWS = math.max(#GUN_STATS, #MELEE_STATS)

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
	FIRE RATE into the top of a scale it alone occupies the bottom of.

	So it is excluded from the extremes and still DRAWN against them. Its own rows
	then stand at one shell, which is not a bug and is not a shrug: it genuinely
	has the worst control, the slowest reload and the lowest rate of fire of
	anything in the game. What the shells cannot say is why anybody would buy it — the blast is
	not one of these six numbers — so it is the one real weapon in the catalogue
	that carries a blurb.
]]
local function isLauncher(definition: any): boolean
	return definition ~= nil and definition.class == "Launcher"
end

local function statsFor(definition: any)
	return if isMelee(definition) then MELEE_STATS else GUN_STATS
end

-- How long a line about what just happened stays before the usual one comes back.
local MESSAGE_SECONDS = 3.0
-- How long the server has to list a gun in the loadout before it is taken to have said no.
local CARRY_ANSWER = 3

local ShopController = {}

local trove = Trove.new()

local gui: ScreenGui
--[[ Everything drawn that has to be put in its place again when the screen's
     size changes, or written again when what is picked does. In one table: they
     are one shop front, and a local each would be twenty. ]]
local ui: any = {}
local room: any
local rack: any
local shells: any
local tag: any
local stamp: any
local preview: WeaponPreview.Preview
local balance: ShopFloor.Roll

local tabs: { any } = {}

local state = {
	open = false,
	suppressed = false,
	category = EconomyConfig.Categories[1],
	selected = "",
	messageUntil = 0,
	--[[ True for the length of open(): the shells wait for the lamp before they
	     are counted out. ]]
	opening = false,
	-- Set for the moment between a sale and its stamp: the tag is still falling.
	tearing = false,
	-- Counts what was picked and sold, so a stamp that was due for something else does not land.
	turn = 0,
	--[[ The gun CARRY THIS was pressed for, until the server's answer lists it.
	     Drawn at once: a button that does nothing for a quarter of a second is
	     pressed again. ]]
	carrying = "",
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
	hitting gun does 88, so DAMAGE's ceiling became 420 and every gun
	collapsed into the bottom fifth of it: the M1A EBR, the best there is, drew
	at 18%. The comparison the whole screen exists for stopped working the
	day the melee roster landed.

	Two tables now. A gun is compared against guns and a melee against melee,
	which is also the only comparison a player is ever making — nobody is
	deciding between a machete and a marksman rifle, they occupy different slots.

	Computed at require rather than per draw: it never changes at runtime, and
	doing it per selection would be the same arithmetic for every row clicked.
]]
--[[ The number a row should stand for, which is not always the raw field. A
     shell-by-shell gun's reloadTime is only the tail after the last shell, so
     the pump shotguns had the best RELOAD in the game for a four-second
     reload; and a shotgun's damage is per pellet, so the gore weapon drew
     next to no DAMAGE. ]]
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
	elseif key == "rpm" then
		return GunBuild.rate(definition)
	elseif key == "damage" and not isMelee(definition) then
		local pellets = tonumber(definition.pellets) or 1
		-- And the blast, which is the weapon where there is one: an RPG-7 said it did 60.
		return value * math.max(pellets, 1) + (tonumber(definition.blastDamage) or 0)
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
	     hardest-hitting gun on the shelf drew two thirds of DAMAGE. ]]
	for _, entry in EconomyConfig.stock() do
		local definition = if entry.soon then nil else WeaponConfig.get(entry.id)
		--[[ Neither family. A weapon that sets a range nothing else can approach
		     is a weapon that has redefined the scale for everybody else. ]]
		if definition and not isLauncher(definition) and isMelee(definition) == wantMelee then
			for _, stat in stats do
				--[[ A multi-pellet gun's damage is a per-trigger total, and
				     letting it set the DAMAGE scale emptied every rifle's row.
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

local gunExtremes = extremesOf(GUN_STATS, false)
local MELEE_EXTREMES = extremesOf(MELEE_STATS, true)
-- (A gun that needs its file can come after this one has loaded: see Util/NewGuns.)
NewGuns.changed:connect(function()
	gunExtremes = extremesOf(GUN_STATS, false)
end)

--[[ Where a weapon sits between its own family's worst and best for one stat,
     0-1. Inverted stats are flipped so a full row always means "good". ]]
local function statFraction(definition: any, stat: any): number
	local value = statValue(definition, stat.key)
	local range = (if isMelee(definition) then MELEE_EXTREMES else gunExtremes)[stat.key]
	if typeof(value) ~= "number" or not range or range.max <= range.min then
		return 0
	end
	--[[ Clamped, because a weapon can now sit OUTSIDE the range it is drawn
	     against — see isLauncher. Without this an inverted stat past the maximum
	     produces a negative fraction. ]]
	local alpha
	if stat.ratio and range.min > 0 then
		alpha = math.log(math.max(value, range.min) / range.min) / math.log(range.max / range.min)
	else
		alpha = (value - range.min) / (range.max - range.min)
	end
	alpha = math.clamp(alpha, 0, 1)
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

-- The passes there are to look at: not one that is off sale, unless it is theirs.
local function offeredPasses(): { any }
	local store, out = passes(), {}
	for _, pass in PassConfig.all() do
		if not store or store:isOffered(pass.id) then
			table.insert(out, pass)
		end
	end
	return out
end

-- The tabs that have something in them.
local function categories(): { string }
	local out = table.clone(EconomyConfig.Categories)
	local at = table.find(out, PASS_CATEGORY)
	if at and #offeredPasses() == 0 then
		table.remove(out, at)
	end
	return out
end

--[[ The PassConfig entry `state.selected` names, or nil for a weapon. One
     lookup, so nothing else in the file has to know that the two catalogues
     share an id space by not overlapping. ]]
local function selectedPass(): any
	return PassConfig.get(state.selected)
end

-- The gun a row stands for: itself, or the one its pass is for. A pass for several stands for none.
local function gunOf(itemId: string): string
	local pass = PassConfig.get(itemId)
	return if pass and pass.weapon then pass.weapon else itemId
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
	return store:priceText(pass.id), COLOR.Accent, true
end

--[[ The name to print for a catalogue entry: the weapon's own if it is real,
     the placeholder's if it is not. Two copies of a weapon's name is one copy
     too many, so a real entry never carries one. The rule itself lives in
     GoalBook.nameOf, so the menu's wallet line and the debrief name a gun
     exactly as its row here does. ]]
local function displayNameOf(entry: any): string
	return GoalBook.nameOf(entry)
end

--[[ The gun in `slot` of the loadout this player spawns with, or nil before the
     profile has arrived. ]]
local function carriedIn(slot: string): string?
	local store = profile()
	if not store or not store:isReady() then
		return nil
	end
	return store:getLoadout(store:getActiveIndex())[slot]
end

local function isCarried(itemId: string): boolean
	local definition = WeaponConfig.get(itemId)
	if not definition then
		return false
	end
	if state.carrying ~= "" and WeaponConfig.get(state.carrying).slot == definition.slot then
		return state.carrying == itemId
	end
	return carriedIn(definition.slot) == itemId
end

--[[ Whether something is already this player's: a weapon in the profile, or a
     pass Roblox says they hold.

     A weapon whose purchase is still in flight answers no, even once the
     server's sync has listed it. The answer that follows is what tears the tag
     and STAMPS it, and a stamp that appeared quietly a frame early would then
     visibly jump back up to twice its size to be stamped. ]]
local function isYours(itemId: string): boolean
	if PassConfig.get(itemId) then
		local passStore = passes()
		return passStore ~= nil and passStore:owns(itemId) == true
	end
	local entry = EconomyConfig.get(itemId)
	local store = profile()
	if not entry or entry.soon or not store then
		return false
	end
	return store:owns(itemId) and not store:isPending(itemId)
end

-- ── the wall of guns ────────────────────────────────────────────────────────

--[[ What hangs under a gun: a stamp when it is yours, and else its paper. This is
     the only thing on the rack that changes after it is hung. ]]
local function statusOf(entry: any): ShopRack.Status
	if isYours(entry.id) then
		local carried = isCarried(gunOf(entry.id))
		return { text = if carried then "CARRIED" else "YOURS", stamp = true, bright = carried }
	end
	--[[ A pass asks a different question of a different currency, and its
	     answer has a third state the Dollars prices do not. ]]
	local pass = PassConfig.get(entry.id)
	if pass then
		local text = passStatus(pass)
		return { text = text, stamp = false }
	end
	if entry.soon then
		return { text = "SOON", stamp = false, look = "far" }
	end
	if entry.price <= 0 then
		return { text = "FREE", stamp = false }
	end
	local store = profile()
	local look: ShopTag.Look = "far"
	if store and (store:canAfford(entry.id) or store:isPending(entry.id)) then
		look = "plain"
	elseif store and store:getGoal() == entry.id then
		--[[ The one being saved for says so from the wall, in the color of a
		     thing you can have: it is the one the player chose to come back to. ]]
		look = "want"
	end
	return { text = EconomyConfig.format(entry.price), stamp = false, look = look }
end

-- ── the numbers ─────────────────────────────────────────────────────────────

--[[ A number as it is written. Accuracy and control have no unit anybody knows,
     so they are written out of a hundred, from the same place their shells are. ]]
local function written(definition: any, stat: any, share: number): string
	if stat.key == "spreadHip" or stat.key == "recoilVertical" then
		return tostring(math.floor(10 + 90 * share + 0.5))
	end
	local value = statValue(definition, stat.key) or 0
	if stat.key == "reloadTime" then
		return string.format("%.1fs", value)
	end
	return tostring(math.floor(value + 0.5))
end

-- One to ten: see WHERE TEN SHELLS IS in the header.
local function shellsFor(share: number): number
	return math.clamp(math.floor(1 + 9 * share + 0.5), 1, 10)
end

local function lineFor(definition: any, mine: any, stat: any): ShopShells.Line
	local share = statFraction(definition, stat)
	local line: ShopShells.Line = {
		word = stat.label,
		value = written(definition, stat, share),
		shells = shellsFor(share),
	}
	if mine then
		local other = statFraction(mine, stat)
		line.yours = written(mine, stat, other)
		line.yoursShells = shellsFor(other)
		--[[ By the numbers themselves and not by the shells: past the end of the scale two
		     shotguns were the same, and one of them does half as much again. And never two that
		     are written alike. ]]
		local a, b = statValue(definition, stat.key) or 0, statValue(mine, stat.key) or 0
		line.better = line.value ~= line.yours and (if stat.invert then a < b else a > b)
	end
	return line
end

--[[ The numbers of what lies under the lamp, against the gun carried in the same
     slot. Nothing for a pass, which has none, and nothing to hold it against for
     the gun that IS the one carried. ]]
local function refreshShells()
	local definition = WeaponConfig.get(state.selected)
	local wait = if state.opening then UiMotion.strikeLength(SHOP.Strike) else 0
	if not definition then
		shells:draw({}, "", 0)
		return
	end
	local carried = carriedIn(definition.slot)
	local mine = if carried and not isCarried(state.selected) then WeaponConfig.get(carried) else nil
	-- A gun against a gun and a melee against a melee: a slot only ever holds one family.
	if mine and isMelee(mine) ~= isMelee(definition) then
		mine = nil
	end
	local lines = {}
	for _, stat in statsFor(definition) do
		if typeof(definition[stat.key]) == "number" then
			table.insert(lines, lineFor(definition, mine, stat))
		end
	end
	shells:draw(lines, if mine then "YOUR " .. GoalBook.nameOf(carried) else "", wait)
end

-- ── the money ───────────────────────────────────────────────────────────────

local function dollarsNow(): number
	local store = profile()
	return if store then store:getDollars() else 0
end

--[[ How much of the wall is this player's. GoalBook counts it, and what it counts
     is what is stamped here. ]]
local function countText(): string
	local store = profile()
	if not store or not store:isReady() then
		return ""
	end
	local owned, total = GoalBook.ownedCount()
	if owned >= total then
		return "ROSTER COMPLETE"
	end
	return string.format("%d OF %d YOURS", owned, total)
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
	local degraded = store ~= nil and store:isDegraded() == true
	ui.count.Text = if not degraded
		then countText()
		elseif ui.tightTop then "OFFLINE · NOT SAVED"
		else "OFFLINE — NOTHING BOUGHT NOW WILL BE SAVED"
	ui.count.TextColor3 = if degraded then COLOR.Danger else COLOR.TextSecondary
	-- Red on a lamplit wall cannot be read, so the warning brings its own dark.
	ui.count.BackgroundTransparency = if degraded then 0.12 else 1
	ui.count.Size = UDim2.fromOffset(
		ShopTag.width(ui.count.Text, TEXT.Tiny, FONT.Body) + (if degraded then 8 else 0),
		TEXT.Tiny + 4
	)
end

--[[
	About how many rounds a sum is, as " · ABOUT 3 ROUNDS".

	GoalBook knows what this player's rounds have paid since they joined, and says
	nothing until they have finished one. Somebody at the counter before their first
	round is the one who most wants to know, so then it is reckoned from what a
	round that is WON pays: the bonus for winning and for every wave, and the kills
	beside it, which scripts/economy.py finds to be two fifths of the whole.
]]
local KILLS_SHARE = 0.41
local WON_ROUND = (EconomyConfig.VictoryBonus + EconomyConfig.WaveBonus * GameModeConfig.getWaveCount())
	/ (1 - KILLS_SHARE)

local function roundsText(short: number): string
	local count = GoalBook.rounds("dollars", short)
	if count then
		return string.format("ABOUT %d ROUND%s", count, if count == 1 then "" else "S")
	end
	count = math.max(math.ceil(short / WON_ROUND), 1)
	return string.format("ABOUT %d WIN%s", count, if count == 1 then "" else "S")
end

-- ── the counter ─────────────────────────────────────────────────────────────

--[[ To the workbench with the gun that lies here, for one that is this player's. It stands where the line
     over the button is, which has nothing to say about a gun one owns but what has just happened: for as
     long as it says that, the line has the place. Only from the menu, and not while a vote waits behind
     this: the bench opens nowhere else (UI/GunsmithController). ]]
local function refreshSmith()
	local menu = Registry.find("MainMenuController")
	ui.smith.Visible = menu ~= nil
		and menu:isOpen() == true
		and not Covering.voteUp()
		and os.clock() >= state.messageUntil
		and GunsmithConfig.takes(state.selected)
		and isYours(state.selected)
end

--[[ The line over the button: what the price means to this player. Whatever just
     happened has it first (showMessage). ]]
local function refreshNote()
	refreshSmith()
	if os.clock() < state.messageUntil then
		return
	end
	local text, color = "", COLOR.TextSecondary
	local entry = EconomyConfig.get(state.selected)
	local store = profile()
	if selectedPass() then
		text = if isYours(state.selected) then "" else "PAID IN ROBUX · YOURS FOR GOOD"
	elseif entry and entry.soon then
		text = "NOT FOR SALE YET"
	elseif entry and store and store:isReady() and not store:owns(entry.id) and entry.price > 0 then
		local left = store:getDollars() - entry.price
		if left >= 0 then
			text = "LEAVES YOU " .. EconomyConfig.format(left)
		else
			text = EconomyConfig.format(-left) .. " SHORT\n" .. roundsText(-left)
			color = COLOR.TextPrimary
		end
	end
	ui.note.Text = text
	ui.note.TextColor3 = color
end

local function showMessage(text: string, color: Color3)
	ui.note.Text = text
	ui.note.TextColor3 = color
	state.messageUntil = os.clock() + MESSAGE_SECONDS
	refreshSmith()
	task.delay(MESSAGE_SECONDS, function()
		if os.clock() >= state.messageUntil then
			refreshNote()
		end
	end)
end

--[[ The tag that hangs from the counter, or the stamp where it hung. Both keep
     out of it while a sale is still falling: celebrate puts them right. ]]
local function refreshPrice()
	if state.tearing then
		return
	end
	local yours = isYours(state.selected)
	local pass = selectedPass()
	local price = EconomyConfig.priceOf(state.selected)
	local passStore = passes()
	local text = if pass
		then (if passStore then passStore:priceText(pass.id) else "ROBUX")
		elseif price == nil then "SOON"
		elseif price <= 0 then "FREE"
		else EconomyConfig.format(price)
	local store = profile()
	-- Paid for and not answered yet, the money is gone and the price is not out of reach.
	local far = pass == nil
		and store ~= nil
		and not store:canAfford(state.selected)
		and not store:isPending(state.selected)
	tag:set(text, if far then "far" else "plain")
	tag:show(not yours)
	local carried = isCarried(gunOf(state.selected))
	stamp:set(if carried then "CARRIED" else "YOURS", true)
	stamp:show(yours)
end

--[[ The button's three looks. "go" is the one thing in the room that is as bright
     as the lamp: it spends, or it puts the gun in your hands. "offer" is a choice
     worth less than that, and "quiet" cannot be pressed. ]]
local BUTTONS = table.freeze({
	go = { fill = COLOR.Accent, clear = 0, text = COLOR.Background, edge = COLOR.AccentBright },
	offer = { fill = COLOR.PanelRaised, clear = 0.1, text = COLOR.AccentBright, edge = COLOR.BorderBright },
	quiet = { fill = COLOR.Panel, clear = 0.4, text = COLOR.TextSecondary, edge = COLOR.Border },
})

local function drawButton(text: string, look: string)
	local paint = (BUTTONS :: any)[look]
	local pressable = look ~= "quiet"
	ui.buy.Visible = text ~= ""
	ui.buyLabel.Text = text
	if ui.column then
		ShopTag.fit(ui.buyLabel, ui.column - LAYOUT.PanelPadding * 2, 26, TEXT.Small)
	end
	ui.buyLabel.TextColor3 = paint.text
	ui.buy.BackgroundColor3 = paint.fill
	ui.buy.BackgroundTransparency = paint.clear
	ui.buyEdge.Color = paint.edge
	ui.buy.Selectable = pressable
	ui.buy.Active = pressable
end

--[[ The button, which is a different one for everything that can lie under the
     lamp. Kept in one function so they cannot drift: every path says both what it
     reads and whether it can be pressed. ]]
local function refreshBuy()
	local pass = selectedPass()
	if pass then
		--[[ Robux, so nothing here consults the Dollars balance: Roblox decides
		     whether they can afford it, on its own prompt, with its own money. ]]
		local text, _, pressable = passStatus(pass)
		local owned = profile()
		if pass.weapon and isYours(pass.id) and owned and owned:isReady() and owned:owns(pass.weapon) then
			-- One weapon, and theirs: it is taken from here like any other.
			if isCarried(pass.weapon) then
				drawButton("YOU CARRY THIS", "quiet")
			else
				drawButton("CARRY THIS", "go")
			end
			return
		end
		drawButton(if pressable then "BUY" else text, if pressable then "go" else "quiet")
		return
	end

	local entry = EconomyConfig.get(state.selected)
	local store = profile()
	if not entry or not store then
		drawButton("", "quiet")
	elseif entry.soon then
		drawButton("COMING SOON", "quiet")
	elseif store:isPending(entry.id) then
		drawButton("BUYING…", "quiet")
	elseif not store:isReady() then
		drawButton("LOADING…", "quiet")
	elseif store:owns(entry.id) then
		if isCarried(entry.id) then
			drawButton("YOU CARRY THIS", "quiet")
		else
			drawButton("CARRY THIS", "go")
		end
	elseif store:canAfford(entry.id) then
		-- One purchase at a time: while another is on its way this one would do nothing.
		drawButton("BUY", if store:isPending() then "quiet" else "go")
	elseif store:getGoal() == entry.id then
		--[[ Short of it: the button offers to SAVE for it rather than sitting
		     dead, and the line above it names the gap. Pressing it pins the item
		     (ProfileController:setGoal) and the menu follows it from then on;
		     pressing SAVING takes the pin off. canPin is the server's rule, so
		     anything the server would refuse is never offered the button. ]]
		drawButton("SAVING FOR IT", "offer")
	elseif store:canPin(entry.id) then
		drawButton("SAVE FOR IT", "offer")
	else
		drawButton("NOT YET", "quiet")
	end
end

--[[ The painted shape, and the word that says why there is no gun. As big as the
     gun would have been, so made again when the room changes size. ]]
local function refreshOutline(shown: boolean)
	if ui.outline then
		ui.outline:Destroy()
		ui.outline = nil
	end
	local entry = EconomyConfig.get(state.selected)
	local missing = entry ~= nil and not shown
	ui.missing.Visible = missing
	if not missing or not ui.gunWidth then
		return
	end
	local definition = WeaponConfig.get(state.selected)
	local width, height = ui.gunWidth * 0.8, ui.gunHeight * 0.68
	local outline = GunOutline.build(
		ui.stage,
		state.selected,
		if definition then definition.class else nil,
		width,
		height
	)
	outline.AnchorPoint = Vector2.new(0.5, 0.5)
	outline.Position = preview.frame.Position + UDim2.fromOffset(ui.gunWidth * 0.5, ui.gunHeight * 0.45)
	ui.outline = outline
	ui.missing.Text = if entry and entry.soon then "COMING SOON" else "NO PICTURE OF THIS ONE YET"
end

--[[ Everything that depends on money, ownership and the loadout, and nothing that
     does not: safe to call on any change, and leaves the gun turning. ]]
local function refresh()
	refreshBalance()
	if ui.nameWidth then
		local ink = ShopTag.fit(ui.name, ui.nameWidth, if ui.compact then 30 else 54, TEXT.Body)
		if ui.compact then
			-- A phone's name and its class share a line: the one starts where the other ends.
			ui.class.Position =
				UDim2.fromOffset(ui.name.Position.X.Offset + ink + 10, ui.class.Position.Y.Offset)
			ui.class.Size = UDim2.fromOffset(ui.nameWidth + 78 - ink - 10, ui.class.Size.Y.Offset)
		end
	end
	rack:refresh(state.selected)
	refreshPrice()
	refreshBuy()
	refreshNote()
	refreshShells()
end

--[[ Lays `itemId` under the lamp. A pass for several weapons has no gun: its picture lies there
     instead. One for a single weapon is that weapon, turning like any other. What it gives you
     stands where the numbers would. ]]
local function select(itemId: string)
	local pass = PassConfig.get(itemId)
	local entry = EconomyConfig.get(itemId)
	if not pass and not entry then
		return
	end
	if state.selected ~= itemId then
		state.turn += 1
		state.tearing = false
		state.messageUntil = 0
		tag:mend()
	end
	state.selected = itemId

	ui.pass.Visible = pass ~= nil and pass.weapon == nil
	ui.grants.Visible = pass ~= nil
	preview.frame.Visible = pass == nil or pass.weapon ~= nil
	local definition = WeaponConfig.get(itemId)
	if pass then
		preview:setWeapon(pass.weapon)
		--[[ A pass whose art does not load is a blank square over a real name, a
		     real price and a working button — which looks deliberate enough that
		     nobody would ever report it, on the one screen in the game that asks
		     for money. ImageCheck says so in the output once per id. ]]
		if pass.weapon then
			-- What it does, in sentences, which the list's one line each has no room for.
			ui.grants.Text = table.concat(pass.grants, "\n")
		else
			ui.pass.Image = pass.image
			ImageCheck.verify(pass.image, string.format("the %s pass image", pass.displayName))
			ui.grants.Text = "• " .. table.concat(pass.grants, "\n• ")
		end
		ui.grants.TextWrapped = pass.weapon ~= nil
		ui.grants.TextSize = if pass.weapon and ui.compact then TEXT.Small else TEXT.Body
		ui.name.Text = pass.displayName
		ui.class.Text = if ui.compact then "GAME PASS" else pass.blurb
		refreshOutline(true)
	else
		ui.name.Text = displayNameOf(entry)
		local class = if definition then string.upper(definition.class) else "NOT HERE YET"
		local blurb = entry.blurb
		-- What needs a sentence has it on a phone as well, where there is room for one of the two.
		ui.class.Text = if not blurb then class elseif ui.compact then blurb else class .. " · " .. blurb
		refreshOutline(preview:setWeapon(if entry.soon then nil else itemId))
	end
	refresh()
end

-- ── the tabs ────────────────────────────────────────────────────────────────

--[[ Which gun is under the lamp when a tab opens: the one being saved for, if it
     hangs here, and else the first on the wall. ]]
local function firstPick(entries: { any }): string?
	local store = profile()
	local goal = if store then store:getGoal() else ""
	for _, entry in entries do
		if entry.id == goal then
			return goal
		end
	end
	return rack:first()
end

-- The tabs that have something in them, side by side, and the list of them.
local function placeTabs(): { string }
	local shown = categories()
	for _, tab in tabs do
		local index = table.find(shown, tab.category)
		tab.button.Visible = index ~= nil
		if index then
			-- Only the share of the row: the rest of both is what a thumb was given on top (Widgets.reach).
			local size, at = tab.button.Size, tab.button.Position
			tab.button.Size = UDim2.new(1 / #shown, size.X.Offset, size.Y.Scale, size.Y.Offset)
			tab.button.Position = UDim2.new((index - 1) / #shown, at.X.Offset, at.Y.Scale, at.Y.Offset)
		end
	end
	return shown
end

local function renderCategory(category: string)
	local shown = placeTabs()
	category = if table.find(shown, category) then category else shown[1]
	state.category = category
	--[[ The one place the two catalogues meet. The rack needs an `id` and a name
	     and a PassConfig entry has both, so a pass hangs on the same kind of hook
	     as a rifle — only where the list comes from differs, and statusOf already
	     knows how to price each. ]]
	local entries = if category == PASS_CATEGORY then offeredPasses() else EconomyConfig.inCategory(category)
	rack:fill(entries)
	for _, tab in tabs do
		tab.choose(tab.category == category)
	end
	--[[ What lies on the counter follows the tab rather than staying across it: a
	     rifle under the lamp while MELEE hangs beside it is something nobody can
	     explain. ]]
	local pick = firstPick(entries)
	if pick then
		select(pick)
		rack:reveal(pick)
	end
end

-- ── buying ──────────────────────────────────────────────────────────────────

--[[
	The sale, on whatever is under the lamp: the tag is torn off, and a breath
	later the stamp lands, the light jumps and the gun is thrown round.

	The stamp waits for the tag to be out of its way, and a player may have picked
	something else in that breath. `turn` tells: then nothing lands, and the rack
	and the button have said it already.
]]
local function celebrate()
	state.turn += 1
	local mine = state.turn
	stamp:show(false)
	tag:tear(ui.fall or 300)
	state.tearing = true
	task.delay(if UiMotion.isReduced() then 0 else SHOP.StampAt, function()
		if state.turn ~= mine then
			return
		end
		state.tearing = false
		if not state.open then
			return
		end
		stamp:set("YOURS", true)
		stamp:land()
		room:flare()
		preview:spin(SHOP_FX.SpinTurns)
	end)
end

--[[
	What a purchase that went through says, and how it sounds.

	PURCHASED on the WaveCleared sting, as it always was, except for two
	purchases that are bigger than that and say so instead:
	  * the one that completes the roster — ROSTER COMPLETE · 35 OF 35, in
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
	     answer, it is counted here, so the last gun is never mistaken for the
	     last but one. ]]
	if roster and store and not store:owns(itemId) then
		owned += 1
	end
	UiSound.play(AudioConfig.UI.Purchase)
	if roster and owned >= total then
		UiSound.play(AudioConfig.UI.LevelUp)
		showMessage(string.format("ROSTER COMPLETE · %d OF %d", total, total), COLOR.AccentBright)
	elseif wasPinned then
		UiSound.play(AudioConfig.UI.WaveCleared)
		showMessage("SAVED FOR IT · THE " .. GoalBook.nameOf(itemId) .. " IS YOURS", COLOR.Accent)
	else
		-- By its name when the player has gone on to look at another one meanwhile.
		showMessage(
			if itemId == state.selected then "PURCHASED" else "THE " .. GoalBook.nameOf(itemId) .. " IS YOURS",
			COLOR.Accent
		)
	end
end

--[[ The gun just bought, or any other that is yours, into the loadout you spawn
     with. Every key is copied and not only the guns: the two abilities live in
     the same table, and one sent without them would take them off
     (LoadoutController.chooseWeapon says how that was found). ]]
local function carry(itemId: string)
	local store = profile()
	local definition = WeaponConfig.get(itemId)
	if not store or not definition or isCarried(itemId) then
		return
	end
	local index = store:getActiveIndex()
	local kit = table.clone(store:getLoadout(index))
	kit[definition.slot] = itemId
	state.carrying = itemId
	store:setLoadout(index, kit)
	--[[ The server says nothing to an edit it drops, and it drops one that comes
	     within a quarter of a second of the last (LoadoutService). Then this is
	     not carried, and must not go on saying so. ]]
	task.delay(CARRY_ANSWER, function()
		if state.carrying == itemId then
			state.carrying = ""
			if state.open then
				refresh()
			end
		end
	end)
	UiSound.play(AudioConfig.UI.MeleeDraw)
	showMessage("IN YOUR LOADOUT", COLOR.Accent)
	refresh()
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
		if passStore and not passStore:owns(pass.id) and passStore:promptPurchase(pass.id) then
			UiSound.play(AudioConfig.UI.MenuConfirm)
		elseif pass.weapon and isYours(pass.id) then
			local owned = profile()
			if owned and owned:isReady() and owned:owns(pass.weapon) then
				carry(pass.weapon)
			end
		end
		return
	end

	local store = profile()
	local entry = EconomyConfig.get(state.selected)
	if not store or not entry or entry.soon then
		return
	end
	if store:owns(entry.id) then
		if store:isReady() and not store:isPending(entry.id) then
			carry(entry.id)
		end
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

-- ── a hand on the gun ───────────────────────────────────────────────────────

--[[ Dragging the gun turns it, with a mouse, a finger, and nothing else: a pad has
     both hands full. The press starts on the picture and is followed wherever it
     goes, so a thumb that slides off the gun keeps hold of it. ]]
local TURN_PER_PIXEL = 0.012
local function takeInHand(surface: GuiObject)
	local grip: InputObject? = nil
	local last = 0
	trove:connect(surface.InputBegan, function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			grip, last = input, input.Position.X
			preview:turnBy(0, true)
		end
	end)
	trove:connect(UserInputService.InputChanged, function(input: InputObject)
		if not grip or not state.open then
			return
		end
		-- A finger is the same object all the way; a mouse that moves is another one.
		if input == grip or input.UserInputType == Enum.UserInputType.MouseMovement then
			local x = input.Position.X
			preview:turnBy((x - last) * -TURN_PER_PIXEL, true)
			last = x
		end
	end)
	trove:connect(UserInputService.InputEnded, function(input: InputObject)
		if grip and (input == grip or input.UserInputType == Enum.UserInputType.MouseButton1) then
			grip = nil
			preview:turnBy(0, false)
		end
	end)
end

-- ── build ───────────────────────────────────────────────────────────────────

local function buildTab(category: string, index: number, total: number)
	local tab: any = Widgets.tab(ui.tabs, category, category, index, total)
	tab.category = category
	trove:connect(tab.button.Activated, function()
		if state.category ~= category then
			UiSound.play(AudioConfig.UI.MenuHover)
			renderCategory(category)
		end
	end)
	-- As far up as down: to the first shelf, and to the foot of the line with the title.
	local reach = math.max(PANEL.Thumb - TAB_HEIGHT, 0) / 2
	Widgets.reach(tab.button, reach, reach)
	table.insert(tabs, tab)
end

local function buildCounter(parent: Frame)
	ui.stage = parent
	preview = WeaponPreview.new(parent, "Preview", true)

	--[[ 512x512 art, fitted rather than stretched, and pinned up as the map vote's
	     photographs are: a line round it and tape at the top. ]]
	local pass = Instance.new("ImageLabel")
	pass.Name = "PassImage"
	pass.BackgroundColor3 = COLOR.Background
	pass.BackgroundTransparency = 0
	pass.BorderSizePixel = 0
	pass.ScaleType = Enum.ScaleType.Fit
	pass.Visible = false
	pass.Parent = parent
	Widgets.stroke(pass, COLOR.Border, LAYOUT.BorderThickness)
	local tape = Widgets.frame(pass, "Tape", SHOP.Paper, 0.55)
	tape.AnchorPoint = Vector2.new(0.5, 0.5)
	tape.Position = UDim2.fromScale(0.5, 0)
	tape.Size = UDim2.fromOffset(64, 16)
	tape.Rotation = -3
	ui.pass = pass

	ui.missing = Widgets.label(parent, "NoModel", FONT.Stencil, TEXT.Small, COLOR.TextSecondary)
	ui.missing.TextXAlignment = Enum.TextXAlignment.Center
	ui.missing.Visible = false

	-- What a hand can take hold of: the picture, and nothing under the counter.
	ui.grip = Widgets.frame(parent, "Grip", COLOR.Background, 1)
	ui.grip.Active = true
	takeInHand(ui.grip)

	ui.name = Widgets.label(parent, "Name", FONT.Display, TEXT.Display, COLOR.TextPrimary)
	ui.name.FontFace = FACE.Headline
	ui.name.TextYAlignment = Enum.TextYAlignment.Bottom
	ui.class = Widgets.label(parent, "Class", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	ui.class.TextTruncate = Enum.TextTruncate.AtEnd

	shells = ShopShells.new(parent, STAT_ROWS)

	ui.grants = Widgets.label(parent, "Grants", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	ui.grants.TextYAlignment = Enum.TextYAlignment.Top
	ui.grants.LineHeight = 1.25
	ui.grants.Visible = false

	ui.note = Widgets.label(parent, "Note", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	ui.note.TextXAlignment = Enum.TextXAlignment.Center
	ui.note.TextYAlignment = Enum.TextYAlignment.Bottom
	ui.note.TextWrapped = true

	ui.smith = Widgets.button(parent, "Gunsmith")
	ui.smith.BackgroundColor3 = COLOR.PanelRaised
	ui.smith.BackgroundTransparency = 0.1
	ui.smith.Visible = false
	Widgets.outlineHover(trove, ui.smith, Widgets.edge(ui.smith, SHAPE.Row, COLOR.BorderBright))
	local smithLabel = Widgets.label(ui.smith, "Label", FONT.Heading, TEXT.Body, COLOR.AccentBright)
	smithLabel.Size = UDim2.fromScale(1, 1)
	smithLabel.TextXAlignment = Enum.TextXAlignment.Center
	smithLabel.Text = "GUNSMITH"
	trove:connect(ui.smith.Activated, function()
		local weaponId = state.selected
		UiSound.play(AudioConfig.UI.MenuConfirm)
		ShopController:close()
		callController("GunsmithController", "open", weaponId, "shop")
	end)

	ui.buy = Widgets.button(parent, "Buy")
	ui.buyEdge = Widgets.edge(ui.buy, SHAPE.Row, COLOR.Border)
	ui.buyEdge.Transparency = 0
	ui.buyLabel = Widgets.label(ui.buy, "Label", FONT.Heading, TEXT.Large, COLOR.Background)
	ui.buyLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.buyLabel.Position = UDim2.fromScale(0.5, 0.5)
	ui.buyLabel.Size = UDim2.fromScale(1, 1)
	ui.buyLabel.TextXAlignment = Enum.TextXAlignment.Center
	trove:connect(ui.buy.Activated, attemptBuy)
	trove:connect(ui.buy.MouseEnter, function()
		if ui.buy.Active then
			ui.buyEdge.Color = COLOR.TextPrimary
		end
	end)
	trove:connect(ui.buy.MouseLeave, function()
		refreshBuy()
	end)

	-- Last, so that a tag that falls does it in front of everything.
	stamp = ShopTag.Stamp.new(parent, 36, true)
	tag = ShopTag.new(parent, 36, 22, true)
	-- A phone's is the same paper, smaller. Of the holder: a stamp has a scale of its own.
	ui.tagScale = Instance.new("UIScale")
	ui.tagScale.Parent = tag.holder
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

	--[[ The wall stands on a scrim, which eats a stray click and reaches past the
	     safe area to the glass. Nothing listens to it: a room has no outside. ]]
	local scrim = Widgets.scrim(layer, 0)
	local front = Widgets.frame(layer, "Front", COLOR.Background, 1)
	front.Size = UDim2.fromScale(1, 1)
	-- It lies over the scrim, so on a touch screen it keeps a stray finger off the menu behind.
	front.Active = true
	-- The dark the shop opens in, over everything in it, until the lamp has caught.
	local veil = Widgets.frame(layer, "Veil", COLOR.Background, 1)
	veil.Size = UDim2.fromScale(1, 1)
	veil.ZIndex = 5
	SafeArea.cover(veil)
	room = ShopRoom.new(scrim, veil, function(level: number)
		preview:light(level)
	end)

	ui.title = Widgets.label(front, "Title", FONT.Sign, TEXT.Display, COLOR.TextPrimary)
	ui.title.Text = "SHOP"

	ui.close = Widgets.button(front, "Close")
	Widgets.round(ui.close, SHAPE.Row)
	ui.closeFace = Widgets.face(ui.close)
	ui.closeFace.BackgroundColor3 = COLOR.Background
	ui.closeFace.BackgroundTransparency = 0.35
	local closeEdge = Widgets.edge(ui.closeFace, SHAPE.Row)
	Widgets.outlineHover(trove, ui.close, closeEdge)
	ui.closeLabel = Widgets.label(ui.close, "Label", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	ui.closeLabel.Size = UDim2.fromScale(1, 1)
	ui.closeLabel.TextXAlignment = Enum.TextXAlignment.Center
	ui.closeLabel.Text = "CLOSE"
	trove:connect(ui.close.Activated, function()
		ShopController:close()
	end)

	--[[ The balance is the number a player checks before every other decision
	     here, so it stands beside the lamp in the lamp's own color. ]]
	ui.balance = Widgets.label(front, "Balance", FONT.Heading, TEXT.Display, COLOR.Accent)
	ui.balance.TextXAlignment = Enum.TextXAlignment.Right
	balance = ShopFloor.Roll.new(ui.balance, EconomyConfig.format)
	ui.count = Widgets.label(front, "Count", FONT.Body, TEXT.Tiny, COLOR.TextSecondary)
	ui.count.TextXAlignment = Enum.TextXAlignment.Center
	ui.count.BackgroundColor3 = COLOR.Background
	Widgets.round(ui.count, 3)

	--[[ In a frame of its own, because TabKeys makes room for its two signs by
	     moving the row it is given, and remembers where that was. ]]
	ui.tabRow = Widgets.frame(front, "TabRow", COLOR.Panel, 1)
	ui.tabs = Widgets.frame(ui.tabRow, "Tabs", COLOR.Panel, 1)
	ui.tabs.Size = UDim2.fromScale(1, 1)
	for index, category in EconomyConfig.Categories do
		buildTab(category, index, #EconomyConfig.Categories)
	end

	ui.rack = Widgets.frame(front, "Rack", COLOR.Panel, 1)
	rack = ShopRack.new(ui.rack, statusOf, displayNameOf, function(id: string)
		if state.selected ~= id then
			UiSound.play(AudioConfig.UI.MenuHover)
			select(id)
		end
	end)

	buildCounter(front)
end

--[[
	Puts everything in its place, for the screen there is.

	One composition at every size, because it is one room: the wall on the left,
	the lamp and the counter on the right, the gun between them. What changes is
	how much of each there is. `compact` is a phone: 520 reference pixels of height
	and a thumb, so the name shares its line, the rows are lower and the paper is
	smaller, and the parts a thumb presses are not.

	Reference pixels in the safe area, like every layout here. The counter is
	measured from the foot of the screen up, because what stands on its front has a
	height of its own, and the gun gets whatever is left over it.
]]
local function layout()
	if not ui.stage then
		return
	end
	local wide, tall = SafeArea.usable(gui)
	if wide <= 0 or tall <= 0 then
		return
	end
	local insets = SafeArea.read()
	local compact = tall < SHOP.Compact
	ui.compact = compact
	local side = math.max(if compact then 12 else math.clamp(wide * 0.022, 20, 40), insets.titleSafeX)
	local foot = math.max(if compact then 10 else 24, insets.titleSafeY)
	local right = wide - side

	-- ── the top ──
	-- Clear of Roblox's own buttons.
	local bar, buttons = insets.top, insets.left
	local header = math.max(if compact then 64 else 84, bar + 4)
	local titleSize = if compact then 32 else 46
	ui.title.TextSize = titleSize
	ui.title.Position = UDim2.fromOffset(math.max(side, if bar > 0 then buttons + 16 else 0), 0)
	ui.title.Size = UDim2.fromOffset(titleSize * 4, header + titleSize * 0.2)

	local closeWide, closeTall = if compact then 88 else 108, if compact then 48 else 46
	ui.close.Position = UDim2.fromOffset(right - closeWide, (header - closeTall) * 0.5)
	ui.close.Size = UDim2.fromOffset(closeWide, closeTall)
	Widgets.reach(ui.close, math.max(PANEL.Thumb - closeTall, 0), 0)
	local moneyRight = right - closeWide - (if compact then 14 else 26)
	local money = if compact then 28 else 42
	ui.balance.TextSize = money
	ui.balance.AnchorPoint = Vector2.new(1, 0)
	ui.balance.Position = UDim2.fromOffset(moneyRight, (header - money - 16) * 0.5)
	ui.balance.Size = UDim2.fromOffset(300, money)
	ui.count.AnchorPoint = Vector2.new(1, 0)
	ui.count.Position = UDim2.fromOffset(moneyRight, (header - money - 16) * 0.5 + money + 1)

	-- ── the wall ──
	local rackWide = math.clamp(wide * SHOP.RackShare, SHOP.RackMin, SHOP.RackMax)
	ui.tabRow.Position = UDim2.fromOffset(side, header)
	ui.tabRow.Size = UDim2.fromOffset(rackWide, TAB_HEIGHT)
	local rackTop = header + TAB_HEIGHT + 6
	ui.rack.Position = UDim2.fromOffset(side, rackTop)
	ui.rack.Size = UDim2.fromOffset(rackWide, tall - rackTop)
	rack:layout(rackWide, tall - rackTop, compact)
	for _, tab in tabs do
		tab.label.TextSize = if compact then 15 else TEXT.Body
	end

	-- ── the counter ──
	local left = side + rackWide + (if compact then 16 else 34)
	local width = right - left
	local column = math.clamp(width * 0.34, if compact then 176 else 220, 330)
	local sheet = width - column - (if compact then 14 else 36)
	local row = if compact then 23 else 31
	local nameTall = if compact then 36 else 60
	local classTall = if compact then 0 else 22
	local shellsTop = tall - foot - (TEXT.Tiny + 3 + row * STAT_ROWS)
	local nameTop = shellsTop - classTall - nameTall - (if compact then 0 else 6)
	local counter = nameTop - (if compact then 12 else 18)

	ui.column = column
	ui.nameWidth = if compact then sheet - 78 else sheet
	ui.name.Position = UDim2.fromOffset(left, nameTop)
	ui.name.Size = UDim2.fromOffset(ui.nameWidth, nameTall)
	if compact then
		-- Across, it is put where the name ends (refresh).
		ui.class.Position = UDim2.fromOffset(left, nameTop + 6)
		ui.class.Size = UDim2.fromOffset(78, nameTall - 6)
	else
		ui.class.Position = UDim2.fromOffset(left, nameTop + nameTall)
		ui.class.Size = UDim2.fromOffset(sheet, classTall)
	end
	shells.holder.Position = UDim2.fromOffset(left, shellsTop)
	shells:layout(sheet, row, compact)
	ui.grants.Position = UDim2.fromOffset(left, shellsTop + 6)
	ui.grants.Size = UDim2.fromOffset(sheet, tall - foot - shellsTop - 6)

	-- ── what it costs ──
	local buyLeft = right - column
	local buyTop = tall - foot - SHOP.ButtonHeight
	ui.buy.Position = UDim2.fromOffset(buyLeft, buyTop)
	ui.buy.Size = UDim2.fromOffset(column, SHOP.ButtonHeight)
	ui.note.Position = UDim2.fromOffset(buyLeft, buyTop - 44)
	ui.note.Size = UDim2.fromOffset(column, 38)
	-- As tall as a finger wants, with the stamp over it.
	ui.smith.Position = UDim2.fromOffset(buyLeft, buyTop - 56 - (if compact then 6 else 10))
	ui.smith.Size = UDim2.fromOffset(column, 56)
	local middle = buyLeft + column * 0.5
	local scale = if compact then 0.72 else math.clamp(column / 270, 1, 1.2)
	ui.tagScale.Scale = scale
	stamp:shrink(scale)
	tag.holder.Position = UDim2.fromOffset(middle, counter + 2)
	stamp.label.Position = UDim2.fromOffset(middle, counter + (if compact then 38 else 58 * scale))
	ui.fall = (tall - counter) / scale

	-- ── the lamp, and the gun under it ──
	local bulbX = left + width * 0.5
	-- Whether the long warning under the balance would run into the lamp.
	ui.tightTop = moneyRight - bulbX < 280
	room:place({
		wide = wide,
		tall = tall,
		left = left - (if compact then 8 else 17),
		right = right,
		counter = counter,
		bulbX = bulbX,
		rack = side + rackWide,
		rackTop = header,
		compact = compact,
	})
	-- Under the top line. The bulb hangs behind the gun, and the gun is in its light.
	local gunTop = if compact then 64 else 146
	-- A tenth over the counter's edge: what is left free under a gun in its picture, so that it lies there.
	local gunTall = math.floor((counter - gunTop) * 1.1)
	ui.gunWidth, ui.gunHeight = width, gunTall
	preview.frame.Position = UDim2.fromOffset(left, gunTop)
	preview.frame.Size = UDim2.fromOffset(width, gunTall)
	ui.grip.Position = preview.frame.Position
	ui.grip.Size = preview.frame.Size
	ui.missing.Position = UDim2.fromOffset(left, counter - 26)
	ui.missing.Size = UDim2.fromOffset(width, 18)
	local pinned = gunTop + (if compact then 20 else 34)
	local square = math.min(counter - pinned - (if compact then 10 else 20), width)
	ui.pass.Position = UDim2.fromOffset(bulbX - square * 0.5, pinned)
	ui.pass.Size = UDim2.fromOffset(square, square)

	-- What is written depends on how much room there is, so it is written again.
	if state.selected ~= "" then
		select(state.selected)
	end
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

--[[ The way out, and what it leads to: the votes for the next map and for how hard it is to be
     open behind whatever is up, and a shop that fills the screen would swallow them whole. ]]
local function refreshClose()
	local waiting = Covering.voteWaiting()
	ui.closeLabel.Text = if waiting then "VOTE NOW" else "CLOSE"
	ui.closeLabel.TextColor3 = if waiting then COLOR.Background else COLOR.TextPrimary
	ui.closeFace.BackgroundColor3 = if waiting then COLOR.Accent else COLOR.Background
	ui.closeFace.BackgroundTransparency = if waiting then 0 else 0.35
end

-- ── public API ──────────────────────────────────────────────────────────────

function ShopController:isOpen(): boolean
	return state.open
end

--[[ For UI/TourController, which shows somebody new around: one of this room's things by name,
     what of it to light, and the button on it a controller goes to. ]]
function ShopController:spot(name: string): ({ GuiObject }, GuiButton?)
	if name == "Rack" then
		return { ui.rack }, rack:buttonOf(state.selected)
	elseif name == "Shells" then
		return { shells.holder }, nil
	elseif name == "Counter" then
		-- What is for sale and everything about it, down to the button.
		return { ui.grip, shells.holder, ui.buy }, ui.buy
	elseif name == "Buy" then
		return { ui.buy, ui.note }, ui.buy
	elseif name == "Close" then
		return { ui.close }, ui.close
	end
	return {}, nil
end

-- And what lies under the lamp, as far as that is about this player.
function ShopController:lying(): any
	local id = state.selected
	local store = profile()
	local definition = WeaponConfig.get(id)
	local carried = if definition then carriedIn(definition.slot) else nil
	return {
		id = id,
		pass = selectedPass() ~= nil,
		yours = isYours(id),
		carried = isCarried(gunOf(id)),
		buying = store ~= nil and store:isPending(),
		affordable = store ~= nil and EconomyConfig.get(id) ~= nil and store:canAfford(id),
		wanted = store ~= nil and store:getGoal() == id,
		-- Whether its numbers stand beside another gun's.
		against = definition ~= nil and carried ~= nil and carried ~= id,
	}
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
	-- And on the gun that was pressed, when the caller says which.
	local function focusItem()
		if typeof(itemId) == "string" and rack.byId[itemId] then
			select(itemId)
			rack:reveal(itemId)
		end
	end
	if state.open then
		--[[ Already open, and pointed at a different tab than it was: redraw it
		     there. Without this, opening the shop from a locked row while it is
		     somehow already up would silently ignore the request. ]]
		renderCategory(state.category)
		focusItem()
		-- The shelf has been built anew, and what a controller stood on went with the old one.
		GamepadFocus.capture(rack:buttonOf(state.selected))
		return
	end
	state.open = true
	gui.Enabled = true
	setSuppressed(true)
	FreeCursor.take(restore)
	-- For the rest of this call the shells wait for the lamp, whatever gets picked on the way.
	state.opening = true
	-- Nothing yet: the tab decides what lies there, and the gun of last time need not be cloned for that.
	state.selected = ""
	refreshClose()
	layout()
	renderCategory(state.category)
	focusItem()
	state.opening = false
	rack:setAwake(true)
	room:wake()
	preview:setTurning(true)
	GamepadFocus.capture(rack:buttonOf(state.selected))
	-- A hand on the lamp's chain.
	UiSound.play(AudioConfig.UI.PullChain)
end

function ShopController:close()
	if not state.open then
		return
	end
	state.open = false
	local button = rack:buttonOf(state.selected)
	gui.Enabled = false
	--[[ Anything still moving lands now, out of sight, so the next open starts
	     from what is true rather than from halfway through this one. ]]
	balance:finish()
	state.turn += 1
	state.tearing = false
	tag:mend()
	stamp:settle()
	shells:settle()
	--[[ Nothing goes on being drawn behind a shut door: the lamp's loop, the gun
	     on the counter and every picture on the wall. A ViewportFrame is a render
	     pass whether anybody is looking or not. ]]
	room:rest()
	rack:setAwake(false)
	preview:setWeapon(nil)
	GamepadFocus.release(button)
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
		for _, pass in PassConfig.all() do
			ownedBefore[pass.id] = passStore:owns(pass.id)
			knownBefore[pass.id] = isKnown(pass.id)
		end

		trove:add(passStore.changed:connect(function()
			local bought = false
			local boughtSelected = false
			for _, pass in PassConfig.all() do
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
			--[[ One that turned out to be off sale leaves the wall, and one that
			     turned out to be theirs comes back to it. The tabs with it. ]]
			local hung = 0
			for _, pass in PassConfig.all() do
				hung += if rack.byId[pass.id] then 1 else 0
			end
			if state.category == PASS_CATEGORY and hung ~= #offeredPasses() then
				renderCategory(state.category)
				GamepadFocus.capture(rack:buttonOf(state.selected))
			else
				-- Somebody at the guns keeps the one they are looking at.
				placeTabs()
			end
			refresh()
			--[[ The pass on show just became theirs: the same tag torn off and the
			     same stamp a gun gets. No roll, because Robux never touch the
			     Dollars balance. ]]
			if boughtSelected then
				celebrate()
			end
		end))
	end

	local store = profile()
	if store then
		trove:add(store.changed:connect(function()
			-- The server has spoken: the loadout is what it says it is.
			state.carrying = ""
			if not state.open then
				return
			end
			--[[ Ownership can arrive without a purchase on this screen — the
			     profile landing after the shop opened, a code redeemed — and the
			     stamps follow it with everything else. ]]
			refresh()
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
				--[[ The payoff, for the thing under the lamp only: a gun bought
				     while the player had moved on to another is not the one lying
				     there. ]]
				if state.selected == itemId then
					celebrate()
				end
				--[[ Down from the number held while the purchase was in flight
				     to the one the server now reports. See refreshBalance. ]]
				balance:roll(dollarsNow())
			else
				UiSound.play(AudioConfig.UI.MenuBack)
				showMessage(
					if itemId == state.selected then reason else GoalBook.nameOf(itemId) .. ": " .. reason,
					COLOR.Danger
				)
			end
			refresh()
		end))
	end

	--[[ Laid out again whenever the screen has another shape: a window dragged, a
	     phone turned round, and the camera replaced, which happens on death, on
	     spectate and on rejoin. SafeArea hears all of them, once each. ]]
	trove:add(SafeArea.changed:connect(function()
		if state.open then
			layout()
		end
	end))

	--[[ Deferred, so that the vote has heard of it first: refreshClose asks the vote. ]]
	for _, news in { Remotes.Event.MapVoteStarted, Remotes.Event.MapVoteResult } do
		trove:connect(news.OnClientEvent, function()
			task.defer(refreshClose)
		end)
	end
	local difficulty = Registry.find("DifficultyPage")
	if difficulty then
		trove:add(difficulty.changed:connect(refreshClose))
	end

	trove:add(WayBack.on(gui, function()
		ShopController:close()
	end))
	trove:add(TabKeys.on(gui, ui.tabs, function(step: number)
		UiSound.play(AudioConfig.UI.MenuHover)
		renderCategory(TabKeys.beside(categories(), state.category, step))
		return rack:buttonOf(state.selected)
	end))
end

function ShopController:destroy()
	if room then
		room:destroy()
		rack:destroy()
		shells:destroy()
		tag:destroy()
		stamp:destroy()
		balance:destroy()
		preview:destroy()
	end
	table.clear(tabs)
	trove:destroy()
end

Registry.register("ShopController", ShopController)

return ShopController
