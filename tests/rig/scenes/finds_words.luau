--[[
	finds_words — the words of Classic's finds on a screen: a survivor who says that they have 25 or 50 in a row, with
	the count beside the crosshair at its height, a friend's chip saying the same, the lines for the golden gun and the
	loot room's with the longest names there are, and the prompt over the gun itself. None of them covers the
	crosshair, a thumb's button, or runs off the glass.
]]

menu()
round({ wave = 7 })
guns()

local W = game:GetService("Workspace")
local CalloutConfig = require(moduleAt("shared/Config/CalloutConfig"))
local Players = game:GetService("Players")

local place: { [string]: number } = {}
for index, voice in CalloutConfig.Auto do
	place[voice.key] = index
end
expect(place.Run ~= nil and place.LongRun ~= nil, "the two moments are there")

--[[ On a glass that is higher than wide (up17, half) a round's own pieces lie over each other as they are: captions
     over the ammo, the ping under the crosshair. That is asked elsewhere, and nothing here can stand clear of it. ]]
local GLASS = { w = playerGui.FL_Hud.AbsoluteSize.X, h = playerGui.FL_Hud.AbsoluteSize.Y }

-- Every line on the screen that has `what` in it, with where it stands.
local function find(what: string): { any }
	local out = {}
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled then
			for _, each in words(screen) do
				if string.find(string.upper(tostring(each.object.Text)), string.upper(what), 1, true) then
					table.insert(out, { object = each.object, screen = screen.Name })
				end
			end
		end
	end
	return out
end

--[[ Where `what` stands: on the glass, not over the middle of it, and over no button a thumb needs in a round. Its own
     words are what counts and not its box, which is as wide as the screen. ]]
local function clear(what: string, tag: string)
	local found = find(what)
	expect(#found > 0, "%s: '%s' is on the screen", tag, what)
	for _, each in found do
		local label = each.object
		local x, y, w, h = absolute(label)
		local wide, high = math.min(label.TextBounds.X, w), math.min(label.TextBounds.Y, h)
		local left = if label.TextXAlignment == Enum.TextXAlignment.Left
			then x
			elseif label.TextXAlignment == Enum.TextXAlignment.Right then x + w - wide
			else x + (w - wide) / 2
		local top = if label.TextYAlignment == Enum.TextYAlignment.Top
			then y
			elseif label.TextYAlignment == Enum.TextYAlignment.Bottom then y + h - high
			else y + (h - high) / 2
		print(
			string.format(
				"%s: %s at %.0f, %.0f, %.0f x %.0f (%s), letters %.0f",
				tag,
				label.Text,
				left,
				top,
				wide,
				high,
				each.screen,
				label.TextSize
			)
		)
		expect(left >= 0 and left + wide <= GLASS.w + 1, "%s: it runs off the glass", tag)
		local cx, cy = GLASS.w / 2, GLASS.h / 2
		local upright = GLASS.h > GLASS.w
		expect(
			upright or left > cx + 24 or left + wide < cx - 24 or top > cy + 24 or top + high < cy - 24,
			"%s: it stands over the crosshair (%.0f, %.0f)",
			tag,
			left,
			top
		)
		if DEVICE.touch and not upright then
			for _, screen in playerGui:GetChildren() do
				if screen:IsA("ScreenGui") and screen.Enabled then
					for _, button in buttons(screen) do
						local bx, by, bw, bh = absolute(button.object or button)
						local over = left < bx + bw and left + wide > bx and top < by + bh and top + high > by
						expect(
							not over or bw * bh > GLASS.w * GLASS.h * 0.5,
							"%s: it stands over the button %s",
							tag,
							(button.object or button).Name
						)
					end
				end
			end
		end
	end
end

-- A run of my own, as it is in a wave: the count climbs, and then I say it.
local function kills(count: number)
	for _ = 1, count do
		hear("HitConfirmed", {
			region = "Torso",
			damage = 40,
			killed = true,
			isHeadshot = false,
			position = V(0, 3, -30),
			damageType = "Bullet",
			isBoss = false,
			kind = "Common",
		})
		run(0.1)
	end
end
local function say(key: string, line: number, who: any)
	hear("Callout", { player = who, auto = place[key], line = line })
	run(0.5)
end
kills(25)
say("Run", 1, me)
clear("TWENTY-FIVE", "my run")
SHOT("run_mine")
kills(25)
run(3)

-- A friend's: the caption, and the chip over them where there is room for one.
W.CurrentCamera.CFrame = CFrame.lookAt(V(4, 4.5, 4), V(4, 3, -12))
local mate
for _, each in Players:GetPlayers() do
	if each ~= me and each.Character then
		mate = mate or each
	end
end
say("LongRun", 1, mate)
clear("FIFTY! SOMEBODY", "a friend's run")
SHOT("run_friend")
run(4)

-- The golden gun.
for index, text in
	{
		"YOU FOUND THE GOLD M24 SNIPER  ·  FROSTBITE",
		"WWWWWWWWWWWWWWWWWWWW FOUND THE GOLD M24 SNIPER",
		"WWWWWWWWWWWWWWWWWWWW HAS THE NOSTALGIC PUMP",
		"NightOwl_77 FOUND THE GOLD M4A1",
		"WWWWWWWWWWWWWWWWWWWW LEFT THE GOLD M24 SNIPER BEHIND",
		"THE GOLD M24 SNIPER IS BACK WHERE IT WAS FOUND",
	}
do
	hear("Notice", { text = text, tone = "Good" })
	run(0.4)
	clear(string.sub(string.upper(text), 1, 12), "notice " .. index)
	SHOT("gold_" .. index)
	run(3.5)
end
hear("Subtitle", {
	speaker = "RADIO",
	text = "Somebody left something gold out there. It's a bit of a walk.",
	duration = 3.2,
})
run(0.5)
clear("SOMETHING GOLD", "radio")
SHOT("radio")
run(4)

-- And lying there.
W.CurrentCamera.CFrame = CFrame.new(me.Character.HumanoidRootPart.Position + V(0, 1.5, 0))
local gun = newInstance("Model", "M4A1", nil)
local body = P.part("Body", V(3, 1, 1), W.CurrentCamera.CFrame * CFrame.new(0, 0, -4), gun)
gun.PrimaryPart = body
Attributes.markPickup(gun, "Primary", "M4A1")
gun.Parent = W
run(0.6)
expect(#find("GOLD M4A1") == 0, "an ordinary one is no gold")
gun:SetAttribute(Attributes.Pickup.Gold, true)
run(0.6)
expect(Registry.find("PromptController"):getTarget() == gun, "it can be taken")
expect(GLASS.h > GLASS.w or #find("GOLD M4A1") > 0, "the prompt says GOLD M4A1")
SHOT("lying")
