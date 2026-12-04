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
	  are free. A kill and a release of the SAME kind, inside
	  Lifeline.SaveWindow and near each other, are one event: you shot it off
	  them.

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
	  * A kill only answers a release near it (SAVE_RADIUS). A special that
	    pins rides its victim, so a Hunter you killed across the room in the
	    half second a teammate was shoved free of another is not the one that
	    let them go. The Tongue holds from range and is matched on time alone
	    (REACH). The kill feed says nothing about where, so the pinned side
	    cannot ask this at all: there, a shove and somebody else's kill of the
	    same kind inside the window still read as a save.
	  * A pin that ends because the teammate went DOWN was not a save. The
	    controller only writes down a release that leaves them standing, and
	    `forget` takes back one it wrote a moment before they fell.
	  * On the pinned side, two different teammates killing the same kind
	    inside one window is a question this cannot answer, so it answers
	    nothing. The second row can still be on its way when the first lands,
	    so the pinned side answers only once the window has closed, half a
	    second after the release (`due`).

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
local Enums = require(Shared.Enums)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local UITheme = require(Shared.Config.UITheme)

local LIFE = UITheme.Lifeline

--[[ How many of each half are kept. The window is half a second, and eight
     specials of one kind dying inside half a second is more than any wave
     spawns; past that the oldest is written over, which can only ever cost a
     stamp, never invent one. ]]
local LOG_SIZE = 8

--[[
	How far from a teammate's head one of my kills can land and still be the
	kill that let them go.

	A special that pins rides its victim (all but the Tongue; see REACH). The
	furthest any of them sits is a Charger: it carries somebody 3.4 studs ahead
	of its root and pummels them 3 ahead of it, and at its 1.25 scale a hit can
	land 3.75 studs from that root, on a limb or where a blast's falloff puts
	it. With the head 2 studs above the victim's own root that is about nine
	studs; a Hunter's or a Jockey's kill lands inside seven. Twelve leaves three
	for a body still moving when it was hit. A carry covers 44 studs a second,
	so a kill in the middle of one can still fall outside: no stamp, which is
	the failure this is built to have.
]]
local SAVE_RADIUS = 12

-- One half of a save: a kill, a release, or a row of the kill feed.
type Fact = {
	kind: string,
	at: number,
	who: Player?,
	position: Vector3?,
	live: boolean,
	-- My own releases only: a second, different teammate's kill has claimed it too.
	contested: boolean,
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

--[[ Each special's SAVE_RADIUS. The Tongue has none: it holds from the far end
     of its tongue, catching somebody up to 165 studs off and reeling them in,
     so where it died says nothing about whom it held. Its kills are matched
     on time alone, as every kill was before the radius. ]]
local REACH: { [string]: number } = {}

for id, definition in InfectedConfig.Definitions do
	if definition.isSpecial == true and definition.isBoss ~= true then
		SPECIAL[id] = true
		REACH[id] = if id == Enums.Infected.Tongue then math.huge else SAVE_RADIUS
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
			contested = false,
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

--[[ When the next of my own releases has its window close and is owed an
     answer; math.huge while none is waiting, so `due` costs one comparison a
     frame for the whole of most rounds. ]]
local settleAt = math.huge

local function write(log: Log, kind: string, at: number, who: Player?, position: Vector3?)
	log.cursor = log.cursor % LOG_SIZE + 1
	local fact = log.facts[log.cursor]
	fact.kind = kind
	fact.at = at
	fact.who = who
	fact.position = position
	fact.live = true
	fact.contested = false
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

--[[ Whether a kill at `a` can be the one that let go of somebody at `b`:
     inside its kind's REACH. A half with no place rules nothing out, for the
     same reason it still counts in `gap`. ]]
local function within(kind: string, a: Vector3?, b: Vector3?): boolean
	if a and b then
		return (a - b).Magnitude <= REACH[kind]
	end
	return true
end

-- ── the shooter's side ──────────────────────────────────────────────────────

--[[
	A kill of mine. Returns the teammate it freed, or nil.

	When releases of that kind are already waiting inside SAVE_RADIUS of it,
	the teammate nearest the kill is the one it freed (Lifeline's spec: "if
	several teammates match, take the one nearest the kill"), and that release
	is used up. When none is, the kill is written down for a release that has
	not arrived yet — in which case the release, when it lands, is matched to
	it on arrival.
]]
function LifelineSaves.killed(kind: string, now: number, position: Vector3?): Player?
	if not SPECIAL[kind] then
		return nil
	end
	local best: Fact? = nil
	local bestGap = math.huge
	for _, fact in releases.facts do
		if fresh(fact, kind, now) and within(kind, fact.position, position) then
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
	mine inside SAVE_RADIUS of them is waiting for it — the one nearest where
	they are, if there are several — which is then used up. Otherwise the
	release is written down for a kill that has not arrived yet, and false.
]]
function LifelineSaves.released(kind: string, who: Player, now: number, position: Vector3?): boolean
	if not SPECIAL[kind] then
		return false
	end
	local best: Fact? = nil
	local bestGap = math.huge
	for _, fact in kills.facts do
		if fresh(fact, kind, now) and within(kind, fact.position, position) then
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

--[[ A teammate's kill put to one of my releases: the first killer is its
     answer, and a second, different one makes it a question with none. ]]
local function claim(release: Fact, who: Player?)
	if release.who == nil then
		release.who = who
	elseif release.who ~= who then
		release.contested = true
	end
end

--[[
	My own pin ended with me standing. Says nothing yet.

	The answer is the one teammate whose kill of that kind lands inside the
	window either side of this release. The rows already in are claimed and
	used up now, fedKill claims the ones still on their way, and `due` gives
	the answer once the window has closed. Waiting is the only way to keep
	the promise above: when the first row lands, a second teammate's can still
	be in flight, and a stamp that has been shown cannot be taken back.
]]
function LifelineSaves.freed(kind: string, now: number)
	if not SPECIAL[kind] then
		return
	end
	write(freedSelf, kind, now, nil, nil)
	local release = freedSelf.facts[freedSelf.cursor]
	for _, fact in feed.facts do
		if fresh(fact, kind, now) then
			fact.live = false
			claim(release, fact.who)
		end
	end
	settleAt = math.min(settleAt, now + LIFE.SaveWindow)
end

--[[ A teammate's kill of `kind`, off the kill feed. Claims my own release of
     that kind if one is waiting inside the window; otherwise the row is
     written down for a release still on its way. Says nothing itself. ]]
function LifelineSaves.fedKill(kind: string, who: Player, now: number)
	if not SPECIAL[kind] then
		return
	end
	for _, fact in freedSelf.facts do
		if fresh(fact, kind, now) then
			claim(fact, who)
			return
		end
	end
	write(feed, kind, now, who, nil)
end

--[[
	The pinned side's answer, for a release of mine whose window has closed:
	the one teammate who killed that kind inside it, or nil, for nobody and
	for two. One release a call; another that closed on the same frame is
	answered on the next.

	Asked every frame by the controller. Until a release of mine is waiting
	that is one comparison.
]]
function LifelineSaves.due(now: number): Player?
	if now <= settleAt then
		return nil
	end
	settleAt = math.huge
	local answer: Player? = nil
	local answered = false
	for _, fact in freedSelf.facts do
		if fact.live then
			local closes = fact.at + LIFE.SaveWindow
			if now > closes and not answered then
				answered = true
				fact.live = false
				if not fact.contested then
					answer = fact.who
				end
			else
				settleAt = math.min(settleAt, closes)
			end
		end
	end
	return answer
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
	settleAt = math.huge
end

return LifelineSaves
