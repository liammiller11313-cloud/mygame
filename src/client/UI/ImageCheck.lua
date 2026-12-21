--!nonstrict
--[[
	ImageCheck — did that picture actually arrive?

	Every image in this game is an id typed into a config, and there is no way
	to be sure an id is right from anywhere but a client that has tried to fetch
	it. When one is wrong the ImageLabel simply draws nothing. Nothing throws,
	nothing logs, and what is left behind is almost always something that looks
	like a design decision: a black menu, a blank map card, a boot screen that
	holds on nothing. That is the worst way for anything to fail, because the
	person who could fix it never learns there is anything to fix.

	So: hand every image id in the game through here once, with a name for it.

	── THE ONE THAT KEEPS HAPPENING ────────────────────────────────────────────
	A DECAL ID WHERE AN IMAGE ID WAS WANTED.

	Uploading a picture to Roblox makes two things: the image, and a Decal that
	wraps it. The id shown on a Creator Store page, on an inventory tile, and in
	the toolbox is the DECAL's. An ImageLabel wants the image INSIDE it and
	draws nothing when handed the wrapper. Both ids are real, both belong to
	you, both are the same length, and no amount of staring at the config tells
	them apart. To get the right one: insert the decal in Studio and read the id
	off its Texture property.

	── AND THE ONE THAT IS WORSE ───────────────────────────────────────────────
	An asset that is private, still in moderation, or owned by an account that
	does not own this place, fails PER CLIENT. It loads perfectly in Studio for
	the person who uploaded it, and fails for everybody who plays the game. A
	check that only ever runs on the author's machine would never see it — this
	one runs for every player, which is the only place the truth is.

	── THREE CHECKS, DELIBERATELY ──────────────────────────────────────────────
	The SHAPE of the id is checked immediately and needs no network: an empty
	string, a bare number, the legacy `http://www.roblox.com/asset/?id=` form,
	stray whitespace, `rbxasset://` instead of `rbxassetid://`. These are typos
	and they are worth catching before a round trip.

	Then, in the background, the picture is DRAWN: put on an ImageLabel in a
	screen of this client's own, preloaded through that label, and given a few
	seconds for the label to report IsLoaded. A picture that draws is never
	reported, whatever anything else said about it. That is the whole contract,
	because a warning about a picture that is plainly on screen teaches everyone
	who reads it to skip the line that one day will not be.

	Only a picture that did NOT draw is looked at further, and only to say why:
	GetProductInfo for what the id actually is (a Decal, some other kind of
	asset), and otherwise the fetch status PreloadAsync gave the label.

	── WHY THROUGH A LABEL, AND NOT THE ID ─────────────────────────────────────
	It used to hand PreloadAsync the bare id string. On alpha60 that reported
	every picture in the game as "could not be fetched (Failure)", all four map
	cards, the splash mark and the menu photograph, while every one of them was
	on screen. Preloading ImageLabels carrying the same ids reported Success, and
	the labels IsLoaded. A string tells the engine nothing about what kind of
	content the id is meant to be; a label is exactly how the game uses it, so a
	label is the only fetch whose answer is about the picture the player sees.

	── IT NEVER CHANGES WHAT IS ON SCREEN ──────────────────────────────────────
	This warns and does nothing else. A caller that wants a fallback should
	build one; substituting a placeholder from in here would replace one silent
	wrong picture with a different silent wrong picture, and the degraded state
	of a missing image is usually already correct — a black menu, an empty card.
	What was missing was never the pixels. It was knowing.

	(The test labels are the one thing it adds: two pixels each, at a tenth of
	their opacity, in the corner of a screen at the very back, for a few seconds
	per id, gone with the check. Nobody can see them, and a picture has to be
	drawn to be tested.)
]]

local ContentProvider = game:GetService("ContentProvider")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EngineCompat = require(ReplicatedStorage:WaitForChild("Shared").Util.EngineCompat)

local ImageCheck = {}

--[[ One fetch per id for the lifetime of the client, however many callers ask.
     The map vote asks for one card per map every time it opens, and a vote that
     re-fetches on every round would be three requests a map for nothing. ]]
local seen: { [string]: boolean } = {}

--[[ Named so the warning can say WHICH picture: an id on its own sends whoever
     reads the log grepping for a number. Several callers can name the same id
     (nothing stops two maps sharing a card), so this is a list. ]]
local names: { [string]: { string } } = {}

--[[ How long a test label is given to draw once its fetch has come back,
     before the picture is called broken. A fetched picture draws within a frame
     or two; this is slack for a busy cold join, and it only ever delays the
     warning about a picture that is already not showing. ]]
local DRAW_GRACE = 12
local DRAW_POLL = 0.25

local function describe(id: string): string
	local list = names[id]
	if not list or #list == 0 then
		return id
	end
	return string.format("%s (%s)", table.concat(list, ", "), id)
end

--[[ The advice, once, because it is the whole value of the warning and it has
     to be in every one of them — a log line that says "failed" and stops has
     told somebody they have a problem and not how to look at it. ]]
local DECAL_FIX = "Insert the decal in Studio and read the id off its Texture property — that is the "
	.. "image, and it is what an ImageLabel wants."

local ADVICE = "The usual cause is a DECAL id: the id shown on a Creator Store page or an inventory "
	.. "tile wraps the image rather than being it. "
	.. DECAL_FIX
	.. " Otherwise the asset is private, in moderation, or owned by an account that does not own this "
	.. "place — which fails per player and still loads in Studio for whoever uploaded it."

-- Roblox's own numbering. An ImageLabel draws the first and cannot draw the second.
local ASSET_TYPE_IMAGE = 1
local ASSET_TYPE_DECAL = 13

--[[
	Typos, caught without a network.

	Returns the reason it is malformed, or nil if the shape is fine. Shape being
	fine says nothing about whether the asset exists; that is the fetch's job.
]]
local function shapeProblem(id: string): string?
	if id ~= (string.gsub(id, "%s", "")) then
		return "it contains whitespace"
	end
	if string.match(id, "^https?://") then
		return "it is a URL. The legacy http://www.roblox.com/asset/?id= form is not a content id; "
			.. "use rbxassetid:// and the bare number"
	end
	if string.match(id, "^rbxasset://") then
		return "rbxasset:// addresses a file shipped inside Roblox Studio, not an upload. An uploaded "
			.. "picture is rbxassetid://"
	end
	local digits = string.match(id, "^rbxassetid://(%d+)$")
	if digits then
		if tonumber(digits) == 0 then
			return "id 0 is not an asset. If the picture is meant to be absent, use an empty string"
		end
		return nil
	end

	--[[ The other two schemes an ImageLabel legitimately takes, passed through
	     without inspection. rbxthumb:// is a live thumbnail — a player headshot,
	     a group emblem — whose tail is a query string and not an id at all;
	     rbxgameasset:// addresses an asset by NAME inside this experience. This
	     game uses neither today. They are here because a shape check that is
	     wrong about a valid scheme is worse than no shape check: it teaches
	     whoever hits it that this warning can be ignored. ]]
	if string.match(id, "^rbxthumb://") or string.match(id, "^rbxgameasset://") then
		return nil
	end

	if string.match(id, "^%d+$") then
		return "it is a bare number. An ImageLabel wants the rbxassetid:// prefix"
	end
	if string.match(id, "^rbxassetid://") then
		return "what follows rbxassetid:// is not a plain number"
	end
	return "it is not a content id"
end

--[[
	What Roblox thinks this asset actually IS: its AssetTypeId, 1 for an Image
	and 13 for a Decal, or nil when the lookup could not be made.

	This is how the warning can say a picture is a DECAL rather than only that it
	did not draw. A decal's id is numeric, so the shape gate passes it, and the
	decal asset genuinely exists and genuinely downloads, so the fetch can report
	Success while the label draws nothing. What tells it apart is the kind of
	thing the id names, and GetProductInfo is what says.

	Asked only about a picture that did not draw, and that is deliberate: it is
	an HTTP call, it yields, and it is rate limited, so it is spent explaining a
	failure rather than confirming a success. It is also allowed to fail without
	meaning anything. A request that times out tells you nothing about the
	asset, so a failure here just leaves the fetch status to speak.
]]
local function assetTypeOf(digits: string): number?
	local assetId = tonumber(digits)
	if not assetId then
		return nil
	end
	local ok, info = pcall(function()
		-- By its 2026 name where the engine has it; see EngineCompat.
		local getInfo = EngineCompat.method(MarketplaceService, "GetProductInfoAsync", "GetProductInfo")
		return getInfo(MarketplaceService, assetId, Enum.InfoType.Asset)
	end)
	if not ok or typeof(info) ~= "table" then
		return nil -- the network, not the asset. See above.
	end
	return tonumber(info.AssetTypeId)
end

--[[ The screen the test labels sit in: this client's own, at the very back,
     made when a test starts and taken away when the last one finishes. Not
     reset on respawn, so a death mid-check does not take a test with it. ]]
local holder: ScreenGui? = nil
local playerGui: Instance? = nil
local running = 0

--[[ The control: a picture every client ships inside Roblox itself, drawn in
     the same screen as the tests. It needs no network and cannot be a decal,
     so if IT never reports IsLoaded either, labels are not being loaded on
     this client right now (a window that is not drawing, an engine that does
     not update the flag) and a test label that stayed unloaded proves nothing.
     A missing control only ever makes this quieter, never louder. ]]
local CONTROL_IMAGE = "rbxasset://textures/face.png"
local control: ImageLabel? = nil

local function faintLabel(name: string, image: string, parent: Instance?): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Size = UDim2.fromOffset(2, 2)
	--[[ Faint rather than invisible. A label that is fully transparent may be
	     skipped by the renderer, and an undrawn label never loads anything. ]]
	label.ImageTransparency = 0.9
	label.Image = image
	label.Parent = parent
	return label
end

local function testScreen(): ScreenGui?
	if holder and holder.Parent then
		return holder
	end
	local player = Players.LocalPlayer
	if not player then
		return nil
	end
	local gui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 10)
	if not gui then
		return nil
	end
	-- Another test may have made the screen while this one waited.
	if holder and holder.Parent then
		return holder
	end
	playerGui = gui
	local screen = Instance.new("ScreenGui")
	screen.Name = "FL_ImageCheck"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = -1000
	screen.Parent = gui
	holder = screen
	control = faintLabel("Control", CONTROL_IMAGE, screen)
	return screen
end

--[[ Whether the label says its picture has loaded, or nil when this engine
     will not say (then nothing here leans on it). ]]
local function loadedOf(label: ImageLabel): boolean?
	local ok, loaded = pcall(function()
		return label.IsLoaded
	end)
	if not ok then
		return nil
	end
	return loaded == true
end

--[[ Whether a test label is somewhere it would be drawn: in an enabled screen
     inside PlayerGui. Only then does an IsLoaded that stays false mean the
     picture failed. The escape film lifts every screen out of PlayerGui while
     it plays, and a label nobody is drawing has nothing to load for. ]]
local function onScreen(screen: ScreenGui?): boolean
	return screen ~= nil and screen.Enabled and playerGui ~= nil and screen.Parent == playerGui
end

--[[
	Draws `id` and reports what happened:
	  drew      the label reported IsLoaded: the picture shows, end of story
	  status    the AssetFetchStatus PreloadAsync gave the label, or nil
	  watched   the label sat on a drawn screen the whole time, IsLoaded could
	            be read and the control loaded, so a picture that did not draw
	            really failed
	  problem   why PreloadAsync could not run at all, or nil
]]
local function drawTest(id: string): (boolean, any, boolean, string?)
	local screen = testScreen()
	local label = faintLabel("Test", id, screen)
	running += 1

	local status: any = nil
	local ok, err = pcall(function()
		ContentProvider:PreloadAsync({ label }, function(_content: string, fetchStatus: any)
			status = fetchStatus
		end)
	end)

	local loaded = loadedOf(label)
	local watched = loaded ~= nil and onScreen(screen)
	local deadline = os.clock() + DRAW_GRACE
	while loaded == false and os.clock() < deadline do
		task.wait(DRAW_POLL)
		loaded = loadedOf(label)
		watched = watched and loaded ~= nil and onScreen(screen)
	end
	watched = watched and control ~= nil and loadedOf(control) == true

	label:Destroy()
	running -= 1
	if running == 0 and holder then
		holder:Destroy()
		holder = nil
		control = nil
	end
	return loaded == true, status, watched, if ok then nil else tostring(err)
end

--[[
	Check one image id, and say so by name if it is not going to draw.

	`what` is what a person would call this picture — "the menu photograph",
	"the CLINTON map card". It ends up in the warning and it is the difference
	between a log line somebody acts on and one they scroll past.

	An EMPTY id is silence, not a warning. Several things in this game are meant
	to have no picture, and an atmosphere layer with no texture set is a feature
	(see UITheme.Dread.HazeImage); warning about a blank that was chosen would
	train everyone to ignore the ones that were not.
]]
function ImageCheck.verify(id: unknown, what: string)
	if id == nil or id == "" then
		return
	end
	if typeof(id) ~= "string" then
		warn(string.format("[ImageCheck] %s is a %s, not an image id.", what, typeof(id)))
		return
	end

	local existing = names[id]
	if existing then
		if not table.find(existing, what) then
			table.insert(existing, what)
		end
	else
		names[id] = { what }
	end

	--[[ Once per id, and the guard sits ABOVE the shape check rather than below
	     it. Not every caller asks once: MapVoteController verifies one card per
	     map as it builds them, so it asks again every time the vote opens. A
	     malformed id that warned per call would print a line per map per round
	     for the rest of the server's life. ]]
	if seen[id] then
		return
	end
	seen[id] = true

	--[[ Shape first, and it stops here if the shape is wrong: a typo sent to
	     the fetch comes back as a bare Failure, or as an error in a pcall
	     (PreloadAsync throws on some malformed content), and either is a worse
	     message than the one already written above. ]]
	local problem = shapeProblem(id)
	if problem then
		warn(string.format("[ImageCheck] %s will not draw: %s.", describe(id), problem))
		return
	end

	--[[ Spawned. PreloadAsync yields until the id resolves or gives up, and one
	     the client cannot see takes seconds to give up. Nothing that builds a
	     screen should wait on a network round trip to do it. The type lookup
	     yields as well, and rides the same thread for the same reason. ]]
	task.spawn(function()
		local drew, status, watched, preloadError = drawTest(id)
		if drew then
			return
		end

		--[[ It did not draw. Now, and only now, find out why. rbxthumb:// and
		     rbxgameasset:// have no asset id to ask about (one is a live query
		     and the other a name), so they go straight to the fetch status; see
		     shapeProblem, which lets both through. ]]
		local digits = string.match(id, "^rbxassetid://(%d+)$")
		local assetType = if digits then assetTypeOf(digits) else nil

		if assetType == ASSET_TYPE_DECAL then
			warn(
				string.format(
					"[ImageCheck] %s is a DECAL, not an image, so it will not draw. %s",
					describe(id),
					DECAL_FIX
				)
			)
			return
		end
		if assetType and assetType ~= ASSET_TYPE_IMAGE then
			warn(
				string.format(
					"[ImageCheck] %s is asset type %s, which an ImageLabel cannot draw. It wants an Image "
						.. "(type %d); a Decal (type %d) is the usual mistake. %s",
					describe(id),
					tostring(assetType),
					ASSET_TYPE_IMAGE,
					ASSET_TYPE_DECAL,
					DECAL_FIX
				)
			)
			return
		end

		if preloadError then
			--[[ PreloadAsync throws where it cannot run at all. Reported as
			     "could not check" rather than "failed", because those are
			     different facts and only one of them is about the asset. Not
			     retried: an environment that cannot fetch on the first call will
			     not manage it on the fourth, and the map vote rebuilds its cards
			     every round. ]]
			warn(string.format("[ImageCheck] could not check %s: %s", describe(id), preloadError))
			return
		end

		if status ~= nil and status ~= Enum.AssetFetchStatus.Success then
			warn(
				string.format(
					"[ImageCheck] %s could not be fetched (%s). %s",
					describe(id),
					tostring(status),
					ADVICE
				)
			)
			return
		end

		--[[ Fetched, by the engine's account (or not reported at all), and still
		     not drawn. This is the decal case when GetProductInfo could not be
		     asked, and it is only said when the label was on a drawn screen the
		     whole time: a label the escape film had lifted out, or an engine that
		     will not report IsLoaded, proves nothing either way and says
		     nothing. ]]
		if watched then
			warn(
				string.format(
					"[ImageCheck] %s did not draw: a label showing it never loaded it in %d seconds. %s",
					describe(id),
					DRAW_GRACE,
					ADVICE
				)
			)
		end
	end)
end

return ImageCheck
