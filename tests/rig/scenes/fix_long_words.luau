--[[
	fix_long_words — words that something small lay on, or that were cut:
	every paper on THE STREET says the whole of what lies under its lamp, on a phone as well, before and after it is
	taken; NEW on a tile of INVENTORY lies on no word of that tile, whatever is new; a gun with a name of sixteen wide
	letters stays on its tag. (Run with boot=0. list=1 prints every paper.)
]]
local X = CFG.extra
local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
local ShopTag = require(moduleAt("client/UI/ShopTag"))
local FONT = require(moduleAt("shared/Config/UITheme")).Font
local Season = B.Season

-- ── THE STREET ──────────────────────────────────────────────────────────────
B.begin()
B.press(B.menu:spot("Season")[1])
run(1)

local function papers(when: string)
	local cut, count = {}, 0
	for lamp = 1, #Season.Lamps do
		-- (Only the lamps near the one that is picked are there.)
		B.page:open(lamp)
		run(0.2)
		for _, more in { false, true } do
			local paper = B.paper(lamp, more)
			local word = paper and paper.Paper:FindFirstChild("Word")
			if word and word.Text ~= "" then
				count += 1
				local size, across = word.TextSize, word.Size.X.Offset
				local wide, tall, lines = ShopTag.width(word.Text, size, FONT.Stencil), size * 1.1, 1
				if word.TextWrapped then
					-- Line by line, as they are broken.
					local line, widest = "", 0
					lines = 1
					for piece in string.gmatch(word.Text, "%S+") do
						local longer = if line == "" then piece else line .. " " .. piece
						if ShopTag.width(longer, size, FONT.Stencil) > across then
							lines += 1
							longer = piece
						end
						line = longer
						widest = math.max(widest, ShopTag.width(line, size, FONT.Stencil))
					end
					wide, tall = widest, lines * size * 1.1
				end
				if X.list then
					print(when, lamp, more, word.Text, size, math.floor(wide), across, lines)
				end
				if wide > across or tall > word.Size.Y.Offset + 2 or size < 10 then
					table.insert(
						cut,
						string.format(
							"%s (%d of %d, %d of %d, size %d)",
							word.Text,
							wide,
							across,
							tall,
							word.Size.Y.Offset,
							size
						)
					)
				end
			end
		end
	end
	expect(count >= 40, "%s: the papers were looked at: %d", when, count)
	expect(#cut == 0, "%s: papers that cut their words: %s", when, table.concat(cut, ", "))
end
papers("before")
B.watts = 3840
B.taken, B.bought = 0, 0
for lamp, each in Season.Lamps do
	B.taken = Season.with(B.taken, lamp)
	if each.more then
		B.bought = Season.with(B.bought, lamp)
	end
end
B.sync()
run(1)
papers("after")
B.page:open(26)
run(1)
SHOT("street")
B.page:close()
run(1)

-- ── INVENTORY ───────────────────────────────────────────────────────────────
local Own = require(moduleAt("client/UI/Inventory/Own"))
Own.isNew = function(): boolean
	return true
end
local inventory = Registry.find("InventoryController")
for _, id in { "Loadout", "Weapons", "Cosmetics", "Cards", "Badges", "Records" } do
	inventory:open(id)
	run(1)
	local page = playerGui.FL_Inventory:FindFirstChild("Page", true):FindFirstChild(id)
	local flags, on = 0, {}
	local list = page and page:FindFirstChild("Things")
	for _, tile in if list then list:GetChildren() else {} do
		local face = tile:FindFirstChild("Face")
		local flag = face and face:FindFirstChild("New")
		if not flag or not flag.Visible then
			continue
		end
		flags += 1
		local at, size = flag.AbsolutePosition, flag.AbsoluteSize
		for _, each in face:GetDescendants() do
			if
				each:IsA("TextLabel")
				and each.Text ~= ""
				and each.Visible
				and not each:IsDescendantOf(flag)
			then
				-- What is drawn of it, and not the box it is in.
				local ink = each.TextBounds
				local box, whole = each.AbsolutePosition, each.AbsoluteSize
				local x = if each.TextXAlignment == Enum.TextXAlignment.Center
					then box.X + (whole.X - ink.X) / 2
					elseif each.TextXAlignment == Enum.TextXAlignment.Right then box.X + whole.X - ink.X
					else box.X
				local y = box.Y + (whole.Y - ink.Y) / 2
				-- (Two pixels of a letter's foot or of the space around it are no letter covered.)
				if
					x + ink.X > at.X + 2
					and x < at.X + size.X - 2
					and y + ink.Y > at.Y + 2
					and y < at.Y + size.Y - 2
				then
					table.insert(on, each.Text)
				end
			end
		end
	end
	if X.list then
		print(id, "flags", flags, "on", #on)
	end
	expect(#on == 0, "%s: NEW lies on %s", id, table.concat(on, ", "))
	SHOT("new_" .. id)
	if id == "Cosmetics" then
		local sign = nil
		for _, tile in list:GetChildren() do
			local face = tile:FindFirstChild("Face")
			local name = face and face:FindFirstChild("Name")
			if name and name.Text == "KEEPS THE LIGHTS ON" then
				sign = tile
			end
		end
		expect(sign ~= nil, "the callsign is in the list")
		if sign then
			list.CanvasPosition = Vector2.new(0, sign.Position.Y.Offset - 60)
			run(0.6)
			SHOT("new_callsigns")
		end
	end
end

-- ── a gun's tag at the workbench ────────────────────────────────────────────
do
	local Paper = require(moduleAt("client/UI/Gunsmith/Paper"))
	local sheet = Instance.new("ScreenGui")
	sheet.Name = "TagTest"
	sheet.Parent = playerGui
	-- As narrow as the board has them on a phone, and as wide as on a computer (Gunsmith/Glass, `hook.tag:set`).
	for _, wide in { 118, 150, 190 } do
		local tag = Paper.tag(sheet)
		tag:set("WWWWWWWWWWWWWWWW", "LEVEL 12", "plain", wide, 44, nil)
		run(0.1)
		local ink = ShopTag.width(tag.name.Text, tag.name.TextSize, FONT.Stencil)
		expect(
			ink <= wide,
			"sixteen wide letters stay on a tag of %d: %d at size %d",
			wide,
			ink,
			tag.name.TextSize
		)
		tag.holder:Destroy()
	end
	sheet:Destroy()
end
