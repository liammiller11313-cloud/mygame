--!nonstrict
--[[
	AmmoCrateService — the resupply crates.

	Six per map, found by NAME rather than by tag: a folder called "Ammo Crate"
	holding models called "Ammo Crate 1" through "Ammo Crate 6". Nothing has to
	be tagged by hand — this service tags them itself when a map loads, which
	means a level designer only has to name things.

	── WHY ONE USE AND A LONG RESPAWN ───────────────────────────────────────────
	A crate refills you completely and then vanishes for nearly three minutes.
	That single rule does most of the work of spreading a team across a map: the
	crate you just burned is a hole in your plan for the next two waves, so the
	team cannot camp one corner and has to move to where the next one is. An
	infinite resupply pile would make ammunition a non-decision, and ammunition
	pressure is most of what makes a horde frightening rather than tedious.

	The spent crate leaves a translucent ghost behind rather than disappearing
	outright, so the SPOT still reads as "a crate lives here" — a player who
	learns the map should be able to plan around a crate that is not there yet.

	── HELD FOR, OR WALKED UP TO ────────────────────────────────────────────────
	Holding the interact key takes 2.5 seconds and any hit cancels it, so in a
	fight a player who was out of ammunition stood still, was hit, and got
	nothing. Somebody that short now takes a crate by reaching it (_collect),
	whether they are holding the key on it or not. The hold stays for topping up
	early: walking past with a nearly full gun must never spend one.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local MapConfig = require(Shared.Config.MapConfig)
local ModifierConfig = require(Shared.Config.ModifierConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)

local CRATE = MapConfig.AmmoCrates
local PA = Attributes.Player
local STATE = Enums.SurvivorState

local AmmoCrateService = {}

local serviceTrove = Trove.new()

-- Every crate currently known, and the appearance it had before it was spent.
type CrateRecord = {
	model: Model,
	index: number,
	spentUntil: number,
	looks: { [BasePart]: { transparency: number, color: Color3, canCollide: boolean } },
	--[[ Where the model lives, so a crate removed outright (LeaveGhost off) has
	     somewhere to come back to. See setSpent. ]]
	home: Instance?,
	-- The box round it, measured once: a crate does not move. See within.
	frame: CFrame,
	size: Vector3,
}

local crates: { CrateRecord } = {}
local byModel: { [Model]: CrateRecord } = {}
local accumulator = 0
local sinceCollect = 0

local TICK_INTERVAL = 0.5

--[[ How often crates look for somebody walking up to them. A sprinter covers
     under four studs between two looks, so nobody runs through one unseen. ]]
local COLLECT_INTERVAL = 0.15

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

--[[ Remembers what a crate looked like so the ghost can be undone exactly.
     Stored per part rather than assumed, because a hand-modelled crate may
     already have transparent glass or a coloured decal panel in it. ]]
local function captureLooks(model: Model): { [BasePart]: { transparency: number, color: Color3 } }
	local looks = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			--[[ Collision too. The ghost turns it off on every part and the restore
			     used to turn it ON on every part, so anything the modeller left
			     non-colliding — an invisible hitbox, a glass pane, a label plane —
			     became solid after the crate's first use: an invisible wall around
			     every crate that had ever been opened. ]]
			looks[part] =
				{ transparency = part.Transparency, color = part.Color, canCollide = part.CanCollide }
		end
	end
	return looks
end

local function setGhost(record: CrateRecord, ghost: boolean)
	for part, look in record.looks do
		if part.Parent then
			if ghost then
				--[[ Never MORE visible than it was. A part the modeller hid
				     completely is a hitbox or a socket, and drawing it at the
				     ghost's transparency put a grey box around the ghost. ]]
				part.Transparency = math.max(look.transparency, CRATE.GhostTransparency)
				part.Color = CRATE.GhostColor
				part.CanCollide = false
			else
				part.Transparency = look.transparency
				part.Color = look.color
				part.CanCollide = look.canCollide
			end
		end
	end
end

local function setSpent(record: CrateRecord, spent: boolean)
	local model = record.model
	--[[ A crate the no-ghost option removed outright comes home first. The
	     guard below used to see it unparented and return, so with LeaveGhost
	     off a spent crate could never come back: every crate on the map was
	     deleted by its first use, and _step called this to no effect every
	     tick for the rest of the map's life. ]]
	if not spent and model.Parent == nil and record.home and record.home.Parent then
		model.Parent = record.home
	end
	if not model.Parent then
		return
	end

	model:SetAttribute(Attributes.Crate.Spent, spent)

	if spent then
		record.spentUntil = serverNow() + CRATE.RespawnSeconds
		model:SetAttribute(Attributes.Crate.RespawnAt, record.spentUntil)
		if CRATE.LeaveGhost then
			setGhost(record, true)
		else
			model.Parent = nil
		end
	else
		record.spentUntil = 0
		model:SetAttribute(Attributes.Crate.RespawnAt, 0)
		setGhost(record, false)
	end
end

--[[
	Finds the crates in whatever map is live.

	Deliberately forgiving about naming: the folder goes through
	MapConfig.folderMatches, which folds case, spaces, punctuation AND a trailing
	plural, and a crate's index is read from any trailing digits in its name.
	"Ammo Crate 3", "AmmoCrate3" and "ammo crate 3" all work, because the
	alternative is a level designer losing an hour to a missing space.

	The plural is the part this used to get wrong, and it cost a whole map its
	resupply: the config says "Ammo Crate", a folder holding six of them gets
	called "Ammo Crates" by anybody naming it, and the two did not match.
]]
local function findCrateFolder(root: Instance): Instance?
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("Folder") or descendant:IsA("Model") then
			if MapConfig.folderMatches(descendant.Name, CRATE.FolderName) then
				return descendant
			end
		end
	end
	return nil
end

function AmmoCrateService:rebuild()
	for _, record in crates do
		CollectionService:RemoveTag(record.model, CRATE.Tag)
	end
	table.clear(crates)
	table.clear(byModel)

	local mapService = Registry.find("MapService")
	local root = mapService and mapService:getCurrentRoot() or Workspace

	local folder = findCrateFolder(root)
	if not folder then
		warn(
			string.format(
				"[AmmoCrateService] no %q folder in the live map — there will be no resupply. "
					.. "Add one holding models named %q through %q. "
					.. "The map's top-level folders are: %s",
				CRATE.FolderName,
				CRATE.FolderName .. " 1",
				CRATE.FolderName .. " 6",
				MapConfig.folderNamesIn(root)
			)
		)
		return 0
	end

	for _, child in folder:GetChildren() do
		if not child:IsA("Model") and not child:IsA("BasePart") then
			continue
		end

		-- A crate can be a Model or a single Part; wrap a lone part so everything
		-- downstream only ever deals with a Model.
		local model: Model
		if child:IsA("Model") then
			model = child
		else
			local wrapper = Instance.new("Model")
			wrapper.Name = child.Name
			wrapper.Parent = folder
			child.Parent = wrapper
			wrapper.PrimaryPart = child
			model = wrapper
		end

		local index = tonumber(string.match(model.Name, "(%d+)%s*$") or "") or (#crates + 1)
		local frame, size = model:GetBoundingBox()

		local record: CrateRecord = {
			model = model,
			index = index,
			spentUntil = 0,
			looks = captureLooks(model),
			home = model.Parent,
			frame = frame,
			size = size,
		}

		model:SetAttribute(Attributes.Crate.Index, index)
		model:SetAttribute(Attributes.Crate.Spent, false)
		model:SetAttribute(Attributes.Crate.RespawnAt, 0)
		CollectionService:AddTag(model, CRATE.Tag)

		table.insert(crates, record)
		byModel[model] = record
	end

	print(string.format("[AmmoCrateService] %d crate(s) armed", #crates))
	return #crates
end

--[[ True when this crate can be used right now. The client asks the same
     question to decide whether to draw a prompt, but the server's answer is the
     one that counts. ]]
function AmmoCrateService:isAvailable(model: Instance): boolean
	local record = byModel[model]
	if not record then
		return false
	end
	--[[ Not spent, and nothing else. Comparing the timer too made this answer
	     disagree with the crate under NO AMMO DROPS: that modifier holds every
	     spent crate spent by having _step refuse to un-spend it, so past the
	     timer the server said "available" about a crate that was still a ghost
	     with FL_CrateSpent set. An honest client hides the prompt off that flag;
	     a crafted one could BeginInteract the ghost and refill every respawn
	     period. Only _step clears spentUntil, and it already honours the
	     modifier, so this matches what every player can see. ]]
	return record.spentUntil <= 0
end

function AmmoCrateService:isCrate(instance: Instance): boolean
	return byModel[instance] ~= nil
end

--[[ What a crate somebody opened gives everybody beside them: ShareFraction of a refill, into the
     reserve and not the magazine. Who got how much, by UserId, for the line on their screens.
     Nobody in EVERY MAN FOR THEMSELVES, and nobody on the floor, who has only a pistol. ]]
local function share(opener: Player, inventory: any): { [string]: number }
	local shared = {}
	local survivors = Registry.find("SurvivorService")
	local from = opener.Character and opener.Character:FindFirstChild("HumanoidRootPart")
	if not survivors or not from or Rivals.isOn() then
		return shared
	end
	for _, other in survivors:getAliveSurvivors() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		local state = survivors:getState(other)
		if
			other ~= opener
			and root
			and (state == STATE.Healthy or state == STATE.Hurt)
			and (root.Position - from.Position).Magnitude <= CRATE.ShareRadius
		then
			local given = inventory:refillReserve(other, CRATE.RefillFraction * CRATE.ShareFraction, false)
			if given > 0 then
				shared[tostring(other.UserId)] = given
			end
		end
	end
	return shared
end

--[[
	Resupplies a player from a crate and spends it.

	Returns false without consuming the crate if there was nothing to give, so
	walking into a crate at full ammo does not waste it — that would be a
	genuinely infuriating way to lose a resupply.

	Teammates beside them get some of it too, and it is never spent for theirs alone.
]]
function AmmoCrateService:consume(player: Player, model: Instance): boolean
	local record = byModel[model]
	if not record or not self:isAvailable(model) then
		return false
	end

	local inventory = Registry.find("InventoryService")
	if not inventory then
		return false
	end

	local given = inventory:refillReserve(player, CRATE.RefillFraction, CRATE.RefillMagazine)
	if given <= 0 then
		return false
	end

	setSpent(record, true)
	local shared = share(player, inventory)

	Remotes.Event.AmmoCrateUsed:FireAllClients({
		player = player,
		crate = record.model,
		index = record.index,
		respawnAt = record.spentUntil,
		given = given,
		shared = shared,
	})

	local audio = Registry.find("AudioService")
	if audio then
		local root = record.model.PrimaryPart or record.model:FindFirstChildWhichIsA("BasePart")
		if root then
			audio:playAt(AudioConfig.UI.Pickup, root.Position)
		end
	end

	return true
end

--[[ What stands between a survivor and a crate, asked of the things that would
     stop them walking to it. A gun on the floor, a ledge's catch box or a pool
     of fire is not a wall. ]]
local wallParams = RaycastUtil.excluding({})
wallParams.RespectCanCollide = true

--[[ Whether somebody standing at `from` has reached this crate: AutoReach from
     the nearest point of its box, with nothing solid in between, or a crate
     would be spent through the wall it stands against. The nearest point and
     not the middle, which can be under the floor. `bodies` are everybody who
     might be in the way, theirs included. ]]
local function within(record: CrateRecord, from: Vector3, bodies: { Instance }): boolean
	local half = record.size * 0.5
	local at = record.frame:PointToObjectSpace(from)
	local nearest = record.frame
		* Vector3.new(
			math.clamp(at.X, -half.X, half.X),
			math.clamp(at.Y, -half.Y, half.Y),
			math.clamp(at.Z, -half.Z, half.Z)
		)
	local gap = nearest - from
	if gap.Magnitude > CRATE.AutoReach then
		return false
	end
	local ignore = table.clone(bodies)
	table.insert(ignore, record.model)
	wallParams.FilterDescendantsInstances = ignore
	return Workspace:Raycast(from, gap, wallParams) == nil
end

--[[
	Hands a crate to a survivor who is really short of ammunition and has walked
	up to it. See MapConfig.AmmoCrates.AutoNeed.

	Two players at one crate: the emptier one has it, once a pass. A crate
	somebody is holding the key on is left to whoever is holding it. One of those
	who is short has it on arrival all the same: the prompt asks for the key from
	fourteen studs off, so most people run up to a crate with it already down, and
	made to wait the hold out they would be worse off than with nothing pressed.
	Under NO AMMO DROPS a spent crate stays spent, so there taking one is always a
	choice.
]]
function AmmoCrateService:_collect()
	if
		CRATE.AutoNeed <= 0
		or Workspace:GetAttribute(Attributes.Game.RoundState) ~= Enums.RoundState.InProgress
		or ModifierConfig.blocksCrateRespawn(Workspace)
	then
		return
	end
	local survivors = Registry.find("SurvivorService")
	local inventory = Registry.find("InventoryService")
	if not survivors or not inventory then
		return
	end

	local short: { { player: Player, need: number, from: Vector3, eyes: Vector3 } } = {}
	for _, player in survivors:getAliveSurvivors() do
		local state = survivors:getState(player)
		local need = inventory:ammoNeed(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if
			need >= CRATE.AutoNeed
			and (state == STATE.Healthy or state == STATE.Hurt)
			-- Neither of these has a gun in its hands.
			and player:GetAttribute(PA.IsWalrus) ~= true
			and player:GetAttribute(PA.ManningTurret) ~= true
			and root
		then
			local head = player.Character:FindFirstChild("Head") or root
			table.insert(short, { player = player, need = need, from = root.Position, eyes = head.Position })
		end
	end
	if #short == 0 then
		return
	end
	table.sort(short, function(a, b)
		return a.need > b.need
	end)

	local bodies: { Instance } = survivors:getSurvivorCharacters()
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(bodies, horde)
	end

	for _, record in crates do
		if record.spentUntil > 0 or not record.model.Parent then
			continue
		end
		for index, entry in short do
			local holder = survivors:holderOf(record.model, entry.player)
			--[[ From the middle of the body, and then from the eyes: a crate on a
			     table is over its edge, and the edge is level with the hips. ]]
			if
				(holder == nil or holder == entry.player)
				and (within(record, entry.from, bodies) or within(record, entry.eyes, bodies))
				and self:consume(entry.player, record.model)
			then
				-- Or it would run on, and end by telling them somebody else took it.
				survivors:endHold(entry.player, record.model)
				table.remove(short, index)
				break
			end
		end
	end
end

--[[ Every crate back, immediately. RoundService calls this between rounds so a
     new round never starts with three crates still on cooldown from the last,
     and RequisitionService when somebody buys an AIRDROP, which works under NO
     AMMO DROPS too: it is bought to put right what that modifier does. ]]
function AmmoCrateService:resetAll()
	for _, record in crates do
		if record.spentUntil > 0 then
			setSpent(record, false)
		end
	end
end

function AmmoCrateService:getCrates(): { Model }
	local list = {}
	for _, record in crates do
		table.insert(list, record.model)
	end
	return list
end

function AmmoCrateService:_step()
	--[[ NO AMMO DROPS holds every spent crate spent, and it is enforced HERE
	     rather than by writing an unreachable respawn time. The stamp stays
	     truthful — it is what the crate is still counting down to and it goes out
	     over AmmoCrateUsed — the tick simply refuses to act on it. That also
	     means a modifier cleared at the end of a round releases the crates
	     rather than leaving a map full of permanently dead ones. ]]
	if ModifierConfig.blocksCrateRespawn(Workspace) then
		return
	end
	local now = serverNow()
	for _, record in crates do
		if record.spentUntil > 0 and now >= record.spentUntil then
			setSpent(record, false)
		end
	end
end

function AmmoCrateService:start()
	local mapService = Registry.find("MapService")
	if mapService and mapService.mapChanged then
		serviceTrove:add(mapService.mapChanged:connect(function()
			self:rebuild()
		end))
	end

	self:rebuild()

	--[[ Half a second is plenty: the respawn is measured in minutes, and a crate
	     coming back a quarter-second late is not something anybody can perceive.
	     Polling here rather than one task.delay per crate means six crates cost
	     one timer instead of six. ]]
	serviceTrove:connect(RunService.Heartbeat, function(dt)
		sinceCollect += dt
		if sinceCollect >= COLLECT_INTERVAL then
			sinceCollect = 0
			self:_collect()
		end

		accumulator += dt
		if accumulator < TICK_INTERVAL then
			return
		end
		accumulator = 0
		self:_step()
	end)
end

function AmmoCrateService:destroy()
	serviceTrove:destroy()
end

Registry.register("AmmoCrateService", AmmoCrateService)

return AmmoCrateService
