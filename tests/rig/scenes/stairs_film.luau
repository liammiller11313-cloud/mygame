--[[
	stairs_film — the large SKIP of the film (IntroConfig.FirstRound = "BigSkip"), as FL_DebugTest "Intro:BigSkip" shows
	it: large enough, on the glass, on nothing that is read, all the way from the black to the title; one touch, one click,
	or a key held ends the film, and a key let go too soon does not. And beside it the usual one, which is as it was.

		how=usual      the usual SKIP all the way, for its pictures
]]

menu()
local Film = Registry.find("IntroController")
local GA = require(moduleAt("shared/Net/Attributes")).Game
local Intro = require(moduleAt("shared/Config/IntroConfig"))

local function begin(word: string): any
	me:SetAttribute(PA.Intro, nil)
	workspace:SetAttribute(GA.IntroAt, workspace:GetServerTimeNow())
	me:SetAttribute(PA.Intro, word)
	for _ = 1, 20 do
		run(0.1)
		if Film:isRunning() then
			break
		end
	end
	expect(Film:isRunning(), "%s: the film is on", word)
	return playerGui:FindFirstChild("FL_Intro")
end
-- Everything that is written on the film now, without SKIP's own.
local function lines(gui: any, skip: any): { any }
	local out = {}
	for _, each in words(gui) do
		if not each.object:IsDescendantOf(skip) then
			table.insert(out, each)
		end
	end
	return out
end
-- Said once each, however many pictures it is true of.
local told = {}
local function once(ok: any, tag: string, what: string)
	if ok or not told[what] then
		told[what] = not ok
		expect(ok, "%s: %s", tag, what)
	end
end
local function apart(gui: any, tag: string)
	local skip = gui.Scaled.Skip
	once(skip.Visible, tag, "SKIP is there")
	local x, y, wide, tall = absolute(skip)
	once(tall >= 44 and wide >= 100, tag, string.format("SKIP is %.0f x %.0f", wide, tall))
	once(
		x >= DEVICE.left and y >= DEVICE.top and x + wide <= DEVICE.w - DEVICE.right and y + tall <= DEVICE.h,
		tag,
		"SKIP is on the glass"
	)
	for _, each in lines(gui, skip) do
		-- Where the words are and not their box: the title's is as wide as the picture.
		local box, set = each.item.box, each.set
		local align = each.object.TextXAlignment.Name
		local left = box.inX
			+ (box.inW - set.width) * (if align == "Left" then 0 elseif align == "Right" then 1 else 0.5)
		local top = box.inY + (box.inH - set.height) / 2
		left, top = ui.glass(left, top)
		local over = left < x + wide and left + set.width > x and top < y + tall and top + set.height > y
		once(not over, tag, string.format("SKIP lies on %q", each.text))
	end
end
local function skipNow(gui: any, how: string)
	if how == "key" then
		local code = if DEVICE.pad then Enum.KeyCode.ButtonB else Enum.KeyCode.Space
		key(code, 0.2)
		run(0.2)
		expect(Film:isRunning(), "a key let go too soon ends nothing")
		SHOT(if gui.Scaled.Skip.AnchorPoint.Y == 0 then "let_go" else "let_go_usual")
		key(code, Intro.SkipHold + 0.3)
		run(0.1)
	else
		tap(gui.Scaled.Skip)
	end
	run(0.2)
	expect(not Film:isRunning(), "%s ends the film", how)
	run(1.5)
	expect(playerGui:FindFirstChild("FL_Intro") == nil, "and nothing of it is left")
end

local usual = CFG.extra.how == "usual"
local gui = begin(if usual then "Test" else "Test:BigSkip")
run(1)
apart(gui, "in the black")
SHOT("black")
local shown = { street = 2.5, remote = 11, dana = 29, outside = 40, title = 61.5 }
local from: number? = nil
for _ = 1, 90 * 5 do
	run(0.2)
	if not Film:isRunning() then
		break
	end
	if not from and gui.Black.BackgroundTransparency > 0.05 then
		from = os.clock()
	end
	local t = if from then os.clock() - from else -1
	apart(gui, string.format("%.1f s", t))
	for name, at in shown do
		if t >= at then
			shown[name] = nil
			SHOT(name)
		end
	end
end
expect(not Film:isRunning() and from ~= nil, "it comes to its end by itself")
run(1.5)

if not usual then
	-- A controller has nothing to touch with.
	if not DEVICE.pad then
		gui = begin("Test:BigSkip")
		run(3)
		skipNow(gui, "touch")
	end
	if not DEVICE.touch then
		gui = begin("Test:BigSkip")
		run(3)
		skipNow(gui, "key")
	end
	-- And the usual one is where it always was.
	gui = begin("Test")
	run(3)
	local skip = gui.Scaled.Skip
	local _, y, _, tall = absolute(skip)
	expect(y > DEVICE.h / 2 and tall < 70, "the usual SKIP is at the foot")
	expect(skip.AnchorPoint.Y == 1, "and stands on it")
	skipNow(gui, if DEVICE.pad then "key" else "touch")
end
