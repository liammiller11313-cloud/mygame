--!nonstrict
--[[
	Weapons — WEAPONS in INVENTORY: every gun, blade and club somebody has.

	What came with a game pass is on top, by the pass's name and marked as theirs for good: it was paid for with real
	money, and whoever opens this page to see whether it is there sees it first. Under it what is carried first, what
	is on the hip, and what is swung.

	A gun is drawn as its owner made it at the workbench, with its paint and its parts, and has its level, the name it
	was given and the kits it is in under it. The strip puts it into one of the three.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local InventoryConfig = require(Shared.Config.InventoryConfig)
local LoadoutConfig = require(Shared.Config.LoadoutConfig)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local GunOutline = require(script.Parent.Parent.GunOutline)
local ItemIcon = require(script.Parent.Parent.ItemIcon)
local Leaf = require(script.Parent.Leaf)
local Own = require(script.Parent.Own)
local ShopTag = require(script.Parent.Parent.ShopTag)
local UiSound = require(script.Parent.Parent.UiSound)
local WeaponPreview = require(script.Parent.Parent.WeaponPreview)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith
local SHOP = UITheme.Shop

local PAGE = "Weapons"
-- The board behind the gun: most of them are black, and black on dark is a hole.
local BOARD = Color3.fromRGB(196, 184, 152)

-- "LOADOUT 1", "LOADOUT 1 AND 3", "LOADOUT 1, 2 AND 3": the word of the page they are on, and of this menu.
local function kitsText(kits: { number }): string
	if #kits == 0 then
		return ""
	elseif #kits == 1 then
		return "LOADOUT " .. kits[1]
	end
	return "LOADOUT " .. table.concat(kits, ", ", 1, #kits - 1) .. " AND " .. kits[#kits]
end

-- ── a tile ──────────────────────────────────────────────────────────────────

local function drop(tile: any)
	if tile.icon then
		tile.icon:destroy()
		tile.icon = nil
	end
end

-- Where a gun's picture is on its board.
local function hold(tile: any, icon: any)
	local board, under = tile.board.Size, tile.under or 0
	icon.holder.Position = UDim2.fromOffset(8, 7 + under)
	icon.holder.Size = UDim2.fromOffset(board.X.Offset - 8, math.max(board.Y.Offset - 6 - under, 10))
end

local MAKER = {
	size = function(_wide: number, compact: boolean): (number, number)
		return if compact then 158 else 172, if compact then 106 else 124
	end,
	build = function(tile: any)
		local face = tile.face
		local board = Widgets.frame(face, "Board", BOARD, 0.35)
		Widgets.round(board, 4)
		tile.board = board
		tile.name = Widgets.label(face, "Name", FONT.Heading, 16, SMITH.Ink)
		tile.name.TextTruncate = Enum.TextTruncate.AtEnd
		tile.line = Widgets.label(face, "Line", FONT.Body, 13, SMITH.InkSoft)
		tile.line.TextTruncate = Enum.TextTruncate.AtEnd
		tile.dot = Widgets.frame(face, "Paint", SMITH.Ink, 0)
		Widgets.round(tile.dot)
		Widgets.stroke(tile.dot, SMITH.Ink, 1).Transparency = 0.4
	end,
	paint = function(tile: any, thing: any, across: number, tall: number, compact: boolean)
		local foot = if compact then 38 else 44
		local high = tall - foot - 4
		tile.board.Position = UDim2.fromOffset(4, 4)
		tile.board.Size = UDim2.fromOffset(across - 8, high)
		-- The name it was given is its name; what it is stands under it.
		local named = thing.tag ~= nil and thing.tag ~= ""
		tile.name.Text = thing.name
		tile.dot.Visible = thing.paint ~= nil
		local dot = if thing.paint then 13 else 0
		if thing.paint then
			tile.dot.BackgroundColor3 = thing.paint.first
			tile.dot.Position = UDim2.fromOffset(across - 21, tall - foot + 6)
			tile.dot.Size = UDim2.fromOffset(dot, dot)
		end
		local room = across - 16 - (if dot > 0 then 20 else 0)
		tile.name.Position = UDim2.fromOffset(8, tall - foot + 2)
		tile.name.Size = UDim2.fromOffset(room, 20)
		ShopTag.fit(tile.name, room, if compact then 16 else 17, 12)
		local words = {}
		if thing.level then
			table.insert(words, "LEVEL " .. thing.level)
		end
		if #thing.kits > 0 then
			table.insert(words, kitsText(thing.kits))
		elseif not thing.level then
			table.insert(words, thing.class)
		end
		local line = table.concat(words, "  ·  ")
		if #words > 1 and ShopTag.width(line, 13, FONT.Body) * 1.05 > across - 16 then
			-- (Its level stands on the strip as well, the loadouts nowhere else.)
			line = words[#words]
		end
		tile.line.Text = line
		tile.line.Position = UDim2.fromOffset(8, tall - foot + 21)
		tile.line.Size = UDim2.fromOffset(across - 16, 16)
		tile.line.TextColor3 = if #thing.kits > 0 then SMITH.Better:Lerp(SMITH.Ink, 0.35) else SMITH.InkSoft
		if named and not tile.tagged then
			tile.tagged = Widgets.label(tile.face, "Tag", FONT.Stencil, 13, SMITH.Ink)
		end
		if tile.tagged then
			tile.tagged.Visible = named
			tile.tagged.Text = if named then thing.tag else ""
			tile.tagged.Position = UDim2.fromOffset(9, 7)
			tile.tagged.Size = UDim2.fromOffset(across - 60, 15)
			tile.tagged.ZIndex = 3
		end
		-- (Under the name it was given, which is at the top.)
		local top = if named then 14 else 0
		tile.under = top
		-- The painted shape of its kind until its picture is there, and for good where it has no model.
		local size = string.format("%d %d %d", across, high, top)
		if tile.outlined ~= size then
			tile.outlined = size
			if tile.outline then
				tile.outline:Destroy()
			end
			local definition = WeaponConfig.get(thing.id)
			tile.outline = GunOutline.build(
				tile.board,
				thing.id,
				if definition then definition.class else nil,
				across - 24,
				high - 14 - top
			)
			tile.outline.Position = UDim2.fromOffset(8, 7 + top)
		end
		local icon = tile.icon
		if icon then
			hold(tile, icon)
			icon:set(thing.id, thing.slot, nil, thing.text, thing.tag)
		end
		tile.outline.Visible = not (icon and icon.drawn)
	end,
	picture = function(tile: any, on: boolean)
		if not on then
			drop(tile)
			if tile.outline then
				tile.outline.Visible = true
			end
			return
		end
		local thing = tile.thing
		if not WeaponPreview.hasModel(thing.id) then
			return
		end
		local icon = ItemIcon.new(tile.face, "Picture")
		icon.plate.BackgroundTransparency = 1
		icon.viewport.BackgroundColor3 = BOARD
		icon.viewport.ImageColor3 = SHOP.RackLit
		hold(tile, icon)
		icon:set(thing.id, thing.slot, nil, thing.text, thing.tag)
		tile.icon = icon
		tile.outline.Visible = not icon.drawn
	end,
}

--[[ A weapon that is a game pass by itself. Twice as wide as the others, turning as it does in the shop, and
     beside its name stands what it does. ]]
local TURNING = {
	size = function(wide: number, compact: boolean): (number, number)
		return math.min(if compact then 250 else 300, wide), if compact then 128 else 168
	end,
	build = function(tile: any)
		local face = tile.face
		local board = Widgets.frame(face, "Board", BOARD, 0.35)
		Widgets.round(board, 4)
		tile.board = board
		tile.name = Widgets.label(face, "Name", FONT.Heading, 18, SMITH.Ink)
		tile.name.TextTruncate = Enum.TextTruncate.AtEnd
		tile.line = Widgets.label(face, "Line", FONT.Body, 13, SMITH.InkSoft)
		tile.line.TextWrapped = true
		tile.line.TextYAlignment = Enum.TextYAlignment.Top
		tile.kits = Widgets.label(face, "Kits", FONT.Body, 13, SMITH.Better:Lerp(SMITH.Ink, 0.35))
		tile.kits.TextXAlignment = Enum.TextXAlignment.Right
	end,
	paint = function(tile: any, thing: any, across: number, tall: number, compact: boolean)
		local foot = if compact then 56 else 60
		tile.board.Position = UDim2.fromOffset(4, 4)
		tile.board.Size = UDim2.fromOffset(across - 8, tall - foot - 4)
		local kits = kitsText(thing.kits)
		local room = if kits ~= "" then ShopTag.width(kits, 13, FONT.Body) + 8 else 0
		tile.name.Text = thing.name
		tile.name.Position = UDim2.fromOffset(8, tall - foot + 2)
		tile.name.Size = UDim2.fromOffset(across - 16 - room, 20)
		ShopTag.fit(tile.name, across - 16 - room, if compact then 16 else 18, 12)
		tile.kits.Text = kits
		tile.kits.Position = UDim2.fromOffset(across - 8 - room, tall - foot + 4)
		tile.kits.Size = UDim2.fromOffset(room, 18)
		tile.line.Text = if thing.does then thing.does[1] else thing.class
		tile.line.Position = UDim2.fromOffset(8, tall - foot + 23)
		tile.line.Size = UDim2.fromOffset(across - 16, foot - 24)
	end,
	picture = function(tile: any, on: boolean)
		if tile.turns then
			tile.turns:destroy()
			tile.turns = nil
		end
		if on and WeaponPreview.hasModel(tile.thing.id) then
			local turns = WeaponPreview.new(tile.board, "Turning", true)
			turns.frame.Size = UDim2.fromScale(1, 1)
			turns:setWeapon(tile.thing.id)
			tile.turns = turns
		end
	end,
}

-- ── the page ────────────────────────────────────────────────────────────────

local Weapons = {}

function Weapons.new(host: Instance, trove: any, context: any)
	local leaf: any
	leaf = Leaf.new(PAGE, host, trove, {
		sections = function(): { any }
			local groups, have, total = Own.weapons()
			local sections = {}
			if Own.isStarter() then
				table.insert(sections, { id = "Empty", note = InventoryConfig.Empty.Weapons, things = {} })
			end
			for _, group in groups do
				table.insert(sections, {
					id = group.id,
					title = group.title,
					note = if group.pack then "YOURS FOR GOOD." else nil,
					things = group.things,
					maker = if group.turning then TURNING else MAKER,
				})
			end
			table.insert(sections, {
				id = "Count",
				note = if have >= total
					then string.format(InventoryConfig.AllOfThem, total)
					else string.format(InventoryConfig.OfAll, have, total),
				things = {},
			})
			return sections
		end,
		start = function(): string?
			-- What one starts the next round with.
			local active = Own.ask("ProfileController", "getActiveIndex") or 1
			return Own.kit(active).Primary
		end,
		about = function(thing: any): any
			local words = {}
			if thing.tag ~= nil and thing.tag ~= "" then
				table.insert(words, '"' .. thing.tag .. '"')
			end
			if thing.level then
				table.insert(words, "GUN LEVEL " .. thing.level)
			end
			if thing.paint then
				table.insert(words, thing.paint.name .. " PAINT")
			end
			local parts = Own.partsOf(thing.id)
			if parts ~= "" then
				table.insert(words, parts)
			end
			if thing.does then
				table.insert(words, table.concat(thing.does, " "))
			elseif thing.pack then
				table.insert(words, "YOURS FOR GOOD")
			end
			if #words == 0 then
				table.insert(words, thing.class)
			end
			local acts = {}
			for index = 1, LoadoutConfig.MaxLoadouts do
				local inside = table.find(thing.kits, index) ~= nil
				table.insert(acts, {
					word = if inside then "IT IS IN" else "PUT IN",
					line = "loadout " .. index,
					look = if inside then "open" else "plain",
					press = function()
						if inside then
							leaf:say("IT IS IN LOADOUT " .. index .. " ALREADY.", true)
						elseif Own.putInKit(index, thing.slot, thing.id) then
							UiSound.play(AudioConfig.UI.MeleeDraw)
							leaf:say(
								string.format("YOU START WITH IT WHENEVER YOU TAKE LOADOUT %d.", index),
								true
							)
						else
							leaf:say("YOUR LOADOUTS ARE STILL LOADING.")
						end
					end,
				})
			end
			return { name = thing.name, line = table.concat(words, "  ·  "), acts = acts }
		end,
	})
	-- At the sheet's upper corner: the way to more of them.
	leaf.aside = {
		press = function()
			context.leave(function()
				Own.ask("ShopController", "open")
			end)
		end,
	}
	return leaf
end

return Weapons
