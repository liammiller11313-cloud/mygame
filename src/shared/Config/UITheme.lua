--!strict
--[[
	UITheme — the Left 4 Dead visual language, in one place.

	What makes the L4D HUD recognisable is not decoration, it is restraint. The
	screen is almost entirely empty. Four survivor bars sit in the bottom-left,
	an ammo count sits in the bottom-right, and everything else appears only when
	it has something to say. There is no minimap, no XP bar, no border art.

	Two ideas do the heavy lifting and both are copied here deliberately:
	  1. Teammate state is read from the SILHOUETTE, not from a bar. You learn
	     where your team is by their outline through the wall, in their colour.
	  2. Colour is used sparingly enough that when something turns red, you look.

	Every colour, size and duration the interface uses lives in this file.
]]

local UITheme = {}

-- ── Palette ─────────────────────────────────────────────────────────────────
-- Three colours: black, white, orange. Nothing else appears on screen unless it
-- is communicating danger, and that restraint is what makes the danger register.
--
-- The blacks are very slightly warm rather than pure #000. Pure black reads as a
-- hole punched in the screen on an OLED panel, and it makes the orange next to it
-- look radioactive. These are dark enough to read as black and warm enough to sit
-- under the accent without fighting it.
UITheme.Color = table.freeze({
	--[[
		THE SURFACES, AND WHY THEY ARE NOT NEUTRAL ANY MORE.

		These were 7,6,6 / 13,12,11 / 22,20,18 — near-black with two points of
		warmth in them, which at these values is indistinguishable from grey. The
		interface read as a well-made dark app, and a well-made dark app is what
		you put a settings screen in, not a city that has stopped working.

		Six points of spread between the channels instead of two reads as damp
		concrete and old khaki rather than as a value. It is still dark; it is no
		longer neutral, and that difference is most of what "grubbier" means when
		you cannot afford a texture.

		The ceiling on this is contrast, not taste. Every step lighter costs the
		text and the border drawn on top: at 27,25,19 the border falls back under
		the 3:1 at which an edge is perceivable, undoing the last pass. 21,20,15
		is the lightest, dirtiest fill that keeps TextDim at 4.53:1 and Border at
		3.13:1 — both still over the line.
	]]
	Background = Color3.fromRGB(11, 10, 8),
	Panel = Color3.fromRGB(21, 20, 15),
	--[[ A real step this time. It was 1.08:1 against the panel, which is not a
	     raised surface, it is the same surface with a rounding error. ]]
	PanelRaised = Color3.fromRGB(34, 32, 25),
	--[[
		The line around everything, and it was invisible.

		52,47,40 against the panel's 13,12,11 is a contrast ratio of **1.47:1**.
		The threshold at which a boundary is considered perceivable at all is
		3:1, so every panel, tile and button in the game was drawing an edge that
		was, measurably, not there. That is the whole of the "the buttons aren't
		clear" report: a tile whose fill is nearly its border's colour is not a
		button, it is a word floating on a dark screen, and no amount of layout
		fixes it.

		109,99,84 is the same warm grey scaled until it reaches **3.32:1** — over
		the line on the panel and on the raised panel both. It is still a quiet
		border. It is now a border.
	]]
	Border = Color3.fromRGB(109, 99, 84),
	--[[
		THE MIDDLE RUNG, WHICH WAS MISSING.

		This was 226,148,44 — byte for byte the same value as Accent below, with
		a comment calling it "the accent, used as a rule". It was an alias, and
		four screens were using it as if it were not.

		Every ladder in the interface is written as
		Border < BorderBright < Accent < AccentBright. The map vote wants "a map
		somebody voted for" under "the map YOU voted for"; the loadout wants "the
		active slate" under "the one you are editing"; the hotbar wanted "in your
		kit" under "in your hands". All four asked for two different colours and
		all four got one, so in every case the two states rendered identically
		and the code looked like it was already handling something it was not.

		170,120,52 is a real rung: 1.53:1 against Border and 1.56:1 against
		Accent, so it is as far from each neighbour as they are from each other.
		The four steps now read as four steps — dark, lit, bright, brightest —
		which is the whole of "make the buttons clearer" in one value.
	]]
	BorderBright = Color3.fromRGB(170, 120, 52),

	TextPrimary = Color3.fromRGB(240, 236, 228),
	TextSecondary = Color3.fromRGB(154, 147, 136),
	--[[
		"Dim" has to mean quiet, not unreadable, and this meant unreadable.

		92,87,79 on the panel is **2.73:1** — a long way under the 4.5:1 that
		body text needs. This is the colour the empty hotbar slots are drawn in,
		so THROWABLE, HEALTH and PILLS — the three tiles that tell you what you
		are missing — were the least legible text on the screen. The information
		a player most needs mid-horde was the hardest to read.

		132,125,114 is **4.80:1**, which passes, and still sits clearly below
		TextSecondary's 6.42 so the three-step hierarchy survives: bright, quiet,
		quieter. Nothing about the design changes except that the bottom step is
		now actually readable.
	]]
	TextDim = Color3.fromRGB(132, 125, 114),

	-- The signature orange. Used for the objective line, interact prompts, wave
	-- announcements, and anything the game wants read before the player thinks.
	Accent = Color3.fromRGB(226, 148, 44),
	AccentBright = Color3.fromRGB(255, 176, 66),
	AccentDim = Color3.fromRGB(132, 84, 24),

	-- Health runs white -> orange -> red. White is "fine", orange is "this is
	-- becoming a problem", and red is the only colour on the whole HUD that means
	-- something is actually wrong — which is exactly why it works.
	HealthGood = Color3.fromRGB(238, 234, 226),
	HealthHurt = Color3.fromRGB(226, 148, 44),
	HealthCritical = Color3.fromRGB(198, 48, 34),
	HealthTemp = Color3.fromRGB(140, 134, 126), -- the pill buffer, dimmed white
	HealthIncap = Color3.fromRGB(158, 34, 28),
	HealthBlackWhite = Color3.fromRGB(118, 118, 118),

	Danger = Color3.fromRGB(206, 46, 32),
	Warning = Color3.fromRGB(226, 148, 44),
	Success = Color3.fromRGB(238, 234, 226),

	Blood = Color3.fromRGB(104, 16, 16),
	Bile = Color3.fromRGB(142, 156, 58),

	--[[ Hazardous waste, and the second deliberate break in the three-colour
	     rule after SurvivorColors — for the same reason, which is that it is a
	     FUNCTION rather than decoration: a player has to be able to read a lure
	     zone on the floor of a dark room, from a doorway, and decide whether to
	     run through it.

	     Kept distinct from Bile above, which is the Boomer's olive and lands on
	     the LENS rather than on the floor. The two never mean the same thing —
	     one is the room, one is you — so a vivid chemical green here, brighter
	     than anything else in the palette: the one thing in a dark map that
	     looks like it is lit from inside. ]]
	Hazard = Color3.fromRGB(104, 222, 88),
})

--[[
	Survivor outline colours — the one deliberate exception to the three-colour
	rule. Telling four teammates apart through a wall at a glance is a FUNCTION,
	not decoration, and four shades of orange cannot do it.

	So these stay distinguishable, but they are all pulled warm so the palette
	still reads as one system: orange, white, gold, and a hot vermillion. Which
	one somebody is comes from the server (Attributes.Player.Colour), first come
	first served, and stays theirs for as long as they are here.
]]
--[[
	── THE GENRE PASS ──────────────────────────────────────────────────────────

	Everything below exists because the interface was too clean. A near-black
	panel, a one-pixel border and an orange hairline is a good modern layout and
	it is the wrong ONE for this game: nothing about it says the lights are going
	out, and a player reads that before they read a word of it.

	The fix is deliberately structural rather than chromatic. The palette above
	is already warm and already dark, and pushing it browner would only make the
	type harder to read in the dark rooms this game ends in. What was missing is
	the vocabulary an industrial surface has — corners that are braced, and
	surfaces that are not perfectly flat.

	The braces and the tape are the paper's now: the main menu's page and the vote,
	a wave's card and a boss's. What is played and pressed (the HUD, the boards, the
	panels) kept the uneven surface and went round: UITheme.Shape, further down.

	All of it is procedural. This project ships no marketplace image assets, so
	every one of these is frames, strokes and gradients, which also means they
	cost nothing to load and cannot 404 in a live game.

	── WHAT IS NOT HERE, AND WHY ───────────────────────────────────────────────
	There was a third one: diagonal yellow-and-black hazard tape, under the menu
	title, under every panel header, and above and below the downed card. It is
	the right idea and Roblox cannot draw it this way.

	Each stripe was a thin bar rotated 31 degrees inside a seven-pixel strip with
	ClipsDescendants on. Clipping does not apply to a ROTATED descendant, so
	nothing was sliced into a diagonal band — every stripe drew as a whole tilted
	rectangle standing well clear of the strip it was supposed to be inside, and
	the effect on screen was a row of yellow squares floating over the title.

	Doing it properly needs the stripes drawn as an image, and this project has
	no image assets on purpose. If one is ever added, that is the way to do it —
	not another attempt at rotating frames inside a clip.
]]

--[[
	Corner brackets: four Ls at the corners of a box instead of a closed line, round
	PLAY and the one-sheet on the main menu.

	A complete one-pixel rectangle is the most neutral shape an interface has. The
	same rectangle with its edges left open and its corners braced is a crate, a
	sight, a stencilled marking on a shipping container — and it costs eight small
	frames.
]]
UITheme.Bracket = table.freeze({
	--[[ Bigger than they were. 16x2 corner ticks on a 700px box are a detail
	     nobody registers; 24x3 is a frame the eye reads as deliberate, which is
	     the difference between a box that HAS brackets and a box that looks
	     bracketed. ]]
	Length = 24,
	Thickness = 3,
})

--[[
	Grime: a vertical gradient that stops a panel being one flat value.

	Real surfaces are darker where they meet the floor and lighter where the
	light hits them. One gradient per panel is the whole difference between
	"a rectangle of #0D0C0B" and "a surface", and Roblox interpolates it on the
	GPU for nothing.

	Deliberately subtle. The temptation with a texture pass is to make it
	visible; the point of this one is that a player never notices it and would
	notice its absence.
]]
UITheme.Grime = table.freeze({
	TopTransparency = 0.0,
	--[[ 0.38, not 0.22. The gradient existed to stop a panel being one flat
	     value and at 0.22 it was doing that only to an instrument — the point of
	     a surface that darkens toward the floor is that somebody SEES it. ]]
	BottomTransparency = 0.38,
	Rotation = 90,
})

--[[
	── QUARANTINE TAPE ─────────────────────────────────────────────────────────

	Diagonal caution stripes: across the menu's and the vote's paper, on a wave's
	card and on a boss's. Never on a panel, whose title has a line of light under it.

	This is the fourth deliberate break in the three-colour rule, after the
	survivor colours, the bile and the hazard green, and it is the only one that
	is decoration rather than information. It earns that on genre alone: black
	and yellow diagonals are the most recognisable "this area is not safe"
	signal there is, they belong to the same world as a boarded window and a
	spray-painted arrow, and one band of them does more to say what kind of game
	this is than any amount of restraint elsewhere.

	Drawn with a UIGradient rather than a texture — hard-edged keypoint pairs,
	rotated — so it costs no asset, cannot fail to load, and rescales with what it
	is on. Count is capped by Roblox's twenty-keypoint limit on a ColorSequence,
	which is two per band.
]]
UITheme.Stripe = table.freeze({
	Caution = Color3.fromRGB(214, 176, 38),
	--[[ Not the panel colour. The dark half of the tape is darker than anything
	     around it, which is what stops the band reading as a row of yellow
	     dashes floating on the header. ]]
	Dark = Color3.fromRGB(16, 15, 11),
	Count = 8,
	Rotation = 45,
	Height = 6,
	--[[ A hair of transparency. Full-strength yellow at this size pulls the eye
	     off the title it is meant to sit under. ]]
	Transparency = 0.12,
})

--[[
	── THE MENU BACKDROP ───────────────────────────────────────────────────────
	A bare bulb in the dark, behind the main menu, flickering.

	The game is called Fading Light. The one image the menu can afford to carry
	should be the title as a picture, and a bulb that will not hold steady is
	that — it is the thing the survivors are trying to keep on, it is what the
	round's whole atmosphere ramp is about, and it costs one texture.

	── EVERY NUMBER BELOW IS A TREATMENT, NOT THE IMAGE ────────────────────────
	Nothing here edits the asset. The look comes from what is stacked on top of
	it: a tint that pulls the bulb into the interface's own orange and drops its
	brightness, a scrim, a title-safe sheet down the left heavy enough that white
	type stays readable over it, side vignettes (the letterbox's bars and their
	lips are the top and bottom edges), a drift so it is never a still frame, and
	a flicker that drives all of it. That is deliberate — the source stays a
	clean photograph and the grade lives somewhere a person can change it
	without re-uploading anything.

	── THE SCRIM IS NOT DECORATION ─────────────────────────────────────────────
	`DimBright` is the LIGHTEST the backdrop is ever allowed to be: about half
	black in the middle, where nothing is written, and with the title-safe sheet
	about 98% black where the title starts and at least 85% black across the
	word FADING on a 16:9 or 4:3 screen or a phone. The menu draws white
	headline type straight over this, and a background that looks beautiful
	in isolation and eats the word PLAY is a background that has failed.
	Raise it and check the title, not the picture.
]]
UITheme.Backdrop = table.freeze({
	--[[
		The photograph behind the main menu.

		THIS IS AN IMAGE ID AND IT HAS TO BE. It was 111807251881801 for a day,
		which is the DECAL — the wrapper object you get when you upload a picture
		and the id every Creator Store page and inventory tile shows you. An
		ImageLabel wants the image inside that wrapper and draws nothing at all
		when handed the wrapper itself. Both ids are real, both are yours, and
		only one of them renders; nothing about the config can tell them apart.
		To find the right one: open the decal in Studio and read the id off its
		Texture property. MenuBackdrop.verifyImage now fetches this at boot and
		warns by name if it ever fails again, because the way this breaks is a
		black menu that looks like a design decision.

		The grade below was authored against an earlier picture and is
		deliberately left alone, because every number in it is a READABILITY
		constraint rather than a flattering one — the scrim exists to keep white
		headline type legible and the vignette is measured against the menu's own
		two columns. Both hold for any picture. If this one wants a warmer or
		cooler cast, Tint is the number to move and it is the only one here that
		is purely taste.
	]]
	Image = "rbxassetid://78563803199573",

	--[[ Multiplied into the image, so it both grades and darkens. Warm, because
	     the bulb is the only warm thing left in this game's palette and the round
	     spends fifteen minutes taking it away. ]]
	Tint = Color3.fromRGB(178, 138, 96),

	--[[
		How black the sheet over the image sits, at the bulb's darkest and its
		brightest. Transparency, so the BIGGER number is the brighter screen.

		0.44 first, on the argument that the vignette is what makes the type
		readable and the sheet could afford to be light. That argument holds at
		the EDGES and does not hold in the middle: 56% darkened is fine behind
		nothing and marginal behind anything the menu ever grows into the centre
		band, and a background that looks good in isolation and costs a word of
		the interface has failed.

		0.32 took the centre to 68% darkened and the two text columns to 90%,
		with the whole sheet doing the work of keeping the type readable.

		0.48 now, the cold open's regrade: the middle comes up to about 52%
		darkened, so the bulb is plainly the brightest thing in the frame, and
		the job of keeping the title dark has moved to the title-safe sheet down
		the left (TitleSafe*, below). Measured at the bulb's brightest along
		FADING, the widest word on the title's column, from 0.09 of the width
		to its right end: it averages 92% darkened on a 16:9 screen, 86% on a
		4:3 one, where it reaches out to 0.336, and 88% on a 640x360 phone,
		against 89%, 87% and 86% at 0.32 with four vignettes. A 5:4 monitor
		(1280x1024) takes it out to 0.353 and 84%.
		Point by point the column is 98% darkened at its edge, 93% at 0.20 and
		82% at 0.25, and back to the middle's 52% by 0.372; the word PLAY
		starts in the darkest of it. The right-hand column (0.91) is about 84%
		under the right vignette alone. Lower this if the title stops reading
		on the bulb's brightest frame, and check the title, not the picture.

		DimDark moves with it. What sells the flicker is the RATIO between these
		two, not the gap: dropping only the bright end would have made every
		stutter shallower as a side effect of a readability fix, which is the
		kind of change nobody connects to the thing that caused it. 0.48/0.20 is
		the same 2.4 the first pass had.
	]]
	DimDark = 0.2,
	DimBright = 0.48,

	--[[ How much of the tint the flicker takes away at its lowest. Not all of it:
	     a bulb that goes to pure black reads as the game crashing, and the
	     interesting part of a dying filament is that it never quite lets go. ]]
	FlickerDepth = 0.65,

	--[[
		The vignette: how far in from each side the darkness reaches, and how
		black it is at the very edge.

		Left and right only, now. The top and bottom of the frame are the
		letterbox's bars, and the lips on their inner edges (MatteLip, below,
		drawn by UI/MenuCinema) do there what the top and bottom vignettes did:
		a vignette under an opaque bar is darkness nobody can see.

		The extent is chosen against the menu's own layout rather than by eye.
		MainMenuController puts its left column at COLUMN_X = 0.09 and its right
		one at 0.91, so both sit inside a 0.30 vignette, which at 9% across is
		still about two thirds black. 0.30 rather than the 0.34 it was, because
		on the left the title-safe sheet does the heavy lifting, and a wider
		vignette only ate into the bulb's half of the picture.

		The centre band, where the bulb actually is and where the menu writes
		nothing, gets only the sheet — so the picture is brightest exactly where
		there is nothing to read over it and darkest exactly where there is.

		Anything that moves COLUMN_X has to come back to this number.
	]]
	VignetteExtent = 0.3,
	VignetteStrength = 0.06,

	--[[ The drift. The image is drawn oversized so there is somewhere to move to
	     — without the overscan a pan would show the screen behind it — and moves
	     within a fraction of a screen on two slow, deliberately non-harmonic
	     periods so the loop never lines back up and reads as a loop. ]]
	Overscan = 1.09,
	--[[ Where the bulb's glass is in the picture, from the middle of it, in shares of its width.
	     The menu has the picture in the middle of the screen and does not ask; the shop hangs
	     the bulb over a gun (UI/ShopRoom). Another picture: measure it again. ]]
	BulbAt = Vector2.new(-0.01, 0.061),
	DriftAmount = 0.018,
	DriftPeriodX = 37.0,
	DriftPeriodY = 53.0,

	--[[
		THE COLD OPEN'S REGRADE. The photograph above is the user's and stays
		exactly as it is; only the sheet around it changes (DimDark and
		DimBright move in the frame round, keeping their 2.4 ratio).

		TitleSafe is a black sheet down the left, TitleSafeWidth of the screen
		wide: TitleSafeEdge transparency from the edge out to TitleSafeHold of
		its own width (0.17 of the screen), then falling off to clear at
		TitleSafeFalloff of it (0.372). FADING, LIGHT and PLAY stay dark while
		the bulb in the middle comes up, and everything from 0.372 across is
		left to the dim and, near the right edge, its vignette.

		The hold is what keeps FADING at least 85% darkened at the bulb's
		brightest on a 16:9 or 4:3 screen and on a phone (DimBright has the
		numbers, and the 5:4 monitor that falls a point short). A plain ramp
		from the edge could not do it: on a 4:3 screen FADING runs out to
		0.336, nearly where the ramp is clear, and even a ramp black at the
		edge and clear only at the very middle left it at 84%. Lengthening the
		ramp would have darkened the bulb instead, so the sheet holds its edge
		out to 0.17 and falls off over the 0.2 of the screen before 0.372.
		MenuBackdrop leaves the hold out unless it is between 0 and Falloff:
		two keypoints at the same time are an error.

		The top and bottom vignettes became MatteLip-deep lips on the
		letterbox bars (UI/MenuCinema draws them, from MatteLipStrength at the
		bar's edge to clear).

		PhotoDrop moves the photograph down by that fraction of the screen. 0
		until Studio shows the top bar covering the bulb; then 0.065, half the
		bar. The overscan keeps the edge it opens under the bar.
	]]
	TitleSafeWidth = 0.62,
	TitleSafeEdge = 0.1,
	TitleSafeHold = 0.28,
	TitleSafeFalloff = 0.6,
	MatteLip = 36,
	MatteLipStrength = 0.45,
	PhotoDrop = 0,
})

UITheme.SurvivorColors = table.freeze({
	Color3.fromRGB(226, 148, 44), -- orange
	Color3.fromRGB(240, 236, 228), -- white
	Color3.fromRGB(232, 194, 74), -- gold
	Color3.fromRGB(226, 92, 48), -- vermillion
})

--[[
	The same four for PLAYER COLORS on COLORBLIND (SettingsConfig).

	Three of the four above are warm on purpose, and to somebody who does not see
	red and green apart they come out nearly one colour: orange is 8 from gold
	and from vermillion by CIEDE2000, where anything under 10 is hard to tell
	apart on a mark this small. Any two of these are 25 apart or more for all
	three kinds of colour blindness, and all four are at least 5:1 against the
	panel. Teal and violet are the only cold colours in this interface, which is
	why nobody gets them who did not ask. A survivor's number goes in front of
	their name as well, because colour is never the only sign of anything here.
]]
UITheme.SurvivorColorsBlind = table.freeze({
	Color3.fromRGB(255, 170, 20), -- orange
	Color3.fromRGB(240, 236, 228), -- white
	Color3.fromRGB(45, 150, 130), -- teal
	Color3.fromRGB(165, 105, 255), -- violet
})

--[[ Silhouettes seen through geometry. This is the most important single piece
     of the L4D interface and it deserves its own tuning. ]]
UITheme.Outline = table.freeze({
	TeammateTransparency = 0.35,
	TeammateOccludedOnly = true, -- solid only when they are actually hidden
	IncapTransparency = 0.0, -- a downed teammate is always fully visible
	IncapPulseSpeed = 2.4,
	PinnedColor = Color3.fromRGB(206, 46, 32),
	ItemColor = Color3.fromRGB(226, 148, 44),
	ItemMaxDistance = 90,
	TeammateMaxDistance = 900,
	OutlineThickness = 0.22,
})

-- ── Type ────────────────────────────────────────────────────────────────────
-- Oswald is a condensed grotesque and is as close to the L4D lockup as the
-- built-in Roblox families get. SpecialElite is a battered typewriter face,
-- used only for chapter cards where the game is pretending to be a poster.
UITheme.Font = table.freeze({
	Display = Enum.Font.Oswald,
	Heading = Enum.Font.Oswald,
	Body = Enum.Font.RobotoCondensed,
	Numeric = Enum.Font.RobotoCondensed,
	Stencil = Enum.Font.SpecialElite,

	--[[
		What a PANEL is titled in, as distinct from what a chapter card is.

		The interface read as a clean modern app rather than as a game about a
		city that has stopped working, and type was most of the reason: every
		heading in it was the same condensed grotesque, set small, on a hairline.
		That is the house style of a settings screen.

		Stencil is the answer and it cannot be the answer everywhere — a battered
		typewriter face is unreadable at body sizes and exhausting in quantity.
		So it is scoped to the one place per screen that says what the screen IS.
		Everything below the title stays Oswald, which is what keeps the panel
		legible while the header carries the genre.
	]]
	Sign = Enum.Font.SpecialElite,
})

UITheme.TextSize = table.freeze({
	Tiny = 12,
	Small = 14,
	Body = 17,
	Large = 22,
	Heading = 30,
	Display = 54,
	Title = 84,
})

--[[
	FontFace: the cold open's type, and the repo's first. Read by the menu and
	the map vote.

	Built-in families only, so nothing here can fail to load. The three paths
	are the ones Roblox's Font reference lists. A weight a family does not ship
	falls back to the nearest one WITHOUT an error, so the weights are chosen
	from what the families carry: Oswald has Medium and Bold, Roboto Condensed
	has Light, Regular and Bold with italics (no Medium, which is why Credit
	is Regular), Special Elite has Regular. Check them in Studio.

	FADING and LIGHT stay on Font.Stencil: the brand, shared with WaveFx.
]]
UITheme.Face = table.freeze({
	-- PLAY, mode and map names, countdowns, NEXT:.
	Headline = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
	-- Nav labels, buttons, the one-sheet's mode.
	Label = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Medium),
	-- The kicker, headings, tags, subtitles, STARRING, dossier lines.
	Credit = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Regular),
	-- Map blurbs.
	Quote = Font.new(
		"rbxasset://fonts/families/RobotoCondensed.json",
		Enum.FontWeight.Regular,
		Enum.FontStyle.Italic
	),
	-- Stamps, card numbers, file-tab keycaps.
	Typed = Font.fromEnum(Enum.Font.SpecialElite),
})

--[[
	── SHAPE ───────────────────────────────────────────────────────────────────

	How round a thing is, by what it is.

	The HUD, the mini games' boards and every panel were square boxes with thick
	grey lines, braced at the corners and taped under the title. The two people who
	play it every evening asked for a better shape and no rough edges. So a box is
	round by its size, its line is thin and quiet until it has something to say, a
	bar has round ends, and what underlines a title is a line of light.

	The bigger the thing the rounder its corner, so that a key cap on a card on a
	board still reads as one family. The main menu's own page and the map vote are
	not part of this: they are paper on a wall (docs/LOOK.md) and stay cut square.

	Reference pixels, like every size in here. Widgets.round, edge and glow draw it.
]]
UITheme.Shape = table.freeze({
	Piece = 6, -- a key cap, a chip, a tag, a small sign
	Row = 8, -- a row of a list, a button with a word on it
	Tile = 12, -- a hotbar slot, a key of a keypad, a card in a grid
	Card = 14, -- a card that stands on the HUD by itself
	Modal = 22, -- a panel or a board of its own

	-- The line round a box, and how see-through it is while it is the resting grey.
	Edge = 1.5,
	EdgeRest = 0.45,

	--[[ A colour down the left of a card (whose card it is, what state it is in): a
	     short round pill standing clear of the corner instead of a bar cut square
	     along the whole side. ]]
	StripeWidth = 4,
	StripeInset = 6,

	-- The line of light under a title: full in the middle, gone at both ends.
	Glow = 2,
	GlowFade = 0.14,
})

-- ── A party's people (UI/PartyFace) ─────────────────────────────────────────
UITheme.Party = table.freeze({
	--[[ READY. The one green in the menu: everything else there that is lit is
	     orange, and a tick the color of a button is a button. ]]
	Ready = Color3.fromRGB(104, 190, 108),
	--[[ Behind a face, one for each person by their UserId. Dark enough for a white
	     letter, and none of them the menu's orange or READY's green. ]]
	Plates = table.freeze({
		Color3.fromRGB(52, 88, 104),
		Color3.fromRGB(118, 58, 48),
		Color3.fromRGB(86, 66, 112),
		Color3.fromRGB(52, 92, 82),
		Color3.fromRGB(116, 82, 44),
		Color3.fromRGB(104, 56, 84),
	}),
})

-- ── Layout ──────────────────────────────────────────────────────────────────
UITheme.Layout = table.freeze({
	ScreenMargin = 22,
	PanelPadding = 10,
	ElementGap = 6,
	--[[ Cut square: the main menu's page and the vote, and what a controller has
	     selected on them. Everything else is round by its size (UITheme.Shape). ]]
	CornerRadius = 0,
	--[[ Two, not one, for a line round something square: a hairline is a diagram of a
	     box, two pixels is a box. A round one has Shape.Edge. ]]
	BorderThickness = 2,

	--[[ A panel of the team, and what stands between two. Their lines are drawn
	     outside them, so of the six there are three to be seen: at four the two lines
	     ran beside each other as one thick one. ]]
	SurvivorPanelWidth = 214,
	SurvivorPanelHeight = 40,
	SurvivorPanelGap = 6,
	HealthBarHeight = 9,

	AmmoPanelWidth = 190,
	AmmoPanelHeight = 76,

	--[[ The hotbar's own size lives here rather than privately in HudController
	     because UI/TouchLayout has to stand the on-screen pad ABOVE it, and a
	     second copy of the number is how the pad ended up eight pixels on top of
	     the ammo counter. One definition, two readers. ]]
	--[[ Squarer than they were. Left 4 Dead's item slots are close to square
	     tiles, and the wide rectangles this replaced read as list rows — which is
	     also 100 studs of screen width saved on a phone. ]]
	HotbarSlotWidth = 78,
	HotbarSlotHeight = 58,

	ItemSlotSize = 46,
	ItemSlotGap = 6,

	--[[ The pause button in the top-right corner. Here rather than privately in
	     PauseController for the same reason the hotbar's size is: the kill feed
	     occupies that exact corner and has to step aside for it, the touch pad's
	     top row has to stop under it, and a second copy of the number is how the
	     first two ended up drawn on top of each other. One definition, three
	     readers. ]]
	PauseButtonSize = 40,

	--[[ The Dollars line above the ammo counter (on a phone it is inside that
	     panel instead: HudController's placeWallet). Here rather than privately
	     in HudController because the round-start loadout picker has to sit ABOVE
	     the whole bottom-right stack — hotbar, ammo panel, wallet — as the touch
	     pad does (UI/TouchLayout), and a second copy of this number is how the
	     picker ended up drawn across the ammo counter on a phone. One
	     definition, three readers. ]]
	WalletHeight = 20,

	--[[ A button's name on a key cap: LB at the end of a row of tabs. Widgets.keySign.
	     Round and thin-edged, as the button on the controller is. ]]
	KeySignHeight = 16,
	KeySignPad = 6,
	KeySignRadius = 6,
	KeySignEdge = 1.5,
})

--[[
	Modal panel chrome — the shape every full-screen panel in this game shares.

	Settings, the shop, the loadout screen and the pause menu were each built
	from their own private copy of these numbers, and they drifted: three
	different header heights (38, 44, 44), four different scrim opacities (0.35,
	0.45, 0.45, 0.55), three panel transparencies, two row heights. Nobody
	notices any single one of those. Everybody notices that the screens do not
	feel like they came from the same game.

	One definition, four readers. A screen still owns its own WIDTH and its own
	maximum height — a shop with two columns genuinely needs more room than a
	pause menu with three buttons — but nothing below that line is a per-screen
	decision, and Client/UI/Widgets.panel is what actually builds it.
]]
UITheme.Panel = table.freeze({
	--[[ How much of the world a modal hides. Deep enough that type over it stays
	     readable against a muzzle flash, shallow enough that a player can still
	     see the horde arriving behind it. ]]
	Scrim = 0.45,
	--[[ And over the main menu, where there is no horde to keep in sight, only
	     words: they read through the foot of the panel, across its own. ]]
	ScrimOverMenu = 0.12,

	--[[ Not quite opaque. A hair of the world coming through is what keeps a
	     panel reading as something laid OVER the game rather than as a screen the
	     game was replaced by. ]]
	Transparency = 0.04,

	--[[ The title bar: name on the left, CLOSE on the right, a line of light
	     underneath. 44 is sized by the CLOSE button rather than by the type — it
	     is the panel's way out on a phone, and a thumb needs something to hit. ]]
	HeaderHeight = 44,
	--[[ The tabs of SETTINGS and SHOP. Taller where a thumb presses them: one that
	     lands a little low is on the first row, which changes a setting or picks
	     a gun without a question. ]]
	TabHeight = 30,
	TabHeightTouch = 44,
	-- What a finger needs either way: 42 points on the smallest phone, where a reference pixel is three quarters
	-- of one. What is drawn smaller is pressed as if it were this large (Widgets.reach). 0 leaves it as it is drawn.
	Thumb = 56,
	-- A card that comes by itself looks for a place that is free, where the glass is touched (UI/FreeSpot). Off: at
	-- the top in the middle, whatever is there.
	StepAside = true,
	FooterHeight = 40,
	CloseWidth = 84,

	--[[ A list row, by input scheme. A finger is not a cursor. On the phone where
	     the touch height matters, the whole panel is being drawn at the 0.75 scale
	     floor — so 56 reference pixels is 42 real ones, not 56. ]]
	RowHeight = 44,
	RowHeightTouch = 56,

	--[[ The two fills anything raised off a panel is allowed to have.

	     `RaisedFill` is a surface you can PICK — a loadout card, a weapon slot, a
	     pause entry. `ActionFill` is the one thing on a panel that COMMITS: BUY,
	     SET ACTIVE. It is denser so that on a screen full of pickable rows the
	     button that spends money is not just another row.

	     These were 0.3, 0.35, 0.35 and 0.15, 0.15, 0 across four files. ]]
	RaisedFill = 0.3,
	ActionFill = 0.15,

	--[[ Hairline. A scrollbar here is a position readout rather than a control:
	     every scrolling surface in this interface is also draggable and
	     wheel-driven, so the bar only has to say where you are. ]]
	ScrollBarWidth = 3,

	--[[ How much of the viewport height a panel may take. The remainder is scrim,
	     and seeing some of it is how a player knows the thing is a panel and that
	     clicking outside will close it. ]]
	HeightScale = 0.86,

	--[[ Every button of the game goes dark for as long as it is held, and none is
	     silent (Client/UI/Widgets.button). Off, each has only what its own screen
	     gives it, as up to alpha 79z. ]]
	PressEverywhere = true,
	-- How much of a held button is still seen through the dark on it.
	PressSheet = 0.62,
})

--[[
	The pause list (UI/PauseController), and what LEAVE MATCH asks first.

	AskWhenOut is for somebody who is out of lives in Classic or Campaign: the round still pays them if they
	stay to its end, so leaving costs them what it costs anybody. Off, they go at the first press.
]]
UITheme.Pause = table.freeze({
	AskBeforeLeaving = true, -- off: LEAVE MATCH leaves at once
	AskWhenOut = true,
	AskSeconds = 6, -- and nobody has answered: it is the list again
	--[[ LEAVE comes up under the finger that asked, and takes no press that began before this. ]]
	LeaveAfter = 0.35,
	StayShare = 0.62, -- of the row: the middle of LEAVE MATCH, where it was pressed, is on STAY
})

-- ── Crosshair ───────────────────────────────────────────────────────────────
-- Four ticks that open with the weapon's current cone of fire. The crosshair IS
-- the spread readout; a player should never have to be told their accuracy.
UITheme.Crosshair = table.freeze({
	Thickness = 2,
	Length = 7,
	MinGap = 3,
	MaxGap = 46,
	GapPerDegree = 5.2, -- studs of gap per degree of spread
	Color = Color3.fromRGB(238, 234, 226),
	HitColor = Color3.fromRGB(255, 255, 255),
	KillColor = Color3.fromRGB(206, 46, 32),
	Transparency = 0.15,
	-- The dark line round each tick, so it is there on a pale wall as well.
	EdgeColor = Color3.fromRGB(8, 8, 7),
	EdgeTransparency = 0.35,
	EdgeThickness = 1,
	SmoothSpeed = 18,

	--[[ What SETTINGS > CROSSHAIR has to choose from. The numbers above are the
	     look it starts with, and WHITE and NORMAL are two of them: Color and
	     Thickness. The other colours are bright and pale enough to find in the
	     dark, and none is near the red a kill flashes or the gold of a headshot
	     kill (Hitmarker). ]]
	Colors = table.freeze({
		WHITE = Color3.fromRGB(238, 234, 226),
		GREEN = Color3.fromRGB(120, 255, 130),
		CYAN = Color3.fromRGB(110, 235, 255),
		PINK = Color3.fromRGB(255, 140, 225),
	}),
	Thicknesses = table.freeze({ THIN = 1, NORMAL = 2, THICK = 3 }),
	-- The two grounds the settings panel shows it on: this game's dark, and pale stone by day.
	SampleDark = Color3.fromRGB(14, 13, 12),
	SamplePale = Color3.fromRGB(198, 190, 174),
})

-- ── The scope ───────────────────────────────────────────────────────────────
--[[ What an eye at a scope sees (UI/ScopeView). Every share is one of the round picture's width, so it is
     the same scope on a phone and on a large screen. ]]
UITheme.Scope = table.freeze({
	-- How much of the screen's height the picture takes, and of its width at the most.
	Height = 0.94,
	Width = 0.98,

	-- Seconds in which the eye comes to the glass and leaves it. The black closes in from this many
	-- times the picture's width, and from this share of the way on the cross is there.
	Comes = 0.12,
	Leaves = 0.08,
	Open = 1.7,
	MarksFrom = 0.35,

	Black = Color3.fromRGB(2, 2, 3),
	-- The corners between the circle and the square round it: less than this would let one through. In so
	-- many rings.
	Corner = 0.215,
	Rings = 3,
	-- How much larger than the square what is black round it is.
	Outside = 6,

	-- The cross: thin lines, a pixel for every so many of the picture, and thick posts from three sides.
	Line = Color3.fromRGB(7, 7, 8),
	LineClear = 0.08,
	ThinEvery = 500,
	PostFrom = 0.24,
	PostWide = 0.0085,
	-- One mil dot after the other between the middle and a post.
	Dots = 4,
	DotWide = 0.0075,

	-- What is lit in the middle of it, in the player's crosshair color.
	LitClear = 0.05,
	TickLong = 0.014,
	TickGap = 0.005,

	-- The glass is darker toward its rim, in so many steps, and the rim catches a little light.
	Shades = 12,
	ShadeWide = 0.06,
	ShadeClear = 0.905,
	Rim = Color3.fromRGB(58, 58, 64),
	RimWide = 0.0035,
	RimClear = 0.45,

	--[[ The shadow of an eye that is off to one side: so many rings behind the black, how clear each is and
	     how far its edge is soft; how far they come in at the most, how fast the view turns then
	     (radians a second), and how quickly they follow, in seconds. ]]
	Moons = 8,
	MoonClear = 0.8,
	MoonSoft = 0.05,
	MoonWide = 0.26,
	MoonMost = 0.13,
	MoonAt = 2.2,
	MoonEase = 0.09,
})

-- ── Hitmarkers ──────────────────────────────────────────────────────────────
-- Three distinct marks so a player can tell a body hit, a headshot and a kill
-- apart from peripheral vision alone, without reading a number.
UITheme.Hitmarker = table.freeze({
	Size = 15,
	HeadshotSize = 21,
	KillSize = 26,
	Thickness = 2,
	Duration = 0.18,
	KillDuration = 0.3,
	NormalColor = Color3.fromRGB(238, 234, 226),
	HeadshotColor = Color3.fromRGB(255, 176, 66),
	KillColor = Color3.fromRGB(206, 46, 32),
	--[[
		A headshot that KILLS, which is the one outcome the game had no mark for.

		The kill mark is red and the headshot mark is orange, and until now a
		headshot kill drew the red one — so the single most rewarded act in the
		game, the one the main menu teaches and the one the head's multiplier exists
		for, produced exactly the same feedback as a body shot that happened to
		finish something off.

		The orange is for a head that was hit and lives, which is what the first of
		two from a pistol is. So the two have to be told apart at a glance: orange
		says again, gold says done.

		Bright gold rather than a blend of the two: this is the good outcome, and
		it should not read as a shade of either half.
	]]
	HeadshotKillColor = Color3.fromRGB(255, 214, 92),
	RotationOnKill = 45, -- the kill mark is an X, not a cross
	ScalePunch = 1.5,
})

--[[
	How hard a kill lands, by what died.

	Every kill in this game used to feel identical: the same red X, the same
	tick, the same 35ms freeze, whether it was the three-hundredth Common of a
	horde or the Tank the whole team had been fighting for a minute. That is the
	flattest thing about killing here — the one moment that should land hardest
	is indistinguishable from the ones that should not.

	`Weight` is 0-1: how much of the heavy treatment a kill of that class earns.
	A Common is deliberately 0, because it has to be. Commons die three hundred
	times a round and anything that shakes the screen or holds the mark for them
	stops being a reward within ninety seconds and becomes the reason somebody
	quits. The escalation only means something if the floor stays flat.

	Read by HitmarkerController (mark size, duration, which cue plays) and by
	CameraController (how much trauma). One table so a Tank cannot end up
	shaking the screen while its mark stays Common-sized.
]]
UITheme.KillFeedback = table.freeze({
	Weight = table.freeze({
		Common = 0,
		Jockey = 0.4,
		Hunter = 0.45,
		Charger = 0.5,
		--[[ Lighter than the pinning specials, and deliberately so. These three
		     are fragile and are meant to die fast; a full special-weight thump
		     every time somebody clips a Spitter would flatten the difference
		     between "I killed the thing that had my teammate" and "I shot the
		     one that was going to spit at me". ]]
		Tongue = 0.4,
		Spitter = 0.3,
		Boomer = 0.35,
		Witch = 1,
		-- The finale bosses. Missing, they fell back to a Common's weight: the
		-- biggest kill of the round got the smallest mark and no shake.
		Metallic = 1,
		BacteriaMonster = 1,
		Tank = 1,
	}),

	--[[ Trauma at weight 1. Shake is trauma SQUARED, so 0.5 here is a quarter of
	     a full-strength shake — a distinct thump on a special, and nowhere near
	     the static that a Tank explosion produces. ]]
	MaxTrauma = 0.5,

	-- Multipliers applied to Hitmarker.KillSize and KillDuration at weight 1.
	SizeGain = 1.55,
	DurationGain = 2.0,

	--[[ Kills closer together than this belong to the same run. 2.5s is long
	     enough to survive a reload and short enough that a streak cannot quietly
	     accumulate across a whole wave. ]]
	StreakWindow = 2.5,
	--[[ Below this the count is not worth saying. Two kills is Tuesday; the
	     number should only appear when something is actually going well. ]]
	StreakMin = 3,
	--[[ StreakHold and StreakY went with the old streak label at 0.62. THE RUN
	     (UI/KillRun.lua) draws the count on a rail beside the crosshair now: it
	     still reads the two above, and everything else about the rail is
	     UITheme.KillRun. ]]
})

-- ── Damage feedback ─────────────────────────────────────────────────────────
UITheme.DamageIndicator = table.freeze({
	Radius = 130,
	Width = 66,
	Height = 12,
	Duration = 1.1,
	Color = Color3.fromRGB(206, 46, 32),
	MaxSimultaneous = 6,

	--[[ How far away, on the flat, a source has to be before it counts as a
	     direction at all. Below this the arrow is suppressed: atan2 of nothing is
	     zero, zero is straight ahead, and an arrow pointing confidently at the
	     horizon because a Spitter's pool is under your feet is worse than no
	     arrow. Two studs is inside a body. ]]
	MinDistance = 2,
})

--[[
	── THE DREAD LAYER ─────────────────────────────────────────────────────────

	Two things, drawn under everything else, on every screen the game has: the
	menu, the round, the results card. They are the difference between a dark
	interface and a frightening one.

	AN EDGE THAT IS ALWAYS THERE. UITheme.Vignette below is a READOUT — it reddens
	as you get hurt and it is honestly blank when you are fine, which is correct
	for a thing whose job is to tell you something. The consequence is that a
	healthy survivor plays inside a perfectly clean rectangle. This is the other
	kind of vignette: black, quiet, permanent, and it never says anything. It is
	there so the screen has edges that close in rather than a border.

	It also BREATHES, on a period slow enough that nobody consciously sees it
	move. That is the whole trick — a still frame reads as a picture and a frame
	that is never quite still reads as a place.

	AND AN IMAGE THAT WILL NOT SIT STILL. Two full-screen gradients at angles that
	do not agree, whose stops are re-randomised several times a second. Where they
	cross they interfere, and the frame develops a slow uneven cast that keeps
	moving — light through dirty glass rather than a clean pane.

	It is NOT film grain and is deliberately not called that. Real grain is
	per-pixel and needs a texture; a UIGradient interpolates smoothly between at
	most twenty stops, so what this can produce is soft banding at a scale of
	tens of pixels, not speckle. Set HazeImage to a seamless noise tile and the
	layer uses that instead — which IS grain — and the gradients are what you get
	for free until somebody uploads one.

	It re-seeds at HazeFps rather than per frame, and that is a look decision
	before it is a cost one: something that changes every frame at 120Hz reads as
	electronic noise, and something that changes fourteen times a second reads as
	a projector.
]]
UITheme.Dread = table.freeze({
	--[[ How far in from each edge the darkness reaches, and how black it is at
	     the very corner. Deliberately shallower and far weaker than the menu
	     backdrop's — that one is protecting headline type over a photograph,
	     this one is under a HUD somebody has to read while being chased. ]]
	EdgeExtent = 0.26,
	EdgeStrength = 0.40,

	--[[ The breath. Eighteen seconds is long enough that it never reads as a
	     pulse; the depth is a fifth of the edge, which is under the threshold
	     where anybody could point at it and say what changed. ]]
	BreathPeriod = 18.0,
	BreathDepth = 0.2,

	--[[ Transparency, so the BIGGER number is the fainter haze — and it wants to
	     be very faint indeed. Two layers at 0.955 each is already at the edge of
	     what anybody notices, which is exactly where it belongs: the moment a
	     player can SEE this it has stopped being atmosphere and started being a
	     filter over their game. ]]
	HazeTransparency = 0.955,
	HazeFps = 14,
	--[[ Angles that share no common factor, so the two layers never line up into
	     one visible band pattern. Parallel or perpendicular is the failure mode. ]]
	HazeAngleA = 73,
	HazeAngleB = 149,
	HazeStops = 18, -- NumberSequence allows 20; the two ends are spent on 0 and 1

	--[[
		A seamless noise tile, if there is one. Empty by default and empty is a
		perfectly good answer — the gradients above are the assetless version.

		Set it and the layers become REAL grain: the tile is repeated at
		HazeTileSize and its offset is jerked to a new random place on the same
		clock, which is per-pixel speckle rather than soft banding. That is the
		better effect and it costs one upload; it is not the default because a
		missing or unloaded image is a broken square over somebody's HUD, and an
		atmosphere layer must never be able to do that.
	]]
	HazeImage = "",
	HazeTileSize = 128,

	--[[ On a phone or a tablet, how strong the edges are. Over 1 because they are
	     the only edges there: OverlayController's own four bands (GRIT) are left
	     off a handheld to save the blending, and 1.15 is as dark as the two sets
	     were together (0.55 of these and GRIT's 0.30). ]]
	MobileScale = 1.15,
})

UITheme.Vignette = table.freeze({
	HurtStart = 0.45, -- health fraction at which the edges start to redden
	MaxIntensity = 0.62,
	IncapIntensity = 0.8,
	PulseSpeed = 1.6,
	Color = Color3.fromRGB(120, 12, 12),
})

-- ── Motion ──────────────────────────────────────────────────────────────────
-- Everything animates fast. A HUD element that takes 300ms to appear is a HUD
-- element the player has already stopped looking for.
UITheme.Motion = table.freeze({
	FastIn = 0.08,
	FastOut = 0.14,
	Normal = 0.2,
	Slow = 0.35,
	Cinematic = 0.9,
	Easing = Enum.EasingStyle.Quad,
	EasingDirection = Enum.EasingDirection.Out,
})

--[[
	── THE MOTION PASS ─────────────────────────────────────────────────────────

	Everything from Feel down to ShopFx is one piece of work and is kept together
	so it reads as one: the interface learning to MOVE, after a long time of
	arriving in a single frame. docs/UI_MOTION.md is the map; this is the dial
	board, and UI/UiMotion and UI/Stage are the machinery every table below is
	read through.

	One rule holds it together. Anything that switches on in this game STRIKES,
	like a failing fluorescent tube — on, off, on, off, on — because the game is
	called Fading Light and that is the one motion its title already makes. The
	wave pips are tubes, the boss bar strikes on, the finale lockup is the menu's
	logo, the results poster is lit from above. Every other number here is a
	supporting part to that one gesture: how far a stamp drops, how long a count
	rolls, how hard a panel jolts.

	Units throughout: reference pixels (see Scale below), seconds, and
	TRANSPARENCY for anything that reads as an alpha — so the bigger number is the
	fainter one, as it is everywhere else in this file.

	Not one new colour. Every tint these effects use is a token that already
	exists above — Color, Stripe, Hitmarker's kill golds, the survivor colours —
	and red still means only one thing. A tuning number a single feature needs
	and nobody else reads stays a local in that feature's own module; what is
	here is what more than one file, or a designer, has reason to find.
]]

--[[
	The signature, and the handful of numbers every effect shares. Read by
	UI/UiMotion, which is where they are played.

	A strike is a list of on/off durations that ends ON for good. Both patterns
	below are the same gesture at two speeds, and which one an element gets is
	not taste: StrikeFast is for things under 200 reference pixels in both
	directions — a pip, a bar's stroke, a short label — and StrikeSafe is for
	anything larger. A large area that flashes more than three times a second is
	a photosensitivity hazard, and StrikeSafe cannot, whatever it is drawn on.

	Under REDUCE MOTION a strike becomes one plain fade of ReducedFade, and the
	punches, shakes and sweeps that use the rest of this table do nothing.
]]
UITheme.Feel = table.freeze({
	-- on .04, off .05, on .03, off .06, on: three on-edges in 0.18 s.
	StrikeFast = table.freeze({ 0.04, 0.05, 0.03, 0.06 }),
	-- The same, slowed so the on-edges land 0.32 s and 0.40 s apart.
	StrikeSafe = table.freeze({ 0.12, 0.20, 0.14, 0.26 }),
	ReducedFade = 0.2,
	--[[ A rolling number's tick, at most this many a second. Above about
	     fifteen a run of ticks smears into a buzz, and the count stops
	     sounding like counting. ]]
	TickRate = 12,
	PunchTime = 0.14,
	-- How many swings a UI jolt makes before it settles on its base.
	ShakeCycles = 2.5,
	--[[ The one shine the game allows, on a survivor panel's bar (BarFx):
	     half-width of the bright band, and its transparency at the centre.
	     There are no glints on titles anywhere. ]]
	SweepBand = 0.10,
	SweepPeak = 0.25,
})

--[[
	UI/Stage's rules for who gets the middle of the screen, and when.

	Two bands are contended. Focus is the band at 0.30 of the height: the wave
	posters, the cleared card, the Last Light lockup, the countdown and the IN
	THE LIGHT box. Top is the TopStack strip the boss card claims. Below
	ShareHeight those are the same pixels, so Stage folds Top into Focus rather
	than let two moments draw over each other.

	ShareHeight is worked out, not picked. The card's strip starts at
	TopStack.top("Boss"): ScreenMargin 22, plus WaveController's round block
	(BLOCK_HEIGHT 84), plus ElementGap 6 = 112. Anywhere it is not compact the
	card is Marquee.BandHeight 72 + LineStrip 22 tall, so it ends at 206. The
	countdown is TextSize.Title 84 + Small 14 + ElementGap 6 = 104 tall, centred
	at 0.30, so its top is at 0.30 x height - 52. The two clear each other only
	when 0.30 x height - 52 >= 206: a height of 860. A 540-pixel phone or a small
	tablet is 720 at the 0.75 floor, where a card that did not wait would hide
	the countdown's caption whole. The compact card (56 + 18) would clear it from
	794 up, but it is only ever drawn below CompactHeight, where it cannot.

	What 860 leaves alone, on purpose. The IN THE LIGHT box is 13 pixels taller
	than the countdown at each end, so up to 903 its top brackets reach into the
	bottom of the card's line strip; and a tense tick swells the countdown to
	1.2, which below 883 tucks the top of its caption under the strip for about
	an eighth of a second. At 900, the reference height of every desktop window
	from 675 to 1215 tall, the brackets overlap the strip by one pixel. Folding
	the lanes up there would hold every desktop's boss card behind every
	countdown for the sake of a bracket corner, and the brackets draw over the
	card by design (DisplayOrder.LastLight).

	CompactHeight is a different line. It is where things are drawn at their
	phone sizes: the card's smaller band, the IN THE LIGHT box with no team row,
	the poster's short tape. 620 is the same line the main menu switches to its
	phone layout on (MainMenuLayout's COMPACT_HEIGHT). Every compact screen
	shares; a screen between the two shares at its desktop sizes.

	Priority: a higher number cuts a lower one; equal or lower waits its turn.
	Grace is how long past its own length a moment may hold a band before Stage
	takes it back regardless, so an owner that errors before it releases cannot
	wedge the middle of the screen for the rest of the round.
]]
UITheme.Moment = table.freeze({
	CompactHeight = 620,
	ShareHeight = 860,
	Priority = table.freeze({ LastLight = 5, Wave = 4, Boss = 3 }),
	Grace = 1.0,
})

--[[
	THE RUN: the kill count that rides beside the crosshair while a streak is
	alive. Read by UI/KillRun.

	Geometry first, because everything else has to fit inside it. The rail runs
	from RailOffset to RailOffset + RailWidth right of centre — 64 to 120 — which
	clears the crosshair at full spread (53), the kill diamond (59), the damage
	arrows from 124 and the waypoint ring at 156. KillFeedback.StreakWindow and
	StreakMin still decide what a streak IS; this table only decides how one
	looks and sounds.

	Commons stay flat here too. A run is a number getting bigger and a tick
	getting higher — never a word, never a shake, never the headshot gold.
]]
UITheme.KillRun = table.freeze({
	RailOffset = 64,
	RailWidth = 56,
	SlideFrom = 84,
	SlideTime = 0.08,
	FirstPunch = 1.5,
	StepPunch = 1.3,
	MultiPunch = 1.6,
	TierPunch = 1.6,
	PunchTime = 0.10,
	TierPunchTime = 0.16,
	MultiWindow = 0.25,
	MultiMin = 3,
	Tiers = table.freeze({ 10, 25, 50 }),
	FuseHeight = 3,
	FuseWarn = 0.6,
	--[[ The kill cue's ladder: up PitchStep a kill, capped at PitchCap, with
	     PitchJitter either side so a long run does not read as a scale being
	     played. Clear of every other cue on the same samples — see
	     AudioConfig.UI. ]]
	PitchStep = 0.025,
	PitchCap = 1.30,
	PitchJitter = 0.01,
	MoneyPunch = 1.2,
	MoneyPunchTime = 0.08,
	EndPunch = 1.3,
	FadeDelay = 0.25,
	FadeTime = 0.30,
})

--[[
	CRIT & CONFIRM: the kill diamond, the struck-through kill tag, and the one
	stacked damage number a boss gets. Read by UI/KillConfirm and
	HitmarkerController.

	RingTo is 84 for a reason that is not about looks: the diamond is a square
	turned 45 degrees, so at 84 its half-diagonal is 59 pixels and it ends inside
	THE RUN's rail at 64. RailClear and RailBand keep the kill tag out of that
	rail, and out of the diamond's own reach on the left (UI/KillConfirm's
	keep-out box). None of it fires for a Common — KillFeedback.Weight is
	what decides which kills have earned it.
]]
UITheme.KillConfirm = table.freeze({
	RingFrom = 28,
	RingTo = 84,
	RingTime = 0.20,
	RingStroke = 2,
	Pool = 3,
	TagHold = 0.5,
	TagRise = 10,
	TagFade = 0.25,
	StrikeDelay = 0.04,
	StrikeTime = 0.08,
	StrikeThickness = 2,
	RailClear = 60,
	RailBand = 40,
	HeavyPop = 1.4,
	HeavyPopTime = 0.06,
	BossStackWindow = 0.6,
	BossStackChase = 20,
	BossPunch = 1.15,
	BossPunchTime = 0.05,
})

--[[
	BREAK THE TANK: the boss bar's damage trail, its quarter notches, the enrage
	jolt, the shatter on the kill, and the strike-on intro. Read by UI/BossBreak
	and BossBarController.

	The shard counts come in pairs because a phone gets the smaller one
	(Device.pick), and ShardPool is the ceiling on shard Frames that exist at
	all — enough for an enrage crack and a kill landing together, and not one
	more. Only the 25% notch jolts the bar, and only with screen shake on.
]]
UITheme.BossBreak = table.freeze({
	TrailDelay = 0.5,
	TrailChase = 12,
	TrailAlpha = 0.45,
	TrailFlashGap = 0.35,
	TrailFlashTime = 0.06,
	-- The white the fill's tip turns when your own round lands: how fast it goes, and how near the boss it must land.
	EdgeDecay = 8,
	EdgeRange = 12,
	Notches = table.freeze({ 0.75, 0.5, 0.25 }),
	NotchFlash = 0.10,
	CrackShards = 6,
	CrackShardsMobile = 4,
	EnrageShards = 12,
	EnrageShardsMobile = 8,
	KillShards = 14,
	KillShardsMobile = 8,
	ShardPool = 26,
	ShardGravity = 700,
	ShardLife = 0.6,
	ShardFade = 0.25,
	--[[ A shard this far below the bar is culled. It is what keeps the
	     shatter inside the top strip on a phone instead of raining into the
	     middle of the screen. ]]
	ShardFloor = 60,
	CountPunch = 1.25,
	CountPunchTime = 0.12,
	EnrageJolt = 6,
	EnrageJoltMobile = 3,
	JoltTime = 0.18,
	KillFlash = 0.06,
	StrikeLine = 2,
	StrikeWipe = 0.10,
	StrikeHoldName = 0.6,
	SlotHold = 0.9,
	--[[ How long the bar may sit unlit under a boss card (Stage's Top lane)
	     before it strikes on anyway. ]]
	IntroMaxWait = 2.5,
	IntroType = 0.15,
	IntroFlood = 0.40,
	IntroSettle = 0.25,
})

--[[
	BLEED BARS: what a survivor panel does when its health moves. Read by
	UI/BarFx, the only code that animates a panel's chrome.

	Three thresholds, in HP, decide how loud a hit is: MinDrop grows a chunk,
	FlashMin flashes the border, JoltMin jolts the panel. A Common's swipe stays
	quiet, a pounce flashes, a Tank punch shakes — the escalation KillFeedback
	gives kills, given to the hits you take. Pill decay never reaches MinDrop in
	a frame, so it never sets any of it off.
]]
UITheme.BarFx = table.freeze({
	ChunkDelay = 0.5,
	ChunkChase = 12,
	ChunkAlpha = 0.3,
	ChunkAlphaWarm = 0.35,
	FlashGap = 0.35,
	FlashTime = 0.06,
	MinDrop = 1,
	FlashMin = 8,
	JoltMin = 20,
	JoltPx = 5,
	JoltTime = 0.20,
	StripeFlash = 0.10,
	BorderFlash = 0.25,
	BorderThick = 3,
	ShineTime = 0.35,
	ReviveBorder = 0.30,
	UpTime = 1.0,
	RevivePunch = 1.06,
	RevivePunchTime = 0.14,
	--[[ A teammate going down: keyframes in pixels, played across
	     DownJoltTime. It ends on 0, so the panel always lands on its base. ]]
	DownJolt = table.freeze({ 6, -5, 3, -2, 0 }),
	DownJoltTime = 0.25,
	DownFlash = 0.30,
})

--[[
	TAPE SLAM and CLEAR STAMP: the wave posters, the cleared card and its tally,
	and the Last Light lockup. Read by UI/WaveFx.

	StartTotal is a wave poster's whole life, and it is also how long the poster
	holds the Focus band through UI/Stage. The *At keys are beats, in seconds
	from the poster's first frame. The *Compact keys are the tape on a phone,
	where 640 pixels of it would run off both edges.
]]
UITheme.WaveFx = table.freeze({
	TapeWidth = 640,
	TapeHeight = 14,
	TapeWidthCompact = 360,
	TapeHeightCompact = 10,
	TapeIn = 0.10,
	TapeOut = 0.14,
	TitleAt = 0.08,
	TitleFrom = 1.40,
	TitleTime = 0.16,
	LandDrop = 3,
	LandTime = 0.06,
	SubtitleAt = 0.22,
	TypeRate = 70,
	SlabAlpha = 0.3,
	StartTotal = 1.84,
	ClearedTitleFrom = 1.25,
	ClearedTitleTime = 0.14,
	StampAt = 0.10,
	StampFrom = 2.2,
	StampFromShort = 1.6,
	StampTime = 0.12,
	StampRotation = -6,
	StampThud = 4,
	SparkAt = 0.25,
	SparkTime = 0.35,
	SparkSize = 6,
	SparkArc = 80,
	TallyAt = 0.30,
	TallyTime = 0.8,
	TallyTimeShort = 0.5,
	TallyWait = 0.5,
	NoneDownAt = 1.15,
	NoneDownPunch = 1.35,
	NoneDownTime = 0.12,
	ClearedHold = 2.2,
	ClearedHoldShort = 1.6,
	--[[ The clears that get the whole ceremony: the first three, the boss
	     waves and the last breather. Every other clear is the short version —
	     no thud, no stamp sound, no ticks — because fifteen identical
	     celebrations is how a celebration becomes a loading screen. ]]
	FullClears = table.freeze({ 1, 2, 3, 5, 8, 11, 14 }),
	--[[ The Last Light lockup's slab. On a phone WaveFx shrinks it until it
	     cannot cover the pip row. ]]
	LockupSlab = 140,
	LockupSlabAlpha = 0.15,
	LockupLightAt = 0.10,
	ChainAt = 0.82,
	ChainStep = 0.04,
	SurviveAt = 0.90,
	SurvivePunch = 1.3,
	LockupHold = 2.2,
	LockupFade = 0.30,
	LockupTotal = 2.5,
})

--[[
	FIFTEEN TUBES: the wave pips as a row of lights that the cleared card's spark
	switches on, one a wave. Read by UI/WaveTubes.

	Every number here lives inside a pip's own 13x4 footprint. The halo is a
	child of the track and never of the row, so the row stays 251 pixels wide
	and nothing that measures it — TopStack, the boss bar — moves a pixel.
]]
UITheme.Tubes = table.freeze({
	HaloHeight = 10,
	HaloNewest = 0.72,
	HaloOld = 0.90,
	HaloBloomFrom = 0.45,
	BloomScale = 1.8,
	BloomTime = 0.35,
	CoolTime = 0.35,
	-- A round bead, and a round-ended dash: three is the least that is not a square speck on a phone.
	SparkWidth = 6,
	SparkHeight = 6,
	CircuitTime = 0.25,
	CircuitWidth = 7,
	CircuitHeight = 3,
	CircuitPulse = 0.15,
})

--[[
	MARQUEE: the card a boss arrives on. Read by MarqueeController.

	It waits for the Focus band (MaxWait, then it gives up), types the name,
	holds, and slides out — and the boss bar strikes on in the same strip as it
	goes, which is the whole hand-over: the two never touch each other, they
	both ask UI/Stage. The edge pulse is DARK, never red, because red on this
	screen is damage. Trauma is the camera kick on arrival and is skipped under
	REDUCE MOTION. A second boss of the same kind inside PackWindow is a x2 on
	the card that is up, not a second card.
]]
UITheme.Marquee = table.freeze({
	BandHeight = 72,
	BandCompact = 56,
	BandAlpha = 0.1,
	LineStrip = 22,
	LineStripCompact = 18,
	LineStripAlpha = 0.25,
	TapeHeight = 6,
	SlideIn = 0.12,
	SlideOut = 0.14,
	NameAt = 0.10,
	TypeInterval = 0.035,
	UnderlineHeight = 4,
	UnderlineTime = 0.20,
	LineAt = 0.45,
	Hold = 1.35,
	RareExtra = 0.6,
	MaxWait = 3.0,
	FoldWindow = 0.6,
	EdgeDepth = 90,
	EdgeSide = 120,
	EdgePeak = 0.65,
	EdgeTime = 0.45,
	Trauma = 0.35,
	PackWindow = 8,
	PackPunch = 1.6,
	PackPunchTime = 0.12,
	PackHold = 1.0,
	ResolveWindow = 0.3,
	ResolveRadius = 30,
})

--[[
	LAST LIGHT: the finale. Read by LastLightController — the IN THE LIGHT box,
	its two round brackets, the beam and the team row — and by WaveController for
	the clock.

	FinaleWindow is the last forty seconds, when the flare is down and the clock
	starts asking you to stand in it. The beam is drawn UNDER the HUD
	(DisplayOrder.LightBeam) because it is light falling on the scene rather than
	a readout, and nothing a player has to read may sit beneath it.
]]
UITheme.LastLight = table.freeze({
	FinaleWindow = 40,
	BoxWidth = 300,
	BoxHeight = 130,
	BoxWidthCompact = 260,
	BoxHeightCompact = 110,
	BracketThickness = 3,
	BracketAllIn = 5,
	BracketFrom = 30,
	BracketPunch = 1.15,
	BracketTime = 0.10,
	LeaveDrop = 12,
	LeaveTime = 0.15,
	BeamWidth = 240,
	BeamWidthCompact = 180,
	BeamTop = 0.86,
	BeamLit = 0.80,
	BeamFade = 0.2,
	PipWidth = 18,
	PipHeight = 6,
	PipGap = 6,
	PipPop = 1.5,
	PipPopTime = 0.12,
	AllInFlash = 0.15,
	ReArm = 0.5,
	EvacLaunchScale = 2.0,
	EvacLaunchTime = 0.25,
	EvacPulse = 1.3,
	EvacPulseTime = 0.12,
})

--[[
	LIFELINE: a beacon for a teammate who needs you, and the one SAVED stamp that
	credits a rescue. Read by LifelineController.

	Radius 206 puts the beacons of teammates who are off the screen outside every
	other ring on it — damage 130, waypoint 156, its caption 182. One who is on
	the screen has theirs over their body: the outline through the walls says
	where they are, and not that they need you. OnScreenInset is where the screen
	ends for that, a tenth in from each side. On a phone the ring flattens to an
	ellipse CompactRy of the height tall. StampY and CreditY are the two places a rescue is credited: where the
	REVIVE bar you were holding just emptied, and where YOU ARE DOWN used to be.
]]
UITheme.Lifeline = table.freeze({
	Pool = 5,
	Radius = 206,
	CompactRy = 0.28,
	Beacon = 28,
	Stroke = 2,
	CrossLength = 14,
	CrossThickness = 4,
	BarHeight = 4,
	Pop = 1.6,
	PopTime = 0.14,
	Breathe = 0.12,
	OnScreenInset = 0.1,
	HideInside = 6,
	BottomClear = 116,
	DownCooldown = 1.5,
	DeadCollapse = 0.2,
	DeadHold = 1.5,
	WallyLinger = 4,
	WallyStrikeFade = 0.6,
	StampY = 0.63,
	CreditY = 0.58,
	StampFrom = 1.6,
	StampTime = 0.12,
	StampRotation = -3,
	StampHold = 0.8,
	-- With what it was worth on it as well there is a second line to read.
	WorthHold = 1.5,
	CreditHold = 1.2,
	StampFade = 0.2,
	StampSlabAlpha = 0.3,
})

--[[
	THE DEBRIEF: the results poster revealed in beats rather than all at once,
	under a working light. Read by UI/ResultsReveal.

	The *At keys are seconds after RoundEnded, and StrikeShift delays the whole
	run on a victory so the light can strike first. The poster has eight seconds
	to itself before the vote covers it, so the beats are spent to put the
	buttons up by 2.2 and let the award card land after the last badge. The
	Light* keys are transparencies for the poster's top light — a win, a wipe and
	an extraction each leave it in a different state — and the Compact* keys are
	the phone layout this poster never had.
]]
UITheme.Reveal = table.freeze({
	StrikeShift = 0.24,
	LightHeight = 0.62,
	LightAlpha = 0.88,
	LightWipe = 0.92,
	LightExtracted = 0.70,
	LightExtractedRest = 0.90,
	LightExtractedTime = 0.6,
	LightDieAt = 2.2,
	SlamScale = 2.2,
	SlamTime = 0.12,
	SlamJolt = 6,
	SlamJoltTime = 0.2,
	RuleDrop = 8,
	RuleTilt = 3,
	VerdictAt = 0.30,
	VerdictRate = 60,
	RuleAt = 0.55,
	RuleTime = 0.2,
	LinesAt = 0.70,
	LineSlide = 24,
	LineGap = 0.08,
	LineTime = 0.14,
	PayoutAt = 0.90,
	CountMin = 0.8,
	CountMax = 1.6,
	LandPunch = 1.12,
	LandTime = 0.2,
	LandFlash = 0.3,
	BreakdownTime = 0.25,
	RowsAt = 1.00,
	RowStagger = 0.07,
	RowSlide = 40,
	RowTime = 0.14,
	CellCount = 0.35,
	BadgesAt = 1.70,
	BadgeGap = 0.18,
	BadgeWidthMin = 92,
	BadgeWidthMax = 150,
	BadgeHeight = 20,
	BadgeRotation = -4,
	BadgeFromRotation = -12,
	BadgeFrom = 1.9,
	BadgeFromCompact = 1.5,
	BadgeTime = 0.10,
	BadgeFlash = 0.15,
	BadgeNudge = 2,
	OwnRest = 1.08,
	ButtonsAt = 2.20,
	ButtonRise = 10,
	ButtonTime = 0.14,
	AwardAfterBadges = 0.25,
	AwardAfterPayout = 0.2,
	ReducedAt = 0.2,
	ReducedTime = 0.35,
	CompactRowHeight = 26,
	CompactNameWidth = 0.40,
	CompactButtonHeight = 56,
	CompactDockX = 0.58,

	--[[ YOUR BEST under what was reached, or NEW BEST (UI/BestLine). `Best = false` takes both away.
	     BestAt is its beat, after REACHED and TIME have slid in. ]]
	Best = true,
	BestAt = 0.95,
})

--[[
	The death card. NameKiller has it say what got the player (UI/KilledBy); false, it is YOU ARE
	DEAD for everybody. Within is how many seconds the death and the word who did it may lie apart.
]]
UITheme.Death = table.freeze({
	NameKiller = true,
	Within = 1,
})

--[[
	LEVEL UP: the award card counting its XP into the bar and stamping LEVEL N
	on the first crossing. Read by AwardController and UI/LevelStamp.

	The card lands on a spring (DropSpeed, DropDamping) once the debrief's last
	badge has, counts, stamps once, and is gone by LeaveBy — 7.7 seconds after
	RoundEnded, because the vote opens at eight and a toast must never sit on
	top of it.

	DropDamping is 0.7, not the 0.55 first written down beside the landing it
	was meant to produce: one overshoot of about 6 px, settled by about 0.3 s.
	Through Shared/Util/Spring's step over the card's real 138-px fall, 0.55
	overshot by 13 px at 60 fps (16 at 144) and was still moving at half a
	second — and on a phone, where the card docks 4 px above the scoreboard's
	header, that bounce dipped it into the header. 0.7 overshoots 2.3 px at
	60 fps and 4.7 at 144, and is at rest by about 0.4 s.
]]
UITheme.AwardFx = table.freeze({
	DropSpeed = 18,
	DropDamping = 0.7,
	CountAt = 0.30,
	CountMin = 0.7,
	CountMax = 1.4,
	CrossHold = 0.06,
	LabelRoll = 0.14,
	LabelSlide = 12,
	StampWidth = 170,
	StampHeight = 40,
	StampFrom = 2.4,
	StampRest = 1.25,
	StampTime = 0.10,
	StampHold = 0.6,
	StampRotation = -6,
	StampSettle = 0.2,
	StampSlot = 0.8,
	BumpPunch = 1.4,
	ShockWidth = 290,
	ShockHeight = 80,
	ShockTime = 0.3,
	Jolt = 4,
	JoltTime = 0.2,
	DetailFade = 0.14,
	ScripCount = 0.4,
	HoldAfter = 2.4,
	MinShow = 1.2,
	LeaveBy = 7.7,
	CompactHeight = 72,
	DockY = 92,
})

--[[
	LIGHTS ON: the title switching on, and PLAY and the nav row feeling physical
	under a mouse, a pad and a thumb alike. Read by UI/MenuIntro, UI/MenuFeel
	and MenuBackdrop.

	ChromeFloor is how far the fixture's chrome — LIGHT, its rule, PLAY's bar and
	brackets — dims with the backdrop in a brown-out. The words themselves never
	dim: FADING, PLAY and the nav labels are read, not lit.
]]
UITheme.MenuFeel = table.freeze({
	FocusScale = 1.03,
	PressScale = 0.97,
	ReleaseScale = 1.03,
	NavPressScale = 0.97,
	NavReleaseScale = 1.02,
	SpringSpeed = 22,
	SpringDamping = 0.6,
	BracketPush = 6,
	BarFocusWidth = 8,
	PullKick = 6,
	PullBlink = 0.55,
	PullBlinkTime = 0.05,
	SurgeIdle = 7,
	SurgeTime = 0.3,
	SurgeSize = 24,
	NavRise = 2,
	UnderlineTime = 0.12,
	ChromeFloor = 0.3,
	IntroHold = 0.04,
	--[[ {at, length, level}: when a flick fires, how long it holds, and how
	     bright the backdrop goes for it. One, and then it catches: with a
	     second one between them the picture changed five times in half a
	     second, and three in any second are the most a whole screen may.
	     ReturnFlick is what a return from a round gets. ]]
	IntroFlicks = table.freeze({ table.freeze({ 0.12, 0.07, 0.75 }) }),
	IntroOnAt = 0.55,
	IntroRamp = 0.25,
	--[[ LIGHT, from IntroOnAt: on with the bulb, out once when that is over, and on
	     for good. With the flick before it that is never a fourth change in
	     one second, and the photograph comes on in the same frame (ArtAt). ]]
	IntroStrike = table.freeze({ 0.66, 0.10 }),
	KickerAt = 0.40,
	KickerTime = 0.3,
	FadingFrom = 1.10,
	FadingTime = 0.14,
	RuleAt = 0.70,
	RuleTime = 0.20,
	PlayAt = 0.80,
	PlaySlide = 24,
	PlayBarTime = 0.12,
	BracketInset = 0.40,
	BracketOvershoot = 0.06,
	BracketTime = 0.14,
	NavAt = 0.95,
	NavStagger = 0.06,
	NavRiseFrom = 10,
	NavTime = 0.14,
	ReturnFlick = table.freeze({ 0.06, 0.05, 0.6 }),
	ReturnLength = 0.6,
	ReducedFade = 0.4,
	--[[ The cold open's beats (UI/MenuIntro): the letterbox closes from
	     BarsAt over BarsTime (outCubic) as the gate fades in, and the NOW
	     SHOWING sheet's photograph comes on at ArtAt, silently, as LIGHT does. ]]
	BarsAt = 0.30,
	BarsTime = 0.5,
	ArtAt = 1.31,
})

--[[
	LAST TEN: the lobby clock's final ten seconds, the lights going down as the
	round starts, and the winning map lighting up. Read by UI/LastTen (the menu's
	countdown), UI/LobbyClock and UI/VoteWinner.

	Final is where the ticks get heavier: three, two, one. PushAt is when the
	winning map's art starts its slow push in, after the header has slammed.
]]
UITheme.LastTen = table.freeze({
	Final = 3,
	TickPunch = 1.10,
	FinalPunch = 1.25,
	PunchDecay = 0.28,
	BandHeight = 6,
	ChipBand = 4,
	BandDraw = 0.14,
	BandCrawl = 0.25,
	PowerDownLead = 0.5,
	PowerDownTime = 0.5,
	--[[ The lights-out never reaches black. A fully dark backdrop reads as a
	     crash (docs/LOOK.md), so it bottoms out here, and comes back on its own
	     after Recover if the round never starts. ]]
	PowerFloor = 0.15,
	Recover = 2.0,
	IgniteTime = 0.6,
	LoserScale = 0.95,
	LoserDim = 0.5,
	LoserTime = 0.14,
	WinnerAt = 0.06,
	WinnerScale = 1.06,
	WinnerSpeed = 22,
	WinnerDamping = 0.55,
	HeaderAt = 0.10,
	HeaderPunch = 1.5,
	HeaderTime = 0.10,
	YouPickedPunch = 1.3,
	PushAt = 0.20,
	PushScale = 1.08,
	PushDrift = 0.03,
})

--[[
	THE COLD OPEN: the main menu framed as the first shot of a film. Read by
	UI/MenuCinema (the letterbox, its gate and the subtitles), UI/FilmGrain (the
	scratches and the dust, on the menu and on the vote) and MainMenuController
	(LIGHT's halation). Reference px, seconds, and transparency as everywhere:
	the bigger number is the fainter one.

	The bars fill margins the layout already leaves empty. The top one is
	TopBarFrac of the height less TopBarLess (115 at 900, 60 at 480); the
	bottom one runs from the nav row's band (navTop) to the foot, 120 tall at
	every height.

	The grain is "a balance": it has to be seen on a phone and never watched.
	About one scratch is on screen at a time and a few specks a frame, at
	0.15 to 0.30 opacity, and all of it draws UNDER the words (MenuCinema puts
	it below the content layer), so it can never cross a line of text or a
	button. Under Reduce Motion it is not drawn at all.
]]
UITheme.Cinema = table.freeze({
	TopBarFrac = 0.13,
	TopBarLess = 2,
	GateInset = 28,
	GateLength = 18,
	GateThickness = 2,
	GateTransparency = 0.55,
	GrainFps = 12,
	Scratches = 3,
	--[[ As many slots as a desktop: with two, a phone went a third of the time
	     with no scratch on screen at all, which is not the balance asked for.
	     The specks stay halved; seven frames is plenty on a small screen. ]]
	ScratchesTouch = 3,
	ScratchWidth = 2,
	-- Per idle scratch, per grain tick.
	ScratchChance = 0.06,
	ScratchLifeMin = 0.3,
	ScratchLifeMax = 1.5,
	-- Fractions of the grain's height.
	ScratchLengthMin = 0.5,
	ScratchLengthMax = 1.0,
	ScratchJitter = 2,
	ScratchTransparencyMin = 0.79,
	ScratchTransparencyMax = 0.85,
	Specks = 14,
	SpecksTouch = 7,
	SpeckMin = 2,
	SpeckMax = 4,
	SpeckChance = 0.35,
	-- A speck that is dust (Background) rather than a hole (TextPrimary).
	SpeckDarkChance = 0.3,
	SpeckTransparencyMin = 0.7,
	SpeckTransparencyMax = 0.78,
	SubtitleSize = 17,
	SubtitleRate = 45,
	SubtitleHold = 8,
	SubtitleFirst = 1.9,
	SubtitleFade = 0.2,
	SubtitleStroke = 0.35,
	SubtitleStrokeThickness = 1.5,
	-- The line's centre sits SubtitleLift above navTop; it needs SubtitleRoom under PLAY.
	SubtitleLift = 36,
	SubtitleRoom = 52,
	SubtitleGap = 24,
	HalationThickness = 2,
	HalationTransparency = 0.55,
})

--[[
	NOW SHOWING: the one-sheet beside PLAY (UI/MenuTonight), tonight's map as
	a film poster with the countdown at its foot. Reference px.

	Width is Width of the screen, clamped to WidthMin..WidthMax and never past
	WidthCap of it, so the sheet's left edge stays at 0.60 W or more and a gap
	always separates it from the mode cards, which end at 0.59 W (0.30 W and
	0.61 W on a phone). It runs from Gap under the top bar to BottomGap over
	navTop, no taller than HeightCap times its width, centred when capped.

	Rows stack from the top (header, still, name, pips) and the countdown block
	from the foot; the optional rows (STARRING, the dossier lines, the blurb)
	go in, in that priority, only while they fit between them. ShortBelow is
	the sheet height under which the countdown drops to NumberRowShort and the
	message takes the caption's place. scripts/campaign_lobby.py checks that
	the fixed rows fit at every height and aspect.
]]
UITheme.Tonight = table.freeze({
	Width = 0.28,
	WidthMin = 300,
	WidthMax = 440,
	WidthCap = 0.31,
	WidthCompact = 0.3,
	Gap = 24,
	GapCompact = 8,
	BottomGap = 6,
	HeightCap = 1.6,
	Pad = 16,
	PadCompact = 8,
	HeaderRow = 24,
	HeaderRowCompact = 18,
	RowGap = 8,
	RowGapCompact = 4,
	StillAspect = 2.2,
	StillMaxCompact = 104,
	-- On a desktop, of the sheet's height: a short, wide window crops the still instead.
	StillMaxFrac = 0.34,
	NameRow = 58,
	NameRowCompact = 34,
	PipSize = 10,
	PipGap = 4,
	PipRow = 14,
	NumberRow = 90,
	NumberRowShort = 60,
	NumberRowCompact = 58,
	CaptionRow = 18,
	CaptionRowCompact = 16,
	MessageRows = 3,
	MessageLine = 17,
	ShortBelow = 520,
	StarringRow = 18,
	StarringMax = 4,
	DossierRow = 18,
	BlurbLine = 20,
	BlurbRows = 2,
	Fill = 0.06,
	PushScale = 1.06,
	PushPeriod = 24,
	PushSteps = 200,
	DecidedPoll = 0.5,

	-- Between the foot of the number's row and the caption under it.
	CaptionGap = 4,
	-- The corner brackets stand this far inside the sheet's edge; a phone's sheet has none.
	BracketInset = 6,

	--[[ The sheet's type. A TextSize is the height of a whole line, not of its
	     letters: Oswald's capitals stand 0.55 of it and Roboto Condensed's 0.60,
	     so a size here can be taller than its row above and the letters still
	     have air. The map's name steps down to fit a narrow sheet, never under
	     NameSizeMin. Nothing here is bigger than PLAY, on a phone or off one
	     (MainMenuLayout.PLAY_TEXT). ]]
	HeaderSize = 15,
	HeaderSizeCompact = 14,
	ModeSize = 24,
	ModeSizeCompact = 20,
	NameSize = 80,
	NameSizeCompact = 44,
	NameSizeMin = 22,
	LineSize = 16,
	StarringSize = 17,
	StarringSizeCompact = 16,
	PlayersSize = 16,
	NumberSize = 100,
	NumberSizeShort = 72,
	CaptionSize = 16,
	CaptionSizeCompact = 15,
	MessageSizeShort = 14,
})

--[[
	The four mode one-sheets on the mode page (UI/ModeCards). Reference px.
	Each motif is drawn in a MotifWidth x MotifHeight design box and scaled to
	the room the card leaves it, never past MotifScaleMax. Every motif part is
	under 200 px at any scale, so its strikes use Feel.StrikeFast.
]]
UITheme.ModeCard = table.freeze({
	Fill = 0.25,
	Pad = 14,
	PadCompact = 10,
	NumberSize = 14,
	NumberRow = 18,
	TitleRow = 58,
	TitleRowCompact = 34,
	TitleMin = 22,
	--[[ The pitch: three lines of PitchSize. On a card lying down it has the whole width, so two
	     do, and it stands closer to the lines over and under it. It shows on cards at least this
	     tall, standing and lying, and never on a phone. ]]
	PitchRow = 52,
	PitchAt = 300,
	PitchRowLying = 35,
	PitchGapLying = 4,
	PitchAtLying = 160,
	MetaRow = 16,
	MotifWidth = 160,
	MotifHeight = 110,
	MotifScaleMax = 1.6,
	TubeWidth = 8,
	TubeHeight = 30,
	TubeGap = 6,
	TubesPerRow = 5,
	TubeCascade = 0.03,
	SquareSize = 12,
	SquareGap = 6,
	BandWidth = 6,
	PostWidth = 6,
	PostHeight = 40,
	PostGap = 20,
	MastHeight = 60,
	LampSize = 10,
	WireThickness = 2,
	-- One of the four on EVERY MAN's card: the head, and the body under it.
	FigureHead = 16,
	FigureBody = 24,
	FigureHeight = 44,
	FigureGap = 14,
	-- A card this many times as wide as it is tall has its motif beside its title.
	LyingAt = 1.3,
	-- Lower than these a card goes without the line at its foot, and without its number.
	FactsAt = 116,
	NumberAt = 80,
	TitleSizeLying = 58,
	SlideFrom = 32,
	SlideTime = 0.16,
	Stagger = 0.04,
	FocusTime = 0.14,
	CurrentBar = 3,
	--[[ SlideFrom on a phone, where the last card stands a fiftieth of the width
	     from the sheet, 17 at 640x360 and 20 on an iPhone 14: from further off
	     than this it would come out from under it. ]]
	SlideFromCompact = 12,
	-- Under this a motif is a smudge: the card goes without.
	MotifScaleMin = 0.4,
	--[[ A photograph for a mode's card, over all of it and behind its words, in
	     place of the drawing.

	         image  its Image id, "rbxassetid://" and the number, or "" to keep the
	                drawing. One that will not load leaves the drawing where it was.
	         shape  how many times as wide as it is tall. A script cannot ask a
	                picture that, so it has to be right here.
	         x, y   what in it the card is about, as a share of its width from the
	                left and of its height from the top, on a card lying down (a
	                tablet's, a phone's). The card has that in its middle, or as near
	                to it as the picture's edge allows, whatever is asked: nothing of
	                a card is ever left empty.
	         left,  what of its width an upright card shows, a computer's: from here
	         right  to here, all of it, over the words and never behind them. The
	                closer together the two, the bigger the picture; 0.44 apart it
	                just reaches the top of the card, and further apart its sky is
	                drawn out up to there.

	     docs/ASSET_WISHLIST.md says what makes a good one and how to put it in. ]]
	Pictures = table.freeze({
		-- The helicopter's cabin and the four people under it.
		Campaign = table.freeze({
			image = "rbxassetid://140535780770701",
			shape = 16 / 9,
			x = 0.5,
			y = 0.5,
			left = 0.29,
			right = 0.73,
		}),
		Classic = table.freeze({ image = "", shape = 16 / 9, x = 0.5, y = 0.5, left = 0.28, right = 0.72 }),
		-- Two of the survivors, and all of the Tank they face.
		Versus = table.freeze({
			image = "rbxassetid://93742356640033",
			shape = 16 / 9,
			x = 0.5,
			y = 0.5,
			left = 0.21,
			right = 0.97,
		}),
		-- The four who are in front, and the crowd between them.
		EveryMan = table.freeze({
			image = "rbxassetid://122728557660128",
			shape = 16 / 9,
			x = 0.5,
			y = 0.5,
			left = 0.26,
			right = 0.88,
		}),
	}),
	--[[ What a photograph is multiplied by on a card nobody is looking at, and how
	     clear the dark over it is, from its top edge to its foot: enough for the
	     number and the tag to read, clear where the picture is, and nearly solid
	     under the words. It rises where the title of a card begins, PictureWordsAt
	     of its height down, and on a card whose words begin higher it rises as much
	     higher. A tablet's card, lying down with a line under its title, is mostly
	     words, and has a dark of its own that lets more of the picture by. ]]
	PictureRest = Color3.fromRGB(176, 172, 166),
	PictureShade = table.freeze({
		{ 0, 0.4 },
		{ 0.16, 0.86 },
		{ 0.46, 0.8 },
		{ 0.72, 0.22 },
		{ 1, 0.06 },
	}),
	PictureWordsAt = 0.605,
	PictureShadeLying = table.freeze({
		{ 0, 0.4 },
		{ 0.3, 0.86 },
		{ 0.52, 0.34 },
		{ 1, 0.2 },
	}),
	--[[ An upright card has its picture over the words. How far the picture's foot goes
	     down behind the top of the title, how it runs out into the card's own ground
	     on the way there (how clear it is, from its top edge to its foot), how much of
	     its top is the sky that is drawn out over what is left above it, and the dark
	     over all of that: only the number and the tag need any. ]]
	PictureUnder = 22,
	PictureRunsOut = table.freeze({ { 0, 0 }, { 0.8, 0 }, { 1, 1 } }),
	PictureSky = 0.08,
	PictureShadeUpright = table.freeze({ { 0, 0.4 }, { 0.16, 0.86 }, { 1, 0.86 } }),
	-- The dark edge round every word over a photograph, which may be white just there.
	PictureEdgeClear = 0.35,
	-- The focus brackets stand this far outside the card.
	BracketOut = 4,
	--[[ The heading row over the cards: how clear its buttons' plates are, their
	     words and the page's name, and how many characters a second the name
	     types on at. ]]
	HeadingFill = 0.1,
	HeadingSize = 25,
	HeadingLabelSize = 17,
	HeadingRate = 45,

	--[[ The cards' type, by line height as in Tonight. A title steps down to
	     fit its card, never under TitleMin. A tag on a card narrower than
	     TagWrapAt has two lines to fit JOIN IN PROGRESS in. ]]
	TitleSize = 80,
	TitleSizeCompact = 44,
	PitchSize = 17,
	PitchSizeMin = 14,
	MetaSize = 14,
	MetaSizeMin = 12,
	TagSize = 14,
	TagWrapAt = 200,
})

--[[
	THE MAP VOTE, AS CASE FILES (UI/MapVoteController, UI/VoteCaseFile and the
	pure UI/VoteBoardLayout). The fit block is mirrored line for line by
	scripts/vote_board.py, which reads this table, so every fit number stays a
	plain literal here.

	The fit: inside the vote's usable rect (its own AbsoluteSize over the scale
	factor), with nothing above max(TopMin, the top-bar inset + TopClear), it
	tries the TOP shell (a header band and a footer) and the SIDE shell (a
	column on the left), grids of 1, 2 and 3 rows, and keeps the arrangement
	with the largest photo. GrowRoom of each card's size is left round the
	block for VoteWinner's 1.06 spring and its overshoot. A card's photo sits
	inside a border of BorderFrac of its width, over a strip of StripFrac of
	its height, at an aspect between AspectMin and AspectMax: Crop then trims
	only the sides of the 2.2:1 map art.

	PhotoRest is the photograph's resting tint, about 80%: a tint like
	Backdrop.Tint, not a palette colour. VoteWinner's dim and light ramps are
	measured from it.

	The ambient behind the cards is the focused map's MapConfig backdrop, its
	own wide picture, at AmbientTransparency; a map without one lends its card
	picture, stretched and so fainter, at AmbientCardTransparency. A winner
	with a backdrop comes up to AmbientWinner.
]]
UITheme.VoteBoard = table.freeze({
	CompactHeight = 620,
	TopMin = 66,
	TopClear = 6,
	Margin = 40,
	MarginCompact = 24,
	Gap = 24,
	GapCompact = 14,
	HeaderTop = 104,
	HeaderTopCompact = 64,
	FooterTop = 64,
	FooterTopCompact = 56,
	Column = 300,
	ColumnCompact = 200,
	ColumnPad = 16,
	ColumnPadCompact = 12,
	GrowRoom = 0.07,
	BorderFrac = 0.035,
	BorderMin = 6,
	BorderMax = 14,
	StripFrac = 0.24,
	StripMin = 52,
	StripMinCompact = 40,
	StripMax = 96,
	AspectMin = 1.5,
	AspectMinCompact = 1.4,
	AspectMax = 2.2,
	CardMinShort = 56,
	KickerRow = 16,
	TitleRow = 58,
	TitleRowCompact = 34,
	FuseRow = 26,
	FuseRowCompact = 32,
	SecondsWidth = 56,
	SecondsWidthCompact = 48,
	DecidedWidth = 112,
	DecidedHeight = 24,
	DecidedWidthCompact = 96,
	DecidedHeightCompact = 22,
	TurnoutRow = 18,
	TurnoutRowCompact = 16,
	HintRow = 16,
	RowGap = 8,
	SlipMin = 80,
	ButtonHeight = 44,
	ButtonHeightTouch = 56,
	MenuButtonWidth = 150,
	HideButtonWidth = 104,
	-- ── the look ──
	Fill = 0.06,
	PhotoRest = Color3.fromRGB(212, 204, 191),
	FocusLift = 0.35,
	TapeWidth = 40,
	TapeHeight = 12,
	TapeTilt = 8,
	TapeTransparency = 0.7,
	TabWidth = 30,
	TabFrac = 0.06,
	TabHeightMin = 16,
	TabHeightMax = 24,
	NameMin = 17,
	NameMax = 56,
	NameMaxCompact = 30,
	ObjectiveAt = 60,
	ObjectiveSize = 14,
	TallyMarks = 8,
	TallyWidth = 3,
	TallyGap = 5,
	ShareBar = 6,
	StampTilt = -7,
	StampSize = 30,
	StampWidth = 250,
	StampHeight = 44,
	NextStampTilt = -6,
	NextStampSize = 40,
	DecidedTilt = -5,
	FuseTrack = 4,
	FuseTrackTransparency = 0.6,
	SparkSize = 10,
	UrgentAt = 5,
	AmbientTransparency = 0.55,
	AmbientCardTransparency = 0.7,
	AmbientWinner = 0.35,
	AmbientOverscan = 1.12,
	AmbientDrift = 0.015,
	AmbientPeriodX = 31,
	AmbientPeriodY = 47,
	VignetteExtent = 0.25,
	VignetteStrength = 0.2,
	HeaderScrim = 0.15,
	ColumnScrim = 0.2,
	-- ── the motion ──
	OpenFade = 0.14,
	DealFrom = 24,
	DealTime = 0.18,
	DealStagger = 0.06,
	FuseAt = 0.45,
	FocusTime = 0.14,
	AmbientRest = 0.15,
	AmbientFade = 0.35,
	StampPunch = 1.4,
	StampTime = 0.14,
	NextStampPunch = 1.5,
	TallyPunch = 1.15,
	SparkHz = 14,
	SparkFlicker = 0.4,
	SettledBy = 1,
	ShortenTime = 0.2,
	CloseAfterReady = 0.35,
	CloseFade = 0.22,
})

--[[
	HOW HARD IS TONIGHT? (UI/DifficultyPage and UI/DifficultyCard): four sheets of old
	paper next to each other, each torn by as many claws as HardnessConfig's `marks`
	says, and each darker and warmer than the one before it.

	Sheets is by the number of claws, so a sheet's look follows from the row it stands
	for and nothing here knows an id. Paper is where the lamp falls on it and Shade its
	foot; Ink and Quiet are what is written on it, dark on the two pale ones and light
	on the two dark ones, all of it over 4.5:1 on the paper's darker end. Lip is the raw
	edge of a tear. Burn is how far the dark has come in from the edges (1 is not at
	all). Ragged is how deep the bites out of the edges are, and Bites how many. Width
	and Length are the claws' own, in reference px and as a share of the picture's height, and
	Open says that they came from over the top edge.

	Ember is what glows through the tears of the last sheet and of no other. These are
	paper and fire, not palette colors: nothing else reads them.
]]
UITheme.Difficulty = table.freeze({
	Sheets = table.freeze({
		table.freeze({
			Paper = Color3.fromRGB(219, 207, 178),
			Shade = Color3.fromRGB(184, 169, 136),
			Ink = Color3.fromRGB(38, 31, 24),
			Quiet = Color3.fromRGB(66, 54, 41),
			Lip = Color3.fromRGB(247, 241, 224),
			Burn = 0.72,
			Ragged = 5,
			Bites = 5,
			Width = 11,
			Length = 0.7,
		}),
		table.freeze({
			Paper = Color3.fromRGB(196, 163, 115),
			Shade = Color3.fromRGB(158, 124, 80),
			Ink = Color3.fromRGB(31, 22, 15),
			Quiet = Color3.fromRGB(46, 33, 22),
			Lip = Color3.fromRGB(233, 210, 170),
			Burn = 0.5,
			Ragged = 9,
			Bites = 9,
			Width = 15,
			Length = 0.9,
		}),
		table.freeze({
			Paper = Color3.fromRGB(122, 68, 40),
			Shade = Color3.fromRGB(78, 41, 25),
			Ink = Color3.fromRGB(255, 233, 199),
			Quiet = Color3.fromRGB(236, 207, 170),
			Lip = Color3.fromRGB(196, 132, 86),
			Burn = 0.25,
			Ragged = 13,
			Bites = 14,
			Width = 20,
			Length = 1.02,
		}),
		table.freeze({
			Paper = Color3.fromRGB(43, 27, 21),
			Shade = Color3.fromRGB(24, 15, 12),
			Ink = Color3.fromRGB(255, 188, 104),
			Quiet = Color3.fromRGB(226, 190, 154),
			Lip = Color3.fromRGB(160, 74, 32),
			Burn = 0.1,
			Ragged = 18,
			Bites = 20,
			Width = 27,
			Length = 1,
			Open = true,
		}),
	}),
	-- From the hot end of a tear to where it runs out.
	EmberHot = Color3.fromRGB(255, 190, 92),
	EmberCold = Color3.fromRGB(150, 32, 12),
	EmberHalo = Color3.fromRGB(226, 84, 24),
	-- Masking tape on paper, which is paler than on a photograph.
	Tape = Color3.fromRGB(226, 212, 172),
	TapeTransparency = 0.35,
	-- How much of a sheet is still seen when another one has won.
	Lost = 0.3,
	-- The motion: a sheet's fall, what one claw takes to go through it, and how far the winner stands out.
	RipTime = 0.16,
	RipGap = 0.07,
	WinnerScale = 1.04,
	StampPunch = 1.7,
	StampTime = 0.16,
	Jolt = 5,
	JoltTime = 0.3,
})

--[[
	THE OUTBREAK: the release pass's zombie touches, and there are only a few.
	Read by UI/MenuOutside (the far-off sounds and the dust), UI/MenuCinema
	(their captions, and the cold open's generator), UI/MenuIntro (when the
	generator starts), UI/MenuTonight (the claw marks and the tape on the NOW
	SHOWING sheet), UI/VoteCaseFile (the hand-cut tallies) and
	UI/MapVoteController (the QUARANTINE stamp). Reference px, seconds and
	degrees; transparency as everywhere, the bigger number the fainter.

	DriedBlood is a texture tint, like Backdrop.Tint, not a palette colour, and
	it has exactly two users: the claw grooves and the QUARANTINE stamp. It is
	browner, darker and less saturated than Danger and HealthIncap, and it is
	never on a number, a pressable or anything that moves or changes, so red
	still means only "something is wrong now" (docs/LOOK.md).

	Outside: one far-off event at a time, the first OutsideFirstMin..Max after
	the menu opens, then one every OutsideGapMin..Max. Never during the intro,
	the vote, a covering panel or the Modes page, or with the countdown at
	OutsideQuietBelow or less: a due event then waits OutsideDefer and asks
	again. A sound in flight fades over OutsideHush when any of those starts
	(the countdown from OutsideHushBelow).
]]
UITheme.Outbreak = table.freeze({
	DriedBlood = Color3.fromRGB(132, 58, 42),

	OutsideFirstMin = 20,
	OutsideFirstMax = 35,
	OutsideGapMin = 60,
	OutsideGapMax = 100,
	OutsideDefer = 8,
	OutsideQuietBelow = 14,
	OutsideHushBelow = 10,
	OutsideHush = 0.2,
	OutsidePoll = 0.25,
	-- The heavy one, footfalls overhead: the bulb dips twice, a second apart, {at, level, seconds}.
	Dips = table.freeze({ table.freeze({ 0.25, 0.62, 0.07 }), table.freeze({ 1.3, 0.8, 0.05 }) }),
	DustAt = 0.3,
	DustCount = 8,
	DustCountTouch = 4,
	-- Fractions of the width: clear of the title column and of the one-sheet.
	DustLeft = 0.4,
	DustRight = 0.57,
	-- Above the top bar's inner edge, so the dust comes out from under it.
	DustFrom = 6,
	DustSizeMin = 2,
	DustSizeMax = 3,
	DustTransparencyMin = 0.4,
	DustTransparencyMax = 0.65,
	DustFallMin = 90,
	DustFallMax = 160,
	DustTimeMin = 1.1,
	DustTimeMax = 1.5,
	DustStagger = 0.4,
	DustDrift = 6,
	-- Of each speck's fall; it fades out over the rest.
	DustFadeFrom = 0.6,
	-- How far into the cold start MenuIntro raises the cinema handle's generator flag.
	GeneratorAt = 0.02,

	--[[ The claw marks: a ClawBoxWidth x ClawBoxHeight design box on the sheet's
	     bottom-left corner, scaled by the sheet's width over ClawDesignWidth.
	     Each claw is {x, y, length, thickness, tilt}, its centre in the box. ]]
	ClawBoxWidth = 160,
	ClawBoxHeight = 120,
	ClawDesignWidth = 440,
	ClawLift = 4,
	ClawLiftCompact = 14,
	ClawScaleCompact = 0.45,
	ClawScaleMin = 0.3,
	Claws = table.freeze({
		table.freeze({ 68, 30, 150, 4, -30 }),
		table.freeze({ 79, 41, 176, 6, -32 }),
		table.freeze({ 60, 68, 132, 4, -35 }),
	}),
	--[[ How far the highest claw reaches above the box's bottom, and where the
	     rightmost one ends, in design px. Worked out from Claws: change them
	     together. ]]
	ClawReach = 130,
	ClawSpan = 156,
	--[[ The claws stay ClawGap under the countdown number's row and ClawClear
	     left of the widest right-aligned piece of the countdown block, LAST TEN's
	     tape, ClawReserve wide. ]]
	ClawGap = 4,
	ClawClear = 8,
	ClawReserve = 150,
	ClawGroove = 0.45,
	ClawLip = 0.55,
	ClawLipThickness = 1.5,
	ClawLipLength = 0.85,
	ClawLipOffset = 3,
	-- The thinnest a groove and a lip are ever drawn, in real px.
	ClawFloor = 1.5,
	ClawLipFloor = 1,
	PosterTapeWidth = 56,
	PosterTapeHeight = 14,
	PosterTapeWidthCompact = 40,
	PosterTapeHeightCompact = 12,
	PosterTapeTilt = -3,

	-- QUARANTINE, on the vote's dossier slip: the SIDE shell on a desktop or tablet.
	StampWidth = 132,
	StampHeight = 32,
	StampInset = 10,
	StampTop = 10,
	StampTilt = -8,
	StampSize = 17,
	StampInk = 0.12,
	StampStroke = 0.25,
	StampStrokeThickness = 2,
	StampWear = 63,
	-- While the stamp shows, the slip's first line starts this far down.
	StampClear = 56,
	StampMinWidth = 220,
	StampMinHeight = 180,

	-- Hand-cut tallies: per mark slot, its tilt and its share of the mark's height.
	TallyTilt = table.freeze({ -3, 2, -1, 4, 0, -2, 3, -4 }),
	TallyHeight = table.freeze({ 0.94, 1, 0.9, 0.97, 1, 0.92, 0.98, 0.95 }),
	SlashTilt = -62,
	SlashJitter = table.freeze({ 0, 2, -2, 3, -1, -3, 1, -2, 2 }),
	SlashOver = 3,
})

--[[
	SHOP FLOOR: panels rising in, a shutter for a panel's door, the shop's
	numbers filling and its stamp. Read by Widgets.panel, ShopController,
	ShopShells, ShopTag, WeaponPreview and CareerController.

	ShutterSlats is nine because the slats are drawn by one hard-edged
	UIGradient, two keypoints a slat, against Roblox's limit of twenty.
]]
UITheme.ShopFx = table.freeze({
	RiseFrom = 0.97,
	RiseTime = 0.12,
	ScrimTime = 0.14,
	ShutterTime = 0.20,
	ShutterSlats = 9,
	RailThickness = 3,
	StatTime = 0.2,
	StatStagger = 0.03,
	OwnedFrom = 2.0,
	OwnedTime = 0.10,
	SpinTurns = 1,
	SpinDecay = 0.6,
	BalanceRoll = 0.4,
	CareerFill = 0.35,
	CareerStagger = 0.06,
	PipStagger = 0.05,
	PipFrom = 1.4,
	PipTime = 0.12,
	ClaimPunch = 1.6,
	ClaimFlash = 0.25,
})

--[[
	THE GUN COUNTER: the shop's own place (docs/LOOK.md, "The shop"). A board wall
	at night, one bulb over a counter, and paper.

	The wall is brown because the bulb is: the same warm dark as the menu's
	photograph, so that walking from one into the other is walking across a room.
	What the lamp reaches is Lamp over Wall; what it does not is Background.

	Paper is the off-white of the text, dirtied: a price tag is the one light
	thing on the rack, and so the thing the eye runs along. Ink on it is 11:1.
	PaperFar is the same tag with the lamp a long way off, for a price that cannot
	be paid yet: still paper, still 6:1, and it does not call.

	The shells: Brass is what the gun has, BrassMore what it has over the gun you
	carry, and one you would lose is a hollow ring in Spent. Brightness and shape
	say it, not a second hue: red stays for what is wrong.

	Compact is a phone's layout, below that many reference pixels of height. The
	rack's cells are far over the project's touch row at every size.
]]
UITheme.Shop = table.freeze({
	Wall = Color3.fromRGB(15, 9, 5),
	Lamp = Color3.fromRGB(255, 184, 104),
	Glass = Color3.fromRGB(255, 226, 172),
	Counter = Color3.fromRGB(20, 15, 10),
	CounterTop = Color3.fromRGB(112, 72, 34),
	Shelf = Color3.fromRGB(74, 49, 26),
	Plate = Color3.fromRGB(150, 112, 66),
	Shadow = Color3.fromRGB(94, 71, 44),
	Paper = Color3.fromRGB(206, 192, 160),
	PaperFar = Color3.fromRGB(138, 126, 102),
	PaperWant = Color3.fromRGB(226, 160, 74),
	Ink = Color3.fromRGB(24, 20, 14),
	String = Color3.fromRGB(150, 138, 116),
	Brass = Color3.fromRGB(214, 142, 46),
	BrassMore = Color3.fromRGB(255, 222, 150),
	Spent = Color3.fromRGB(118, 105, 86),
	Empty = Color3.fromRGB(44, 37, 27),
	-- A shell, from its tip to its foot, over whichever brass it is.
	Tip = Color3.fromRGB(196, 150, 122),
	TipFoot = Color3.fromRGB(150, 106, 84),
	CaseFoot = Color3.fromRGB(206, 200, 192),
	-- What old paper has at its foot, where it was handled.
	PaperFoot = Color3.fromRGB(214, 206, 190),
	-- What the lamp does to a gun: on the counter, and on the rack far from it, near it and picked.
	GunLight = Color3.fromRGB(255, 226, 184),
	GunShade = Color3.fromRGB(116, 104, 90),
	RackFar = Color3.fromRGB(196, 188, 176),
	RackNear = Color3.fromRGB(238, 228, 212),
	RackLit = Color3.fromRGB(255, 246, 232),

	--[[ The lamp is the main menu's (UITheme.Backdrop, UI/ShopRoom): its picture, its tint, its
	     flicker and its scratches. What is the shop's own is the sheet over it, the menu's a
	     little lifted and in the same ratio, because nothing is written over the light here;
	     how far down to the counter the bulb hangs; and how dark the gun under it may get when
	     the bulb sags. PhotoLeast is the least width of the picture as a share of the screen's
	     height, so that on a square screen it still reaches the counter. PhotoAspect is wider
	     than the picture is: Crop then always goes by its width, and the bulb is where it is. ]]
	DimDark = 0.33,
	DimBright = 0.8,
	BulbDown = 0.41,
	GunLeast = 0.55,
	PhotoShare = 0.56,
	PhotoLeast = 1.3,
	PhotoAspect = 1.5,
	-- The lamp's light on the wall: how little of it there is when nothing happens, and how far it goes.
	Haze = 0.9,
	GlowReach = 760,

	Compact = 620,
	RackShare = 0.36,
	RackMin = 330,
	RackMax = 590,
	CellWidth = 172,
	CellHeight = 122,
	CellHeightCompact = 92,
	Sign = 34,
	SignCompact = 31,
	ButtonHeight = 58,

	-- ── the motion ──
	-- The chain: lit, out, lit, out, and then it holds (UiMotion.strikeAt).
	Strike = table.freeze({ 0.05, 0.07, 0.04, 0.09 }),
	Dark = 0.12,
	-- A sale: the tag comes off, the stamp lands, the light jumps.
	TearTime = 0.34,
	StampAt = 0.2,
	Flare = 0.3,
	FlareSeconds = 0.7,
	PaintSwap = 0.12,
})

--[[
	THE GUNSMITH (UI/GunsmithController, UI/Gunsmith/*): what lies on the glass in front of the workbench.

	The bench is a real one with a real light on it, and everything that is written is written on something
	that would lie on a bench: masking tape with a marker's words, tags on a string, a sheet on a
	clipboard, a paper target. The family is the shop's: its paper, its ink, its string. Tape is a little
	yellower and lies crooked, by no more than Crook, because here nothing scrolls.

	Better and worse: Better is the project's orange with an arrow up, Worse is dark ink with an arrow
	down. No red, and never by color alone.

	Compact is a phone, below that many reference pixels of height, and any window narrower than Narrow. Tap is
	the least a finger is given on any screen. TapeWide and TapeTall are a tape's, with its two lines inside it. The clipboard is Sheet,
	the button under it Button tall, the target Target square and only where there is room for it.
]]
UITheme.Gunsmith = table.freeze({
	Tape = Color3.fromRGB(218, 201, 154),
	TapeFoot = Color3.fromRGB(222, 212, 194),
	TapeOpen = Color3.fromRGB(230, 152, 58),
	TapeFar = Color3.fromRGB(158, 144, 112),
	Paper = Color3.fromRGB(226, 217, 192),
	PaperFar = Color3.fromRGB(162, 151, 124),
	PaperFoot = Color3.fromRGB(226, 220, 208),
	Rule = Color3.fromRGB(188, 178, 150),
	Ink = Color3.fromRGB(30, 24, 16),
	InkSoft = Color3.fromRGB(92, 78, 54),
	Pencil = Color3.fromRGB(84, 74, 58),
	PencilOld = Color3.fromRGB(150, 140, 116),
	Better = Color3.fromRGB(206, 108, 14),
	Worse = Color3.fromRGB(58, 36, 26),
	Wood = Color3.fromRGB(96, 62, 34),
	WoodEdge = Color3.fromRGB(58, 36, 20),
	Clip = Color3.fromRGB(150, 152, 156),
	ClipDark = Color3.fromRGB(92, 94, 98),
	Label = Color3.fromRGB(166, 34, 28),
	LabelEdge = Color3.fromRGB(112, 20, 18),
	LabelInk = Color3.fromRGB(250, 242, 230),
	Shadow = Color3.fromRGB(8, 5, 3),
	-- The canvas the guns hang in front of, and the shape of one that one has not got, painted on it.
	Canvas = Color3.fromRGB(86, 100, 90),
	Painted = Color3.fromRGB(44, 53, 47),
	-- What is written straight on the wood, and the dark that brings its own ground.
	Chalk = Color3.fromRGB(240, 230, 206),

	Compact = 620,
	Narrow = 700,
	Tap = 56,
	TapeTall = 52,
	TapeLeast = 105,
	TapeMost = 170,
	Word = 21,
	Small = 14,
	Crook = 2.2,
	Teeth = 6,
	Sheet = table.freeze({ Wide = 300, Tall = 404, CompactWide = 236, CompactTall = 318 }),
	Button = 62,
	ButtonCompact = 56,
	Target = 236,
	-- The strip y 0 to this in the middle of the screen is the lobby clock's (UI/LobbyClock).
	ClockTall = 62,
	ClockWide = 206,

	-- ── the motion ──
	-- The dark it opens in, and closes to.
	Dark = 0.16,
	-- A letter of a name, punched.
	Punch = 0.075,
	-- What a player is told stays up so long.
	Say = 3,
	-- How long the way out may take before everything is given back all the same.
	Leave = 0.75,
})

--[[ The paper at the top of the menu about the day Beta goes out (UI/LastCall): the bench's paper and ink, and a rubber
     stamp in the green of an office. ]]
UITheme.LastCall = table.freeze({
	Stamp = Color3.fromRGB(38, 98, 56),
})

--[[ The live ledger on the in-round orders card: pending XP, the level it will
     bank, and the moments (a level, an order, a mark) that light it one at a
     time. Everything it shows is unbanked until the round ends, so it is drawn
     in the pending colours and says PENDING or AT ROUND END in words. ]]
UITheme.Ledger = table.freeze({
	LevelWidth = 70,
	LevelMinText = 10,
	PendingWidth = 60,
	MomentSeconds = 3.0,
	MomentQueue = 3,
	CueGap = 1.0,
})

--[[ The service tag: a level in a box, styled by RecordConfig.gradeFor. Shape
     carries the grade as well as colour (outline, then filled, then barred), so
     it still reads for a player who cannot tell the oranges apart. Heights are
     per surface: debrief rows, RANKS, the menu nameplate and world nametags. ]]
UITheme.ServiceTag = table.freeze({
	Height = 18,
	HeightSmall = 16,
	HeightPlate = 22,
	HeightNametag = 14,
	MinWidth = 22,
	Pad = 8,
	Gap = 6,
	Stroke = 1,
	BarHeight = 2,
	Grades = table.freeze({
		wick = table.freeze({ stroke = UITheme.Color.TextDim, text = UITheme.Color.TextSecondary }),
		candle = table.freeze({ stroke = UITheme.Color.TextSecondary, text = UITheme.Color.TextPrimary }),
		torch = table.freeze({ stroke = UITheme.Color.Accent, text = UITheme.Color.AccentBright }),
		lantern = table.freeze({
			fill = UITheme.Color.AccentDim,
			stroke = UITheme.Color.Accent,
			text = UITheme.Color.TextPrimary,
		}),
		bonfire = table.freeze({ fill = UITheme.Color.Accent, text = UITheme.Color.Background }),
		lighthouse = table.freeze({
			fill = UITheme.Color.AccentBright,
			text = UITheme.Color.Background,
			barAbove = UITheme.Color.Accent,
		}),
		daybreak = table.freeze({
			fill = UITheme.Color.TextPrimary,
			text = UITheme.Color.Background,
			barAbove = UITheme.Color.AccentBright,
			barBelow = UITheme.Color.AccentBright,
		}),
	}),
})

--[[ The menu nameplate, top-right, in reference px: who you are on the left,
     the wallet on the right. Below CompactBelow (reference height) it is one
     row, chip and wallet only, which ends at Top + CompactHeight = 70 and so
     clears the lobby panel's top at 0.15 x 480 = 72 on the smallest phone. ]]
UITheme.Nameplate = table.freeze({
	Top = 44,
	Width = 460,
	Height = 56,
	WalletWidth = 220,
	CareerWidth = 216,
	RuleGap = 12,
	RuleHeight = 40,
	ChipHeight = 22,
	BarY = 31,
	BarHeight = 3,
	LineY = 38,
	--[[ The full plate, y 44 to 100, only where the letterbox's top bar is at
	     least 102 tall: Cinema.TopBarFrac x 800 - TopBarLess is 102, so from
	     800 up the plate sits inside the bar with two to spare. Under it the
	     one-row plate, which the menu centres in the bar instead. ]]
	CompactBelow = 800,
	CompactHeight = 26,
})

--[[ The service record inside CAREER's right column: the ladder rows in their
     sections, then the earned titles. ]]
UITheme.Record = table.freeze({
	RowHeight = 46,
	TitleRowHeight = 34,
	BarHeight = 4,
	ToggleWidth = 150,
	HintWidth = 0.40,
})

--[[ Teammate nametags, in studs and px. Calm = prep, breathers and the end of
     a round: the full tag, far. Active = a wave: chip and name only, near, and
     faded where it would sit on the crosshair. ]]
UITheme.Nametag = table.freeze({
	Width = 200,
	Height = 34,
	ChipHeight = 14,
	StudsUp = 2.4,
	CalmRange = 90,
	CalmFadeFrom = 70,
	ActiveRange = 50,
	ActiveFadeFrom = 35,
	HideWithin = 4,
	ReticleRadius = 64,
	ReticleAlpha = 0.35,
	TickHz = 10,
	MinText = 12,
})

--[[
	PINGS AND MESSAGES: the mark a ping leaves on the world, and the chip over
	somebody who said a line off the wheel. Read by UI/CalloutController; what
	they say is CalloutConfig's.

	A mark is a round-cornered square of the pinger's colour with a dark picture in it,
	which is LIFELINE's beacon turned inside out, at the same 28 px: a thing
	somebody pointed at and a friend who needs you must never look alike. Off the
	screen the two share LIFELINE's ring, and the beacon keeps its place. Clear is
	the air between any two pieces, and Slide how long a mark takes to move over.
	A mark on the crosshair is full strength for ReticleAfter seconds, long
	enough to read, and then steps back the way a nametag does.
]]
UITheme.Callout = table.freeze({
	Mark = 28,
	Picture = 22,
	Stroke = 2,
	Tail = 10,
	Clear = 4,
	ChipPad = 10,
	Pop = 1.5,
	PopTime = 0.14,
	Slide = 0.15,
	ReticleAfter = 1,
})

--[[
	THE MESSAGE WHEEL: eight plates round the middle of the screen while PING is
	held. Read by UI/CalloutWheel.

	RadiusX and RadiusY are the middles of the plates, wider than tall because
	the plates are. Nothing is chosen until the mouse or the thumb has gone
	DeadZone from where it started, and a mouse's travel is only counted up to
	Throw, so turning back the other way answers at once. A stick chooses past
	Stick of its travel, and keeps its choice for StickGrace after it springs
	back: letting go of a stick to say something lets go of both at once.
	Said is how long the chosen plate stays up.
]]
UITheme.Wheel = table.freeze({
	RadiusX = 168,
	RadiusY = 110,
	PlateHeight = 36,
	PlatePad = 14,
	Clear = 12,
	LitScale = 1.12,
	OpenScale = 0.92,
	DeadZone = 24,
	Throw = 90,
	Stick = 0.5,
	StickGrace = 0.15,
	Said = 0.25,
})

UITheme.DisplayOrder = table.freeze({
	--[[ The picture of a scope (UI/ScopeView): under everything, because it stands for the view itself.
	     The dread, the blood on the glass and the whole HUD are as they are without it. Under 0, which
	     is where Roblox has the stick under a player's thumb. ]]
	Scope = -1,
	--[[ What is drawn so that its pictures are here in time (Effects/PaintAhead): a corner of the glass that
	     nobody can see, under everything that is there to be seen. ]]
	PaintAhead = 1,
	--[[ The dread EDGES, under everything including the health vignette. They are
	     the world closing in rather than part of the interface, so they darken the
	     3D view and nothing the player has to read. The main menu does not need
	     them and does not get them — it draws its own, stronger, over its own
	     photograph. See UITheme.Backdrop.VignetteExtent. ]]
	Dread = 4,
	Vignette = 5,
	--[[ What a teammate pointed at or said. Under LIFELINE, so that where a mark
	     and a beacon do meet, the friend who needs help is on top. ]]
	Callouts = 6,
	--[[ LIFELINE's beacons and SAVED stamps. UNDER the HUD and the wave poster
	     on purpose: a beacon is a pointer to somebody, and wherever one happens
	     to cross a readout or an announcement, the thing being read wins. ]]
	Lifeline = 7,
	--[[ The Last Light beam: a column of light from the top edge down to the IN
	     THE LIGHT box. Under the HUD because it is light falling on the scene
	     rather than something to read, and nothing on the HUD may be dimmed by
	     standing in it. ]]
	LightBeam = 9,
	Hud = 10,
	--[[ 11 and 12 are taken without being named here: WaveController draws its
	     poster at Hud + 1 and TouchController its pad at Hud + 2.

	     The boss card sits over all three — a boss arriving is the one
	     announcement that outranks the wave poster — and under the crosshair,
	     which nothing in a fight is allowed to cover. ]]
	Marquee = 13,
	-- The IN THE LIGHT brackets and the team row, over the card for the same reason.
	LastLight = 14,
	Crosshair = 15,
	-- One above the crosshair rather than level with it. Two ScreenGuis on the
	-- same DisplayOrder fall back to sibling order, which is creation order,
	-- which is boot order — and a hit confirmation that sometimes draws under
	-- the reticle is worse than one that never does.
	Hitmarker = 16,
	Prompt = 20,
	Subtitle = 25,
	Overlay = 40, -- incap / death / chapter cards

	--[[ The three layers above the game, in the order they have to cover each
	     other. The menu covers the HUD and the end-of-round card; the map vote
	     covers the menu, because the vote runs UNDERNEATH the scoreboard in time
	     and the scoreboard draws a near-opaque scrim over the whole screen — a
	     vote nobody can see is a vote nobody casts; and the fade covers
	     everything, because a teleport has to end on black. ]]
	Menu = 80,
	Vote = 85,
	--[[ Between the vote and the panels. Above the end-of-round card and the
	     vote because it is a reward for the round both of those are about, and
	     BELOW the shop and the settings panel because those are things the
	     player opened on purpose and a toast must never land on top of one. ]]
	Award = 86,
	--[[ Above the menu and the vote, because everything on this layer is a modal
	     the player opened deliberately, from inside one of them. A settings panel
	     with a vote card drawn through it is a settings panel nobody can read.

	     EIGHT screens share it, not the two this used to name: settings, the shop,
	     the loadout editor, the backpack, career, abilities, play and the vault.
	     They are the same kind of thing and only one is ever open — which is a rule
	     nothing enforces, so anything that needs to know whether one of them is
	     covering it has to ask them all. LoadoutController's COVERING_SCREENS is
	     that list, and it named three of them for a while.

	     REQUISITIONS is one under them. It opens by itself at the ready gate, and
	     whatever PAUSE opens over it has to be in front. ]]
	Settings = 88,
	--[[ The message wheel, over the card that says YOU ARE DOWN, because calling for
	     help is what somebody under it has left to do, and over REQUISITIONS, which
	     opens by itself at the ready gate with PING left on. It never meets the
	     rest: the controls are off under every other panel, the menu and the vote. ]]
	Wheel = 89,
	--[[ Above the shop and the loadout screen, because the lobby countdown has to
	     be readable from INSIDE them. The lobby waits for somebody to pick a mode
	     before it starts counting, precisely so a player can go and spend their
	     dollars first — and a clock that the shop hides is how that turns into
	     being yanked into a round mid-purchase. See UI/LobbyClock. ]]
	LobbyClock = 89,
	--[[ Above those, because the pause menu is what a player reaches for to get
	     OUT of one of them. A pause menu that can end up behind the screen it is
	     meant to escape is worse than no pause menu. ]]
	Pause = 90,
	Fade = 91,
	--[[ Above everything, including the fade. It is the first thing the game
	     draws and the only thing on screen while it runs: a splash with any layer
	     over it is a splash with somebody's HUD bleeding through the studio
	     logo. ]]
	--[[ The dread HAZE, and it is the one thing in this game that draws over the
	     interface on purpose.

	     It is a LENS rather than a layer of UI: the grime is on the glass the
	     whole game is seen through, so a menu that is exempt from it reads as a
	     different, cleaner screen — which is exactly the seam this was added to
	     close. At 4.5% black it costs nothing legible even over body text.

	     Above Fade so a transition to black keeps its texture instead of becoming
	     a clean rectangle at the one moment there is nothing else to look at, and
	     below Splash so the boot logo is the one image in the game that is not
	     seen through dirt.
	]]
	DreadHaze = 92,
	Splash = 100,
})

--[[
	Resolution independence, as one number.

	Every pixel offset in this interface was chosen against a 900px-tall
	viewport. Left alone that is a wall of type on a phone and a postage stamp
	on a 4K display, so anything laying out in offsets carries a UIScale driven
	by this. Clamped at both ends deliberately: below Min the type stops being
	legible at all, and above Max the HUD starts eating the play space, which on
	a big display is the whole reason you bought the display.

	Client/UI/ScaleLayer is the machinery; this is the contract it and the main
	menu share, so two independently built layers land on the same factor.
]]
UITheme.Scale = table.freeze({
	ReferenceHeight = 900,
	--[[ The floor is set by LEGIBILITY, not by how much fits. A phone in
	     landscape is around 390px tall, so every scale below about 0.75 renders
	     TextSize.Tiny under nine real pixels — beneath what anyone can read on a
	     handset at arm's length while being shot at. At 0.75 the smallest type in
	     the interface lands at exactly 9px and TextSize.Small at 10.5px, which is
	     the point of the whole exercise.

	     It cannot go higher: a 640x360 phone at this floor is 480 reference
	     pixels tall, and there the NOW SHOWING sheet's fixed rows fit their
	     band with about six to spare while the mode cards and the heading
	     row keep 56 (42 real pixels) on their short side. A higher floor is
	     fewer reference pixels, and both stop fitting
	     (scripts/campaign_lobby.py checks every height and aspect). ]]
	Min = 0.75,
	Max = 1.35,
})

--[[
	ITEM ICONS: the picture on each hotbar tile. Read by UI/ItemIcon, which
	draws every item from its own model in a ViewportFrame (the gun the shop
	spins, the kit standing in the map) in its own colours and textures.

	The tints multiply those colours. Selected is in your hands and changes
	nothing; Carried is in your kit, a little dimmer; OutOfReach is a slot you
	cannot switch to from the floor, dimmer again and see-through.

	The plate is the soft patch of light behind the picture, and it is what
	makes this work on a black bar: most guns here are black, and a tint does
	nothing to a black gun. Plate is its colour, and it is the colour of
	lamplight for a reason: bare steel is about as bright as the plate, so on a
	grey one a steel gun would disappear, and on this one it is still the cold
	thing on the warm ground. The three transparencies are how much of it each
	state gets. PlateFade is its top-to-bottom fade (the brightest band sits
	behind the gun, and it is gone by the ammo count), and PlateTail is how far
	below the picture it reaches, in reference px.

	Contrast against the plate at the middle of the picture, over a dark room.
	The first number is WCAG luminance contrast, where 3:1 is the bar for a
	graphic; the second is the colour difference, where 10 is plain at a glance:

	                        in hand      in the kit    out of reach
	  a near-black gun      4.2:1  44    3.3:1  38     1.6:1  14
	  mid-grey steel        1.1:1  19    1.0:1  15     1.1:1   6
	  a shotgun's wood      2.5:1  28    2.2:1  24     1.3:1  10
	  a medkit's case       3.0:1  39    2.8:1  33     2.0:1  19
	  its cross, on it      4.4:1  87    3.9:1  75     2.2:1  39
	  an orange bottle      1.2:1  54    1.2:1  47     1.2:1  26

	A black gun is carried by brightness and everything else by its colour.
	With no plate that same gun in the kit would be 1.1:1 against the tile,
	which is not there at all. Out of reach is meant to be faint, and still
	reads as a shape.

	EnchantTint is how far an enchanted gun's own tint leans to the
	enchantment's colour, and EnchantPlate how far its plate does. The plate
	leans further, because on a black gun it is the only one that shows.

	The pickup flash holds at full for FlashHold seconds and then takes
	FlashFade to go. The plate goes to Flash outright, the picture FlashTint of
	the way, so the item is still there to be seen, and the tile's own fill
	FlashFill of the way, which leaves the count on it readable.

	BlackFloor and BlackKnee lift a near-black part that has no texture, whose
	faces would otherwise all come out the same black: BlackFloor is added to
	pure black, less to anything lighter, nothing from a brightness of BlackKnee
	up. It is added to every channel alike, so the part's hue does not move.

	Ambient and Light are the whole lighting model of a viewport. A face turned
	away from the light gets Ambient alone. The rest was measured off the
	tester's alpha61 contact sheet, because the engine adds the two in linear
	light and not as they are written: at 185 and 225 the side of a gun facing
	the viewer comes out at 1.0 times its own colour, its top at 1.13 and its
	muzzle end at 0.73, so the colours are true and the shape still shows.
	LightLocal is the way the light travels, in the camera's own axes (right,
	up, toward the viewer), so every item is lit from its upper left.

	The view, in degrees. A gun is seen from its right side with the muzzle to
	the right, swung WeaponYaw toward the muzzle and raised WeaponPitch.
	Anything else is seen square to the broadest side of its box, ItemYaw round
	and ItemPitch up, or from ItemTopPitch when it is lying flat. FieldOfView is
	narrow so a long gun is not fatter at the muzzle than at the stock; Fill is
	the share of the icon box the model may take (WeaponConfig.iconFill for one
	whose mesh is bigger than its part).

	Inset, Top and Bottom place the icon box in the tile, in reference px.
	Bottom keeps the line under it for the key and the ammo count; BottomBare is
	used when that line has nothing on it. A tile too narrow for both its key
	glyph and an ammo count drops the key rather than print the two over each
	other. The widths are measured, not guessed, in the project's fonts at
	TextSize.Small: the widest count, "100 / 400" in Font.Numeric, is 53 px wide
	and ends 6 px from the tile's right edge, and a one-character key such as
	"1" in Font.Stencil ends 14 px from its left, so KeyCountMinWidth is 74. A
	wider glyph needs the difference on top, counted per character:
	KeyCharWidth for one the stencil face draws (its letters and digits are 7.5
	to 9.8 px, the "1" 8), KeyFallbackWidth for one it does not have. The D-pad
	arrows are not in the stencil face, so Roblox draws them from a fallback
	face, about 11 px in DejaVu Sans; on a gun's tile one would therefore drop
	below 77, where the "1" holds to 74.

	EmptySign and EmptySignSize are an empty slot's sign: the touch pad's own
	picture for what the slot holds (UI/PadGlyph), in this colour, in a square
	this many reference px across, small and dim. The bar carries no words, so
	the sign is what tells a new player the slot exists at all.

	MaxParts and MaxPartsHandheld cap what one icon renders; past them the parts
	with the smallest faces are hidden, which at forty pixels nobody can see,
	and then removed from the copy, so a Clone costs only what is drawn.
	CacheSize is how many prepared weapon models are kept for the next time,
	and CacheSizeHandheld the same on a phone, where memory is the tighter
	limit.

	PairBehind, PairForward and PairUp lay out a pair (the dual pistols): the
	second gun sits that many of the first one's own widths behind it, lengths
	ahead of it and heights above it, so both grips and both muzzles show.

	Images: an uploaded picture per item id, for anybody who wants one. Empty,
	and nothing needs it. An id here replaces that item's model with the
	picture, tinted the same way, and is checked by UI/ImageCheck. Written as
	Images = table.freeze({ Medkit = "rbxassetid://<image id>" } :: { [string]: string }).
]]
UITheme.ItemIcon = table.freeze({
	Selected = Color3.fromRGB(255, 255, 255),
	Carried = Color3.fromRGB(214, 212, 208),
	OutOfReach = Color3.fromRGB(170, 166, 158),
	OutOfReachTransparency = 0.4,
	Plate = Color3.fromRGB(163, 143, 113),
	PlateSelected = 0.05,
	PlateCarried = 0.25,
	PlateOutOfReach = 0.6,
	PlateTail = 6,
	PlateFade = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.4, 0),
		NumberSequenceKeypoint.new(0.7, 0.12),
		NumberSequenceKeypoint.new(1, 1),
	}),
	EnchantTint = 0.45,
	EnchantPlate = 0.6,
	Flash = UITheme.Color.AccentBright,
	FlashHold = 0.33,
	FlashFade = 0.2,
	FlashTint = 0.55,
	FlashFill = 0.22,
	BlackFloor = 0.12,
	BlackKnee = 0.25,
	Ambient = Color3.fromRGB(185, 185, 185),
	Light = Color3.fromRGB(225, 225, 225),
	LightLocal = Vector3.new(0.6, -1, -0.8),
	FieldOfView = 20,
	Fill = 0.92,
	WeaponYaw = 12,
	WeaponPitch = 10,
	ItemYaw = 30,
	ItemPitch = 20,
	ItemTopPitch = 55,
	PairBehind = 1.8,
	PairForward = 0.6,
	PairUp = 0.3,
	Inset = 5,
	Top = 4,
	Bottom = 21,
	BottomBare = 9,
	KeyCountMinWidth = 74,
	KeyCharWidth = 8,
	KeyFallbackWidth = 11,
	EmptySign = UITheme.Color.TextDim,
	EmptySignSize = 24,
	MaxParts = 600,
	MaxPartsHandheld = 150,
	CacheSize = 16,
	CacheSizeHandheld = 6,
	Images = table.freeze({} :: { [string]: string }),
})

--[[
	PAD ICONS: the touch pad's pictures. Drawn by UI/PadGlyph from Frames in a
	100-unit box (the shapes are data in that module) and coloured from here.
	Scale is the box as a share of the button's diameter. Idle is a button at
	rest; Held is pressed or switched on (AIM, CROUCH, MELEE while the melee
	weapon is out), the same orange the ring takes.

	Cooling is a button a press would do nothing on: an ability still on its
	clock, FIRE with a defibrillator up, or most of them for somebody who is
	down. Its picture takes Cooling, its edge CoolingRing, and its fill the
	BackgroundTransparency CoolingFill, lower than the 0.45 most have at rest,
	so the button darkens. The darker fill is what keeps a grey picture
	readable outdoors: TextSecondary on it is about 3.5:1 against a bright sky,
	where TextDim on the resting fill was 1.5:1 and all but vanished.

	Images: an uploaded picture per glyph name (Shoot, Throw, Heal, Pills,
	Melee, Aim, Reload, Shove, Jump, Crouch, Slide, Use, Ping, Breath, Next,
	Back, Cancel, Shield, Turret, FieldMedic, CryoBlast, Airstrike, Walrus).
	Empty, and nothing needs it; an id replaces that drawing, tinted the same
	way, and is checked by UI/ImageCheck.
]]
UITheme.PadIcon = table.freeze({
	Scale = 0.62,
	Idle = UITheme.Color.TextPrimary,
	Held = UITheme.Color.AccentBright,
	Cooling = UITheme.Color.TextSecondary,
	CoolingRing = UITheme.Color.Border,
	CoolingFill = 0.25,
	--[[ An item's own button (UI/PadItem): USE with a medkit or pills in the hands, THROW
	     with a bomb, HEAL beside the gun. The only filled buttons on the pad, because
	     each spends the thing it shows. Green gives health, the green of a chemist's
	     sign and of nothing else in a fight; orange is thrown. Fill, ring, and Lit, which
	     is the ring's running part and the button under a finger. ]]
	Gives = table.freeze({
		Fill = Color3.fromRGB(30, 84, 48),
		Ring = Color3.fromRGB(112, 196, 122),
		Lit = Color3.fromRGB(176, 255, 176),
	}),
	Throws = table.freeze({
		Fill = Color3.fromRGB(122, 70, 14),
		Ring = UITheme.Color.Accent,
		Lit = Color3.fromRGB(255, 206, 122),
	}),
	ItemFill = 0.08,
	ItemPicture = 0.63,
	Images = table.freeze({} :: { [string]: string }),
})

--[[ The scale factor for a viewport height. A height of zero means the camera
     has not resolved yet, which happens for a frame or two at boot; it returns
     1 rather than dividing into nonsense, and the real value arrives with the
     next ViewportSize change. ]]
function UITheme.scaleFor(viewportHeight: number): number
	if viewportHeight <= 0 then
		return 1
	end
	return math.clamp(viewportHeight / UITheme.Scale.ReferenceHeight, UITheme.Scale.Min, UITheme.Scale.Max)
end

--[[ Health colour across the bar's range. Deliberately non-linear: it holds
     white all the way down to 60% so that the first hint of orange genuinely
     means something, then runs orange -> red over the bottom 60%. ]]
function UITheme.getHealthColor(fraction: number): Color3
	local clamped = math.clamp(fraction, 0, 1)
	-- The plateau the note describes. It used to blend toward orange from the
	-- first point of damage, so one swipe already tinted every panel.
	if clamped > 0.6 then
		return UITheme.Color.HealthGood
	end
	local alpha = clamped / 0.6
	return UITheme.Color.HealthCritical:Lerp(UITheme.Color.HealthHurt, alpha)
end

--[[ A survivor's colour by their number, out of the palette the player picked.
     HudController:getSurvivorColor is what knows both; ask that. ]]
function UITheme.getSurvivorColor(index: number, blind: boolean?): Color3
	local colors = if blind then UITheme.SurvivorColorsBlind else UITheme.SurvivorColors
	return colors[((index - 1) % #colors) + 1]
end

return table.freeze(UITheme)
