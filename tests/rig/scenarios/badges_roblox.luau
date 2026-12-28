--[[
	badges_roblox — Roblox's own badges, a first join with everything done before, and what a cheat can do. Needs
	ProfileService's badges.
]]

return {
	seconds = 900,
	config = { maps = "none" },
	run = function(S)
		local Badges = S.lib("Config/BadgeConfig")
		local STORE
		local function has(c): number
			local n = 0
			for _ in S.service("ProfileService"):getBadges(c.player) do
				n += 1
			end
			return n
		end
		local function given(c): number
			local n = 0
			for _, each in S.E.awarded do
				n += if each.userId == c.userId then 1 else 0
			end
			return n
		end

		-- An evening long ago: a lot has been done, and there were no badges.
		local old = S.join("Old")
		S.wait(4)
		local profiles = S.service("ProfileService")
		profiles:recordLifetime(old.player, {
			rounds = 60,
			victories = 9,
			revives = 80,
			bossKills = 31,
			weeklies = 3,
			campaignWins = 4,
			escZombieville = 1,
			escClinton = 1,
			escCrossroads = 1,
			escBackrooms = 1,
		})
		profiles:recordWeapons(old.player, { FireAxe = 800 })
		S.leave(old)
		S.wait(5)
		-- Taken out again, as if they had never been: in both places it is kept.
		for name, shelf in S.E.data do
			for _, entry in shelf do
				local value = entry.value
				if type(value) == "table" then
					if value.badges then
						STORE = name
						value.badges = nil
					end
					for _, guns in { value.smith and value.smith.guns or value.guns or {} } do
						for id, gun in guns do
							if type(gun) == "table" and gun.badges then
								guns[id] = nil
							end
						end
					end
				end
			end
		end
		S.expect(STORE ~= nil, "badges are kept in a store")
		table.clear(S.E.badges)
		table.clear(S.E.awarded)
		S.restart()

		local messages = {}
		old = S.join("Old")
		old.on("BadgeEarned", function(payload)
			table.insert(messages, payload)
		end)
		S.wait(4)
		S.expect(#messages == 1, "one message, not %d", #messages)
		if messages[1] then
			S.expect(messages[1].before == true, "it says that this was before")
			S.expect(
				#messages[1].ids == 11,
				"%d badges at once: %s",
				#messages[1].ids,
				table.concat(messages[1].ids, " ")
			)
		end
		S.till(function()
			return given(old) == 5
		end, 40, "the five that have an id are on Roblox")
		local last = -math.huge
		for _, each in S.E.awarded do
			S.expect(each.at - last >= 1.5, "%.2f s between two of them", each.at - last)
			last = each.at
		end
		S.wait(10)
		S.expect(#messages == 1 and given(old) == 5, "and that is all")

		-- Roblox does not answer: the game's own is there, nothing breaks, and the next visit makes up for it.
		S.E.badgesDown = true
		local eve = S.join("Eve")
		S.wait(12)
		S.expect(has(eve) == 1 and given(eve) == 0, "ALPHA SURVIVOR in the game, and nothing on Roblox")
		S.leave(eve)
		S.wait(4)
		S.E.badgesDown = false
		eve = S.join("Eve")
		S.wait(12)
		S.expect(given(eve) == 1, "on the next visit it is given")

		-- Somebody who goes while they are given.
		local fox = S.join("Fox")
		S.wait(4)
		S.service("ProfileService")
			:recordLifetime(fox.player, { rounds = 1, escClinton = 1, escCrossroads = 1, escBackrooms = 1 })
		S.wait(2)
		S.leave(fox)
		local then_ = given(fox)
		S.wait(15)
		S.expect(
			given(fox) <= then_ + 1 and given(fox) < 5,
			"%d were given to somebody who has gone",
			given(fox) - then_
		)
		fox = S.join("Fox")
		S.wait(20)
		S.expect(given(fox) == 5, "the rest on the next visit: %d", given(fox))

		-- A cheat fires what they like.
		local hal = S.join("Hal")
		S.wait(6)
		for _, id in Badges.Order do
			hal.fire("BadgeEarned", { ids = { id }, before = false })
			hal.fire("BadgeEarned", id)
			hal.fire("WearLook", "Badges", id)
			hal.fire("BuyLook", id)
		end
		S.wait(3)
		S.expect(has(hal) == 1, "%d badges by firing remotes", has(hal))
		S.wait(5)
		S.expect(given(hal) == 1, "and %d on Roblox", given(hal))
	end,
}
