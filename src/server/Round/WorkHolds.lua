--!strict
--[[
	WorkHolds — things one holds USE at that are none of the kinds SurvivorService knows by itself.

	SurvivorService arbitrates every hold in the game: who may, how far away, what ends it. A revive or an ammo crate it
	knows by heart. What a round of Classic puts into the world besides (a generator to start, planks to take, a board
	to nail up) says here what holding USE at it means, and SurvivorService asks. So a new thing to work at is a file of
	its own and not four more branches in the middle of the survivors.

	── TWO WAYS TO OFFER ONE ───────────────────────────────────────────────────
	`offer(tag, work)`: at every instance with that CollectionService tag. For the prompt on the player's screen the
	instance itself carries what it reads (Attributes.Work: Verb, Subject, Note, and Waits while it is only words).
	`offerSelf(work)`: work without a thing to point at, at the place where one stands. The target is the player's own
	character. There is one of these, and the prompt for it comes from UI/BoardsController:offer().

	── WHAT A WORK SAYS ────────────────────────────────────────────────────────
	`can(player, target)`     the seconds the hold takes, or nil: not now. Asked at the press and ten times a second for
	                          as long as it is held, and nil ends it. With `offerSelf` it has to look at distances
	                          itself: from one's own body to one's own body there are none.
	`share(player, target)`   optional: how much of it is done already, 0 to 1. Without it every hold begins at nothing.
	`step(player, target, dt)` optional, every frame it is held. May answer the share there is now, for work that several
	                          do together: the hold then follows that and not its own clock.
	`done(player, target)`    it was held to its end.
	`stopped(player, target, share)` optional: let go of, hit, walked off, gone down, left. Never after `done`.
	`verb`                    what the prompt says, in capitals.
	`subject`                 optional, else the instance's Attributes.Work.Subject.

	A hit ends it like every hold but a revive: nobody works under claws. Everything here is called guarded, because an
	error in a plank must not cost anybody their revive.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Attributes = require(ReplicatedStorage:WaitForChild("Shared").Net.Attributes)

export type Work = {
	verb: string,
	subject: string?,
	can: (player: Player, target: Instance) -> number?,
	share: ((player: Player, target: Instance) -> number)?,
	step: ((player: Player, target: Instance, dt: number) -> number?)?,
	done: (player: Player, target: Instance) -> (),
	stopped: ((player: Player, target: Instance, share: number) -> ())?,
}

local WorkHolds = {}

-- The longest any work may ask for: a number out of somewhere else must not hold a player for ever.
local LONGEST = 60

local byTag: { [string]: Work } = {}
local own: Work? = nil
-- One line in the Output for each thing that went wrong, not one a frame.
local told: { [string]: boolean } = {}

local function guarded(what: string, call: (...any) -> any, ...: any): any
	local ok, answer = pcall(call, ...)
	if ok then
		return answer
	end
	if not told[what] then
		told[what] = true
		warn(string.format("[WorkHolds] %s: %s", what, tostring(answer)))
	end
	return nil
end

local function shareOf(value: any): number?
	return if typeof(value) == "number" and value == value then math.clamp(value, 0, 1) else nil
end

function WorkHolds.offer(tag: string, work: Work)
	byTag[tag] = work
end

function WorkHolds.offerSelf(work: Work)
	own = work
end

-- The work `player` would do at `target`, whether or not they may just now.
function WorkHolds.of(player: Player, target: Instance): Work?
	if target == player.Character then
		return own
	end
	for tag, work in byTag do
		if CollectionService:HasTag(target, tag) then
			return work
		end
	end
	return nil
end

function WorkHolds.can(work: Work, player: Player, target: Instance): number?
	local seconds = guarded(work.verb .. " can", work.can, player, target)
	if typeof(seconds) ~= "number" or seconds ~= seconds or seconds <= 0 then
		return nil
	end
	return math.min(seconds, LONGEST)
end

function WorkHolds.share(work: Work, player: Player, target: Instance): number
	return if work.share then shareOf(guarded(work.verb .. " share", work.share, player, target)) or 0 else 0
end

function WorkHolds.step(work: Work, player: Player, target: Instance, dt: number): number?
	return if work.step then shareOf(guarded(work.verb .. " step", work.step, player, target, dt)) else nil
end

function WorkHolds.done(work: Work, player: Player, target: Instance)
	guarded(work.verb .. " done", work.done, player, target)
end

function WorkHolds.stopped(work: Work, player: Player, target: Instance, share: number)
	if work.stopped then
		guarded(work.verb .. " stopped", work.stopped, player, target, share)
	end
end

function WorkHolds.subjectOf(work: Work, target: Instance): string
	return work.subject or tostring(target:GetAttribute(Attributes.Work.Subject) or "")
end

return WorkHolds
