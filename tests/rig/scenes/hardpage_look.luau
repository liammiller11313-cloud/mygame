--[[
	hardpage_look — the page as it stands, with 1, 2, 4 and 8 people, for the eye and for the measures: nothing off the
	glass, nothing too small for a finger, no word outside its box, four names on one line.
]]
local H = loadchunk(readfile(CFG.here .. "/hardpage_kit.luau"), "=hardpage_kit")()
menu()
workspace:SetAttribute(H.GA.CurrentMap, H.map)

local function measure(tag: string)
	local gui = H.screen()
	checkGlass(gui, tag, { Digit = true })
	checkFingers(gui, tag)
	for _, each in spills(gui) do
		fail(
			"%s: '%s' is %.0f x %.0f in a box of %.0f x %.0f",
			tag,
			each.text,
			each.wide,
			each.high,
			each.room,
			each.tall
		)
	end
	-- The names stand on one line, row by row.
	local lines = {}
	for _, row in H.config.List do
		local _, y = absolute(H.sheet(row.id):FindFirstChild("Name", true))
		lines[math.round(y)] = true
	end
	local count = 0
	for _ in lines do
		count += 1
	end
	expect(count == (if DEVICE.h > DEVICE.w then 2 else 1), "%s: the names stand on %d lines", tag, count)
end

-- Alone.
H.lobby(20)
H.ask(12)
run(1.5)
expect(H.page():isOpen(), "it is open")
expect(H.screen().Enabled, "it is drawn")
measure("alone")
SHOT("alone")
H.say({ { me.UserId, "Hard" } })
run(0.3)
H.win("Hard")
run(0.8)
SHOT("alone_won")
run(2.5)
expect(not H.page():isOpen() and not H.screen().Enabled, "it has gone after the answer")

-- Two, then four, then eight.
for _, count in { 2, 4, 8 } do
	H.crowd(count)
	H.lobby(25)
	local ids = { "Hard", "Devil", "Medium", "Devil", "Devil", "Easy", "Devil" }
	local votes = {}
	for i, other in H.people do
		if i < count - 1 or count == 2 then
			table.insert(votes, { other.UserId, ids[i] })
		end
	end
	H.ask(12)
	run(1)
	H.say(votes)
	run(1)
	tap(H.hit(if count == 8 then "Devil" else "Hard"))
	run(0.5)
	measure(count .. " people")
	SHOT(count .. "_people")
	table.insert(votes, { me.UserId, if count == 8 then "Devil" else "Hard" })
	if count == 4 then
		-- The last of them follows: three on HARD.
		votes[2][2] = "Hard"
		table.insert(votes, { H.people[3].UserId, "Medium" })
	end
	H.say(votes)
	run(0.5)
	if count == 4 then
		H.win("Hard")
		run(0.7)
		SHOT("won")
		run(2.5)
	else
		H.win("Medium")
		run(3)
	end
end

-- All eight on the last sheet: the row of faces has to hold them.
H.lobby(25)
H.ask(12)
local all = { { me.UserId, "Devil" } }
for _, other in H.people do
	table.insert(all, { other.UserId, "Devil" })
end
H.say(all)
run(1.5)
measure("all on one")
SHOT("all_on_one")
