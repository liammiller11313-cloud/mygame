--!strict
--[[
	Dull — a filter in front of a Sound that takes everything sharp out of it: a shot through a suppressor
	(Shared/Util/ShotSound).

	    Dull.set(sound, definition.dull == true)   -- before every Play

	The Sounds of a gun come out of a pool, and the next one of the same Sound may be a pistol without
	anything on it. So it is said every time, and the filter is made the first time one is wanted.
]]

local Dull = {}

local NAME = "FL_Dull"

function Dull.set(sound: Sound, dull: boolean)
	local filter = sound:FindFirstChild(NAME)
	if filter and filter:IsA("EqualizerSoundEffect") then
		if filter.Enabled ~= dull then
			filter.Enabled = dull
		end
		return
	elseif not dull then
		return
	end
	local new = Instance.new("EqualizerSoundEffect")
	new.Name = NAME
	-- In decibels, below 400 hertz, up to 4,000 and over that. The crack of a shot is all in the last two.
	new.LowGain = 1
	new.MidGain = -14
	new.HighGain = -42
	new.Enabled = true
	new.Parent = sound
end

return Dull
