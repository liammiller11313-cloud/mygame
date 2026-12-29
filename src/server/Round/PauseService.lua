--!nonstrict
--[[
	PauseService — the one case where pausing a Roblox game is honest.

	── THE ARGUMENT ─────────────────────────────────────────────────────────────
	PauseController has said for a long time that nothing is actually paused, and
	it was right to: "Roblox has no pause in a multiplayer game and pretending
	otherwise would be a lie told to one player while three others fight." That
	is still true and this does not change it.

	What it changes is the case the sentence quietly assumed. Classic allows solo
	— GameModeConfig.MinPlayersToStart is 1, and the Director scales down for it
	— so a player can be the only person in the server, and a pause told to
	nobody is not a lie. So: alone, the game genuinely stops. In company, the
	menu keeps saying the round is still running, because it is.

	The check is on the SERVER and on who is here at the moment of asking, not on
	anything the client believes about itself. Somebody whose game is still
	loading is not here yet: there is nobody at those controls to lie to.

	── WHAT ACTUALLY STOPS ──────────────────────────────────────────────────────
	  * The horde. InfectedService's loop stops, which also stops burning — a
	    player who paused while on fire should not come back to a corpse.
	  * The Director. Its clock freezes, so it resumes into the decision it was
	    about to make rather than into a backlog of them.
	  * The round. RoundService holds the schedule still using the same
	    push-startedAt-forward trick the ready gate has used since before this
	    existed, so no wave boundary, boss release or round end moves closer.
	  * What a survivor has running: a turret, a shield, a walrus, a strike and
	    the cold keep the time they had (each module's `waited`), a pipe bomb its
	    fuse, a fire and a drum's puddle theirs, and pills what they have lent.

	── WHAT DOES NOT ────────────────────────────────────────────────────────────
	Ability cooldowns keep running, and a heal that was begun. They are between
	a player and themselves, this is only ever reachable when that player is the
	only one here, and the exploit — pausing to skip a cooldown — is cheating at
	solitaire. Freezing them would mean a second clock in six more services for
	no gain anybody can feel.

	Physics keeps running too. A body mid-fall keeps falling. Anchoring the
	character on a pause and unanchoring it after is a good way to drop somebody
	through the floor, and the horde being frozen is what the pause was for.

	── IT ENDS ITSELF ───────────────────────────────────────────────────────────
	A second player lifts the pause as their game finishes loading, because from
	that moment the honest answer changed. It used to be as they connected, which
	on a tablet is up to forty seconds earlier, and the second player is mostly
	the friend the pause was for: their connection had dropped, the one left
	behind paused to wait for them, and was killed behind an open menu while the
	other still looked at a loading screen. So does the pauser leaving, the round
	ending, and the pauser dying — the last one only matters in Versus, where
	somebody else can still be playing.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)

local GateRules = require(script.Parent.Parent.Security.GateRules)
local LeaveMatch = require(script.Parent.LeaveMatch)

local GA = Attributes.Game

local PauseService = {}

local serviceTrove = Trove.new()

--[[ Who asked for the pause that is currently on, or nil. Held so it can be
     lifted when that specific player leaves or the round ends under them, and
     so a second player's request cannot toggle somebody else's pause. ]]
local owner: Player? = nil

-- For how many seconds without a rest whoever has the pause has asked for something in the round, and when last.
local acts, actedAt = 0, 0

--[[
	The floor between one player's requests FOR a pause. A release is not held
	to it and does not count against it: see onRequest.

	A pause is three service calls and an attribute write, and a client that
	sends the toggle every frame would have the horde stopping and starting at
	frame rate. Small, because the legitimate use — opening and closing the menu
	to check something — is genuinely fast.
]]
local TOGGLE_INTERVAL = 0.2
-- When each player last asked for a pause. Releases are never written here.
local lastToggle: { [Player]: number } = {}

--[[ Whose game has finished loading, by their own client's word (onClientBooted),
     or LOADING_LIMIT seconds after they connected without one: a client that
     never says so must not let somebody else hold the round still for good.
     A tablet takes ten to forty seconds. Weak-keyed: that word can come after
     the player has gone. ]]
local LOADING_LIMIT = 45
local loaded: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function isPaused(): boolean
	return Workspace:GetAttribute(GA.Paused) == true
end

--[[ Every service that has to stand still, told in one place. Registry.find
     rather than get: a pause is a convenience, and it must not be able to take
     the server down because a module list changed underneath it. ]]
local function apply(paused: boolean)
	Workspace:SetAttribute(GA.Paused, paused)

	local infected = Registry.find("InfectedService")
	if infected and typeof(infected.setPaused) == "function" then
		infected:setPaused(paused)
	end

	local director = Registry.find("DirectorService")
	if director and typeof(director.setPaused) == "function" then
		director:setPaused(paused)
	end

	local round = Registry.find("RoundService")
	if round and typeof(round.setClockPaused) == "function" then
		round:setClockPaused(paused)
	end
end

--[[ Ends a pause however it ended: released, walked away from, joined into, or
     outlived by its round. Safe to call when nothing is paused. ]]
local function release()
	if not isPaused() and owner == nil then
		return
	end
	owner = nil
	apply(false)
end

--[[
	Whether this player may stop the world right now.

	Alone is the whole rule, and it is counted here rather than trusted from the
	client: nobody else whose game has loaded. The round check is the other half:
	pausing the lobby would freeze the Director for a server nobody is playing in,
	and the menu is already a pause in every sense that matters when no round is
	running.
]]
local function mayPause(player: Player): boolean
	-- Nor somebody who has walked out of the match: there is nothing of theirs in it to hold still.
	if player:GetAttribute(Attributes.Player.LeftMatch) == true then
		return false
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and loaded[other] then
			return false
		end
	end
	--[[ Nor in EVERY MAN FOR THEMSELVES. Alone on the server there means that the others have
	     lost their connection and have less than a minute to come back; a pause would hold
	     their round, and the light, for as long as one player liked. ]]
	if Rivals.isOn() then
		return false
	end
	--[[ Never in Campaign's escape cutscene: it is thirty seconds of film on
	     the server's clock that ends the round, and there is nothing in it to
	     stop for. isCutscene is false in every other mode. ]]
	local campaign = Registry.find("CampaignService")
	if campaign and typeof(campaign.isCutscene) == "function" then
		local ok, cutscene = pcall(campaign.isCutscene, campaign)
		if ok and cutscene == true then
			return false
		end
	end
	local round = Registry.find("RoundService")
	if round == nil or not round:isRunning() then
		return false
	end
	--[[ Nor while the round holds still for it. RoundService stamps the hold
	     before CampaignService has the film running and keeps it until the
	     round ends, and _step steps no pause during it, so one granted there
	     would freeze CampaignService's clock until the watchdog ended the
	     round. The stamp is only ever set in Campaign. ]]
	if typeof(round.isCampaignCutscene) == "function" then
		local ok, holding = pcall(round.isCampaignCutscene, round)
		if ok and holding == true then
			return false
		end
	end
	return true
end

local function onRequest(player: Player, wanted: any)
	if typeof(wanted) ~= "boolean" then
		return
	end

	--[[
		A release is honoured whenever it arrives. It is never held to
		TOGGLE_INTERVAL, and it is not stamped as a request, so it never makes
		the next ask for a pause wait either.

		It used to be counted like any other request, which dropped exactly the
		one that mattered: opening the menu and shutting it again inside 0.2 s
		sends true and then false, the false was dropped, and a solo round stayed
		frozen with the menu shut and nothing left to lift it.

		Always safe to honour, because of all it can do:
		  * It only lifts. The most a release can do is put the round back the
		    way every Roblox server runs anyway, horde and Director and clock
		    moving, which is where a second player loading in, the pauser
		    leaving and the round ending all put it too.
		  * Only the owner's does anything. Anybody else's is the no-op below, so
		    nobody can lift a pause they do not hold.
		  * It cannot be turned into the churn the interval is there for. A
		    release only does work while its sender holds a pause, holding one
		    takes a grant, and grants are still held to TOGGLE_INTERVAL: the
		    horde stops and starts at most once per interval whatever a client
		    sends. A release with no pause behind it costs one comparison.
	]]
	if not wanted then
		--[[ Only the player who paused can unpause, and anybody at all can fail
		     to: a release from someone who does not hold the pause is a no-op
		     rather than a refusal, because the honest answer to "unpause" from a
		     player who is not paused is that they are already not paused. ]]
		if owner == player then
			release()
		end
		return
	end

	local now = os.clock()
	if now - (lastToggle[player] or 0) < TOGGLE_INTERVAL then
		return
	end
	lastToggle[player] = now

	if isPaused() or not mayPause(player) then
		return
	end

	owner = player
	acts = 0
	apply(true)
end

function PauseService:isPaused(): boolean
	return isPaused()
end

--[[ Whether what somebody asks for in the round is not to be done, because the round stands still (Security/Habits.paused).

     A pause is a menu, and the menu takes the controls away (UI/PauseController), so nobody who plays by it asks for
     anything but the odd shot that crossed the pause on its way. That one is not done, and nothing else happens. Going on
     and on is somebody who plays, and there is only one honest way to that: a pause that has stuck. So it ends. ]]
function PauseService:refuses(player: Player): boolean
	if not isPaused() then
		acts = 0
		return false
	end
	if player ~= owner then
		return true
	end
	local now = os.clock()
	if now - actedAt >= GateRules.Paused.Rest then
		acts = 0 -- one now and then is nobody who goes on, however long the pause is
	end
	if now - actedAt >= 1 then
		actedAt = now
		acts += 1
	end
	if acts > GateRules.Paused.Acts then
		release()
		return false
	end
	return true
end

--[[ For anything that needs to stop a pause it did not start — a mode change, a
     teleport, a test. ]]
function PauseService:release()
	release()
end

--[[ The bootstrap's word that this player's client has booted, the same one
     matchmaking lets people into a running round on. They can see the round
     from here on, so nobody else may be holding it still. ]]
function PauseService:onClientBooted(player: Player)
	loaded[player] = true
	if owner ~= nil and owner ~= player then
		release()
	end
end

function PauseService:init()
	--[[ Cleared on boot rather than assumed. The attribute lives on Workspace and
	     Workspace survives a script error and a soft restart in Studio, so a
	     server that went down mid-pause would otherwise come back up with a
	     frozen horde and nothing holding the flag. ]]
	Workspace:SetAttribute(GA.Paused, false)
end

function PauseService:start()
	serviceTrove:connect(Remotes.Event.SetPause.OnServerEvent, onRequest)

	--[[ Whoever leaves the match takes their pause with them. The game's own menu says that it
	     is over (PauseController), but that is a client's word: without it the round stood still
	     with nobody in it, and a round that stands still never looks whether it is lost. ]]
	serviceTrove:connect(LeaveMatch.left, function(player: Player)
		if owner == player then
			release()
		end
	end)

	--[[ A second player ends it on the spot. This is the whole safety story for the
	     feature: the only condition that makes a pause honest is being alone, and
	     the moment that stops being true the pause has to stop with it. That is
	     as their game comes up (onClientBooted), or here for one that never says
	     that it has. ]]
	local function expect(player: Player)
		task.delay(LOADING_LIMIT, function()
			if player.Parent == Players then
				self:onClientBooted(player)
			end
		end)
	end
	serviceTrove:connect(Players.PlayerAdded, expect)
	for _, player in Players:GetPlayers() do
		expect(player)
	end

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		lastToggle[player] = nil
		loaded[player] = nil
		if owner == player then
			release()
		end
	end)

	--[[ And a round that ends under a pause takes it with it. Nothing else would
	     lift it: the pauser is looking at a menu, and a scoreboard behind a
	     frozen Director is a server that never starts another round. ]]
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		local round = Workspace:GetAttribute(GA.RoundState)
		if round ~= Enums.RoundState.InProgress and round ~= Enums.RoundState.Starting then
			release()
		end
	end)
end

function PauseService:destroy()
	serviceTrove:destroy()
	release()
	table.clear(lastToggle)
end

Registry.register("PauseService", PauseService)

return PauseService
