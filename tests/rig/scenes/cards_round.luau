--[[
	cards_round — WHO IS HERE in the middle of a round: the look with the key held, the list that stays, the button
	beside PAUSE, what is said of everybody, and that the player has their controls back afterwards.

	    people=8          how many are on the server
	    mode=Versus|EveryMan|Campaign
]]

local count = tonumber(CFG.extra.people) or 8
local List, Input = Registry.find("PlayerListController"), Registry.find("InputController")
local GA = Attributes.Game
local mode = CFG.extra.mode or "Classic"
menu()
round({ wave = 7, mode = mode, mates = math.min(count - 1, 7) })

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
	"CardStreetSign",
	"CardNewMorning",
	"CardMovieTicket",
	"CardWarningTape",
	"CardCrossroads",
	"CardEvidenceTag",
	"CardClinton",
	"CardLicensePlate",
	"CardZombieville",
	"CardBackrooms",
	"CardAlpha",
	"",
}
local COLORS = { "", "ColorMint", "", "", "ColorTvBlue", "ColorEmber", "" }
local BADGES = {
	"FirstNight,FirstLight,AlphaSurvivor",
	"EscapedClinton,BigGame",
	"SurvivedDevil,AllAlone,LootRoom",
	"FoundWally",
	"",
	"Lifeline,CloseWork",
	"SevenNights",
}
local STATES = { "Healthy", "Hurt", "Incapacitated", "Healthy", "Dead", "Spectating", "Spectating" }
local others = {}
for _, each in E.service("Players"):GetPlayers() do
	if each ~= me then
		table.insert(others, each)
	end
end
for index = #others + 1, count - 1 do
	others[index] = E.addPlayer("user_" .. index, 3000 + index, NAMES[index])
end
for index, who in others do
	E.write(who, "DisplayName", NAMES[(index - 1) % #NAMES + 1])
	local state = STATES[(index - 1) % #STATES + 1]
	who:SetAttribute(PA.Level, (index * 37 + 3) % 101)
	who:SetAttribute(PA.WornCard, CARDS[(index - 1) % #CARDS + 1])
	who:SetAttribute(PA.WornColor, COLORS[(index - 1) % #COLORS + 1])
	who:SetAttribute(PA.WornBadges, BADGES[(index - 1) % #BADGES + 1])
	who:SetAttribute(PA.State, state)
	who:SetAttribute(
		PA.LeftMatch,
		if state ~= "Spectating" then false elseif index % 2 == 0 then false else true
	)
	who:SetAttribute(PA.RoundKills, (index * 53) % 90)
	who:SetAttribute(PA.Idle, index % 7 == 4)
	who:SetAttribute(PA.VersusRole, if index % 2 == 0 then "Infected" else "Survivor")
	who:SetAttribute(PA.Place, if mode == "EveryMan" and state == "Dead" then 6 else 0)
end
me:SetAttribute(PA.WornCard, "CardNeon")
me:SetAttribute(PA.WornBadges, "FirstLight,EscapedZombieville,MyOwnGun")
me:SetAttribute(PA.LeftMatch, false)
-- Two of them are friends, and one of those is in the party.
rawset(me, "IsFriendsWithAsync", function(_, id: number)
	return id == others[1].UserId or (others[4] ~= nil and id == others[4].UserId)
end)
if count > 4 then
	hear("PartyState", {
		inParty = true,
		host = me.Name,
		members = { me.Name, others[4].Name },
		ready = {},
		invited = {},
		mode = mode,
		code = "KX7P2M",
		invitedBy = nil,
	})
end
run(1)

local screen, corner = gui("FL_PlayerList"), gui("FL_PeopleButton")
local TAB = Enum.KeyCode.Tab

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
local function status(who): string
	local frame = row(who)
	return if frame
		then frame:FindFirstChild("Status").Text .. " | " .. frame:FindFirstChild("Line").Text
		else "nobody"
end
local function controls(tag: string)
	expect(Input:isEnabled(), "%s: the player has their controls", tag)
	expect(not Registry.find("PauseController"):isOpen(), "%s: nothing is paused", tag)
end

if DEVICE.touch then
	expect(corner.Enabled, "the button is beside the pause button")
	checkFingers(corner, "the button")
	SHOT("hud")
	tap(corner:FindFirstChild("People", true))
elseif DEVICE.pad then
	expect(not corner.Enabled, "no button without a thumb")
	input.keyDown(Enum.KeyCode.ButtonSelect)
	run(0.4)
	key(Enum.KeyCode.DPadDown)
	input.keyUp(Enum.KeyCode.ButtonSelect)
else
	expect(not corner.Enabled, "no button without a thumb")
	SHOT("hud")
	-- Held: a look, and nothing is taken away for it.
	input.keyDown(TAB)
	run(0.6)
	expect(List:isOpen(), "it is there while the key is down")
	controls("a look")
	expect(#buttons(screen) == 0, "and nothing on it takes a press (%d)", #buttons(screen))
	expect(not screen:FindFirstChild("Scrim", true).Visible, "and no sheet lies under it")
	SHOT("look")
	input.keyUp(TAB)
	run(0.2)
	expect(not List:isOpen(), "it goes with the key")
	controls("after a look")
	-- Pressed: it stays.
	key(TAB, 0.1)
	run(0.5)
	expect(List:isOpen(), "a short press keeps it")
	expect(not Input:isEnabled(), "and it has the controls")
	key(TAB, 0.1)
	run(0.5)
	expect(not List:isOpen(), "the next press puts it away")
	controls("after a press")
	key(TAB, 0.1)
end
run(1.2)
expect(List:isOpen(), "it is open")
quiet(screen, 2)
SHOT("list" .. count .. (if mode == "Classic" then "" else mode))
checkGlass(screen, "the list")
checkFingers(screen, "the list")
print("you:", status(me))
for index = 1, math.min(#others, 7) do
	print(others[index].DisplayName .. ":", status(others[index]), row(others[index]).LayoutOrder)
end
expect(row(me).LayoutOrder == 1, "you are first")
if count > 4 then
	expect(row(others[4]).LayoutOrder == 2, "your party comes next")
end
if count >= 8 and mode == "Classic" then
	expect(string.find(status(others[3]), "DOWN", 1, true) ~= nil, "somebody is down")
	expect(string.find(status(others[5]), "DEAD", 1, true) ~= nil, "somebody is dead")
	expect(string.find(status(others[6]), "WATCHING", 1, true) ~= nil, "somebody is watching")
	expect(
		string.find(status(others[7]), "IN THE MENU | $", 1) ~= nil,
		"somebody is in the menu, with nothing under it"
	)
end

if count == 1 then
	-- By yourself: it says so, and your own row says what there is to say in a round.
	expect(screen:FindFirstChild("Alone", true).Visible, "it says that nobody else is here")
	tap(row(me):FindFirstChild("Press", true))
	run(0.5)
	expect(
		row(me):FindFirstChild("Actions"):FindFirstChild("Nothing").Visible,
		"your own row says how the card is changed"
	)
	SHOT("alone")
	List:close()
	run(0.3)
	controls("at the end")
	return
end

-- What happens in the round is on it at once, and the order a moment later.
others[2]:SetAttribute(PA.State, "Incapacitated")
others[2]:SetAttribute(PA.RoundKills, 400)
run(0.2)
if mode ~= "EveryMan" then
	expect(string.find(status(others[2]), "DOWN", 1, true) ~= nil, "who goes down is DOWN at once")
end
run(1.5)
if count > 4 then
	expect(
		row(others[2]).LayoutOrder == 3,
		"and stands where their kills put them (%d)",
		row(others[2]).LayoutOrder
	)
end

-- A row in a round: a friend can be asked, the party cannot.
tap(row(others[2]):FindFirstChild("Press", true))
run(0.6)
local actions = row(others[2]):FindFirstChild("Actions")
expect(actions.Visible and actions:FindFirstChild("Friend").Visible, "ADD FRIEND is there")
expect(not actions:FindFirstChild("Party").Visible, "INVITE TO PARTY is not, in a round")
local asked = 0
rawset(E.service("StarterGui"), "SetCore", function(_, name, who)
	if name == "PromptSendFriendRequest" then
		asked += 1
		expect(who == others[2], "Roblox is asked about the right one")
	end
end)
tap(actions:FindFirstChild("Friend"))
run(0.3)
tap(actions:FindFirstChild("Friend"))
run(0.3)
expect(asked == 1, "Roblox's window is asked for once, not %d times", asked)
SHOT("asked")
-- A friend who is in the party: nothing is left to do, and it says so.
if count > 4 then
	tap(row(others[4]):FindFirstChild("Press", true))
	run(0.6)
	expect(
		row(others[4]):FindFirstChild("Actions"):FindFirstChild("Nothing").Visible,
		"nothing to do with a friend in the party"
	)
	SHOT("friend")
end

-- The way back: first out of the row, then out of the list.
if not DEVICE.touch then
	local back = if DEVICE.pad then Enum.KeyCode.ButtonB else Enum.KeyCode.Backspace
	if count > 4 then
		key(back)
		run(0.4)
		expect(List:isOpen(), "back once closes the row")
	end
	key(back)
	run(0.4)
	if count <= 4 then
		key(back)
		run(0.4)
	end
else
	tap(screen:FindFirstChild("Close", true))
	run(0.5)
end
expect(not List:isOpen(), "it is closed")
controls("at the end")
expect(E.service("GuiService").SelectedObject == nil, "nothing is left selected")

-- PAUSE over it, and it comes back.
if DEVICE.mouse and not DEVICE.pad then
	key(TAB, 0.1)
	run(0.5)
	key(Enum.KeyCode.P)
	run(0.5)
	expect(Registry.find("PauseController"):isOpen(), "P pauses over it")
	expect(not screen.Enabled, "and it is not read through PAUSED")
	key(Enum.KeyCode.P)
	run(0.5)
	expect(screen.Enabled and List:isOpen(), "it is back after it")
	key(TAB, 0.1)
	run(0.5)
	expect(not List:isOpen(), "closed")
	controls("after PAUSED")
end

-- Closed, it does nothing at all.
local before = E.read(row(me):FindFirstChild("Status"), "Text")
me:SetAttribute(PA.State, "Dead")
run(0.5)
expect(E.read(row(me):FindFirstChild("Status"), "Text") == before, "nobody writes on it while it is closed")
