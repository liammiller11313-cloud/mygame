--!strict
--[[
	Habits — tells a bad moment from a habit, for whoever takes a client's word (the guns, the blades, the prompts).

	A changed client asks for things that cannot be. So does an honest one, for a moment, when its line hangs: everything
	it sent comes at once, from places its body has not reached yet. Refusing is not this module's business; every
	handler does that for itself, by its own rules, and says nothing. What is left over is worth a line in the Watchbook
	only when it goes on, and that is the question asked here.

	Nothing in here can hurt a player: it counts, and it writes into Security/Watchbook. The numbers are in
	Security/GateRules.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Registry = require(ReplicatedStorage:WaitForChild("Shared").Util.Registry)

local GateRules = require(script.Parent.GateRules)
local Watchbook = require(script.Parent.Watchbook)

local Habits = {}

type Clock = {
	owed: number, -- until when the hands would be busy with all they have done
	since: number, -- when they began without a rest
	spent: number, -- how many seconds of work it was since then
}
type Stray = { origin: Vector3, off: number, nearest: number, was: Vector3, till: number, root: BasePart }
type Page = {
	clocks: { [string]: Clock },
	hand: string?, -- the gun of the last shot
	strange: { [string]: { number } },
	tokens: { [string]: { left: number, at: number } },
	stray: Stray?,
	-- Where the body has been in the last GateRules.Stray.Past seconds and since when, the newest last, and whose it was.
	trail: { { at: Vector3, since: number, seen: number } },
	trailOf: BasePart?,
	played: { where: Vector3, at: number, purse: number }?,
}

local pages: { [Player]: Page } = {}

local function pageOf(player: Player): Page
	local page = pages[player]
	if not page then
		page = {
			clocks = {},
			hand = nil,
			strange = {},
			tokens = {},
			stray = nil,
			trail = {},
			trailOf = nil,
			played = nil,
		}
		pages[player] = page
	end
	return page
end

-- `cost` seconds more on the clock called `what`.
local function pay(player: Player, what: string, cost: number)
	local now = os.clock()
	local clocks = pageOf(player).clocks
	local clock = clocks[what]
	if not clock then
		clock = { owed = now, since = now, spent = 0 }
		clocks[what] = clock
	end
	if clock.owed <= now then
		clock.owed, clock.since, clock.spent = now, now, 0
	end
	clock.owed += cost
	clock.spent += cost
	if clock.owed - now > GateRules.Shots.Ahead then
		-- (All of it in one moment would be a thousand times too fast. It is the going on that is measured.)
		Watchbook.note(player, "Shots", clock.spent / math.max(now - clock.since, 1))
		clock.owed, clock.since, clock.spent = now, now, 0
	end
end

--[[ Something that takes `cost` seconds by the hands of an honest player was asked for, whether or not it was granted.
     `with` is the weapon it was done with, and `draw` what it costs to take that one out, if it was another before.

     What counts is how far all of it together is ahead of the clock on the wall. For somebody who plays that is never more
     than their line hung for; for a client that is too fast it grows for as long as it goes on.

     Each gun has a clock of its own, and drawing them has one: whoever shoots the slow gun and takes out the quick one
     while it is being worked does what many people do, and spends the wait of both at once. ]]
function Habits.hurry(player: Player, what: string, cost: number, with: string?, draw: number?)
	if not GateRules.Enabled or cost ~= cost or cost <= 0 then
		return
	end
	if with then
		local page = pageOf(player)
		if page.hand and page.hand ~= with and draw and draw > 0 then
			pay(player, what .. " drawn", draw)
		end
		page.hand = with
		what ..= " " .. with
	end
	pay(player, what, cost)
end

--[[ Something that cannot be, once. Said `Again.Times` times, each in another second, it is a habit, and `kind` is noted.
     True when it was. ]]
function Habits.strange(player: Player, what: string, kind: string, how: number?): boolean
	if not GateRules.Enabled then
		return false
	end
	local now = os.clock()
	local all = pageOf(player).strange
	local times = all[what]
	if not times then
		times = {}
		all[what] = times
	end
	if times[#times] and now - times[#times] < 1 then
		return false
	end
	while times[1] and now - times[1] > GateRules.Again.Within do
		table.remove(times, 1)
	end
	table.insert(times, now)
	if #times < GateRules.Again.Times then
		return false
	end
	table.clear(times)
	return Watchbook.note(player, kind, how)
end

-- It was in order this time: what `strange` has counted of `what` until now was no habit.
function Habits.fine(player: Player, what: string)
	local page = pages[player]
	if page and page.strange[what] then
		page.strange[what] = nil
	end
end

-- USE on something `distance` studs away, which is had from `reach` at the most.
function Habits.reach(player: Player, distance: number, reach: number)
	local rule = GateRules.Reach
	if distance > reach * rule.Share and distance > reach + rule.Beyond then
		Habits.strange(player, "reach", "Reach", distance / reach)
	end
end

-- The nearest a straight way from `a` to `b` comes to `point`.
local function nearestOn(a: Vector3, b: Vector3, point: Vector3): number
	local way = b - a
	local length = way:Dot(way)
	local along = if length > 0 then math.clamp((point - a):Dot(way) / length, 0, 1) else 0
	return (a + way * along - point).Magnitude
end

--[[ Whether the body has been at `origin` in these last seconds. When a line that hung is back, the newest place can be
     here before the shots that were fired on the way to it. Between two places far apart there was a way nobody has seen,
     and it need not have been straight: anywhere they could have run by in that time. ]]
local function wasThere(page: Page, origin: Vector3): boolean
	local rule = GateRules.Stray
	for index, spot in page.trail do
		local after = page.trail[index + 1] or spot
		if nearestOn(spot.at, after.at, origin) <= rule.Far then
			return true
		end
		if (after.at - spot.at).Magnitude > rule.Far then
			local way = (origin - spot.at).Magnitude + (after.at - origin).Magnitude
			if way <= rule.Far * 2 + rule.Legs * (after.since - spot.since) then
				return true
			end
		end
	end
	return false
end

--[[ A shot was fired from `origin`, and their head was at `head` when it came. Too far for a camera, it is remembered,
     and `look` finds out whether the body ever came there. One at a time: whoever does it does it again. ]]
function Habits.shotFrom(player: Player, origin: Vector3, head: Vector3, root: BasePart?)
	local off = (origin - head).Magnitude
	if off <= GateRules.Stray.Far or not GateRules.Enabled or not root or off ~= off then
		return
	end
	local page = pageOf(player)
	if page.stray then
		return
	end
	if page.trailOf == root and wasThere(page, origin) then
		return
	end
	page.stray = {
		origin = origin,
		off = off,
		nearest = off,
		was = head,
		till = os.clock() + GateRules.Stray.Wait,
		root = root,
	}
end

--[[ GateService, every GateRules.Stray.Look seconds: where the bodies of those have got to who said that they fired from
     somewhere else. One that has gone, or was put somewhere by the server, says nothing. ]]
function Habits.look()
	local now = os.clock()
	for player, page in pages do
		if player.Parent == nil then
			pages[player] = nil -- a last message of somebody who had gone already
			continue
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if page.trailOf ~= root then
			page.trail, page.trailOf = {}, root
		end
		if root then
			local trail, at = page.trail, root.Position + Vector3.new(0, 1.5, 0)
			local spot = trail[#trail]
			if spot and (spot.at - at).Magnitude < 0.05 then
				spot.seen = now -- (standing, or a line that hangs)
			else
				table.insert(trail, { at = at, since = now, seen = now })
			end
			while now - trail[1].seen > GateRules.Stray.Past do
				table.remove(trail, 1)
			end
		end
		local stray = page.stray
		if not stray then
			continue
		end
		if not stray.root.Parent or stray.root.Parent ~= character then
			page.stray = nil
			continue
		end
		local here = stray.root.Position + Vector3.new(0, 1.5, 0)
		stray.nearest = math.min(stray.nearest, nearestOn(stray.was, here, stray.origin))
		stray.was = here
		if stray.nearest <= GateRules.Stray.Far then
			page.stray = nil -- it was true
		elseif now >= stray.till then
			page.stray = nil
			-- (Asked again: the place it led to may have come in the same moment as the shot, and is known only now.)
			if wasThere(page, stray.origin) then
				continue
			end
			Habits.strange(player, "stray", "Hits", stray.off / GateRules.Stray.Far)
		end
	end
end

--[[ Where the special is that this player plays, a few times a second: `speed` is what its legs do, and no place at all
     says that the server moves it, or that there is none. Only across the ground: anybody may fall. ]]
function Habits.played(player: Player, where: Vector3?, speed: number)
	if not GateRules.Enabled then
		return
	end
	local page = pageOf(player)
	local played = page.played
	if not where then
		page.played = nil
		return
	end
	local rule = GateRules.Played
	local now = os.clock()
	local most = speed * rule.Slack * rule.Seconds + rule.Free
	if not played then
		page.played = { where = where, at = now, purse = most }
		return
	end
	local way = where - played.where
	local gone = Vector3.new(way.X, 0, way.Z).Magnitude
	local purse = math.min(played.purse + speed * rule.Slack * (now - played.at), most) - gone
	if purse < 0 then
		Habits.strange(player, "played", "Fast", gone / math.max(speed * (now - played.at), 1))
		purse = 0
	end
	played.where, played.at, played.purse = where, now, purse
end

--[[ Whether this player may have another answer out of `what`: some at once, and then one every so often. For what
     answers every press in words, which a client could otherwise turn into as many messages as it sends. ]]
function Habits.mayAsk(player: Player, what: string): boolean
	local rule = GateRules.Answers
	if rule.Burst <= 0 then
		return true
	end
	local now = os.clock()
	local tokens = pageOf(player).tokens
	local pot = tokens[what]
	if not pot then
		pot = { left = rule.Burst, at = now }
		tokens[what] = pot
	end
	pot.left = math.min(pot.left + (now - pot.at) / rule.Every, rule.Burst)
	pot.at = now
	if pot.left < 1 then
		return false
	end
	pot.left -= 1
	return true
end

--[[ Whether the round stands still for this player, and what they ask for in it is not done. Asked by everything a
     survivor can do: shoot, swing, shove, throw, use, take, work at something, call an ability. ]]
function Habits.paused(player: Player): boolean
	if not GateRules.Paused.Refuse then
		return false
	end
	local pause = Registry.find("PauseService")
	return pause ~= nil and pause:refuses(player)
end

function Habits.forget(player: Player)
	pages[player] = nil
end

return Habits
