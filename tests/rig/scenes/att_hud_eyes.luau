--[[
	att_hud_eyes — what the att_hud_ scenes look with: where every word on the screen stands, and what lies on what. A
	scene takes it with E2 = loadchunk(readfile(CFG.here .. "/att_hud_eyes.luau"), "=eyes")(). Run by itself it only
	says that it loads.
]]

local eyes = {}

local W = game:GetService("Workspace")
local GA = Attributes.Game

local function plain(text: string): string
	return (string.gsub(string.gsub(text, "<[^>]+>", ""), "%s+", " "))
end
eyes.plain = plain

-- How far one can see through what a piece stands in: a CanvasGroup fades all of it.
local function veil(object): number
	local at, left = object.Parent, 1
	while at and at:IsA("GuiObject") do
		if at.ClassName == "CanvasGroup" then
			left *= 1 - at.GroupTransparency
		end
		at = at.Parent
	end
	return 1 - left
end

-- The letters of a label and not its box: { x1, y1, x2, y2 } in points of the glass.
local function letters(each): { number }
	local box, set = each.item.box, each.set
	if not set or each.item.turn then
		return each.rect
	end
	local ax, ay = each.object.TextXAlignment.Name, each.object.TextYAlignment.Name
	local wide, high = math.min(set.width, box.inW), set.height
	local x = box.inX + (box.inW - wide) * (if ax == "Left" then 0 elseif ax == "Right" then 1 else 0.5)
	local y = box.inY + (box.inH - high) * (if ay == "Top" then 0 elseif ay == "Bottom" then 1 else 0.5)
	x, y = ui.glass(x, y)
	-- A line has air over and under its letters.
	return { x, y + high * 0.12, x + wide, y + high * 0.88 }
end

--[[ Every word there is, the lowest screen first: { screen, object, text, rect, order }. ]]
function eyes.all(skip): { any }
	local out = {}
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled and not (skip and skip[screen.Name]) then
			for _, each in words(screen) do
				local text = plain(each.object.Text)
				if
					text ~= ""
					and text ~= " "
					and each.rect
					and each.object.TextTransparency < 0.6
					and veil(each.object) < 0.6
				then
					table.insert(out, {
						screen = screen.Name,
						order = screen.DisplayOrder,
						object = each.object,
						text = text,
						rect = letters(each),
					})
				end
			end
		end
	end
	return out
end

local function meet(a, b): (number, number)
	return math.min(a[3], b[3]) - math.max(a[1], b[1]), math.min(a[4], b[4]) - math.max(a[2], b[2])
end
eyes.meet = meet

-- Plates: pieces one cannot see through, with what they cover.
local function plates()
	local out = {}
	for _, screen in playerGui:GetChildren() do
		-- The dark round the edges of the glass covers nothing one reads.
		local dim = string.find(screen.Name, "Dread") or string.find(screen.Name, "Vignette")
		if screen:IsA("ScreenGui") and screen.Enabled and not dim then
			for index, item in pieces(screen) do
				local object = item.object
				local rect = seen(item)
				if
					rect
					and (rect[3] - rect[1]) < DEVICE.w * 0.9
					and object.BackgroundTransparency < 0.6
					and veil(object) < 0.6
					and (rect[3] - rect[1]) > 12
					and (rect[4] - rect[2]) > 8
				then
					table.insert(out, {
						screen = screen.Name,
						order = screen.DisplayOrder,
						object = object,
						rect = rect,
						index = index,
					})
				end
			end
		end
	end
	return out
end
eyes.plates = plates

--[[ What a round needs clear: the buttons under the thumbs, the crosshair. ]]
function eyes.needs(): { any }
	local out = {}
	if DEVICE.touch then
		for _, name in { "FL_Touch" } do
			local pad = playerGui:FindFirstChild(name)
			if pad and pad.Enabled then
				for _, each in buttons(pad) do
					-- What a thumb may miss a button by is clear and has whatever lies there anyway.
					if each.object.Name == "Reach" then
						continue
					end
					table.insert(
						out,
						{ name = each.object.Name, rect = each.rect, object = each.object, screen = name }
					)
				end
			end
		end
	end
	local x, y = DEVICE.w / 2, DEVICE.h / 2
	table.insert(out, { name = "the crosshair", rect = { x - 16, y - 16, x + 16, y + 16 } })
	return out
end

local function at(rect): string
	return string.format("%.0f,%.0f-%.0f,%.0f", rect[1], rect[2], rect[3], rect[4])
end
eyes.at = at

--[[ What lies on what: a list of lines. `allow` is a list of patterns that are meant to be. ]]
function eyes.faults(allow: any?): { string }
	local out = {}
	local function say(format, ...)
		local line = string.format(format, ...)
		for _, pattern in allow or {} do
			if string.find(line, pattern) then
				return
			end
		end
		table.insert(out, line)
	end
	local all = eyes.all()
	for i = 1, #all do
		for j = i + 1, #all do
			local a, b = all[i], all[j]
			local wide, high = meet(a.rect, b.rect)
			-- Two copies of one word are its edge or its glow.
			if wide > 2 and high > 2 and not (a.text == b.text and a.screen == b.screen) then
				say(
					"WORDS %s '%s' (%s) and %s '%s' (%s)",
					a.screen,
					a.text,
					at(a.rect),
					b.screen,
					b.text,
					at(b.rect)
				)
			end
		end
	end
	for _, need in eyes.needs() do
		for _, each in all do
			if
				not (need.object and (each.object:IsDescendantOf(need.object) or each.object == need.object))
			then
				local wide, high = meet(need.rect, each.rect)
				if wide > 2 and high > 2 and each.screen ~= "FL_Touch" then
					say("OVER %s: %s '%s' (%s)", need.name, each.screen, each.text, at(each.rect))
				end
			end
		end
	end
	for _, plate in plates() do
		for _, each in all do
			if plate.screen ~= each.screen and plate.order >= each.order then
				local wide, high = meet(plate.rect, each.rect)
				if wide > 3 and high > 3 then
					say(
						"PLATE %s %s (%s) covers %s '%s' (%s)",
						plate.screen,
						plate.object.Name,
						at(plate.rect),
						each.screen,
						each.text,
						at(each.rect)
					)
				end
			end
		end
		for _, need in eyes.needs() do
			if plate.screen ~= "FL_Touch" then
				local wide, high = meet(plate.rect, need.rect)
				if wide > 3 and high > 3 then
					say(
						"PLATE %s %s (%s) over %s",
						plate.screen,
						plate.object.Name,
						at(plate.rect),
						need.name
					)
				end
			end
		end
	end
	return out
end

function eyes.list(tag: string)
	for _, each in eyes.all() do
		print(
			string.format(
				"  [%s] %-18s %-20s '%s'",
				tag,
				each.screen,
				at(each.rect),
				string.sub(each.text, 1, 90)
			)
		)
	end
end

function eyes.find(what: string): any
	for _, each in eyes.all() do
		if string.find(string.upper(each.text), string.upper(what), 1, true) then
			return each
		end
	end
	return nil
end

--[[ Nobody puts the camera back here as Roblox's own script does, and what the game lays on it adds up. ]]
eyes.view = nil :: any
function eyes.hold(seconds: number, each: any?)
	for _ = 1, math.ceil(seconds * 10) do
		W.CurrentCamera.CFrame = eyes.view or W.CurrentCamera.CFrame
		run(0.1)
		if each then
			each()
		end
	end
end
function eyes.look(from, to)
	eyes.view = CFrame.lookAt(from, to)
	W.CurrentCamera.CFrame = eyes.view
end

-- A picture and what is wrong with it.
function eyes.shot(tag: string, allow: any?): number
	SHOT(tag)
	local faults = eyes.faults(allow)
	for _, line in faults do
		if CFG.extra.look then
			print(string.format("  <%s> %s", tag, line))
		else
			expect(false, "%s: %s", tag, line)
		end
	end
	return #faults
end

-- ── what the server says ────────────────────────────────────────────────────

function eyes.now(): number
	return W:GetServerTimeNow()
end

local goal
function eyes.job(
	id: string,
	name: string,
	noun: string,
	target: number,
	count: number,
	seconds: number,
	where: any
)
	local tags = game:GetService("CollectionService")
	if not goal then
		goal = P.part("Goal", V(12, 6, 12), CFrame.new(where), W)
		goal.Transparency, goal.CanQuery, goal.CanCollide = 1, false, false
	end
	goal.CFrame = CFrame.new(where)
	tags:AddTag(goal, Attributes.JobGoalTag)
	W:SetAttribute(GA.JobName, name)
	W:SetAttribute(GA.JobNoun, noun)
	W:SetAttribute(GA.JobTarget, target)
	W:SetAttribute(GA.JobCount, count)
	W:SetAttribute(GA.JobEndsAt, eyes.now() + seconds)
	W:SetAttribute(GA.JobId, id)
	return goal
end
function eyes.jobOver()
	W:SetAttribute(GA.JobId, "")
	if goal then
		game:GetService("CollectionService"):RemoveTag(goal, Attributes.JobGoalTag)
	end
end

function eyes.boss(kind: string, share: number, at: any)
	local model = newInstance("Model", kind, nil)
	local root = P.part("HumanoidRootPart", V(4, 6, 3), CFrame.new(at), model)
	model.PrimaryPart = root
	model:SetAttribute(Attributes.Infected.Kind, kind)
	model:SetAttribute(Attributes.Infected.MaxHealth, 6000)
	model:SetAttribute(Attributes.Infected.Health, 6000 * share)
	local folder = W:FindFirstChild("Infected") or newInstance("Folder", "Infected", W)
	model.Parent = folder
	game:GetService("CollectionService"):AddTag(model, Attributes.InfectedTag or "FL_Infected")
	return model
end

function eyes.fall(killer: string?, deaths: number?)
	if killer then
		hear("KillFeed", { killer = killer, victim = me.Name, weaponId = "", headshot = false })
	end
	me:SetAttribute(PA.Deaths, deaths or 1)
	me:SetAttribute(PA.Health, 0)
	me:SetAttribute(PA.State, "Dead")
	me.Character:FindFirstChildOfClass("Humanoid").Health = 0
end
function eyes.rise()
	me:SetAttribute(PA.Eliminated, false)
	me.Character:FindFirstChildOfClass("Humanoid").Health = 100
	me:SetAttribute(PA.Health, 82)
	me:SetAttribute(PA.State, "Healthy")
end
function eyes.wave(index: number, seconds: number?)
	local Modes = require(moduleAt("shared/Config/GameModeConfig"))
	local Classic = require(moduleAt("shared/Config/ClassicConfig"))
	local row, part = Modes.getWave(index), Classic.Stages.List[Classic.stageOf(index)]
	W:SetAttribute(GA.WaveIndex, index)
	W:SetAttribute(GA.WavePhase, "Active")
	W:SetAttribute(GA.WaveEndsAt, eyes.now() + (seconds or 50))
	hear("WaveChanged", {
		index = index,
		name = row.name,
		announcement = row.announcement,
		isBreather = false,
		endsAt = eyes.now() + (seconds or 50),
		stage = if part.from == index then part.name else nil,
	})
end

return eyes
