--!strict
--[[
	NotesService — the papers the team has read this round, kept for all of them.

	A paper on a wall is read once and then it is a walk away. This remembers each
	one from the moment somebody has stood in front of it: what it says, whose find
	it was, and where a Campaign's belongs. Every screen is sent the whole list
	whenever it moves, and so is whoever joins later, so all of them have the same.

	In EVERY MAN FOR THEMSELVES a paper is only for whoever has read it: each player is
	sent their own, and never whose find it was first.

	── IT TELLS NOTHING NEW ────────────────────────────────────────────────────
	keep() is called by the two services that own the papers, PuzzleService and
	the Campaign's TowerPuzzles, after they have settled that the player is standing
	at one and may have it. The words are read off the paper itself (FL_ClueText),
	which is what the page on the wall shows. No client can ask for anything: there
	is no message this listens to.

	── WHEN THEY GO ────────────────────────────────────────────────────────────
	A tower's when its puzzle is solved (drop). All of them when the round is over
	or another begins, which is also the only time a map changes (clear). The round
	state is watched here as well as by the two owners: an old code on somebody's
	screen in the next round would send them to the wrong door.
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

local GA = Attributes.Game
local PZ = Attributes.Puzzle

local serviceTrove = Trove.new()

type Note = {
	key: string,
	headline: string,
	text: string,
	font: string,
	-- A paper that names its own ink, the Backrooms' television and its wall. Nil for the rest.
	ink: Color3?,
	-- Who read it first: whose find it is on every screen, and still is once they have left.
	by: number,
	name: string,
	-- Which light tower it is about, in a Campaign.
	place: number?,
}

export type Origin = {
	headline: string,
	ink: Color3?,
	place: number?,
}

local NotesService = {}

-- Oldest first.
local notes: { Note } = {}
-- Everybody who has stood in front of a paper, by its key and their UserId. Never sent.
local readers: { [string]: { [number]: boolean } } = {}

-- What this one player has read, as their own find.
local function ownNotes(player: Player): { Note }
	local own: { Note } = {}
	for _, note in notes do
		if (readers[note.key] or {})[player.UserId] then
			local copy = table.clone(note)
			copy.by, copy.name = player.UserId, player.DisplayName
			table.insert(own, copy)
		end
	end
	return own
end

local function send(to: Player?)
	if Rivals.isOn() then
		for _, player in if to then { to } else Players:GetPlayers() do
			Remotes.Event.NotesKept:FireClient(player, { notes = ownNotes(player) })
		end
		return
	end
	-- A copy, so that nothing a listener does to it is done to the list.
	local payload = { notes = table.clone(notes) }
	if to then
		Remotes.Event.NotesKept:FireClient(to, payload)
	else
		Remotes.Event.NotesKept:FireAllClients(payload)
	end
end

-- Starting as well: the papers are out from the moment the map is, before the first wave.
local function roundLive(): boolean
	local round = Workspace:GetAttribute(GA.RoundState)
	return round == Enums.RoundState.InProgress or round == Enums.RoundState.Starting
end

--[[
	Keeps what `paper` says, under `key`, as `player`'s find. For the owner of the
	paper to call once the player may read it.

	The same paper again is the same note, and stays whoever read it first's. Its
	words are taken again, though: they are the paper's, and it can be reprinted.
]]
function NotesService:keep(player: Player, key: string, paper: Instance, origin: Origin)
	local text = paper:GetAttribute(PZ.ClueText)
	if typeof(text) ~= "string" or text == "" or not roundLive() then
		return
	end
	for _, note in notes do
		if note.key == key then
			local new = not readers[key][player.UserId]
			readers[key][player.UserId] = true
			if note.text ~= text then
				note.text = text
				send()
			elseif new and Rivals.isOn() then
				send(player)
			end
			return
		end
	end
	table.insert(notes, {
		key = key,
		headline = origin.headline,
		text = text,
		font = tostring(paper:GetAttribute(PZ.ClueFont) or ""),
		ink = origin.ink,
		by = player.UserId,
		name = player.DisplayName,
		place = origin.place,
	})
	readers[key] = { [player.UserId] = true }
	send()
end

-- One that is no use any more: a light tower's, once its puzzle is solved.
function NotesService:drop(key: string)
	for index, note in notes do
		if note.key == key then
			table.remove(notes, index)
			readers[key] = nil
			send()
			return
		end
	end
end

function NotesService:clear()
	if #notes > 0 then
		table.clear(notes)
		table.clear(readers)
		send()
	end
end

function NotesService:count(): number
	return #notes
end

function NotesService:start()
	serviceTrove:connect(Players.PlayerAdded, function(player: Player)
		-- An empty list is what a client starts with.
		if #notes > 0 then
			send(player)
		end
	end)
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		-- On its way from the first wave to the last it does not move. Any other change is an end or a beginning.
		if Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress then
			self:clear()
		end
	end)
end

function NotesService:destroy()
	serviceTrove:destroy()
	table.clear(notes)
end

Registry.register("NotesService", NotesService)

return NotesService
