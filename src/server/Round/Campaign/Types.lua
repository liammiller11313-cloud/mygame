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
	source: string, -- "Spot" | "SupplyDrop" | "Pad" | "Flow" | "SpawnNode" | "Crate" | "Ring"
	pad: BasePart?, -- an FL_ItemSpawn pad to reserve
	along: number, -- flow distance from the survivor spawn (or straight-line)
	open: string, -- "Strict" | "Relaxed" | "Any"
}

export type TowerState = "Locked" | "Dark" | "Kindling" | "Lit" | "Blown"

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
	ring: BasePart, -- the sibling holder part "FL Light Tower n Ring" (ring, beam, sparks)
	beam: Beam?,
	cache: { Model },
	trove: any, -- Trove: the model, the ring holder, beam, hum, sparks

	-- Set by Towers.build beyond the plan's list:
	age: number, -- seconds this tower has been stepped (paused time excluded)
	threat: number, -- 0..1: how close a knock or an overrun is to blowing it (FL_TowerThreat)
	isTarget: boolean, -- the tower the objective and the arrow point at
	pads: { BasePart }, -- item pads reserved under its footprint, released by Towers.destroy
	clearance: number, -- half-diagonal + margin (the pad radius); the respawn ring is max(RespawnRing, it)
	crown: Vector3, -- just over the middle of the lamps, where the beam rises from
	adornment: any, -- the CylinderHandleAdornment "Ring"
	sparks: ParticleEmitter?,
	lensLook: any, -- each lens part's authored look, put back when it goes dark
	brightness: any, -- each light's built brightness, scaled by lightFactor while lit
	hum: Sound?, -- the TowerRun loop while lit, owned by `trove`
	look: string?, -- the look `apply` last put on, so it only writes on a change
	beamLook: string?,
	lightFactor: number, -- the brightness scale refreshBrightness last applied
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
	},
	-- startedAt is T0, the cutscene's start; seats is the boarding order
	cutscene: { running: boolean, startedAt: number, seats: { [Player]: number } },
	verdict: CampaignVerdict?, -- frozen by resolve(), kept until the next prep
}

return {}
