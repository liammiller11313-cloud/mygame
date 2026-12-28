--[[
	server — the small stand-in for the other side: it makes the remotes the real server would have made, answers
	the one question a client asks at the start, writes down what the client sends and brings what a scene says
	the server said. It decides nothing. Attributes on Workspace and the players are set by the scene itself.
]]

return function(E)
	local A, S, I = E.A, E.S, E.I

	-- Both sides see what is in the game here: there is one tree.
	local function sees(instance): boolean
		return instance._g == true and not instance._dead
	end
	local function wire(...)
		return table.pack(E.V.wire(sees, ...))
	end

	E.onSend = nil :: ((string, ...any) -> ())? -- a scene may answer what the client sends

	local function sends(self, ...)
		local args = wire(...)
		local name = self._p.Name
		table.insert(E.sent, { name = name, args = args, at = S.now })
		if E.onSend then
			local f = E.onSend
			-- After the round trip, as an answer would be.
			S.task.delay(1 / S.hz, function()
				f(name, table.unpack(args, 1, args.n))
			end)
		end
	end
	A.define("RemoteEvent", { FireServer = sends })
	A.define("UnreliableRemoteEvent", { FireServer = sends })
	A.define("RemoteFunction", {
		InvokeServer = function(self, ...)
			local args = wire(...)
			table.insert(E.sent, { name = self._p.Name, args = args, at = S.now })
			S.sleep(0.1)
			local answer = E.answers[self._p.Name]
			if type(answer) == "function" then
				answer = answer(table.unpack(args, 1, args.n))
			end
			return (E.V.wire(sees, answer))
		end,
	})
	--[[ What a RemoteFunction gives back, by name: a value or a function of what was asked. The one there is, the
	     state at the start, is said as the server's buildInitialState does: out of the attributes. ]]
	E.answers = {
		RequestInitialState = function()
			local function of(name: string, default)
				local value = E.workspace:GetAttribute(name)
				return if value == nil then default else value
			end
			local survivors = {}
			for _, player in E.service("Players"):GetPlayers() do
				table.insert(survivors, {
					userId = player.UserId,
					name = player.Name,
					displayName = player.DisplayName,
					state = player:GetAttribute("FL_State") or "Spectating",
					health = player:GetAttribute("FL_Health") or 0,
					tempHealth = player:GetAttribute("FL_TempHealth") or 0,
					incapCount = player:GetAttribute("FL_IncapCount") or 0,
					isBlackAndWhite = false,
					flowDistance = 0,
				})
			end
			return {
				roundState = of("FL_RoundState", "Lobby"),
				pacingState = of("FL_PacingState", "Relax"),
				teamIntensity = 0,
				objective = of("FL_Objective", ""),
				mode = of("FL_Mode", "Classic"),
				waveIndex = of("FL_WaveIndex", 0),
				wavePhase = of("FL_WavePhase", "Over"),
				waveEndsAt = of("FL_WaveEndsAt", 0),
				roundEndsAt = of("FL_RoundEndsAt", 0),
				difficulty = of("FL_Difficulty", "Medium"),
				maxSurvivors = 8,
				serverTime = S.epoch + S.now,
				survivors = survivors,
			}
		end,
	} :: { [string]: any }

	--[[ The folder of remotes, made by the game's own Shared/Net/Remotes: run once as the server would run it, with
	     a RunService that says so. The client's own copy finds it there. ]]
	function E.outfit()
		local shared = I.findChild(E.service("ReplicatedStorage"), "Shared")
		local net = assert(shared and I.findChild(shared, "Net"), "no Shared/Net in this tree")
		local module = assert(I.findChild(net, "Remotes"), "no Shared/Net/Remotes in this tree")
		local path = module._path
		local real = E.env.shared
		local asServer = setmetatable({
			GetService = function(_, name: string)
				if name == "RunService" then
					return {
						IsServer = function()
							return true
						end,
						IsClient = function()
							return false
						end,
						IsStudio = function()
							return false
						end,
					}
				end
				return E.service(name)
			end,
		}, { __index = E.game })
		local f, message = loadchunk(
			readfile(E.tree .. "/" .. path),
			"=" .. path,
			setmetatable({ game = asServer, script = module }, { __index = real })
		)
		assert(f, message)
		local ok, trouble = false, nil
		S.call(function()
			local good, why = pcall(f)
			ok, trouble = good, why
		end)
		assert(ok, "Shared/Net/Remotes could not be run as the server: " .. tostring(trouble))
		E.net = assert(
			I.findChild(E.service("ReplicatedStorage"), "FadingLightNet"),
			"Remotes made no FadingLightNet"
		)
	end

	--[[ A remote arrives. One nobody listens to yet waits, as in Roblox, for whoever connects first; that is not
	     done here: it fails, because in a scene it is a mistake. ]]
	function E.hear(name: string, ...)
		local remote = I.findChild(E.net, name) or error("no remote named " .. name, 2)
		local args = wire(...)
		I.raise(remote, "OnClientEvent", table.unpack(args, 1, args.n))
		S.drain()
	end
end
