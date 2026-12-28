-- everything that can be pressed: large enough, on the glass, on top, not over another; type that can be read; a phone that turns
local X = CFG.extra
local B = loadchunk(readfile(X.t .. "/base.luau"), "=base")()
local expect, inv, gui = B.expect, B.inv, B.gui()
local touch = DEVICE.touch
local function shown(o) while o and o ~= gui do if o:IsA("GuiObject") and not o.Visible then return false end o = o.Parent end return true end
local function rect(o) local x, y, w, h = absolute(o) return { x, y, x + w, y + h } end
local function scroller(o) local p = o.Parent while p and p ~= gui do if p.ClassName == "ScrollingFrame" then return p end p = p.Parent end end
local function check(tag)
	local W, H = DEVICE.w, DEVICE.h
	local all = {}
	for _, o in gui:GetDescendants() do
		if (o.ClassName == "TextButton" or o.ClassName == "TextBox") and o.Name ~= "Scrim" and o.Name ~= "Figure" and shown(o) then
			local r, s = rect(o), scroller(o)
			if s then local c = rect(s) if r[2] < c[2] - 1 or r[4] > c[4] + 1 then continue end end
			table.insert(all, { o, r })
			local w, h = r[3] - r[1], r[4] - r[2]
			if touch and o.ClassName == "TextButton" then expect(w >= 41.5 and h >= 41.5, "%s: %s is %.0f x %.0f", tag, o.Name, w, h) end
			expect(r[1] >= DEVICE.left - 1 and r[3] <= W - DEVICE.right + 1 and r[2] >= DEVICE.top - 1 and r[4] <= H + 1, "%s: %s is on the glass (%.0f,%.0f..%.0f,%.0f)", tag, o.Name, r[1], r[2], r[3], r[4])
			-- not under Roblox's own two buttons
			local bx = DEVICE.left + 12
			if DEVICE.topbar > 0 then expect(not (r[1] < bx + 142 and r[2] < 53 and r[3] > bx), "%s: %s is clear of Roblox's buttons (%.0f,%.0f)", tag, o.Name, r[1], r[2]) end
		end
	end
	for i = 1, #all do for j = i + 1, #all do
		local a, b = all[i][2], all[j][2]
		if all[i][1]:IsDescendantOf(all[j][1]) or all[j][1]:IsDescendantOf(all[i][1]) then continue end
		local over = math.min(math.min(a[3], b[3]) - math.max(a[1], b[1]), math.min(a[4], b[4]) - math.max(a[2], b[2]))
		if over > 3 then expect(false, "%s: %s over %s by %.0f", tag, all[i][1].Name, all[j][1].Name, over) end
	end end
	for _, l in gui:GetDescendants() do
		if (l.ClassName == "TextLabel") and l.Text ~= "" and shown(l) then
			local _, _, w, h, k = absolute(l)
			local least = if B.page("Loadout").Visible and l:IsDescendantOf(B.page("Loadout")) then 0 else 8.9
			if l.TextTransparency < 1 and not l.TextScaled then expect(l.TextSize * k >= least, "%s: '%s' is set in %.1f px", tag, l.Text, l.TextSize * k) end
		end
	end
	-- the sheet's own words fit
	local page
	for _, p in B.find("Page"):GetChildren() do if p.Visible then page = p end end
	if page and page:FindFirstChild("Tray") then
		local t = page.Tray
		local line = t.Line
		local x, y, w, h, k = absolute(line)
		local need = game:GetService("TextService"):GetTextSize(line.Text, line.TextSize, line.Font, Vector2.new(9999, 100)).X * k
		expect(need <= w * math.max(math.floor(h / (line.TextSize * k * 1.05)), 1) * 0.97 + 2, "%s: '%s' has room (%.0f in %.0f x %.0f)", tag, line.Text, need, w, h)
	end
end
for _, id in { "Loadout", "Weapons", "Cosmetics", "Cards", "Badges", "Records" } do
	inv:open(id) run(0.8) check(id)
	if id == "Weapons" or id == "Badges" or id == "Cosmetics" or id == "Cards" then
		local list = B.page(id).Things
		local cells = {} for _, b in list:GetChildren() do if b.Name == "Thing" then table.insert(cells, b) end end
		for _, b in cells do tap(b) run(0.02) check(id .. " " .. (function() for _, c in b.Face:GetChildren() do if c.ClassName == "TextLabel" and c.TextSize >= 12 then return c.Text end end end)()) end
	end
end
if X.turn then
	local was = DEVICE
	local up = table.clone(DEVICE) up.w, up.h, up.left, up.right, up.top, up.bottom = was.h, was.w, 0, 0, 47, 34
	if up.w > 700 then up.top, up.bottom = 0, 0 end
	for _, id in { "Loadout", "Weapons", "Cosmetics", "Cards", "Badges", "Records" } do
		inv:open(id) run(0.3)
		setDevice(up, true) run(0.6) check(id .. " turned") if id == "Cards" then SHOT("turned_" .. id) end
		setDevice(was, true) run(0.6) check(id .. " and back")
	end
end
B.done()
