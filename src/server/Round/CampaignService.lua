--!nonstrict
--[[
	CampaignService — the light towers, the radio mast and the escape.

	── THIS IS THE STUB ────────────────────────────────────────────────────────
	Every member the round and the other systems will call is here, and each
	gives the answer that changes nothing: no clause (the round's own line),
	no respawn spot (the map's spawn), no extra pressure (1, 1), no state (""),
	nothing lit, nothing refused, no verdict. So RoundService's Campaign
	branches and every system's gate can be written, merged and played
	against it before the objectives exist. The real orchestrator —
	the towers' state machine, the finale, the cutscene's server side —
	replaces this file and keeps every signature.

	It is inert. Nothing runs at require time, start() connects nothing, and
	the only member that acts on a round is onFinaleSurvived, which
	RoundService calls only when a Campaign round's last finale wave ends with
	the team alive: it ends the round as a Victory, which is what the escape
	will do once it has a helicopter to do it in. In a Classic or Versus round
	it does nothing. (getContext, for the submodules and tests, makes the empty
	Workspace.FL_Campaign the first time it is asked; nothing asks in the stub.)

	── HOW EVERYTHING ELSE TALKS TO IT ─────────────────────────────────────────
	By Registry name at call time, guarded with typeof and pcall, like every
	other service. Outside Campaign the real one answers exactly as the stub
	does, so a caller needs no mode check of its own.

	The moments of a round go to every client as Remotes.CampaignBeat (see
	`beat`); its state is all attributes (Attributes.Game.Campaign*, and each
	tower model's Attributes.LightTower), so a player who joins late needs
	nothing from the remote.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)

local ModelKit = require(script.Parent.Campaign.ModelKit)
local Types = require(script.Parent.Campaign.Types)

type Ctx = Types.Ctx
type CampaignVerdict = Types.CampaignVerdict

local CAMPAIGN = GameModeConfig.Modes.Campaign

local CampaignService = {}

CampaignService.towerLit = Signal.new() -- (index: number, position: Vector3)
CampaignService.towerBlown = Signal.new() -- (index: number, position: Vector3)
CampaignService.finaleUnlocked = Signal.new() -- ()
CampaignService.powered = Signal.new() -- (player: Player)

-- The round's shared state, built the first time somebody asks for it.
local context: Ctx? = nil

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[CampaignService] " .. message)
end

local function campaignRound(): any?
	local round = Registry.find("RoundService")
	if not round or typeof(round.getMode) ~= "function" then
		return nil
	end
	local ok, mode = pcall(round.getMode, round)
	return if ok and mode == CAMPAIGN then round else nil
end

--[[ A moment, to every client: TowerUnlocked, TowerKindled, TowerLit,
     TowerThreat, TowerBlown, TowerRelit, FinaleUnlocked, PowerOn (`name`, who
     threw it) or ChopperClose, with `index`, `position` and `seconds` where
     they mean something. Moments only: the state is in attributes. ]]
local function beat(kind: string, payload: { [string]: any }?)
	payload = payload or {}
	payload.kind = kind
	Remotes.Event.CampaignBeat:FireAllClients(payload)
end

-- ── read by RoundService (Campaign only) ────────────────────────────────────

-- RoundService's prep, in Wally's slot: build the towers, find the mast.
function CampaignService:onPrep() end

-- The objective line's clause, lowercase. Nil: the round's own fallback line.
function CampaignService:getClause(): string?
	return nil
end

-- Where a respawned survivor stands. Nil: the map's spawn, as in Classic.
function CampaignService:getRespawnCFrame(_slot: number): CFrame?
	return nil
end

-- Population and spawn-rate multipliers for the dark spreading. (1, 1) outside Campaign.
function CampaignService:getPressureScale(): (number, number)
	return 1, 1
end

--[[ The last finale wave ended with the team alive. The real service starts
     the cutscene here and ends the round when it lands; the stub has no
     helicopter, so it ends the round as a Victory now. Only in Campaign. ]]
function CampaignService:onFinaleSurvived()
	local round = campaignRound()
	if not round or typeof(round.endRound) ~= "function" then
		return
	end
	local ok, err = pcall(round.endRound, round, Enums.RoundState.Victory)
	if not ok then
		warnOnce("endRound", "RoundService:endRound threw: " .. tostring(err))
	end
end

-- Inside endRound, before RoundEnded: the frozen verdict, or nil (no Campaign).
function CampaignService:resolve(_victory: boolean): CampaignVerdict?
	return nil
end

function CampaignService:isCutscene(): boolean
	return false
end

-- ── read by other systems (all neutral outside Campaign) ────────────────────

function CampaignService:isActive(): boolean
	return false
end

-- "" (no Campaign) | Prep | Towers | Unlocked | Finale | Cutscene | Ended
function CampaignService:getState(): string
	return ""
end

-- AtmosphereService: the round's elapsed seconds as the sky should read them.
function CampaignService:getSkyElapsed(elapsed: number, _total: number): number
	return elapsed
end

-- RandomEventDirector: whether an event of this intensity may not start now.
function CampaignService:refusesEvent(_intensity: number): boolean
	return false
end

-- SleeperService: the lit towers, where no nest is laid.
function CampaignService:getLitPositions(): { Vector3 }
	return {}
end

-- SurvivorService._classify: whether holding interact on this is POWER ON.
function CampaignService:canPowerOn(_target: Instance): boolean
	return false
end

-- SurvivorService._classify: how long the POWER ON hold takes for this team.
function CampaignService:getPowerSeconds(): number
	local roster = 1
	local survivors = Registry.find("SurvivorService")
	if survivors and typeof(survivors.getRosterCount) == "function" then
		local ok, count = pcall(survivors.getRosterCount, survivors)
		if ok and typeof(count) == "number" then
			roster = count
		end
	end
	return CampaignConfig.perRoster(CampaignConfig.Finale.PowerOnSeconds, roster)
end

--[[ SurvivorService._completeInteraction: the hold finished. Checked again
     first, because only the first finished hold may power the mast; the
     stub's canPowerOn refuses everything, so nothing below it runs. ]]
function CampaignService:onPowerOn(player: Player, target: Instance)
	if not self:canPowerOn(target) then
		return
	end
	beat("PowerOn", { name = player.DisplayName })
end

-- For payouts (a later lane): the verdict resolve() froze, until the next prep.
function CampaignService:getVerdict(): CampaignVerdict?
	return nil
end

-- For XP (a later lane): whether this player boarded the helicopter.
function CampaignService:hasEscaped(_player: Player): boolean
	return false
end

--[[ The round's shared state, for the Campaign/* submodules and tests only.
     Nothing has been armed in the stub, so it is the empty round: no map, no
     towers, no mast. Asking for it makes Workspace.FL_Campaign, which nothing
     in Classic or Versus ever does. ]]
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
			finale = {
				beacon = nil,
				redLights = {},
				switch = nil,
				site = nil,
				label = CampaignConfig.Copy.PromptMast,
				signalTower = 0,
				landing = nil,
				unlockedAt = 0,
				poweredAt = 0,
				nextLureAt = 0,
				saidClose = false,
				saidLast = false,
			},
			cutscene = { running = false, startedAt = 0, seats = {} },
			verdict = nil,
		}
	end
	return context :: Ctx
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

-- The stub listens to nothing and builds nothing.
function CampaignService:init() end

function CampaignService:start() end

Registry.register("CampaignService", CampaignService)

return CampaignService
