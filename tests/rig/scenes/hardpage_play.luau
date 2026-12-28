--[[
	hardpage_play — what the page does: a press seen at once and sent once, a change of mind, a state that was on its way
	already, a server that says no, the end of the vote that moves, HIDE and B, the shop that hears of it, the map's answer
	before it, somebody who joins, the mode flipped under it, a server that falls silent, and the round that starts.
]]
local H = loadchunk(readfile(CFG.here .. "/hardpage_kit.luau"), "=hardpage_kit")()
local Menu = menu()
workspace:SetAttribute(H.GA.CurrentMap, H.map)
local page = H.page()

local function sheetText(): string
	return playerGui.FL_MainMenu:FindFirstChild("Lobby", true):FindFirstChild("Mode", true).Text
end
local function stamped(id: string): boolean
	return H.sheet(id):FindFirstChild("Stamp", true).Visible
end
local function count(id: string): string
	return H.text(id, "Count")
end
local function gone(tag: string)
	expect(not page:isOpen() and not H.screen().Enabled, "%s: it is gone", tag)
	expect(not Menu:page() or Menu:page() == "Root", "%s: the menu stands", tag)
end

-- ── a press ─────────────────────────────────────────────────────────────────
H.crowd(3)
H.lobby(20)
H.ask(12)
run(1.2)
expect(Menu:page() == nil, "the menu steps aside")
if DEVICE.pad then
	expect(game:GetService("GuiService").SelectedObject == H.hit("Medium"), "a controller lands on MEDIUM")
	key(Enum.KeyCode.DPadRight)
	expect(
		game:GetService("GuiService").SelectedObject == H.hit("Hard"),
		"right goes to HARD (%s)",
		pathOf(game:GetService("GuiService").SelectedObject)
	)
	run(0.3)
	SHOT("pad")
	key(Enum.KeyCode.DPadRight)
	key(Enum.KeyCode.DPadRight)
	expect(game:GetService("GuiService").SelectedObject == H.hit("Devil"), "and stops at DEVIL")
	for _, id in { "Easy", "Medium", "Hard", "Devil" } do
		expect(walk(H.hit(id)) ~= nil, "%s can be walked to", id)
	end
	expect(walk(H.screen():FindFirstChild("Hide", true)) ~= nil, "HIDE can be walked to")
end
local before = #H.sentAs("CastDifficultyVote")
tap(H.hit("Hard"))
expect(stamped("Hard") and count("Hard") == "YOU", "the press is seen in the same frame (%s)", count("Hard"))
expect(#H.sentAs("CastDifficultyVote") == before + 1, "and sent once")
tap(H.hit("Hard"))
expect(#H.sentAs("CastDifficultyVote") == before + 1, "the same one again sends nothing")
-- One that was on its way before the press was heard.
H.say({ { H.people[1].UserId, "Easy" } })
expect(stamped("Hard"), "a state from before does not take it off")
H.say({ { H.people[1].UserId, "Easy" }, { me.UserId, "Hard" } })
run(2)
expect(
	stamped("Hard") and count("Easy") == "BEA",
	"it stands, and so does the other one's (%s)",
	count("Easy")
)

-- ── a change of mind, twice in a third of a second ──────────────────────────
before = #H.sentAs("CastDifficultyVote")
tap(H.hit("Devil"))
tap(H.hit("Easy"))
expect(
	stamped("Easy") and not stamped("Devil") and not stamped("Hard"),
	"the last press is the one that is stamped"
)
expect(count("Easy") == "YOU +1", "beside the other one (%s)", count("Easy"))
run(0.6)
local out = H.sentAs("CastDifficultyVote")
expect(
	out[#out] == "Easy" and #out <= before + 2,
	"and the last one sent (%s, %d)",
	tostring(out[#out]),
	#out - before
)
H.say({ { H.people[1].UserId, "Easy" }, { me.UserId, "Easy" } })
run(0.3)

-- ── a server that does not have it ──────────────────────────────────────────
tap(H.hit("Medium"))
H.say({ { H.people[1].UserId, "Easy" }, { me.UserId, "Easy" } })
expect(stamped("Medium"), "it is waited for")
run(2)
expect(stamped("Easy") and not stamped("Medium"), "and then the server is right")

-- ── the end moves ───────────────────────────────────────────────────────────
local seconds = H.screen():FindFirstChild("Seconds", true)
H.ends = H.now() + 2
H.lobby(3.6)
H.say()
run(0.5)
expect(tonumber(seconds.Text) <= 4, "a vote that is settled says so (%s)", seconds.Text)
H.ends = H.now() + 9
H.lobby(10.6)
H.say()
run(0.5)
expect(tonumber(seconds.Text) >= 9, "and gets its time back when somebody joins (%s)", seconds.Text)

-- ── HIDE, and the shop ──────────────────────────────────────────────────────
if DEVICE.pad then
	key(Enum.KeyCode.ButtonB)
else
	tap(H.screen():FindFirstChild("Hide", true))
end
run(0.3)
gone("hidden")
H.say({ { me.UserId, "Easy" } })
run(0.5)
gone("a state after it")
H.win("Easy")
run(0.5)
gone("the answer after it")
expect(page:getDecided() == "Easy", "but it is known")
expect(string.find(sheetText(), "EASY", 1, true) ~= nil, "and stands on tonight's sheet (%s)", sheetText())

local shop = Registry.find("ShopController")
shop:open()
run(1)
local close = playerGui.FL_Shop:FindFirstChild("Close", true)
local word = close:FindFirstChildWhichIsA("TextLabel", true)
expect(word.Text == "CLOSE", "the shop says CLOSE (%s)", word.Text)
H.lobby(20)
H.ask(12)
run(0.1)
expect(word.Text == "VOTE NOW", "and VOTE NOW as soon as it is asked (%s)", word.Text)
SHOT("shop")
run(1)
expect(shop:isOpen(), "the shop stays")
tap(close)
run(0.7)
expect(H.screen().Enabled and page:isOpen(), "behind it is the page")
if DEVICE.pad then
	expect(game:GetService("GuiService").SelectedObject == H.hit("Medium"), "and a controller lands on it")
end
if DEVICE.keyboard and not DEVICE.pad then
	key(Enum.KeyCode.Four)
	expect(stamped("Devil"), "4 is DEVIL")
	H.say({ { me.UserId, "Devil" } })
	key(Enum.KeyCode.Backspace)
	run(0.2)
	gone("Backspace")
	page:open()
	run(1)
	expect(stamped("Devil"), "it comes back as it was left")
end
tap(H.hit("Devil"))
H.say({ { me.UserId, "Devil" } })
H.win("Devil")
run(0.5)
expect(H.text("Devil", "Word") == "TONIGHT", "the winner is stamped")
before = #H.sentAs("CastDifficultyVote")
tap(H.hit("Easy"))
expect(#H.sentAs("CastDifficultyVote") == before and not stamped("Easy"), "and a press after it does nothing")
run(2.6)
gone("answered")
expect(string.find(sheetText(), "DEVIL", 1, true) ~= nil, "tonight's sheet has it (%s)", sheetText())
SHOT("sheet")

-- ── the map's answer first, and the mode that has none ──────────────────────
hear("MapVoteStarted", {
	options = {
		{ id = "Zombieville", displayName = "ZOMBIEVILLE", blurb = "" },
		{ id = "Clinton", displayName = "CLINTON", blurb = "" },
	},
	endsAt = H.now() + 10,
})
run(1.5)
expect(page:getDecided() == nil, "a new map vote takes the last answer back")
expect(string.find(sheetText(), "DEVIL", 1, true) == nil or not Menu:page(), "and the sheet its word")
local maps = Registry.find("MapVoteController")
hear("MapVoteResult", { winner = "Clinton", tally = { Clinton = 2 } })
H.ask(12)
expect(page:isOpen(), "it is asked at once")
run(0.6)
expect(maps:isOpen() and not H.screen().Enabled, "and the map's answer is let speak")
run(1.2)
expect(H.screen().Enabled and not maps:isOpen(), "then it is up and the map's page is gone")
local kicker = H.screen():FindFirstChild("Kicker", true)
expect(
	string.find((string.gsub(kicker.Text, " ", "")), "CLINTON", 1, true) ~= nil,
	"it says where (%s)",
	kicker.Text
)
run(0.5)
-- Two people turn the lobby to VERSUS.
H.mode = "Versus"
H.lobby(20)
H.say(nil, { open = false, endsAt = 0 })
run(0.6)
gone("called off")
H.mode = "Classic"
H.lobby(20)
H.ask(8, { { me.UserId, "Hard" } })
run(1)
expect(stamped("Hard"), "asked again, with what had been said")

-- ── a server that falls silent, and the round ───────────────────────────────
run(16)
gone("no word from the server")
H.lobby(20)
H.ask(12)
run(1)
expect(H.screen().Enabled, "it is up")
H.win("Hard")
run(0.2)
H.round("Starting")
run(0.5)
expect(not H.screen().Enabled and not page:isOpen(), "the round takes it away")
expect(page:getDecided() == nil, "and has used the answer")
H.ask(12)
run(1)
expect(not H.screen().Enabled, "an old question does not come up in it")
H.round("Lobby")

-- ── somebody alone ──────────────────────────────────────────────────────────
for _, other in H.people do
	other:Destroy()
end
table.clear(H.people)
run(0.2)
H.lobby(12)
H.ask(12)
run(1)
expect(string.find(H.screen():FindFirstChild("Turnout", true).Text, "PICK ONE", 1, true) == 1, "PICK ONE")
expect(not H.screen():FindFirstChild("Fuse", true).Visible and not seconds.Visible, "and no clock")
before = #H.sentAs("CastDifficultyVote")
tap(H.hit("Medium"))
tap(H.hit("Devil"))
expect(#H.sentAs("CastDifficultyVote") == before + 1 and stamped("Medium"), "the first press is the one")
H.say({ { me.UserId, "Medium" } }, { open = false, endsAt = 0, winner = "Medium" })
run(3)
gone("alone")
expect(string.find(sheetText(), "MEDIUM", 1, true) == nil, "MEDIUM is not announced (%s)", sheetText())
