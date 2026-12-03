--!strict
--[[
	LifelineSaves — who pulled a special off whom, put together from facts the
	server already sends. Asked by LifelineController; owns no Instance, no
	loop and no clock of its own.

	── WHY A PIN SAVE IS WORKED OUT HERE ───────────────────────────────────────
	A revive and a defib are credited by the server itself: SurvivorService knows
	whose hands were on the body and says so in Remotes.Rescued. A pin is
	different. It ends because the special holding somebody died, and the two
	halves of that fact live in two services that never meet — DamageService
	knows who killed the special but not whom it was holding, and
	SurvivorService knows whom it was holding but not why it let go. Rather than
	teach the two about each other for the sake of one stamp, the client puts
	together two halves it is already being sent:

	  THE SHOOTER'S SIDE. Every kill you make comes back to you as HitConfirmed,
	  with the kind of thing that died and where. Every teammate's pin is
	  Attributes.Player.PinnedBy, which goes from the kind to "" the moment they
	  are free. A kill and a release of the SAME kind inside Lifeline.SaveWindow
	  are one event: you shot it off them.

	  THE PINNED SIDE. Your own PinnedBy clearing, and a KillFeed row inside the
	  window in which a teammate killed that kind — specials are announced to
	  everybody, so the row says who did it.

	── EITHER ORDER ────────────────────────────────────────────────────────────
	The server lets go of the pin inside the special's death, before it sends
	the HitConfirmed for the shot that caused it — but an attribute and a remote
	are two different streams, and which one a client hears first is not
	promised. So neither half waits for the other. Whichever arrives first is
	written down, and the second finds it. Nothing is predicted, and nothing is
	said until both halves are in.

	── NEVER A WRONG STAMP ─────────────────────────────────────────────────────
	No match is no stamp, and that is the failure this is built to have.

	  * A shove frees a teammate with no kill behind it, so it credits nobody.
	  * A pin that ends because the teammate went DOWN was not a save. The
	    controller only writes down a release that leaves them standing, and
	    `forget` takes back one it wrote a moment before they fell.
	  * On the pinned side, two different teammates killing the same kind
	    inside one window is a question this cannot answer, so it answers
	    nothing.

	Each half is used up by the match it makes: one kill frees one teammate,
	and one release is credited to one shooter.

	── WHAT IT REMEMBERS ───────────────────────────────────────────────────────
	Four short logs of LOG_SIZE entries each, allocated here once and written
	over in a ring. Only specials are ever written down: a Common cannot pin
	anybody and dies three hundred times a round, and letting those in would
	only push the one Hunter that mattered out of the log.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InfectedConfig = require(Shared.Config.InfectedConfig)
local UITheme = require(Shared.Config.UITheme)

local LIFE = UITheme.Lifeline

--[[ How many of each half are kept. The window is half a second, and eight
     specials of one kind dying inside half a second is more than any wave
     spawns; past that the oldest is written over, which can only ever cost a
     stamp, never invent one. ]]
local LOG_SIZE = 8

-- One half of a save: a kill, a release, or a row of the kill feed.
type Fact = {
	kind: string,
	at: number,
	who: Player?,
	position: Vector3?,
	live: boolean,
}

type Log = {
	facts: { Fact },
	cursor: number,
}

local LifelineSaves = {}

--[[ The kinds worth writing down: the specials, which are the only things in
     the roster that pin. Bosses are left out — a Tank throws people, it does
     not hold them — and so is the horde. ]]
local SPECIAL: { [string]: boolean } = {}

--[[ What the kill feed calls each special, mapped back to its kind. The feed
     names a body by its display name with its elite tier's prefix in front
     when it has one ("Apex Hunter"), so both spellings of every special are
     listed. A lookup rather than a suffix match, so a survivor whose name
     happens to end in "Hunter" can never be read as one. ]]
local KIND_BY_NAME: { [string]: string } = {}

for id, definition in InfectedConfig.Definitions do
	if definition.isSpecial == true and definition.isBoss ~= true then
		SPECIAL[id] = true
		local name = definition.displayName
		KIND_BY_NAME[name] = id
		for _, tier in InfectedConfig.EliteTiers do
			KIND_BY_NAME[tier.titlePrefix .. " " .. name] = id
		end
	end
end

local function newLog(): Log
	local facts: { Fact } = {}
	for index = 1, LOG_SIZE do
		facts[index] = {
			kind = "",
			at = -math.huge,
			who = nil,
			position = nil,
			live = false,
		}
	end
	return { facts = facts, cursor = 0 }
end

-- The shooter's side: my kills, and my teammates' releases.
local kills = newLog()
local releases = newLog()
-- The pinned side: my own releases, and my teammates' kills off the feed.
local freedSelf = newLog()
local feed = newLog()

local function write(log: Log, kind: string, at: number, who: Player?, position: Vector3?)
	log.cursor = log.cursor % LOG_SIZE + 1
	local fact = log.facts[log.cursor]
	fact.kind = kind
	fact.at = at
	fact.who = who
	fact.position = position
	fact.live = true
end

--[[ A half still waiting for its other half: not used up, the same kind, and
     inside the window. The window is measured both ways round, because the
     half being matched against may be the newer one or the older one. ]]
local function fresh(fact: Fact, kind: string, now: number): boolean
	return fact.live and fact.kind == kind and math.abs(now - fact.at) <= LIFE.SaveWindow
end

--[[ How far apart two places are, or as far as can be when either is not
     known — a kill by fire or blast may arrive with no position, and it still
     counts; it simply loses a tie to one that has one. ]]
local function gap(a: Vector3?, b: Vector3?): number
	if a and b then
		return (a - b).Magnitude
	end
	return math.huge
end

-- ── the shooter's side ──────────────────────────────────────────────────────

--[[
	A kill of mine. Returns the teammate it freed, or nil.

	When releases of that kind are already waiting, the teammate nearest the
	kill is the one it freed (Lifeline's spec: "if several teammates match,
	take the one nearest the kill"), and that release is used up. When none
	is, the kill is written down for a release that has not arrived yet — in
	which case the release, when it lands, is matched to it on arrival.
]]
function LifelineSaves.killed(kind: string, now: number, position: Vector3?): Player?
	if not SPECIAL[kind] then
		return nil
	end
	local best: Fact? = nil
	local bestGap = math.huge
	for _, fact in releases.facts do
		if fresh(fact, kind, now) then
			local distance = gap(fact.position, position)
			if best == nil or distance < bestGap then
				best = fact
				bestGap = distance
			end
		end
	end
	if best then
		best.live = false
		return best.who
	end
	write(kills, kind, now, nil, position)
	return nil
end

--[[
	A teammate released from `kind` and still standing. True when a kill of
	mine is waiting for it — the one nearest where they are, if there are
	several — which is then used up. Otherwise the release is written down for
	a kill that has not arrived yet, and false.
]]
function LifelineSaves.released(kind: string, who: Player, now: number, position: Vector3?): boolean
	if not SPECIAL[kind] then
		return false
	end
	local best: Fact? = nil
	local bestGap = math.huge
	for _, fact in kills.facts do
		if fresh(fact, kind, now) then
			local distance = gap(fact.position, position)
			if best == nil or distance < bestGap then
				best = fact
				bestGap = distance
			end
		end
	end
	if best then
		best.live = false
		return true
	end
	write(releases, kind, now, who, position)
	return false
end

--[[ Takes back any release of `who`'s still waiting. For a teammate who was
     let go and then went down or died a moment later: whatever freed them did
     not save them, so a kill arriving after this must not say it did. ]]
function LifelineSaves.forget(who: Player)
	for _, fact in releases.facts do
		if fact.live and fact.who == who then
			fact.live = false
		end
	end
end

-- ── the pinned side ─────────────────────────────────────────────────────────

--[[
	My own pin ended with me standing. Returns the teammate whose kill of that
	kind is waiting inside the window, or nil.

	Exactly one teammate, or nobody: two different teammates' kills of the same
	kind inside one window cannot be told apart, so both are used up and
	nothing is said. With no kill waiting at all, the release is written down
	for a feed row still on its way.
]]
function LifelineSaves.freed(kind: string, now: number): Player?
	if not SPECIAL[kind] then
		return nil
	end
	local killer: Player? = nil
	local ambiguous = false
	local found = false
	for _, fact in feed.facts do
		if fresh(fact, kind, now) then
			if not found then
				killer = fact.who
				found = true
			elseif fact.who ~= killer then
				ambiguous = true
			end
			fact.live = false
		end
	end
	if not found then
		write(freedSelf, kind, now, nil, nil)
		return nil
	end
	if ambiguous then
		return nil
	end
	return killer
end

--[[ A teammate's kill of `kind`, off the kill feed. True when my own release
     of that kind is waiting inside the window, which is then used up — the
     stamp names `who`. Otherwise the row is written down for a release still
     on its way. ]]
function LifelineSaves.fedKill(kind: string, who: Player, now: number): boolean
	if not SPECIAL[kind] then
		return false
	end
	for _, fact in freedSelf.facts do
		if fresh(fact, kind, now) then
			fact.live = false
			return true
		end
	end
	write(feed, kind, now, who, nil)
	return false
end

-- ── helpers for the controller ──────────────────────────────────────────────

--[[ The kind a kill-feed victim name means, or nil for anything that is not a
     special — a Common's row, a boss's, a survivor's death. ]]
function LifelineSaves.kindNamed(victim: string): string?
	return KIND_BY_NAME[victim]
end

--[[ Forgets every half that is waiting. For a round ending: nothing from this
     one can be the other half of anything in the next. ]]
function LifelineSaves.clear()
	for _, log in { kills, releases, freedSelf, feed } do
		for _, fact in log.facts do
			fact.live = false
			fact.who = nil
			fact.position = nil
		end
	end
end

return LifelineSaves
