--!nonstrict
--[[
	IconSheet — every hotbar picture on one screen, drawn by the game's own code.

	Paste into the Roblox Studio COMMAND BAR during a Play session, with the view
	set to Client (Test tab, "Current: Client"), and press Enter. One screenshot
	then shows every weapon and item exactly as its tile draws it, with its id
	under it. Run it again to clear the screen. It changes nothing in the game.

	── THE TWO SETTINGS ────────────────────────────────────────────────────────
	WEAPON = "" draws everything. The last row is one gun in every state a tile
	has: in your hands, in your kit, downed, each enchantment, and the orange of
	a pickup held still so it can be photographed. An item this map has not shown
	yet is drawn as its plain stand-in, just as it would be on the bar.

	WEAPON = "M4A1" (any id from the first sheet) draws that one weapon every way
	it can be turned, with the number for each. Find the picture with the muzzle
	to the right and the gun the right way up, and read what is under it: that is
	the weapon's modelRotation in src/shared/Config/WeaponConfig.lua, to write in
	place of the one it has. It turns the gun on the hotbar, in your hands and in
	a teammate's together. The one with the bright border is the turn it has now.

	The four Classic Tools are different: Roblox itself puts those in the hand,
	so for one of them the number is its iconRotation, which turns its pictures
	and nothing else.

	HANDS = true draws the guns the way FIRST PERSON holds them, from the copy of
	each model that first person uses. The rule and the correction are the ones
	the hotbar has, so this sheet should look like the first. A gun that is right
	there and wrong here has two copies in the place that are built differently,
	in Assets.Weapons and in Assets.Viewmodels: see docs/WEAPON_MODELS.md. The
	Classic Tools are left out.
]]

local WEAPON = ""
local HANDS = false

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TAG = "[IconSheet]"
local GUI_NAME = "FL_IconSheet"
local GAP = 6
local MARGIN = 14

local player = Players.LocalPlayer
local playerScripts = player and player:FindFirstChild("PlayerScripts")
local client = playerScripts and playerScripts:FindFirstChild("Client")
if not client then
	print(TAG, "nothing drawn: press Play, then set the command bar's view to Client and run it again")
	return
end

--[[ A second run takes the sheet down. With other settings at the top it is a
     different sheet, so it goes straight up instead. ]]
local wanted = WEAPON .. (if HANDS then " in the hands" else "")
local old = player.PlayerGui:FindFirstChild(GUI_NAME)
if old then
	local same = old:GetAttribute("Sheet") == wanted
	old:Destroy()
	if same then
		print(TAG, "cleared")
		return
	end
end

local Shared = ReplicatedStorage.Shared
local Attributes = require(Shared.Net.Attributes)
local EnchantConfig = require(Shared.Config.EnchantConfig)
local Enums = require(Shared.Enums)
local ModelFacing = require(Shared.Util.ModelFacing)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)
local ItemIcon = require(client.UI.ItemIcon)

local COLOR, ICON = UITheme.Color, UITheme.ItemIcon
local WIDE, TALL = UITheme.Layout.HotbarSlotWidth, UITheme.Layout.HotbarSlotHeight

if WEAPON ~= "" and not WeaponConfig.get(WEAPON) then
	print(TAG, string.format("no weapon is called %q. Use an id from the full sheet, such as M4A1", WEAPON))
	return
end

local function sortedKeys(list: any): { string }
	local keys = {}
	for key in list do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

--[[ A turn as WeaponConfig wants it written. ]]
local function numbers(turn: Vector3): string
	return string.format("%d, %d, %d", turn.X, turn.Y, turn.Z)
end

--[[ Where a turn points a gun's muzzle and its top, as one word: two turns with
     the same answer are the same picture. ModelFacing answers with what the
     gun's frame does, and the gun in it does the opposite. ]]
local function facing(turn: Vector3): string
	local frame = ModelFacing.turn(turn):Inverse()
	local muzzle, top = -frame.ZVector, frame.YVector
	return string.format(
		"%d %d %d / %d %d %d",
		math.round(muzzle.X),
		math.round(muzzle.Y),
		math.round(muzzle.Z),
		math.round(top.X),
		math.round(top.Y),
		math.round(top.Z)
	)
end

--[[ Every way a box can be turned by quarter turns, 24 of them, each by its
     simplest number: the fewest angles that are not zero. ]]
local function quarterTurns(): { Vector3 }
	local all = {}
	for order, x in { 0, 180, 90, -90 } do
		for nextOrder, y in { 0, 180, 90, -90 } do
			for lastOrder, z in { 0, 180, 90, -90 } do
				local used = (if x ~= 0 then 100 else 0)
					+ (if y ~= 0 then 100 else 0)
					+ (if z ~= 0 then 100 else 0)
				table.insert(all, {
					turn = Vector3.new(x, y, z),
					cost = used + order * 16 + nextOrder * 4 + lastOrder,
				})
			end
		end
	end
	table.sort(all, function(a, b)
		return a.cost < b.cost
	end)
	local seen, turns = {}, {}
	for _, entry in all do
		local key = facing(entry.turn)
		if not seen[key] then
			seen[key] = true
			table.insert(turns, entry.turn)
		end
	end
	return turns
end

--[[ "AK-12", "AK 12" and "ak_12" are one name, as they are to the game. ]]
local function normalise(name: string): string
	return string.lower((string.gsub(name, "[%s%-_%.]", "")))
end

--[[ The model first person builds a weapon from: ViewmodelController's own
     order, its own folder first and then the world models, and in each the
     exact names before the loose ones. Or the one the hotbar's picture is of,
     which is out of the world models alone. ]]
local function handModel(definition: any, onlyWeapons: boolean?): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local names = { definition.modelName or definition.id, definition.id, definition.displayName }
	local function modelOf(entry: Instance?): Instance?
		local found = if entry and entry:IsA("Folder") then entry:FindFirstChildWhichIsA("Model") else entry
		return if found and found:IsA("Model") then found else nil
	end
	for _, folderName in if onlyWeapons then { "Weapons" } else { "Viewmodels", "Weapons" } do
		local folder = assets and assets:FindFirstChild(folderName)
		local loose = {}
		for _, name in names do
			local found = folder and modelOf(folder:FindFirstChild(name))
			if found then
				return found
			end
			loose[normalise(name)] = true
		end
		for _, child in if folder then folder:GetChildren() else {} do
			local found = if loose[normalise(child.Name)] then modelOf(child) else nil
			if found then
				return found
			end
		end
	end
	return nil
end

-- ── what goes on the sheet ──────────────────────────────────────────────────

--[[ One tile: the words under it, whether its border is lit, and what draws and
     colours it. `draw` answers false when there is no model to draw. ]]
type Tile = { text: string, lit: boolean?, draw: (any) -> boolean }

local tiles: { Tile } = {}

local function inHand(icon: any): boolean
	icon:paint(true, true, nil, 0)
	return true
end

--[[ The field in WeaponConfig that one weapon's numbers are for, what is in it now,
     and the turn a blade with nothing in it was given by the game. ]]
local field, current, edge = "modelRotation", nil, nil

if WEAPON ~= "" then
	local definition: any = WeaponConfig.get(WEAPON)
	local isTool = definition.nativeTool == true
	field = if isTool then "iconRotation" else "modelRotation"
	current = definition[field]
	--[[ A blade that would lie flat is stood on its edge by the game itself, until
	     somebody writes a number for it. So that turn is the number it has now, and
	     the ones under the pictures are what to write in place of it. ]]
	if not isTool and not current then
		local model = handModel(definition, not HANDS)
		local reading = model and ModelFacing.read(model, nil, nil, ModelFacing.isMelee(definition))
		edge = reading and reading.edge
	end
	local now = current or edge or Vector3.zero
	--[[ The way a gun is held has its modelRotation in it already. That comes off
	     again before the turn being tried goes on, so the number under a picture
	     is the whole of the field and not something to add to it. ]]
	local undo = if isTool then CFrame.identity else ModelFacing.turn(now):Inverse()
	for _, turn in quarterTurns() do
		-- Two sets of numbers can be one turn: the lit one says what the file says.
		local isNow = facing(turn) == facing(now)
		table.insert(tiles, {
			text = numbers(if isNow then now else turn),
			lit = isNow,
			draw = function(icon: any): boolean
				local try = undo * ModelFacing.turn(turn)
				if HANDS and not isTool then
					local model = handModel(definition)
					return model ~= nil and icon:preview(WEAPON, try, model) and inHand(icon)
				end
				return icon:preview(WEAPON, try) and inHand(icon)
			end,
		})
	end
elseif HANDS then
	for _, id in sortedKeys(WeaponConfig.all()) do
		local definition = WeaponConfig.get(id)
		if not definition.nativeTool then
			table.insert(tiles, {
				text = id,
				draw = function(icon: any): boolean
					local model = handModel(definition)
					return model ~= nil and icon:preview(id, Vector3.zero, model) and inHand(icon)
				end,
			})
		end
	end
else
	for _, id in sortedKeys(WeaponConfig.all()) do
		local definition = WeaponConfig.get(id)
		table.insert(tiles, {
			text = id,
			draw = function(icon: any): boolean
				return icon:set(id, definition.slot) and inHand(icon)
			end,
		})
	end
	for _, group in
		{
			{ slot = Enums.Slot.Throwable, ids = Enums.Throwable },
			{ slot = Enums.Slot.Health, ids = Enums.HealthItem },
			{ slot = Enums.Slot.Pills, ids = Enums.PillItem },
		}
	do
		for _, id in sortedKeys(group.ids) do
			table.insert(tiles, {
				text = id,
				draw = function(icon: any): boolean
					return icon:set(id, group.slot) and inHand(icon)
				end,
			})
		end
	end

	--[[ One gun in every state. The one in the player's own primary slot, so it
	     can be compared with their own bar once the sheet is cleared, or an
	     M4A1. ]]
	local held = player:GetAttribute(Attributes.Loadout.PrimaryId)
	local sample = if typeof(held) == "string" and WeaponConfig.get(held) then held else Enums.Weapon.M4A1
	local slot = WeaponConfig.get(sample).slot
	local states = {
		{ text = "in hand", paint = { true, true, nil, 0 } },
		{ text = "in the kit", paint = { false, true, nil, 0 } },
		{ text = "downed", paint = { false, false, nil, 0 } },
		{ text = "PICKUP", paint = { false, true, nil, 1 } },
	}
	for _, id in sortedKeys(Enums.Enchant) do
		local enchant = EnchantConfig.get(Enums.Enchant[id])
		if enchant then
			table.insert(states, { text = enchant.displayName, paint = { false, true, enchant.color, 0 } })
		end
	end
	for _, entry in states do
		table.insert(tiles, {
			text = entry.text,
			draw = function(icon: any): boolean
				local drawn = icon:set(sample, slot)
				icon:paint(entry.paint[1], entry.paint[2], entry.paint[3], entry.paint[4])
				return drawn
			end,
		})
	end
end

-- ── drawing it ──────────────────────────────────────────────────────────────

local gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 10000
gui:SetAttribute("Sheet", wanted)

local back = Instance.new("Frame")
back.BackgroundColor3 = COLOR.Background
back.BorderSizePixel = 0
back.Size = UDim2.fromScale(1, 1)
back.Parent = gui

--[[ As big as fits: the number of columns that leaves each tile the most room.
     Tiles are built at the hotbar's own size and scaled up together, so each
     keeps the shape, margins and light it has on the bar. ]]
local view = Workspace.CurrentCamera.ViewportSize
local columns, scale = 1, 0
for try = 1, #tiles do
	local rows = math.ceil(#tiles / try)
	local fits = math.min(
		(view.X - MARGIN * 2) / (try * (WIDE + GAP) - GAP),
		(view.Y - MARGIN * 2) / (rows * (TALL + GAP) - GAP)
	)
	if fits > scale then
		columns, scale = try, fits
	end
end

local sheet = Instance.new("Frame")
sheet.BackgroundTransparency = 1
sheet.Position = UDim2.fromOffset(MARGIN, MARGIN)
sheet.Size = UDim2.fromOffset(1, 1)
sheet.Parent = back
local grow = Instance.new("UIScale")
grow.Scale = scale
grow.Parent = sheet
gui.Parent = player.PlayerGui

local missing = {}
for index, tile in tiles do
	local frame = Instance.new("Frame")
	frame.Name = tile.text
	frame.BackgroundColor3 = COLOR.Panel
	frame.BorderSizePixel = 0
	frame.Position = UDim2.fromOffset(
		((index - 1) % columns) * (WIDE + GAP),
		math.floor((index - 1) / columns) * (TALL + GAP)
	)
	frame.Size = UDim2.fromOffset(WIDE, TALL)
	frame.Parent = sheet
	local edge = Instance.new("UIStroke")
	edge.Color = if tile.lit then COLOR.AccentBright else COLOR.Border
	edge.Thickness = if tile.lit then 2 else 1
	edge.Parent = frame

	-- The picture's box, where HudController puts it on a tile with an ammo count.
	local icon = ItemIcon.new(frame, "Icon")
	icon.holder.Position = UDim2.fromOffset(ICON.Inset, ICON.Top)
	icon.holder.Size = UDim2.new(1, -ICON.Inset * 2, 0, TALL - ICON.Top - ICON.Bottom)

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = UITheme.Font.Body
	label.Position = UDim2.new(0, 3, 1, -14)
	label.Size = UDim2.new(1, -6, 0, 11)
	label.Text = tile.text
	label.TextColor3 = if tile.lit then COLOR.AccentBright else COLOR.TextPrimary
	label.TextScaled = true
	label.ZIndex = 5
	label.Parent = frame

	if not tile.draw(icon) then
		table.insert(missing, tile.text)
		label.TextColor3 = COLOR.Danger
	end
end

print(
	TAG,
	string.format(
		"%s: %d drawn%s. Run it again to clear it",
		if WEAPON ~= ""
			then WEAPON .. " at every quarter turn"
			else (if HANDS then "the guns as first person holds them" else "every tile picture"),
		#tiles - #missing,
		if #missing > 0
			then string.format(", %d with no model (red): %s", #missing, table.concat(missing, ", "))
			else ""
	)
)
if WEAPON ~= "" then
	print(
		TAG,
		if current
			then string.format("%s is Vector3.new(%s) now", field, numbers(current))
			elseif edge then string.format(
				"it has no %s now, and the game turns it to stand on its edge by itself, which is %s",
				field,
				numbers(edge)
			)
			else string.format("it has no %s now", field),
		"- send the numbers under the picture that is the right way round"
	)
end
