--!strict
--[[
	Campaign Types — the shapes CampaignService and its submodules hand each
	other.

	Types only. Nothing in here runs and the module returns an empty table, so
	requiring it costs nothing and can never fail: it is a contract for the
	lanes building Campaign, written down once rather than re-declared in every
	file that passes a Tower or the round's Ctx along.

	Every module under Round/Campaign is a plain module its owner requires, not
	a registered service, with nothing running at require time. Ctx is the one
	piece of state they share; CampaignService owns it and passes it in.
]]

export type Site = {
	position: Vector3, -- the ring centre, on the floor
	heading: Vector3, -- flat unit; the Panel (+Z) faces -heading after seating
	source: string, -- "Spot" | "SupplyDrop" | "Pad" | "Flow" | "SpawnNode" | "Crate" | "Ring" | "Maze"
	pad: BasePart?, -- an FL_ItemSpawn pad to reserve
	along: number, -- flow distance from the survivor spawn (or straight-line)
	open: string, -- "Strict" | "Relaxed" | "Any"
	-- FIND THE WAY OUT only (Campaign/Maze):
	indoors: boolean?, -- a work light under a ceiling, not a tower
	things: { Vector3 }?, -- floor points for its fuse, note or tag, best first
	rooms: { Vector3 }?, -- floor points of the rooms round it, whose ceilings get lamps
}

-- Sealed: unlocked, with its puzzle still to solve. Towers.step never sees a
-- Sealed tower, and once solved it goes Dark and never comes back to Sealed.
export type TowerState = "Locked" | "Sealed" | "Dark" | "Kindling" | "Lit" | "Blown"

--[[ Where a light tower's puzzle goes: TowerPuzzleSpots.plan's answer at prep,
     before the item restock (CampaignConfig.TowerPuzzles). Nothing is built
     from it until the tower unlocks; then TowerPuzzles.arm checks the spot
     again, then the spares, and falls back to the junction box. Every spot
     is a floor point: what the fuse's case, the note or the tag stands on. ]]
export type PuzzlePlan = {
	kind: string, -- "Fuse" | "Code" | "Switches" | "Panel"
	-- "Marker" (an author's Light Tower Puzzle Spot), "Open", "Covered" (an awning, a shed or a
	-- detour on the way), "Near" (just outside the ring) or "Junction" (on the box itself); a Panel
	-- is always "Junction", with nothing to find
	tier: string,
	spot: Vector3?, -- nil on the Junction tier
	spares: { Vector3 }, -- more spots that passed, best first: SpotKeep - 1 at most
	rejected: { { position: Vector3, reason: string } }, -- measured and refused, for Debug.DrawSites
	front: Vector3, -- flat unit from the ring's centre toward the team: the Panel's side
	axis: Vector3, -- flat unit along the tower's longer side, the trailer's length
	junction: CFrame, -- the junction box's centre, its front facing out
	mount: string, -- "Face" (on the generator housing), "Ground" (standing in front) or "Plate"
	pads: { BasePart }, -- FL_ItemSpawn pads it reserved, released at teardown
	rays: number, -- raycasts and box queries it spent, against TowerPuzzles.RayBudget
}

--[[ A light tower's puzzle as the round plays it: Tower.puzzle, from prep
     until teardown. Campaign/TowerPuzzles owns it and nothing else writes
     it. Its timers run on `clock`, which only the Campaign tick advances,
     so a solo pause freezes them; the cooldowns and lockouts in `tries`
     are server time, which is enough for anti-spam. The values, the answer,
     the order and the deal never leave the server: no payload and no
     attribute carries them. ]]
export type TowerPuzzle = {
	kind: string, -- "Fuse" | "Code" | "Switches" | "Panel"
	plan: PuzzlePlan,
	-- "Idle" until it is armed at the unlock; then a fuse goes Find, Carry (back to Find when
	-- dropped), Connect, a code Find, Enter, the switches Find, Throw, a panel Open; "Done" once solved
	step: string,
	solved: boolean,
	reported: boolean, -- step has returned "Solved", which it does once
	armed: boolean, -- its props are up
	clock: number, -- Campaign seconds since it was armed (paused time excluded)
	props: any, -- Trove: every prop, the marker and the fuse at a carrier's hip
	box: any, -- TowerPuzzleProps.junction's handle, {model, plate}; nil until armed
	home: CFrame?, -- where the fuse's case, the note or the tag stands
	thing: Model?, -- the fuse on the floor, the note or the tag: the Model it tags (nil while carried)
	hip: Model?, -- the fuse at the carrier's hip
	marker: Instance?, -- the amber circle and its column; nil while none shows
	search: { centre: Vector3, radius: number }?, -- that circle
	searchVersion: number, -- one up whenever the circle moves, for the arrow's key
	values: any, -- TowerCode's or TowerOrder's roll (server only)
	answer: string?, -- the code (server only)
	order: { number }?, -- the switches' bank positions in throw order (server only)
	colours: { string }?, -- the switch bank's names, left to right, as the box shows them
	panelKind: string?, -- the GeneratorConfig.Kind dealt to a Panel
	deal: any, -- that panel's Pack.deal, solution and all, or a fuse's TowerFuse.deal (server only)
	shown: string?, -- the code or the order as said, once read (FL_TowerPuzzleShown)
	read: boolean, -- somebody has read the note or the tag
	calledOut: boolean, -- and the reader has said it
	carrier: Player?, -- who carries the fuse (Attributes.Player.CarryingFuse)
	lastAt: Vector3?, -- the carrier's last known position, where a lost fuse drops
	idleFrom: Vector3?, -- where the carrier stood when `idle` began
	idle: number, -- seconds the carrier has stayed within FuseIdleMove of it, across (a jump is not moving)
	onGround: number, -- seconds a dropped fuse has lain untouched away from home
	saidAt: number, -- `clock` at the last "Got the fuse.", -math.huge never
	tries: { [Player]: { at: number, wrong: number, lockedUntil: number } }, -- codes and switches, per player
	-- Set by Campaign/TowerPuzzles beyond the list above:
	spoken: string?, -- the code or the order as said, server-side until the first read publishes it as `shown`
	tier: string, -- where the thing went at the unlock: plan.tier, "Spare" or "Junction"
	atHome: boolean, -- the fuse lies in its case (not counting toward FuseReturnSeconds)
	homeSearch: { centre: Vector3, radius: number }?, -- the case's circle, put back when the fuse returns home
	turns: { number }, -- a fuse's board as it was last left: the quarter turns each tile stands at
	used: number, -- and how many turns that took, whoever made them
	hands: { [Player]: boolean }, -- who has the fuse's board open, and may hand its turns back
	connecting: number, -- seconds the fuse has been in its box with its wires not joined
	fitted: boolean, -- step has said "Fitted", which it does once
	clean: boolean, -- its lamp was lit within deal.budget turns: the bonus
}

export type Tower = {
	index: number,
	site: Site,
	model: Model,
	supplied: boolean,
	state: TowerState,
	progress: number, -- 0..1
	workers: number,
	contested: boolean,
	everLit: boolean,
	kindled: boolean, -- the kindle lure has fired this cycle
	halfDone: boolean, -- the 50 % lure/panic has fired (first lighting only)
	relight: boolean, -- this cycle is a relight (work x RelightFactor, no panic, no cache)
	knock: number, -- seconds a knock-capable boss has stood in the ring
	overrun: number, -- seconds the overrun condition has held
	--[[ The three stamps below are tick-accumulated clocks, never os.clock():
	     blownAt and lastThreatSay on the tower's own `age`, unlockAt on the
	     orchestrator's clock, so a solo pause freezes them (plan §8, Pause). ]]
	blownAt: number, -- `age` at the last blow, 0 never
	unlockAt: number, -- the orchestrator's clock when it unlocks, 0 = now/never
	lastThreatSay: number, -- `age` at the last threat line, -math.huge never
	lamps: { BasePart },
	lights: { Light },
	strobe: BasePart?,
	panel: BasePart?,
	radius: number, -- its circle: TOWERS.Radius, or CampaignConfig.Maze.Radius indoors
	ring: BasePart, -- the sibling holder part "FL Light Tower n Ring" (ring, beam, sparks)
	beam: any, -- LightMarks.Column: the beam over it
	cache: { Model },
	trove: any, -- Trove: the model, the ring holder, beam, hum, sparks

	-- Set by Towers.build beyond the plan's list:
	age: number, -- seconds this tower has been stepped (paused time excluded)
	threat: number, -- 0..1: how close a knock or an overrun is to blowing it (FL_TowerThreat)
	isTarget: boolean, -- the tower the objective and the arrow point at
	isNext: boolean, -- the same, and before it has power the one that is about to: the light stands over it
	pads: { BasePart }, -- item pads reserved under its footprint, released by Towers.destroy
	clearance: number, -- half-diagonal + margin (the pad radius); the respawn ring is max(RespawnRing, it)
	crown: Vector3, -- just over the middle of the lamps, where the beam rises from
	circle: any, -- LightMarks.Ring: the ring on the ground, which `ring` holds
	sparks: ParticleEmitter?,
	lensLook: any, -- each lens part's authored look, put back when it goes dark
	brightness: any, -- each light's built brightness, scaled by lightFactor while lit
	hum: Sound?, -- the TowerRun loop while lit, owned by `trove`
	look: string?, -- the look `apply` last put on, so it only writes on a change
	beamLook: string?,
	lightFactor: number, -- the brightness scale refreshBrightness last applied
	shafts: { Beam }, -- the built-in tower's light shafts, on while lit (applyLit); empty on a supplied tower
	puffs: ParticleEmitter?, -- the built-in tower's grey exhaust puffs, on while Lit
	soot: ParticleEmitter?, -- the built-in tower's black exhaust smoke, on while Blown

	-- Set by TowerPuzzles.prepare: nil for a tower without one, and with TowerPuzzles.Enabled off.
	puzzle: TowerPuzzle?,
}

-- Where it lands and where the team boards (who boards is Attributes.Player.CampaignSeat),
-- nothing about the flight: no way in or out, which every client fits to these itself with
-- CutsceneController's previewFrame.
export type Landing = {
	position: Vector3, -- ground point under the helicopter's pivot (the cutscene frame's lz)
	-- flat unit: the nose direction when landed, flat(board - position):Cross(Vector3.yAxis).Unit,
	-- which turns the helicopter's open LEFT door toward the team; worked out again at T0 with board
	facing: Vector3,
	hover: number, -- studs above the ground the pivot stops at (0 = skids down)
	board: Vector3, -- the centre of the team boarding: the finale site at unlock, the team's centre at T0
	source: string, -- "Pad" | "SupplyDrop" | "Ring" | "Hover"
}

export type CampaignVerdict = {
	towersLit: number, -- towers ever lit by the end
	towersTotal: number,
	powered: boolean,
	finaleWave: number, -- 0 = never reached, else 1..3
	signal: boolean, -- no radio mast: a light tower, or the switch box at the start, sent the signal
	wave: number, -- FL_CampaignWave at the end
	escaped: { string }, -- names of players who boarded (Victory only): the whole team that got out
	--[[ Both as it was the moment the finale was survived, before the film stands anybody up.
	     `together`: two or more were in it and none of them was dead (NOBODY LEFT BEHIND).
	     `fallen`: the names (player.Name, as in `escaped`) of those who were, who read CARRIED
	     OUT and are never blamed. false and nobody after a loss. ]]
	together: boolean,
	fallen: { string },
	seconds: number?, -- how long the round took, when RoundService said; missing rather than guessed at
}

export type Ctx = {
	active: boolean,
	state: string, -- "" | "Prep" | "Towers" | "Unlocked" | "Finale" | "Cutscene" | "Ended"
	root: Model?, -- the live map
	folder: Folder, -- Workspace.FL_Campaign
	towers: { Tower },
	target: number, -- 0 = none
	journal: any, -- ModelKit.Journal: every property changed on a map instance, restored at reset
	trove: any, -- everything built this round
	maze: any, -- Maze.Survey: nil on the other maps, and when the walk found no floor
	finale: {
		beacon: Instance?, -- the Finale Beacon (a Model, a BasePart, or a Folder of parts) in the map
		redLights: { Instance }, -- each Red Beacon Light (Model or BasePart), or the procedural one
		switch: Instance?, -- the Power Switch part/model, or the fallback prop
		site: Vector3?, -- where the finale is fought: the mast foot, or the last tower's ring centre
		label: string, -- CampaignConfig.Copy.PromptMast or Copy.PromptSignal
		signalTower: number, -- 0 when there is a mast, else the index of the tower that sends the signal
		landing: Landing?,
		unlockedAt: number,
		poweredAt: number,
		nextLureAt: number,
		saidClose: boolean,
		saidLast: boolean,
		door: any, -- WayOut's record, nil on the other maps
	},
	-- startedAt is T0, the cutscene's start; seats is the boarding order
	cutscene: { running: boolean, startedAt: number, seats: { [Player]: number } },
	-- Whether nobody was dead as the finale was survived, and who was; nil until then.
	stood: { together: boolean, fallen: { string } }?,
	verdict: CampaignVerdict?, -- frozen by resolve(), kept until the next prep
}

return {}
