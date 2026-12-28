--[[
	street_ends — what the plate on THE STREET says about the end of the season.

	The season ends in one and the same second for everybody, which is an evening in America and past midnight in Europe.
	The plate names the last day somebody can play it, on their own calendar: run it with TZ=America/Chicago in front of
	the command and it is a day earlier than with TZ=Asia/Tokyo.
]]
local Meter = require(moduleAt("client/UI/Season/Meter"))
local HOUR, DAY = 3600, 86400
local function says(left: number, wanted: string)
	local said = Meter.ends(workspace:GetServerTimeNow() + left)
	expect(said == wanted, "%s before the end it says %s, not %s", tostring(left), said, wanted)
end
says(-1, "IT IS OVER")
says(0, "IT IS OVER")
says(10 * 60, "ENDS WITHIN THE HOUR")
says(HOUR - 1, "ENDS WITHIN THE HOUR")
says(HOUR + 60, "ENDS IN 1 HOUR")
says(2 * HOUR - 1, "ENDS IN 1 HOUR")
says(2 * HOUR + 60, "ENDS IN 2 HOURS")
says(2 * DAY - 60, "ENDS IN 47 HOURS")
says(2 * DAY + 60, "ENDS IN 2 DAYS")
says(8 * DAY - 60, "ENDS IN 7 DAYS")
expect(Meter.ends(0) == "", "without a season it says nothing")

-- The real one: eight weeks from Monday, December 28, 2026, midnight in universal time.
local ends = 1798416000 + 8 * 7 * DAY
local last, zone = os.date("*t", ends - 1), os.date("%Z", ends)
local said = Meter.ends(ends)
expect(said == string.format("ENDS FEBRUARY %d", last.day), "in %s it says %s", tostring(zone), said)
expect(last.day == 21 or last.day == 22, "the last day is the 21st or the 22nd, not the %d.", last.day)
local there = os.date("*t", ends)
print(
	string.format("in %s: %s, and it is over there at %02d:%02d", tostring(zone), said, there.hour, there.min)
)
