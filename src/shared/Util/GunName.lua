--!strict
--[[
	GunName — what a name for a gun may be made of.

	Fourteen signs, the ones a label maker's wheel has: capitals, figures, a space and a little
	punctuation. That is a rule for the tape it is punched on, and one for the save as well: a string
	that is not UTF-8 makes every later write of a whole profile fail (LoadoutConfig.sanitiseName), and
	what is left after this is plain ASCII whatever came in.

	Both sides ask it, the box one types in and the server that is sent the text. What other people may
	read of it is another question, and Roblox's to answer (Economy/GunsmithService).
]]

local GunsmithConfig = require(script.Parent.Parent.Config.GunsmithConfig)

local GunName = {}

-- Nobody types more than this by hand, and nothing longer is looked at.
local LONGEST = 200

--[[ `raw` as it would stand on the tape, or "" when nothing of it can: what is not on the wheel is
     left out, and so are spaces at either end and more than one in a row. An apostrophe a phone has
     bent is one all the same. ]]
function GunName.clean(raw: any): string
	if typeof(raw) ~= "string" then
		return ""
	end
	local text = string.sub(raw, 1, LONGEST)
	text = string.gsub(text, "\226\128[\152\153]", "'")
	text = string.upper(text)
	text = string.gsub(text, "[^A-Z0-9 %-%.'!]", "")
	text = string.gsub(text, " +", " ")
	text = string.gsub(text, "^ ", "")
	text = string.sub(text, 1, GunsmithConfig.NameLength)
	return (string.gsub(text, " $", ""))
end

return table.freeze(GunName)
