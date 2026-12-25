--!strict
--[[
	SoftShaft — a shaft of light through the air that has no edge.

	One Beam is a flat shape, as light at its border as in its middle: over a dark street it is a sheet of paper held
	up to the lamp. (The owner's pictures of a real round show it, out of the street lamp of the first film and out of
	a light tower.) There are two ways out of that. Both leave the Beam that is given as the one to switch, to widen
	and to brighten, and `follow` has the rest do the same.

	`mist` puts the picture of a puff of smoke on it, the one Roblox has itself. A puff is nothing at its border, so
	neither is the light, and in between it is a little uneven, as light in dust is. The Beam begins in the middle of the
	puff and ends before its border: full at the lamp, and thinner all the way out.

	`fill` lays more of them inside a Beam, each narrower than the one before and all of them thinner: so it is faint at
	the border, and where they all lie over one another as light as the one Beam was. From near by one can count them:
	the eight in the searchlight of the escape were eight stripes in a real picture, with a grid across them, because all
	eight went down by a shade in the same places. So it is for what the server builds and is seen from afar. (With what
	part of its picture a Beam begins is nothing that Roblox sends along to the players.)
]]

local SoftShaft = {}

local PUFF = "rbxasset://textures/particles/smoke_main.dds"

--[[ What a misty shaft is made of, the Beam that was given first. `wide` times as wide as that one: a puff's border is
     nothing, so the widest goes past it. `from` and `long`: with what part of the puff it begins, and how much of it
     there is (not the same for two of them, or their clouds would lie on one another). `light`: how much of the given
     Beam's own there is of it. `gone`: how far along the shaft it has come to nothing, where that is before its end: the
     hot start of the light, right at the lamp. The very first of it is no puff but plain, and so thin that nobody sees
     its edge: a light begins at its lamp, whatever Roblox makes of a picture. ]]
type Layer = { wide: number, light: number, from: number?, long: number?, gone: number? }
local LAYERS: { Layer } = {
	{ wide = 1, light = 0.65, from = 0.56, long = 0.26 },
	{ wide = 1.4, light = 0.75, from = 0.5, long = 0.34 },
	{ wide = 0.5, light = 0.5, from = 0.47, long = 0.12, gone = 0.6 },
	{ wide = 0.16, light = 0.35, gone = 0.22 },
}

-- How wide each of the others is, by the Beam it goes with, and with what part of its picture any of them begins.
local WIDE: { [Beam]: number } = setmetatable({}, { __mode = "k" }) :: any
local FROM: { [Beam]: number } = setmetatable({}, { __mode = "k" }) :: any

local function begin(beam: Beam)
	local from = FROM[beam]
	if from then
		beam:SetTextureOffset(from)
	end
end

-- What a Beam lets through at a point of its length, 0 to 1, and `light` of that.
local function dimmed(value: number, light: number): number
	return 1 - (1 - math.clamp(value, 0, 1)) * light
end

--[[ The others that go with `outer`. They are copies of it, so all that is to be set on that comes first. ]]
function SoftShaft.mist(outer: Beam): { Beam }
	local points = outer.Transparency.Keypoints
	local inside = {}
	-- (From the last to the first: the copies are made before the given one is changed.)
	for index = #LAYERS, 1, -1 do
		local layer = LAYERS[index]
		local beam = if index == 1 then outer else outer:Clone()
		local keys = {}
		if layer.from and layer.long then
			beam.Texture = PUFF
			beam.TextureMode = Enum.TextureMode.Stretch
			beam.TextureLength = layer.long
			beam.TextureSpeed = 0
			FROM[beam] = layer.from
			begin(beam)
		end
		if layer.gone then
			keys[1] = NumberSequenceKeypoint.new(0, dimmed(points[1].Value, layer.light))
			keys[2] = NumberSequenceKeypoint.new(layer.gone, 1)
			keys[3] = NumberSequenceKeypoint.new(1, 1)
		else
			for at, key in points do
				keys[at] = NumberSequenceKeypoint.new(key.Time, dimmed(key.Value, layer.light))
			end
		end
		beam.Transparency = NumberSequence.new(keys)
		-- Between two of its corners a Beam can only go straight from one to the other.
		beam.Segments = math.max(beam.Segments, 10)
		if beam ~= outer then
			beam.Parent = outer.Parent
			WIDE[beam] = layer.wide
			table.insert(inside, beam)
		end
	end
	SoftShaft.follow(outer, inside)
	return inside
end

--[[ `count` with the one that is given. What it lets through is shared out among them, so set that first. ]]
function SoftShaft.fill(outer: Beam, count: number): { Beam }
	local keys = {}
	for index, key in outer.Transparency.Keypoints do
		keys[index] = NumberSequenceKeypoint.new(key.Time, math.clamp(key.Value, 0, 1) ^ (1 / count))
	end
	outer.Transparency = NumberSequence.new(keys)
	outer.Segments = math.max(outer.Segments, #keys - 1)
	local inside = {}
	for index = 1, count - 1 do
		local beam = outer:Clone()
		beam.Parent = outer.Parent
		WIDE[beam] = 1 - index / count
		inside[index] = beam
	end
	SoftShaft.follow(outer, inside)
	return inside
end

-- What `outer` is now, for those that go with it. Only what has changed is written.
function SoftShaft.follow(outer: Beam, inside: { Beam })
	local on, bright = outer.Enabled, outer.Brightness
	local near, far = outer.Width0, outer.Width1
	for _, beam in inside do
		local wide = WIDE[beam] or 1
		if beam.Enabled ~= on then
			beam.Enabled = on
			if on then
				-- (Whether a Beam still knows where its picture began, once it has been off, Roblox does not say.)
				begin(outer)
				begin(beam)
			end
		end
		if beam.Brightness ~= bright then
			beam.Brightness = bright
		end
		if math.abs(beam.Width0 - near * wide) > 0.001 then
			beam.Width0 = near * wide
		end
		if math.abs(beam.Width1 - far * wide) > 0.001 then
			beam.Width1 = far * wide
		end
	end
end

return SoftShaft
