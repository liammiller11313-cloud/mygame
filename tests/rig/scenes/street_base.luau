--[[
	street_base — what the scenes of THE STREET begin with: a season that began three days ago, the client in the menu,
	and a server that answers what the page asks for.

		local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
		boot()
		Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
		B.begin()

	The scene has to be run with boot=0: the day of the season is set before the game starts, as it is for real. The
	two names are what the engine gives a scene when it has started the game itself.

	watts=215     how far one is        scrip=385   what is in the purse
	taken=3       the first three gifts are taken; taken=all what is lit; bought=2,4 those of the second row
	season=0      no season             sheets=1    a stand-in for MISSIONS, when the tree has no file of its own
]]
local X = CFG.extra
local B = {}
local Season = require(moduleAt("shared/Config/SeasonConfig"))
local Sheet = require(moduleAt("shared/Config/SheetConfig"))
B.Season = Season
if X.season ~= "0" then
	Season.StartsAt = os.time() - 3 * 86400
end
if X.sheets == "0" then
	Sheet.Enabled = false
end

B.watts = tonumber(X.watts) or 215
B.scrip = tonumber(X.scrip) or 385
B.taken, B.bought = 0, 0
local lit = Season.litBy(B.watts)
for lamp = 1, if X.taken == "all" then lit else tonumber(X.taken) or 0 do
	B.taken = Season.with(B.taken, lamp)
end
for lamp in string.gmatch(X.bought or "", "%d+") do
	B.bought = Season.with(B.bought, tonumber(lamp))
end
B.log = {}
B.deaf = false

function B.sync()
	me:SetAttribute(PA.Scrip, B.scrip)
	hear("ProgressionSynced", {
		xp = 48210,
		level = 24,
		into = 900,
		cost = 1750,
		scrip = B.scrip,
		passTier = 7,
		degraded = false,
		quests = {},
		weekly = {},
		login = { day = 3, streak = 3, pending = false, dollars = 300, scrip = 15 },
		day = 20000,
		week = 2850,
		lifetime = { rounds = 12, kills = 2568, victories = 3 },
		season = if X.season ~= "0"
			then {
				id = Season.Id,
				watts = B.watts,
				taken = B.taken,
				bought = B.bought,
				endsAt = Season.endsAt(),
			}
			else nil,
		sheets = {},
	})
end

--[[ The server's answer to a press on a gift, as Economy/SeasonService gives it. ]]
function B.answer(name: string, lamp: number)
	local more = name == "BuyGift"
	local entry = Season.Lamps[lamp]
	local gift = if more then entry.more else entry.gift
	local bits = if more then B.bought else B.taken
	local function no(reason: string)
		hear("GiftTaken", { lamp = lamp, more = more, ok = false, reason = reason })
	end
	if lamp > Season.litBy(B.watts) then
		return no("THAT LAMP IS NOT LIT YET")
	elseif Season.has(bits, lamp) then
		return no("YOU HAVE THAT ALREADY")
	elseif more and B.scrip < gift.price then
		return no("NOT ENOUGH SCRIP")
	end
	if more then
		B.scrip -= gift.price
		B.bought = Season.with(bits, lamp)
	else
		B.scrip += gift.amount or 0
		B.taken = Season.with(bits, lamp)
	end
	hear("GiftTaken", { lamp = lamp, more = more, ok = true, gift = B.instead or gift })
	B.sync()
end

P.onSend = function(name, ...)
	table.insert(B.log, { name = name, ... })
	if B.deaf then
		return
	end
	if name == "TakeGift" or name == "BuyGift" then
		local lamp = ...
		task.delay(0.15, B.answer, name, lamp)
	end
end
function B.sentOf(name: string): (number, any)
	local count, last = 0, nil
	for _, each in B.log do
		if each.name == name then
			count += 1
			last = each
		end
	end
	return count, last
end

-- Once the game is up: into the menu, with the season as the server has it.
function B.begin()
	B.menu = menu({ scrip = B.scrip })
	B.sync()
	run(0.3)
	B.page = Registry.find("SeasonController")
end

function B.gui()
	return playerGui:FindFirstChild("FL_Season")
end
function B.find(name: string, under: any?): any
	return (under or B.gui()):FindFirstChild(name, true)
end
function B.press(button)
	tap(button)
	run(0.35)
end
--[[ A tape's own words: the sheet has them on its strip. ]]
function B.word(tape): string
	return tape.Strip.Word.Text
end
function B.acts(): { any }
	local out = {}
	for index = 1, 2 do
		local tape = B.find("Act" .. index)
		if tape and tape.Visible then
			table.insert(out, tape)
		end
	end
	return out
end
-- The paper of a lamp, by its number: the lamps are drawn in the order they came near.
function B.paper(lamp: number, more: boolean?): any
	local left
	for _, place in B.find("lamps"):GetChildren() do
		if place.Name == "Lamp" and place.Post.Number.Digits.Text == tostring(lamp) then
			left = place.Position.X.Offset
		end
	end
	if not left then
		return nil
	end
	for _, hanging in B.find("papers"):GetChildren() do
		if
			hanging.Name == "Hanging"
			and hanging.Position.X.Offset > left
			and hanging.Position.X.Offset < left + B.cell()
		then
			return hanging:FindFirstChild(if more then "More" else "Gift")
		end
	end
	return nil
end
function B.cell(): number
	local at = {}
	for _, place in B.find("lamps"):GetChildren() do
		if place.Name == "Lamp" then
			return place.Size.X.Offset
		end
	end
	return at[1] or 0
end
return B
