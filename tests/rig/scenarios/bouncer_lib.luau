--[[
	bouncer_lib — no test itself: an owner of the game who presses the buttons, for the scenarios bouncer_*.
]]

return function(S)
	local B = {}
	local Watchbook

	-- The owner comes in. Everything sent to them is kept in `news`.
	function B.owner()
		local id = S.lib("Config/GameConfig").Owners[1]
		local owner = S.join("spacecase201", { userId = id })
		owner.news = {}
		owner.on("BouncerNews", function(news)
			table.insert(owner.news, news)
		end)
		S.till(function()
			return owner.loaded
		end, 30, "the owner has loaded")
		return owner
	end

	--[[ Sends an act and gives the answer: the first news of `kind` that comes after it, or nil after `seconds`. For a
	     Page the last that comes, because it comes again when Roblox has said the names. ]]
	function B.act(owner, payload, kind, seconds)
		local before = #owner.news
		owner.fire("BouncerAct", payload)
		local waited, found = 0, nil
		while waited < (seconds or 8) do
			S.wait(0.1)
			waited += 0.1
			for index = before + 1, #owner.news do
				if owner.news[index].kind == kind then
					found = owner.news[index]
				end
			end
			if found and kind ~= "Page" then
				return found
			elseif found and waited > 1.5 then
				return found
			end
		end
		return found
	end

	function B.page(owner)
		return B.act(owner, { what = "Page" }, "Page", 5)
	end

	function B.row(list, id)
		for _, one in list or {} do
			if one.id == id then
				return one
			end
		end
		return nil
	end

	-- As whoever notices something writes it down.
	function B.note(client, kind, how)
		Watchbook = S.module("Security/Watchbook")
		return Watchbook.note(client.player, kind, how)
	end

	return B
end
