--!nonstrict
--[[
	GunsmithController — THE GUNSMITH: a workbench one sits down at to change what is on a gun, how it is
	painted, what hangs from it and what it is called.

	There is no menu here. The gun lies on the mat, taken to pieces; strips of tape name its places. A tape
	pulls out a drawer with the real parts in it, one takes a part, it flies onto the gun, the clipboard says
	what got better and what got worse, and the big button says the next thing in plain words. Paint and
	charms are got the same way, from a drawer of cans and one of charms, and a gun's name is punched on a
	label maker.

	── WHO DOES WHAT ───────────────────────────────────────────────────────────
	This file knows where one is (`state.at`), what is being tried on and what a press means. What can be
	seen is UI/Gunsmith/Scene, what is written over it UI/Gunsmith/Glass, what is taken from the rest of the
	client and given back UI/Gunsmith/Hold, and what somebody owns UI/SmithStore. Numbers come from
	GunBuild.definition, before and after, and from nowhere else; what may be put on a gun is the server's to
	say, and SmithStore says the same thing in advance.

	── TRYING IS FREE ──────────────────────────────────────────────────────────
	Everything in a drawer can be put on the gun to look at, whoever owns it and whatever its level is. It is
	on the gun of this screen and nowhere else, and gone again when the drawer shuts. Only the big button
	buys, and it puts on what it has bought in the same press.

	── ONE WAY OUT ─────────────────────────────────────────────────────────────
	`leave`, for somebody who gets up: the gun snaps together, and the timer that ends it all is booked
	before anything moves. `finish` is what that ends in and what everything else goes straight to: a round
	that starts, a vote that opens, a body that goes down, an error in the frame. It puts back what was
	being tried, sends what was changed, and gives back the screen, the camera and the light.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local GunBuild = require(Shared.Util.GunBuild)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local NewGuns = require(Shared.Util.NewGuns)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Ahead = require(script.Parent.Gunsmith.Ahead)
local BoardList = require(script.Parent.Gunsmith.Board)
local Covering = require(script.Parent.Covering)
local Glass = require(script.Parent.Gunsmith.Glass)
local Glyph = require(script.Parent.Glyph)
local Hold = require(script.Parent.Gunsmith.Hold)
local Keys = require(script.Parent.Gunsmith.Keys)
local Later = require(script.Parent.Later)
local OnMat = require(script.Parent.Gunsmith.OnMat)
local SafeArea = require(script.Parent.SafeArea)
local Scene = require(script.Parent.Gunsmith.Scene)
local SeasonWord = require(script.Parent.SeasonWord)
local SmithStore = require(script.Parent.SmithStore)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)

local SMITH = UITheme.Gunsmith
local SIGN = ProgressionConfig.CurrencySymbol
local PA = Attributes.Player
local GA = Attributes.Game

local RENDER_NAME = "FL_Gunsmith"
-- After CameraController's own offsets, as the films are.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 2
-- A bench in a round is left behind by whoever is carried or pushed this far from where they sat down.
local AWAY = 8
local CANS_A_PAGE, CHARMS_A_PAGE, PARTS_A_PAGE = 6, 4, 4
-- For so long after something was put on, the button only says so: the second half of a hurried double press on
-- BUY must not take off what the first half paid for.
local JUST_ON = 0.55
-- So many frames one after the other may go wrong before the bench is given up.
local GIVE_UP = 20
-- A part let go of this near to its place is on it, in reference pixels, and a finger holds it this far over itself.
local SNAP, OVER_FINGER = 90, 64

local player = Players.LocalPlayer
local GunsmithController = {}
local trove = Trove.new()

local gui: ScreenGui
local furnish: () -> ()
local glass: any = nil
local keys: any = nil

local state = {
	open = false,
	leaving = false,
	from = "menu",
	weaponId = "",
	-- Home, one of the six places, Paint, Charm, Name, Board or Look.
	at = "Home",
	page = 1,
	-- What is lit in the drawer, and what is on the gun only to be looked at.
	picked = nil :: string?,
	trying = nil :: string?,
	-- What the gun on the mat was last given as its own.
	text = "",
	tag = "",
	buying = nil :: any,
	-- When something was last put on for good, whether it was paid for in the same press, and whether that is
	-- still being said.
	wornAt = -1,
	wornNew = false,
	wornSaid = false,
	dragging = nil :: string?,
	-- The name being typed; and the letters on their way onto the tape.
	typed = "",
	typing = false,
	-- When a finger's press on NAME asked for the keys. 0 while they are on their way back, -1 for never.
	keysAt = -1,
	punch = nil :: any,
	-- How dark the glass is, and where it is going.
	dark = 0,
	darkTo = 0,
	-- What has opened on each gun and has not been looked at.
	looked = {} :: { [string]: { [string]: boolean } },
	-- The level each gun was at when it last lay here, in this sitting.
	levels = {} :: { [string]: number },
	taught = false,
	run = 0,
	began = 0,
	wrong = 0, -- frames in a row that failed
	sat = nil :: Vector3?,
	drawerOut = false,
	scheme = "Desktop",
}
local scene: any = nil
local hold: any = nil

local refresh: () -> ()

local function callController(name: string, method: string, ...): any
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		local ok, answer = pcall(controller[method], controller, ...)
		return if ok then answer else nil
	end
	return nil
end

local function menuIsOpen(): boolean
	return callController("MainMenuController", "isOpen") == true
end

local function scheme(): string
	return callController("InputController", "getScheme") or "Desktop"
end

-- ── what is there ───────────────────────────────────────────────────────────

-- A name without the space somebody left behind it.
local function trimmed(text: string): string
	return (string.gsub(text, " $", ""))
end

local function isSlot(at: string): boolean
	return GunsmithConfig.SlotNames[at] ~= nil
end
local function isDrawer(at: string): boolean
	return isSlot(at) or at == "Paint" or at == "Charm"
end

local function dollars(): number
	return callController("ProfileController", "getDollars") or 0
end
local function scrip(): number
	return callController("ProgressionController", "getScrip") or 0
end

--[[ What can be done with the gun on the mat: "all", "looks" for one whose model is somebody else's and takes
     nothing, "none" for one that is not this player's or never lies on a bench. ]]
local function standing(): string
	local id = state.weaponId
	if not GunsmithConfig.takes(id) then
		return "none"
	end
	if state.from == "round" and not BoardList.owns(id) then
		return "none"
	end
	return if OnMat.takesParts(id) then "all" else "looks"
end

local function gunNow(): SmithStore.Gun
	return SmithStore:gun(state.weaponId)
end

-- What is on the gun in that place, tried on or not.
local function onGun(at: string): string?
	local build = gunNow().build
	if at == "Paint" then
		return build.paint
	elseif at == "Charm" then
		return build.charm
	end
	return GunBuild.partAt(build, at)
end

--[[ What a drawer has in it. What lies on the street of THE LONG NIGHT is in there while that goes on, and for whoever
     has it: any other time it would be a thing nobody can get (UI/SeasonWord). ]]
local function inDrawer(order: { string }): { string }
	local ids = {}
	for _, id in order do
		if SeasonWord.shown(GunsmithConfig.item(id), SmithStore:owns(id)) then
			table.insert(ids, id)
		end
	end
	return ids
end

-- Under which lamp of the street this lies, for one that is not theirs. Nil for everything else.
local function placeOf(id: string): SeasonWord.Place?
	local definition, kind = GunsmithConfig.item(id)
	if kind == "Part" or not definition or not (definition :: any).season or SmithStore:owns(id) then
		return nil
	end
	return SeasonWord.placeOf(kind, id)
end

local function idsOf(at: string): { string }
	if at == "Paint" then
		return inDrawer(GunsmithConfig.PaintOrder)
	elseif at == "Charm" then
		return inDrawer(GunsmithConfig.CharmOrder)
	end
	local places = GunsmithConfig.guns()[state.weaponId]
	return places and places[at] or {}
end

local function perPage(at: string): number
	return if at == "Paint" then CANS_A_PAGE elseif at == "Charm" then CHARMS_A_PAGE else PARTS_A_PAGE
end

local function pagesOf(at: string): number
	return math.max(math.ceil(#idsOf(at) / perPage(at)), 1)
end

local function pageList(): { string }
	local ids, per = idsOf(state.at), perPage(state.at)
	return table.move(ids, (state.page - 1) * per + 1, math.min(state.page * per, #ids), 1, {})
end

local function kindOf(at: string): string
	return if at == "Paint" then "Paint" elseif at == "Charm" then "Charm" else "Part"
end

local function shownText(): string
	local gun = gunNow()
	if not state.trying or not isDrawer(state.at) then
		return gun.text
	end
	return GunBuild.encode(state.weaponId, GunBuild.with(state.weaponId, gun.build, state.at, state.trying))
end

-- What has opened on this gun since it last lay here, less what has been seen since.
local function freshOf(weaponId: string): { [string]: boolean }
	local fresh = {}
	local looked = state.looked[weaponId] or {}
	for _, id in SmithStore:news(weaponId) do
		if not looked[id] then
			fresh[id] = true
		end
	end
	return fresh
end

local function lookedAt(ids: { string })
	local weaponId = state.weaponId
	local looked = state.looked[weaponId] or {}
	state.looked[weaponId] = looked
	local fresh = freshOf(weaponId)
	for _, id in ids do
		-- Only what is news: what has been seen many times before it opened is still news when it does.
		if fresh[id] then
			looked[id] = true
		end
	end
	if #SmithStore:news(weaponId) > 0 and next(freshOf(weaponId)) == nil then
		state.looked[weaponId] = nil
		SmithStore:seen(weaponId)
	end
end

local function nothingYet(): boolean
	if state.taught or not SmithStore:isReady() then
		return false
	end
	for weaponId in GunsmithConfig.guns() do
		if SmithStore:gun(weaponId).text ~= "" then
			return false
		end
	end
	return true
end

-- ── words ───────────────────────────────────────────────────────────────────

local function priceOf(id: string): string
	local definition = GunsmithConfig.item(id) :: any
	return if GunsmithConfig.currencyOf(id) == "Scrip"
		then Glass.scrip(definition.price)
		else EconomyConfig.format(definition.price)
end

local function commas(value: number): string
	return (string.gsub(EconomyConfig.format(value), "^%$", ""))
end

-- What a gun is known by (GunsmithConfig.Marks) is spoken of before the rest.
local function isMark(id: string): boolean
	return table.find(GunsmithConfig.Marks, id) ~= nil
end

--[[ What is said of a level: what it paid, and what it opened, what a gun is known by first. ]]
local function levelWords(weaponId: string, level: number, opened: { string }, paid: number): string
	local words = { BoardList.nameOf(weaponId) .. "  LEVEL " .. level }
	if paid > 0 then
		table.insert(words, string.format("+%d %s", paid, SIGN))
	end
	local best = nil
	for _, id in opened do
		if isMark(id) then
			best = id
			break
		end
		best = best or id
	end
	if best then
		table.insert(words, (GunsmithConfig.item(best) :: any).name .. " OPENS")
	end
	return table.concat(words, "   ")
end

local function levelLine(): any
	local id = state.weaponId
	if standing() == "none" then
		return nil
	end
	local gun = gunNow()
	local word = "LEVEL " .. gun.level
	if gun.need <= 0 then
		return {
			word = word,
			line = "THERE IS NO MORE. THE GOLD IS "
				.. (if SmithStore:owns("Gold") then "YOURS." else priceOf("Gold") .. "."),
			share = 1,
		}
	end
	local at, ids = GunsmithConfig.nextFor(id, gun.level)
	local best = nil
	for _, each in ids do
		if not best or isMark(each) then
			best = GunsmithConfig.item(each) :: any
		end
	end
	local from, to = GunsmithConfig.xpFor(gun.level), GunsmithConfig.xpFor(math.max(at, gun.level + 1))
	local line = if best
		then string.format(
			"%s XP TO %s%s",
			commas(to - gun.xp),
			-- A part is a thing, and what hangs or is painted has a name.
			if GunsmithConfig.Parts[best.id] then "THE " else "",
			best.name
		)
		else string.format("%s XP TO THE NEXT", commas(gun.need - gun.into))
	return { word = word, line = line, share = (gun.xp - from) / math.max(to - from, 1) }
end

-- ── the big button ──────────────────────────────────────────────────────────

local GO_WORDS = { Paint = "PAINT IT", Charm = "HANG IT ON" }
local OFF_WORDS = { Paint = "TAKE IT OFF", Charm = "TAKE IT OFF" }
local WHERE_SCRIP = "EVERY LEVEL OF A GUN PAYS SCRIP. SO DO YOUR OWN LEVELS AND DAILY ORDERS."
local WHERE_DOLLARS = "KILLS, WAVES AND WON ROUNDS PAY DOLLARS."

-- Paid for, and on its way into this screen's copy of what is owned: a second press must not pay twice.
local function beingBought(id: string): boolean
	local buying = state.buying
	return buying ~= nil and buying.id == id and os.clock() - buying.since < 6
end

--[[ The next thing that can be done with what is lit: { text, look, note, does }. Everything the bench has to
     say about money, levels and a profile that is not there is said here, in this order. ]]
local function offer(): any?
	if state.at == "Name" then
		local gun = gunNow()
		if state.punch or SmithStore:isNaming() then
			return { text = "ONE MOMENT", look = "quiet", note = "" }
		elseif not SmithStore:isReady() then
			return { text = "ONE MOMENT", look = "quiet", note = "YOUR TOOLS ARE ON THE WAY" }
		elseif gun.level < GunsmithConfig.NameLevel then
			return {
				text = string.format("LEVEL %d OPENS THIS", GunsmithConfig.NameLevel),
				look = "quiet",
				note = string.format("PLAY WITH THIS GUN TO REACH LEVEL %d", GunsmithConfig.NameLevel),
			}
		elseif SmithStore:isDegraded() then
			return { text = "NOT RIGHT NOW", look = "quiet", note = "NOTHING CAN BE SAVED RIGHT NOW" }
		elseif trimmed(state.typed) == gun.tag then
			if gun.tag == "" then
				-- A finger gets its keys from here as well. A keyboard and a controller only read it.
				local finger = state.scheme == "Touch"
				return {
					text = "TYPE A NAME",
					look = if finger then "go" else "quiet",
					note = "OTHER PLAYERS CAN READ IT",
					does = if finger then "type" else nil,
				}
			end
			return {
				text = "TAKE IT OFF",
				look = "offer",
				note = "TYPE ANOTHER TO CHANGE IT",
				does = "unname",
			}
		elseif trimmed(state.typed) == "" then
			return { text = "TAKE IT OFF", look = "offer", note = "", does = "unname" }
		end
		return { text = "PUNCH IT", look = "go", note = "OTHER PLAYERS CAN READ IT", does = "name" }
	end
	local id = state.picked
	if not isDrawer(state.at) then
		local how = standing()
		if state.at == "Home" and how == "none" then
			return {
				text = if GunsmithConfig.takes(state.weaponId)
					then "THIS ONE IS NOT YOURS"
					else "THIS ONE STAYS AS IT IS",
				look = "quiet",
				note = if GunsmithConfig.takes(state.weaponId)
					then "BUY IT IN THE SHOP TO WORK ON IT"
					else "",
			}
		elseif state.at == "Home" and how == "looks" then
			return {
				text = "NO PARTS FOR THIS ONE",
				look = "quiet",
				note = "THIS MODEL CANNOT BE CHANGED YET",
			}
		end
		return nil
	end
	if not id then
		return {
			text = "TAKE ONE OUT",
			look = "quiet",
			note = if state.at == "Paint" or state.at == "Charm"
				then "LOOKS ONLY. IT SHOOTS THE SAME."
				else "TRYING IS FREE",
		}
	end
	local definition, kind = GunsmithConfig.item(id)
	local item = definition :: any
	local blurb = if kind == "Part" then string.upper(item.blurb) else "LOOKS ONLY. IT SHOOTS THE SAME."
	if not SmithStore:isReady() then
		return { text = "ONE MOMENT", look = "quiet", note = "YOUR TOOLS ARE ON THE WAY" }
	elseif SmithStore:isPending(id) or beingBought(id) then
		return { text = "ONE MOMENT", look = "quiet", note = "" }
	elseif onGun(state.at) == id and state.wornSaid then
		return { text = if state.wornNew then "IT IS YOURS" else "IT IS ON", look = "quiet", note = blurb }
	elseif onGun(state.at) == id then
		return { text = OFF_WORDS[state.at] or "TAKE IT OFF", look = "offer", note = blurb, does = "off" }
	end
	local place = placeOf(id)
	if place then
		-- No level and no price at this bench: it is had on the street, and the way there is from the menu.
		local way = state.from ~= "round" and menuIsOpen() and SeasonWord.canOpen()
		return {
			text = if way then "THE STREET" else SeasonWord.short(place),
			look = if way then "go" else "quiet",
			note = SeasonWord.how(place),
			does = if way then "street" else nil,
		}
	end
	local level = gunNow().level
	if level < item.level then
		return {
			text = string.format("LEVEL %d OPENS THIS", item.level),
			look = "quiet",
			-- First the level and then the price, and somebody saving up for it should know of both.
			note = if SmithStore:owns(id)
				then "PLAY WITH THIS GUN TO REACH LEVEL " .. item.level
				else string.format(
					"REACH LEVEL %d WITH THIS GUN, THEN IT IS %s",
					item.level,
					priceOf(id)
				),
		}
	elseif SmithStore:owns(id) then
		return { text = GO_WORDS[state.at] or "FIT IT", look = "go", note = blurb, does = "fit" }
	elseif SmithStore:isDegraded() then
		return { text = priceOf(id), look = "quiet", note = "NOTHING CAN BE SAVED RIGHT NOW" }
	end
	local coins = GunsmithConfig.currencyOf(id) == "Scrip"
	local short = item.price - (if coins then scrip() else dollars())
	if short > 0 then
		return {
			text = if coins
				then string.format("%s MORE %s", commas(short), SIGN)
				else string.format("$%s MORE", commas(short)),
			look = "quiet",
			note = if coins then WHERE_SCRIP else WHERE_DOLLARS,
		}
	end
	return {
		text = "BUY  " .. priceOf(id),
		look = if SmithStore:isPending() then "quiet" else "go",
		note = blurb,
		-- One at a time: while another is on its way this one would only be refused.
		does = if SmithStore:isPending() then nil else "buy",
	}
end

-- ── what is drawn ───────────────────────────────────────────────────────────

-- The tag of one thing in the drawer.
local function itemOf(id: string, fresh: { [string]: boolean }): any
	local definition = GunsmithConfig.item(id) :: any
	local level = gunNow().level
	local on = onGun(state.at) == id
	local owns = SmithStore:owns(id)
	local price, look, near = nil, "plain", nil
	-- The same in fewer words, for a tag that is too narrow for them.
	local brief = nil
	local place = placeOf(id)
	if on then
		price = "ON IT"
	elseif place then
		price = SeasonWord.short(place)
		brief = "LAMP " .. place.lamp
		look = "far"
	elseif level < definition.level then
		price = if owns
			then "YOURS · LEVEL " .. definition.level
			else string.format("LEVEL %d · %s", definition.level, priceOf(id))
		brief = "LEVEL " .. definition.level
		look = "far"
	elseif owns then
		price = "YOURS"
	else
		price = priceOf(id)
		if GunsmithConfig.currencyOf(id) == "Scrip" and SmithStore:isReady() then
			local has = scrip()
			near = math.min(has / definition.price, 1)
			if has < definition.price then
				price = string.format("%s %s OF %s", SIGN, commas(has), commas(definition.price))
			end
		elseif SmithStore:isReady() then
			near = math.min(dollars() / definition.price, 1)
		end
		if near and near < 1 then
			look = "far"
		end
	end
	if state.picked == id then
		look = "picked"
	end
	return {
		id = id,
		name = definition.name,
		price = price,
		brief = brief,
		look = look,
		near = near,
		news = fresh[id] == true,
	}
end

-- What comes with a grip of its own in front. Something from the bench takes its place.
local OWN_GRIP = { HK416D = true, DAO12 = true }

local function slotLine(slot: string): string
	local id = onGun(slot)
	if state.at == slot and state.trying then
		return "trying the " .. string.lower((GunsmithConfig.item(state.trying) :: any).name)
	elseif id then
		return string.lower((GunsmithConfig.item(id) :: any).name)
	elseif slot == "Mag" then
		local plain = GunBuild.definition(state.weaponId, gunNow().text)
		return if plain and plain.magSize > 0 then plain.magSize .. " rounds" else "standard"
	elseif slot == "Grip" and not OWN_GRIP[state.weaponId] then
		return "nothing"
	end
	return "standard"
end

local HELP = {
	Home = {
		{ "1", "TO 6: A PLACE ON THE GUN" },
		{ "Q", "" },
		{ "E", "ANOTHER GUN" },
		{ "R", "LOOK AT IT" },
		{ "BACK", "LEAVE" },
	},
	Drawer = { { "ARROWS", "ALONG THE DRAWER" }, { "ENTER", "PUT IT ON" }, { "BACK", "SHUT IT" } },
	Pages = { { "Q", "" }, { "E", "ANOTHER PAGE" } },
	Look = { { "R", "PUT IT DOWN" } },
	Board = {
		{ "ARROWS", "ALONG THE WALL" },
		{ "ENTER", "TAKE IT DOWN" },
		{ "Q", "" },
		{ "E", "ANOTHER WALL" },
		{ "BACK", "BACK" },
	},
}
-- (A bumper is called what is written on the controller in somebody's hands.)
local LB = { Enum.KeyCode.ButtonL1 }
local RB = { Enum.KeyCode.ButtonR1 }
local PAD_HELP = {
	Home = { { "A", "OPEN" }, { LB, "" }, { RB, "ANOTHER GUN" }, { "Y", "LOOK AT IT" }, { "B", "LEAVE" } },
	Drawer = { { "A", "PUT IT ON" }, { "X", "" }, { "B", "SHUT IT" } },
	Pages = { { LB, "" }, { RB, "ANOTHER PAGE" } },
	Look = { { "RS", "TURN IT" }, { "Y", "PUT IT DOWN" } },
	Board = { { "A", "TAKE IT DOWN" }, { LB, "" }, { RB, "ANOTHER WALL" }, { "B", "BACK" } },
	Name = { { "A", "TYPE" }, { "X", "PUNCH IT" }, { "B", "BACK" } },
}

local function helpFor(view: string, button: any?, pages: number): any?
	if state.scheme == "Touch" then
		return nil
	end
	local pad = state.scheme == "Gamepad"
	local all = if pad then PAD_HELP else HELP
	local list = all[view]
	if view == "Drawer" and pages > 1 then
		-- Before the way out, which is always the last.
		list = table.clone(list)
		for index, each in all.Pages do
			table.insert(list, #all.Drawer + index - 1, each)
		end
	end
	if pad and list then
		local named = {}
		for index, each in list do
			named[index] = if typeof(each[1]) == "table"
				then { Glyph.forKeys(each[1], "Gamepad"), each[2] }
				else each
		end
		list = named
	end
	if pad and view == "Drawer" and button then
		-- X does what the big button says, so that is what stands beside it.
		list = table.clone(list)
		if button.does then
			list[2] = { "X", button.text }
		else
			table.remove(list, 2)
		end
	end
	return list
end

local function hooksAPage(): number
	return if glass.compact then 4 else 6
end

local function boardPage(): ({ any }, number)
	local all = BoardList.all(state.from)
	local per = hooksAPage()
	local pages = math.max(math.ceil(#all / per), 1)
	state.page = math.clamp(state.page, 1, pages)
	local list = {}
	for index = (state.page - 1) * per + 1, math.min(state.page * per, #all) do
		table.insert(list, all[index])
	end
	return list, pages
end

local function modelOf(): any
	local at = state.at
	local gun = gunNow()
	local how = standing()
	local fresh = freshOf(state.weaponId)
	local view = if isDrawer(at) then "Drawer" else at
	local model: any =
		{ view = view, page = state.page, pages = 1, slots = {}, shelf = {}, items = {}, guns = {} }

	local places = if how == "all" then GunsmithConfig.guns()[state.weaponId] else {}
	for _, slot in GunsmithConfig.Slots do
		if places[slot] then
			local news = false
			for _, id in places[slot] do
				news = news or fresh[id] == true
			end
			model.slots[slot] = {
				word = GunsmithConfig.SlotNames[slot],
				line = slotLine(slot),
				open = at == slot,
				news = news,
			}
		end
	end
	local function anyFresh(ids: { string }): boolean
		for _, id in ids do
			if fresh[id] then
				return true
			end
		end
		return false
	end
	model.looks = at == "Paint" or at == "Charm"
	model.shelf = {
		Paint = {
			word = "PAINT",
			open = at == "Paint",
			news = anyFresh(GunsmithConfig.PaintOrder),
			shown = how == "all",
		},
		Charm = {
			word = "CHARMS",
			open = at == "Charm",
			news = anyFresh(GunsmithConfig.CharmOrder),
			shown = how == "all",
		},
		Name = { word = "NAME", open = at == "Name", news = false, shown = how ~= "none" },
	}

	if view == "Drawer" then
		model.pages = pagesOf(at)
		-- (A season can end while somebody sits here, and its cans are gone from under the last page.)
		state.page = math.clamp(state.page, 1, model.pages)
		model.page = state.page
		for index, id in pageList() do
			model.items[index] = itemOf(id, fresh)
		end
	elseif view == "Board" then
		local list, pages = boardPage()
		model.pages, model.page = pages, state.page
		for index, entry in list do
			local own = SmithStore:gun(entry.id)
			model.guns[index] = {
				id = entry.id,
				mine = entry.mine,
				-- One there is no model of is an outline on the glass.
				bare = not entry.mine and OnMat.find(entry.id) == nil,
				name = BoardList.nameOf(entry.id),
				line = if entry.mine
					then (if own.tag ~= "" then own.tag .. " · " else "") .. "LEVEL " .. own.level
					else "NOT YOURS YET",
				on = entry.id == state.weaponId,
				news = entry.mine and #SmithStore:news(entry.id) > 0,
			}
		end
	end

	local name = BoardList.nameOf(state.weaponId)
	model.gun = {
		name = if gun.tag ~= "" then gun.tag else name,
		under = if gun.tag ~= "" then name else "",
		-- Only where they do what they look like: with a drawer open they would turn its page.
		more = (view == "Home" or view == "Look") and #BoardList.mine(state.from) > 1,
	}

	local plain = GunBuild.definition(state.weaponId, "")
	if plain and view ~= "Board" and view ~= "Look" and view ~= "Name" then
		if at == "Paint" or at == "Charm" then
			local need = math.max(gun.need, 1)
			local mine = {}
			for _, id in GunsmithConfig.Marks do
				mine[id] = SmithStore:owns(id)
			end
			model.sheet = {
				kind = "Marks",
				level = gun.level,
				share = if gun.need > 0 then gun.into / need else 0,
				picked = state.picked,
				mine = mine,
				purse = if SmithStore:isReady() then scrip() else nil,
			}
		else
			local own = GunBuild.definition(state.weaponId, gun.text)
			local trying = state.trying ~= nil
			local after = if trying then GunBuild.definition(state.weaponId, shownText()) else own
			model.sheet = {
				kind = "Shoots",
				weaponId = state.weaponId,
				plain = plain,
				before = if trying then own else plain,
				after = after,
				against = if trying
					then "WITH THE " .. (GunsmithConfig.item(state.trying) :: any).name
					elseif own ~= plain then "AGAINST A PLAIN ONE"
					else "AS IT CAME",
			}
		end
	end

	model.button = offer()
	model.money = { top = if at == "Paint" or at == "Charm" then "Scrip" else "Dollars" }
	model.level = levelLine()
	model.canLook = true
	model.first = view == "Home" and how == "all" and next(places) ~= nil and nothingYet()
	model.name = {
		count = if gun.level < GunsmithConfig.NameLevel
			then ""
			else string.format("%d OF %d LETTERS", #state.typed, GunsmithConfig.NameLength),
		open = gun.level >= GunsmithConfig.NameLevel and SmithStore:isReady() and state.punch == nil,
		-- What a tape that takes no letters says: why, as the button does, and nothing under a name being punched.
		shut = if model.button and not state.punch then model.button.text else "",
	}
	model.help = helpFor(view, model.button, model.pages)
	if view == "Look" then
		model.hint = if state.scheme == "Gamepad"
			then ""
			elseif state.scheme == "Touch" then "DRAG TO TURN IT"
			else ""
	end
	return model
end

-- ── the list a controller and the arrow keys go along ───────────────────────

local press: any = {}

local function refreshKeys(first: GuiButton?)
	local list = {}
	local function add(button: GuiObject, act: () -> ())
		if button.Visible then
			table.insert(list, { button = button, press = act })
		end
	end
	local view = if isDrawer(state.at) then "Drawer" else state.at
	if view == "Home" then
		for _, slot in GunsmithConfig.Slots do
			add(glass.tapes[slot].holder, function()
				press.place(slot)
			end)
		end
		for _, place in { "Paint", "Charm", "Name" } do
			add(glass.tapes[place].holder, function()
				press.place(place)
			end)
		end
		add(glass.look.holder, press.look)
		add(glass.tag.before.holder, function()
			press.step(-1)
		end)
		add(glass.tag.button, press.board)
		add(glass.tag.after.holder, function()
			press.step(1)
		end)
	elseif view == "Drawer" then
		for index, cell in glass.cells do
			add(cell.button, function()
				press.item(index)
			end)
			if cell.item and cell.item.id == state.picked and cell.button.Visible then
				first = first or cell.button
			end
		end
		if glass.main.button.Active then
			add(glass.main.button, press.main)
		end
		add(glass.pager.before.holder, function()
			press.page(-1)
		end)
		add(glass.pager.after.holder, function()
			press.page(1)
		end)
	elseif view == "Board" then
		for index, hook in glass.hooks do
			if hook.button.Active then
				add(hook.button, function()
					press.gun(index)
				end)
			end
		end
		add(glass.pager.before.holder, function()
			press.page(-1)
		end)
		add(glass.pager.after.holder, function()
			press.page(1)
		end)
	elseif view == "Name" then
		-- A controller has no other way to the tape.
		if glass.label.box.TextEditable then
			add(glass.label.box, function()
				glass.label.box:CaptureFocus()
			end)
		end
		if glass.main.button.Active then
			add(glass.main.button, press.main)
		end
	end
	if glass.board.corner.Visible and glass.board.holder.Visible then
		add(glass.board.corner, function()
			glass.board:turn(not glass.board.turned)
		end)
	end
	add(glass.back.holder, press.back)
	keys:set(list, first)
end

function refresh()
	if not state.open or state.leaving then
		return
	end
	glass:draw(modelOf())
	if not SmithStore:isPending() then
		glass:pay(dollars(), scrip())
	end
	refreshKeys()
end

-- ── going from one state to another ─────────────────────────────────────────

local STATIONS = { Home = "Home", Name = "Name", Board = "Board", Look = "Look" }

local function aim(still: boolean?)
	local station = STATIONS[state.at] or "Slot"
	local free, wide, tall = glass:free(station)
	scene:station(station, free, wide, tall, still)
	-- The camera itself is only there with the next frame, and the words over the bench with it.
	glass.dirty = true
end

-- Puts back what was only tried, without anybody seeing it when `still`.
local function untry(still: boolean?)
	local id = state.trying
	if not id then
		return
	end
	local at = state.at
	state.trying = nil
	scene:show(state.weaponId, gunNow().text, gunNow().tag)
	if not still and at ~= "Paint" then
		scene:put(onGun(at), at, id)
	end
end

local function pullOut()
	local list = {}
	for _, id in pageList() do
		table.insert(list, { id = id, kind = kindOf(state.at), weaponId = state.weaponId })
	end
	scene:open(list, if state.at == "Paint" then nil else state.trying or onGun(state.at))
end

--[[ To another state of the bench. ]]
local function go(at: string)
	if not state.open or state.leaving or state.at == at then
		return
	end
	local was = state.at
	state.dragging = nil
	untry(true)
	state.picked = nil
	state.at = at
	if was == "Name" then
		glass.label.box:ReleaseFocus()
		state.punch = nil
	end
	if was == "Look" then
		scene:raise(false)
		scene:apart(true)
	elseif was == "Board" then
		scene:hang(nil)
	end
	if isDrawer(at) then
		local own = onGun(at)
		local index = if own then table.find(idsOf(at), own) else nil
		state.page = if index then math.ceil(index / perPage(at)) else 1
		-- What has just opened is what somebody came for.
		if not own then
			local fresh = freshOf(state.weaponId)
			for each, id in idsOf(at) do
				if fresh[id] then
					state.page = math.ceil(each / perPage(at))
					break
				end
			end
		end
		state.picked = own
		pullOut()
		scene:watch(scene:point(if isSlot(at) then at else "Mat"))
	elseif isDrawer(was) then
		scene:open(nil)
		scene:watch(nil)
	end
	if at == "Look" then
		scene:apart(false)
		scene:raise(true)
		UiSound.play(AudioConfig.UI.MeleeDraw)
	elseif at == "Board" then
		state.page = 1
		local all = BoardList.all(state.from)
		for index, entry in all do
			if entry.id == state.weaponId then
				state.page = math.ceil(index / hooksAPage())
			end
		end
		press.hang()
		UiSound.play(AudioConfig.UI.MenuPage)
	elseif at == "Name" then
		state.typed = gunNow().tag
		glass.label.box.Text = state.typed
		scene:watch(scene:point("Mat"))
	end
	aim()
	refresh()
end

-- That gun on the mat, with nothing open.
local function takeUp(weaponId: string, still: boolean?)
	if isDrawer(state.at) then
		scene:open(nil)
	elseif state.at == "Board" then
		scene:hang(nil)
	elseif state.at == "Look" then
		scene:raise(false)
	end
	if state.at == "Name" then
		glass.label.box:ReleaseFocus()
	end
	state.trying, state.picked, state.dragging, state.punch = nil, nil, nil, nil
	state.weaponId = weaponId
	state.at = "Home"
	state.page = 1
	local gun = gunNow()
	state.text, state.tag = gun.text, gun.tag
	scene:show(weaponId, gun.text, gun.tag)
	-- One that is in one piece stays in one.
	scene:apart(standing() == "all", still)
	local before = state.levels[weaponId]
	local news = SmithStore:news(weaponId)
	if #news > 0 and not before then
		-- The cartridges for what has opened since it last lay here are not in the block yet.
		for _, id in news do
			local definition = GunsmithConfig.item(id) :: any
			before = math.min(before or gun.level, math.max(definition.level - 1, 0))
		end
	end
	local on = standing() ~= "none" and SmithStore:isReady()
	scene:levelTo(if on then gun.level else 0, if on and before and before < gun.level then before else nil)
	if on then
		state.levels[weaponId] = gun.level
	end
	scene:watch(nil)
	aim(still)
	refresh()
end

-- ── what a press means ──────────────────────────────────────────────────────

local finish: (why: string) -> ()
local leave: () -> ()
-- What is written on the glass goes where the bench is now. If that goes wrong it stays where it was.
local follow: () -> ()

function press.back()
	if not state.open or state.leaving then
		return
	end
	if state.at == "Home" then
		leave()
	else
		UiSound.play(AudioConfig.UI.MenuBack)
		go("Home")
	end
end

function press.look()
	if state.at == "Look" then
		go("Home")
	elseif state.at == "Home" then
		go("Look")
	end
end

function press.board()
	if state.at == "Board" then
		go("Home")
	elseif state.at ~= "Name" or not state.punch then
		go("Board")
	end
end

function press.hang()
	local list = {}
	for index, entry in (boardPage()) do
		local gun = SmithStore:gun(entry.id)
		-- One that is not there is painted on the wall in its own shape.
		list[index] = if entry.mine
			then { id = entry.id, text = gun.text, tag = gun.tag }
			else { id = entry.id, missing = true }
	end
	scene:hang(list)
end

-- The gun before, or the next one there is.
function press.step(by: number)
	if isDrawer(state.at) or state.at == "Board" then
		press.page(by)
		return
	elseif state.at ~= "Home" and state.at ~= "Look" then
		return
	end
	local mine = BoardList.mine(state.from)
	if #mine < 2 then
		return
	end
	local at = table.find(mine, state.weaponId) or 1
	UiSound.play(AudioConfig.UI.MenuPage)
	takeUp(mine[(at - 1 + by) % #mine + 1])
end

function press.page(by: number)
	local pages = if state.at == "Board" then select(2, boardPage()) else pagesOf(state.at)
	if pages < 2 then
		return
	end
	state.page = (state.page - 1 + by) % pages + 1
	UiSound.play(AudioConfig.UI.MenuPage)
	if state.at == "Board" then
		press.hang()
	else
		-- What was tried stays on the gun while one looks further, and so does what is said about it.
		pullOut()
		state.drawerOut = false
	end
	refresh()
end

function press.place(which: string | number)
	local at = if typeof(which) == "number" then GunsmithConfig.Slots[which] else which
	if not at or state.at == "Name" and state.punch then
		return
	end
	if state.at == at then
		go("Home")
		return
	end
	local how = standing()
	if isSlot(at) then
		local places = GunsmithConfig.guns()[state.weaponId]
		if how ~= "all" or not places or not places[at] then
			return
		end
	elseif how == "none" or how == "looks" and at ~= "Name" then
		return
	end
	if state.at == "Board" or state.at == "Look" then
		return
	end
	go(at)
	--[[ A finger gets its keys with this same tap, if there is anything to type for: once the tape lies where it
	     belongs, and with no wait between, so that it is still the tap that asks for them. ]]
	if state.at == "Name" and state.scheme == "Touch" and (offer() :: any).does then
		follow()
		state.keysAt = os.clock()
		glass.label.box:CaptureFocus()
	end
end

-- Puts that on the gun to look at.
local function try(id: string)
	local at = state.at
	if not isDrawer(at) then
		return
	end
	local own = onGun(at)
	local was = state.trying or own
	state.picked = id
	if id == was then
		refresh()
		return
	end
	state.trying = if id ~= own then id else nil
	local gun = gunNow()
	local text = shownText()
	if at == "Paint" then
		scene:coat(state.weaponId, text, gun.tag, id)
	else
		scene:show(state.weaponId, text, gun.tag)
		scene:put(id, at, was, function()
			-- Set down on the gun.
			UiSound.play(AudioConfig.UI.Thud, 1.25)
		end)
	end
	scene:watch(scene:point(if isSlot(at) then at else "Mat"))
	refresh()
end

function press.item(index: number)
	local id = pageList()[index]
	if id and state.open and not state.leaving then
		try(id)
	end
end

local function wear(id: string, bought: boolean?)
	local at = state.at
	state.wornAt, state.wornNew, state.wornSaid = os.clock(), bought == true, true
	state.trying = nil
	state.picked = id
	state.taught = true
	-- Written down first: the store says that something changed before `fit` is back here.
	local build = GunBuild.with(state.weaponId, gunNow().build, at, id)
	state.text = GunBuild.encode(state.weaponId, build)
	SmithStore:fit(state.weaponId, build)
	if isSlot(at) then
		scene:key(at)
	else
		UiSound.play(AudioConfig.UI.Stamp)
	end
	refresh()
end

function press.main()
	if not state.open or state.leaving then
		return
	end
	local now = offer()
	local does = now and now.does
	local id = state.picked
	if not does then
		return
	end
	if does == "type" then
		glass.label.box:CaptureFocus()
	elseif does == "name" or does == "unname" then
		local text = if does == "name" then trimmed(state.typed) else ""
		state.keysAt = -1
		glass.label.box:ReleaseFocus()
		if SmithStore:name(state.weaponId, text) then
			UiSound.play(AudioConfig.UI.MenuConfirm)
		end
		refresh()
	elseif does == "fit" and id then
		if state.trying ~= id then
			try(id)
		end
		wear(id)
	elseif does == "off" and id then
		local at = state.at
		local gun = gunNow()
		local build = GunBuild.with(state.weaponId, gun.build, at, nil)
		state.trying, state.picked = nil, nil
		state.text = GunBuild.encode(state.weaponId, build)
		SmithStore:fit(state.weaponId, build)
		scene:show(state.weaponId, state.text, gun.tag)
		if at ~= "Paint" then
			scene:put(nil, at, id)
		end
		-- A part is unscrewed. A charm is unhooked, and a paint is only gone.
		UiSound.play(if isSlot(at) then AudioConfig.UI.WrenchOff else AudioConfig.UI.MeleeDraw)
		refresh()
	elseif does == "street" and id then
		local place = placeOf(id)
		if place and callController("MapVoteController", "isOpen") ~= true then
			-- Up from the bench first: the one must not lie over the other.
			finish("street")
			SeasonWord.open(place)
		end
	elseif does == "buy" and id then
		if state.trying ~= id then
			try(id)
		end
		-- Written down before it is asked for: what comes back is told by it.
		state.buying = { id = id, weaponId = state.weaponId, at = state.at, since = os.clock() }
		if SmithStore:buy(id) then
			UiSound.play(AudioConfig.UI.MenuConfirm)
		else
			state.buying = nil
		end
		refresh()
	end
end

-- ── a hand that carries ─────────────────────────────────────────────────────

local function overBench(at: Vector2): Vector3?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	-- A finger must not lie on what it carries.
	local lift = if state.scheme == "Touch" then OVER_FINGER * glass.factor else 0
	local ray = camera:ViewportPointToRay(at.X, at.Y - lift)
	local high = GunsmithConfig.Bench.At.Position.Y + 0.9
	if ray.Direction.Y > -0.05 then
		return nil
	end
	return ray.Origin + ray.Direction * ((high - ray.Origin.Y) / ray.Direction.Y)
end

function press.grab(index: number): boolean
	local id = pageList()[index]
	if not id or state.leaving or id == (state.trying or onGun(state.at)) and state.at ~= "Paint" then
		return false
	end
	scene:settle()
	state.dragging = id
	UiSound.play(AudioConfig.UI.MenuHover)
	return true
end

function press.drag(_: number, at: Vector2)
	local id = state.dragging
	local point = id and overBench(at)
	if id and point then
		scene:carry(id, point)
	end
end

function press.drop(_: number, at: Vector2)
	local id = state.dragging
	state.dragging = nil
	if not id or not state.open or state.leaving then
		return
	end
	local lifted = at - Vector2.new(0, if state.scheme == "Touch" then OVER_FINGER * glass.factor else 0)
	if glass:isOver(scene, if isSlot(state.at) then state.at else nil, lifted, SNAP) then
		try(id)
	else
		scene:release(id)
	end
end

function press.turn(way: Vector2)
	if state.open and state.at == "Look" then
		scene:turnBy(way.X * 0.009, way.Y * 0.006)
	end
end

function press.gun(index: number)
	local entry = (boardPage())[index]
	if entry and entry.mine then
		UiSound.play(AudioConfig.UI.MeleeDraw)
		takeUp(entry.id)
	end
end

-- ── the label maker ─────────────────────────────────────────────────────────

--[[ What the tape can take while somebody types: capitals, figures and a few signs, as the server reads it
     (Shared/Util/GunName), but with the space a next word begins after. ]]
local function punchable(text: string): string
	local clean = string.gsub(text, "\226\128[\152\153]", "'")
	clean = string.gsub(string.upper(clean), "[^A-Z0-9 %-%.'!]", "")
	clean = string.gsub(clean, " +", " ")
	clean = string.gsub(clean, "^ ", "")
	return string.sub(clean, 1, GunsmithConfig.NameLength)
end

function press.typed(text: string)
	if not state.open or state.at ~= "Name" or state.punch then
		return
	end
	local clean = punchable(text)
	if clean ~= text then
		-- This comes back here once more, clean.
		glass.label.box.Text = clean
		return
	end
	if clean == state.typed then
		return
	end
	if #clean > #state.typed then
		UiSound.play(AudioConfig.UI.TypeKey)
	end
	state.typed = clean
	refresh()
end

-- Where a phone's keys begin, from the top of the glass, or 0 while there are none.
local function keyboardTop(): number
	local ok, top = pcall(function()
		if not UserInputService.OnScreenKeyboardVisible then
			return 0
		end
		local at = UserInputService.OnScreenKeyboardPosition.Y - glass.gui.AbsolutePosition.Y
		--[[ Nobody says whether that is counted from under Roblox's own bar. How tall the keys are leaves no
		     doubt, and they stand on the foot of the glass. The higher of the two hides nothing. ]]
		local tall = UserInputService.OnScreenKeyboardSize.Y
		return if tall > 0 then math.min(at, glass.gui.AbsoluteSize.Y - tall) else at
	end)
	return if ok and typeof(top) == "number" then top / glass.factor else 0
end

--[[ NAME is pressed twice by many a thumb, and the second press lands beside the tape, which has gone up over the
     keys by then: that took the keys away as they came. For so long after the first press they come back. ]]
local TWICE = 0.6
local BACK_AFTER = 0.1

function press.typing(on: boolean, enter: boolean?)
	local since = state.keysAt
	if
		not on
		and not enter
		and state.open
		and state.at == "Name"
		and since > 0
		and os.clock() - since < TWICE
	then
		state.keysAt = 0
		task.delay(BACK_AFTER, function()
			if
				state.open
				and not state.leaving
				and state.at == "Name"
				and state.keysAt == 0
				and not state.punch
			then
				glass.label.box:CaptureFocus()
			end
		end)
	end
	state.typing = on
	if not on then
		-- Also when BACK took the box away: the tape must not hang there without keys the next time.
		glass.keyboard = 0
	end
	if not state.open or state.at ~= "Name" then
		return
	end
	if on then
		glass.keyboard = keyboardTop()
	end
	aim()
	refresh()
	if not on and enter then
		local now = offer()
		if now and now.does == "name" then
			press.main()
		end
	end
end

--[[ The letters of a name that has come through, one after the other onto the tape. Then the tape is on the
     gun. ]]
local function punchStep(dt: number)
	local work = state.punch
	if not work then
		return
	end
	work.t += dt
	local due = if UiMotion.isReduced() then #work.text else math.floor(work.t / SMITH.Punch)
	if due > work.done and work.done < #work.text then
		work.done = math.min(due, #work.text)
		glass.label.box.Text = string.sub(work.text, 1, work.done)
		UiSound.play(AudioConfig.UI.PunchKey, nil, (work.done % 3) / 2)
	end
	if work.done >= #work.text and work.t > #work.text * SMITH.Punch + 0.35 then
		state.punch = nil
		scene:show(state.weaponId, gunNow().text, gunNow().tag)
		state.tag = gunNow().tag
		UiSound.play(AudioConfig.UI.Stamp)
		glass:tell(
			if work.text ~= "" then "THIS ONE IS CALLED " .. work.text .. " NOW" else "THE NAME IS OFF"
		)
		refresh()
	end
end

-- ── sitting down and getting up ─────────────────────────────────────────────

function follow()
	local ok, why = pcall(glass.follow, glass, scene)
	if not ok then
		Hold.guarded("writing", function()
			error(why, 0)
		end)
	end
end

local function stepAll(dt: number)
	if not state.open then
		return
	end
	hold:keep()
	if state.dark ~= state.darkTo then
		local by = dt / SMITH.Dark
		state.dark = if state.darkTo > state.dark
			then math.min(state.dark + by, state.darkTo)
			else math.max(state.dark - by, state.darkTo)
		glass:dim(state.dark)
	end
	if state.at == "Look" then
		local stick = keys:stick()
		if stick.Magnitude > 0 then
			scene:turnBy(stick.X * dt * 2.6, -stick.Y * dt * 1.6)
		end
	end
	local moved = scene:isGliding() or scene.drawer:isMoving() or glass.dirty
	scene:step(dt)
	punchStep(dt)
	glass:step()
	if moved or scene:isGliding() then
		follow()
	end
	local out = isDrawer(state.at) and scene:isDrawerOut()
	if out ~= state.drawerOut then
		state.drawerOut = out
		follow()
		if out then
			-- What lies there has been seen as soon as the drawer stands open: the flags stay until one looks away.
			local seen = pageList()
			refreshKeys()
			lookedAt(seen)
		end
	end
	if state.wornSaid and os.clock() - state.wornAt >= JUST_ON then
		state.wornSaid = false
		refresh()
	end
	if state.typing and state.at == "Name" then
		-- A phone's keys come up a moment after the tape has been touched, and slide.
		local top = keyboardTop()
		if math.abs(top - glass.keyboard) > 2 then
			glass.keyboard = top
			aim(true)
			glass.dirty = true
		end
	end
	if state.sat then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or (root.Position - state.sat).Magnitude > AWAY then
			finish("away")
		end
	end
end

--[[ Everything as it was, now. Safe to call from anywhere and as often as one likes. ]]
function finish(why: string)
	if not state.open then
		return
	end
	local from, weaponId = state.from, state.weaponId
	-- First what is somebody's: what was only tried is nobody's, and what was changed goes to the server.
	-- (`buying` stays: what is paid for goes on the gun when the answer comes, whoever has got up meanwhile.)
	state.trying, state.picked, state.dragging, state.punch = nil, nil, nil, nil
	state.typing, state.wornSaid = false, false
	Hold.guarded("sending", function()
		SmithStore:flush()
	end)
	state.open = false
	state.leaving = false
	state.run += 1
	Hold.guarded("render", function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)
	Hold.guarded("typing", function()
		glass.label.box:ReleaseFocus()
	end)
	Hold.guarded("keys", function()
		keys:unbind()
	end)
	Hold.guarded("glass", function()
		glass:settle()
		glass:dim(0)
	end)
	glass.gui.Enabled = false
	glass.keyboard = 0
	Hold.guarded("bench", function()
		if scene then
			scene:destroy()
		end
	end)
	scene = nil
	if hold then
		hold:give()
	end
	hold = nil
	Hold.guarded("ahead", Ahead.look)
	state.sat = nil
	state.at = "Home"
	UiSound.play(AudioConfig.UI.MenuBack)
	-- Back to where one came from, for somebody who got up by themselves.
	if why == "up" and menuIsOpen() then
		if from == "shop" then
			local entry = EconomyConfig.get(weaponId)
			callController("ShopController", "open", entry and entry.category, weaponId)
		elseif from == "loadout" then
			callController("LoadoutController", "open")
		elseif from == "inventory" then
			callController("InventoryController", "reopen")
		end
	end
end

--[[ Getting up: the gun snaps together and the lamp goes out behind one. ]]
function leave()
	if not state.open or state.leaving then
		return
	end
	local run = state.run
	-- The end is booked before anything moves.
	task.delay(SMITH.Leave, function()
		if state.open and state.run == run then
			finish("up")
		end
	end)
	if UiMotion.isReduced() then
		finish("up")
		return
	end
	state.leaving = true
	keys:set({}, nil)
	Hold.guarded("leaving", function()
		scene:show(state.weaponId, gunNow().text, gunNow().tag)
		scene:apart(false)
	end)
	task.delay(math.max(SMITH.Leave - SMITH.Dark - 0.12, 0.1), function()
		if state.open and state.run == run then
			state.darkTo = 1
		end
	end)
end

--[[ Why it does not open, said where it was asked for. A button that does nothing looks broken, and on a phone
     nobody can read the output. ]]
local function refuse(words: string)
	UiSound.play(AudioConfig.UI.MenuBack)
	if menuIsOpen() then
		callController("MenuParty", "notice", words)
	else
		callController("HudController", "showNotice", words)
	end
end

-- The file and the line of an error, which is all a player has to tell anybody: "GLASS 1017".
local function placeOf(why: any): string
	local file, line = string.match(tostring(why), "([%w_]+)%.?l?u?a?u?:(%d+):")
	return if file then string.upper(file) .. " " .. line else "NO LINE"
end

local function broke(why: any)
	finish("error")
	refuse("THE GUNSMITH DID NOT OPEN. TELL US: " .. placeOf(why))
end

-- Nobody sits down while a film runs.
local function allowed(): boolean
	for _, name in { "IntroController", "CutsceneController", "ExitController" } do
		if callController(name, "isRunning") == true then
			return false
		end
	end
	return true
end

function GunsmithController:isOpen(): boolean
	return state.open
end

--[[ `weaponId` is the gun to lay on the mat, the primary of the active kit when nobody says. `from` is where
     one goes back to: "menu", "shop", "loadout", or "round" for the bench inside one. ]]
function GunsmithController:open(weaponId: string?, from: string?)
	local came = if typeof(from) == "string" then from else "menu"
	local asked = if typeof(weaponId) == "string" and weaponId ~= "" then weaponId else nil
	-- One whose file is not there cannot lie on the mat.
	if asked and not NewGuns.isIn(asked) then
		asked = nil
	end
	if state.open and not state.leaving then
		-- Asked again without a gun, as the bench in a round is by a second press: what lies there stays.
		if asked and asked ~= state.weaponId then
			takeUp(asked)
		end
		return
	elseif state.open then
		finish("again")
	end
	-- One that is not a round's own is the menu's: not in the middle of a wave, and not over a vote.
	if came ~= "round" and (not menuIsOpen() or Covering.voteUp()) then
		return
	end
	local id = asked or BoardList.first(came)
	if not id then
		refuse("THERE IS NO GUN HERE TO WORK ON")
		return
	elseif not allowed() then
		refuse("THE FILM IS NOT OVER YET. TRY AGAIN")
		return
	end
	furnish()
	state.open = true
	state.leaving = false
	state.run += 1
	state.from = came
	state.scheme = scheme()
	state.at = "Home"
	state.page = 1
	state.drawerOut = false
	state.dark, state.darkTo = 1, 0
	state.began = os.clock()
	state.wrong = 0
	glass.gui.Enabled = true
	glass:dim(1)
	local ok, wrong = Hold.guarded("sitting down", function()
		hold = Hold.take(glass.gui, came == "round")
		local camera = Workspace.CurrentCamera
		glass:layout(state.scheme == "Touch")
		Ahead.rest()
		Ahead.shapes()
		scene = Scene.new(camera, camera, glass.compact, glass.touch)
		keys:bind()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		state.sat = if came == "round" and root then root.Position else nil
		takeUp(id, false)
		aim(true)
		scene:lightUp()
		RunService:BindToRenderStep(RENDER_NAME, RENDER_PRIORITY, function(dt: number)
			local fine, why = pcall(stepAll, dt)
			if fine then
				state.wrong = 0
				return
			end
			Hold.guarded("frame", function()
				error(why, 0)
			end)
			-- One that goes wrong costs that frame. When they all do, there is nothing to sit at.
			state.wrong += 1
			if state.wrong >= GIVE_UP then
				broke(why)
			end
		end)
		if glass.tall > glass.wide then
			glass:tell(
				if state.scheme == "Touch"
					then "TURN YOUR SCREEN SIDEWAYS FOR MORE ROOM"
					else "MAKE THE WINDOW WIDER FOR MORE ROOM"
			)
		end
	end)
	if not ok then
		broke(wrong)
	end
end

-- At once: for whatever comes over it.
function GunsmithController:close()
	finish("closed")
end

function GunsmithController:toggle()
	if state.open then
		leave()
	else
		self:open()
	end
end

--[[ Where something is on this screen, for whoever shows somebody new around (UI/TourController). ]]
function GunsmithController:spot(name: string): ({ GuiObject }, GuiButton?)
	furnish()
	if name == "Back" then
		return { glass.back.holder }, glass.back.holder
	elseif name == "Main" then
		return { glass.main.button }, glass.main.button
	elseif name == "Sheet" then
		return { glass.board.holder }, nil
	end
	local tape = glass.tapes[name]
	if tape then
		return { tape.holder }, tape.holder
	end
	return {}, nil
end

-- ── what comes from outside ─────────────────────────────────────────────────

--[[ Paid for in the last moment before somebody got up, was got up by the wave, or went on to another drawer
     or gun: onto the gun it was bought for, as BUY promised. ]]
local function fitLate()
	local buying = state.buying
	if not buying or not buying.paid or not SmithStore:owns(buying.id) then
		return
	end
	state.buying = nil
	local build = SmithStore:gun(buying.weaponId).build
	SmithStore:fit(buying.weaponId, GunBuild.with(buying.weaponId, build, buying.at, buying.id))
	SmithStore:flush()
end

local function onAnswer(answer: any)
	if not state.open or state.leaving then
		local buying = state.buying
		if buying and buying.id == answer.id then
			if answer.ok == true then
				buying.paid = true
				fitLate()
			else
				state.buying = nil
			end
		end
		return
	end
	if answer.id == "Name" then
		if answer.weaponId ~= state.weaponId then
			return
		end
		if answer.ok == true then
			state.typed = gunNow().tag
			if state.at == "Name" then
				state.punch = { text = state.typed, done = 0, t = 0 }
				glass.label.box.Text = ""
			end
		else
			UiSound.play(AudioConfig.UI.MenuBack)
			glass:tell(tostring(answer.reason or "TRY AGAIN IN A MOMENT"))
		end
		refresh()
		return
	end
	local buying = state.buying
	local mine = buying ~= nil and buying.id == answer.id
	if mine then
		state.buying = nil
	end
	local definition = GunsmithConfig.item(answer.id) :: any
	if answer.ok == true then
		UiSound.play(AudioConfig.UI.Purchase)
		glass:pay(dollars(), scrip(), true)
		if mine then
			-- (The purchase and the sync that says so come one after the other. Either may be first.)
			buying.paid = true
			state.buying = buying
		elseif definition then
			glass:tell(definition.name .. " IS YOURS")
		end
	else
		UiSound.play(AudioConfig.UI.MenuBack)
		glass:tell(tostring(answer.reason or "NOT THIS TIME"))
	end
	refresh()
end

-- What was paid for goes onto the gun as soon as it is somebody's.
local function wearBought()
	local buying = state.buying
	if not buying or not buying.paid or not SmithStore:owns(buying.id) then
		return
	end
	glass:tell((GunsmithConfig.item(buying.id) :: any).name .. " IS YOURS")
	if state.at ~= buying.at or state.weaponId ~= buying.weaponId then
		-- Not what is looked at any more.
		fitLate()
		return
	end
	state.buying = nil
	if not state.trying then
		-- The drawer was shut and opened again meanwhile.
		try(buying.id)
	end
	-- (Whoever tries another one by now has it in the drawer.)
	if state.trying == buying.id then
		wear(buying.id, true)
	end
end

local function onChanged()
	if not state.open or state.leaving then
		fitLate()
		return
	end
	wearBought()
	local gun = gunNow()
	if gun.text ~= state.text or gun.tag ~= state.tag and not state.punch then
		-- It has something else on it than it had here: a profile that came late, or another gun's news.
		state.text, state.tag = gun.text, gun.tag
		if state.trying and state.trying == onGun(state.at) then
			state.trying = nil
		end
		scene:show(state.weaponId, shownText(), gun.tag)
	end
	if SmithStore:isReady() and standing() ~= "none" and state.levels[state.weaponId] ~= gun.level then
		scene:levelTo(gun.level, state.levels[state.weaponId])
		state.levels[state.weaponId] = gun.level
	end
	refresh()
end

local function onLevelled(weaponId: string, level: number, opened: { string }, paid: number)
	if state.open and not state.leaving then
		glass:tell(levelWords(weaponId, level, opened, paid))
		refresh()
	end
end

--[[ A round is running that this player is in, or is about to be. Somebody who has left it, or came too late
     for it, keeps their menu and this. ]]
local function calledAway(): boolean
	local now = Workspace:GetAttribute(GA.RoundState)
	if now ~= Enums.RoundState.Starting and now ~= Enums.RoundState.InProgress then
		return false
	end
	local watching = Enums.SurvivorState.Spectating
	return player:GetAttribute(PA.LeftMatch) ~= true
		and Attributes.get(player, PA.State, watching) ~= watching
end

local function lookRound()
	if not state.open then
		return
	end
	if state.from == "round" then
		local now = Workspace:GetAttribute(GA.RoundState)
		local how = Attributes.get(player, PA.State, "")
		local well = how == Enums.SurvivorState.Healthy or how == Enums.SurvivorState.Hurt
		if now ~= Enums.RoundState.InProgress and now ~= Enums.RoundState.Starting or not well then
			finish("round")
		end
	elseif calledAway() then
		finish("round")
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function GunsmithController:init()
	gui = Glass.screen(trove)
	furnish = Later.on("GunsmithController", function()
		glass = Glass.new(gui, trove, press)
		keys = Keys.new(gui, press)
	end)
end

function GunsmithController:start()
	trove:add(WayBack.on(gui, function()
		press.back()
	end))
	trove:connect(gui:GetPropertyChangedSignal("Enabled"), function()
		-- PAUSED has gone from in front of it, and a controller is on one of its buttons again.
		if gui.Enabled and scene then
			refresh()
		end
	end)
	trove:add(Ahead.watch(function(): boolean
		return not state.open
	end))
	trove:add(SafeArea.changed:connect(function()
		if state.open then
			glass:layout(state.scheme == "Touch")
			aim(true)
			refresh()
		end
	end))
	local input = Registry.find("InputController")
	if input and input.schemeChanged then
		trove:add(input.schemeChanged:connect(function()
			state.scheme = scheme()
			if state.open and not state.leaving then
				glass:layout(state.scheme == "Touch")
				aim()
				refresh()
			end
		end))
	end
	trove:add(SmithStore.changed:connect(onChanged))
	trove:add(SmithStore.answered:connect(onAnswer))
	trove:add(SmithStore.levelled:connect(onLevelled))
	for _, name in { "ProfileController", "ProgressionController" } do
		local store = Registry.find(name)
		if store and store.changed then
			trove:add(store.changed:connect(function()
				if state.open and not state.leaving then
					refresh()
				end
			end))
		end
	end

	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), lookRound)
	trove:connect(player:GetAttributeChangedSignal(PA.State), lookRound)
	trove:connect(player.CharacterRemoving, function()
		if state.open and state.from == "round" then
			finish("gone")
		end
	end)
	trove:connect(Remotes.Event.MapVoteStarted.OnClientEvent, function()
		finish("vote")
	end)
	local difficulty = Registry.find("DifficultyPage")
	if difficulty then
		trove:add(difficulty.asked:connect(function()
			finish("vote")
		end))
	end
	-- What the round has to say to somebody who sits at the bench in it. The HUD that says it otherwise is off.
	trove:connect(Remotes.Event.Notice.OnClientEvent, function(payload: any)
		if
			state.open
			and state.from == "round"
			and typeof(payload) == "table"
			and typeof(payload.text) == "string"
		then
			glass:tell(string.upper(payload.text))
		end
	end)
	trove:connect(Remotes.Event.SmithBench.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		if payload.open == true then
			if not menuIsOpen() then
				GunsmithController:open(nil, "round")
			end
		elseif state.from == "round" then
			finish("told")
		end
	end)
end

function GunsmithController:destroy()
	finish("destroyed")
	if glass then
		glass:destroy()
	end
	trove:destroy()
end

Registry.register("GunsmithController", GunsmithController)

return GunsmithController
