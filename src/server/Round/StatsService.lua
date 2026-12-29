--!nonstrict
--[[
	StatsService — what each player actually did this round.

	The end-of-round scoreboard was rendering dashes. MainMenuController has been
	built to show kills, headshots, damage taken and revives since it was written,
	and `Remotes.Event.StatsUpdated` has been in the manifest the whole time with
	nothing on the server firing it — so the screen fell back to what a client can
	honestly observe about itself, which is almost nothing about anyone else.

	This is the missing producer. It owns no gameplay and makes no decisions: it
	listens to signals the combat systems already fire and counts. That is
	deliberate — a tally that can influence the fight is a tally that can be
	blamed for it.

	Everything is keyed by Player rather than by name so a rename mid-round cannot
	orphan a row, and flattened to names only at the moment it is sent. What has
	to outlive a dropped connection is kept by UserId (`away` and `session`).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local LeaveMatch = require(script.Parent.LeaveMatch)

local STATE = Enums.SurvivorState

--[[ Pushed to clients on this interval rather than on every kill. A player
     killing forty commons a minute would otherwise be forty broadcasts a minute
     per player, to say a number nobody is looking at mid-fight. ]]
local BROADCAST_INTERVAL = 5

--[[ How often one survivor being pulled up from a ledge counts for whoever
     pulled them. A pull takes a second, costs the one hanging nothing, and can
     be done again two seconds later, so two friends beside one balcony could
     level all evening. Picking somebody up off the floor always counts: that
     one was paid for. ]]
local LEDGE_CREDIT_GAP = 60

--[[ How near a friend an infected has to be when you kill it, to have been on them. With no
     distance at all half of everything four players shot had been after one of the others,
     which says nothing. Inside this it is 5 to 17 a round each. ]]
local COVER_RANGE = 12

local StatsService = {}

local serviceTrove = Trove.new()
local stats: { [Player]: { [string]: number } } = {}
local dirty = false
local accumulator = 0

--[[ This round's kills by weapon id. Beside the rows rather than in them,
     because a row goes to every client every few seconds and nobody needs this
     until the round is over. ]]
local weaponKills: { [Player]: { [string]: number } } = {}

--[[ The first wave of this round each player had a body in, forgotten again if
     they walk out of it, and the wave the round is on by this file's own count:
     0 until the first one starts, which reads as wave 1. The WaveIndex attribute
     still holds the last round's number while a new round is putting everybody
     on their feet. ]]
local since: { [Player]: number } = {}
local waveNow = 0

--[[ What somebody had done in this round when their connection dropped, by
     UserId, because they come back as a new Player with an empty row. Given
     back while the same round is still being played, so a lost signal costs
     them nothing they had already earned. Whoever walked out on purpose keeps
     nothing here. ]]
type Held = {
	row: { [string]: number },
	weapons: { [string]: number }?,
	stay: Stay?,
	had: { number }, -- the waves and seconds that came to
}
local away: { [number]: Held } = {}

--[[ Kills in a row, as the count beside the crosshair has them: how many, and when the last was, on a
     clock of this file's own that stands still while a solo player has the game paused. What a round
     keeps of it is the longest, `bestRun`, which is in the row from the first kill on and not before. ]]
local runs: { [Player]: { count: number, at: number } } = {}
local runClock = 0

--[[
	How long each player has been in this round, for the service record: `from` is the
	wave they had their first body in, by the count of waves fought, and `at` what the
	round's own clock said then. Both can be below 0 for somebody who came back from a
	dropped connection: what they had lived through before is taken off.

	`waves` and `seconds` are there from the moment they are out for the round, and are
	what it came to. Until then it goes on.

	`fought` is every wave that has begun, which in Campaign is more than the WaveIndex
	says, and `broken` whether the last of them is over and the break after it is on.
]]
type Stay = { from: number, at: number, waves: number?, seconds: number? }
local stays: { [Player]: Stay } = {}
local fought, broken = 0, false

-- When each player was last pulled up from a ledge and it counted. See LEDGE_CREDIT_GAP.
local lastPull: { [Player]: number } = {}

local function blank(): { [string]: number }
	return {
		kills = 0,
		specialKills = 0,
		bossKills = 0,
		headshots = 0,
		-- Trigger pulls the server resolved to a ray, and how many of them hit something.
		shots = 0,
		hits = 0,
		damageDealt = 0,
		shotgunDamage = 0,
		damageTaken = 0,
		friendlyFire = 0,
		-- Got up off the floor, pulled from a ledge, brought back with a defibrillator or out of a closet.
		revives = 0,
		-- A special shoved or shot off a teammate, once for each special.
		frees = 0,
		-- Those two together, for whoever wants one number.
		saves = 0,
		-- An infected killed while it was on a teammate: after them, and within COVER_RANGE.
		covers = 0,
		-- A medkit used on a teammate, and the health that really went into teammates, FIELD MEDIC's too.
		heals = 0,
		healed = 0,
		incaps = 0,
		--[[ How many times they went down, which `incaps` cannot say: that one is
		     read off an attribute a medkit and every respawn put back to 0. ]]
		downs = 0,
		deaths = 0,
		-- Short bonus goals the team met this round.
		bonus = 0,
	}
end

--[[ This row's kills, for every screen in the round (Attributes.Player.RoundKills).
     Called wherever the row is made, moved or given back, and only from here, so
     what the results say at the end is what the screen said all along. ]]
local function publishKills(player: Player)
	local record = stats[player]
	local count = if record then record.kills else 0
	if player:GetAttribute(Attributes.Player.RoundKills) ~= count then
		player:SetAttribute(Attributes.Player.RoundKills, count)
	end
end

local function recordFor(player: Player): { [string]: number }
	local record = stats[player]
	if not record then
		record = blank()
		stats[player] = record
	end
	return record
end

--[[
	The Roblox player list, which is a different audience from the scoreboard.

	The end-of-round card is a report on the round you just played; this is the
	thing anybody can pull up mid-fight with one key to see how the team is
	doing, and it survives the round because leaderstats are per-session rather
	than per-round. Two numbers only: what you killed, and how many times you
	went down for good. A player list with ten columns is a player list nobody
	reads.

	"Wipeouts" rather than "Deaths" because that is this game's word for it — the
	round ends in a team wipeout, and a survivor who did not get up was wiped
	out. Consistency with what the game says everywhere else is worth more than
	the more obvious noun.
]]
--[[ `live` marks a column that is NOT a session counter — it is read straight
     off whatever already owns the number, every time the board is pushed. See
     the Dollars entry. ]]
local LEADERBOARD: { { key: string, title: string, live: boolean? } } = {
	--[[ First, because it is the one column that is about the player rather than
	     about this round — and because a player list is the only place in the
	     game where you see what everybody else has done. Live for the same reason
	     Dollars is: ProfileService derives it from XP and publishes it as an
	     attribute, and a counted copy here would be a second answer. ]]
	{ key = "level", title = "Level", live = true },
	{ key = "kills", title = "Kills" },
	{ key = "deaths", title = "Wipeouts" },
	--[[
		What is in your wallet right now, not what you have earned all session.

		Deliberately different from the two above it, and worth being explicit
		about because the difference is the whole design of this file: kills and
		wipeouts ACCUMULATE, so they are counted here and survive a round reset.
		Dollars do not accumulate — you spend them — and EconomyService already
		owns the number and publishes it as an attribute the HUD reads. Counting a
		second copy here would be a total that drifted from the balance the player
		can see in their own corner, and the one on the player list would be the
		wrong one.

		So this column has no counter behind it. It mirrors the attribute, which
		makes it correct by construction and free to keep correct.
	]]
	{ key = "dollars", title = "Dollars", live = true },
}

--[[ The current value of a live column, or nil for a counted one. ]]
local function liveValue(player: Player, key: string): number?
	if key == "dollars" then
		return Attributes.get(player, Attributes.Player.Dollars, 0)
	end
	if key == "level" then
		--[[ Defaults to 1, not 0. Level 0 does not exist — ProgressionConfig
		     starts everybody at 1 — and a player list showing it during the
		     second before the profile lands reads as a bug. ]]
		return Attributes.get(player, Attributes.Player.Level, 1)
	end
	return nil
end

local function leaderboardFor(player: Player): Folder?
	local existing = player:FindFirstChild("leaderstats")
	if existing then
		return existing :: Folder
	end
	if not player.Parent then
		return nil
	end

	--[[ Named exactly "leaderstats". Roblox looks that folder up by name to
	     build the player list, and any other name is a folder nobody ever
	     sees. ]]
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, column in LEADERBOARD do
		local value = Instance.new("IntValue")
		value.Name = column.title
		value.Value = 0
		value.Parent = folder
	end
	folder.Parent = player
	return folder
end

--[[
	Session totals, which are NOT the per-round counters above.

	`stats` is cleared at the start of every round, because the scoreboard is a
	report on the round that just happened. The player list is the opposite: it
	is what somebody checks in the middle of their fourth round to see how the
	team has been doing all evening, and a column that silently zeroes every
	fifteen minutes is worse than no column.

	So the two are kept apart. Reading the player list off `stats` would have
	looked correct and quietly reset itself.

	By UserId and never cleared, so that a friend whose connection drops does not
	come back to noughts beside their name: two numbers for each person this
	server has had in it.
]]
local session: { [number]: { [string]: number } } = {}

local function sessionFor(player: Player): { [string]: number }
	local record = session[player.UserId]
	if not record then
		record = {}
		for _, column in LEADERBOARD do
			--[[ Counted columns only. A live column has no counter and giving it a
			     zero here would be a number that looked authoritative, was never
			     written to, and would be shown the moment anything read the wrong
			     branch of pushLeaderboard. ]]
			if not column.live then
				record[column.key] = 0
			end
		end
		session[player.UserId] = record
	end
	return record
end

--[[ Mirrors one player's session totals onto their leaderstats. Cheap and
     idempotent: an IntValue only replicates when the number actually changes,
     so calling this on every bump costs a comparison rather than a network
     write. ]]
local function pushLeaderboard(player: Player)
	local folder = leaderboardFor(player)
	if not folder then
		return
	end
	local record = sessionFor(player)
	for _, column in LEADERBOARD do
		local value = folder:FindFirstChild(column.title)
		if value and value:IsA("IntValue") then
			local number = if column.live then liveValue(player, column.key) or 0 else record[column.key] or 0
			value.Value = math.floor(number)
		end
	end
end

local function bump(player: Player?, key: string, amount: number)
	--[[ Parent checked too. A kill can be credited after its owner has gone
	     (an airstrike keeps detonating a departed caller's shells), and
	     recordFor would recreate the rows PlayerRemoving just cleared, for a
	     player nobody will ever clear them for again. ]]
	if not player or player.Parent == nil or amount == 0 then
		return
	end
	local record = recordFor(player)
	record[key] += amount
	dirty = true
	if key == "kills" then
		publishKills(player)
	end

	-- Only the two columns the player list shows; every other counter changes
	-- many times a second and none of them are on it.
	for _, column in LEADERBOARD do
		--[[ Counted columns only. A live column has no counter to add to, so this
		     would be arithmetic on a nil the first time anybody wired a bump to
		     one — and the number it was trying to keep is already correct. ]]
		if column.key == key and not column.live then
			sessionFor(player)[key] += amount
			pushLeaderboard(player)
			break
		end
	end
end

--[[ One more kill in a row, or the first of a new one. The longest is noted in every mode, and a survivor
     says it aloud in Classic only, each of ClassicConfig.Runs.Shout once a run. VoiceService has the last
     word on whether anybody hears it. ]]
local function countRun(player: Player)
	if player.Parent == nil then
		return
	end
	local run = runs[player]
	if not run then
		run = { count = 0, at = -math.huge }
		runs[player] = run
	end
	run.count = if runClock - run.at <= ClassicConfig.Runs.Window then run.count + 1 else 1
	run.at = runClock
	local record = recordFor(player)
	record.bestRun = math.max(record.bestRun or 0, run.count)
	local step = table.find(ClassicConfig.Runs.Shout, run.count)
	if step and ClassicConfig.isOn("Runs") then
		local voice = Registry.find("VoiceService")
		if voice and typeof(voice.note) == "function" then
			voice:note(if step == 1 then "Run" else "LongRun", player)
		end
	end
end

--[[ Counters another service credits, for what no combat signal says:
     Campaign's "lights", one for every survivor standing in a light tower's
     ring when it first comes on; "heals", one for a medkit used on a teammate;
     "bonus", one for everybody in the round when a bonus goal is met; and
     "hushes", one for everybody alive when the one that does not turn is killed
     before anything heard it; "stages", one for everybody alive at the end of
     a part of a Classic round. "lights", "hushes" and "stages" are not in blank(), on
     purpose: the key appears in a snapshot only for a player who was credited,
     so nothing about a light tower is ever sent in Classic or Versus. Anything not listed here is refused, so this is
     never a back door into the combat counters. ]]
local CREDITABLE = table.freeze({ lights = true, heals = true, bonus = true, hushes = true, stages = true })

function StatsService:credit(player: Player, key: string, amount: number)
	if not CREDITABLE[key] or typeof(amount) ~= "number" or amount == 0 then
		return
	end
	-- Parent checked for bump's reason: a credit for a player who has gone
	-- would recreate the row PlayerRemoving just cleared.
	if not player or player.Parent == nil then
		return
	end
	local record = recordFor(player)
	record[key] = (record[key] or 0) + amount
	dirty = true
end

--[[ Name-keyed snapshot, which is the shape both `StatsUpdated` and
     `RoundEnded.scores` are read in. Incaps come from the attribute rather than
     a counter here, because SurvivorService already owns that number and two
     sources of truth for it would eventually disagree. ]]
function StatsService:snapshot(): { [string]: any }
	local out = {}
	for player, record in stats do
		--[[ Two of one name is somebody who is back before their old Player has gone,
		     and what they did is still under the old one: see known, below. ]]
		if player.Parent and (out[player.Name] == nil or since[player] ~= nil) then
			local copy = table.clone(record)
			copy.healed = math.floor(record.healed + 0.5)
			copy.incaps = Attributes.get(player, Attributes.Player.IncapCount, 0)
			-- A whole percent, and 0 for somebody who has not fired.
			copy.accuracy = if record.shots > 0 then math.floor(record.hits / record.shots * 100 + 0.5) else 0
			--[[ The first wave they were in, and no field at all for somebody the round
			     will pay nothing (tookPart). Their own screen draws what is pending by
			     it: somebody back from a dropped connection is in the round, and has no
			     body yet for the screen to tell it by. ]]
			copy.since = since[player]
			out[player.Name] = copy
		end
	end
	return out
end

function StatsService:get(player: Player): { [string]: number }
	return recordFor(player)
end

--[[ Which Player the round knows somebody by: themselves, but for the moment when
     Roblox has the Player they come back as and has not taken the old one out yet.
     What they had done is still under the old one then, until PlayerRemoving hands
     it over, and the round can end in between. ]]
local function known(player: Player): Player
	if since[player] == nil then
		for other in since do
			if other ~= player and other.UserId == player.UserId then
				return other
			end
		end
	end
	return player
end

--[[ This round's kills by weapon id, for the profile to add up when it ends.
     Only ids WeaponConfig knows: a molotov, a turret or a pipe bomb carries none.
     Read-only to callers. ]]
function StatsService:weaponKills(player: Player): { [string]: number }
	return weaponKills[known(player)] or {}
end

--[[ The first wave of this round this player had a body in, or nil for
     somebody who has only watched it. 1 is there from the start, prep included;
     somebody back from a dropped connection counts from when they came back.
     Kept after the round ends, until the next one begins. ]]
function StatsService:since(player: Player): number?
	local who = known(player)
	local first = since[who]
	return if first and who ~= player then math.max(first, 2) else first
end

--[[ The waves somebody has lived to the end of in this round, and the seconds they were in it, both up to
     where they were out of it for good. The wave a team dies in is not one of them; the last one of a round
     that was `won` is. For a round that has just ended, or, with `now`, for one that is still on. ]]
function StatsService:stayOf(player: Player, won: boolean?, now: number?): (number, number)
	local stay = stays[known(player)]
	if not stay then
		return 0, 0
	end
	local round = Registry.find("RoundService")
	local clock = now or tonumber(round and round.lasted) or 0
	local over = fought + (if broken or won then 1 else 0)
	return stay.waves or math.max(over - stay.from, 0),
		stay.seconds or math.max(math.floor(clock - stay.at), 0)
end

--[[
	Whether this player was in the round at all, which is not the same as being
	in the server while it ran. Somebody who joins in the middle and never picks
	a mode sits in the main menu, has not walked out of anything, and used to be
	paid for the whole of it: XP, Dollars, an order and a win on the boards.

	In it means a body at some point, however late, and no LEAVE MATCH since; or
	a place on the infected side of a Versus half, which plays without a
	survivor's body.
	VersusService's answer is the last half's, recorded before anything that
	pays for a round asks (see MODULES in init.server.lua). With no
	SurvivorService to say who has a body there is no question to ask, and
	nobody is turned away.
]]
function StatsService:tookPart(player: Player): boolean
	if since[known(player)] then
		return true
	end
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getState) ~= "function" then
		return true
	end
	local ok, state = pcall(survivors.getState, survivors, player)
	if not ok or state ~= STATE.Spectating then
		return true
	end
	local versus = Registry.find("VersusService")
	if versus and typeof(versus.wonLastRound) == "function" then
		local answered, won = pcall(versus.wonLastRound, versus, player)
		return answered and won ~= nil
	end
	return false
end

--[[ Redraws one player's row now. For the live columns: they have no counter to
     bump, so nothing else would notice they moved until the next kill — and a
     level earned at a round end would sit unseen until the next round. ]]
function StatsService:refresh(player: Player)
	pushLeaderboard(player)
end

--[[ Wipes the board. Called by RoundService when a round starts, so a scoreboard
     never shows last round's numbers. ]]
--[[ Wipes the per-round counters. The player list is deliberately NOT reset:
     leaderstats are the session total, which is the whole reason to look at
     them rather than at the scoreboard that just cleared itself. ]]
function StatsService:reset()
	table.clear(stats)
	table.clear(weaponKills)
	table.clear(since)
	table.clear(away)
	table.clear(runs)
	table.clear(stays)
	fought, broken = 0, false
	waveNow = 0
	for _, player in Players:GetPlayers() do
		recordFor(player)
		publishKills(player)
	end
	dirty = true
end

function StatsService:broadcast()
	dirty = false
	Remotes.Event.StatsUpdated:FireAllClients(self:snapshot())
end

--[[ Notes that a player has a body now, if this is the first time this round.
     Asked when one is handed out and again at every wave: a survivor still on
     their feet from the last round is not a change of state, so nothing else
     would say so. ]]
local function noteBody(player: Player)
	if since[player] == nil and player.Parent then
		since[player] = math.max(waveNow, 1)
		--[[ Before the first wave it is the whole of the round, whatever its clock says: that one is put
		     back once everybody has a body. In a break it is the next wave they are in for. ]]
		local round = Registry.find("RoundService")
		stays[player] = if fought == 0 or not round
			then { from = 1, at = 0 }
			else { from = fought + (if broken then 1 else 0), at = round:getElapsed() }
	end
end

function StatsService:init()
	self:reset()
end

function StatsService:start()
	local infected = Registry.find("InfectedService")
	local survivors = Registry.find("SurvivorService")
	local damage = Registry.find("DamageService")
	local round = Registry.find("RoundService")

	local function roundRunning(): boolean
		if not round or typeof(round.isRunning) ~= "function" then
			return false
		end
		local ok, running = pcall(round.isRunning, round)
		return ok and running == true
	end

	--[[ Whether what one player does for another counts for the row here: not in EVERY MAN FOR
	     THEMSELVES, and not in Versus, whose rounds pay what they always did. Revives are
	     older than this and count there too. ]]
	local function together(): boolean
		return not Rivals.isOn()
			and Attributes.get(Workspace, Attributes.Game.Mode, GameModeConfig.DefaultMode)
				~= GameModeConfig.Modes.Versus
	end

	--[[ Whether `model` died on `target`: after them, them and not whoever killed it, still in the
	     fight, and near enough that it was about to matter. ]]
	local function wasOn(model: Model, target: Player?, killer: Player): boolean
		if not target or target == killer or not survivors or not target.Parent then
			return false
		end
		local state = survivors:getState(target)
		if state == STATE.Dead or state == STATE.Spectating then
			return false
		end
		local body = target.Character and RigUtil.getRoot(target.Character)
		local root = RigUtil.getRoot(model)
		return body ~= nil and root ~= nil and (body.Position - root.Position).Magnitude <= COVER_RANGE
	end

	--[[ Kills. Read the region off the context that killed it rather than
	     re-deriving it, so a headshot credited here is the same event that got
	     the head's multiplier and the bone impact sound. ]]
	if infected and infected.died then
		serviceTrove:add(infected.died:connect(function(model, kind, ctx, target, held)
			local attacker = ctx and ctx.attacker
			if not attacker then
				return
			end
			bump(attacker, "kills", 1)
			countRun(attacker)
			if ctx.region == Enums.HitRegion.Head then
				bump(attacker, "headshots", 1)
			end
			local definition = InfectedConfig.get(kind)
			if definition then
				if definition.isBoss then
					bump(attacker, "bossKills", 1)
				elseif definition.isSpecial then
					bump(attacker, "specialKills", 1)
				end
			end
			--[[ And whom it was for. One that had hold of a friend is a rescue (SurvivorService
			     counts it below), and never both. ]]
			if held and survivors and typeof(survivors.creditFree) == "function" then
				survivors:creditFree(held, attacker, model)
			elseif together() and wasOn(model, target, attacker) then
				bump(attacker, "covers", 1)
			end
			--[[ And which gun it was, or which gun lit the fire that did it. Last, so
			     nothing here can cost a kill its count. The id is the server's own, off
			     the inventory that fired. ]]
			local weaponId = ctx.weaponId or ctx.burnWeapon
			if
				typeof(weaponId) == "string"
				and WeaponConfig.get(weaponId)
				and typeof(attacker) == "Instance"
				and attacker.Parent ~= nil
			then
				local tally = weaponKills[attacker]
				if not tally then
					tally = {}
					weaponKills[attacker] = tally
				end
				tally[weaponId] = (tally[weaponId] or 0) + 1
			end
		end))
	end

	if survivors then
		if survivors.damaged then
			serviceTrove:add(survivors.damaged:connect(function(player, amount, _ctx)
				bump(player, "damageTaken", math.floor(amount + 0.5))
			end))
		end
		if survivors.died then
			serviceTrove:add(survivors.died:connect(function(player)
				bump(player, "deaths", 1)
				local stay = stays[player]
				if
					stay
					and not stay.seconds
					and round
					and roundRunning()
					and survivors:isEliminated(player)
				then
					stay.waves, stay.seconds = self:stayOf(player, false, round:getElapsed())
				end
			end))
		end
		if survivors.stateChanged then
			serviceTrove:add(survivors.stateChanged:connect(function(player, state)
				if state == STATE.Incapacitated then
					bump(player, "downs", 1)
				end
				if state ~= STATE.Spectating and state ~= STATE.Dead and roundRunning() then
					noteBody(player)
				end
			end))
		end
		--[[ Credit the rescuer, not the person who stood up. Getting your team out of
		     trouble is the cooperative act worth counting. Nothing in here may yield:
		     SurvivorService reads off the row what it was worth, for the stamp. ]]
		if survivors.saved then
			serviceTrove:add(survivors.saved:connect(function(rescuer, rescued, how)
				if how == "Free" then
					if together() then
						bump(rescuer, "frees", 1)
						bump(rescuer, "saves", 1)
						self:broadcast()
					end
					return
				end
				if how == "Ledge" then
					local now = os.clock()
					if now - (lastPull[rescued] or -math.huge) < LEDGE_CREDIT_GAP then
						return
					end
					lastPull[rescued] = now
				end
				bump(rescuer, "revives", 1)
				bump(rescuer, "saves", 1)
				-- Out at once: the stamp says +40 XP, and the bar over it goes by these.
				self:broadcast()
			end))
		end
		if survivors.healedOther then
			serviceTrove:add(survivors.healedOther:connect(function(healer, _patient, amount)
				if together() then
					bump(healer, "healed", amount)
				end
			end))
		end
	end

	--[[ LEAVE MATCH, with the round still going: nothing of it is theirs from here,
	     until they have a body in it again. Picking the mode once more takes the
	     flag off them, but leaving is final for a round (RoundService), and they
	     used to be paid the whole of it for watching the rest from the menu. Heard
	     here rather than read off the body going, because somebody back from a
	     dropped connection and waiting for theirs has none to lose. ]]
	serviceTrove:connect(LeaveMatch.left, function(player: Player)
		if roundRunning() then
			since[known(player)] = nil
			stays[known(player)] = nil
			dirty = true
		end
	end)

	--[[ Shots fired and landed. BallisticsService says how each one it turned
	     into a ray came out; a swing, a rocket still in the air and the four
	     Classic Tools never get that far, so none of them is ever a miss. ]]
	local ballistics = Registry.find("BallisticsService")
	if ballistics and ballistics.resolved then
		serviceTrove:add(ballistics.resolved:connect(function(shooter, hit)
			bump(shooter, "shots", 1)
			if hit then
				bump(shooter, "hits", 1)
			end
		end))
	end

	--[[ Damage dealt, split by whether it landed on the right team. Friendly fire
	     is tracked separately and deliberately: it is the one number on the board
	     that a player would rather nobody saw, which is exactly why showing it
	     changes how carefully people shoot in a doorway. ]]
	if damage and damage.damageDealt then
		serviceTrove:add(damage.damageDealt:connect(function(target, result, ctx)
			local attacker = ctx and ctx.attacker
			if not attacker or not result or result.blocked then
				return
			end
			local dealt = math.floor((result.dealt or 0) + 0.5)
			-- In EVERY MAN FOR THEMSELVES that is the game, and not a column: EveryManService counts who beat whom.
			if ctx.isFriendlyFire and Rivals.isOn() then
				return
			end
			if ctx.isFriendlyFire then
				-- Your own bomb hurts you by the same rule, and is nobody's friendly fire.
				if Players:GetPlayerFromCharacter(target) ~= attacker then
					bump(attacker, "friendlyFire", dealt)
				end
			else
				bump(attacker, "damageDealt", dealt)
				-- Health the target really lost, so emptying a shotgun into a corpse adds nothing.
				local weapon = if typeof(ctx.weaponId) == "string"
					then WeaponConfig.get(ctx.weaponId)
					else nil
				if weapon and weapon.class == "Shotgun" then
					bump(attacker, "shotgunDamage", dealt)
				end
			end
		end))
	end

	--[[
		A snapshot on every phase edge, as well as on the five-second clock.

		The cleared card tallies a player's kills for the wave just beaten by
		subtracting two of these: the first after the wave started, and the one
		that follows its breather. On the clock alone either could be up to five
		seconds stale — a tally short by whatever died in the last seconds of the
		wave, which is when the most does. RoundService fires phaseChanged right
		after it announces the phase, so this reaches every client one remote
		behind the WaveChanged it belongs to.
	]]
	if round and round.phaseChanged then
		serviceTrove:add(round.phaseChanged:connect(function(isBreak)
			broken = isBreak == true
			self:broadcast()
		end))
	end

	if round and round.waveChanged then
		serviceTrove:add(round.waveChanged:connect(function(index)
			waveNow = math.max(math.floor(tonumber(index) or 0), 1)
			fought += 1
			broken = false
			if not survivors or typeof(survivors.getState) ~= "function" then
				return
			end
			for _, player in Players:GetPlayers() do
				if survivors:getState(player) ~= STATE.Spectating then
					noteBody(player)
				end
			end
		end))
	end

	--[[ A live column moves without anything in this file being told, so the
	     board follows the attribute rather than waiting for the next kill. Every
	     purchase and every payout writes it, and an IntValue only replicates when
	     the number actually changes — so this costs a comparison per spend. ]]
	--[[ One connection per player, kept by player so PlayerRemoving can drop
	     it. Adding each to the service-lifetime trove grew it by one entry per
	     join for the life of the server, with a closure holding the Player. ]]
	local wallets: { [Player]: RBXScriptConnection } = {}
	local function watchWallet(player: Player)
		if wallets[player] then
			return
		end
		wallets[player] = player:GetAttributeChangedSignal(Attributes.Player.Dollars):Connect(function()
			pushLeaderboard(player)
		end)
	end
	serviceTrove:add(function()
		for _, connection in wallets do
			connection:Disconnect()
		end
		table.clear(wallets)
	end)

	--[[ Hands somebody back what they had done before their connection dropped, on
	     top of anything they have done since. ]]
	local function giveBack(player: Player)
		local held = away[player.UserId]
		away[player.UserId] = nil
		if not held or not roundRunning() then
			return
		end
		local row = recordFor(player)
		for key, value in held.row do
			-- (The longest of two runs, and never the sum of them.)
			row[key] = if key == "bestRun" then math.max(row[key] or 0, value) else (row[key] or 0) + value
		end
		publishKills(player)
		local guns = weaponKills[player] or {}
		for weaponId, kills in held.weapons or {} do
			guns[weaponId] = (guns[weaponId] or 0) + kills
		end
		weaponKills[player] = guns
		--[[ In it, and never from the start again: an escape without going
		     down and a fastest escape are both about the whole of it. ]]
		since[player] = math.max(waveNow, 2)
		if held.stay then
			-- What they had lived through, and not the time they were gone. Out for the round is out.
			local over = fought + (if broken then 1 else 0)
			stays[player] = if held.stay.seconds
				then held.stay
				else { from = over - held.had[1], at = round:getElapsed() - held.had[2] }
		end
		dirty = true
	end

	serviceTrove:connect(Players.PlayerAdded, function(player)
		recordFor(player)
		publishKills(player)
		giveBack(player)
		pushLeaderboard(player)
		watchWallet(player)
		dirty = true
	end)
	for _, player in Players:GetPlayers() do
		--[[ Anybody already here when this service started. In Studio the local
		     player joins during boot, so without this the first player of every
		     test session has no row until their first kill. ]]
		recordFor(player)
		pushLeaderboard(player)
		watchWallet(player)
	end
	serviceTrove:connect(Players.PlayerRemoving, function(player)
		local wallet = wallets[player]
		if wallet then
			wallet:Disconnect()
			wallets[player] = nil
		end
		if
			since[player]
			and stats[player]
			and waveNow > 0
			and roundRunning()
			and player:GetAttribute(Attributes.Player.LeftMatch) ~= true
		then
			away[player.UserId] = {
				row = stats[player],
				weapons = weaponKills[player],
				stay = stays[player],
				had = { self:stayOf(player, false, round:getElapsed()) },
			}
			--[[ Roblox can add the Player somebody comes back as before it has
			     taken the old one out. Then they are here already. ]]
			for _, other in Players:GetPlayers() do
				if other ~= player and other.UserId == player.UserId then
					giveBack(other)
				end
			end
		end
		stats[player] = nil
		weaponKills[player] = nil
		since[player] = nil
		stays[player] = nil
		lastPull[player] = nil
		runs[player] = nil
	end)

	serviceTrove:connect(RunService.Heartbeat, function(dt)
		if Workspace:GetAttribute(Attributes.Game.Paused) ~= true then
			runClock += dt
		end
		accumulator += dt
		if accumulator < BROADCAST_INTERVAL then
			return
		end
		accumulator = 0
		if dirty then
			self:broadcast()
		end
	end)
end

Registry.register("StatsService", StatsService)

return StatsService
