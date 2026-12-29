--[[
	stairs_clock — what the round waits for in somebody's first round (GameModeConfig.FirstRound): alone and new, the gate
	is 25 seconds, the prep 8, and the howl of the first wave comes after two; everybody else has 45, 15 and what the
	wave's own quiet is. And a friend who comes while the gate is up makes it a team's. `case=` runs one of them.
]]

return {
	seconds = 4000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local Modes = S.lib("Config/GameModeConfig")
		local First, Classic = Modes.FirstRound, Modes.Classic
		local only, first = S.opt("case", nil), true
		local mostQuiet = S.lib("Config/DirectorConfig").WaveShape.StalkMax + Modes.Alone.Quiet

		local function case(name: string, f: () -> ())
			if only and not string.find(name, only, 1, true) then
				return
			end
			if not first then
				S.restart()
			end
			first = false
			S.log("== %s", name)
			f()
		end
		local function join(name: string, rounds: number)
			local c = S.join(name)
			S.till(function()
				return c.loaded and S.service("ProfileService"):isReady(c.player)
			end, 60, name .. " is here")
			S.service("ProfileService"):getLifetime(c.player).rounds = rounds
			return c
		end
		-- Seconds of each part of the wait, from the prep's first moment: the gate, the prep, the quiet, and how long the wave is.
		local function measure(ready: { any }?, during: (() -> ())?): (number, number, number)
			S.till(function()
				return S.attr(GA.ReadyHold) == true and (S.attr("FL_IntroAt") or 0) == 0
			end, 120, "the gate is up")
			local at = S.now()
			if during then
				during()
			end
			local left = (S.attr(GA.WaveEndsAt) or 0) - S.world():GetServerTimeNow()
			local gate = S.now() - at + left
			if ready then
				S.wait(2)
				for _, one in ready do
					one.fire("SetReady", true)
				end
			end
			S.till(function()
				return S.attr(GA.ReadyHold) ~= true
			end, 90, "the gate opens")
			local opened = S.now()
			if not ready then
				S.expect(
					math.abs(opened - at - gate) < 1.5,
					"the clock said %.1f and it was %.1f",
					gate,
					opened - at
				)
			end
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress"
			end, 60, "wave 1")
			local began = S.now()
			local clock = (S.attr(GA.RoundEndsAt) or 0) - S.world():GetServerTimeNow()
			if S.attr(GA.Mode) == "Classic" then
				S.expect(
					math.abs(clock - (Classic.TotalDuration - Classic.PrepDuration)) < 0.6,
					"Classic has %.1f s to go as wave 1 begins",
					clock
				)
			end
			S.till(function()
				return S.service("DirectorService"):getWaveStep() == "Warn"
			end, 40, "the howl")
			local wave = (S.attr(GA.WaveEndsAt) or 0) - S.world():GetServerTimeNow() + S.now() - began
			local long = Modes.getWave(1).duration
				* (if S.attr(GA.Mode) == "Campaign" then S.lib("Config/CampaignConfig").Ladder.Longer else 1)
			S.expect(math.abs(wave - long) < 1, "wave 1 is %.1f s and not %.1f", wave, long)
			S.log("gate %.1f, prep %.1f, quiet %.1f", gate, began - opened, S.now() - began)
			return gate, began - opened, S.now() - began
		end
		local function isShort(gate: number, prep: number, quiet: number)
			S.expect(math.abs(gate - First.ReadyCap) < 1.2, "the gate is %.1f s", gate)
			S.expect(math.abs(prep - First.Prep) < 0.8, "the prep is %.1f s", prep)
			S.expect(math.abs(quiet - First.Quiet) < 1, "the quiet is %.1f s", quiet)
		end
		local function isWhole(gate: number, prep: number, quiet: number, alone: boolean)
			S.expect(math.abs(gate - Classic.ReadyCap) < 1.2, "the gate is %.1f s", gate)
			S.expect(math.abs(prep - Classic.PrepDuration) < 0.8, "the prep is %.1f s", prep)
			S.expect(quiet > 5 and quiet < mostQuiet + 1, "the quiet is %.1f s", quiet)
			S.expect(not alone or quiet > 7, "alone it is %.1f s", quiet)
		end

		for _, mode in { "Campaign", "Classic" } do
			case(mode .. ", new and alone", function()
				local a = join("Ana", 0)
				S.round({ mode = mode, map = "Clinton", clients = { a } })
				isShort(measure())
			end)
		end
		case("new and alone, and READY", function()
			local a = join("Ana", 0)
			S.round({ mode = "Campaign", map = "Clinton", clients = { a } })
			isShort(measure({ a }))
		end)
		case("one round behind them", function()
			local a = join("Ana", 1)
			S.round({ mode = "Campaign", map = "Clinton", clients = { a }, difficulty = "Easy" })
			local gate, prep, quiet = measure()
			isWhole(gate, prep, quiet, true)
		end)
		case("two who are new", function()
			local a, b = join("Ana", 0), join("Bea", 0)
			S.round({ mode = "Campaign", map = "Clinton", clients = { a, b } })
			local gate, prep, quiet = measure()
			isWhole(gate, prep, quiet, false)
		end)
		case("a friend comes at the gate", function()
			local a = join("Ana", 0)
			S.round({ mode = "Classic", map = "Clinton", clients = { a } })
			local gate, prep, quiet = measure(nil, function()
				S.wait(8)
				local b = join("Bea", 9)
				b.fire("RequestMode", "Classic")
				S.till(function()
					return b.root() ~= nil
				end, 20, "Bea has a body")
				S.wait(0.5)
			end)
			isWhole(gate, prep, quiet, false)
		end)
		case("a profile nobody could read", function()
			local a = join("Ana", 0)
			local profiles = S.service("ProfileService")
			local real = profiles.isDegraded
			profiles.isDegraded = function()
				return true
			end
			S.round({ mode = "Classic", map = "Clinton", clients = { a } })
			local gate, prep, quiet = measure()
			isWhole(gate, prep, quiet, true)
			profiles.isDegraded = real
		end)
		case("a pause at the gate", function()
			local a = join("Ana", 0)
			S.round({ mode = "Campaign", map = "Clinton", clients = { a } })
			S.till(function()
				return S.attr(GA.ReadyHold) == true and (S.attr("FL_IntroAt") or 0) == 0
			end, 120, "the gate is up")
			local at = S.now()
			S.wait(3)
			a.fire("SetPause", true)
			S.wait(20)
			S.expect(S.attr(GA.ReadyHold) == true, "it waits through a pause")
			a.fire("SetPause", false)
			S.till(function()
				return S.attr(GA.ReadyHold) ~= true
			end, 60, "the gate opens")
			S.expect(math.abs(S.now() - at - 20 - First.ReadyCap) < 2, "it was %.1f s", S.now() - at - 20)
		end)
		case("switched off", function()
			S.G.core.E.patch = function(path, source)
				return if string.find(path, "GameModeConfig.lua", 1, true)
					then (string.gsub(source, "(FirstRound = table%.freeze%({%s+Enabled = )true", "%1false"))
					else nil
			end
			S.restart()
			S.expect(S.lib("Config/GameModeConfig").FirstRound.Enabled == false, "it is off")
			local a = join("Ana", 0)
			S.round({ mode = "Campaign", map = "Clinton", clients = { a } })
			local gate, prep, quiet = measure()
			isWhole(gate, prep, quiet, true)
			S.G.core.E.patch = nil
		end)
	end,
}
