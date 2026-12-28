--!nonstrict
--[[
	FlameService — the small flames that stay where they land.

	The LAMPLIGHTER tosses one with every shot. It flies in a gentle arc, sets light to the first
	zombie it meets and goes on burning on that limb, or sticks to whatever else it meets and waits
	there for the next one that comes too near. The flare gun's flare is the same thing without the
	waiting: it burns where the shot ended, and lights the place.

	The rules are in WeaponConfig (FlameProfile), what a zombie's fire does is InfectedService's, and
	every point of damage goes through DamageService. The client only puts the fire on the part:
	Attributes.Flame says what there is to read on it.

	── WHAT IT NEVER DOES ──────────────────────────────────────────────────────
	Hurt a friend, or whoever tossed it. It flies through both, whatever the friendly fire setting
	is, and one that waits on a wall lets both walk by. In EVERY MAN FOR THEMSELVES nobody is a
	friend: there the hit is worth what EveryManConfig says of a gun like this, and a flame on the
	wall burns a rival who stands by it as weakly as a pool of fire does, however many there are.

	── A SMALL FIRE ────────────────────────────────────────────────────────────
	What catches fire from a lamp's flame burns for FlameProfile.lights and no longer: enough for a
	plain Common, not for one in armor and not for a special, who take another flame. Another hit
	starts the time again. (A molotov's fire burns until the body falls, and with that this gun was
	the best there is against a horde: docs/WEAPON_BALANCE.md.)

	── A BOSS DOES NOT CATCH FIRE ──────────────────────────────────────────────
	Not from this, as from no gun (RequisitionConfig.IncendiarySkipsBosses). Fire is the strongest
	thing there is against a Tank, and one flame every eight seconds would keep one alight for the
	whole team. So a flame that sits on a boss burns that boss by itself, a little: BOSS_SHARE.

	── WHAT IT HANGS ON ────────────────────────────────────────────────────────
	A weld to the very part it met, so it goes along with a door, a lift and an arm, on every screen.
	What breaks under it lets it fall, and so does a door that opens: it burns on where it lands, for
	the time it has left. And it is on one side of the thing: nobody catches fire through a wall, a
	shut door or a floor (reaches).

	── LIMITS ──────────────────────────────────────────────────────────────────
	So many of one player's (FlameProfile.most), and MAX_FLAMES of everybody's. The oldest goes out
	for a new one, never the other way round: a shot always does something.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local DestructionConfig = require(Shared.Config.DestructionConfig)
local Enums = require(Shared.Enums)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)
local Types = require(Shared.Types)

local FLAME = Attributes.Flame

local MAX_FLAMES = 30
-- How often the ones that have stuck look round for somebody, as the pools of fire do.
local LOOK_INTERVAL = 0.25
-- How far in front of the eye one begins. The first ray still starts at the eye (ProjectileService.launch).
local AHEAD = 2.5
-- Bodies and pieces one goes through in a single step before it gives up on finding a wall.
local MAX_THROUGH = 12
-- A zombie from its root to the soles and to the top of the head, at its plain size.
local SOLES, CROWN = 3, 2.3
-- On a body whose fire is out, or that is dead: the last moment, in which the client lets it sink.
local LAST_MOMENT = 1
local CORPSE_MOMENT = 2
--[[ What a flame on a boss does in a second, as a share of what that boss loses by burning
     (InfectedConfig.burnDamagePerSecond). See the header, and docs/WEAPON_BALANCE.md for the sum. ]]
local BOSS_SHARE = 1 / 16
-- A second beside a flame on the wall, for a rival: a pool of fire's (ProjectileService).
local RIVAL_DPS = 34
local FAR_FUTURE = 600
local EPSILON = 1e-4
local WET_SECONDS = 0.1
-- How far in front of what it sticks to one looks for somebody from.
local OFF_WALL = 0.25

local FlameService = {}

FlameService._trove = Trove.new()
FlameService._flames = {} :: { any } -- oldest first
FlameService._folder = nil :: Folder?
FlameService._lookIn = 0

local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include
waterParams.IgnoreWater = false

local function container(): Instance
	local folder = FlameService._folder
	if folder and folder.Parent then
		return folder
	end
	folder = Instance.new("Folder")
	folder.Name = "FL_Flames"
	folder.Parent = Workspace
	FlameService._folder = folder
	return folder
end

-- Everybody a flame of `character`'s owner goes through: themselves, and their friends if there are any.
local function spared(part: BasePart, character: Model?): { Instance }
	local ignore: { Instance } = { part }
	if character then
		table.insert(ignore, character)
	end
	if not Rivals.isOn() then
		for _, player in Players:GetPlayers() do
			if player.Character and player.Character ~= character then
				table.insert(ignore, player.Character)
			end
		end
	end
	return ignore
end

--[[ Nothing to hang on any more: broken, or a door that has opened. The game's own doors stay where they
     are and fade, and nothing meets them from then on (PuzzleService, setDoorOpen). ]]
local function isBroken(host: BasePart): boolean
	if not host.CanCollide and not host.CanQuery then
		return true
	end
	local destruction = Registry.find("DestructionService")
	return destruction ~= nil and destruction:isBroken(host) == true
end

-- The number everybody reads the end by, from the clock this file counts with.
local function showEnd(record: any)
	record.part:SetAttribute(FLAME.Ends, Workspace:GetServerTimeNow() + (record.endsAt - os.clock()))
end

local function put(owner: Player?, weaponId: string, definition: any, character: Model?, at: CFrame): any
	local profile = definition.flame
	local part = Instance.new("Part")
	part.Name = "FL_Flame"
	part.Size = Vector3.new(0.3, 0.3, 0.3)
	part.Transparency = 1
	part.Color = Color3.fromRGB(255, 170, 84)
	part.Material = Enum.Material.Neon
	part.CastShadow = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Locked = true
	part.CollisionGroup = "Debris"
	part.CFrame = at
	part:SetAttribute(FLAME.Kind, profile.kind)
	part:SetAttribute(FLAME.By, if owner then owner.UserId else 0)
	local ignore = spared(part, character)
	return {
		part = part,
		owner = owner,
		weaponId = weaponId,
		definition = definition,
		profile = profile,
		damage = definition.damage,
		ignore = ignore,
		params = RaycastUtil.excluding(ignore),
		origin = at.Position,
		last = at.Position,
		on = nil :: string?,
		host = nil :: BasePart?,
		body = nil :: Model?,
		weld = nil :: Weld?,
		left = profile.catches or 0,
		endsAt = 0,
		dyingAt = nil :: number?,
	}
end

function FlameService:_out(record: any)
	local index = table.find(self._flames, record)
	if index then
		table.remove(self._flames, index)
	end
	record.part:Destroy()
end

-- Room for one more of `owner`'s.
function FlameService:_makeRoom(owner: Player?, most: number)
	local own = 0
	local oldest: any = nil
	for _, record in self._flames do
		if record.owner == owner then
			own += 1
			oldest = oldest or record
		end
	end
	if oldest and own >= most then
		self:_out(oldest)
	end
	while #self._flames >= MAX_FLAMES do
		self:_out(self._flames[1])
	end
end

-- Lets go of what it hung on, or leaves the gun: from here on it falls.
function FlameService:_fly(record: any, velocity: Vector3)
	local part = record.part
	if record.weld then
		record.weld:Destroy()
		record.weld = nil
	end
	record.on, record.host, record.body = nil, nil, nil
	part:SetAttribute(FLAME.On, nil)
	part.Anchored = false
	-- By itself it has a weight for the lift to carry a part of; on something it weighs nothing (_stick).
	part.Massless = false
	if part.Parent ~= container() then
		part.Parent = container()
	end
	if not record.lift then
		local middle = Instance.new("Attachment")
		middle.Name = "FL_Lift"
		middle.Parent = part
		local lift = Instance.new("VectorForce")
		lift.Name = "FL_Lift"
		lift.Attachment0 = middle
		lift.RelativeTo = Enum.ActuatorRelativeTo.World
		lift.ApplyAtCenterOfMass = true
		lift.Force =
			Vector3.new(0, part:GetMass() * Workspace.Gravity * (1 - (record.profile.weight or 1)), 0)
		lift.Parent = part
		record.lift = lift
	end
	record.lift.Enabled = true
	record.last = part.Position
	part.AssemblyLinearVelocity = velocity
	pcall(function()
		part:SetNetworkOwner(nil)
	end)
end

--[[ One flame out of the gun, for BallisticsService, which has checked the shot and taken it out of
     the bottle. ]]
function FlameService:toss(
	owner: Player,
	weaponId: string,
	definition: any,
	origin: Vector3,
	direction: Vector3,
	character: Model?
)
	local spec = definition.projectile
	if not definition.flame or not spec or direction.Magnitude <= EPSILON then
		return
	end
	self:_makeRoom(owner, definition.flame.most)
	local unit = direction.Unit
	local record = put(owner, weaponId, definition, character, CFrame.lookAt(origin, origin + unit))
	record.part.CFrame += unit * AHEAD
	record.endsAt = os.clock() + spec.lifetime
	showEnd(record)
	table.insert(self._flames, record)
	CollectionService:AddTag(record.part, Attributes.FlameTag)
	self:_fly(record, unit * spec.speed)
	-- The way from the eye to where it began is looked at too: a wall may stand in between.
	record.origin, record.last = origin, origin
end

--[[ What is left of a shot that has landed already: the flare gun's. `host` is what it met, nil for a
     shot into the sky, which leaves nothing. ]]
function FlameService:leave(
	owner: Player,
	weaponId: string,
	definition: any,
	position: Vector3,
	normal: Vector3,
	host: BasePart?
)
	if not definition.flame or not host then
		return
	end
	self:_makeRoom(owner, definition.flame.most)
	local record = put(owner, weaponId, definition, owner.Character, CFrame.new(position))
	record.endsAt = os.clock() + definition.flame.burns
	showEnd(record)
	table.insert(self._flames, record)
	CollectionService:AddTag(record.part, Attributes.FlameTag)
	local model = RigUtil.getCharacterFromPart(host)
	if (model and Players:GetPlayerFromCharacter(model)) or isBroken(host) then
		self:_fly(record, Vector3.zero)
	else
		self:_stick(record, host, position, normal, model)
	end
end

function FlameService:_stick(record: any, host: BasePart, position: Vector3, normal: Vector3, body: Model?)
	local part = record.part
	local now = os.clock()
	if record.lift then
		record.lift.Enabled = false
	end
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
	local up = if math.abs(normal.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	part.CFrame = CFrame.lookAt(position, position + normal, up)
	if host:IsA("Terrain") then
		part.Anchored = true
	else
		local weld = Instance.new("Weld")
		weld.Part0 = host
		weld.Part1 = part
		weld.C0 = host.CFrame:ToObjectSpace(part.CFrame)
		weld.Parent = part
		part.Massless = true
		part.Anchored = false
		record.weld = weld
	end
	if part.Parent ~= container() then
		part.Parent = container()
	end
	record.host, record.body = host, body
	record.on = if body then "body" else "wall"
	--[[ Its time begins with the first thing it sticks to, and is not given to it a second time. On a
	     zombie that is on fire it lasts as long as that does, which _look sees to. ]]
	if not record.stuck then
		record.stuck = true
		record.endsAt = now + record.profile.burns
	end
	part:SetAttribute(FLAME.Normal, normal)
	showEnd(record)
	part:SetAttribute(FLAME.On, record.on)
end

--[[ It has met `result`. True if it is still in the air after that: it went through, or broke what it
     met. ]]
function FlameService:_meet(record: any, result: RaycastResult, travel: Vector3): boolean
	local host = result.Instance
	local ballistics = Registry.find("BallisticsService")
	if ballistics and ballistics.passesFree(host) then
		-- A corpse, a piece of one, somebody nobody can see. What a bullet does not notice.
		local whole = RigUtil.getCharacterFromPart(host)
		table.insert(record.ignore, whole or host)
		record.params = RaycastUtil.excluding(record.ignore)
		return true
	end

	local model, humanoid = RigUtil.getCharacterFromPart(host)
	if model and humanoid then
		local player = Players:GetPlayerFromCharacter(model)
		if record.profile.kind ~= "lamp" or (player and (player == record.owner or not Rivals.isOn())) then
			-- A flare that has come loose falls past whoever is under it, and a flame past a friend who has just come.
			table.insert(record.ignore, model)
			record.params = RaycastUtil.excluding(record.ignore)
			return true
		end
		local infected = Registry.find("InfectedService")
		local before = if infected then infected:isTracked(model) else false
		Registry.get("DamageService"):applyDamage(
			model,
			record.damage,
			Types.newDamageContext({
				attacker = record.owner,
				weaponId = record.weaponId,
				definition = record.definition,
				damageType = Enums.DamageType.Bullet,
				region = RigUtil.getHitRegion(host),
				hitPart = host,
				hitPosition = result.Position,
				hitNormal = result.Normal,
				direction = travel,
				distance = (result.Position - record.origin).Magnitude,
			})
		)
		if not before then
			-- A rival, who shakes it off.
			self:_out(record)
			return false
		end
		if host:IsDescendantOf(Workspace) then
			self:_stick(record, host, result.Position, result.Normal, model)
		else
			self:_out(record)
		end
		return false
	end

	local destruction = Registry.find("DestructionService")
	if destruction then
		local broke, pane = destruction:hit(host, result.Position, travel, record.damage, "Bullet")
		if broke then
			-- There is nothing left to stick to. A broken window takes some of what it does, as it does of a bullet.
			if pane and not record.throughGlass then
				record.throughGlass = true
				record.damage *= DestructionConfig.Glass.PierceDamageScale
			end
			return true
		end
	end
	self:_stick(record, host, result.Position, result.Normal, nil)
	return false
end

function FlameService:_stepAir(record: any, now: number)
	local part = record.part
	if now >= record.endsAt or part.Position.Y < Workspace.FallenPartsDestroyHeight + 10 then
		self:_out(record)
		return
	end
	local position = part.Position
	for _ = 1, MAX_THROUGH do
		local delta = position - record.last
		if delta.Magnitude <= EPSILON then
			return
		end
		local result = RaycastUtil.firstMet(record.last, delta, record.params)
		waterParams.FilterDescendantsInstances = { Workspace.Terrain }
		local far = if result then result.Position - record.last else delta
		local water = Workspace:Raycast(record.last, far, waterParams)
		if water and water.Material == Enum.Material.Water then
			part.Anchored = true
			part.CFrame = CFrame.new(water.Position)
			record.wetAt = now + WET_SECONDS
			part:SetAttribute(FLAME.Wet, true)
			return
		end
		if not result then
			break
		end
		if not self:_meet(record, result, delta.Unit) then
			return
		end
		record.last = result.Position
	end
	record.last = position
end

--[[ On a body: for as long as the body burns. On a boss, who does not, for as long as on a wall. ]]
function FlameService:_stepBody(record: any, now: number, elapsed: number)
	local model = record.body
	if not model.Parent then
		self:_out(record)
		return
	end
	if record.dyingAt then
		return
	end
	local kind = model:GetAttribute(Attributes.Infected.Kind)
	local definition = if typeof(kind) == "string" then InfectedConfig.get(kind) else nil
	local dead = model:GetAttribute(Attributes.Infected.IsDead) == true or not RigUtil.isAlive(model)
	if record.profile.kind ~= "lamp" then
		if dead then
			record.dyingAt = math.min(record.endsAt, now + CORPSE_MOMENT)
		end
	elseif dead then
		record.dyingAt = now + CORPSE_MOMENT
	elseif definition and definition.isBoss then
		-- Whose it is is named in the moment that kills, and in no other (InfectedService:_stepBurn).
		local amount = definition.burnDamagePerSecond * BOSS_SHARE * elapsed
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local owner = if humanoid and humanoid.Health <= amount then record.owner else nil
		Registry.get("DamageService"):applyDamage(
			model,
			amount,
			Types.newDamageContext({
				attacker = owner,
				burnWeapon = if owner then record.weaponId else nil,
				damageType = Enums.DamageType.Fire,
				region = Enums.HitRegion.Torso,
				hitPosition = record.part.Position,
				hitNormal = Vector3.yAxis,
				direction = Vector3.yAxis,
				distance = 0,
			})
		)
	elseif model:GetAttribute(Attributes.Infected.Burning) == true then
		if record.endsAt < now + FAR_FUTURE / 2 then
			record.endsAt = now + FAR_FUTURE
			showEnd(record)
		end
	else
		record.dyingAt = now + LAST_MOMENT
	end
	if record.dyingAt then
		record.endsAt = record.dyingAt
		showEnd(record)
	end
end

-- Everybody there is: a body does not stand in the way of the fire on somebody behind it.
local function everybody(infected: any): { Instance }
	local out: { Instance } = if infected then infected:getAlive() else {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(out, player.Character)
		end
	end
	return out
end

--[[ Whether the flame of `record` can light a body of this size with its root at `root`: near enough, and
     nothing in between. Looked for from just in front of what it sticks to, at its own height first and
     then at the middle of the body, which sees over a step or a crate. `bodies` is everybody. ]]
local function reaches(record: any, root: Vector3, scale: number, bodies: { Instance }): boolean
	local spot = record.part.Position
	local y = math.clamp(spot.Y, root.Y - SOLES * scale, root.Y + CROWN * scale)
	local nearest = Vector3.new(root.X, y, root.Z)
	if (spot - nearest).Magnitude > record.profile.reach then
		return false
	end
	-- (It turns along with what it hangs on, and its front is away from that: _stick.)
	local from = spot + record.part.CFrame.LookVector * OFF_WALL
	return RaycastUtil.hasLineOfSight(from, nearest, bodies) or RaycastUtil.hasLineOfSight(from, root, bodies)
end

function FlameService:_look(now: number, elapsed: number)
	local waiting: { any } = {}
	for _, record in table.clone(self._flames) do
		if record.on == "body" then
			self:_stepBody(record, now, elapsed)
		elseif record.on == "wall" and record.left > 0 and record.owner then
			table.insert(waiting, record)
		end
	end
	if #waiting == 0 then
		return
	end

	local infected = Registry.find("InfectedService")
	local bodies = everybody(infected)
	if infected then
		for _, model in infected:getAlive() do
			if model:GetAttribute(Attributes.Infected.Burning) == true then
				continue
			end
			local root = RigUtil.getRoot(model)
			local kind = model:GetAttribute(Attributes.Infected.Kind)
			local definition = if typeof(kind) == "string" then InfectedConfig.get(kind) else nil
			if not root or not definition or definition.isBoss or not RigUtil.isAlive(model) then
				continue
			end
			for index, record in waiting do
				if reaches(record, root.Position, definition.scale or 1, bodies) then
					infected:ignite(model, record.owner, record.weaponId, record.profile.lights)
					record.left -= 1
					if record.left <= 0 then
						table.remove(waiting, index)
						self:_out(record)
					end
					break
				end
			end
		end
	end

	if Rivals.isOn() then
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and RigUtil.getRoot(character)
			if not character or not root or not RigUtil.isAlive(character) then
				continue
			end
			for _, record in waiting do
				if record.owner ~= player and reaches(record, root.Position, 1, bodies) then
					Registry.get("DamageService"):applyDamage(
						character,
						RIVAL_DPS * elapsed,
						Types.newDamageContext({
							attacker = record.owner,
							weaponId = record.weaponId,
							damageType = Enums.DamageType.Fire,
							region = Enums.HitRegion.Torso,
							hitPosition = root.Position,
							hitNormal = Vector3.yAxis,
							sourcePosition = record.part.Position,
							direction = Vector3.yAxis,
						})
					)
					-- One of them, however many there are: a wall full of flames is no worse than a pool of fire.
					break
				end
			end
		end
	end
end

function FlameService:_step(deltaTime: number)
	if #self._flames == 0 then
		self._lookIn = 0
		return
	end
	local now = os.clock()
	if Workspace:GetAttribute(Attributes.Game.Paused) == true then
		-- Nothing burns down while the player is away. What is in the air lands, as every round does.
		for _, record in self._flames do
			if record.on then
				record.endsAt += deltaTime
				record.held = true
			end
		end
	end
	for _, record in table.clone(self._flames) do
		if not record.part.Parent then
			self:_out(record)
		elseif record.wetAt then
			if now >= record.wetAt then
				self:_out(record)
			end
		elseif not record.on then
			self:_stepAir(record, now)
		elseif now >= record.endsAt then
			self:_out(record)
		elseif not record.host:IsDescendantOf(Workspace) then
			-- The piece of a body it sat on is gone, and it with that. Anything else has let go of it.
			if record.body then
				self:_out(record)
			else
				self:_fly(record, Vector3.zero)
			end
		elseif record.on == "wall" and isBroken(record.host) then
			self:_fly(record, Vector3.zero)
		end
	end
	if Workspace:GetAttribute(Attributes.Game.Paused) == true then
		return
	end
	for _, record in self._flames do
		if record.held then
			record.held = nil
			showEnd(record)
		end
	end
	self._lookIn += deltaTime
	if self._lookIn >= LOOK_INTERVAL then
		local elapsed = self._lookIn
		self._lookIn = 0
		self:_look(now, elapsed)
	end
end

-- How many are burning, of everybody's or of one player's.
function FlameService:getCount(owner: Player?): number
	if not owner then
		return #self._flames
	end
	local count = 0
	for _, record in self._flames do
		if record.owner == owner then
			count += 1
		end
	end
	return count
end

function FlameService:clearAll()
	for index = #self._flames, 1, -1 do
		self:_out(self._flames[index])
	end
end

function FlameService:init() end

function FlameService:start()
	self._trove:connect(RunService.Heartbeat, function(deltaTime: number)
		self:_step(deltaTime)
	end)
	--[[ Whoever leaves takes no credit with them and leaves no trap behind that would be nobody's: the
	     flames burn down for the light, and light nobody. ]]
	self._trove:connect(Players.PlayerRemoving, function(player: Player)
		for _, record in self._flames do
			if record.owner == player then
				record.owner = nil
			end
		end
	end)
	local round = Registry.find("RoundService")
	if round and round.roundEnded then
		self._trove:add(round.roundEnded:connect(function()
			self:clearAll()
		end))
	end
	self._trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		if Workspace:GetAttribute(Attributes.Game.RoundState) == Enums.RoundState.Lobby then
			self:clearAll()
		end
	end)
end

function FlameService:destroy()
	self:clearAll()
	self._trove:destroy()
end

Registry.register("FlameService", FlameService)

return FlameService
