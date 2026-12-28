--[[
	fix_menu_lightsout — the menu's light at the end of a countdown changes at most three times in any second as well, with
	whatever it did by itself just before: forty countdowns, each at another moment of the flicker. Whoever is not in the round
	keeps the menu, and there the lights come on again. Run with hz=60. (The counting is fix_menu_light's, but for one sag.)
]]
local MOST = 3
local now = 0
local changes: { { at: number, who: string, way: number } } = {}

--[[ A change is a move of a fifth of the way or more in one direction; the next one is the next that goes the other
     way. It is written down for the moment it began in. ]]
local function watcher(who: string, read: () -> number?)
	local turn, turnAt, last, way = nil :: number?, 0, 0, 0
	return function()
		local value = read()
		if not value then
			return
		end
		if not turn then
			turn, last, turnAt = value, value, now
			return
		end
		if (value - last) * way < 0 or (way ~= 0 and value == last) then
			-- It has stopped or turned round: what comes next starts here.
			turn, turnAt, way = last, now, 0
		end
		if way == 0 and math.abs(value - (turn :: number)) >= 0.2 then
			way = math.sign(value - (turn :: number))
			table.insert(changes, { at = turnAt, who = who, way = way })
		elseif way == 0 and math.abs(value - last) < 0.002 then
			turn, turnAt = value, now
		end
		last = value
	end
end

local gui = playerGui.FL_MainMenu
local backdrop, intro = Registry.find("MenuBackdrop"), nil
local light = nil
for _, each in gui:GetDescendants() do
	if each:IsA("TextLabel") and each.Text == "LIGHT" then
		light = light or each
	end
end
expect(light ~= nil, "the word LIGHT")
local tonight = Registry.find("MenuTonight"):handle().intro
local watchers = {
	watcher("bulb", function()
		return backdrop:getLevel()
	end),
	-- What the bulb takes from it is the bulb's.
	watcher("LIGHT", function()
		return 1 - light.TextTransparency
	end),
	watcher("photograph", function()
		return tonight.art
	end),
}
local function look(dt: number)
	now += dt
	if gui.Enabled then
		for _, each in watchers do
			each()
		end
	end
end
game:GetService("RunService").RenderStepped:Connect(look)

menu()
run(5)
for turn = 1, tonumber(CFG.extra["for"]) or 40 do
	-- (Not a whole number of anything, so that each one ends somewhere else in the flicker.)
	local seconds = 5 + turn % 7 * 0.37
	hear("LobbyStateChanged", {
		mode = "Classic",
		countdown = seconds,
		endsAt = workspace:GetServerTimeNow() + seconds,
		players = 1,
		starring = { { me.UserId, me.DisplayName } },
		maxPlayers = 8,
		canStart = true,
		awaitingChoice = false,
		inProgress = false,
		waveIndex = 0,
		joinable = true,
		pickedBy = me.Name,
	})
	run(11.3)
end

table.sort(changes, function(a, b)
	return a.at < b.at
end)
local moments = {}
for _, change in changes do
	local before = moments[#moments]
	-- (LIGHT goes down with the bulb. Where a dip of its own has just ended it joins it a moment late: one sag, not two.)
	local same = moments[#moments - 1]
	-- (Two frames of difference are none. The same one twice is two changes, however quick.)
	if before and change.at - before.at < 0.04 and not string.find(before.who, change.who, 1, true) then
		before.who ..= "+" .. change.who
	elseif not (same and same.who == "bulb" and same.way == change.way and change.at - same.at < 0.12) then
		table.insert(moments, { at = change.at, who = change.who, way = change.way })
	end
end
local worst, where = 0, 0
for index, first in moments do
	local n = 0
	for other = index, #moments do
		if moments[other].at - first.at >= 0.99 then
			break
		end
		n += 1
	end
	if n > worst then
		worst, where = n, index
	end
	if CFG.extra.tell then
		print(string.format("%7.2f %s", first.at, first.who))
	end
end
local told = {}
for index = where, math.min(where + worst - 1, #moments) do
	table.insert(told, string.format("%s at %.2f", moments[index].who, moments[index].at))
end
print(
	string.format(
		"%d changes in %.0f s, at most %d in one second: %s",
		#moments,
		now,
		worst,
		table.concat(told, ", ")
	)
)
expect(#moments >= 100, "the lights went out (%d changes)", #moments)
expect(worst <= MOST, "%d changes in one second", worst)
