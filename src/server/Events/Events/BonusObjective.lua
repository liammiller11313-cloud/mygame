--!nonstrict
--[[
	Bonus Objective — a short goal, a count and a clock.

	The one event that asks the team for something: put down so many Infected, or
	get so many headshot kills, before the clock runs out. Getting there pays
	every survivor in the round the same XP. Missing it costs nothing, and nobody
	is told they missed it.

	── IT HAPPENS WHERE THE TEAM ALREADY IS ────────────────────────────────────
	There is no place to go and nothing to pick up, and that is the design. This
	game is played by two as often as by four, and a goal across the map is one of
	two players walking away from the other: from a light tower they are lighting,
	or from a friend on the floor. So the goal is more of what they are already
	doing, against a clock.

	It touches nothing that belongs to the round. No objective line, no arrow, no
	Campaign card, no wave number and no spawn: everything it has to say goes on
	the random event banner, which is its own (EventController).

	── IT KEEPS NO TALLY ───────────────────────────────────────────────────────
	StatsService already counts every kill and every headshot, off the server's
	own signals, and the results poster prints them. This notes where each
	player's number stood when it began and adds up what they have put on it
	since. A second count here would be one more to disagree with the poster, and
	nothing a client sends comes near either of them.

	── EVERYBODY GETS THE SAME ─────────────────────────────────────────────────
	The count is the team's and so is the pay: one on StatsService's `bonus`
	counter for each survivor in the round, which ProgressionConfig.fieldXp prices
	with the rest of their round. So it shows on the orders card straight away
	and is banked when the round ends, win or lose, as their kills are. Shared out
	by who did the most, it would have two friends racing each other to the same
	body.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)

local GA = Attributes.Game
local BONUS = EventConfig.Bonus

-- RoundService's word for a wave being fought, as FL_WavePhase carries it.
local FIGHTING = "Active"

--[[ How long the opening line stays up: as long as the banner says an event's
     name, and longer than a line usually gets, because it is the only time the
     goal is said in words and it has a number, a time and a reward in it. ]]
local ANNOUNCE_SECONDS = 4

local random = Random.new()

local BonusObjective = {}

BonusObjective.claims = { EventConfig.Id.BonusObjective }

local function statsService(): any
	local stats = Registry.find("StatsService")
	return if stats
			and typeof(stats.get) == "function"
			and typeof(stats.credit) == "function"
		then stats
		else nil
end

--[[ What it is worth to each of them, for the two lines that say so. The paying
     is fieldXp's. 0 when it has no price, and then neither line names one. ]]
local function worth(): number
	local rates: any = ProgressionConfig.Xp
	return tonumber(rates.Bonus) or 0
end

-- What the banner reads. An attribute set to what it already says is not sent, so this may be called blind.
local function publish(noun: string, count: number, target: number)
	Workspace:SetAttribute(GA.EventGoal, noun)
	Workspace:SetAttribute(GA.EventCount, count)
	Workspace:SetAttribute(GA.EventTarget, target)
end

--[[ How many the team is asked for: a full team's number, scaled by the row the
     horde is sized with for as many survivors as the round has. ]]
local function targetFor(goal: any): number
	local survivors = Registry.find("SurvivorService")
	local team = if survivors and typeof(survivors.getRosterCount) == "function"
		then survivors:getRosterCount()
		else 1
	return math.max(math.floor(goal.full * GameModeConfig.headcountRow(team).population + 0.5), 1)
end

--[[ Whether this player is one of the people doing it: in the round, whatever
     state it has left them in. The dead wait for a breather and are paid with
     everybody else, and so is somebody whose connection dropped, who is back and
     waiting for theirs: what they did before it is in the count. Somebody who
     walked out to the menu is not, and neither is somebody who has only been
     watching. ]]
local function isTakingPart(player: Player): boolean
	if player:GetAttribute(Attributes.Player.LeftMatch) == true then
		return false
	end
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getState) ~= "function" then
		return false
	end
	if survivors:getState(player) ~= Enums.SurvivorState.Spectating then
		return true
	end
	local round = Registry.find("RoundService")
	return round ~= nil and typeof(round.isComingBack) == "function" and round:isComingBack(player)
end

--[[ Brings `state.added` up to date with what everybody has done since it began,
     and returns the team's total. It never goes down: what somebody did before
     they left stays in it, because the team still did it. A player who has come
     in since counts from the number they came in with.

     By UserId, because somebody whose connection dropped comes back as a new
     Player, and their row is given back to them (StatsService). As a stranger
     they would have been counted twice for it. For a moment the old Player and
     the new one can both be here, one of them with an empty row, so the count is
     the higher of the two. ]]
local function addUp(state: any, stats: any): number
	local counts: { [number]: number } = {}
	for _, player in Players:GetPlayers() do
		local count = tonumber(stats:get(player)[state.goal.stat]) or 0
		counts[player.UserId] = math.max(counts[player.UserId] or 0, count)
	end
	for id, count in counts do
		local from = state.from[id]
		if from == nil then
			state.from[id] = count
			state.added[id] = 0
		else
			state.added[id] = math.max(state.added[id], count - from)
		end
	end
	local total = 0
	for _, added in state.added do
		total += added
	end
	return total
end

--[[ Pays everybody taking part, and tells each of them. AT ROUND END, because
     that is when it is banked: the orders card says the same of everything
     else a round has earned so far. The card is drawn off a tally that goes out
     every few seconds, so one is sent now, with this on it. ]]
local function pay(stats: any): number
	local xp = worth()
	local text = if xp > 0 then string.format("BONUS DONE · +%d XP AT ROUND END", xp) else "BONUS DONE"
	local paid = 0
	for _, player in Players:GetPlayers() do
		if isTakingPart(player) then
			paid += 1
			stats:credit(player, "bonus", 1)
			Remotes.Event.Notice:FireClient(player, { text = text, tone = "Good" })
		end
	end
	if typeof(stats.broadcast) == "function" then
		stats:broadcast()
	end
	return paid
end

--[[ Anywhere but Versus, whose two halves are scored against each other on the
     same waves: a goal only one of them happened to be given would be the one
     thing in the match that was not the same for both. ]]
function BonusObjective.supported(): boolean
	return Workspace:GetAttribute(GA.Mode) ~= GameModeConfig.Modes.Versus and statsService() ~= nil
end

-- Why supported() says no, for the Studio test trigger (RandomEventDirector).
function BonusObjective.explain(): string
	if Workspace:GetAttribute(GA.Mode) == GameModeConfig.Modes.Versus then
		return "there is no bonus in Versus"
	end
	return "no StatsService to count with"
end

--[[ Only while a wave is being fought. In a breather there is next to nothing to
     count, and the team has been told to get its breath back. It can still run
     into one, and the count stands still for the ten or fifteen seconds of it:
     ninety always reach into the next wave. ]]
function BonusObjective.start(context: any)
	local round = Registry.find("RoundService")
	if not round or typeof(round.getPhase) ~= "function" or round:getPhase() ~= FIGHTING then
		return false, "no wave is being fought"
	end
	local stats = statsService()
	if not stats then
		return false, BonusObjective.explain()
	end

	local goal = BONUS.Goals[random:NextInteger(1, #BONUS.Goals)]
	local target = targetFor(goal)

	local state = context.state
	state.goal = goal
	state.target = target
	state.from = {}
	state.added = {}
	state.total = addUp(state, stats)

	local xp = worth()
	context.announcement = string.format(
		"%sBONUS: %s IN %d SECONDS",
		if xp > 0 then string.format("%d XP ", xp) else "",
		string.format(goal.ask, target),
		context.definition.duration
	)
	context.announceFor = ANNOUNCE_SECONDS
	publish(goal.noun, 0, target)
end

--[[ On the director's tick, so a pause stops the count and the clock together.
     Paid once: `done` is set first, and nothing is counted after it. The event
     then has only DoneHold left to run, so the finished count is seen before the
     banner goes, where ending it on the spot would take the counter down with
     its last number never shown. ]]
function BonusObjective.update(context: any, now: number)
	local state = context.state
	local stats = statsService()
	if state.done or not state.goal or not stats then
		return
	end
	state.total = addUp(state, stats)
	publish(state.goal.noun, math.min(state.total, state.target), state.target)
	if state.total < state.target then
		return
	end
	state.done = true
	context.endsAt = now + BONUS.DoneHold
	local paid = pay(stats)
	print(
		string.format(
			"[RandomEvents] the bonus is done: %d %s, and %d survivor(s) paid",
			state.target,
			state.goal.noun,
			paid
		)
	)
end

--[[ The banner comes down with the event; this clears what it was reading. How
     far the team got goes in the Output, because the numbers it is asked for
     are first guesses and this is what they will be corrected with. ]]
function BonusObjective.stop(context: any)
	local state = context.state
	publish("", 0, 0)
	if state.goal and not state.done then
		print(
			string.format(
				"[RandomEvents] the bonus was not met: %d of %d %s",
				state.total,
				state.target,
				state.goal.noun
			)
		)
	end
	table.clear(state)
end

return BonusObjective
