--!strict
--[[
	DebrisConfig — how the pieces of a broken thing look and move, on the client.
	See DebrisController. What breaks, and when, is DestructionConfig's business.

	Built the way gibs are (GoreController): a fixed ring of pooled parts per
	client, parked and reused rather than destroyed, physics-simulated locally,
	never replicated, colliding with the map and not with each other or with
	anybody's body, anchored again the moment they settle, and faded out.

	Budget.MaxFragments is the desktop ceiling. Each device gets
	max(floor(MaxFragments × GoreConfig.BudgetScale[class]), MinFragments), and
	EFFECT QUALITY scales the pieces per break (never below PerBreakMin).

	One style table per DestructionConfig.Kinds entry, all with the same keys:

	  CountMin/CountMax  pieces per break before quality; a big pane or crate
	                     gets more, up to CountMax, at one per AreaPerPiece.
	  AreaPerPiece       studs² of the broken face per extra piece.
	  SizeMin/SizeMax    a piece's two long sides, in studs.
	  Thickness          a piece's short side, as a fraction of its long side
	                     (glass and metal are sheets; stone is a lump).
	  ImpulseMin/Max     studs/s along the break's direction, times its power.
	  Scatter            how far off that direction a piece may fly (0 = none).
	  UpwardBias         extra lift, as a fraction of the impulse.
	  SpinMax            radians/s of tumble.
	  Wedges             fraction of pieces built as WedgePart: jagged glass.
]]

local DebrisConfig = {}

DebrisConfig.Budget = table.freeze({
	MaxFragments = 72,
	MinFragments = 16,
	PerBreakMin = 2,
})

DebrisConfig.Life = table.freeze({
	-- A piece is gone this long after it was thrown, whatever it is doing.
	Seconds = 7,
	-- ...and spends the last FadeSeconds of that fading out.
	FadeSeconds = 1.2,
	-- Slower than this (studs/s) for SettleSeconds and it is anchored in place.
	SettleSpeed = 1.5,
	SettleSeconds = 0.5,
	-- Breaks farther than this from the camera throw nothing.
	CullDistance = 260,
})

DebrisConfig.Glass = table.freeze({
	CountMin = 8,
	CountMax = 18,
	AreaPerPiece = 3,
	SizeMin = 0.25,
	SizeMax = 1.3,
	Thickness = 0.08,
	ImpulseMin = 8,
	ImpulseMax = 30,
	Scatter = 0.7,
	UpwardBias = 0.2,
	SpinMax = 18,
	Wedges = 0.6,
})

DebrisConfig.Wood = table.freeze({
	CountMin = 4,
	CountMax = 10,
	AreaPerPiece = 6,
	SizeMin = 0.6,
	SizeMax = 2.6,
	Thickness = 0.22,
	ImpulseMin = 10,
	ImpulseMax = 32,
	Scatter = 0.6,
	UpwardBias = 0.35,
	SpinMax = 14,
	Wedges = 0.15,
})

DebrisConfig.Stone = table.freeze({
	CountMin = 5,
	CountMax = 12,
	AreaPerPiece = 5,
	SizeMin = 0.35,
	SizeMax = 1.4,
	Thickness = 0.75,
	ImpulseMin = 8,
	ImpulseMax = 26,
	Scatter = 0.65,
	UpwardBias = 0.3,
	SpinMax = 10,
	Wedges = 0.3,
})

DebrisConfig.Metal = table.freeze({
	CountMin = 3,
	CountMax = 7,
	AreaPerPiece = 8,
	SizeMin = 0.5,
	SizeMax = 2,
	Thickness = 0.1,
	ImpulseMin = 8,
	ImpulseMax = 24,
	Scatter = 0.5,
	UpwardBias = 0.25,
	SpinMax = 12,
	Wedges = 0.2,
})

DebrisConfig.Soft = table.freeze({
	CountMin = 4,
	CountMax = 9,
	AreaPerPiece = 6,
	SizeMin = 0.4,
	SizeMax = 1.6,
	Thickness = 0.5,
	ImpulseMin = 8,
	ImpulseMax = 26,
	Scatter = 0.6,
	UpwardBias = 0.3,
	SpinMax = 12,
	Wedges = 0.2,
})

--[[ Bullet chips: one or two tiny pieces knocked off a hard wall by a bullet
     (ImpactController asks for them). Client-only, rate-limited, off on a
     phone, and never more than Max at once. ]]
DebrisConfig.Chips = table.freeze({
	Enabled = true,
	Max = 24,
	PerImpact = 1,
	MaxPerSecond = 30,
	Seconds = 1.4,
	SizeMin = 0.1,
	SizeMax = 0.28,
	Impulse = 16,
	-- Device classes that get none. Chips are the first thing to go.
	OffOnMobile = true,
})

return table.freeze(DebrisConfig)
