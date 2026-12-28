--!nonstrict
--[[
	TouchController — the on-screen pad, and only when a finger is driving.

	ContextActionService will draw touch buttons for you, and this file exists
	because what it draws is wrong for this game in three ways at once: round
	grey buttons that ignore the theme, fixed pixel offsets from the bottom-right
	corner — which is exactly where the ammo counter and the hotbar live, so they
	landed on top of the HUD — and no awareness of the viewport scale, so they
	were postage stamps on a tablet and covered a third of a phone.

	So the pad is drawn here, in the game's own language, inside the same scale
	layer everything else uses, and stacked up the RIGHT edge above the hotbar
	rather than over it. The left half of the screen belongs to Roblox's
	thumbstick and to looking around, and nothing here is allowed into it.

	── PICTURES, AND A WORD WITH EACH TO BEGIN WITH ────────────────────────────
	Every button shows a picture (UI/PadGlyph): a cartridge on FIRE, a scope on
	AIM, a circular arrow on RELOAD. A thumb reads a shape; it does not read
	CROUCH. But somebody has to have seen a shape before to read it, so in a
	player's first rounds the word is under it as well (BUTTON NAMES).

	FIRE spends whatever is in your hands (docs/CONTROLS.md), so with a knife up it
	shows one, and with an item up it is not FIRE at all: see below. CROUCH is SLIDE
	while a press on it would be one. Dead and watching a teammate, FIRE and AIM
	are the camera's next and back, and show an arrow each, and what a dead player
	has no use for is put away. A button a press would do nothing on goes grey: an
	ability on its clock, FIRE with a defibrillator up, and most of them for
	somebody who is down (USELESS). Each button keeps its word, and shows it alone
	for a verb with no drawing, and every one of them does when UITheme.PadIcon is
	missing.

	── AN ITEM'S BUTTON: USE, THROW AND HEAL ───────────────────────────────────
	With a medkit or pills in the hands the big button in the corner is USE, and with
	a bomb it is THROW: filled, in a color of its own, the item itself for a picture,
	and its word always under it (UI/PadItem). It was FIRE's dark button with a cross
	in it, and the word FIRE was gone after ten levels, so nobody found it who had
	not been told. While a medkit runs its edge fills and it is STOP, and it stops.

	HEAL is the same with a gun in the hands: one tap for the medkit, pills or
	adrenaline in the bag, with no change of hands before or after. It is there only
	while it would do something (Input/ItemUse says when, and which), and it has a
	place over the pad with a gap round it and none of the slack the others take a
	finger with, because a thumb must never spend a kit by resting.

	── ONE WORD, ONE THING ─────────────────────────────────────────────────────
	The button for doors, friends and things on the floor was called USE. That word is
	the item's now, being what somebody with a medkit out looks for, and the other says
	what it would do this time: REVIVE over a friend, TAKE over a gun, READ, OPEN
	(DOES). It is only there with something to do, so it can say what.

	── AN ABILITY'S BUTTON IS ITS READOUT ──────────────────────────────────────
	There is no card for it on touch (AbilityController), so everything the card
	says is on the button: which ability by its picture, whether it is ready by
	its light, how long by the seconds counting down over a picture gone dark. It
	stays lit while its placement is open, because it is what places it. All of it
	is AbilityController's answer (getReadout), so the button and the card a
	controller brings back say the same second.

	── WHAT IT DOES NOT DO ──────────────────────────────────────────────────────
	It never decides what a verb means or whether it is legal. Every button calls
	InputController:raise(), which is the same path a trigger pull takes — the
	disabled check, the held-state bookkeeping and the remote all happen once, in
	one place, whether the input came from a finger or a mouse.

	── WHY THE HOTBAR BECOMES THE ITEM BUTTONS ──────────────────────────────────
	Five more buttons for the five slots would be five more things covering the
	screen. The hotbar is already on screen, already says what is in each slot,
	and is already in the corner a thumb can reach — so on touch its slots become
	tap targets. One tap selects, a second tap on a consumable uses it, which is
	the same press-again-to-use rule the D-pad follows on a controller.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityConfig = require(Shared.Config.AbilityConfig)
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local PadGlyph = require(script.Parent.PadGlyph)
local PadItem = require(script.Parent.PadItem)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)

local COLOR = UITheme.Color
local FONT = UITheme.Font
--[[ The pictures' size and colours. Nil means the pad keeps its words: every
     button is built, painted and pressed exactly as it was before it had
     pictures, rather than init throwing on the first button and leaving a
     phone with no pad and Roblox's own jump button back. ]]
local PAD_ICON = UITheme.PadIcon
local TEXT = UITheme.TextSize

--[[
	Where each button sits: UI/TouchLayout's Pad, as offsets from the pad's
	bottom-right corner, because the prompt, the kill feed and the strip under the
	wave clock all have to know where the pad ends. What each one is for, and why
	it is where it is, is here.

	Explicit rather than computed from an index, because the arrangement is a
	THUMB ARC and not a grid. The bottom row is the sweep a right thumb makes
	without the hand moving, and it goes out from the corner in the order things
	are wanted in a hurry: FIRE, JUMP, AIM, RELOAD. The row above it is a stretch:
	SHOVE and CROUCH straight over the two a thumb rests on, and at the far end
	MELEE, which only changes what is in your hands.

	Sixty-four reference pixels is about 8 mm on a phone at the scale floor, which
	is about the smallest target a thumb hits reliably while also being shot at.
	RELOAD is 60, which there is 45 real points for a fingertip of 44
	(TouchLayout). FIRE is 86 and JUMP 80, and nothing else is bigger. The two rows
	are 320 by 160: a third of an iPhone's width and height. The version this
	replaced filled two columns by index and came out 310 tall: half the screen, on
	the side the player is trying to see down.

	── JUMP AND CROUCH ─────────────────────────────────────────────────────────
	JUMP is beside FIRE and nearly as large. Roblox's own jump button is in that
	corner in game after game, so that is where a thumb goes for one. FIRE has the
	corner here, being wanted far more, and JUMP is the next thing to it. It stood
	at the far end of the row for a while, and somebody with it on their screen
	asked for a jump button to be added.

	CROUCH is right over it. At a run it is SLIDE, and a slide and a jump are used
	one out of the other. JUMP is the larger of the two and on the bottom row,
	because one of them has to be hit without looking, and it is that one:
	crouching by accident while trying to clear a rail is a death, and jumping by
	accident is nothing.

	── THE ABILITIES, ON A THIRD ROW, AND ONLY WHEN IT IS EARNED ───────────────
	Above the other two rather than beside them. An ability is on a five minute
	cooldown and is a decision, so it must not sit in the arc a thumb RESTS in — a
	mis-press beside the trigger costs five minutes, which is the most expensive
	accidental tap in the game. The stretch is the point.

	Each is drawn only while its slot actually holds something. A player with no
	abilities gets the pad exactly as it was, which is most players and every new
	one; it grows only for somebody with something to press.

	── AND PING, ON A TABLET ───────────────────────────────────────────────────
	Over USE, at the inside end of the abilities' row. Pointing something out can
	wait the half second a stretch costs, and a thumb that stays down there to
	choose a message is well off the trigger. A phone's row is too short for it,
	so there it shares USE's button: see CONTEXTUAL.

	── AND SPECIAL, WHICH HAS NO PLACE OF ITS OWN ──────────────────────────────
	The verb an ability gives you while it is running: a walrus's fire. It is
	pressed instead of that ability's own button, which has nothing to do until
	the walrus is over but count its clock, so it takes that button's place for as
	long as it lasts and gives it back. See walrusSlot.
]]
local PAD_LAYOUT: { [string]: any } = TouchLayout.Pad
-- The two a hand goes to without looking: drawn heavier and never fully dimmed. See paint.
local PROMINENT: { [string]: boolean } = { Fire = true, Jump = true }

--[[ How much further down the bottom row takes a finger than its other sides do. On a
     phone the ammo counter begins a pixel under it, and a tap there swaps guns: a thumb
     that came down a little low on JUMP put the rifle away. The rest of the counter is
     still a thumb's height. ]]
local REACH_UNDER = 12

--[[
	BUTTON NAMES: the word under the picture, inside the ring.

	On AUTO they are for a player's first rounds and then gone, because pictures are
	what this pad is meant to be. Up to this level is an evening or two. Past it they
	are there for one whole round, once (knowsPad): the pad has been laid out anew, and
	whoever knew the old one has to find JUMP as well. ON keeps them and OFF never has
	them (setNames).
]]
local NAMES_UNTIL_LEVEL = 10
-- In shares of the button: how large the picture is then, where its middle comes, and the word's.
local NAMED = table.freeze({ Scale = 0.46, Y = 0.37, Word = 0.75 })

--[[ The word for a picture, on the buttons whose picture changes: FIRE, AIM, CROUCH
     and the abilities, whose whole names have no room. ]]
local WORDS: { [string]: string } = {
	Shoot = "FIRE",
	Melee = "SWING",
	Throw = "THROW",
	-- An item in a hand that cannot use it just now: the grey button of USE.
	Heal = "USE",
	Pills = "USE",
	Next = "NEXT",
	Back = "BACK",
	Breath = "FLAME",
	Turret = "TURRET",
	Shield = "SHIELD",
	FieldMedic = "MEDIC",
	CryoBlast = "CRYO",
	Airstrike = "STRIKE",
	Walrus = "WALRUS",
	Slide = "SLIDE",
}

--[[ And for the button of doors, friends and things on the floor, by what the prompt says
     a press would do (PromptController's getVerb, or the server's word for a hold that is
     running). Never USE, which is an item's, nor HEAL, which is yourself: a friend's
     medkit is HELP. ]]
local DOES: { [string]: string } = {
	TAKE = "TAKE",
	READ = "READ",
	REVIVE = "REVIVE",
	GIVE = "GIVE",
	["PULL UP"] = "PULL UP",
	PULL = "PULL",
	HEAL = "HELP",
	RESCUE = "RESCUE",
	RESUPPLY = "AMMO",
	NAIL = "NAIL",
	MEND = "MEND",
	["TAKE DOWN"] = "REMOVE",
	POWER = "POWER",
	["POWER ON"] = "POWER",
	THROW = "SWITCH",
	LIGHT = "LIGHT",
	KEYPAD = "OPEN",
	SWITCHES = "OPEN",
	UNLOCK = "OPEN",
	ENTER = "GO IN",
	FIT = "PUT IN",
	CONNECT = "FIX",
	REWIRE = "FIX",
	REPEAT = "REPEAT",
	TUNE = "TUNE",
	START = "START",
	POUR = "POUR",
}
local DOES_SOMETHING = "OPEN"

--[[ The seconds on an ability's button, as large as the ammo reserve: it is read
     in the moment a thumb hovers over it and at no other. ]]
local SECONDS_SIZE = TEXT.Large
local SECONDS_STROKE = 0.35

--[[
	What a press does nothing with, by the state this player is in: the verbs the
	server refuses there (MeleeService, InventoryService, AbilityService,
	BallisticsService) or has taken away (SurvivorService's jump). They go grey. A
	pad of bright buttons that all do nothing is ten questions at the worst moment
	of a round, and what is still lit is the answer: a pistol on the floor, PING
	everywhere, whose wheel says HELP!.
]]
local ON_THE_FLOOR: { [string]: boolean } = {
	Jump = true,
	Crouch = true,
	Melee = true,
	Shove = true,
	Interact = true,
	Heal = true,
	Special = true,
	Ability1 = true,
	Ability2 = true,
}
local HELD_FAST = table.clone(ON_THE_FLOOR)
HELD_FAST.Fire, HELD_FAST.Aim, HELD_FAST.Reload = true, true, true
local USELESS: { [string]: { [string]: boolean } } = {
	[Enums.SurvivorState.Incapacitated] = ON_THE_FLOOR,
	[Enums.SurvivorState.LedgeHanging] = HELD_FAST,
	[Enums.SurvivorState.Pinned] = HELD_FAST,
	[Enums.SurvivorState.Dead] = HELD_FAST,
}
--[[ And on their feet, but with their own guns put away: behind a turret, whose
     trigger FIRE is and whose way out JUMP is, and as a walrus, whose fire is
     SPECIAL. ]]
local IN_A_TURRET: { [string]: boolean } =
	{ Heal = true, Aim = true, Reload = true, Shove = true, Crouch = true }
local AS_A_WALRUS: { [string]: boolean } = { Fire = true, Shove = true }
local NOTHING: { [string]: boolean } = {}

--[[ Verbs whose button only appears when the verb would do something. Interact
     is the only one: a permanent USE button is a permanent hole in the screen
     for something that is relevant for maybe fifteen seconds a round, and the
     button appearing IS the affordance — it says "there is something here"
     better than the prompt does. ]]
--[[
	The context button: the thing's own word (DOES) when there is something to use, and on a phone PING
	otherwise.

	It was that alone, hidden whenever PromptController had no target — on the
	reasoning that a permanent USE button is a permanent hole in the screen for
	something relevant maybe fifteen seconds a round. That reasoning was right and
	the hole was real; the answer is to put something in it rather than to leave
	it empty.

	PING is what goes there, because without it a phone player could not
	communicate AT ALL. The pad is already eight buttons wide on a five-inch
	screen, and typing in Roblox chat mid-horde is not a thing anybody does with
	two thumbs occupied. In a co-op game whose own briefing ends "NOBODY SURVIVES
	ALONE", the mobile half of the server was mute.

	The two never compete: PromptController only reports a verb when the player is
	looking at something they can act on, and in that moment that is unambiguously
	what the button is for. Every other moment it is a callout.

	What that costs is the one thing a phone cannot ping: whatever is close enough
	to use. A tablet has the room for a ninth button, so there PING has a place of
	its own that is always up (TouchLayout.pingApart), and this one is the thing's or
	nothing.
]]
local CONTEXTUAL: { [string]: boolean } = {
	Interact = true,
}

--[[ What the context button becomes on a phone when its primary verb has no
     target, and what to call it. A contextual button with no fallback, which is
     every one of them on a tablet, simply hides. ]]
local CONTEXT_FALLBACK: { [string]: { action: string, label: string } } = {
	Interact = { action = "Ping", label = "PING" },
}

local TouchController = {}

local player = Players.LocalPlayer

--[[
	Verbs whose button stays lit after the finger comes off it.

	Crouch, and only crouch: with TOGGLE CROUCH on it is a tap, so the finger
	leaving the button means nothing about whether the player is crouched. The
	button unlit itself on release and left them crouched with no lit control
	anywhere on screen — on the one platform where the toggle is worth having,
	because holding a virtual button down while also steering and shooting is
	what the setting exists to avoid.

	Painted from the server's own IsCrouching attribute rather than from anything
	this file remembers. That is right in HOLD mode too — the server drops crouch
	by itself whenever the body stops being upright, so a button mirroring the
	finger was already lying every time a player crouch-walked off a ledge.
]]
local LATCHED: { [string]: boolean } = {
	Crouch = true,
	Aim = true,
}
--[[ How long after the finger has left a latched button its press may still be
     answered. After that it was refused, and the button stops looking pressed. ]]
local ANSWER_TIME = 0.5

--[[ How often the button states are re-read. See the note on the connection. ]]
local STATE_INTERVAL = 1 / 15

--[[
	Verbs that a TAP switches on and the next tap switches off, rather than ones
	that follow the finger.

	── AIM, BECAUSE HOLDING IT IS NOT POSSIBLE ─────────────────────────────────
	On a mouse, aim is held: the hand that holds it is not the hand that moves or
	shoots. On a phone the same thumb does all three. Aiming down the sights
	meant pinning a thumb to a 64-pixel circle in the bottom-right corner — which
	is the thumb that also steers the camera — so a mobile player could aim, or
	they could look at what they were aiming at, and not both. The sights were
	effectively unavailable on the platform.

	Crouch is here too, but it arrives by a different road and keeps it: crouch
	is a toggle in the SETTINGS and InputController owns that. This table is only
	about the touch pad, so crouch is not in it — its button already latches
	because the setting makes the verb behave that way underneath.
]]
local TOGGLE: { [string]: boolean } = {
	Aim = true,
}

--[[
	Whether a latched verb is currently ON, asked of whoever actually knows.

	Never of anything this file remembers, and that is the whole design. The
	server drops crouch by itself the moment the body stops being upright, and
	WeaponController drops the sights by itself when the player sprints or goes
	down — neither of them tells the input layer, and neither of them should have
	to. A button mirroring its own last press would be lying within seconds.

	Asking the truth instead makes the button self-heal: it unlights when the
	verb ends for a reason nobody pressed, and the next tap does the right thing
	because it is reading the same answer.
]]
--[[ Which ability slot a pad button drives, or nil. Parsed from the action name
     rather than listed, so a third slot needs a key in InputController and a
     place in TouchLayout.Pad and nothing here. ]]
local function abilitySlotOf(action: string): number?
	local index = string.match(action, "^Ability(%d+)$")
	return if index then tonumber(index) else nil
end

--[[ What an ability slot has to say: the ability in it ("" for none), the whole
     seconds until it may be used, and whether its placement is open. All of it
     AbilityController's, which also takes the press, so there is never a button
     for a slot a press would do nothing on, and never one missing. ]]
local function readAbility(slot: number): (string, number, boolean)
	local abilities = Registry.find("AbilityController")
	if not abilities or typeof(abilities.getReadout) ~= "function" then
		return "", 0, false
	end
	local ok, id, seconds, aiming = pcall(abilities.getReadout, abilities, slot)
	if not ok or typeof(id) ~= "string" then
		return "", 0, false
	end
	return id, if typeof(seconds) == "number" then seconds else 0, aiming == true
end

--[[ Which slot's button is SPECIAL right now: the one holding BECOME WALRUS
     while this player is one, or the first if neither does (a walrus somebody
     was made). Nil for everybody else. Read off the server's own attribute
     rather than from anything local — the same one WalrusController draws its
     panel from, so the button and the panel can never disagree about whether
     you are an animal. ]]
local function walrusSlot(): number?
	if player:GetAttribute(Attributes.Player.IsWalrus) ~= true then
		return nil
	end
	for slot = 1, AbilityConfig.MaxSlots do
		if readAbility(slot) == Enums.Ability.BecomeWalrus then
			return slot
		end
	end
	return 1
end

--[[ Whether FIRE and AIM are the spectate camera's next and back right now.
     Asked of SpectateController, which decides it, rather than worked out
     here from the survivor state: it also weighs whether there is a body to
     play (Versus hands a dead survivor an infected one) and cutscenes. ]]
local function watching(): boolean
	local spectate = Registry.find("SpectateController")
	if not spectate or typeof(spectate.isWatching) ~= "function" then
		return false
	end
	local ok, on = pcall(spectate.isWatching, spectate)
	return ok and on == true
end

--[[ What a yes or no question to SlideController comes to. No without one. ]]
local function askSlide(question: string): boolean
	local slides = Registry.find("SlideController")
	if not slides or typeof(slides[question]) ~= "function" then
		return false
	end
	local ok, yes = pcall(slides[question], slides)
	return ok and yes == true
end

--[[ Whether this player is sliding. Their own game knows it on the frame it begins,
     and the server's word for it comes a round trip later. Looked up in brackets,
     because the attribute comes with the slide and may not be there. ]]
local SLIDING: string? = (Attributes.Player :: any)["IsSliding"]
local function sliding(): boolean
	return askSlide("isSliding") or (SLIDING ~= nil and Attributes.get(player, SLIDING, false) == true)
end

local function latchedState(action: string): boolean
	if action == "Crouch" then
		-- SLIDE is this button too, and stays lit until the slide is over.
		return Attributes.get(player, Attributes.Player.IsCrouching, false) == true or sliding()
	end
	if action == "Aim" then
		local weapon = Registry.find("WeaponController")
		if not weapon or typeof(weapon.isAiming) ~= "function" then
			return false
		end
		local ok, aiming = pcall(weapon.isAiming, weapon)
		return ok and aiming == true
	end
	return false
end
local trove = Trove.new()

local gui: ScreenGui
local root: Frame
local pad: Frame
type PadButton = {
	frame: TextButton,
	stroke: UIStroke,
	label: TextLabel,
	action: string,
	-- Shown only while its verb would do something. See refreshState.
	contextual: boolean,
	-- Drawn heavier, and never fully dimmed. Fire and Jump.
	prominent: boolean,
	-- What the state sweep last painted a LATCHED button, MELEE (lit while the
	-- melee slot is up) or an ability (lit while its placement is open). False
	-- for every other button. See LATCHED.
	lit: boolean,
	-- The touch currently holding this button down. See newButton's InputBegan.
	held: InputObject?,
	-- AIM, switched on by a tap on this button and not yet off again. See TOGGLE.
	tapped: boolean,
	--[[ For a contextual button: the verb it is when its target exists, and that
	     verb's label. `action` swaps between this and CONTEXT_FALLBACK. ]]
	primary: string?,
	primaryLabel: string?,
	-- The picture: its box (nil without UITheme.PadIcon, and the button keeps
	-- its word), the box's size in reference px, every glyph built for this
	-- button by name, the one showing, and the colour it is in.
	icon: Frame?,
	iconPx: number,
	glyphs: { [string]: any },
	glyph: string?,
	ink: Color3,
	-- A press would do nothing: an ability on its clock, FIRE with a defibrillator
	-- up, or anything on USELESS. See paint and setQuiet.
	quiet: boolean,
	-- For an ability's button: its slot, whatever verb it is at the moment, and
	-- its number with the seconds it last said. See setSeconds.
	slot: number?,
	seconds: TextLabel?,
	shownSeconds: number,
	-- Its own word, and what fits it to the button while it is there alone. See
	-- sayName and layNames.
	word: string,
	fits: { Instance },
	-- An item on the button (USE, THROW, HEAL), the drawing of it, and the colors the
	-- button is in for it. Nil on the buttons that never have one. See dressItem.
	item: any,
	look: any,
	-- Its word is there whatever BUTTON NAMES says.
	always: boolean,
	-- When a finger last left a latched button that has not been painted since. See ANSWER_TIME.
	letGo: number?,
	-- Where the finger holding it was when last asked, and whether it has gone
	-- further than a tap does. See takeDrag.
	dragAt: Vector2,
	dragging: boolean,
}

local buttons: { PadButton } = {}

local state = {
	visible = false,
	enabled = true,
	cinematic = false,
	-- Whether either ability's button is up, or HEAL. The kill feed asks: see hasAbilityButton.
	abilities = false,
	-- How many of the abilities' are, which is where HEAL goes on a phone.
	abilityCount = 0,
	-- Whether the words are under the pictures, what SETTINGS says about it, and whether
	-- a whole round has gone by with them. See knowsPad.
	names = true,
	naming = "AUTO",
	roundWithNames = false,
	-- The verb whose button is glowing. See point.
	pointed = nil :: string?,
}

-- ── construction ────────────────────────────────────────────────────────────

--[[ A pressed button fills and brightens rather than moving. A control that
     shifts under the thumb holding it is a control the thumb then has to chase,
     and on a touchscreen there is no cursor to re-find it with. ]]
--[[
	Every button already wears an orange ring — UITheme's BorderBright IS the
	accent — so "make it accent coloured" was not available as a way to pick one
	out. FIRE and JUMP are picked out by WEIGHT instead: a held button's ring, and a
	fill dark enough to stand on a bright sky. JUMP was filled with the accent for a
	while, which was the loudest thing on the screen, for a button used now and then.
]]
local function restingFill(entry): number
	return if entry.prominent then 0.22 else 0.45
end

local function paint(entry, held: boolean)
	--[[ A button a press would do nothing on goes quiet: an ability on its
	     clock, FIRE with a defibrillator up, or most of them for somebody who
	     is down. Ring and picture go grey and the fill darkens under them, so
	     the grey picture still reads against a bright sky instead of melting
	     into it. A finger on it wins: the press is still taken
	     (AbilityController answers an ability on its clock with "Still cooling
	     down."), and the button should look pressed while it is. The quiet
	     colours are UITheme.PadIcon's, so without that table nothing goes
	     quiet. ]]
	local quiet = PAD_ICON ~= nil and entry.quiet == true and not held
	if entry.look and PAD_ICON then
		--[[ An item's: filled, in its own color. One the server would refuse (a medkit at
		     full health) goes dark and keeps its picture and its word, because it is
		     still what the thing in the hand is used with. ]]
		local look = entry.look
		entry.frame.BackgroundTransparency = PAD_ICON.ItemFill
		entry.frame.BackgroundColor3 = if quiet
			then COLOR.Panel:Lerp(look.Fill, 0.45)
			elseif held then look.Fill:Lerp(look.Ring, 0.45)
			else look.Fill
		entry.stroke.Color = if held then look.Lit elseif quiet then PAD_ICON.CoolingRing else look.Ring
		entry.stroke.Thickness = TouchLayout.RingHeld
		return
	end
	if held then
		entry.frame.BackgroundTransparency = 0.1
	elseif quiet then
		entry.frame.BackgroundTransparency = PAD_ICON.CoolingFill
	else
		entry.frame.BackgroundTransparency = restingFill(entry)
	end
	entry.frame.BackgroundColor3 = COLOR.Panel
	entry.stroke.Color = if held
		then COLOR.AccentBright
		elseif quiet then PAD_ICON.CoolingRing
		else COLOR.BorderBright
	entry.stroke.Thickness = if held or entry.prominent then TouchLayout.RingHeld else TouchLayout.RingIdle
	-- The word's own two colours, for a pad with no UITheme.PadIcon.
	local ink = if held then COLOR.AccentBright else COLOR.TextPrimary
	if PAD_ICON then
		--[[ Further down under the seconds, to the ring's own grey: the picture
		     still says which ability, and the number is what is read. ]]
		local cooling = if entry.shownSeconds > 0 then PAD_ICON.CoolingRing else PAD_ICON.Cooling
		ink = if held then PAD_ICON.Held elseif quiet then cooling else PAD_ICON.Idle
	end
	entry.ink = ink
	entry.label.TextColor3 = ink
	local glyph = entry.glyph and entry.glyphs[entry.glyph]
	if glyph then
		glyph:setColor(ink)
	end
end

-- By the button's own name: MELEE shows FIRE's knife, and is not called SWING.
local GOES_BY_PICTURE: { [string]: boolean } = { Fire = true, Aim = true, Crouch = true }

--[[ The word on a button: under the picture while names are on, in its place where
     there is no picture, and otherwise not at all. ]]
local function sayName(entry)
	local pictured = entry.glyph ~= nil and entry.glyphs[entry.glyph] ~= nil
	local named = state.names or entry.always
	entry.label.Visible = entry.look == nil and (not pictured or named)
	if pictured and named then
		local follows = entry.slot ~= nil or GOES_BY_PICTURE[entry.frame.Name]
		entry.label.Text = follows and WORDS[entry.glyph] or entry.word
	end
end

--[[
	Puts glyph `name` on the button, or its word when there is no drawing.

	Every glyph a button has shown is kept, hidden, so FIRE swapping between
	its pictures and the context button between USE and PING is a visibility
	flip rather than a rebuild. A no-op when it is already showing, which is
	what makes it safe to call from the state sweep, and for a button with no
	picture box (no UITheme.PadIcon), which keeps its word.
]]
local function showGlyph(entry, name: string?)
	if entry.glyph == name or not entry.icon then
		return
	end
	local old = entry.glyph and entry.glyphs[entry.glyph]
	if old then
		old:setVisible(false)
	end
	entry.glyph = name
	local glyph = nil
	if name then
		glyph = entry.glyphs[name]
		if not glyph then
			glyph = PadGlyph.build(entry.icon, name, entry.iconPx)
			entry.glyphs[name] = glyph
		end
	end
	if glyph then
		glyph:setColor(entry.ink)
		glyph:setVisible(true)
	end
	sayName(entry)
end

--[[ Makes room on a button for the word under its picture, or gives the picture the
     whole of it back. The word alone is fitted to the button. Under a picture it is as
     large as the ring has room for: somebody who needs it is reading it for the first
     time, on a phone at arm's length and in a fight. ]]
local function layNames(entry)
	local box, word = entry.icon, entry.label
	if not box then
		return
	end
	local on = state.names or entry.always
	local size = if entry.prominent then TEXT.Large else TEXT.Body
	box.Size = if on
		then UDim2.fromScale(NAMED.Scale, NAMED.Scale)
		else UDim2.fromScale(PAD_ICON.Scale, PAD_ICON.Scale)
	box.Position = UDim2.fromScale(0.5, if on then NAMED.Y else 0.5)
	entry.iconPx = entry.frame.Size.X.Offset * box.Size.X.Scale
	for _, glyph in entry.glyphs do
		glyph:setBox(entry.iconPx)
	end
	word.AnchorPoint = Vector2.new(0.5, 0.5)
	word.Position = UDim2.fromScale(0.5, if on then NAMED.Word else 0.5)
	word.Size = if on then UDim2.new(1, 0, 0, size) else UDim2.fromScale(1, 1)
	word.TextScaled = not on
	word.TextSize = size
	for _, fit in entry.fits do
		fit.Parent = if on then nil else word
	end
	if entry.seconds then
		entry.seconds.Size = UDim2.fromScale(1, if on then NAMED.Y * 2 else 1)
	end
end

--[[ Puts an item on a button in the place of its own picture and word, or gives those
     back. `slot` nil for none. ]]
local function dressItem(entry, slot: string?, itemId: string?, word: string?, share: number?)
	local item = entry.item
	if not item then
		return
	end
	item:show(itemId, slot, word)
	if slot then
		item:run(share)
	end
	local look = if slot then PadItem.colors(slot) else nil
	if entry.look ~= look then
		entry.look = look
		if entry.icon then
			entry.icon.Visible = look == nil
		end
		sayName(entry)
		entry.frame.BackgroundColor3 = COLOR.Panel
		paint(entry, entry.held ~= nil or entry.lit)
	end
end

--[[ The seconds over an ability's picture, or none: the card's number on the
     button that has the card's job. White on a button dark enough to read it on
     (UITheme.PadIcon.CoolingFill), over a picture gone to grey, and outlined
     against whatever the world is doing behind both. ]]
local function setSeconds(entry, seconds: number)
	local label = entry.seconds
	if not label or entry.shownSeconds == seconds then
		return
	end
	local turned = (entry.shownSeconds > 0) ~= (seconds > 0)
	entry.shownSeconds = seconds
	label.Text = if seconds > 0 then tostring(seconds) else ""
	label.Visible = seconds > 0
	if turned and not entry.held then
		paint(entry, entry.lit)
	end
end

--[[ One frame of the glow on the button of state.pointed: it fills with the accent and
     empties again, once in a second and a half. Not the look of one that is pressed or
     switched on, whose picture is orange and whose fill is dark. Full and still under
     REDUCE MOTION. Whatever happens to the button repaints it, and this goes on from
     there. ]]
local GLOW_RATE = 4 -- radians a second
local GLOW_FILL = 0.12
local function stepGlow()
	local swell = if UiMotion.isReduced() then 1 else 0.5 + 0.5 * math.sin(os.clock() * GLOW_RATE)
	for _, entry in buttons do
		-- Not on one a press would do nothing with, and a finger has already found it.
		if entry.action == state.pointed and not entry.quiet and not entry.held then
			if entry.look then
				entry.frame.BackgroundColor3 = entry.look.Fill:Lerp(entry.look.Ring, swell * 0.6)
				entry.stroke.Color = entry.look.Ring:Lerp(entry.look.Lit, swell)
				continue
			end
			local rest = restingFill(entry)
			entry.frame.BackgroundColor3 = COLOR.Panel:Lerp(COLOR.AccentDim, swell)
			entry.frame.BackgroundTransparency = rest + (GLOW_FILL - rest) * swell
			entry.stroke.Color = COLOR.BorderBright:Lerp(COLOR.AccentBright, swell)
			entry.stroke.Thickness = TouchLayout.RingHeld
		end
	end
end

--[[ Whether a press would do nothing on this button right now. Repaints only
     when the answer moves, and never under a finger: a held button keeps
     looking pressed and takes the new answer when it is let go, because the
     release repaints it. ]]
local function setQuiet(entry, quiet: boolean)
	if entry.quiet == quiet then
		return
	end
	entry.quiet = quiet
	if not entry.held then
		paint(entry, entry.lit)
	end
end

--[[
	Lets a button's verb go, whoever is asking.

	One place, because a held verb has three ways to end and every one of them
	has to clear the SAME three things — the remembered touch, the server-facing
	action, and the paint. The touch lifting is the ordinary one; the other two
	are a contextual button being taken off screen under a finger, and the whole
	pad being hidden by a menu. Both of those already raised the release; neither
	cleared `held`, so the next InputBegan on that button would have seen it as
	still occupied and refused to press it at all.

	Only the button's own press, though. The same verb can be down on a key or a
	trigger, where this file has no business letting go of it: a tablet's keyboard
	holds USE for a revive, and the pad steps aside for that very key press. The
	server would hear the revive called off with the key still down.
]]
local function releaseEntry(entry, force: boolean?)
	local pressed = entry.held ~= nil
	entry.held = nil
	--[[ A toggled verb does not follow the finger. Lifting off AIM says nothing
	     about whether the player still wants the sights — that is what the next
	     tap is for — so an ordinary release leaves the verb alone.

	     `force` is the pad going AWAY, and that is different in kind: the button
	     that would switch the verb back off is about to stop existing. A player
	     who opens a menu mid-aim and comes back to find the sights still up and
	     nothing on screen saying so is the crouch bug this file already fixed
	     once, wearing the other verb. ]]
	if TOGGLE[entry.action] then
		pressed = force == true and entry.tapped
	end
	if pressed then
		entry.tapped = false
		local input = Registry.find("InputController")
		if input then
			input:raise(entry.action, false)
		end
	end
	--[[ A latched button is left alone: the finger coming off crouch says nothing
	     about whether the player is crouched, and the state sweep owns it.
	     Painting false here and letting the sweep light it again a tick later
	     would be a flicker on every tap. But for one that is grey, which nobody is
	     going to answer.

	     Anything else goes back to what the sweep last said it is, which is
	     unlit for every button but MELEE and the abilities: a finger coming off
	     MELEE with the melee weapon still out leaves it lit. An ability is asked
	     again here, because the press this finger just made may be what opened
	     its placement, and the sweep has not been round since. ]]
	local slot = abilitySlotOf(entry.action)
	if slot then
		entry.lit = select(3, readAbility(slot))
	end
	if LATCHED[entry.action] and not entry.quiet then
		entry.letGo = os.clock()
	else
		paint(entry, entry.lit)
	end
end

-- A glowing button has been pressed, and that is all a glow is for. See point.
local function found(entry)
	if state.pointed == entry.action then
		state.pointed = nil
	end
end

local function newButton(action: string, label: string, size: number, prominent: boolean?): any
	local frame = Instance.new("TextButton")
	frame.Name = action
	frame.AutoButtonColor = false
	frame.Text = ""
	frame.BackgroundColor3 = COLOR.Panel
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromOffset(size, size)
	frame.Parent = pad

	--[[ Round, not square. The rest of this interface is deliberately hard-edged
	     — Left 4 Dead's HUD has no rounded corners anywhere — but a touch control
	     is the one place that rule loses to the hand: a thumb's contact patch is
	     a circle, so a circular target is the shape whose whole area is reachable
	     without looking. Half the button's size is a full circle at any size. ]]
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = TouchLayout.RingIdle
	stroke.Color = COLOR.BorderBright
	stroke.Parent = frame

	-- What takes the finger all round it (TouchLayout.PadReach). A button, because nothing
	-- else keeps a touch from the camera.
	local slot = abilitySlotOf(action)
	local reach: TextButton? = nil
	if not slot and action ~= "Heal" then
		local around = Instance.new("TextButton")
		around.Name = "Reach"
		around.AutoButtonColor = false
		around.Selectable = false
		around.Text = ""
		around.BackgroundTransparency = 1
		local under = if PAD_LAYOUT[action].y == 0 then REACH_UNDER else 0
		around.AnchorPoint = Vector2.new(0.5, 0)
		around.Position = UDim2.new(0.5, 0, 0, -TouchLayout.PadReach)
		around.Size = UDim2.new(1, TouchLayout.PadReach * 2, 1, TouchLayout.PadReach * 2 + under)
		around.Parent = frame
		reach = around
	end

	local text = Instance.new("TextLabel")
	text.Name = "Label"
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = FONT.Heading
	text.TextSize = TEXT.Tiny
	text.TextColor3 = COLOR.TextPrimary
	text.Text = label
	text.TextScaled = true
	text.Parent = frame

	local bounds = Instance.new("UITextSizeConstraint")
	bounds.MaxTextSize = TEXT.Small
	bounds.MinTextSize = TEXT.Tiny
	bounds.Parent = text

	--[[ 10%, not more. At 18% the inner box on a 64px button is 41 wide, and
	     "RELOAD" needs 43 even at the minimum text size — it clipped, because
	     TextScaled will not go below a UITextSizeConstraint's floor and the label
	     does not wrap. The longest label in the pad is what sets this number. ]]
	local padding = Instance.new("UIPadding")
	local inset = UDim.new(0, math.floor(size * 0.10))
	padding.PaddingTop, padding.PaddingBottom = inset, inset
	padding.PaddingLeft, padding.PaddingRight = inset, inset
	padding.Parent = text

	--[[ The picture's box: square, centred, UITheme.PadIcon.Scale of the
	     button. Not Active, like the label it replaces, so a touch anywhere on
	     the circle still lands on the button. None without that table, and
	     the button keeps its word. ]]
	local icon: Frame? = nil
	if PAD_ICON then
		local box = Instance.new("Frame")
		box.Name = "Icon"
		box.BackgroundTransparency = 1
		box.BorderSizePixel = 0
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromScale(0.5, 0.5)
		box.Size = UDim2.fromScale(PAD_ICON.Scale, PAD_ICON.Scale)
		box.Parent = frame
		icon = box
	end

	-- After the picture, so it draws over it. Only an ability's button has one.
	local seconds: TextLabel? = nil
	if slot then
		local count = Instance.new("TextLabel")
		count.Name = "Seconds"
		count.BackgroundTransparency = 1
		count.Size = UDim2.fromScale(1, 1)
		count.Font = FONT.Numeric
		count.TextSize = SECONDS_SIZE
		count.TextColor3 = COLOR.TextPrimary
		count.TextStrokeColor3 = COLOR.Background
		count.TextStrokeTransparency = SECONDS_STROKE
		count.Text = ""
		count.Visible = false
		count.Parent = frame
		seconds = count
	end

	local entry = {
		frame = frame,
		stroke = stroke,
		label = text,
		action = action,
		contextual = false,
		prominent = prominent == true,
		--[[ What the state sweep last painted a LATCHED button, MELEE or an
		     ability, so it writes only when the answer moves. False for every
		     other button. ]]
		lit = false,
		--[[ The touch that is currently holding this button down, or nil. See the
		     note on InputBegan: the finger owns the verb, not the button. ]]
		held = nil :: InputObject?,
		tapped = false,
		icon = icon,
		iconPx = 0, -- layNames
		glyphs = {},
		glyph = nil :: string?,
		ink = COLOR.TextPrimary,
		quiet = false,
		slot = slot,
		seconds = seconds,
		shownSeconds = 0,
		word = label,
		fits = { padding, bounds },
		item = if PAD_ICON and (action == "Fire" or action == "Heal") then PadItem.new(frame, size) else nil,
		look = nil :: any,
		always = false,
		letGo = nil :: number?,
		dragAt = Vector2.zero,
		dragging = false,
	}
	layNames(entry)
	paint(entry, false)
	--[[ An ability button has no picture until the sweep knows what is in its
	     slot; until then it is hidden anyway. ]]
	showGlyph(entry, PadGlyph.forAction(action))

	--[[
		InputBegan on the button rather than Activated. Activated only fires on
		release, which would make holding the trigger impossible: FIRE and AIM are
		held verbs, and a fire button you have to tap once per round is not a fire
		button.

		── THE FINGER OWNS THE VERB, NOT THE BUTTON ────────────────────────────
		The release used to be frame.InputEnded, and that is the bug that made
		mobile unplayable. A GuiObject fires InputEnded when the touch LEAVES ITS
		BOUNDS as well as when the finger lifts — so on a 64-pixel circle under a
		thumb that is also steering, the verb was released every time the contact
		patch drifted a few pixels.

		FIRE survived it: you press it again a third of a second later and never
		notice. A HOLD did not. Reviving a teammate is several seconds of keeping
		one verb down, and every micro-drift cancelled it and sent CancelInteract —
		so a player could stand over a downed teammate with the prompt on screen,
		press USE, and simply never revive them. That is "mobile players can't
		interact", and it was never the button being unreachable.

		So the touch is remembered and released from UserInputService.InputEnded,
		which fires for that exact InputObject when the FINGER actually lifts,
		wherever it has wandered to by then.
	]]
	local function press(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		--[[ And only a finger that came down here. Roblox sends a button the touches
		     that slide over it as well, already on their way (its own jump button
		     asks the same), and two of them do it all the time: a thumb choosing
		     from the message wheel, which crosses whatever is round PING, and a
		     thumb turning the view, which crosses PING. ]]
		if input.UserInputState ~= Enum.UserInputState.Begin then
			return
		end
		--[[ One finger at a time per button. A second touch landing on a button
		     already held would overwrite the InputObject being watched for, and
		     the first finger's lift would then never release the verb. ]]
		if entry.held then
			return
		end
		local input_ = Registry.find("InputController")
		if not input_ then
			return
		end
		entry.letGo = nil
		--[[ entry.action, not the captured `action`: the contextual button changes
		     which verb it is at runtime. See CONTEXTUAL below. ]]
		if TOGGLE[entry.action] then
			--[[
				A tap switches the verb, and which way is decided by what is
				actually true rather than by what was last asked for. See
				latchedState.

				The re-press is not belt and braces. InputController's `down` is
				edge-gated — raise(true) against an input it already believes is
				down returns having done nothing — and the two DO come apart:
				sprinting cancels the sights and being knocked down cancels them,
				neither of which goes anywhere near the input layer. That is
				correct for a mouse, where letting go and pressing again is the
				fix and costs nothing. On a toggle it would be permanent: the
				button would stop aiming for the rest of the round, and no amount
				of tapping would bring it back. Clearing first makes the press an
				edge again.
			]]
			local wasOn = latchedState(entry.action)
			input_:raise(entry.action, false)
			if not wasOn then
				input_:raise(entry.action, true)
			end
			entry.tapped = not wasOn
			--[[ Remembered so the finger lifting still clears the button's own
			     state, and so a second finger cannot land on it mid-press. The
			     verb itself is not released with it — see releaseEntry. ]]
			entry.held = input
			--[[
				Painted to the state the tap just ASKED for, not to the state
				re-read from the verb.

				Re-reading would answer the old value: raise fires its signal
				through Signal, which spawns each handler on its own thread, so
				setAiming has not run by the time raise returns. And waiting for
				the state sweep instead is a fifteenth of a second of a button
				that looks like it ignored a tap.

				`lit` moves with it so the sweep agrees rather than immediately
				repainting, and if the verb was refused — a menu is open, the
				input is muted — the sweep corrects this a tick later from the
				truth.
			]]
			entry.lit = not wasOn
			paint(entry, entry.lit)
			found(entry)
			return
		end
		--[[ Remembered before the verb goes down and not after: whoever answers a
		     verb answers at once, and may ask which finger it was (getTouch). ]]
		entry.held = input
		entry.dragAt, entry.dragging = Vector2.new(input.Position.X, input.Position.Y), false
		if input_:raise(entry.action, true) then
			paint(entry, true)
			found(entry)
		else
			entry.held = nil
		end
	end
	-- One finger may be told to both, and the second time finds the button held.
	trove:connect(frame.InputBegan, press)
	if reach then
		trove:connect(reach.InputBegan, press)
	end

	table.insert(buttons, entry)
	return entry
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Touch"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	--[[ Under the menu and the vote, above the HUD. A button the player can press
	     while a results screen is up would be a button pressed by accident. ]]
	gui.DisplayOrder = UITheme.DisplayOrder.Hud + 2
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	root = ScaleLayer.new(gui, "Scaled")

	--[[ The whole screen, and Active on none of it: a touch between the buttons
	     goes on through to the camera. ]]
	pad = Instance.new("Frame")
	pad.Name = "Pad"
	pad.BackgroundTransparency = 1
	pad.Size = UDim2.fromScale(1, 1)
	pad.Parent = root

	--[[ The keymap says which verbs earn a button; PAD_LAYOUT says where each one
	     goes. A verb marked for touch with no entry in the layout is skipped
	     rather than stacked at the origin — an unplaced button hiding under the
	     fire button is worse than a missing one. SPECIAL is skipped on purpose:
	     it borrows an ability's. ]]
	local input = Registry.find("InputController")
	if not input or typeof(input.getBindings) ~= "function" then
		return
	end

	for _, binding in input:getBindings() do
		local place = binding.touch and PAD_LAYOUT[binding.action]
		if place then
			local entry = newButton(binding.action, binding.touch, place.size, PROMINENT[binding.action])
			entry.frame.AnchorPoint = Vector2.new(1, 1)
			--[[ Hidden until the state sweep says otherwise, a fifteenth of a
			     second from now. The alternative is two dead buttons on screen for
			     the first frame of every round. ]]
			if entry.slot or binding.action == "Heal" then
				entry.frame.Visible = false
			end
			entry.contextual = CONTEXTUAL[binding.action] == true
			if entry.contextual then
				--[[ What this button is when its verb HAS a target. `entry.action`
				     moves between this and the fallback; these two do not. ]]
				entry.primary = binding.action
				entry.primaryLabel = binding.touch
				--[[ A button with a fallback starts on the fallback rather than
				     hidden: there is always something to ping. The first sweep,
				     before anything is drawn, knows whether this is a tablet. ]]
				local fallback = CONTEXT_FALLBACK[binding.action]
				if fallback then
					entry.action = fallback.action
					entry.word = fallback.label
					entry.label.Text = fallback.label
					showGlyph(entry, PadGlyph.forAction(fallback.action))
				else
					entry.frame.Visible = false
				end
			end
		end
	end
end

--[[ Every button in its place on this screen. The pad stands on the ammo panel,
     and on a tall screen on the balance's line over it, and the abilities' row
     comes down on the shortest phones; TouchLayout.button works it out. By the
     button's own name and not its verb, which moves. ]]
local function layoutPad()
	local screen = TouchLayout.now()
	for _, entry in buttons do
		local right, foot = TouchLayout.button(screen, entry.frame.Name, state.abilityCount)
		entry.frame.Position = UDim2.new(1, -right, 1, -foot)
	end
end

-- ── visibility ──────────────────────────────────────────────────────────────

--[[ What a dead player watching a teammate keeps: the camera's two arrows, and
     PING for as long as they have one (see mayPing). JUMP, RELOAD and the rest
     have no body to do anything with, and a phone wants the room for the card
     that says who is being watched. ]]
local function keptWhileWatching(entry): boolean
	return entry.action == "Fire" or entry.action == "Aim" or entry.action == "Ping"
end

--[[ Whether the server takes a ping from this player at all. It does not from
     anybody Spectating: a late joiner, somebody out for good, and in Versus the
     whole of the infected side, who have a body and are in no survivor's
     record. A button that does nothing is worse than none. ]]
local function mayPing(): boolean
	return Attributes.get(player, Attributes.Player.State, "") ~= Enums.SurvivorState.Spectating
end

--[[ Shows or hides a button. Released on the way out: a finger still down on one
     that vanishes never delivers its InputEnded, and the verb would stay held
     for the rest of the round. ]]
local function setShown(entry, shown: boolean)
	if entry.frame.Visible == shown then
		return
	end
	if not shown then
		releaseEntry(entry)
	end
	entry.frame.Visible = shown
end

--[[ The item in the player's hands that the trigger would spend, or nil for a gun, a
     knife, a slot with nothing in it and the defibrillator, which is used on somebody. ]]
local ITEM_IN: { [string]: string } = {
	[Enums.Slot.Health] = Attributes.Loadout.HealthItemId,
	[Enums.Slot.Pills] = Attributes.Loadout.PillItemId,
	[Enums.Slot.Throwable] = Attributes.Loadout.ThrowableId,
}
local function heldItem(slot: string): string?
	local from = ITEM_IN[slot]
	local itemId = if from then Attributes.get(player, from, "") else ""
	return if itemId ~= "" and itemId ~= Enums.HealthItem.Defibrillator then itemId else nil
end

--[[
	Shows the contextual buttons only while their verb would do something, and
	PING's own on a tablet, for whoever may ping.

	Polled from a RenderStepped rather than pushed, because what it is asking —
	"does PromptController have a target right now" — is itself recomputed every
	frame from a raycast, and an event for it would be an event that fires every
	frame. The work is one method call and a boolean compare unless the answer
	changed.

	The button appearing is the affordance. It says "there is something here"
	more directly than the prompt text does, and a USE button that is on screen
	permanently is a permanent hole in the view for something relevant maybe
	fifteen seconds a round.
]]
local function refreshState()
	if not gui or not gui.Enabled then
		return
	end
	local prompt = Registry.find("PromptController")
	local live, does = false, ""
	if prompt and typeof(prompt.getVerb) == "function" then
		local ok, verb = pcall(prompt.getVerb, prompt)
		live = ok and typeof(verb) == "string" and verb ~= ""
		does = if live then DOES[string.upper(verb)] or DOES_SOMETHING else ""
	end

	--[[ Read once a sweep, not once a button: the slot in your hands decides
	     FIRE's picture and MELEE's light, watching a teammate turns FIRE and
	     AIM into the camera's arrows and puts the rest away, and being a walrus
	     turns one ability's button into its fire. ]]
	local activeSlot = Attributes.get(player, Attributes.Loadout.ActiveSlot, "")
	local inHand = heldItem(activeSlot)
	local spectating = watching()
	local breathing = walrusSlot()
	local pinging = mayPing()
	local pingApart = TouchLayout.pingApart(TouchLayout.now())
	local anyAbility, abilityCount = false, 0
	--[[ The defibrillator rides the health slot like the medkit, and the
	     trigger cannot use it: InventoryService refuses it on that path,
	     because a defib is used ON somebody, through USE on their body. So
	     FIRE keeps the cross and goes quiet rather than promising a heal. ]]
	local inertTrigger = activeSlot == Enums.Slot.Health
		and Attributes.get(player, Attributes.Loadout.HealthItemId, "") == Enums.HealthItem.Defibrillator

	-- What a press on CROUCH would be, or what it has just been.
	local slides = askSlide("canSlide") or sliding()

	-- In a turret's seat JUMP is the way out, and nothing else on the screen says so.
	local seated = Attributes.get(player, Attributes.Player.ManningTurret, false) == true
	local useless = USELESS[Attributes.get(player, Attributes.Player.State, "")]
		or (seated and IN_A_TURRET)
		or (breathing and AS_A_WALRUS)
		or NOTHING

	--[[ A medkit on oneself, if one is running: the button that began it is STOP until it
	     is over. With the kit in the hands that is the big one, else it is HEAL. ]]
	local uses = Registry.find("ItemUse")
	local healing: number? = nil
	local offerSlot, offerId = nil :: string?, ""
	if uses then
		local kind, gone, whole = uses:getUse()
		healing = if kind == "Self" then gone / whole else nil
		offerSlot, offerId = uses:getOffer()
	end

	-- A zombie player of VERSUS has a body and no gun: which of these does anything is PlayedInfected's to say.
	local played = Registry.find("PlayedInfected")
	local jumps = if played then played:getVerb() else ""

	for _, entry in buttons do
		--[[
			A held touch whose InputObject has already finished.

			The backstop to the UserInputService watcher, and it is worth having
			because the failure it covers is the worst one this file can produce: a
			verb held forever. The watcher covers the finger lifting; this covers a
			touch that ends without one arriving — the GUI being torn down under
			it, or the OS taking the input away mid-press.

			Roblox marks the InputObject itself once it is done, so this is one
			property read per held button, fifteen times a second, and it turns
			"stuck for the rest of the round" into "stuck for one tick".
		]]
		local held = entry.held
		if
			held
			and (
				held.UserInputState == Enum.UserInputState.End
				or held.UserInputState == Enum.UserInputState.Cancel
			)
		then
			releaseEntry(entry)
		end

		--[[ The context button's verb, before whether it shows. With a fallback
		     it is never hidden for want of a target: it swaps verb instead. See
		     CONTEXT_FALLBACK.

		     Never under a finger that is on PING, though. It may have the message
		     wheel open (UI/CalloutController), and walking past a medkit would
		     let go of it for them, half chosen. ]]
		local fallback = if entry.contextual
				and pinging
				and not pingApart
			then CONTEXT_FALLBACK[entry.primary or entry.action]
			else nil
		if entry.contextual then
			if live and entry.primaryLabel ~= does then
				entry.primaryLabel = does
				if entry.action == entry.primary then
					entry.word = does
					sayName(entry)
				end
			end
			local other = if live then nil else fallback
			local verb = if other then other.action else entry.primary
			if entry.action ~= verb and not (entry.held and entry.action == "Ping") then
				--[[ Let go of the OLD verb before becoming the new one. A finger
				     down on USE at the instant the target goes out of range would
				     otherwise leave Interact held for the rest of the round, and
				     the release would be sent for Ping instead. ]]
				releaseEntry(entry)
				entry.action = verb
				entry.word = if other then other.label else entry.primaryLabel
				entry.label.Text = entry.word
				-- What it would do changes with what is in front of you, so there the word is no crutch.
				entry.always = other == nil
				layNames(entry)
				showGlyph(entry, PadGlyph.forAction(verb))
			end
		end

		--[[ An ability button exists only while its slot holds something — see
		     PAD_LAYOUT — and says everything there is to say about it: its
		     picture, its seconds and its light. All re-read every sweep, so a
		     loadout change between rounds, a cooldown the server cut short or a
		     placement cancelled with the X shows up on the next one. While the
		     player is a walrus one of them is SPECIAL instead, which is a
		     different verb on the same button, so the old one is let go first. ]]
		local slot = entry.slot
		if slot then
			local special = slot == breathing
			local verb = if special then "Special" else entry.frame.Name
			if entry.action ~= verb then
				releaseEntry(entry)
				entry.action = verb
			end
			local ability, seconds, aiming = readAbility(slot)
			local wanted = (special or ability ~= "") and not spectating
			setShown(entry, wanted)
			anyAbility = anyAbility or wanted
			abilityCount += if wanted then 1 else 0
			if wanted then
				showGlyph(entry, if special then PadGlyph.forAction(verb) else PadGlyph.forAbility(ability))
				setSeconds(entry, if special then 0 else seconds)
				setQuiet(entry, (not special and seconds > 0) or useless[verb] == true)
				local lit = aiming and not special
				if entry.lit ~= lit then
					entry.lit = lit
					if not entry.held then
						paint(entry, lit)
					end
				end
			end
		elseif entry.action == "Heal" then
			--[[ Not with an item in the hands, when the big button is that item's, nor in a
			     friend's revive, when both hands are theirs. One that is running stays. ]]
			local shown = if healing and not inHand
				then Enums.Slot.Health
				elseif
					inHand
					or spectating
					or useless.Heal
					or (prompt and typeof(prompt.isHolding) == "function" and prompt:isHolding())
				then nil
				else offerSlot
			if shown then
				local itemId = if healing then Enums.HealthItem.Medkit else offerId
				dressItem(entry, shown, itemId, if healing then "STOP" else "HEAL", healing)
			end
			setShown(entry, shown ~= nil)
			anyAbility = anyAbility or shown ~= nil
		else
			local wanted = not spectating or keptWhileWatching(entry)
			if entry.contextual and not fallback then
				wanted = wanted and live
			elseif entry.frame.Name == "Ping" then
				wanted = wanted and pinging and pingApart
			end
			setShown(entry, wanted)
		end
		local theirs = if played then played:padHas(entry.action) else nil
		if theirs ~= nil then
			setShown(entry, theirs)
		end

		--[[ Dead and watching a teammate, FIRE and AIM are the spectate
		     camera's next and back (SpectateController), and each shows an
		     arrow, which the spectate card's hint names. Otherwise FIRE spends
		     whatever is in your hands (docs/CONTROLS.md), so its picture says
		     what that will be: shoot or swing, and with an item up it is that item's
		     button and no FIRE at all (dressItem). ]]
		local idle = false
		local arrow = if spectating then PadGlyph.forWatching(entry.action) else nil
		if arrow then
			showGlyph(entry, arrow)
		elseif entry.action == "Fire" then
			-- Behind a turret the trigger is the turret's, whatever is in the hands.
			showGlyph(entry, PadGlyph.forFireSlot(if seated then nil else activeSlot))
		end
		if entry.action == "Fire" then
			--[[ Not for a dead player, whose FIRE is an arrow, nor where a press would be
			     nobody's (USELESS): there it is the grey picture of what is in the hand. ]]
			local item = if spectating or useless.Fire or seated then nil else inHand
			local running = if activeSlot == Enums.Slot.Health then healing else nil
			dressItem(
				entry,
				if item then activeSlot else nil,
				item,
				-- What it does: nobody throws Wally.
				if running
					then "STOP"
					elseif item == Enums.Throwable.Wally then "SET DOWN"
					elseif activeSlot == Enums.Slot.Throwable then "THROW"
					else "USE",
				running
			)
			idle = item ~= nil and running == nil and uses ~= nil and not uses:would(activeSlot)
		elseif entry.action == "Aim" and not arrow then
			showGlyph(entry, PadGlyph.forAction(entry.action))
		end
		if not slot then
			-- Held, with nobody left to come: tapped fast enough SHOVE is the way out (PromptController).
			local tearsFree = entry.action == "Shove"
				and Attributes.get(player, Attributes.Player.TearFree, 0) > 0
			local inert = if entry.action == "Jump" and seated
				then false -- pinned in the seat it still lets go of it
				elseif tearsFree then false
				else useless[entry.action] == true or (entry.action == "Fire" and (inertTrigger or idle))
			setQuiet(entry, inert and not spectating)
		end
		if entry.action == "Crouch" then
			showGlyph(entry, if slides then "Slide" else PadGlyph.forAction(entry.action))
		elseif entry.action == "Jump" and state.names then
			local word = if seated then "GET OUT" elseif jumps ~= "" then jumps else entry.word
			if entry.label.Text ~= word then
				entry.label.Text = word
			end
		end

		--[[ MELEE is a switch, not a swing (InputController's Action.Melee): it
		     takes the melee weapon out, and the next press puts it away. So it
		     is lit while the melee slot is up, the way AIM is lit while aiming,
		     and its knife reads apart from the one FIRE shows then. From the
		     slot attribute rather than the press, like crouch: a refused switch,
		     or one made from the hotbar, still shows the truth. ]]
		if entry.action == "Melee" then
			local out = activeSlot == Enums.Slot.Melee
			if entry.lit ~= out then
				entry.lit = out
				if not entry.held then
					paint(entry, out)
				end
			end
		end

		--[[ Crouch, painted from the server's own answer rather than from the
		     finger. See LATCHED. ]]
		if LATCHED[entry.action] then
			local lit = latchedState(entry.action)
			-- A press the server refused has no answer to wait for: see releaseEntry.
			local late = entry.letGo ~= nil and os.clock() - entry.letGo > ANSWER_TIME
			if entry.lit ~= lit or late then
				entry.lit = lit
				entry.letGo = nil
				paint(entry, lit)
			end
		end
	end

	if abilityCount ~= state.abilityCount then
		state.abilityCount = abilityCount
		layoutPad()
	end

	--[[ The kill feed runs down to the top of the pad, which is a row higher
	     while there is an ability on it, or HEAL. Told rather than left to ask, because a
	     row already on screen has to go now. ]]
	if anyAbility ~= state.abilities then
		state.abilities = anyAbility
		local hud = Registry.find("HudController")
		if hud and typeof(hud.refitKillFeed) == "function" then
			pcall(hud.refitKillFeed, hud)
		end
	end
end

--[[ Whether this player has had a whole round on this pad with its words. It is written
     down with what the tutorial has taught them, and so once for good; where nothing
     keeps such a list (SettingsController's marks), it holds for as long as they stay. ]]
local TAUGHT, PAD_MARK = "taught", "pad"
local function knowsPad(): boolean
	local settings = Registry.find("SettingsController")
	if settings and typeof(settings.getMarks) == "function" then
		local ok, marks = pcall(settings.getMarks, settings, TAUGHT)
		if ok and typeof(marks) == "table" then
			return marks[PAD_MARK] == true
		end
	end
	return state.roundWithNames
end

--[[ Asked as the pad comes up, so the words are never taken away in the middle of a
     fight: a level is won as a round ends, and the menu is over the pad by then. ]]
local function refreshNames()
	local learning = Attributes.get(player, Attributes.Player.Level, 1) < NAMES_UNTIL_LEVEL or not knowsPad()
	local wanted = if state.naming == "AUTO" then learning else state.naming == "ON"
	if state.names == wanted then
		return
	end
	state.names = wanted
	for _, entry in buttons do
		layNames(entry)
		sayName(entry)
	end
end

local function refresh()
	if not gui then
		return
	end
	local input = Registry.find("InputController")
	local touch = input and typeof(input.isTouchScheme) == "function" and input:isTouchScheme()
	state.visible = touch == true

	local was = gui.Enabled
	gui.Enabled = state.visible and state.enabled and not state.cinematic
	if not gui.Enabled then
		--[[ Only on the way out. This runs whenever the screen or the input may have
		     changed (TouchLayout.onChanged), and on a computer or a console that is
		     often and the pad is never up: a window dragged wider, or Roblox's own
		     top bar making room for something, as it did for its health bar at the
		     first hit. There is nothing of the pad's to let go of then. ]]
		if not was then
			return
		end
		--[[ A pad that vanishes mid-press leaves the verb held forever, because
		     the button that would have raised the release is gone. Everything it
		     is holding is let go on the way out. ]]
		for _, entry in buttons do
			releaseEntry(entry, true)
			--[[ Cleared with the paint, or the state sweep would compare against a
			     lit it no longer matches and decline to light crouch again when the
			     pad comes back. ]]
			entry.lit = false
			paint(entry, false)
		end
		return
	end
	--[[ And back with the truth on it: a pad that comes up in the middle of a
	     round, because a tablet's keyboard was put down, shows its abilities and
	     their seconds on the frame the cards go rather than on the next sweep. ]]
	refreshNames()
	layoutPad()
	refreshState()
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ Hidden while a menu, a vote or a results card owns the screen. Mirrors the
     HUD's own two switches so the pad and the HUD are never half-present. ]]
function TouchController:setVisible(value: boolean)
	state.enabled = value
	refresh()
end

--[[ BUTTON NAMES in SETTINGS: AUTO, ON or OFF. See NAMES_UNTIL_LEVEL. ]]
function TouchController:setNames(mode: string)
	state.naming = mode
	refreshNames()
end

--[[
	Makes one verb's button glow until it is pressed, for whoever is showing a player
	round: point("Jump"), and point(nil) to stop. One at a time.

	By the verb and not by the place, so PING on a phone glows only while the button it
	shares with USE is PING. One that is not on the screen, or that a press would do
	nothing on, glows from the moment it is there and it would.
]]
function TouchController:point(action: string?)
	local before = state.pointed
	state.pointed = action
	for _, entry in buttons do
		if before ~= action and entry.action == before then
			paint(entry, entry.lit or entry.held ~= nil)
		end
	end
end

--[[ And while a film or the card that ends a round has it. That is the whole
     screen, on every device, so what is held is let go of whatever holds it: a
     mouse button still down went on firing behind YOU HELD OUT. Let go of once,
     not switched off: under the card a new press works. The menus and the film
     do switch the controls off, and that lets go of them as well
     (InputController's setEnabled). ]]
function TouchController:setCinematic(value: boolean)
	local input = if value and not state.cinematic then Registry.find("InputController") else nil
	if input then
		for _, entry in buttons do
			input:raise(entry.action, false)
		end
	end
	state.cinematic = value
	refresh()
end

--[[
	Takes Roblox's own jump button off the screen.

	The thumbstick is deliberately LEFT ALONE: Roblox's handles multitouch and
	dead zones better than a reimplementation would, and it lives bottom-left
	where nothing here goes.

	The jump button is a different story. Roblox draws it in the bottom-RIGHT,
	which is exactly where this pad anchors — AnchorPoint (1, 1) against the
	bottom-right corner — so the player got two jump affordances, one of them
	sitting on the trigger. Two comments in this codebase used to describe this,
	in two files, saying OPPOSITE things: InputController claimed "TouchController
	hides Roblox's", and this function claimed the pad "is careful to stay out of"
	that corner. Neither was true. The pad is in that corner and nothing hid
	anything.

	── WHY IT IS NOT A SINGLE Visible = false ──────────────────────────────────
	Three things fight it, and all three are normal:

	  * the TouchGui does not exist yet when this runs on a fresh join;
	  * Roblox rebuilds it when the character respawns;
	  * its own TouchJump module sets Visible back to true whenever the humanoid
	    becomes able to jump, which is every landing.

	So it is a sweep, a watch for it being added, and a guard on the property
	itself. The guard costs nothing when nobody is writing to it — it fires only
	on a change, and the only writer is a module that touches it on state
	transitions.

	Every lookup is FindFirstChild against names that belong to Roblox rather
	than to us. If they ever rename these, this quietly does nothing, which is
	the correct failure: a duplicate jump button is a blemish, and an error
	thrown from start() would take the whole touch HUD down with it.
]]
local function suppressRobloxJump()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end

	--[[ One guard at a time. Roblox rebuilds the TouchGui on every respawn, and
	     a fresh connection per rebuild would leave the trove holding one dead
	     connection per death for the length of the round. Bounded rather than
	     large, but there is no reason to hold any: only the CURRENT button can
	     be shown, so only the current one needs watching. ]]
	local guard: RBXScriptConnection? = nil
	trove:add(function()
		if guard then
			guard:Disconnect()
			guard = nil
		end
	end)

	local function hide(button: Instance)
		if not button:IsA("GuiObject") then
			return
		end
		if guard then
			guard:Disconnect()
		end
		button.Visible = false
		guard = button:GetPropertyChangedSignal("Visible"):Connect(function()
			if button.Visible then
				button.Visible = false
			end
		end)
	end

	local function consider(instance: Instance)
		if instance.Name ~= "JumpButton" then
			return
		end
		--[[ Scoped to Roblox's TouchGui rather than hiding anything anywhere
		     called JumpButton, so a button of ours by that name is never eaten. ]]
		local ancestor = instance.Parent
		while ancestor and ancestor ~= playerGui do
			if ancestor.Name == "TouchGui" then
				hide(instance)
				return
			end
			ancestor = ancestor.Parent
		end
	end

	for _, descendant in playerGui:GetDescendants() do
		consider(descendant)
	end
	trove:connect(playerGui.DescendantAdded, consider)
end

function TouchController:isShowing(): boolean
	return gui ~= nil and gui.Enabled
end

--[[ The finger holding a verb's button down, or nil when none is. The message
     wheel reads where it has got to: on the pad, the thumb that opened the wheel
     is the one that chooses from it (UI/CalloutController). ]]
function TouchController:getTouch(action: string): InputObject?
	for _, entry in buttons do
		if entry.held and entry.action == action then
			return entry.held
		end
	end
	return nil
end

--[[
	How far the thumbs on FIRE, JUMP and CROUCH have gone since this was last asked, in
	points: across, and down.

	Those three are held, and by the thumb that turns the view, but Roblox's camera
	never sees it there because the button took its touch. So holding the trigger was
	standing still: a player could shoot or turn, and not both. CameraController asks
	this once a frame and turns the view by it. The first few points count for nothing,
	or every tap of the trigger would nudge the aim.
]]
local DRAGS: { [string]: boolean } = { Fire = true, Jump = true, Crouch = true }
local DRAG_SLACK = 6
function TouchController:takeDrag(): (number, number)
	local moved = Vector2.zero
	for _, entry in buttons do
		local touch = entry.held
		if touch and DRAGS[entry.action] then
			local at = Vector2.new(touch.Position.X, touch.Position.Y)
			local gone = at - entry.dragAt
			if not entry.dragging and gone.Magnitude > DRAG_SLACK then
				entry.dragging = true
				gone -= gone.Unit * DRAG_SLACK
			end
			if entry.dragging then
				entry.dragAt = at
				moved += gone
			end
		end
	end
	return moved.X, moved.Y
end

--[[ Whether either ability's button is up, which is what decides how far down
     the kill feed may come on a short screen (HudController's feedLimit). ]]
function TouchController:hasAbilityButton(): boolean
	return state.abilities
end

function TouchController:init()
	build()
end

function TouchController:start()
	-- The screen turning or another input picked up; both move the pad or take it away.
	trove:add(TouchLayout.onChanged(refresh))

	--[[ The finger lifting anywhere on the screen, which is the only thing that
	     genuinely ends a held touch verb. Matched by InputObject identity, so a
	     second finger elsewhere on the pad releases only its own button. See the
	     note on InputBegan for why the button's own InputEnded cannot be used. ]]
	trove:connect(UserInputService.InputEnded, function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		for _, entry in buttons do
			if entry.held == input then
				releaseEntry(entry)
			end
		end
	end)
	-- And no finger outlives the app going away, though its lift may never be told. A button
	-- still holding one takes no other press.
	trove:connect(UserInputService.WindowFocusReleased, function()
		for _, entry in buttons do
			if entry.held then
				releaseEntry(entry)
			end
		end
	end)

	-- The level comes with the profile, which can be after the pad is up. A later one waits
	-- for the pad to come up again (refreshNames).
	local levelKnown = player:GetAttribute(Attributes.Player.Level) ~= nil
	trove:connect(player:GetAttributeChangedSignal(Attributes.Player.Level), function()
		if not levelKnown then
			levelKnown = true
			refreshNames()
		end
	end)

	-- From its start to its end, with a thumb on the pad and the words on it: see knowsPad.
	local wholeRound = false
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		local round = Workspace:GetAttribute(Attributes.Game.RoundState)
		if round == Enums.RoundState.Starting then
			wholeRound = true
		elseif round == Enums.RoundState.Victory or round == Enums.RoundState.TeamWipe then
			if wholeRound and state.visible and state.names then
				state.roundWithNames = true
				local settings = Registry.find("SettingsController")
				if settings and typeof(settings.addMark) == "function" then
					pcall(settings.addMark, settings, TAUGHT, PAD_MARK)
				end
			end
			wholeRound = false
		end
	end)

	-- Roblox's own goes only where ours has taken its place: two jump buttons are a blemish, and
	-- none is a player who cannot jump.
	for _, entry in buttons do
		if entry.frame.Name == "Jump" then
			suppressRobloxJump()
			break
		end
	end

	--[[
		Polled, but not every frame.

		What it asks changes far slower than the screen redraws: PromptController
		recomputes its target on a 0.1s scan, and crouch is a server attribute that
		moves when a thumb does. Sixty times a second was six wasted passes out of
		seven — each one a Registry lookup and a pcall — on the one platform in the
		game with a battery and a thermal limit.

		Fifteen is under a frame and a half of latency on a button appearing, which
		nobody can see, and it is still four times faster than the data behind it
		actually changes.
	]]
	local sinceState = 0
	trove:connect(RunService.RenderStepped, function(dt: number)
		if state.pointed then
			stepGlow()
		end
		sinceState += dt
		if sinceState < STATE_INTERVAL then
			return
		end
		sinceState = 0
		--[[ The pad is where it should be, whatever else has switched it off or on.
		     Only this file writes Enabled, so nothing else would ever put it back,
		     and with Roblox's own jump button hidden a player without the pad cannot
		     jump, or shoot, or anything. ]]
		if gui and gui.Enabled ~= (state.visible and state.enabled and not state.cinematic) then
			refresh()
		end
		refreshState()
	end)

	refresh()
end

function TouchController:destroy()
	trove:destroy()
	table.clear(buttons)
end

Registry.register("TouchController", TouchController)

return TouchController
