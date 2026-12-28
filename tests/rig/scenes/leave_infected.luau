--[[
	leave_infected — what a zombie player of VERSUS has on the glass (UI/PlayedInfected): nothing but the others' bars
	and the picker as a ghost, with PAUSE free over it; his own health, his kind and what JUMP does with a body; what a
	hit, a death, the half time, a late arrival and LEAVE MATCH do to it. For anybody else nothing of it. On a copy of
	the tree with GameModeConfig.Versus.OwnLine = false it looks whether everything is as it was.
]]

local GA, LA = Attributes.Game, Attributes.Loadout
local Workspace = game:GetService("Workspace")
local on = require(moduleAt("shared/Config/GameModeConfig")).Versus.OwnLine

menu()
round({ wave = 3, mode = "Versus", mates = 5 })
local folder = Workspace:FindFirstChild("Infected") or newInstance("Folder", "Infected", Workspace)

local function own(): any
	local gui = playerGui:FindFirstChild("FL_PlayedInfected")
	return if gui and gui.Enabled then gui:FindFirstChild("Own", true) else nil
end
local function text(name: string): string
	return own():FindFirstChild(name, true).Text
end
local hud = playerGui.FL_Hud
local function hotbar(): boolean
	return hud:FindFirstChild("Hotbar", true).Visible
end
local function pad(): string
	local out = {}
	local gui = playerGui:FindFirstChild("FL_Touch") or playerGui:FindFirstChild("FL_TouchControls")
	for _, each in if gui and gui.Enabled then gui:GetDescendants() else {} do
		if
			each:IsA("GuiObject")
			and each.Visible
			and each.Parent.Name == "Pad"
			and each:FindFirstChildWhichIsA("UIStroke", true)
		then
			table.insert(out, each.Name)
		end
	end
	table.sort(out)
	return table.concat(out, " ")
end
local function role(name: string?)
	me:SetAttribute(PA.VersusRole, name)
	local infected = name == "Infected"
	me:SetAttribute(PA.State, if infected then "Spectating" else "Healthy")
	for _, each in { LA.PrimaryId, LA.SecondaryId, LA.MeleeId, LA.ActiveSlot } do
		me:SetAttribute(each, if infected then "" elseif each == LA.ActiveSlot then "Primary" else "M4A1")
	end
end
local function ghost()
	hear("VersusTeamChanged", { player = me, team = "Infected", side = "B" })
	hear("InfectedSpawnOptions", {
		kinds = { "Hunter", "Jockey", "Charger", "Tank" },
		respawnAt = Workspace:GetServerTimeNow() + 4,
		teammates = { { name = "Moth", kind = "Hunter" } },
	})
	run(1.2)
end
local function body(kind: string, health: number, most: number, silent: boolean?): any
	local model = newInstance("Model", kind, nil)
	P.part("HumanoidRootPart", V(2, 2, 1), V(0, 3, 0), model)
	model:SetAttribute("FL_Kind", kind)
	model:SetAttribute("FL_Health", health)
	model:SetAttribute("FL_MaxHealth", most)
	model:SetAttribute("FL_Controller", me.UserId)
	model.Parent = folder
	if not silent then
		hear("VersusTeamChanged", { player = me, team = "Infected", side = "B", kind = kind, model = model })
	end
	run(1.4)
	return model
end

-- ── a survivor ──────────────────────────────────────────────────────────────
role("Survivor")
run(0.5)
expect(own() == nil and hotbar(), "a survivor has his tiles and no such line")
local whole = pad()

-- ── a ghost ─────────────────────────────────────────────────────────────────
role("Infected")
ghost()
SHOT("ghost")
expect(own() == nil, "a ghost has no health to show")
if not on then
	expect(hotbar(), "off: the tiles are there, empty")
	body("Charger", 420, 600)
	expect(own() == nil and hotbar(), "off: a body changes nothing")
	expect(not DEVICE.touch or string.find(pad(), "Fire") ~= nil, "off: the pad is a survivor's (%s)", pad())
	expect(
		playerGui.FL_InfectedPicker:FindFirstChild("How", true) == nil,
		"off: the picker says what it said"
	)
	return
end
expect(not hotbar(), "and no tiles")
expect(pad() == "", "and none of the pad: %s", pad())
expect(
	playerGui.FL_InfectedPicker:FindFirstChild("How", true).Text == "JUMP IS YOUR ATTACK",
	"the picker says it"
)
checkFingers(playerGui.FL_InfectedPicker, "picker")
checkGlass(playerGui.FL_InfectedPicker, "picker")
if DEVICE.touch then
	local x, y, w, h = absolute(playerGui.FL_InfectedPicker:FindFirstChild("Root", true))
	for _, each in playerGui.FL_PauseButton:GetDescendants() do
		if each:IsA("TextButton") and each.Visible then
			local bx, by, bw, bh = absolute(each)
			expect(bx + bw <= x or bx >= x + w or by + bh <= y or by >= y + h, "the picker leaves PAUSE free")
		end
	end
	local screenW, screenH = ui.viewport()
	expect(y + h <= screenH, "and ends on the screen: %.0f of %.0f (%.0f)", y + h, screenH, screenW)
end

-- ── a body ──────────────────────────────────────────────────────────────────
local model = body("Charger", 600, 600)
expect(own() ~= nil, "a body has its line")
expect(
	text("Name") == "CHARGER" and text("Verb") == "CHARGE" and text("Number") == "600",
	"it says what it is"
)
local sign = own():FindFirstChild("Sign", true).Key.Text
expect(sign == if DEVICE.touch then "JUMP" elseif DEVICE.pad then "A" else "SPACE", "and the key: %s", sign)
expect(not hotbar() and pad() == if DEVICE.touch then "Jump" else "", "of the pad JUMP is left: %s", pad())
local function above(tag: string)
	local _, y = absolute(own())
	local seen = 0
	for _, each in hud:GetDescendants() do
		if string.sub(each.Name, 1, 9) == "Survivor_" and each.Visible then
			local _, py, _, ph = absolute(each)
			expect(py + ph <= y + 0.5, "%s: %s stands over it", tag, each.Name)
			seen += 1
		end
	end
	expect(seen == 4, "%s: four others (%d)", tag, seen)
end
above("body")
model:SetAttribute("FL_Health", 212.4)
run(1.5)
SHOT("body")
expect(text("Number") == "213", "a hit is on it: %s", text("Number"))
local fill = own():FindFirstChild("Fill", true)
expect(math.abs(fill.Size.X.Scale - 0.354) < 0.01, "and on the bar: %.2f", fill.Size.X.Scale)

-- ── in the pause list ───────────────────────────────────────────────────────
Registry.find("PauseController"):open()
run(0.5)
Registry.find("PauseController"):close()
run(0.5)
expect(own() ~= nil, "PAUSE and back, and it is there")

-- ── dead ────────────────────────────────────────────────────────────────────
model:SetAttribute("FL_Health", 0)
model:SetAttribute("FL_IsDead", true)
run(0.2)
expect(own() == nil and pad() == "", "dead, and it is gone at once")
ghost()
expect(own() == nil, "a ghost again")
model:Destroy()

-- ── the most there is ───────────────────────────────────────────────────────
model = body("Tank", 6000, 6000)
expect(text("Name") == "TANK" and text("Number") == "6000" and text("Verb") == "HIT", "a Tank")
SHOT("tank")
for _, each in spills(playerGui.FL_PlayedInfected) do
	expect(false, "'%s' runs over its box: %.0f in %.0f", each.object.Text, each.wide, each.room)
end

-- ── half time: the other side ───────────────────────────────────────────────
model:Destroy()
role("Survivor")
hear("VersusTeamChanged", { player = me, team = "Survivor", side = "B" })
run(0.5)
expect(own() == nil and hotbar(), "a survivor again, with his tiles")
expect(pad() == whole, "and the whole pad: %s, was %s", pad(), whole)

-- ── somebody who came in after it was said ──────────────────────────────────
role("Infected")
model = body("Hunter", 250, 250, true)
expect(own() ~= nil and text("Name") == "HUNTER" and text("Verb") == "POUNCE", "found by its mark")

-- ── and LEAVE MATCH ─────────────────────────────────────────────────────────
me:SetAttribute(PA.LeftMatch, true)
me:SetAttribute(PA.VersusRole, nil)
run(0.3)
expect(own() == nil and hotbar(), "who has left has none of it")
