--!nonstrict
--[[
	Cosmetics — COSMETICS in INVENTORY: paint and charms for a gun, and the color, the callsign and the accent of a
	name. One shelf for each, with what is theirs first and what they could still have after it.

	What goes on a player is put on here. What goes on a gun is not: a paint is laid on at the workbench, on one
	certain gun, so the strip leads there. A color is bought here, for the same Scrip as the name cards next door. A
	callsign or an accent comes from the pass or from the service record, and the strip says how.

	What lies on the street of THE LONG NIGHT says under which lamp instead of what it costs, and its strip leads there
	(UI/SeasonWord). The colors of a flashlight are all from there: without a season, and without having one, that shelf
	is not here.

	Name colors are tried on while they are picked, on the card at the avatar's feet.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local InventoryConfig = require(Shared.Config.InventoryConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local UITheme = require(Shared.Config.UITheme)

local Covering = require(script.Parent.Parent.Covering)
local Leaf = require(script.Parent.Leaf)
local Own = require(script.Parent.Own)
local ShopTag = require(script.Parent.Parent.ShopTag)
local Store = require(script.Parent.Store)
local ThingPicture = require(script.Parent.Parent.ThingPicture)
local UiSound = require(script.Parent.Parent.UiSound)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith

local PAGE = "Cosmetics"
local BOARD = Color3.fromRGB(196, 184, 152)
-- What a name is written on elsewhere in the game: a color is judged on that and not on paper.
local DARK = Color3.fromRGB(30, 28, 24)

local SCRIP = ProgressionConfig.CurrencyName

-- ── the pictures ────────────────────────────────────────────────────────────

-- What a paint and a charm look like is UI/ThingPicture's, which THE STREET shows the same things with.
local coat, hang = ThingPicture.coat, ThingPicture.hang

-- The wall a flashlight's color is shown on.
local WALL = Color3.fromRGB(23, 21, 19)

--[[ A flashlight's color as one sees it in a round: a pool of light on a dark wall, whitest in the middle, and the
     lamp it comes from. ]]
local function pool(board: GuiObject, color: Color3, wide: number, tall: number)
	board.BackgroundColor3 = WALL
	board.BackgroundTransparency = 0
	board.ClipsDescendants = true
	-- The joints of a wall, which show where the light falls.
	for row = 1, 3 do
		local joint = Widgets.frame(board, "Joint", Color3.fromRGB(8, 7, 6), 0.35)
		joint.Position = UDim2.fromOffset(0, math.floor(tall * row / 4))
		joint.Size = UDim2.fromOffset(wide, 1)
	end
	local x, y = wide * 0.56, tall * 0.48
	for index, ring in { { 1.18, 0.88 }, { 0.92, 0.8 }, { 0.68, 0.66 }, { 0.44, 0.45 }, { 0.22, 0.3 } } do
		local size = tall * ring[1]
		local tone = if index >= 4
			then color:Lerp(Color3.fromRGB(255, 255, 255), (index - 3) * 0.3)
			else color
		local disc = Widgets.frame(board, "Pool", tone, ring[2])
		disc.Size = UDim2.fromOffset(size * 1.16, size)
		disc.Position = UDim2.fromOffset(x - size * 0.58, y - size * 0.5)
		Widgets.round(disc)
	end
	-- The flashlight, from the side: a grip, a head and its glass. (Level: what is turned is not cut off by the list.)
	local lamp = Widgets.frame(board, "Lamp", WALL, 1)
	lamp.Size = UDim2.fromOffset(34, 14)
	lamp.Position = UDim2.fromOffset(6, tall - 20)
	for _, piece in
		{
			{ 0, 4, 21, 7, Color3.fromRGB(74, 70, 64) },
			{ 20, 2, 9, 11, Color3.fromRGB(104, 98, 88) },
			{ 29, 2, 3, 11, color },
		}
	do
		local part = Widgets.frame(lamp, "Piece", piece[5], 0)
		part.Position = UDim2.fromOffset(piece[1], piece[2])
		part.Size = UDim2.fromOffset(piece[3], piece[4])
		Widgets.round(part, 2)
	end
end

-- ── a tile ──────────────────────────────────────────────────────────────────

local function drawPicture(tile: any, thing: any, wide: number, tall: number)
	local shape = string.format("%d %d", wide, tall)
	if thing.kind == "Charm" then
		return
	elseif tile.drawn == shape then
		return
	end
	tile.drawn = shape
	tile.board:ClearAllChildren()
	Widgets.round(tile.board, 4)
	if thing.kind == "Paint" then
		coat(tile.board, thing.entry, wide, tall)
		return
	elseif thing.kind == "Light" then
		pool(tile.board, thing.color, wide, tall)
		return
	end
	tile.board.BackgroundColor3 = DARK
	tile.board.BackgroundTransparency = 0
	local word = Widgets.label(
		tile.board,
		"Word",
		if thing.kind == "Callsign" then FONT.Stencil else FONT.Heading,
		19,
		thing.color or SMITH.Chalk
	)
	word.TextXAlignment = Enum.TextXAlignment.Center
	word.Position = UDim2.fromOffset(6, 0)
	word.Size = UDim2.fromOffset(wide - 12, tall)
	word.Text = if thing.kind == "Callsign"
		then thing.name
		else string.upper(game:GetService("Players").LocalPlayer.DisplayName)
	word.TextTruncate = Enum.TextTruncate.AtEnd
	ShopTag.fit(word, wide - 14, 20, 12)
	if thing.kind == "Callsign" then
		--[[ A callsign is stamped, and that type is a good deal wider than the one `fit` measures in. A long one goes on two
		     lines rather than be cut: KEEPS THE LIGHTS ON is the whole of what one gets. ]]
		local size = math.floor(20 * (wide - 16) / math.max(ShopTag.width(thing.name, 20, FONT.Stencil), 1))
		word.TextWrapped = size < 13
		word.TextSize = if size < 13 then 15 else math.min(size, 20)
	end
end

local function lineOf(thing: any): string
	if thing.have then
		if thing.kind == "Paint" or thing.kind == "Charm" then
			return "YOURS"
		end
		return if Own.worn(thing.kind) == thing.id then "WORN" else "YOURS"
	elseif thing.tier then
		return "PASS TIER " .. thing.tier
	elseif thing.of then
		return Store.progress(thing)
	elseif thing.place then
		return Store.lamp(thing)
	end
	if thing.entry then
		-- The gun's own level, not the player's.
		return string.format(
			"GUN LEVEL %d  ·  %s %d",
			thing.level,
			ProgressionConfig.CurrencySymbol,
			thing.price
		)
	end
	return Store.priceShort(thing)
end

local MAKER = {
	size = function(_wide: number, compact: boolean): (number, number)
		return if compact then 138 else 150, if compact then 92 else 104
	end,
	build = function(tile: any)
		local board = Widgets.frame(tile.face, "Board", BOARD, 0.35)
		Widgets.round(board, 4)
		tile.board = board
		tile.name = Widgets.label(tile.face, "Name", FONT.Heading, 15, SMITH.Ink)
		tile.name.TextTruncate = Enum.TextTruncate.AtEnd
		tile.line = Widgets.label(tile.face, "Line", FONT.Body, 13, SMITH.InkSoft)
		tile.line.TextTruncate = Enum.TextTruncate.AtEnd
	end,
	paint = function(tile: any, thing: any, across: number, tall: number, _compact: boolean)
		local high = tall - 42
		tile.board.Position = UDim2.fromOffset(4, 4)
		tile.board.Size = UDim2.fromOffset(across - 8, high)
		drawPicture(tile, thing, across - 8, high)
		tile.name.Text = thing.name
		tile.name.Position = UDim2.fromOffset(8, tall - 37)
		tile.name.Size = UDim2.fromOffset(across - 14, 19)
		ShopTag.fit(tile.name, across - 14, 16, 12)
		local worn = thing.have and Own.worn(thing.kind) == thing.id
		tile.line.Text = lineOf(thing)
		tile.line.Position = UDim2.fromOffset(8, tall - 19)
		tile.line.Size = UDim2.fromOffset(across - 14, 15)
		tile.line.TextColor3 = if worn then SMITH.Better:Lerp(SMITH.Ink, 0.3) else SMITH.InkSoft
	end,
	-- A callsign, and a name in its color.
	words = function(thing: any): boolean
		return thing.kind ~= "Paint" and thing.kind ~= "Charm" and thing.kind ~= "Light"
	end,
	picture = function(tile: any, on: boolean)
		if tile.window then
			tile.window:Destroy()
			tile.window = nil
		end
		if on and tile.thing.kind == "Charm" then
			local ok, window = pcall(hang, tile.board, tile.thing.id)
			tile.window = if ok then window else nil
		end
	end,
}

-- ── the page ────────────────────────────────────────────────────────────────

local HOW = {
	Paint = "GUN LEVEL %d, THEN %d %s. IT GOES ON ONE GUN, AND FITS THEM ALL.",
	Charm = "GUN LEVEL %d, THEN %d %s. IT HANGS FROM ONE GUN, AND FITS THEM ALL.",
}

local Cosmetics = {}

function Cosmetics.new(host: Instance, trove: any, context: any)
	local leaf: any

	-- To the workbench, which is not to be had in the middle of a vote or away from the menu.
	local function bench(word: string): any
		return {
			word = "GUNSMITH",
			line = word,
			look = "open",
			press = function()
				if Own.ask("MainMenuController", "isOpen") ~= true or Covering.voteUp() then
					leaf:say("NOT RIGHT NOW. TRY AGAIN IN THE MENU.")
					return
				end
				context.leave(function()
					Own.ask("GunsmithController", "open", nil, "inventory")
				end)
			end,
		}
	end

	local function wear(thing: any): any
		local worn = Own.worn(thing.kind) == thing.id
		return {
			word = if worn then "WORN" else "WEAR IT",
			line = if worn then "press to take off" else nil,
			look = if worn then "plain" else "open",
			press = function()
				UiSound.play(if worn then AudioConfig.UI.MenuBack else AudioConfig.UI.MenuConfirm)
				Own.wear(thing.kind, if worn then "" else thing.id)
			end,
		}
	end

	leaf = Leaf.new(PAGE, host, trove, {
		sections = function(): { any }
			local sections, have = {}, 0
			for _, shelf in Own.shelves() do
				-- What is theirs first, and both halves in the order they open in.
				local things = {}
				local mine = 0
				for _, wanted in { true, false } do
					for _, thing in shelf.things do
						if thing.have == wanted then
							table.insert(things, thing)
							mine += if wanted then 1 else 0
						end
					end
				end
				have += mine
				table.insert(sections, {
					id = shelf.id,
					title = string.format("%s   %d OF %d", shelf.title, mine, #things),
					things = things,
					maker = MAKER,
				})
			end
			if have == 0 then
				table.insert(
					sections,
					1,
					{ id = "Empty", note = InventoryConfig.Empty.Cosmetics, things = {} }
				)
			end
			return sections
		end,
		picked = function(thing: any?)
			context.try(if thing and thing.kind == "Color" then { Color = thing.id } else nil)
		end,
		about = function(thing: any): any
			local kind = thing.kind
			if thing.place and not thing.have then
				return Store.street(leaf, thing, context.leave)
			elseif thing.place and (kind == "Paint" or kind == "Charm") then
				-- The lamp was its level: any gun takes it.
				return {
					name = thing.name,
					line = if kind == "Paint"
						then "YOURS, FOR EVERY GUN YOU HAVE. PUT IT ON AT THE GUNSMITH."
						else "YOURS, FOR EVERY GUN YOU HAVE. HANG IT ON AT THE GUNSMITH.",
					acts = { bench("put it on") },
				}
			elseif kind == "Light" then
				return {
					name = thing.name,
					line = "YOUR FLASHLIGHT IN THIS COLOR, FOR EVERYBODY. IT IS AS BRIGHT AS THE PLAIN ONE.",
					acts = { wear(thing) },
				}
			elseif kind == "Paint" or kind == "Charm" then
				return {
					name = thing.name,
					line = if thing.have
						then (if kind == "Paint"
							then "YOURS, FOR EVERY GUN THAT IS LEVEL %d. PUT IT ON AT THE GUNSMITH."
							else "YOURS, FOR EVERY GUN THAT IS LEVEL %d. HANG IT ON AT THE GUNSMITH."):format(
							thing.level
						)
						else string.format(HOW[kind], thing.level, thing.price, SCRIP),
					acts = { bench(if thing.have then "put it on" else "buy it there") },
				}
			elseif kind == "Color" then
				return {
					name = thing.name,
					line = if thing.have
						then "YOUR NAME IN THIS COLOR, ON YOUR CARD, FOR EVERYBODY."
						else Store.price(thing),
					acts = { if thing.have then wear(thing) else Store.act(leaf, thing) },
				}
			elseif thing.have then
				return {
					name = thing.name,
					line = if kind == "Callsign"
						then "IT STANDS BY YOUR NAME, FOR EVERYBODY."
						else "IT IS THE COLOR OF YOUR CALLSIGN, FOR EVERYBODY.",
					acts = { wear(thing) },
				}
			end
			local line
			if thing.tier then
				line = string.format("TIER %d OF THE PASS, UNDER CAREER.", thing.tier)
			else
				local ladder = RecordConfig.ladder(thing.title.stat)
				line = string.format(
					"%s %s. YOU HAVE %s.",
					Store.commas(thing.of),
					if ladder then (if thing.of == 1 then ladder.caption else ladder.unit) else "",
					Store.commas(thing.done)
				)
			end
			return {
				name = thing.name,
				line = line,
				acts = {
					{
						word = "CAREER",
						line = if thing.tier then "the pass" else "your record",
						look = "open",
						press = function()
							context.leave(function()
								Own.ask("CareerController", "open")
							end)
						end,
					},
				},
			}
		end,
	})
	return leaf
end

return Cosmetics
