--!strict
--[[
	Later — a page is built when somebody reaches for it, not while the game loads.

	── WHY ─────────────────────────────────────────────────────────────────────
	Every page of the menu used to be built at boot and stood switched off behind it. Five of
	them (how hard it is to be, INVENTORY, GUNSMITH, CAREER and THE STREET) were two fifths of
	the nine thousand instances a phone held while all it showed was a title and eight words,
	and most visits open one of them or none.

	── HOW ─────────────────────────────────────────────────────────────────────
	A screen makes its ScreenGui at boot, as ever: which of two is in front goes by which was
	made first, and UI/WayBack is told of it there. What is in it waits here:

		furnish = Later.on("CareerController", function()
			...
		end)

	`furnish` builds it once and does nothing after that. The screen calls it first thing in its
	own `open`, so it is all there in the frame it is opened in, however quick somebody is and
	whoever opens it. `ready` builds it by its name a little sooner: the menu's row calls that
	when a mouse, a thumb or a controller reaches its word, which is before the press is over.

	Off, everything is built at boot as it was.
]]

local Later = {
	Enabled = true,
}

local waiting: { [string]: () -> () } = {}

function Later.on(name: string, build: () -> ()): () -> ()
	local built = false
	local function furnish()
		if not built then
			built = true
			waiting[name] = nil
			build()
		end
	end
	if Later.Enabled then
		waiting[name] = furnish
	else
		furnish()
	end
	return furnish
end

-- Now, if it has not been built. A name nobody waits under is nothing to do.
function Later.ready(name: string)
	local furnish = waiting[name]
	if furnish then
		furnish()
	end
end

return Later
