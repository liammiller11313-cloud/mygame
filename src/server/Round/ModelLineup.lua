--!nonstrict
--[[
	ModelLineup — the Models test switch: the things this game builds in code,
	standing in front of the tester with their names over them.

	── WHY ──────────────────────────────────────────────────────────────────────
	Most of them only show deep in a round: a boss's book, a light tower's
	junction box, the flare of the last forty seconds. And what they are judged
	by (the materials, the lettering, the glow, by day and at night) only the
	real engine draws. This stands them all up at once.

	── VALUES (everything after "Models:", any case) ────────────────────────────
	  (nothing)   all of them, in rows, the small things nearest
	  <group>     one group, closer up, laid out to fit one screenshot from where
	              the player stands: the names are in GROUPS
	  off         all of it gone. It also goes when the round or the map ends, when
	              it is asked for again, and by itself after LASTS seconds

	── WHAT STANDS THERE IS WHAT A ROUND SHOWS ─────────────────────────────────
	Every model comes out of the code that makes it for a round, and one the owner
	has supplied wins here where it wins there. The label says which it is: "ours",
	or "yours". Where a round's own call does more than build (a pool that burns, a
	book to be taken), the file that owns it answers the look alone to this one.

	── AND IT IS ONLY THERE TO BE LOOKED AT ────────────────────────────────────
	Each model is taken down to its looks before it is put in the world (inert):
	held still, walked, shot and looked through, and with no tag, attribute,
	prompt, sound, script or outline that a service, a client or a survivor could
	do anything with. All of it is in Workspace.FL_ModelLineup, and goes with it.

	Each one is built on its own. One that cannot be costs that one, and the
	Output line says which and why.

	Not here: what a Campaign round has from its start (the light tower, the
	helicopter), and what each client draws for itself (the frost field, the
	airstrike's marker, the heal pulse, flying spit, how a puddle bubbles and
	throbs, muzzle flashes, bullet holes, the hotbar's pictures).

	Studio only: run() refuses anywhere else, and TestSwitches only ever calls it
	from a listener that exists only in Studio.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AmmoConfig = require(Shared.Config.AmmoConfig)
local Attributes = require(Shared.Net.Attributes)
local BoneSkin = require(Shared.Util.BoneSkin)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local EnchantConfig = require(Shared.Config.EnchantConfig)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local WallyConfig = require(Shared.Config.WallyConfig)

local Server = script.Parent.Parent
local SLOT = Enums.Slot

local ModelLineup = {}

local FOLDER = "FL_ModelLineup"
-- Ten minutes: long enough to walk round it by day and wait for the night.
local LASTS = 600

-- ── how each one is built ───────────────────────────────────────────────────

--[[ Each builder below is handed the frame its model stands on, on level floor
     with its front (-Z) to the player, a trove for the builders that ask for
     one, and a table the entries of one lineup share. It answers the model and
     whether it is the owner's own; nil for the second is neither, and its label
     then says neither.

     The modules are asked for as their models are built, so that one that does
     not load costs its own models and no others. ]]
local build = {}

local function service(name: string): any
	return Registry.find(name) or error(name .. " is not registered", 0)
end

-- The mark on a pickup the game built itself (Assets/PickupModels). A supplied one has none.
local BUILT_IN = Attributes.Pickup.BuiltIn

local function pickup(slot: string, itemId: string)
	return function(at: CFrame): (Instance?, boolean?)
		local model = service("PlaceholderFactory"):buildPickup(slot, itemId)
		if not model then
			return nil
		end
		-- Rested on the floor by half its height, as ItemPlacer:spawnPickup does it.
		local _, size = model:GetBoundingBox()
		model:PivotTo(at * CFrame.new(0, size.Y * 0.5, 0))
		return model, model:GetAttribute(BUILT_IN) == nil
	end
end

--[[ WallyService takes the pickup's light off him and gives him one of his own,
     which fades through the night. This is as strong as it ever is. ]]
function build.wally(at: CFrame): (Instance?, boolean?)
	local model, yours = pickup(SLOT.Throwable, Enums.Throwable.Wally)(at)
	if not model then
		return nil
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Light") then
			descendant:Destroy()
		end
	end
	local glow = Instance.new("PointLight")
	glow.Color = WallyConfig.GlowColor
	glow.Range = WallyConfig.GlowRangeStart
	glow.Brightness = WallyConfig.GlowBrightnessStart
	glow.Shadows = false
	glow.Parent = (model :: Model).PrimaryPart
	return model, yours
end

--[[ Side on, its muzzle to the player's right: a gun's front is its muzzle. ]]
local function weapon(weaponId: string)
	return function(at: CFrame): (Instance?, boolean?)
		local factory = service("PlaceholderFactory")
		local model = factory:buildWeaponModel(weaponId)
		if not model then
			return nil
		end
		model:PivotTo(at * CFrame.Angles(0, math.rad(90), 0))
		return model, not factory:isBuiltInWeapon(weaponId)
	end
end

-- A copy of what every client copies when a gun throws it or a hand loads it.
local function ammo(folder: string, name: string)
	return function(at: CFrame): (Instance?, boolean?)
		local template: Instance? = ReplicatedStorage
		for _, child in { "Assets", AmmoConfig.FolderName, folder, name } do
			template = template and template:FindFirstChild(child)
		end
		if not template then
			error(string.format("there is no %q in Assets.%s.%s", name, AmmoConfig.FolderName, folder), 0)
		end
		local copy = template:Clone()
		copy:PivotTo(at)
		return copy, not service("AmmoFactory"):isBuiltIn(template)
	end
end

--[[ As high over the floor as EnchantService:dropBook floats one. In a round it
     also turns and bobs there. ]]
local function book(enchantId: string)
	return function(at: CFrame): (Instance?, boolean?)
		local model, yours = service("EnchantService"):bookModel(enchantId)
		if not model then
			return nil
		end
		model:PivotTo(at * CFrame.new(0, EnchantConfig.Drop.Rise, 0))
		return model, yours
	end
end

--[[ No light tower has this number. A fuse looks for the case of its own tower
     by name, and must find the one here and never a running round's. The boxes
     have their number painted on them, so theirs are real ones. ]]
local NO_TOWER = 90

local function junctionBox(index: number, kind: string, finish: ((any, any, any) -> ())?, board: string?)
	return function(at: CFrame, bin: any, common: any): (Instance?, boolean?)
		local Props = require(Server.Round.Campaign.TowerPuzzleProps)
		local height = CampaignConfig.TowerPuzzles.JunctionHeight
		local plan = { kind = kind, mount = "Ground", junction = at * CFrame.new(0, height, 0) }
		local box = Props.junction({ index = index } :: any, plan :: any, bin, { board = board })
		if finish then
			finish(Props, box, common)
		end
		return box.model, false
	end
end

--[[ One roll of the switches for the box and for the tag that names their order,
     as TowerPuzzles.rollFor makes one for the two of them. ]]
local function switchRoll(common: any): any
	local TowerOrder = require(Server.Level.Puzzles.TowerOrder)
	common.order = common.order or TowerOrder.generate(Random.new(), 3)
	return common.order
end

local function switchesUp(Props: any, box: any, common: any)
	local TowerOrder = require(Server.Level.Puzzles.TowerOrder)
	Props.setSwitches(box, TowerOrder.colours(switchRoll(common)), false)
end

local function solved(Props: any, box: any)
	Props.fitFuse(box)
	Props.setBox(box, "Ready")
end

function build.fuseInCase(at: CFrame, bin: any): (Instance?, boolean?)
	local Props = require(Server.Round.Campaign.TowerPuzzleProps)
	local case = Props.case(at, NO_TOWER, bin)
	Props.fuse(at.Position, NO_TOWER, bin).Parent = case
	return case, false
end

--[[ Where a carrier dropped it: flat on the bare floor, here turned side on. ]]
function build.fuseOnFloor(at: CFrame, bin: any): (Instance?, boolean?)
	local Props = require(Server.Round.Campaign.TowerPuzzleProps)
	local fuse = Props.fuse(at.Position, NO_TOWER + 1, bin)
	fuse:PivotTo(CFrame.new(fuse:GetPivot().Position) * at.Rotation)
	return fuse, false
end

-- A can of fuel or the key, where it stands or was dropped.
local function carried(what: string)
	return function(at: CFrame, bin: any): (Instance?, boolean?)
		local Props = require(Server.Round.Campaign.TowerPuzzleProps)
		local model = Props.load(what, at.Position, NO_TOWER, bin)
		model:PivotTo(CFrame.new(model:GetPivot().Position) * at.Rotation)
		return model, false
	end
end

local function cans(Props: any, box: any)
	Props.setCount(box, 1, 3)
end

-- What a box's screen says for a board with words of its own.
local function saying(look: string)
	return function(Props: any, box: any)
		Props.setBox(box, look)
	end
end

function build.codeNote(at: CFrame, bin: any): (Instance?, boolean?)
	local Props = require(Server.Round.Campaign.TowerPuzzleProps)
	local TowerCode = require(Server.Level.Puzzles.TowerCode)
	local print, page = TowerCode.surfaces(TowerCode.generate(Random.new(), 2))
	return Props.paper("Note", at, 2, print, page, bin), false
end

function build.switchTag(at: CFrame, bin: any, common: any): (Instance?, boolean?)
	local Props = require(Server.Round.Campaign.TowerPuzzleProps)
	local TowerOrder = require(Server.Level.Puzzles.TowerOrder)
	local print, page = TowerOrder.surfaces(switchRoll(common))
	return Props.paper("Tag", at, 3, print, page, bin), false
end

--[[ Finale's, on a map whose mast has no switch of its own. ]]
function build.powerSwitch(at: CFrame): (Instance?, boolean?)
	return require(Shared.Models.PowerSwitchModel).build(at), false
end

function build.flare(at: CFrame): (Instance?, boolean?)
	return service("ExtractionService"):flareModel(at), false
end

--[[ With its parachute, which lies out along its +X, to the player's right and a
     little back. The one frame is the crate's and the ground's under the canopy:
     the floor here is level. ]]
function build.supplyDrop(at: CFrame): (Instance?, boolean?)
	local ground = at * CFrame.Angles(0, math.rad(160), 0)
	return require(Server.Assets.SupplyCrateModel).build(ground, ground), false
end

--[[ The road side to the player, as a Tank holds it up to whoever it throws at:
     that is the rock's +Z. Up in the air, to be stood on its lowest point. ]]
function build.rock(at: CFrame): (Instance?, boolean?)
	local Tank = require(Server.Infected.Specials.Tank)
	return Tank.buildRock(at * CFrame.new(0, 10, 0) * CFrame.Angles(0, math.pi, 0)), false
end

function build.acid(at: CFrame): (Instance?, boolean?)
	return require(Server.Infected.Specials.Spitter).layPool(at.Position, Vector3.yAxis), false
end

function build.colony(at: CFrame): (Instance?, boolean?)
	local him = service("PlaceholderFactory"):buildInfectedRig("BacteriaMonster")
	local black = him ~= nil and BoneSkin.isWhole(him)
	if him then
		him:Destroy()
	end
	return require(Server.Infected.Specials.BacteriaMonster).grownColony(at.Position, Vector3.yAxis, black),
		false
end

function build.waste(at: CFrame): (Instance?, boolean?)
	return service("ProjectileService"):wasteModel(at.Position), false
end

--[[
	Not a model but a question, which only the real engine answers: Roblox's
	reference says a part's material does not show properly on a SpecialMesh, and
	not whether that goes for the built-in Sphere, which is the one way to an oval.
	So: a true ball and a stretched one, in Neon and in Glass. If a stretched one
	does not glow at night as the ball beside it does, no oval may be Neon.
]]
local BALL = 2.4
local BALL_COLOR = Color3.fromRGB(90, 220, 255)

local function ball(material: Enum.Material, stretched: boolean)
	return function(at: CFrame): (Instance?, boolean?)
		local part = Instance.new("Part")
		part.Size = if stretched then Vector3.new(BALL * 1.5, BALL, BALL) else Vector3.one * BALL
		part.CFrame = at * CFrame.new(0, BALL / 2, 0)
		part.Color = BALL_COLOR
		part.Material = material
		part.Transparency = if material == Enum.Material.Glass then 0.4 else 0
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if stretched then
			local oval = Instance.new("SpecialMesh")
			oval.MeshType = Enum.MeshType.Sphere
			oval.Parent = part
		else
			part.Shape = Enum.PartType.Ball
		end
		return part
	end
end

-- ── what there is ───────────────────────────────────────────────────────────

local CASINGS, MAGAZINES = AmmoConfig.CasingFolder, AmmoConfig.MagazineFolder

--[[ By set, left to right: what the label says (with a line break where it should
     break) and the builder. A set's `kind` says how its things lie. "loose" ones never
     stand on a floor in a round: they rest on their lowest point, side on. "pickup"
     ones have their disc of light round them. "puddle" ones lie on the floor, on its
     slope and round what is thin enough to stand in one. A single thing can `rest` as
     well, and `climb` hangs its label that many further up, clear of its fire.
     AmmoConfig's walrus round is not here, because this game has never built one: it
     is the owner's or it is nothing. ]]
local SETS = {
	Casings = {
		kind = "loose",
		{ "9MM", ammo(CASINGS, AmmoConfig.Casings["9mm"].model) },
		{ ".45", ammo(CASINGS, AmmoConfig.Casings["45acp"].model) },
		{ ".357", ammo(CASINGS, AmmoConfig.Casings["357"].model) },
		{ "5.56", ammo(CASINGS, AmmoConfig.Casings["556"].model) },
		{ "7.62", ammo(CASINGS, AmmoConfig.Casings["762"].model) },
		{ "12 GAUGE", ammo(CASINGS, AmmoConfig.Casings["12ga"].model) },
		{ "SPENT FLARE", ammo(CASINGS, AmmoConfig.Casings["flare"].model) },
	},
	Magazines = {
		kind = "loose",
		{ "PISTOL", ammo(MAGAZINES, AmmoConfig.Magazines.PistolMag.model) },
		{ "SPEED\nLOADER", ammo(MAGAZINES, AmmoConfig.Magazines.RevolverSpeedloader.model) },
		{ "SMG", ammo(MAGAZINES, AmmoConfig.Magazines.SmgMag.model) },
		{ "DRUM", ammo(MAGAZINES, AmmoConfig.Magazines.DrumMag.model) },
		{ "STANAG", ammo(MAGAZINES, AmmoConfig.Magazines.StanagMag.model) },
		{ "AK", ammo(MAGAZINES, AmmoConfig.Magazines.AkMag.model) },
		{ "MARKSMAN", ammo(MAGAZINES, AmmoConfig.Magazines.MarksmanMag.model) },
		{ "12 GAUGE\nSHELL", ammo(MAGAZINES, AmmoConfig.Magazines.ShotgunShell.model) },
		{ "FLARE\nSHELL", ammo(MAGAZINES, AmmoConfig.Magazines.FlareShell.model) },
		{ "ROCKET", ammo(MAGAZINES, AmmoConfig.Magazines.Rocket.model) },
	},
	Small = {
		kind = "pickup",
		{ "PAIN PILLS", pickup(SLOT.Pills, Enums.PillItem.PainPills) },
		{ "MOLOTOV", pickup(SLOT.Throwable, Enums.Throwable.Molotov) },
		{ "PIPE BOMB", pickup(SLOT.Throwable, Enums.Throwable.PipeBomb) },
		{ "ADRENALINE", pickup(SLOT.Pills, Enums.PillItem.Adrenaline) },
	},
	Large = {
		kind = "pickup",
		{ "DEFIB", pickup(SLOT.Health, Enums.HealthItem.Defibrillator) },
		{ "WASTE DRUM", pickup(SLOT.Throwable, Enums.Throwable.HazardousWaste) },
		{ "WALLY", build.wally },
		-- What an item the game has no model for is on the floor.
		{ "CRATE", pickup(SLOT.Throwable, "Crate") },
	},
	Weapons = {
		kind = "loose",
		{ "GLOCK 18", weapon(Enums.Weapon.Glock18) },
		{ "SAWN-OFF", weapon(Enums.Weapon.SawnOff) },
	},
	Books = {
		{ "EMBER", book(Enums.Enchant.Ember) },
		{ "FROSTBITE", book(Enums.Enchant.Frostbite) },
		{ "LEECH", book(Enums.Enchant.Leech) },
	},
	LastBook = { { "SAVAGE", book(Enums.Enchant.Savage) } },
	Fuses = {
		{ "FUSE CASE", build.fuseInCase },
		{ "FUSE", build.fuseOnFloor },
	},
	Carried = { { "FUEL\nCAN", carried("Can") }, { "KEY", carried("Key") } },
	LadderBoxes = {
		{ "BOX:\nFUEL", junctionBox(1, "Fuel", cans) },
		{ "BOX:\nNEEDS KEY", junctionBox(2, "Key") },
		{ "BOX:\nNO SIGNAL", junctionBox(3, "Panel", saying("NoSignal"), "Echo") },
		{ "BOX:\nOFF THE AIR", junctionBox(4, "Panel", saying("OffAir"), "Dial") },
		{ "BOX:\nENGINE OFF", junctionBox(5, "Panel", saying("EngineOff"), "Crank") },
	},
	Note = { { "CODE\nNOTE", build.codeNote } },
	Tag = { { "SWITCH\nTAG", build.switchTag } },
	Boxes = {
		{ "BOX:\nNO FUSE", junctionBox(1, "Fuse") },
		{ "BOX:\nLOCKED", junctionBox(2, "Code") },
		{ "BOX:\nSWITCH FAULT", junctionBox(3, "Switches", switchesUp) },
		{ "BOX:\nWIRING FAULT", junctionBox(4, "Panel") },
		{ "BOX:\nREADY", junctionBox(1, "Fuse", solved) },
	},
	Round = {
		{ "POWER\nSWITCH", build.powerSwitch },
		{ "LAST LIGHT\nFLARE", build.flare, climb = 2 },
		{ "TANK'S\nROCK", build.rock, rest = true },
		{ "SUPPLY\nDROP", build.supplyDrop },
	},
	Waste = { kind = "puddle", { "WASTE POOL", build.waste } },
	Colony = { kind = "puddle", { "BACTERIA\nCOLONY", build.colony } },
	Acid = { kind = "puddle", { "ACID POOL", build.acid } },
	Balls = {
		{ "BALL\nNEON", ball(Enum.Material.Neon, false) },
		{ "STRETCHED\nBALL NEON", ball(Enum.Material.Neon, true) },
		{ "BALL\nGLASS", ball(Enum.Material.Glass, false) },
		{ "STRETCHED\nBALL GLASS", ball(Enum.Material.Glass, true) },
	},
}

-- ── where it stands ─────────────────────────────────────────────────────────

--[[
	All of this is worked out as the player sees it from where they stand, so that
	one look takes in the lot. A place on their screen is a share of the distance: a
	thing `ahead` studs in front of them and x to their right is drawn x / ahead
	right of the middle, and as far above it as its height over their eye, over
	`ahead`. At the game's 70 degrees (CameraController) the screen ends 0.7 above
	and below the middle, and on a 16 by 10 one 1.12 to either side.
]]
local VIEW = table.freeze({
	Eye = 1.5, -- how far over a root Roblox's camera is
	Wide = 1.06, -- the farthest to a side and
	Low = -0.68, -- the farthest down that anything is put
	Text = 0.02, -- the height of a label's letters: 15 pixels on a screen 1080 high,
	Fixed = 7, -- of which this many never shrink, so a small window can be read as well
	Lines = 771, -- the pixels in a share of 1 on that screen
	Letter = 0.68, -- a capital's width, beside its height
	Whose = 0.72, -- the height of the line that says whose it is, beside the name's
	Gap = 0.008, -- between a thing and its label
	Climb = 1.15, -- how much further up a label goes for each one it climbs over, in labels
	Hidden = 0.15, -- how much of a thing may be behind others, all told; a label, never
	HiddenFlat = 0.5, -- and of a puddle, which is known by what is left of it
	-- What finds no place among the others by these gets a second try, and then
	Slack = 0.4, -- this much more of anything may be hidden,
	Climbs = 3, -- and a label can climb this many further up
})

--[[ The rows, in the order they are put up: what it is hardest to find room for goes
     first, and the four balls before what stands beside them. Each has how far ahead
     it is, from where to where across the screen its things are spread, how high a
     plinth each of them gets (`up`), and its sets, left to right. Labels start `climb`
     labels up and can climb `climbs` more, or one; `apart` spreads the things by their
     own widths and lets the labels sort themselves out above. ]]
local EVERYTHING = {
	{ ahead = 56, from = -0.7, to = -0.5, climb = 5, "Waste" },
	{ ahead = 56, from = -0.1, to = 0.1, climb = 2, "Colony" },
	{ ahead = 56, from = 0.52, to = 0.72, climb = 5, "Acid" },
	{ ahead = 22.5, from = -1.03, to = -0.66, "Books" },
	{ ahead = 22.5, from = 0.92, to = 1.03, "LastBook" },
	{ ahead = 82, from = -0.62, to = -0.27, apart = true, climbs = 2, "Boxes" },
	{ ahead = 82, from = 0.65, to = 0.88, apart = true, climbs = 2, "Balls" },
	{ ahead = 82, from = 0.27, to = 0.625, apart = true, climbs = 2, "Round" },
	{ ahead = 6.8, up = 0.4, from = -0.6, to = 0.6, "Casings" },
	{ ahead = 7.8, up = 0.9, from = -0.97, to = 0.97, "Magazines" },
	{ ahead = 16.2, from = -0.93, to = 0.93, "Small", "Large" },
	{ ahead = 22.5, from = -0.1, to = 0.095, "Note", "Tag" },
	{ ahead = 24.5, from = -0.565, to = 0.541, "Fuses" },
	{ ahead = 24.5, up = 0.4, from = -0.31, to = 0.812, "Weapons" },
}

local GROUPS = {
	pickups = {
		{ ahead = 7.8, from = -0.85, to = 0.85, "Small" },
		{ ahead = 16, from = -0.8, to = 0.8, "Large" },
	},
	puzzle = {
		{ ahead = 8.2, from = -1, to = -0.69, "Note" },
		{ ahead = 8.2, from = -0.3, to = 0.3, "Fuses" },
		{ ahead = 8.2, from = 0.75, to = 0.93, "Tag" },
		{ ahead = 19.5, from = -0.57, to = 0.63, apart = true, "Boxes" },
	},
	ladder = {
		{ ahead = 8.2, from = -0.3, to = 0.3, "Carried" },
		{ ahead = 19.5, from = -0.57, to = 0.63, apart = true, "LadderBoxes" },
	},
	round = { { ahead = 20.5, from = -0.98, to = 0.8, "Round" } },
	books = { { ahead = 6.5, from = -0.7, to = 0.7, "Books", "LastBook" } },
	ammo = {
		{ ahead = 4.6, up = 2.5, from = -0.75, to = 0.75, "Casings" },
		{ ahead = 5.8, up = 3, from = -0.95, to = 0.95, "Magazines" },
	},
	floors = {
		{ ahead = 10, from = -0.85, to = 0.85, "Balls" },
		{ ahead = 56, from = -0.92, to = 0.92, "Waste", "Colony", "Acid" },
	},
	weapons = { { ahead = 4.6, up = 2.9, from = -0.75, to = 0.75, "Weapons" } },
}
-- The order they are named in when a value is none of them.
local GROUP_NAMES = { "pickups", "puzzle", "ladder", "round", "books", "ammo", "floors", "weapons" }

local GROUND = table.freeze({
	--[[ A floor is looked for this far over and under the player's own: a step or a
	     slope is found, a table top is not (PoseLineup's numbers). ]]
	Above = 2.5,
	Below = 3.5,
	Level = 0.4, -- how much of it may be out of line under one thing
	Lift = 0.45, -- how far over it a thing's room starts, so that a curb is no wall
	Thin = 3, -- what is no wider than this can stand in a puddle, as a lamp post does in a round
	Apart = 0.3, -- the room kept round everything
	Nearest = 3.5, -- as close to the player as anything is put
})

--[[ Where a thing goes when its own place in the row is no good (a wall, a car, a
     lamp post in the way): round that place, nearest first, and sooner to the side
     than out of the row. ]]
local NUDGES = {}
for _, side in { 0, 1, 2, 3.5, 5, 7, 10, 14, 19, 25, 32, 40 } do
	for _, back in { 0, 1.5, 3, 5, 8, 12, 17, 23, 30, 38, 47, 57 } do
		for _, x in if side == 0 then { 0 } else { side, -side } do
			for _, ahead in if back == 0 then { 0 } else { back, -back } do
				table.insert(NUDGES, { x = x, ahead = ahead, cost = side + back * 1.5, order = #NUDGES })
			end
		end
	end
end
table.sort(NUDGES, function(a, b)
	if a.cost ~= b.cost then
		return a.cost < b.cost
	end
	return a.order < b.order
end)

local function flatOf(direction: Vector3): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
end

--[[ What is looked through for floors, walls and the view: the survivors, the
     horde, and this lineup. ]]
local function notScenery(folder: Instance): { Instance }
	local out: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(out, player.Character)
		end
	end
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(out, horde)
	end
	return out
end

--[[ The box round everything in `parts` that can be seen, along `frame`'s axes. ]]
local function extentsOf(parts: { Instance }, frame: CFrame): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in parts do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local box, half = frame:ToObjectSpace(part.CFrame), part.Size / 2
			local reach = box.RightVector:Abs() * half.X
				+ box.UpVector:Abs() * half.Y
				+ box.LookVector:Abs() * half.Z
			low = low:Min(box.Position - reach)
			high = high:Max(box.Position + reach)
		end
	end
	return low, high
end

--[[ The point of `parts` that is highest on the player's screen, for a model that stands
     `ahead` of them: how high it is, and how far back toward them. Under their eye that
     is the far edge of a thing's top (a lid that stands open at the back), over it the
     near one. ]]
local function crestOf(parts: { BasePart }, stage: CFrame, ahead: number, eye: number): Vector3
	local crest, best = Vector3.zero, -math.huge
	for _, part in parts do
		local low, high = extentsOf({ part }, stage)
		local back = if high.Y < eye then low.Z else high.Z
		local up = (high.Y - eye) / math.max(ahead - back, 1)
		if up > best then
			crest, best = Vector3.new(0, high.Y, back), up
		end
	end
	return crest
end

type Card = { left: number, right: number, bottom: number, top: number, ahead: number }

--[[ What a thing standing at (x, ahead) covers of the screen: out to the corners of
     the box round it, down to where it meets the floor in front, and up to its crest.
     A puddle is round: the near corners of its box are bare floor. ]]
local function cardOf(
	low: Vector3,
	high: Vector3,
	crest: Vector3,
	x: number,
	ahead: number,
	eye: number,
	round: boolean
): Card
	local near, far = math.max(ahead - high.Z, 1), ahead - low.Z
	local card = {
		left = math.min((x + low.X) / near, (x + low.X) / far),
		right = math.max((x + high.X) / near, (x + high.X) / far),
		bottom = (math.max(low.Y, 0) - eye) / near,
		top = (crest.Y - eye) / math.max(ahead - crest.Z, 1),
		ahead = ahead,
	}
	if round then
		local middle = x + (low.X + high.X) / 2
		local toward = math.atan2(middle, ahead)
		local half = math.asin(math.min((high.X - low.X) / 2 / math.sqrt(middle * middle + ahead * ahead), 1))
		card.left, card.right = math.tan(toward - half), math.tan(toward + half)
	end
	return card
end

local function overlap(a: Card, b: Card): number
	local wide = math.min(a.right, b.right) - math.max(a.left, b.left)
	local tall = math.min(a.top, b.top) - math.max(a.bottom, b.bottom)
	return if wide > 0 and tall > 0 then wide * tall else 0
end

local function areaOf(card: Card): number
	return math.max((card.right - card.left) * (card.top - card.bottom), 1e-6)
end

--[[ How wide and how high a label is on the screen: its longest line, and its
     lines with the smaller one under them that says whose the model is. ]]
local function textSize(words: string, whose: string?): (number, number)
	local lines = string.split(words, "\n")
	local longest = 0
	for _, line in lines do
		longest = math.max(longest, #line)
	end
	return longest * VIEW.Letter * VIEW.Text, (#lines + (if whose then VIEW.Whose else 0)) * VIEW.Text
end

-- ── a model and its label ───────────────────────────────────────────────────

-- What a model can bring that is not a look. One the owner supplied can hold anything.
local NOT_LOOKS = table.freeze({
	"LuaSourceContainer",
	"Sound",
	"AudioPlayer",
	"Explosion",
	"ProximityPrompt",
	"ClickDetector",
	"DragDetector",
	"Highlight",
	"Humanoid",
})

--[[ Down to its looks. What is left is held where it is, and nothing that walks,
     shoots, reaches or looks for a tag can find it. Lights, particles, beams and
     lettering are looks. ]]
local function inert(body: Model)
	for _, instance in body:GetDescendants() do
		for _, class in NOT_LOOKS do
			if instance:IsA(class) then
				instance:Destroy()
				break
			end
		end
		for _, tag in CollectionService:GetTags(instance) do
			CollectionService:RemoveTag(instance, tag)
		end
		for name in instance:GetAttributes() do
			instance:SetAttribute(name, nil)
		end
		if instance:IsA("BasePart") then
			instance.Anchored = true
			instance.CanCollide = false
			instance.CanTouch = false
			instance.CanQuery = false
		end
	end
end

-- A part of a puddle's that is thinner than this any way is a stalk, a skin or a drop.
local STALK = 1.5
-- What of a pickup is no higher than this is on the floor round it: its glow, a spill.
local FILM = 0.15

--[[ One entry of a set for `row`, built, inert and measured on the stage, whose own
     axes are the player's: X to their right, Z back toward them. Everything it makes
     goes in `bin`. ]]
local function make(field: any, row: any, set: any, entry: any, bin: any, common: any): any
	local stage: CFrame = field.stage
	local model, yours = entry[2](stage * CFrame.Angles(0, math.pi, 0), bin, common)
	if typeof(model) ~= "Instance" then
		error("nothing was built", 0)
	end
	local body = bin:add(Instance.new("Model"))
	body.Name = string.gsub(entry[1], "\n", " ")
	model.Parent = body
	inert(body)

	local low, high = extentsOf(body:GetDescendants(), stage)
	if low.X > high.X then
		error("there is nothing of it to see", 0)
	end
	if set.kind == "loose" and high.Z - low.Z > high.X - low.X then
		body:PivotTo(stage * CFrame.Angles(0, math.rad(90), 0) * stage:ToObjectSpace(body:GetPivot()))
		low, high = extentsOf(body:GetDescendants(), stage)
	end
	local function shown(keep: (part: BasePart) -> boolean): { BasePart }
		local out = {}
		for _, part in body:GetDescendants() do
			if part:IsA("BasePart") and part.Transparency < 1 and keep(part) then
				table.insert(out, part)
			end
		end
		return out
	end

	-- What of it the player has to see, which is all of it but for these two.
	local seen = shown(function()
		return true
	end)
	local core = nil
	if set.kind == "pickup" then
		local item = shown(function(part)
			local _, top = extentsOf({ part }, stage)
			return top.Y > FILM
		end)
		seen = if #item > 0 then item else seen
	elseif set.kind == "puddle" and model:IsA("BasePart") then
		core = { extentsOf({ model }, stage) }
		-- A stalk that stands up out of it hides nothing: it is as high as its bulk.
		seen = shown(function(part)
			return part == model or math.min(part.Size.X, part.Size.Y, part.Size.Z) >= STALK
		end)
	end
	-- What splashed off a puddle counts for how wide it is, and not for how high.
	local seenLow, seenHigh = low, high
	if not core then
		seenLow, seenHigh = extentsOf(seen, stage)
	end
	local lift = Vector3.yAxis * (if set.kind == "loose" or entry.rest then -low.Y else 0)
	local whose = if yours == nil then nil elseif yours then "yours" else "ours"
	local wide, tall = textSize(entry[1], whose)
	return {
		name = body.Name,
		words = entry[1],
		whose = whose,
		body = body,
		lift = lift.Y,
		-- The room it takes, and what of it the player has to see.
		low = low + lift,
		high = high + lift,
		seenLow = seenLow + lift,
		seenHigh = seenHigh + lift,
		crest = crestOf(seen, stage, row.ahead, field.eye - lift.Y - (row.up or 0)) + lift,
		climb = entry.climb or 0,
		-- What has to have the floor to itself: a puddle, and not what splashed off it.
		core = core,
		textWide = wide,
		textTall = tall,
	}
end

--[[ The name over a model, and under it whose it is. It hangs where the player sees
     it just over the model, a line further up for each `level`, with a thread down
     to what it names; and it is as big as it has to be to be read from there. ]]
local function addLabel(thing: any, at: CFrame, ahead: number, level: number)
	local holder = Instance.new("Part")
	holder.Name = "Label"
	holder.Size = Vector3.one * 0.2
	holder.CFrame = at
	holder.Transparency = 1
	holder.CastShadow = false
	holder.Parent = thing.body

	local gui = Instance.new("BillboardGui")
	gui.Name = "FL_ModelLabel"
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	local tall = thing.textTall * (1 + level * VIEW.Climb)
	local function size(share: number): (number, number)
		local fixed = share / VIEW.Text * VIEW.Fixed
		return (share - fixed / VIEW.Lines) * ahead, fixed
	end
	local wide, widePixels = size(thing.textWide * 1.5)
	local high, highPixels = size(tall)
	gui.Size = UDim2.new(wide, widePixels, high, highPixels)

	local lines = thing.textTall / VIEW.Text
	local function line(words: string, color: Color3, from: number, share: number)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0, from / lines * thing.textTall / tall)
		label.Size = UDim2.fromScale(1, share / lines * thing.textTall / tall)
		label.Font = Enum.Font.GothamBold
		label.Text = words
		label.TextColor3 = color
		label.TextScaled = true
		label.TextStrokeTransparency = 0.2
		label.Parent = gui
	end
	local named = if thing.whose then lines - VIEW.Whose else lines
	line(thing.words, Color3.new(1, 1, 1), 0, named)
	if thing.whose then
		local color = if thing.whose == "yours"
			then Color3.fromRGB(255, 190, 80)
			else Color3.fromRGB(196, 202, 210)
		line(thing.whose, color, named, VIEW.Whose)
	end
	if level > 0 then
		local thread = Instance.new("Frame")
		thread.BorderSizePixel = 0
		thread.BackgroundColor3 = Color3.new(1, 1, 1)
		thread.BackgroundTransparency = 0.4
		thread.AnchorPoint = Vector2.new(0.5, 0)
		thread.Position = UDim2.fromScale(0.5, thing.textTall / tall)
		thread.Size = UDim2.new(0, 1, 1 - thing.textTall / tall, 0)
		thread.Parent = gui
	end
	gui.Parent = holder
end

-- ── finding each one a place ────────────────────────────────────────────────

--[[ `field`, below, is one lineup's ground (fieldAt): `frame`, on the floor under the
     player and looking where they look; `from`, where they see from, and `eye`, how
     high over that floor it is; `rays`, `room` and `probe`, to feel for floors and
     walls with; `stage`, where things are built; and `placed`, what stands already. ]]

--[[ Whether something is in the box from `low` to `high` over `stand`, but for the
     floor and what is no higher than a curb. Asked of the parts' real shapes and not
     of the boxes round them: one mesh can be a whole street of houses. ]]
local function taken(field: any, stand: CFrame, low: Vector3, high: Vector3, flat: boolean): boolean
	local top = if flat then 3 else math.max(high.Y, 1)
	local probe: Part = field.probe
	probe.Size = Vector3.new(high.X - low.X, top - GROUND.Lift, high.Z - low.Z)
	probe.CFrame = stand * CFrame.new((low.X + high.X) / 2, (top + GROUND.Lift) / 2, (low.Z + high.Z) / 2)
	for _, other in Workspace:GetPartsInPart(probe, field.room) do
		local size = other.Size
		if not other.CanCollide and other.Transparency > 0.9 then
			continue -- a zone or a trigger, which nobody sees
		end
		if not flat or math.max(size.X, size.Z) > GROUND.Thin then
			return true
		end
	end
	return false
end

--[[ The floor at (x, ahead) as a frame to stand a thing in, or nil where it is not
     level enough under all of it, or there is none. `flat` leans with the slope. ]]
local function floorAt(
	field: any,
	x: number,
	ahead: number,
	low: Vector3,
	high: Vector3,
	flat: boolean
): CFrame?
	local down = Vector3.new(0, -(GROUND.Above + GROUND.Below), 0)
	local over = field.frame * Vector3.new(x, GROUND.Above, -ahead)
	local hit = Workspace:Raycast(over, down, field.rays)
	if not hit then
		return nil
	end
	local stand = field.frame.Rotation + hit.Position
	if flat then
		local right = stand.RightVector
		stand = CFrame.fromMatrix(hit.Position, (right - hit.Normal * right:Dot(hit.Normal)).Unit, hit.Normal)
	end
	for _, side in { low.X, high.X } do
		for _, back in { low.Z, high.Z } do
			local corner = stand * Vector3.new(side * 0.85, 0, back * 0.85)
			local under = Workspace:Raycast(corner + Vector3.yAxis * GROUND.Above, down, field.rays)
			if not under or math.abs(under.Position.Y - corner.Y) > GROUND.Level then
				return nil
			end
		end
	end
	return stand
end

-- Whether the player sees the middle and both sides of it from where they stand.
local function inSight(field: any, stand: CFrame, low: Vector3, high: Vector3): boolean
	local middle = Vector3.new((low.X + high.X) / 2, math.max((low.Y + high.Y) / 2, 0.6), 0)
	for _, side in { -0.35, 0, 0.35 } do
		local point = stand * (middle + Vector3.xAxis * (high.X - low.X) * side)
		if Workspace:Raycast(field.from, point - field.from, field.rays) then
			return false
		end
	end
	return true
end

--[[ How much of `thing` is behind `other`: the thing in front of it, and the label,
     which is drawn over everything and so can cover what is nearer too. ]]
local function hiddenBy(thing: any, other: any): number
	local behind = if other.card.ahead < thing.card.ahead then overlap(thing.card, other.card) else 0
	return (behind + overlap(thing.card, other.label)) / areaOf(thing.card)
end

--[[ Whether `spot` can be seen among what stands, and leaves all of that to be seen,
     give or take `slack`. ]]
local function allSeen(field: any, spot: any, slack: number): boolean
	local gone = 0
	for _, other in field.placed do
		if overlap(spot.label, other.label) > 0 then
			return false
		end
		gone += hiddenBy(spot, other)
		if gone > spot.spare + slack or hiddenBy(other, spot) > math.max(other.spare + slack, 0) then
			return false
		end
	end
	spot.gone = gone
	return true
end

--[[ How `thing` would stand at (x, ahead) in `row`, or nil when it would be out of
     the player's view, in the way of what stands already, off the level, in a wall
     or behind one. `lax` is the second try. ]]
local function spotAt(field: any, thing: any, x: number, ahead: number, row: any, lax: boolean): any
	local rise = Vector3.yAxis * (row.up or 0)
	local low, high = thing.low + rise, thing.high + rise
	if ahead - high.Z < GROUND.Nearest then
		return nil
	end
	local flat = thing.core ~= nil
	local card =
		cardOf(thing.seenLow + rise, thing.seenHigh + rise, thing.crest + rise, x, ahead, field.eye, flat)
	local middle = (card.left + card.right) / 2
	local half = math.max((card.right - card.left) / 2, thing.textWide / 2)
	if middle - half < -VIEW.Wide or middle + half > VIEW.Wide or card.bottom < VIEW.Low then
		return nil
	end

	local spot = {
		card = card,
		-- How much more of it may go behind other things.
		spare = if thing.core then VIEW.HiddenFlat else VIEW.Hidden,
		left = x + low.X - GROUND.Apart,
		right = x + high.X + GROUND.Apart,
		near = ahead - high.Z - GROUND.Apart,
		far = ahead - low.Z + GROUND.Apart,
	} :: any
	for _, other in field.placed do
		if
			spot.left < other.right
			and other.left < spot.right
			and spot.near < other.far
			and other.near < spot.far
		then
			return nil
		end
	end
	local first = (row.climb or 0) + thing.climb
	local last = first + (row.climbs or 1) + (if lax then VIEW.Climbs else 0)
	-- Half a letter's room to either side, or two names beside each other read as one.
	local reach = (thing.textWide + VIEW.Letter * VIEW.Text) / 2
	for level = first, last do
		local bottom = card.top + VIEW.Gap + level * VIEW.Climb * thing.textTall
		spot.level = level
		spot.label = {
			left = middle - reach,
			right = middle + reach,
			bottom = bottom,
			top = bottom + thing.textTall,
			ahead = ahead,
		}
		if allSeen(field, spot, if lax then VIEW.Slack else 0) then
			break
		elseif level == last then
			return nil
		end
	end

	local coreLow, coreHigh = low, high
	if thing.core then
		coreLow, coreHigh = thing.core[1], thing.core[2]
	end
	local stand = floorAt(field, x, ahead, coreLow, coreHigh, flat)
	if
		not stand
		or taken(field, stand, coreLow, coreHigh, flat)
		or not inSight(field, stand, coreLow, coreHigh)
	then
		return nil
	end
	spot.stand = stand
	spot.ahead = ahead
	return spot
end

--[[ The place for `thing` that is nearest to its own in the row. What finds none where
     everything can be seen is sooner half hidden than left out. ]]
local function findSpot(field: any, thing: any, x: number, row: any): any
	for _, lax in { false, true } do
		for _, nudge in NUDGES do
			local spot = spotAt(field, thing, x + nudge.x, row.ahead + nudge.ahead, row, lax)
			if spot then
				return spot
			end
		end
	end
	return nil
end

--[[ Puts it there: the model, the plinth under it and the label over it. ]]
local function putUp(field: any, thing: any, spot: any, up: number)
	local body: Model = thing.body
	local rested = spot.stand * CFrame.new(0, up + thing.lift, 0)
	body:PivotTo(rested * field.stage:ToObjectSpace(body:GetPivot()))
	if up > 0 then
		local plinth = Instance.new("Part")
		plinth.Name = "Plinth"
		plinth.Size = Vector3.new(thing.high.X - thing.low.X + 0.24, up, thing.high.Z - thing.low.Z + 0.24)
		plinth.CFrame = spot.stand
			* CFrame.new((thing.low.X + thing.high.X) / 2, up / 2, (thing.low.Z + thing.high.Z) / 2)
		plinth.Color = Color3.fromRGB(118, 122, 128)
		plinth.Material = Enum.Material.SmoothPlastic
		plinth.TopSurface = Enum.SurfaceType.Smooth
		plinth.BottomSurface = Enum.SurfaceType.Smooth
		plinth.Parent = body
	end
	-- The cards are drawn for level ground: up or down a slope the label goes with the thing.
	local label: Card = spot.label
	local bottom = spot.card.top + VIEW.Gap
	local at = Vector3.new((label.left + label.right) / 2, (bottom + label.top) / 2, 0) * spot.ahead
	local height = spot.stand.Position.Y - field.frame.Position.Y + field.eye + at.Y
	addLabel(thing, field.frame * CFrame.new(at.X, height, -spot.ahead), spot.ahead, spot.level)
	inert(body)
	body.Parent = field.folder

	spot.spare -= spot.gone
	for _, other in field.placed do
		other.spare -= hiddenBy(other, spot)
	end
	table.insert(field.placed, spot)
end

--[[ Where each of a row's things goes when nothing is in the way: spread evenly
     from one end of the row to the other, by the room each takes on the screen. ]]
local function spread(row: any, things: { any }): { number }
	local widths, total = {}, 0
	for index, thing in things do
		local wide = (thing.high.X - thing.low.X) / row.ahead
		widths[index] = if row.apart then wide else math.max(wide, thing.textWide)
		total += widths[index]
	end
	local gap = if #things > 1 then (row.to - row.from - total) / (#things - 1) else 0
	local at = if #things > 1 then row.from else (row.from + row.to - total) / 2
	local out = {}
	for index, thing in things do
		out[index] = (at + widths[index] / 2) * row.ahead - (thing.low.X + thing.high.X) / 2
		at += widths[index] + gap
	end
	return out
end

-- ── the lineup ──────────────────────────────────────────────────────────────

-- What stands now: everything it made and everything it listens to, or nil.
local standing = nil

local function clear(): boolean
	local current = standing
	standing = nil
	if not current then
		return false
	end
	current:destroy()
	return true
end

local function firstBody(): (Player?, BasePart?)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return player, root
		end
	end
	return nil, nil
end

--[[ The ground a lineup is laid out on. The stage is a slab of level floor high
     over the map, where each model is built and measured before it is carried to
     its spot: a builder that feels for the floor finds one there, as it would in
     a round, and nothing of the map's. ]]
local function fieldAt(root: BasePart, folder: Folder): any
	local ignore = notScenery(folder)
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Exclude
	rays.FilterDescendantsInstances = ignore
	rays.RespectCanCollide = true
	rays.IgnoreWater = true
	local room = OverlapParams.new()
	room.FilterType = Enum.RaycastFilterType.Exclude
	room.FilterDescendantsInstances = ignore

	local floor = Workspace:Raycast(root.Position, Vector3.new(0, -12, 0), rays)
	local origin = if floor then floor.Position else root.Position - Vector3.yAxis * 3
	local frame = CFrame.lookAt(origin, origin + flatOf(root.CFrame.LookVector))
	local from = root.Position + Vector3.yAxis * VIEW.Eye

	local stage = frame + Vector3.yAxis * 1500
	local slab = Instance.new("Part")
	slab.Name = "Stage"
	slab.Size = Vector3.new(120, 1, 120)
	slab.CFrame = stage * CFrame.new(0, -0.5, 0)
	slab.Anchored = true
	slab.Transparency = 1
	slab.Parent = folder

	local probe = Instance.new("Part")
	probe.Name = "Probe"
	probe.Anchored = true
	probe.CanCollide = false
	probe.CanTouch = false
	probe.Transparency = 1
	probe.CFrame = stage
	probe.Parent = folder

	return {
		folder = folder,
		frame = frame,
		from = from,
		eye = from.Y - origin.Y,
		rays = rays,
		room = room,
		stage = stage,
		slab = slab,
		probe = probe,
		placed = {},
	}
end

--[[ Builds what `rows` name and stands it up. Answers how many there were and how
     many stand, which are the owner's, what could not be built and what there was
     no room for. ]]
local function standUp(rows: { any }, field: any, trove: any): any
	local result = { asked = 0, stand = 0, yours = {}, broken = {}, homeless = {} }
	local common = {}
	for _, row in rows do
		local things = {}
		-- ipairs: a row and a set hold their own settings beside their lists.
		for _, name in ipairs(row) do
			for _, entry in ipairs(SETS[name]) do
				result.asked += 1
				local bin = Trove.new()
				local ok, thing = pcall(make, field, row, SETS[name], entry, bin, common)
				if ok then
					trove:add(bin)
					table.insert(things, thing)
				else
					bin:destroy()
					local words = string.gsub(entry[1], "\n", " ")
					table.insert(result.broken, string.format("%s (%s)", words, tostring(thing)))
				end
			end
		end

		for index, x in spread(row, things) do
			local thing = things[index]
			local spot = findSpot(field, thing, x, row)
			if spot then
				putUp(field, thing, spot, row.up or 0)
				result.stand += 1
				if thing.whose == "yours" then
					table.insert(result.yours, thing.name)
				end
			else
				thing.body:Destroy()
				table.insert(result.homeless, thing.name)
			end
		end
	end
	return result
end

local function buildLineup(rows: { any }): (string, string)
	local player, root = firstBody()
	if not player or not root then
		return "refused", "no player has a body with a HumanoidRootPart to stand the models in front of"
	end
	clear()

	local trove = Trove.new()
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = Workspace
	trove:add(folder)
	standing = trove

	-- The puzzle's props come by way of Campaign's own folder, which stays if it was there.
	local world = CampaignConfig.Models.WorldFolder
	local campaign = Workspace:FindFirstChild(world)
	local field = fieldAt(root, folder)
	local ok, result = pcall(standUp, rows, field, trove)
	field.slab:Destroy()
	field.probe:Destroy()
	local made = Workspace:FindFirstChild(world)
	if made and not campaign then
		made:Destroy()
	end
	if not ok then
		clear()
		return "refused", "the lineup threw, and none of it stands: " .. tostring(result)
	end
	if standing ~= trove then
		return "refused", "it was cleared while it was being built"
	end

	local round = Registry.find("RoundService")
	if round and round.roundEnded then
		trove:add(round.roundEnded:connect(clear))
	end
	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		trove:add(maps.mapChanged:connect(clear))
	end
	-- A server that empties mid-round goes back to the lobby without a roundEnded.
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		if Workspace:GetAttribute(Attributes.Game.RoundState) == Enums.RoundState.Lobby then
			clear()
		end
	end)
	trove:add(task.delay(LASTS, clear))

	local text = string.format("%d of %d stand in front of %s", result.stand, result.asked, player.Name)
	text ..= if #result.yours == 0
		then "; all of them are ours"
		elseif #result.yours == result.stand then "; all of them are yours"
		else string.format("; yours: %s; the rest are ours", table.concat(result.yours, ", "))
	if #result.broken > 0 then
		text ..= "; could not be built: " .. table.concat(result.broken, "; ")
	end
	if #result.homeless > 0 then
		text ..= string.format(
			"; no room for: %s (stand in the open, facing the longest way, and ask again)",
			table.concat(result.homeless, ", ")
		)
	end
	return "done",
		text .. "; Models:off clears them, and so do the end of the round or the map, and ten minutes"
end

--[[
	What one Models value asks for. `argument` is everything after "Models:" (nil
	for a bare "Models"); the first argument, the whole FL_DebugTest value, is
	TestSwitches' to print. Returns "done" or "refused" and the line to show.
]]
function ModelLineup.run(_value: string, argument: string?): (string, string)
	if not RunService:IsStudio() then
		return "refused", "the Models switch only runs in Studio"
	end
	local wanted = string.lower(string.match(argument or "", "^%s*(.-)%s*$") or "")
	if wanted == "off" then
		return "done", if clear() then "all of them are gone" else "nothing to clear"
	end
	if wanted == "" then
		return buildLineup(EVERYTHING)
	end
	local rows = GROUPS[wanted]
	if not rows then
		return "refused",
			string.format(
				"no group is called %q; they are Models (all of them), Models:%s and Models:off",
				argument,
				table.concat(GROUP_NAMES, ", Models:")
			)
	end
	return buildLineup(rows)
end

--[[ Everything this file made goes, silently. TestSwitches calls it as it is
     destroyed, so a Play session that ends leaves nothing behind. ]]
function ModelLineup.clear()
	clear()
end

return ModelLineup
