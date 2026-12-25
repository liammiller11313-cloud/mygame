--!strict
--[[
	SoftShaft — a shaft of light through the air that has no edge.

	One Beam is a flat shape, as light at its border as in its middle: over a dark street it is a sheet of paper held
	up to the lamp. (The owner's pictures of a real round show it, out of the street lamp of the first film and out of
	a light tower.) `fill` lays more of them inside a Beam, each narrower than the one before and all of them thinner:
	so it is faint at the border, and where they all lie over one another as light as the one Beam was.

	The Beam that is given stays the one to switch, to widen and to brighten; `follow` has the rest do the same.
]]

local SoftShaft = {}

--[[ `count` with the one that is given. What it lets through is shared out among them, so set that first. ]]
function SoftShaft.fill(outer: Beam, count: number): { Beam }
	local keys = {}
	for index, key in outer.Transparency.Keypoints do
		keys[index] = NumberSequenceKeypoint.new(key.Time, math.clamp(key.Value, 0, 1) ^ (1 / count))
	end
	outer.Transparency = NumberSequence.new(keys)
	local inside = {}
	for index = 1, count - 1 do
		local beam = outer:Clone()
		beam.Parent = outer.Parent
		inside[index] = beam
	end
	SoftShaft.follow(outer, inside)
	return inside
end

-- What `outer` is now, for those `fill` handed back. Only what has changed is written.
function SoftShaft.follow(outer: Beam, inside: { Beam })
	local on, bright = outer.Enabled, outer.Brightness
	local near, far = outer.Width0, outer.Width1
	for index, beam in inside do
		local share = 1 - index / (#inside + 1)
		if beam.Enabled ~= on then
			beam.Enabled = on
		end
		if beam.Brightness ~= bright then
			beam.Brightness = bright
		end
		if math.abs(beam.Width0 - near * share) > 0.001 then
			beam.Width0 = near * share
		end
		if math.abs(beam.Width1 - far * share) > 0.001 then
			beam.Width1 = far * share
		end
	end
end

return SoftShaft
