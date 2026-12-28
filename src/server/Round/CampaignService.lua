--!nonstrict
--[[
	CampaignService — the light towers, the radio mast and the escape.

	The orchestrator of a Campaign round's objectives. RoundService drives the
	round (the ladder of waves, the finale's three, the hold for the cutscene)
	and asks this what to say, how hard to lean and where the dead come back;
	this owns everything about the objectives themselves and tells the round
	when the finale begins.

	── THE ROUND, AS THIS SEES IT ──────────────────────────────────────────────
	  Prep      RoundService's prep calls onPrep in Wally's slot: the towers'
	            sites are chosen and every tower is built, Locked, down the
	            route (Campaign/Sites, Campaign/Towers); the radio mast is found
	            (Campaign/Finale.arm) and the helicopter readied
	            (Campaign/Cutscene.prepare). The arrow points at LIGHT TOWER 1.
	  Towers    wave 1 unlocks tower 1. A tower lit for the first time unlocks
	            the next one UnlockDelay later. Five times a second every
	            unlocked tower is stepped with who is in its ring (Towers.step)
	            and what it does is acted on here: the lures, the panics, the
	            radio, the cache, the beats, the arrow, the objective's clause.
	            A tower with a puzzle unlocks Sealed instead, and its puzzle is
	            stepped (Campaign/TowerPuzzles) until it is solved and goes Dark.
	  Unlocked  every tower has been lit at least once (or, with no tower on
	            the map at all, the stage reached Finale.UnlockFallbackStage):
	            Finale.unlock puts the mast on standby and makes its switch
	            the POWER ON target.
	  Finale    the first POWER ON to finish (SurvivorService calls onPowerOn)
	            hands RoundService the finale's three waves.
	  Cutscene  the finale's last wave ended with the team alive
	            (onFinaleSurvived): Campaign/Cutscene starts the escape, and
	            when it says so this ends the round as a Victory.
	  Ended     resolve() froze the verdict inside endRound.
	Then roundEnded, the lobby or a map change tears it all down: the towers,
	their rings and beams and uncollected caches, the mast's borrowed look (the
	journal), the arrow and every FL_Campaign* attribute. The verdict alone is
	kept, until the next Campaign prep.

	A tower that has been lit once counts toward the finale for good; one that
	goes out only makes the night harder (getPressureScale, getSkyElapsed)
	until it is lit again, and a relight is half the work. Nothing about a
	tower, the mast or the helicopter can lose a round.

	── TIME ────────────────────────────────────────────────────────────────────
	The tick runs on Heartbeat every Towers.Tick seconds, with the time since
	the last one (never more than MAX_STEP, so a long hitch costs a second, not
	a blown tower). Every timer in here and in Towers is accumulated from
	those ticks, and the ticks stop while FL_Paused is on, so a solo pause
	freezes a fill, a knock, an overrun, an unlock and a cooldown alike.

	── HOW EVERYTHING ELSE TALKS TO IT ─────────────────────────────────────────
	By Registry name at call time, guarded with typeof and pcall. Every public
	read gives the neutral answer outside a Campaign round — no clause, no
	respawn spot, (1, 1), "", nothing lit, nothing refused, no verdict — so a
	caller needs no mode check of its own (`live` below is the check). Every
	call this makes into another system is guarded the same way.

	The moments of a round go to every client as Remotes.CampaignBeat (see
	`beat`); its state is all attributes (Attributes.Game.Campaign*, and each
	tower model's Attributes.LightTower), so a player who joins late needs
	nothing from the remote.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local Cutscene = require(script.Parent.Campaign.Cutscene)
local Finale = require(script.Parent.Campaign.Finale)
local Maze = require(script.Parent.Campaign.Maze)
local ModelKit = require(script.Parent.Campaign.ModelKit)
local Sites = require(script.Parent.Campaign.Sites)
local TowerPuzzles = require(script.Parent.Campaign.TowerPuzzles)
local Towers = require(script.Parent.Campaign.Towers)
local Types = require(script.Parent.Campaign.Types)
local WayOut = require(script.Parent.Campaign.WayOut)
local WorkLights = require(script.Parent.Campaign.WorkLights)

type Ctx = Types.Ctx
type Tower = Types.Tower
type CampaignVerdict = Types.CampaignVerdict

local CAMPAIGN = GameModeConfig.Modes.Campaign
local GA = Attributes.Game
local COPY = CampaignConfig.Copy
local TOWERS = CampaignConfig.Towers
local FINALE = CampaignConfig.Finale
local CUTSCENE = CampaignConfig.Cutscene
local NUDGE = CampaignConfig.Nudge

-- The longest tick: a hitch longer than this is counted as this long.
local MAX_STEP = 1
-- How long a radio line holds (RoundService's own for an announcement).
local SAY_SECONDS = 3.2
-- With no cutscene to play, the round ends this long after the finale.
local END_WITHOUT_CUTSCENE = 1
-- How far over a tower's ring the arrow points: about a survivor's chest.
local ARROW_LIFT = 3

local CampaignService = {}

-- The round's shared state, built the first time a Campaign round asks for it.
local context: Ctx? = nil

-- Seconds this round's objectives have been ticked (pauses excluded).
local clock = 0
local accumulator = 0
-- The tower the objective's clause names: the target, and between one tower
-- lighting and the next unlocking, the one before (so the line does not flicker).
local clauseTower = 0
-- What the arrow points at ("tower n" or "mast") and the label it was given.
local arrowKey: string? = nil
local arrowLabel: string? = nil
-- How many lit towers were out at the last budget refresh.
local lastOut = 0
local nextBrightnessAt = 0
-- serverNow() the round is ended at when there is no cutscene to wait for, 0 none.
local endAt = 0
-- Where the team was when it last got anything done (stuckAt), when on `clock` RADIO reminds it next, and how often it has.
local nudge = { key = nil :: string?, dueAt = 0, said = 0 }

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[CampaignService] " .. message)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

-- RoundService, but only while it is running a Campaign round.
local function campaignRound(): any?
	local round = Registry.find("RoundService")
	if not round or typeof(round.getMode) ~= "function" then
		return nil
	end
	local ok, mode = pcall(round.getMode, round)
	return if ok and mode == CAMPAIGN then round else nil
end

-- The one gate every public read goes through: a Campaign round, armed by its prep.
local function live(): boolean
	return context ~= nil and context.active and campaignRound() ~= nil
end

local function roundCall(method: string, ...: any): any
	local round = campaignRound()
	if not round or typeof(round[method]) ~= "function" then
		return nil
	end
	local ok, result = pcall(round[method], round, ...)
	if not ok then
		warnOnce("round:" .. method, "RoundService:" .. method .. " threw: " .. tostring(result))
		return nil
	end
	return result
end

local function serviceCall(name: string, method: string, ...: any): (boolean, any)
	local service = Registry.find(name)
	if not service or typeof(service[method]) ~= "function" then
		return false, nil
	end
	local ok, result = pcall(service[method], service, ...)
	if not ok then
		warnOnce(name .. ":" .. method, name .. ":" .. method .. " threw: " .. tostring(result))
	end
	return ok, result
end

-- Attributes replicate on write, so an unchanged value is never written.
local function setGame(name: string, value: any)
	if Workspace:GetAttribute(name) ~= value then
		Workspace:SetAttribute(name, value)
	end
end

-- Back to neutral, but only an attribute a Campaign round has written: a Classic
-- server never gains an FL_Campaign attribute from this.
local function clearGame(name: string, neutral: any)
	local current = Workspace:GetAttribute(name)
	if current ~= nil and current ~= neutral then
		Workspace:SetAttribute(name, neutral)
	end
end

--[[ A moment, to every client: TowerUnlocked, TowerReady (its puzzle solved),
     CleanFuse (and it was done without a wrong try: the bonus), FuseDropped (`name`:
     what of it, a Fuse, a Can or a Key) and FuseIn (sent by Campaign/TowerPuzzles through the hook start() hands
     it), TowerKindled, TowerLit, TowerThreat, TowerBlown, TowerRelit,
     FinaleUnlocked, PowerOn (`name`, who threw it), ChopperClose or Nudge
     (RADIO has just reminded them), with `index`, `position` and `seconds`
     where they mean something. Moments only: the state is in attributes. ]]
local function beat(kind: string, payload: { [string]: any }?)
	payload = payload or {}
	payload.kind = kind
	Remotes.Event.CampaignBeat:FireAllClients(payload)
end

-- The radio, through RoundService, the one voice of the round.
local function say(text: string)
	local round = Registry.find("RoundService")
	if round and typeof(round.announce) == "function" then
		pcall(round.announce, round, COPY.Radio, text, SAY_SECONDS)
	end
end

local function rosterCount(): number
	local _, count = serviceCall("SurvivorService", "getRosterCount")
	return math.max(math.floor(tonumber(count) or 1), 1)
end

local function playAt(tower: Tower, key: string)
	if tower.ring and tower.ring.Parent then
		serviceCall("AudioService", "play", "Campaign", key, tower.ring)
	end
end

local function lure(position: Vector3, spec: { Radius: number, Seconds: number }, limit: number)
	serviceCall("InfectedService", "lureCapped", position, spec.Radius, spec.Seconds, limit)
end

local function panic(position: Vector3, waves: number)
	if waves > 0 then
		serviceCall("DirectorService", "triggerPanicEvent", position, waves)
	end
end

local function freshFinale()
	return {
		beacon = nil,
		redLights = {},
		switch = nil,
		site = nil,
		label = COPY.PromptMast,
		signalTower = 0,
		landing = nil,
		unlockedAt = 0,
		poweredAt = 0,
		nextLureAt = 0,
		saidClose = false,
		saidLast = false,
		door = nil,
	}
end

-- ════════════════════════════════════════════════════════════════════════════
--  Publishing: the attributes, the target and the arrow
-- ════════════════════════════════════════════════════════════════════════════

--[[ The tower to light next: the lowest-numbered one that is unlocked and has
     never been lit, 0 for none. At most one ever is, since each unlocks only
     after the one before it first lights. ]]
local function updateTarget()
	local ctx = context :: Ctx
	local target = 0
	for _, tower in ctx.towers do
		if tower.state ~= "Locked" and not tower.everLit then
			target = tower.index
			break
		end
	end
	ctx.target = target
	-- Before wave 1, and in the breath between two towers, the one that is about to have power:
	-- the light stands over it already, so there is somewhere to be walking to.
	local due = target
	for _, tower in ctx.towers do
		if due == 0 and not tower.everLit then
			due = tower.index
		end
		tower.isTarget = tower.index == target
		tower.isNext = tower.index == due
	end
	if target > 0 then
		clauseTower = target
	end
end

local function publish()
	local ctx = context :: Ctx
	local lit, ever = 0, 0
	for _, tower in ctx.towers do
		if tower.state == "Lit" then
			lit += 1
		end
		if tower.everLit then
			ever += 1
		end
		Towers.apply(tower)
	end
	setGame(GA.CampaignState, ctx.state)
	setGame(GA.CampaignTowersLit, lit)
	setGame(GA.CampaignTowersEver, ever)
	setGame(GA.CampaignTowersTotal, #ctx.towers)
	setGame(GA.CampaignTarget, ctx.target)
	if ctx.maze then
		-- The leg to follow: to the first light never lit, and with every one lit to the door.
		local leg = #ctx.towers + 1
		for index = #ctx.towers, 1, -1 do
			leg = if ctx.towers[index].everLit then leg else index
		end
		pcall(WorkLights.lead, ctx, leg)
	end
end

--[[ The arrow (FL_WaypointPosition and FL_WaypointLabel). Never written over
     the extraction's EVAC, and only ever taken down when the label on it is
     still ours: a loot room's arrow is the puzzle's to take down. ]]
local function writeArrow(position: Vector3?, label: string?)
	local current = Workspace:GetAttribute(GA.WaypointLabel)
	if current == GameModeConfig.Extraction.Label then
		return
	end
	if position and label then
		Workspace:SetAttribute(GA.WaypointPosition, position)
		Workspace:SetAttribute(GA.WaypointLabel, label)
		arrowLabel = label
	elseif arrowLabel ~= nil then
		if current == arrowLabel then
			Workspace:SetAttribute(GA.WaypointPosition, nil)
			Workspace:SetAttribute(GA.WaypointLabel, "")
		end
		arrowLabel = nil
	end
end

local function finaleSite(ctx: Ctx): Vector3?
	local ok, site = pcall(Finale.getSite, ctx)
	return if ok and typeof(site) == "Vector3" then site else nil
end

--[[ Whether the finale is a signal rather than the radio mast: no Finale
     Beacon in the map, so the last tower sends it (F8, signalTower is its
     index) or, with no tower either, a switch box at the spawn does (F9,
     Finale.unlock labels it SIGNAL with no tower to name). ]]
local function isSignal(ctx: Ctx): boolean
	return ctx.finale.signalTower > 0 or ctx.finale.label == COPY.PromptSignal
end

--[[ Where the arrow points now: the next tower to light (tower 1 through
     prep, the target once it is unlocked, and the one about to unlock in
     between; while its puzzle shows an amber circle, the circle, labelled
     FUSE, FUEL, KEY, CODE NOTE, SWITCH TAG or CONNECT THE FUSE), then the power prompt
     (RADIO MAST, or LIGHT TOWER n for a signal tower) through the finale,
     and nothing in the cutscene. ]]
local function arrowTarget(ctx: Ctx): (string?, Vector3?, string?)
	local state = ctx.state
	if state == "Prep" or state == "Towers" then
		for _, tower in ctx.towers do
			if not tower.everLit then
				local ok, key, position, label = pcall(TowerPuzzles.arrowFor, tower)
				if ok and key then
					return key, position, label
				end
				return "tower" .. tower.index,
					tower.site.position + Vector3.yAxis * ARROW_LIFT,
					string.format(COPY.ArrowTower, tower.index)
			end
		end
	elseif state == "Unlocked" or state == "Finale" then
		local mast = Workspace:GetAttribute(GA.CampaignMast)
		local position = if typeof(mast) == "Vector3" then mast else finaleSite(ctx)
		local signal = ctx.finale.signalTower
		local label = if signal > 0
			then string.format(COPY.ArrowTower, signal)
			elseif isSignal(ctx) then COPY.PromptSignal
			else COPY.ArrowMast
		return "mast", position, label
	end
	return nil, nil, nil
end

-- `force` re-asserts it even unchanged: each breather takes the arrow back.
local function refreshArrow(force: boolean?)
	local ctx = context :: Ctx
	local key, position, label = arrowTarget(ctx)
	if key == arrowKey and not force then
		return
	end
	arrowKey = key
	writeArrow(position, label)
end

--[[ The arrow put back when something took it down without putting its own
     up: PuzzleService clears the waypoint every time a round starts (on the
     RoundState attribute), and with deferred signals that lands after onPrep
     has pointed it at light tower 1, so the team would walk prep and wave 1
     with no arrow. Another system's own arrow (a loot room's) is not empty
     and keeps the screen until the next breather takes it back (T15). ]]
local function healArrow()
	if arrowLabel ~= nil and (Workspace:GetAttribute(GA.WaypointLabel) or "") == "" then
		refreshArrow(true)
	end
end

local function clearAttributes()
	clearGame(GA.CampaignState, "")
	clearGame(GA.CampaignTowersLit, 0)
	clearGame(GA.CampaignTowersEver, 0)
	clearGame(GA.CampaignTowersTotal, 0)
	clearGame(GA.CampaignTarget, 0)
	clearGame(GA.CampaignPowered, false)
	--[[ The mast's and the cutscene's own, which Finale.reset and
	     Cutscene.reset clear first; here as the backstop, so a round that
	     ended any way at all leaves nothing behind. CampaignWave is
	     RoundService's and is left to it. ]]
	clearGame(GA.CampaignMast, nil)
	clearGame(GA.CampaignMastLabel, "")
	clearGame(GA.CampaignCutsceneAt, 0)
	clearGame(GA.CampaignLZ, nil)
	clearGame(GA.CampaignLZFacing, nil)
	clearGame(GA.CampaignHover, 0)
	clearGame(GA.CampaignBoard, nil)
	clearGame(GA.CampaignDoorOpen, false)
	clearGame(GA.CampaignExit, nil)
	clearGame(GA.CampaignExitAt, 0)
end

-- ════════════════════════════════════════════════════════════════════════════
--  Arming and tearing down
-- ════════════════════════════════════════════════════════════════════════════

--[[ Everything a round built, taken down, and every map instance it borrowed
     put back. Safe to call any number of times, and from Classic: it touches
     nothing unless a Campaign prep armed the context, and the first teardown
     disarms it, so a Classic or Versus round ending on a server that once ran
     Campaign never reaches Finale.reset or Cutscene.reset. Nothing Campaign
     builds exists while the context is disarmed (only onPrep arms it, before
     building). The verdict is kept: it is read after the round, until the
     next Campaign prep. ]]
local function teardown()
	local ctx = context
	if not ctx or not ctx.active then
		return
	end
	-- The puzzles' props, tags and pads first, while every tower they hang off is still there.
	local puzzled, problem = pcall(TowerPuzzles.reset, ctx)
	if not puzzled then
		warnOnce("puzzlereset", "TowerPuzzles.reset threw: " .. tostring(problem))
	end
	local ok, err = pcall(Cutscene.reset, ctx)
	if not ok then
		warnOnce("cutscenereset", "Cutscene.reset threw: " .. tostring(err))
	end
	ok, err = pcall(Finale.reset, ctx)
	if not ok then
		warnOnce("finalereset", "Finale.reset threw: " .. tostring(err))
	end
	for _, tower in ctx.towers do
		pcall(Towers.destroy, tower)
	end
	table.clear(ctx.towers)
	pcall(function()
		ctx.journal:restore()
	end)
	WorkLights.reset()
	ctx.maze = nil
	ctx.trove:destroy()
	ctx.trove = Trove.new()

	writeArrow(nil, nil)
	arrowKey = nil
	clearAttributes()

	ctx.active = false
	ctx.state = ""
	ctx.root = nil
	ctx.target = 0
	ctx.finale = freshFinale()
	ctx.cutscene = { running = false, startedAt = 0, seats = {} }

	clock = 0
	accumulator = 0
	clauseTower = 0
	lastOut = 0
	nextBrightnessAt = 0
	endAt = 0
	nudge.key, nudge.dueAt, nudge.said = nil, 0, 0
end

--[[ An author's Light Tower Spot markers are hidden for the round (they should
     be invisible and non-colliding anyway; this makes sure), through the
     journal, so a Classic round on the same map finds them as they were. A
     Decal (or a Texture) shows however see-through its part is, and so does
     a gui on it: docs/CAMPAIGN.md suggests a Decal on the front face to show
     which way a marker points, which would otherwise float at the tower's
     foot all round. ]]
local function hideMarkers(ctx: Ctx, root: Instance)
	for _, marker in ModelKit.findAll(root, CampaignConfig.Models.TowerSpot) do
		for _, part in ModelKit.partsOf(marker.instance) do
			ctx.journal:set(part, "Transparency", 1)
			ctx.journal:set(part, "CanCollide", false)
			ctx.journal:set(part, "CanQuery", false)
			ctx.journal:set(part, "CanTouch", false)
		end
		for _, descendant in marker.instance:GetDescendants() do
			if descendant:IsA("Decal") then
				ctx.journal:set(descendant, "Transparency", 1)
			elseif descendant:IsA("SurfaceGui") or descendant:IsA("BillboardGui") then
				ctx.journal:set(descendant, "Enabled", false)
			end
		end
	end
end

--[[ A FIND THE WAY OUT map's work lights: walked to from the spawn (Campaign/Maze), which is also what the cable and the exit
     door go by. None when the walk finds no floor: the round is then the one a map without room for towers gets. ]]
local function mazeSites(ctx: Ctx, root: Instance): { Types.Site }
	local walked, survey = pcall(Maze.survey, root)
	if not walked or not survey then
		warnOnce(
			"maze",
			"the maze could not be walked, so this round has no lights"
				.. (if walked then "" else ": " .. tostring(survey))
		)
		return {}
	end
	ctx.maze = survey
	local placed, sites = pcall(Maze.sites, survey, CampaignConfig.Maze.Lights, Random.new())
	if not placed then
		warnOnce("mazesites", "Maze.sites threw, so this round has no lights: " .. tostring(sites))
		sites = {}
	end
	print(Maze.told(survey, sites))
	return sites
end

local function buildTowers(ctx: Ctx, root: Instance)
	local input, sites = nil, nil
	if CampaignConfig.wayOut() then
		sites = mazeSites(ctx, root)
	else
		local ok, gathered = pcall(Sites.gather, root)
		if not ok then
			warnOnce(
				"gather",
				"Sites.gather threw, so this round has no light towers: " .. tostring(gathered)
			)
			return
		end
		local picked, chosen = pcall(Sites.pick, gathered)
		if not picked then
			warnOnce("pick", "Sites.pick threw, so this round has no light towers: " .. tostring(chosen))
			return
		end
		input, sites = gathered, chosen
	end
	local folder = ctx.folder:FindFirstChild("Towers") or ctx.folder
	for _, site in sites do
		local built, tower = pcall(Towers.build, #ctx.towers + 1, site, folder)
		if built then
			table.insert(ctx.towers, tower)
			if site.indoors then
				pcall(WorkLights.rooms, tower, false)
			end
		else
			warnOnce("build", "a light tower could not be built: " .. tostring(tower))
		end
	end
	if CampaignConfig.Debug.DrawSites and input then
		local debug = ctx.folder:FindFirstChild("Debug") or ctx.folder
		local drawn, parts = pcall(Sites.draw, input, sites, debug)
		if drawn then
			for _, part in parts do
				ctx.trove:add(part)
			end
		end
	end
end

--[[ The orange cable: from the spawn to the first light, from each to the next, and on to the exit door. Guarded: a round
     without it is harder to find a way through, and no worse than that. ]]
local function layCable(ctx: Ctx)
	local laid, why = pcall(function()
		local ways = {}
		local from = ctx.maze.start.floor
		for _, tower in ctx.towers do
			table.insert(ways, Maze.path(ctx.maze, from, tower.site.position))
			from = tower.site.position
		end
		if ctx.finale.door and ctx.finale.site then
			table.insert(ways, Maze.path(ctx.maze, from, ctx.finale.site))
		end
		WorkLights.cable(ctx, ways)
	end)
	if not laid then
		warnOnce("cable", "the cable could not be laid: " .. tostring(why))
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  The towers
-- ════════════════════════════════════════════════════════════════════════════

local function skyProgress(): number
	local _, progress = serviceCall("AtmosphereService", "getProgress")
	return tonumber(progress) or 0
end

local function refreshObjective()
	roundCall("refreshObjective")
end

--[[ A tower's ring comes on: Sealed, blue-grey, when it has a puzzle to solve
     first (its props go up now: TowerPuzzles.arm), else Dark. A puzzle that
     cannot be armed is given up on and the tower unlocks Dark all the same,
     so none is ever sealed for good. `refresh` says the objective again with
     the new clause; wave 1's unlock passes false, because it happens inside
     RoundService's waveChanged, just before the round says the wave's own
     line (with this clause in it), and saying it twice plays the objective
     sound twice. ]]
local function unlockTower(tower: Tower, refresh: boolean)
	if TowerPuzzles.needs(tower) then
		Towers.seal(tower)
		local ok, armed, why = pcall(TowerPuzzles.arm, context, tower)
		if not ok or armed ~= true then
			pcall(TowerPuzzles.abandon, context, tower)
			Towers.solve(tower)
			warnOnce(
				"puzzlearm" .. tower.index,
				string.format(
					"light tower %d unlocked without its puzzle, because TowerPuzzles.arm %s: %s",
					tower.index,
					if ok then "failed" else "threw",
					tostring(if ok then why else armed)
				)
			)
		end
	else
		Towers.unlock(tower)
	end
	updateTarget()
	beat("TowerUnlocked", { index = tower.index, position = tower.site.position })
	-- From the state it ended in: a puzzle that failed to arm says the plain line.
	say(
		if tower.state == "Sealed"
			then TowerPuzzles.sayFor(tower)
			else string.format(COPY.SayUnlock, tower.index)
	)
	refreshArrow()
	publish()
	if refresh then
		refreshObjective()
	end
end

--[[ A clean job at a tower's puzzle (TowerPuzzles.bonusFor): the tower starts
     `share` charged, and everybody in the round is paid a little, by the rule
     the round's own bonus goes by (dead is still in it, reading the menu is
     not). The card stamps it, after the tower's READY. ]]
local function payCleanJob(tower: Tower, share: number)
	Towers.headStart(tower, share)
	for _, player in Players:GetPlayers() do
		local asked, tookPart = serviceCall("StatsService", "tookPart", player)
		if player:GetAttribute(Attributes.Player.LeftMatch) ~= true and (not asked or tookPart) then
			serviceCall("EconomyService", "award", player, EconomyConfig.CleanFuseBonus)
		end
	end
	beat("CleanFuse", { index = tower.index, position = tower.site.position })
end

--[[ A Sealed tower's puzzle is done (TowerPuzzles.step said so, or gave up):
     its ring turns white and it is lit like any other. The card stamps LIGHT
     TOWER n READY, and RADIO says the line an unlock without a puzzle says. ]]
local function onPuzzleSolved(tower: Tower)
	Towers.solve(tower)
	updateTarget()
	beat("TowerReady", { index = tower.index, position = tower.site.position })
	local asked, share = pcall(TowerPuzzles.bonusFor, tower)
	if asked and share then
		payCleanJob(tower, share)
	end
	say(string.format(COPY.SayUnlock, tower.index))
	refreshArrow()
	publish()
	refreshObjective()
end

-- Wave 1 has begun: the towers stage starts, and tower 1 with it.
local function beginTowers(refresh: boolean)
	local ctx = context :: Ctx
	if ctx.state ~= "Prep" then
		return
	end
	ctx.state = "Towers"
	local first = ctx.towers[1]
	if first then
		unlockTower(first, refresh)
	else
		publish()
		if refresh then
			refreshObjective()
		end
	end
end

--[[ §16.1: every tower has been lit (or there are none and the stage got
     there). The state flips first, so matchmaking stops admitting joiners at
     once; then the mast goes to standby and its switch becomes the target
     (Finale.unlock), the beat and the radio, the arrow and the line. ]]
local function unlockFinale()
	local ctx = context :: Ctx
	if ctx.state ~= "Towers" then
		return
	end
	ctx.state = "Unlocked"
	publish()
	local ok, err = pcall(Finale.unlock, ctx)
	if not ok then
		warnOnce("finaleunlock", "Finale.unlock threw: " .. tostring(err))
	end
	beat("FinaleUnlocked", { position = finaleSite(ctx) })
	if #ctx.towers > 0 then
		local signal = ctx.finale.signalTower
		say(if signal > 0 then string.format(COPY.SayAllLitSignal, signal) else COPY.SayAllLit)
	end
	refreshArrow()
	refreshObjective()
end

local function everLitCount(ctx: Ctx): number
	local count = 0
	for _, tower in ctx.towers do
		if tower.everLit then
			count += 1
		end
	end
	return count
end

-- The kind's display name, for "The Tank is on light tower 2!".
local function bossName(kind: string?): string
	local definition = if kind then InfectedConfig.get(kind) else nil
	return if definition then definition.displayName else "big one"
end

--[[ What a tower's step said, acted on: T8 to T12. `workers` are the players
     in its ring this tick (credited when it first lights) and `census` what
     else is in it (the boss named in a threat). ]]
local function onTowerEvent(tower: Tower, event: string, workers: { Player }, census: any, roster: number)
	local ctx = context :: Ctx
	local index, position = tower.index, tower.site.position
	if event == "Kindled" then
		playAt(tower, "TowerStart")
		lure(position, TOWERS.KindleLure, CampaignConfig.perRoster(TOWERS.LureLimit, roster))
		-- The first two towers only, so the line stays fresh.
		if not tower.relight and index <= 2 then
			say(COPY.SayKindle)
		end
		beat("TowerKindled", { index = index, position = position })
	elseif event == "Half" then
		lure(position, TOWERS.HalfLure, CampaignConfig.perRoster(TOWERS.LureLimit, roster))
		local crowds = CampaignConfig.perRoster(TOWERS.HalfPanicWaves, roster)
		panic(position, crowds)
		-- One or two players get no crowd on top, but the noise is as loud: the wave's own wall comes for it.
		if crowds == 0 then
			serviceCall("DirectorService", "callSurge")
		end
	elseif event == "Lit" then
		local relit = tower.relight
		Towers.refreshBrightness(tower, skyProgress())
		Towers.apply(tower)
		TowerPuzzles.showLit(tower, true)
		if tower.site.indoors then
			pcall(WorkLights.rooms, tower, true)
		end
		playAt(tower, "TowerLit")
		if not relit then
			-- And it buys them peace: nobody new, to heal, to share and to walk.
			serviceCall("DirectorService", "calmFor", TOWERS.LitCalm)
			--[[ Credited for the first lighting only. A relight is the same
			     tower again, and paying for it would pay a team for letting
			     a crowd put its own light out and standing back in it. ]]
			for _, player in workers do
				serviceCall("StatsService", "credit", player, "lights", 1)
				serviceCall("BadgeService", "earn", player, "LightsOn")
			end
			Towers.dropCache(tower)
			local following = ctx.towers[index + 1]
			if following and following.state == "Locked" and following.unlockAt == 0 then
				following.unlockAt = clock + TOWERS.UnlockDelay
			end
		end
		beat(if relit then "TowerRelit" else "TowerLit", { index = index, position = position })
		say(string.format(if relit then COPY.SayRelit else COPY.SayLit, index))
		updateTarget()
		if ctx.state == "Towers" and #ctx.towers > 0 and everLitCount(ctx) == #ctx.towers then
			unlockFinale() -- which turns the arrow to the mast itself
		else
			-- On to the next tower (still Locked for UnlockDelay); a relight changes nothing.
			refreshArrow()
		end
	elseif event == "Threat" then
		local name = bossName(census and census.bossKind)
		playAt(tower, "TowerThreat")
		beat("TowerThreat", { index = index, position = position, name = name })
		say(string.format(COPY.SayThreat, name, index))
	elseif event == "Blown" then
		Towers.apply(tower)
		TowerPuzzles.showLit(tower, false)
		if tower.site.indoors then
			pcall(WorkLights.rooms, tower, false)
		end
		Towers.sparks(tower)
		playAt(tower, "TowerBlown")
		beat("TowerBlown", { index = index, position = position })
		say(string.format(COPY.SayBlown, index))
	end
end

local function inRing(tower: Tower, position: Vector3): boolean
	local offset = position - tower.site.position
	return math.abs(offset.Y) <= TOWERS.RadiusHeight
		and offset.X * offset.X + offset.Z * offset.Z <= tower.radius * tower.radius
end

--[[ T5: who is a worker in which ring. On their feet (Healthy or Hurt) with
     a root inside the ring's cylinder; the downed, the hanging, the pinned,
     the dead and the watching never count, and a Sealed ring takes nobody. ]]
local function gatherWorkers(ctx: Ctx): { [any]: { Player } }
	local found = {}
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getState) ~= "function" then
		return found
	end
	for _, player in Players:GetPlayers() do
		local ok, state = pcall(survivors.getState, survivors, player)
		if ok and (state == Enums.SurvivorState.Healthy or state == Enums.SurvivorState.Hurt) then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				for _, tower in ctx.towers do
					if
						tower.state ~= "Locked"
						and tower.state ~= "Sealed"
						and inRing(tower, root.Position)
					then
						found[tower] = found[tower] or {}
						table.insert(found[tower], player)
						break
					end
				end
			end
		end
	end
	return found
end

-- T7: the horde in one ring, as Towers.step wants it.
local function censusOf(tower: Tower, workers: { Player }): Towers.Census
	local commons, specials, boss = 0, 0, nil
	local infected = Registry.find("InfectedService")
	if infected and typeof(infected.countNear) == "function" then
		local ok, c, s, b =
			pcall(infected.countNear, infected, tower.site.position, tower.radius, TOWERS.RadiusHeight)
		if ok then
			commons, specials, boss =
				tonumber(c) or 0, tonumber(s) or 0, if typeof(b) == "string" then b else nil
		end
	end
	return {
		workers = #workers,
		hostiles = Towers.hostiles(commons, specials, boss),
		commons = commons,
		bossKind = boss,
	}
end

local function stepTowers(ctx: Ctx, dt: number)
	-- The next tower's unlock, UnlockDelay after the one before first lit.
	for _, tower in ctx.towers do
		if tower.state == "Locked" and tower.unlockAt > 0 and clock >= tower.unlockAt then
			tower.unlockAt = 0
			unlockTower(tower, true)
		end
	end

	-- F9: no tower could be placed, so the finale unlocks on the stage instead.
	if ctx.state == "Towers" and #ctx.towers == 0 then
		local stage = tonumber(roundCall("getWaveIndex")) or 0
		if stage >= FINALE.UnlockFallbackStage then
			unlockFinale()
		end
	end

	local roster = rosterCount()
	local workers = gatherWorkers(ctx)
	local none = {}
	for _, tower in ctx.towers do
		local state = tower.state
		if state == "Sealed" then
			-- Its puzzle, never Towers.step: a Sealed ring takes no workers and fills no bar.
			local ok, event = pcall(TowerPuzzles.step, ctx, tower, dt, roster)
			if not ok then
				warnOnce(
					"puzzlestep" .. tower.index,
					string.format(
						"TowerPuzzles.step threw, so light tower %d skips the rest of its puzzle: %s",
						tower.index,
						tostring(event)
					)
				)
				pcall(TowerPuzzles.abandon, ctx, tower)
				onPuzzleSolved(tower)
			elseif event == "Solved" then
				onPuzzleSolved(tower)
			elseif event == "Fitted" then
				refreshObjective() -- the fuse is in, and the clause asks for its wires now
			end
		elseif state ~= "Locked" then
			local inside = workers[tower] or none
			local census = if state == "Blown"
				then { workers = 0, hostiles = 0, commons = 0, bossKind = nil }
				else censusOf(tower, inside)
			local event = Towers.step(tower, census, roster, dt)
			if event then
				onTowerEvent(tower, event, inside, census, roster)
			end
		end
	end
	-- A puzzle step moves the arrow (a fuse taken, a note read): key-compared, so a write only then.
	refreshArrow()

	-- T13: the dark spreads, or recedes, at the round's one budget seam.
	local out = Towers.outCount(ctx.towers)
	if out ~= lastOut then
		lastOut = out
		roundCall("refreshBudget")
	end

	if clock >= nextBrightnessAt then
		nextBrightnessAt = clock + TOWERS.BrightnessRefresh
		local progress = skyProgress()
		for _, tower in ctx.towers do
			Towers.refreshBrightness(tower, progress)
		end
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  The cutscene and the end
-- ════════════════════════════════════════════════════════════════════════════

local function endRound()
	endAt = 0
	local round = campaignRound()
	if round and typeof(round.endRound) == "function" then
		local ok, err = pcall(round.endRound, round, Enums.RoundState.Victory)
		if not ok then
			warnOnce("endRound", "RoundService:endRound threw: " .. tostring(err))
		end
	end
end

local function stepCutscene(ctx: Ctx)
	local now = serverNow()
	if endAt > 0 then
		if now >= endAt then
			endRound()
		end
		return
	end
	if not ctx.cutscene.running then
		return
	end
	if ctx.finale.door then
		-- FIND THE WAY OUT's film. One that cannot say when it is over is over.
		local asked, over = pcall(WayOut.ended, ctx, now)
		if not asked then
			warnOnce("wayoutended", "WayOut.ended threw: " .. tostring(over))
		end
		if not asked or over == true then
			endRound()
		end
		return
	end
	local ok, done = pcall(Cutscene.step, ctx, now)
	if ok and done == true then
		endRound()
	elseif not ok then
		--[[ A broken step must not hold the round to the watchdog: it ends on
		     the cutscene's own clock instead, from the start it published. ]]
		warnOnce("cutscenestep", "Cutscene.step threw: " .. tostring(done))
		local startedAt = tonumber(ctx.cutscene.startedAt) or 0
		if startedAt > 0 and now >= startedAt + CUTSCENE.Duration + CUTSCENE.ServerGrace then
			endRound()
		end
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  A team that is getting nowhere
-- ════════════════════════════════════════════════════════════════════════════

--[[ What RADIO would say to them now: where they have got to, as a key that changes
     with anything they get done, and the line with the tower it names. Nil with
     nothing to be stuck at. ]]
local function stuckAt(ctx: Ctx): (string?, string, number)
	local lines = NUDGE.Lines
	if ctx.state == "Unlocked" then
		local signal = ctx.finale.signalTower
		if signal > 0 then
			return "signal", lines.Signal, signal
		end
		return "mast", if isSignal(ctx) then lines.SignalStart else lines.Mast, 0
	elseif ctx.state ~= "Towers" then
		return nil, "", 0
	end
	local tower = ctx.towers[ctx.target]
	if not tower then
		return nil, "", 0 -- no light towers at all, or the breath between two of them
	end
	local puzzle = tower.puzzle
	if tower.state == "Sealed" and puzzle then
		local at, line = TowerPuzzles.stuckAt(tower)
		return string.format("%d:%s", tower.index, at), line, tower.index
	end
	local workers, progress = tower.workers or 0, tonumber(tower.progress) or 0
	local line = lines.Ring
	if tower.contested and workers > 0 then
		line = lines.Blocked
	elseif progress > 0 and workers == 0 and tower.kindled then
		line = lines.Back -- not the start a clean fuse gave it, which nobody has stood in yet
	end
	return string.format("%d:ring:%d", tower.index, math.floor(progress * 20)), line, tower.index
end

-- Nobody listens to the radio with a friend on the floor, and nobody on the floor needs telling to walk.
local function busyWithEachOther(): boolean
	local up = 0
	for _, player in Players:GetPlayers() do
		local _, state = serviceCall("SurvivorService", "getState", player)
		if
			state == Enums.SurvivorState.Incapacitated
			or state == Enums.SurvivorState.LedgeHanging
			or state == Enums.SurvivorState.Pinned
		then
			return true
		elseif state == Enums.SurvivorState.Healthy or state == Enums.SurvivorState.Hurt then
			up += 1
		end
	end
	return up == 0
end

--[[ RADIO says what a tower needs once, as it unlocks, and that is the second a wave
     begins: a team that missed it fought waves for the rest of the round. So with
     nothing done for NUDGE.First seconds it is said again, in the words of what
     they are stuck at, then every NUDGE.Every, NUDGE.Most times; anything they get
     done starts the wait over. A reminder that comes due with a friend on the floor
     or somebody on the radio waits for that. The card and the sign swell with it
     (the beat). ]]
local function stepNudge(ctx: Ctx)
	local key, line, index = stuckAt(ctx)
	if key ~= nudge.key then
		nudge.key, nudge.dueAt, nudge.said = key, clock + NUDGE.First, 0
		return
	end
	if
		key == nil
		or nudge.said >= NUDGE.Most
		or clock < nudge.dueAt
		or busyWithEachOther()
		or (tonumber(roundCall("quietFor")) or math.huge) < NUDGE.Quiet
	then
		return
	end
	nudge.said += 1
	nudge.dueAt = clock + NUDGE.Every
	say(string.format(line, index))
	beat("Nudge", { index = index })
end

local function step(dt: number)
	local ctx = context :: Ctx
	clock += dt
	local state = ctx.state
	if state == "Prep" then
		-- The waves began without waveChanged reaching this (it is the backstop).
		local phase = roundCall("getPhase")
		if phase == "Active" or phase == "Breather" then
			beginTowers(true)
		end
		healArrow()
		return
	end
	if state == "Cutscene" then
		stepCutscene(ctx)
		return
	end
	if state ~= "Towers" and state ~= "Unlocked" and state ~= "Finale" then
		return
	end
	stepTowers(ctx, dt)
	if ctx.state == "Finale" then
		local ok, err = pcall(Finale.step, ctx, dt)
		if not ok then
			warnOnce("finalestep", "Finale.step threw: " .. tostring(err))
		end
	end
	stepNudge(ctx)
	publish()
	healArrow()
end

--[[ Who got out: every player given a seat who is here, in seat order. By UserId:
     somebody whose connection dropped in the flight and who is back before the
     round ends is a new Player, and was on it all the same. ]]
local function escapedNames(ctx: Ctx): { string }
	local given = {}
	for player, seat in ctx.cutscene.seats do
		given[player.UserId] = seat
	end
	local seated = {}
	for _, player in Players:GetPlayers() do
		local seat = tonumber(given[player.UserId])
			or tonumber(player:GetAttribute(Attributes.Player.CampaignSeat))
			or 0
		if seat > 0 then
			table.insert(seated, { name = player.Name, seat = seat })
		end
	end
	local names = {}
	if #seated > 0 then
		table.sort(seated, function(a, b)
			return a.seat < b.seat
		end)
		for _, row in seated do
			table.insert(names, row.name)
		end
		return names
	end
	--[[ No cutscene ran (Cutscene.Enabled off, or it could not start): the
	     team that would have boarded, everybody still in the round who is not
	     sitting in the menu. ]]
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getState) ~= "function" then
		return names
	end
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(Attributes.Player.LeftMatch) ~= true then
			local ok, state = pcall(survivors.getState, survivors, player)
			if ok and state ~= Enums.SurvivorState.Spectating then
				table.insert(names, player.Name)
			end
		end
	end
	return names
end

-- ════════════════════════════════════════════════════════════════════════════
--  Read by RoundService (Campaign only)
-- ════════════════════════════════════════════════════════════════════════════

--[[ RoundService's prep, in Wally's slot (after him, before the restock, so
     a tower on an item pad reserves it first). Builds the round from
     nothing: the towers' sites and the towers, all Locked; the mast; the
     helicopter. Never yields. ]]
function CampaignService:onPrep()
	if not campaignRound() then
		return
	end
	local ctx = self:getContext()
	teardown()
	ctx.verdict = nil
	ctx.stood = nil
	ctx.active = true
	ctx.state = "Prep"
	ctx.folder = ModelKit.worldFolder()
	local maps = Registry.find("MapService")
	local ok, root = false, nil
	if maps and typeof(maps.getCurrentRoot) == "function" then
		ok, root = pcall(maps.getCurrentRoot, maps)
	end
	ctx.root = if ok and typeof(root) == "Instance" then root else nil

	if ctx.root then
		hideMarkers(ctx, ctx.root)
		buildTowers(ctx, ctx.root)
	else
		warnOnce("nomap", "no map is loaded at prep, so this Campaign round has no light towers")
	end
	updateTarget()

	local armed, err = pcall(Finale.arm, ctx)
	if not armed then
		warnOnce("finalearm", "Finale.arm threw: " .. tostring(err))
	end
	if ctx.maze then
		layCable(ctx)
	end
	-- After the mast (the spots keep clear of it), before the restock (their pads are reserved first).
	local puzzled, problem = pcall(TowerPuzzles.prepare, ctx)
	if not puzzled then
		warnOnce(
			"puzzleprepare",
			"TowerPuzzles.prepare threw, so no light tower has a puzzle this round: " .. tostring(problem)
		)
		pcall(TowerPuzzles.reset, ctx)
	end
	local prepared, why = pcall(Cutscene.prepare, ctx)
	if not prepared then
		warnOnce("cutsceneprepare", "Cutscene.prepare threw: " .. tostring(why))
	end

	setGame(GA.CampaignPowered, false)
	publish()
	refreshArrow()
	if #ctx.towers == 0 then
		say(
			string.format(
				if isSignal(ctx) then COPY.SayNoSitesSignal else COPY.SayNoSites,
				FINALE.UnlockFallbackStage
			)
		)
	end
end

--[[ The objective line's clause, lowercase, for RoundService to put in the
     moment ("Gear up — go to light tower 1", "Put the fuse in light tower 1",
     "Switch on the radio mast"). Nil: the round's own fallback line. ]]
function CampaignService:getClause(): string?
	if not live() then
		return nil
	end
	local ctx = context :: Ctx
	local state = ctx.state
	local signal = ctx.finale.signalTower
	if state == "Prep" then
		return if #ctx.towers > 0 then COPY.ClausePrep else nil
	elseif state == "Towers" then
		if clauseTower <= 0 then
			return nil
		end
		-- A Sealed tower names its job instead ("put the fuse in light tower 1").
		local tower = ctx.towers[clauseTower]
		if tower and tower.state == "Sealed" then
			local ok, clause = pcall(TowerPuzzles.clauseFor, tower)
			if ok and typeof(clause) == "string" then
				return clause
			end
		end
		return string.format(COPY.ClauseTower, clauseTower)
	elseif state == "Unlocked" then
		if signal > 0 then
			return string.format(COPY.ClauseSignal, signal)
		end
		-- F9 with no mast either: a signal with no tower to name.
		return if isSignal(ctx) then COPY.ClauseSignalStart else COPY.ClauseMast
	elseif state == "Finale" then
		if signal > 0 then
			return string.format(COPY.ClauseFinaleSignal, signal)
		end
		-- F9's signal has no place to name, so the round's own "Hold on · finale k/3".
		return if isSignal(ctx) then nil else COPY.ClauseFinaleMast
	elseif state == "Cutscene" then
		return COPY.ClauseCutscene
	end
	return nil
end

-- R7: where a survivor comes back — beside the lit tower nearest the team. Nil: the map's spawn.
function CampaignService:getRespawnCFrame(slot: number): CFrame?
	if not live() then
		return nil
	end
	local ctx = context :: Ctx
	local centre, count = Vector3.zero, 0
	local _, characters = serviceCall("SurvivorService", "getSurvivorCharacters")
	if typeof(characters) == "table" then
		for _, character in characters do
			local root = character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				centre += root.Position
				count += 1
			end
		end
	end
	local lit = {}
	for _, tower in ctx.towers do
		if tower.state == "Lit" then
			-- With nobody standing, the furthest-along lit tower first.
			local distance = if count > 0
				then (tower.site.position - centre / count).Magnitude
				else -tower.index
			table.insert(lit, { tower = tower, distance = distance })
		end
	end
	table.sort(lit, function(a, b)
		return a.distance < b.distance
	end)
	--[[ The nearest lit tower whose ring has a spot to stand on (Towers.ringPoint
	     refuses one with no floor, or a wall between it and the tower), then the
	     next nearest: the map's spawn only when no lit tower has one. ]]
	for _, entry in lit do
		local ok, frame = pcall(Towers.ringPoint, entry.tower, slot)
		if ok and typeof(frame) == "CFrame" then
			return frame
		end
	end
	return nil
end

--[[ T13: population and spawn-rate multipliers for the dark spreading, one
     notch for every tower that has been lit and is out now. (1, 1) outside
     Campaign. ]]
function CampaignService:getPressureScale(): (number, number)
	if not live() then
		return 1, 1
	end
	return Towers.pressure(Towers.outCount((context :: Ctx).towers))
end

--[[ Who of the team was dead just now, by name, and whether the whole of it was alive: two or
     more who have had a body in this round and have not walked out of it, and nobody dead.
     Down, hanging or held is alive. Somebody whose connection dropped is not here to be
     either, and spoils it for nobody. ]]
local function whoStood(): { together: boolean, fallen: { string } }
	local survivors, stats = Registry.find("SurvivorService"), Registry.find("StatsService")
	local count, fallen = 0, {}
	for _, player in if survivors and stats then Players:GetPlayers() else {} do
		local state = survivors:getState(player)
		if
			state ~= Enums.SurvivorState.Spectating
			and stats:since(player) ~= nil
			and player:GetAttribute(Attributes.Player.LeftMatch) ~= true
		then
			count += 1
			if state == Enums.SurvivorState.Dead then
				table.insert(fallen, player.Name)
			end
		end
	end
	return { together = count >= 2 and #fallen == 0, fallen = fallen }
end

--[[ The last finale wave ended with the team alive (RoundService has already
     stopped the horde and is holding the round). The escape: Campaign/Cutscene
     starts it and says when it is over, and this ends the round then; with no
     cutscene to play it ends the round END_WITHOUT_CUTSCENE later. Only in
     Campaign. ]]
function CampaignService:onFinaleSurvived()
	local round = campaignRound()
	if not round then
		return
	end
	local ctx = self:getContext()
	if not ctx.active then
		-- Nothing was armed (a round this never prepped): win it now, as the stub did.
		endRound()
		return
	end
	-- First of all: the film and the way out both stand the dead up again.
	ctx.stood = whoStood()
	ctx.state = "Cutscene"
	endAt = 0
	publish()
	writeArrow(nil, nil)
	arrowKey = nil
	refreshObjective()

	local started = false
	if ctx.finale.door then
		local ok, result = pcall(WayOut.leave, ctx)
		if not ok then
			warnOnce("wayoutleave", "WayOut.leave threw: " .. tostring(result))
		end
		started = ok and result == true
	elseif not CampaignConfig.wayOut() then
		local okLanding, landing = pcall(Finale.getLanding, ctx)
		if okLanding and typeof(landing) == "table" then
			ctx.finale.landing = landing
			local ok, result = pcall(Cutscene.start, ctx, landing)
			if not ok then
				warnOnce("cutscenestart", "Cutscene.start threw: " .. tostring(result))
			end
			started = ok and result == true
		end
	end
	if started then
		ctx.cutscene.running = true
	else
		endAt = serverNow() + END_WITHOUT_CUTSCENE
	end
end

--[[ Inside endRound, before RoundEnded: the verdict, frozen and kept until
     the next prep. `escaped` (Victory only) holds player.Name, never the
     display name: the poster matches it the way it matches `extracted`.

     `elapsed` is how many seconds the round took by RoundService's own clock,
     the one the poster prints as TIME SURVIVED. It goes into the verdict only
     as a usable number, and is simply missing otherwise: somebody's fastest
     escape is kept for ever, so nothing here guesses at one. ]]
function CampaignService:resolve(victory: boolean, elapsed: number?): CampaignVerdict?
	if not live() then
		return nil
	end
	local ctx = context :: Ctx
	local powered = ctx.finale.poweredAt > 0 or ctx.state == "Finale" or ctx.state == "Cutscene"
	local finaleWave = 0
	if powered then
		-- Off the schedule: the stage alone cannot say which (a late POWER ON holds it at 14).
		finaleWave = tonumber(roundCall("getCampaignFinale")) or 0
	end
	-- A win that never went through onFinaleSurvived (Studio's EndRound) stood nobody up: ask now.
	local stood = if victory then ctx.stood or whoStood() else nil
	ctx.verdict = {
		towersLit = everLitCount(ctx),
		towersTotal = #ctx.towers,
		powered = powered,
		finaleWave = finaleWave,
		-- Read before the teardown resets ctx.finale: the poster's finale line names no mast without one.
		signal = isSignal(ctx),
		wave = tonumber(roundCall("getCampaignWave")) or 0,
		escaped = if victory then escapedNames(ctx) else {},
		together = stood ~= nil and stood.together,
		fallen = if stood then stood.fallen else {},
	}
	if typeof(elapsed) == "number" and elapsed > 0 and elapsed < math.huge then
		(ctx.verdict :: any).seconds = math.floor(elapsed)
	end
	ctx.state = "Ended"
	ctx.cutscene.running = false
	endAt = 0
	setGame(GA.CampaignState, ctx.state)
	return ctx.verdict
end

--[[ From the hold for the cutscene until endRound, and never outside a
     Campaign round: Campaign's state, or RoundService's own stamp for the
     instant between its hold and onFinaleSurvived. Never the client's
     cutscene, nor the preview's. ]]
function CampaignService:isCutscene(): boolean
	if not live() then
		return false
	end
	if (context :: Ctx).state == "Cutscene" then
		return true
	end
	return roundCall("isCampaignCutscene") == true
end

-- ════════════════════════════════════════════════════════════════════════════
--  Read by other systems (all neutral outside Campaign)
-- ════════════════════════════════════════════════════════════════════════════

function CampaignService:isActive(): boolean
	return live()
end

-- "" (no Campaign) | Prep | Towers | Unlocked | Finale | Cutscene | Ended
function CampaignService:getState(): string
	return if live() then (context :: Ctx).state else ""
end

--[[ AtmosphereService: the round's elapsed seconds as the sky should read
     them. A notch darker (DarkSky of the round) for every tower out, up to
     DarkSkyCap, and never short of SkyFloor of the night once the mast is
     powered. ]]
function CampaignService:getSkyElapsed(elapsed: number, total: number): number
	if not live() or typeof(elapsed) ~= "number" or typeof(total) ~= "number" then
		return elapsed
	end
	local ctx = context :: Ctx
	local adjusted = elapsed + Towers.skyShift(Towers.outCount(ctx.towers)) * total
	if ctx.state == "Finale" or ctx.state == "Cutscene" then
		adjusted = math.max(adjusted, FINALE.SkyFloor * total)
	end
	return adjusted
end

--[[ E1, RandomEventDirector: whether an event of this intensity may not start
     now. None from the finale on, and no heavy one while a tower is being lit:
     the tower lighting for the first time, from its first progress until it
     is lit, or any tower with a crew working it (a relight). ]]
function CampaignService:refusesEvent(intensity: number): boolean
	if not live() then
		return false
	end
	local ctx = context :: Ctx
	local state = ctx.state
	if state == "Finale" or state == "Cutscene" or state == "Ended" then
		return true
	end
	if (tonumber(intensity) or 0) >= EventConfig.HeavyIntensity then
		--[[ Progress never decays, so a relight left half-done stays Kindling
		     for the rest of the round: it counts only while somebody works it.
		     The target (a first lighting the team has to finish to go on)
		     counts until it is lit, crew or not, as E1 has it. ]]
		for _, tower in ctx.towers do
			if tower.state == "Kindling" and ((tower.workers or 0) > 0 or tower.isTarget) then
				return true
			end
		end
	end
	return false
end

-- SleeperService: the lit towers' ring centres, where no nest is laid.
function CampaignService:getLitPositions(): { Vector3 }
	local positions = {}
	if not live() then
		return positions
	end
	for _, tower in (context :: Ctx).towers do
		if tower.state == "Lit" then
			table.insert(positions, tower.site.position)
		end
	end
	return positions
end

--[[ SurvivorService._classify: whether holding interact on this is POWER ON.
     Only while the finale is unlocked and not yet powered, only on the
     current power target (Finale.canPowerOn), and only in a running round. ]]
function CampaignService:canPowerOn(target: Instance): boolean
	if not live() or (context :: Ctx).state ~= "Unlocked" or typeof(target) ~= "Instance" then
		return false
	end
	if roundCall("isRunning") ~= true then
		return false
	end
	local ok, can = pcall(Finale.canPowerOn, context, target)
	return ok and can == true
end

-- SurvivorService._classify: how long the POWER ON hold takes for this team.
function CampaignService:getPowerSeconds(): number
	return CampaignConfig.perRoster(FINALE.PowerOnSeconds, rosterCount())
end

--[[ §16.2, SurvivorService._completeInteraction: the hold finished. Checked
     again first, and the state flips before anything is granted, so a second
     hold finishing on the same frame finds the mast already powered. Then the
     mast (Finale.powerOn), any running event stopped, the finale's three
     waves handed to the round, and the word put out. ]]
function CampaignService:onPowerOn(player: Player, target: Instance)
	if not self:canPowerOn(target) then
		return
	end
	local ctx = context :: Ctx
	ctx.state = "Finale"
	setGame(GA.CampaignState, ctx.state)

	-- ctx.finale's stamps (poweredAt, unlockedAt) are Finale's to write.
	local ok, err = pcall(Finale.powerOn, ctx, player)
	if not ok then
		warnOnce("poweron", "Finale.powerOn threw: " .. tostring(err))
	end
	serviceCall("RandomEventDirector", "reset")
	if roundCall("beginCampaignFinale") ~= true then
		warnOnce("finale", "RoundService:beginCampaignFinale refused; the finale's waves did not start")
	end

	setGame(GA.CampaignPowered, true)
	beat("PowerOn", { name = if typeof(player) == "Instance" then player.DisplayName else "" })
	say(if isSignal(ctx) then COPY.SaySignalOn else COPY.SayPowerOn)
	refreshObjective()
	refreshArrow()
	publish()
end

--[[ A can of fuel at a light tower's box, which SurvivorService holds like any other hold:
     whether `player` has one to pour in there, how much of it is in already, and what
     becomes of it when they let go or are done (TowerPuzzles' pouring). ]]
function CampaignService:canPour(player: Player, target: Instance): boolean
	if not live() or roundCall("isRunning") ~= true then
		return false
	end
	local ok, can = pcall(TowerPuzzles.canPour, context, player, target)
	return ok and can == true
end

function CampaignService:pourShare(player: Player): number
	local ok, share = pcall(TowerPuzzles.pourShare, context, player)
	return if ok and typeof(share) == "number" then share else 0
end

function CampaignService:pourStopped(player: Player, share: number)
	pcall(TowerPuzzles.pourStopped, context, player, share)
end

function CampaignService:onPoured(player: Player, target: Instance)
	if self:canPour(player, target) then
		pcall(TowerPuzzles.onPoured, context, player, target)
		refreshArrow()
	end
end

--[[ TestSwitches' Puzzle (Studio): the next light tower that unlocks asks for `name` at
     `level`, and one that is sealed now asks for it at once; nil and nil is as dealt.
     What it did, in words. ]]
function CampaignService:testPuzzle(name: string?, level: number?): string
	local did = TowerPuzzles.setTest(name, level)
	if not live() or not name then
		return did
	end
	local ctx = context :: Ctx
	for _, tower in ctx.towers do
		if tower.state == "Sealed" then
			local ok, armed, why = pcall(TowerPuzzles.askAgain, ctx, tower)
			if not ok or armed ~= true then
				pcall(TowerPuzzles.abandon, ctx, tower)
				onPuzzleSolved(tower)
				return "it could not be put up: " .. tostring(if ok then why else armed)
			end
			refreshArrow()
			publish()
			refreshObjective()
			return did .. string.format("; light tower %d asks for it now", tower.index)
		end
	end
	return did
end

-- For payouts and personal bests: the verdict resolve() froze, until the next prep.
function CampaignService:getVerdict(): CampaignVerdict?
	if not campaignRound() or not context then
		return nil
	end
	return context.verdict
end

-- For XP, orders and the service record: whether this player boarded the helicopter.
function CampaignService:hasEscaped(player: Player): boolean
	local verdict = self:getVerdict()
	if not verdict or typeof(player) ~= "Instance" then
		return false
	end
	return table.find(verdict.escaped, player.Name) ~= nil
end

-- For the team's bonus: whether two or more got out and nobody was dead at the end of the finale.
function CampaignService:leftNobodyBehind(): boolean
	local verdict = self:getVerdict()
	return verdict ~= nil and verdict.together == true
end

--[[ The round's shared state, for the Campaign/* submodules and tests only.
     Asking for it makes Workspace.FL_Campaign, which nothing in Classic or
     Versus ever does: only a Campaign prep asks. ]]
function CampaignService:getContext(): Ctx
	if not context then
		context = {
			active = false,
			state = "",
			root = nil,
			folder = ModelKit.worldFolder(),
			towers = {},
			target = 0,
			journal = ModelKit.Journal.new(),
			trove = Trove.new(),
			finale = freshFinale(),
			cutscene = { running = false, startedAt = 0, seats = {} },
			verdict = nil,
		}
	end
	return context :: Ctx
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function CampaignService:init() end

function CampaignService:start()
	local round = Registry.find("RoundService")
	if round then
		--[[ After resolve (endRound calls it first), whichever way the round
		     ended: everything down, the verdict kept. ]]
		if round.roundEnded then
			round.roundEnded:connect(function()
				teardown()
			end)
		end
		--[[ Wave 1 unlocks tower 1. Inside RoundService's _enterWave, which
		     says the wave's line right after this returns, with the new clause
		     already in it. Nothing here may hand the round a new schedule. ]]
		if round.waveChanged then
			round.waveChanged:connect(function(index)
				if live() and (context :: Ctx).state == "Prep" and (tonumber(index) or 0) >= 1 then
					beginTowers(false)
				end
			end)
		end
		-- Each breather takes the arrow back from a loot room's (T15).
		if round.phaseChanged then
			round.phaseChanged:connect(function(isBreather)
				if isBreather and live() then
					refreshArrow(true)
				end
			end)
		end
	end

	-- Everyone left (no endRound), or the round is over: down with it all.
	Workspace:GetAttributeChangedSignal(GA.RoundState):Connect(function()
		if Workspace:GetAttribute(GA.RoundState) == Enums.RoundState.Lobby then
			teardown()
		end
	end)
	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		maps.mapChanged:connect(function()
			teardown()
		end)
	end

	--[[ A screen in the round gone black for the escape: Campaign/Cutscene
	     clears the board under it (Cutscene.noteBlack). Nothing outside this
	     round's cutscene, and nothing a client can send costs more than a
	     table write. ]]
	Remotes.Event.CampaignBlack.OnServerEvent:Connect(function(player: Player)
		if live() and (context :: Ctx).state == "Cutscene" then
			local noted = if (context :: Ctx).finale.door then WayOut.noteBlack else Cutscene.noteBlack
			pcall(noted, context, player)
		end
	end)

	--[[ The towers' puzzles. A press on a tagged prop, only in a live round
	     (TowerPuzzles.onAct checks everything else, rate first); the fuse's
	     carrier going down, pinned, dead or watching, or wiped by a respawn,
	     drops it; and a leaver, always, so no throttle row outlives them.
	     TowerPuzzles fires FuseDropped and FuseIn through this file's `beat`. ]]
	TowerPuzzles.setHooks({ beat = beat })
	Remotes.Event.TowerPuzzleAct.OnServerEvent:Connect(function(player: Player, payload: any)
		if live() then
			pcall(TowerPuzzles.onAct, context, player, payload)
		end
	end)
	local survivors = Registry.find("SurvivorService")
	if survivors and survivors.stateChanged then
		survivors.stateChanged:connect(function(player: Player, newState: string)
			if live() then
				pcall(TowerPuzzles.onState, context, player, newState)
			end
		end)
	end
	local inventory = Registry.find("InventoryService")
	if inventory and inventory.wiped then
		inventory.wiped:connect(function(player: Player)
			if live() then
				pcall(TowerPuzzles.onLost, context, player)
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		pcall(TowerPuzzles.onLeft, context, player)
	end)

	RunService.Heartbeat:Connect(function(dt)
		if not context or not context.active then
			accumulator = 0
			return
		end
		accumulator += dt
		if accumulator < TOWERS.Tick then
			return
		end
		local elapsed = math.min(accumulator, MAX_STEP)
		accumulator = 0
		-- A solo pause stops every tower clock with the round's.
		if Workspace:GetAttribute(GA.Paused) == true or not campaignRound() then
			return
		end
		local ok, err = pcall(step, elapsed)
		if not ok then
			warnOnce("tick", "the Campaign tick threw: " .. tostring(err))
		end
	end)
end

Registry.register("CampaignService", CampaignService)

return CampaignService
