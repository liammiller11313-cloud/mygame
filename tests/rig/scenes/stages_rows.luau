--[[
	stages_rows — the two new bests on INVENTORY's RECORDS: both rows are there, whole, with what the profile says, and
	with a line instead of a number for somebody who has none yet.
]]
local B = loadchunk(readfile(CFG.here .. "/inventory_base.luau"), "=inventory_base")()

local function values(): { [string]: any }
	local out, rows = {}, {}
	for _, each in B.page("Records").Record:GetChildren() do
		if each.Name == "Name" or each.Name == "Value" then
			rows[each.Position.Y.Offset] = rows[each.Position.Y.Offset] or {}
			rows[each.Position.Y.Offset][each.Name] = each
		end
	end
	for _, row in rows do
		-- A ladder has a Value and no Name.
		if row.Name and row.Value then
			out[row.Name.Text] = row.Value
		end
	end
	return out
end

B.inv:open("Records")
run(0.8)
local rows = values()
expect(rows["LONGEST RUN"] and rows["LONGEST RUN"].Text == "—", "none yet")
expect(rows["MOST KILLS IN A ROUND"] and rows["MOST KILLS IN A ROUND"].Text == "—", "nor of these")
B.lifetime.bestRun = 1041
B.lifetime.bestKills = 11212
B.sync()
run(0.8)
rows = values()
expect(rows["LONGEST RUN"].Text == "1,041", "%s", rows["LONGEST RUN"].Text)
expect(rows["MOST KILLS IN A ROUND"].Text == "11,212", "%s", rows["MOST KILLS IN A ROUND"].Text)
local list = B.page("Records").Record
list.CanvasPosition = Vector2.new(0, rows["LONGEST RUN"].Position.Y.Offset - 90)
run(0.3)
for name, value in rows do
	expect(value.TextFits ~= false, "%s: %s fits", name, value.Text)
end
SHOT("rows")
