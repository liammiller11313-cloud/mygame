--[[
	att_money_remotes — what a client can send to THE LONG NIGHT, the feedback and everything held or voted that is new,
	with a season on, which bad_input has not: nonsense, floods, unknown lamps, before the profile is there, by a
	stranger to the owner's page. Nothing throws, nobody has more than before, nobody is answered with what others
	wrote, and what lies in the store of feedback can be read and says nobody's name.
]]

local STORE = "FL_Feedback_v1"

return {
	seconds = 3000,
	run = function(S)
		local clock = S.G.core.S
		local GA = S.lib("Net/Attributes").Game
		local Season = S.lib("Config/SeasonConfig")
		Season.StartsAt = math.floor(clock.epoch) - 2 * 86400
		local profiles = S.service("ProfileService")
		local nan, inf = 0 / 0, math.huge
		local deep: any = {}
		for _ = 1, 60 do
			deep = { face = deep }
		end
		local many = {}
		for index = 1, 10000 do
			many[index] = index
		end
		local function worth(c: any): any
			local season = profiles:getSeason(c.player)
			return {
				dollars = profiles:getDollars(c.player),
				scrip = profiles:getScrip(c.player),
				xp = profiles:getXp(c.player),
				watts = season.watts,
				taken = season.taken,
				bought = season.bought,
			}
		end
		local function same(what: string, a: any, b: any)
			for name, value in a do
				S.expect(
					b[name] == value,
					"%s: %s was %s and is %s",
					what,
					name,
					tostring(value),
					tostring(b[name])
				)
			end
		end

		-- Before the profile is there: the store takes eight seconds.
		S.E.dataDelay = 8
		local bad = S.join("Mallory")
		for _ = 1, 100 do
			for lamp = 1, 4 do
				bad.fire("TakeGift", lamp)
				bad.fire("BuyGift", lamp)
			end
			bad.fire("SendFeedback", { face = 1, text = "before anything", from = "Menu" })
			bad.fire("AskFeedback", 0)
			S.wait(0.02)
		end
		S.expect(not profiles:isReady(bad.player), "the profile was too quick for this")
		S.till(function()
			return profiles:isReady(bad.player)
		end, 60, "the profile")
		S.E.dataDelay = 0.08
		local good = S.join("Good")
		S.till(function()
			return profiles:isReady(good.player)
		end, 60, "the other profile")
		S.wait(2)
		local start = worth(bad)
		S.expect(start.taken == 0 and start.bought == 0 and start.watts == 0, "something was given before")

		local VALUES = {
			{ n = 0 },
			{ nan },
			{ inf },
			{ -inf },
			{ 0 },
			{ -1 },
			{ 1.5 },
			{ 31 },
			{ 2 ^ 53 },
			{ -2 ^ 31 },
			{ "1" },
			{ true },
			{ string.rep("A", 200000) },
			{ "\255\254" },
			{ {} },
			{ many },
			{ deep },
			{ { lamp = 1 } },
			{ good.player },
			{ good.player, 1 },
			{ S.world() },
			{ vector.create(nan, nan, nan) },
			{ { face = nan, text = nan, from = nan, phone = nan } },
			{ { face = inf, text = many, from = deep, phone = {} } },
			{ { face = 1, text = string.rep("\240\159\146\128", 50000), from = "Menu" } },
			{ { face = 2, text = "\255\254\0", from = "Round" } },
			{ { face = "1", text = { "x" }, from = good.player } },
			{ { face = -1, text = "%s%n%d<b>", from = "Menu", userId = good.userId, player = good.player } },
		}
		local function pour(what: string, names: { string })
			for _, values in VALUES do
				for _, name in names do
					bad.fire(name, table.unpack(values, 1, values.n or #values))
				end
				S.wait(1.1)
			end
			S.log("%s: poured", what)
		end
		local STREET = { "TakeGift", "BuyGift", "SendFeedback", "AskFeedback" }
		pour("menu", STREET)
		same("in the menu", start, worth(bad))
		same("somebody else", { taken = 0, bought = 0, watts = 0 }, worth(good))
		S.expect((bad.count.FeedbackPage or 0) == 0, "a stranger has the owner's page")

		-- A lamp that is lit, two that are not, and one bought below its lamp, or with too little.
		profiles:addWatts(bad.player, 20)
		start = worth(bad)
		for lamp = 3, 30 do
			bad.fire("TakeGift", lamp)
			bad.fire("BuyGift", lamp)
			S.wait(0.35)
			bad.fire("BuyGift", lamp)
			S.wait(0.35)
		end
		same("dark lamps", start, worth(bad))
		if start.scrip < 40 then
			bad.fire("BuyGift", 2)
			S.wait(0.5)
			same("bought with too little", start, worth(bad))
		end
		profiles:addScrip(bad.player, 100)
		start = worth(bad)
		local answers = bad.count.GiftTaken or 0
		for _ = 1, 100 do
			bad.fire("BuyGift", 2)
			bad.fire("TakeGift", 2)
			S.wait(0.01)
		end
		S.wait(2)
		bad.fire("TakeGift", 2)
		S.wait(1)
		local now = worth(bad)
		S.expect(start.scrip - now.scrip == 40, "bought for %d", start.scrip - now.scrip)
		S.expect(now.bought == 2 and now.taken == 2, "%d and %d", now.bought, now.taken)
		S.expect((bad.count.GiftTaken or 0) - answers <= 60, "%d answers", bad.count.GiftTaken - answers)

		-- In a round, with everything there is to hold and to vote for as well.
		S.round({ map = "Clinton", difficulty = "Medium", clients = { bad, good } })
		S.ready({ bad, good })
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress"
		end, 200, "the round is on")
		local before = worth(bad)
		local names = table.clone(STREET)
		for _, name in { "BeginInteract", "CastDifficultyVote", "BuyLook", "WearLook", "CastMapVote" } do
			table.insert(names, name)
		end
		pour("round", names)
		-- Everything that can be worked at, from where they stand, a hundred times in a second.
		local Tags = S.lib("Net/Attributes")
		local collection = S.G.services.CollectionService
		local worked = 0
		for _, tag in { Tags.BoardStackTag, Tags.BoardsTag, Tags.JobStationTag, Tags.JobGoalTag } do
			for _, thing in collection:GetTagged(tag) do
				worked += 1
				for _ = 1, 20 do
					bad.fire("BeginInteract", thing)
				end
				S.wait(0.1)
				bad.fire("CancelInteract")
			end
		end
		bad.fire("BeginInteract", good.player.Character)
		S.wait(5)
		S.log("%d things to work at", worked)
		local after = worth(bad)
		S.expect(after.scrip == before.scrip and after.xp == before.xp, "Scrip or XP for nothing")
		S.expect(after.watts == before.watts and after.taken == before.taken, "watts for nothing")
		S.expect(S.service("RoundService"):isRunning(), "the round is over")
		S.service("RoundService"):endRound("TeamWipe")

		-- What came of all that in the store of the feedback.
		S.wait(130)
		local kept = 0
		for shard = 0, 7 do
			for back = 0, 1 do
				local day = math.floor(clock.epoch + clock.now) // 86400 - back
				local page = S.E.peek(STORE, string.format("day_%d_%d", day, shard))
				if page then
					local text = S.G.services.HttpService:JSONEncode(page)
					kept += #page.notes
					S.expect(#text < 40000, "a day is %d bytes", #text)
					for _, word in { "Mallory", "Good", tostring(bad.userId), tostring(good.userId) } do
						S.expect(not string.find(text, word, 1, true), "%s is in the store", word)
					end
					for _, note in page.notes do
						S.expect(utf8.len(note.t) ~= nil and #note.t <= 1280, "a note that cannot be read")
					end
				end
			end
		end
		S.expect(kept <= S.lib("Config/FeedbackConfig").TextsADay, "%d notes by one in a day", kept)
	end,
}
