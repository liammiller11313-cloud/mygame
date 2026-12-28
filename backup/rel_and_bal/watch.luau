-- One bench round, and every two seconds between from= and to= what the first bot is at.
return {
	seconds = 5000,
	run = function(S)
		local bots = S.use("bots")
		local clock = S.G.core.S
		local from, to = S.opt("from", 40), S.opt("to", 110)
		clock.task.spawn(function()
			while clock.now < to do
				clock.task.wait(2)
				if clock.now >= from then
					local player = S.G.services.Players:GetPlayers()[1]
					local c = player and player.Character
					local root = c and c:FindFirstChild("HumanoidRootPart")
					if root then
						local here = root.Position
						local near = {}
						for _, m in S.service("InfectedService"):getAlive() do
							local q = m:FindFirstChild("HumanoidRootPart")
							if q then
								local d = q.Position - here
								if d.Magnitude < 30 then
									table.insert(near, string.format("%s(%.1f,%.1f,%.1f)", m.Name, d.X, d.Y, d.Z))
								end
							end
						end
						local at = {}
						for k, v in player:GetAttributes() do
							if string.find(k, "Hold") or string.find(k, "Busy") or string.find(k, "Use") or string.find(k, "Action") or string.find(k, "Active") or string.find(k, "Puzzle") or string.find(k, "State") or string.find(k, "Health$") then
								table.insert(at, k .. "=" .. tostring(v))
							end
						end
						for k, v in c:GetAttributes() do
							if string.find(k, "Ammo") or string.find(k, "Reload") or string.find(k, "Hold") then
								table.insert(at, "c." .. k .. "=" .. tostring(v))
							end
						end
						table.sort(at)
						local bot = bots.list[1]
						print(string.format("W %5.1f at %.0f,%.0f,%.0f look %s | %s | near %s | bot %s", clock.now, here.X, here.Y, here.Z,
							tostring(root.CFrame.LookVector), table.concat(at, " "), table.concat(near, " "),
							bot and string.format("busy=%s seen=%d near=%d target=%s goal=%s ammo=%s", tostring(bot.busy), #(bot.seen or {}), #(bot.near or {}), tostring(bot.target and bot.target.kind), tostring(bot.goal), tostring(bot.c.ammo())) or "-"))
					end
				end
			end
		end)
		local r = bots.playRound({
			map = S.opt("map", "Zombieville"),
			mode = S.opt("mode", "Campaign"),
			players = S.opt("players", 1),
			skill = S.opt("skill", 0.5),
			difficulty = S.opt("difficulty", nil),
			played = S.opt("played", 5),
			limit = S.opt("limit", 3600),
		})
		print("END " .. tostring(r.outcome) .. " wave " .. tostring(r.wave) .. " towers " .. tostring(r.towers) .. " min " .. tostring(r.minutes))
	end,
}
