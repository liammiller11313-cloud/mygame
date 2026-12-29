--!nonstrict
--[[
	InventoryService — five slots, and the ammo behind them.

	The slot layout is L4D2's and it is a design, not a container: one primary,
	one secondary you can never lose, one throwable, one health item, one set of
	pills. Every pickup is therefore a trade, and the team's kit is a running
	negotiation instead of a backpack.

	Two behaviours in here are load-bearing and must not be "tidied":

	  * Shell-by-shell reloads commit ONE shell at a time and firing cancels the
	    rest. Standing in a doorway deciding between two more shells and shooting
	    now is one of the best decisions L4D gives a player.
	  * Pistol reserve is infinite (reserveMax -1). The secondary is the promise
	    that you are never completely out of answers.

	The server owns every number here. Clients predict their own ammo count for
	responsiveness and reconcile from Attributes.Loadout.*; nothing a client sends
	is trusted beyond "I would like to".

	PERFORMANCE: one Heartbeat connection drives every reload and item use for
	every player. No timers, no per-weapon connections.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")

local AudioConfig = require(Shared.Config.AudioConfig)
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GunBuild = require(Shared.Util.GunBuild)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local RequisitionConfig = require(Shared.Config.RequisitionConfig)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local NewcomerKit = require(script.Parent.NewcomerKit)
local Habits = require(script.Parent.Parent.Security.Habits)
local Refusal = require(script.Parent.Refusal)

--[[ How long this weapon's reload takes, with the FIELD DRILL requisition
     applied if the team bought one. The client predicts a reload against the
     same function in WeaponController — see RequisitionConfig.reloadScale — so
     the two clocks cannot disagree about what a drilled reload costs, which
     would show up as a magazine that appears late or a shot that is refused
     after the animation finished. ]]
local function reloadTimeFor(definition: any): number
	return definition.reloadTime * RequisitionConfig.reloadScale(Workspace)
end

--[[ And the same for a shotgun, which reloads a shell at a time. A drill that
     sped up every weapon except the two that reload slowest would be the drill
     failing exactly where it is worth buying. ]]
local function shellTimeFor(definition: any): number
	return definition.reloadPerShell * RequisitionConfig.reloadScale(Workspace)
end

local S = GameConfig.Survivor
local LA = Attributes.Loadout
local PICKUP = Attributes.Pickup

-- Which enum table legitimately fills each non-weapon slot. A slot that is not
-- in here holds a weapon, and WeaponConfig decides what may go in it.
local SLOT_ITEMS = table.freeze({
	[Enums.Slot.Throwable] = Enums.Throwable,
	[Enums.Slot.Health] = Enums.HealthItem,
	[Enums.Slot.Pills] = Enums.PillItem,
})

--[[ The guns that lie in the loot rooms. There is one of each and it lies nowhere else, so a gun of
     these that nobody has dropped is the one four clues led to. See InventoryService.pickup. ]]
local PRIZES: { [string]: boolean } = {}
for _, puzzle in PuzzleConfig.Puzzles do
	local weapon = puzzle.loot and puzzle.loot.weapon
	if weapon then
		PRIZES[weapon.itemId] = true
	end
end

--[[ What a survivor walks into the first chapter carrying: the pistol they can
     never lose, plus an SMG — the forgiving primary, so a new player's first
     horde is survivable while they learn what the shotgun is for. ]]
local STARTING_PRIMARY = Enums.Weapon.UMP45
local STARTING_SECONDARY = Enums.Weapon.M1911A1
--[[ And a knife, so the melee key does something on the very first spawn. A
     slot that starts empty is a control that teaches a new player it is broken.
     Mirrors LoadoutConfig.Default — these two are the same promise stated on
     both sides of the wire. ]]
local STARTING_MELEE = Enums.Weapon.Knife

--[[
	How early the first shot after a reload may be, in seconds.

	The client and the server each time a reload for themselves. The server's
	clock starts one trip late, and the first shot out of the new magazine takes
	the same trip to get here, so the two come together and a frame either way
	decided which was first. When it was the shot, it found the old magazine
	still in, spent one of the rounds left in it and cut the reload off, and a
	moment later the shooter's counter fell from 24 to 4. With the real client
	running against this file, trigger held, that was about one reload in three.
]]
local RELOAD_EARLY = 0.25

-- Reload phases. "Tail" is the pump-and-ready after the last shell goes in.
local PHASE_LOAD = "Load"
local PHASE_TAIL = "Tail"

-- Anti-spam on the intent remotes. Not balance; a client cannot be trusted to
-- send at a sane rate and every one of these touches replicated state.
local REQUEST_INTERVAL = 0.05
--[[ How far ahead of that rate they may run, in seconds: requests sent apart
     arrive together when the connection hiccups between them. Two presses of the
     swap then lost the second one, and the player was left holding the gun they
     had just swapped back from. ]]
local REQUEST_BUNCH = 0.2

-- How far in front of the survivor a dropped item lands, and how far short of a wall.
local DROP_FORWARD = 3.5
local DROP_WALL = 1
--[[ How far under their hips the floor ahead may be: down a step, and still near
     enough to pick the thing up again from where they stand. Any lower and it goes
     at their own feet, however far down those are. ]]
local DROP_DOWN = 8
local DROP_PROBE = 60
-- Where it hangs when there is no floor under them at all.
local DROP_UP = 1.5
-- Between the things somebody leaves behind (_spill).
local SPILL_APART = 2

--[[ The level, and nothing that walks on it or lies about on it: the Debris group
     meets no body, and another pickup does not collide. ProjectileService finds the
     floor under a broken bottle the same way. ]]
local dropParams = RaycastParams.new()
dropParams.FilterType = Enum.RaycastFilterType.Exclude
dropParams.IgnoreWater = true
dropParams.CollisionGroup = "Debris"
dropParams.RespectCanCollide = true

local InventoryService = {}

InventoryService.changed = Signal.new() -- (player, slot)

--[[ (player, slot, itemId, model) — fired the instant a world pickup is taken,
     while the model is still alive. Anything that owns the SPOT a pickup came
     from needs to know it went and who has it, and by the time the slot change
     lands the model has already been destroyed. ]]
InventoryService.pickedUp = Signal.new()

--[[ (player, slot, itemId) — fired when an item is SPENT, as opposed to dropped,
     swapped away or lost on death. All four end with an empty slot and a
     `changed`, and a medkit spawn point may only refill for the first: the other
     three leave the kit somewhere in the world, and restocking on those would
     quietly print medkits. ]]
InventoryService.itemConsumed = Signal.new()

--[[ (player) — fired when every slot was destroyed at once, with nothing put on
     the floor: on death (clearAll) and on the way into every new body
     (_resetForSpawn). The second is the one that is easy to miss. A round start
     respawns everybody who is still alive, so a survivor who reached the end of
     a round carrying a map medkit loses it there without dying, and a spot
     waiting on `died` would go on naming them for as long as the map stays
     loaded. ]]
InventoryService.wiped = Signal.new()

local records: { [Player]: any } = {}
local serviceTrove = Trove.new()

--[[ Every pickup dropWeapon has put on the floor that is still there. Nothing
     else owns them: they sit in Workspace rather than inside the map, so an
     unload never reached them, and no round reset knew they existed. A map
     replayed round after round kept every gun, kit and bottle anybody had ever
     swapped away, while its own spots refilled on top of them, so items
     multiplied; after a map change they floated where the old map had been.
     sweepDrops clears them when a round starts and when the map changes. ]]
local drops: { [Instance]: boolean } = {}

local function sweepDrops()
	for model in drops do
		if model.Parent then
			model:Destroy()
		end
	end
	table.clear(drops)
end

--[[ Every golden gun on the floor (Round/FindService), and `gold` on the entry of whoever has it: a
     coat of gold from the workbench says nothing about which gun is the round's. ]]
local golds: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

--[[ `exclude` is the player who has already heard this one locally. See the
     note on leaving a listener out in AudioService: the reloading player's own
     client plays every reload cue flat and immediately on the frame they press
     R, so a world emitter on their own body reaches them a round trip later as
     a flam against a sound they already heard. Everyone else still hears it
     from where it happened, which is the point of playing it at all. ]]
local function playAt(definition, part: BasePart?, exclude: Player?)
	-- Nil is a weapon whose voice leaves this cue out on purpose: silence.
	if not part or not definition then
		return
	end
	local audio = Registry.find("AudioService")
	if audio then
		audio:playOn(definition, part, exclude)
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return root and root:IsA("BasePart") and root or nil
end

--[[
	Where a dropped item goes: on the floor in front of whoever dropped it, short of
	any wall, turned the way they face. `half` is half its height, and `aside` how far to
	the right of there, for the next thing of several.

	A pickup is anchored, so it stays exactly where it is put. These used to be put
	at chest height and left there: every gun anybody swapped away hung four studs in
	the air, with its glow under it.
]]
local function dropPlace(root: BasePart, half: number, aside: number?): CFrame
	local from = root.Position
	-- Level, whatever the body is doing: `half` only lifts it clear standing upright.
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local facing = if look.Magnitude > 0.01 then look.Unit else -Vector3.zAxis
	local reach = DROP_FORWARD
	local wall = Workspace:Raycast(from, facing * reach, dropParams)
	if wall then
		reach = math.max(wall.Distance - DROP_WALL, 0)
	end
	local ahead = from + facing * reach
	if aside then
		local right = facing:Cross(Vector3.yAxis)
		local side = Workspace:Raycast(ahead, right * aside, dropParams)
		ahead += right * (if side then math.max(side.Distance - DROP_WALL, 0) else aside)
	end
	local floor = Workspace:Raycast(ahead, Vector3.new(0, -DROP_DOWN, 0), dropParams)
		or Workspace:Raycast(from, Vector3.new(0, -DROP_PROBE, 0), dropParams)
	local at = if floor then floor.Position + Vector3.new(0, half, 0) else ahead + Vector3.new(0, DROP_UP, 0)
	return CFrame.lookAt(at, at + facing)
end

--[[ The numbers of the gun in a slot, with what it has on it from the workbench worked in (GunBuild), or
     nil for an item. The entry holds the finished table, from the moment it is made (weaponEntry) or
     its build changes (setBuild): this is asked on every frame for every survivor's walk speed, and a
     magazine must not be read off one table and the reload that fills it off another. An entry without
     one is an item, or a gun with nothing on it. ]]
local function definitionOf(entry: any): any
	return entry.definition or WeaponConfig.get(entry.itemId)
end

--[[ What a slot holds for a gun. `text` is its build as a line, and one that is not of this gun is no
     build. "M4A1|" is a plain one: a line that is there and says nothing is on it. ]]
local function weaponEntry(definition: any, ammo: number, reserve: number, text: string?, tag: string?): any
	local id = definition.id
	local line = if GunBuild.names(id, text) then text else GunBuild.line(id, nil)
	return {
		itemId = id,
		ammo = ammo,
		reserve = reserve,
		build = line,
		tag = tag or "",
		definition = GunBuild.definition(id, line),
	}
end

--[[ What a slot's gun may hold: its reserve's ceiling and its magazine. A
     ceiling of 0 or less is everything a refill has no business with: melee and
     items, a gun that never had a reserve, and the pistols, whose -1 is the
     infinite-reserve marker rather than a count. ]]
local function reserveOf(entry: any): (number, number)
	local definition = definitionOf(entry)
	if not definition or definition.magSize <= 0 then
		return 0, 0
	end
	return RequisitionConfig.reserveCap(Workspace, definition.reserveMax), definition.magSize
end

-- ─── records ─────────────────────────────────────────────────────────────────

--[[ What everybody else sees of a medkit: its owner's arms, for `seconds`, or put
     back down without. Not while the same player's other hand is on a friend
     (SurvivorService writes that one, and clears it). ]]
local function setHealing(player: Player, seconds: number?)
	if seconds then
		player:SetAttribute(Attributes.Player.HealSeconds, seconds)
		player:SetAttribute(Attributes.Player.Healing, "Self")
	elseif player:GetAttribute(Attributes.Player.Healing) == "Self" then
		player:SetAttribute(Attributes.Player.Healing, "")
		player:SetAttribute(Attributes.Player.HealSeconds, 0)
	end
end

function InventoryService:_ensureRecord(player: Player)
	local record = records[player]
	if record then
		return record
	end

	record = {
		player = player,
		trove = Trove.new(),
		slots = {}, -- [Enums.Slot] = { itemId, ammo, reserve }, and a gun's build, tag, definition: weaponEntry
		activeSlot = Enums.Slot.Secondary,
		lastWeapon = nil, -- the weapon slot in hand before an item was; see _clearSlot
		reload = nil,
		use = nil,
		stashedSecondary = nil, -- what the incap pistol displaced
		restoreSlot = nil,
		requestDue = {}, -- when the next request of each kind is due; see _throttled
		warnedThrow = false,
		pub = {},
	}
	records[player] = record

	--[[
		── YOU COME BACK WITH YOUR LOADOUT, NOT WITH WHAT KILLED YOU ───────────
		This used to re-give the loadout only when `record.slots` was EMPTY, and
		nothing anywhere emptied it. Death does not clear this record; no death
		handler exists. So the table a player respawned with was the one they died
		holding: the floor weapon they picked up in the last room, the magazine
		with three rounds left in it, the medkit they had already used, the
		reload that was half finished, and the pistol the incap swap had stashed.

		Every one of those came back with them and their actual loadout did not.

		Now a respawn rebuilds from LoadoutService:getSpawnLoadout, which reads
		the player's ACTIVE loadout at the moment they come back. That is both
		halves of what this needed to do: the default is the kit they started the
		round with, and a player who switches loadouts while waiting in a closet
		comes back with the one they switched to.

		The first spawn takes the same path — it always did, because slots were
		empty then — so there is now one way into a body and not two.
	]]
	record.trove:connect(player.CharacterAdded, function()
		self:_resetForSpawn(record)
		self:giveStartingLoadout(player)
		-- And something to heal with, in somebody's first rounds.
		NewcomerKit.give(player)
	end)

	self:_publish(record)
	return record
end

--[[
	Everything about the last life, forgotten.

	Called on the way INTO a body rather than on the way out of one, and
	deliberately: a death is not the only way a character ends, the server does
	not always get told about the ones that are, and a reset that runs on spawn
	cannot be missed by any of them.

	The slots are announced empty before they are refilled, so a client whose
	mirror still holds the throwable and the medkit from the last life is told
	they are gone. Without that the HUD keeps drawing a molotov the server has
	no record of, and pressing it does nothing at all.
]]
function InventoryService:_resetForSpawn(record)
	for _, slot in Enums.Slot do
		if record.slots[slot] then
			record.slots[slot] = nil
			self:_announce(record, slot)
		end
	end

	--[[ The session state that outlived the body with it. `stashedSecondary` and
	     `restoreSlot` are the incap pistol's bookkeeping and would otherwise
	     restore a weapon from a life that has ended; `reload` and `use` are
	     half-finished actions whose timers no longer have anything to finish. ]]
	record.activeSlot = Enums.Slot.Secondary
	record.lastWeapon = nil
	record.reload = nil
	record.use = nil
	setHealing(record.player)
	record.stashedSecondary = nil
	record.restoreSlot = nil
	table.clear(record.requestDue)

	self:_publish(record)
	self.wiped:fire(record.player)
end

function InventoryService:_destroyRecord(player: Player)
	local record = records[player]
	if not record then
		return
	end
	record.trove:destroy()
	records[player] = nil
end

--[[ Rate limit for one kind of client request. ]]
function InventoryService:_throttled(record, key: string): boolean
	local now = os.clock()
	local due = record.requestDue[key] or 0
	if now < due - REQUEST_BUNCH then
		return true
	end
	record.requestDue[key] = math.max(due, now) + REQUEST_INTERVAL
	return false
end

-- ─── attribute mirror ────────────────────────────────────────────────────────

local function setAttribute(record, key: string, name: string, value: any)
	if record.pub[key] == value then
		return
	end
	record.pub[key] = value
	record.player:SetAttribute(name, value)
end

--[[
	Mirrors the loadout into Attributes.Loadout.*, which is the only thing the
	ammo counter reads. Note there is no SecondaryReserve field in the contract,
	and there should not be: a secondary is a pistol, and every pistol in this
	game has infinite reserve. Melee has neither field for the same reason in
	reverse — it has no ammo at all.

	What is on a gun goes out BEFORE the gun does. Whoever hears of the id asks for the
	build in the same breath, and with the two the other way round the shooter's hands
	came up with the plain gun, dropped it and drew it again with its parts.
]]
function InventoryService:_publish(record)
	local slots = record.slots

	local primary = slots[Enums.Slot.Primary]
	setAttribute(record, "pbuild", LA.PrimaryBuild, primary and primary.build or "")
	setAttribute(record, "ptag", LA.PrimaryTag, primary and primary.tag or "")
	setAttribute(record, "pid", LA.PrimaryId, primary and primary.itemId or "")
	setAttribute(record, "pammo", LA.PrimaryAmmo, primary and primary.ammo or 0)
	setAttribute(record, "pres", LA.PrimaryReserve, primary and primary.reserve or 0)

	local secondary = slots[Enums.Slot.Secondary]
	setAttribute(record, "sbuild", LA.SecondaryBuild, secondary and secondary.build or "")
	setAttribute(record, "stag", LA.SecondaryTag, secondary and secondary.tag or "")
	setAttribute(record, "sid", LA.SecondaryId, secondary and secondary.itemId or "")
	setAttribute(record, "sammo", LA.SecondaryAmmo, secondary and secondary.ammo or 0)
	setAttribute(record, "sres", LA.SecondaryReserve, secondary and secondary.reserve or 0)

	--[[ No ammo counterpart, and there will not be one. A melee never runs out,
	     which is most of why it is worth a slot of its own. ]]
	local melee = slots[Enums.Slot.Melee]
	setAttribute(record, "mid", LA.MeleeId, melee and melee.itemId or "")

	local throwable = slots[Enums.Slot.Throwable]
	setAttribute(record, "tid", LA.ThrowableId, throwable and throwable.itemId or "")

	local health = slots[Enums.Slot.Health]
	setAttribute(record, "hid", LA.HealthItemId, health and health.itemId or "")

	local pills = slots[Enums.Slot.Pills]
	setAttribute(record, "kid", LA.PillItemId, pills and pills.itemId or "")

	setAttribute(record, "active", LA.ActiveSlot, record.activeSlot)
	setAttribute(record, "reloading", LA.IsReloading, record.reload ~= nil)
end

--[[ Announces a discrete slot change. Ammo counts ride the attributes instead —
     a remote per round fired would be the single noisiest thing in the game. ]]
function InventoryService:_announce(record, slot: string)
	local entry = record.slots[slot]
	Remotes.Event.InventoryChanged:FireClient(record.player, {
		slot = slot,
		itemId = entry and entry.itemId or "",
		ammo = entry and entry.ammo or 0,
		reserve = entry and entry.reserve or 0,
	})
	self.changed:fire(record.player, slot)
end

-- ─── public API ──────────────────────────────────────────────────────────────

--[[ The live loadout table. Read it; do not mutate it — every writer in this
     file also publishes attributes, and a silent edit desynchronises the HUD. ]]
function InventoryService:getLoadout(player: Player)
	return self:_ensureRecord(player).slots
end

function InventoryService:getItem(player: Player, slot: string): string?
	local record = records[player]
	local entry = record and record.slots[slot]
	return entry and entry.itemId or nil
end

function InventoryService:hasItem(player: Player, slot: string, itemId: string): boolean
	return self:getItem(player, slot) == itemId
end

function InventoryService:isReloading(player: Player): boolean
	local record = records[player]
	return record ~= nil and record.reload ~= nil
end

--[[
	Puts a weapon in the slot its definition names. `ammo` and `reserve` are for
	transferring a part-used gun from a pickup; left out, the weapon arrives full.
	A reserve of -1 stays -1: that is the infinite-reserve marker, not a count.

	`text` and `tag` are what is on it and what it is called. Left out, it is the gun as
	the factory made it, which is what a map, the Director and a loot room hand out; only
	a player's own (giveStartingLoadout) and one somebody dropped (pickup) come with any.
]]
function InventoryService:giveWeapon(
	player: Player,
	weaponId: string,
	ammo: number?,
	reserve: number?,
	text: string?,
	tag: string?
): boolean
	local base = WeaponConfig.get(weaponId)
	if not base then
		return false
	end

	local record = self:_ensureRecord(player)
	local slot = base.slot
	local entry = weaponEntry(base, 0, 0, text, tag)
	local definition = definitionOf(entry)
	local magazine = math.clamp(ammo or definition.magSize, 0, math.max(definition.magSize, 0))
	local cap = RequisitionConfig.reserveCap(Workspace, definition.reserveMax)
	local spare = reserve or cap
	if cap >= 0 then
		spare = math.clamp(spare, 0, cap)
	else
		spare = -1
	end

	entry.ammo = magazine
	entry.reserve = spare
	record.slots[slot] = entry
	if record.reload and record.reload.slot == slot then
		self:_endReload(record)
	end

	self:_publish(record)
	self:_announce(record, slot)
	return true
end

--[[
	Puts a build on the gun that is in a slot, with the rounds that are in it.

	No round is ever made here. A magazine that got larger holds what it held, and out of
	one that got smaller what does not fit any more goes back to the spare rounds: with
	endless ones there is nothing to put back. A reload that was running was for the other
	magazine and is over; new paint or a new name disturbs nothing.

	The golden gun of a round is nobody's own: whoever changes theirs of that kind at the workbench finds the
	change on theirs, in the next round, and this one stays gold.
]]
function InventoryService:setBuild(player: Player, slot: string, text: string?, tag: string?): boolean
	local record = records[player]
	local entry = record and record.slots[slot]
	local definition = entry and definitionOf(entry)
	if not definition or entry.gold then
		return false
	end
	local new = weaponEntry(definition, entry.ammo, entry.reserve, text, tag)
	if new.build == entry.build and new.tag == entry.tag then
		return true
	end
	if definitionOf(new) ~= definition then
		local over = new.ammo - definitionOf(new).magSize
		if over > 0 then
			new.ammo -= over
			if new.reserve >= 0 then
				new.reserve += over
			end
			--[[ The horde takes a count that went down for a shot (InfectedService). This one is
			     told before it hears of it, and has nothing to compare then. ]]
			local infected = Registry.find("InfectedService")
			if infected and typeof(infected.noteAmmo) == "function" then
				infected:noteAmmo(
					player,
					if slot == Enums.Slot.Primary then LA.PrimaryAmmo else LA.SecondaryAmmo,
					new.ammo
				)
			end
		end
		if record.reload and record.reload.slot == slot then
			record.reload = nil
		end
	end
	record.slots[slot] = new
	self:_publish(record)
	-- For the gun on their back and in their hands. Nothing was picked up, so no remote says it was.
	self.changed:fire(player, slot)
	return true
end

--[[
	The gun in a slot, full: magazine and spare rounds to what this one holds, with what is on
	it, and nothing else about it touched. What a breather does for a team.

	Every sidearm too, whose spare rounds have no end and which refillReserve leaves alone for
	that. Not a gun that never had any (reserveMax 0): one vault, one tank.
]]
function InventoryService:restock(player: Player, slot: string): boolean
	local record = records[player]
	local entry = record and record.slots[slot]
	local definition = entry and definitionOf(entry)
	if not definition or definition.reserveMax == 0 then
		return false
	end
	entry.ammo = math.max(definition.magSize, 0)
	local cap = RequisitionConfig.reserveCap(Workspace, definition.reserveMax)
	entry.reserve = if cap >= 0 then cap else -1
	if record.reload and record.reload.slot == slot then
		record.reload = nil
	end
	self:_publish(record)
	self:_announce(record, slot)
	return true
end

-- The numbers of the gun in a slot with what is on it, or nil for an empty one and for an item.
function InventoryService:getDefinition(player: Player, slot: string): any
	local record = records[player]
	local entry = record and record.slots[slot]
	return if entry then definitionOf(entry) else nil
end

--[[ Puts a non-weapon item in a slot, validating that the item actually belongs
     there. Weapon ids are forwarded to giveWeapon so callers have one door. ]]
function InventoryService:giveItem(player: Player, slot: string, itemId: string): boolean
	if typeof(slot) ~= "string" or typeof(itemId) ~= "string" then
		return false
	end
	if WeaponConfig.get(itemId) then
		return self:giveWeapon(player, itemId)
	end

	local allowed = SLOT_ITEMS[slot]
	if not allowed or allowed[itemId] == nil then
		return false
	end

	local record = self:_ensureRecord(player)
	record.slots[slot] = { itemId = itemId, ammo = 0, reserve = 0 }
	self:_publish(record)
	self:_announce(record, slot)
	return true
end

--[[
	What a survivor spawns holding.

	Asks LoadoutService, which reads the player's saved active loadout out of
	their profile. The constants above are the fallback and stay the fallback:
	a profile that has not loaded, a service that is not registered, or a
	loadout that sanitised to nothing all end here holding the same UMP-45 and
	M1911 the game has always started people with.

	Each comes with what its owner has put on it at the workbench (GunsmithService), as it is
	at this moment: a part fitted while they were dead is on the gun they come back with.

	The primary is granted LAST, which is not arbitrary — `setActiveSlot` below
	selects it, and granting in this order means the last thing to touch the
	inventory is the thing the player will be looking at.
]]
function InventoryService:giveStartingLoadout(player: Player)
	local primary, secondary = STARTING_PRIMARY, STARTING_SECONDARY
	local melee = STARTING_MELEE

	local loadouts = Registry.find("LoadoutService")
	if loadouts and typeof(loadouts.getSpawnLoadout) == "function" then
		local ok, chosen = pcall(loadouts.getSpawnLoadout, loadouts, player)
		if ok and typeof(chosen) == "table" then
			primary = chosen[Enums.Slot.Primary] or primary
			secondary = chosen[Enums.Slot.Secondary] or secondary
			melee = chosen[Enums.Slot.Melee] or melee
		end
	end

	local gunsmith = Registry.find("GunsmithService")
	local function own(weaponId: string)
		local text, tag
		if gunsmith and typeof(gunsmith.getBuild) == "function" then
			-- Whatever goes wrong at the bench, nobody spawns without a gun.
			local ok, line, name = pcall(gunsmith.getBuild, gunsmith, player, weaponId)
			if ok then
				text, tag = line, name
			end
		end
		self:giveWeapon(player, weaponId, nil, nil, text, tag)
	end

	self:giveWeapon(player, melee)
	own(secondary)
	own(primary)
	self:setActiveSlot(player, Enums.Slot.Primary)
end

function InventoryService:getActiveWeapon(player: Player): (string?, any)
	local record = records[player]
	if not record then
		return nil, nil
	end
	local entry = record.slots[record.activeSlot]
	if not entry then
		return nil, nil
	end
	local definition = definitionOf(entry)
	if not definition then
		return nil, nil
	end
	return entry.itemId, definition
end

--[[ Switching stows whatever was happening: a half-finished reload does not
     survive a slot change, and neither does a half-applied medkit. ]]
function InventoryService:setActiveSlot(player: Player, slot: string): boolean
	if typeof(slot) ~= "string" or Enums.Slot[slot] == nil then
		return false
	end

	local record = self:_ensureRecord(player)
	if not record.slots[slot] then
		return false
	end

	-- On the floor you hold the incap weapon. That is the whole of your options.
	local survivors = Registry.find("SurvivorService")
	if survivors and survivors:isIncapacitated(player) then
		return false
	end

	if record.activeSlot == slot then
		return true
	end

	self:_endReload(record)
	self:cancelUse(player)
	if not SLOT_ITEMS[record.activeSlot] then
		record.lastWeapon = record.activeSlot
	end
	record.activeSlot = slot
	self:_publish(record)
	self:_announce(record, slot)
	return true
end

--[[
	Spends rounds from the magazine of the active weapon. Called by
	BallisticsService for every trigger pull — and, critically, it is also the
	signal that the player fired, which is what interrupts a shell reload.
]]
function InventoryService:consumeAmmo(player: Player, count: number): boolean
	local record = records[player]
	if not record then
		return false
	end
	local entry = record.slots[record.activeSlot]
	if not entry then
		return false
	end
	local definition = definitionOf(entry)
	if not definition then
		return false
	end

	-- Melee has no magazine and never runs dry; nothing to spend, nothing to cut.
	if definition.magSize <= 0 then
		return true
	end

	local rounds = math.max(math.floor(tonumber(count) or 1), 1)

	--[[ The first shot of a new magazine, here before the magazine is: put it in
	     first (RELOAD_EARLY). A gun that loads shell by shell needs the shell
	     only when it is empty; with one already in, this shot cuts the reload
	     short on purpose, below. ]]
	local reload = record.reload
	if
		reload
		and reload.phase == PHASE_LOAD
		and reload.slot == record.activeSlot
		and reload.weaponId == entry.itemId
	then
		if not reload.perShell then
			if reload.timer >= reloadTimeFor(definition) - RELOAD_EARLY then
				self:_loadMagazine(record, entry, definition)
				self:_endReload(record)
			end
		elseif entry.ammo < rounds and reload.timer >= shellTimeFor(definition) - RELOAD_EARLY then
			self:_loadShell(record, entry, definition)
		end
	end

	if entry.ammo < rounds then
		return false
	end
	entry.ammo -= rounds

	-- Firing keeps the shells already loaded and drops the rest of the reload.
	if record.reload then
		self:_endReload(record)
	end
	self:cancelUse(player)

	self:_publish(record)
	return true
end

--[[ Starts a reload if one would do anything. Returns false rather than warning:
     the client asks optimistically every time the player taps R. ]]
function InventoryService:beginReload(player: Player): boolean
	local record = records[player]
	if not record or record.reload then
		return false
	end
	local slot = record.activeSlot
	local entry = record.slots[slot]
	if not entry then
		return false
	end
	local definition = definitionOf(entry)
	if not definition or definition.magSize <= 0 then
		return false
	end
	if entry.ammo >= definition.magSize or entry.reserve == 0 then
		return false
	end

	self:cancelUse(player)
	record.reload = {
		slot = slot,
		weaponId = entry.itemId,
		perShell = definition.reloadPerShell > 0,
		phase = PHASE_LOAD,
		timer = 0,
	}
	self:_publish(record)
	--[[ Through the weapon's own voice, as the shooter's client already does.
	     Read straight from the shared bank, teammates heard a magazine drop out
	     of a Tesla rifle and a pump rack on a flare pistol. ]]
	playAt(AudioConfig.weaponCue(entry.itemId, "MagOut"), rootOf(player), player)
	return true
end

--[[
	Uses whatever is in a slot.

	Medkits run on a clock (and heal a share of what is MISSING, so the kit is
	worth most to whoever is worst off). Pills and adrenaline are instant, because
	the config gives them no use time and the panic of swallowing pills mid-horde
	is the point. A defibrillator needs a body, so it goes through BeginInteract
	rather than through here.
]]
function InventoryService:useItem(player: Player, slot: string): boolean
	if typeof(slot) ~= "string" or Enums.Slot[slot] == nil then
		return false
	end
	--[[ "and other stuff" — a medkit, a pill or a pipe bomb used out of the body
	     you are not driving is the same free action a shot would be. See
	     MeleeService for the whole of the reasoning. ]]
	if player:GetAttribute(Attributes.Player.IsWalrus) == true then
		return false
	end
	-- Nor from a turret seat, or while pinned or hanging: the same states
	-- every other action path refuses, so the use key cannot spend pills there.
	if player:GetAttribute(Attributes.Player.ManningTurret) == true then
		return false
	end
	do
		local survivors = Registry.find("SurvivorService")
		local current = if survivors and typeof(survivors.getState) == "function"
			then survivors:getState(player)
			else nil
		if current == Enums.SurvivorState.Pinned or current == Enums.SurvivorState.LedgeHanging then
			return false
		end
	end

	local record = records[player]
	if not record then
		return false
	end
	local entry = record.slots[slot]
	if not entry then
		return false
	end

	local survivors = Registry.find("SurvivorService")
	if survivors and not survivors:isAlive(player) then
		return false
	end
	if survivors and survivors:isIncapacitated(player) then
		return false
	end

	if slot == Enums.Slot.Pills then
		if not survivors or not survivors:applyPills(player, entry.itemId) then
			return false
		end
		self:_clearSlot(record, slot)
		self.itemConsumed:fire(player, slot, entry.itemId)
		return true
	end

	if slot == Enums.Slot.Health then
		if entry.itemId == Enums.HealthItem.Defibrillator then
			-- Nothing to point it at from here; the target picks the interaction.
			Refusal.say(player, "STAND OVER A FALLEN FRIEND AND HOLD USE")
			return false
		end
		--[[ Named rather than assumed. The medkit used to be whatever was left
		     after the defibrillator, so a third health item added to the enum
		     would have quietly become a medkit that heals its user — the same
		     shape of bug the throwables had, where every unnamed kind fell
		     through to one particular item and looked wired up while being the
		     wrong one. scripts/items.py fails the build on a health item this
		     function never names. ]]
		if entry.itemId ~= Enums.HealthItem.Medkit then
			return false
		end
		if record.use or player:GetAttribute(Attributes.Player.Healing) == "Friend" then
			return false
		end
		--[[ Refused before the five-second channel, not after it: at full
		     health with a clean ledger the kit would heal nothing. ]]
		if survivors and not survivors:wantsMedkit(player) then
			Remotes.Event.Notice:FireClient(
				player,
				{ text = "ALREADY AT FULL HEALTH", tone = "Warn", no = true }
			)
			return false
		end
		local multiplier = survivors and survivors:getUseSpeedMultiplier(player) or 1
		local duration = S.MedkitUseTime / multiplier
		self:_endReload(record)
		record.use = { slot = slot, itemId = entry.itemId, elapsed = 0, duration = duration }
		setHealing(player, duration)
		Remotes.Event.InteractPromptChanged:FireClient(player, {
			visible = true,
			verb = "Healing",
			subject = "",
			duration = duration,
		})
		return true
	end

	if slot == Enums.Slot.Throwable then
		-- Pressing the throwable key equips it; the throw itself is a separate
		-- intent (Remotes.Event.ThrowItem) owned by whatever handles projectiles.
		if record.activeSlot ~= slot then
			return self:setActiveSlot(player, slot)
		end
		local projectiles = Registry.find("ProjectileService")
		if not projectiles then
			if not record.warnedThrow then
				record.warnedThrow = true
				warn("[InventoryService] no ProjectileService registered; throwable not consumed")
			end
			return false
		end
		--[[ throw() spends the item itself, through consumeSlot, which clears the
		     slot and fires itemConsumed. Doing either again here was harmless
		     only by luck: the second clear is a no-op and the second signal found
		     a spawn point whose carrier had already been let go. It became a
		     duplicate the moment consumeSlot learned to announce a spend — before
		     that this was the ONLY fire on the path and had to be here. ]]
		return projectiles:throw(player, entry.itemId)
	end

	-- Primary and secondary are fired, not used.
	return false
end

--[[ Removes a specific item from a slot. Used by the interaction code when a
     medkit or defib is spent on somebody else. ]]
function InventoryService:consumeSlot(player: Player, slot: string, expectedItemId: string?): boolean
	local record = records[player]
	local entry = record and record.slots[slot]
	if not entry then
		return false
	end
	if expectedItemId and entry.itemId ~= expectedItemId then
		return false
	end
	local itemId = entry.itemId
	self:_clearSlot(record, slot)
	--[[
		It ANNOUNCES, and for a long time it did not.

		`itemConsumed` means one specific thing — the item is gone from the world
		rather than merely out of this slot — and MapItemService listens to it and
		to nothing else, deliberately: dropping, swapping and dying all empty a
		slot too, and refilling on those would print items into the map behind a
		team that hoards. That is why _clearSlot is silent and dropItem stays
		silent with it.

		But every caller of THIS function is a genuine spend, and there are three:
		a thrown molotov or pipe bomb, a medkit spent on a teammate, and a
		defibrillator spent reviving one. All three destroyed the item and told
		nobody, so all three left their map spawn point holding a carrier that
		would never consume, never drop and never disconnect — dead for the rest
		of the round, one fewer medkit in the level every time somebody healed a
		friend rather than themselves.

		Healing YOURSELF always worked, which is what hid it: that path goes
		through the use timer and fires the signal at the end. The two things a
		medkit is for behaved differently and only one of them was right.

		Throwing was the same story with a smaller audience until the trigger
		learned to throw — the remote path comes through here, so what used to
		affect players who had found the G key now affects everybody.
	]]
	self.itemConsumed:fire(player, slot, itemId)
	return true
end

--[[ Cancels a medkit that is partway through. Costs the player the time, never
     the kit — a heal interrupted by a Hunter has already punished them enough. ]]
function InventoryService:cancelUse(player: Player)
	local record = records[player]
	if not record or not record.use then
		return
	end
	record.use = nil
	setHealing(player)
	-- Named, because this player may be holding USE on somebody meanwhile (PromptController).
	Remotes.Event.InteractPromptChanged:FireClient(player, { visible = false, verb = "Healing" })
end

--[[
	Drops a slot on the floor as a pickup, carrying its remaining ammo with it, and
	what is on it: whoever picks it up has the parts, the paint and the name.
	This is what makes an ammo-starved primary a real decision instead of a chore:
	the gun you put down is still the gun somebody else finds.
]]
--[[
	Tops a survivor back up from an ammo crate.

	Returns how many NEW rounds it gave, and gives NOTHING when there is no room
	for one — which is what lets AmmoCrateService refuse to spend a crate on a
	player who is already full. Walking into a resupply at full ammo and burning
	it for nothing would be a genuinely infuriating way to lose one.

	The magazine is filled out of the crate, not out of the player's own reserve.
	It used to be the reserve's rounds that went in, after the reserve had been
	topped up: a full reserve and a magazine five short spent the whole crate on
	moving five rounds the player already had, with RESUPPLIED +5 ROUNDS on the
	screen, and a gun that had run dry walked away a magazine short of full.

	Infinite-reserve secondaries are skipped for the same reason: a pistol can
	never be topped up, so it must never count toward "this crate did something".
	So is a gun that never had a reserve (the Tesla Rifle): what is in it is all
	it ever gets.
]]
function InventoryService:refillReserve(player: Player, fraction: number, alsoMagazine: boolean): number
	local record = records[player]
	if not record then
		return 0
	end

	local given = 0
	local share = math.clamp(fraction or 1, 0, 1)

	for slot, entry in record.slots do
		local cap, magSize = reserveOf(entry)
		if cap <= 0 then
			continue
		end

		local missing = if alsoMagazine then magSize - entry.ammo else 0
		local most = math.floor(cap * share + 0.5) + (if alsoMagazine then magSize else 0)
		local amount = math.min(cap - entry.reserve + missing, most)
		if amount <= 0 then
			continue
		end

		local loaded = math.min(missing, entry.reserve + amount)
		entry.ammo += loaded
		entry.reserve += amount - loaded
		given += amount

		--[[ A reload in the middle of this has nothing left to do. Left to run, it
		     kept the gun out of action for the rest of its time, with a full
		     magazine in it. The publish below tells the client it is over. ]]
		if record.reload and record.reload.slot == slot and entry.ammo >= magSize then
			record.reload = nil
		end
		self:_announce(record, slot)
	end

	if given > 0 then
		self:_publish(record)
	end
	return given
end

--[[ How short of ammunition somebody is: the share of its reserve that is gone,
     for whichever of their guns has lost the most. 0 is full, or no gun that
     could ever be topped up; 1 is a gun with nothing spare. AmmoCrateService
     asks this to decide who a crate is for. ]]
function InventoryService:ammoNeed(player: Player): number
	local record = records[player]
	local need = 0
	for _, entry in if record then record.slots else {} do
		local cap = reserveOf(entry)
		if cap > 0 then
			need = math.max(need, (cap - entry.reserve) / cap)
		end
	end
	return need
end

function InventoryService:dropWeapon(player: Player, slot: string, aside: number?): Model?
	local record = records[player]
	local entry = record and record.slots[slot]
	if not entry then
		return nil
	end

	--[[ Wally is not a generic pickup. However he leaves the slot — set down,
	     swapped for a pipe bomb off the floor, dropped by a carrier going down —
	     WallyService builds his floor model, so he stays the one tracked Wally
	     the horde can find and the round can count. Nil from it means "not
	     yours to drop", and the slot is cleared all the same: a stale Wally
	     left in a slot is worse than none. ]]
	if entry.itemId == Enums.Throwable.Wally then
		local wally = Registry.find("WallyService")
		local released: Model? = nil
		if wally and typeof(wally.releaseFromSlot) == "function" then
			local ok, result = pcall(wally.releaseFromSlot, wally, player)
			if ok and typeof(result) == "Instance" and result:IsA("Model") then
				released = result
			end
		end
		self:_clearSlot(record, slot)
		return released
	end

	local model = Registry.get("PlaceholderFactory"):buildPickup(slot, entry.itemId, entry.build, entry.tag)
	if not model then
		return nil
	end

	Attributes.markPickup(model, slot, entry.itemId)
	model:SetAttribute(PICKUP.Ammo, entry.ammo)
	model:SetAttribute(PICKUP.Reserve, entry.reserve)
	if entry.build and entry.build ~= GunBuild.line(entry.itemId, nil) then
		model:SetAttribute(PICKUP.Build, entry.build)
	end
	if entry.tag and entry.tag ~= "" then
		model:SetAttribute(PICKUP.Tag, entry.tag)
	end

	local root = rootOf(player)
	if root then
		-- Its pivot is the middle of its box (PlaceholderFactory.finishPickup).
		local _, size = model:GetBoundingBox()
		model:PivotTo(dropPlace(root, size.Y * 0.5, aside))
	end
	model.Parent = Workspace
	drops[model] = true
	if entry.gold then
		golds[model] = true
	end

	self:_clearSlot(record, slot)
	return model
end

--[[ Takes an item out of a slot silently: no pickup on the floor, no
     itemConsumed. For WallyService putting a round's Wally away at its end,
     which is neither a use nor a drop. Only when the slot holds `expectedItemId`. ]]
function InventoryService:removeItem(player: Player, slot: string, expectedItemId: string): boolean
	local record = records[player]
	local entry = record and record.slots[slot]
	if not entry or entry.itemId ~= expectedItemId then
		return false
	end
	self:_clearSlot(record, slot)
	return true
end

--[[ Takes a pickup off the floor. Picking up into an occupied slot drops the old
     one where the new one was, so nothing is ever silently destroyed — and when
     the drop cannot be built, the pickup is refused rather than the promise
     being broken. See the note inside. ]]
function InventoryService:pickup(player: Player, model: Instance): boolean
	if typeof(model) ~= "Instance" or model.Parent == nil then
		return false
	end
	local slot = model:GetAttribute(PICKUP.Slot)
	local itemId = model:GetAttribute(PICKUP.ItemId)
	if typeof(slot) ~= "string" or typeof(itemId) ~= "string" or Enums.Slot[slot] == nil then
		return false
	end

	local record = self:_ensureRecord(player)
	local existing = record.slots[slot]
	local granted: boolean
	--[[ A loot room's gun comes up into the hands: whoever went through four clues for it wants to
	     hold it, and was left holding a pistol. Never over something they are in the middle of, and
	     any other gun off the floor still goes to its slot and no further. Asked before the old
	     gun is dropped, which would end a reload of it. So does the golden one (Round/FindService). ]]
	local comesUp = (PRIZES[itemId] == true or model:GetAttribute(PICKUP.Gold) == true)
		and not drops[model]
		and not record.reload
		and not record.use
		and (player:GetAttribute(Attributes.Player.Healing) or "") == ""

	--[[
		The old one goes on the floor BEFORE the new one is granted, and the
		answer to whether that worked is not thrown away.

		dropWeapon returns nil, and leaves the slot untouched, when
		PlaceholderFactory cannot build a pickup model for what is in it. That is
		not hypothetical: the medkit is documented to build nothing on a map that
		places no medkits, where every other item falls through to a built-in
		model. The slot then still held the kit, giveItem overwrote it, and the
		kit was destroyed — silently, in the one function whose own comment
		promises that "nothing is ever silently destroyed".

		So a failed drop REFUSES THE PICKUP. The player keeps what they had, the
		thing on the floor stays on the floor, and they can try again after
		dropping deliberately. Losing a medkit you were carrying because you
		brushed past a defibrillator is far worse than a pickup that does not
		take, and unlike the pickup it is not something the player can see happen
		or undo.
	]]
	if existing and not self:dropWeapon(player, slot) then
		Refusal.say(player, "NO ROOM TO PUT DOWN WHAT YOU HOLD")
		return false
	end

	if WeaponConfig.get(itemId) then
		local ammo = tonumber(model:GetAttribute(PICKUP.Ammo))
		local reserve = tonumber(model:GetAttribute(PICKUP.Reserve))
		local text = model:GetAttribute(PICKUP.Build)
		local tag = model:GetAttribute(PICKUP.Tag)
		granted = self:giveWeapon(
			player,
			itemId,
			ammo,
			reserve,
			if typeof(text) == "string" then text else nil,
			if typeof(tag) == "string" then tag else nil
		)
	else
		granted = self:giveItem(player, slot, itemId)
	end

	if not granted then
		return false
	end
	if golds[model] or model:GetAttribute(PICKUP.Gold) == true then
		record.slots[slot].gold = true
	end

	-- Before the Destroy, not after: a listener that wants to know where this
	-- came from has to be able to read the model.
	self.pickedUp:fire(player, slot, itemId, model)

	drops[model] = nil
	model:Destroy()
	playAt(AudioConfig.UI.Pickup, rootOf(player))
	if comesUp then
		-- (It says no by itself to somebody who is down.)
		self:setActiveSlot(player, slot)
	end
	return true
end

--[[
	Called by SurvivorService when a survivor goes down or stands up. A downed
	survivor holds GameConfig.Survivor.IncapWeapon and cannot switch away from
	it — the pistol from the floor is the whole of their contribution, and a
	machete would not be.
]]
function InventoryService:setIncapacitated(player: Player, downed: boolean)
	local record = records[player]
	if not record then
		return
	end

	if downed then
		self:_endReload(record)
		self:cancelUse(player)
		record.restoreSlot = record.activeSlot

		--[[ A downed survivor fires a pistol and nothing else: their own, when
		     the secondary is one (WeaponConfig.firesWhileDowned), otherwise the
		     incap pistol, with the real secondary stashed until they stand. A
		     sawn-off or a launcher used to stay in the hand and simply never
		     fire. An empty secondary is still possible — a loadout that
		     sanitised to nothing, or a weapon whose model failed to build — and
		     on the floor with no gun at all is the one state this must not leave
		     anybody in. The one lent is plain; their own waits as it was, with
		     everything that is on it. ]]
		local secondary = record.slots[Enums.Slot.Secondary]
		local definition = secondary and definitionOf(secondary)
		if not WeaponConfig.firesWhileDowned(definition) then
			local incap = WeaponConfig.get(S.IncapWeapon)
			if incap then
				record.stashedSecondary = secondary
				record.slots[Enums.Slot.Secondary] = weaponEntry(incap, incap.magSize, incap.reserveMax)
			end
		end
		record.activeSlot = Enums.Slot.Secondary
	else
		if record.stashedSecondary then
			record.slots[Enums.Slot.Secondary] = record.stashedSecondary
			record.stashedSecondary = nil
		end
		if record.restoreSlot and record.slots[record.restoreSlot] then
			record.activeSlot = record.restoreSlot
		end
		record.restoreSlot = nil
	end

	self:_publish(record)
	self:_announce(record, Enums.Slot.Secondary)
end

--[[ Everything goes when you do. Coming back from a defib or a closet means
     starting again with the basics, which is what makes a death cost something
     beyond the thirty seconds it took to revive you. ]]
function InventoryService:clearAll(player: Player)
	local record = records[player]
	if not record then
		return
	end
	self:_endReload(record)
	self:cancelUse(player)
	record.stashedSecondary = nil
	record.restoreSlot = nil
	record.lastWeapon = nil
	for slot in Enums.Slot do
		if record.slots[slot] then
			record.slots[slot] = nil
			self:_announce(record, slot)
		end
	end
	record.activeSlot = Enums.Slot.Secondary
	self:_publish(record)
	self.wiped:fire(player)
end

--[[ What somebody who has fallen in EVERY MAN FOR THEMSELVES leaves for whoever wants it:
     the last three slots, side by side. Their guns come back with them. Nothing from a body
     that fell off the map, where nobody could reach it. ]]
function InventoryService:_spill(player: Player)
	local record = records[player]
	local root = rootOf(player)
	if not record or not root then
		return
	end
	if not Workspace:Raycast(root.Position, Vector3.new(0, -DROP_PROBE, 0), dropParams) then
		return
	end
	local count = 0
	for _, slot in { Enums.Slot.Throwable, Enums.Slot.Health, Enums.Slot.Pills } do
		if record.slots[slot] and self:dropWeapon(player, slot, count * SPILL_APART) then
			count += 1
		end
	end
end

--[[ The golden gun of a Classic round stays in the round. It went with the first who died with it, or
     closed the game, and nobody else had anything of it. Where there is no floor under
     them (a pit, or a body that has left the map) FindService puts it where it was found. ]]
function InventoryService:leaveGold(player: Player)
	local record = records[player]
	local finds = Registry.find("FindService")
	if not record or not finds or not finds:stays() then
		return
	end
	for slot, entry in table.clone(record.slots) do
		if entry.gold then
			local root = rootOf(player)
			local floor = root
				and Workspace:Raycast(root.Position, Vector3.new(0, -DROP_PROBE, 0), dropParams)
			local model = self:dropWeapon(player, slot)
			if model then
				finds:left(player, model, not floor)
			end
		end
	end
end

-- ─── internals ───────────────────────────────────────────────────────────────

function InventoryService:_clearSlot(record, slot: string)
	if not record.slots[slot] then
		return
	end
	record.slots[slot] = nil
	if record.reload and record.reload.slot == slot then
		self:_endReload(record)
	end
	if record.activeSlot == slot then
		--[[ A spent item gives back the weapon it was drawn over. It gave the
		     sidearm, whatever that had been, and on a phone and a controller an
		     item has to be selected to be used at all: every bomb, pill and
		     medkit ended with a pistol out and a reach for the rifle. Only for an
		     item: a gun put down for the one on the floor says nothing about
		     what came before it. ]]
		local fallback = if SLOT_ITEMS[slot]
				and record.lastWeapon
				and record.slots[record.lastWeapon]
			then record.lastWeapon
			else nil
		-- Never leave a survivor holding an empty hand: fall back to the pistol
		-- slot, then to anything at all.
		if not fallback and record.slots[Enums.Slot.Secondary] then
			fallback = Enums.Slot.Secondary
		end
		if not fallback then
			for candidate in Enums.Slot do
				if record.slots[candidate] then
					fallback = candidate
					break
				end
			end
		end
		record.activeSlot = fallback or Enums.Slot.Secondary
	end
	self:_publish(record)
	self:_announce(record, slot)
end

function InventoryService:_endReload(record)
	if not record.reload then
		return
	end
	record.reload = nil
	self:_publish(record)
end

--[[ One shell. Returns false when there is nothing left to chamber, which is
     what moves a shell reload into its pump-and-ready tail. ]]
function InventoryService:_loadShell(record, entry, definition): boolean
	if entry.ammo >= definition.magSize then
		return false
	end
	if entry.reserve == 0 then
		return false
	end
	entry.ammo += 1
	if entry.reserve > 0 then
		entry.reserve -= 1
	end
	self:_publish(record)
	playAt(AudioConfig.weaponCue(definition.id, "ShellInsert"), rootOf(record.player), record.player)
	return true
end

function InventoryService:_loadMagazine(record, entry, definition)
	local need = definition.magSize - entry.ammo
	if need <= 0 then
		return
	end
	local taken = need
	if entry.reserve >= 0 then
		taken = math.min(need, entry.reserve)
		entry.reserve -= taken
	end
	entry.ammo += taken
	self:_publish(record)
	playAt(AudioConfig.weaponCue(definition.id, "MagIn"), rootOf(record.player), record.player)
end

function InventoryService:_stepReload(record, dt: number)
	local reload = record.reload
	if not reload then
		return
	end

	local entry = record.slots[reload.slot]
	local definition = entry and definitionOf(entry)
	-- The weapon that started this reload is gone (dropped, swapped, stashed).
	if not entry or not definition or entry.itemId ~= reload.weaponId then
		self:_endReload(record)
		return
	end

	reload.timer += dt

	if reload.phase == PHASE_LOAD then
		if reload.perShell then
			-- A long frame must commit every shell it earned, not just one.
			local shell = shellTimeFor(definition)
			while shell > 0 and reload.timer >= shell do
				reload.timer -= shell
				if not self:_loadShell(record, entry, definition) then
					reload.phase = PHASE_TAIL
					reload.timer = 0
					break
				end
				-- Full, or that was the last one there is: nobody reaches for another.
				if entry.ammo >= definition.magSize or entry.reserve == 0 then
					reload.phase = PHASE_TAIL
					reload.timer = 0
					break
				end
			end
		elseif reload.timer >= reloadTimeFor(definition) then
			self:_loadMagazine(record, entry, definition)
			self:_endReload(record)
			return
		end
	end

	if reload.phase == PHASE_TAIL and reload.timer >= reloadTimeFor(definition) then
		playAt(AudioConfig.weaponCue(definition.id, "Pump"), rootOf(record.player), record.player)
		self:_endReload(record)
	end
end

function InventoryService:_stepUse(record, dt: number, survivors)
	local use = record.use
	if not use then
		return
	end

	local player = record.player
	local entry = record.slots[use.slot]
	if not entry or entry.itemId ~= use.itemId then
		self:cancelUse(player)
		return
	end

	use.elapsed += dt
	if use.elapsed < use.duration then
		return
	end

	record.use = nil
	setHealing(player)
	Remotes.Event.InteractPromptChanged:FireClient(player, { visible = false, verb = "Healing" })
	if survivors and survivors:applyMedkitHeal(player) then
		self:_clearSlot(record, use.slot)
		self.itemConsumed:fire(player, use.slot, use.itemId)
	end
end

--[[
	One pass over everyone with something in flight. Idle players cost a single
	table lookup, which is what keeps this loop honest with four survivors and a
	horde already eating the frame budget.
]]
function InventoryService:_step(dt: number)
	local survivors = Registry.find("SurvivorService")
	for _, record in records do
		if record.reload or record.use then
			local state = survivors and survivors:getState(record.player) or Enums.SurvivorState.Healthy
			local upright = state == Enums.SurvivorState.Healthy or state == Enums.SurvivorState.Hurt
			local downed = state == Enums.SurvivorState.Incapacitated
				or state == Enums.SurvivorState.LedgeHanging

			if not upright and not downed then
				-- Pinned, dead or gone: both hands are busy with something else.
				self:_endReload(record)
				self:cancelUse(record.player)
			else
				-- Reloading from the floor is allowed, and is most of what a
				-- downed survivor can usefully do. Healing from the floor is not.
				self:_stepReload(record, dt)
				if upright then
					self:_stepUse(record, dt, survivors)
				else
					self:cancelUse(record.player)
				end
			end
		end
	end
end

-- ─── lifecycle ───────────────────────────────────────────────────────────────

function InventoryService:init()
	serviceTrove:connect(Players.PlayerAdded, function(player)
		self:_ensureRecord(player)
	end)
	serviceTrove:connect(Players.PlayerRemoving, function(player)
		self:leaveGold(player)
		self:_destroyRecord(player)
	end)
	for _, player in Players:GetPlayers() do
		self:_ensureRecord(player)
	end
end

function InventoryService:start()
	local survivors = Registry.get("SurvivorService")

	serviceTrove:add(survivors.died:connect(function(player)
		if Rivals.isOn() then
			self:_spill(player)
		end
		self:leaveGold(player)
		self:clearAll(player)
	end))

	--[[ A new round starts on a clean floor. Starting, not wave 1: prep is where
	     a team finds its guns, so a pistol swapped away during prep has to still
	     be lying there when the first wave arrives. ]]
	local lastRoundState = Workspace:GetAttribute(Attributes.Game.RoundState)
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		local state = Workspace:GetAttribute(Attributes.Game.RoundState)
		if state == Enums.RoundState.Starting and lastRoundState ~= Enums.RoundState.Starting then
			sweepDrops()
		end
		lastRoundState = state
	end)
	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		serviceTrove:add(maps.mapChanged:connect(sweepDrops))
	end
	NewcomerKit.start(serviceTrove)

	serviceTrove:connect(Remotes.Event.SwitchSlot.OnServerEvent, function(player, slot)
		local record = records[player]
		if not record or typeof(slot) ~= "string" or self:_throttled(record, "switch") then
			return
		end
		self:setActiveSlot(player, slot)
	end)

	serviceTrove:connect(Remotes.Event.UseItem.OnServerEvent, function(player, slot, stop)
		local record = records[player]
		--[[ STOP on the touch pad: put the medkit away again. Said outright and never
		     guessed from a second press, because a mouse is clicked twice by habit and
		     that must not cost anybody four seconds of healing. It can only ever give
		     up time: the kit is spent at the end of the heal and not before. ]]
		if record and stop == true then
			self:cancelUse(player)
			return
		end
		if not record or typeof(slot) ~= "string" or self:_throttled(record, "use") then
			return
		end
		if Habits.paused(player) then
			return
		end
		self:useItem(player, slot)
	end)

	serviceTrove:connect(Remotes.Event.ReloadWeapon.OnServerEvent, function(player, weaponId)
		local record = records[player]
		if not record or self:_throttled(record, "reload") then
			return
		end
		--[[ The gun it was asked for, and no other. One that runs dry just after
		     its owner has reached for the next gun asks for a reload as well, and
		     by the time that lands the next gun is the one in hand: it reloaded by
		     itself, with nothing on the player's screen moving. ]]
		if weaponId ~= nil and weaponId ~= self:getActiveWeapon(player) then
			return
		end
		self:beginReload(player)
	end)

	serviceTrove:add(RunService.Heartbeat:Connect(function(dt)
		self:_step(dt)
	end))
end

Registry.register("InventoryService", InventoryService)

return InventoryService
