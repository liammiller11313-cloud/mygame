--!nonstrict
--[[
	BadgeService — who has earned which of the badges in Config/BadgeConfig, and since when.

	(Roblox's own service of that name is game:GetService("BadgeService"), and only RobloxBadges talks to it.)

	A badge is earned here, kept in the profile (ProfileService.earnBadge), told to its player (BadgeEarned), and given
	on Roblox as well when the owner has put its id in. Each is earned exactly when its sentence in BadgeConfig is true
	and not a step before: a player reads that sentence, and it is the only thing they can hold this file to.

	── THREE WAYS TO HEAR OF IT ────────────────────────────────────────────────
	  * What is COUNTED for a lifetime (COUNTED below): rounds, wins, escapes by map, revives, bosses, blades, weeks.
	    ProfileService keeps the numbers and says when they move. Three of them are also added up while a round runs,
	    with what the round has so far (StatsService), so the 25th friend who gets up earns it there and then and not
	    at the end of a round that might be left before.
	  * What a round's END says (onRoundEnded): asked again by itself, and not only off the counters, because a profile
	    that could not be read has none, and whoever plays an evening on one has done it all the same.
	  * What HAPPENS once: a tower lit, Wally picked up, a loot room opened, a gun finished at the bench.

	── WHO WAS PART OF IT ──────────────────────────────────────────────────────
	As the game counts it already, so that two screens never say two things about one deed. A light tower: everybody
	on their feet in its ring as it comes on for the first time, who are the ones credited with a light on the poster
	(CampaignService). A loot room: everybody alive as it opens, who are the ones paid for it (PuzzleService.payOut).
	Wally: whoever takes him off the floor, a second time as good as the first. A revive: whoever got them up, by the
	same count as the title LIFELINE. A boss: whoever brought it down, as everywhere. An escape: everybody who was on
	the helicopter.

	── WHAT WAS DONE BEFORE THERE WERE BADGES ──────────────────────────────────
	Counts. Whatever a profile says on the first join with this is given at once, and told in one card (`before`).
	What it cannot say, a tower or a loot room of long ago, is not known and has to be done once more.

	── "PLAY BEFORE BETA." ─────────────────────────────────────────────────────
	Everybody who comes in has ALPHA SURVIVOR, until the day Beta goes out (BetaConfig.Out). From then on nobody is
	given it here. Whoever was last here before there were badges gets it from ProfileService, which knows them by
	their profile the first time a server of Beta reads it; all this file does is tell them.

	── ON ROBLOX ───────────────────────────────────────────────────────────────
	Every earned one that has an id is offered at every join, after every round and as it is earned, one after the
	other with a breath in between: nineteen at once are thirty-eight web calls, and Roblox allows a server only so
	many a minute. So an id that is put in months later reaches everybody who has earned it, on their next visit.

	── NOBODY CAN ASK FOR ONE ──────────────────────────────────────────────────
	No remote comes in here. BadgeEarned goes one way, and a client that fires it is heard by nobody.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BadgeConfig = require(Shared.Config.BadgeConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local GunBuild = require(Shared.Util.GunBuild)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local RobloxBadges = require(script.Parent.RobloxBadges)

local GA = Attributes.Game
local PA = Attributes.Player
local MODES = GameModeConfig.Modes
local ROUND = Enums.RoundState
local STATE = Enums.SurvivorState

--[[ The badges that are a number of the service record (ProfileService.getRecord) and how far it has to be. `live` is
     the field of StatsService's row that will be added to it when the round is over. ]]
type Count = { id: string, stat: string, at: number, live: string? }
local COUNTED: { Count } = {
	{ id = "FirstNight", stat = "rounds", at = 1 },
	{ id = "FirstLight", stat = "victories", at = 1 },
	{ id = "EscapedZombieville", stat = "escZombieville", at = 1 },
	{ id = "EscapedClinton", stat = "escClinton", at = 1 },
	{ id = "EscapedCrossroads", stat = "escCrossroads", at = 1 },
	{ id = "EscapedBackrooms", stat = "escBackrooms", at = 1 },
	{ id = "Lifeline", stat = "revives", at = 25, live = "revives" },
	{ id = "BigGame", stat = "bossKills", at = 10, live = "bossKills" },
	-- Added up from the kills by weapon, the class "Melee": the blades and the clubs.
	{ id = "CloseWork", stat = "meleeKills", at = 500, live = "melee" },
	{ id = "SevenNights", stat = "weeklies", at = 1 },
}

-- Which badge an escape is, by the counter it goes to (RecordConfig.Campaigns).
local ESCAPES: { [string]: string } = {}
for _, count in COUNTED do
	if string.sub(count.stat, 1, 3) == "esc" then
		ESCAPES[count.stat] = count.id
	end
end

--[[ How long after something has moved a profile is looked at. Every kill moves one, and a look adds up forty guns:
     two a second for each player is plenty, and nobody sees the half second. ]]
local LOOK_AFTER = 0.5
-- Between two badges offered to Roblox, and between somebody's profile being here and the first.
local OFFER_APART = 1.5
local OFFER_AFTER = 4

local BadgeService = {}

local serviceTrove = Trove.new()

-- Per player, and gone with them.
type Desk = {
	-- Earned before the profile was here.
	early: { [string]: boolean },
	-- Not told to them yet: one message for everything that happened in one moment.
	untold: { string },
	looking: boolean,
	-- The ids on Roblox that they are known to have by now.
	given: { [number]: boolean },
	offering: boolean,
	offerAgain: boolean,
}
local desks: { [Player]: Desk } = {}

--[[ The round that is running: who has been in it, by UserId, so that somebody whose connection dropped is still one
     person, and how hard it was as it began. ]]
local night = {
	seen = {} :: { [number]: boolean },
	hardness = nil :: string?,
}

local function deskOf(player: Player): Desk
	local desk = desks[player]
	if not desk then
		desk = {
			early = {},
			untold = {},
			looking = false,
			given = {},
			offering = false,
			offerAgain = false,
		}
		desks[player] = desk
	end
	return desk
end

local function isHere(player: any): boolean
	return typeof(player) == "Instance" and player:IsA("Player") and player.Parent ~= nil
end

--[[ One answer of another service, or nil when it is not there or has failed: a badge is never worth a round. ]]
local function ask(name: string, method: string, ...: any): any
	local service = Registry.find(name)
	if not service or typeof(service[method]) ~= "function" then
		return nil
	end
	local ok, answer = pcall(service[method], service, ...)
	return if ok then answer else nil
end

local function modeNow(): string
	return Attributes.get(Workspace, GA.Mode, GameModeConfig.DefaultMode)
end

local function roundRunning(): boolean
	return ask("RoundService", "isRunning") == true
end

-- ── on Roblox ───────────────────────────────────────────────────────────────

--[[ Gives them what they have earned here and not there, one at a time. A second call while it is at it makes it go
     through the list once more, for what was earned meanwhile. What Roblox would not give now is asked for again the
     next time this is called: at the latest at the end of the round. ]]
local function offer(player: Player)
	if not RobloxBadges.mayGive(player) then
		return
	end
	local desk = deskOf(player)
	if desk.offering then
		desk.offerAgain = true
		return
	end
	desk.offering = true
	task.spawn(function()
		repeat
			desk.offerAgain = false
			local earned = ask("ProfileService", "getBadges", player) or {}
			for _, badge in BadgeConfig.List do
				local badgeId = badge.badgeId
				if not earned[badge.id] or badgeId <= 0 or desk.given[badgeId] then
					continue
				end
				if not RobloxBadges.mayGive(player) then
					break
				end
				if RobloxBadges.give(player, badgeId, badge.name) then
					desk.given[badgeId] = true
				end
				task.wait(OFFER_APART)
			end
		until not desk.offerAgain or not player.Parent
		desk.offering = false
	end)
end

-- ── earning ─────────────────────────────────────────────────────────────────

-- In the order they stand on the page, whatever order they came in.
local function inOrder(ids: { string }): { string }
	table.sort(ids, function(a, b)
		return (table.find(BadgeConfig.Order, a) or 0) < (table.find(BadgeConfig.Order, b) or 0)
	end)
	return ids
end

local function tell(player: Player, ids: { string }, before: boolean)
	if player.Parent and #ids > 0 then
		Remotes.Event.BadgeEarned:FireClient(player, { ids = inOrder(ids), before = before })
	end
end

--[[ Whether this profile may earn anything now. One that is only lent for a test in Studio may not: what is done with
     guns and money nobody has earned is nobody's badge, and is thrown away with the loan. ]]
local function mayEarn(player: Player): boolean
	return ask("ProfileService", "isReady", player) == true
		and ask("ProfileService", "isLent", player) ~= true
end

-- Written down, and nothing else. True when it is new.
local function keep(player: Player, id: string): boolean
	return ask("ProfileService", "earnBadge", player, id) == true
end

--[[
	They have done it. For whoever sees it happen; everything else about it is this file's.

	True when it is new to them. Somebody whose profile is still on its way gets it as soon as that is here.
]]
function BadgeService:earn(player: Player, id: string): boolean
	if not BadgeConfig.Enabled or not isHere(player) or not BadgeConfig.get(id) then
		return false
	end
	local desk = deskOf(player)
	if ask("ProfileService", "isReady", player) ~= true then
		desk.early[id] = true
		return false
	end
	if not mayEarn(player) or not keep(player, id) then
		return false
	end
	table.insert(desk.untold, id)
	if #desk.untold == 1 then
		-- What a round's end earns comes from several places in one moment, and is one message.
		task.defer(function()
			local ids = desk.untold
			desk.untold = {}
			tell(player, ids, false)
			offer(player)
		end)
	end
	return true
end

-- ── what a profile says ─────────────────────────────────────────────────────

--[[ This player's row of the round that is running, as the numbers it will add to their record, or nil when it will add
     none: between rounds, when the last one is in there already, and in EVERY MAN FOR THEMSELVES, which leaves no
     mark on the record. ]]
local function liveRow(player: Player): { [string]: number }?
	if Rivals.isOn() or not roundRunning() then
		return nil
	end
	local row = ask("StatsService", "get", player)
	if typeof(row) ~= "table" then
		return nil
	end
	local melee = 0
	for weaponId, kills in ask("StatsService", "weaponKills", player) or {} do
		local weapon = WeaponConfig.get(weaponId)
		if weapon and RecordConfig.Mastery[weapon.class] == "meleeKills" then
			melee += kills
		end
	end
	return { revives = row.revives or 0, bossKills = row.bossKills or 0, melee = melee }
end

-- A gun of theirs that has a name, a paint and a charm, all three at once.
local function hasOwnGun(player: Player): boolean
	for weaponId in ask("ProfileService", "getGunNames", player) or {} do
		local build = GunBuild.decode(weaponId, (ask("ProfileService", "getGun", player, weaponId)))
		if build and build.paint and build.charm then
			return true
		end
	end
	return false
end

-- Every badge the profile says they have done and that they have not got.
local function owed(player: Player): { string }
	local out: { string } = {}
	local has = ask("ProfileService", "getBadges", player) or {}
	local record: { [string]: number }? = nil
	local live: { [string]: number }? = nil
	for _, count in COUNTED do
		if has[count.id] then
			continue
		end
		if not record then
			record = ask("ProfileService", "getRecord", player) or {}
			live = liveRow(player)
		end
		local done = (record :: any)[count.stat] or 0
		if count.live and live then
			done += live[count.live] or 0
		end
		if done >= count.at then
			table.insert(out, count.id)
		end
	end
	if not has.MyOwnGun and hasOwnGun(player) then
		table.insert(out, "MyOwnGun")
	end
	return out
end

--[[ Something about them has moved: a look at the profile in a moment, one for everything that moves until then. ]]
local function touch(player: Player)
	if not isHere(player) then
		return
	end
	local desk = deskOf(player)
	if desk.looking then
		return
	end
	desk.looking = true
	task.delay(LOOK_AFTER, function()
		desk.looking = false
		if player.Parent and mayEarn(player) then
			for _, id in owed(player) do
				BadgeService:earn(player, id)
			end
		end
	end)
end

--[[
	A profile is here: what they have done on another evening, all at once and in one card.

	Somebody new has only the one for playing now, which is no "so far" but their first badge, and is told like any
	other. And on a profile that could not be read it is told to nobody: it knows nothing, so it would be news every
	time to somebody who has had it for weeks. (In Studio there is often no store at all, and there it is told.)
]]
local function onLoaded(player: Player)
	if not isHere(player) or not mayEarn(player) then
		return
	end
	local desk = deskOf(player)
	local due = owed(player)
	local new: { string } = {}
	if ask("ProfileService", "isBeforeBeta", player) == true then
		table.insert(due, "AlphaSurvivor")
	elseif ask("ProfileService", "hasSurvivedAlpha", player) == true then
		-- Written down as the profile was read, and news to them.
		table.insert(new, "AlphaSurvivor")
	end
	for _, id in due do
		if keep(player, id) then
			table.insert(new, id)
		end
	end
	local alone = #new == 1 and new[1] == "AlphaSurvivor"
	local unread = ask("ProfileService", "isDegraded", player) == true and not RunService:IsStudio()
	if not (alone and unread) then
		tell(player, new, not alone)
	end
	for id in desk.early do
		BadgeService:earn(player, id)
	end
	table.clear(desk.early)
	--[[ ALPHA SURVIVOR is written before Roblox is asked for theirs, and not with the next save. Until then the profile of
	     somebody new is an empty one, and if the server went down, Beta would find nobody in it who was ever here (THE
	     DAY BETA GOES OUT in ProfileService), with the badge on Roblox for everybody to see. ]]
	local here = table.find(new, "AlphaSurvivor") ~= nil
	task.delay(OFFER_AFTER, function()
		if desks[player] == desk then
			if here then
				ask("ProfileService", "flush", player)
			end
			offer(player)
		end
	end)
end

-- ── a round ─────────────────────────────────────────────────────────────────

-- Notes everybody who has a body in the round now, and how hard it is.
local function look()
	if not roundRunning() then
		return
	end
	night.hardness = night.hardness or HardnessConfig.current().id
	for _, player in Players:GetPlayers() do
		local state = ask("SurvivorService", "getState", player)
		if state ~= nil and state ~= STATE.Spectating and state ~= STATE.Dead then
			night.seen[player.UserId] = true
		end
	end
end

local function forgetNight()
	table.clear(night.seen)
	night.hardness = nil
end

-- Whether nobody but them has been in it, from its start to now.
local function wasAlone(player: Player): boolean
	for userId in night.seen do
		if userId ~= player.UserId then
			return false
		end
	end
	return night.seen[player.UserId] == true
end

--[[ Whether this player won, which only in Classic and in Campaign is what the outcome says: see
     LeaderboardService.wonFor, whose answer this is, with EVERY MAN FOR THEMSELVES beside it. ]]
local function wonFor(player: Player, victory: boolean): boolean
	if Rivals.isOn() then
		-- Nobody, when it was over too soon to count.
		return ask("EveryManService", "wonLastRound", player) == true
	end
	local won = ask("VersusService", "wonLastRound", player)
	return if typeof(won) == "boolean" then won else victory
end

--[[ Alive at the end. Down counts, as for everything else a round gives to whoever lived through it. In Campaign it is
     asked of the moment the finale was over: whoever had died is stood up again for the flight, and got away, and
     was not alive. ]]
local function livedThrough(player: Player): boolean
	if ask("SurvivorService", "isAlive", player) ~= true then
		return false
	end
	local verdict = ask("CampaignService", "getVerdict")
	return not (verdict and verdict.fallen and table.find(verdict.fallen, player.Name))
end

--[[ In Studio a round can be played with nobody able to die, or with no horde (Round/TestSwitches). That is no night
     survived. ]]
local function wasTested(): boolean
	local switches = Registry.find("TestSwitches")
	return RunService:IsStudio() and switches ~= nil and (switches.isGod() or switches.isCalm())
end

local function onRoundEnded(outcome: string)
	local victory = outcome == ROUND.Victory
	local mode = modeNow()
	-- The two in which the horde is all there is against you, and the two that ask how hard it shall be.
	local team = mode == MODES.Classic or mode == MODES.Campaign
	local hardness = night.hardness
	if hardness ~= HardnessConfig.current().id or not HardnessConfig.Modes[mode] or wasTested() then
		hardness = nil
	end
	local escape = nil
	if victory and mode == MODES.Campaign then
		escape = ESCAPES[RecordConfig.Campaigns[ask("MapService", "getCurrentId") or ""] or ""]
	end

	for _, player in Players:GetPlayers() do
		--[[ There to the end and in it, by the rule everything a round pays goes by: not whoever walked out, nor
		     whoever was only in the menu while it was played. ]]
		if player:GetAttribute(PA.LeftMatch) == true or ask("StatsService", "tookPart", player) == false then
			continue
		end
		if mode ~= MODES.EveryMan then
			BadgeService:earn(player, "FirstNight")
		end
		if wonFor(player, victory) then
			BadgeService:earn(player, "FirstLight")
			if mode == MODES.EveryMan then
				BadgeService:earn(player, "LastOneStanding")
			end
			if team and wasAlone(player) then
				BadgeService:earn(player, "AllAlone")
			end
			if (hardness == "Hard" or hardness == "Devil") and livedThrough(player) then
				BadgeService:earn(player, "Survived" .. hardness)
			end
			if escape and ask("CampaignService", "hasEscaped", player) == true then
				BadgeService:earn(player, escape)
			end
		end
		-- And what Roblox would not give in the middle of the round.
		offer(player)
	end
	forgetNight()
end

--[[ The loot room is open. PuzzleService says so on Workspace, and shuts it with every round's end. In Versus there is
     one as well, and that is not this badge. ]]
local function onVault()
	if Workspace:GetAttribute(GA.VaultSolved) ~= true or modeNow() ~= MODES.Classic or not roundRunning() then
		return
	end
	for _, player in ask("SurvivorService", "getAliveSurvivors") or {} do
		BadgeService:earn(player, "LootRoom")
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function BadgeService:init()
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		desks[player] = nil
	end)
end

function BadgeService:start()
	local profiles = Registry.find("ProfileService")
	if not BadgeConfig.Enabled or not profiles then
		return
	end
	if typeof(profiles.earnBadge) ~= "function" or typeof(profiles.getBadges) ~= "function" then
		warn("[BadgeService] ProfileService keeps no badges, so nobody can earn one")
		return
	end
	serviceTrove:add(profiles.loaded:connect(onLoaded))
	serviceTrove:add(profiles.changed:connect(touch))
	-- Whoever's profile was here before this was: the first player of a server in Studio.
	for _, player in Players:GetPlayers() do
		if ask("ProfileService", "isReady", player) == true then
			task.spawn(onLoaded, player)
		end
	end

	--[[ The two of a round's own counts that move no profile of their own. (A kill does, by its Dollars, until a
	     round has paid all it can.) ]]
	local infected = Registry.find("InfectedService")
	if infected and infected.died then
		serviceTrove:add(infected.died:connect(function(_model, _kind, ctx)
			if ctx and ctx.attacker then
				touch(ctx.attacker)
			end
		end))
	end
	local survivors = Registry.find("SurvivorService")
	if survivors then
		if survivors.saved then
			serviceTrove:add(survivors.saved:connect(touch))
		end
		if survivors.stateChanged then
			serviceTrove:add(survivors.stateChanged:connect(function(player, state)
				if state ~= STATE.Spectating and state ~= STATE.Dead and roundRunning() then
					night.seen[player.UserId] = true
				end
			end))
		end
	end

	local round = Registry.find("RoundService")
	if round then
		serviceTrove:add(round.roundEnded:connect(onRoundEnded))
		--[[ A survivor still on their feet from the last round is no change of state, so they are looked for as this one
		     begins and at every wave. ]]
		serviceTrove:add(round.waveChanged:connect(function(index: number)
			if index <= 1 then
				-- What the vote has settled stands by now, whoever was quicker as the round began.
				night.hardness = nil
			end
			look()
		end))
	end
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		local state = Workspace:GetAttribute(GA.RoundState)
		if state == ROUND.Starting then
			night.hardness = nil
			look()
		elseif state == ROUND.Lobby and not roundRunning() then
			-- A server that emptied goes back to the lobby without a roundEnded.
			forgetNight()
		end
	end)
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.VaultSolved), onVault)
end

function BadgeService:destroy()
	serviceTrove:destroy()
	table.clear(desks)
	forgetNight()
end

Registry.register("BadgeService", BadgeService)

return BadgeService
