--[[
	bouncer_off — BouncerConfig.Enabled = false (on a copy of the project where it says so): the owner is met with silence
	like everybody else, nobody can be removed, nothing is read from a store or written, and Roblox is asked for nothing.
]]

return {
	seconds = 200,
	run = function(S)
		local E, B = S.E, S.use("bouncer_lib")
		if S.lib("Config/BouncerConfig").Enabled then
			S.log(
				"run this on a copy with BouncerConfig.Enabled = false; here it is on and there is nothing to see"
			)
			return
		end
		local owner = B.owner()
		local ana = S.join("Ana")
		S.wait(4)
		B.note(ana, "Air")
		for _, act in
			{
				{ what = "Look" },
				{ what = "Page" },
				{ what = "Find", name = "Ana" },
				{ what = "Remove", id = ana.userId },
				{ what = "Ban", id = ana.userId, span = "Good" },
			}
		do
			owner.fire("BouncerAct", act)
		end
		S.wait(6)
		S.expect(#owner.news == 0 and not ana.gone and #E.banCalls == 0, "something of it is there")
		for _, call in E.dataCalls do
			S.expect(call.store ~= "FL_Bans_v1", "the store was asked")
		end
		S.leave(ana)
		S.wait(1)
		S.expect(not S.join("Ana").gone, "Ana may come back")
	end,
}
