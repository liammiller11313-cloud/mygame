--[[
	beta_day — the whole server on the days round the one Beta goes out (BetaConfig.Out). The last Alpha server gives
	ALPHA SURVIVOR to whoever comes in; the first one of Beta gives it to somebody who had played before there were
	badges, tells them once and gives them Roblox's as well, and never to anybody new, who plays a round to its end, is
	in the next one, wears a card and comes back. Two evenings of it, on one store.

	What becomes of profiles that go from build to build is worlds/beta_worlds.
]]

local STORE = "FL_Profiles_v1"
local ALPHA, CARD = "AlphaSurvivor", "CardAlpha"

return {
	seconds = 2400,
	run = function(S)
		local badgeId = S.lib("Config/BadgeConfig").get(ALPHA).badgeId
		S.expect(badgeId > 0, "the badge is on Roblox")
		local told = {}
		local function out(on: boolean)
			S.lib("Config/BetaConfig").Out = on
		end
		local function come(name: string, userId: number): any
			local c = S.join(name, { userId = userId })
			c.on("BadgeEarned", function(payload)
				for _, id in payload.ids do
					if id == ALPHA then
						told[name] = (told[name] or 0) + 1
					end
				end
			end)
			S.till(function()
				return S.service("ProfileService"):isReady(c.player)
			end, 30, name .. " has a profile")
			S.wait(2)
			return c
		end
		local function onRoblox(c): boolean
			for _, each in S.E.awarded do
				if each.userId == c.userId and each.badgeId == badgeId then
					return true
				end
			end
			return false
		end
		local function is(c, has: boolean, when: string)
			local profiles = S.service("ProfileService")
			S.expect((profiles:getBadges(c.player)[ALPHA] == true) == has, "%s, %s: the badge", when, c.name)
			local sent = c.last.ProfileSynced and c.last.ProfileSynced[1]
			S.expect(
				sent and (sent.looks.owned[CARD] == true) == has,
				"%s, %s: the card on their screen",
				when,
				c.name
			)
			S.expect(
				sent and (sent.badges[ALPHA] == true) == has,
				"%s, %s: the badge on their screen",
				when,
				c.name
			)
			c.fire("WearLook", "Card", CARD)
			S.wait(0.5)
			S.expect((c.attr("FL_WornCard") == CARD) == has, "%s, %s: wearing it", when, c.name)
		end

		-- Somebody of alpha 79z, and one whose only evening there was a lost round with no kill.
		S.E.poke(STORE, "player_7001", {
			version = 1,
			dollars = 14845,
			owned = { Knife = true, M1911A1 = true, M4A1 = true, UMP45 = true },
			lifetime = { rounds = 7, kills = 90, victories = 2 },
			weaponKills = { M4A1 = 90 },
			xp = 6000,
		})
		S.E.poke(STORE, "player_7002", { version = 1, dollars = 2000, lifetime = { rounds = 1 } })

		-- ── the last evening of Alpha ───────────────────────────────────────
		local cat = come("Cat", 7003)
		is(cat, true, "Alpha")
		S.expect(told.Cat == 1, "told once")
		S.leave(cat)
		S.wait(4)
		S.expect(S.E.peek(STORE, "player_7003").beta == nil, "no mark is written")

		-- ── the day ─────────────────────────────────────────────────────────
		S.restart()
		out(true)
		local ana, bob = come("Ana", 7001), come("Bob", 7002)
		cat = come("Cat", 7003)
		local new, other = come("New", 7004), come("Other", 7005)
		for _, c in { ana, bob, cat } do
			is(c, true, "the first evening of Beta")
		end
		is(new, false, "the first evening of Beta")
		is(other, false, "the first evening of Beta")
		S.expect(
			told.Ana == 1 and told.Bob == 1 and told.Cat == 1,
			"the two who had none are told of it, once"
		)
		S.expect(told.New == nil and told.Other == nil, "and nobody new")
		S.till(function()
			return onRoblox(ana) and onRoblox(bob) and onRoblox(cat)
		end, 60, "all three have Roblox's as well")

		-- A round to its end, and somebody who comes into the middle of one.
		local clients = S.round({ map = "Clinton", clients = { ana, new } })
		S.ready(clients)
		S.wait(10)
		local late = come("Late", 7006)
		S.service("RoundService"):endRound("Victory")
		S.wait(8)
		is(new, false, "after a round")
		is(late, false, "who came in the middle")
		S.expect(
			S.service("ProfileService"):getBadges(new.player).FirstNight == true,
			"the badge for that round comes as ever"
		)
		S.till(function()
			for _, each in S.E.awarded do
				if each.userId == new.userId then
					return true
				end
			end
			return false
		end, 40, "on Roblox as well")
		S.expect(
			not onRoblox(new) and not onRoblox(other) and not onRoblox(late),
			"and nobody new has Roblox's"
		)

		-- Somebody who sends what they like.
		for _ = 1, 3 do
			other.fire("BadgeEarned", { ids = { ALPHA }, before = false })
			other.fire("WearLook", "Badges", ALPHA)
			other.fire("BuyLook", CARD)
			S.wait(0.6)
		end
		is(other, false, "asked for by hand")

		-- ── the evening after ───────────────────────────────────────────────
		S.restart()
		out(true)
		ana, new, late = come("Ana", 7001), come("New", 7004), come("Late", 7006)
		is(ana, true, "the evening after")
		is(new, false, "the evening after")
		is(late, false, "the evening after")
		S.expect(told.Ana == 1, "nobody is told twice")
		S.expect(S.E.peek(STORE, "player_7001").beta == "Gave", "Ana's mark")
		S.expect(S.E.peek(STORE, "player_7003").beta == "Had", "Cat's mark")
		S.expect(S.E.peek(STORE, "player_7004").beta == "New", "and the new one's")

		-- ── a server of the last Alpha that is still up ─────────────────────
		S.restart()
		out(false)
		new = come("New", 7004)
		S.expect(
			S.service("ProfileService"):getBadges(new.player)[ALPHA] == nil and told.New == nil,
			"it does not give it to somebody whom Beta has seen first"
		)
		S.wait(10)
		S.expect(not onRoblox(new), "nor Roblox's")
	end,
}
