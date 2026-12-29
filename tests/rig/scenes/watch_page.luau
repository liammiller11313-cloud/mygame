--[[
	watch_page — WHAT PLAYERS SAY for the owner of the game, with the line of how many people looked like cheating that day
	(Security/Watchbook): several things, one, nobody at all, a day on which nobody played, and a page of a server from
	before there was a count.
]]

local GameConfig = require(moduleAt("shared/Config/GameConfig"))
local Page = Registry.find("FeedbackPage")

menu({ rounds = 30 })
run(1)
me._p.UserId = GameConfig.Owners[1]
Page:init()
Page:start()
Page:open()
run(0.6)
local screen = playerGui.FL_FeedbackPage
local board = screen.Scaled.Board

local function words(part: string): any
	for _, each in screen:GetDescendants() do
		if each:IsA("TextLabel") and string.find(each.Text, part, 1, true) then
			return each
		end
	end
	return nil
end
local function show(name: string, odd: any, played: number?, by: any, notes: any)
	hear("FeedbackPage", {
		back = 0,
		day = "Tuesday, December 29",
		faces = { 128, 41, 17 },
		first = { 60, 22, 9 },
		phone = { 70, 30, 12 },
		told = 1,
		missing = 0,
		by = by,
		notes = notes,
		odd = odd,
		played = played,
	})
	run(0.4)
	checkGlass(screen, name)
	local bad = spills(screen)
	expect(#bad == 0, "%s: %d words run over their box, %s", name, #bad, tostring(bad[1]))
	-- The line is the last thing on the count, on a phone as on a computer.
	for _, list in { board.Counts, board.Notes } do
		local label = nil
		for _, each in list:GetDescendants() do
			if each:IsA("TextLabel") and string.find(each.Text, "WHO PLAYED", 1, true) then
				label = each
			end
		end
		if label then
			list.CanvasPosition =
				Vector2.new(0, math.max(label.AbsolutePosition.Y - list.AbsolutePosition.Y - 200, 0))
			run(0.2)
		end
	end
	SHOT(name)
	board.Counts.CanvasPosition, board.Notes.CanvasPosition = Vector2.zero, Vector2.zero
end
local by = {
	{ mode = "Classic", map = "Clinton", faces = { 50, 9, 3 } },
	{ mode = "Campaign", map = "Crossroads", faces = { 30, 8, 5 } },
}
local notes =
	{ { text = "more guns pls", face = 1, mode = "Classic", map = "Clinton", wave = 7, version = 412 } }

show("several", { Fast = 3, Wall = 1, Air = 2, Far = 1, Pass = 1, Shots = 12 }, 1480, by, notes)
local line = words("OF 1480 WHO PLAYED")
expect(line ~= nil, "out of how many")
expect(
	line
		and line.Text
			== "FLEW 2 · JUMPED ACROSS THE MAP 1 · TOO FAST 3 · THROUGH A WALL 1 · SHOT TOO FAST 12 · " .. "A PASS ROBLOX DID NOT CONFIRM 1, OF 1480 WHO PLAYED",
	"it says %s",
	line and line.Text or "nothing"
)
show("one", { Fast = 1 }, 34, {}, {})
expect(words("TOO FAST 1, OF 34 WHO PLAYED") ~= nil, "one")
show("nobody", {}, 34, by, notes)
expect(words("NOBODY, OF 34 WHO PLAYED") ~= nil, "nobody")
show("unknown", { Wings = 2 }, 5, by, notes)
expect(words("WINGS 2, OF 5 WHO PLAYED") ~= nil, "a kind of a later server is shown as it comes")
show("empty", {}, 0, by, notes)
expect(words("LOOKED LIKE CHEATING") == nil, "no line on a day nobody played")
show("before", nil, nil, by, notes)
expect(words("LOOKED LIKE CHEATING") == nil, "nor on a page from before")
show("nonsense", "x", "y", by, notes)
Page:close()
