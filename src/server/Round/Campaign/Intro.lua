--!nonstrict
--[[
	Intro — the round's side of the film a Campaign round opens with (IntroConfig, THE LAST
	QUIET NIGHT). The film itself is on each player's own screen (the client's
	Effects/IntroController) and nothing of it is here. What is here:

	── WHO SEES IT ─────────────────────────────────────────────────────────────
	Everybody in the round as its prep opens who has not had it on this server. Each gets
	FL_Intro on their Player, and Workspace the time it began (FL_IntroAt), both written
	before the round says it is starting, so a screen knows in the frame its menu goes. By
	UserId, so that dropping out and coming back does not show it twice. Somebody who comes
	in later than that has missed it, and has it with their next Campaign round.
	Somebody in their very first round has it or not by IntroConfig.FirstRound.

	── HOW LONG THE GATE WAITS ─────────────────────────────────────────────────
	The round stands at its READY gate meanwhile, as it would without a film. The gate has a
	cap, which is time to choose in, and nobody can choose under a film: while anybody is
	watching the cap is as much longer as the longest film takes. A screen that is done says
	so (IntroDone: seen, skipped, switched off, or it could not play). With the last of them
	the cap is what it always was, counted from there (`step`, asked by RoundService).

	A screen that never answers is struck off after IntroConfig.Server.Longest, and somebody
	who leaves as they go. The word of somebody who is not watching changes nothing.

	── THE ONE IN THE STREET ───────────────────────────────────────────────────
	The film wants one of the owner's own zombies, and those are on the server, or are put
	together here out of what he supplied. So copies of up to three of them go into
	ReplicatedStorage once, plain bodies with nothing that runs in them, for each screen to
	copy again. His own models are never touched. With none of his there are none, and the
	film makes do.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local IntroConfig = require(Shared.Config.IntroConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)

local FirstRound = require(script.Parent.Parent.FirstRound)

local GA = Attributes.Game
local PA = Attributes.Player

local BODIES = 3

local Intro = {}

-- Who the gate is waiting for because of the film, and how many they are.
local watching: { [Player]: boolean } = {}
local left = 0
-- The last of them has gone since RoundService last asked.
local cleared = false
-- Who has had it on this server.
local seen: { [number]: boolean } = {}
local bodiesOut = false

local function strike(player: Player)
	if player:GetAttribute(PA.Intro) ~= nil then
		player:SetAttribute(PA.Intro, nil)
	end
	if watching[player] then
		watching[player] = nil
		left -= 1
		cleared = cleared or left == 0
	end
end

-- ── the bodies ──────────────────────────────────────────────────────────────

--[[ What a body in a film keeps none of. The factory has taken the scripts out already;
     asked again, because these go to every screen. ]]
local function extra(instance: Instance): boolean
	return instance:IsA("LuaSourceContainer")
		or instance:IsA("Sound")
		or instance:IsA("Light")
		or instance:IsA("ParticleEmitter")
		or instance:IsA("BillboardGui")
		or instance:IsA("ProximityPrompt")
		or instance:IsA("ClickDetector")
		or instance:IsA("BodyMover")
end

local function plain(model: Model)
	for _, piece in model:GetDescendants() do
		if piece.Parent and extra(piece) then
			piece:Destroy()
		end
	end
	local root = RigUtil.getRoot(model)
	local pieces = model:GetDescendants()
	table.insert(pieces, model)
	for _, piece in pieces do
		for _, tag in CollectionService:GetTags(piece) do
			CollectionService:RemoveTag(piece, tag)
		end
		for name in piece:GetAttributes() do
			piece:SetAttribute(name, nil)
		end
		if piece:IsA("BasePart") then
			piece.Anchored = piece == root
			piece.CanCollide = false
			piece.CanQuery = false
			piece.CanTouch = false
		end
	end
end

--[[ Once for each server, and as early as a Campaign round is known to be coming: they
     have to be on every screen by the time the film is built. ]]
function Intro.prepare()
	if bodiesOut or not IntroConfig.Enabled then
		return
	end
	bodiesOut = true
	local factory = Registry.find("PlaceholderFactory")
	if not factory or typeof(factory.suppliedBodies) ~= "function" then
		return
	end
	local ok, bodies = pcall(factory.suppliedBodies, factory, Enums.Infected.Common, BODIES)
	if not ok then
		warn("[Intro] no zombie for the film: " .. tostring(bodies))
		return
	end
	if #bodies == 0 then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = IntroConfig.Bodies
	for index, body in bodies do
		body.Name = "Body" .. index
		local stripped, why = pcall(plain, body)
		if stripped then
			body.Parent = folder
		else
			warn("[Intro] a zombie could not be made ready for the film: " .. tostring(why))
			body:Destroy()
		end
	end
	folder.Parent = ReplicatedStorage
end

-- ── the gate ────────────────────────────────────────────────────────────────

--[[ Whether this round has no film because the only ones who have it still to see are in their first round, and
     IntroConfig.FirstRound gives it to them later. They are not written down as having seen it. ]]
local function goesWithout(roster: { Player }): boolean
	if IntroConfig.FirstRound ~= "Later" then
		return false
	end
	for _, player in roster do
		if not seen[player.UserId] and not FirstRound.isNew(player) then
			return false
		end
	end
	return true
end

--[[ The prep of a Campaign round is opening for `roster`. Returns by how many seconds the
     gate's cap is to be longer: none when nobody here has it still to see. ]]
function Intro.begin(roster: { Player }): number
	Intro.clear()
	-- The test switch's word stays on a player once it is over, and with a new time it would be news again.
	for _, player in Players:GetPlayers() do
		strike(player)
	end
	if not IntroConfig.Enabled then
		return 0
	end
	Intro.prepare()
	if goesWithout(roster) then
		return 0
	end
	for _, player in roster do
		if player.Parent == Players and not seen[player.UserId] and not watching[player] then
			seen[player.UserId] = true
			watching[player] = true
			left += 1
		end
	end
	if left == 0 then
		return 0
	end
	-- The time first: whoever is told they are watching must find it there.
	Workspace:SetAttribute(GA.IntroAt, Workspace:GetServerTimeNow())
	for player in watching do
		player:SetAttribute(PA.Intro, "Round")
	end
	return IntroConfig.Server.Longest
end

-- Whether the round waits for them because of the film: whatever their controls are doing.
function Intro.isWatching(player: Player): boolean
	return watching[player] == true
end

--[[ Asked at every step of the gate. True once, when the last of them is done: the cap runs
     from there. `overdue` says the longest film there can be is over. ]]
function Intro.step(overdue: boolean): boolean
	for player in watching do
		if overdue or player.Parent ~= Players or player:GetAttribute(PA.LeftMatch) == true then
			strike(player)
		end
	end
	local done = cleared
	cleared = false
	if done then
		Workspace:SetAttribute(GA.IntroAt, 0)
	end
	return done
end

-- The gate is gone, or the round. A film still running anywhere ends with it.
function Intro.clear()
	for player in watching do
		strike(player)
	end
	cleared = false
	if (tonumber(Workspace:GetAttribute(GA.IntroAt)) or 0) ~= 0 then
		Workspace:SetAttribute(GA.IntroAt, 0)
	end
end

-- ── the test switch ─────────────────────────────────────────────────────────

--[[ `word` to every screen there is, now, whatever they are doing. Nothing waits for it, and
     it is not counted as seen. Returns who hears it, or nil and why nobody does. ]]
local function tell(word: string): (string?, string?)
	if not IntroConfig.Enabled then
		return nil, "IntroConfig.Enabled is false"
	end
	if left > 0 then
		return nil, string.format("%d player(s) are watching it now, at the start of the round", left)
	end
	local everybody = Players:GetPlayers()
	if #everybody == 0 then
		return nil, "nobody is in the server"
	end
	local names = {}
	for _, player in everybody do
		-- Taken away first, or somebody who never answered the last one would hear nothing new,
		-- and somebody who did would answer the new time with the old word.
		player:SetAttribute(PA.Intro, nil)
		table.insert(names, player.Name)
	end
	Workspace:SetAttribute(GA.IntroAt, Workspace:GetServerTimeNow())
	task.defer(function()
		for _, player in everybody do
			if player.Parent == Players then
				player:SetAttribute(PA.Intro, word)
			end
		end
	end)
	return table.concat(names, ", "), nil
end

local TRYOUTS = { newsreader = "Newsreader", dana = "Dana", advert = "Advert" }

--[[ FL_DebugTest "Voices" and "Voices:Dana": the TV's voices one after another, to choose
     from (the client's Effects/Intro/VoiceTryout). ]]
function Intro.voices(row: string?): (string, string)
	local one = if row and row ~= "" then TRYOUTS[string.lower(row)] else nil
	if row and row ~= "" and not one then
		return "refused", "it is Voices, Voices:Newsreader, Voices:Dana or Voices:Advert"
	end
	local names, why = tell(if one then "Voices:" .. one else "Voices")
	if not names then
		return "refused", why :: string
	end
	-- Heard by then, and gone before the next round's film: a word that is still there would be its answer.
	task.delay(1, function()
		for _, player in Players:GetPlayers() do
			local word = player:GetAttribute(PA.Intro)
			if typeof(word) == "string" and string.find(word, "^Voices") then
				player:SetAttribute(PA.Intro, nil)
			end
		end
	end)
	return "done",
		string.format(
			"the voices for %s on the film's TV, one every nine seconds, for %s; the number is on the screen. "
				.. "The same switch again stops it",
			if one then one else "the newsreader, Dana and the advert",
			names
		)
end

-- FL_DebugTest "Intro": the film. And "Intro:BigSkip": as somebody in their first round has it with that word.
function Intro.show(how: string?): (string, string)
	local big = how ~= nil and string.lower(how) == "bigskip"
	if how and how ~= "" and not big then
		return "refused", "it is Intro, or Intro:BigSkip"
	end
	-- (The bodies first: they have to be on every screen by the time it is built.)
	if IntroConfig.Enabled and left == 0 and #Players:GetPlayers() > 0 then
		Intro.prepare()
	end
	local names, why = tell(if big then "Test:BigSkip" else "Test")
	if not names then
		return "refused", why :: string
	end
	local folder = ReplicatedStorage:FindFirstChild(IntroConfig.Bodies)
	local bodies = if folder then #folder:GetChildren() else 0
	return "done",
		string.format(
			"playing the intro for %s, about %d seconds; %s. A round that is running goes on under it (Calm:on "
				.. "and God:on make that safe). A screen with CAMPAIGN INTRO switched off in SETTINGS plays it too",
			names,
			math.ceil(IntroConfig.Length),
			if bodies > 0
				then string.format("%d of your own zombies are in it", bodies)
				else "none of your own zombies were found, so a plain body stands in the street"
		)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

-- RoundService's start. The one thing a screen ever says about it, and it says it once.
function Intro.start(trove: any)
	trove:connect(Remotes.Event.IntroDone.OnServerEvent, function(player: Player)
		strike(player)
	end)
end

return Intro
