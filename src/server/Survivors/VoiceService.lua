--!nonstrict
--[[
	VoiceService: survivors who speak up by themselves.

	A team that types is a team that is standing still, and nobody opens a message
	wheel with a Hunter on their back. So the survivor says it: "Hunter's got me!",
	"Thanks, Nick!", "One more hit and I'm done." A chip over their head in their
	colour, the caption, and a short click of a radio for whoever is near
	(UI/CalloutController). The words are text: there are no recorded voices.

	The words, how they rank and how long each waits are CalloutConfig.Auto's. What
	is here is when a moment is there, and whose turn it is.

	── TOO MUCH IS WORSE THAN NOTHING ──────────────────────────────────────────
	The moments come fifty times as often as anybody wants to read about them, so
	nearly everything here is a reason to say nothing:

	  * one line at a time, and the higher rank first. A line waits a moment for
	    its turn and is then forgotten: "Hunter!" ten seconds late is a lie;
	  * the same player does not say the same thing again for a minute or two, and
	    nobody does for a good while, and never in the words it was last said in;
	  * nothing while the game itself has a caption up, a story on the radio most
	    of all (RoundService:captionLeft), nor with enough said in the last
	    minute (CalloutConfig.AutoMost). A cry for help is the one thing that waits for neither. It is
	    all of three seconds, and a caption it cuts short comes back after it;
	  * nothing by itself just after somebody used the wheel, which is what they
	    really wanted to say;
	  * the small talk keeps out of a silence the Director asked for.

	── WHO HEARS IT ────────────────────────────────────────────────────────────
	The speaker's own side and nobody else, as with everything off the wheel. In
	Versus a survivor who calls out a special would be finding a player for the
	team, so there it is not done. In EVERY MAN FOR THEMSELVES everybody is an
	enemy, and nobody says a word. Before the first wave and over the escape's film
	it is off as well.

	── HOW IT KNOWS ────────────────────────────────────────────────────────────
	What happens is told to it: SurvivorService's signals, and the Director's howl.
	What simply is so (hurt, out of ammunition, alone) it looks at twice a second,
	and is said once for as long as it lasts. `note` is the one way in for both.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CalloutConfig = require(Shared.Config.CalloutConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local GA = Attributes.Game
local IA = Attributes.Infected
local LA = Attributes.Loadout
local PA = Attributes.Player
local MODES = GameModeConfig.Modes
local SLOT = Enums.Slot
local STATE = Enums.SurvivorState

local STEP = 0.5
local MINUTE = 60
-- Hurt no more once they are this far over the line, so that one claw does not make it news again.
local MENDED = 15
-- How far to either side of where they are facing somebody notices a special: the cosine of it.
local FACING = 0.3
-- A special is looked for at chest height, and from the eyes.
local EYES = Vector3.new(0, 1.5, 0)
-- The cry of somebody who is held comes a frame after the hold, with the name of what it is.
local CRY = 3

type Entry = {
	index: number,
	speaker: Player,
	about: Player?,
	kind: string?,
	at: number,
}

local VoiceService = {}

local serviceTrove = Trove.new()
local random = Random.new()
local accumulator = 0

local indexOf: { [string]: number } = {}
for index, voice in CalloutConfig.Auto do
	indexOf[voice.key] = index
end

local waiting: { Entry } = {}

--[[ When the last line was, when each moment was last said by anybody and by each
     player, which words it had, and when everything in the last minute was. ]]
local lastAt = -math.huge
local teamAt: { [number]: number } = {}
local selfAt: { [Player]: { [number]: number } } = {}
local lastLine: { [number]: number } = {}
local recent: { number } = {}

-- What is so for a player just now and has been said: once is enough, until it is over.
local told: { [Player]: { [string]: boolean } } = {}
-- Who was reloading at the last look.
local loading: { [Player]: boolean } = {}
-- The specials somebody has laid eyes on.
local seen: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- ── who and when ────────────────────────────────────────────────────────────

--[[ Whether anybody says anything at all: a wave or a breather of a round with a team in it. ]]
local function isOn(): boolean
	if
		Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress
		or Workspace:GetAttribute(GA.Mode) == MODES.EveryMan
		or Workspace:GetAttribute(GA.Paused) == true
	then
		return false
	end
	local phase = Workspace:GetAttribute(GA.WavePhase)
	local doing = Workspace:GetAttribute(GA.CampaignState)
	return (phase == "Active" or phase == "Breather") and doing ~= "Cutscene" and doing ~= "Ended"
end

local function stateOf(player: Player): string
	local state = player:GetAttribute(PA.State)
	return if typeof(state) == "string" then state else STATE.Spectating
end

local function isUp(player: Player): boolean
	local state = stateOf(player)
	return state == STATE.Healthy or state == STATE.Hurt
end

local function sameSide(player: Player, other: Player): boolean
	return Workspace:GetAttribute(GA.Mode) ~= MODES.Versus
		or player:GetAttribute(PA.VersusRole) == other:GetAttribute(PA.VersusRole)
end

-- Whether there is somebody in the round for `player` to say it to.
local function hasCompany(player: Player): boolean
	for _, other in Players:GetPlayers() do
		if other ~= player and stateOf(other) ~= STATE.Spectating and sameSide(player, other) then
			return true
		end
	end
	return false
end

--[[ Whether whoever has something to say is still where it was about: a cry from somebody who has
     been got free by now would send the team back to him. ]]
local function stillTrue(entry: Entry): boolean
	local player = entry.speaker
	-- Nor is anybody thanked who has left the game since: his name goes with him, and it read "Thanks, !".
	if player.Parent ~= Players or (entry.about and entry.about.Parent ~= Players) then
		return false
	end
	local key = CalloutConfig.Auto[entry.index].key
	if key == "Pinned" then
		return stateOf(player) == STATE.Pinned
	elseif key == "Fading" then
		local state = stateOf(player)
		return state == STATE.Incapacitated or state == STATE.LedgeHanging
	end
	return isUp(player)
end

-- ── saying it ───────────────────────────────────────────────────────────────

local function hushed(): boolean
	local director = Registry.find("DirectorService")
	return director ~= nil and typeof(director.isHushed) == "function" and director:isHushed() == true
end

local function captionLeft(): number
	local round = Registry.find("RoundService")
	return if round and typeof(round.captionLeft) == "function" then round:captionLeft() else 0
end

local function mayBeSaid(entry: Entry, now: number): boolean
	local voice = CalloutConfig.Auto[entry.index]
	local said = selfAt[entry.speaker]
	if
		now - lastAt < voice.quiet
		or now - (teamAt[entry.index] or -math.huge) < voice.team
		or now - (said and said[entry.index] or -math.huge) < voice.self
	then
		return false
	end
	while recent[1] and now - recent[1] >= MINUTE do
		table.remove(recent, 1)
	end
	if voice.rank >= CRY then
		return true
	end
	local survivors = Registry.find("SurvivorService")
	return #recent < CalloutConfig.AutoMost[voice.rank]
		and captionLeft() <= 0
		and (voice.rank >= 2 or not hushed())
		and (not survivors or survivors:calledAgo(entry.speaker) >= CalloutConfig.AutoAfterWheel)
end

--[[ Which of the ways to say it: any that is true of this special, but not the one
     it was last said in. ]]
local function pickLine(entry: Entry): number
	local voice = CalloutConfig.Auto[entry.index]
	local fits = {}
	for line in voice.lines do
		local only = voice.only and voice.only[line]
		if line ~= lastLine[entry.index] and (not only or only[entry.kind or ""]) then
			table.insert(fits, line)
		end
	end
	return if #fits > 0 then fits[random:NextInteger(1, #fits)] else 1
end

local function speak(entry: Entry, now: number)
	local voice = CalloutConfig.Auto[entry.index]
	local line = pickLine(entry)
	lastAt = now
	teamAt[entry.index] = now
	lastLine[entry.index] = line
	local said = selfAt[entry.speaker] or {}
	selfAt[entry.speaker] = said
	said[entry.index] = now
	local once = told[entry.speaker] or {}
	told[entry.speaker] = once
	once[voice.key] = true
	table.insert(recent, now)
	local survivors = Registry.find("SurvivorService")
	if survivors then
		survivors:callOut(entry.speaker, {
			player = entry.speaker,
			auto = entry.index,
			line = line,
			about = entry.about,
			name = entry.kind,
		})
	end
end

--[[ Forgets what has waited too long, and lets the most important of the rest speak. ]]
local function sayNext(now: number)
	local best: number? = nil
	for index = #waiting, 1, -1 do
		local entry = waiting[index]
		local voice = CalloutConfig.Auto[entry.index]
		if now - entry.at > voice.stale + STEP / 2 or not stillTrue(entry) then
			table.remove(waiting, index)
			if best then
				best -= 1
			end
		elseif mayBeSaid(entry, now) then
			local rival = best and waiting[best]
			-- From the back, so that of two alike the one who has waited longer wins.
			if not rival or voice.rank >= CalloutConfig.Auto[rival.index].rank then
				best = index
			end
		end
	end
	if best then
		speak(table.remove(waiting, best) :: Entry, now)
	end
end

--[[
	Something `player` could say: `key` is the moment, a row of CalloutConfig.Auto. `about`
	is the friend in it and `kind` the special. Whether it is said, and when, is not the
	caller's: this only puts it in the queue. A cry for help is looked at at once.
]]
function VoiceService:note(key: string, player: Player, about: Player?, kind: string?)
	local index = indexOf[key]
	local voice = index and CalloutConfig.Auto[index]
	if not voice or not isOn() or not (voice.alone or hasCompany(player)) then
		return
	end
	local now = os.clock()
	for _, entry in waiting do
		if entry.index == index and entry.speaker == player then
			entry.about, entry.kind, entry.at = about, kind, now
			return
		end
	end
	table.insert(waiting, { index = index, speaker = player, about = about, kind = kind, at = now })
	if voice.rank >= CRY then
		sayNext(now)
	end
end

--[[ Studio's own way to see one (TestSwitches, Voice:<moment>): said now, past every wait, by the
     last player to have come in, so that whoever drives the test sees the chip over somebody else.
     Returns what was said, or nil for no such moment and for nobody to say it. ]]
function VoiceService:debugSay(key: string): string?
	local here = Players:GetPlayers()
	local speaker, about = here[#here], here[1]
	for index, voice in CalloutConfig.Auto do
		if speaker and string.lower(voice.key) == string.lower(key) then
			local entry =
				{ index = index, speaker = speaker, about = about, kind = "Hunter", at = os.clock() }
			speak(entry, os.clock())
			return CalloutConfig.autoText(index, lastLine[index], about, "Hunter")
		end
	end
	return nil
end

-- ── what is so ──────────────────────────────────────────────────────────────

--[[ Something that is so for as long as it is: said once, and again only after it has been over. ]]
local function whileTrue(player: Player, key: string, isSo: boolean)
	local once = told[player]
	if not isSo then
		if once then
			once[key] = nil
		end
	elseif not (once and once[key]) then
		VoiceService:note(key, player)
	end
end

local function rootOf(player: Player): BasePart?
	return player.Character and RigUtil.getRoot(player.Character)
end

-- The nearest friend within reach who has a medkit to spare.
local function medic(player: Player, at: Vector3, everybody: { Player }): Player?
	local best, nearest = nil, CalloutConfig.AutoKitReach
	for _, other in everybody do
		local root = if other ~= player
				and isUp(other)
				and other:GetAttribute(LA.HealthItemId) == Enums.HealthItem.Medkit
			then rootOf(other)
			else nil
		local gap = if root then (root.Position - at).Magnitude else math.huge
		if gap < nearest then
			best, nearest = other, gap
		end
	end
	return best
end

-- Whether the gun in their hands is one that runs out, and has.
local function isDry(player: Player): boolean
	if player:GetAttribute(LA.ActiveSlot) ~= SLOT.Primary then
		return false
	end
	local gun = WeaponConfig.get(Attributes.get(player, LA.PrimaryId, ""))
	return gun ~= nil
		and gun.reserveMax > 0
		and Attributes.get(player, LA.PrimaryAmmo, 0) <= 0
		and Attributes.get(player, LA.PrimaryReserve, 0) <= 0
end

local function lookAtSelf(player: Player, everybody: { Player }, crowd: { Vector3 })
	local root = rootOf(player)
	if not root or not isUp(player) then
		return
	end
	local at = root.Position
	local health = Attributes.get(player, PA.Health, 100) + Attributes.get(player, PA.TempHealth, 0)
	-- One or the other: with it said that they are hurt, asking for a kit as well is nagging.
	local once = told[player]
	if once and (once.Hurt or once.Medkit) then
		if health >= CalloutConfig.AutoHurt + MENDED then
			once.Hurt, once.Medkit = nil, nil
		end
	elseif health < CalloutConfig.AutoHurt then
		local friend = medic(player, at, everybody)
		VoiceService:note(if friend then "Medkit" else "Hurt", player, friend)
	end
	whileTrue(player, "LastLife", Attributes.get(player, PA.IsBlackAndWhite, false) == true)
	whileTrue(player, "Alone", (tonumber(player:GetAttribute(PA.AloneFrom)) or 0) ~= 0)
	whileTrue(player, "Dry", isDry(player))

	local near = 0
	for _, body in crowd do
		if (body - at).Magnitude <= CalloutConfig.AutoCrowdReach then
			near += 1
		end
	end
	if near >= CalloutConfig.AutoCrowd then
		VoiceService:note("Swarm", player)
	end
	local reloading = Attributes.get(player, LA.IsReloading, false) == true
	if reloading and not loading[player] and near >= CalloutConfig.AutoReloadCrowd then
		VoiceService:note("Reload", player)
	end
	loading[player] = reloading
end

--[[ Whoever is nearest to a special nobody has seen yet, of those who are facing it with
     nothing in between. ]]
local function findWitness(at: Vector3, everybody: { Player }, ignore: { Instance }): Player?
	local best, nearest = nil, CalloutConfig.AutoSight
	for _, player in everybody do
		local root = if isUp(player) then rootOf(player) else nil
		local away = if root then at - root.Position else Vector3.zero
		if
			root
			and away.Magnitude < nearest
			and (away.Magnitude < 1 or root.CFrame.LookVector:Dot(away.Unit) >= FACING)
			and RaycastUtil.hasLineOfSight(root.Position + EYES, at, ignore)
		then
			best, nearest = player, away.Magnitude
		end
	end
	return best
end

-- Not in Versus, where the special is a player who may well be hiding.
local function lookForSpecials(bodies: { Model }, everybody: { Player })
	if Workspace:GetAttribute(GA.Mode) == MODES.Versus then
		return
	end
	local ignore: { Instance }? = nil
	for _, body in bodies do
		local kind = body:GetAttribute(IA.Kind)
		if seen[body] or typeof(kind) ~= "string" or not CalloutConfig.AutoNames[kind] then
			continue
		end
		local root = RigUtil.getRoot(body)
		if not root then
			continue
		end
		local through = ignore
		if not through then
			-- Bodies hide nobody: neither the horde's nor a friend's.
			through = { Workspace:FindFirstChild("Infected") :: Instance }
			for _, player in everybody do
				table.insert(through, player.Character :: Model)
			end
			ignore = through
		end
		local witness = findWitness(root.Position, everybody, through)
		if witness then
			seen[body] = true
			VoiceService:note("Special", witness, nil, kind)
		end
	end
end

local function look()
	local survivors, infected = Registry.find("SurvivorService"), Registry.find("InfectedService")
	if not survivors or not infected then
		return
	end
	local everybody = survivors:getAliveSurvivors()
	local bodies: { Model } = infected:getAlive()
	local crowd = {}
	for _, body in bodies do
		local root = if infected:isDormant(body) then nil else RigUtil.getRoot(body)
		if root then
			table.insert(crowd, root.Position)
		end
	end
	for _, player in everybody do
		lookAtSelf(player, everybody, crowd)
	end
	lookForSpecials(bodies, everybody)
end

-- ── what happens ────────────────────────────────────────────────────────────

--[[ The howl, and the wall behind it. Now and then one of the two gets a word, never both. What is
     said at the wall is said when it comes: where nothing follows (`fake`), nobody says a thing. ]]
local function onSurge(_, _, seconds: any, fake: any)
	if not isOn() or random:NextInteger(1, CalloutConfig.AutoSurge) ~= 1 then
		return
	end
	local function anybody(key: string)
		local survivors = Registry.find("SurvivorService")
		local up = {}
		for _, player in if survivors then survivors:getAliveSurvivors() else {} do
			if isUp(player) then
				table.insert(up, player)
			end
		end
		if #up > 0 then
			VoiceService:note(key, up[random:NextInteger(1, #up)])
		end
	end
	if random:NextInteger(1, 2) == 1 then
		anybody("Listen")
	elseif fake ~= true then
		task.delay(tonumber(seconds) or 0, anybody, "Coming")
	end
end

local function forgetAll()
	table.clear(waiting)
	table.clear(teamAt)
	table.clear(selfAt)
	table.clear(recent)
	table.clear(told)
	table.clear(loading)
end

function VoiceService:start()
	local survivors = Registry.find("SurvivorService")
	if survivors then
		serviceTrove:add(survivors.stateChanged:connect(function(player: Player, new: string)
			if new == STATE.Pinned then
				-- What it is that has them is written in the same breath, just after this.
				task.defer(function()
					local kind = player:GetAttribute(PA.PinnedBy)
					self:note("Pinned", player, nil, if typeof(kind) == "string" then kind else nil)
				end)
			end
		end))
		serviceTrove:add(survivors.fading:connect(function(player: Player)
			self:note("Fading", player)
		end))
		serviceTrove:add(survivors.saved:connect(function(rescuer: Player, rescued: Player)
			self:note("Thanks", rescued, rescuer)
		end))
		serviceTrove:add(survivors.healedOther:connect(function(healer: Player, patient: Player)
			self:note("Gift", patient, healer)
		end))
		serviceTrove:add(survivors.gave:connect(function(giver: Player, taker: Player)
			self:note("Gift", taker, giver)
		end))
	end
	local director = Registry.find("DirectorService")
	if director and director.surgeWarned then
		serviceTrove:add(director.surgeWarned:connect(onSurge))
	end
	local round = Registry.find("RoundService")
	if round and round.roundEnded then
		serviceTrove:add(round.roundEnded:connect(forgetAll))
	end
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		selfAt[player], told[player], loading[player] = nil, nil, nil
	end)

	serviceTrove:connect(RunService.Heartbeat, function(delta: number)
		accumulator += delta
		if accumulator < STEP then
			return
		end
		accumulator = 0
		if not isOn() then
			table.clear(waiting)
			return
		end
		look()
		sayNext(os.clock())
	end)
end

function VoiceService:destroy()
	forgetAll()
	serviceTrove:destroy()
end

Registry.register("VoiceService", VoiceService)

return VoiceService
