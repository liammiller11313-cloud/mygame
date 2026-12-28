--!strict
--[[
	SettingsConfig — every option a player can change, in one table.

	The definitions live here rather than in the panel that draws them so that
	three things can share one source of truth: the panel, whatever applies each
	value, and the server, which enforces one of them and keeps them all until the
	player's next visit. A setting added here appears in the interface with no UI
	change.

	── WHAT BELONGS IN HERE ────────────────────────────────────────────────────
	Choices the PLAYER owns. Not tuning — a number the designer picks lives in
	the config for the thing it tunes, and moving it here would mean every player
	balancing the game for themselves. The line is whether two people could
	reasonably want different answers: mouse sensitivity yes, shotgun damage no.

	── PERSONAL DIFFICULTY ─────────────────────────────────────────────────────
	The one setting the server acts on. It scales what the infected do to ONE
	player and nothing else — not their damage output, not their teammates, not
	the Director's pacing — so a player who finds the game too punishing can stay
	in a round with friends who do not. It cannot make anybody stronger: every
	multiplier is at most 1, so the setting can only ever cost that player
	difficulty rather than buy them an advantage over the team. On HARD and DEVIL
	it does not count (HardnessConfig.NoPersonal).
]]

local Players = game:GetService("Players")

local AudioConfig = require(script.Parent.AudioConfig)
local FeedbackConfig = require(script.Parent.FeedbackConfig)
local GameConfig = require(script.Parent.GameConfig)
local GoreConfig = require(script.Parent.GoreConfig)
local HardnessConfig = require(script.Parent.HardnessConfig)
local LessonConfig = require(script.Parent.LessonConfig)
local PlayerListConfig = require(script.Parent.PlayerListConfig)
local SeasonConfig = require(script.Parent.SeasonConfig)

local SettingsConfig = {}

export type Definition = {
	key: string,
	label: string,
	category: string,
	--[[ "toggle" | "choice" | "slider" | "keybind" | "preview" | "action" | "marks".
	     The panel draws each kind; nothing else needs to know which is which. A
	     preview is a picture of what the rows under it have chosen, and has no
	     value. An action opens something, and has none either. Marks are a list
	     that is kept and never drawn: see readMarks. ]]
	kind: string,
	default: any,
	options: { string }?, -- choice only
	min: number?, -- slider only
	max: number?,
	step: number?, -- slider only: what one press adds; without one, a twentieth of the range
	unit: string?, -- slider only: "degrees" or "times"; without one, a percentage
	--[[ The ways of playing the row means something for, by the names in
	     InputController.Scheme. Without it, all of them, but for a keybind,
	     which is never for a touch screen. See shownFor. ]]
	schemes: { string }?,
	--[[ Only on something that can shake in the hand: a phone, or a controller with a motor.
	     The panel asks Effects/Rumble, because no name of a way of playing says it. ]]
	motor: boolean?,
	blurb: string?, -- one line under the label, where the name is not enough
	--[[ keybind only: the InputController action this row rebinds. Named rather
	     than derived from `key` so a row can be relabelled without breaking the
	     binding it drives. ]]
	action: string?,
}

SettingsConfig.Categories = table.freeze({ "GRAPHICS", "AUDIO", "CONTROLS", "CROSSHAIR", "GAMEPLAY" })

--[[
	Personal difficulty, as multipliers on what reaches ONE player.

	Every value is <= 1 on purpose. See the header: this can cost a player
	difficulty and can never buy them an advantage, which is what keeps it a
	comfort setting rather than a cheat menu.

	On HARD and DEVIL it does not count (HardnessConfig.NoPersonal), and its own line says so.
]]
local ASKED = HardnessConfig.Enabled
SettingsConfig.Difficulty = table.freeze({
	NORMAL = { incomingDamage = 1.0, blurb = "The game as designed." },
	FORGIVING = {
		incomingDamage = 0.7,
		blurb = if ASKED then "30% softer hits. Not on HARD or DEVIL." else "Infected hit you 30% softer.",
	},
	RELAXED = {
		incomingDamage = 0.45,
		blurb = if ASKED
			then "55% softer hits. Not on HARD or DEVIL."
			else "Infected hit you less than half as hard.",
	},
})

SettingsConfig.DifficultyOrder = table.freeze({ "NORMAL", "FORGIVING", "RELAXED" })

--[[
	Graphics quality, as a multiplier on the gore budget this client draws.

	Sits alongside the DEVICE scale in GoreConfig rather than replacing it: the
	device decides what the hardware can push, this decides what the player
	wants, and the smaller of the two wins. Somebody on a desktop who prefers a
	clean screen gets LOW; somebody on a phone gets the device floor whatever
	they pick.
]]
SettingsConfig.Quality = table.freeze({
	HIGH = 1.0,
	MEDIUM = 0.65,
	LOW = 0.35,
})

SettingsConfig.Definitions = table.freeze({
	-- ── graphics ────────────────────────────────────────────────────────────
	{
		key = "quality",
		label = "EFFECT QUALITY",
		category = "GRAPHICS",
		kind = "choice",
		options = { "HIGH", "MEDIUM", "LOW" },
		default = "HIGH",
		blurb = "How much blood, debris and other effects the game draws.",
	},
	{
		key = "gore",
		--[[ Under GoreConfig.Ceiling "Teen" bodies stay whole, so the row is about blood alone and
		     says so. The key stays, and with it what somebody had: whoever had OFF has OFF. ]]
		label = if GoreConfig.Ceiling == "Teen" then "BLOOD" else "GORE",
		category = "GRAPHICS",
		kind = "choice",
		-- What GoreConfig.Ceiling leaves of FULL, LOW and OFF, the most first.
		options = GoreConfig.choices(),
		default = GoreConfig.choices()[1],
		-- Honest about its reach: heads and limbs are the server's and still come off.
		blurb = if GoreConfig.Ceiling == "Teen"
			then "A small puff and a small stain. OFF: no blood at all."
			else "LOW: half the blood, no meat or bone. OFF: no blood at all.",
	},
	--[[ The one setting most likely to be the difference between playing this
	     game and giving up on it. AtmosphereService ends the round in the dark,
	     and that ramp is tuned against one screen in one room — a phone in
	     daylight is a different game. Above 1.0 as well as below, because the
	     problem is nearly always not enough light rather than too much. ]]
	{
		key = "brightness",
		label = "BRIGHTNESS",
		category = "GRAPHICS",
		kind = "slider",
		default = 1.0,
		min = 0.8,
		max = 1.6,
		step = 0.04,
		blurb = "Lifts the picture without opening the fog. 100% is as designed.",
	},
	--[[ Up and down, as Roblox counts it, so the same number shows a wide
	     monitor more to the sides than a tablet: 70 is 102 degrees across on the
	     one and 86 on the other. CameraController keeps every weapon's zoom in
	     proportion, so this widens what you see from the hip and never makes a
	     scope weaker. Not under 60: the longest scope in the game would ask for
	     the gun to be held further out than ViewmodelController will put it. ]]
	{
		key = "fieldOfView",
		label = "FIELD OF VIEW",
		category = "GRAPHICS",
		kind = "slider",
		default = 70,
		min = 60,
		max = 90,
		step = 5,
		unit = "degrees",
		blurb = "How wide you see. Aiming still zooms in by the same amount.",
	},
	--[[ Also stills the escape's hand-held sway and its rotor wash's buffet
	     (CutsceneController's placeCamera). The blurb is held under GORE's
	     for the unwrapped column REDUCE MOTION's note describes. ]]
	{
		key = "screenShake",
		label = "SCREEN SHAKE",
		category = "GRAPHICS",
		kind = "toggle",
		default = true,
		blurb = "Kick from blasts and heavy hits; the escape's hand-held camera.",
	},
	--[[ A calmer interface, for anybody the motion pass is too much for: no
	     flicker, slams, shakes or sweeps — only fades — and every number, fill
	     and sound still arrives. See docs/UI_MOTION.md for what each effect does
	     instead.

	     Off by default, but a player who has asked Roblox for reduced motion
	     gets it on: SettingsController seeds it from GuiService until the
	     player sets it here, at which point their choice is the one remembered.

	     The blurb is held to the length of the others because the column it
	     draws in is not wrapped — a longer line runs under the value. ]]
	{
		key = "reduceMotion",
		label = "REDUCE MOTION",
		category = "GRAPHICS",
		kind = "toggle",
		default = false,
		blurb = "No flicker, slams or shakes. Follows Roblox until you change it.",
	},
	{
		key = "damageNumbers",
		label = "DAMAGE NUMBERS",
		category = "GRAPHICS",
		kind = "toggle",
		default = true,
	},
	--[[ On by default, because a card nobody knows exists is a card nobody
	     turns on. It is the largest single thing on a phone's HUD after the pad,
	     and a player who has already read today's orders has no use for it for
	     the next fifteen minutes — so it is the one HUD element with a switch. ]]
	{
		key = "showOrders",
		label = "ORDERS CARD",
		category = "GRAPHICS",
		kind = "toggle",
		default = true,
		blurb = "Level and today's orders, top-left, during a round.",
	},
	--[[ How many each of the team has killed this round, beside the health bars
	     (UI/KillTally). The results say it at the end either way. ]]
	{
		key = "killCounter",
		label = "KILL COUNTER",
		category = "GRAPHICS",
		kind = "toggle",
		default = true,
		blurb = "Zombies you and your team have killed this round.",
	},
	--[[ Teammates' service tags over their heads (NametagController): the chip,
	     the name and, between waves, the title. COMPACT keeps the chip and the
	     name and never the title; OFF hands the heads back to Roblox's own
	     names. Beside ORDERS CARD because both are optional readouts a player
	     may want off a busy screen. The blurb is held under GORE's, the longest,
	     for the unwrapped column REDUCE MOTION's note describes. ]]
	{
		key = "nametags",
		label = "NAMETAGS",
		category = "GRAPHICS",
		kind = "choice",
		options = { "FULL", "COMPACT", "OFF" },
		default = "FULL",
		blurb = "Teammates' level and name overhead. COMPACT drops the title.",
	},
	--[[ Which four colours the survivors are drawn in, everywhere at once: the
	     panels, the outlines, the tags, the beacons, the captions. COLORBLIND
	     is UITheme's second set, which stays apart for every kind of colour
	     blindness, and puts each survivor's number in front of their name. Only
	     this screen changes; who is which is the server's and the same for all.
	     The blurb is held under GORE's, like the one above. ]]
	{
		key = "playerColors",
		label = "PLAYER COLORS",
		category = "GRAPHICS",
		kind = "choice",
		options = { "STANDARD", "COLORBLIND" },
		default = "STANDARD",
		blurb = "COLORBLIND: colors easier to tell apart, and a number each.",
	},

	-- ── audio ───────────────────────────────────────────────────────────────
	--[[ Four rows over six groups of sound: Audio/Buses says which group is
	     whose. AMBIENCE has the hum of machines, the weather, the drone that
	     plays between waves and what is heard outside the main menu. The
	     infected's own noises in a round are SOUND EFFECTS, because they are
	     warnings. The step is written out so that pressing down to the end is
	     nothing at all, whatever was pressed before it, and not the last bit of a
	     sum of twentieths: MusicController stops a track at nothing, and turns it
	     down at anything else. ]]
	{
		key = "masterVolume",
		label = "MASTER VOLUME",
		category = "AUDIO",
		kind = "slider",
		default = AudioConfig.Mix.MasterDefault,
		min = 0,
		max = 1,
		step = 0.05,
	},
	{
		key = "musicVolume",
		label = "MUSIC",
		category = "AUDIO",
		kind = "slider",
		default = 1,
		min = 0,
		max = 1,
		step = 0.05,
	},
	{
		key = "ambienceVolume",
		label = "AMBIENCE",
		category = "AUDIO",
		kind = "slider",
		default = 1,
		min = 0,
		max = 1,
		step = 0.05,
	},
	{
		key = "sfxVolume",
		label = "SOUND EFFECTS",
		category = "AUDIO",
		kind = "slider",
		default = 1,
		min = 0,
		max = 1,
		step = 0.05,
	},

	-- ── controls ────────────────────────────────────────────────────────────
	{
		key = "sensitivity",
		label = "MOUSE SENSITIVITY",
		category = "CONTROLS",
		kind = "slider",
		default = 1,
		min = 0.2,
		max = 3,
		step = 0.1,
		unit = "times",
		schemes = { "Desktop" },
	},
	--[[ The same for a thumb. Roblox turns a touch screen's view at one fixed
	     speed, a degree for each point dragged sideways, and has no slider of
	     its own for it, as it has for a mouse and for a controller. ]]
	{
		key = "touchSensitivity",
		label = "LOOK SENSITIVITY",
		category = "CONTROLS",
		kind = "slider",
		default = 1,
		min = 0.3,
		max = 2.5,
		step = 0.1,
		unit = "times",
		schemes = { "Touch" },
	},
	--[[ On every device, and on top of the speed it turns at from the hip. The
	     turn is the same through a scope as without one, so what is in the
	     scope goes past more than twice as fast. ]]
	{
		key = "aimSensitivity",
		label = "AIM SENSITIVITY",
		category = "CONTROLS",
		kind = "slider",
		default = 1,
		min = 0.3,
		max = 1.5,
		step = 0.1,
		unit = "times",
	},
	--[[ For a thumb and a stick, which slide past what a mouse stops on. It takes a third off
	     a turn the player is making and never turns the view by itself (CameraController's
	     stepAimHelp, which has where it does nothing). ]]
	{
		key = "aimHelp",
		label = "AIM HELP",
		category = "CONTROLS",
		kind = "toggle",
		default = true,
		schemes = { "Touch", "Gamepad" },
		blurb = "Your view turns a little slower while you point at a zombie.",
	},
	-- Effects/Rumble. An iPad and a mouse have nothing to shake, and there the row is not shown.
	{
		key = "vibration",
		label = "VIBRATION",
		category = "CONTROLS",
		kind = "toggle",
		default = true,
		schemes = { "Touch", "Gamepad" },
		motor = true,
		blurb = "A buzz for shots, kills and big hits. REDUCE MOTION stops it.",
	},
	--[[ The words under the pictures on the touch pad. AUTO is a player's first rounds
	     and no longer (TouchController). A switch would have said OFF to a new player
	     with the words in front of them. ]]
	{
		key = "buttonNames",
		label = "BUTTON NAMES",
		category = "CONTROLS",
		kind = "choice",
		options = { "AUTO", "ON", "OFF" },
		default = "AUTO",
		blurb = "The words on your buttons. AUTO: for your first rounds.",
		schemes = { "Touch" },
	},
	{
		key = "bindFire",
		label = "FIRE",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Fire",
	},
	{ key = "bindAim", label = "AIM", category = "CONTROLS", kind = "keybind", default = "", action = "Aim" },
	{
		key = "bindReload",
		label = "RELOAD",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Reload",
	},
	{
		key = "bindInteract",
		label = "INTERACT",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Interact",
	},
	{
		key = "bindMelee",
		label = "MELEE",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Melee",
	},
	--[[ A controller's bumpers, round the three weapons. A keyboard has a key for each
	     slot and ships with nothing on these two, so there the rows name the bumper
	     until the player puts a key on them. ]]
	{
		key = "bindNextWeapon",
		label = "NEXT WEAPON",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "NextWeapon",
		blurb = "Round your guns and your melee weapon, in the hotbar's order.",
	},
	{
		key = "bindPreviousWeapon",
		label = "PREVIOUS WEAPON",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "PreviousWeapon",
		blurb = "The same, the other way round.",
	},
	{
		key = "bindLastWeapon",
		label = "LAST WEAPON",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "LastWeapon",
		blurb = "The weapon before this one. The mouse wheel swaps your guns.",
	},
	{
		key = "bindShove",
		label = "SHOVE",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Shove",
	},
	{
		key = "bindSprint",
		label = "SPRINT",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Sprint",
	},
	{
		key = "bindCrouch",
		label = "CROUCH",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Crouch",
		blurb = "Press it while you run and you slide.",
	},
	{
		key = "toggleSprint",
		label = "TOGGLE SPRINT",
		category = "CONTROLS",
		kind = "toggle",
		default = false,
		-- Touch always runs (InputController's assertSprintWish), so it has nothing to toggle.
		schemes = { "Desktop", "Gamepad" },
		blurb = "Tap to sprint and tap again to stop, instead of holding the key.",
	},
	{
		key = "toggleCrouch",
		label = "TOGGLE CROUCH",
		category = "CONTROLS",
		kind = "toggle",
		default = false,
		-- On the touch pad a tap stays crouched whatever this says (SlideController).
		schemes = { "Desktop", "Gamepad" },
		blurb = "Tap to crouch and tap again to stand, instead of holding it down.",
	},
	--[[ For a thumb more than for a finger: on a touch screen RELOAD is next to where a
	     thumb turns the view, and a stray tap on it in a fight costs two seconds. ]]
	{
		key = "holdReload",
		label = "HOLD TO RELOAD",
		category = "CONTROLS",
		kind = "toggle",
		default = false,
		blurb = "Hold the button a moment to reload; an empty gun still reloads.",
	},
	{
		key = "bindUseItem",
		label = "USE ITEM",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "UseItem",
	},
	{
		key = "bindThrow",
		label = "THROW",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Throw",
	},
	-- The message wheel with it: the same key, held.
	{
		key = "bindPing",
		label = "PING",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Ping",
		blurb = "Tap to mark what you look at. Hold it for the message wheel.",
	},
	--[[ The one row here that opens a screen rather than doing something to the
	     world. It is in the list because a readout nobody can find is a readout
	     that does not exist. A controller has no button to give it, so there the
	     row is a dash, and a touch screen is not shown it at all (see shownFor):
	     both have it in the pause menu. ]]
	{
		key = "bindBackpack",
		label = "BACKPACK",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Backpack",
	},
	{
		key = "bindRequisitions",
		label = "REQUISITIONS",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Requisitions",
	},
	-- A controller has it on the view button held, like the abilities, and a touch screen on its tile.
	{
		key = "bindNotes",
		label = "NOTES",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Notes",
		blurb = "The papers your team has read. Opens the last one.",
	},
	-- On a controller the view button held and ▼, on a touch screen a button beside PAUSE.
	{
		key = "bindPlayerList",
		label = "WHO IS HERE",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "PlayerList",
		blurb = "Everybody on this server. Hold it for a look, press it to keep it open.",
	},
	--[[ One row per ability slot. Written out rather than generated because this
	     table is a frozen literal read by a panel that walks it. A controller
	     reaches these with the view button held, which the row says and cannot
	     change. See InputController's ABILITY_KEYS and the layer below it. ]]
	{
		key = "bindAbility1",
		label = "ABILITY 1",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Ability1",
	},
	{
		key = "bindAbility2",
		label = "ABILITY 2",
		category = "CONTROLS",
		kind = "keybind",
		default = "",
		action = "Ability2",
	},

	-- ── crosshair ───────────────────────────────────────────────────────────
	--[[ How it looks, and never how far it opens: the gap between the ticks is
	     where the next shot can go, and CrosshairController's to say. The real
	     one is hidden while this panel is up, so a picture over the rows shows the
	     same ticks on the two grounds they have to be found against. ]]
	{ key = "crosshairSample", label = "", category = "CROSSHAIR", kind = "preview", default = nil },
	--[[ The colours are UITheme.Crosshair's. No red and no yellow among them: a
	     kill flashes the ticks red and a headshot kill gold, and a crosshair
	     that rests in either would say it all round. ]]
	{
		key = "crosshairColor",
		label = "COLOR",
		category = "CROSSHAIR",
		kind = "choice",
		options = { "WHITE", "GREEN", "CYAN", "PINK" },
		default = "WHITE",
	},
	--[[ How long the ticks are. No longer than this: at full spread they then
	     reach 57 from the middle, and the kill diamond is drawn at 59. ]]
	{
		key = "crosshairSize",
		label = "SIZE",
		category = "CROSSHAIR",
		kind = "slider",
		default = 1,
		min = 0.5,
		max = 1.5,
		step = 0.1,
	},
	{
		key = "crosshairThickness",
		label = "THICKNESS",
		category = "CROSSHAIR",
		kind = "choice",
		options = { "THIN", "NORMAL", "THICK" },
		default = "NORMAL",
	},
	{
		key = "crosshairDot",
		label = "CENTER DOT",
		category = "CROSSHAIR",
		kind = "toggle",
		default = false,
	},
	{
		key = "crosshairOpacity",
		label = "OPACITY",
		category = "CROSSHAIR",
		kind = "slider",
		default = 0.85,
		min = 0.3,
		max = 1,
		step = 0.05,
	},

	-- ── gameplay ────────────────────────────────────────────────────────────
	{
		key = "difficulty",
		label = "PERSONAL DIFFICULTY",
		category = "GAMEPLAY",
		kind = "choice",
		options = { "NORMAL", "FORGIVING", "RELAXED" },
		default = "NORMAL",
		blurb = "Only changes what the infected do to YOU.",
	},
	{
		key = "subtitles",
		label = "SUBTITLES",
		category = "GAMEPLAY",
		kind = "toggle",
		default = true,
	},
	{
		key = "callouts",
		label = "SURVIVOR CALLOUTS",
		category = "GAMEPLAY",
		kind = "toggle",
		default = true,
		blurb = "What survivors say by themselves.",
	},
	{
		key = "infectedCaptions",
		label = "INFECTED CAPTIONS",
		category = "GAMEPLAY",
		kind = "toggle",
		default = true,
		blurb = "Names each special you can hear, and where.",
	},
	-- ── learning the game ───────────────────────────────────────────────────
	-- UI/LessonController's. Off, it still writes down what the player does, so on again it starts there.
	{
		key = "tips",
		label = "TIPS",
		category = "GAMEPLAY",
		kind = "toggle",
		default = true,
		blurb = "One short hint at a time, only for what you haven't done yet.",
	},
	-- Effects/IntroController's. Off, it tells the server at once that nobody here has to be waited for.
	{
		key = "campaignIntro",
		label = "CAMPAIGN INTRO",
		category = "GAMEPLAY",
		kind = "toggle",
		default = true,
		blurb = "A one-minute film, once each time you join. You can always skip it.",
	},
	{
		key = "lootGuide",
		label = "LOOT ROOM GUIDE",
		category = "GAMEPLAY",
		kind = "toggle",
		default = true,
		blurb = "In Classic, a mark on the next clue all the way to the loot room.",
	},
	{
		key = "howToPlay",
		label = "HOW TO PLAY",
		category = "GAMEPLAY",
		kind = "action",
		default = nil,
		blurb = "What to do, every button, and SHOW TIPS AGAIN.",
	},
	-- UI/TourController's. It is a way round the main menu, so in a round it waits for that.
	{
		key = "takeTour",
		label = "TAKE THE TOUR",
		category = "GAMEPLAY",
		kind = "action",
		default = nil,
		blurb = "Wally shows you the shop, your guns and the modes.",
	},
	-- UI/FeedbackController's: a face and a line for the owner of the game, from anybody at any time.
	{
		key = "tellOwner",
		label = "TELL SPACECASE201",
		category = "GAMEPLAY",
		kind = "action",
		default = nil,
		blurb = "The maker of this game reads every note. Your name is not on it.",
	},
	-- What came of it, UI/FeedbackPage. Only an owner's client draws this row, and only an owner is answered.
	{
		key = "playersSay",
		label = "WHAT PLAYERS SAY",
		category = "GAMEPLAY",
		kind = "action",
		default = nil,
		blurb = "The faces and the notes, day by day. Nobody else sees this row.",
	},

	-- UI/CodesController's, which has a word of its own in the menu's row whenever no season is on (shownFor).
	{
		key = "enterCode",
		label = "GOT A CODE?",
		category = "GAMEPLAY",
		kind = "action",
		default = nil,
		blurb = "Type it in and see what is in it.",
	},
	--[[ What this player has been taught: every tip they have done or read, and the
	     page at the ready gate. Not a choice, and on no tab. It is here because this
	     is what comes back to a player on every device they have. ]]
	{ key = "taught", label = "", category = "HIDDEN", kind = "marks", default = "" },
}) :: { Definition }

--[[ The definition for a key, or nil. Linear because the table is small and a
     lookup map would be a second thing to keep in step with it. ]]
function SettingsConfig.get(key: string): Definition?
	for _, definition in SettingsConfig.Definitions do
		if definition.key == key then
			return definition
		end
	end
	return nil
end

--[[
	Whether a row means anything to somebody playing with `scheme`, one of
	InputController.Scheme's names.

	The key rows used to be shown on a touch screen as well, because a row that
	says a verb has no key there was the honest answer. Nobody was asking. What a
	phone or a tablet got was a page of keyboard letters, each of which said PRESS
	A KEY when it was tapped and went on saying it. So a row is offered where it
	does something and nowhere else. Its value is kept and still applied either
	way: the rows change with the input, the player's choices do not.
]]
function SettingsConfig.shownFor(definition: Definition, scheme: string): boolean
	if definition.schemes then
		return table.find(definition.schemes, scheme) ~= nil
	end
	if definition.action == "PlayerList" and not PlayerListConfig.Enabled then
		return false
	end
	if definition.key == "tellOwner" or definition.key == "playersSay" then
		return FeedbackConfig.Enabled
			and (definition.key == "tellOwner" or GameConfig.isOwner(Players.LocalPlayer))
	end

	-- Only while THE STREET stands where the menu's row says CODES otherwise.
	if definition.key == "enterCode" and not SeasonConfig.isOn(os.time()) then
		return false
	end
	return not (definition.kind == "keybind" and scheme == "Touch")
end

--[[ Every definition in one category, in declaration order. That order is the
     order they are drawn in, so it is the design. With a `scheme`, only the rows
     that mean something to a player using it. ]]
function SettingsConfig.inCategory(category: string, scheme: string?): { Definition }
	local found = {}
	for _, definition in SettingsConfig.Definitions do
		if
			definition.category == category
			and (scheme == nil or SettingsConfig.shownFor(definition, scheme))
		then
			table.insert(found, definition)
		end
	end
	return found
end

--[[ A table of every default, fresh each call so a caller can own and mutate
     it. ]]
function SettingsConfig.defaults(): { [string]: any }
	local values = {}
	for _, definition in SettingsConfig.Definitions do
		values[definition.key] = definition.default
	end
	return values
end

-- The longest a mark is, how much of a list is read at all, and how much of one is kept.
local MARK_LIMIT = 24
local MARKS_READ = 20000
local MARKS_LIMIT = 900
-- And the most often a player can have asked for everything again.
local AGAIN_LIMIT = 9999

--[[
	A row of kind "marks" is a list that only ever grows: short words with a space
	between them, in order, each of them once. "2 Hunter brief heal".

	The number in front is how often the player has asked to be told everything again
	(LessonController's SHOW TIPS AGAIN); without one it is never. It is what lets two
	lists be put together, from two devices or from a server that was slow to save,
	and neither undo the other: of two with different numbers the higher one stands,
	and two with the same number are joined. So a mark is never lost, and an old list
	that turns up late does not take SHOW TIPS AGAIN back.

	Anything that is not a word of letters, digits and dots is left out.
]]
function SettingsConfig.readMarks(list: any): (number, { [string]: boolean })
	local again = 0
	local marks: { [string]: boolean } = {}
	if typeof(list) == "string" then
		for word in string.gmatch(string.sub(list, 1, MARKS_READ), "%S+") do
			if #word > MARK_LIMIT or string.find(word, "[^%w%.]") then
				continue
			elseif string.find(word, "%D") then
				marks[word] = true
			else
				local number = tonumber(word) or 0
				again = if number <= AGAIN_LIMIT then math.max(again, number) else again
			end
		end
	end
	return again, marks
end

--[[ The other way. The game's own marks go in before any word it does not know (a
     newer version's, or rubbish), so that those can never crowd one of them out. ]]
function SettingsConfig.writeMarks(again: number, marks: { [string]: boolean }): string
	local own, other = {}, {}
	for word in marks do
		table.insert(if LessonConfig.isMark(word) then own else other, word)
	end
	table.sort(other)
	local kept, length = {}, 0
	for _, words in { own, other } do
		for _, word in words do
			length += #word + 1
			if length <= MARKS_LIMIT then
				table.insert(kept, word)
			end
		end
	end
	table.sort(kept)
	if again > 0 then
		table.insert(kept, 1, tostring(math.min(again, AGAIN_LIMIT)))
	end
	return table.concat(kept, " ")
end

function SettingsConfig.joinMarks(a: any, b: any): string
	local again, marks = SettingsConfig.readMarks(a)
	local otherAgain, others = SettingsConfig.readMarks(b)
	if otherAgain > again then
		again, marks = otherAgain, others
	elseif otherAgain == again then
		for word in others do
			marks[word] = true
		end
	end
	return SettingsConfig.writeMarks(again, marks)
end

--[[ `values` with every mark of `other`'s in it as well: the same table back if it
     has them all, and otherwise a copy, never a change to either. ]]
function SettingsConfig.withMarks(values: { [string]: any }, other: { [string]: any }?): { [string]: any }
	local joined = values
	for _, definition in SettingsConfig.Definitions do
		if definition.kind == "marks" then
			local key = definition.key
			local list = SettingsConfig.joinMarks(values[key], if other then other[key] else nil)
			if list ~= (values[key] or "") then
				joined = if joined == values then table.clone(values) else joined
				joined[key] = list
			end
		end
	end
	return joined
end

--[[ Clamps or snaps a value to what its definition allows. Everything that
     writes a setting goes through this, so a bad value from a stale save or a
     hand-edited client cannot reach the thing that applies it. ]]
function SettingsConfig.coerce(key: string, value: any): any
	local definition = SettingsConfig.get(key)
	if not definition then
		return nil
	end

	if definition.kind == "toggle" then
		return value == true
	elseif definition.kind == "slider" then
		local number = tonumber(value)
		-- The second half is a saved NaN, which is a number that clamps to itself.
		if not number or number ~= number then
			return definition.default
		end
		local min, max = definition.min or 0, definition.max or 1
		if definition.step then
			--[[ Onto the row's own steps, then rid of the last bit a sum of tenths
			     leaves behind: ten presses of a tenth are 1, and not the
			     0.9999999 that a test for "unchanged" does not recognise. ]]
			local steps = math.floor((number - min) / definition.step + 0.5)
			number = math.floor((min + steps * definition.step) * 1e6 + 0.5) / 1e6
		end
		return math.clamp(number, min, max)
	elseif definition.kind == "choice" then
		local text = tostring(value)
		for _, option in definition.options or {} do
			if option == text then
				return text
			end
		end
		return definition.default
	elseif definition.kind == "keybind" then
		return if typeof(value) == "string" then value else definition.default
	elseif definition.kind == "marks" then
		return SettingsConfig.writeMarks(SettingsConfig.readMarks(value))
	end
	return definition.default
end

-- The longest name a key has in Roblox's own lists is well under this.
local KEY_NAME_LIMIT = 32

--[[
	A table of choices that came from somewhere else — a client, a data store, an
	older version of this game — cut down to what can be used: keys that are still
	settings, each with a value of its own kind, put through coerce.

	Anything else is left out, not turned into the default. A key that is missing
	was never chosen, and a default in its place would be taken for a choice.
]]
function SettingsConfig.clean(raw: any): { [string]: any }
	local kept: { [string]: any } = {}
	if typeof(raw) ~= "table" then
		return kept
	end
	for _, definition in SettingsConfig.Definitions do
		local value = raw[definition.key]
		local kind = definition.kind
		local usable = false
		if kind == "toggle" then
			usable = typeof(value) == "boolean"
		elseif kind == "slider" then
			usable = typeof(value) == "number" and value == value
		elseif kind == "choice" then
			usable = table.find(definition.options or {}, value) ~= nil
		elseif kind == "keybind" then
			usable = typeof(value) == "string" and value ~= "" and #value <= KEY_NAME_LIMIT
		elseif kind == "marks" then
			usable = SettingsConfig.coerce(definition.key, value) ~= ""
		end
		if usable then
			kept[definition.key] = SettingsConfig.coerce(definition.key, value)
		end
	end
	return kept
end

return table.freeze(SettingsConfig)
