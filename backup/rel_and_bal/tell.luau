-- One bench round that says who was hurt, by what, where and when: one line for each kind of hurt in five seconds.
return {
	seconds = 5000,
	run = function(S)
		local bots = S.use("bots")
		local difficulty = S.opt("difficulty", nil)
		local SS = S.service("SurvivorService")
		local real = SS.damage
		local W = S.G.core.I and S.G.core.I.game and S.G.core.I.game:GetService("Workspace")
		local function now()
			return S.G.core.S.now
		end
		local sum = {}
		SS.damage = function(self, player, amount, ctx)
			local before = tonumber(player:GetAttribute("FL_Health")) or 0
			local r = real(self, player, amount, ctx)
			local after = tonumber(player:GetAttribute("FL_Health")) or 0
			local c = player.Character
			local root = c and c:FindFirstChild("HumanoidRootPart")
			local p = root and root.Position
			local a = ctx and ctx.attackerModel or (ctx and ctx.attacker)
			local t = math.floor(now() / 5) * 5
			local key = string.format("%5d %s %s/%s %s pin=%s", t, player.Name, tostring(ctx and ctx.damageType), tostring(a or (ctx and (ctx.weaponId or ctx.source))), tostring(player:GetAttribute("FL_State")), tostring(player:GetAttribute("FL_PinnedBy") or ""))
			local row = sum[key]
			if not row then
				row = { n = 0, lost = 0, hp = before }
				sum[key] = row
				S.G.core.S.task.delay(5, function()
					print(string.format("HURT %s n=%d lost=%.0f hp %.0f->%s at %s", key, row.n, row.lost, row.hp, tostring(player:GetAttribute("FL_Health")), row.at))
				end)
			end
			row.n += 1
			if row.n == 3 then
				local names = {}
				local here = root and root.Position
				for _, e in S.service("InfectedService"):getAlive() or {} do
					local m = if typeof(e) == "Instance" then e else e.model
					local q = m and m:FindFirstChild("HumanoidRootPart")
					if q and here then
						local d = q.Position - here
						table.insert(names, string.format("%s(%.1f,%.1f,%.1f)", m.Name, d.X, d.Y, d.Z))
					end
				end
				print("AROUND " .. t .. " " .. table.concat(names, " "))
			end
			row.lost += before - after
			row.at = p and string.format("%.0f,%.0f,%.0f", p.X, p.Y, p.Z) or "-"
			return r
		end
		local r = bots.playRound({
			map = S.opt("map", "Zombieville"),
			mode = S.opt("mode", "Campaign"),
			players = S.opt("players", 3),
			skill = S.opt("skill", 0.5),
			difficulty = difficulty,
			played = S.opt("played", 5),
			limit = S.opt("limit", 3600),
		})
		print("END " .. tostring(r.outcome) .. " wave " .. tostring(r.wave) .. " towers " .. tostring(r.towers) .. " min " .. tostring(r.minutes))
	end,
}
