--!nonstrict
--[[
	BarricadeService — the wood the horde eats through.

	A door the infected can claw down, planks over a window they can tear off.
	A map asks for them with a folder called Barricades (BarricadeConfig.
	FolderName): every anchored, colliding part in it is one, and a map without
	the folder has none. BarricadeConfig.ArmByMaterial brings back the older
	rule, which armed any qualifying Wood or WoodPlanks part by its material
	alone; it is off because on the shipped maps that rule armed the scenery
	(the Backrooms' maze walls, Clinton's house walls and furniture, every
	ammo crate) and never a barricade. BarricadeConfig owns which materials
	count and what disqualifies a part on size or anchoring.

	── IT HIDES, IT DOES NOT DESTROY ────────────────────────────────────────────
	A broken barricade has its collisions and its visibility taken away and stays
	exactly where it is. That looks like the same thing from the inside of a
	round and is very much not the same thing across two of them, because
	MapService.ensure is a NO-OP when the team votes to replay the map they are
	already on — nothing is reloaded, so anything a round destroys is still
	destroyed at the start of the next one. This is the same lesson the vault's
	flamethrower taught, learned once and applied before it could bite twice.

	So: three properties are snapshotted when a part is armed and put back when
	the next round arms. A replayed Clinton gets its doors back.

	── WHY THE BRAIN ASKS THIS AND NOT THE OTHER WAY AROUND ─────────────────────
	InfectedBrain calls `blocking` to ask whether something breakable is between
	it and whoever it is chasing. The alternative — this service watching bodies
	and telling them what to hit — would put a second thing in charge of what an
	infected is doing, and the brain already owns that decision entirely. One
	raycast per body per swing window, against an include-list of the armed parts
	only, which cannot be confused by a teammate standing in the doorway.

	── WHAT DOES NOT DAMAGE A BARRICADE ─────────────────────────────────────────
	Bullets. This is the horde's tool, not the team's, and a survivor who can
	shoot through the map's carpentry is a survivor who opens the flanks the
	level designer closed. If that turns out to be wanted it belongs behind a
	config flag and a deliberate decision, not as a side effect of every wall in
	the game becoming shootable.

	Explosions DO, and that was the deliberate decision: DestructionService
	passes every blast's share to `damage` (DestructionConfig.Blast.
	BarricadeScale, 0 to turn it off). A pipe bomb at a boarded door is the
	team spending a resource to open a flank on purpose, which is a different
	thing from a rifle doing it by accident.

	── AND WHAT IS NOT A BARRICADE ──────────────────────────────────────────────
	Any part of the objective, or of anything else DestructionService keeps
	whole by name: the puzzle's gate and the vault door, a beacon, the loot room
	and everything in it, the ammo crates, the item folders, the lamps a
	blackout puts back. The Backrooms' loot room is sealed by a model of wooden
	boards, and a horde that could claw through it would open the room before a
	single fuse was thrown. Decided by NAME and never by tag, so the answer is
	the same whichever of this scan and PuzzleService arms first when the round
	starts.

	Wood a designer marked as a DESTRUCTIBLE (DestructionConfig.Destructible):
	the tag is the more deliberate statement of the two, so the scan asks
	DestructionService and leaves its wood alone — bullets break that, and the
	horde does not stop to chew on it.

	The explicit Barricades folder still wins outright over both. A designer who
	drags a puzzle's door into it gets a barricade, because that is what they
	asked for.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BarricadeConfig = require(Shared.Config.BarricadeConfig)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local DestructionConfig = require(Shared.Config.DestructionConfig)
local Enums = require(Shared.Enums)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local BA = Attributes.Barricade
local TEAR = ClassicConfig.Tear
-- A single piece of wood longer than this from corner to corner has room for a set's worth.
local WIDE = 13
local GA = Attributes.Game

local BarricadeService = {}

local serviceTrove = Trove.new()

--[[ What a part looked like before it was armed. Kept for every armed part, not
     only broken ones: restoring unconditionally is one branch instead of two,
     and putting back a value that never changed costs nothing. ]]
type Snapshot = {
	part: BasePart,
	transparency: number,
	canCollide: boolean,
	canQuery: boolean,
	broken: boolean,
	lastHitAt: number,
	--[[ Where the last thing that damaged it was standing, when the caller
	     said. The planks fly away from it, which on the inside of a door the
	     horde is coming through means into the room. ]]
	lastFrom: Vector3?,
	-- A broken one's decals, signs and lights, as they were (DestructionService:hideLooks).
	looks: { any }?,
}

local armed: { Snapshot } = {}
local byPart: { [BasePart]: Snapshot } = {}

--[[ The include-list the probe raycasts against, rebuilt whenever the set
     changes. Held as an array because RaycastParams wants one, and rebuilt
     rather than mutated because a stale entry is a raycast against a destroyed
     instance. ]]
local probeParams = RaycastParams.new()
probeParams.FilterType = Enum.RaycastFilterType.Include
probeParams.IgnoreWater = true
probeParams.RespectCanCollide = false

--[[ The floor between two splinter bursts on ONE part. Six bodies on a door is
     six swings a second and six bursts a second is a fog, so the particles are
     rate-limited even though the damage is not. ]]
local SPLINTER_INTERVAL = 0.12

-- The inside of a plank, which is paler than any face of it that has been outdoors.
local SPLINTER_COLOUR = ColorSequence.new(Color3.fromRGB(210, 170, 116), Color3.fromRGB(134, 100, 62))

--[[ The break's burst, in hits' worth of splinters. It was three, when the
     particles were the whole of what made a break read as one. The clients
     throw real planks from the WorldBroken event now (DebrisController), so
     this is the dust those planks leave and it is half what it was. ]]
local BREAK_SPLINTER_BURSTS = 1.5

--[[ How hard the planks leave, on DestructionConfig.Power's scale: a little
     under a melee hit's, because a door clawed through falls in more than it
     flies. The blast that breaks one is no exception — the planks are the
     door's own, and the blast's violence is already in everything around it. ]]
local PLANK_POWER = 0.9

--[[ How far off a piece of wood a body begins to look for it: what it reaches, and what it
     runs until it asks the next time. ]]
local NEAR = BarricadeConfig.ProbeRange + 6

-- Seeds for the planks, in GoreService's range.
local SEED_MAX = 2 ^ 31 - 1
local random = Random.new()

--[[ What still stands, for isNear: where it is, and how far from there a body is still near it. ]]
local standingAt: { Vector3 } = {}
local standingReach: { number } = {}

local function refreshProbeList()
	local live = table.create(#armed)
	table.clear(standingAt)
	table.clear(standingReach)
	for _, entry in armed do
		if not entry.broken and entry.part.Parent then
			table.insert(live, entry.part)
			table.insert(standingAt, entry.part.Position)
			table.insert(standingReach, entry.part.Size.Magnitude * 0.5 + NEAR)
		end
	end
	probeParams.FilterDescendantsInstances = live
end

--[[ A part's splinter emitter, made the first time it is hit rather than when it
     is armed. Most barricades in a map are never touched, and an attachment and
     an emitter each is a cost worth paying only for the ones that are. ]]
local function splinters(part: BasePart): ParticleEmitter?
	local existing = part:FindFirstChild("FL_Splinters")
	if existing and existing:IsA("Attachment") then
		local emitter = existing:FindFirstChildOfClass("ParticleEmitter")
		return emitter
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = "FL_Splinters"
	attachment.Parent = part

	local emitter = Instance.new("ParticleEmitter")
	--[[ Slivers. The picture is Roblox's four-pointed glint, and whole it is a
	     star: pulled out to two and a half times its Size and as much narrower it is
	     long, thin and pointed at both ends, which is what comes off a plank. ]]
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Squash = NumberSequence.new(1.5)
	emitter.Color = SPLINTER_COLOUR
	-- Lit by the room, like the plank. An emitter made in code glows in the dark.
	emitter.LightInfluence = 1
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.42),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.4, BarricadeConfig.SplinterLifetime)
	emitter.Speed = NumberRange.new(6, 22)
	emitter.SpreadAngle = Vector2.new(180, 180)
	--[[ Splinters fall. Without this they drift like smoke, which is the single
	     thing that would stop them reading as wood. ]]
	emitter.Acceleration = Vector3.new(0, -60, 0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-220, 220)
	emitter.Rate = 0
	emitter.Parent = attachment

	return emitter
end

local function playSound(key: string, part: BasePart)
	local audio = Registry.find("AudioService")
	if audio then
		audio:play("Barricade", key, part)
	end
end

--[[ Health from bulk. See BarricadeConfig: paying per stud cubed is the only
     version of this that stays sensible on a map this code has never seen. ]]
local function healthFor(part: BasePart): number
	local size = part.Size
	local volume = size.X * size.Y * size.Z
	return math.clamp(
		math.floor(volume * BarricadeConfig.HealthPerStud),
		BarricadeConfig.MinHealth,
		BarricadeConfig.MaxHealth
	)
end

--[[
	Whether a slab is lying down.

	The clause that stops the horde eating the ground, and the only one here that
	needs geometry rather than a property read. A plank FLOOR is not one big part
	the volume window catches — it is forty door-sized ones, anchored, colliding
	and wooden, and every other test passes them.

	Which way the part is THIN is what tells them apart. A floor is thin
	vertically; a door, a wall and a board nailed across a window are thin
	horizontally, whatever their other dimensions do. So: find the smallest of
	the three local axes, take it into world space, and look at how much of it
	points up.

	Skipped for anything that is not slab-shaped. A crate is thin in no
	particular direction and its "thinnest axis" is whichever way the modeller
	happened to draw it — an answer that would flip on a rebuild.
]]
local function isFloorLike(part: BasePart): boolean
	local size = part.Size
	local thinnest, axis = size.X, Vector3.xAxis
	if size.Y < thinnest then
		thinnest, axis = size.Y, Vector3.yAxis
	end
	if size.Z < thinnest then
		thinnest, axis = size.Z, Vector3.zAxis
	end

	local others = (size.X + size.Y + size.Z - thinnest) * 0.5
	if others <= 0 or thinnest / others > BarricadeConfig.SlabRatio then
		return false
	end

	local worldAxis = part.CFrame:VectorToWorldSpace(axis)
	return math.abs(worldAxis.Y) >= BarricadeConfig.FloorNormalDot
end

--[[
	Whether a part qualifies under the material rule, by its own properties.
	Asked only with BarricadeConfig.ArmByMaterial on, of a map with no
	Barricades folder: the folder's parts go through `explicit` below instead,
	and with neither, arm() asks nothing at all. Who else might own the wood is
	claimedBy's question, below.

	Every clause here is a thing that would otherwise be a bug report. The
	material is what this rule arms by; the volume window keeps the trim and the
	whole-building slabs out; anchored and colliding is what separates a boarded
	window from a chair and a decorative plank; and isFloorLike is what keeps the
	ground under the team's feet. Transparent parts go for the same reason as
	non-colliding ones — an invisible barricade is a body stopping to swing at
	nothing.
]]
local function qualifies(part: BasePart): boolean
	if not BarricadeConfig.Materials[part.Material] then
		return false
	end
	if not part.Anchored or not part.CanCollide then
		return false
	end
	if part.Transparency >= 1 then
		return false
	end
	local size = part.Size
	local volume = size.X * size.Y * size.Z
	if volume < BarricadeConfig.MinVolume or volume > BarricadeConfig.MaxVolume then
		return false
	end
	if isFloorLike(part) then
		return false
	end
	return true
end

--[[
	Who else owns wood that `qualifies` let through: "objective" for anything
	DestructionService keeps whole by name, "destructible" for a designer
	destructible, and nil when nobody does and it is a barricade.

	Asked only of wood that passed every property test, because these are the
	only questions here that are not a property read. Both go to
	DestructionService, which owns both lists — the objective's names are its
	protectedNameList, and keeping a second copy here would be a copy that
	drifts. The objective is asked first: a destructible crate inside the loot
	room is part of the loot room.

	With that service missing, which a real server never is, nothing is claimed
	and the wood is a barricade by its properties alone. Switching destruction
	off (DestructionConfig.Enabled) only frees the destructibles' wood; the
	objective stays out either way.
]]
local function claimedBy(part: BasePart): string?
	local destruction = Registry.find("DestructionService")
	if not destruction then
		return nil
	end
	if typeof(destruction.isProtectedByName) == "function" and destruction:isProtectedByName(part) then
		return "objective"
	end
	if typeof(destruction.isBreakable) == "function" and destruction:isBreakable(part) then
		return "destructible"
	end
	return nil
end

--[[ A shop sign, a poster or a lamp on a door goes with the door. DestructionService does the
     same for everything it breaks, so it is asked to do it here as well. ]]
local function hideLooks(entry: Snapshot)
	local destruction = Registry.find("DestructionService")
	if destruction and typeof(destruction.hideLooks) == "function" then
		entry.looks = destruction:hideLooks(entry.part)
	end
end

local function showLooks(entry: Snapshot)
	local destruction = Registry.find("DestructionService")
	if entry.looks and destruction and typeof(destruction.showLooks) == "function" then
		destruction:showLooks(entry.looks)
	end
	entry.looks = nil
end

--[[ Who stands at which wood, by the set of boards it belongs to or by the part itself. A
     body has one place, which is its until it gives it back, or stops asking for it: one
     that died or was sent somewhere else must never keep the others out. See claimPlace. ]]
type Place = { body: Instance, part: BasePart, spot: number, till: number }
local places: { [Instance]: { Place } } = {}
local PLACE_LASTS = 3

-- ── arming ──────────────────────────────────────────────────────────────────

--[[ Past this many the scan has almost certainly armed scenery, and says so.
     Chosen against what a map WANTS rather than what it can afford: a level
     with forty breakable things in it is a level, and one with two hundred is a
     material that got applied to the furniture. ]]
local SCAN_WARN_COUNT = 60

-- The maps already told they have no Barricades folder, so it is said once each.
local toldNoFolder: { [string]: boolean } = {}

--[[ A map's Barricades folder, matched the way every other map folder in this
     game is. The folder is how a map asks for barricades: nil means it asked
     for none, and arm() arms nothing unless ArmByMaterial asks for the
     material scan instead. ]]
local function findBarricadeFolder(root: Instance): Instance?
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("Folder") or descendant:IsA("Model") then
			if MapConfig.folderMatches(descendant.Name, BarricadeConfig.FolderName) then
				return descendant
			end
		end
	end
	return nil
end

--[[ What counts inside that folder: anything solid, Anchored with CanCollide
     on. No material test, no size window, no floor test and no objective test
     — somebody put it there on purpose, and a folder that second-guessed them
     would be one more thing for a designer to argue with. ]]
local function explicit(part: BasePart): boolean
	return part.Anchored and part.CanCollide
end

--[[ Puts every armed part back the way it was found. Called before a fresh scan
     rather than at round end, because the round that ends is not necessarily
     followed by one on the same map — and a scan that begins by restoring is
     correct in both cases without having to know which it is in. ]]
function BarricadeService:restore()
	for _, entry in armed do
		local part = entry.part
		if part.Parent then
			part.Transparency = entry.transparency
			part.CanCollide = entry.canCollide
			part.CanQuery = entry.canQuery
			showLooks(entry)
			part:SetAttribute(BA.Health, nil)
			part:SetAttribute(BA.MaxHealth, nil)
			CollectionService:RemoveTag(part, BarricadeConfig.Tag)
		end
	end
	table.clear(armed)
	table.clear(byPart)
	table.clear(places)
	refreshProbeList()
end

--[[ Finds and arms the map's barricades. Driven from the round-state attribute
     rather than from a map-changed signal, for the reason MapService's own
     header gives: `ensure` does nothing when the map is already the one that
     is live, so a replay never fires a change and a service that waits for one
     arms exactly once and then never again. ]]
function BarricadeService:arm(): number
	self:restore()

	if not BarricadeConfig.Enabled then
		return 0
	end

	local mapService = Registry.find("MapService")
	local root = mapService and mapService:getCurrentRoot()
	if not root then
		return 0
	end

	--[[ An explicit folder wins outright, and nothing in it is second-guessed:
	     a part somebody dragged in there is a barricade because they said so,
	     material, size and a puzzle's door included. Without one, the map has
	     no barricades unless ArmByMaterial asks for the material scan; said
	     once per map, so a designer expecting some knows where to look. ]]
	local folder = findBarricadeFolder(root)
	if not folder and not BarricadeConfig.ArmByMaterial then
		local id = mapService:getCurrentId()
		if not toldNoFolder[id] then
			toldNoFolder[id] = true
			print(
				string.format(
					"[BarricadeService] %s has no %q folder, so it has no barricades "
						.. "(BarricadeConfig.ArmByMaterial is off)",
					id,
					BarricadeConfig.FolderName
				)
			)
		end
		return 0
	end
	local scope: Instance = folder or root
	--[[ Wood the scan would have armed that belongs to the objective or a
	     protected folder, counted for the line below so a designer can see it
	     was left alone on purpose. ]]
	local spared = 0

	for _, descendant in scope:GetDescendants() do
		--[[ The IsA guard comes FIRST and has to: every test below reads
		     BasePart properties, and asking a Folder whether it is Anchored is
		     not a false, it is an error that would take the whole scan down on
		     the map's first child. ]]
		if not descendant:IsA("BasePart") then
			continue
		end
		local arms: boolean
		if folder then
			arms = explicit(descendant)
		elseif not qualifies(descendant) then
			arms = false
		else
			local owner = claimedBy(descendant)
			if owner == "objective" then
				spared += 1
			end
			arms = owner == nil
		end
		if arms then
			local entry: Snapshot = {
				part = descendant,
				transparency = descendant.Transparency,
				canCollide = descendant.CanCollide,
				canQuery = descendant.CanQuery,
				broken = false,
				lastHitAt = 0,
				lastFrom = nil,
			}
			table.insert(armed, entry)
			byPart[descendant] = entry

			local health = healthFor(descendant)
			descendant:SetAttribute(BA.MaxHealth, health)
			descendant:SetAttribute(BA.Health, health)
			CollectionService:AddTag(descendant, BarricadeConfig.Tag)
		end
	end

	refreshProbeList()

	--[[ Said out loud, once a round, because the count is the only way a designer
	     can tell "my door is breakable" from "so is the entire building". A
	     number in the hundreds means the volume window is wrong for this map, and
	     the message is where that gets noticed. The wood left alone for the
	     objective is counted too, and said even when nothing else armed.
	     studio-scripts/MapAudit.lua gives the same armed count in Edit mode and
	     lists the left-out wood by model; its left-out count can differ where
	     the round anchors or de-collides props as it loads (an indestructible
	     map, item pickups, the puzzle's props). ]]
	if #armed > 0 or spared > 0 then
		print(
			string.format(
				"[BarricadeService] armed %d barricade(s) in %s (%s)",
				#armed,
				mapService:getCurrentId(),
				if folder
					then string.format("everything in the %q folder", folder.Name)
					elseif spared > 0 then string.format(
						"wooden parts, found by material, except %d in the objective or a protected folder",
						spared
					)
					else "wooden parts, found by material"
			)
		)
	end

	--[[
		A folder that armed nothing is the other silent failure, and the opposite
		one: somebody made the folder, dragged parts in, and got no barricades at
		all because they are unanchored or non-colliding. The scan's failure is
		loud (everything is edible); this one looks exactly like the feature not
		existing.
	]]
	if folder and #armed == 0 then
		warn(
			string.format(
				"[BarricadeService] %s has a %q folder but nothing in it armed — a barricade "
					.. "has to be Anchored with CanCollide on. Loose or non-colliding parts "
					.. "are furniture, not obstacles.",
				mapService:getCurrentId(),
				folder.Name
			)
		)
	end

	--[[ The scan finding a crowd is the one failure this cannot detect on its
	     own, so it says so instead. A map with this many breakable things in it
	     is a map where the trim and the furniture got armed along with the doors,
	     and the fix is the folder rather than a fight with the numbers. ]]
	if not folder and #armed > SCAN_WARN_COUNT then
		warn(
			string.format(
				"[BarricadeService] %d wooden parts armed in %s, which is more than a map "
					.. "usually wants. If the horde is chewing on the furniture, put the "
					.. "parts that should be breakable in a folder called %q and only those "
					.. "will be armed.",
				#armed,
				mapService:getCurrentId(),
				BarricadeConfig.FolderName
			)
		)
	end

	return #armed
end

-- ── breaking ────────────────────────────────────────────────────────────────

--[[
	The planks, as one row of a WorldBroken event — the same event every
	broken window and crate sends, so the clients throw real pieces of the door
	rather than a puff of particles where it used to be.

	Away from whatever broke it when the caller said where that was, and
	straight up when nobody did. `batch` is a blast collecting every break it
	causes into ONE event (DestructionService); without one this sends its own.

	`transparency` is what the part looked like before it was hidden, because
	by the time a client reads this row the part's own has replicated as 1.
]]
local function throwPlanks(entry: Snapshot, batch: { any }?)
	local part = entry.part
	local from = entry.lastFrom
	local away = if from then part.Position - from else Vector3.zero
	local plank = {
		part = part,
		position = part.Position,
		direction = if away.Magnitude > 1e-3 then away.Unit else Vector3.yAxis,
		kind = DestructionConfig.kindFor(part.Material),
		power = PLANK_POWER,
		seed = random:NextInteger(1, SEED_MAX),
		transparency = entry.transparency,
	}
	if batch then
		table.insert(batch, plank)
	else
		Remotes.fireInRange("WorldBroken", part.Position, DestructionConfig.Network.CullDistance, {
			breaks = { plank },
		})
	end
end

--[[ The set of boards a part is a plank of, or the part itself. ]]
local function setOf(part: BasePart): Instance
	local parent = part.Parent
	return if parent and CollectionService:HasTag(parent, Attributes.BoardsTag) then parent else part
end

local function breakDown(entry: Snapshot, batch: { any }?)
	local part = entry.part
	entry.broken = true
	-- Before the splinters, which are to be seen.
	hideLooks(entry)

	local emitter = splinters(part)
	if emitter then
		emitter:Emit(math.round(BarricadeConfig.SplinterCount * BREAK_SPLINTER_BURSTS))
		--[[ The attachment goes once the last splinter has. Left behind it is an
		     instance per broken barricade for the rest of the round, on a part
		     nobody can see. ]]
		Debris:AddItem(emitter.Parent, BarricadeConfig.SplinterLifetime + 0.5)
	end
	-- One plank of several gives with a crack of its own, a door with a crash.
	playSound(if setOf(part) ~= part then "Plank" else "Break", part)
	throwPlanks(entry, batch)

	part.CanCollide = false
	part.CanQuery = false
	part.Transparency = BarricadeConfig.HiddenTransparency
	part:SetAttribute(BA.Health, 0)
	CollectionService:RemoveTag(part, BarricadeConfig.Tag)

	refreshProbeList()
end

-- What still stands of the set `part` belongs to.
local function standingOf(part: BasePart): { BasePart }
	local set = setOf(part)
	local found = {}
	for _, piece in if set == part then { part } else set:GetDescendants() do
		local entry = byPart[piece]
		if entry and not entry.broken then
			table.insert(found, piece)
		end
	end
	return found
end

--[[
	A place at a piece of wood for a body that wants to tear at it: true when it has one.

	No more than ClassicConfig.Tear.AtPlank at one plank and AtSet at one set of boards, or a
	horde stands in itself at a door. One plank has its three: the body gets another one of the
	same set. A wide single part counts as a set, a door as a plank.

	`wishes` is where along the wood it would like to stand, best first (Infected/Tearing says
	what the numbers mean), and what comes back is the plank it got and which of those spots.
	Whoever has a place asks again now and then, or it is gone after PLACE_LASTS.
]]
function BarricadeService:claimPlace(
	part: BasePart,
	body: Instance,
	wishes: { number }?
): (boolean, BasePart?, number?)
	local entry = byPart[part]
	if not entry or entry.broken then
		return false
	end
	local now = os.clock()
	local set = setOf(part)
	local here = places[set]
	if not here then
		here = {}
		places[set] = here
	end

	local at: { [BasePart]: number } = {}
	local taken: { [number]: boolean } = {}
	local mine: Place? = nil
	for index = #here, 1, -1 do
		local place = here[index]
		if place.body == body then
			mine = place
		elseif now > place.till or not place.body.Parent then
			table.remove(here, index)
		else
			at[place.part] = (at[place.part] or 0) + 1
			taken[place.spot] = true
		end
	end
	local function free(plank: BasePart): boolean
		return (at[plank] or 0) < TEAR.AtPlank
	end
	if mine then
		mine.till = now + PLACE_LASTS
		if self:isBarricade(mine.part) then
			return true, mine.part, mine.spot
		end
	elseif #here >= (if set == part and part.Size.Magnitude < WIDE then TEAR.AtPlank else TEAR.AtSet) then
		return false
	end

	local plank: BasePart? = if set == part or free(part) then part else nil
	if not plank then
		for _, other in standingOf(part) do
			if free(other) and (not plank or (at[other] or 0) < (at[plank] or 0)) then
				plank = other
			end
		end
	end
	if not plank then
		return false
	end

	if mine then
		mine.part = plank
		return true, plank, mine.spot
	end
	local spot = 0
	for _, wish in wishes or {} do
		if not taken[wish] then
			spot = wish
			break
		end
	end
	if wishes and spot == 0 then
		return false
	end
	table.insert(here, { body = body, part = plank, spot = spot, till = now + PLACE_LASTS })
	return true, plank, spot
end

--[[ Gives it back. Without a part, whatever place the body has. ]]
function BarricadeService:freePlace(part: BasePart?, body: Instance)
	local set = if part and part.Parent then setOf(part) else nil
	for key, here in places do
		if set and key ~= set then
			continue
		end
		for index = #here, 1, -1 do
			if here[index].body == body then
				table.remove(here, index)
			end
		end
		if #here == 0 then
			places[key] = nil
		end
	end
end

--[[ One blow of something that no plank holds up (a Tank, a Charger at a run): what stands of
     that set comes down at once. False for wood that is no set of boards, which takes its blows
     by `damage` like everything else. ]]
function BarricadeService:smash(part: BasePart, from: Vector3?): boolean
	if not self:isBarricade(part) or setOf(part) == part then
		return false
	end
	local batch = {}
	local standing = standingOf(part)
	for _, plank in standing do
		self:damage(plank, math.huge, from, batch)
	end
	if #batch > 0 then
		Remotes.fireInRange("WorldBroken", part.Position, DestructionConfig.Network.CullDistance, {
			breaks = batch,
		})
	end
	return true
end

--[[ Whether any wood that still stands is near enough to be worth a look. A few numbers for
     each piece and no cast, so that a horde far from all of it pays nothing. ]]
function BarricadeService:isNear(position: Vector3): boolean
	for index, at in standingAt do
		local reach = standingReach[index]
		if
			math.abs(at.X - position.X) < reach
			and math.abs(at.Z - position.Z) < reach
			and math.abs(at.Y - position.Y) < reach
		then
			return true
		end
	end
	return false
end

--[[ How much still stands. ]]
function BarricadeService:getStandingCount(): number
	return #standingAt
end

--[[
	Takes health off a barricade, and breaks it when there is none left.

	Returns what is left, or nil if the part was not an armed barricade — which
	is the answer the brain wants when the thing it swung at turned out to be
	scenery.

	Both trailing arguments are optional and only shape the break. `from` is
	where the attacker stood — the body swinging, the centre of a blast — and
	the planks fly away from it. `batch` is a list to ADD the break's
	WorldBroken row to instead of sending it, which is how one explosion through
	a boarded shopfront stays one event.
]]
function BarricadeService:damage(part: BasePart, amount: number, from: Vector3?, batch: { any }?): number?
	local entry = byPart[part]
	if not entry or entry.broken or not part.Parent then
		return nil
	end
	if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return part:GetAttribute(BA.Health)
	end
	if typeof(from) == "Vector3" then
		entry.lastFrom = from
	end

	local health = math.max((part:GetAttribute(BA.Health) or 0) - amount, 0)
	part:SetAttribute(BA.Health, health)

	if health <= 0 then
		breakDown(entry, if typeof(batch) == "table" then batch else nil)
		return 0
	end

	--[[ Sound and splinters are throttled together and the damage is not. Six
	     bodies on one door still take six bites out of it; they just do not each
	     get their own puff of wood. ]]
	local now = os.clock()
	if now - entry.lastHitAt >= SPLINTER_INTERVAL then
		entry.lastHitAt = now
		local emitter = splinters(part)
		if emitter then
			emitter:Emit(BarricadeConfig.SplinterCount)
		end
		playSound("Hit", part)
	end

	return health
end

function BarricadeService:isBarricade(instance: Instance): boolean
	if not instance:IsA("BasePart") then
		return false
	end
	local entry = byPart[instance]
	return entry ~= nil and not entry.broken
end

--[[
	The barricade between one point and another, if there is one.

	An INCLUDE list of the armed parts rather than an exclude list of everything
	else, which is what makes this immune to the case that would otherwise ruin
	it: a body, a teammate or a corpse standing in the doorway is not in the
	list, so it cannot be mistaken for the door it is standing in front of.

	The trade is that this cannot tell a barricade three rooms away through two
	walls from one directly ahead — which is why BarricadeConfig.ProbeRange is
	short. Nothing at nine studs is around a corner.
]]
function BarricadeService:blocking(origin: Vector3, towards: Vector3, range: number?): BasePart?
	if #armed == 0 then
		return nil
	end
	local delta = towards - origin
	local distance = delta.Magnitude
	if distance < 1e-3 then
		return nil
	end

	local reach = math.min(range or BarricadeConfig.ProbeRange, distance)
	--[[ As wide and tall as a body, so the gap between two planks is not a way through.
	     And upright: tipped at somebody higher up, its foot is already in the door this
	     body is pressed against, and a cast never reports what it starts inside. ]]
	local flat = Vector3.new(delta.X, 0, delta.Z)
	local hit = Workspace:Blockcast(
		CFrame.lookAlong(origin, if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis),
		Vector3.new(1.5, 5, 0.2),
		delta.Unit * reach,
		probeParams
	)
	if not hit then
		return nil
	end
	local part = hit.Instance
	return if part and self:isBarricade(part) then part else nil
end

function BarricadeService:getArmedCount(): number
	return #armed
end

function BarricadeService:init() end

function BarricadeService:start()
	--[[ Armed on the round starting and put back when it is over, off the same
	     attribute PuzzleService arms from. Round state rather than map state for
	     the reason `arm` gives: a replayed map never announces itself. ]]
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		local round = Workspace:GetAttribute(GA.RoundState)
		if round == Enums.RoundState.Starting then
			self:arm()
		elseif round == Enums.RoundState.Lobby then
			self:restore()
		end
	end)
end

function BarricadeService:destroy()
	serviceTrove:destroy()
	self:restore()
end

-- ── wood that is put up in the middle of a round ────────────────────────────

--[[
	One more barricade, with health of its own: a plank somebody nailed up (Level/BoardService). From here on it is
	one like any other, found by the horde and broken by it. Whoever adds one takes it away again with `remove`; if a
	new round arms first, `restore` lets go of it with the rest.
]]
function BarricadeService:add(part: BasePart, health: number): boolean
	if not BarricadeConfig.Enabled or byPart[part] or not part.Parent then
		return false
	end
	local entry: Snapshot = {
		part = part,
		transparency = part.Transparency,
		canCollide = part.CanCollide,
		canQuery = part.CanQuery,
		broken = false,
		lastHitAt = 0,
		lastFrom = nil,
	}
	table.insert(armed, entry)
	byPart[part] = entry
	part:SetAttribute(BA.MaxHealth, health)
	part:SetAttribute(BA.Health, health)
	CollectionService:AddTag(part, BarricadeConfig.Tag)
	refreshProbeList()
	return true
end

--[[ And it is none any more, broken or whole. What it looks like stays as it is: it goes with whoever put it up. ]]
function BarricadeService:remove(part: BasePart)
	local entry = byPart[part]
	if not entry then
		return
	end
	byPart[part] = nil
	local at = table.find(armed, entry)
	if at then
		table.remove(armed, at)
	end
	if part.Parent then
		part:SetAttribute(BA.Health, nil)
		part:SetAttribute(BA.MaxHealth, nil)
		CollectionService:RemoveTag(part, BarricadeConfig.Tag)
	end
	refreshProbeList()
end

Registry.register("BarricadeService", BarricadeService)

return BarricadeService
