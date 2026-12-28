--[[
	fix_menu_light — what is lit in the menu changes at most three times in any second: the bulb behind it, the word LIGHT
	and the photograph on tonight's sheet, taken together, while the lights come on and for five minutes after. Two that
	change in the same moment are one change. Run with hz=60. for= is how many seconds of the menu are watched, tell=1 says each change.
]]
local FOR = tonumber(CFG.extra["for"]) or 300
local MOST = 3
local now = 0
local changes: { { at: number, who: string } } = {}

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
			table.insert(changes, { at = turnAt, who = who })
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
-- And once more the way it is after a round.
local Menu = Registry.find("MainMenuController")
Menu:close()
run(1)
Menu:open()
run(FOR)

table.sort(changes, function(a, b)
	return a.at < b.at
end)
local moments = {}
for _, change in changes do
	local before = moments[#moments]
	-- (Two frames of difference are none. The same one twice is two changes, however quick.)
	if before and change.at - before.at < 0.04 and not string.find(before.who, change.who, 1, true) then
		before.who ..= "+" .. change.who
	else
		table.insert(moments, { at = change.at, who = change.who })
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
expect(#moments >= 40, "the light still flickers (%d changes)", #moments)
expect(worst <= MOST, "%d changes in one second", worst)
