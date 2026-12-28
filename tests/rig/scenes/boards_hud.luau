--[[
	boards_hud — boards on a screen (UI/BoardsController): the offer in front of an opening and what it says where
	there can be none, held and let go of, the words on a set and on the stack, a key that stays down, the count
	beside the slots, and that nothing of it is there without boards or in another mode.
]]

menu()
round({ wave = 3 })

local W = game:GetService("Workspace")
local Tags = game:GetService("CollectionService")
local GA = Attributes.Game
local prompt = Registry.find("PromptController")
local boards = Registry.find("BoardsController")
local body = me.Character
local root = body.HumanoidRootPart
W:SetAttribute(GA.Mode, "Classic")
W:SetAttribute(GA.WavePhase, "Breather")
run(0.3)

local function shown(): string
	local all = {}
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled and string.find(screen.Name, "Prompt") then
			for _, each in words(screen) do
				table.insert(all, tostring(each.object.Text))
			end
		end
	end
	return table.concat(all, " | ")
end
local function says(what: string): boolean
	return string.find(shown(), what, 1, true) ~= nil
end

--[[ This engine asks for the sphere round a part, which for a floor or a wall is everywhere. Its answer is looked
     over here by the boxes themselves, which all stand straight in this scene. ]]
do
	local box = W.GetPartBoundsInBox
	local function looked(self, frame, size, params)
		local found = {}
		for _, one in box(self, frame, size, params) do
			local off = one.Position - frame.Position
			local reach = (one.Size + size) / 2
			if math.abs(off.X) < reach.X and math.abs(off.Y) < reach.Y and math.abs(off.Z) < reach.Z then
				table.insert(found, one)
			end
		end
		return found
	end
	rawset(W, "GetPartBoundsInBox", looked)
	expect(W.GetPartBoundsInBox ~= box, "the engine keeps its own box")
end

-- A floor, a wall and a five stud gap in it, four studs ahead of the body.
local feet = root.Position - V(0, 3, 0)
local at = CFrame.new(feet)
root.CFrame = CFrame.new(root.Position)
local function part(name: string, size, offset): any
	return P.part(name, size, at * CFrame.new(offset), W)
end
part("Floor", V(80, 1, 80), V(0, -0.5, 0))
part("Wall", V(12, 9, 1), V(-8.5, 4.5, -4))
part("Wall", V(12, 9, 1), V(8.5, 4.5, -4))
W.CurrentCamera.CFrame = CFrame.new(root.Position + V(0, 1.5, 0))
run(0.6)
expect(prompt:getTarget() == nil, "nothing is offered to somebody without boards: %s", shown())
local chip = playerGui.FL_BoardsHud
expect(not chip.Enabled, "the count is there without any")

me:SetAttribute(PA.Boards, 2)
run(0.6)
print("offer: " .. shown())
expect(prompt:getTarget() == body, "one's own body is the target")
expect(
	W.CurrentCamera.ViewportSize.X < W.CurrentCamera.ViewportSize.Y
		or says("NAIL") and says("BOARDS UP") and says("2 LEFT"),
	"it offers %s",
	shown()
)
expect(chip.Enabled, "the count is not there")
local ghost = W:FindFirstChild("FL_BoardsGhost")
expect(ghost ~= nil and #ghost:GetChildren() == 4, "no pale planks")
checkGlass(chip, "count")
SHOT("offer")

-- ── nothing under the count, and the count on nothing ───────────────────────
do
	local x, y, w, h = absolute(chip:FindFirstChild("Boards", true))
	print(string.format("count: %.0f %.0f %.0f %.0f", x, y, w, h))
	local pad = 0
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled and screen ~= chip then
			for _, each in buttons(screen) do
				local button = each.object or each
				local bx, by, bw, bh = absolute(button)
				-- Sheets over the whole glass are not something one aims at.
				if bw < 400 and bx < x + w and bx + bw > x and by < y + h and by + bh > y then
					pad += 1
					print("under it: " .. button:GetFullName())
				end
			end
		end
	end
	expect(pad == 0, "%d buttons under the count", pad)
end

-- An upright phone has no room for the prompt's own words between its buttons, and never had; the pad's button is there.
local glass = W.CurrentCamera.ViewportSize
if glass.X < glass.Y then
	expect(prompt:getVerb() == "NAIL", "the pad has no NAIL")
	return
end

-- ── a real thumb on it, and what the server hears ───────────────────────────
if DEVICE.touch then
	local before = #sent
	local found
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled and string.find(screen.Name, "Prompt") then
			for _, each in screen:GetDescendants() do
				if each:IsA("GuiButton") and each.Visible and absolute(each) ~= nil then
					found = each
				end
			end
		end
	end
	expect(found ~= nil, "there is nothing to put a thumb on")
	if found then
		hold(found, 0.4)
		run(0.3)
		local began, ended = 0, 0
		for index = before + 1, #sent do
			local one = sent[index]
			if one.name == "BeginInteract" then
				began += 1
				expect(one[1] == body or (one.args and one.args[1] == body), "it holds at something else")
			elseif one.name == "CancelInteract" then
				ended += 1
			end
		end
		expect(began == 1 and ended >= 1, "a thumb held: begun %d times, let go %d times", began, ended)
	end
end

-- ── held and let go of ──────────────────────────────────────────────────────
local input = Registry.find("InputController")
local real = input.isDown
local down = false
input.isDown = function(self, action)
	return if action == self.Action.Interact then down else real(self, action)
end
local function begin()
	down = true
	hear(
		"InteractPromptChanged",
		{ visible = true, verb = "NAIL", subject = "BOARDS UP", duration = 2.4, elapsed = 0 }
	)
end
local function finish()
	hear("InteractPromptChanged", { visible = false })
end
begin()
run(0.6)
print("holding: " .. shown())
expect(says("BOARDS UP"), "it says nothing while it is held: %s", shown())
expect(W:FindFirstChild("FL_BoardsGhost") == nil, "the pale planks are there while the real ones go up")
SHOT("holding")

-- What the server puts there, and one of them on the back less.
local set = newInstance("Model")
set.Name = "Nailed Boards"
set.WorldPivot = at * CFrame.new(0, 3, -4)
local planks = {}
for index = 1, 4 do
	local plank = P.part("Plank", V(5.1, 0.9, 0.35), at * CFrame.new(0, 1.05 + (index - 1) * 1.35, -4), set)
	plank:SetAttribute(Attributes.Barricade.MaxHealth, 100)
	plank:SetAttribute(Attributes.Barricade.Health, 100)
	table.insert(planks, plank)
end
set:SetAttribute(Attributes.Boards.Done, true)
set.Parent = W
Tags:AddTag(set, Attributes.BoardsTag)
me:SetAttribute(PA.Boards, 1)
finish()
run(1.2)
print("still down: " .. shown())
expect(prompt:getTarget() == nil, "with USE still down it goes on to %s", shown())
down = false
run(0.6)
print("up: " .. shown())
expect(prompt:getTarget() == set, "the set is the target")
expect(says("TAKE DOWN") and says("THE BOARDS"), "a whole one is taken down: %s", shown())
SHOT("takedown")

planks[2]:SetAttribute(Attributes.Barricade.Health, 0)
run(0.6)
print("worn: " .. shown())
expect(says("MEND") and says("THE BOARDS"), "a broken one is mended: %s", shown())
SHOT("mend")
me:SetAttribute(PA.Boards, 0)
run(0.6)
expect(says("TAKE DOWN"), "without any it is taken down: %s", shown())
set:SetAttribute(Attributes.Boards.Done, false)
run(0.6)
expect(says("NAIL") and says("BOARDS UP"), "an unfinished one is gone on with: %s", shown())
set:Destroy()
run(0.4)

-- ── where there can be none ─────────────────────────────────────────────────
me:SetAttribute(PA.Boards, 3)
local mark = part("Mark", V(1, 1, 1), V(3, 1, -4))
mark.CanCollide, mark.CanQuery = false, false
mark:SetAttribute(Attributes.Boards.Reach, 8)
Tags:AddTag(mark, Attributes.NoBoardsTag)
for _, why in { "Start", "Goal", "Bench", "OnlyWay", "Breaks" } do
	mark:SetAttribute(Attributes.Boards.Why, why)
	run(0.5)
	print(why .. ": " .. shown())
	expect(says("NO BOARDS"), "%s says %s", why, shown())
	expect(prompt:getTarget() == nil and prompt:getVerb() == "", "%s can be pressed", why)
end
SHOT("refused")
mark:Destroy()
local friend
for _, player in game:GetService("Players"):GetPlayers() do
	if player ~= me and player.Character then
		friend = player.Character
	end
end
if friend and friend:FindFirstChild("HumanoidRootPart") then
	friend.HumanoidRootPart.CFrame = at * CFrame.new(0, 3, -4)
	friend.HumanoidRootPart.CanCollide = true
	run(0.6)
	print("a friend in it: " .. shown())
	expect(says("A CLEAR WAY") or not says("BOARDS UP"), "somebody stands in it: %s", shown())
	friend.HumanoidRootPart.CFrame = at * CFrame.new(0, 3, 60)
end
run(0.4)

-- ── the stack at the workbench ──────────────────────────────────────────────
root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, math.pi, 0)
W.CurrentCamera.CFrame = CFrame.new(root.Position + V(0, 1.5, 0)) * CFrame.Angles(0, math.pi, 0)
me:SetAttribute(PA.Boards, 1)
local bench = newInstance("Model")
bench.Name = "Gunsmith Bench"
local wall = P.part("Wall", V(10, 3, 2), at * CFrame.new(0, 1.5, 6) * CFrame.Angles(0, math.pi, 0), bench)
bench.PrimaryPart = wall
local stack = newInstance("Model")
stack.Name = "Boards"
P.part("Plank", V(3, 5, 0.3), at * CFrame.new(0, 3.5, 4), stack)
stack.WorldPivot = at * CFrame.new(0, 2.5, 4)
stack.Parent = bench
bench.Parent = W
bench:SetAttribute(Attributes.GunBench.Open, true)
Tags:AddTag(bench, Attributes.GunBenchTag)
Tags:AddTag(stack, Attributes.BoardStackTag)
run(0.6)
print("stack: " .. shown())
expect(says("TAKE") and says("BOARDS") and says("2 SETS"), "the stack says %s", shown())
SHOT("stack")
me:SetAttribute(PA.Boards, 3)
run(0.6)
print("full: " .. shown())
expect(not says("TAKE"), "with a full back it says %s", shown())
bench:SetAttribute(Attributes.GunBench.Open, false)
me:SetAttribute(PA.Boards, 0)
run(0.6)
print("shut: " .. shown())
expect(not says("TAKE"), "in a wave it says %s", shown())
bench:Destroy()

-- ── not in another mode ─────────────────────────────────────────────────────
root.CFrame = CFrame.new(root.Position)
W.CurrentCamera.CFrame = CFrame.new(root.Position + V(0, 1.5, 0))
me:SetAttribute(PA.Boards, 2)
W:SetAttribute(GA.Mode, "Campaign")
run(0.8)
expect(not says("BOARDS UP") and not chip.Enabled, "there are boards in Campaign: %s", shown())
