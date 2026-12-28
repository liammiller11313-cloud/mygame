--!strict
--[[
	LessonConfig — the game's tips and its HOW TO PLAY page, in words.

	A tip is not a page to read. It is one line that comes up at the moment the thing is
	needed, goes the moment the player has done it, and never comes back. Somebody who does
	the thing without being told never sees its tip at all. WHEN each one is due, and what
	counts as having done it, is UI/LessonController's; what it says is here.

	── THE WORDS ───────────────────────────────────────────────────────────────
	At most three on the first line and one short sentence under it, in capitals like the
	rest of the HUD. The first line says WHAT, the second WHY, WHERE or HOW. A thing goes by
	the name it has on the touch pad, in SETTINGS and in the prompt: SHOVE, CROUCH, USE.

	No key and no button is ever named here. `action` is a verb of InputController's, and
	what is drawn for it is read off the keymap as it is at that moment.
]]

local LessonConfig = {}

LessonConfig.Hold = 9 -- seconds a tip stays if nothing is done about it...
LessonConfig.HoldRead = 6 -- ...and one that only has to be read
LessonConfig.Read = 2.5 -- up this long, it has been read
LessonConfig.Again = 45 -- before the same one may come back
LessonConfig.Tries = 3 -- and after this many it is left alone for good
LessonConfig.Gap = 2.5 -- between two tips...
LessonConfig.GapUrgent = 0.3 -- ...or when the next is more pressing than the last
LessonConfig.DoneHold = 0.9 -- how long the tick stands

--[[ A tip gives way to one that ranks more than this above it. Danger is in the eighties
     and nineties, a light tower's puzzle under all of it, so nobody is ever shown pictures
     of a fuse with a Hunter in the air. ]]
LessonConfig.GivesWay = 10

export type Way = {
	say: string?,
	why: string?,
	action: string?,
	instead: string?, -- the verb to ask for when that one has no key
	cap: string?, -- words in the key's place, for what no verb is bound to: the keys that walk
	picture: string?, -- a PadGlyph there instead
}

export type Lesson = {
	id: string, -- and its mark in SettingsConfig's "taught"
	rank: number, -- higher goes first
	say: string, -- %s here or in `why` is a teammate, an item, or HOLD and the like
	why: string?,
	action: string?, -- the verb whose key or button is drawn, and whose button glows on the pad
	instead: string?,
	cap: string?,
	picture: string?,
	on: { [string]: Way }?, -- what is different with one way of playing
	schemes: { string }?, -- the only ways of playing it is for; without it, all of them
	alone: string?, -- the second line for somebody with no teammate
	threat: boolean?, -- a warning, in red
	read: boolean?, -- there is nothing to do about it: read is done
	strip: { { string } }?, -- pictures with a word each, in place of all of the above
}

local LESSONS: { Lesson } = {
	-- ── hands ───────────────────────────────────────────────────────────────
	{
		id = "move",
		rank = 90,
		say = "WALK",
		cap = "W A S D",
		on = {
			Touch = { why = "SLIDE YOUR LEFT THUMB", picture = "ThumbLeft" },
			Gamepad = { why = "WITH THE LEFT STICK", picture = "ThumbLeft" },
		},
	},
	{
		id = "look",
		rank = 89,
		say = "LOOK AROUND",
		schemes = { "Touch", "Gamepad" },
		on = {
			Touch = { why = "SLIDE YOUR RIGHT THUMB", picture = "ThumbRight" },
			Gamepad = { why = "WITH THE RIGHT STICK", picture = "ThumbRight" },
		},
	},
	-- A touch screen always runs, so it has no button for it.
	{
		id = "sprint",
		rank = 60,
		say = "%s TO RUN",
		action = "Sprint",
		schemes = { "Desktop", "Gamepad" },
	},
	{
		id = "slide",
		rank = 58,
		say = "SLIDE",
		why = "CROUCH WHILE YOU RUN",
		action = "Crouch",
		on = { Touch = { why = "TAP IT WHILE YOU RUN", picture = "Slide" } },
	},
	{ id = "shoot", rank = 80, say = "%s TO SHOOT", why = "AIM FOR THE HEAD", action = "Fire" },
	{
		id = "shove",
		rank = 78,
		say = "SHOVE THEM BACK",
		why = "WHEN THEY GET TOO CLOSE",
		action = "Shove",
	},
	{
		id = "swap",
		rank = 77,
		say = "CHANGE YOUR GUN",
		why = "THIS ONE IS EMPTY",
		on = {
			Touch = { why = "TAP THE NUMBER UNDER FIRE", picture = "Swap" },
			Gamepad = { action = "NextWeapon", instead = "CycleWeapon" },
		},
	},
	{ id = "reload", rank = 70, say = "RELOAD", why = "YOUR GUN IS NEARLY EMPTY", action = "Reload" },
	{
		id = "turret",
		rank = 60,
		say = "GET OUT",
		why = "WHEN YOU WANT TO LEAVE THE TURRET",
		action = "Jump",
	},

	-- ── staying alive ───────────────────────────────────────────────────────
	{
		id = "heal",
		rank = 72,
		say = "HEAL YOURSELF",
		why = "IT TAKES A FEW SECONDS",
		action = "UseItem",
		on = {
			Touch = { why = "TAP HEAL", action = "Heal" },
			Gamepad = { why = "PRESS IT TWICE", action = "Slot4" },
		},
	},
	{
		id = "pills",
		rank = 71,
		say = "TAKE YOUR %s",
		why = "MORE HEALTH FOR A WHILE",
		action = "UseItem",
		on = {
			Touch = { why = "TAP HEAL", action = "Heal" },
			Gamepad = { why = "PRESS IT TWICE", action = "Slot5" },
		},
	},
	{
		id = "revive",
		rank = 95,
		say = "HELP %s UP",
		why = "STAND OVER THEM AND HOLD",
		action = "Interact",
	},
	{
		id = "free",
		rank = 98,
		say = "HELP %s",
		why = "SHOVE IT OFF THEM, OR SHOOT IT",
		action = "Shove",
	},
	{
		id = "down",
		rank = 99,
		say = "KEEP SHOOTING",
		why = "A TEAMMATE CAN HELP YOU UP",
		action = "Fire",
	},
	{
		id = "held",
		rank = 99,
		say = "HOLD ON",
		why = "A TEAMMATE HAS TO GET IT OFF YOU",
		threat = true,
		read = true,
	},
	{ id = "ammo", rank = 50, say = "GET MORE AMMO", why = "FROM AN AMMO CRATE", picture = "Shoot" },
	{
		id = "throw",
		rank = 55,
		say = "THROW IT",
		why = "YOUR %s, AT A CROWD LIKE THIS",
		action = "Throw",
		on = {
			Touch = { why = "TAP YOUR %s, THEN THROW", picture = "Throw" },
			Gamepad = { why = "PRESS IT, THEN FIRE", action = "Slot3" },
		},
	},
	-- Wally is in the throwable slot, and THROW does not throw him.
	{
		id = "wally",
		rank = 57,
		say = "KEEP WALLY SAFE",
		why = "THIS SETS HIM DOWN",
		action = "Throw",
		read = true,
		on = {
			Touch = { why = "TAP HIM, THEN SET DOWN", picture = "Throw" },
			Gamepad = { why = "PRESS IT, THEN FIRE, TO SET HIM DOWN", action = "Slot3" },
		},
	},
	{
		id = "boards",
		rank = 45,
		say = "NAIL BOARDS UP",
		why = "STAND IN FRONT OF A DOORWAY",
		action = "Interact",
	},
	-- What he is good for besides, to somebody with nobody else (WallyConfig.Alone).
	{
		id = "wallyalone",
		rank = 58,
		say = "WALLY GETS YOU UP",
		why = "IF YOU GO DOWN ALONE. KEEP HIM SAFE.",
		read = true,
	},
	{ id = "ping", rank = 20, say = "POINT THINGS OUT", why = "YOUR TEAM SEES THE MARK", action = "Ping" },

	-- ── a light tower's puzzle, in pictures, the first time each kind is met ────────────
	{
		id = "Fuse",
		rank = 65,
		say = "",
		read = true,
		strip = {
			{ "Fuse", "FIND" },
			{ "FuseBox", "PUT IT IN" },
			{ "Connect", "CONNECT" },
			{ "LightTower", "LIGHT IT" },
		},
	},
	{
		id = "Code",
		rank = 65,
		say = "",
		read = true,
		strip = { { "Note", "READ" }, { "Keypad", "TYPE IT" }, { "LightTower", "LIGHT IT" } },
	},
	{
		id = "Switches",
		rank = 65,
		say = "",
		read = true,
		strip = { { "Note", "READ" }, { "Switches", "SET THEM" }, { "LightTower", "LIGHT IT" } },
	},
	{
		id = "Panel",
		rank = 65,
		say = "",
		read = true,
		strip = { { "Wires", "FIX THEM" }, { "LightTower", "LIGHT IT" } },
	},
	-- The ladder's newer ones in words: a board of these says on itself what to do with it.
	{
		id = "Fuel",
		rank = 65,
		say = "OUT OF FUEL",
		why = "CARRY THE CAN BACK. HOLD IT AT THE BOX.",
		read = true,
	},
	{
		id = "Key",
		rank = 65,
		say = "HE HAS THE KEY",
		why = "KILL HIM. PICK IT UP. OPEN THE BOX.",
		read = true,
	},
	{ id = "Echo", rank = 65, say = "WATCH THE LIGHTS", why = "THEN PRESS THE SAME ONES.", read = true },
	{ id = "Dial", rank = 65, say = "FIND THE STATION", why = "TURN THE KNOB TO A CLEAN WAVE.", read = true },
	{ id = "Crank", rank = 65, say = "PULL THE CORD", why = "LET GO IN THE GREEN.", read = true },

	-- ── what is out there, one line each, the first time it is near ─────────────────────
	--[[ Each is the answer its own module was written around (server/Infected/Specials): the
	     Charger's bellow comes before the charge and it cannot turn, the Tongue lets go at a
	     wall, the Spitter's pool hurts more the longer you stand in it. ]]
	{
		id = "Hunter",
		rank = 85,
		say = "HUNTER",
		why = "IT JUMPS ON YOU. STAY TOGETHER.",
		alone = "IT JUMPS ON YOU. SHOOT IT FIRST.",
		threat = true,
		read = true,
	},
	{
		id = "Jockey",
		rank = 85,
		say = "JOCKEY",
		why = "IT RIDES YOU AWAY. STAY TOGETHER.",
		alone = "IT RIDES YOU AWAY. SHOOT IT FIRST.",
		threat = true,
		read = true,
	},
	{
		id = "Charger",
		rank = 86,
		say = "CHARGER",
		why = "WHEN IT ROARS, STEP ASIDE.",
		threat = true,
		read = true,
	},
	{
		id = "Tongue",
		rank = 86,
		say = "TONGUE",
		why = "IT GRABS FROM FAR AWAY. GET BEHIND A WALL.",
		threat = true,
		read = true,
	},
	{
		id = "Boomer",
		rank = 86,
		say = "BOOMER",
		why = "IT BURSTS. SHOOT IT FROM FAR AWAY.",
		threat = true,
		read = true,
	},
	{
		id = "Spitter",
		rank = 86,
		say = "SPITTER",
		why = "GET OUT OF THE GREEN. KEEP MOVING.",
		threat = true,
		read = true,
	},
	{
		id = "Witch",
		rank = 87,
		say = "WITCH",
		why = "LEAVE HER ALONE. WALK AROUND HER.",
		threat = true,
		read = true,
	},
}

-- What the page at the ready gate is written down as (UI/BriefController), and the words on the touch pad's buttons.
LessonConfig.BriefMark = "brief"
LessonConfig.WayOutMark = "wayout" -- the Backrooms' own page there: its Campaign is another job
LessonConfig.PadMark = "pad"
-- And the way round the menu (UI/TourController): that it was offered, and its card after a first round.
LessonConfig.TourMark = "tour"
LessonConfig.TourPaidMark = "tourpaid"
-- The first visits, for the loading screen, whose first tips are for somebody new (TipConfig.order).
LessonConfig.VisitMarks = table.freeze({ "visit1", "visit2", "visit3" })

local byId: { [string]: Lesson } = {}
for _, lesson in LESSONS do
	table.freeze(lesson)
	byId[lesson.id] = lesson
end
LessonConfig.Lessons = table.freeze(LESSONS)

function LessonConfig.get(id: string): Lesson?
	return byId[id]
end

-- Whether a word in a player's list is one of the game's own marks, and not a stranger's.
function LessonConfig.isMark(word: string): boolean
	return byId[word] ~= nil
		or word == LessonConfig.BriefMark
		or word == LessonConfig.WayOutMark
		or word == LessonConfig.PadMark
		or word == LessonConfig.TourMark
		or word == LessonConfig.TourPaidMark
		or table.find(LessonConfig.VisitMarks, word) ~= nil
end

-- ── the HOW TO PLAY page ────────────────────────────────────────────────────

export type Card = { picture: string, say: string, why: string }

--[[ What there is to do, in three pictures, when it is not Campaign's
     (CampaignConfig.Guide.Brief has those). ]]
LessonConfig.Waves = table.freeze({
	table.freeze({
		picture = "Shoot",
		say = "HOLD OUT",
		why = "FIFTEEN WAVES, EACH ONE BIGGER",
	}),
	table.freeze({
		picture = "Heal",
		say = "GET READY AGAIN",
		why = "HEAL, RELOAD AND BUY BETWEEN WAVES",
	}),
	table.freeze({
		picture = "Team",
		say = "STAY TOGETHER",
		why = "A TEAMMATE CAN HELP YOU UP",
	}),
}) :: { Card }

export type Press = {
	what: string?,
	action: string?, -- the verb whose key stands there
	instead: string?, -- the verb to ask for when that one has no key
	also: string?, -- a second one, beside it
	picture: string?, -- a PadGlyph instead of a key: what a finger taps that is not on the pad
}

export type Button = {
	name: string, -- as the touch pad and SETTINGS have it
	what: string, -- what it is for
	action: string?,
	on: { [string]: Press }?, -- what is different with one way of playing
	schemes: { string }?, -- the only ways of playing it is for; without it, all of them
}

--[[ Every button and what it is for, in the order a round asks for them. One with no key on
     what the player is holding is left out. ]]
local BUTTONS: { Button } = {
	{ name = "FIRE", what = "HOLD IT TO KEEP SHOOTING", action = "Fire" },
	{ name = "AIM", what = "FOR SHOTS FAR AWAY", action = "Aim" },
	{ name = "RELOAD", what = "BEFORE THE GUN IS EMPTY", action = "Reload" },
	{ name = "SHOVE", what = "PUSHES THEM OFF YOU", action = "Shove" },
	{
		name = "USE",
		what = "HELP UP, PICK UP, OPEN",
		action = "Interact",
		schemes = { "Desktop", "Gamepad" },
	},
	-- On the pad that button says what it would do, and USE is an item's (TouchController).
	{ name = "REVIVE, TAKE", what = "ITS WORD IS WHAT IT DOES", action = "Interact", schemes = { "Touch" } },
	{ name = "JUMP", what = "AND OUT OF A TURRET", action = "Jump" },
	{ name = "CROUCH", what = "A SLIDE WHILE YOU RUN", action = "Crouch" },
	{ name = "RUN", what = "HOLD IT", action = "Sprint", schemes = { "Desktop", "Gamepad" } },
	{ name = "MELEE", what = "YOUR KNIFE, OUT AND AWAY", action = "Melee" },
	{
		name = "CHANGE GUN",
		what = "",
		on = {
			Desktop = { what = "OR TURN THE WHEEL", action = "Slot1", also = "Slot2" },
			Touch = { what = "TAP THE NUMBER UNDER FIRE", picture = "Swap" },
			Gamepad = {
				what = "THROUGH ALL YOU CARRY",
				action = "PreviousWeapon",
				also = "NextWeapon",
				instead = "CycleWeapon",
			},
		},
	},
	{
		name = "HEAL",
		what = "WITH YOUR MEDKIT",
		action = "UseItem",
		on = {
			Touch = { what = "IT COMES WHEN YOU ARE HURT", action = "Heal" },
			Gamepad = { what = "PRESS IT TWICE", action = "Slot4" },
		},
	},
	{
		name = "THROW",
		what = "AT A CROWD",
		action = "Throw",
		on = {
			Touch = { what = "TAP IT, THEN THROW", picture = "Throw" },
			Gamepad = { what = "PRESS IT, THEN FIRE", action = "Slot3" },
		},
	},
	{ name = "PING", what = "SHOW IT TO YOUR TEAM", action = "Ping" },
}
for _, button in BUTTONS do
	table.freeze(button)
end
LessonConfig.Buttons = table.freeze(BUTTONS)

return table.freeze(LessonConfig)
