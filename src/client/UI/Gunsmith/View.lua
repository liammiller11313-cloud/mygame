--!strict
--[[
	View — where the camera stands to see one part of the workbench, on any screen.

	The bench is a real place and the words lie on the glass in front of it, so the camera cannot simply
	look at the middle: a clipboard covers a third of a phone. A STATION says which things have to be seen
	and from how steep; the screen says which part of its glass is free. This brings the first into the
	second, as large as they go, whatever the shape of the glass is.

	It is worked out and not tried: for one direction of looking every thing that has to be seen says how
	far to the side and how far back the eye must at least be, and those are straight lines. The tighter
	of the two pairs (left and right, top and bottom) decides how far away the eye is, and in the other
	pair the things stand in the middle of what is left.

	Everything here is in the bench's own frame, in studs, and the glass in real pixels.
]]

local View = {}

View.FieldOfView = 34

export type Station = {
	-- What has to be seen: the corners of it.
	points: { Vector3 },
	-- Degrees down from level, and round from straight ahead.
	pitch: number,
	turn: number?,
	-- Where what fits loosely lies in the room it has: 0 at the top, 1 at the foot.
	down: number?,
}

export type Rect = { left: number, top: number, right: number, bottom: number }

local function box(left: number, right: number, low: number, high: number, far: number, near: number)
	local points = {}
	for _, x in { left, right } do
		for _, y in { low, high } do
			for _, z in { far, near } do
				table.insert(points, Vector3.new(x, y, z))
			end
		end
	end
	return points
end

local function join(...: { Vector3 }): { Vector3 }
	local all = {}
	for _, list in { ... } do
		table.move(list, 1, #list, #all + 1, all)
	end
	return all
end

--[[ Home shows everything but the drawer: the gun, the block with its cartridges, and as much of the
     shelf as there is room for. A drawer open puts the gun over it. The strip with a gun's name is alone
     with it. The board is a wall and is looked at from the front, and so is a gun one holds up. ]]
View.Stations = table.freeze({
	Home = {
		points = join(box(-4.2, 3.5, 0, 0.1, -1.6, 2.4), box(-3.9, 3.0, 0.5, 0.9, -2.7, -2.4)),
		pitch = 58,
		-- On a screen with height to spare: more of the shelf, and less of the dark under the bench.
		down = 0.72,
	},
	Slot = { points = box(-4.4, 3.7, -0.2, 0, -1.4, 4.6), pitch = 60, down = 0.92 },
	Name = { points = box(-3.95, 3.25, 0, 0.2, -1.5, 1.5), pitch = 62, down = 0.7 },
	Look = { points = box(-3.7, 3.0, 1.0, 3.1, 0.9, 0.9), pitch = 14 },
	Board = { points = box(-6.2, 6.2, 1.1, 6.1, -3.3, -3.3), pitch = 6 },
}) :: { [string]: Station }

--[[ The camera's place in the bench's frame. `free` is the part of the glass nothing lies on, `wide` and
     `tall` the whole of it, all from its own top left corner. ]]
function View.fit(station: Station, free: Rect, wide: number, tall: number): CFrame
	local pitch, turn = math.rad(station.pitch), math.rad(station.turn or 0)
	local face = CFrame.Angles(0, turn, 0) * CFrame.Angles(-pitch, 0, 0)
	local right, up, ahead = face.RightVector, face.UpVector, face.LookVector
	-- One stud at a distance of one is so many pixels.
	local per = tall * 0.5 / math.tan(math.rad(View.FieldOfView) * 0.5)
	local left, over = (free.left - wide * 0.5) / per, (free.right - wide * 0.5) / per
	local top, foot = (tall * 0.5 - free.top) / per, (tall * 0.5 - free.bottom) / per
	if over - left < 0.05 then
		left, over = -0.2, 0.2
	end
	if top - foot < 0.05 then
		top, foot = 0.2, -0.2
	end

	local mostRight, leastLeft, mostUp, leastDown = -math.huge, math.huge, -math.huge, math.huge
	for _, point in station.points do
		local a, b, c = point:Dot(right), point:Dot(up), point:Dot(ahead)
		mostRight = math.max(mostRight, a - over * c)
		leastLeft = math.min(leastLeft, a - left * c)
		mostUp = math.max(mostUp, b - top * c)
		leastDown = math.min(leastDown, b - foot * c)
	end
	local depth = math.min((leastLeft - mostRight) / (over - left), (leastDown - mostUp) / (top - foot))
	-- In whichever of the two there is room to spare, what is seen shares it out.
	local share = station.down or 0.5
	local across = ((mostRight + over * depth) + (leastLeft + left * depth)) * 0.5
	local lowest, highest = mostUp + top * depth, leastDown + foot * depth
	local rise = lowest + (highest - lowest) * share
	return CFrame.new(right * across + up * rise + ahead * depth) * face
end

return table.freeze(View)
