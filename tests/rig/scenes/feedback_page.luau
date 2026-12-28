--[[
	feedback_page — WHAT PLAYERS SAY: nobody but the owner has the row or the screen; for the owner a full day, an empty
	one, one that is late, one that could not be read, and the days leafed through.
]]

local GameConfig = require(moduleAt("shared/Config/GameConfig"))
local Page = Registry.find("FeedbackPage")
local Settings = Registry.find("SettingsController")

menu({ rounds = 30 })
run(1)

local function find(screen, name: string)
	return screen and screen:FindFirstChild(name, true)
end
local function rowOf(name: string)
	Settings:open()
	run(0.6)
	tap(find(playerGui.FL_Settings, "GAMEPLAY"))
	run(0.5)
	return find(playerGui.FL_Settings, name)
end

expect(playerGui:FindFirstChild("FL_FeedbackPage") == nil, "nobody else has the screen")
expect(rowOf("playersSay") == nil, "nor the row")
Page:open()
run(0.5)
expect(not Page:isOpen(), "nor can it be opened")
Settings:close()
run(0.5)

-- From here on this is the owner of the game, whose client has built the page as it started.
me._p.UserId = GameConfig.Owners[1]
Page:init()
Page:start()
local row = rowOf("playersSay")
expect(row ~= nil, "the owner has the row")
SHOT("settings")
tap(row)
run(0.6)
local screen = playerGui.FL_FeedbackPage
local board = screen.Scaled.Board
expect(Page:isOpen(), "and it opens")
expect(sent[#sent].name == "AskFeedback" and sent[#sent].args[1] == 0, "today is asked for")
checkFingers(screen, "reading")
SHOT("reading")

local function has(words: string): boolean
	for _, each in board.Notes:GetDescendants() do
		if each:IsA("TextLabel") and string.find(each.Text, words, 1, true) then
			return true
		end
	end
	return false
end
expect(has("READING"), "it says that it is reading")

local notes = {}
local T = {
	"The barn on Crossroads is great but I never find the way to the tower.",
	"more guns pls",
	"The Charger came through the wall behind me and I screamed so loud my brother came in. Best game on here. Please make a night with no light at all, only the walrus lamp.",
	"I could not find the generator in Clinton and then it was over",
	"too hard alone",
	"WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW",
}
for i = 1, 47 do
	table.insert(notes, {
		text = T[(i - 1) % #T + 1],
		face = ({ 1, 1, 3, nil, 2, 1 })[(i - 1) % 6 + 1],
		mode = ({ "Classic", "Campaign", "" })[i % 3 + 1],
		map = ({ "Clinton", "Crossroads", "" })[i % 3 + 1],
		difficulty = ({ "Hard", "Easy" })[i % 3 + 1],
		wave = ({ 7, 0, 0 })[i % 3 + 1],
		won = i % 4 == 0,
		first = i % 2 == 0,
		phone = i % 3 == 0,
		version = 412,
	})
end
hear("FeedbackPage", {
	back = 0,
	day = "Monday, December 28",
	faces = { 128, 41, 17 },
	first = { 60, 22, 9 },
	phone = { 70, 30, 12 },
	told = 61,
	missing = 0,
	by = {
		{ mode = "Classic", map = "Clinton", faces = { 50, 9, 3 } },
		{ mode = "Classic", map = "Zombieville", faces = { 40, 20, 9 } },
		{ mode = "Campaign", map = "Crossroads", faces = { 30, 8, 5 } },
		{ mode = "", map = "", faces = { 8, 4, 0 } },
	},
	notes = notes,
})
run(0.5)
checkFingers(screen, "page")
checkGlass(screen, "page")
local bad = spills(screen)
expect(#bad == 0, "%d words run over their box, %s", #bad, tostring(bad[1]))
SHOT("page")
expect(find(screen, "Note30") ~= nil and find(screen, "Note31") == nil, "thirty slips at once")
local list = board.Notes
list.CanvasPosition = Vector2.new(0, 99999)
run(0.3)
SHOT("foot")
tap(find(screen, "More"))
run(0.5)
expect(find(screen, "Note47") ~= nil and find(screen, "More") == nil, "and the rest for one press")

-- The days.
tap(board.After)
run(0.2)
expect(sent[#sent].args[1] == 0, "there is no day after today")
tap(board.Before)
run(0.2)
tap(board.Before)
run(0.3)
expect(sent[#sent].args[1] == 2, "two days back")
hear("FeedbackPage", { back = 1, day = "Sunday, December 27", faces = { 9, 9, 9 }, by = {}, notes = {} })
run(0.3)
expect(has("READING"), "the answer for a day that was left is not shown")
hear("FeedbackPage", {
	back = 2,
	day = "Saturday, December 26",
	faces = { 0, 0, 0 },
	first = { 0, 0, 0 },
	phone = { 0, 0, 0 },
	told = 0,
	missing = 3,
	by = {},
	notes = {},
})
run(0.3)
expect(has("NOBODY WROTE") and has("3 OF THE 8"), "an empty day, and that three parts are missing")
SHOT("empty")
hear("FeedbackPage", { back = 2, failed = true })
run(0.3)
expect(has("DID NOT ANSWER"), "a store that is down")
tap(board.Day)
run(0.3)
expect(sent[#sent].name == "AskFeedback" and sent[#sent].args[1] == 2, "pressing the day asks again")
run(15)
expect(has("NO ANSWER CAME"), "and silence is said")
-- What a page of a later version might leave out.
hear("FeedbackPage", { back = 2 })
hear(
	"FeedbackPage",
	{ back = 2, by = { 7, { mode = 3 } }, notes = { 5, { text = 7, face = 9, wave = "x" } }, faces = "?" }
)
run(0.3)

tap(board.Leave)
run(0.5)
expect(not Page:isOpen() and Settings:isOpen(), "CLOSE leads back to SETTINGS")
Settings:close()
run(0.5)
expect(#board.Notes:GetChildren() == 0, "nothing is kept for a page that is shut")
