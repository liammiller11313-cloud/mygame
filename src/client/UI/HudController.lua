--!nonstrict
--[[
	HudController — the whole heads-up display, and deliberately not much of it.

	Four things live on screen permanently: the survivor panels bottom-left, the
	ammo counter bottom-right, the six hotbar tiles under it (each a picture of
	what is in the slot, or of what an empty slot is for, drawn by UI/ItemIcon),
	and the objective line at the top. Everything else — the kill feed — appears
	only when it has something to say and then leaves. There is no minimap, no
	XP bar and no border art, and that absence is the design, not an omission.

	The top of the screen is shared, and TopStack is what shares it. WaveController
	owns the round clock and the wave pips; the objective line claims a slot under
	them and is told when a boss bar opens above it. See TopStack's header for why
	that is a module and not three controllers adding numbers up.

	── THE TWO-LAYER HEALTH BAR ────────────────────────────────────────────────
	The single most recognisable element of the L4D HUD. Permanent health fills
	the bar; temporary (pill / adrenaline / revive) health is a lighter segment
	stacked on top of it, so a player can see at a glance that a teammate looks
	healthy but is actually running on a buffer that is draining away. The colour
	ramp follows TOTAL health — that is what makes swallowing pills visibly pull
	somebody out of the red — while the permanent segment's LENGTH stays honest
	about what is really there.

	What a panel does when that health MOVES is BarFx's (BLEED BARS): the chunk
	a hit leaves under the fill, the border and stripe flashes, the jolt when a
	teammate goes down and UP on a revive. The panel code here keeps the truth
	in the panel and records what it meant to show — basePosition, stripeRest,
	statusText and statusColor — so that BarFx can put it back when an effect
	ends. Nothing in this file animates a panel's chrome. Which word that status
	is, and whose colours the panel is in, are TeamPanel's.

	── WHERE THE DATA COMES FROM ───────────────────────────────────────────────
	Attributes and their changed signals, with one exception. Nothing here polls
	a value (but the seconds left of a revive, which are counted here and never
	sent), and nothing here asks a service for state it could read off a
	Player. Attributes replicate on write, so a HUD driven by them costs zero
	bandwidth while nothing is happening, which during a breather and most of a
	wave is most of the time.

	The exception is the magazine of the gun actually in the player's hands.
	WeaponController predicts that count down on the frame the trigger goes and
	reconciles itself against the server afterwards; the attribute only moves
	once the server has answered. Drawing the attribute would put the one number
	that has to change at the same instant as the muzzle flash a full round trip
	behind it. So the counter and the hotbar ask WeaponController for the held
	slot and repaint on its ammoChanged, and everything else — every other slot,
	every other player, the reserve for a gun that is stowed — still comes from
	attributes. Note that this is invisible in Studio: a local server has no
	round trip, so the attribute-only version looked perfect right up until it
	shipped.

	── EVERYTHING IS DRAWN IN REFERENCE PIXELS ─────────────────────────────────
	Every offset in this file is chosen against a 900px-tall viewport and drawn
	inside a ScaleLayer, so it holds its proportions from a phone to a 4K
	display. Parent new elements to `root`, never to `gui`. TopStack talks in the
	same space, which is the only reason everything drawing at the top of the
	screen agrees about where the top of the screen ends.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	One RenderStepped connection for the entire HUD. Bars chase their targets in
	that loop rather than each spawning a Tween: during a horde, health changes
	arrive in a stream and tweens would queue up behind each other and lag the
	bar behind the truth. Nothing in the loop allocates unless a value actually
	moved.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Attributes = require(Shared.Net.Attributes)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local EnchantConfig = require(Shared.Config.EnchantConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
-- And for a weapon's own row as well: `definition` without a build is WeaponConfig's.
local GunBuild = require(Shared.Util.GunBuild)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RequisitionConfig = require(Shared.Config.RequisitionConfig)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BarFx = require(script.Parent.BarFx)
local Glyph = require(script.Parent.Glyph)
local ItemIcon = require(script.Parent.ItemIcon)
local KillRun = require(script.Parent.KillRun)
local PadGlyph = require(script.Parent.PadGlyph)
local Refusal = require(script.Parent.Refusal)
local RoundBar = require(script.Parent.RoundBar)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TeamPanel = require(script.Parent.TeamPanel)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local MOTION = UITheme.Motion
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize
local ICON = UITheme.ItemIcon

local GA = Attributes.Game
local LA = Attributes.Loadout
local PA = Attributes.Player
local SLOT = Enums.Slot
local STATE = Enums.SurvivorState

local MAX_HEALTH = GameConfig.Survivor.MaxHealth
local MAX_SURVIVORS = GameConfig.MaxSurvivors

--[[ Bars chase their target at this rate. Fast enough that a hit reads as
     instant, slow enough that the eye catches the direction it moved. ]]
local BAR_CHASE_SPEED = 16
local BAR_EPSILON = 0.0015

--[[ A magazine or a reserve below this fraction turns orange. Not a balance
     number — it is the point at which the player should be thinking about cover,
     or about where the next crate is, not about arithmetic. ]]
local LOW_AMMO_FRACTION = 0.25

--[[
	The colour of a count of rounds: `rest` while there are plenty, orange when it
	is low, red when it is gone. The ladder health already uses (UITheme.Color),
	and each step of it is darker than the last as well as redder, which is what a
	player who cannot tell orange from red has to go by.

	Low has to be less than full. The least a gun can hold and still be called low
	is one round, and one round is the whole magazine of a flare gun or a rocket
	launcher: those were in red from the moment they were loaded.
]]
local function ammoColor(count: number, full: number, rest: Color3): Color3
	if count <= 0 then
		return COLOR.Danger
	end
	if count < full and count <= math.max(full * LOW_AMMO_FRACTION, 1) then
		return COLOR.Warning
	end
	return rest
end

--[[ Room for "/ 426", the widest reserve in the roster, at TextSize.Large. The
     magazine count takes whatever is left of the panel. ]]
local RESERVE_WIDTH = 62

--[[ The swap button a touchscreen makes of the ammo panel (buildAmmo): how far
     its tab sticks out, the box its two arrows are drawn in, and how soon after
     FIRE or JUMP went down or up a finger landing on it is taken for a missed one.
     A thumb firing three times a second is off the button for a fifth of one, and
     one that means to swap takes longer than that to get here. ]]
local SWAP = table.freeze({ Tab = 24, Sign = 26, AfterFire = 0.2 })

--[[
	The feed carried survivor deaths only — a handful in a whole round. It now
	carries infected kills too, and those arrive in bursts of a dozen, so every
	number here exists to keep it bounded and readable under load:

	  MAX       lines worth reading at once. Past this the oldest is pushed into
	            its fade rather than deleted under the eye, so the list visibly
	            drains instead of flickering.
	  HARD_MAX  rows that physically exist. They are pooled and recycled, so a
	            wave of kills never means a wave of Instance.new.
]]
--[[ Fewer kill feed rows on a phone. Seven rows of churn during a horde is a
     third of a handset's height moving in the corner of your eye, and the feed
     is the least load-bearing thing on the screen. The most there may be: on a
     short screen the pad's top row reaches up to it, and TouchLayout.feedRows
     says how many are left. ]]
local TOUCH_FEED_LIMIT = 4

local KILLFEED_MAX = 5
local KILLFEED_HARD_MAX = KILLFEED_MAX + 2
local KILLFEED_LIFETIME = 5.0
local KILLFEED_FADE = 0.6
local KILLFEED_ROW_HEIGHT = 18
local KILLFEED_WIDTH = 380
--[[ The least a row can say itself in, with the gun left out, the type at its
     smallest and a long name cut short. Rows go before the feed is narrower than
     this. See layoutFeed. ]]
local KILLFEED_NARROW = 150

--[[ Kill feed victims arrive as display names, not enum keys, so this maps one
     back to the definition that can say whether the thing that just died was a
     Common or a Tank. Built once: the roster is six entries. ]]
local INFECTED_BY_NAME: { [string]: any } = {}
for _, definition in InfectedConfig.all() do
	INFECTED_BY_NAME[definition.displayName] = definition
end

--[[
	What is inside a survivor panel, for its two sizes: how far down the name's
	line starts and how tall it is, its type, the bar's height and what is left
	under it, how far the colour down its side stands off its top and its foot, and
	how tall the revive clock in the bar is.

	Full is every panel there was until phones: yours always, and everybody's on
	a screen with the room. Slim is a teammate's on a short one, 28 tall
	(UI/TouchLayout): the name at a size a phone still reads and a thinner bar,
	because four full panels and the cards above them do not fit over a
	thumbstick in 520 pixels.

	Left is where the name and the bar start on either, eight clear of the colour,
	and Right is what they and the word leave. Word is how wide the word on the right
	may be (TeamPanel), and the name gets what it leaves. Most guns' names fit in the
	96, and the ones that do not are cut.
]]
local PANEL_SHAPE = table.freeze({
	Left = SHAPE.StripeInset + SHAPE.StripeWidth + 8,
	Right = 12,
	Word = 96,
	Full = table.freeze({
		nameY = 3,
		line = 18,
		text = TEXT.Body,
		bar = LAYOUT.HealthBarHeight,
		foot = 8,
		stripe = 8,
		clock = 3,
	}),
	Slim = table.freeze({
		nameY = 2,
		line = 16,
		text = TEXT.Small,
		bar = 6,
		foot = 4,
		stripe = 6,
		clock = 2,
	}),
})

--[[
	The hotbar, in Left 4 Dead's order: what you shoot with, what you fall back
	to, and the three things that save you. Weapon slots carry their own ammo,
	because in a firefight the question is never "how much do I have" in the
	abstract — it is "can I finish this magazine or do I switch".

	Six slots. Every tile draws its OWN key glyph, so the order here is about what
	reads well — the three weapons together, then the three things that save you —
	rather than about matching the number row. Melee is deliberately third and
	deliberately not on a number: it has a key of its own (V) because it is a
	weapon you dip into and come back from, not one of the five you cycle.
]]
local HOTBAR_SLOTS = { SLOT.Primary, SLOT.Secondary, SLOT.Melee, SLOT.Throwable, SLOT.Health, SLOT.Pills }
local WEAPON_SLOTS = { [SLOT.Primary] = true, [SLOT.Secondary] = true, [SLOT.Melee] = true }

--[[ What a slot is called when it is empty, in words: the fallback only. An
     empty tile shows the slot's sign instead (ItemIcon, a picture borrowed
     from the touch pad), which is what tells a new player the slot exists at
     all now that the bar carries no words. These come back only if there is
     no sign to draw for the slot. ]]
local SLOT_TITLE = {
	[SLOT.Primary] = "PRIMARY",
	[SLOT.Secondary] = "SIDEARM",
	[SLOT.Melee] = "MELEE",
	[SLOT.Throwable] = "THROWABLE",
	[SLOT.Health] = "HEALTH",
	[SLOT.Pills] = "PILLS",
}

--[[ The two slots that print an ammo count on the line under the picture. Every
     other tile has nothing on that line but its key, so on touch, where there
     is no key, its picture takes the line as well. ]]
local COUNT_SLOTS: { [string]: boolean } = { [SLOT.Primary] = true, [SLOT.Secondary] = true }

-- Wider than they are tall: a long gun's picture (or its name) and an ammo count
-- have to fit.
-- In the theme, not here: TouchController lays the on-screen pad out above the
-- hotbar and needs the same numbers. See UITheme.Layout.
--[[ The lit line in the foot of the selected tile. Three pixels: thick enough to
     read at the edge of vision, thin enough that it is an underline rather than a
     second panel. Its ends stand Inset clear of the tile's sides, past the round
     corners, and Foot clear of its edge. Held is how much heavier the tile's own
     line is while it is the one in the player's hands. ]]
local MARKER = table.freeze({ Height = 3, Inset = 14, Foot = 3, Held = 0.75 })

--[[ A notice sits just above the middle (TouchLayout.NoticeY): high enough not to
     sit on the crosshair, low enough to be inside the cone a player is actually
     looking at.

     Not on a phone, where that is the countdown's own line and the crosshair's
     top tick is through the letters: there it takes the last place in the strip
     under the wave clock (TopStack's "Notice"), a size smaller. See placeNotice. ]]
local NOTICE_LINE = TEXT.Large + 6
local NOTICE_SECONDS = 2.2
local NOTICE_FADE = 0.5
--[[ News that comes while another line is up waits until that one has been up for Least seconds, so that both are read.
     It is dropped when it has waited for Stale seconds, or when more than Most are waiting. Most = 0: the last one
     is over the others at once, as it was. ]]
local NOTICE_WAIT = table.freeze({ Least = 1.3, Stale = 5, Most = 3 })

--[[
	"+$4", when something dies.

	BELOW the crosshair, where the notice is above it: the two are the only
	things that appear in the middle of the screen and a player being warned
	about friendly fire while collecting money should be able to read both.

	It drifts up and fades, which is the oldest trick in the genre and works for
	the reason it always has — motion in the periphery is noticed without being
	looked at, and a number that merely appeared would have to be read.

	The amount comes from the BALANCE moving rather than from any remote. Kills
	pay three hundred times a round and a remote per kill to say "+2" would be
	the noisiest thing in the game; ProfileController subtracts two attribute
	values instead. That also means this covers the round bonus, and anything
	else the server ever pays, without either of them knowing it exists.

	Not while a kill run is live. Then the run's rail beside the crosshair
	collects the money as one running total instead (KillRun.absorbEarned), and
	a popup per kill climbing out of the middle of the screen would only be the
	same number said twice. Outside a run this is exactly what it always was.

	A phone has no room under the crosshair: the prompt starts where its lower
	tick ends. So there the number climbs beside it, on the LEFT, below the line a
	dead special's name is struck out on (UI/KillConfirm) and across from the run's
	rail. See earnPosition.
]]
local EARN_Y = 0.565
local EARN_SECONDS = 1.1
local EARN_RISE = 26 -- reference pixels it travels before it is gone
-- On a phone: its right edge left of the middle, how far under the middle it starts, and its climb.
local EARN_SHORT = table.freeze({ Beside = 64, Below = 40, Climb = 14 })
--[[ Two kills a second is normal in a horde and eight is possible. A pool of
     six is enough that a burst reads as several numbers rather than one
     flickering label, and small enough to cost nothing. ]]
local EARN_POOL = 6
--[[ Payments closer together than this merge into the newest number. Four
     Commons killed by one shotgun blast is ONE event to the player, and four
     "+$2"s climbing over each other is noise where "+$8" is the same
     information read in a glance. ]]
local EARN_MERGE_WINDOW = 0.35

--[[
	The balance, in the corner, all round.

	The "+$4" above is the EVENT; this is the STATE. Both are needed and for
	different reasons: the floating number says something just happened and is
	gone in a second, and a player deciding whether to push for one more wave or
	call the round wants the total, which no amount of watching popups gives you.

	It sits above the ammo counter rather than anywhere else because that corner
	is already where this interface keeps the numbers you spend, and because it
	is the corner the eye visits between fights rather than during one. It is
	deliberately quieter than the ammo count — dimmer, smaller, no panel of its
	own — since money is never the thing that kills you.
]]
local WALLET_HEIGHT = LAYOUT.WalletHeight
--[[ How long the balance stays lit after it moves. Long enough to notice out of
     the corner of the eye, short enough that a horde does not leave it glowing
     permanently. ]]
local WALLET_FLASH = 0.8

local HOTBAR_SLOT_WIDTH = LAYOUT.HotbarSlotWidth
local HOTBAR_SLOT_HEIGHT = LAYOUT.HotbarSlotHeight

local HudController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local gui: ScreenGui
--[[ Everything the HUD draws hangs off this, not off the ScreenGui. It is the
     viewport scale layer: the whole HUD is laid out in 900px-tall reference
     pixels and the layer is what turns those into the player's actual screen.
     See Client/UI/ScaleLayer. ]]
local root: Frame
local panelHolder: Frame
local ammo: {
	panel: Frame,
	name: TextLabel,
	mag: TextLabel,
	reserve: TextLabel,
	word: TextLabel,
	reloading: TextLabel,
	reloadBar: Frame,
	reloadFill: Frame,
	-- How many times as long as it is tall the reload's line is, for RoundBar.
	reloadAspect: number,
	-- The swap button a touchscreen makes of the panel. See buildAmmo.
	tap: TextButton,
	swap: Frame,
	arrows: any,
}
--[[ Kept exhaustive on purpose. An entry that carries a field this type does
     not mention is a field refreshItems can silently read as nil, which is
     precisely how the ammo counts froze once already. ]]
local itemSlots: {
	[string]: {
		frame: Frame,
		key: TextLabel,
		label: TextLabel,
		count: TextLabel,
		marker: Frame,
		stroke: UIStroke,
		tap: TextButton,
		icon: any,
	},
} =
	{}
local objective: { frame: Frame, label: TextLabel, bar: Frame, fill: Frame }
type News = { text: string, color: Color3, since: number }
-- `shown` is how long the line that is up has been seen, `news` that line unless it is a warning, `waiting` what comes after it.
local notice: {
	label: TextLabel,
	bounds: UITextSizeConstraint,
	until_: number,
	held: boolean?,
	shown: number,
	news: News?,
	waiting: { News },
}
local earnLabels: { { label: TextLabel, until_: number, amount: number } } = {}
local earnCursor = 0
local wallet: { label: TextLabel, litUntil: number }? = nil
local hotbarHolder: Frame? = nil
-- What layoutHotbar last made each tile, so the key and picture can be fitted to it.
local hotbarTileWidth = HOTBAR_SLOT_WIDTH
local killFeedHolder: Frame

local panels: { [Player]: any } = {}

--[[
	Two different numbers, and conflating them was the bug.

	`joinSeq` is the order a player arrived, assigned once and never reused. It is
	a tiebreak, nothing more — it decides who gets a panel when there are more
	candidates than panels, and it keeps that answer stable so the stack does not
	reshuffle every time somebody's health changes.

	`rosterIndex` is which of the four bars a player IS, recomputed by relayout
	from who is actually playing. It is only the panel's place. Their COLOUR is
	neither of these: it is a number the server gives them (Attributes.Player
	.Colour), because both of these are worked out on this screen alone, and two
	screens working it out for themselves drew the same person in two colours.

	These used to be one sticky number handed out on join, which is wrong the
	moment the people in the server are not the people playing. In Versus that is
	always: eight players join, the first four take the four panels, and the
	half-time swap does not move them — so half your team is invisible on the HUD
	and half the enemy team is on it, with their health. It is wrong in Classic
	too, one leaver at a time: player 1 leaving freed slot 1, but player 5 kept
	slot 5, so four people in the server drew three bars.
]]
local joinSeq: { [Player]: number } = {}
local rosterIndex: { [Player]: number } = {}
local nextJoinSeq = 0
--[[ What a row says is kept beside it, so it can be said again in less room: the
     three colours as RichText wants them, and `mark`, the HS of a headshot. ]]
type FeedRow = {
	label: TextLabel,
	age: number,
	killer: string,
	gun: string,
	mark: string,
	victim: string,
	killerColor: string,
	markColor: string,
	victimColor: string,
}
local killFeed: { FeedRow } = {}
local killFeedPool: { TextLabel } = {}
-- UIListLayout ties on equal LayoutOrder, so entries carry a running number and
-- the newest kill is always the bottom line.
local killFeedOrder = 0

local state = {
	visible = true,
	cinematic = false,
	reloading = false,
	--[[ An empty gun is not the same message as a nearly-empty one, and at a
	     glance a red 0 and a red 3 look identical. The zero pulses; the low
	     count sits still. Set by refreshAmmo, read by the frame loop. ]]
	ammoEmpty = false,
	-- WeaponController's answer to whether to say HOLD TO RELOAD. Read each frame.
	reloadHint = false,
	-- When FIRE last went down or up, for the swap button right under it on a phone.
	firedAt = 0,
	objectiveText = "",
	--[[ Set from InputController's scheme. The HUD is the same HUD on every
	     device; this only moves things out from under the controls a touchscreen
	     adds and drops the decoration a 390px-tall screen has no room for. ]]
	touch = false,
	--[[ How tall the survivor stack is as relayout last built it, gaps and all.
	     The cards above it ask (getPanelTop). ]]
	panelRise = 0,
	-- A zombie player's glass: no tiles, no counter, no balance. See setUnarmed.
	unarmed = false,
	-- How many kill feed rows there is room for, as layoutFeed last worked it out.
	feedRows = KILLFEED_HARD_MAX,
	-- PLAYER COLORS is on COLORBLIND: UITheme's second palette, and a number before every name.
	blindColors = false,
	-- LB and RB over the gun tiles, for a controller. See buildItems and bindItemKeys.
	bumpers = nil :: { frame: Frame, before: Widgets.KeySign, after: Widgets.KeySign }?,
}

-- ── construction helpers ────────────────────────────────────────────────────

local function hex(color: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

--[[ "PainPills" -> "PAIN PILLS". Derived rather than tabulated so a new item id
     gets a readable label with no HUD change. ]]
local function itemLabel(itemId: string): string
	if itemId == "" then
		return ""
	end
	local spaced = string.gsub(itemId, "(%l)(%u)", "%1 %2")
	return string.upper(spaced)
end

-- ── survivor panels ─────────────────────────────────────────────────────────

--[[
	A survivor's colour comes from the server and is theirs for as long as they are
	here (getSurvivorColor). OutlineController, SubtitleController and the rest
	read it back out of here rather than deriving their own, because a teammate
	whose outline and HUD panel disagree about which one they are is worse than no
	colour at all.
]]
--[[ Arrival order, once, never reused. Only a tiebreak — see the note on the
     two tables above. ]]
local function assignJoinSeq(target: Player): number
	local existing = joinSeq[target]
	if existing then
		return existing
	end
	nextJoinSeq += 1
	joinSeq[target] = nextJoinSeq
	return nextJoinSeq
end

--[[ Whether this player is one of the ones actually playing right now.

     Spectating is the single test, and it covers both cases that broke the old
     roster: a fifth player waiting for a slot, and the infected half of a Versus
     match, who have no character for the same reason. Dead and Incapacitated are
     deliberately NOT excluded — a downed teammate's bar saying HELP! is the most
     important thing on this HUD. ]]
local function isPlaying(record: any): boolean
	return record.state ~= STATE.Spectating
end

local function createPanel(target: Player)
	--[[ A provisional position and colour. relayout, which runs on the next line
	     of addPlayer and on every state change after it, is what actually decides
	     both — this is only so the frame is not built with a nil colour. ]]
	local index = assignJoinSeq(target)
	local identity = HudController:getSurvivorColor(target)

	-- Its size, and the size and place of everything in it, are shapePanel's.
	local frame = Widgets.frame(panelHolder, "Survivor_" .. target.Name, COLOR.Panel, 0.12)
	frame.AnchorPoint = Vector2.new(0, 1)
	frame.Position = UDim2.fromOffset(0, 0)
	local border = Widgets.edge(frame, SHAPE.Row, target == player and COLOR.BorderBright or COLOR.Border)

	-- Whose it is: a short pill of their colour, clear of the round corners.
	local stripe = Widgets.frame(frame, "Stripe", identity)
	Widgets.round(stripe)

	-- What it says is relayout's, which knows whether their number goes in front.
	local name = Widgets.label(frame, "Name", FONT.Heading, TEXT.Body, identity)
	name.TextTruncate = Enum.TextTruncate.AtEnd

	local status = Widgets.label(frame, "Status", FONT.Body, TEXT.Tiny, COLOR.TextSecondary)
	status.AnchorPoint = Vector2.new(1, 0)
	status.TextXAlignment = Enum.TextXAlignment.Right
	-- CLASSIC ROCKET LAUNCHER in a teammate's hands is cut here; no trouble word is this long.
	status.TextTruncate = Enum.TextTruncate.AtEnd

	-- A dead player's name, struck out. As long as the name is: TeamPanel.fit.
	local strike = Widgets.frame(name, "Strike", COLOR.Danger)
	strike.AnchorPoint = Vector2.new(0, 0.5)
	strike.Visible = false
	Widgets.round(strike)

	--[[ The health, and the pills under it reaching further: the grey buffer. Both
	     start at the bar's left end (RoundBar), and BarFx says which is on top. ]]
	local barBg = Widgets.frame(frame, "Bar", COLOR.Background)
	local perm = RoundBar.fill(barBg, "Permanent", COLOR.HealthGood)
	local temp = RoundBar.fill(barBg, "Temp", COLOR.HealthTemp)

	-- The revive clock, a thin line along the foot of the bar and inside it, so it
	-- cannot be mistaken for health returning.
	local clock = Widgets.frame(barBg, "Clock", COLOR.Background, 1)
	clock.AnchorPoint = Vector2.new(0, 1)
	clock.Position = UDim2.new(0, 1, 1, -1)
	local revive = RoundBar.fill(clock, "Revive", COLOR.AccentBright)

	local record = {
		player = target,
		index = index,
		identity = identity,
		frame = frame,
		border = border,
		stripe = stripe,
		name = name,
		status = status,
		strike = strike,
		bar = barBg,
		perm = perm,
		temp = temp,
		clock = clock,
		revive = revive,
		trove = Trove.new(),

		-- What shapePanel last made it: its height, the size of the word on its right, and
		-- how many times as long as they are tall the bar and the clock in it are.
		height = 0,
		small = 0,
		aspect = 0,
		clockAspect = 0,

		permTarget = 0,
		permCurrent = 0,
		tempTarget = 0,
		tempCurrent = 0,
		reviveTarget = 0,
		reviveCurrent = 0,
		pulsing = false,
		state = STATE.Spectating,

		--[[ What relayout and refreshPanel last MEANT the panel to show, kept
		     beside each of their writes. BarFx draws on top of these and ends
		     every effect back on them: a jolt on basePosition, a stripe flash
		     on stripeRest, UP on the status refreshPanel would have written. ]]
		basePosition = frame.Position,
		stripeRest = identity,
		statusText = "",
		statusColor = COLOR.TextSecondary,
		-- The seconds a revive's countdown was last written at; TeamPanel's.
		seconds = nil :: number?,
	}
	--[[ BLEED BARS. The chunk, the shine and the panel's punch scale are built
	     here, with the panel, so that a hit never creates anything. ]]
	BarFx.attach(record)
	TeamPanel.attach(record)
	return record
end

-- What is in a panel's bar, as long as the frame loop has it now.
local function fillPanel(record: any)
	local perm, temp = record.permCurrent, record.tempCurrent
	record.perm.Size = RoundBar.size(perm, record.aspect)
	record.temp.Size = RoundBar.size(if temp > 0 then perm + temp else 0, record.aspect)
	record.revive.Size = RoundBar.size(record.reviveCurrent, record.clockAspect)
end

--[[ A panel at `height`, with everything in it fitted to that: full, or a
     teammate's slim one on a phone (PANEL_SHAPE). Written only when
     one of the two answers moves, so relayout can ask for it every time. ]]
local function shapePanel(record: any, height: number, small: number)
	if record.height == height and record.small == small then
		return
	end
	record.height = height
	record.small = small
	local shape = if height < LAYOUT.SurvivorPanelHeight then PANEL_SHAPE.Slim else PANEL_SHAPE.Full
	local width = LAYOUT.SurvivorPanelWidth - PANEL_SHAPE.Left - PANEL_SHAPE.Right

	record.frame.Size = UDim2.fromOffset(LAYOUT.SurvivorPanelWidth, height)
	record.stripe.Position = UDim2.fromOffset(SHAPE.StripeInset, shape.stripe)
	record.stripe.Size = UDim2.fromOffset(SHAPE.StripeWidth, height - shape.stripe * 2)
	record.name.TextSize = shape.text
	record.name.Position = UDim2.fromOffset(PANEL_SHAPE.Left, shape.nameY)
	record.name.Size = UDim2.fromOffset(width, shape.line)
	record.status.TextSize = small
	record.status.Position = UDim2.new(1, -PANEL_SHAPE.Right, 0, shape.nameY + (shape.line - 16) / 2)
	record.status.Size = UDim2.fromOffset(PANEL_SHAPE.Word, 16)
	record.bar.Position = UDim2.new(0, PANEL_SHAPE.Left, 1, -(shape.bar + shape.foot))
	record.bar.Size = UDim2.fromOffset(width, shape.bar)
	record.clock.Size = UDim2.new(1, -2, 0, shape.clock)
	record.aspect = width / shape.bar
	record.clockAspect = (width - 2) / shape.clock
	fillPanel(record)
end

--[[ The local player's panel sits at the bottom of the stack and every teammate
     stacks above them in slot order, so "mine is the bottom one" is true for
     the whole round and nobody has to hunt for their own health. ]]
local function relayout()
	--[[
		The roster is recomputed here rather than remembered, because who is
		playing changes and who joined first does not.

		Everybody is ranked, not filtered: players who are actually playing sort
		ahead of spectators, then by their colour's number, so every screen
		stacks the same team in the same order, and arrival order breaks what
		tie is left. Taking the first four of THAT is one rule covering every
		case — a full Versus half, a Classic server with a spectator in it, and
		the moment at a round start when nobody has spawned yet and every player
		is briefly Spectating. A filter would have blanked the whole HUD for that
		moment.
	]]
	local ranked: { any } = {}
	for _, record in panels do
		if not TeamPanel.isShown(record.player) then
			record.frame.Visible = false
			continue
		end
		-- Nobody's number sorts last: 0 is somebody watching, with every colour taken.
		local number = tonumber(record.player:GetAttribute(PA.Colour)) or 0
		record.number = if number > 0 then number else math.huge
		table.insert(ranked, record)
	end
	table.sort(ranked, function(a, b)
		if isPlaying(a) ~= isPlaying(b) then
			return isPlaying(a)
		elseif a.number ~= b.number then
			return a.number < b.number
		end
		return joinSeq[a.player] < joinSeq[b.player]
	end)
	--[[ Classic and Campaign take eight people and there are four panels. Your own
	     is always one of them, whatever your number: it is the only place that
	     says how much health you have left. Unless you are only watching, and
	     there are four people playing to show. ]]
	local mine = table.find(ranked, panels[player])
	if mine and mine > MAX_SURVIVORS and isPlaying(ranked[mine]) == isPlaying(ranked[MAX_SURVIVORS]) then
		table.insert(ranked, MAX_SURVIVORS, table.remove(ranked, mine))
	end

	local order: { any } = {}
	table.clear(rosterIndex)
	for rank, record in ranked do
		local onRoster = rank <= MAX_SURVIVORS
		record.frame.Visible = onRoster
		if onRoster then
			record.index = rank
			rosterIndex[record.player] = rank
			--[[ And who they are, asked again: the colour the server gave them, in
			     the palette this player picked. Everything else on the panel
			     and the kill feed reads it back off the record. Painted by the
			     one rule refreshPanel paints by, so a dead or black-and-white
			     player's panel does not flash back to full colour when somebody
			     else moves. ]]
			record.identity = HudController:getSurvivorColor(record.player)
			record.name.Text = HudController:getSurvivorMark(record.player)
				.. string.upper(record.player.DisplayName)
			TeamPanel.paint(record)
			table.insert(order, record)
		end
	end
	table.sort(order, function(a, b)
		if (a.player == player) ~= (b.player == player) then
			return b.player == player
		end
		return a.index < b.index
	end)

	-- Positions are anchored to the holder's BOTTOM edge, so the stack grows
	-- upward as teammates join and nothing below the local player ever moves.
	--[[ Kept as well as written. BarFx's jolt is an offset from this slot, so a
	     relayout in the middle of one moves the jolt with the slot instead of
	     leaving the panel parked beside it when the jolt ends. ]]
	local screen = TouchLayout.now()
	local small = TouchLayout.smallText(screen)
	local up = 0
	for row = #order, 1, -1 do
		local record = order[row]
		local height = TouchLayout.panelHeight(screen, record.player == player)
		shapePanel(record, height, small)
		TeamPanel.fit(record)
		record.basePosition = UDim2.new(0, 0, 1, -up)
		record.frame.Position = record.basePosition
		up += height + LAYOUT.SurvivorPanelGap
	end
	state.panelRise = math.max(up - LAYOUT.SurvivorPanelGap, 0)
end

local function refreshPanel(record)
	local target = record.player
	record.state = Attributes.get(target, PA.State, STATE.Spectating)

	local health = math.max(Attributes.get(target, PA.Health, 0), 0)
	local temp = math.max(Attributes.get(target, PA.TempHealth, 0), 0)
	local blackAndWhite = Attributes.get(target, PA.IsBlackAndWhite, false)
	local incapacitated = record.state == STATE.Incapacitated or record.state == STATE.LedgeHanging
	local dead = record.state == STATE.Dead or record.state == STATE.Spectating

	local permFraction = math.clamp(health / MAX_HEALTH, 0, 1)
	local totalFraction = math.clamp((health + temp) / MAX_HEALTH, 0, 1)

	-- On the floor the bar is not health, it is the time they have left, and it runs down.
	record.permTarget = if incapacitated
		then Attributes.get(target, PA.IncapLeft, 1)
		elseif dead then 0
		else permFraction
	record.tempTarget = if incapacitated or dead then 0 else math.max(totalFraction - permFraction, 0)
	-- A revive, a pull off a ledge, or a defibrillator on somebody who is dead.
	record.reviveTarget = if incapacitated or record.state == STATE.Dead
		then Attributes.get(target, PA.ReviveProgress, 0)
		else 0

	if incapacitated then
		record.perm.BackgroundColor3 = COLOR.HealthIncap
	elseif blackAndWhite then
		-- Black and white is a whole-panel state, not a bar colour: the bar goes
		-- grey so that the one red thing left on the panel is the word.
		record.perm.BackgroundColor3 = COLOR.HealthBlackWhite
	else
		record.perm.BackgroundColor3 = UITheme.getHealthColor(totalFraction)
	end

	TeamPanel.paint(record)
	record.frame.BackgroundTransparency = if dead then 0.45 else 0.12

	local text, color = TeamPanel.words(record)
	record.statusText = text
	record.statusColor = color
	record.status.Text = text
	record.status.TextColor3 = color
	TeamPanel.fit(record)
	-- HELP! breathes until somebody comes. The countdown that takes its place holds still to be read.
	record.pulsing = incapacitated and record.seconds == nil

	--[[ Last, once everything above is written. BarFx only records here — the
	     new total and the state — and classifies once a frame, because a hit
	     that drains pills first arrives as two attributes and two calls. ]]
	BarFx.note(record, health + temp)
end

local function watchPanel(record)
	local target = record.player
	local function refresh()
		refreshPanel(record)
	end
	for _, attribute in TeamPanel.Watched do
		record.trove:connect(target:GetAttributeChangedSignal(attribute), refresh)
	end
	if target ~= player then
		for _, attribute in TeamPanel.WatchedOnTeammates do
			record.trove:connect(target:GetAttributeChangedSignal(attribute), refresh)
		end
		-- And my own side, which is whether they are a teammate at all.
		record.trove:connect(player:GetAttributeChangedSignal(PA.VersusRole), refresh)
	end
	--[[ State is the one that can change WHO is on the roster, not just what
	     their bar says — a Versus swap moves four people out of Spectating and
	     four into it without anybody joining or leaving. ]]
	record.trove:connect(target:GetAttributeChangedSignal(PA.State), function()
		relayout()
	end)
	-- And which colour they are, which is their place in the stack as well.
	record.trove:connect(target:GetAttributeChangedSignal(PA.Colour), function()
		relayout()
	end)
	refresh()
end

local function addPlayer(target: Player)
	if panels[target] then
		return
	end
	local record = createPanel(target)
	panels[target] = record
	watchPanel(record)
	relayout()
end

local function removePlayer(target: Player)
	local record = panels[target]
	if record then
		record.trove:destroy()
		record.frame:Destroy()
		panels[target] = nil
	end
	joinSeq[target] = nil
	rosterIndex[target] = nil
	relayout()
end

-- ── ammo ────────────────────────────────────────────────────────────────────

--[[ The slot the tiles and the counter are about: the one the player has just asked
     for, from the press on, and otherwise the one the server says. Lit only when the
     server had answered, the bar was a round trip behind a thumb going through it. ]]
function HudController:getSlot(): string
	local input = Registry.find("InputController")
	local asked = if input and typeof(input.getAskedSlot) == "function" then input:getAskedSlot() else nil
	return asked or Attributes.get(player, LA.ActiveSlot, SLOT.Primary)
end

--[[
	The held weapon's live magazine and reserve, or nil if WeaponController is
	not holding this slot.

	WeaponController drops the count on the frame the trigger goes and reconciles
	itself against the server afterwards; the attributes only move once the
	server has answered. Reading the attribute for the gun in your hands puts the
	one number that has to change at the same instant as the muzzle flash a full
	round trip behind it — which is the whole thing prediction exists to prevent,
	and it is invisible in Studio because a local server has no round trip.

	Only ever asked about the slot it says it is holding. Every other slot still
	comes from attributes, which is the only truth for a gun that is not in hand.
]]
local function predictedAmmo(slot: string): (string?, number, number)
	if not WEAPON_SLOTS[slot] then
		return nil, 0, 0
	end
	local weapons = Registry.find("WeaponController")
	if not weapons or typeof(weapons.getAmmo) ~= "function" then
		return nil, 0, 0
	end

	local ok, held = pcall(weapons.getActiveSlot, weapons)
	if not ok or held ~= slot then
		return nil, 0, 0
	end

	local idOk, id = pcall(weapons.getWeaponId, weapons)
	if not idOk or typeof(id) ~= "string" or id == "" then
		return nil, 0, 0
	end

	local ammoOk, magazine, reserve = pcall(weapons.getAmmo, weapons)
	if not ammoOk or typeof(magazine) ~= "number" or typeof(reserve) ~= "number" then
		return nil, 0, 0
	end
	return id, magazine, reserve
end

--[[ Which weapon the counter is describing, straight off the loadout
     attributes. Returns a reserve of -1 for "infinite", which is what a pistol
     carries and what the counter draws as a dash rather than a number. ]]
local function activeWeapon(): (string, number, number)
	local slot = HudController:getSlot()

	local liveId, liveMagazine, liveReserve = predictedAmmo(slot)
	if liveId then
		return liveId, liveMagazine, liveReserve
	end

	if slot == SLOT.Secondary then
		local id = Attributes.get(player, LA.SecondaryId, "")
		local definition = GunBuild.definition(id)
		local reserve = if definition and definition.reserveMax < 0
			then -1
			else Attributes.get(player, LA.SecondaryReserve, 0)
		return id, Attributes.get(player, LA.SecondaryAmmo, 0), reserve
	elseif slot == SLOT.Primary then
		return Attributes.get(player, LA.PrimaryId, ""),
			Attributes.get(player, LA.PrimaryAmmo, 0),
			Attributes.get(player, LA.PrimaryReserve, 0)
	elseif slot == SLOT.Melee then
		--[[ No magazine and no reserve, which the caller draws as a dash. Missing
		     this case did not blank the panel — it did something quieter and
		     worse: an unresolved id falls through to the "an item slot is up"
		     branch below, which knows Throwable, Health and Pills and not this,
		     so drawing a machete showed an empty corner. The magSize <= 0 branch
		     written for exactly this was unreachable the moment melee stopped
		     living in the secondary slot. ]]
		return Attributes.get(player, LA.MeleeId, ""), 0, 0
	end
	return "", 0, 0
end

local function refreshAmmo()
	local slot = HudController:getSlot()
	local id, magazine, reserve = activeWeapon()
	-- With what is on it: a longer magazine is not low at the count a short one is.
	local definition = GunBuild.definition(id, GunBuild.of(player, id))

	-- Not the reload of the gun that is being put away.
	state.reloading = slot == Attributes.get(player, LA.ActiveSlot, slot)
		and Attributes.get(player, LA.IsReloading, false)
	ammo.reloading.Visible = state.reloading
	ammo.reloading.TextTransparency = 0
	ammo.word.Text = ""

	if not definition then
		-- An item slot is up, or the survivor is empty-handed. The counter still
		-- names what is in hand, because a blank corner reads as a broken HUD.
		local itemId = ""
		if slot == SLOT.Throwable then
			itemId = Attributes.get(player, LA.ThrowableId, "")
		elseif slot == SLOT.Health then
			itemId = Attributes.get(player, LA.HealthItemId, "")
		elseif slot == SLOT.Pills then
			itemId = Attributes.get(player, LA.PillItemId, "")
		end
		ammo.name.Text = itemLabel(itemId)
		ammo.mag.Text = if itemId ~= "" then "1" else "—"
		ammo.mag.TextColor3 = COLOR.TextPrimary
		ammo.mag.TextTransparency = 0
		ammo.reserve.Text = ""
		ammo.reserve.TextColor3 = COLOR.TextSecondary
		state.ammoEmpty = false
		ammo.panel.Visible = not state.unarmed
		return
	end

	ammo.name.Text = string.upper(definition.displayName)
	ammo.panel.Visible = not state.unarmed

	if definition.magSize <= 0 then
		-- Melee. No magazine to count, and a "0" here would read as empty.
		ammo.mag.Text = "—"
		ammo.mag.TextColor3 = COLOR.TextPrimary
		ammo.mag.TextTransparency = 0
		ammo.reserve.Text = ""
		ammo.reserve.TextColor3 = COLOR.TextSecondary
		state.ammoEmpty = false
		return
	end

	ammo.mag.Text = tostring(magazine)
	ammo.mag.TextColor3 = ammoColor(magazine, definition.magSize, COLOR.TextPrimary)

	--[[ Only pulses while the gun is genuinely dry and nobody is fixing it. A
	     zero that is already being reloaded is not news, and a counter flashing
	     through every reload would be the HUD crying wolf sixty times a round. ]]
	state.ammoEmpty = magazine <= 0 and not state.reloading
	if not state.ammoEmpty then
		ammo.mag.TextTransparency = 0
	end

	ammo.reserve.Text = if reserve < 0 then "/ ∞" else "/ " .. tostring(reserve)
	--[[ Out of reserve is a different problem from out of magazine: it is the one
	     the ammo crates exist to solve, and it is the only reason to break off
	     and go looking for one. So it climbs the ladder too, with about three
	     magazines left to go looking on. Not for a gun that never had a reserve
	     (the Tesla Rifle): it is not running out of one. ]]
	local cap = RequisitionConfig.reserveCap(Workspace, definition.reserveMax)
	local spare = if cap > 0 then ammoColor(reserve, cap, COLOR.TextSecondary) else COLOR.TextSecondary
	ammo.reserve.TextColor3 = spare

	--[[ And in words under it, because a colour is never the only sign of
	     anything. Not blinking: this is up for minutes at a time, and a line that
	     blinks that long is one nobody reads any more. HOLD TO RELOAD borrows the
	     line for the second it has something to say. ]]
	if state.reloadHint then
		ammo.word.Text, ammo.word.TextColor3 = "HOLD TO RELOAD", COLOR.Accent
	elseif reserve == 0 and magazine <= 0 then
		ammo.word.Text, ammo.word.TextColor3 = "NO AMMO", COLOR.Danger
	elseif reserve == 0 and cap > 0 then
		ammo.word.Text = if definition.magSize == 1 then "LAST ROUND" else "LAST MAGAZINE"
		ammo.word.TextColor3 = spare
	elseif spare == COLOR.Warning then
		ammo.word.Text, ammo.word.TextColor3 = "LOW AMMO", spare
	end
end

--[[
	Pickup feedback. `InventoryChanged` was being broadcast by the server and read
	by nobody, because every value the HUD renders already arrives as an
	attribute. The event still carries something the attributes cannot: the fact
	that a slot changed AT THIS MOMENT, which is exactly what a pickup should feel
	like. So it drives a brief flash on the slot that changed.

	This is the cheapest kind of game feel there is — the player learns they
	picked something up from their peripheral vision instead of having to read
	the panel.

	── WHY NOBODY SAW IT ───────────────────────────────────────────────────────
	It ran, and a tester looking for it saw nothing. It started fading on its
	first frame and was under half strength within a quarter of a second. The
	border it lit was already orange, since a filled slot's border is, so it
	went from one orange to a slightly brighter one. And the tile behind the
	picture got DARKER. Nothing on the tile ever became much brighter than it
	was, which is the only thing the edge of an eye reacts to.

	So now it holds at full strength for UITheme.ItemIcon.FlashHold, a third of
	a second, before it fades, and the lit plate behind the picture is what
	goes orange (see refreshItems and ItemIcon.paint).
]]
local flashUntil: { [string]: number } = {}
local flashLive = false

--[[ The item last announced in each slot. See landed. ]]
local lastItem: { [string]: string } = {}

--[[ Each gun's counts as the server last PUBLISHED them, by slot: which gun,
     its magazine and its reserve. Written by noteCounts, read by landed. ]]
local counts: { [string]: { id: string, ammo: number, reserve: number } } = {}

local function flashSlot(slot: string)
	flashUntil[slot] = os.clock() + ICON.FlashHold + ICON.FlashFade
	flashLive = true
end

--[[
	Takes a gun's published counts down, and lights its tile when the reserve
	went UP for the same gun.

	Only a resupply raises a reserve: shots and reloads take from it. The one
	between waves publishes its counts before it announces the slot, so by the
	time landed hears of it there is nothing left to compare, and the biggest
	refill in a round was the one that lit nothing.

	The attributes, never the prediction the tile draws for the gun in hand:
	that one runs ahead of the server while somebody is firing, and a server
	still a shot or two behind would read as rounds arriving.
]]
local function noteCounts(slot: string, idName: string, ammoName: string, reserveName: string)
	local id = Attributes.get(player, idName, "")
	local reserve = Attributes.get(player, reserveName, 0)
	local last = counts[slot]
	if not last then
		last = { id = id, ammo = 0, reserve = reserve }
		counts[slot] = last
	elseif id ~= "" and id == last.id and reserve > last.reserve then
		flashSlot(slot)
	end
	last.id, last.ammo, last.reserve = id, Attributes.get(player, ammoName, 0), reserve
end

--[[
	Whether this announcement put something INTO the slot.

	The server announces a slot for more than a pickup: drawing a weapon
	announces the slot it is in, and using a medkit announces it empty. A flash
	nobody could see got away with firing for all of them. One that can be seen
	would go off every time a player pressed 1 or 2, and would soon mean nothing.

	Something landed when the slot holds an item it did not hold before, or the
	same gun with more in its magazine or more in its reserve than the server had
	last published (noteCounts), which is an ammo crate. Either will do: a crate
	taken with a full reserve and a started magazine (25 / 330 to 30 / 330) raises
	one of them only, and it is still a crate spent. A gun swapped for another of
	the same kind is announced empty in between, so the first rule sees that too.

	A crate announces the gun and publishes its new counts straight after, so
	this runs before noteCounts has seen them, in a place with deferred signals
	as well: signals wait their turn there, and the announcement came first.
]]
local function landed(slot: string, payload: any): boolean
	local itemId = tostring(payload.itemId or "")
	local before = lastItem[slot]
	lastItem[slot] = itemId
	if itemId == "" then
		return false
	end
	if itemId ~= before then
		return true
	end
	local last = counts[slot]
	return last ~= nil
		and last.id == itemId
		and ((tonumber(payload.ammo) or 0) > last.ammo or (tonumber(payload.reserve) or 0) > last.reserve)
end

--[[ Returns 0-1: how much of the flash is left on a slot, all of it until the
     fade begins. Sampled by the slot refresh rather than tweened, so no tween
     per pickup and nothing to cancel when two pickups land in the same frame. ]]
local function flashAmount(slot: string): number
	local until_ = flashUntil[slot]
	if not until_ then
		return 0
	end
	local remaining = until_ - os.clock()
	if remaining <= 0 then
		flashUntil[slot] = nil
		return 0
	end
	return math.min(remaining / ICON.FlashFade, 1)
end

-- ── item slots ──────────────────────────────────────────────────────────────

--[[
	Draws the hotbar. Weapon slots show what is loaded; item slots show what is
	carried. Read from attributes — except the gun actually in hand, whose count
	comes from WeaponController's prediction — so this runs on change rather than
	on a timer, and the only thing that animates is the pickup flash.
]]
--[[ States in which the only thing you can hold is the incap pistol.
     InventoryService enforces it — setActiveSlot refuses outright — but a rule
     the server enforces and the interface does not show is a rule the player
     experiences as their keys having stopped working. ]]
local DOWNED_STATES: { [string]: boolean } = {
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
}

--[[ Which loadout attribute carries each slot's enchantment. Only the three
     weapon slots have one — a throwable is spent on use and a medkit is not
     something you hit anybody with, so neither can carry one. See
     Attributes.Loadout. ]]
local ENCHANT_ATTRIBUTE: { [string]: string } = {
	[SLOT.Primary] = LA.PrimaryEnchant,
	[SLOT.Secondary] = LA.SecondaryEnchant,
	[SLOT.Melee] = LA.MeleeEnchant,
}

--[[ What is on the weapon in this slot, or nil. Read off attributes rather than
     asked of anything: the server writes them, they replicate for free, and a
     player who joined mid-round has the right answer before their first frame. ]]
local function enchantIn(slot: string): EnchantConfig.Enchant?
	local attribute = ENCHANT_ATTRIBUTE[slot]
	if not attribute then
		return nil
	end
	return EnchantConfig.get(Attributes.get(player, attribute, ""))
end

local function refreshItems()
	local active = HudController:getSlot()
	local downed = DOWNED_STATES[Attributes.get(player, PA.State, STATE.Spectating)] == true

	-- Before the tiles are drawn, so a refill lights them on this same pass.
	noteCounts(SLOT.Primary, LA.PrimaryId, LA.PrimaryAmmo, LA.PrimaryReserve)
	noteCounts(SLOT.Secondary, LA.SecondaryId, LA.SecondaryAmmo, LA.SecondaryReserve)

	for _, slot in HOTBAR_SLOTS do
		local entry = itemSlots[slot]
		if not entry then
			continue
		end

		local flash = flashAmount(slot)
		local itemId = ""
		local countText = ""
		local loaded = 0

		--[[ Live for whichever gun is in hand, attributes for the other one. The
		     hotbar sits directly under the big counter, and the two disagreeing
		     by a round trip on every shot is more distracting than either being
		     slightly late on its own. ]]
		local liveId, liveMagazine, liveReserve = predictedAmmo(slot)

		if slot == SLOT.Primary then
			itemId = liveId or Attributes.get(player, LA.PrimaryId, "")
			if itemId ~= "" then
				local magazine, reserve
				if liveId then
					magazine, reserve = liveMagazine, liveReserve
				else
					magazine = Attributes.get(player, LA.PrimaryAmmo, 0)
					reserve = Attributes.get(player, LA.PrimaryReserve, 0)
				end
				countText = string.format("%d / %d", magazine, reserve)
				loaded = magazine
			end
		elseif slot == SLOT.Secondary then
			itemId = liveId or Attributes.get(player, LA.SecondaryId, "")
			if itemId ~= "" then
				--[[ Sidearms have no finite reserve, and "15 / ∞" is noise: the
				     number that matters is what is in the gun. This used to have
				     a melee branch as well, because the machete lived in this
				     slot; melee has a slot of its own now. ]]
				loaded = if liveId then liveMagazine else Attributes.get(player, LA.SecondaryAmmo, 0)
				countText = string.format("%d", loaded)
			end
		elseif slot == SLOT.Melee then
			--[[ No count of any kind. A melee has no magazine and no reserve, and
			     the tile saying so in words is what the SIDEARM tile does for a
			     machete-shaped thing that used to live there. ]]
			itemId = Attributes.get(player, LA.MeleeId, "")
		elseif slot == SLOT.Throwable then
			itemId = Attributes.get(player, LA.ThrowableId, "")
		elseif slot == SLOT.Health then
			itemId = Attributes.get(player, LA.HealthItemId, "")
		else
			itemId = Attributes.get(player, LA.PillItemId, "")
		end

		local filled = itemId ~= ""
		local selected = slot == active

		local enchant = if filled then enchantIn(slot) else nil

		--[[ The picture: the item's own model, drawn by ItemIcon, or for an
		     empty slot the slot's sign, which is what still teaches a new
		     player that the slot exists, the job the old dash could not do and
		     the slot's name did until the bar dropped its words. set() is free
		     on an unchanged id, so this costs nothing on the shots and reloads
		     that call it. When it answers false there is nothing it can draw (no
		     model anywhere this client can read yet), and the tile says it in
		     words: the item's name, or the slot's, the way it did before it had
		     pictures. ]]
		local text = if filled then GunBuild.of(player, itemId) else ""
		local tag = if text ~= "" then Attributes.get(player, LA[slot .. "Tag"], "") else ""
		local pictured = entry.icon:set(itemId, slot, nil, text, tag)
		entry.label.Visible = not pictured
		if filled then
			local definition = WEAPON_SLOTS[slot] and GunBuild.definition(itemId)
			entry.label.Text = if definition then string.upper(definition.displayName) else itemLabel(itemId)
		else
			entry.label.Text = SLOT_TITLE[slot] or "—"
		end
		entry.count.Text = countText

		--[[ On the floor you hold the pistol and nothing else. The slots you
		     cannot reach are dimmed to the level an EMPTY slot draws at, so the
		     bar reads as "these are not available" rather than as five options
		     that ignore you — which is what it looked like before, because the
		     server refuses the switch silently. ]]
		local reachable = not downed or slot == SLOT.Secondary

		--[[ An enchanted weapon says so in its own colour: the picture and its
		     plate take it (the paint call at the end of this loop), and so does
		     the label on a tile that is showing words. Colour rather than a
		     badge, because the tile is small and already carries a picture, a key
		     and an ammo count — a fourth element would be the one that pushed it
		     past readable. Colour costs no space at all, and it is the SAME colour
		     the book was glowing on the floor and the toast named it in, so the
		     three read as one object. ]]
		entry.label.TextColor3 = if not reachable
			then COLOR.TextDim
			elseif enchant then enchant.color
			elseif filled then COLOR.TextPrimary
			else COLOR.TextDim
		entry.key.TextColor3 = if reachable and filled then COLOR.TextSecondary else COLOR.TextDim
		--[[ The gun in the other hand says how it stands too, up the same ladder as
		     the big counter: it is the one a player swaps to when this one runs
		     dry, and it could be empty without a word. The held gun's count keeps
		     the orange that says it is held, and only an empty one is red. ]]
		if countText ~= "" then
			local gun = GunBuild.definition(itemId, text)
			entry.count.TextColor3 = if selected and loaded > 0
				then COLOR.AccentBright
				else ammoColor(loaded, if gun then gun.magSize else 0, COLOR.TextSecondary)
		end
		entry.marker.Visible = selected and filled

		entry.frame.BackgroundTransparency = if not reachable
			then 0.72
			elseif selected and filled then 0.05
			elseif filled then 0.3
			else 0.62

		--[[
			THREE STEPS, AND IT USED TO BE TWO WEARING THREE NAMES.

			The selected slot asked for COLOR.Accent and a merely-filled one for
			COLOR.BorderBright, which reads in code as a deliberate distinction
			and is not one: both are 226,148,44. They are aliases. So the tile you
			are actually holding and the tiles you merely own drew the SAME
			border, and the only thing separating them was one pixel of thickness
			and a background transparency — which is why the bar reads as five
			similar boxes rather than as one selected thing among four.

			AccentBright for the held slot is the fix. The ladder is now visible
			at a glance and means something at each step: bright orange is in your
			hands, orange is in your kit, grey is a slot you have nothing for.
		]]
		local base = if not reachable
			then COLOR.Border
			elseif selected and filled then COLOR.AccentBright
			elseif filled then COLOR.Accent
			else COLOR.Border

		--[[ And the border takes it too — but only part of the way, and only when
		     the tile is not the selected one.

		     The three-step ladder above is load-bearing: bright orange is in your
		     hands, orange is in your kit, grey is a slot you have nothing for. An
		     enchantment colour painted flat over that would delete the step that
		     says which weapon you are actually holding, which matters far more
		     often than which weapon is enchanted. So a held tile keeps its bright
		     orange outright, and an unheld enchanted one is pulled most of the way
		     toward the enchantment — enough to pick out of the row, not enough to
		     be mistaken for the selected one. ]]
		if enchant and reachable and not selected then
			base = base:Lerp(enchant.color, 0.75)
		end

		-- The flash rides on top of whatever the slot's resting colour is, so a
		-- pickup reads the same whether the slot was empty, full, or selected.
		-- The tile's own fill only leans to it: the count is printed on that.
		entry.frame.BackgroundColor3 = COLOR.Panel:Lerp(ICON.Flash, flash * ICON.FlashFill)
		if flash > 0 then
			entry.stroke.Color = base:Lerp(ICON.Flash, flash)
			entry.stroke.Thickness = SHAPE.Edge + flash * 1.8
			entry.frame.BackgroundTransparency *= 1 - flash * 0.7
		else
			entry.stroke.Color = base
			entry.stroke.Thickness = if selected and filled then SHAPE.Edge + MARKER.Held else SHAPE.Edge
		end

		--[[ The picture and the lit plate behind it take the same ladder the
		     label did: full in your hands, quieter in your kit, faint where the
		     floor will not let you switch, the enchantment's own colour when
		     there is one, and the pickup flash over all of it. ]]
		entry.icon:paint(selected, reachable, if enchant then enchant.color else nil, flash)
	end

	--[[ The swap button's arrows go as quiet as a tile that cannot be reached:
	     on the floor, and for a dead player, who has no gun to swap to. ]]
	if ammo.arrows then
		local armed = Attributes.get(player, LA.PrimaryId, "") ~= ""
			or Attributes.get(player, LA.SecondaryId, "") ~= ""
		ammo.arrows:setColor(if armed and not downed then COLOR.TextPrimary else COLOR.TextDim)
	end
end

--[[
	How many kill feed rows are allowed right now.

	Declared HERE, above applyTouchLayout, and not down with the rest of the kill
	feed where it reads more naturally, and the three under it with it. A Lua
	closure can only see the locals that exist at the point it is WRITTEN — a
	`local function` further down the file is a different variable the closure
	never binds to, so calling it resolves a nil global at runtime and nothing says
	so until that line executes. It shipped exactly that way: the HUD died at
	start() and took every screen with it.
]]
local function feedLimit(): number
	local screen = TouchLayout.now()
	if not screen.touch then
		return KILLFEED_HARD_MAX
	end
	-- The pad's top row is only there for a player who has an ability to put on it.
	local pad = Registry.find("TouchController")
	local abilities = false
	if pad and typeof(pad.hasAbilityButton) == "function" then
		local ok, up = pcall(pad.hasAbilityButton, pad)
		abilities = ok and up == true
	end
	return TouchLayout.feedRows(screen, abilities, KILLFEED_ROW_HEIGHT, TOUCH_FEED_LIMIT)
end

--[[ Writes a row in the room the feed has. On a phone, or beside a boss bar on a
     tablet, a row can be longer than that, and the feed cuts it off at the left,
     where the killer's name is: so the gun goes first, since who did it to what
     is the line, then the type shrinks, and at its smallest a name that is still
     too long ends in dots. The killer's gives way first, down to half the room. ]]
local function setRow(row: FeedRow)
	local gun, size = row.gun, TEXT.Small
	local killer, victim = row.killer, row.victim
	local room = killFeedHolder.Size.X.Offset
	if TouchLayout.now().touch or room < KILLFEED_WIDTH then
		local line = row.killer .. "  ×  "
		local tail = row.mark .. row.victim
		if TouchLayout.textWidth(line .. gun .. tail, size, FONT.Body) > room then
			gun = ""
		end
		size = TouchLayout.fitText(line .. gun .. tail, FONT.Body, room, size, TEXT.Tiny)
		if TouchLayout.textWidth(line .. gun .. tail, size, FONT.Body) > room then
			local left = room - TouchLayout.textWidth("  ×  " .. gun .. row.mark, size, FONT.Body)
			local whole = TouchLayout.textWidth(victim, size, FONT.Body)
			killer = TouchLayout.cutText(killer, FONT.Body, size, math.max(left - whole, left / 2))
			left -= TouchLayout.textWidth(killer, size, FONT.Body)
			victim = TouchLayout.cutText(victim, FONT.Body, size, left)
		end
	end
	row.label.TextSize = size
	row.label.Text = string.format(
		'<font color="%s">%s</font><font color="%s">  ×  %s%s</font><font color="%s">%s</font>',
		row.killerColor,
		killer,
		row.markColor,
		gun,
		row.mark,
		row.victimColor,
		victim
	)
end

local function releaseRow(label: TextLabel)
	label.Visible = false
	label.Text = ""
	table.insert(killFeedPool, label)
end

--[[ The feed's place: beside the pause button, which is drawn into this exact
     corner on every platform, and the button beside that one under a thumb. The feed is right-aligned text in a 380-wide
     column with room to spare on its left, so stepping it aside costs nothing
     and sharing the corner costs both of them. On touch it is only as deep as
     the pad leaves it, and on a phone only as wide as the wave clock and what
     hangs under it do; where that is too narrow to name anybody in, it is
     shorter instead, and ends above whatever is in the way.

     Called again whenever any of that moves. What is over a new limit goes at
     once, oldest first, rather than being cut off by the holder's edge, and what
     is left is written again to the new width. ]]
local function layoutFeed()
	if not killFeedHolder then
		return
	end
	local screen = TouchLayout.now()
	local rows, width = feedLimit() + 1, 0
	repeat
		rows -= 1
		local beside = TopStack.beside(LAYOUT.ScreenMargin, LAYOUT.ScreenMargin + rows * KILLFEED_ROW_HEIGHT)
		width = TouchLayout.feedWidth(screen, rows, KILLFEED_ROW_HEIGHT, KILLFEED_WIDTH, beside)
	until rows <= 1 or width >= KILLFEED_NARROW
	state.feedRows = rows
	local inset = TouchLayout.corner(screen) + LAYOUT.ElementGap
	killFeedHolder.Position = UDim2.new(1, -(LAYOUT.ScreenMargin + inset), 0, LAYOUT.ScreenMargin)

	local size = UDim2.fromOffset(width, rows * KILLFEED_ROW_HEIGHT)
	if killFeedHolder.Size == size then
		return
	end
	killFeedHolder.Size = size
	while #killFeed > rows do
		local oldest = table.remove(killFeed, 1)
		if oldest then
			releaseRow(oldest.label)
		end
	end
	for _, row in killFeed do
		setRow(row)
	end
end

--[[ The balance's line: over the ammo panel, and on a phone in that panel's own
     empty corner, bottom left, because the strip over the panel is where the
     pad's bottom row has to be. The digits of the magazine stop well short of
     their box's foot, so the line under them is clear of a drum of 200, which
     the top left corner is not. Positioned off the ammo panel's own numbers so
     it stays put when the hotbar or the ammo panel is resized: one margin, one
     hotbar, one gap, one ammo panel, one gap. The alternative is a magic offset
     that is correct until somebody changes AmmoPanelHeight. ]]
local function placeWallet()
	if not wallet then
		return
	end
	local label = wallet.label
	local panelFoot = LAYOUT.ScreenMargin + HOTBAR_SLOT_HEIGHT + LAYOUT.ElementGap
	if TouchLayout.now().short then
		-- On one line with the words at the panel's other end (buildAmmo).
		label.AnchorPoint = Vector2.new(0, 1)
		label.Position = UDim2.new(
			1,
			LAYOUT.PanelPadding - LAYOUT.ScreenMargin - LAYOUT.AmmoPanelWidth,
			1,
			-(panelFoot + 3)
		)
		label.Size = UDim2.fromOffset(LAYOUT.AmmoPanelWidth / 2, TEXT.Small)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextSize = TEXT.Small
	else
		-- Its last digit over the last digit of the reserve, not over the panel's edge.
		label.AnchorPoint = Vector2.new(1, 1)
		label.Position = UDim2.new(
			1,
			-(LAYOUT.ScreenMargin + LAYOUT.PanelPadding),
			1,
			-(panelFoot + LAYOUT.AmmoPanelHeight + LAYOUT.ElementGap)
		)
		label.Size = UDim2.fromOffset(LAYOUT.AmmoPanelWidth, WALLET_HEIGHT)
		label.TextXAlignment = Enum.TextXAlignment.Right
		label.TextSize = TEXT.Body
	end
end

--[[
	Fits the hotbar to the screen it is on.

	Six tiles at the design width is 493 reference pixels. A phone held upright
	is about 500 across, so the row would have started fifteen pixels off the
	left edge of the screen — the tile count went from five to six when melee got
	a slot, and five fitted.

	So the tiles shrink instead. Never below MIN, because under that a weapon
	name at TextSize.Tiny stops fitting and the tile is a coloured square; the
	floor is not reachable on any device this game ships to, and is here so a
	Roblox window dragged to nothing degrades rather than lies.
]]
local HOTBAR_SLOT_MIN_WIDTH = 46

--[[
	The key glyph and the picture, fitted to the tile.

	The key sits bottom-left on the same line as the ammo count, which leaves
	the picture the whole top of the tile. Two cases change that. A tile too
	narrow for both the key and a count drops the key: the count is the thing
	worth reading in a fight, and the slot is still on its key. And a tile with
	nothing on that line (on touch, the melee and consumable tiles, which have
	no key and no count) lets the picture take it.

	"Too narrow" depends on the glyph actually printed. KeyCountMinWidth is the
	width a one-character key needs beside the widest count; a wider glyph
	needs the difference on top. Nothing wider is on a gun's tile today: a
	controller's LB and RB stand over the tiles and not on them. The D-pad arrow
	that used to be there came from a fallback face, the stencil face having
	none, three pixels wider than the "1" the number was measured with, and on
	a 75-pixel tile it ran into an LMG's count.
]]
local function layoutTileIcons()
	for slot, entry in itemSlots do
		local glyph = entry.key.Text
		local fits = true
		if COUNT_SLOTS[slot] then
			local width = 0
			for _, code in utf8.codes(glyph) do
				width += if code < 128 then ICON.KeyCharWidth else ICON.KeyFallbackWidth
			end
			fits = hotbarTileWidth >= ICON.KeyCountMinWidth + width - ICON.KeyCharWidth
		end
		local showKey = not state.touch and glyph ~= "" and fits
		entry.key.Visible = showKey
		local bottom = if showKey or COUNT_SLOTS[slot] then ICON.Bottom else ICON.BottomBare
		entry.icon.holder.Size = UDim2.new(1, -ICON.Inset * 2, 0, HOTBAR_SLOT_HEIGHT - ICON.Top - bottom)
	end
end

local function layoutHotbar()
	if not hotbarHolder then
		return
	end
	local camera = Workspace.CurrentCamera
	local factor = ScaleLayer.getFactor()
	if not camera or factor <= 0 then
		return
	end

	local count = #HOTBAR_SLOTS
	local gaps = (count - 1) * LAYOUT.ItemSlotGap
	local available = camera.ViewportSize.X / factor - LAYOUT.ScreenMargin * 2
	local width = math.clamp((available - gaps) / count, HOTBAR_SLOT_MIN_WIDTH, HOTBAR_SLOT_WIDTH)

	hotbarHolder.Size = UDim2.fromOffset(count * width + gaps, HOTBAR_SLOT_HEIGHT)
	for _, entry in itemSlots do
		entry.frame.Size = UDim2.fromOffset(width, HOTBAR_SLOT_HEIGHT)
	end
	hotbarTileWidth = width
	layoutTileIcons()
end

--[[
	Moves the HUD out of the way of the controls a touchscreen adds, and fits it
	to a screen a phone's height. UI/TouchLayout has every number; run again
	whenever its answers can have changed.

	  - The survivor stack stands on Roblox's movement thumbstick, clear of its
	    ring at rest, wherever this device draws that: low on a phone, higher on a
	    tablet. It was under the stick once, which breaks nothing (the panels are
	    read-only) but puts a thumb on top of the one thing you check constantly,
	    and then a flat 200 over the margin, which on a phone was into the cards
	    above it. On a short screen the teammates' panels are slim.
	  - The feed keeps to the rows the pad's top row leaves it.
	  - On a short screen the balance moves into the ammo panel's corner.
	  - The key glyph goes, since there is no key. An empty slot's sign stays,
	    because with no glyph and no item it is the only thing telling a player
	    what the slot is for, and a picture with nothing else on the line under
	    it grows into the space the glyph leaves (see layoutTileIcons).

	Everything else is the same HUD. A phone is not a different game.
]]
local function applyTouchLayout()
	if panelHolder then
		local foot = TouchLayout.panelFoot(TouchLayout.now())
		panelHolder.Position = UDim2.new(0, LAYOUT.ScreenMargin, 1, -(foot + TeamPanel.under))
		relayout()
	end
	layoutFeed()
	placeWallet()

	--[[ No key glyph on a touchscreen: there is no key. The picture, or the
	     slot's sign when it is empty, already says what it holds or what it is
	     for. layoutHotbar ends in layoutTileIcons, which is where that is
	     decided now, along with the narrow-tile case. ]]
	layoutHotbar()
end

--[[ Re-run whenever the player picks up a different input, not just at boot.
     A console player who plugs in a keyboard, or a tablet player who pairs a
     controller, should see the buttons they are now holding. ]]
local function bindItemKeys()
	local input = Registry.find("InputController")
	if not input or typeof(input.getBindings) ~= "function" then
		return
	end
	local ok, bindings = pcall(input.getBindings, input)
	if not ok or typeof(bindings) ~= "table" then
		return
	end

	local scheme = "Desktop"
	if typeof(input.getScheme) == "function" then
		local schemeOk, value = pcall(input.getScheme, input)
		if schemeOk and typeof(value) == "string" then
			scheme = value
		end
	end
	local touch = scheme == "Touch"
	state.touch = touch
	ammo.tap.Active = touch
	ammo.swap.Visible = touch
	ammo.panel.Size =
		UDim2.fromOffset(LAYOUT.AmmoPanelWidth + (if touch then SWAP.Tab else 0), LAYOUT.AmmoPanelHeight)
	applyTouchLayout()

	--[[ The buttons that go round the three weapons. On a controller none of them has
	     one of its own, so their tiles have nothing to print and would read as out
	     of reach. LB and RB stand over the three instead, at the two ends. ]]
	if state.bumpers then
		local before = Glyph.forAction("PreviousWeapon", scheme, input)
		local after = Glyph.forAction("NextWeapon", scheme, input)
		state.bumpers.frame.Visible = scheme == "Gamepad" and before ~= "" and after ~= ""
		state.bumpers.before.say(before)
		state.bumpers.after.say(after)
	end

	for _, binding in bindings do
		local entry = binding.slot and itemSlots[binding.slot]
		if entry then
			--[[ Nothing to press on a touchscreen, because the slot IS the
			     button. A key glyph there would be instructions for hardware the
			     player does not have. ]]
			entry.key.Text = if touch then "" else Glyph.forKeys(binding.keys, scheme)
			-- Inert on desktop and console, so it can never swallow a click.
			entry.tap.Active = touch
		end
	end
	-- An empty glyph hides its key, and the picture grows into the space.
	layoutTileIcons()
end

-- ── objective ───────────────────────────────────────────────────────────────

--[[ Fixed, and claimed from TopStack whenever the line is on screen. The
     progress bar underneath it is inside this height, so a line with a bar and a
     line without one reserve the same strip and nothing below shuffles when a
     wave objective happens to carry progress. ]]
local OBJECTIVE_HEIGHT = 28
local OBJECTIVE_WIDTH = 560
local OBJECTIVE_BAR = 220
local OBJECTIVE_LINE = 3

--[[ Under whatever is above it right now — the wave block, plus a boss bar when
     one is up. Re-read rather than remembered: a Tank arriving mid-wave moves
     this line, and the alternative is the hand-passed pixel inset this replaced,
     which only ever reached one of the three cards drawing up there.

     On a phone it also gives way. It is set smaller where the strip is narrow,
     and it steps aside altogether while the countdown has the middle of the
     screen (WaveController), and while the strip with it in would hang onto the
     crosshair or the pad: a boss bar, Campaign's card and a banner all matter
     more than a line the player has read. It is back the moment there is room. ]]
local function positionObjective()
	if not objective then
		return
	end
	local screen = TouchLayout.now()
	local label = objective.label
	local claimed = if state.objectiveText ~= "" then OBJECTIVE_HEIGHT else 0
	local foot = TopStack.top("Objective") + OBJECTIVE_HEIGHT
	local room = TouchLayout.stripRoom(screen, foot, OBJECTIVE_WIDTH)
	local size = if screen.short
		then TouchLayout.fitText(label.Text, FONT.Heading, room, TEXT.Body, TEXT.Small)
		else TEXT.Body
	label.TextSize = size
	objective.bar.Size = UDim2.fromOffset(math.min(OBJECTIVE_BAR, room), OBJECTIVE_LINE)

	local width = TouchLayout.textWidth(label.Text, size, FONT.Heading)
	if objective.bar.Visible then
		width = math.max(width, objective.bar.Size.X.Offset)
	end
	--[[ An empty objective gives its strip back, so the cards under it close up
	     under the clock instead of leaving a gap where a line used to be. ]]
	TopStack.set("Objective", claimed, width)
	local crowded = false
	if screen.short and claimed > 0 then
		local floor, shoulder, half = TouchLayout.stripFloor(screen)
		crowded = not TopStack.fits("Objective", claimed, width, floor, shoulder, half)
	end
	TopStack.stepAside("Objective", "Room", crowded)
	objective.frame.Visible = claimed > 0 and not TopStack.isAside("Objective")
	objective.frame.Position = UDim2.new(0.5, 0, 0, TopStack.top("Objective"))
end

--[[ The notice: just over the crosshair, or on a phone the last line of the
     strip, at a size its words fit in, claiming its place only while it is up.
     Called when one goes up, when it goes, and when the strip or the screen
     moves under it. ]]
local function placeNotice()
	if not notice then
		return
	end
	local screen = TouchLayout.now()
	local label = notice.label
	-- The limit goes with TextScaled, and is in real px: left on, it could stop a phone's words shrinking to fit.
	notice.bounds.Parent = if screen.short then nil else label
	if not screen.short then
		TopStack.set("Notice", 0)
		TopStack.stepAside("Event", "Notice", false)
		label.TextScaled = true
		label.TextWrapped = false
		label.AnchorPoint = Vector2.new(0.5, 1)
		local foot = TouchLayout.overCrosshair(screen.height, screen.height * TouchLayout.NoticeY)
		-- An ability being placed has its two lines here with a mouse or a pad (AbilityController.layoutReticle).
		local abilities = Registry.find("AbilityController")
		if not screen.touch and abilities and abilities:isAiming() then
			foot -= TEXT.Small + 6
		end
		label.Position = UDim2.new(0.5, 0, 0, foot)
		label.Size = UDim2.new(1, -LAYOUT.ScreenMargin * 2, 0, TouchLayout.NoticeHeight)
		return
	end
	local top = TopStack.top("Notice")
	local room = TouchLayout.stripRoom(screen, top + NOTICE_LINE, OBJECTIVE_WIDTH)
	local size = TouchLayout.fitText(label.Text, FONT.Display, room, TEXT.Large, TEXT.Small)
	local width = TouchLayout.textWidth(label.Text, size, FONT.Display)
	--[[ Two lines of the smallest type are as tall as one of the largest, so words
	     still too long for a small phone wrap, and claim no more of the strip. They
	     claim their whole width all the same: whatever can step aside for one
	     line does that first. The box is a little taller than its claim, for no
	     line to be lost to rounding. ]]
	label.TextWrapped = width > room
	label.TextScaled = false
	label.TextSize = size
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Size = UDim2.fromOffset(math.min(width, room) + 4, NOTICE_LINE + 4)
	TopStack.set("Notice", if label.Visible then NOTICE_LINE else 0, width)
	--[[ Under a boss bar there is not room for an event's banner and this as well.
	     This is two seconds long and about what the player just did, so the
	     banner waits (EventController). ]]
	local floor, shoulder, half = TouchLayout.stripFloor(screen)
	local crowded = label.Visible
		and not TopStack.fits("Notice", NOTICE_LINE, width, floor, shoulder, half, "Event")
	TopStack.stepAside("Event", "Notice", crowded)
	label.Position = UDim2.new(0.5, 0, 0, TopStack.top("Notice") - 2)
end

-- Puts a line up for NOTICE_SECONDS, over whichever is there.
local function putNotice(text: string, color: Color3, news: News?)
	notice.label.Text = text
	notice.label.TextColor3 = color
	notice.label.TextTransparency = 0
	notice.label.TextStrokeTransparency = 0.4
	notice.label.Visible = notice.held ~= true
	notice.until_ = os.clock() + NOTICE_SECONDS
	notice.shown = 0
	notice.news = news
	placeNotice()
end

--[[ A warning is about what somebody is doing right now: it is up at once, and news it cut short comes back after it.
     News waits its turn (NOTICE_WAIT). The same words a second time only stay up longer. ]]
local function showNotice(text: string, color: Color3, warning: boolean?)
	local news = if warning then nil else { text = text, color = color, since = os.clock() }
	local waiting = notice.waiting
	if
		NOTICE_WAIT.Most > 0
		and notice.until_ > 0
		and notice.label.Text ~= text
		and notice.shown < NOTICE_WAIT.Least
	then
		if news then
			for _, other in waiting do
				if other.text == text then
					return
				end
			end
			table.insert(waiting, news)
			if #waiting > NOTICE_WAIT.Most then
				table.remove(waiting, 1)
			end
			return
		elseif notice.news then
			table.insert(waiting, 1, notice.news)
		end
	end
	putNotice(text, color, news)
end

-- What comes after the line that is up, if that one has been read.
local function nextNotice(now: number)
	local waiting = notice.waiting
	if #waiting == 0 or notice.until_ > 0 and notice.shown < NOTICE_WAIT.Least then
		return
	end
	local news = table.remove(waiting, 1) :: News
	while news and now - news.since > NOTICE_WAIT.Stale do
		news = table.remove(waiting, 1) :: News
	end
	if news then
		putNotice(news.text, news.color, news)
	end
end

local function setObjective(text: string, progress: number?)
	text = if typeof(text) == "string" then text else ""
	local changed = text ~= state.objectiveText
	state.objectiveText = text

	objective.label.Text = string.upper(text)

	--[[ The objective arrives twice — once as the attribute a late joiner reads,
	     once as the remote that carries progress — and in either order. A call
	     with no progress therefore leaves the bar alone rather than clearing a
	     value the other half of the pair just set. ]]
	if typeof(progress) == "number" then
		objective.bar.Visible = text ~= ""
		objective.fill.Size = RoundBar.size(math.clamp(progress, 0, 1), OBJECTIVE_BAR / OBJECTIVE_LINE)
	elseif changed then
		objective.bar.Visible = false
	end
	positionObjective()

	if changed and text ~= "" then
		-- A new objective punches in rather than fading: it is the one line on
		-- screen the player is meant to read immediately.
		local rest = UDim2.new(0.5, 0, 0, 0)
		objective.label.TextTransparency = 1
		if UiMotion.isReduced() then
			--[[ Reduce Motion: no drop. Written where it belongs and faded in
			     over Feel.ReducedFade, the plain fade every strike becomes. ]]
			objective.label.Position = rest
			TweenService:Create(
				objective.label,
				TweenInfo.new(FEEL.ReducedFade, Enum.EasingStyle.Linear),
				{ TextTransparency = 0 }
			):Play()
		else
			objective.label.Position = UDim2.new(0.5, 0, 0, -6)
			TweenService:Create(
				objective.label,
				TweenInfo.new(MOTION.FastOut, MOTION.Easing, MOTION.EasingDirection),
				{ TextTransparency = 0, Position = rest }
			):Play()
		end
	end
end

-- ── kill feed ───────────────────────────────────────────────────────────────

--[[
	The colour a name is drawn in.

	A survivor gets their identity colour — the same one on their panel stripe
	and their outline through a wall. An infected is coloured by what it was:
	Commons stay dim because they arrive in floods and none of them is news, a
	special reads as plain text, and a Tank or a Witch gets the accent, because
	that line is the one the player wants to find in a feed of twenty.
]]
local function nameColor(name: string): Color3
	for target, record in panels do
		if target.Name == name or target.DisplayName == name then
			return record.identity
		end
	end
	local infected = INFECTED_BY_NAME[name]
	if not infected then
		--[[ An elite's kill line is "Apex Tank" or "Harbinger ...": the tier's
		     prefix comes off so the hardest kill of the round still gets the
		     boss colour instead of the neutral one. ]]
		for _, tier in InfectedConfig.EliteTiers do
			local prefix = tier.titlePrefix
			if typeof(prefix) == "string" and string.sub(name, 1, #prefix + 1) == prefix .. " " then
				infected = INFECTED_BY_NAME[string.sub(name, #prefix + 2)]
				break
			end
		end
	end
	if infected then
		return if infected.isBoss
			then COLOR.AccentBright
			elseif infected.isSpecial then COLOR.TextPrimary
			else COLOR.TextDim
	end
	return COLOR.TextSecondary
end

--[[ A free row, or the oldest one if every row is spoken for. Losing the top
     line to the newest kill is the right way round: under a horde the bottom of
     the feed is the only part still true.

     Recycles the oldest row once the feed is at its limit, rather than only once
     the pool runs dry. The pool is sized for the desktop limit and stays that
     size, so a player who picks up a controller mid-round gets the full feed back
     without anything being rebuilt. ]]
local function acquireRow(): TextLabel
	if #killFeed < state.feedRows then
		local free = table.remove(killFeedPool)
		if free then
			return free
		end
	end
	local oldest = table.remove(killFeed, 1)
	if oldest then
		return oldest.label
	end
	-- Nothing to recycle and the pool dry cannot both be true; take from the
	-- pool rather than returning nil into a caller that cannot check.
	return table.remove(killFeedPool) :: TextLabel
end

local function pushKill(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local killer = tostring(payload.killer or "")
	local victim = tostring(payload.victim or "")
	if victim == "" then
		return
	end
	-- Outside the light in EVERY MAN FOR THEMSELVES (Round/EveryManService's name for it).
	if killer == "" and payload.weaponId == "Light" then
		killer = "THE DARK"
	end

	local definition = GunBuild.definition(tostring(payload.weaponId or ""))
	--[[ The server names a player by their account, which is what everybody who reads
	     this feed looks them up by. On the screen they are who the panels say. ]]
	local function shown(name: string): string
		local who = Players:FindFirstChild(name)
		return string.upper(if who and who:IsA("Player") then who.DisplayName else name)
	end

	killFeedOrder += 1
	local label = acquireRow()
	label.LayoutOrder = killFeedOrder
	label.TextTransparency = 0
	label.Visible = true
	local row: FeedRow = {
		label = label,
		age = 0,
		killer = shown(killer),
		gun = if definition then string.upper(definition.displayName) .. " " else "",
		mark = if payload.headshot then "HS  " else "",
		victim = shown(victim),
		killerColor = hex(nameColor(killer)),
		-- A headshot kill is worth calling out in the feed the same way it is worth
		-- calling out at the crosshair: gold, and only when it happened.
		markColor = hex(if payload.headshot then COLOR.AccentBright else COLOR.TextDim),
		victimColor = hex(nameColor(victim)),
	}
	table.insert(killFeed, row)
	setRow(row)

	-- Everything past the readable count is pushed into its fade rather than
	-- yanked: under a burst the feed drains, it does not blink.
	for index = 1, #killFeed - KILLFEED_MAX do
		local entry = killFeed[index]
		if entry.age < KILLFEED_LIFETIME then
			entry.age = KILLFEED_LIFETIME
		end
	end
end

-- ── frame loop ──────────────────────────────────────────────────────────────

local function approach(current: number, target: number, dt: number): number
	if math.abs(target - current) < BAR_EPSILON then
		return target
	end
	return current + (target - current) * math.min(dt * BAR_CHASE_SPEED, 1)
end

--[[ Where a "+$" is, `alpha` of the way through its life: climbing out from
     under the crosshair, or on a phone beside it. `screen` is asked once a frame
     by the caller and not once a number.

     The pistol still pays from the floor, and there the card that says YOU ARE
     DOWN is on that same place (OverlayController), so then it climbs to just
     under the card. Not on touch, where the card is lower (TouchLayout.statusRoom). ]]
local function earnPosition(screen: TouchLayout.Screen, alpha: number): UDim2
	if screen.short then
		return UDim2.new(0.5, -EARN_SHORT.Beside, 0.5, EARN_SHORT.Below - EARN_SHORT.Climb * alpha)
	end
	local mine = if screen.touch then STATE.Healthy else Attributes.get(player, PA.State, STATE.Spectating)
	local under = if DOWNED_STATES[mine] or mine == STATE.Dead then 104 else 0
	return UDim2.new(0.5, 0, EARN_Y, under - EARN_RISE * alpha)
end

--[[ A ring of labels, never grown and never destroyed, so a horde allocates
     nothing. The oldest is reused when the ring comes round — which is correct
     rather than merely cheap: the number that has been on screen longest is the
     one a player has finished reading. ]]
local function buildEarnPool()
	for index = 1, EARN_POOL do
		local label = Widgets.label(root, "Earn" .. index, FONT.Numeric, TEXT.Large, COLOR.Accent)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, EARN_Y)
		label.Size = UDim2.new(0, 160, 0, TEXT.Large + 4)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextStrokeColor3 = COLOR.Background
		label.TextStrokeTransparency = 0.4
		label.Visible = false
		earnLabels[index] = { label = label, until_ = 0, amount = 0 }
	end
end

local function showEarned(amount: number)
	if amount <= 0 then
		return
	end
	local now = os.clock()
	local newest = earnLabels[earnCursor]
	if newest and newest.until_ > 0 and now < newest.until_ - EARN_SECONDS + EARN_MERGE_WINDOW then
		newest.amount += amount
		newest.label.Text = "+" .. EconomyConfig.format(newest.amount)
		return
	end

	earnCursor = (earnCursor % EARN_POOL) + 1
	local slot = earnLabels[earnCursor]
	if not slot then
		return
	end
	slot.amount = amount
	slot.until_ = now + EARN_SECONDS
	slot.label.Text = "+" .. EconomyConfig.format(amount)
	slot.label.TextTransparency = 0
	slot.label.TextStrokeTransparency = 0.4
	-- Right-aligned beside the crosshair, so a longer number grows away from it.
	local screen = TouchLayout.now()
	slot.label.AnchorPoint = Vector2.new(if screen.short then 1 else 0.5, 0.5)
	slot.label.TextXAlignment = if screen.short then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
	slot.label.Position = earnPosition(screen, 0)
	slot.label.Visible = true
end

local function stepEarned(now: number)
	local screen = TouchLayout.now()
	for _, slot in earnLabels do
		if slot.until_ > 0 then
			local remaining = slot.until_ - now
			if remaining <= 0 then
				slot.until_ = 0
				slot.label.Visible = false
			else
				--[[ Squared, so it holds its brightness for most of its life and
				     then goes. A linear fade spends half its time as a number
				     nobody can read still taking up the middle of the screen. ]]
				local alpha = 1 - remaining / EARN_SECONDS
				slot.label.TextTransparency = alpha * alpha
				slot.label.TextStrokeTransparency = 0.4 + alpha * 0.6
				slot.label.Position = earnPosition(screen, alpha)
			end
		end
	end
end

local function buildWallet()
	-- Where it goes is placeWallet's.
	local label = Widgets.label(root, "Wallet", FONT.Numeric, TEXT.Body, COLOR.TextSecondary)
	--[[ A stroke rather than a panel. The balance has to stay readable over a
	     lit sky or a wall of fire, and giving it its own background would put a
	     third box in a corner that already has two. ]]
	label.TextStrokeColor3 = COLOR.Background
	label.TextStrokeTransparency = 0.5
	--[[ Hidden until a profile arrives. A balance that reads $0 for the first
	     two seconds of every round is a bug report waiting to be filed. ]]
	label.Visible = false

	wallet = { label = label, litUntil = 0 }
	placeWallet()
end

--[[ Redraws the balance and lights it when it moved. `lit` is separate from the
     value because a balance can be refreshed for reasons that are not earnings —
     the profile syncing after a purchase, say — and flashing for those would
     teach the player that the flash means nothing. ]]
local function refreshWallet(lit: boolean)
	if not wallet then
		return
	end
	local store = Registry.find("ProfileController")
	if not store or typeof(store.isReady) ~= "function" then
		return
	end
	local ok, ready = pcall(store.isReady, store)
	if not ok or not ready then
		return
	end

	wallet.label.Visible = not state.unarmed
	wallet.label.Text = EconomyConfig.format(store:getDollars())
	if lit then
		wallet.litUntil = os.clock() + WALLET_FLASH
		wallet.label.TextColor3 = COLOR.AccentBright
	end
end

--[[ Fades the flash back to the resting colour. Driven from the frame loop
     rather than a tween so it cannot outlive a HUD that was hidden mid-flash. ]]
local function stepWallet(now: number)
	if not wallet or wallet.litUntil <= 0 then
		return
	end
	local remaining = wallet.litUntil - now
	if remaining <= 0 then
		wallet.litUntil = 0
		wallet.label.TextColor3 = COLOR.TextSecondary
		return
	end
	wallet.label.TextColor3 = COLOR.TextSecondary:Lerp(COLOR.AccentBright, remaining / WALLET_FLASH)
end

local function update(dt: number)
	local now = os.clock()

	--[[ Up or down as it was last told, whatever else has switched it since. Nothing
	     but this file writes it, so nothing else would put it back, and the ammo, the
	     health and the hotbar are all on it. The pad does the same (TouchController). ]]
	local shown = state.visible and not state.cinematic
	if gui.Enabled ~= shown then
		gui.Enabled = shown
	end

	--[[ The item slots are attribute-driven and normally only redraw when
	     something changes. A flash is the one thing that has to animate, so the
	     loop drives them for its duration and then stops paying for them again. ]]
	if flashLive then
		local anyLive = false
		for _, until_ in flashUntil do
			if until_ > now then
				anyLive = true
				break
			end
		end
		refreshItems()
		flashLive = anyLive
	end

	for _, record in panels do
		local perm = approach(record.permCurrent, record.permTarget, dt)
		local temp = approach(record.tempCurrent, record.tempTarget, dt)
		local revive = approach(record.reviveCurrent, record.reviveTarget, dt)
		if perm ~= record.permCurrent or temp ~= record.tempCurrent or revive ~= record.reviveCurrent then
			record.permCurrent, record.tempCurrent, record.reviveCurrent = perm, temp, revive
			fillPanel(record)
		end

		-- UP IN 3 is this screen's own count, so nothing arrives to say it is 2 now.
		if TeamPanel.isStale(record) then
			refreshPanel(record)
		end

		if record.pulsing then
			-- A downed teammate's panel breathes. It shares the outline pulse
			-- rate so the panel and the silhouette through the wall agree.
			local pulse = 0.5 + 0.5 * math.sin(now * UITheme.Outline.IncapPulseSpeed * math.pi)
			record.status.TextTransparency = pulse * 0.45
		elseif record.status.TextTransparency ~= 0 then
			record.status.TextTransparency = 0
		end

		-- BLEED BARS: the frame's hit or heal, a teammate down, a revive.
		BarFx.step(record, dt, now)
		-- And how many they have killed.
		TeamPanel.step(record, dt)
	end

	if state.reloading then
		local blink = 0.5 + 0.5 * math.sin(now * 9)
		ammo.reloading.TextTransparency = blink * 0.7
	end

	--[[ Asked rather than pushed: the reload clock lives in WeaponController and
	     ticks every frame there anyway, so mirroring it into an attribute would
	     be a second copy of a number that is already local. Missing controller,
	     or a build where it predates getReloadProgress, just means no bar. ]]
	local progress = -1
	local weapons = Registry.find("WeaponController")
	if weapons and typeof(weapons.getReloadProgress) == "function" then
		local ok, value = pcall(weapons.getReloadProgress, weapons)
		if ok and typeof(value) == "number" then
			progress = value
		end
	end
	--[[ HOLD TO RELOAD comes and goes with nothing else changing, so it is asked
	     for here and the counter drawn again only when the answer moves. ]]
	local hint = false
	if weapons and typeof(weapons.wantsReloadHint) == "function" then
		local ok, value = pcall(weapons.wantsReloadHint, weapons)
		hint = ok and value == true
	end
	if hint ~= state.reloadHint then
		state.reloadHint = hint
		refreshAmmo()
	end
	if progress >= 0 then
		ammo.reloadBar.Visible = true
		ammo.reloadFill.Size = RoundBar.size(progress, ammo.reloadAspect)
	elseif ammo.reloadBar.Visible then
		ammo.reloadBar.Visible = false
	end

	if state.ammoEmpty then
		-- Slower than the RELOADING blink on purpose: the two are never up at
		-- the same time, and matching rates would make them read as one effect.
		ammo.mag.TextTransparency = (0.5 + 0.5 * math.sin(now * 5)) * 0.55
	end

	stepEarned(now)
	stepWallet(now)

	if notice.until_ > 0 then
		--[[ On a phone WAVE 6 CLEARED and a wave's poster stand in the strip, and a notice was printed through them. It
		     waits the two seconds they last, and is up for its whole time then. ]]
		local waves = Registry.find("WaveController")
		local held = TouchLayout.now().short and waves ~= nil and waves:getCardBand() ~= nil
		if notice.held ~= held then
			notice.held = held
			notice.label.Visible = not held
			placeNotice()
		end
		if held then
			notice.until_ += dt
		else
			notice.shown += dt
		end
		local remaining = notice.until_ - now
		if remaining <= 0 then
			notice.until_ = 0
			notice.label.Visible = false
			placeNotice()
		else
			--[[ Held solid, then faded over the tail. A warning that starts fading
			     immediately reads as an accident rather than as the game speaking. ]]
			local fade = if remaining < NOTICE_FADE then 1 - remaining / NOTICE_FADE else 0
			notice.label.TextTransparency = fade
			notice.label.TextStrokeTransparency = 0.4 + fade * 0.6
		end
	end
	nextNotice(now)

	for index = #killFeed, 1, -1 do
		local entry = killFeed[index]
		entry.age += dt
		local over = entry.age - KILLFEED_LIFETIME
		if over >= KILLFEED_FADE then
			releaseRow(entry.label)
			table.remove(killFeed, index)
		elseif over > 0 then
			entry.label.TextTransparency = over / KILLFEED_FADE
		end
	end
end

-- ── build ───────────────────────────────────────────────────────────────────

local function buildAmmo()
	local panel = Widgets.frame(root, "Ammo", COLOR.Panel, 0.12)
	panel.AnchorPoint = Vector2.new(1, 1)
	-- Clear of the hotbar below it, which owns the bottom margin now.
	panel.Position =
		UDim2.new(1, -LAYOUT.ScreenMargin, 1, -(LAYOUT.ScreenMargin + HOTBAR_SLOT_HEIGHT + LAYOUT.ElementGap))
	-- Wider on a touchscreen, to the left, by the swap button's tab (bindItemKeys).
	panel.Size = UDim2.fromOffset(LAYOUT.AmmoPanelWidth, LAYOUT.AmmoPanelHeight)
	Widgets.edge(panel, SHAPE.Card)

	--[[ Sixteen real guns means names like "Kriss Vector .45" where the old
	     roster had "SMG". Truncation would hide the half of ".357 Magnum" that
	     identifies it, so the name scales itself down to TextSize.Tiny instead
	     and every weapon in the roster fits at a glance. A long one runs over the
	     magazine's digits, and stands two pixels clear of their tops. ]]
	local name = Widgets.label(panel, "Weapon", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	name.AnchorPoint = Vector2.new(1, 0)
	name.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 3)
	name.Size = UDim2.fromOffset(LAYOUT.AmmoPanelWidth - LAYOUT.PanelPadding * 2, 16)
	name.TextXAlignment = Enum.TextXAlignment.Right
	name.TextScaled = true
	name.TextWrapped = false
	local nameBounds = Instance.new("UITextSizeConstraint")
	nameBounds.MaxTextSize = TEXT.Small
	nameBounds.MinTextSize = TEXT.Tiny
	nameBounds.Parent = name

	local reloading = Widgets.label(panel, "Reloading", FONT.Body, TEXT.Small, COLOR.Accent)
	reloading.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 22)
	reloading.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, 14)
	reloading.TextXAlignment = Enum.TextXAlignment.Right
	reloading.Text = "RELOADING"
	reloading.Visible = false

	--[[ The reserve is pinned to the panel's padding edge and the magazine ends
	     where the reserve begins, so the pair right-aligns as one number no
	     matter how wide it gets. A PPSh-41 carries "71 / 426"; nothing in the
	     roster is wider than that, and the size constraints mean nothing could
	     be. ]]
	local reserve = Widgets.label(panel, "Reserve", FONT.Numeric, TEXT.Large, COLOR.TextSecondary)
	reserve.AnchorPoint = Vector2.new(1, 1)
	reserve.Position = UDim2.new(1, -LAYOUT.PanelPadding, 1, -14)
	reserve.Size = UDim2.fromOffset(RESERVE_WIDTH, TEXT.Large + 4)
	reserve.TextXAlignment = Enum.TextXAlignment.Right
	reserve.TextScaled = true
	reserve.TextWrapped = false
	local reserveBounds = Instance.new("UITextSizeConstraint")
	reserveBounds.MaxTextSize = TEXT.Large
	reserveBounds.MinTextSize = TEXT.Small
	reserveBounds.Parent = reserve

	--[[ LOW AMMO, LAST MAGAZINE, NO AMMO: what is wrong with the number over it,
	     and HOLD TO RELOAD. Under the reserve and not on RELOADING's line, where
	     only sixty-two pixels are clear of the magazine's digits and two of these
	     run past eighty. The digits stop short of here, and on a phone the
	     balance is at the other end of it (placeWallet). ]]
	local word = Widgets.label(panel, "Word", FONT.Body, TEXT.Small, COLOR.Warning)
	word.AnchorPoint = Vector2.new(0, 1)
	word.Position = UDim2.new(0, LAYOUT.PanelPadding, 1, -3)
	word.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, TEXT.Small)
	word.TextXAlignment = Enum.TextXAlignment.Right

	--[[ Stencil, not the numeric face. This is the single largest element on the
	     screen and the one place the in-game HUD gets to carry the same worn,
	     stamped voice the main menu does. ]]
	local magazine = Widgets.label(panel, "Magazine", FONT.Stencil, TEXT.Display, COLOR.TextPrimary)
	magazine.AnchorPoint = Vector2.new(1, 1)
	magazine.Position = UDim2.new(1, -(LAYOUT.PanelPadding + RESERVE_WIDTH), 1, -4)
	magazine.Size =
		UDim2.fromOffset(LAYOUT.AmmoPanelWidth - RESERVE_WIDTH - LAYOUT.PanelPadding * 2, TEXT.Display)
	magazine.TextXAlignment = Enum.TextXAlignment.Right
	magazine.TextScaled = true
	magazine.TextWrapped = false
	local magazineBounds = Instance.new("UITextSizeConstraint")
	magazineBounds.MaxTextSize = TEXT.Display
	magazineBounds.MinTextSize = TEXT.Heading
	magazineBounds.Parent = magazine

	--[[ The line along the panel's foot lights up from left to right over the
	     reload: it is drawn on the panel's own edge, from one round corner to the
	     other, and that edge is what it fills. For a shell-fed gun it fills once per
	     shell rather than once per reload, because a shotgun reload can be
	     interrupted after any shell and a single bar spanning the whole thing would
	     be promising something the gun does not owe. ]]
	local reloadBar = Widgets.frame(panel, "Reload", COLOR.Accent, 1)
	reloadBar.AnchorPoint = Vector2.new(0.5, 0.5)
	reloadBar.Position = UDim2.new(0.5, 0, 1, 1)
	reloadBar.Size = UDim2.new(1, -SHAPE.Card * 2, 0, 3)
	reloadBar.Visible = false
	local reloadFill = RoundBar.fill(reloadBar, "Fill", COLOR.Accent)

	--[[
		On a touchscreen this panel is the button that swaps the two guns.

		For the reason the hotbar's tiles are buttons (buildItems): it is already
		on screen, it already names the gun in hand, and it is right under FIRE,
		where the two gun tiles are the far end of the row and the thumb has to
		leave the trigger to get to them. Two arrows say so, at the panel's left
		end, which reaches out for them into the strip the subtitles already keep
		clear: one card, and a short line between the arrows and the counter. Like
		the tiles it is Active under the touch scheme only (bindItemKeys).
	]]
	local swap = Widgets.frame(panel, "Swap", COLOR.Panel, 1)
	swap.Size = UDim2.new(0, SWAP.Tab + LAYOUT.PanelPadding / 2, 1, 0)
	swap.Visible = false
	local between = Widgets.frame(swap, "Line", COLOR.Border, SHAPE.EdgeRest)
	between.AnchorPoint = Vector2.new(1, 0.5)
	between.Position = UDim2.fromScale(1, 0.5)
	between.Size = UDim2.new(0, 2, 1, -SHAPE.Card * 2)
	Widgets.round(between)
	local sign = Widgets.frame(swap, "Sign", COLOR.Panel, 1)
	sign.AnchorPoint = Vector2.new(0.5, 0.5)
	sign.Position = UDim2.fromScale(0.5, 0.5)
	sign.Size = UDim2.fromOffset(SWAP.Sign, SWAP.Sign)
	local arrows = PadGlyph.build(sign, "Swap", SWAP.Sign)
	if arrows then
		arrows:setVisible(true)
	end

	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.BackgroundTransparency = 1
	tap.BorderSizePixel = 0
	tap.AutoButtonColor = false
	tap.Text = ""
	-- Square, and without a corner of its own: a round one would not take a tap in it.
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = panel.ZIndex + 4
	tap.Active = false
	tap.Selectable = false
	tap.Parent = panel
	--[[ On a phone a few pixels part this from FIRE and JUMP, and a thumb going down
	     for the next shot or the next burst sometimes misses. A finger that lands here
	     that close behind one is one of those, not a swap. Judged as it lands: by
	     the time it lifts, which is all Activated says, the length of a burst has
	     used the time up, or a thumb has come off FIRE beside a finger that meant
	     to swap. ]]
	local missed: boolean? = nil
	local function missedFire(): boolean
		return os.clock() - state.firedAt < SWAP.AfterFire
	end
	trove:connect(tap.InputBegan, function()
		missed = missedFire()
	end)
	trove:connect(tap.Activated, function()
		local ignore = if missed == nil then missedFire() else missed
		missed = nil
		if ignore then
			return
		end
		local input = Registry.find("InputController")
		if input and typeof(input.raise) == "function" then
			input:raise("CycleWeapon", true)
			input:raise("CycleWeapon", false)
		end
	end)

	ammo = {
		panel = panel,
		name = name,
		mag = magazine,
		reserve = reserve,
		word = word,
		reloading = reloading,
		reloadBar = reloadBar,
		reloadFill = reloadFill,
		reloadAspect = (LAYOUT.AmmoPanelWidth - SHAPE.Card * 2) / 3,
		tap = tap,
		swap = swap,
		arrows = arrows,
	}
end

local function buildItems()
	--[[ Bottom right, with the ammo counter stacked directly above it. That
	     corner is where Left 4 Dead keeps everything about what you are holding,
	     and keeping the count and the slots together means one glance answers
	     both "what am I holding" and "what could I switch to". ]]
	local holder = Widgets.frame(root, "Hotbar", COLOR.Panel, 1)
	hotbarHolder = holder
	holder.AnchorPoint = Vector2.new(1, 1)
	holder.Position = UDim2.new(1, -LAYOUT.ScreenMargin, 1, -LAYOUT.ScreenMargin)
	--[[ A starting size only. layoutHotbar owns it from the first resize onward
	     and narrows the tiles when six of them do not fit. ]]
	holder.Size = UDim2.fromOffset(
		#HOTBAR_SLOTS * HOTBAR_SLOT_WIDTH + (#HOTBAR_SLOTS - 1) * LAYOUT.ItemSlotGap,
		HOTBAR_SLOT_HEIGHT
	)

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, LAYOUT.ItemSlotGap)
	layout.Parent = holder

	for order, slot in HOTBAR_SLOTS do
		local frame = Widgets.frame(holder, slot, COLOR.Panel, 0.55)
		frame.LayoutOrder = order
		frame.Size = UDim2.fromOffset(HOTBAR_SLOT_WIDTH, HOTBAR_SLOT_HEIGHT)
		local line = Widgets.edge(frame, SHAPE.Tile)

		--[[
			On a touchscreen the slot IS the button.

			Five more buttons for five slots would be five more things covering a
			screen the player is trying to see a Hunter through, and the hotbar is
			already on screen, already says what is in each slot, and is already in
			the corner a thumb can reach. So a tap selects, and a second tap on a
			consumable spends it — the same press-again-to-use rule the D-pad
			follows on a controller, and it comes free because InputController owns
			that decision rather than the keymap does.

			The button sits ON TOP of the slot rather than replacing the Frame:
			everything that draws a slot writes to `frame`, and turning that into a
			TextButton would have meant auditing every one of those writes for the
			sake of one property. Active is switched on only under the touch
			scheme, so on desktop it cannot swallow a click.
		]]
		local tap = Instance.new("TextButton")
		tap.Name = "Tap"
		tap.BackgroundTransparency = 1
		tap.BorderSizePixel = 0
		tap.AutoButtonColor = false
		tap.Text = ""
		-- Square, corners and all, and half the gap on either side: there is no
		-- spot between two tiles that takes a finger and does nothing.
		tap.Position = UDim2.fromOffset(-LAYOUT.ItemSlotGap / 2, 0)
		tap.Size = UDim2.new(1, LAYOUT.ItemSlotGap, 1, 0)
		tap.ZIndex = frame.ZIndex + 4
		tap.Active = false
		tap.Selectable = false
		tap.Parent = frame

		trove:connect(tap.Activated, function()
			local input = Registry.find("InputController")
			if not input or typeof(input.raise) ~= "function" then
				return
			end
			for _, binding in input:getBindings() do
				if binding.slot == slot then
					input:raise(binding.action, true)
					input:raise(binding.action, false)
					return
				end
			end
		end)

		--[[ The selected slot is lit along its foot rather than marked with a
		     hairline down its side. That underline is the L4D read — the tile the
		     light is in is the one in your hands — and it survives being caught in
		     peripheral vision, with the tile's own line lit round it, which is the
		     only way this row is ever actually looked at during a fight. ]]
		local marker = Widgets.frame(frame, "Marker", COLOR.Accent)
		marker.AnchorPoint = Vector2.new(0.5, 1)
		marker.Position = UDim2.new(0.5, 0, 1, -MARKER.Foot)
		marker.Size = UDim2.new(1, -MARKER.Inset * 2, 0, MARKER.Height)
		marker.Visible = false
		Widgets.round(marker)

		--[[ The picture: the item's own model (UI/ItemIcon), across the top of
		     the tile, or the slot's small dim sign when it is empty. Built here,
		     empty, and drawn only when a slot's item changes. Under everything
		     else on the tile, so a key or a count can never be lost behind a
		     long gun. ]]
		local icon = ItemIcon.new(frame, "Icon")
		icon.holder.Position = UDim2.fromOffset(ICON.Inset, ICON.Top)
		icon.holder.Size = UDim2.new(1, -ICON.Inset * 2, 0, HOTBAR_SLOT_HEIGHT - ICON.Top - ICON.Bottom)
		icon.holder.ZIndex = 1
		marker.ZIndex = 2

		--[[ Stencil digits: the one place in the HUD that gets to look stamped
		     on. Bottom-left, on the ammo count's line, so the picture has the
		     whole top of the tile. ]]
		local key = Widgets.label(frame, "Key", FONT.Stencil, TEXT.Small, COLOR.TextDim)
		key.AnchorPoint = Vector2.new(0, 1)
		key.Position = UDim2.new(0, 7, 1, -(MARKER.Foot + MARKER.Height))
		key.Size = UDim2.fromOffset(16, 14)
		key.ZIndex = 2

		--[[
			Words, for when there is nothing to draw.

			Left 4 Dead's tiles are a silhouette and a number, and these are now
			too: the picture above is the item, and an empty slot shows its sign,
			so the bar carries no words. This label is the fallback for both. It
			names an item when no model for it can be found on this client yet,
			and it says what an empty slot is for (THROWABLE, HEALTH, PILLS) only
			if the slot has no sign to draw. refreshItems hides it whenever the
			tile is drawn.
		]]
		local label = Widgets.label(frame, "Label", FONT.Heading, TEXT.Small, COLOR.TextDim)
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.new(0.5, 0, 0, 20)
		label.Size = UDim2.new(1, -10, 0, 17)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextScaled = true
		label.TextWrapped = false
		local bounds = Instance.new("UITextSizeConstraint")
		bounds.MaxTextSize = TEXT.Small
		bounds.MinTextSize = TEXT.Tiny
		bounds.Parent = label
		label.ZIndex = 2

		--[[ Bottom-right, above the marker. Only weapon slots ever fill it in, but
		     it exists on every slot rather than being conditional, so every tile
		     keeps the same shape and refreshItems never has to check. ]]
		local count = Widgets.label(frame, "Count", FONT.Numeric, TEXT.Small, COLOR.TextSecondary)
		count.AnchorPoint = Vector2.new(1, 1)
		count.Position = UDim2.new(1, -7, 1, -(MARKER.Foot + MARKER.Height))
		count.Size = UDim2.new(1, -14, 0, 14)
		count.TextXAlignment = Enum.TextXAlignment.Right
		count.ZIndex = 2

		itemSlots[slot] = {
			frame = frame,
			key = key,
			label = label,
			count = count,
			marker = marker,
			stroke = line,
			tap = tap,
			icon = icon,
		}
	end

	--[[ What a controller goes through the guns with, as wide as the three tiles it is
	     for: a sign at either end and a line from one to the other. Hung from the
	     first tile, so it goes with them when they are made narrower, and because
	     anything put straight into the row is one more tile to its layout. ]]
	local over = Widgets.frame(itemSlots[SLOT.Primary].frame, "Bumpers", COLOR.Panel, 1)
	over.AnchorPoint = Vector2.new(0, 1)
	over.Position = UDim2.fromOffset(0, -LAYOUT.ElementGap)
	over.Size = UDim2.new(3, LAYOUT.ItemSlotGap * 2, 0, LAYOUT.KeySignHeight)
	over.Visible = false
	local rule = Widgets.rule(over, "Line")
	rule.AnchorPoint = Vector2.new(0, 0.5)
	rule.Position = UDim2.fromScale(0, 0.5)
	rule.BackgroundTransparency = 0.5
	local before, after = Widgets.keySign(over, "Before"), Widgets.keySign(over, "After")
	after.box.AnchorPoint = Vector2.new(1, 0)
	after.box.Position = UDim2.fromScale(1, 0)
	before.box.BackgroundTransparency = 0
	after.box.BackgroundTransparency = 0
	state.bumpers = { frame = over, before = before, after = after }
end

--[[
	A short, centred warning about something the player just did.

	Deliberately not the objective line, which is about what the ROUND is doing
	and lives at the top of the screen where nobody looks mid-fight. This sits
	just above the crosshair — the one place a player is guaranteed to be looking
	— holds for a couple of seconds, and fades. (A phone's countdown is there, so
	on one it is the last line of the strip under the clock instead.)

	One at a time. A second warning is over the first at once: that one is no longer
	the most important thing to say. News waits until the line before it is read.
]]
local function buildNotice()
	-- Where it goes, and how large it is set, is placeNotice's.
	local label = Widgets.label(root, "Notice", FONT.Display, TEXT.Heading, COLOR.Danger)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextWrapped = false
	label.TextStrokeColor3 = COLOR.Background
	label.TextStrokeTransparency = 0.4
	label.Visible = false

	local bounds = Instance.new("UITextSizeConstraint")
	bounds.MaxTextSize = TEXT.Heading
	bounds.MinTextSize = TEXT.Body
	bounds.Parent = label

	notice = { label = label, bounds = bounds, until_ = 0, shown = 0, waiting = {} }
	placeNotice()
end

local function buildObjective()
	local frame = Widgets.frame(root, "Objective", COLOR.Panel, 1)
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, TopStack.top("Objective"))
	frame.Size = UDim2.fromOffset(OBJECTIVE_WIDTH, OBJECTIVE_HEIGHT)
	frame.Visible = false

	local label = Widgets.label(frame, "Text", FONT.Heading, TEXT.Body, COLOR.Accent)
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0)
	label.Size = UDim2.new(1, 0, 0, 20)
	label.TextXAlignment = Enum.TextXAlignment.Center
	-- No plate behind it either, and orange on a pale sky is hardly there: see Widgets.outlined.
	Widgets.outlined(label)

	local bar = Widgets.frame(frame, "Progress", COLOR.Background)
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 22)
	bar.Size = UDim2.fromOffset(OBJECTIVE_BAR, OBJECTIVE_LINE)
	bar.Visible = false
	local fill = RoundBar.fill(bar, "Fill", COLOR.Accent)

	objective = { frame = frame, label = label, bar = bar, fill = fill }
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Hud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	root = ScaleLayer.new(gui, "Scaled")

	panelHolder = Widgets.frame(root, "Survivors", COLOR.Panel, 1)
	panelHolder.AnchorPoint = Vector2.new(0, 1)
	panelHolder.Position = UDim2.new(0, LAYOUT.ScreenMargin, 1, -LAYOUT.ScreenMargin)
	panelHolder.Size = UDim2.fromOffset(
		LAYOUT.SurvivorPanelWidth,
		MAX_SURVIVORS * (LAYOUT.SurvivorPanelHeight + LAYOUT.SurvivorPanelGap)
	)

	--[[ Fixed height and clipped, so no volume of kills can grow the feed down
	     the side of the screen and into the play space. The rows it can hold are
	     the rows that exist. ]]
	killFeedHolder = Widgets.frame(root, "KillFeed", COLOR.Panel, 1)
	killFeedHolder.AnchorPoint = Vector2.new(1, 0)
	killFeedHolder.Position = UDim2.new(1, -LAYOUT.ScreenMargin, 0, LAYOUT.ScreenMargin)
	killFeedHolder.Size = UDim2.fromOffset(KILLFEED_WIDTH, KILLFEED_HARD_MAX * KILLFEED_ROW_HEIGHT)
	killFeedHolder.ClipsDescendants = true

	local feedLayout = Instance.new("UIListLayout")
	feedLayout.FillDirection = Enum.FillDirection.Vertical
	feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	feedLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
	feedLayout.Parent = killFeedHolder

	for _ = 1, KILLFEED_HARD_MAX do
		local row = Widgets.label(killFeedHolder, "Kill", FONT.Body, TEXT.Small, COLOR.TextPrimary)
		row.RichText = true
		row.Size = UDim2.new(1, 0, 0, KILLFEED_ROW_HEIGHT)
		row.TextXAlignment = Enum.TextXAlignment.Right
		row.Visible = false
		-- No plate behind it, and a grey name on a pale wall is hardly there: see Widgets.outlined.
		Widgets.outlined(row)
		table.insert(killFeedPool, row)
	end

	buildAmmo()
	buildWallet()
	buildItems()
	buildNotice()
	buildEarnPool()
	buildObjective()
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ Which of the four bars this player is, 1-4, or nil for somebody who is not
     on the roster — a spectator, or the infected half of a Versus match. Not
     "assigned on join" any more, and the difference is the whole reason the
     roster is recomputed: see relayout. ]]
function HudController:getSurvivorIndex(target: Player): number?
	return rosterIndex[target]
end

--[[ The colour that identifies a player everywhere in the interface: their
     panel, their outline through a wall, their tag, and their name on a callout.
     The server's number for them, in the palette this player picked (PLAYER
     COLOURS), so it is the same person in the same colour on every screen.

     The fifth to the eighth in a round are 5 to 8, and the four colours go round
     again for them. 0 is somebody watching with every colour taken, and gets no
     survivor's colour: a callout in one of the four would be read as somebody
     playing. Before the number has arrived, a frame or two after somebody joins,
     the panel's place stands in for it. ]]
function HudController:getSurvivorColor(target: Player): Color3
	local number = tonumber(target:GetAttribute(PA.Colour))
	if number == 0 then
		return COLOR.TextSecondary
	end
	return UITheme.getSurvivorColor(number or rosterIndex[target] or assignJoinSeq(target), state.blindColors)
end

--[[ What goes in front of a player's name where their colour is the point of it:
     "2 " with PLAYER COLORS on COLORBLIND, and nothing otherwise. Colour is
     never the only sign of who somebody is on that setting. ]]
function HudController:getSurvivorMark(target: Player): string
	local number = tonumber(target:GetAttribute(PA.Colour)) or 0
	return if state.blindColors and number > 0 then string.format("%d ", number) else ""
end

--[[ PLAYER COLORS, pushed by SettingsController at start and on every change:
     STANDARD or COLORBLIND (SettingsConfig). The panels are repainted here;
     everything else asks for a colour each time it draws one, and what stays up
     draws itself again within a second. ]]
function HudController:setPlayerPalette(palette: string)
	state.blindColors = palette == "COLORBLIND"
	relayout()
end

--[[ Everything about who has a panel and what it says, asked again: RivalsController, when a
     round of EVERY MAN FOR THEMSELVES begins or is over, and when a life is lost in one. ]]
function HudController:refreshRoster()
	for _, record in panels do
		refreshPanel(record)
	end
	relayout()
end

function HudController:setVisible(value: boolean)
	state.visible = value
	if gui then
		gui.Enabled = value and not state.cinematic
	end
end

function HudController:isVisible(): boolean
	return state.visible and not state.cinematic
end

--[[ The end-of-round cards take the whole frame and a HUD showing through one
     reads as a bug. OverlayController owns this flag and pushes it; a wave
     announcement deliberately does NOT set it, because the game is still being
     played underneath that one. ]]
function HudController:setCinematic(value: boolean)
	state.cinematic = value
	if gui then
		gui.Enabled = state.visible and not value
	end
end

function HudController:setObjective(text: string, progress: number?)
	setObjective(text, progress)
end

--[[ A warning about something this player just did that no remote carries: a
     phone's refused ability (AbilityController), which has no words of its own
     on the screen to say it in. In the warning's red, as the server's are. ]]
function HudController:showNotice(text: string)
	if text ~= "" then
		Refusal.sound()
		showNotice(string.upper(text), COLOR.Danger, true)
	end
end

--[[ Where that line is while one is up: how far it reaches either side of the middle, and its top
     and its foot from the top of the screen, in ScaleLayer pixels. Nil on a phone, where it is in
     the strip and TopStack answers for it. For the sign of what comes next (Signpost). ]]
function HudController:getNoticeRect(): (number?, number?, number?)
	local label = if notice then notice.label else nil
	if not label or not label.Visible or TouchLayout.now().short then
		return nil, nil, nil
	end
	local foot = label.Position.Y.Offset
	return label.TextBounds.X / ScaleLayer.getFactor() / 2, foot - label.Size.Y.Offset, foot
end

--[[ How far down the screen the top of the survivor stack is, its border
     included, in ScaleLayer pixels; nil while there is no stack on screen. The
     cards above it down the left ask (OrdersController, VaultController), so
     that nothing is ever drawn onto somebody's health. ]]
function HudController:getPanelTop(): number?
	if state.panelRise <= 0 or not HudController:isVisible() then
		return nil
	end
	local screen = TouchLayout.now()
	return screen.height
		- TouchLayout.panelFoot(screen)
		- state.panelRise
		- TeamPanel.under
		- TeamPanel.over
		- LAYOUT.BorderThickness
end

--[[ Whether this player holds anything at all, which a zombie player of VERSUS does not (PlayedInfected says so, and
     that what stands under the bars has changed): the tiles, the counter and the balance go, the bars are laid out
     again. ]]
function HudController:setUnarmed(unarmed: boolean)
	state.unarmed = unarmed
	if hotbarHolder then
		hotbarHolder.Visible = not unarmed
	end
	refreshAmmo()
	refreshWallet(false)
	applyTouchLayout()
end

--[[ How far in from the right edge the hotbar's own left end is, in ScaleLayer pixels.
     The papers the team has read are a tile beside it (UI/NotesController). ]]
function HudController:getHotbarLeft(): number
	return LAYOUT.ScreenMargin + (if hotbarHolder then hotbarHolder.Size.X.Offset else 0)
end

--[[ TouchController calls this when an ability's button comes or goes: the feed
     has a row or two fewer on a phone with that row of the pad up. ]]
function HudController:refitKillFeed()
	layoutFeed()
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function HudController:init()
	build()

	-- Follow the wave block and the boss bar down whenever either moves.
	trove:add(TopStack.onChanged(positionObjective))
	trove:add(TopStack.onChanged(placeNotice))
	trove:add(TopStack.onChanged(layoutFeed))

	for _, target in Players:GetPlayers() do
		addPlayer(target)
	end
	trove:connect(Players.PlayerAdded, addPlayer)
	trove:connect(Players.PlayerRemoving, removePlayer)

	--[[
		ONE list, driving BOTH refreshers.

		These used to be two lists, and they disagreed: the ammo counter listened
		to the ammo attributes and the hotbar listened to the item ones. But the
		hotbar shows a per-slot round count too, so it read PrimaryAmmo without
		ever being told when it changed — the big number in the corner ticked down
		as you fired while the number on the slot itself sat frozen at whatever it
		said when you last picked something up.

		Splitting them saved nothing: every one of these attributes is written by
		the same publish on the same frame, so a change is one signal either way.
		Both panels read from the same loadout, so both should wake for all of it.
	]]
	for _, attribute in
		{
			LA.ActiveSlot,
			LA.PrimaryId,
			LA.PrimaryAmmo,
			LA.PrimaryReserve,
			LA.SecondaryId,
			LA.SecondaryAmmo,
			LA.SecondaryReserve,
			-- What is on the two, for their pictures and for how many rounds are few.
			LA.PrimaryBuild,
			LA.PrimaryTag,
			LA.SecondaryBuild,
			LA.SecondaryTag,
			--[[ Melee has no count to move, so nothing else ever repainted its
			     tile: a survivor who died holding a knife kept its picture on the
			     bar until they were back on their feet. ]]
			LA.MeleeId,
			LA.IsReloading,
			LA.ThrowableId,
			LA.HealthItemId,
			LA.PillItemId,
			--[[ The three enchantment attributes, watched for the same reason the
			     ids above them are: an enchantment can change WITHOUT the weapon
			     changing — a round reset clears every grant while the guns stay
			     in their slots — and without these the tile would keep its
			     enchanted colour until some unrelated attribute happened to move.

			     The apply path repaints itself off the EnchantApplied toast, so
			     these are the cases that have no event of their own. ]]
			LA.PrimaryEnchant,
			LA.SecondaryEnchant,
			LA.MeleeEnchant,
			--[[ Not a loadout attribute, but it changes what the hotbar may draw:
			     going down locks every slot except the pistol, and without this
			     the bar keeps showing five live options until some unrelated
			     attribute happens to move. ]]
			PA.State,
		}
	do
		trove:connect(player:GetAttributeChangedSignal(attribute), function()
			refreshAmmo()
			refreshItems()
		end)
	end

	refreshAmmo()
	refreshItems()
end

--[[ Roblox's own hotbar and health bar, off. The game draws its own, and the
     classic gamepass tools are real Tools, so Roblox's tile appeared on top of
     this HUD and could unequip the weapon behind the game's back. Its health bar
     comes up at the first hit, in the corner that has our pause button.
     SetCoreGuiEnabled throws until the CoreGui is up, hence the retries. ]]
local function hideCoreBars()
	local StarterGui = game:GetService("StarterGui")
	for _ = 1, 10 do
		if
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)
			and pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, false)
		then
			return
		end
		task.wait(0.5)
	end
end

function HudController:start()
	task.spawn(hideCoreBars)
	--[[ The hooks that give a tile its picture when a model arrives after it
	     did. When one makes a picture appear or go away, the tile's words have
	     to follow, and only refreshItems decides those; deferred, so a burst of
	     arrivals costs one repaint after ItemIcon's own pass. ]]
	ItemIcon.start(function()
		task.defer(refreshItems)
	end)
	bindItemKeys()

	-- What each slot holds already, so the first weapon switch after joining is
	-- not taken for a pickup.
	for slot, entry in itemSlots do
		lastItem[slot] = entry.icon.itemId
	end
	trove:connect(Remotes.Event.InventoryChanged.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local slot = tostring(payload.slot or "")
		if itemSlots[slot] and landed(slot, payload) then
			flashSlot(slot)
		end
	end)

	--[[ A crate is a bigger moment than a pickup: it is the resupply you crossed
	     the map for, and it is gone for nearly three minutes afterwards. So it
	     says how many rounds it gave rather than just flashing a slot.

	     And it tells the rest of the team who took it. A spent crate is a hole in
	     everybody's plan, and now that one can be taken by walking up to it, the
	     one a teammate was heading for can go without a word. Not somebody who is
	     only watching: in Versus that is the other side. ]]
	trove:connect(Remotes.Event.AmmoCrateUsed.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local taker = payload.player
		if taker ~= player then
			if
				typeof(taker) == "Instance"
				and taker:IsA("Player")
				and Attributes.get(player, PA.State, STATE.Spectating) ~= STATE.Spectating
			then
				-- And some of it is yours, if you were beside them.
				local mine = if typeof(payload.shared) == "table"
					then tonumber(payload.shared[tostring(player.UserId)])
					else nil
				showNotice(
					if mine
						then string.format("AMMO FROM %s  +%d", string.upper(taker.DisplayName), mine)
						else string.format("%s TOOK AN AMMO CRATE", string.upper(taker.DisplayName)),
					COLOR.Accent
				)
			end
		else
			local given = tonumber(payload.given) or 0
			local words = string.format("RESUPPLIED  +%d %s", given, if given == 1 then "ROUND" else "ROUNDS")
			--[[ On a phone the line is off the screen for the whole of a breather,
			     which is when most crates are opened: the countdown has its place
			     (positionObjective). The notice has one of its own there. ]]
			if TopStack.isAside("Objective") then
				showNotice(words, COLOR.Accent)
				return
			end
			--[[ The bar's progress is remembered across the borrowed line and
			     handed back with the objective. Restoring the text alone left
			     the progress bar hidden until the objective next changed. ]]
			local progress = if objective.bar.Visible then objective.fill.Size.X.Scale else nil
			setObjective(words, nil)
			task.delay(2.5, function()
				if state.objectiveText:sub(1, 11) == "RESUPPLIED " then
					setObjective(Attributes.get(Workspace, GA.ObjectiveText, ""), progress)
				end
			end)
		end
	end)

	trove:connect(Remotes.Event.ObjectiveChanged.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		setObjective(tostring(payload.text or ""), payload.progress)
	end)

	-- The objective is also an attribute, so a player dropping into wave 5 sees
	-- it without waiting for the next time it changes.
	trove:connect(Workspace:GetAttributeChangedSignal(GA.ObjectiveText), function()
		setObjective(Attributes.get(Workspace, GA.ObjectiveText, ""), nil)
	end)
	setObjective(Attributes.get(Workspace, GA.ObjectiveText, ""), nil)

	trove:connect(Remotes.Event.KillFeed.OnClientEvent, pushKill)

	--[[
		The hotbar re-fits itself when the viewport changes.

		Driven off the scale layer's own size rather than off the camera, because
		the camera is replaced on death, on spectate and on rejoin — one connection
		here would become a stale one three times a round, and re-pointing it every
		time is machinery ScaleLayer already owns. Its frame resizes on exactly the
		events that matter and never goes away.
	]]
	trove:connect(root:GetPropertyChangedSignal("AbsoluteSize"), layoutHotbar)
	layoutHotbar()

	--[[ And the rest of it when the screen or the scheme does: which side of the
	     phone line this screen is on, where the thumbstick rests on it, and how
	     much the strip and the feed have. ]]
	trove:add(TouchLayout.onChanged(function()
		applyTouchLayout()
		positionObjective()
		placeNotice()
	end))

	--[[ Money, from the balance moving rather than from a remote. See EARN_Y.
	     A live kill run takes the popup's job (it answers true when it did),
	     and the corner total is refreshed either way: the wallet always shows
	     the real balance, with nothing held back and nothing in flight. ]]
	local store = Registry.find("ProfileController")
	if store and store.earned then
		trove:add(store.earned:connect(function(amount: number)
			if not KillRun.absorbEarned(amount) then
				showEarned(amount)
			end
			refreshWallet(true)
		end))
	end
	--[[ And the corner total off `changed`, which also fires for a purchase and
	     for the first sync — the two moments `earned` deliberately does not. ]]
	if store and store.changed then
		trove:add(store.changed:connect(function()
			refreshWallet(false)
		end))
	end
	refreshWallet(false)

	--[[
		A weapon just gained an enchantment.

		The notice line rather than a panel of its own, and in the enchantment's
		colour rather than the notice's usual orange-or-red — this is neither
		good-news nor bad-news, it is a NAMED thing, and naming it is the whole
		job. The tile it landed on lights up in the same colour at the same
		moment, so the line tells you what happened and the hotbar tells you where
		it went.

		The state itself is not here and never was: it rides the loadout
		attributes, which refreshItems already reads. Losing this event costs a
		line of text and nothing else, which is exactly what a toast should cost.
	]]
	trove:connect(Remotes.Event.EnchantApplied.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local enchant = EnchantConfig.get(payload.enchantId)
		if not enchant then
			return -- an enchantment coming OFF; the tile going dark says it
		end
		local definition = GunBuild.definition(payload.weaponId)
		local weapon = if definition then string.upper(definition.displayName) else "WEAPON"
		showNotice(string.format("%s  ·  %s", weapon, enchant.displayName), enchant.color)
		--[[ And the tile repaints now rather than on the next attribute change.
		     The attribute and this event are two packets and arrive in no
		     guaranteed order; repainting here means the colour is never a frame
		     behind the line that announced it. ]]
		refreshItems()
	end)

	trove:connect(Remotes.Event.Notice.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local text = tostring(payload.text or "")
		--[[ Somebody holding for a crate that went to another is told so by the
		     server, right behind the line that names who took it (AmmoCrateUsed
		     above). There is room for one, and that one says more. ]]
		if text == "" or text == "SOMEBODY ELSE TOOK THIS CRATE" then
			return
		end
		local good = tostring(payload.tone) == "Good"
		showNotice(string.upper(text), if good then COLOR.Accent else COLOR.Danger, not good)

		--[[
			A stinger, for the notices that are a moment rather than a line.

			Only the boss-down notice sets it today. The point is that a Tank going
			down is heard by the WHOLE TEAM: the killer already gets the boss kill
			cue at their crosshair, and the other three — who spent the last minute
			shooting the same thing — used to get a line of orange text and
			silence. Four people fight a Tank, four people should hear it stop. Not
			somebody in the main menu, though: the line is hidden from them, and the
			fight behind the menu is not theirs.
		]]
		if payload.sting == true and HudController:isVisible() then
			UiSound.play(AudioConfig.UI.BossKillMarker)
		end
		-- And a short one for the answer to a press that did nothing.
		if payload.no == true and HudController:isVisible() then
			Refusal.sound()
		end
	end)

	--[[
		The predicted half of the ammo counter.

		WeaponController drops the count on the frame the trigger goes and fires
		these; the attributes catch up a round trip later and refresh it again
		through the subscriptions in init(). Both paths call the same two
		functions, so a disagreement resolves the moment the server answers
		rather than needing its own reconciliation here.

		Connected defensively because WeaponController is the one controller the
		HUD reaches for that can fail to load — its start() touches the network
		manifest — and a HUD with a slightly late ammo count is worth far more
		than no HUD at all.
	]]
	--[[ Glyphs follow the input the player is holding. A console player who plugs
	     in a keyboard mid-round gets keyboard glyphs; a desktop player who picks
	     up a pad gets the D-pad arrows, which matter here because the pad layout
	     deliberately does not mirror the 1-5 row. ]]
	local inputController = Registry.find("InputController")
	if inputController and inputController.schemeChanged then
		trove:add(inputController.schemeChanged:connect(bindItemKeys))
	end
	-- The tile of what was just asked for, lit on the press: see getSlot.
	if inputController and inputController.slotAsked then
		for _, signal in { inputController.slotAsked, inputController.slotDropped } do
			trove:add(signal:connect(function(slot: string?)
				refreshAmmo()
				refreshItems()
				--[[ A place with nothing in it: its tile says so, because nothing else about the press shows.
				     Not on the floor, where every place but one is out of reach, full or not. ]]
				local entry = if slot then itemSlots[slot] else nil
				local holds = if entry
					then LA[slot .. "Id"] or (if slot == SLOT.Health then LA.HealthItemId else LA.PillItemId)
					else ""
				if
					entry
					and Attributes.get(player, holds, "") == ""
					and not DOWNED_STATES[Attributes.get(player, PA.State, "")]
				then
					Refusal.sound()
					Refusal.jolt(entry.frame, entry.stroke, refreshItems)
				end
			end))
		end
	end
	-- And the keys themselves, when one is changed in SETTINGS or comes back from last time.
	local settings = Registry.find("SettingsController")
	if settings and settings.changed then
		trove:add(settings.changed:connect(function(key: string)
			if string.sub(key, 1, 4) == "bind" then
				bindItemKeys()
			end
		end))
	end
	--[[
		And once now, which is the whole difference on a phone.

		bindItemKeys is what switches the hotbar tiles from inert Frames into tap
		targets — `entry.tap.Active = touch`. Connected to schemeChanged alone it
		only ever ran when the scheme CHANGED, and on a phone it never does: the
		scheme is already Touch before this controller has built anything, and
		InputController fires that signal during its own start(), which runs
		before ours.

		So every tile stayed inert for the whole session, and since the hotbar tap
		is the ONLY way a touch player can select a slot — there is no slot button
		on the pad, and the D-pad path is a controller's — a phone could not use a
		medkit, take pills, or ready a throwable at all. Not "awkwardly": at all.

		The same one-line omission that ProfileController's start() calls out for
		the balance attribute, with a much larger blast radius.
	]]
	bindItemKeys()
	if inputController and typeof(inputController.onBegan) == "function" then
		-- The two that stand right over the counter. See missedFire.
		for _, verb in { "Fire", "Jump" } do
			for _, edge in { inputController:onBegan(verb), inputController:onEnded(verb) } do
				trove:add(edge:connect(function()
					state.firedAt = os.clock()
				end))
			end
		end
	end

	local weapons = Registry.find("WeaponController")
	if weapons then
		local function repaint()
			refreshAmmo()
			refreshItems()
		end
		if weapons.ammoChanged then
			trove:connect(weapons.ammoChanged, repaint)
		end
		if weapons.weaponChanged then
			trove:connect(weapons.weaponChanged, repaint)
		end
	else
		warn(
			"[HudController] WeaponController is missing; the ammo counter will lag the server by a round trip"
		)
	end

	trove:connect(RunService.RenderStepped, update)
end

function HudController:onInitialState(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.objective) == "string" then
		setObjective(payload.objective, nil)
	end
	for _, record in panels do
		refreshPanel(record)
	end
	refreshAmmo()
	refreshItems()
end

function HudController:destroy()
	for _, entry in itemSlots do
		entry.icon:destroy()
	end
	ItemIcon.stop()
	for target in panels do
		removePlayer(target)
	end
	table.clear(killFeed)
	trove:destroy()
end

Registry.register("HudController", HudController)

return HudController
