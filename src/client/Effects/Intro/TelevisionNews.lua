--!nonstrict
--[[
	TelevisionNews: what COUNTY NEWS lays over its pictures, and who is speaking when.

	One set of it serves the studio, the street and the closet: the flag, the headline, the
	clock, the line of news along the foot, and the red LIVE. It is built once and stays where
	it is when the picture under it changes, as on a real channel.

		13.2   the red flag slides in, and where the news is from
		16.9   "Police say": the headline is typed over it
		21.3   LIVE, and the place, over the reporter's picture

	Words are kept off the edges (TelevisionParts.Safe), and the film's own captions run over the
	lowest part of the picture, higher on a phone than on a monitor. So all of it ends at 558 of
	720, higher than on a real channel, and what is under that is only picture.

	`speech` answers what a mouth has to do. The lines are IntroConfig's, with the place filled
	in; how long one takes is guessed at from its length, and a line that is cut runs to its cut.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)
local UITheme = require(Shared.Config.UITheme)

local TelevisionParts = require(script.Parent.TelevisionParts)

local box, words, layer = TelevisionParts.box, TelevisionParts.words, TelevisionParts.layer
local ease = TelevisionParts.ease

local WORDS = IntroConfig.Words
local HEAVY = UITheme.Face.Headline
local rgb = Color3.fromRGB

local RED = rgb(186, 24, 30)
local NAVY = rgb(14, 24, 52)
local WHITE = rgb(244, 244, 240)

local LEFT, RIGHT = TelevisionParts.Safe.left, TelevisionParts.Safe.right
local FLAG_AT = 13.2 -- the first words of the newsreader
local PACE = 15 -- letters a voice says in a second
local CREEP = 105 -- px a second, along the foot

local TelevisionNews = {}

--[[ The lines as they are said on this screen. ]]
function TelevisionNews.lines(place: any, wayOut: boolean): { any }
	local said = {}
	for _, line in IntroConfig.Lines do
		local text = if wayOut then IntroConfig.WayOutLines[line.id] or line.text else line.text
		text = string.gsub(text, "%%s", place.said)
		-- (A stop has to last as long as it does in speech.)
		text = string.gsub(text, "%.%.%.", "......")
		text = string.gsub(text, "([%.%?!,]) ", "%1    ")
		table.insert(
			said,
			{ id = line.id, who = line.who, at = line.at, to = line.to, text = text, cut = line.cut }
		)
	end
	return said
end

--[[ How far through a line of theirs `who` is at `t`: its text and 0 to 1, or nil when they are silent. ]]
function TelevisionNews.speech(lines: { any }, who: string, t: number): (string?, number)
	for _, line in lines do
		if line.who == who and t >= line.at and t < line.to then
			local long = line.to - line.at
			local takes = if line.cut then long + 0.2 else math.min(#line.text / PACE, long - 0.15)
			return line.text, (t - line.at) / takes
		end
	end
	return nil, 0
end

function TelevisionNews.build(parent: Instance, options: any)
	local root = layer(parent, "News")
	local place = options.place
	local up = string.upper(place.said)

	-- ── the headline ──
	local lower = layer(root, "Lower")
	local shade = box(lower, "Shade", 0, 380, 1300, 356, Color3.new(0, 0, 0))
	TelevisionParts.fade(shade, 90, { { 0, 1 }, { 0.5, 0.55 }, { 1, 0.3 } })
	local bar = box(lower, "Bar", LEFT, 456, RIGHT - LEFT, 64, WHITE)
	TelevisionParts.fade(bar, 90, nil, { { 0, WHITE }, { 1, rgb(206, 210, 218) } })
	bar.ClipsDescendants = true
	local headline = words(bar, "Headline", 20, 0, 760, 64, "", 54, rgb(18, 22, 34), HEAVY)
	local clock = box(lower, "Clock", RIGHT - 132, 456, 132, 64, NAVY)
	TelevisionParts.fade(clock, 90, nil, { { 0, rgb(255, 255, 255) }, { 1, rgb(170, 176, 200) } })
	words(clock, "Time", 0, 0, 132, 64, "10:00 PM", 31, WHITE, HEAVY, Enum.TextXAlignment.Center)

	local flag = box(lower, "Flag", LEFT, 408, 272, 48, RED)
	TelevisionParts.fade(flag, 90, nil, { { 0, WHITE }, { 1, rgb(196, 196, 196) } })
	flag.ClipsDescendants = true
	words(flag, "Breaking", 0, 0, 272, 48, WORDS.Breaking, 37, WHITE, HEAVY, Enum.TextXAlignment.Center)
	local shine = box(flag, "Shine", -90, 0, 70, 48, WHITE)
	TelevisionParts.fade(shine, 0, { { 0, 1 }, { 0.5, 0.45 }, { 1, 1 } })
	local show = box(lower, "Show", LEFT + 272, 422, 172, 34, NAVY)
	words(show, "Name", 0, 0, 172, 34, WORDS.Show, 24, rgb(206, 214, 234), HEAVY, Enum.TextXAlignment.Center)

	-- ── the line of news along the foot ──
	local foot = box(root, "Foot", LEFT, 520, RIGHT - LEFT, 38, NAVY, 0.06)
	foot.ClipsDescendants = true
	local items = {}
	for _, list in { place.ticker, IntroConfig.Ticker } do
		for _, item in list do
			table.insert(items, item)
		end
	end
	local all = table.concat(items, "     *     ")
	local creep = words(
		foot,
		"Creep",
		0,
		0,
		5200,
		38,
		all .. "     *     " .. all .. "     *     " .. all,
		25,
		rgb(236, 226, 180),
		UITheme.Face.Label
	)

	-- ── LIVE ──
	local live = layer(root, "Live")
	local badge = box(live, "Badge", LEFT, 100, 118, 50, RED)
	local lamp = box(badge, "Lamp", 14, 18, 14, 14, WHITE)
	TelevisionParts.round(lamp, 0.5)
	words(badge, "Word", 36, 0, 76, 50, WORDS.Live, 36, WHITE, HEAVY)
	local where = box(live, "Where", LEFT + 118, 100, 40 + 14 * #up, 50, NAVY, 0.12)
	if options.wayOut then
		-- "All over the county" is no place to stand in.
		where.Visible = false
	end
	words(where, "Place", 14, 0, 40 + 14 * #up, 50, up, 32, WHITE, HEAVY)

	local FROM = "NEWS FROM " .. up
	local HEAD = if options.wayOut then WORDS.HeadlineWayOut else WORDS.Headline
	-- The long one has to end before the clock.
	local headSize = if #HEAD > 30 then 48 else 56
	headline.TextSize = if #FROM > 28 then 46 else 56
	local headFrom = 16.9
	local shown = ""
	-- The warning is his face and the map: what lies over the picture goes with the studio's lamps, while nobody looks.
	local bare = nil
	for _, shot in IntroConfig.Shots do
		if shot.name == "Warning" then
			bare = shot.from - 0.1
		end
	end

	local news = { root = root }
	--[[ `live` is whether the reporter's picture is on. ]]
	function news.step(t: number, onLive: boolean)
		local since = t - FLAG_AT
		local over = since > 0 and not (bare and t >= bare)
		lower.Visible = over
		foot.Visible = over
		if over then
			local open = ease(since, 0, if options.reduced then 0.05 else 0.35)
			flag.Size = UDim2.fromOffset(272 * open, 48)
			show.Position = UDim2.fromOffset(LEFT + 272 * open, 422)
			show.BackgroundTransparency = 1 - ease(since, 0.2, 0.5)
			local wide = ease(since, 0.12, 0.55)
			bar.Size = UDim2.fromOffset((RIGHT - LEFT) * wide, 64)
			clock.Visible = wide >= 1
			local sweep = (since - 0.4) % 5
			shine.Position = UDim2.fromOffset(-80 + 620 * math.min(sweep, 1), 0)
		end
		local text = if t >= headFrom then HEAD else FROM
		local from = if t >= headFrom then headFrom else FLAG_AT + 0.35
		if text ~= shown then
			shown = text
			headline.Text = text
			headline.TextSize = if text == HEAD then headSize else if #FROM > 28 then 46 else 56
		end
		headline.MaxVisibleGraphemes = math.clamp(math.floor((t - from) * 34), 0, #text)
		creep.Position = UDim2.fromOffset(math.floor(300 - CREEP * (t - 12.9)), 0)
		live.Visible = onLive
		if onLive then
			-- Once a second, and it fades.
			lamp.BackgroundTransparency = 0.5 + 0.5 * math.cos(t * math.pi * 2)
		end
	end
	return news
end

return TelevisionNews
