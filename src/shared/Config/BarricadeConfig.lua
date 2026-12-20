--!nonstrict
--[[
	BarricadeConfig — what makes a part something the horde can chew through.

	── THE CONTRACT IS THE FOLDER ───────────────────────────────────────────────
	A map asks for barricades with a folder called Barricades (FolderName,
	below), anywhere inside the map. Every part in it that is Anchored with
	CanCollide on is a barricade, whatever it is made of and however big it is:
	somebody put it there on purpose, so nothing else about it is second-guessed,
	a puzzle's door included. Those two tests stay because they are what make a
	part an obstacle at all. A part that can be shoved across a room is
	furniture, and letting the horde stop to fight one would turn every table in
	the map into cover the Director has to path around; a part with collisions
	off is decoration, because nothing is behind it.

	A map WITHOUT the folder has no barricades at all unless ArmByMaterial
	(below) is on, and the game ships with it off. The round says so in the
	Output once per map, so a designer expecting barricades knows where to look.

	── THE MATERIAL RULE, AND WHY IT IS OFF ─────────────────────────────────────
	It used to be the contract: set a part's Material to Wood and the infected
	could break it down, with no tag, no attribute and no naming convention, on
	the idea that a designer boarding up a window reaches for planks anyway. On
	the maps this game ships with it armed the scenery and never a barricade
	(ArmByMaterial has the list). It is kept behind ArmByMaterial for a map
	built around it, and MapAudit lists what it would arm on any map with no
	folder, whether it is on or off (with BarricadeConfig.Enabled on): the list
	to pick a map's real barricades from.

	The WOOD, SIZE WINDOW and STRUCTURE sections below, and the Materials,
	volume, floor and slab settings, are that rule's alone. A part in the folder
	is asked only the two tests in the folder's own paragraph above.

	── HEALTH COMES FROM VOLUME ─────────────────────────────────────────────────
	Every barricade's, the folder's and the material rule's alike. A door is a
	door-sized amount of work and a boarded shopfront is more. Paying per stud is
	the only version of this that stays right when somebody builds a map this
	code has never seen, and the clamp at both ends stops a sliver and a
	warehouse wall from being absurd in opposite directions. In the folder,
	which has no size window, the clamp is the only thing that does.

	── THE MATERIAL RULE (ArmByMaterial) ONLY: WOOD ─────────────────────────────
	Wood and WoodPlanks both count. Roblox ships two wood materials and nobody
	choosing between them is making a gameplay decision; treating one as
	breakable and the other as stone would be a trap laid for whoever builds the
	next map.

	── THE MATERIAL RULE (ArmByMaterial) ONLY: A SIZE WINDOW ────────────────────
	"Every wood part" taken literally would arm the trim, the chair legs, the
	skirting boards and the pallet nobody will ever stand behind — hundreds of
	instances per map, each with health, each searched every time a body swings.
	It would also arm the FLOOR, and a horde that can eat the floor is a horde
	that drops the team into the void.

	So a part has to be big enough to be worth hiding behind and small enough to
	be a piece of carpentry rather than a building. Both ends are in studs cubed
	and both are here rather than in the service, because the day this is wrong
	it will be wrong for one specific map and the fix should be a number.

	── THE MATERIAL RULE (ArmByMaterial) ONLY: STRUCTURE ────────────────────────
	Anchored and colliding, for the folder's reasons above, and visible as well:
	an invisible barricade is a body stopping to swing at nothing. The folder
	asks the first two and not the third. A plank floor passes all three, which
	is why the rule has a floor test as well (FloorNormalDot, below).
]]

local BarricadeConfig = {}

--[[ The whole feature, off in one place: false, and no map arms anything,
     its Barricades folder included (MapAudit says so too). For a round that
     has to be played without barricades while a map's folder is sorted out,
     rather than with a service commented out of the boot list. Wooden
     scenery is no reason to turn it off: with ArmByMaterial off, nothing
     outside a Barricades folder arms in the first place. ]]
BarricadeConfig.Enabled = true

--[[ Set by the service on every part it arms and cleared when it breaks, so
     other systems can tell a barricade by its tag: DestructionService, which
     leaves barricades to BarricadeService, and PaintService. The brain asks
     BarricadeService itself (blocking, isBarricade). ]]
BarricadeConfig.Tag = "FL_Barricade"

--[[
	The contract: a folder of this name in a map holds the map's barricades.

	A map with one arms what is inside it and nothing else: every part in it
	that is Anchored with CanCollide on (see the header). A map without one
	has no barricades at all, unless ArmByMaterial (below) is on.

	Matched as forgivingly as every other map folder here — case, spacing,
	punctuation and a trailing plural all folded away.
]]
BarricadeConfig.FolderName = "Barricades"

--[[
	Whether a map with no Barricades folder arms its wood by material: every
	anchored, colliding, visible Wood or WoodPlanks part inside the volume
	window and not floor-like, the objective's parts and a designer
	destructible's excepted (BarricadeService's claimedBy).

	OFF, and the reason. It was the default, on the idea that a designer
	boarding up a window reaches for planks anyway. On the maps this game
	ships with it armed scenery and never a barricade: the Backrooms' maze
	walls (144 of them, all Wood), Clinton's house walls, beds, shelves and
	loose planks, and every wooden ammo crate on every map. A horde clawing
	through a maze wall is not a set piece; it is the maze coming apart. So
	barricades are now something a map asks for, with the folder. On brings
	the old rule back for a map built around it; MapAudit lists what it would
	arm either way.
]]
BarricadeConfig.ArmByMaterial = false

--[[ The material rule (ArmByMaterial) only. Both wood materials: see the
     header, choosing between them is a texture decision, not a gameplay one. ]]
BarricadeConfig.Materials = table.freeze({
	[Enum.Material.Wood] = true,
	[Enum.Material.WoodPlanks] = true,
})

--[[ The material rule (ArmByMaterial) only: a part in a Barricades folder
     arms at any size, and its health clamp (below) is what keeps it sane.
     Studs cubed. A door leaf is about 14, a shop counter about 40, and ONE
     plank nailed across a window about 1.5 — the low end is set by that plank
     rather than by the window, because boarding is several parts and each one
     being separately breakable is the better version of it. A floor slab or a
     whole wooden wall is in the thousands and is deliberately outside. ]]
BarricadeConfig.MinVolume = 1.5
BarricadeConfig.MaxVolume = 900

--[[ Health per stud cubed, then clamped, for every barricade, a folder's
     included. 25 puts a standard door (4 × 7 × 0.5) at 350 — about five and
     a half seconds of six Commons on it at once (64 damage a second between
     them), which is long enough to be a moment and short enough that nobody
     goes to make tea. ]]
BarricadeConfig.HealthPerStud = 25
BarricadeConfig.MinHealth = 150
BarricadeConfig.MaxHealth = 1200

--[[
	What one infected swing takes off, as a multiple of what that swing would do
	to a survivor.

	Scaled rather than flat so the hierarchy the infected roster already
	establishes carries over: a Tank should go through a door faster than a
	Common, and it does, without a second damage table to keep in step with the
	first. Three is chosen against the horde, not the individual — one Common
	alone on a door is about 11 dps (a 12-damage swing every 1.12 s, its windup
	and its cooldown) and takes half a minute over a standard one, which is
	correct.
]]
BarricadeConfig.InfectedDamageScale = 3

--[[ How far past its own reach a body will look for something to break. Zero
     would mean only swinging at a barricade it is already touching, which reads
     as the horde ignoring the door until it is flush against it. ]]
BarricadeConfig.ReachBonus = 2.5

--[[
	How far ahead the brain looks for something in its way.

	Short on purpose. This is "there is a door between me and you", not "there is
	a door somewhere over there" — a long probe would have bodies stopping to
	attack barricades they were never going to walk into, three rooms away from
	anything.
]]
BarricadeConfig.ProbeRange = 9

--[[
	The material rule (ArmByMaterial) only: how vertical a slab's thinnest axis
	has to be before it is read as a FLOOR. A part in a Barricades folder is
	never asked; lying flat or standing, it arms.

	This is the clause that stops the horde eating the ground, and it is needed
	because the obvious guards do not cover it. A plank floor is not one big part
	outside the volume window — it is forty small ones, each the size of a door
	panel, each anchored, each colliding, each made of wood. Every test above
	passes them.

	What actually separates them is which way they are thin. A floor is thin
	VERTICALLY; a door, a wall and a board nailed across a window are all thin
	HORIZONTALLY, whatever their other two dimensions do and however the part
	itself is rotated. So the thinnest axis is taken into world space and its Y
	component compared against this: 0.7 is about 45 degrees, which lets a sloped
	board through and keeps a floor and a ceiling out.

	Only applied to parts that are genuinely slab-shaped — see the service. A
	cube has no meaningful thinnest axis and asking one which way it is thin
	gives an answer that flips with the modelling.
]]
BarricadeConfig.FloorNormalDot = 0.7

--[[ The material rule (ArmByMaterial) only, with FloorNormalDot. How much
     thinner than its next dimension a part has to be before the floor test
     means anything at all. Below this it is a block, not a slab, and a block
     is a crate. ]]
BarricadeConfig.SlabRatio = 0.5

--[[ Debris. A break that just vanishes reads as a part being deleted, which is
     what it is, so the splinters are the whole job of making it read as a break
     instead. ]]
BarricadeConfig.SplinterCount = 14
BarricadeConfig.SplinterLifetime = 2.5

--[[
	Whether a broken barricade is removed or left standing as a wreck.

	It is HIDDEN, not destroyed, and that is a lesson paid for once already: the
	map is not reloaded when a round replays the same level, so anything a round
	destroys is still gone at the start of the next one. Hiding is also the
	cheaper restore — the service puts back the three properties it changed.
]]
BarricadeConfig.HiddenTransparency = 1

return BarricadeConfig
