--[[
	truth_locale: until when somebody is banned, on REMOVED AND BANNED, for an owner whose Roblox speaks a language that has
	no way of writing dates (DateTime:FormatLocalTime throws then), and for an American (boot=0).
]]

local Config = require(moduleAt("shared/Config/GameConfig"))
me._p.UserId = Config.Owners[1]
me._p.LocaleId = "sv-se"
boot()
Registry = require(moduleAt("shared/Util/Registry"))
Attributes = require(moduleAt("shared/Net/Attributes"))
PA = Attributes.Player
menu({ rounds = 30 })
run(1)
local Page = Registry.find("BouncerPage")
local ENDS = 1798632000 -- December 30, 2026, noon

local function line(): string
	Page:open()
	run(0.8)
	local bans = { { id = 5001, name = "marcus_1", display = "Marcus", at = ENDS - 86400, ends = ENDS } }
	hear("BouncerNews", { kind = "Page", left = {}, bans = bans, failed = false, studio = false })
	run(0.5)
	for _, each in gui("FL_BouncerPage"):GetDescendants() do
		if each:IsA("TextLabel") and string.find(each.Text, "BANNED UNTIL", 1, true) then
			return each.Text
		end
	end
	return "nothing"
end
local swedish = line()
expect(string.find(swedish, "BANNED UNTIL DEC 30, %d%d:00"), "a date all the same: '%s'", swedish)
Page:close()
run(0.5)
me._p.LocaleId = "en-us"
local american = line()
expect(string.find(american, "BANNED UNTIL DEC 30, %d+:00 [AP]M"), "and an American one: '%s'", american)
