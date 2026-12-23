--!nonstrict
--[[
	TopStack — who gets which strip of screen under the round clock.

	── THE BUG THIS EXISTS FOR ─────────────────────────────────────────────────
	Four separate controllers draw "just under the wave block", and until this
	module they each worked it out for themselves:

	    BossBarController   reservedTop() + ElementGap
	    HudController       state.topInset, pushed in by two different callers
	    EventController     reservedTop() + bossExtra + BANNER_GAP
	    VaultController     96          <- a hardcoded number

	Three of those land on the SAME pixel and the fourth lands in the middle of
	the wave block itself. In a round with a modifier, a vault and a live
	objective that is four cards stacked on one another, and the screenshot of it
	is unreadable — "CLUES 0/4" printed through "REQUISITION AND READY UP" printed
	through "SEARCH THE BUILDING".

	(The clue counter has since moved out of the centre entirely, to the left
	column under the orders card — four cards queuing down the middle of the
	screen was legible and still too much furniture over the part of the view a
	player is shooting into. It is named above because it is the reason this file
	exists, not because it is still here.)

	It could not be fixed locally, either. Each controller knew its own height and
	nobody knew the order, so every fix was one more controller reaching into two
	others through Registry and adding numbers up — which is how the third one
	already worked, and it was still wrong.

	── HOW IT WORKS ────────────────────────────────────────────────────────────
	One ordered list, here. A controller claims its slot with the height it is
	currently drawing (`set`), asks where that slot starts (`top`), and is told
	when anything above it moves (`onChanged`). A slot claiming 0 — no boss up, no
	event running — occupies nothing and costs no gap, so the common case is
	exactly as tight as the hand-tuned version was.

	── WHY THE ORDER IS THIS ORDER ─────────────────────────────────────────────
	Spectate is second because it is the one card that is about the PLAYER rather
	than about the round, and a dead player has nothing else on their screen to
	read; only a boss bar outranks it. Everything else is ordered by how permanent
	it is.

	Transient things go LAST. A boss bar arriving pushes the objective and the
	light towers' card down, which is correct — a Tank is the most important thing
	on the screen and it has earned the space nearest the clock. But the
	random-event banner comes and goes (four seconds for most of them, a minute and a
	half for the bonus's counter), and putting it above two persistent cards would
	shove both of them down and back up again every time an event fired. So the
	banner sits at the bottom of the stack, where appearing
	and vanishing moves nothing else.

	── WHAT IS UNDER THE STRIP READS IT ────────────────────────────────────────
	The countdown stands below `bottom` and moves when it does (WaveController,
	UI/TouchLayout's countdown). On a phone that leaves it very little, so the
	one line that only repeats it can be told to step aside: `stepAside` closes a
	slot up without its owner losing what it was going to say, and the owner asks
	`isAside` when the strip moves. And what is drawn in the WORLD behind the
	strip, a teammate's name or a turret's bar, asks `covers` and fades, because
	a bar shining out from behind the clock reads as a broken clock.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)
local Registry = require(Shared.Util.Registry)

local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)

local LAYOUT = UITheme.Layout

local TopStack = {}

--[[ Top to bottom. A name not in this list is refused rather than silently
     dropped on the floor at y = base: a typo'd key would otherwise draw its card
     over the clock and look exactly like the bug this file replaced.

     Campaign is the light towers' card, under the objective line it explains
     and above the transient banner. It claims 0 in every other mode, and a
     slot claiming 0 costs nothing, so Classic's strip is the one it was.

     Rivals is EVERY MAN FOR THEMSELVES' own card (RivalsController): what the light is
     doing, and the way back into it. 0 in every other mode, as Campaign is.

     Notice is the HUD's short warning (HudController), and only on a phone: a
     taller screen has room for it by itself over the crosshair, and a phone has
     the countdown there. ]]
local ORDER = table.freeze({ "Boss", "Spectate", "Objective", "Campaign", "Rivals", "Event", "Notice" })

local ALLOWED: { [string]: boolean } = {}
for _, key in ORDER do
	ALLOWED[key] = true
end

--[[ How wide each slot's piece is drawn, for the questions that are about more
     than depth: what is behind the strip (covers), whether it clears a phone's
     pad (fits), and whether a piece would reach Roblox's own buttons (startOf).
     An owner whose piece changes width says so in `set`; the rest are the sizes
     their own files build. The wave block over them all is WaveController's
     BLOCK_WIDTH. ]]
local WIDTH: { [string]: number } = table.freeze({
	Boss = 420,
	Spectate = 320,
	Objective = 560,
	Campaign = 320,
	Rivals = 360,
	Event = 300,
	Notice = 560,
})
local BLOCK_WIDTH = 300

local heights: { [string]: number } = {}
local widths: { [string]: number } = {}
--[[ Why a slot has stepped aside, by slot and then by reason: more than one
     thing can ask, and the slot is back only when none of them still does. ]]
local asides: { [string]: { [string]: boolean } } = {}
local listeners: { [any]: () -> () } = {}
local nextToken = 0

--[[ Tells every listener the strip moved. Copied before iterating: a listener
     is free to claim its own slot in response (a card that resizes as it moves
     is normal), and mutating the table being walked would be undefined. ]]
local function announce()
	local snapshot = table.clone(listeners)
	for _, fn in snapshot do
		local ok, err = pcall(fn)
		if not ok then
			warn(string.format("[TopStack] a listener errored: %s", tostring(err)))
		end
	end
end

--[[ The bottom of the wave block, which is where the stack starts.

     Re-read on every query rather than cached at build time, because the wave
     block MOVES — it resizes with the wave pips and it is not there at all in
     the lobby, so a height measured once is a height that is wrong for most of
     a session.

     Not for the reason this used to give. It claimed WaveController might not
     have registered when other controllers build their GUIs during init, and the
     bootstrap makes that impossible: every module is required, and registers,
     before any init() runs. The fallback is still worth keeping for the case
     that IS possible — WaveController failing to load at all — where the screen
     margin puts a card somewhere sane instead of at y = 0 under Roblox's own
     top bar. ]]
local function base(): number
	local waves = Registry.find("WaveController")
	if waves and typeof(waves.getReservedTopHeight) == "function" then
		local ok, height = pcall(waves.getReservedTopHeight, waves)
		if ok and typeof(height) == "number" then
			return height
		end
	end
	return LAYOUT.ScreenMargin
end

-- What `slot` takes off the strip: what its owner claimed, or nothing while it has stepped aside.
local function claimOf(slot: string): number
	return if TopStack.isAside(slot) then 0 else heights[slot] or 0
end

-- How wide `slot`'s piece is drawn right now.
local function widthOf(slot: string): number
	return widths[slot] or WIDTH[slot] or BLOCK_WIDTH
end

--[[ Where a piece `across` wide starts when what is over it ends at `y`: one gap
     down, and under Roblox's own buttons on a phone narrow enough for it to
     reach them (UI/TouchLayout.stripTop). ]]
local function startOf(y: number, across: number): number
	return TouchLayout.stripTop(TouchLayout.now(), y + LAYOUT.ElementGap, across)
end

--[[ Where `key`'s card starts, in ScaleLayer pixels. Slots above it that are
     claiming nothing are skipped entirely — they cost neither their height nor
     the gap that would have followed them. ]]
function TopStack.top(key: string): number
	local y = base()
	for _, slot in ORDER do
		if slot == key then
			return startOf(y, widthOf(slot))
		end
		local height = claimOf(slot)
		if height > 0 then
			y = startOf(y, widthOf(slot)) + height
		end
	end
	--[[ An unknown key still gets a real number. `set` is where the typo is
	     reported; returning nil here would only turn a misplaced card into a
	     crash in whichever controller asked. ]]
	return y + LAYOUT.ElementGap
end

--[[ Where the whole stack ends right now, in ScaleLayer pixels: the bottom of
     the lowest slot claiming anything, or the wave block's own bottom edge
     when none is. For whatever stands under the strip (the countdown), and for
     something drawn OVER it from a higher layer that has to know whether it
     would land on any of it — the cleared card asks before it decides on its
     slab (UI/WaveFx). ]]
function TopStack.bottom(): number
	local y = base()
	for _, slot in ORDER do
		local height = claimOf(slot)
		if height > 0 then
			y = startOf(y, widthOf(slot)) + height
		end
	end
	return y
end

--[[ Whether the strip would clear what is under it with `key` in it at `height`
     by `width`: no piece past `floor` down the screen, and none wider than
     `half` either side of the middle past `shoulder`, which is where a phone's
     pad begins (UI/TouchLayout.stripFloor gives all three). Asked for a slot
     that has stepped aside as much as for one that is up, so its answer does
     not depend on the one it gave last time; `with` is another slot to count in
     full for the same reason, when the question is whether that one should go. ]]
function TopStack.fits(
	key: string,
	height: number,
	width: number,
	floor: number,
	shoulder: number,
	half: number,
	with: string?
): boolean
	local y = base()
	for _, slot in ORDER do
		local mine = slot == key
		local claimed = if mine then height elseif slot == with then heights[slot] or 0 else claimOf(slot)
		if claimed > 0 then
			local across = if mine then width else widthOf(slot)
			y = startOf(y, across) + claimed
			if y > floor or (y > shoulder and across / 2 > half) then
				return false
			end
		end
	end
	return true
end

--[[ How far either side of the middle the strip reaches between two depths: half
     of the widest piece there, border included, or 0 with nothing there. The kill
     feed asks, which comes down beside it. The wave block is not counted, because
     how narrow that is at the top is the feed's own business
     (UI/TouchLayout.feedWidth). ]]
function TopStack.beside(top: number, bottom: number): number
	local y, reach = base(), 0
	for _, slot in ORDER do
		local claimed = claimOf(slot)
		if claimed > 0 then
			local from = startOf(y, widthOf(slot))
			y = from + claimed
			if from < bottom and y > top then
				reach = math.max(reach, widthOf(slot) / 2 + LAYOUT.BorderThickness)
			end
		end
	end
	return reach
end

-- Whether the wave block is drawn: not in the lobby, and not under a card.
local function blockShown(): boolean
	local waves = Registry.find("WaveController")
	if waves and typeof(waves.isBlockShown) == "function" then
		local ok, shown = pcall(waves.isBlockShown, waves)
		return ok and shown == true
	end
	return false
end

--[[ Whether a box on the screen is behind the wave block or anything hanging
     under it: `left` and `right` from the middle of the screen, `top` and
     `bottom` from its top edge, in ScaleLayer pixels. ]]
function TopStack.covers(left: number, top: number, right: number, bottom: number): boolean
	local y = base()
	if top < y and right > -BLOCK_WIDTH / 2 and left < BLOCK_WIDTH / 2 and blockShown() then
		return true
	end
	for _, slot in ORDER do
		local claimed = claimOf(slot)
		if claimed > 0 then
			local from = startOf(y, widthOf(slot))
			y = from + claimed
			local half = widthOf(slot) / 2
			if top < y and bottom > from and right > -half and left < half then
				return true
			end
		end
	end
	return false
end

--[[ The same, for a BillboardGui centred on the point `at` in the world: `width`
     by `height` REAL pixels, as one is sized. A teammate's name and a turret's
     bar are drawn by the world, under this interface, and shine out round the
     edges of whatever is in front of them; their owners ask at the low rate they
     already work at and fade while the answer is yes. ]]
function TopStack.coversBillboard(camera: Camera, at: Vector3, width: number, height: number): boolean
	local point = camera:WorldToViewportPoint(at)
	if point.Z <= 0 then
		return false
	end
	local factor = ScaleLayer.getFactor()
	local x = (point.X - camera.ViewportSize.X / 2) / factor
	local y = point.Y / factor
	local halfWidth, halfHeight = width / 2 / factor, height / 2 / factor
	return TopStack.covers(x - halfWidth, y - halfHeight, x + halfWidth, y + halfHeight)
end

--[[ How tall `key` is drawing right now. Pass 0 (or nothing) when the card is
     hidden — that is what frees the space for everything below it. `width` is
     for an owner whose piece is not the width WIDTH has for it. ]]
function TopStack.set(key: string, height: number?, width: number?)
	if not ALLOWED[key] then
		warn(string.format("[TopStack] no slot named %q — see ORDER", tostring(key)))
		return
	end
	local claimed = if typeof(height) == "number" and height > 0 then height else 0
	local same = heights[key] == claimed and (claimed == 0 or widths[key] == width)
	widths[key] = width
	heights[key] = claimed
	if not same then
		announce()
	end
end

--[[ Closes `key`'s slot up, or opens it again, on behalf of `reason`. The
     owner's claim is kept, so the piece comes back where it was with nothing to
     say again; it has to ask isAside when the strip moves (onChanged) and stop
     drawing while it is. ]]
function TopStack.stepAside(key: string, reason: string, aside: boolean)
	if not ALLOWED[key] then
		warn(string.format("[TopStack] no slot named %q — see ORDER", tostring(key)))
		return
	end
	local reasons = asides[key]
	if not reasons then
		reasons = {}
		asides[key] = reasons
	end
	if (reasons[reason] == true) == aside then
		return
	end
	reasons[reason] = if aside then true else nil
	announce()
end

-- Whether anything has asked `key` to step aside and has not taken it back.
function TopStack.isAside(key: string): boolean
	local reasons = asides[key]
	return reasons ~= nil and next(reasons) ~= nil
end

--[[ The wave block the stack hangs from changed height (WaveController:
     Campaign's block is only its label until POWER ON brings the clock in), or
     the screen it is all on did: every card under it moves with it, as when a
     slot above it resizes. ]]
function TopStack.baseChanged()
	announce()
end

--[[ Called whenever a slot above the caller's changes size. Returns a function
     that unsubscribes, which is what a Trove wants. ]]
function TopStack.onChanged(fn: () -> ()): () -> ()
	nextToken += 1
	local token = nextToken
	listeners[token] = fn
	return function()
		listeners[token] = nil
	end
end

return TopStack
