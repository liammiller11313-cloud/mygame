--[[
	saving_mirror — this client's copy of the cards, badges and rounds: there before anything has come, as it was sent
	afterwards, whole when what was sent is not, and told of to whoever listens.
]]

local profile = Registry.find("ProfileController")

menu()
local none = profile:getLooks()
expect(type(none.owned) == "table" and type(none.worn) == "table", "looks before there are any")
expect(
	next(profile:getBadges()) == nil and #profile:getHistory() == 0,
	"no badges and no rounds from a server without them"
)

local told = 0
profile.changed:connect(function()
	told += 1
end)
local row = {
	mode = "Classic",
	map = "Clinton",
	difficulty = "Hard",
	wave = 15,
	won = true,
	kills = 212,
	revives = 3,
	when = 1767225600,
}
who({
	extra = {
		looks = {
			owned = { CardNeon = true, CardAlpha = true },
			worn = { Card = "CardNeon", Badges = "BigGame" },
		},
		badges = { BigGame = true },
		history = { row, row },
	},
})
run(0.3)
expect(profile:getLooks().owned.CardNeon == true and profile:getLooks().worn.Card == "CardNeon", "the cards")
expect(profile:getLooks().worn.Badges == "BigGame" and profile:getBadges().BigGame == true, "the badges")
expect(#profile:getHistory() == 2 and profile:getHistory()[1].kills == 212, "the rounds")
expect(told > 0, "whoever listens is told")

for _, junk in { 5, "text", { owned = 3, worn = "CardNeon" } } :: { any } do
	who({ extra = { looks = junk, badges = 7, history = "none" } })
	run(0.2)
	local looks = profile:getLooks()
	expect(type(looks.owned) == "table" and type(looks.worn) == "table", "tables, whatever came")
	expect(type(profile:getBadges()) == "table" and type(profile:getHistory()) == "table", "and these two")
end

-- The answer to BuyLook comes by the way of every purchase.
local answer: any = nil
profile.purchaseAnswered:connect(function(id, ok, reason)
	answer = { id, ok, reason }
end)
hear("PurchaseResult", { itemId = "CardNeon", ok = false, reason = "40 MORE ◈" })
run(0.2)
expect(
	answer and answer[1] == "CardNeon" and answer[2] == false and answer[3] == "40 MORE ◈",
	"the reason comes through as it was said"
)
