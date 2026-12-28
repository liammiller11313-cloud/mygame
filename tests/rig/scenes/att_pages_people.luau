--[[
	att_pages_people — every page for the two ends of what a player can be, and for a long name. Run with boot=0.

	who=none   the first evening: level 1, nothing bought, nothing earned, 0 Scrip, 0 watts, no round finished
	who=all    level 100, 9,999,999 dollars, all there is, every lamp lit and taken
	name=      the name; WWWWWWWWWWWWWWWWWWWW is the widest there is
	day=       which day of the season it is (1 to 57, 0 for the last minute, 60 for over); none for no season
	late=      this controller's page is open before anything has come from the server, and it all comes then
	only=      these pages; draw=1 for the pictures

	Of each: words that run out of their box, stand off the glass or behind Roblox's buttons, letters smaller than the
	game's smallest, numbers from a thousand up without their commas.
]]
local X = CFG.extra
local Season = require(moduleAt("shared/Config/SeasonConfig"))
local Sheet = require(moduleAt("shared/Config/SheetConfig"))
local ALL = X.who == "all"
if X.day then
	local day = tonumber(X.day)
	Season.StartsAt = os.time() - (if day == 0 then 56 else day - 1) * 86400 - 60
	if day == 0 then
		local ends = workspace:GetServerTimeNow() + 60
		Season.endsAt = function()
			return ends
		end
	end
end
if X.name then
	me._p.Name, me.DisplayName = X.name, X.name
end
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
local Look = require(moduleAt("shared/Config/LookConfig"))
local Badge = require(moduleAt("shared/Config/BadgeConfig"))
local Smith = require(moduleAt("shared/Config/GunsmithConfig"))
local Pass = require(moduleAt("shared/Config/PassConfig"))
local Economy = require(moduleAt("shared/Config/EconomyConfig"))
local Maps = require(moduleAt("shared/Config/MapConfig"))
local find = Registry.find
guns()

local function set(list, id)
	local out = {}
	if ALL then
		for _, each in list do
			out[if id then each[id] else each] = true
		end
	end
	return out
end
local owned, passes = {}, {}
for id in Economy.defaultOwned() do
	owned[id] = true
end
for _, item in Economy.Catalogue do
	owned[item.id] = ALL or owned[item.id]
end
for _, pass in Pass.Passes do
	passes[pass.id] = { owns = ALL, known = true }
end
local smith = { owned = set(Smith.PaintOrder), guns = {} }
for id in set(Smith.CharmOrder) do
	smith.owned[id] = true
end
if ALL then
	smith.guns =
		{ M4A1 = { xp = Smith.xpFor(20) + 5000, paint = "Tiger", charm = "Duck", name = "WWWWWWWWWWWWWWWW" } }
	me:SetAttribute(PA.WornCard, "CardLongNight")
	me:SetAttribute(PA.WornBadges, table.concat({ Badge.Order[1], Badge.Order[2], Badge.Order[3] }, ","))
end
local history = {}
for index = 1, if ALL then 8 else 0 do
	history[index] = {
		mode = ({ "Classic", "Campaign", "EveryMan", "Versus" })[index % 4 + 1],
		map = ({ "Zombieville", "Clinton", "Backrooms", "Crossroads" })[index % 4 + 1],
		difficulty = ({ "Devil", "Hard" })[index % 2 + 1],
		wave = 15,
		won = index % 2 == 0,
		kills = 1234,
		revives = 12,
		when = os.time() - index * 90000,
	}
end
local lifetime = { rounds = 0, kills = 0, victories = 0, headshots = 0, revives = 0, bestWave = 0 }
if ALL then
	for _, key in
		{
			"rounds",
			"kills",
			"victories",
			"headshots",
			"revives",
			"specialKills",
			"bossKills",
			"rifleKills",
			"pistolKills",
			"smgKills",
			"shotgunKills",
			"meleeKills",
			"wavesSurvived",
			"weeklies",
			"rivalRounds",
			"rivalWins",
			"escZombieville",
			"escClinton",
			"escBackrooms",
			"escCrossroads",
		}
	do
		lifetime[key] = 1234567
	end
	lifetime.bestWave, lifetime.bestCampaignWave, lifetime.bestRound, lifetime.bestRevives =
		15, 40, 31460, 112
	lifetime.fastestEscape, lifetime.longestRound = 1300, 7260
end
local full = 0
for lamp = 1, #Season.Lamps do
	full = Season.with(full, lamp)
end
local watts = 0
for _, lamp in Season.Lamps do
	watts += lamp.cost
end
local stamps = {}
if ALL then
	for _, map in Maps.ids() do
		stamps[map] = set(Sheet.Stamps, "id")
	end
end

if X.late then
	find(X.late):open()
	run(1.5)
end
local Menu = menu({
	level = if ALL then 100 else 1,
	dollars = if ALL then 9999999 else 0,
	scrip = if ALL then 999999 else 0,
	rounds = 0,
	owned = owned,
	smith = smith,
	passes = passes,
	loadouts = if ALL
		then nil
		else {
			{ Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" },
			{ Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" },
			{ Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" },
		},
	tourPaid = X.tour ~= "1",
	extra = {
		looks = {
			owned = set(Look.List, "id"),
			worn = { Card = if ALL then "CardLongNight" else "", Color = "" },
		},
		badges = set(Badge.Order),
		history = history,
	},
})
hear("ProgressionSynced", {
	xp = if ALL then 4821000 else 0,
	level = if ALL then 100 else 1,
	into = if ALL then 90000 else 0,
	cost = if ALL then 175000 else 250,
	scrip = if ALL then 999999 else 0,
	passTier = if ALL then 100 else 0,
	degraded = false,
	quests = {},
	weekly = {},
	login = {
		day = if ALL then 7 else 1,
		streak = if ALL then 365 else 1,
		pending = X.login == "1",
		dollars = 300,
		scrip = 15,
	},
	day = 20000,
	week = 2850,
	lifetime = lifetime,
	season = if X.day
		then {
			id = Season.Id,
			watts = if ALL then watts + 5000 else 0,
			taken = if ALL then full else 0,
			bought = if ALL then full else 0,
			endsAt = Season.endsAt(),
		}
		else nil,
	sheets = stamps,
})
run(1.5)

local SMALLEST = 9
local seen = {}
local function look(tag: string)
	SHOT(tag)
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and gui.Name ~= "FL_Dread" then
			for _, each in spills(gui) do
				local key = tag .. pathOf(each.object)
				if not seen[key] then
					seen[key] = true
					expect(
						false,
						"%s: '%s' runs out of its box, %.0f x %.0f in %.0f x %.0f (%s)",
						tag,
						each.text,
						each.wide,
						each.high,
						each.room,
						each.tall,
						pathOf(each.object)
					)
				end
			end
			for _, each in words(gui) do
				local text = each.text
				local bare = string.match(" " .. text .. " ", "[%s%$x◈%+](%d%d%d%d%d+)[%s%.]")
				expect(not bare, "%s: a number without its commas: '%s' (%s)", tag, text, pathOf(each.object))
				local set_ = each.set
				if set_ and set_.cut then
					local key = tag .. text
					if not seen[key] then
						seen[key] = true
						print(string.format("CUT   %s: '%s' (%s)", tag, text, pathOf(each.object)))
					end
				end
				if set_ and set_.size and set_.size < SMALLEST and not seen[tag .. pathOf(each.object)] then
					seen[tag .. pathOf(each.object)] = true
					print(
						string.format("SMALL %s: %.1f '%s' (%s)", tag, set_.size, text, pathOf(each.object))
					)
				end
			end
		end
	end
end
local function wanted(name: string): boolean
	return not X.only or string.find("," .. X.only .. ",", "," .. name .. ",", 1, true) ~= nil
end
local function page(name: string, controller: string, method: string?, ...)
	if wanted(name) then
		local it = find(controller)
		it[method or "open"](it, ...)
		run(2.5)
		look(name)
		local gui = nil
		it:close()
		run(0.6)
	end
end

if X.late then
	run(1)
	look("late_" .. X.late)
	expect(find(X.late):isOpen(), "%s is still open", X.late)
	if X.late == "SeasonController" then
		-- The purse has just grown from 0 to all there is, beside the way to the codes.
		local page = playerGui.FL_Season
		local codeX, _, codeWide = absolute(page:FindFirstChild("Code", true))
		local purseX = absolute(page:FindFirstChild("Scrip", true))
		expect(
			codeX + codeWide <= purseX + 1,
			"GOT A CODE? ends at %.0f and the purse begins at %.0f",
			codeX + codeWide,
			purseX
		)
	end
	local at = game:GetService("GuiService").SelectedObject
	expect(not DEVICE.pad or (at and shown(at)), "%s, late: the controller stands on %s", X.late, pathOf(at))
	find(X.late):close()
	run(0.6)
end
if wanted("menu") then
	look("menu")
end
if wanted("modes") then
	Menu:showModes()
	run(1.5)
	look("modes")
	local foot = playerGui.FL_MainMenu:FindFirstChild("Lobby", true):FindFirstChild("Caption", true).Text
	expect(foot == "CHOOSE A MODE TO START", "beside the modes the poster says '%s'", foot)
	Menu:showRoot()
	run(1)
end
page("shop", "ShopController")
page("kits", "InventoryController", "open")
for _, id in { "Weapons", "Cosmetics", "Cards", "Badges", "Records" } do
	page("inv" .. id, "InventoryController", "open", id)
end
page("gunsmith", "GunsmithController", "open", "M4A1")
page("abilities", "AbilityPanelController")
page("career", "CareerController")
page("ranks", "LeaderboardController")
if X.day then
	page("street", "SeasonController")
	page("missions", "SeasonController", "openSheets")
else
	page("codes", "CodesController")
end
page("settings", "SettingsController")
page("play", "PlayController")
page("howto", "BriefController", "openHowTo")
for index, name in { X.name or "NightOwl_77", "BrickLayer", "Moth" } do
	local other = E.addPlayer(name .. (if X.name then "" else ""), 2000 + index, name)
	other:SetAttribute(PA.Level, if ALL then 100 else index)
	other:SetAttribute(PA.LeftMatch, false)
	if ALL then
		other:SetAttribute(PA.WornCard, "CardLongNight")
		other:SetAttribute(
			PA.WornBadges,
			table.concat({ Badge.Order[4], Badge.Order[5], Badge.Order[6] }, ",")
		)
		other:SetAttribute(PA.Callsign, "KeepsTheLightsOn")
	end
end
run(0.5)
page("people", "PlayerListController")

-- The season's last seconds with THE STREET open, and what is left when they are over.
if X.day == "0" then
	local street = find("SeasonController")
	street:open()
	run(1)
	expect(street:isOpen(), "THE STREET opens in its last minute")
	while workspace:GetServerTimeNow() < Season.endsAt() + 3 do
		run(1)
	end
	look("ended")
	print(
		"the season is over ("
			.. tostring(not Season.isOn(workspace:GetServerTimeNow()))
			.. "): THE STREET is "
			.. (if street:isOpen() then "open" else "closed")
	)
	local at = game:GetService("GuiService").SelectedObject
	expect(not DEVICE.pad or (at and shown(at)), "the end: the controller stands on %s", pathOf(at))
	street:close()
	run(1)
	Menu:showModes()
	run(1)
	look("after")
end
