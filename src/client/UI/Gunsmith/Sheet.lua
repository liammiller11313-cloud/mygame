--!strict
--[[
	Sheet — what is written on the clipboard: how a gun shoots, before and after.

	Eight rows and one line. Only what a part can change is on it: no part on the bench changes the damage,
	so the sheet does not mention it. The numbers are a gun's own (GunBuild.definition), not points out of
	some hundred: a magazine holds 38, a reload takes 2.9 seconds.

	A bar says where that is between the least and the most of all the guns on the bench, and longer is
	always better, also for what is better when it is less. It is measured in shares and not in
	units, so a tenth more is as long a step on a pistol as it is on a rifle.

	Pure: numbers in, words out.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunBuild = require(Shared.Util.GunBuild)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local NewGuns = require(Shared.Util.NewGuns)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local Sheet = {}

export type Row = {
	word: string,
	-- As it is now, and as it would be: the same twice when nothing changes.
	before: string,
	after: string,
	from: number,
	to: number,
	-- 1 better, -1 worse, 0 the same.
	turn: number,
}
export type Word = { text: string, good: boolean }

local function whole(value: number): string
	return tostring(math.floor(value + 0.5))
end

type Kind = {
	word: string,
	read: (any) -> number,
	-- Less of it is better.
	less: boolean?,
	say: (value: number, fine: boolean) -> string,
}

local function degrees(value: number, fine: boolean): string
	return string.format(if fine then "%.3f°" else "%.2f°", value)
end
local function seconds(value: number, fine: boolean): string
	return string.format(if fine then "%.2f s" else "%.1f s", value)
end
local function quick(value: number, fine: boolean): string
	return string.format(if fine then "%.3f s" else "%.2f s", value)
end

local KINDS: { Kind } = {
	{
		word = "FIRE RATE",
		read = function(gun)
			return GunBuild.rate(gun)
		end,
		say = whole,
	},
	{
		word = "RANGE",
		read = function(gun)
			return gun.falloffStart
		end,
		say = whole,
	},
	{
		word = "STEADY",
		less = true,
		read = function(gun)
			return gun.recoilVertical + gun.recoilHorizontal * 0.5
		end,
		say = degrees,
	},
	{
		word = "AIMED",
		less = true,
		read = function(gun)
			return gun.spreadAim
		end,
		say = degrees,
	},
	{
		word = "FROM THE HIP",
		less = true,
		read = function(gun)
			return gun.spreadHip
		end,
		say = degrees,
	},
	{
		word = "QUICK TO AIM",
		less = true,
		read = function(gun)
			return gun.aimTime
		end,
		say = quick,
	},
	{
		word = "MAGAZINE",
		read = function(gun)
			return gun.magSize
		end,
		say = whole,
	},
	{
		word = "RELOAD",
		less = true,
		read = function(gun)
			return gun.reloadTime + gun.reloadPerShell * gun.magSize
		end,
		say = seconds,
	},
}
Sheet.Rows = #KINDS

-- The least and the most there is of each, worked out once for the guns there are.
local ends: { { number } }? = nil
local endsAt = -1
local function endsOf(): { { number } }
	if ends and endsAt == NewGuns.version() then
		return ends
	end
	local found = {}
	for index in KINDS do
		found[index] = { math.huge, -math.huge }
	end
	for weaponId in GunsmithConfig.guns() do
		local gun = WeaponConfig.get(weaponId)
		if gun then
			for index, kind in KINDS do
				local value = math.log(math.max(kind.read(gun), 1e-3))
				found[index][1] = math.min(found[index][1], value)
				found[index][2] = math.max(found[index][2], value)
			end
		end
	end
	for _, pair in found do
		-- Parts reach a little past what a gun has by itself.
		local room = math.max((pair[2] - pair[1]) * 0.06, 0.12)
		pair[1] -= room
		pair[2] += room
	end
	ends, endsAt = found, NewGuns.version()
	return found
end

local function shareOf(index: number, value: number): number
	local pair = endsOf()[index]
	local share = (math.log(math.max(value, 1e-3)) - pair[1]) / (pair[2] - pair[1])
	if KINDS[index].less then
		share = 1 - share
	end
	return math.clamp(share, 0.03, 1)
end

function Sheet.rows(before: any, after: any): { Row }
	local rows = {}
	for index, kind in KINDS do
		local a, b = kind.read(before), kind.read(after)
		local turn = 0
		if math.abs(a - b) > math.max(math.abs(a), 1e-6) * 0.002 then
			turn = if (b > a) == (kind.less ~= true) then 1 else -1
		end
		local was, is = kind.say(a, false), kind.say(b, false)
		if turn ~= 0 and was == is then
			-- Two that are not the same must not be written as if they were.
			was, is = kind.say(a, true), kind.say(b, true)
		end
		table.insert(rows, {
			word = kind.word,
			before = was,
			after = is,
			from = shareOf(index, a),
			to = shareOf(index, b),
			turn = turn,
		})
	end
	return rows
end

-- What has no row of its own: { field, more is good, what is said when there is more, and less }.
local WORDS: { { any } } = {
	{ "aimFov", false, "SEES LESS FAR", "SEES FURTHER" },
	{ "muzzleFlashSize", false, "BIG FLASH", "SMALL FLASH" },
	{ "kickback", false, "KICKS HARDER", "KICKS SOFTER" },
	{ "drawTime", false, "DRAWS SLOWER", "DRAWS FASTER" },
	{ "bloomPerShot", false, "OPENS UP", "STAYS TIGHT" },
	{ "spreadMoving", false, "WILD ON THE MOVE", "GOOD ON THE MOVE" },
	{ "aimWalkSpeedScale", true, "WALKS FASTER AIMED", "WALKS SLOWER AIMED" },
	{ "walkSpeedScale", true, "LIGHTER", "HEAVIER" },
}

--[[ The line under the rows: what else has changed, the good first. ]]
function Sheet.words(before: any, after: any): { Word }
	local good, bad = {}, {}
	if (after.quiet or 1) < (before.quiet or 1) then
		table.insert(good, { text = "HEARD LESS", good = true })
	end
	if after.laser and not before.laser then
		table.insert(good, { text = "A DOT TO AIM BY", good = true })
	end
	if (after.torch or 1) > (before.torch or 1) then
		table.insert(good, { text = "LIGHT REACHES FURTHER", good = true })
	end
	for _, row in WORDS do
		local a, b = before[row[1]], after[row[1]]
		if typeof(a) == "number" and typeof(b) == "number" and math.abs(a - b) > math.abs(a) * 0.002 then
			local more = b > a
			local isGood = more == row[2]
			local text = if row[1] == "muzzleFlashSize" and b <= 0
				then "NO FLASH"
				elseif more then row[3]
				else row[4]
			table.insert(if isGood then good else bad, { text = text, good = isGood })
		end
	end
	table.move(bad, 1, #bad, #good + 1, good)
	return good
end

return table.freeze(Sheet)
