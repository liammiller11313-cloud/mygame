--[[
	boards_server — boards in Classic, the server's half (Level/BoardService), on a floor of the scenario's own above
	the map: taken at the workbench, carried, nailed up plank by plank, let go of and gone on with, mended, taken
	down, broken; where none may go; what a client says that is not so; and that a round leaves nothing behind.

	The engine's ways do not know that one can pass through a plank (PathfindingModifier), so a set on the only way
	is always taken down again here. The rest stands where there is a way round.
]]

return {
	seconds = 900,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local Config = S.lib("Config/ClassicConfig")
		local Openings = S.lib("Util/Openings")
		local BA, PA = Attributes.Barricade, Attributes.Player
		local RULES = Config.Boards
		local boards, wood = S.service("BoardService"), S.service("BarricadeService")
		local clients = S.round({ map = "Zombieville", players = 2 })
		S.ready(clients)
		local ana, ben = clients[1], clients[2]
		local W = S.world()
		local Tags = S.G.game:GetService("CollectionService")
		local T = S.G.core.T
		local Vector3, CFrame, new = T.Vector3, T.CFrame, S.G.core.I.Instance.new
		S.expect(checks.switch("Calm:on"))

		-- ── a place to try it at ────────────────────────────────────────────
		local base = ana.root().Position + Vector3.new(0, 180, 0)
		local home = new("Folder")
		home.Name = "TestGround"
		home.Parent = W
		local function part(name: string, size: any, at: any): any
			local made = new("Part")
			made.Name = name
			made.Size = size
			made.Position = base + at
			made.Anchored = true
			made.Parent = home
			return made
		end
		part("Floor", Vector3.new(160, 1, 80), Vector3.new(0, -0.5, 0))
		--[[ A wall with a gap `wide` across at `x`, thirty studs long, and a way round both ends. ]]
		local function gap(x: number, wide: number, z: number?): (any, any)
			local long = 12
			local one =
				part("Wall", Vector3.new(long, 9, 1), Vector3.new(x - wide / 2 - long / 2, 4.5, z or 0))
			local two =
				part("Wall", Vector3.new(long, 9, 1), Vector3.new(x + wide / 2 + long / 2, 4.5, z or 0))
			return one, two
		end
		local function stand(c, x: number, z: number, toward: any?)
			local at = base + Vector3.new(x, 3.2, z)
			c.body():PivotTo(CFrame.lookAt(at, at + (toward or Vector3.new(0, 0, -1))))
			c.root().AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			S.wait(0.3)
		end
		local function has(c): number
			return c.get("Player", "Boards") or 0
		end
		local function give(c, count: number)
			c.player:SetAttribute(PA.Boards, count)
		end
		local function sets(): { any }
			return Tags:GetTagged(Attributes.BoardsTag)
		end
		local function up(set): number
			return (Openings.standing(set))
		end
		local function hold(c, target, seconds: number)
			c.fire("BeginInteract", target)
			S.wait(seconds)
			c.fire("CancelInteract")
			S.wait(0.2)
		end
		local function clean()
			for _, set in sets() do
				for _, plank in set:GetChildren() do
					if plank:HasTag(S.lib("Config/BarricadeConfig").Tag) then
						wood:damage(plank, 1000)
					end
				end
			end
			S.wait(3.6)
			S.expect(#sets() == 0 and boards:count() == 0, "%d sets are left after cleaning", #sets())
		end
		local tagged = #Tags:GetTagged(S.lib("Config/BarricadeConfig").Tag)
		local function woodCount(): number
			return #Tags:GetTagged(S.lib("Config/BarricadeConfig").Tag)
		end
		gap(0, 5)

		-- ── from nothing to a set ───────────────────────────────────────────
		stand(ana, 0, 4)
		local seen, why = Openings.at(ana.root(), ana.player)
		S.expect(seen ~= nil, "no opening in a five stud gap: %s", tostring(why))
		S.expect(seen == nil or math.abs(seen.width - 5) < 0.2, "it is %.1f wide", seen and seen.width or 0)
		S.expect(
			seen == nil or (seen.frame.Position - base).Magnitude < 0.6,
			"its middle is %s away",
			tostring(seen and seen.frame.Position - base)
		)
		hold(ana, ana.body(), 3)
		S.expect(#sets() == 0, "boards out of nowhere: somebody without any nailed some up")

		give(ana, 2)
		ana.fire("BeginInteract", ana.body())
		S.wait(0.2)
		S.expect(#sets() == 0 and has(ana) == 2, "nothing is up and nothing paid after a fifth of a second")
		local prompt = ana.last.InteractPromptChanged and ana.last.InteractPromptChanged[1]
		S.expect(prompt and prompt.verb == "NAIL", "the prompt says %s", tostring(prompt and prompt.verb))
		S.wait(0.9)
		S.expect(#sets() == 1, "%d sets after a second", #sets())
		local set = sets()[1]
		S.expect(set and up(set) == 2, "%s planks after a second", tostring(set and up(set)))
		S.expect(has(ana) == 1, "one set is paid with the first plank (%d left)", has(ana))
		ana.fire("CancelInteract")
		S.wait(3)
		S.expect(up(set) == 2 and #sets() == 1, "let go of, what is up stays up (%d)", up(set))
		-- Ben, who has none, goes on with it.
		stand(ben, 0, 4)
		S.expect(Openings.task(set, 0) == "Nail", "an unfinished set is gone on with")
		hold(ben, set, 1.5)
		S.expect(
			set:GetAttribute(Attributes.Boards.Done) == true,
			"somebody else finishes it from where it was"
		)
		S.expect(
			up(set) == 4 and has(ben) == 0 and has(ana) == 1,
			"%d planks, %d and %d sets",
			up(set),
			has(ben),
			has(ana)
		)
		for _, plank in set:GetChildren() do
			if plank.Name == "Plank" then
				S.expect(
					plank.CanCollide
						and plank.Anchored
						and wood:isBarricade(plank)
						and plank:GetAttribute(BA.Health) == RULES.Health,
					"a plank is solid, held and has %s health",
					tostring(plank:GetAttribute(BA.Health))
				)
				local pass = plank:FindFirstChildWhichIsA("PathfindingModifier")
				S.expect(
					pass and pass.PassThrough and pass.Label == "FL_Boards",
					"a zombie finds no way through a plank"
				)
			end
		end
		S.wait(6)
		S.expect(#sets() == 1, "a set with a way round it stays")
		S.expect(boards:near(set:GetPivot().Position, 5), "`near` knows it")

		-- ── mended, broken, taken down ──────────────────────────────────────
		local function plankOf(which): any
			for _, plank in which:GetChildren() do
				if plank.Name == "Plank" and (plank:GetAttribute(BA.Health) or 0) > 0 then
					return plank
				end
			end
			return nil
		end
		-- One after the other: with deferred signals four in one frame are one great blow, and that takes the whole set.
		for _ = 1, 4 do
			wood:damage(plankOf(set), 30)
			S.wait(0.1)
		end
		S.wait(0.2)
		S.expect(up(set) == 3, "one plank of a hundred goes with four blows of thirty (%d up)", up(set))
		S.expect(
			Openings.task(set, 1) == "Mend" and Openings.task(set, 0) == "Down",
			"mend with boards, down without"
		)
		hold(ana, set, 2.6)
		local _, left = Openings.standing(set)
		S.expect(
			up(set) == 4 and left == 1 and has(ana) == 0,
			"mended: %d up, %.2f, %d left",
			up(set),
			left,
			has(ana)
		)
		-- From the far side, by somebody with nothing.
		stand(ben, 0, -4, Vector3.new(0, 0, 1))
		hold(ben, set, 1.4)
		S.expect(
			#sets() == 0 and has(ben) == 1,
			"taken down from behind: %d sets, %d on the back",
			#sets(),
			has(ben)
		)
		S.expect(woodCount() == tagged, "%d barricades are left over", woodCount() - tagged)

		-- One blow that is too much for a plank.
		give(ana, 1)
		stand(ana, 0, 4)
		stand(ben, 30, 30)
		hold(ana, ana.body(), 2.6)
		S.expect(#sets() == 1 and up(sets()[1]) == 4, "a set in one go")
		set = sets()[1]
		wood:damage(plankOf(set), RULES.Blow)
		S.wait(0.2)
		S.expect(up(set) == 0, "a Charger's blow takes all of it (%d up)", up(set))
		S.wait(3.6)
		S.expect(#sets() == 0 and not set.Parent, "and nothing is left of it")
		S.expect(woodCount() == tagged, "%d barricades are left over", woodCount() - tagged)

		-- Two at it at once are twice as fast.
		give(ana, 1)
		stand(ana, -1.2, 4)
		stand(ben, 1.2, 4)
		give(ben, 0)
		ana.fire("BeginInteract", ana.body())
		S.wait(0.5)
		set = sets()[1]
		S.expect(set ~= nil, "nothing to help with after half a second")
		if set then
			ben.fire("BeginInteract", set)
			S.wait(1.35)
			S.expect(set:GetAttribute(Attributes.Boards.Done) == true, "two of them are not faster")
		end
		ana.fire("CancelInteract")
		ben.fire("CancelInteract")
		S.wait(1)
		clean()

		-- A hit in the middle of it.
		give(ana, 1)
		stand(ana, 0, 4)
		stand(ben, 30, 30)
		ana.fire("BeginInteract", ana.body())
		S.wait(0.9)
		S.service("SurvivorService")
			:damage(ana.player, 3, S.lib("Types").newDamageContext({ damageType = "Melee" }))
		S.wait(3)
		S.expect(#sets() == 1 and up(sets()[1]) < 4, "a hit ends the nailing")
		clean()

		-- ── where they cannot go ────────────────────────────────────────────
		local function refused(what: string, x: number, z: number, expected: string?, toward: any?)
			give(ana, 2)
			stand(ana, x, z, toward)
			local _, reason = Openings.at(ana.root(), ana.player)
			S.expect(reason == expected, "%s: %s instead of %s", what, tostring(reason), tostring(expected))
			hold(ana, ana.body(), 2.7)
			S.expect(#sets() == 0 and has(ana) == 2, "%s: %d sets, %d left", what, #sets(), has(ana))
		end
		refused("with one's back to it", 0, 4, nil, Vector3.new(0, 0, 1))
		refused("from too far off", 0, 14, nil)
		refused("in it", 0, 0.4, nil)
		gap(40, 14)
		refused("too wide", 40, 4, nil)
		gap(-40, 2)
		refused("too narrow", -40, 4, nil)
		stand(ben, 0, 0.1)
		refused("somebody in the way", 0, 4, "Body")
		stand(ben, 30, 30)
		local goal = part("Goal", Vector3.new(1, 1, 1), Vector3.new(4, 2, -4))
		Tags:AddTag(goal, Attributes.JobGoalTag)
		refused("at an objective", 0, 4, "Goal")
		goal:Destroy()
		local mark = part("Mark", Vector3.new(1, 1, 1), Vector3.new(6, 1, 0))
		mark:SetAttribute(Attributes.Boards.Reach, 10)
		mark:SetAttribute(Attributes.Boards.Why, "Start")
		Tags:AddTag(mark, Attributes.NoBoardsTag)
		refused("near the start", 0, 4, "Start")
		mark:Destroy()
		-- Straight at a wall, and at one side that is loose.
		refused("before a wall", 7, 4, nil)
		local loose = part("Loose", Vector3.new(5, 5, 1), Vector3.new(0, 2.5, -2))
		refused("with something behind", 0, 4, nil)
		loose:Destroy()

		-- ── what a client says ──────────────────────────────────────────────
		give(ana, 1)
		stand(ana, 0, 4)
		for _ = 1, 40 do
			ana.fire("BeginInteract", ana.body())
			S.wait(0.05)
		end
		ana.fire("CancelInteract")
		S.wait(0.2)
		S.expect(#sets() <= 1 and has(ana) >= 0, "%d sets from forty presses in two seconds", #sets())
		clean()
		give(ana, 1)
		hold(ana, ana.body(), 2.6)
		set = sets()[1]
		stand(ben, 0, 60)
		hold(ben, set, 2)
		S.expect(#sets() == 1 and up(set) == 4, "taken down from sixty studs away")
		ben.fire("BeginInteract", W:FindFirstChild("FL_Classic"))
		ben.fire("BeginInteract", 0 / 0)
		ben.fire("BeginInteract", plankOf(set))
		S.wait(2)
		S.expect(#sets() == 1, "taken down with rubbish")
		-- Through a wall.
		stand(ben, 9, -1.2)
		hold(ben, set, 1.5)
		S.expect(#sets() == 1, "taken down through the wall beside it")
		stand(ana, 0, 14)
		clean()

		-- ── at the workbench ────────────────────────────────────────────────
		local bench = Tags:GetTagged(Attributes.GunBenchTag)[1]
		S.log("the bench: %s", tostring(bench))
		if bench then
			local stack = bench:FindFirstChild("Boards")
			S.expect(stack ~= nil and stack:HasTag(Attributes.BoardStackTag), "no boards stand at the bench")
			local gun = S.service("GunBench")
			local function before(c)
				local body = bench.PrimaryPart
				local spot = body.CFrame * CFrame.new(0, 0, body.Size.Z / 2 + 2.6)
				local local_ = body.CFrame:PointToObjectSpace(stack:GetPivot().Position)
				spot = spot * CFrame.new(math.clamp(local_.X, -4, 4), 0, 0)
				c.place(Vector3.new(spot.Position.X, body.Position.Y - body.Size.Y / 2, spot.Position.Z))
				S.wait(0.3)
			end
			give(ana, 0)
			before(ana)
			local wasOpen = gun.isOpen
			gun.isOpen = function()
				return false
			end
			hold(ana, stack, 1.8)
			S.expect(has(ana) == 0, "taken while the bench is shut")
			gun.isOpen = function()
				return true
			end
			hold(ana, stack, 1.8)
			S.expect(has(ana) == RULES.Take, "%d sets after one hold", has(ana))
			hold(ana, stack, 1.8)
			S.expect(has(ana) == RULES.Most, "%d sets after two", has(ana))
			hold(ana, stack, 1.8)
			S.expect(has(ana) == RULES.Most, "%d sets after three", has(ana))
			S.expect(ana.body():FindFirstChild("FL_CarriedBoards") ~= nil, "nothing on the back")
			gun.isOpen = wasOpen
		else
			S.expect(false, "no bench on this map in this round")
		end

		-- ── too many ────────────────────────────────────────────────────────
		S.expect(Openings.most() == RULES.Standing, "%d sets at once for two", Openings.most())

		-- ── the only way there is ───────────────────────────────────────────
		part("Wall", Vector3.new(80, 9, 1), Vector3.new(-42.5, 4.5, 26))
		part("Wall", Vector3.new(80, 9, 1), Vector3.new(42.5, 4.5, 26))
		give(ana, 2)
		give(ben, 0)
		stand(ben, 0, 10)
		stand(ana, 0, 22, Vector3.new(0, 0, 1))
		hold(ana, ana.body(), 2.6)
		S.expect(#sets() == 1 and has(ana) == 1, "%d sets before the only way", #sets())
		S.till(function()
			return #sets() == 0
		end, 25, "a set on the only way comes down again")
		S.expect(has(ana) == 2, "and goes back to whoever put it up (%d)", has(ana))
		local _, reason = Openings.at(ana.root(), ana.player)
		S.expect(reason == "OnlyWay", "and the place is not offered again: %s", tostring(reason))

		-- ── in its own time ─────────────────────────────────────────────────
		give(ana, 1)
		stand(ana, 0, 4)
		hold(ana, ana.body(), 2.6)
		S.expect(#sets() == 1, "%d sets to grow old", #sets())
		S.wait(RULES.Lasts - 5)
		S.expect(#sets() == 1, "it is gone before its time")
		S.wait(16)
		S.expect(#sets() == 0, "it does not come loose by itself")

		-- ── a death, and the end of the round in the middle of a hold ───────
		give(ben, 3)
		S.service("SurvivorService"):kill(ben.player, { kind = "Test" })
		S.wait(0.5)
		S.expect(has(ben) == 0, "the dead carry %d", has(ben))
		give(ana, 2)
		stand(ana, 0, 4)
		ana.fire("BeginInteract", ana.body())
		S.wait(1.2)
		S.expect(#sets() == 1, "%d sets before the end", #sets())
		S.expect(checks.switch("EndRound:win"))
		S.till(function()
			return S.attr("FL_RoundState") ~= "InProgress"
		end, 30, "the round is over")
		S.wait(1)
		S.expect(
			#sets() == 0 and has(ana) == 0,
			"%d sets and %d boards are left after the round",
			#sets(),
			has(ana)
		)
		S.expect(#Tags:GetTagged(Attributes.NoBoardsTag) == 0, "marks are left after the round")
		S.expect(
			#W.FL_Classic.Boards:GetChildren() == 0,
			"%d things are left in the folder",
			#W.FL_Classic.Boards:GetChildren()
		)
	end,
}
