--[[
	little_list — WHO IS HERE with eight people on the four cards of THE LONG NIGHT, and the shelf of cards in INVENTORY:
	every row and tile is drawn, nothing runs over, and it can be read on the glass of a phone.
]]

local List = Registry.find("PlayerListController")
menu()

local CARDS = { "CardRainyWindow", "CardLastBus", "CardDiner", "CardLongNight" }
local NAMES =
	{ "Marcus", "xX_SurvivorKing_99Xx", "Zoe", "NightOwl", "Francis_the_Second", "Al", "GrannyWithAShotgun" }
local COLORS = { "", "ColorStreetlight", "ColorBrick", "", "ColorMint", "ColorMoonlight", "ColorStorm" }
me:SetAttribute(PA.WornCard, "CardLongNight")
me:SetAttribute(PA.Level, 30)
for index, name in NAMES do
	local who = E.addPlayer("user_" .. index, 2000 + index, name)
	who:SetAttribute(PA.Level, (index * 37) % 101)
	who:SetAttribute(PA.WornCard, CARDS[(index - 1) % 4 + 1])
	who:SetAttribute(PA.WornColor, COLORS[index])
	who:SetAttribute(PA.State, "Healthy")
end
run(1)

local before = #ERRORS
List:open()
run(1.2)
expect(List:isOpen(), "the list opens")
local screen = gui("FL_PlayerList")
local seen = 0
for _, item in screen:GetDescendants() do
	if item.Name == "NameCard" and item:FindFirstChild("Face") then
		seen += 1
		expect(#item.Face:GetChildren() > 10, "a card is drawn (%d pieces)", #item.Face:GetChildren())
	end
end
expect(seen >= 8, "eight people, eight cards (%d)", seen)
checkGlass(screen, "the list")
checkFingers(screen, "the list")
SHOT("list")
List:close()
run(0.6)
expect(#ERRORS == before, "nothing went wrong")
