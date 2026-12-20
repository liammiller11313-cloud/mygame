--!strict
--[[
	EnchantService — what a boss drops, and what it does to the gun you put it on.

	The whole feature, minus two hooks it cannot own: the damage multiplier and
	the on-hit effects live in DamageService, because that is the one funnel every
	bullet, swing, blast and flame already passes through, and re-deciding "who
	fired this and what were they holding" anywhere else would be a second
	authority on a question that is already answered. This file owns the STATE —
	who has what, on which weapon — and DamageService asks it.

	── THE THREE THINGS IT DOES ───────────────────────────────────────────────
	  1. A boss dies, and the first one in each wave leaves a book on the floor.
	  2. A player walks into the book, and it goes onto the weapon in their hands.
	  3. DamageService asks what is on the weapon that just hit something.

	── WHY AN ENCHANTMENT BELONGS TO THE GUN, NOT THE PLAYER ──────────────────
	It is stored per SLOT and stamped with the weapon id that was in that slot
	when it was applied. Swap the gun out and the enchantment goes with it.

	That is the rule that makes the pickup a decision. If it followed the player,
	the correct play would always be to put it on whatever you are holding and
	then buy a better gun, and the choice at the moment of pickup would be no
	choice at all. Because it belongs to the gun, "which of my three weapons gets
	this" is a real question with a real cost — and a team that finds a book
	while holding the wrong thing has a reason to switch before taking it.

	It also means the weapon-conservation rules the inventory already enforces
	suddenly matter: dropping a gun used to cost money, and now it costs the boss
	you killed for it.

	── ROUND-SCOPED, AND NOTHING IS PERSISTED ─────────────────────────────────
	Cleared on every round start. Nothing in here reaches a profile, a purchase
	or a saved loadout, which is the entire reason the feature is safe to add to
	a game with five overlapping ownership systems. See EnchantConfig's header.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local EnchantConfig = require(Shared.Config.EnchantConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local WeaponConfig = require(Shared.Config.WeaponConfig)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local LA = Attributes.Loadout
local DROP = EnchantConfig.Drop

--[[ Which slot's enchantment lives on which attribute. This table IS the list of
     slots that may carry one — a slot with no row here is refused, which is how
     a throwable and a medkit are kept out without a second rule to forget. See
     the note on the attributes themselves. ]]
local SLOT_ATTRIBUTE: { [string]: string } = {
	[Enums.Slot.Primary] = LA.PrimaryEnchant,
	[Enums.Slot.Secondary] = LA.SecondaryEnchant,
	[Enums.Slot.Melee] = LA.MeleeEnchant,
}

--[[ How often the books on the floor are turned and bobbed. Twenty a second
     rather than per frame: this is a prop rotating, nobody is aiming at it, and
     a Heartbeat that does nothing 40 times a second is 40 wakeups a second for
     an effect measured in degrees. ]]
local SPIN_INTERVAL = 1 / 20

--[[ How close you have to be to take one.

     The same range every other pickup uses, asked of the same config, because a
     book on the floor is a thing on the floor and a second number for it would
     be a second number to keep in step. ]]
local CLAIM_RANGE = GameConfig.Interaction.PickupRange

--[[ How bright a book's light is: the built book's, and the light a supplied
     book with no light of its own is given, so both are found from as far off.
     The built book's light says why it is 3. ]]
local BOOK_LIGHT_BRIGHTNESS = 3

local EnchantService = {}

local serviceTrove = Trove.new()

--[[ Per player, per slot: what is on it, and WHICH WEAPON it was put on.

     The weapon id is the load-bearing half. Without it an enchantment would
     survive a swap, which is the one rule this whole design rests on — see the
     header. With it, `forWeapon` matches on the id rather than the slot, so a
     weapon that is no longer the one that was enchanted simply does not match.

     Weak-keyed so a player who leaves takes their table with them. ]]
type Grant = { enchantId: string, weaponId: string }
local grants: { [Player]: { [string]: Grant } } = setmetatable({}, { __mode = "k" }) :: any

--[[ Books currently on the floor, and the wave each was dropped for. ]]
type Book = { model: Model, home: CFrame, phase: number, enchantId: string, expiresAt: number }
local books: { Book } = {}

--[[ The last wave that produced a book. See EnchantConfig.Drop.OnePerWave: waves
     11 and 15 can release three Tanks, and a book each would hand a full team
     eight of them in a round. ]]
local lastDropWave = -1

local spinAccumulator = 0

--[[ Its own stream rather than math.random, for the reason RoundService's
     bossRng gives: a shared global means anything else in the round that rolls a
     number changes which enchantment a boss drops, and a drop table nobody can
     reproduce is a drop table nobody can test. ]]
local random = Random.new()

local function warnOnce(key: string, message: string)
	--[[ Through a typed alias rather than an `(EnchantService :: any)` cast at the
	     front of a statement. A statement that opens with `(` needs a `;` before
	     it on the line above, and the two StyLua versions this project has used
	     disagree about whether to write one — 2.0.2 inserts it, 2.6.0 removes it
	     — so the line flipped every time somebody formatted with the other one. ]]
	local service: any = EnchantService
	local seen = service._warned
	if not seen then
		seen = {}
		service._warned = seen
	end
	if seen[key] then
		return
	end
	seen[key] = true
	warn("[EnchantService] " .. message)
end

-- ════════════════════════════════════════════════════════════════════════════
--  State
-- ════════════════════════════════════════════════════════════════════════════

--[[ Writes the slot's attribute so the HUD can recolour the tile and a late
     joiner reads the truth. "" for nothing, which is what every reader treats
     as unenchanted. ]]
local function publish(player: Player, slot: string, enchantId: string)
	local attribute = SLOT_ATTRIBUTE[slot]
	if attribute then
		player:SetAttribute(attribute, enchantId)
	end
end

--[[
	What is on the weapon that just hit something.

	DamageService's entry point, and it takes a weapon id rather than a slot
	because that is what a DamageContext carries. Asking the inventory which slot
	that weapon is in would be a lookup per pellet; walking three slots is three
	table reads and no service call.

	A weapon in two slots at once cannot happen — the inventory refuses it — so
	the first match is the only match.
]]
function EnchantService:forWeapon(player: Player, weaponId: string): EnchantConfig.Enchant?
	if typeof(player) ~= "Instance" or typeof(weaponId) ~= "string" or weaponId == "" then
		return nil
	end
	local bySlot = grants[player]
	if not bySlot then
		return nil
	end
	for _, grant in bySlot do
		if grant.weaponId == weaponId then
			return EnchantConfig.get(grant.enchantId)
		end
	end
	return nil
end

--[[
	Puts an enchantment on whatever is in a slot. Returns false when there is
	nothing there to put it on.

	One per weapon, and a second book REPLACES the first rather than stacking.
	Stacking is the easy version and the wrong one: two damage multipliers
	multiply, four books on one shotgun by wave 15 is a number nobody tuned, and
	the interesting question — which of these do I want — disappears the moment
	the answer can be "both".
]]
function EnchantService:apply(player: Player, slot: string, enchantId: string): (boolean, string?)
	if not SLOT_ATTRIBUTE[slot] then
		return false
	end
	if not EnchantConfig.get(enchantId) then
		return false
	end

	local inventory = Registry.find("InventoryService")
	if not inventory or typeof(inventory.getItem) ~= "function" then
		return false
	end
	--[[ What is in that slot, asked of the inventory rather than read off the
	     loadout attribute. The attribute is a MIRROR the inventory publishes and
	     it is one _publish behind a pickup; enchanting the gun somebody just
	     dropped is exactly the race that would produce. ]]
	local ok, weaponId = pcall(inventory.getItem, inventory, player, slot)
	if not ok or typeof(weaponId) ~= "string" or weaponId == "" then
		return false
	end
	--[[ Not a weapon an enchantment can reach. Enchantments act inside
	     DamageService, and the native Brickbattle Tools never go there: their
	     own scripts deal the damage. Granting one used to spend the book, light
	     the HUD tile and do nothing at all. Refused, the book stays on the
	     floor for a weapon that can use it. ]]
	local definition = WeaponConfig.get(weaponId)
	if not definition or (definition :: any).nativeTool == true then
		return false, "nativeTool"
	end

	local bySlot = grants[player]
	if not bySlot then
		bySlot = {}
		grants[player] = bySlot
	end
	bySlot[slot] = { enchantId = enchantId, weaponId = weaponId }
	publish(player, slot, enchantId)

	Remotes.Event.EnchantApplied:FireClient(player, {
		slot = slot,
		weaponId = weaponId,
		enchantId = enchantId,
	})
	return true
end

--[[
	The weapon in a slot changed. If it is not the one that was enchanted, the
	enchantment is gone.

	DROPPED, not parked. The grant could just as easily be left in place to
	reactivate if the same weapon id came back, and `enchantFor` already compares
	ids so the mechanics would have been correct either way — but that would make
	swapping free, and the cost is the point. An enchantment is what you got for
	killing a boss; putting the gun down has to spend it, or "which of my three
	weapons gets this" stops being a question with anything at stake.

	It also keeps the HUD honest, which the parked version did not: the tile is
	painted off the attribute, so a grant that was merely dormant left a slot
	glowing in an enchantment colour for a gun that did not have one.
]]
local function onSlotChanged(player: Player, slot: string)
	if not SLOT_ATTRIBUTE[slot] then
		return
	end
	local bySlot = grants[player]
	local grant = bySlot and bySlot[slot]
	if not grant then
		return
	end

	local inventory = Registry.find("InventoryService")
	if not inventory or typeof(inventory.getItem) ~= "function" then
		return
	end
	local ok, weaponId = pcall(inventory.getItem, inventory, player, slot)
	if ok and weaponId == grant.weaponId then
		return -- same gun, still enchanted
	end

	bySlot[slot] = nil
	publish(player, slot, "")
	Remotes.Event.EnchantApplied:FireClient(player, {
		slot = slot,
		weaponId = if typeof(weaponId) == "string" then weaponId else "",
		--[[ "" is how the client reads "this went away" — see the note on the
		     remote. It draws no toast for it; the tile going dark is the whole
		     message, and a line announcing a loss the player caused on purpose
		     would be nagging. ]]
		enchantId = "",
	})
end

--[[ Everything this player has, gone. Called on a round start and when they
     leave; the attributes are cleared too, or a HUD tile would stay lit for a
     weapon that is no longer enchanted. ]]
function EnchantService:clear(player: Player)
	grants[player] = nil
	for slot in SLOT_ATTRIBUTE do
		publish(player, slot, "")
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  The book on the floor
-- ════════════════════════════════════════════════════════════════════════════

--[[
	The prop itself.

	Built here, with an artist's escape hatch: a model under
	Assets/Enchantments named after the enchantment wins over this, exactly the
	way a supplied weapon model wins over a built gun.

	Until somebody makes one, it is built as a real book rather than the glowing
	slab it started as: dark covers tinted toward the enchantment's colour, cream
	pages, a round spine with three glowing bands, brass caps on the fore-edge
	corners, and a glowing sigil through both covers that is different for each
	enchantment. The book spins, so each cover faces the team half the time. Its
	light on the floor and its Neon are what find it from the far end of a dark
	arena; the sigil's shape and the sparkles are for the walk up to it.
]]
local function buildBook(enchant: EnchantConfig.Enchant): Model
	local factory = Registry.find("PlaceholderFactory")
	if factory and typeof(factory.buildSuppliedModel) == "function" then
		local ok, supplied = pcall(factory.buildSuppliedModel, factory, "Enchantments", enchant.displayName)
		if ok and typeof(supplied) == "Instance" and supplied:IsA("Model") then
			--[[ Set up the way the built book's Handle below is, so a book
			     dropped into the folder needs nothing done to it in Studio:
			     the factory only cleans a supplied model. Every part is pinned
			     (the book is moved by PivotTo, never by physics), walked
			     through, and QUERYABLE ON THE DEBRIS GROUP — the Handle's
			     comment says why both. A book with no light of its own gets
			     the built book's light: it has to be found at the far end of a
			     dark arena. ]]
			local lit = false
			for _, descendant in supplied:GetDescendants() do
				if descendant:IsA("BasePart") then
					descendant.Anchored = true
					descendant.CanCollide = false
					descendant.CanTouch = false
					descendant.CanQuery = true
					descendant.CollisionGroup = "Debris"
				elseif descendant:IsA("Light") then
					lit = true
				end
			end
			local core = supplied.PrimaryPart or supplied:FindFirstChildWhichIsA("BasePart", true)
			if not lit and core then
				local glow = Instance.new("PointLight")
				glow.Color = enchant.color
				glow.Range = 14
				glow.Brightness = BOOK_LIGHT_BRIGHTNESS
				glow.Shadows = false
				glow.Parent = core
			end
			return supplied
		end
	end

	local model = Instance.new("Model")
	model.Name = "FL_EnchantBook"

	--[[
		The Handle: the box the old glowing slab filled, kept to the stud (the
		same 1.6 x 2.1 x 0.45, the same centre) and now invisible. It is the one
		piece the TAKE prompt can find, so it is as big as the whole book: aim at
		a cover, the spine or a brass corner and the ray lands on it. It is also
		the only anchored part, the PrimaryPart, and the middle of the book, which
		is the point stepBooks spins it about.
	]]
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1.6, 2.1, 0.45)
	handle.Transparency = 1
	handle.Anchored = true
	handle.CanCollide = false
	--[[
		QUERYABLE, and on the Debris group. Both halves matter and they pull in
		opposite directions.

		It has to answer a raycast and the arm's-reach sweep, because those are
		how PromptController finds anything — CanQuery off is the setting a gib
		and a corpse use precisely so they are invisible to queries, and a book
		nobody can look at is a book with no prompt and no way to take it.

		But a queryable part in the open is a part that can stop a bullet meant for
		the next zombie, which would make the reward cost a kill. The Debris group
		is the existing answer: BallisticsService's isPierceable returns true for
		it unconditionally, the same way it does for a severed limb, so a round
		passes straight through and still hits what is behind.
	]]
	handle.CanQuery = true
	handle.CollisionGroup = "Debris"
	handle.CanTouch = false
	handle.CastShadow = false
	handle.Parent = model
	model.PrimaryPart = handle

	--[[
		Every other piece is welded to the Handle and left unanchored.

		stepBooks turns and bobs the book twenty times a second with
		Model:PivotTo. An anchored part replicates its own CFrame, so a book of
		fifteen anchored pieces would send fifteen positions to every player on
		every tick. Welded, unanchored pieces follow their anchored root instead:
		only the Handle's movement goes over the network, and the rest of the
		book comes along with it on each client.

		Massless, walked through and untouchable, and NOT queryable: the Handle
		already answers for the whole book, and classifyInstance walks up to the
		model whichever part it is handed, so a second queryable piece could only
		ever be a second thing in a bullet's way. No shadows: a prop this small
		casts one nobody sees, at a price a phone pays every frame.

		Every frame below is in the Handle's own space, which is the book's: X
		across, with the spine down the -X edge and the fore-edge at +X; Y up; Z
		through the book from one cover to the other.
	]]
	local function piece(
		part: BasePart,
		name: string,
		size: Vector3,
		frame: CFrame,
		color: Color3,
		material: Enum.Material
	): BasePart
		part.Name = name
		part.Size = size
		part.CFrame = handle.CFrame * frame
		part.Color = color
		part.Material = material
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Anchored = false
		part.Massless = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CollisionGroup = "Debris"
		part.Parent = model
		-- After the CFrame: a WeldConstraint keeps the offset the parts had when it was joined.
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
		return part
	end

	--[[ A WedgePart laid flat across the book and run through it along Z. A
	     wedge's solid half is a right triangle whose square corner is at the
	     bottom of its back face; `corner` is where that corner goes, and `rise`
	     and `run` are its two legs, at right angles to each other, pointing any
	     way across the covers. ]]
	local function triangle(
		name: string,
		corner: Vector3,
		rise: Vector3,
		run: Vector3,
		depth: number,
		color: Color3,
		material: Enum.Material
	): BasePart
		local up = rise.Unit
		return piece(
			Instance.new("WedgePart"),
			name,
			Vector3.new(depth, rise.Magnitude, run.Magnitude),
			CFrame.fromMatrix(corner + (rise + run) / 2, up:Cross(-run.Unit), up),
			color,
			material
		)
	end

	local half = handle.Size / 2
	--[[ The spine's axis. The bands round the back are as deep as the book, so
	     the axis is half the book's depth in from the -X edge. ]]
	local spineX = -half.X + half.Z
	local board = 0.06 -- how thick each cover is
	--[[ How far the covers stand past the pages at the head, the tail and the
	     fore-edge, the way a hardback's do. ]]
	local square = 0.05
	-- The covers run from the spine's axis to the fore-edge.
	local coverWidth = half.X - spineX
	local coverX = (half.X + spineX) / 2

	--[[ Dark leather leaning a quarter of the way toward the enchantment's own
	     colour: EMBER's comes out tan, FROSTBITE's slate, LEECH's olive and
	     SAVAGE's oxblood, all dark enough that the sigil is the brightest thing
	     on them. The spine is the same leather in shadow. ]]
	local leather = Color3.fromRGB(32, 22, 18):Lerp(enchant.color, 0.24)
	local spineLeather = leather:Lerp(Color3.new(0, 0, 0), 0.4)
	local glow = enchant.color

	--[[
		The spine: a round back 0.03 slimmer than the book on each side, so the
		covers' edges show at the hinge, and three raised bands as deep as the
		book, so they stand 0.03 proud of the back and finish flush with the
		covers. The back is 0.02 shorter than the covers, so its ends never
		flicker against theirs.

		The bands glow. For a quarter of every turn the spine is the side the
		team is looking at, and without them that quarter would be dark leather
		and nothing else.
	]]
	-- A cylinder's axis is its own X; this turns it to stand on Y.
	local upright = CFrame.Angles(0, 0, math.rad(90))
	local spineDepth = half.Z * 2 - 0.06
	local spine = Instance.new("Part")
	spine.Shape = Enum.PartType.Cylinder
	piece(
		spine,
		"Spine",
		Vector3.new(half.Y * 2 - 0.02, spineDepth, spineDepth),
		CFrame.new(spineX, 0, 0) * upright,
		spineLeather,
		Enum.Material.Fabric
	)
	for index, height in { -0.54, 0, 0.54 } do
		local band = Instance.new("Part")
		band.Shape = Enum.PartType.Cylinder
		piece(
			band,
			"Band" .. index,
			Vector3.new(0.08, half.Z * 2, half.Z * 2),
			CFrame.new(spineX, height, 0) * upright,
			glow,
			Enum.Material.Neon
		)
	end

	--[[ The covers, named for the Handle's faces (Front is its -Z face, Back
	     its +Z). Their inner ends run under the round back. ]]
	for _, side in { -1, 1 } do
		piece(
			Instance.new("Part"),
			if side < 0 then "FrontCover" else "BackCover",
			Vector3.new(coverWidth, half.Y * 2, board),
			CFrame.new(coverX, 0, side * (half.Z - board / 2)),
			leather,
			Enum.Material.Fabric
		)
	end

	--[[ The pages: cream, set back from the covers' edges, and run into the
	     spine at the back so the round back hides that end of the block. ]]
	local pagesFrom = spineX - square
	local pagesTo = half.X - square
	piece(
		Instance.new("Part"),
		"Pages",
		Vector3.new(pagesTo - pagesFrom, half.Y * 2 - square * 2, half.Z * 2 - board * 2),
		CFrame.new((pagesFrom + pagesTo) / 2, 0, 0),
		Color3.fromRGB(226, 214, 184),
		Enum.Material.SmoothPlastic
	)

	--[[ Brass caps on the two fore-edge corners: a triangle across each corner
	     and through the whole book, 0.01 past the edges it wraps and 0.015
	     proud of the covers, so it never flickers against the leather it sits
	     on. ]]
	for index, side in { 1, -1 } do
		triangle(
			"Corner" .. index,
			Vector3.new(half.X + 0.01, side * (half.Y + 0.01), 0),
			Vector3.new(0, -side * 0.24, 0),
			Vector3.new(-0.24, 0, 0),
			half.Z * 2 + 0.03,
			Color3.fromRGB(186, 146, 70),
			Enum.Material.Metal
		)
	end

	--[[
		The sigil, in Neon and the enchantment's own colour: the colour the
		prompt names it in and the HUD tile it will light, so all three read as
		one thing.

		Every piece runs straight through the book and stands 0.02 proud of both
		covers, so one set of parts draws it on each side: the book spins, and
		each cover faces the team half the time. Pieces of one sigil overlap
		where they meet, which leaves no seam because they are the same Neon.

		Centred on the leather between the spine and the fore-edge, a little
		above half height, and a different shape for each enchantment, keyed by
		its id, so the book says which one it is before the prompt does.
	]]
	local sigilDepth = half.Z * 2 + 0.04
	local centre = Vector3.new(coverX, 0.05, 0)
	local pieces = 0
	local function sigilName(): string
		pieces += 1
		return "Sigil" .. pieces
	end
	-- A bar across the centre, `angle` radians round from lying along X.
	local function bar(length: number, width: number, angle: number)
		piece(
			Instance.new("Part"),
			sigilName(),
			Vector3.new(length, width, sigilDepth),
			CFrame.new(centre) * CFrame.Angles(0, 0, angle),
			glow,
			Enum.Material.Neon
		)
	end
	-- A triangle of the sigil, its square corner given from the centre.
	local function shard(corner: Vector3, rise: Vector3, run: Vector3)
		triangle(sigilName(), centre + corner, rise, run, sigilDepth, glow, Enum.Material.Neon)
	end
	--[[ A teardrop, point up: a disc, and above it a triangle (two wedges back
	     to back) whose sides just touch the disc, so the outline runs on from
	     the round to the point without a corner. ]]
	local function teardrop(bulbY: number, radius: number, pointY: number)
		local disc = Instance.new("Part")
		disc.Shape = Enum.PartType.Cylinder
		piece(
			disc,
			sigilName(),
			Vector3.new(sigilDepth, radius * 2, radius * 2),
			CFrame.new(centre + Vector3.new(0, bulbY, 0)) * CFrame.Angles(0, math.rad(90), 0),
			glow,
			Enum.Material.Neon
		)
		-- Where the sides touch the disc: the tangents to it from the point.
		local cosine = radius / (pointY - bulbY)
		local touchY = bulbY + radius * cosine
		local halfWidth = radius * math.sqrt(1 - cosine * cosine)
		for _, side in { -1, 1 } do
			shard(
				Vector3.new(0, touchY, 0),
				Vector3.new(0, pointY - touchY, 0),
				Vector3.new(side * halfWidth, 0, 0)
			)
		end
	end

	if enchant.id == Enums.Enchant.Ember then
		--[[ A flame: a teardrop with a lick flaring off each shoulder. Each lick
		     is a wedge with its square corner and short leg buried in the round,
		     so only its tip shows, leaning out past the middle tongue. ]]
		teardrop(-0.28, 0.25, 0.64)
		local lean = math.rad(26)
		for _, side in { -1, 1 } do
			shard(
				Vector3.new(side * 0.08, -0.34, 0),
				Vector3.new(side * math.sin(lean), math.cos(lean), 0) * 0.7,
				Vector3.new(-side * math.cos(lean), math.sin(lean), 0) * 0.3
			)
		end
	elseif enchant.id == Enums.Enchant.Frostbite then
		--[[ A six-point star of bars, with a small diamond where they cross.
		     0.12 wide: any thinner and from across an arena the bars are a
		     pixel each and the star is gone. The diamond is 0.3 a side (0.42
		     from point to point) to show past bars that wide: its two side points stand about 0.09
		     out past where the slanted bars' edges cross, and it fills the
		     inner corners between the arms a little. At 0.2 the bars hid all
		     but a sliver of it. ]]
		for _, degrees in { 90, 30, -30 } do
			bar(1.04, 0.12, math.rad(degrees))
		end
		bar(0.3, 0.3, math.rad(45))
	elseif enchant.id == Enums.Enchant.Leech then
		-- A drop of blood.
		teardrop(-0.18, 0.28, 0.58)
	elseif enchant.id == Enums.Enchant.Savage then
		--[[ Three claw slashes, the middle one longest: long wedges, blunt where
		     the claw went in and tapering to nothing where it came out. A wedge
		     looks heaviest at its blunt end and along its straight edge, so each
		     is nudged down, and toward its slanted side, from where its middle
		     would put it; without that the three look high and off to one side. ]]
		local lean = math.rad(18)
		local down = Vector3.new(math.sin(lean), -math.cos(lean), 0)
		local across = Vector3.new(math.cos(lean), math.sin(lean), 0)
		for index, length in { 0.9, 1.1, 0.9 } do
			local offset = index - 2
			shard(
				across * (offset * 0.25 - 0.05) + down * (math.abs(offset) * 0.06 - length * 0.44),
				down * length,
				across * 0.16
			)
		end
	else
		--[[ A plain diamond, for an enchantment added to EnchantConfig without a
		     sigil of its own here, so it still drops a finished book. ]]
		bar(0.52, 0.52, math.rad(45))
	end

	--[[
		A slow glitter in the enchantment's colour, lit by itself (LightEmission
		1, LightInfluence 0) so it twinkles in the dark. About six a second,
		small, and born inside the Handle's box: each is thrown out fast enough
		to clear the covers before drag stops it, then drifts up, so most of its
		two seconds are spent just outside the book where it can be seen. Made
		once and run by each client: after the book appears it costs the network
		nothing.
	]]
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkle"
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(enchant.color)
	sparkle.LightEmission = 1
	sparkle.LightInfluence = 0
	sparkle.Rate = 6
	sparkle.Lifetime = NumberRange.new(1.4, 2.2)
	sparkle.Speed = NumberRange.new(2.5, 4)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Drag = 5
	sparkle.Acceleration = Vector3.new(0, 1.2, 0)
	sparkle.Rotation = NumberRange.new(0, 360)
	sparkle.RotSpeed = NumberRange.new(-90, 90)
	sparkle.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkle.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparkle.Parent = handle

	--[[ The book's only light, at its middle and in the enchantment's colour.
	     The pool it lays on the floor is the first thing anybody sees of the
	     book from across a dark arena, and it is brighter than the slab's was
	     (BOOK_LIGHT_BRIGHTNESS is 3, the slab's was 2): the slab was a block of
	     Neon the size of the book, and the real book's glow is a sigil and
	     three bands, about a tenth of that. ]]
	local light = Instance.new("PointLight")
	light.Color = enchant.color
	light.Range = 14
	light.Brightness = BOOK_LIGHT_BRIGHTNESS
	light.Shadows = false
	light.Parent = handle

	return model
end

--[[ Drops one where a boss died. Public so a designer or a future mode can hand
     one out deliberately; the round's own drops come through onInfectedDied. ]]
--[[
	Everything a book's placement has to look through: the body that just died,
	every other infected, every survivor, and GoreService's gibs.

	`died` fires while the boss is still standing: its body is only made debris
	when GoreService processes the kill, after the damage call returns. groundAt
	casts down from above the boss's root, so with only the gib folder ignored
	the first thing it hit was the boss's own head or shoulders. Bosses are drawn
	two to three times life size, so the book hung 15 to 21 studs up, well past
	pickup range, and the wave's only reward expired in the air. The ring test
	for a Harbinger's books started inside the same body.
]]
local function placementIgnore(source: Instance?): { Instance }
	local ignore: { Instance } = {}
	if source then
		table.insert(ignore, source)
	end
	--[[ Asked of GoreService rather than found by folder name, so renaming the
	     folder cannot silently stop this working. ]]
	local gore: any = Registry.find("GoreService")
	if gore and typeof(gore._folder) == "Instance" then
		table.insert(ignore, gore._folder)
	end
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	local survivors: any = Registry.find("SurvivorService")
	if survivors and typeof(survivors.getSurvivorCharacters) == "function" then
		local ok, characters = pcall(survivors.getSurvivorCharacters, survivors)
		if ok and typeof(characters) == "table" then
			for _, character in characters do
				table.insert(ignore, character)
			end
		end
	end
	return ignore
end

function EnchantService:dropBook(position: Vector3, enchantId: string, source: Instance?): Model?
	local enchant = EnchantConfig.get(enchantId)
	if not enchant or typeof(position) ~= "Vector3" then
		return nil
	end

	local model = buildBook(enchant)

	--[[
		Floated above the FLOOR under the body, not above the body's own root.

		A HumanoidRootPart sits at the middle of whatever it belongs to, and a
		Tank is over thirteen studs tall — so "the root plus a few studs" put the
		reward about ten studs up, which is the whole of PickupRange and out of
		reach of anybody standing under it. It worked perfectly on a Common and
		failed on three of the four bosses, which is the worst possible way for
		it to fail.

		So the ground is found first and the rise is measured from there,
		regardless of what died. A body with no floor under it — off a ledge,
		over a pit — falls back to its own position, which is at least somewhere
		the fight happened.
	]]
	--[[ The corpse and its gibs are what the body LEFT, and a book resting on a
	     Tank's chest is a book nobody can see. See placementIgnore. ]]
	local ignore = placementIgnore(source)
	local ground = RaycastUtil.groundAt(position, 60, ignore)
	local base = if ground then ground else position
	local home = CFrame.new(base + Vector3.new(0, DROP.Rise, 0))
	model:PivotTo(home)

	--[[ Both halves of what the client needs: the tag is how PromptController
	     and the outline finder see it at all, and the id is how the prompt names
	     it before anybody touches it. ]]
	model:SetAttribute(Attributes.EnchantBook.Id, enchantId)
	CollectionService:AddTag(model, Attributes.EnchantBookTag)
	CollectionService:AddTag(model, Attributes.PickupTag)

	model.Parent = Workspace

	--[[ Debris as well as the sweep below. The sweep is what normally removes it
	     and what fires the cleanup; this is the backstop for a service that is
	     torn down mid-round, because a book nobody can claim sitting in the world
	     forever is worse than one that vanished early. ]]
	Debris:AddItem(model, DROP.Lifetime + 5)

	table.insert(books, {
		model = model,
		home = home,
		expiresAt = os.clock() + DROP.Lifetime,
		--[[ Staggered by how many are already out, so two books dropped in the
		     same second do not bob in lockstep like a pair of machines. ]]
		phase = #books * 0.7,
		enchantId = enchantId,
	})

	local audio = Registry.find("AudioService")
	if audio and typeof(audio.playAt) == "function" then
		pcall(audio.playAt, audio, AudioConfig.UI.ObjectiveChange, position)
	end

	return model
end

local function removeBook(index: number)
	local book = books[index]
	if not book then
		return
	end
	table.remove(books, index)
	if book.model.Parent then
		book.model:Destroy()
	end
end

--[[ The book on the floor for this model, or nil. Linear because there are at
     most four of these in a round and usually one. ]]
local function bookFor(model: Instance): (number?, Book?)
	for index, book in books do
		if book.model == model then
			return index, book
		end
	end
	return nil, nil
end

--[[
	Takes one book, for one player. SurvivorService's entry point.

	The slot is whatever they are HOLDING. Not a menu and not a best guess: the
	weapon in your hands when you press the key is a thing you chose, and it is
	the only reading that makes "switch before you take it" a play rather than a
	wish. The prompt names the enchantment from interact range precisely so that
	choice can be made on the way in.

	A player holding something that cannot carry one — a medkit, a pipe bomb, an
	empty slot — is refused and THE BOOK STAYS. Consuming it would spend a boss
	on nothing, and the player would have no way to know what they had lost.

	Range is checked HERE and only here, against the same PickupRange the prompt
	that offered it used. SurvivorService's branch passes the model straight
	through without measuring anything — deliberately, so there is one authority
	on how close is close enough rather than two numbers to drift apart, and so
	this function is safe to call from anywhere later without the caller having
	to remember the rule.
]]
function EnchantService:claimBook(player: Player, model: Instance): boolean
	if typeof(player) ~= "Instance" or typeof(model) ~= "Instance" then
		return false
	end
	local index, book = bookFor(model)
	if not index or not book then
		return false
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	if (root.Position - book.home.Position).Magnitude > CLAIM_RANGE then
		return false
	end

	local slot = player:GetAttribute(LA.ActiveSlot)
	if typeof(slot) ~= "string" or not SLOT_ATTRIBUTE[slot] then
		return false
	end
	local applied, why = self:apply(player, slot, book.enchantId)
	if not applied then
		if why == "nativeTool" then
			Remotes.Event.Notice:FireClient(player, {
				text = "THIS WEAPON CANNOT HOLD AN ENCHANTMENT — SWITCH WEAPONS",
				tone = "Warn",
			})
		end
		return false
	end

	removeBook(index)
	return true
end

-- ════════════════════════════════════════════════════════════════════════════
--  The sweep
-- ════════════════════════════════════════════════════════════════════════════

local function stepBooks(now: number)
	for index = #books, 1, -1 do
		local book = books[index]
		if not book.model.Parent then
			table.remove(books, index)
			continue
		end

		--[[ It gives up eventually. A book that waited out the round would let a
		     team bank four of them and apply them all at once on wave 15, which
		     is the pacing this system exists to create thrown away in one go. ]]
		if now >= book.expiresAt then
			removeBook(index)
			continue
		end

		--[[ Turning and bobbing. Both off the HOME CFrame rather than accumulated
		     onto the current one, so a thousand ticks of floating-point error
		     cannot walk the book off its own spot — which is also what lets
		     claimBook measure its range against `home` rather than against a
		     position that is moving under it. ]]
		local spin = CFrame.Angles(0, math.rad(now * DROP.SpinSpeed), 0)
		local lift = math.sin((now + book.phase) * DROP.BobSpeed) * DROP.BobHeight
		book.model:PivotTo(book.home * CFrame.new(0, lift, 0) * spin)
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Lifecycle
-- ════════════════════════════════════════════════════════════════════════════

--[[
	A boss died. Drop a book, at most one per wave.

	The wave index is read rather than counted so it cannot drift: RoundService
	is the authority on which wave this is, and a local counter would disagree
	with it the first time a round was restarted.
]]
--[[ THREE arguments, and the middle one is not optional to get right.
     InfectedService.died fires (model, kind, ctx) — see its fire site, and see
     EconomyService and StatsService, which both take all three. Written here as
     (model, ctx) it bound `ctx` to the KIND STRING, which made every
     `typeof(ctx) == "table"` test below false and quietly deleted the fallback
     that finds a gibbed boss by where the damage landed. A Tank that came apart
     on the killing blow has no PrimaryPart to read, so the wave's book did not
     drop at all — on the one wave that owed the team one. ]]
local function onInfectedDied(model: Model, kind: string, ctx: any)
	if typeof(model) ~= "Instance" then
		return
	end

	--[[ The kind off the signal rather than off the model's attribute. Same
	     value while the body exists, and this one still exists after the body
	     has been taken apart — which is the case this function has to survive. ]]
	local pool = EnchantConfig.dropsFor(kind)
	if not pool or #pool == 0 then
		return -- not a boss, or a boss with nothing authored for it
	end

	local round = Registry.find("RoundService")
	local wave = -1
	if round and typeof(round.getWaveIndex) == "function" then
		local ok, index = pcall(round.getWaveIndex, round)
		if ok and typeof(index) == "number" then
			wave = index
		end
	end

	--[[
		A Harbinger — the rare finale — pays everyone, and is the one thing that
		steps over the per-wave rule. See EnchantConfig.Drop.HarbingerPaysEveryone
		for why that is not the pacing hole the rule exists to close.

		Read off the body's own Elite attribute rather than asked of the round:
		the creature that died is the authority on what it was, and a round that
		has already ticked past wave 15 would answer the wrong question.
	]]
	local harbinger = DROP.HarbingerPaysEveryone
		and model:GetAttribute(Attributes.Infected.Elite) == DROP.HarbingerTier

	if DROP.OnePerWave and not harbinger and wave >= 0 and wave == lastDropWave then
		return -- the pack's second and third Tank give nothing
	end

	--[[ Where the body actually is, falling back to where the damage came from.
	     A boss killed by a rocket can be a long way from its own root by the
	     time this fires, and a book inside a wall is a book nobody gets. ]]
	local position: Vector3? = nil
	local primary = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if primary and primary:IsA("BasePart") then
		position = primary.Position
	elseif typeof(ctx) == "table" and typeof(ctx.hitPosition) == "Vector3" then
		position = ctx.hitPosition
	end
	if not position then
		return
	end

	--[[ One book, or one per survivor still standing. `getSurvivorCharacters`
	     rather than the player list on purpose: a book for somebody spectating a
	     wipe is a book nobody can reach, and counting the lobby would print four
	     of them for a team of one. ]]
	local count = 1
	if harbinger then
		local survivors = Registry.find("SurvivorService")
		if survivors and typeof(survivors.getSurvivorCharacters) == "function" then
			local ok, characters = pcall(survivors.getSurvivorCharacters, survivors)
			if ok and typeof(characters) == "table" then
				count = math.max(#characters, 1)
			end
		end
	end

	--[[ Laid out in a ring rather than stacked on the death point: four books on
	     one spot are four overlapping props, and the prompt would only ever name
	     whichever one the raycast reached first. One book still goes exactly
	     where the body fell. ]]
	--[[ A Harbinger deals one of each out of the whole catalogue instead of
	     drawing twice from its kind's two-entry row — see
	     EnchantConfig.Drop.HarbingerDealsDistinct. Shuffled in place on a COPY:
	     EnchantConfig.All is frozen and shared, and shuffling the real one would
	     reorder it for every later read in the server's life. ]]
	local deal: { string }? = nil
	if harbinger and DROP.HarbingerDealsDistinct then
		--[[ Copied by hand rather than with table.clone. EnchantConfig.All is
		     frozen, and whether a clone of a frozen table comes back frozen is a
		     detail of the runtime rather than something this file should be
		     betting on — and the bet would be settled by a write that throws
		     inside a signal handler, on the rarest event in the game, where
		     nobody would see it twice. A four-element loop costs nothing and is
		     the same answer on every runtime there will ever be. ]]
		local list: { string } = {}
		for _, id in EnchantConfig.All do
			table.insert(list, id)
		end
		for index = #list, 2, -1 do
			local swap = random:NextInteger(1, index)
			list[index], list[swap] = list[swap], list[index]
		end
		deal = list
	end

	local dropped = 0
	-- Built once for the ring: the same bodies stand in the way of every point.
	local exclude = placementIgnore(model)
	for index = 1, count do
		local at = position
		if count > 1 then
			local bearing = (index - 1) / count * math.pi * 2
			local out = Vector3.new(math.cos(bearing), 0, math.sin(bearing))
			at = position + out * DROP.RingRadius

			--[[
				And back to the middle if the ring point is through a wall.

				Six studs in four directions is fine in the street and wrong in a
				corridor, which the Backrooms is made of — a book placed inside
				geometry is not merely ugly, it is UNREACHABLE: the prompt finds
				its target by raycast, the wall answers first, and the reward
				silently does not exist.

				Stacking several at the centre instead is safe, and safe for a
				specific reason rather than by luck: claiming one destroys it, so
				the next frame's raycast reaches the one behind. Books that
				overlap resolve themselves one press at a time.
			]]
			if not RaycastUtil.hasLineOfSight(position, at, exclude) then
				local half = position + out * (DROP.RingRadius * 0.5)
				at = if RaycastUtil.hasLineOfSight(position, half, exclude) then half else position
			end
		end
		--[[ Past the end of the deal — more survivors than there are
		     enchantments — falls back to the ordinary draw rather than dropping
		     nothing. A fifth player would otherwise be the one person who got no
		     reward for the hardest fight in the game. ]]
		local id = deal and deal[index] or pool[random:NextInteger(1, #pool)]
		if EnchantService:dropBook(at, id, model) then
			dropped += 1
		end
	end

	--[[ The wave is marked only once a book actually exists. Marking it before
	     the drop meant a boss whose body had already been cleaned up — no
	     primary part, no hit position — burned the wave's only book without
	     producing one, and the team got nothing for a Tank with no way to know
	     why. ]]
	if dropped > 0 then
		lastDropWave = wave
	end
end

--[[ A new round wipes the slate: every grant, every book on the floor, and the
     per-wave gate. Round-scoped means round-scoped. ]]
local function resetRound()
	lastDropWave = -1
	for index = #books, 1, -1 do
		removeBook(index)
	end
	for _, player in Players:GetPlayers() do
		EnchantService:clear(player)
	end
end

function EnchantService:init()
	--[[ Written for everybody already here, so a client that reads the attribute
	     before the first round starts gets "" rather than nil. Every reader
	     treats both the same; this is so the Studio explorer shows the field. ]]
	for _, player in Players:GetPlayers() do
		self:clear(player)
	end
end

function EnchantService:start()
	local infected = Registry.find("InfectedService")
	if infected and infected.died then
		serviceTrove:add(infected.died:connect(onInfectedDied))
	else
		warnOnce("nodied", "no InfectedService.died; bosses will never drop enchantments")
	end

	local round = Registry.find("RoundService")
	if round and round.waveChanged then
		serviceTrove:add(round.waveChanged:connect(function(index: number)
			if index <= 1 then
				resetRound()
			end
		end))
	else
		warnOnce("nowave", "no RoundService.waveChanged; enchantments will not clear between rounds")
	end
	if round and round.roundEnded then
		serviceTrove:add(round.roundEnded:connect(resetRound))
	end

	local inventory = Registry.find("InventoryService")
	if inventory and inventory.changed then
		serviceTrove:add(inventory.changed:connect(onSlotChanged))
	else
		warnOnce(
			"nochanged",
			"no InventoryService.changed; an enchantment will outlive the weapon it was put on"
		)
	end

	--[[
		── DEATH SPENDS EVERY ENCHANTMENT YOU HAD ──────────────────────────────
		Stated here as a rule, because until now it was only an accident.

		It already happened — by a route nobody chose. SurvivorService.died makes
		InventoryService:clearAll empty every slot, each emptied slot announces
		itself on InventoryService.changed, and onSlotChanged above sees the
		enchanted weapon gone and drops the grant. Correct result, wrong reason:
		it holds only for as long as clearAll keeps announcing slot by slot, and
		only for as long as coming back from a defib means starting with the
		basics. Change either — restore a loadout on a defib, or batch clearAll
		into one publish — and enchantments would quietly start surviving death,
		with nothing in this file having changed.

		So death clears them directly. Being DOWNED does not: incapacitation is
		the fight still going, the downed pistol is the same secondary you were
		holding whenever you had one, and a revive puts you back where you were.
		Dying is the line. A boss reward is something you keep by staying alive,
		and losing it is most of what makes a death cost more than the thirty
		seconds a defib takes.
	]]
	local survivors = Registry.find("SurvivorService")
	if survivors and survivors.died then
		serviceTrove:add(survivors.died:connect(function(player: Player)
			EnchantService:clear(player)
		end))
	else
		warnOnce("nosurvivordied", "no SurvivorService.died; an enchantment will survive its owner's death")
	end

	serviceTrove:connect(Players.PlayerAdded, function(player: Player)
		EnchantService:clear(player)
	end)
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		grants[player] = nil
	end)

	serviceTrove:connect(RunService.Heartbeat, function(dt: number)
		if #books == 0 then
			return
		end
		spinAccumulator += dt
		if spinAccumulator < SPIN_INTERVAL then
			return
		end
		spinAccumulator = 0
		stepBooks(os.clock())
	end)
end

function EnchantService:destroy()
	for index = #books, 1, -1 do
		removeBook(index)
	end
	serviceTrove:destroy()
end

Registry.register("EnchantService", EnchantService)

return EnchantService
