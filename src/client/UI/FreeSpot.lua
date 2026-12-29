--!nonstrict
--[[
	FreeSpot — where a card that comes by itself may lie, on the page that is open.

		local page = FreeSpot.page(gui)                    -- what is open under `gui`, as a word
		local x, y = FreeSpot.find(gui, width, tall, top)  -- the middle of its upper edge, in reference px

	An invitation and IN YOUR INVENTORY came down at the top in the middle, whatever was there. On a phone that was
	< BACK of THE STREET and of INVENTORY, for as long as the invitation was not answered. A table of places for each
	page would be wrong with the next page somebody builds, so this looks: at every button and every word there is on
	the page, and for the place where a card of that size takes the least away. Never the way out, never Roblox's own
	buttons and never the lobby's clock; then as few buttons as can be; then as few words. Among places that are
	as good as each other it is the one nearest to the top and the middle, where it always was.

	Asked when a card comes and when another page opens under it, never once a frame: a page has a thousand pieces.
	For screens that are touched. A mouse is not in the way of a card, and there is room beside it.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UITheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UITheme)

local LobbyClock = require(script.Parent.LobbyClock)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)

local ORDER = UITheme.DisplayOrder

-- The way out of a page, by the names the pages give it.
local WAY_OUT = { Close = true, Back = true, Resume = true }
local NEVER = 1000
local WORDS = 0.25
-- A button is missed even if only its edge is under the card, and more the more of it is.
local EDGE = 0.1
-- How far apart the places are that are tried, and how far from the edge of the glass the last ones are.
local STEP = 20
local RIM = 8
-- What a place gives away for each px it is lower than the top, and further from the middle.
local LOWER = 0.0008
local ASIDE = 0.0005

type Piece = { x: number, y: number, right: number, bottom: number, cost: number }

local FreeSpot = {}

local function overlap(a: Piece, x: number, y: number, right: number, bottom: number): number
	local wide = math.min(a.right, right) - math.max(a.x, x)
	local high = math.min(a.bottom, bottom) - math.max(a.y, y)
	return if wide > 0 and high > 0 then wide * high / ((a.right - a.x) * (a.bottom - a.y)) else 0
end

-- The part of a label's box that its words fill, in real px.
local function ink(label: any): (number, number, number, number)
	local at, size, bounds = label.AbsolutePosition, label.AbsoluteSize, label.TextBounds
	local wide, high = math.min(bounds.X, size.X), math.min(bounds.Y, size.Y)
	local ax, ay = label.TextXAlignment, label.TextYAlignment
	local x = at.X
		+ (size.X - wide)
			* (if ax == Enum.TextXAlignment.Left then 0 elseif ax == Enum.TextXAlignment.Right then 1 else 0.5)
	local y = at.Y
		+ (size.Y - high)
			* (if ay == Enum.TextYAlignment.Top then 0 elseif ay == Enum.TextYAlignment.Bottom then 1 else 0.5)
	return x, y, wide, high
end

--[[ Everything on one screen that is pressed or read, in reference px from the corner of `gui`. What a list has
     scrolled out of sight is left out, and so is a sheet as large as the screen. ]]
local function gather(
	screen: ScreenGui,
	pieces: { Piece },
	origin: Vector2,
	factor: number,
	glass: Vector2
): boolean
	local pressed = false
	local function add(x: number, y: number, wide: number, high: number, clip: Rect?, cost: number): boolean
		local right, bottom = x + wide, y + high
		if clip then
			x, y = math.max(x, clip.Min.X), math.max(y, clip.Min.Y)
			right, bottom = math.min(right, clip.Max.X), math.min(bottom, clip.Max.Y)
		end
		if right - x < 1 or bottom - y < 1 then
			return false
		end
		table.insert(pieces, {
			x = (x - origin.X) / factor,
			y = (y - origin.Y) / factor,
			right = (right - origin.X) / factor,
			bottom = (bottom - origin.Y) / factor,
			cost = cost,
		})
		return true
	end
	local function walk(object: Instance, clip: Rect?)
		for _, child in object:GetChildren() do
			if not child:IsA("GuiObject") then
				if child:IsA("Folder") then
					walk(child, clip)
				end
				continue
			end
			local each: any = child
			-- (The menu's strip about Beta makes way for every card by itself: UI/LastCall.)
			if not each.Visible or each.Name == "LastCall" then
				continue
			end
			local at, size = each.AbsolutePosition, each.AbsoluteSize
			if (each:IsA("GuiButton") or each:IsA("TextBox")) and each.Active then
				if size.X < glass.X * 0.9 or size.Y < glass.Y * 0.9 then
					local cost = if WAY_OUT[each.Name] then NEVER else 1
					pressed = add(at.X, at.Y, size.X, size.Y, clip, cost) or pressed
				end
			elseif each:IsA("TextLabel") and each.Text ~= "" and each.TextTransparency < 1 then
				local x, y, wide, high = ink(each)
				add(x, y, wide, high, clip, WORDS)
			end
			local inside = clip
			if each.ClipsDescendants then
				local own = Rect.new(at.X, at.Y, at.X + size.X, at.Y + size.Y)
				inside = if clip
					then Rect.new(
						math.max(own.Min.X, clip.Min.X),
						math.max(own.Min.Y, clip.Min.Y),
						math.max(math.min(own.Max.X, clip.Max.X), math.max(own.Min.X, clip.Min.X)),
						math.max(math.min(own.Max.Y, clip.Max.Y), math.max(own.Min.Y, clip.Min.Y))
					)
					else own
			end
			walk(each, inside)
		end
	end
	walk(screen, nil)
	return pressed
end

-- The screens that are on under `gui`, from the menu's up, the highest first. A card is no page.
local CARDS = { FL_PartyInvite = true, FL_InventoryNote = true, FL_BadgeCard = true }
local function screens(gui: ScreenGui): { ScreenGui }
	local on = {}
	for _, each in Players.LocalPlayer:WaitForChild("PlayerGui"):GetChildren() do
		if
			each:IsA("ScreenGui")
			and each ~= gui
			and each.Enabled
			and not CARDS[each.Name]
			and each.DisplayOrder >= ORDER.Menu
			and each.DisplayOrder <= gui.DisplayOrder
		then
			table.insert(on, each)
		end
	end
	table.sort(on, function(a, b)
		return a.DisplayOrder > b.DisplayOrder
	end)
	return on
end

--[[ What is open under `gui`: the names of the screens that are on, which change when a page opens or closes. ]]
function FreeSpot.page(gui: ScreenGui): string
	local names = {}
	for _, each in screens(gui) do
		table.insert(names, each.Name)
	end
	return table.concat(names, " ") .. (if LobbyClock.isShown() then " clock" else "")
end

--[[ Where a card of this size lies best, `top` being where it hangs when nothing is in its way: the middle of its
     upper edge, from the corner of `gui`. In reference px, and so are the sizes. ]]
function FreeSpot.find(gui: ScreenGui, width: number, tall: number, top: number): (number, number)
	local factor = math.max(ScaleLayer.getFactor(), 0.01)
	local wide, high = SafeArea.usable(gui)
	-- Roblox counts from under its bar, and these screens begin at the top of the glass.
	local origin = Vector2.new(0, -GuiService:GetGuiInset().Y)
	local pieces: { Piece } = {}
	for _, screen in screens(gui) do
		-- A page takes every press from what is under it, so what is under it is not in the way.
		if
			gather(screen, pieces, origin, factor, Vector2.new(wide, high) * factor)
			and screen.DisplayOrder >= ORDER.Settings
		then
			break
		end
	end
	-- And clear of the other cards that have come: an invitation lay on SEE IT of the note, and the note on JOIN.
	for name in CARDS do
		local other = Players.LocalPlayer.PlayerGui:FindFirstChild(name)
		local layer = if other and other ~= gui and other.Enabled then other:FindFirstChild("Scaled") else nil
		for _, each in if layer then layer:GetChildren() else {} do
			if each:IsA("GuiObject") and each.Visible then
				local at, size = (each.AbsolutePosition - origin) / factor, each.AbsoluteSize / factor
				table.insert(
					pieces,
					{ x = at.X, y = at.Y, right = at.X + size.X, bottom = at.Y + size.Y, cost = 8 }
				)
			end
		end
	end
	local insets = SafeArea.read()
	if insets.left > 0 and insets.top > 0 then
		table.insert(pieces, { x = 0, y = 0, right = insets.left, bottom = insets.top, cost = NEVER * 100 })
	end
	if LobbyClock.isShown() then
		local clock = LobbyClock.getRect()
		table.insert(pieces, {
			x = (wide - clock.width) / 2,
			y = clock.top,
			right = (wide + clock.width) / 2,
			bottom = clock.top + clock.height,
			cost = NEVER,
		})
	end

	local middle = wide / 2
	local bestX, bestY, least = middle, top, math.huge
	local function try(x: number, y: number)
		local cost = (y - math.min(top, y)) * LOWER + math.abs(x - middle) * ASIDE
		local left = x - width / 2
		for _, piece in pieces do
			local share = overlap(piece, left, y, left + width, y + tall)
			if share > 0 then
				cost += piece.cost * (if piece.cost >= NEVER
					then 1 + share
					elseif piece.cost >= 1 then EDGE + share
					else share)
			end
		end
		if cost < least - 1e-6 then
			bestX, bestY, least = x, y, cost
		end
	end
	local reach = math.max(middle - RIM - width / 2, 0)
	local columns = math.ceil(reach / (STEP * 2))
	local y = math.max(math.min(top, high - RIM - tall), 0)
	-- As soon as nothing further down can be better than what there is, this is over.
	while y <= high - RIM - tall and (y - top) * LOWER < least do
		for column = -columns, columns do
			try(middle + (if columns > 0 then reach * column / columns else 0), y)
		end
		y += STEP
	end
	return math.floor(bestX + 0.5), math.floor(bestY + 0.5)
end

return table.freeze(FreeSpot)
