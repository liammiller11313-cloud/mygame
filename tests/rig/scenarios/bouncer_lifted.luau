--[[
	bouncer_lifted — somebody is banned on this server and let back in from another one, while this one goes on: they come
	in here as well, and the page does not say any more that they are banned. Whoever was only removed stays out, and so
	does somebody whose ban Roblox has not heard of everywhere yet.
]]

return {
	seconds = 400,
	run = function(S)
		local E, B = S.E, S.use("bouncer_lib")
		local owner = B.owner()
		local moe, nan, ole = S.join("Moe"), S.join("Nan"), S.join("Ole")
		S.wait(4)
		local service = S.service("BouncerService")
		S.expect(B.act(owner, { what = "Ban", id = moe.userId, span = "Week" }, "Done").ok, "Moe is banned")
		S.expect(B.act(owner, { what = "Remove", id = nan.userId }, "Done").ok, "Nan is removed")
		S.expect(B.act(owner, { what = "Ban", id = ole.userId, span = "Good" }, "Done").ok, "Ole is banned")
		S.wait(3)
		S.expect(S.join("Moe").refused ~= nil, "Roblox let Moe in")

		-- Another server lifts it: Roblox knows of no ban any more, and it is off the list.
		local function lift(id)
			E.bans[id] = nil
			local page = E.peek("FL_Bans_v1", "bans")
			for index = #page.list, 1, -1 do
				if page.list[index].i == id then
					table.remove(page.list, index)
				end
			end
			E.poke("FL_Bans_v1", "bans", page)
		end
		-- Right after the ban a door that is open proves nothing: it may not be shut everywhere yet.
		lift(ole.userId)
		local early = S.join("Ole")
		S.wait(2)
		S.expect(early.gone, "Ole came in a few seconds after the ban")

		S.wait(70)
		lift(moe.userId)
		local back = S.join("Moe")
		S.wait(2)
		S.expect(not back.refused and not back.gone, "Moe was let back in from another server, and not here")
		S.expect(not service:isOut(moe.userId), "and this server still counts them as out")
		local page = B.page(owner)
		S.expect(B.row(page.bans, moe.userId) == nil, "the page still calls Moe banned")
		local again = S.join("Nan")
		S.wait(2)
		S.expect(again.gone and service:isOut(nan.userId), "Nan was only removed, from this server")
	end,
}
