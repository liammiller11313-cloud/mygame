--!strict
--[[
	DestructionConfig — what in the world can break, and how hard. See
	DestructionService (server) and DebrisController (client).

	── WHAT BREAKS ─────────────────────────────────────────────────────────────
	Three things, and nothing else:

	  1. GLASS PANES, on every map with no authoring. A part qualifies when it is
	     Glass, anchored, solid, visible enough to be a window (MaxTransparency),
	     thin (MaxThickness, and SlabRatio against its other two sides), stood up
	     rather than lying down (FloorNormalDot), and a window's size (face area
	     MinFaceArea..MaxFaceArea). One hit of anything breaks it.

	  2. DESIGNER DESTRUCTIBLES. A BasePart, Model or Folder tagged
	     Destructible.Tag, or anything placed directly inside a folder named
	     Destructible.FolderName, is one breakable unit. A Model breaks as a whole:
	     damage to any of its parts comes off one pool of health. Health is the
	     unit's FL_DestructibleHealth attribute if the designer set one, otherwise
	     its volume times HealthPerStud3, clamped.

	  3. BARRICADES, which BarricadeService already owns. Explosions now damage
	     them (Blast.BarricadeScale); bullets still do not, by that service's own
	     long-standing rule.

	Loose props (unanchored parts of the map) do not break: blasts SHOVE them
	(Props), and they are put back where they were at the start of the next round.

	── WHAT NEVER BREAKS ──────────────────────────────────────────────────────
	ProtectedTags and ProtectedFolders below, every name PuzzleConfig lists for
	the map (keypads, doors, gates, loot rooms and their contents), SpawnLocation
	and TrussPart, every barricade (by its attributes, which outlive its tag),
	and every map in MapConfig.Indestructible. A floor never qualifies as glass.

	── WHAT A BREAK DOES ───────────────────────────────────────────────────────
	The part is HIDDEN, never destroyed: a replay reuses the same map instance
	(MapService:ensure does nothing when the map is unchanged), and the join
	handshake counts the map's parts. Its look is snapshotted first, children
	included, and put back by DestructionService:restoreAll at the start of the
	next round.

	A broken glass pane keeps BODIES out (Glass.KeepsBodiesOut): it moves to the
	"Shattered" collision group, which collides with survivors and infected and
	with nothing else, so bullets, sight lines, thrown items and explosions pass
	through the hole while nobody walks into a building interior that was never
	built. Designer destructibles are opened fully: the designer chose to put a
	way through there.

	The pieces are a MOMENT, not state: the server sends one WorldBroken event
	and each client throws its own pooled fragments (DebrisConfig). A late joiner
	sees the hole and no flying glass, which is right.
]]

local DestructionConfig = {}

-- Off switch for the whole system: nothing qualifies and blasts shove nothing.
DestructionConfig.Enabled = true

DestructionConfig.Glass = table.freeze({
	Enabled = true,
	-- The thinnest side, in studs. Real windows in these maps are 0.2-1.
	MaxThickness = 1.2,
	-- Thinnest side over the next thinnest. 0.35 keeps out glass BLOCKS
	-- (display cases, ice, neon-ish signs) and keeps in panes.
	SlabRatio = 0.35,
	-- The two long sides multiplied, in studs². Below the minimum is a light
	-- lens or a phone screen; above the maximum is a skyscraper's curtain wall,
	-- and breaking that opens a hole bigger than the room behind it.
	MinFaceArea = 1.5,
	MaxFaceArea = 400,
	-- Anything this transparent or more is an invisible wall pretending to be
	-- glass. Map boundaries are built exactly that way.
	MaxTransparency = 0.85,
	-- How upright the THIN axis may be before the pane counts as a floor, roof
	-- or skylight. Same test and value as BarricadeConfig.FloorNormalDot.
	FloorNormalDot = 0.7,
	-- See the header. False lets survivors and infected climb through.
	KeepsBodiesOut = true,
	-- A pellet that breaks a pane carries on through it at this fraction of its
	-- damage, so a zombie behind a window takes the shot that broke it.
	PierceDamageScale = 0.85,
})

DestructionConfig.Destructible = table.freeze({
	Enabled = true,
	Tag = "FL_Destructible",
	FolderName = "Destructibles",
	-- Health from volume when the designer set no FL_DestructibleHealth.
	-- A 4×4×4 crate is 64 studs³ → 64 × 4 = 256, about two shotgun blasts.
	HealthPerStud3 = 4,
	MinHealth = 40,
	MaxHealth = 1500,
	-- A unit with more parts than this still hides all of them; only this many
	-- send pieces flying, the largest first.
	MaxDebrisParts = 8,
})

--[[ Damage multipliers by what did the damage. Keyed by DestructionService's
     cause names, which are deliberately coarser than Enums.DamageType: Bullet
     and Pellet are both Bullet here, and Crush is a Charger or a Tank walking
     into it. A crowbar is better at breaking a crate than a rifle is. ]]
DestructionConfig.DamageScale = table.freeze({
	Bullet = 1,
	Melee = 1.5,
	Blast = 1,
	Crush = 4,
})

--[[ How violently the pieces leave, by the same causes: the client multiplies
     its impulse by this. A bullet pops a window; a pipe bomb throws it across
     the street. Blast is scaled down again by distance from the centre. ]]
DestructionConfig.Power = table.freeze({
	Bullet = 0.6,
	Melee = 0.8,
	Blast = 1.4,
	Crush = 1.1,
})

DestructionConfig.Blast = table.freeze({
	Enabled = true,
	-- The world takes the blast out to radius × ReachScale.
	ReachScale = 1,
	-- Damage at the very edge of the reach, as a fraction of the centre's.
	EdgeFalloff = 0.35,
	-- The most parts one blast may break. The rest of its reach is untouched,
	-- nearest first, so a pipe bomb in a glass arcade still costs one event.
	-- Never more than Network.MaxEntriesPerEvent either, whatever this says:
	-- every break needs a row of that event (see there).
	MaxBreaksPerBlast = 24,
	-- Explosion damage passed to BarricadeService:damage, before falloff.
	-- 0 turns it off.
	BarricadeScale = 1,
	-- How much a blasted thing's pieces lean upward, added to the line from the
	-- centre to the part before it is normalised. Without it a pane level with
	-- the blast throws its shards flat along the floor, which reads as sliding
	-- rather than as being blown out.
	UpwardBias = 0.35,
	--[[ Whether a wall shields the loose props and the destructibles behind it.
	     The bodies' half of every blast (DamageService) already needs a
	     sightline; without this the world's half would not, and a pipe bomb
	     would throw the chairs in the next room and smash the crates on the
	     floor below through the concrete in between. Nearest things go first,
	     so a window that breaks clears the line to the crate behind it, and
	     loose props never shield, any more than bodies do.

	     Windows and barricades are exempt: they are part of the walls, and a
	     rocket goes off ON the brickwork it hits — a line from there to the
	     window beside it runs along the wall and would call it hidden. False
	     is cheaper and lets every blast through every wall. ]]
	RequireSight = true,
	-- The most props and destructibles one blast checks a sightline to, at one
	-- or two raycasts each. Past it the rest of them are left alone, nearest
	-- first (windows and barricades still break), so a blast in a cluttered
	-- room costs a bounded number of casts.
	MaxSightChecks = 64,
})

DestructionConfig.Props = table.freeze({
	Enabled = true,
	-- Heavier than this (Roblox mass units) and it does not budge.
	MaxMass = 600,
	-- Velocity added at the centre of the blast, studs/s, falling off with
	-- distance like Blast damage does.
	Speed = 70,
	UpwardBias = 0.5,
	-- Radians/s of tumble, at most.
	Spin = 9,
	-- The server simulates a shoved prop for this long so every client sees the
	-- same flight, then hands it back to automatic ownership. For the same span
	-- it flies in the "Debris" collision group, through bodies rather than
	-- into them: a server-owned chair at Speed flings whoever it meets.
	OwnershipSeconds = 5,
	MaxPerBlast = 24,
})

DestructionConfig.Network = table.freeze({
	-- Same as GoreConfig.Budget.CullDistance: a break nobody can see is not sent.
	CullDistance = 260,
	-- Entries in one WorldBroken event. A blast batches all of its breaks. A
	-- row is also what tells a client to take the bullet holes and the blood
	-- off a broken part, so a blast breaks no more than this many things, and
	-- when its rows run over it is a crate's extra pieces that are dropped.
	MaxEntriesPerEvent = 24,
})

DestructionConfig.Sound = table.freeze({
	-- One blast through a row of windows is one loud crash, not twelve.
	MaxPerBlast = 3,
	-- The same part never plays its break twice inside this.
	MinInterval = 0.05,
})

--[[ The debris "kind" each material breaks into. The client styles its pieces
     by kind (DebrisConfig), the server picks the break sound by it
     (AudioConfig.Destruction). Anything unlisted is Soft. ]]
DestructionConfig.MaterialKind = table.freeze({
	[Enum.Material.Glass] = "Glass",
	[Enum.Material.Ice] = "Glass",
	[Enum.Material.Wood] = "Wood",
	[Enum.Material.WoodPlanks] = "Wood",
	[Enum.Material.Concrete] = "Stone",
	[Enum.Material.Brick] = "Stone",
	[Enum.Material.Cobblestone] = "Stone",
	[Enum.Material.Granite] = "Stone",
	[Enum.Material.Marble] = "Stone",
	[Enum.Material.Slate] = "Stone",
	[Enum.Material.Rock] = "Stone",
	[Enum.Material.Pebble] = "Stone",
	[Enum.Material.Basalt] = "Stone",
	[Enum.Material.Limestone] = "Stone",
	[Enum.Material.Sandstone] = "Stone",
	[Enum.Material.Pavement] = "Stone",
	[Enum.Material.Asphalt] = "Stone",
	[Enum.Material.Metal] = "Metal",
	[Enum.Material.DiamondPlate] = "Metal",
	[Enum.Material.CorrodedMetal] = "Metal",
	[Enum.Material.Foil] = "Metal",
})

-- Every kind the client and the audio bank must style. Soft is the fallback.
DestructionConfig.Kinds = table.freeze({ "Glass", "Wood", "Stone", "Metal", "Soft" })

function DestructionConfig.kindFor(material: Enum.Material): string
	return DestructionConfig.MaterialKind[material] or "Soft"
end

--[[ Tags that put a part, or anything under a tagged ancestor, out of reach.
     PaintService's list (puzzle props, map systems, combat objects) plus the
     level's own markers and the item families. ]]
DestructionConfig.ProtectedTags = table.freeze({
	"FL_PuzzleKeypad",
	"FL_PuzzleClue",
	"FL_PuzzleGenerator",
	"FL_PuzzleStockpile",
	"FL_PuzzleFuse",
	"FL_PuzzleDoorway",
	"FL_PuzzleBeacon",
	"FL_Barricade",
	"FL_AmmoCrate",
	"FL_LedgeCatch",
	"FL_Pickup",
	"FL_InfectedHazard",
	"FL_Turret",
	"FL_Wally",
	"FL_FlowNode",
	"FL_SurvivorSpawn",
	"FL_SpawnNode",
	"FL_ItemSpawn",
	"FL_PanicTrigger",
	"FL_BossZone",
	"FL_Medkit",
	"FL_PainPills",
	"FL_Adrenaline",
	"FL_MolotovPickup",
	"FL_PipeBombPickup",
	"FL_HazardousWastePickup",
	--[[ Attributes.CampaignPropTag: Campaign's light towers, the radio mast
	     and the fallback props, set only in Campaign. The tower lenses and
	     strobe are Glass, and so are most authored warning lights, so without
	     it a stray burst would shatter the very lamps the objective lights. ]]
	"FL_CampaignProp",
})

--[[ Folders (and Models) whose whole subtree is out of reach, matched with
     MapConfig.folderMatches. The six MapConfig.MapItems folders are added by
     DestructionService from that table, so they are not repeated here.

       Ammo Crate      the crates and their stands.
       FL_Nodes        flow and spawn markers.
       Puzzle          every puzzle's props.
       Lights          Blackout restores `light.Enabled = was` on these, so a
       EmergencyLights broken lamp would light up again.
       SupplyDrops     where supply drops and the extraction land. ]]
DestructionConfig.ProtectedFolders = table.freeze({
	"Ammo Crate",
	"FL_Nodes",
	"Puzzle",
	"Lights",
	"EmergencyLights",
	"SupplyDrops",
})

return table.freeze(DestructionConfig)
