--[[
	cards_list — WHO IS HERE, in the main menu: by its button, by its key and from a controller, with however many people.

	    people=1|4|8|30   how many are on the server (8)
	    round=1           a round is on, and this player is in the menu
]]

local count = tonumber(CFG.extra.people) or 8
local List = Registry.find("PlayerListController")
local GA = Attributes.Game
local Menu = menu()

local NAMES = {
	"Marcus",
	"xX_SurvivorKing_99Xx",
	"Zoe",
	"NightOwl",
	"Francis_the_Second",
	"Bill",
	"LampLighter",
	"Ellis",
	"coach",
	"Rochelle",
	"BaconHair2014",
	"Nick",
	"Al",
	"TheLastBulb",
	"GrannyWithAShotgun",
	"Kai",
	"Mia_Plays",
	"Sam",
	"DustyRoads",
	"QuietPlace",
	"Ivy",
	"Otto",
	"Boomer_Bait",
	"Pim",
	"Jules",
	"OneMoreRound",
	"Theo",
	"Rae",
	"Wes",
}
local CARDS = {
	"",
	"CardStreetSign",
	"CardNeon",
	"CardEvidenceTag",
	"CardLicensePlate",
	"CardMovieTicket",
	"CardWarningTape",
	"CardNewMorning",
	"CardZombieville",
	"CardClinton",
	"CardCrossroads",
	"CardBackrooms",
	"CardAlpha",
}
local COLORS = { "", "ColorMint", "", "ColorStreetlight", "", "ColorTvBlue", "", "ColorEmber", "ColorLilac" }
local BADGES = {
	"FirstNight,FirstLight,AlphaSurvivor",
	"",
	"EscapedClinton,BigGame",
	"FoundWally",
	"",
	"SurvivedDevil,AllAlone,LootRoom",
}
local STATES = { "Healthy", "Incapacitated", "Healthy", "Dead", "Hurt", "Spectating", "Spectating" }

me:SetAttribute(PA.WornCard, "CardNeon")
me:SetAttribute(PA.WornBadges, "FirstLight,EscapedZombieville,MyOwnGun")
if CFG.extra.round then
	workspace:SetAttribute(GA.Mode, CFG.extra.mode or "Classic")
	workspace:SetAttribute(GA.RoundState, "InProgress")
end
local others = {}
for index = 1, count - 1 do
	local who = E.addPlayer("user_" .. index, 2000 + index, NAMES[(index - 1) % #NAMES + 1])
	who:SetAttribute(PA.Level, (index * 37) % 101)
	who:SetAttribute(PA.WornCard, CARDS[index % #CARDS + 1])
	who:SetAttribute(PA.WornColor, COLORS[index % #COLORS + 1])
	who:SetAttribute(PA.WornBadges, BADGES[index % #BADGES + 1])
	who:SetAttribute(PA.State, STATES[(index - 1) % #STATES + 1])
	who:SetAttribute(PA.LeftMatch, if index % 7 == 0 then nil else index % 6 == 5)
	who:SetAttribute(PA.RoundKills, (index * 53) % 90)
	who:SetAttribute(PA.Idle, index % 5 == 3)
	who:SetAttribute(PA.VersusRole, if index % 2 == 0 then "Infected" else "Survivor")
	table.insert(others, who)
end
run(1)

local corner = gui("FL_PeopleButton")
expect(corner ~= nil and corner.Enabled, "the button is there in the menu")
local button = corner:FindFirstChild("People", true)
checkFingers(corner, "the button")
checkGlass(corner, "the button")
SHOT("menu")

-- Nothing of the menu lies under it.
do
	local b = nil
	for _, each in buttons(corner) do
		b = each.rect
	end
	for _, each in words(gui("FL_MainMenu")) do
		-- The words themselves: the box of a title is far wider than the title.
		local r, box = table.clone(each.rect), each.item.box
		if each.object.TextXAlignment == Enum.TextXAlignment.Left then
			r[3] = math.min(r[3], ui.glass(box.inX, box.inY) + each.set.width)
		end
		local over = math.min(b[3], r[3]) - math.max(b[1], r[1]) > 0
			and math.min(b[4], r[4]) - math.max(b[2], r[2]) > 0
		expect(not over, "the button lies on %s '%s'", pathOf(each.object), each.text)
	end
end

if DEVICE.pad then
	key(Enum.KeyCode.ButtonSelect, 0) -- (not held: that is the pause menu's)
	run(0.5)
	if Registry.find("PauseController"):isOpen() then
		Registry.find("PauseController"):close()
		run(0.5)
	end
	input.keyDown(Enum.KeyCode.ButtonSelect)
	run(0.4)
	key(Enum.KeyCode.DPadDown)
	input.keyUp(Enum.KeyCode.ButtonSelect)
	run(0.5)
	expect(List:isOpen(), "the view button and down open it")
	expect(not Registry.find("PauseController"):isOpen(), "and not the pause menu with it")
else
	tap(button)
	run(1.2)
	expect(List:isOpen(), "the button opens it")
end
local screen = gui("FL_PlayerList")
quiet(screen, 2)
SHOT("list" .. count)
checkGlass(screen, "the list")
checkFingers(screen, "the list")
for _, each in spills(screen) do
	-- What is on a card is looked at in cards_names.
	if not string.find(pathOf(each.object), "NameCard", 1, true) then
		fail("'%s' is %.0f wide in %.0f", each.text, each.wide, each.room)
	end
end
expect(not corner.Enabled, "the button is gone while it is up")

local function row(who): any
	for _, frame in screen:FindFirstChild("List", true):GetChildren() do
		if frame.Name == "Row" then
			local name = frame:FindFirstChild("Name", true)
			if name and string.upper(name.ContentText) == string.upper(who.DisplayName) then
				return frame
			end
		end
	end
	return nil
end
expect(row(me) and row(me).LayoutOrder == 1, "you are first")

if count > 1 then
	-- A row opens: a friend can be asked, and here in the menu the party.
	local who = others[1]
	local press = row(who):FindFirstChild("Press", true)
	tap(press)
	run(0.5)
	SHOT("open" .. count)
	checkFingers(screen, "an open row")
	local actions = row(who):FindFirstChild("Actions")
	expect(actions.Visible, "the row opens")
	expect(actions:FindFirstChild("Friend").Visible, "ADD FRIEND is there")
	expect(actions:FindFirstChild("Party").Visible, "INVITE TO PARTY is there")
	local before = #sent
	tap(actions:FindFirstChild("Party"))
	run(0.5)
	local invited = 0
	for index = before + 1, #sent do
		if sent[index].name == "PartyInvite" then
			invited += 1
			expect(sent[index].args[1] == who.UserId, "the right one is invited")
		end
	end
	expect(invited == 1, "one PartyInvite was sent, not %d", invited)
	tap(actions:FindFirstChild("Party"))
	run(1)
	expect(#sent == before + invited or sent[#sent].name ~= "PartyInvite", "a second press sends nothing")
	SHOT("invited" .. count)

	-- They leave while their row is open.
	who.Parent = nil
	E.emit(E.service("Players"), "PlayerRemoving", who)
	who:Destroy()
	run(0.5)
	expect(row(who) == nil, "whoever leaves is gone from the list")
	expect(List:isOpen(), "and the list stays")
	SHOT("left" .. count)
	if DEVICE.pad then
		local on = E.service("GuiService").SelectedObject
		expect(on ~= nil and on:IsDescendantOf(screen), "a controller still stands somewhere")
	end
end

-- The last row can be reached and opened.
if count > 8 then
	local last
	for _, frame in screen:FindFirstChild("List", true):GetChildren() do
		if frame.Name == "Row" and (last == nil or frame.LayoutOrder > last.LayoutOrder) then
			last = frame
		end
	end
	tap(last:FindFirstChild("Press", true))
	run(0.6)
	expect(last:FindFirstChild("Actions").Visible, "the last row opens")
	SHOT("last" .. count)
	checkFingers(screen, "the last row")
end

-- And it goes: by CLOSE, and the menu has the screen again.
local close = screen:FindFirstChild("Close", true)
if DEVICE.pad then
	key(Enum.KeyCode.ButtonB)
	run(0.5)
	if List:isOpen() then
		key(Enum.KeyCode.ButtonB)
	end
else
	tap(close)
end
run(1)
expect(not List:isOpen(), "it closes")
expect(Menu:page() == "Root", "the menu stands again")
expect(corner.Enabled, "and the button is back")
for _, line in ERRORS do
	print("ERROR", line)
end
