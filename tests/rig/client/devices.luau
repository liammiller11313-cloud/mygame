--[[
	devices — the nine screens the game is looked at on.

	w, h is the whole glass in points, left..bottom what the phone keeps for its notch and its bar. `form` is what
	is in the player's hands. `keyboard` is false on a tablet: a TextBox brings up the one on the glass.
	`dsf` is how many pixels of the picture a point becomes.
]]

local function device(
	w: number,
	h: number,
	form: string,
	left: number?,
	top: number?,
	right: number?,
	bottom: number?
)
	return {
		w = w,
		h = h,
		left = left or 0,
		top = top or 0,
		right = right or 0,
		bottom = bottom or 0,
		touch = form == "touch",
		pad = form == "pad",
		mouse = form ~= "touch",
		keyboard = form ~= "touch",
		-- Roblox's own bar, the same height on all of them.
		topbar = 58,
		dsf = if w < 1000 then 2 else 1,
	}
end

return {
	pc1080 = device(1920, 1080, "mouse"),
	pcpad = device(1920, 1080, "pad"),
	ipad9 = device(1080, 810, "touch"),
	ipad10 = device(1180, 820, "touch"),
	iphone14 = device(844, 390, "touch", 47, 0, 47, 21),
	e17 = device(844, 390, "touch", 59, 0, 59, 21),
	up17 = device(390, 844, "touch", 0, 47, 0, 34),
	half = device(590, 820, "touch"),
	small = device(640, 360, "touch"),
}
