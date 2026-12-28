--[[
	fix_notices — two or three lines that come in the same second (HudController, NOTICE_WAIT): every piece of news is up
	long enough to be read, a warning does not wait for anything, and what it cut short comes back after it. The same
	words are not said twice, old news is dropped, and six at once do not become a queue that lasts for ever.
]]
menu()
guns()
round({ wave = 3 })
run(1)
local label = gui("FL_Hud"):FindFirstChild("Notice", true)
expect(label ~= nil, "the HUD has its notice line")

local function good(text: string)
	hear("Notice", { text = text, tone = "Good" })
end
local function warn(text: string)
	hear("Notice", { text = text, tone = "Warn" })
end
local function up(): string
	return if label.Visible then label.Text else ""
end
-- Every line that is up in the next seconds, and for how long.
local function watch(seconds: number): { { text: string, time: number } }
	local seen, over = {}, os.clock() + seconds
	while os.clock() < over do
		local text, from = up(), os.clock()
		run(0.05)
		if text ~= "" then
			local last = seen[#seen]
			if not last or last.text ~= text then
				last = { text = text, time = 0 }
				table.insert(seen, last)
			end
			last.time += os.clock() - from
		end
	end
	return seen
end
local function told(seen): string
	local words = {}
	for _, each in seen do
		table.insert(words, string.format("%s %.1f s", each.text, each.time))
	end
	return table.concat(words, ", ")
end
local function order(seen, wanted: { string }, what: string)
	local same = #seen == #wanted
	for index, text in wanted do
		same = same and seen[index] ~= nil and seen[index].text == text
	end
	expect(same, "%s: seen %s", what, told(seen))
end
local function quiet()
	run(6)
	expect(up() == "", "nothing is left of it: %s", up())
end

good("a drop is down")
run(0.05)
expect(up() == "A DROP IS DOWN", "one alone is up at once: %s", up())
quiet()

good("the power is back")
good("gold in the freezer")
local two = watch(6)
order(two, { "THE POWER IS BACK", "GOLD IN THE FREEZER" }, "two in one frame")
for _, each in two do
	expect(each.time >= 1.2, "%s is up for %.1f s, long enough to read", each.text, each.time)
end
quiet()

good("a drop is down")
run(0.4)
warn("don't shoot team mates")
run(0.05)
expect(up() == "DON'T SHOOT TEAM MATES", "a warning does not wait: %s", up())
order(watch(6), { "DON'T SHOOT TEAM MATES", "A DROP IS DOWN" }, "news that a warning cut short comes back")
quiet()

warn("somebody has it")
run(0.3)
warn("too far away")
order(watch(5), { "TOO FAR AWAY" }, "a second warning is over the first, which is not said again")
quiet()

good("a drop is down")
good("a drop is down")
run(0.2)
good("a drop is down")
order(watch(5), { "A DROP IS DOWN" }, "the same words are said once")
quiet()

for index = 1, 6 do
	good("news " .. index)
end
local six = watch(9)
order(six, { "NEWS 1", "NEWS 4", "NEWS 5", "NEWS 6" }, "six at once: the first and the last three")
quiet()

-- The place it takes on a phone goes with it.
local TopStack = require(moduleAt("client/UI/TopStack"))
expect(not TopStack.isAside("Event"), "nothing is held aside for a line that is gone")
