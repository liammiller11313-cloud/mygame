--!nonstrict
--[[
	PlayedInfected — a zombie player's own line in VERSUS: what they are, how much health they have left, and what
	JUMP does.

	Half of a Versus match plays the special infected, and had nothing on the glass about themselves: the four
	survivors' bars, six empty tiles and an ammo counter with a dash in it, and on a phone a whole pad of buttons for a
	gun they do not hold. That a kind's attack is on JUMP was said nowhere.

	So where a survivor has his own health, at the foot of the left column, stands theirs: the kind's name, a bar with
	its number, and under it the key with the verb. The survivors' bars go up by its height (TeamPanel.under), and the
	tiles, the counter and the balance are put away (HudController:setUnarmed). TouchController asks `padIs` what is
	left of the pad.

	Everything here is read, and nothing is decided: whose body it is, from VersusTeamChanged or, for somebody whose
	client came in after that was sent, from the mark the server has put on the body itself; the health is the body's
	own attribute. Whether the attack is ready is not shown, because the server does not say it.

	Off with GameModeConfig.Versus.OwnLine, and then none of the above happens.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Glyph = require(script.Parent.Glyph)
local RoundBar = require(script.Parent.RoundBar)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TeamPanel = require(script.Parent.TeamPanel)
local TouchLayout = require(script.Parent.TouchLayout)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize
local PA = Attributes.Player
local IA = Attributes.Infected
local KIND = Enums.Infected

-- What VersusService writes on a body somebody is driving: their UserId.
local DRIVEN_BY = "FL_Controller"

-- One word each, for what JUMP does (the kinds' own modules under server/Infected/Specials).
local VERB = {
	[KIND.Hunter] = "POUNCE",
	[KIND.Jockey] = "RIDE",
	[KIND.Charger] = "CHARGE",
	[KIND.Tank] = "HIT",
}
local ANY_VERB = "ATTACK"

local WIDTH = LAYOUT.SurvivorPanelWidth
local HEIGHT = 46
local FOOT = 26 -- the key and its verb, under the panel
local KEY_INSET = 7
local VERB_WIDTH = 58
local GAP = 5
local INSET = 14
local BAR_HEIGHT = 10
local BAR_UP = 9
local NUMBER = 46 -- the room the number has, right of the bar
local BAR_WIDTH = WIDTH - INSET * 2 - NUMBER
-- The bar follows a hit this fast, in shares of itself each second.
local FOLLOW = 2.5

local PlayedInfected = {}

local trove = Trove.new()
local player = Players.LocalPlayer

local gui: ScreenGui? = nil
local holder: Frame
local nameLabel: TextLabel
local numberLabel: TextLabel
local stripe: Frame
local barFill: Frame
local verbLabel: TextLabel
local keySign: Widgets.KeySign
local plate: Frame

local state = {
	playing = false,
	body = nil :: Model?,
	kind = "",
	health = -1,
	share = 1,
	scheme = "",
	under = 0,
	-- When a body that was not told of is looked for again.
	lookAt = 0,
}

-- Whether this player is on the zombies' side of a VERSUS that is on.
local function onTheirSide(): boolean
	return GameModeConfig.Versus.OwnLine
		and player:GetAttribute(PA.VersusRole) == Enums.Team.Infected
		and player:GetAttribute(PA.LeftMatch) ~= true
end

local function lives(body: Model?): boolean
	return body ~= nil
		and body:IsDescendantOf(Workspace)
		and body:GetAttribute(IA.IsDead) ~= true
		and (tonumber(body:GetAttribute(IA.Health)) or 0) > 0
end

--[[ The body the server says is mine, for a client that was not there to hear of it. The mark is on the model for as
     long as it is driven. ]]
local function findBody(): Model?
	local folder = Workspace:FindFirstChild("Infected")
	for _, model in if folder then folder:GetChildren() else {} do
		if model:GetAttribute(DRIVEN_BY) == player.UserId and lives(model) then
			return model
		end
	end
	return nil
end

-- ── the line ────────────────────────────────────────────────────────────────

local function build()
	local screen = Instance.new("ScreenGui")
	screen.Name = "FL_PlayedInfected"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = UITheme.DisplayOrder.Hud
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false
	screen.Parent = player:WaitForChild("PlayerGui")
	trove:add(screen)
	gui = screen

	holder = Widgets.frame(ScaleLayer.new(screen, "Scaled"), "Own", COLOR.Panel, 1)
	holder.AnchorPoint = Vector2.new(0, 1)
	holder.Size = UDim2.fromOffset(WIDTH, HEIGHT + GAP + FOOT)

	local panel = Widgets.frame(holder, "Panel", COLOR.Panel, 0.12)
	panel.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	Widgets.edge(panel, SHAPE.Row, COLOR.BorderBright)

	stripe = Widgets.frame(panel, "Stripe", COLOR.Accent)
	stripe.Position = UDim2.fromOffset(5, 9)
	stripe.Size = UDim2.fromOffset(SHAPE.StripeWidth, HEIGHT - 18)
	Widgets.round(stripe)

	nameLabel = Widgets.label(panel, "Name", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	nameLabel.Position = UDim2.fromOffset(INSET, 4)
	nameLabel.Size = UDim2.fromOffset(WIDTH - INSET * 2, TEXT.Body + 4)

	local bar = Widgets.frame(panel, "Bar", COLOR.Background, 0.2)
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.new(0, INSET, 1, -BAR_UP)
	bar.Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
	barFill = RoundBar.fill(bar, "Fill", COLOR.HealthGood)

	numberLabel = Widgets.label(panel, "Number", FONT.Numeric, TEXT.Body, COLOR.TextPrimary)
	numberLabel.AnchorPoint = Vector2.new(1, 0.5)
	numberLabel.Position = UDim2.new(1, -INSET, 1, -(BAR_UP + BAR_HEIGHT / 2))
	numberLabel.Size = UDim2.fromOffset(NUMBER - 4, TEXT.Body + 4)
	numberLabel.TextXAlignment = Enum.TextXAlignment.Right

	-- Behind the key and its verb is the street, so both stand on a plate, as long as they are (writeKey).
	plate = Widgets.frame(holder, "Attack", COLOR.Panel, 0.2)
	plate.Position = UDim2.fromOffset(0, HEIGHT + GAP)
	Widgets.edge(plate, SHAPE.Tile)
	keySign = Widgets.keySign(plate, "Sign")
	keySign.box.AnchorPoint = Vector2.new(0, 0.5)
	keySign.box.Position = UDim2.new(0, KEY_INSET, 0.5, 0)
	verbLabel = Widgets.label(plate, "Verb", FONT.Heading, TEXT.Body, COLOR.AccentBright)
end

-- The key and the word after it. A finger has no key: there it is the button's own name.
local function writeKey()
	local input = Registry.find("InputController")
	local scheme = if input and typeof(input.getScheme) == "function" then input:getScheme() else "Desktop"
	local key = if scheme == "Touch" then "" else Glyph.forAction("Jump", scheme, input)
	local from = KEY_INSET * 2 + keySign.say(if key == "" then "JUMP" else key)
	verbLabel.Text = PlayedInfected:getVerb()
	verbLabel.Position = UDim2.fromOffset(from, 0)
	verbLabel.Size = UDim2.new(1, -(from + KEY_INSET), 1, 0)
	plate.Size = UDim2.fromOffset(from + VERB_WIDTH + KEY_INSET, FOOT)
	state.scheme = scheme
end

local function writeHealth(share: number, health: number)
	barFill.Size = RoundBar.size(share, BAR_WIDTH / BAR_HEIGHT)
	barFill.BackgroundColor3 = UITheme.getHealthColor(share)
	if health ~= state.health then
		state.health = health
		numberLabel.Text = tostring(math.ceil(health))
	end
end

local function shareOf(body: Model): (number, number)
	local health = math.max(tonumber(body:GetAttribute(IA.Health)) or 0, 0)
	local most = math.max(tonumber(body:GetAttribute(IA.MaxHealth)) or health, 1)
	return math.clamp(health / most, 0, 1), health
end

local function place()
	if gui then
		holder.Position = UDim2.new(0, LAYOUT.ScreenMargin, 1, -TouchLayout.panelFoot(TouchLayout.now()))
	end
end

-- Tells the HUD what to put away and how far up its bars go. Only as one of the two changes.
local function tellHud(playing: boolean, under: number)
	if playing == state.playing and under == state.under then
		return
	end
	state.playing, state.under = playing, under
	TeamPanel.under = under
	local hud = Registry.find("HudController")
	if hud then
		hud:setUnarmed(playing)
	end
end

local function take(body: Model?)
	if body == state.body then
		return
	end
	state.body = body
	if not body then
		return
	end
	local kind = body:GetAttribute(IA.Kind)
	state.kind = if typeof(kind) == "string" then kind else body.Name
	local definition = InfectedConfig.get(state.kind)
	nameLabel.Text = string.upper(if definition then definition.displayName else state.kind)
	stripe.BackgroundColor3 = if definition then definition.outlineColor else COLOR.Accent
	state.health = -1
	state.share = shareOf(body)
	writeKey()
	place()
end

local function step(dt: number)
	if not gui then
		return
	end
	local playing = onTheirSide()
	local body = state.body
	if body and not (playing and lives(body)) then
		body = nil
	end
	if playing and not body and os.clock() >= state.lookAt then
		state.lookAt = os.clock() + 1
		body = findBody()
	end
	take(body)
	tellHud(playing, if body then HEIGHT + GAP + FOOT + LAYOUT.SurvivorPanelGap else 0)

	local hud = Registry.find("HudController")
	local shown = body ~= nil and hud ~= nil and hud:isVisible()
	if gui.Enabled ~= shown then
		gui.Enabled = shown
	end
	if not body then
		return
	end
	local want, health = shareOf(body)
	if want ~= state.share or health ~= state.health then
		local by = FOLLOW * dt
		state.share += math.clamp(want - state.share, -by, by)
		writeHealth(state.share, health)
	end
	local input = Registry.find("InputController")
	if input and typeof(input.getScheme) == "function" and input:getScheme() ~= state.scheme then
		writeKey()
	end
end

-- ── what others ask ─────────────────────────────────────────────────────────

-- What JUMP does for the body this player has, in one word, or "" without one.
function PlayedInfected:getVerb(): string
	return if state.body then VERB[state.kind] or ANY_VERB else ""
end

--[[ What is left of a touchscreen's pad for a zombie player: nil for anybody else, whose pad is not this file's; else
     whether the button for `action` stays. JUMP does, while there is a body it does something for. ]]
function PlayedInfected:padHas(action: string): boolean?
	if not state.playing then
		return nil
	end
	return action == "Jump" and state.body ~= nil
end

function PlayedInfected:init()
	if GameModeConfig.Versus.OwnLine then
		build()
	end
end

function PlayedInfected:start()
	if not gui then
		return
	end
	trove:add(TouchLayout.onChanged(place))
	trove:connect(Remotes.Event.VersusTeamChanged.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" or payload.player ~= player then
			return
		end
		-- The side comes as an attribute as well, which may be a moment behind this. step waits for it.
		state.lookAt = 0
		if typeof(payload.model) == "Instance" and payload.model:IsA("Model") and onTheirSide() then
			take(payload.model)
		end
	end)
	trove:connect(RunService.RenderStepped, step)
end

Registry.register("PlayedInfected", PlayedInfected)

return PlayedInfected
