--!strict
--[[
	Stage — WHEN a transient moment may take a band of the screen.

	The motion pass puts more things in the middle of the screen than this game
	has ever had there at once: the wave posters and the cleared card, the Last
	Light lockup, the boss card, the countdown. Each is owned by a different
	controller, built by a different lane of work, and fired by a different
	remote — and none of them can see the others. Left alone they draw over each
	other, and on a phone they already did: the wave poster at 0.30 of a 520-pixel
	screen lands squarely on the boss bar, the objective and the event strip.

	So they ask. A controller with a moment to show requests a ticket for a LANE
	and a length of time, polls the ticket from the frame loop it already has,
	and shows its moment only while the answer is "go". TopStack still decides
	WHERE things go; this decides WHEN.

	── LANES ───────────────────────────────────────────────────────────────────
	Two. "Focus" is the band at 0.30 of the height: posters, the cleared card, the
	lockup, the countdown, the IN THE LIGHT box. "Top" is the TopStack strip the
	boss card claims. Below UITheme.Moment.CompactHeight (620 reference pixels)
	those are physically the same pixels, so there Top IS Focus — every ticket,
	occupant and question about Top is answered as if it had said Focus — which
	is what stops the poster and the card overlapping on a phone.

	── THE RULES ───────────────────────────────────────────────────────────────
	  * A request with `cut` goes at once unless something of equal or higher
	    priority is already going on its lane. When it goes, every lower-priority
	    ticket on its lane, and every ticket whose `waitFor` names its lane, is
	    CUT. The owner of a cut moment fades it out within Motion.FastOut and
	    releases it.
	  * Without `cut`, a request waits while its lane — or any lane it waits for —
	    has a ticket going, and while its own lane has an occupant. When a lane
	    frees, the highest priority waiter goes first, then the oldest. A Top
	    request always waits for Focus, whether it names it or not.
	  * A waiter older than its maxWait is DROPPED, and its moment never shows.
	  * A ticket that is going ends itself at start + seconds + Moment.Grace, so a
	    controller that errors before it releases cannot wedge a lane.
	  * An occupant is a moment with no priority and no end — the countdown — that
	    holds its lane until it says otherwise. Occupants never block a cutter,
	    and never block somebody only waiting for their lane.

	── NO LOOP OF ITS OWN ──────────────────────────────────────────────────────
	It is pure and lazy: every call first settles the queue against os.clock()
	and then answers, so it needs no RenderStepped and owns no Instance. The
	owners poll it every frame anyway, which is what keeps its answers fresh. A
	settle walks a handful of tickets and allocates nothing; a request makes one
	small table, a few times a minute.

	docs/UI_MOTION.md has the screen contract this enforces and the priorities
	of everything that uses it — and of the one thing that holds no ticket at
	all and only asks (busy, pending, goingAt): the boss bar, waiting dark for
	the strip.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local ScaleLayer = require(script.Parent.ScaleLayer)

local MOMENT = UITheme.Moment

local FOCUS = "Focus"
local TOP = "Top"

--[[ How long a cut or dropped ticket's answer stays readable before it is
     forgotten, after which asking about it answers "done". Long enough for any
     owner that is polling to have seen it; short enough that owners which never
     come back do not leave a growing table behind them. ]]
local FORGET_AFTER = 10

export type Lane = "Focus" | "Top"
export type TicketState = "wait" | "go" | "cut" | "drop" | "done"
export type Ticket = number

export type RequestOptions = {
	--[[ How long it may wait for its lane before it is dropped. 0 when left out:
	     show now or not at all. ]]
	maxWait: number?,
	-- Take the lane from anything of lower priority. See the header.
	cut: boolean?,
	--[[ Other lanes that must have nothing going before this one can. The boss
	     card waits for Focus, so it never lands on a poster. ]]
	waitFor: { string }?,
}

type Record = {
	id: number,
	lane: string,
	priority: number,
	seconds: number,
	maxWait: number,
	cut: boolean,
	waitFor: { string },
	requestedAt: number,
	startedAt: number,
	status: TicketState,
	settledAt: number,
}

local NO_OPTIONS: RequestOptions = table.freeze({})
local NO_LANES: { string } = table.freeze({})
local FOCUS_ONLY: { string } = table.freeze({ FOCUS })

local Stage = {}

local records: { [number]: Record } = {}
local nextId = 0
--[[ Keyed by the lane the occupant NAMED rather than the one it resolves to, so
     a screen that changes size between occupy(true) and occupy(false) still
     finds the key it is taking away. ]]
local occupants: { [string]: { [string]: boolean } } = { [FOCUS] = {}, [TOP] = {} }
local warnedLanes: { [string]: boolean } = {}

-- ── lanes ───────────────────────────────────────────────────────────────────

--[[ A lane as one of the two names, whatever the caller passed. A typo is a
     warning and the Focus lane, once, rather than an error thrown from the
     middle of a controller's frame loop. ]]
local function laneName(lane: string): string
	if lane == FOCUS or lane == TOP then
		return lane
	end
	-- By its text: a nil lane must warn too, and nil cannot be a table key.
	local text = tostring(lane)
	if not warnedLanes[text] then
		warnedLanes[text] = true
		warn(string.format("[Stage] unknown lane %q, treated as %q", text, FOCUS))
	end
	return FOCUS
end

--[[ True on a screen too short for two bands: the reference height, viewport
     over scale factor, below Moment.CompactHeight. False while the camera has
     no size yet — the first frame or two of a client — rather than guessing
     from nothing; nothing asks during those frames anyway. ]]
function Stage.isCompact(): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	local height = camera.ViewportSize.Y
	if height <= 0 then
		return false
	end
	return height / ScaleLayer.getFactor() < MOMENT.CompactHeight
end

-- The band a lane actually occupies on this screen.
local function resolve(lane: string, compact: boolean): string
	if compact and lane == TOP then
		return FOCUS
	end
	return lane
end

--[[ Whether a ticket is going on the band `lane` at `atLeast` priority or
     higher. Pass -math.huge for "anything". ]]
local function goingOn(lane: string, compact: boolean, atLeast: number): boolean
	for _, record in records do
		if record.status == "go" and record.priority >= atLeast and resolve(record.lane, compact) == lane then
			return true
		end
	end
	return false
end

local function occupied(lane: string, compact: boolean): boolean
	for named, keys in occupants do
		if resolve(named, compact) == lane and next(keys) ~= nil then
			return true
		end
	end
	return false
end

local function waitsFor(record: Record, lane: string, compact: boolean): boolean
	for _, other in record.waitFor do
		if resolve(other, compact) == lane then
			return true
		end
	end
	return false
end

-- ── the queue ───────────────────────────────────────────────────────────────

local function eligible(record: Record, compact: boolean): boolean
	local lane = resolve(record.lane, compact)
	if record.cut then
		return not goingOn(lane, compact, record.priority)
	end
	if goingOn(lane, compact, -math.huge) or occupied(lane, compact) then
		return false
	end
	for _, other in record.waitFor do
		if goingOn(resolve(other, compact), compact, -math.huge) then
			return false
		end
	end
	return true
end

-- Higher priority first; between equals, whoever asked first.
local function outranks(a: Record, b: Record): boolean
	if a.priority ~= b.priority then
		return a.priority > b.priority
	end
	return a.id < b.id
end

--[[ A ticket takes its lane. A cutter takes it from everything below it on that
     band, and from everything that was only waiting for that band to be free. ]]
local function start(record: Record, now: number, compact: boolean)
	record.status = "go"
	record.startedAt = now
	if not record.cut then
		return
	end
	local lane = resolve(record.lane, compact)
	for _, other in records do
		if other ~= record and (other.status == "go" or other.status == "wait") then
			local below = other.priority < record.priority and resolve(other.lane, compact) == lane
			if below or waitsFor(other, lane, compact) then
				other.status = "cut"
				other.settledAt = now
			end
		end
	end
end

--[[ Lets waiters go, best first, until nobody else can. Each pass starts one
     ticket, so this ends in at most as many passes as there are waiters. ]]
local function promote(now: number, compact: boolean)
	while true do
		local best: Record? = nil
		for _, record in records do
			if
				record.status == "wait"
				and eligible(record, compact)
				and (best == nil or outranks(record, best))
			then
				best = record
			end
		end
		if best == nil then
			return
		end
		start(best, now, compact)
	end
end

--[[ Brings every ticket up to `now` — expired, dropped, forgotten, promoted, in
     that order — and returns whether this screen is compact, which every
     caller needs next and which is the one thing here that reads the engine. ]]
local function settle(now: number): boolean
	local compact = Stage.isCompact()
	for id, record in records do
		local status = record.status
		if status == "go" then
			if now >= record.startedAt + record.seconds + MOMENT.Grace then
				records[id] = nil
			end
		elseif status == "wait" then
			if now - record.requestedAt > record.maxWait then
				record.status = "drop"
				record.settledAt = now
			end
		elseif now - record.settledAt > FORGET_AFTER then
			records[id] = nil
		end
	end
	promote(now, compact)
	return compact
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[
	Asks for `lane` ("Focus" or "Top") for `seconds`, at `priority` — one of
	UITheme.Moment.Priority. Returns a ticket to poll with state().

	The answer may already be "go" when this returns, or "drop" for a request
	that could not go and was not willing to wait (maxWait 0, the default).
]]
function Stage.request(lane: string, priority: number, seconds: number, opts: RequestOptions?): Ticket
	local now = os.clock()
	local options = opts or NO_OPTIONS
	local named = laneName(lane)
	local waitFor = NO_LANES
	if options.waitFor and #options.waitFor > 0 then
		waitFor = {}
		for _, other in options.waitFor do
			table.insert(waitFor, laneName(other))
		end
	end
	--[[ A Top moment waits for Focus whether it says so or not. On a desktop the
	     two bands do not overlap, but a card in the strip while a poster holds
	     the middle of the screen is two announcements shouting at once — so the
	     strip always yields to the band, and a Focus cutter cuts it. ]]
	if named == TOP and not table.find(waitFor, FOCUS) then
		if waitFor == NO_LANES then
			waitFor = FOCUS_ONLY
		else
			table.insert(waitFor, FOCUS)
		end
	end

	nextId += 1
	local record: Record = {
		id = nextId,
		lane = named,
		priority = priority,
		seconds = math.max(seconds, 0),
		maxWait = math.max(options.maxWait or 0, 0),
		cut = options.cut == true,
		waitFor = waitFor,
		requestedAt = now,
		startedAt = now,
		status = "wait",
		settledAt = now,
	}
	records[record.id] = record

	settle(now)
	if record.status == "wait" and record.maxWait <= 0 then
		record.status = "drop"
		record.settledAt = now
	end
	return record.id
end

--[[ "wait", "go", "cut", "drop" or "done". Unknown and nil tickets are "done":
     whatever they were for is over. Cheap enough to ask every frame, which is
     how it is meant to be used. ]]
function Stage.state(ticket: Ticket?): TicketState
	if ticket == nil then
		return "done"
	end
	settle(os.clock())
	local record = records[ticket]
	return if record then record.status else "done"
end

--[[ Lengthens a ticket that is waiting or going by `seconds` — for a moment that
     learned it has more to show, such as a tally still counting. Moves its
     automatic end by the same amount. Nothing for a ticket already over. ]]
function Stage.extend(ticket: Ticket?, seconds: number)
	if ticket == nil then
		return
	end
	settle(os.clock())
	local record = records[ticket]
	if record and (record.status == "go" or record.status == "wait") then
		record.seconds += seconds
	end
end

--[[ Gives the lane back. Every owner releases when its moment ends, however it
     ended — finished, cut, hidden by a cinematic — and the next waiter goes on
     this call rather than on the next frame. Releasing twice, or a ticket
     already over, is harmless. ]]
function Stage.release(ticket: Ticket?)
	if ticket == nil then
		return
	end
	records[ticket] = nil
	settle(os.clock())
end

--[[ A persistent occupant of `lane` under `key`: on holds it, off lets it go.
     The countdown is one. It has no priority and no end of its own, and it
     only ever blocks requests on its own lane that do not cut. ]]
function Stage.occupy(lane: string, key: string, on: boolean)
	local keys = occupants[laneName(lane)]
	if on then
		keys[key] = true
	else
		keys[key] = nil
	end
	settle(os.clock())
end

--[[ Whether anything holds `lane` right now: a ticket going on it, or an
     occupant. The boss bar asks this of "Top" to know when the card has left
     the strip — and on a phone, where Top is Focus, the poster and the
     countdown hold it too. ]]
function Stage.busy(lane: string): boolean
	local compact = settle(os.clock())
	local band = resolve(laneName(lane), compact)
	return goingOn(band, compact, -math.huge) or occupied(band, compact)
end

--[[ Whether a ticket is WAITING for `lane`: asked for and not yet let go. busy()
     cannot see one, because nothing holds the lane yet — and that is a gap the
     boss bar fell through. A boss card queued behind a wave poster left the
     strip looking free, so the bar struck on in the open and the card then
     slid over a bar that was already lit. The bar asks both, and stays dark
     for a card that is on its way as well as for one that is up. Resolved for
     compact screens the way busy() is. A waiter is dropped at its maxWait, so
     this is never true for longer than the longest maxWait asked for. ]]
function Stage.pending(lane: string): boolean
	local compact = settle(os.clock())
	local band = resolve(laneName(lane), compact)
	for _, record in records do
		if record.status == "wait" and resolve(record.lane, compact) == band then
			return true
		end
	end
	return false
end

--[[ Whether a ticket of `priority` or higher is GOING on `lane` right now —
     busy() without the occupants and without anything less urgent. The boss
     bar asks it of Focus at LastLight priority: the Last Light lockup takes
     the band for 2.5 s on the very frame the finale's boss spawns, and LIGHT
     and the pips strike on under it with ticks of their own. busy("Focus")
     cannot ask that question, because the countdown occupies Focus for every
     breather and a bar must not wait out a breather. Resolved for compact
     screens the way busy() is. ]]
function Stage.goingAt(lane: string, priority: number): boolean
	local compact = settle(os.clock())
	return goingOn(resolve(laneName(lane), compact), compact, priority)
end

--[[ Every live ticket is cut and every occupant is gone. For a cinematic, which
     takes the whole screen at once and gives none of it back to the moments it
     interrupted. ]]
function Stage.clear()
	local now = os.clock()
	for _, record in records do
		if record.status == "go" or record.status == "wait" then
			record.status = "cut"
			record.settledAt = now
		end
	end
	for _, keys in occupants do
		table.clear(keys)
	end
end

return Stage
