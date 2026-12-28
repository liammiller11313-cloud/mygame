--!strict
--[[
	WallyConfig — the numbers behind Wally the Night-Light. See WallyService.

	A palm-sized walrus night-light hidden on every map. Carry him through the
	round in the throwable slot while the horde tries to smash him, and if he is
	still in one piece at Victory the whole team gets LIGHTS ON, WALLY MADE IT
	and ProgressionConfig.Xp.Wally.

	── WHERE HE IS HIDDEN ───────────────────────────────────────────────────────
	On one FL_ItemSpawn pad BandMin..BandMax studs along the route from the
	survivors' spawn, measured with LevelService:getFlowDistance. Far enough that
	finding him is a detour and near enough that a team which wants him can go
	and get him in the first two waves. A map with no flow (or no pad in the
	band) falls back to the pad nearest BandTarget, by flow or straight line,
	and a map with no free pad at all to the infected spawn node nearest it (or
	a spot ahead of the survivors' spawn), dropped to the floor.

	── WHO GOES FOR HIM ─────────────────────────────────────────────────────────
	Only Commons, and only while he is on the floor. A body already chasing a
	survivor turns to him only if he is nearer than AggroRadius AND nearer than
	the survivor; a body with nobody to chase hears the music box from
	HearRadius. A pipe bomb outranks him. MaxAttackers keeps a whole horde from
	piling onto one toy, and GraceSeconds is the beat after he lands — a carrier
	who goes down in a crowd should leave the team a chance to grab him. A body
	that cannot get at him gives him up for a while (InfectedBrain, WALLY_PATIENCE).

	── DAMAGE ───────────────────────────────────────────────────────────────────
	A Common swings for 4 every 0.9 s, times DamageScale. At 1.5 and four on him,
	that is about twelve seconds from full to broken: long enough to notice and
	come back, short enough that leaving him in a crowd is a choice.
]]

local WallyConfig = table.freeze({
	-- Off in Versus regardless: both halves must face the same round.
	Enabled = true,

	MaxHealth = 300,

	BandMin = 80,
	BandMax = 160,
	BandTarget = 120,

	AggroRadius = 18,
	HearRadius = 55,
	MaxAttackers = 4,
	DamageScale = 1.5,
	GraceSeconds = 2.5,

	--[[ The most he measures along his longest side, in studs. The model may come in at
	     any size: whatever the game makes of it is a clone, and the clone is brought down
	     to this (PlaceholderFactory). A smaller one stays as it is. And in a hand, which
	     is a stud and a half in front of its owner's own eyes: no bigger than a medkit is
	     there, and clear of the crosshair. ]]
	Size = 2,
	HandSize = 1.2,

	-- How far ahead of the carrier THROW sets him down.
	SetDownDistance = 5,
	-- Seconds between Chime plays while AudioConfig.Wally.MusicBox has no id.
	ChimeInterval = 5,

	--[[ His glow, which fades with the sky (AtmosphereService:getProgress):
	     bright and wide at the opening dusk, a small warm circle by Last Light.
	     On the floor it is his own light; carried, it is on the carrier. ]]
	GlowColor = Color3.fromRGB(255, 196, 120),
	GlowRangeStart = 18,
	GlowRangeEnd = 7,
	GlowBrightnessStart = 1.8,
	GlowBrightnessEnd = 0.7,

	--[[
		── SOMEBODY ALONE ──────────────────────────────────────────────────────────
		A team of four has nine falls between them and somebody to end each. One player had
		one fall, and three seconds later the round was over. So in Classic and Campaign he
		gets somebody up who is alone: after Seconds, which is what a friend takes, and as
		often in a round as Times says for how hard it is. Nobody is supposed to see the
		morning on DEVIL.

		Only while he has not been smashed, so the best thing to carry alone is a walrus.
		He need not have been found: whoever does not know about him yet meets him that
		way. Whoever comes up has what any revive gives, a third fall is still the last,
		and it is no revive in anybody's statistics.

		Every Common, and every special that can be shoved, within Clear studs stumbles as
		from a shove when he is done. Without that one stands up into the same crowd.

		HelperId is what Attributes.Player.HelpedBy says while it is him. No player has it:
		a test server in Studio counts its own from -1 down.
	]]
	Alone = table.freeze({
		Enabled = true,
		Seconds = 5,
		Times = table.freeze({ Easy = 2, Medium = 1, Hard = 1, Devil = 0 }) :: { [string]: number },
		Clear = 10,
		HelperId = -7000,
	}),
})

return WallyConfig
