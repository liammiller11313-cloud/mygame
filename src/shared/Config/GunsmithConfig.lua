--!strict
--[[
	GunsmithConfig — what can be put on a gun at the workbench, what it does and what it costs.

	── HOW ONE GETS A PART ─────────────────────────────────────────────────────
	Levels open it, Dollars buy it. Every gun has a level of its own, which goes up by using that
	gun: kills are most of it, and a wave lived through with it in the hands counts too. A part is
	bought ONCE and is then there for every gun that takes it; each gun still needs the level for
	it by itself. So a new gun is a reason to start at the bottom of its block of cartridges again,
	and never a reason to pay twice for the same red dot.

	── AND WHAT ONLY LOOKS GOOD ────────────────────────────────────────────────
	Paint and charms cost SCRIP, the money of ProgressionConfig, and never Dollars. Somebody who wants
	a walrus on a rifle must not have to choose between that and the rifle. Scrip comes from getting
	somewhere, so what one sees on a gun says how far its owner has come.

	Every one of them takes both, first the level and then its price: a level opens a paint, and does
	not hand it over. (That is the owner's rule. Until alpha 76 six of them came with a level for nothing.)

	It has to pay as well as cost. So every level a gun reaches is worth Scrip in the hand, and six of
	the looks are what a gun is known by on its way up (`Marks`): a first can, the dog tags, Little
	Wally, the tiger, Gold Wally and at the end the gold. None of those costs more than its gun has paid
	by the time it opens, but for the first two, which cost next to nothing: whoever has saved up has
	it on the spot. A first evening pays for a paint of one's own choosing, and the whole shelf costs
	about as much as the pass (scripts/economy.py holds all of that).

	── EVERY PART GIVES SOMETHING AND COSTS SOMETHING ──────────────────────────
	Parts count in every mode, against players as well, so none of them may simply be better than
	the plain gun. What they move is handling: how a gun kicks, how fast it comes up, how wide it
	shoots from the hip, how far, how loud. That is where a gun's character is, and where a change
	can be felt without a rule of docs/WEAPON_BALANCE.md giving way.

	No part changes damage, pellets or what a round goes through. A Common has 50 health and an
	M4A1 does 15, so more damage is nothing for a long while and then everything: see the head of
	RequisitionConfig, which turned down the same idea for the same reason. The three things that do
	move the number of bodies a second (magazine, rate of fire, reload) are held by a limit, and
	GunBuild works it out for whatever is on the gun, so no pile of parts gets past it.

	── THE TABLES ──────────────────────────────────────────────────────────────
	`gives` and `costs` are pairs of a field of WeaponDefinition and what it is multiplied by. Which
	of the two a line stands under is for whoever reads it, and for the check in
	scripts/weapon_balance.py: a part with nothing under `costs` fails it.

	Everything here is data. What a build is and what it makes of a gun is Shared/Util/GunBuild;
	where a part sits on a gun is Config/GunSeats; who may have what is the server's.
]]

export type Part = {
	id: string,
	slot: string,
	name: string,
	-- One short line for the tag: what it is good for, in a player's words.
	blurb: string,
	price: number, -- in Dollars
	level: number, -- of the gun it is to go on
	gives: { { any } },
	costs: { { any } },
	-- What is not multiplied. `zoom` is the widest view it leaves when aimed (WeaponDefinition.aimFov),
	-- `closer` takes that many degrees off it, and stops where a gun begins to look like one with a scope.
	zoom: number?,
	closer: number?,
	scope: string?,
	optic: boolean?,
	quiet: number?,
	torch: number?,
	laser: boolean?,
}

export type Paint = {
	id: string,
	name: string,
	price: number, -- in Scrip, and paid when the gun has come far enough. (0 would be free with the level.)
	level: number,
	--[[ Which coat it is laid on with (Shared/Util/GunPaint). The first color is all of a plain one;
	     a pattern has both. ]]
	pattern: string,
	first: Color3,
	second: Color3,
	--[[ It lies under a lamp of THE LONG NIGHT (SeasonConfig) and is not sold at the bench. `like` is the pattern it
	     wears until its own has been imported (models/Paint-3.glb). ]]
	season: boolean?,
	like: string?,
}

export type Charm = {
	id: string,
	name: string,
	price: number, -- in Scrip, as a paint's
	level: number,
	season: boolean?, -- as a paint's
}

local NewGuns = require(script.Parent.Parent.Util.NewGuns)

local GunsmithConfig = {}

-- The places on a gun, in the order the tapes are read in: from what one looks through to what is inside.
GunsmithConfig.Slots = table.freeze({ "Sight", "Muzzle", "Grip", "Mag", "Stock", "Action" })
GunsmithConfig.SlotNames = table.freeze({
	Sight = "SIGHT",
	Muzzle = "MUZZLE",
	Grip = "GRIP",
	Mag = "MAGAZINE",
	Stock = "STOCK",
	Action = "ACTION",
})

-- ── the parts ───────────────────────────────────────────────────────────────

local function part(definition: Part): Part
	for _, change in definition.gives do
		table.freeze(change)
	end
	for _, change in definition.costs do
		table.freeze(change)
	end
	table.freeze(definition.gives)
	table.freeze(definition.costs)
	return table.freeze(definition) :: any
end

GunsmithConfig.Parts = table.freeze({
	-- ── sights ──
	RedDot = part({
		id = "RedDot",
		slot = "Sight",
		name = "RED DOT",
		blurb = "A dot you find at once.",
		price = 900,
		level = 2,
		gives = { { "aimTime", 0.92 }, { "spreadAim", 0.92 } },
		costs = { { "drawTime", 1.1 }, { "spreadHip", 1.05 } },
		optic = true,
	}),
	Holo = part({
		id = "Holo",
		slot = "Sight",
		name = "HOLO SIGHT",
		blurb = "A wide window and a steady ring.",
		price = 1500,
		level = 5,
		gives = { { "spreadAim", 0.86 }, { "bloomPerShot", 0.92 } },
		costs = { { "aimTime", 1.05 }, { "drawTime", 1.05 } },
		closer = 5,
		optic = true,
	}),
	Prism = part({
		id = "Prism",
		slot = "Sight",
		name = "3X PRISM",
		blurb = "Brings them closer.",
		price = 2200,
		level = 8,
		gives = { { "spreadAim", 0.78 } },
		costs = { { "aimTime", 1.14 }, { "aimWalkSpeedScale", 0.92 } },
		zoom = 40,
		optic = true,
	}),
	Scope = part({
		id = "Scope",
		slot = "Sight",
		name = "LONG SCOPE",
		blurb = "For the ones at the end of the street.",
		price = 2800,
		level = 12,
		gives = { { "spreadAim", 0.68 } },
		costs = { { "aimTime", 1.24 }, { "drawTime", 1.1 }, { "spreadHip", 1.1 } },
		zoom = 26,
		scope = "MilDot",
		optic = true,
	}),

	-- ── on the muzzle ──
	FlashHider = part({
		id = "FlashHider",
		slot = "Muzzle",
		name = "FLASH HIDER",
		blurb = "You still see after the shot.",
		price = 500,
		level = 2,
		gives = { { "muzzleFlashSize", 0.3 }, { "recoilHorizontal", 0.92 } },
		costs = { { "drawTime", 1.03 } },
	}),
	Comp = part({
		id = "Comp",
		slot = "Muzzle",
		name = "COMPENSATOR",
		blurb = "Holds the muzzle down.",
		price = 1200,
		level = 4,
		gives = { { "recoilVertical", 0.86 }, { "kickback", 0.88 } },
		costs = { { "muzzleFlashSize", 1.3 }, { "spreadHip", 1.12 }, { "drawTime", 1.04 } },
	}),
	Suppressor = part({
		id = "Suppressor",
		slot = "Muzzle",
		name = "SUPPRESSOR",
		blurb = "The horde hears less of you.",
		price = 2400,
		level = 7,
		gives = { { "recoilVertical", 0.94 }, { "muzzleFlashSize", 0 } },
		costs = { { "falloffStart", 0.85 }, { "falloffEnd", 0.88 }, { "aimTime", 1.06 } },
		quiet = 0.4,
	}),
	Choke = part({
		id = "Choke",
		slot = "Muzzle",
		name = "TIGHT CHOKE",
		blurb = "Keeps the shot together.",
		price = 900,
		level = 3,
		gives = { { "spreadHip", 0.88 }, { "spreadAim", 0.82 }, { "falloffStart", 1.15 } },
		costs = { { "spreadMoving", 1.4 }, { "bloomPerShot", 1.2 }, { "aimTime", 1.06 } },
	}),

	-- ── under the barrel ──
	Vertical = part({
		id = "Vertical",
		slot = "Grip",
		name = "FRONT GRIP",
		blurb = "Something to hold on to.",
		price = 700,
		level = 3,
		gives = { { "recoilVertical", 0.9 }, { "recoilHorizontal", 0.9 } },
		costs = { { "aimTime", 1.05 } },
	}),
	Angled = part({
		id = "Angled",
		slot = "Grip",
		name = "ANGLED GRIP",
		blurb = "Up to your eye faster.",
		price = 1000,
		level = 5,
		gives = { { "aimTime", 0.88 }, { "drawTime", 0.95 } },
		costs = { { "recoilVertical", 1.06 }, { "recoilHorizontal", 1.06 } },
	}),
	Laser = part({
		id = "Laser",
		slot = "Grip",
		name = "LASER",
		blurb = "Shoot from the hip and hit.",
		price = 1400,
		level = 6,
		gives = { { "spreadHip", 0.72 }, { "spreadMoving", 0.85 } },
		costs = { { "drawTime", 1.06 } },
		laser = true,
	}),
	Light = part({
		id = "Light",
		slot = "Grip",
		name = "GUN LIGHT",
		blurb = "Your flashlight reaches further.",
		price = 1600,
		level = 9,
		gives = {},
		costs = { { "aimTime", 1.04 }, { "walkSpeedScale", 0.99 } },
		torch = 1.3,
	}),

	-- ── what feeds it ──
	LongMag = part({
		id = "LongMag",
		slot = "Mag",
		name = "LONG MAGAZINE",
		blurb = "A quarter more rounds.",
		price = 1800,
		level = 6,
		gives = { { "magSize", 1.25 } },
		costs = { { "reloadTime", 1.18 }, { "aimTime", 1.04 }, { "walkSpeedScale", 0.985 } },
	}),
	QuickMag = part({
		id = "QuickMag",
		slot = "Mag",
		name = "PULL LOOP",
		blurb = "Out and in, fast.",
		price = 1300,
		level = 4,
		gives = { { "reloadTime", 0.88 } },
		costs = { { "magSize", 0.9 } },
	}),
	ShellHolder = part({
		id = "ShellHolder",
		slot = "Mag",
		name = "SHELL HOLDER",
		blurb = "Shells right at your hand.",
		price = 1100,
		level = 4,
		gives = { { "reloadPerShell", 0.82 } },
		costs = { { "drawTime", 1.08 }, { "walkSpeedScale", 0.985 } },
	}),

	-- ── at the shoulder ──
	ButtPad = part({
		id = "ButtPad",
		slot = "Stock",
		name = "RUBBER PAD",
		blurb = "It kicks softer.",
		price = 500,
		level = 3,
		gives = { { "kickback", 0.78 }, { "recoilVertical", 0.94 } },
		costs = { { "aimTime", 1.05 }, { "drawTime", 1.05 } },
	}),
	CheekRest = part({
		id = "CheekRest",
		slot = "Stock",
		name = "CHEEK REST",
		blurb = "A still eye behind the sight.",
		price = 900,
		level = 6,
		gives = { { "spreadAim", 0.9 }, { "bloomRecovery", 1.12 }, { "aimWalkSpeedScale", 1.05 } },
		costs = { { "drawTime", 1.08 } },
	}),

	-- ── inside ──
	Trigger = part({
		id = "Trigger",
		slot = "Action",
		name = "LIGHT TRIGGER",
		blurb = "Lighter to pull, steadier to hold.",
		price = 1500,
		level = 8,
		gives = { { "rpm", 1.06 }, { "bloomPerShot", 0.9 } },
		costs = { { "recoilVertical", 1.06 } },
	}),
	Spring = part({
		id = "Spring",
		slot = "Action",
		name = "HEAVY SPRING",
		blurb = "Slower, and straighter.",
		price = 1200,
		level = 7,
		gives = { { "recoilVertical", 0.92 }, { "bloomPerShot", 0.88 } },
		costs = { { "rpm", 0.94 } },
	}),
	Bolt = part({
		id = "Bolt",
		slot = "Action",
		name = "LIGHT BOLT",
		blurb = "Faster, and it shakes.",
		price = 2000,
		level = 10,
		gives = { { "rpm", 1.05 } },
		costs = { { "recoilVertical", 1.1 }, { "recoilHorizontal", 1.1 } },
	}),
}) :: { [string]: Part }

-- ── paint ───────────────────────────────────────────────────────────────────

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function paint(
	id: string,
	name: string,
	price: number,
	level: number,
	pattern: string,
	first: Color3,
	second: Color3?
): Paint
	return table.freeze({
		id = id,
		name = name,
		price = price,
		level = level,
		pattern = pattern,
		first = first,
		second = second or first,
	})
end

--[[ One that comes from the street. The lamp was its level, so any gun wears it; the price is what it will cost when
     it comes back one day, and must not be 0: what has no price is thrown away on load (ProfileService). ]]
local function seasonPaint(
	id: string,
	name: string,
	price: number,
	pattern: string,
	like: string,
	first: Color3,
	second: Color3
): Paint
	return table.freeze({
		id = id,
		name = name,
		price = price,
		level = 1,
		pattern = pattern,
		first = first,
		second = second,
		season = true,
		like = like,
	})
end

GunsmithConfig.Paints = table.freeze({
	-- The cheapest thing there is, for whoever sits down there for the first time.
	Bone = paint("Bone", "BONE", 20, 1, "Solid", rgb(232, 222, 200)),
	Sand = paint("Sand", "SAND", 40, 1, "Solid", rgb(196, 164, 116)),
	Moss = paint("Moss", "MOSS", 40, 1, "Solid", rgb(92, 108, 70)),
	Rust = paint("Rust", "RUST", 60, 2, "Solid", rgb(158, 78, 44)),
	Night = paint("Night", "NIGHT", 60, 2, "Solid", rgb(40, 46, 58)),
	Brick = paint("Brick", "BRICK", 60, 3, "Solid", rgb(142, 50, 42)),
	Ice = paint("Ice", "ICE", 80, 4, "Solid", rgb(176, 206, 220)),
	Amber = paint("Amber", "AMBER", 100, 5, "Solid", rgb(226, 148, 44)),

	Woodland = paint("Woodland", "WOODLAND", 120, 4, "Blotch", rgb(98, 112, 66), rgb(58, 42, 28)),
	Desert = paint("Desert", "DESERT", 120, 4, "Blotch", rgb(206, 178, 130), rgb(128, 90, 56)),
	Snowfall = paint("Snowfall", "SNOWFALL", 140, 6, "Blotch", rgb(236, 238, 240), rgb(128, 136, 144)),
	NightShift = paint("NightShift", "NIGHT SHIFT", 160, 8, "Blotch", rgb(66, 76, 94), rgb(24, 27, 34)),

	-- Half way up.
	Tiger = paint("Tiger", "TIGER", 160, 10, "Tiger", rgb(226, 138, 40), rgb(26, 22, 18)),
	Ghost = paint("Ghost", "GHOST", 180, 9, "Tiger", rgb(206, 210, 214), rgb(58, 62, 68)),
	Toxic = paint("Toxic", "TOXIC", 220, 12, "Tiger", rgb(170, 206, 52), rgb(24, 28, 20)),

	WallyPrint = paint("WallyPrint", "WALLY PRINT", 200, 7, "Wally", rgb(230, 216, 184), rgb(112, 74, 48)),
	WallyNight = paint("WallyNight", "WALLY NIGHT", 240, 11, "Wally", rgb(44, 50, 66), rgb(196, 176, 140)),

	--[[ The dearest, and on a gun that has reached the last level and on no other: whoever is seen with it
	     has paid for it and has done that as well. ]]
	Gold = paint("Gold", "GOLD", 350, 20, "Gold", rgb(232, 182, 72)),

	-- (No pattern's name may begin with another's: ImportedSmith tells the coats apart by how they begin.)
	RainPaint = seasonPaint("RainPaint", "RAIN", 180, "Rain", "Tiger", rgb(126, 148, 166), rgb(34, 42, 54)),
	StaticPaint = seasonPaint(
		"StaticPaint",
		"STATIC",
		200,
		"Static",
		"Blotch",
		rgb(214, 218, 220),
		rgb(38, 40, 44)
	),
	CrackedPaint = seasonPaint(
		"CrackedPaint",
		"CRACKED",
		200,
		"Cracks",
		"Tiger",
		rgb(176, 92, 62),
		rgb(40, 26, 22)
	),
	EditionPaint = seasonPaint(
		"EditionPaint",
		"LATE EDITION",
		220,
		"Edition",
		"Blotch",
		rgb(222, 212, 186),
		rgb(52, 46, 40)
	),
	WaxPaint = seasonPaint(
		"WaxPaint",
		"CANDLE WAX",
		260,
		"Drips",
		"Blotch",
		rgb(238, 220, 176),
		rgb(96, 48, 40)
	),
	LampsPaint = seasonPaint(
		"LampsPaint",
		"STREET LAMPS",
		300,
		"Pools",
		"Blotch",
		rgb(250, 198, 96),
		rgb(26, 30, 44)
	),
}) :: { [string]: Paint }

-- In the order the cans stand on the shelf.
GunsmithConfig.PaintOrder = table.freeze({
	"Bone",
	"Sand",
	"Moss",
	"Rust",
	"Night",
	"Brick",
	"Ice",
	"Amber",
	"Woodland",
	"Desert",
	"Snowfall",
	"WallyPrint",
	"NightShift",
	"Ghost",
	"Tiger",
	"WallyNight",
	"Toxic",
	"Gold",
	"RainPaint",
	"StaticPaint",
	"CrackedPaint",
	"EditionPaint",
	"WaxPaint",
	"LampsPaint",
})

-- ── charms ──────────────────────────────────────────────────────────────────

local function charm(id: string, name: string, price: number, level: number): Charm
	return table.freeze({ id = id, name = name, price = price, level = level })
end

-- As a paint of the season is.
local function seasonCharm(id: string, name: string, price: number): Charm
	return table.freeze({ id = id, name = name, price = price, level = 1, season = true })
end

GunsmithConfig.Charms = table.freeze({
	LuckyRound = charm("LuckyRound", "LUCKY ROUND", 60, 2),
	DogTags = charm("DogTags", "DOG TAGS", 40, 3),
	Dice = charm("Dice", "DICE", 80, 3),
	Duck = charm("Duck", "RUBBER DUCK", 100, 4),
	Wally = charm("Wally", "LITTLE WALLY", 80, 5),
	Bulb = charm("Bulb", "LIGHT BULB", 140, 6),
	RocketWally = charm("RocketWally", "ROCKET WALLY", 200, 10),
	GoldWally = charm("GoldWally", "GOLD WALLY", 250, 15),

	Matchbox = seasonCharm("Matchbox", "MATCHBOX", 80),
	Candle = seasonCharm("Candle", "CANDLE", 90),
	Cassette = seasonCharm("Cassette", "CASSETTE", 100),
	LittleFlashlight = seasonCharm("LittleFlashlight", "LITTLE FLASHLIGHT", 110),
	OldKey = seasonCharm("OldKey", "OLD KEY", 110),
	LittleTv = seasonCharm("LittleTv", "LITTLE TV", 130),
	StreetLamp = seasonCharm("StreetLamp", "STREET LAMP", 160),
	SleepyWally = seasonCharm("SleepyWally", "SLEEPY WALLY", 200),
}) :: { [string]: Charm }

-- In the order they hang on the nails.
GunsmithConfig.CharmOrder = table.freeze({
	"LuckyRound",
	"DogTags",
	"Dice",
	"Duck",
	"Wally",
	"Bulb",
	"RocketWally",
	"GoldWally",
	"Matchbox",
	"Candle",
	"Cassette",
	"LittleFlashlight",
	"OldKey",
	"LittleTv",
	"StreetLamp",
	"SleepyWally",
})

-- What a gun is known by on its way up, in the order of their levels: the clipboard's own page.
GunsmithConfig.Marks = table.freeze({ "Bone", "DogTags", "Wally", "Tiger", "GoldWally", "Gold" })

-- ── a name ──────────────────────────────────────────────────────────────────

-- The level a gun may be given a name from, and how long that may be. Roblox filters it (server).
GunsmithConfig.NameLevel = 1
GunsmithConfig.NameLength = 14

-- ── what each gun takes ─────────────────────────────────────────────────────

--[[
	A gun that is not in here does not lie on the bench: what cannot be owned (the loot rooms' guns),
	the four Classic Tools, whose own scripts do the shooting, and everything that is swung.

	One with nothing under it can still be painted and named and have a charm hung from it. The rest
	is a judgement for each gun by itself: a revolver with a red dot looks right and one with a
	suppressor does not work, a pump gun's hand is on the pump, and the two pistols of a pair have no
	hand free for anything.
]]
local ALL_SIGHTS = table.freeze({ "RedDot", "Holo", "Prism", "Scope" })
local FAR_SIGHTS = table.freeze({ "RedDot", "Holo", "Scope" })
local NEAR_SIGHTS = table.freeze({ "RedDot", "Holo" })
local ONE_DOT = table.freeze({ "RedDot" })
local MUZZLES = table.freeze({ "FlashHider", "Comp", "Suppressor" })
local PISTOL_MUZZLES = table.freeze({ "Comp", "Suppressor" })
local CHOKE = table.freeze({ "Choke" })
local GRIPS = table.freeze({ "Vertical", "Angled", "Laser", "Light" })
local LAMPS = table.freeze({ "Laser", "Light" })
local MAGS = table.freeze({ "QuickMag", "LongMag" })
local LOOP = table.freeze({ "QuickMag" })
local SHELLS = table.freeze({ "ShellHolder" })
local STOCKS = table.freeze({ "ButtPad", "CheekRest" })
local PAD = table.freeze({ "ButtPad" })
local AUTO = table.freeze({ "Spring", "Bolt" })
local PULL = table.freeze({ "Trigger" })

GunsmithConfig.Guns = table.freeze({
	-- rifles
	M4A1 = { Sight = ALL_SIGHTS, Muzzle = MUZZLES, Grip = GRIPS, Mag = MAGS, Stock = STOCKS, Action = AUTO },
	HK416D = { Sight = ALL_SIGHTS, Muzzle = MUZZLES, Grip = GRIPS, Mag = MAGS, Stock = STOCKS, Action = AUTO },
	HK416A5 = {
		Sight = ALL_SIGHTS,
		Muzzle = MUZZLES,
		Grip = GRIPS,
		Mag = MAGS,
		Stock = STOCKS,
		Action = AUTO,
	},
	HK417 = { Sight = ALL_SIGHTS, Muzzle = MUZZLES, Grip = GRIPS, Mag = MAGS, Stock = STOCKS, Action = AUTO },
	Mk18CQBR = {
		Sight = ALL_SIGHTS,
		Muzzle = MUZZLES,
		Grip = GRIPS,
		Mag = MAGS,
		Stock = STOCKS,
		Action = AUTO,
	},
	AK12 = { Sight = ALL_SIGHTS, Muzzle = MUZZLES, Grip = GRIPS, Mag = MAGS, Stock = STOCKS, Action = AUTO },
	AKM = { Sight = ALL_SIGHTS, Muzzle = MUZZLES, Grip = GRIPS, Mag = MAGS, Stock = STOCKS, Action = AUTO },
	M16A4 = { Sight = ALL_SIGHTS, Muzzle = MUZZLES, Grip = GRIPS, Mag = MAGS, Stock = STOCKS, Action = PULL },
	-- marksman rifles: they see as far as a prism does without one
	MK11 = { Sight = FAR_SIGHTS, Muzzle = MUZZLES, Grip = GRIPS, Mag = MAGS, Stock = STOCKS, Action = PULL },
	ScopedMk18 = {
		Sight = FAR_SIGHTS,
		Muzzle = MUZZLES,
		Grip = GRIPS,
		Mag = MAGS,
		Stock = STOCKS,
		Action = PULL,
	},
	M1AEBR = { Sight = FAR_SIGHTS, Muzzle = MUZZLES, Grip = GRIPS, Mag = MAGS, Stock = STOCKS, Action = PULL },
	M24 = { Muzzle = MUZZLES, Stock = STOCKS, Action = PULL }, -- its scope stays
	LeverAction = { Stock = STOCKS, Action = PULL }, -- the tube ends at the muzzle
	--[[ Nothing to screw anything onto, and nothing to quieten. No trigger either: it shoots once and is drawn again, so
	     one that comes back faster would be paid for and do nothing. ]]
	Crossbow = { Sight = FAR_SIGHTS, Stock = STOCKS },
	-- submachine guns
	UMP45 = { Sight = ALL_SIGHTS, Muzzle = MUZZLES, Grip = GRIPS, Mag = MAGS, Action = AUTO }, -- its stock is folded
	AKS74U = { Sight = ALL_SIGHTS, Muzzle = MUZZLES, Grip = GRIPS, Mag = MAGS, Stock = PAD, Action = AUTO },
	KrissVector = {
		Sight = ALL_SIGHTS,
		Muzzle = MUZZLES,
		Grip = GRIPS,
		Mag = MAGS,
		Stock = STOCKS,
		Action = AUTO,
	},
	MP7A1 = { Sight = ALL_SIGHTS, Muzzle = MUZZLES, Grip = LAMPS, Mag = MAGS, Stock = PAD, Action = AUTO }, -- its own grip folds down
	PPSh41 = { Mag = LOOP, Stock = STOCKS, Action = AUTO },
	MAC10 = { Muzzle = MUZZLES, Mag = MAGS, Action = AUTO }, -- its bolt runs in the top, where a sight would be
	P90 = { Muzzle = MUZZLES, Grip = LAMPS, Mag = LOOP, Action = AUTO }, -- its sight stays, and the magazine lies along the top
	-- light machine guns: a sight on one rides on the lid
	M249 = { Sight = NEAR_SIGHTS, Muzzle = MUZZLES, Grip = GRIPS, Mag = LOOP, Stock = PAD, Action = AUTO },
	M60E4 = { Sight = NEAR_SIGHTS, Muzzle = MUZZLES, Grip = GRIPS, Mag = LOOP, Stock = PAD, Action = AUTO },
	-- shotguns: the hand is on the pump, and a suppressor would run through the tube below
	Shotgun = {
		Sight = NEAR_SIGHTS,
		Muzzle = CHOKE,
		Grip = LAMPS,
		Mag = SHELLS,
		Stock = STOCKS,
		Action = PULL,
	},
	TacticalShotty = {
		Sight = NEAR_SIGHTS,
		Muzzle = CHOKE,
		Grip = LAMPS,
		Mag = SHELLS,
		Stock = STOCKS,
		Action = PULL,
	},
	M1014 = { Sight = NEAR_SIGHTS, Muzzle = CHOKE, Grip = LAMPS, Mag = SHELLS, Stock = STOCKS, Action = PULL },
	DAO12 = { Sight = NEAR_SIGHTS, Muzzle = CHOKE, Grip = LAMPS, Stock = PAD, Action = PULL }, -- it has a grip, and its drum turns
	SawnOff = { Action = PULL },
	-- pistols
	M1911A1 = { Muzzle = PISTOL_MUZZLES, Mag = MAGS, Action = PULL },
	M9 = { Sight = ONE_DOT, Muzzle = PISTOL_MUZZLES, Mag = MAGS, Action = PULL },
	Glock18 = { Sight = ONE_DOT, Muzzle = PISTOL_MUZZLES, Grip = LAMPS, Mag = MAGS, Action = AUTO },
	Magnum357 = { Sight = ONE_DOT, Muzzle = table.freeze({ "Comp" }), Action = PULL },
	DesertEagle = { Sight = ONE_DOT, Muzzle = table.freeze({ "Comp" }), Mag = MAGS, Action = PULL },
	DualBerettas = {},
	FlareGun = {},
	-- and the launcher
	RPG7 = {},
}) :: { [string]: { [string]: { string } } }

local onBench: { [string]: { [string]: { string } } } = {}
local onBenchAt = -1

--[[ The guns that lie on the bench of this server: all of the above but one whose file has not been imported
     (Util/NewGuns). Everything asks this; the table itself is for the scripts that check it. ]]
function GunsmithConfig.guns(): { [string]: { [string]: { string } } }
	if onBenchAt ~= NewGuns.version() then
		onBenchAt = NewGuns.version()
		onBench = {}
		for weaponId, places in GunsmithConfig.Guns do
			if NewGuns.isIn(weaponId) then
				onBench[weaponId] = places
			end
		end
	end
	return onBench
end

-- ── the level of a gun ──────────────────────────────────────────────────────

GunsmithConfig.MaxLevel = 20

--[[
	What fills the block. A kill is the most of it by far, a head shot a little on top, and there are
	two things in it that are not kills: a wave lived through with the gun that did the most work in
	it, and a friend got back. The first evening with a gun opens its sight, its muzzle and its grip.
	Somebody who wins, and wins with it, is at the last cartridge after six or seven rounds
	(scripts/economy.py, THE WORKBENCH); at the hundred and fifty kills a round of a player in a team
	of four it is two or three weeks of evenings.
]]
GunsmithConfig.Xp = table.freeze({
	Common = 10,
	Special = 40,
	Boss = 150,
	Head = 5,
	Rival = 40, -- a player, in EVERY MAN FOR THEMSELVES
	Wave = 60,
	Saved = 25,
	-- What a kill is worth that was made before guns had levels (ProfileService.weaponKills).
	Before = 10,
})

-- What it takes from the level before to this one.
function GunsmithConfig.needFor(level: number): number
	return 150 + 160 * math.max(level - 2, 0)
end

--[[ The level a gun with that much is at, what it has past it, and what the next one takes: 0 on the
     last. ]]
function GunsmithConfig.levelFor(xp: number?): (number, number, number)
	local left = if typeof(xp) == "number" and xp == xp then math.max(xp, 0) else 0
	local level = 1
	while level < GunsmithConfig.MaxLevel do
		local need = GunsmithConfig.needFor(level + 1)
		if left < need then
			return level, left, need
		end
		left -= need
		level += 1
	end
	return level, 0, 0
end

-- And the other way: the least that is that level.
function GunsmithConfig.xpFor(level: number): number
	local xp = 0
	for at = 2, math.min(level, GunsmithConfig.MaxLevel) do
		xp += GunsmithConfig.needFor(at)
	end
	return xp
end

--[[ What a level of a gun pays, in Scrip, the moment it is reached. As a level of one's own does
     (ProgressionConfig.scripForLevel), every fifth pays more, and those are the ones that open what a
     gun is known by (`Marks`). ]]
GunsmithConfig.ScripPerLevel = 10
GunsmithConfig.ScripEveryFifth = 50

function GunsmithConfig.scripFor(level: number): number
	if level < 2 or level > GunsmithConfig.MaxLevel then
		return 0
	end
	return if level % 5 == 0 then GunsmithConfig.ScripEveryFifth else GunsmithConfig.ScripPerLevel
end

-- And all of them up to that one, for a gun that had come so far before there was a bench.
function GunsmithConfig.scripUpTo(level: number): number
	local scrip = 0
	for at = 2, math.min(level, GunsmithConfig.MaxLevel) do
		scrip += GunsmithConfig.scripFor(at)
	end
	return scrip
end

-- ── looking things up ───────────────────────────────────────────────────────

--[[ Anything there is on the bench by its id, and which kind it is: "Part", "Paint" or "Charm". No
     two of them share an id, so one set of ids says all that somebody owns. ]]
function GunsmithConfig.item(id: any): ((Part | Paint | Charm)?, string?)
	if typeof(id) ~= "string" then
		return nil, nil
	end
	local found: any = GunsmithConfig.Parts[id]
	if found then
		return found, "Part"
	end
	found = GunsmithConfig.Paints[id]
	if found then
		return found, "Paint"
	end
	found = GunsmithConfig.Charms[id]
	if found then
		return found, "Charm"
	end
	return nil, nil
end

--[[ What it is paid for with: "Dollars" for what goes on a gun to work, "Scrip" for what goes on it to
     be looked at. ]]
function GunsmithConfig.currencyOf(id: any): string?
	local definition, kind = GunsmithConfig.item(id)
	if not definition then
		return nil
	end
	return if kind == "Part" then "Dollars" else "Scrip"
end

-- Whether this gun lies on the bench at all.
function GunsmithConfig.takes(weaponId: any): boolean
	return typeof(weaponId) == "string" and GunsmithConfig.guns()[weaponId] ~= nil
end

-- Whether this gun has a place for that part. Paint and charms go on every gun of the bench.
function GunsmithConfig.fits(weaponId: string, id: string): boolean
	local places = GunsmithConfig.guns()[weaponId]
	if not places then
		return false
	end
	local definition, kind = GunsmithConfig.item(id)
	if not definition then
		return false
	end
	if kind ~= "Part" then
		return true
	end
	local list = places[(definition :: Part).slot]
	return list ~= nil and table.find(list, id) ~= nil
end

--[[ Calls `look` with everything that goes on this gun and the level it wants: parts, then paint, then charms. What lies
     under a lamp of THE LONG NIGHT is left out: a gun's level does not open it, so no level may promise it. ]]
local function eachFor(weaponId: string, look: (id: string, level: number) -> ())
	local places = GunsmithConfig.guns()[weaponId]
	if not places then
		return
	end
	for _, slot in GunsmithConfig.Slots do
		for _, id in places[slot] or {} do
			look(id, GunsmithConfig.Parts[id].level)
		end
	end
	for _, id in GunsmithConfig.PaintOrder do
		if not GunsmithConfig.Paints[id].season then
			look(id, GunsmithConfig.Paints[id].level)
		end
	end
	for _, id in GunsmithConfig.CharmOrder do
		if not GunsmithConfig.Charms[id].season then
			look(id, GunsmithConfig.Charms[id].level)
		end
	end
end

-- What this level opens on this gun: what can be bought for it from now on.
function GunsmithConfig.openedAt(weaponId: string, level: number): { string }
	local ids = {}
	eachFor(weaponId, function(id, at)
		if at == level then
			table.insert(ids, id)
		end
	end)
	return ids
end

--[[ The next level of this gun past `level` that opens something for it, and what, for the line under
     the block. Nothing any more: 0 and an empty list. ]]
function GunsmithConfig.nextFor(weaponId: string, level: number): (number, { string })
	local best, ids = 0, {}
	eachFor(weaponId, function(id, at)
		if at <= level then
			return
		end
		if best == 0 or at < best then
			best, ids = at, { id }
		elseif at == best then
			table.insert(ids, id)
		end
	end)
	return best, ids
end

-- ── the bench ───────────────────────────────────────────────────────────────

--[[ Where the bench stands on each screen: high over every map, beside the living room of the
     Campaign's film (IntroConfig.Room.At) and far enough from it. ]]
GunsmithConfig.Bench = table.freeze({
	At = CFrame.new(400, 4000, 0),
})

return table.freeze(GunsmithConfig)
