--!nonstrict
--[[
	PositionHistory — where every living infected was, for the last half a second, and
	every player as well in EVERY MAN FOR THEMSELVES, where they shoot each other.

	The server moves the horde, so what a player aims at is old before they pull
	the trigger: the trip down to their screen, the engine's smoothing, and the
	trip back up with the shot. On an ordinary connection that is a tenth to a
	fifth of a second, and a Common crosses two to four studs in it. Cast against
	where the bodies are when the packet lands, a shot that was dead on at anything
	running across the screen went behind it, nine times in ten.

	Alone in Studio there is no trip, only the smoothing, so far fewer shots went
	behind there than on a published server.

	── WHAT THIS IS ASKED ──────────────────────────────────────────────────────
	Not "where was it so many milliseconds ago". That needs the shooter's delay,
	and Roblox's own number for it is refreshed every few seconds and disputed as
	to whether it is one way or both. The shooter's client knows exactly what it
	drew, so it sends that: the bodies its shot met on its own screen, and where
	each one stood. This answers the only question left — was that body really
	there, any time in the last MaxRewindTime? BallisticsService does the rest.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local RigUtil = require(Shared.Util.RigUtil)

local WINDOW = GameConfig.HitValidation.MaxRewindTime

--[[ Twenty times a second. Between two samples a body is taken to have gone
     straight, and at 62 studs a second (a Metallic's charge, the fastest thing
     on the ground) that is three studs of straight line. ]]
local INTERVAL = 0.05

-- One more than the window holds, so its oldest edge falls inside a segment.
local KEPT = math.ceil(WINDOW / INTERVAL) + 1

type Track = {
	root: BasePart,
	at: { number },
	where: { Vector3 },
	last: number, -- index of the newest sample
	pass: number, -- the sweep this body was last alive in
}

local PositionHistory = {}

local tracks: { [Model]: Track } = {}
local sampledAt = -math.huge
local pass = 0

--[[ Notes where each of `bodies` is. Called every Heartbeat; does its work at
     INTERVAL. A body missing from the list has died or gone, and its track goes
     with it: a corpse is nobody's target. ]]
function PositionHistory.sample(bodies: { Model }, now: number)
	sampledAt = now
	pass += 1
	for _, model in bodies do
		local track = tracks[model]
		if not track or track.root.Parent == nil then
			local root = RigUtil.getRoot(model)
			if not root then
				continue
			end
			track = { root = root, at = {}, where = {}, last = 0, pass = pass }
			tracks[model] = track
		end
		local index = track.last % KEPT + 1
		track.at[index] = now
		track.where[index] = track.root.Position
		track.last = index
		track.pass = pass
	end
	for model, track in tracks do
		if track.pass ~= pass then
			tracks[model] = nil
		end
	end
end

--[[ True when the next sample is due, so the caller can skip gathering the
     bodies on the frames in between. ]]
function PositionHistory.isDue(now: number): boolean
	return now - sampledAt >= INTERVAL
end

--[[ The part a track follows, which is the one a claim has to be about. ]]
function PositionHistory.rootOf(model: Model): BasePart?
	local track = tracks[model]
	return track and track.root
end

--[[
	The nearest this body came to `position` at any time in the window, in studs,
	or nil for a body that is not one of those it is following.

	Measured to the path between the samples, and to where it is this instant.
]]
function PositionHistory.nearest(model: Model, position: Vector3, now: number): number?
	local track = tracks[model]
	if not track then
		return nil
	end

	local newer = track.root.Position
	local best = (newer - position).Magnitude
	for back = 0, KEPT - 1 do
		local index = (track.last - 1 - back) % KEPT + 1
		local at = track.at[index]
		if not at then
			break
		end
		local older = track.where[index]
		local span = newer - older
		local length = span:Dot(span)
		local along = if length > 0 then math.clamp((position - older):Dot(span) / length, 0, 1) else 0
		best = math.min(best, (older + span * along - position).Magnitude)
		if now - at >= WINDOW then
			break
		end
		newer = older
	end
	return best
end

--[[ Forgets everything. Teardown only: a dead body's track goes by itself. ]]
function PositionHistory.clear()
	table.clear(tracks)
	sampledAt = -math.huge
end

return PositionHistory
