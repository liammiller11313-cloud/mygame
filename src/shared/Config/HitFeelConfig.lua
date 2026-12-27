--!strict
--[[
	HitFeelConfig: what a body does when it is shot and lives.

	Four parts, each with a switch of its own:

	  Stride    a bullet breaks its step, on the server (InfectedBrain.flinch)
	  Blast     a close shotgun blast knocks a Common back, on the server (InfectedService.knockBack)
	  Own       the puff, the thud, the jolt and the sparks of your own shot, on the frame of the
	            press (client, Effects/HitFeel)
	  Stumble   a boss staggers three times in its life (InfectedService)

	How far a body bends when it is hit is a matter of looks and stands with the rest of the
	poses, in Effects/InfectedPoseController.

	── THE ONE RULE FOR THE FIRST TWO ──────────────────────────────────────────
	This is meant to be felt, not to make the game easy. So a body that has been held up is let
	go again for as long as it was held, whatever hits it meanwhile (Stride.Rest): the fastest
	gun there is slows a zombie for half of the time at most, and can never pin one.
]]

local Enums = require(script.Parent.Parent.Enums)

local REGION = Enums.HitRegion

export type Hold = {
	Keep: number, -- the share of its speed it keeps
	For: number, -- seconds
}

local HitFeelConfig = {}

HitFeelConfig.Stride = {
	Enabled = true,
	-- A Common, by where it was hit. A leg makes it limp for a moment.
	Common = {
		[REGION.Torso] = { Keep = 0.4, For = 0.2 },
		[REGION.Head] = { Keep = 0.15, For = 0.35 },
		[REGION.Leg] = { Keep = 0.35, For = 0.45 },
		[REGION.Arm] = { Keep = 0.7, For = 0.15 },
	} :: { [string]: Hold },
	-- Any special that is not a boss, wherever it was hit. A boss is not held up at all.
	Special = { Keep = 0.75, For = 0.15 } :: Hold,
	-- How long it is left alone after a hold, as a share of how long that one was. 1 is half of
	-- the time.
	Rest = 1,
}

HitFeelConfig.Blast = {
	Enabled = true,
	Within = 18, -- studs from the gun
	-- Pellets of one blast in the same body. One that strays into a neighbor is a hit like any
	-- other and does not throw it.
	Pellets = 2,
	For = 0.45, -- seconds of the stagger a shove gives. It counts as a hold, with the same rest.
}

--[[
	A boss that has taken a lot of it staggers, three times in its life, and says so. Never out
	of one of its own moves: it waits for the end of that, and if that is too long in coming the
	stumble is left out. A hit so big that it takes the bar past two of the marks is one stumble.
	It takes no more damage while it lasts, so this is a breath for the team and not a window.

	`Sound` is the kind's own cry from AudioConfig.Infected. A kind that is not in it (the Witch,
	who is on her feet for seconds and not for minutes) does not stumble.
]]
HitFeelConfig.Stumble = {
	Enabled = true,
	At = { 0.75, 0.5, 0.25 }, -- shares of its health, falling
	For = 0.6, -- seconds
	Waits = 3, -- seconds at most for the end of a move
	Sound = {
		[Enums.Infected.Tank] = "TankStumble",
		[Enums.Infected.Metallic] = "MetallicStumble",
		[Enums.Infected.BacteriaMonster] = "BacteriaStumble",
	} :: { [string]: string },
	--[[ These two turn on the team at their last quarter, with a roar of their own (checkEnrage in
	     Specials). A stumble on that very moment has that one for its cry. ]]
	RoarsAtLast = {
		[Enums.Infected.Tank] = true,
		[Enums.Infected.Metallic] = true,
	} :: { [string]: boolean },
}

--[[
	Your own shot, on the frame you fire it: the puff, the thud and the jolt of whoever this
	screen has it meeting, and the sparks, the hole and the knock of the wall behind. Off, all
	of it comes from the server again, a round trip later.

	The marker, the number, a kill and the points are the server's whatever this says.
]]
HitFeelConfig.Own = {
	Enabled = true,
	Kept = 2.5, -- seconds a shot is remembered, for its echo to be known by
	Walls = 4, -- of one blast, as many as the server sends (BallisticsService)
	Bodies = 3, -- of one shot, that are heard
	Near = 1, -- studs between a mark drawn here and the server's for it to be the same one
	Again = 0.035, -- seconds before the same sound may start again, as AudioConfig's budget has it
}

return table.freeze(HitFeelConfig)
