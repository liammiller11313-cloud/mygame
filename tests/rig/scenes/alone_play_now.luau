--[[
	alone_play_now — PLAY for somebody who has never finished a round: what it says while that is not known yet, for
	somebody new, and for everybody else; what one press sends; an invitation and a friend's pick before it; the round
	that is running here; ALL MODES beside it; and Wally's first card with the round on the loud button.

	part=card is that card and the way from it into a round.
	off=1 is a tree with TourConfig.PlayNow = false: PLAY is PLAY, and the card as it was.
]]
local Tour = require(moduleAt("shared/Config/TourConfig"))
local Mode = require(moduleAt("shared/Config/GameModeConfig")).Modes
local GuiService = game:GetService("GuiService")
local measure = absolute
local function absolute(object)
	local x, y, w, h, scale = measure(object)
	return { x = x, y = y, w = w, h = h, scale = scale }
end
local off = CFG.extra.off == "1"
expect(Tour.PlayNow == not off, "the switch")

local MENU, TOUR = Registry.find("MainMenuController"), Registry.find("TourController")
local function sync(rounds: number, degraded: boolean?)
	hear("ProgressionSynced", {
		xp = 0,
		level = 1,
		into = 0,
		cost = 500,
		scrip = 0,
		passTier = 0,
		degraded = degraded == true,
		quests = {},
		weekly = {},
		login = { day = 1, streak = 1, pending = false, dollars = 100, scrip = 5 },
		day = 20000,
		week = 2850,
		lifetime = { rounds = rounds },
	})
	run(0.3)
end
local function play()
	return MENU:spot("Play")[1]
end
local function all()
	return play().Parent:FindFirstChild("AllModes")
end
local function word(): string
	return play():FindFirstChild("Label", true).Text
end
local function line(): string
	return play():FindFirstChild("Line", true).Text
end
local function asked(): { string }
	local out = {}
	for _, each in sent do
		if each.name == "RequestMode" then
			table.insert(out, each.args[1])
		end
	end
	return out
end
local nobody = true -- has picked
local function caption(): string
	return playerGui.FL_MainMenu:FindFirstChild("Lobby", true):FindFirstChild("Caption", true).Text
end
local function onPoster(): string
	return playerGui.FL_MainMenu:FindFirstChild("Lobby", true):FindFirstChild("Mode", true).Text
end
local function lobby(extra)
	nobody = not extra or extra.awaitingChoice ~= false
	local payload = {
		mode = Mode.Classic,
		countdown = 0,
		endsAt = 0,
		players = 0,
		starring = {},
		maxPlayers = 8,
		canStart = false,
		awaitingChoice = true,
		inProgress = false,
		waveIndex = 0,
		joinable = true,
		pickedBy = "",
	}
	for key, value in extra or {} do
		payload[key] = value
	end
	hear("LobbyStateChanged", payload)
	run(0.2)
end

--[[ PLAY as it is for everybody. ]]
local function usual(tag: string)
	expect(word() == "PLAY", "%s: PLAY says %s", tag, word())
	expect(line() == "CHOOSE A MODE AND FIND A ROUND", "%s: under it %s", tag, line())
	expect(not all() or not all().Visible, "%s: ALL MODES is there", tag)
	expect(MENU:playsNow() == nil, "%s: a press asks for a round", tag)
	expect(caption() == "CHOOSE A MODE TO START", "%s: the poster says %s", tag, caption())
	expect(onPoster() == "CLASSIC", "%s: the poster is about %s", tag, onPoster())
end
local function now(tag: string, mode: string)
	expect(word() == "PLAY NOW", "%s: PLAY says %s", tag, word())
	expect(line() == "STRAIGHT INTO A ROUND", "%s: under it %s", tag, line())
	expect(all().Visible, "%s: no ALL MODES", tag)
	expect(MENU:playsNow() == mode, "%s: it asks for %s", tag, tostring(MENU:playsNow()))
	if caption() ~= "" and not string.find(caption(), "ROUND") and MENU:page() == "Root" and nobody then
		expect(caption() == Tour.Now.caption, "%s: the poster says %s", tag, caption())
		expect(
			onPoster() == string.upper(mode),
			"%s: the poster is about %s, and a press is for %s",
			tag,
			onPoster(),
			mode
		)
	end
	local a, b = absolute(play()), absolute(all())
	expect(b.w >= 42 and b.h >= 42, "%s: ALL MODES is %.0f x %.0f", tag, b.w, b.h)
	if b.y > a.y + a.h then
		expect(b.y >= a.y + a.h + 5 and math.abs(a.x - b.x) < 1, "%s: ALL MODES is not under PLAY", tag)
		expect(b.y + b.h < absolute(MENU:spot("Shop")[1]).y - 20, "%s: it stands on the row at the foot", tag)
	else
		expect(b.x >= a.x + a.w + 5, "%s: ALL MODES stands on PLAY", tag)
		expect(math.abs((b.y + b.h) - (a.y + a.h)) < 1, "%s: and not on its foot", tag)
		expect(a.w > b.w * 1.8, "%s: PLAY is only %.0f wide", tag, a.w)
	end
	local poster = absolute(playerGui.FL_MainMenu:FindFirstChild("Lobby", true))
	expect(
		b.x + b.w <= poster.x - 7,
		"%s: ALL MODES ends at %.0f, the poster begins at %.0f",
		tag,
		b.x + b.w,
		poster.x
	)
	expect(play():FindFirstChild("Label", true).TextFits ~= false, "%s: its words do not fit", tag)
end

menu({ rounds = 5, level = 1, tourPaid = false })
run(1)
usual("five rounds")
local was = absolute(play())
if off then
	sync(0)
	run(3)
	expect(TOUR:showing() == "Offer", "his card comes (%s)", tostring(TOUR:showing()))
	usual("off")
	local card = playerGui:FindFirstChild("FL_Tour")
	expect(
		card:FindFirstChild("Go", true):FindFirstChildWhichIsA("TextLabel", true).Text == Tour.Offer.go,
		"the card's loud one"
	)
	SHOT("off")
	return
end

local function card(name: string)
	return playerGui.FL_Tour:FindFirstChild(name, true)
end
local function says(name: string): string
	return card(name):FindFirstChildWhichIsA("TextLabel", true).Text
end

-- ── who it is for ───────────────────────────────────────────────────────────
sync(0, true)
run(1)
usual("a profile that could not be read")
expect(TOUR:showing() == nil, "and no card")

sync(0)
expect(word() == "PLAY NOW", "it is there at once with the profile (%s)", word())
run(1.5)
expect(TOUR:showing() == "Offer", "his card comes (%s)", tostring(TOUR:showing()))
run(1)
expect(
	says("Go") == "PLAY NOW" and says("No") == "SHOW ME AROUND FIRST",
	"his card says %s and %s",
	says("Go"),
	says("No")
)
checkGlass(playerGui.FL_Tour, "card")
checkFingers(playerGui.FL_Tour, "card")
expect(#spills(playerGui.FL_Tour) == 0, "a word on the card runs over")
SHOT("card")

if CFG.extra.part == "card" then
	-- A friend picks while it is up: the card is the old one, and back when that is over.
	local bea = E.addPlayer("bea_1", 4001, "Bea")
	me:SetAttribute(PA.LeftMatch, true)
	lobby({
		awaitingChoice = false,
		canStart = true,
		countdown = 15,
		endsAt = workspace:GetServerTimeNow() + 15,
		players = 1,
		pickedBy = bea.Name,
	})
	run(0.3)
	expect(
		says("Go") == Tour.Offer.go and says("No") == Tour.Offer.no,
		"with a friend's pick it says %s and %s",
		says("Go"),
		says("No")
	)
	lobby()
	run(0.3)
	expect(says("Go") == "PLAY NOW", "and then it is back (%s)", says("Go"))
	if DEVICE.pad then
		expect(GuiService.SelectedObject == card("Go"), "a controller is on PLAY NOW")
		expect(walk(card("No")) ~= nil, "and can go to the other")
	end
	tap(card("Go"))
	run(0.1)
	expect(
		#asked() == 1 and asked()[1] == Mode.Campaign,
		"one press asks for %s (%d)",
		tostring(asked()[1]),
		#asked()
	)
	expect(TOUR:showing() == nil and not playerGui.FL_Tour.Enabled, "and the card is gone")
	run(0.5)
	expect(word() == "GET READY", "PLAY says %s", word())
	lobby({
		mode = Mode.Campaign,
		awaitingChoice = false,
		canStart = true,
		countdown = 18,
		endsAt = workspace:GetServerTimeNow() + 18,
		players = 1,
		pickedBy = me.Name,
		joined = true,
		message = "You are in.",
	})
	run(3)
	expect(word() == "GET READY" and line() == Tour.Now.comingLine, "in it, PLAY says %s, %s", word(), line())
	expect(not all().Visible, "and ALL MODES is away")
	expect(TOUR:showing() == nil, "he does not come again")
	SHOT("coming")
	-- The round, and its money: he offers the way round.
	me:SetAttribute(PA.LeftMatch, false)
	workspace:SetAttribute("FL_RoundState", "Starting")
	run(1)
	workspace:SetAttribute("FL_RoundState", "InProgress")
	run(2)
	expect(not MENU:isOpen(), "the menu is away in the round")
	hear("RoundPayout", { total = 320, lines = {} })
	run(0.5)
	sync(1)
	me:SetAttribute(PA.LeftMatch, true)
	workspace:SetAttribute("FL_RoundState", "Lobby")
	lobby()
	run(4)
	expect(word() == "PLAY", "after a round PLAY is PLAY (%s)", word())
	run(3)
	if TOUR:showing() == "Paid" then
		expect(says("Go") == Tour.Paid.whole, "and he offers the way round (%s)", says("Go"))
		SHOT("paid")
	else
		expect(false, "no card for the money (%s)", tostring(TOUR:showing()))
	end
	return
end

-- ── the way round first ─────────────────────────────────────────────────────
tap(card("No"))
run(0.6)
expect(TOUR:showing() == "Money", "the quiet one is the way round (%s)", tostring(TOUR:showing()))
expect(word() == "PLAY" and not all().Visible, "PLAY is a part of it and says %s", word())
expect(#asked() == 0, "nothing was asked for")
tap(card("No"))
run(0.6)
expect(TOUR:showing() == nil, "SKIP TOUR ends it")

-- ── PLAY NOW ────────────────────────────────────────────────────────────────
now("nobody here", Mode.Campaign)
checkGlass(playerGui.FL_MainMenu, "now")
-- (On a phone held upright the row at the foot has cells of 36, as before.)
local narrow = {}
if workspace.CurrentCamera.ViewportSize.X < 500 then
	for _, name in { "Shop", "Inventory", "Gunsmith", "Abilities", "Career", "Ranks", "Codes", "Settings" } do
		narrow[name] = "36 wide on this one"
	end
end
checkFingers(playerGui.FL_MainMenu, "now", narrow)
SHOT("now")
if DEVICE.pad then
	expect(GuiService.SelectedObject == play(), "a controller is on PLAY NOW")
	key(Enum.KeyCode.DPadRight)
	expect(GuiService.SelectedObject == all(), "right of it is ALL MODES")
	key(Enum.KeyCode.DPadLeft)
	expect(GuiService.SelectedObject == play(), "and back")
end

-- What is going on here already.
lobby({ inProgress = true, awaitingChoice = false, players = 2, waveIndex = 3 })
now("a Classic round here", Mode.Classic)
lobby({ inProgress = true, awaitingChoice = false, players = 0, waveIndex = 3 })
now("a Classic round with nobody in it", Mode.Campaign)
lobby({ mode = Mode.Campaign, inProgress = true, awaitingChoice = false, players = 1, waveIndex = 1 })
now("a Campaign here", Mode.Campaign)
lobby({ mode = Mode.Versus, inProgress = true, awaitingChoice = false, players = 4, waveIndex = 1 })
now("VERSUS here", Mode.Campaign)
lobby({
	awaitingChoice = false,
	canStart = true,
	countdown = 15,
	endsAt = workspace:GetServerTimeNow() + 15,
	players = 1,
})
now("CLASSIC is counted down here", Mode.Classic)

-- ── somebody else's word goes first ─────────────────────────────────────────
lobby()
MENU:refreshPlayLine("Bea")
run(0.3)
expect(
	string.find(if DEVICE.touch and string.find(word(), "INVITE") then word() else line(), "INVITE") ~= nil,
	"an invitation: %s, %s",
	word(),
	line()
)
expect(not all().Visible and MENU:playsNow() == nil, "and PLAY is the old one")
SHOT("invited")
tap(play())
run(0.8)
expect(MENU:page() == "Modes" and #asked() == 0, "its press turns the page")
MENU:showRoot()
MENU:refreshPlayLine("")
run(0.8)
now("the invitation is over", Mode.Campaign)

local bea = E.addPlayer("bea_1", 4001, "Bea")
me:SetAttribute(PA.LeftMatch, true)
lobby({
	awaitingChoice = false,
	canStart = true,
	countdown = 15,
	endsAt = workspace:GetServerTimeNow() + 15,
	players = 1,
	pickedBy = bea.Name,
})
expect(
	string.find(word() .. line(), "BEA") ~= nil and MENU:playsNow() == nil,
	"a friend's pick: %s, %s",
	word(),
	line()
)
expect(not all().Visible, "and no ALL MODES")
lobby()
me:SetAttribute(PA.LeftMatch, nil)

-- ── the presses ─────────────────────────────────────────────────────────────
run(0.5)
tap(all())
run(0.8)
expect(MENU:page() == "Modes" and not all().Visible and #asked() == 0, "ALL MODES turns the page")
SHOT("modes")
if DEVICE.pad then
	key(Enum.KeyCode.ButtonB)
else
	tap(MENU:spot("Back")[1])
end
run(0.8)
now("and back", Mode.Campaign)
tap(play())
expect(
	#asked() == 1 and asked()[1] == Mode.Campaign,
	"one press asks for %s (%d)",
	tostring(asked()[1]),
	#asked()
)
run(0.3)
expect(MENU:page() == "Root" and word() == "GET READY", "and PLAY says %s", word())
expect(not all().Visible, "ALL MODES is away meanwhile")
if DEVICE.pad then
	expect(GuiService.SelectedObject == play(), "the controller stays on PLAY")
end
SHOT("coming")
tap(play())
run(0.8)
expect(MENU:page() == "Modes" and #asked() == 1, "another press is for changing it, and asks for nothing")
MENU:showRoot()
-- The server says no: it is there to be pressed again.
hear("LobbyStateChanged", {
	mode = Mode.Classic,
	awaitingChoice = true,
	players = 0,
	joined = false,
	message = "No map on this server can host Campaign.",
})
run(0.6)
now("refused", Mode.Campaign)
-- And nothing at all from the server.
tap(play())
run(0.5)
expect(word() == "GET READY", "asked again (%s)", word())
run(15)
now("no answer", Mode.Campaign)

-- ── after a round ───────────────────────────────────────────────────────────
sync(1)
run(1)
usual("one round")
local is = absolute(play())
expect(
	math.abs(is.x - was.x) < 0.5 and math.abs(is.w - was.w) < 0.5 and math.abs(is.y - was.y) < 0.5,
	"PLAY stands where it stood"
)
tap(play())
run(0.8)
expect(MENU:page() == "Modes", "and turns the page")
