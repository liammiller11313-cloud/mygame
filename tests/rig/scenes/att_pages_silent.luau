--[[
	att_pages_silent — the server never answers a press. Buying a gun, taking a gift, buying paint, a code, a mode, PLAY
	NOW, a note to the maker: each is pressed, waits, says something in the end, and can be pressed again.
	Run with boot=0.
]]
local X = CFG.extra
local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
local GuiService = game:GetService("GuiService")
guns()
B.begin()
function B.answer() end
local find = Registry.find

local function count(remote: string): number
	local n = 0
	for _, each in sent do
		n += if each.name == remote then 1 else 0
	end
	return n
end
-- The button that carries this word, wherever it stands on this screen.
local function worded(gui, pattern: string)
	-- (The lamps on THE STREET say TAKE IT too. The button is on the card.)
	for _, each in words(gui) do
		if string.find(each.object.Text, pattern) and not string.find(pathOf(each.object), "Hanging") then
			local at = each.object
			while at and at ~= gui do
				if at:IsA("GuiButton") then
					return at
				end
				at = at.Parent
			end
		end
	end
	return nil
end
local function silent(name: string, gui, pattern: string, remote: string, wait: number, again: string?)
	local button = worded(gui, pattern)
	if not expect(button, "%s: there is a button to press", name) then
		return
	end
	tap(button)
	run(0.6)
	expect(count(remote) == 1, "%s: one press sends one %s (%d)", name, remote, count(remote))
	-- Hammered while it waits.
	for _ = 1, 4 do
		local now = worded(gui, pattern)
		-- (A button that is switched off while it waits is one way of waiting.)
		if now and now.Active and now.Selectable then
			tap(now)
		end
		run(0.2)
	end
	print(string.format("%s: hammered, %d sent", name, count(remote)))
	run(wait)
	local later = worded(gui, again or pattern)
	expect(later, "%s: after %d seconds of silence there is something to press again", name, wait)
	if later then
		local before = count(remote)
		tap(later)
		run(0.6)
		expect(
			count(remote) == before + 1,
			"%s: and a press asks again (%d after %d)",
			name,
			count(remote),
			before
		)
	end
	if X.shots then
		SHOT(string.gsub(name, "%W", ""))
	end
	run(wait)
end

find("SeasonController"):open()
run(1.5)
silent("a gift", playerGui.FL_Season, "^TAKE", "TakeGift", 9)
find("SeasonController"):close()
run(0.6)

local row = find("ShopController")
row:open()
run(1)
for _, each in buttons(playerGui.FL_Shop) do
	if each.object.Name == "PPSH" or string.find(each.object.Name, "PPSh") then
		tap(each.object)
	end
end
run(0.4)
silent("a gun", playerGui.FL_Shop, "^BUY", "PurchaseItem", 8)
row:close()
run(0.6)

find("CodesController"):open()
run(0.8)
local box = playerGui.FL_Codes_Panel:FindFirstChildWhichIsA("TextBox", true)
box.Text = "SOMETHING"
run(0.2)
silent("a code", playerGui.FL_Codes_Panel, "^REDEEM", "RedeemCode", 8)
find("CodesController"):close()
run(0.6)

find("FeedbackController"):tell()
run(0.8)
box = playerGui.FL_Feedback:FindFirstChildWhichIsA("TextBox", true)
if DEVICE.touch or not DEVICE.pad then
	box.Text = "I like the street"
	run(0.3)
	silent("a note", playerGui.FL_Feedback, "^SEND$", "SendFeedback", 17)
end
find("FeedbackController"):close()
run(0.6)

tap(find("MainMenuController"):spot("Play")[1])
run(1.5)
silent("a mode", playerGui.FL_MainMenu, "^CAMPAIGN", "RequestMode", 16)
expect(GuiService.SelectedObject ~= nil or not DEVICE.pad, "the controller stands on something at the end")
