--[[
	last_evening_with — another scenario, played on a server that has the file of the five new guns, by people who own
	and carry them.

	    of=att_money_ledger (and whatever that one takes)
]]

local lib: any
local function other(S: any): any
	local name = S.opt("of", "att_money_ledger")
	return loadchunk(readfile(S.opt("tree") .. "/tests/rig/scenarios/" .. name .. ".luau"), "=" .. name)()
end

return {
	seconds = 9000,
	config = { studio = true },
	before = function(S)
		lib = loadchunk(readfile(S.opt("tree") .. "/tests/rig/scenarios/guns_lib.luau"), "=guns_lib")()(S)
		lib.on = true
		local plan = other(S)
		if plan.before then
			plan.before(S)
		end
	end,
	run = function(S)
		local profiles = S.service("ProfileService")
		local carried = 0
		local kits = {
			{ Primary = "MAC10", Secondary = "DesertEagle", Melee = "Knife" },
			{ Primary = "P90", Secondary = "DesertEagle", Melee = "Knife" },
			{ Primary = "LeverAction", Secondary = "M1911A1", Melee = "Knife" },
			{ Primary = "Crossbow", Secondary = "DesertEagle", Melee = "Knife" },
		}
		local count = 0
		S.G.services.Players.PlayerAdded:Connect(function(player)
			count += 1
			local kit = kits[(count - 1) % #kits + 1]
			while player.Parent and not profiles:isReady(player) do
				S.wait(0.2)
			end
			if not player.Parent then
				return
			end
			for _, slot in { "Primary", "Secondary" } do
				if not profiles:owns(player, kit[slot]) then
					profiles:grant(player, kit[slot])
				end
			end
			profiles:setLoadout(player, 1, kit)
			carried += if profiles:activeLoadout(player).Primary == kit.Primary then 1 else 0
		end)
		other(S).run(S)
		S.log("%d came with one of the five", carried)
		S.expect(carried > 0, "nobody had one of the five")
	end,
}
