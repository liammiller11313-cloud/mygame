--[[
	client — what a player's machine does, for a player who is a line in a scenario.

	A client owns the way its body moves and says everything else through the game's remotes, with the arguments
	the real client sends (src/client: Weapon/WeaponController, UI/PromptController, Input/ItemUse,
	init.client.lua). `c.fight()` makes it play by itself: it shoots what comes near, reloads, heals, helps up.
]]

return function(core: any, G: any)
	local T, S, I = core.T, core.S, core.I
	local K = {}
	local magnitude, create = vector.magnitude, vector.create
	local FLAT = create(1, 0, 1)

	--[[ The game's own names and numbers, taken from the tree that is being tested. ]]
	local function game_(): any
		if K.of ~= G.servers then
			K.of = G.servers
			K.Attributes = G.lib("Net/Attributes")
			K.Weapons = G.lib("Config/WeaponConfig")
			K.Pattern = G.lib("Util/ShotPattern")
			K.GameConfig = G.lib("Config/GameConfig")
			K.Enums = G.lib("Enums")
			K.Puzzle = G.lib("Config/PuzzleConfig")
		end
		return K
	end
	K.game = game_

	local SLOT_IDS = {
		Primary = "PrimaryId",
		Secondary = "SecondaryId",
		Melee = "MeleeId",
		Throwable = "ThrowableId",
		Health = "HealthItemId",
		Pills = "PillItemId",
	}

	function K.equip(c: any)
		local player = c.player
		c.shots, c.nextShot, c.nextSwing, c.nextShove = 0, 0, 0, 0

		function c.attr(name: string): any
			return player:GetAttribute(name)
		end
		--[[ An attribute by the game's own word for it: c.get("Player", "Health"), c.get("Loadout", "PrimaryId"). ]]
		function c.get(group: string, name: string): any
			return player:GetAttribute(game_().Attributes[group][name])
		end
		function c.state(): string
			return c.get("Player", "State")
		end
		function c.standing(): boolean
			local humanoid = c.humanoid()
			return humanoid ~= nil
				and humanoid.Health > 0
				and c.state() == game_().Enums.SurvivorState.Healthy
		end

		-- ── walking ─────────────────────────────────────────────────────────

		c.order = 0
		--[[ Sets off for a place and comes back at once. Whoever is told something else in the meantime goes there. ]]
		function c.head(position: vector, within: number?)
			c.order += 1
			local order = c.order
			c.going = true
			S.task.spawn(function()
				local near = within or 2.5
				local tries = 0
				while order == c.order and not c.gone and tries < 25 do
					tries += 1
					local root, humanoid = c.root(), c.humanoid()
					if not root or not humanoid then
						break
					end
					local from = root.Position - create(0, 2.8, 0)
					if magnitude((position - from) * FLAT) <= near then
						break
					end
					local way = G.N.search(from, position, math.max(near, 4.7))
					if not way then
						way = { from, position }
					else
						table.insert(way, position) -- the last step, up against it
					end
					for i = 2, #way do
						local ends = S.now + 7
						local best, since = math.huge, S.now
						while order == c.order and S.now < ends do
							root = c.root()
							if not root then
								break
							end
							local left = magnitude((way[i] - root.Position) * FLAT)
							if left < (if i == #way then near else 2) then
								break
							end
							if left < best - 0.5 then
								best, since = left, S.now
							elseif S.now - since > 1.2 then
								-- Something it does not go through: a hop, and another way.
								humanoid.Jump = false
								humanoid.Jump = true
								humanoid:MoveTo(root.Position + K.random:NextUnitVector() * FLAT * 8)
								S.sleep(0.5)
								ends = 0
							end
							humanoid:MoveTo(way[i])
							S.sleep(0.1)
						end
						if order ~= c.order then
							return
						end
						if ends == 0 then
							break
						end
					end
				end
				if order == c.order then
					c.going = false
				end
			end)
		end
		--[[ Goes to a place (or an instance) and says whether it got there. ]]
		function c.walkTo(target: any, seconds: number?, within: number?): boolean
			local position = if type(target) == "vector" then target else target:GetPivot().Position
			local near = within or 3
			c.head(position, near)
			local ends = S.now + (seconds or 60)
			while S.now < ends and not c.gone do
				local root = c.root()
				if root and magnitude((root.Position - position) * FLAT) <= near + 0.5 then
					c.stand()
					return true
				end
				if not c.going then
					c.head(position, near)
				end
				S.sleep(0.1)
			end
			return false
		end
		function c.stand()
			c.order += 1
			c.going = false
			local humanoid, root = c.humanoid(), c.root()
			if humanoid and root then
				humanoid:MoveTo(root.Position)
			end
		end
		function c.run(on: boolean)
			c.fire("SetSprintState", on)
		end
		--[[ Puts the body somewhere at once: for what a test is not about. ]]
		function c.place(at: any)
			local body = c.body()
			if body then
				local position = if type(at) == "vector" then at else at:GetPivot().Position
				body:PivotTo(T.CFrame.new(position + create(0, 3.2, 0)))
				local root = c.root()
				root.AssemblyLinearVelocity = create(0, 0, 0)
			end
		end

		-- ── weapons ─────────────────────────────────────────────────────────

		function c.eye(): vector?
			local body = c.body()
			local head = body and body:FindFirstChild("Head")
			return head and head.Position
		end
		function c.weapon(): any
			local slot = c.get("Loadout", "ActiveSlot")
			local name = slot and SLOT_IDS[slot]
			local id = name and c.get("Loadout", name)
			return id and id ~= "" and game_().Weapons.get(id) or nil
		end
		function c.ammo(): (number, number)
			local slot = c.get("Loadout", "ActiveSlot")
			if slot ~= "Primary" and slot ~= "Secondary" then
				return 0, 0
			end
			return c.get("Loadout", slot .. "Ammo") or 0, c.get("Loadout", slot .. "Reserve") or 0
		end
		function c.switch(slot: string)
			c.fire("SwitchSlot", slot)
		end
		local function aimPoint(target: any): vector?
			if type(target) == "vector" then
				return target
			end
			local part = if target:IsA("Model")
				then (
					target:FindFirstChild(c.aim or "UpperTorso")
					or target:FindFirstChild("Torso")
					or target:FindFirstChild("HumanoidRootPart")
				)
				else target
			return part and part.Position
		end

		--[[
			One pull of the trigger at a model, a part or a point, as WeaponController does it: only as fast as the
			gun fires, with the seed of this shot and the bodies it met. A blade swings, an empty gun is reloaded.
			Says whether something was sent.
		]]
		function c.shoot(target: any): boolean
			local g = game_()
			local definition = c.weapon()
			local origin = c.eye()
			local at = target and aimPoint(target)
			if not definition or not origin or not at then
				return false
			end
			local way = at - origin
			if magnitude(way) < 0.01 then
				return false
			end
			local direction = way / magnitude(way)
			if (c.sway or 0) > 0 then
				local random = K.random
				direction += random:NextUnitVector() * (math.tan(math.rad(c.sway)) * random:NextNumber())
				direction /= magnitude(direction)
			end
			-- Whoever aims looks there, body and all.
			local root = c.root()
			if root and not root.Anchored and not c.going then
				local flat = direction * FLAT
				if magnitude(flat) > 0.05 then
					root.CFrame = T.CFrame.lookAlong(root.Position, flat)
				end
			end
			if definition.fireMode == "Melee" then
				if S.now < c.nextSwing then
					return false
				end
				c.nextSwing = S.now + g.Weapons.getFireDelay(definition)
				c.fire("SwingMelee", {
					origin = origin,
					direction = direction,
					clientTime = S.epoch + S.now,
					lunge = false,
					side = 1,
				})
				return true
			end
			if S.now < c.nextShot or c.get("Loadout", "IsReloading") then
				return false
			end
			if c.ammo() <= 0 then
				c.reload()
				return false
			end
			c.nextShot = S.now + g.Weapons.getFireDelay(definition)
			local seed = g.Pattern.seedFor(c.get("Player", "ShotSeed") or 0, c.shots + 1)
			local seen
			if not definition.projectile then
				local params = T.RaycastParams.new()
				params.FilterDescendantsInstances = { c.body() }
				local hit = G.services.Workspace:Raycast(
					origin,
					direction * math.min(definition.maxRange, 1000),
					params
				)
				local model = hit and hit.Instance:FindFirstAncestorOfClass("Model")
				while model and not model:FindFirstChildOfClass("Humanoid") do
					model = model:FindFirstAncestorOfClass("Model")
				end
				local body = model and model:FindFirstChild("HumanoidRootPart")
				if body and model:IsDescendantOf(G.services.Workspace) and not G.F.playerOf(model) then
					seen = { { model = model, position = body.Position } }
				end
			end
			c.shots += 1
			c.fire("FireWeapon", {
				origin = origin,
				direction = direction,
				seed = seed,
				clientTime = S.epoch + S.now,
				weaponId = definition.id,
				seen = seen,
			})
			return true
		end
		function c.reload()
			local definition = c.weapon()
			if definition and S.now >= (c.nextReload or 0) then
				c.nextReload = S.now + 0.5
				c.fire("ReloadWeapon", definition.id)
			end
		end
		function c.shove(target: any?)
			local origin = c.eye()
			local root = c.root()
			if not origin or S.now < c.nextShove then
				return
			end
			c.nextShove = S.now + game_().GameConfig.Shove.Cooldown
			local at = target and aimPoint(target)
			local direction = if at then vector.normalize(at - origin) else root.CFrame.LookVector
			c.fire("Shove", { origin = origin, direction = direction })
		end
		--[[ Uses something carried, by its slot ("Health", "Pills", "Throwable") or its own name ("Medkit"). A
		     throwable is thrown at `at`, or forward. ]]
		function c.use(item: string, at: any?): boolean
			local slot = if SLOT_IDS[item] then item else nil
			for name, attribute in SLOT_IDS do
				if not slot and c.get("Loadout", attribute) == item then
					slot = name
				end
			end
			if not slot or (c.get("Loadout", SLOT_IDS[slot]) or "") == "" then
				return false
			end
			c.fire("SwitchSlot", slot)
			if slot == "Throwable" then
				local origin = c.eye()
				local point = at and aimPoint(at)
				S.task.delay(0.3, function()
					local direction = if point
						then vector.normalize(point - (origin :: vector))
						else c.root().CFrame.LookVector
					c.fire("ThrowItem", { origin = c.eye() or origin, direction = direction, power = 1 })
				end)
			else
				S.task.delay(0.2, function()
					c.fire("UseItem", slot)
				end)
			end
			return true
		end

		-- ── prompts ─────────────────────────────────────────────────────────

		--[[ Presses USE on something, as PromptController sends it: the puzzle's own remote for a puzzle's prop,
		     TowerPuzzleAct with `act` for a light tower's, BeginInteract for everything else. ]]
		function c.press(target: any, act: any?)
			local g = game_()
			local A_, P = g.Attributes, g.Puzzle
			for _, tag in { A_.TowerFuseTag, A_.TowerKeyTag, A_.TowerNoteTag, A_.TowerPanelTag } do
				if target:HasTag(tag) then
					local payload = act or {}
					payload.target = target
					c.fire("TowerPuzzleAct", payload)
					return
				end
			end
			for tag, remote in
				{
					[P.StockpileTag] = "ClaimStockpile",
					[P.GeneratorTag] = "OpenGenerator",
					[P.FuseTag] = "PullFuse",
					[P.BeaconTag] = "LightBeacon",
					[P.DoorwayTag] = "UseDoorway",
					[P.ClueTag] = "CollectClue",
				}
			do
				if target:HasTag(tag) then
					c.fire(remote, target)
					return
				end
			end
			c.fire("BeginInteract", target)
		end
		function c.release()
			c.fire("CancelInteract")
		end

		-- ── playing by itself ───────────────────────────────────────────────

		--[[
			Fights until c.rest(): the nearest infected it can see is shot, one at arm's length is shoved, an empty
			gun is changed or reloaded, a medkit is used when nothing is near, a friend on the floor is helped up,
			and ammunition is fetched. `options`: sway = degrees it may miss by, aim = the part it aims at,
			reach = how far it shoots, home = where it stays, fetch = false when it must not go for medkits and ammunition.
		]]
		function c.fight(options: any?)
			options = options or {}
			c.sway, c.aim, c.reach = options.sway or 1.5, options.aim or "UpperTorso", options.reach or 130
			c.home = options.home
			c.fetches = options.fetch ~= false
			c.fighting = true
			if c.brain then
				return
			end
			c.brain = true
			S.task.spawn(function()
				while not c.gone do
					if c.fighting then
						K.think(c)
					end
					S.sleep(0.05)
				end
			end)
		end
		function c.rest()
			c.fighting = false
			c.stand()
		end
	end

	K.random = T.Random.new(4711)

	--[[ The living infected, nearest first; asked anew a few times a second for everybody together. ]]
	local listAt, list = -1, {}
	function K.infected(): { any }
		if S.now - listAt < 0.2 and listAt <= S.now then
			return list
		end
		listAt = S.now
		list = {}
		local folder = G.services.Workspace:FindFirstChild("Infected")
		local dead = game_().Attributes.Infected.IsDead
		for _, model in folder and folder:GetChildren() or {} do
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if
				humanoid
				and not model:GetAttribute(dead)
				and (model:GetAttribute(game_().Attributes.Infected.Health) or 1) > 0
			then
				local root = model:FindFirstChild("HumanoidRootPart")
				if root then
					table.insert(list, { model = model, root = root })
				end
			end
		end
		return list
	end

	local look = T.RaycastParams.new()
	look.RespectCanCollide = true
	function K.sees(c: any, at: vector): boolean
		local eye = c.eye()
		if not eye then
			return false
		end
		return G.W.ray(eye, at - eye, look, true) == nil
	end

	--[[ The nearest thing with a tag that `fits`, within `reach` studs. ]]
	function K.nearest(from: vector, tag: string, reach: number, fits: (any) -> boolean): any
		local best, far = nil, reach
		for _, item in I.tagEntry(tag).order do
			if item._w and fits(item) then
				local at = if item:IsA("Model")
					then item:GetPivot().Position
					elseif item:IsA("BasePart") then item.Position
					else from
				local d = magnitude(at - from)
				if d < far then
					best, far = item, d
				end
			end
		end
		return best
	end

	--[[ A twentieth of a second of a player's life. ]]
	function K.think(c: any)
		local eye, root = c.eye(), c.root()
		if not eye or not root then
			return
		end
		local g = game_()
		if c.state() ~= g.Enums.SurvivorState.Healthy then
			c.target = nil
		end
		-- Whom to shoot: looked for five times a second, kept while it lives.
		local target = c.target
		if S.now >= (c.lookAt or 0) then
			c.lookAt = S.now + 0.2
			target = nil
			local best = c.reach
			for _, entry in K.infected() do
				if entry.model.Parent and entry.root.Parent then
					local far = magnitude(entry.root.Position - eye)
					if far < best and K.sees(c, entry.root.Position) then
						best, target = far, entry
					end
				end
			end
			c.target, c.near = target, best
		end
		if target and not (target.model.Parent and target.root.Parent) then
			target, c.target = nil, nil
		end

		local ammo, reserve = c.ammo()
		local slot = c.get("Loadout", "ActiveSlot")
		if target then
			if c.near < 7 and S.now >= c.nextShove and c.near > 0 then
				c.shove(target.model)
			end
			local definition = c.weapon()
			if
				definition
				and definition.fireMode ~= "Melee"
				and ammo <= 0
				and reserve == 0
				and S.now >= (c.nextSwitch or 0)
			then
				-- Nothing left in this one.
				c.nextSwitch = S.now + 0.6
				local other = if slot == "Primary"
					then "Secondary"
					elseif slot == "Secondary" then "Melee"
					else "Primary"
				c.switch(other)
			else
				c.shoot(target.model)
			end
		else
			if
				slot ~= "Primary"
				and S.now >= (c.nextSwitch or 0)
				and (c.get("Loadout", "PrimaryId") or "") ~= ""
			then
				local left = (c.get("Loadout", "PrimaryAmmo") or 0)
					+ (c.get("Loadout", "PrimaryReserve") or 0)
				if left ~= 0 then
					c.nextSwitch = S.now + 1
					c.switch("Primary")
				end
			end
			local definition = c.weapon()
			if definition and definition.magSize > 0 and ammo < definition.magSize * 0.6 and reserve ~= 0 then
				c.reload()
			end
			if (c.get("Player", "Health") or 100) < 45 and S.now >= (c.nextHeal or 0) then
				c.nextHeal = S.now + 8
				if not c.use("Health") then
					c.use("Pills")
				end
			end
		end
		-- Something to heal with, or rounds: fetched when it is quiet.
		if
			not target
			and not c.helping
			and c.fetches
			and S.now >= (c.fetchAt or 0)
			and c.state() ~= "Incapacitated"
			and c.state() ~= "Pinned"
		then
			c.fetchAt = S.now + 6
			local want
			if (c.get("Player", "Health") or 100) < 60 and (c.get("Loadout", "HealthItemId") or "") == "" then
				want = K.nearest(root.Position, g.Attributes.PickupTag, 110, function(item)
					local id = item:GetAttribute("FL_ItemId")
					return id == "Medkit"
						or (id == "PainPills" and (c.get("Loadout", "PillItemId") or "") == "")
				end)
			elseif
				(c.get("Loadout", "PrimaryReserve") or 0) >= 0
				and (c.get("Loadout", "PrimaryReserve") or 0) < 60
			then
				want = K.nearest(root.Position, "FL_AmmoCrate", 160, function(item)
					return not item:GetAttribute("FL_CrateSpent")
				end)
			end
			if want then
				c.helping = true
				S.task.spawn(function()
					if c.walkTo(want, 25, 4) and want.Parent then
						c.fire("BeginInteract", want)
						S.sleep(3)
					end
					c.helping = false
				end)
			end
		end
		-- A friend on the floor.
		if S.now >= (c.helpAt or 0) and not c.helping and c.standing() and (not target or c.near > 18) then
			c.helpAt = S.now + 0.5
			for _, other in G.clients do
				if other ~= c and other.state() == g.Enums.SurvivorState.Incapacitated and other.root() then
					local far = magnitude(other.root().Position - root.Position)
					if far < 70 then
						c.helping = true
						S.task.spawn(function()
							if c.walkTo(other.root().Position, 12, 3) then
								c.fire("BeginInteract", other.body())
								S.sleep(5.5)
							end
							c.helping = false
						end)
						break
					end
				end
			end
		end
		if c.home and not c.helping and not c.going and magnitude((root.Position - c.home) * FLAT) > 14 then
			c.head(c.home, 6)
		end
	end

	--[[ What init.client.lua answers by itself: a map that is there, a film that is over, a ready gate. ]]
	function K.boot(c: any, options: any?)
		c.on("MapLoading", function(payload)
			if type(payload) == "table" and payload.phase == "Ready" then
				S.sleep(0.6)
				c.fire(
					"MapReady",
					payload.mapId,
					{ reason = "complete", waited = 0.6, expected = 100, have = 100 }
				)
			end
		end)
		-- The vote on how hard it is to be: a card, a moment to read it, a press.
		c.on("DifficultyVoteState", function(state)
			if type(state) == "table" and state.open and c.hardness and not c.hardnessSaid then
				c.hardnessSaid = true
				S.sleep(0.8)
				c.fire("CastDifficultyVote", c.hardness)
			elseif type(state) == "table" and not state.open then
				c.hardnessSaid = nil
			end
		end)
		if not (options and options.keepFilm) then
			S.task.spawn(function()
				local done
				while not c.gone do
					S.sleep(0.5)
					local at = c.attr("FL_Intro")
					if at and at ~= "" and at ~= done then
						done = at
						c.fire("IntroDone")
					elseif not at then
						done = nil
					end
				end
			end)
		end
	end

	return K
end
