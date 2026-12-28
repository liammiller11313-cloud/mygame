--[[
	inventory_fit — everything that can be pressed on every page: large enough for a thumb, on the glass, on top, not
	over another; type that can be read; words that have room. With every tile picked once, and with turn=1 after the
	phone has been turned and turned back.
]]
local X = CFG.extra
local B = loadchunk(readfile(CFG.here .. "/inventory_base.luau"), "=inventory_base")()
local inv = B.inv
local gui = B.gui()
-- The sheet behind everything, and the avatar, which is held and not pressed.
local ALLOW = {
	Scrim = "a sheet",
	Figure = "the avatar",
	Title = "a kit's name, which is written over on the kit it belongs to: larger, it would take the press on the kit",
}

local function check(tag: string)
	checkFingers(gui, tag, ALLOW)
	checkGlass(gui, tag, ALLOW)
	-- The editor of the kits is older than this page and has its own measures.
	local kits = B.page("Loadout")
	for _, each in words(gui) do
		-- (And a name card's letters follow the length of the name: UI/NameCard has its own scene for that.)
		local own = each.object:IsDescendantOf(kits) or each.object:FindFirstAncestor("NameCard") ~= nil
		if not own and each.set and not each.object.TextScaled then
			local _, _, _, _, k = absolute(each.object)
			local size = each.object.TextSize * (k or 1)
			expect(size >= 8.9, "%s: '%s' is set in %.1f points", tag, each.text, size)
		end
	end
	for _, each in spills(gui) do
		if not each.object:IsDescendantOf(kits) and not each.object:FindFirstAncestor("NameCard") then
			fail(
				"%s: '%s' takes %.0f x %.0f and has %.0f x %.0f (%s)",
				tag,
				each.text,
				each.wide,
				each.high,
				each.room,
				each.tall,
				pathOf(each.object)
			)
		end
	end
	for _, each in words(gui) do
		local tray = each.object:FindFirstAncestor("Tray")
		if tray and each.set then
			expect(not each.set.cut, "%s: '%s' is cut off in the strip", tag, each.text)
		end
	end
end

local function all(tag: string, tiles: boolean)
	for _, id in B.PAGES do
		if X.only and not string.find(X.only, id, 1, true) then
			continue
		end
		inv:open(id)
		run(0.6)
		check(id .. tag)
		local page = B.page(id)
		if tiles and page:FindFirstChild("Things") then
			for _, each in B.things(page) do
				tap(each)
				run(0.05)
				check(id .. tag .. " " .. each.Face:FindFirstChild("Name").Text)
			end
		end
	end
end
all("", X.quick == nil)
if X.turn then
	local was = DEVICE
	local up = table.clone(was)
	up.w, up.h, up.left, up.right, up.top, up.bottom = was.h, was.w, 0, 0, 47, 34
	if up.w > 700 then
		up.top, up.bottom = 0, 0
	end
	for _, id in B.PAGES do
		inv:open(id)
		run(0.3)
		setDevice(up, true)
		run(0.6)
		check(id .. " turned")
		setDevice(was, true)
		run(0.6)
		check(id .. " and back")
	end
end
