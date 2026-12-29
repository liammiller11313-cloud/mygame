--!strict
--[[
	Watchbook — what the server has noticed about somebody that no honest player does.

	Whoever notices something writes it here with `note`: that a body was faster than legs are (MoveWatch), that a gun
	fired more often than it can. Nothing here acts on it. Who looks at it decides: the owner, who reads it beside a
	name in WHO IS HERE, and MoveWatch, once it is allowed to put somebody back.

	── WHAT IT IS NOT ──────────────────────────────────────────────────────────
	Proof. A bad connection looks like a cheat for a moment, so an entry says how often and how bad, and one of them
	alone says nothing. It is never shown to anybody but an owner of the game, and no player is told that something
	stands here about them.

	── HOW LONG ────────────────────────────────────────────────────────────────
	For as long as they are on this server, and not a second longer: no name and no UserId is written to any store.
	What goes to the owner's page for the day is only how many people had which entry (`takeDay`).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage:WaitForChild("Shared").Util.Signal)

local Watchbook = {}

--[[ What can be noticed. The key is what is counted and sent; the words for it are the owner's screen's
     (Shared/Config/BouncerConfig). ]]
Watchbook.Kinds = table.freeze({
	Fast = "Fast", -- further than their legs and everything that moves them could take them in that time
	Far = "Far", -- in another place between two looks
	Flung = "Flung", -- the same, but thrown there at a speed of their body's own, which can be somebody else's doing
	Air = "Air", -- in the air and not coming down
	Wall = "Wall", -- on the other side of something nobody walks through
	Shots = "Shots", -- a gun or a blade more often than it can
	Hits = "Hits", -- hits said to have been made that cannot have been
	Reach = "Reach", -- something used from where no arm reaches it, again and again
	Flood = "Flood", -- far more messages than a person's hands make
	Pass = "Pass", -- "bought", and Roblox knows nothing of it a good while later
})

--[[ Two of the same kind sooner than this are one: whoever flies for ten seconds has been noticed five times, not
     two hundred. ]]
Watchbook.Apart = 2

export type Entry = {
	count: number,
	-- The worst of them, as a multiple of what is possible: 3 is three times too fast. 1 where there is no measure.
	worst: number,
	-- os.clock() of the last one.
	last: number,
}

-- (player, kind, how) for every note that counted.
Watchbook.noted = Signal.new()

local pages: { [Player]: { [string]: Entry } } = {}
--[[ For the owner's page: how many people had an entry of a kind and are not taken by `takeDay` yet; and on which day
     who was counted for what today, by account, because somebody who plays for hours, or leaves and comes back twenty
     times, is one person all the same. In this server's memory only, and gone with the day. ]]
local untaken: { [string]: number } = {}
local counted: { [number]: { [string]: boolean } } = {}
local playedOn: { [number]: boolean } = {}
local countedOn = 0
local function newDay()
	local day = math.floor(os.time() / 86400)
	if day ~= countedOn then
		countedOn = day
		table.clear(counted)
		table.clear(playedOn)
	end
end

--[[ One more of `kind` about `player`, `how` times what is possible. True when it was counted: not again within
     `Apart`, not for somebody who has gone, and never for a kind nobody knows. ]]
function Watchbook.note(player: Player, kind: string, how: number?): boolean
	if Watchbook.Kinds[kind] == nil or player.Parent ~= Players then
		return false
	end
	local much = if how and how == how then math.clamp(how, 1, 999) else 1
	local page = pages[player]
	if not page then
		page = {}
		pages[player] = page
	end
	local now = os.clock()
	local entry = page[kind]
	if not entry then
		entry = { count = 0, worst = 1, last = -math.huge }
		page[kind] = entry
	end
	entry.worst = math.max(entry.worst, much)
	if now - entry.last < Watchbook.Apart then
		return false
	end
	entry.count += 1
	entry.last = now

	newDay()
	local had = counted[player.UserId]
	if not had then
		had = {}
		counted[player.UserId] = had
	end
	if not had[kind] then
		had[kind] = true
		untaken[kind] = (untaken[kind] or 0) + 1
	end
	Watchbook.noted:fire(player, kind, much)
	return true
end

-- What stands here about somebody, by kind, as a copy; nil when nothing does.
function Watchbook.of(player: Player): { [string]: Entry }?
	local page = pages[player]
	if not page or next(page) == nil then
		return nil
	end
	local copy: { [string]: Entry } = {}
	for kind, entry in page do
		copy[kind] = table.clone(entry)
	end
	return copy
end

-- How many notes there are about somebody, all kinds together.
function Watchbook.total(player: Player): number
	local sum = 0
	for _, entry in pages[player] or {} do
		sum += entry.count
	end
	return sum
end

--[[ How many people have had an entry of each kind since this was last asked, each of them once a day (the day of
     universal time, as the owner's page has it). Numbers and nothing else: it is all that page may keep. ]]
function Watchbook.takeDay(): { [string]: number }
	local out = untaken
	untaken = {}
	return out
end

--[[ Somebody has been in a round today, noticed or not: what `takeDay` is out of. MoveWatch says it of everybody it
     begins to look at, as often as it likes. ]]
local unplayed = 0
function Watchbook.played(player: Player)
	newDay()
	if not playedOn[player.UserId] and player.Parent == Players then
		playedOn[player.UserId] = true
		unplayed += 1
	end
end

-- How many that were since this was last asked. Whoever plays on two servers in a day is two.
function Watchbook.takePlayed(): number
	local out = unplayed
	unplayed = 0
	return out
end

-- Whoever goes takes their page with them.
function Watchbook.forget(player: Player)
	pages[player] = nil
end

return Watchbook
