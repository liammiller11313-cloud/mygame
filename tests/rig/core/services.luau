--!native
--[[
	services — what a server and a client need alike: RunService, CollectionService, HttpService, TweenService,
	Debris, BindableEvent, Sound and AnimationTrack over virtual time, and `wire`, what a remote does to its arguments.

	An engine calls this once after the core is there; it only puts members on classes. What differs between the
	two sides (IsServer, who owns the Heartbeat, where a remote goes) is written by each engine.
]]

return function(core: any)
	local T, A, S, I = core.T, core.A, core.S, core.I
	local typeof = T.typeof
	local V = {}

	-- ── RunService ──────────────────────────────────────────────────────────

	V.isServer = true
	V.isStudio = false
	A.define("RunService", {
		IsServer = function()
			return V.isServer
		end,
		IsClient = function()
			return not V.isServer
		end,
		IsStudio = function()
			return V.isStudio
		end,
		IsRunning = function()
			return true
		end,
		IsRunMode = function()
			return false
		end,
		IsEdit = function()
			return false
		end,
	})
	--[[ Raises the events of RunService in their places; the engine sets S.phases itself and calls these. ]]
	function V.preSimulation(run: any, dt: number)
		I.raise(run, "PreSimulation", dt)
		I.raise(run, "Stepped", S.now, dt)
	end
	function V.postSimulation(run: any, dt: number)
		I.raise(run, "PostSimulation", dt)
	end

	-- ── CollectionService ───────────────────────────────────────────────────

	A.define("CollectionService", {
		AddTag = function(_, instance, tag)
			instance:AddTag(tag)
		end,
		RemoveTag = function(_, instance, tag)
			instance:RemoveTag(tag)
		end,
		HasTag = function(_, instance, tag)
			return instance:HasTag(tag)
		end,
		GetTags = function(_, instance)
			return instance:GetTags()
		end,
		GetTagged = function(_, tag)
			return table.clone(I.tagEntry(tag).order)
		end,
		GetInstanceAddedSignal = function(_, tag)
			return I.tagEntry(tag).added
		end,
		GetInstanceRemovedSignal = function(_, tag)
			return I.tagEntry(tag).removed
		end,
		GetAllTags = function()
			local list = {}
			for tag, entry in I.tagged do
				if #entry.order > 0 then
					table.insert(list, tag)
				end
			end
			return list
		end,
	})

	-- ── HttpService ─────────────────────────────────────────────────────────

	local ESCAPES = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
	local function encode(value: any, out: { string }, seen: { [any]: boolean })
		local kind = typeof(value)
		if kind == "string" then
			table.insert(out, '"' .. string.gsub(value, '[%c"\\]', function(c)
				return ESCAPES[c] or string.format("\\u%04x", string.byte(c))
			end) .. '"')
		elseif kind == "number" then
			if value ~= value or math.abs(value) == math.huge then
				table.insert(out, "null")
			elseif value == math.floor(value) and math.abs(value) < 1e15 then
				table.insert(out, string.format("%d", value))
			else
				table.insert(out, string.format("%.17g", value))
			end
		elseif kind == "boolean" then
			table.insert(out, tostring(value))
		elseif kind == "table" then
			if seen[value] then
				error("tables cannot be cyclic", 0)
			end
			seen[value] = true
			if #value > 0 or next(value) == nil then
				table.insert(out, "[")
				for i = 1, #value do
					if i > 1 then
						table.insert(out, ",")
					end
					encode(value[i], out, seen)
				end
				table.insert(out, "]")
			else
				table.insert(out, "{")
				local first = true
				local keys = {}
				for key in value do
					if type(key) == "string" or type(key) == "number" then
						table.insert(keys, key)
					end
				end
				table.sort(keys, function(a, b)
					return tostring(a) < tostring(b)
				end)
				for _, key in keys do
					if not first then
						table.insert(out, ",")
					end
					first = false
					encode(tostring(key), out, seen)
					table.insert(out, ":")
					encode(value[key], out, seen)
				end
				table.insert(out, "}")
			end
			seen[value] = nil
		else
			table.insert(out, "null")
		end
	end
	function V.encode(value: any): string
		local out = {}
		encode(value, out, {})
		return table.concat(out)
	end
	local function clean(value: any): any
		-- The runner's word for null is no value of the game's.
		if type(value) == "table" then
			local out = {}
			for key, v in value do
				out[key] = clean(v)
			end
			return out
		elseif type(value) == "userdata" then
			return nil
		end
		return value
	end
	function V.decode(text: string): any
		local ok, value = pcall(jsondecode, text)
		if not ok then
			error("Can't parse JSON", 0)
		end
		return clean(value)
	end
	local guids = T.Random.new(77)
	A.define("HttpService", {
		JSONEncode = function(_, value)
			return V.encode(value)
		end,
		JSONDecode = function(_, text)
			if type(text) ~= "string" then
				error("Argument 1 missing or nil", 2)
			end
			return V.decode(text)
		end,
		GenerateGUID = function(_, braces: boolean?)
			local function hex(n: number): string
				local out = ""
				for _ = 1, n do
					out ..= string.format("%x", guids:NextInteger(0, 15))
				end
				return out
			end
			local text =
				string.upper(table.concat({ hex(8), hex(4), "4" .. hex(3), "a" .. hex(3), hex(12) }, "-"))
			return if braces == false then text else "{" .. text .. "}"
		end,
		UrlEncode = function(_, text)
			return (
				string.gsub(text, "[^%w%-_%.~]", function(c)
					return string.format("%%%02X", string.byte(c))
				end)
			)
		end,
	})

	-- ── Debris ──────────────────────────────────────────────────────────────

	A.define("Debris", {
		AddItem = function(_, item, seconds: number?)
			if not I.isInstance(item) then
				error("Argument 1 missing or nil", 2)
			end
			S.task.delay(seconds or 10, function()
				if not item._dead then
					pcall(item.Destroy, item)
				end
			end)
		end,
	})

	-- ── BindableEvent, BindableFunction ─────────────────────────────────────

	A.define("BindableEvent", {
		Fire = function(self, ...)
			I.raise(self, "Event", ...)
		end,
	})
	A.define("BindableFunction", {
		Invoke = function(self, ...)
			local x = I.rare(self)
			while not x.OnInvoke do
				S.sleep(0)
			end
			return x.OnInvoke(...)
		end,
	})

	-- ── ContentProvider ─────────────────────────────────────────────────────

	V.preloaded = {} :: { any }
	V.assetFails = nil :: ((string) -> boolean)? -- which ids do not load
	A.define("ContentProvider", {
		PreloadAsync = function(_, list, callback)
			S.sleep(0.05)
			for _, item in list do
				table.insert(V.preloaded, item)
				if callback then
					local id = if type(item) == "string" then item else I.fullName(item)
					local fails = V.assetFails and V.assetFails(id)
					callback(
						id,
						if fails then A.enums.AssetFetchStatus.Failure else A.enums.AssetFetchStatus.Success
					)
				end
			end
		end,
		GetAssetFetchStatus = function()
			return A.enums.AssetFetchStatus.Success
		end,
		RequestQueueSize = { default = 0 },
	})

	-- ── tweens ──────────────────────────────────────────────────────────────

	local pi = math.pi
	local EASE: { [string]: (number) -> number } = {
		Linear = function(t)
			return t
		end,
		Sine = function(t)
			return 1 - math.cos(t * pi / 2)
		end,
		Quad = function(t)
			return t * t
		end,
		Cubic = function(t)
			return t * t * t
		end,
		Quart = function(t)
			return t ^ 4
		end,
		Quint = function(t)
			return t ^ 5
		end,
		Exponential = function(t)
			return if t <= 0 then 0 else 2 ^ (10 * (t - 1))
		end,
		Circular = function(t)
			return 1 - math.sqrt(math.max(0, 1 - t * t))
		end,
		Back = function(t)
			return t * t * (2.70158 * t - 1.70158)
		end,
		Elastic = function(t)
			if t <= 0 or t >= 1 then
				return t
			end
			return -(2 ^ (10 * (t - 1))) * math.sin((t - 1.075) * 2 * pi / 0.3)
		end,
		Bounce = function(t)
			t = 1 - t
			local v
			if t < 1 / 2.75 then
				v = 7.5625 * t * t
			elseif t < 2 / 2.75 then
				t -= 1.5 / 2.75
				v = 7.5625 * t * t + 0.75
			elseif t < 2.5 / 2.75 then
				t -= 2.25 / 2.75
				v = 7.5625 * t * t + 0.9375
			else
				t -= 2.625 / 2.75
				v = 7.5625 * t * t + 0.984375
			end
			return 1 - v
		end,
	}
	function V.ease(t: number, style: any, direction: any): number
		local f = EASE[style.Name] or EASE.Linear
		t = math.clamp(t, 0, 1)
		if direction.Name == "In" then
			return f(t)
		elseif direction.Name == "Out" then
			return 1 - f(1 - t)
		end
		return if t < 0.5 then f(t * 2) / 2 else 1 - f(2 - t * 2) / 2
	end
	local LERP: { [string]: (any, any, number) -> any } = {
		number = function(a, b, t)
			return a + (b - a) * t
		end,
		boolean = function(a, b, t)
			return if t >= 1 then b else a
		end,
		EnumItem = function(a, b, t)
			return if t >= 1 then b else a
		end,
		UDim = function(a, b, t)
			return T.UDim.new(a.Scale + (b.Scale - a.Scale) * t, a.Offset + (b.Offset - a.Offset) * t)
		end,
		Rect = function(a, b, t)
			return T.Rect.new(a.Min:Lerp(b.Min, t), a.Max:Lerp(b.Max, t))
		end,
		NumberRange = function(a, b, t)
			return T.NumberRange.new(a.Min + (b.Min - a.Min) * t, a.Max + (b.Max - a.Max) * t)
		end,
	}
	for _, name in { "Vector3", "Vector2", "CFrame", "Color3", "UDim2" } do
		LERP[name] = function(a, b, t)
			return a:Lerp(b, t)
		end
	end

	local tweens: { any } = {}
	local owners = {} -- instance -> property -> the tween that has it now
	V.tweens = tweens
	local function settle(tween: any, state: string)
		local b = tween._b
		local at = table.find(tweens, tween)
		if at then
			table.remove(tweens, at)
		end
		local mine = owners[b.target]
		if mine then
			for name in b.goals do
				if mine[name] == tween then
					mine[name] = nil
				end
			end
			if next(mine) == nil then
				owners[b.target] = nil
			end
		end
		I.put(tween, "PlaybackState", A.enums.PlaybackState[state])
		if state ~= "Paused" then
			I.raise(tween, "Completed", A.enums.PlaybackState[state])
		end
	end
	A.define("TweenBase", {
		Play = function(self)
			local b = self._b
			if self.PlaybackState.Name == "Playing" then
				return
			end
			local info = b.info
			if self.PlaybackState.Name ~= "Paused" then
				b.time = -info.DelayTime
				b.from = {}
				for name in b.goals do
					b.from[name] = b.target[name]
				end
			end
			-- A property belongs to the tween that was played last.
			local mine = owners[b.target]
			if not mine then
				mine = {}
				owners[b.target] = mine
			end
			for name in b.goals do
				local other = mine[name]
				if other and other ~= self then
					other._b.lost = other._b.lost or {}
					other._b.lost[name] = true
				end
				mine[name] = self
			end
			b.lost = nil
			I.put(self, "PlaybackState", A.enums.PlaybackState.Playing)
			table.insert(tweens, self)
		end,
		Pause = function(self)
			if self.PlaybackState.Name == "Playing" then
				settle(self, "Paused")
			end
		end,
		Cancel = function(self)
			if self.PlaybackState.Name == "Playing" or self.PlaybackState.Name == "Paused" then
				settle(self, "Cancelled")
			end
		end,
	})
	A.class("Tween").destroyed = function(self)
		local at = table.find(tweens, self)
		if at then
			table.remove(tweens, at)
		end
	end
	A.define("TweenService", {
		Create = function(_, target, info, goals)
			if not I.isInstance(target) then
				error(string.format("Unable to cast %s to Object", typeof(target)), 2)
			elseif typeof(info) ~= "TweenInfo" then
				error(string.format("Unable to cast %s to TweenInfo", typeof(info)), 2)
			end
			for name, value in goals do
				local member = target._c.members[name]
				if type(member) ~= "table" or not member.prop then
					error(
						string.format(
							"TweenService:Create no property named '%s' for object '%s'",
							name,
							target.Name
						),
						2
					)
				end
				local kind = typeof(value)
				if not LERP[kind] then
					error(
						string.format(
							"TweenService:Create property named '%s' cannot be tweened due to type mismatch (property is a '%s', but given type is '%s')",
							name,
							member.kind,
							kind
						),
						2
					)
				end
				if typeof(target[name]) ~= kind then
					error(
						string.format(
							"TweenService:Create property named '%s' on object '%s' is not a data type that can be tweened (%s, given %s)",
							name,
							target.Name,
							typeof(target[name]),
							kind
						),
						2
					)
				end
			end
			local tween = I.make("Tween")
			tween._b = { target = target, info = info, goals = table.clone(goals), time = 0, from = {} }
			I.put(tween, "Instance", target)
			I.put(tween, "TweenInfo", info)
			I.put(tween, "PlaybackState", A.enums.PlaybackState.Begin)
			return tween
		end,
		GetValue = function(_, alpha: number, style: any, direction: any)
			return V.ease(alpha, style, direction)
		end,
	})
	--[[ Moves every tween on; the engine calls it once a frame. ]]
	function V.stepTweens(dt: number)
		if #tweens == 0 then
			return
		end
		for _, tween in table.clone(tweens) do
			local b = tween._b
			if tween.PlaybackState.Name ~= "Playing" then
				continue
			end
			if b.target._dead then
				settle(tween, "Cancelled")
				continue
			end
			b.time += dt
			if b.time < 0 then
				continue
			end
			local info = b.info
			local length = math.max(info.Time, 1e-6)
			local once = if info.Reverses then length * 2 else length
			local rounds = if info.RepeatCount < 0 then math.huge else info.RepeatCount + 1
			local over = b.time >= once * rounds
			local t = if over then (if info.Reverses then 0 else 1) else (b.time % once) / length
			if t > 1 then
				t = 2 - t
			end
			local eased = if over and not info.Reverses
				then 1
				else V.ease(t, info.EasingStyle, info.EasingDirection)
			for name, goal in b.goals do
				if not (b.lost and b.lost[name]) then
					b.target[name] = if eased == 1 and over
						then goal
						else LERP[typeof(goal)](b.from[name], goal, eased)
				end
			end
			if over then
				settle(tween, "Completed")
			end
		end
	end

	-- ── sounds ──────────────────────────────────────────────────────────────

	V.soundLength = function(_id: string): number
		return 2
	end
	V.soundsPlayed = 0
	local function soundState(self): any
		local b = self._b
		if not b then
			b = { playing = false, from = 0, at = 0, token = 0 }
			self._b = b
		end
		return b
	end
	local function soundTime(self): number
		local b = soundState(self)
		if not b.playing then
			return b.at
		end
		local t = b.at + (S.now - b.from) * self.PlaybackSpeed
		return if self.Looped then t % math.max(self.TimeLength, 0.01) else math.min(t, self.TimeLength)
	end
	local function plan(self)
		local b = soundState(self)
		b.token += 1
		local token = b.token
		if self.Looped or not b.playing then
			return
		end
		local left = (self.TimeLength - b.at) / math.max(self.PlaybackSpeed, 0.01)
		S.task.delay(left, function()
			if b.token == token and b.playing and not self._dead then
				b.playing, b.at = false, 0
				I.notify(self, "Playing")
				I.raise(self, "Ended", self.SoundId)
			end
		end)
	end
	local function play(self, from: number?)
		local b = soundState(self)
		b.playing, b.from, b.at = true, S.now, from or 0
		V.soundsPlayed += 1
		plan(self)
		I.notify(self, "Playing")
		I.raise(self, if from then "Resumed" else "Played", self.SoundId)
	end
	local function halt(self, keep: boolean)
		local b = soundState(self)
		if not b.playing then
			return
		end
		b.at = if keep then soundTime(self) else 0
		b.playing = false
		b.token += 1
		I.notify(self, "Playing")
		I.raise(self, if keep then "Paused" else "Stopped", self.SoundId)
	end
	local playingProperty = {
		get = function(self)
			return self._b ~= false and self._b.playing
		end,
		set = function(self, value)
			if value and not soundState(self).playing then
				play(self, soundState(self).at)
			elseif not value then
				halt(self, true)
			end
		end,
	}
	A.define("Sound", {
		Play = function(self)
			play(self, nil)
		end,
		Stop = function(self)
			halt(self, false)
		end,
		Pause = function(self)
			halt(self, true)
		end,
		Resume = function(self)
			if not soundState(self).playing then
				play(self, soundState(self).at)
			end
		end,
		Playing = playingProperty,
		IsPlaying = playingProperty,
		isPlaying = playingProperty,
		IsPaused = {
			get = function(self)
				return not soundState(self).playing
			end,
		},
		IsLoaded = {
			get = function(self)
				return self.SoundId ~= ""
			end,
		},
		TimeLength = {
			get = function(self)
				return if self.SoundId == "" then 0 else V.soundLength(self.SoundId)
			end,
		},
		TimePosition = {
			get = soundTime,
			set = function(self, value)
				local b = soundState(self)
				b.at, b.from = value, S.now
				plan(self)
			end,
		},
		PlaybackLoudness = {
			get = function(self)
				return if soundState(self).playing then 100 else 0
			end,
		},
	})
	A.class("Sound").copied = function(_, copy)
		copy._b = false
	end

	-- ── animations ──────────────────────────────────────────────────────────

	--[[ Length in seconds, whether it loops, and its markers { { name, time } }, by animation id. A scenario or an
	     engine may put its own here; nil means it never loads and its Length stays 0. ]]
	V.animation = function(_id: string): (number?, boolean?, { { any } }?)
		return 1, false, nil
	end
	local function trackTime(self): number
		local b = self._b
		if not b.playing then
			return b.at
		end
		local t = b.at + (S.now - b.from) * b.speed
		return if self.Looped and b.length > 0 then t % b.length else math.clamp(t, 0, b.length)
	end
	local function planTrack(self)
		local b = self._b
		b.token += 1
		local token = b.token
		if not b.playing or b.speed <= 0 or b.length <= 0 then
			return
		end
		local now = trackTime(self)
		for _, marker in b.markers or {} do
			if marker[2] >= now then
				S.task.delay((marker[2] - now) / b.speed, function()
					if b.token == token and b.playing then
						local s = b.signals and b.signals[marker[1]]
						if s then
							S.fire(s, marker[3] or "")
						end
						I.raise(self, "KeyframeReached", marker[1])
					end
				end)
			end
		end
		S.task.delay((b.length - now) / b.speed, function()
			if b.token ~= token or not b.playing then
				return
			end
			if self.Looped then
				b.at, b.from = 0, S.now
				I.raise(self, "DidLoop")
				planTrack(self)
				return
			end
			b.playing, b.at = false, 0
			I.put(self, "IsPlaying", false)
			I.raise(self, "Stopped")
			I.raise(self, "Ended")
		end)
	end
	A.define("AnimationTrack", {
		Play = function(self, _fade, weight, speed)
			local b = self._b
			b.playing, b.from, b.at, b.speed = true, S.now, 0, speed or 1
			I.put(self, "IsPlaying", true)
			I.put(self, "WeightTarget", weight or 1)
			I.put(self, "WeightCurrent", weight or 1)
			I.put(self, "Speed", b.speed)
			planTrack(self)
			if b.animator then
				b.animator._b[self] = true
				I.raise(b.animator, "AnimationPlayed", self)
			end
		end,
		Stop = function(self)
			local b = self._b
			if b.playing then
				b.playing, b.at = false, 0
				b.token += 1
				I.put(self, "IsPlaying", false)
				I.raise(self, "Stopped")
				I.raise(self, "Ended")
			end
		end,
		AdjustSpeed = function(self, speed)
			local b = self._b
			b.at = trackTime(self)
			b.from, b.speed = S.now, speed or 1
			I.put(self, "Speed", b.speed)
			planTrack(self)
		end,
		AdjustWeight = function(self, weight)
			I.put(self, "WeightTarget", weight or 1)
			I.put(self, "WeightCurrent", weight or 1)
		end,
		GetMarkerReachedSignal = function(self, name)
			local b = self._b
			b.signals = b.signals or {}
			b.signals[name] = b.signals[name] or S.signal(name)
			return b.signals[name]
		end,
		GetTimeOfKeyframe = function(self, name)
			for _, marker in self._b.markers or {} do
				if marker[1] == name then
					return marker[2]
				end
			end
			error("Could not find a keyframe by that name!", 2)
		end,
		Length = {
			get = function(self)
				return self._b.length
			end,
		},
		TimePosition = {
			get = trackTime,
			set = function(self, value)
				local b = self._b
				b.at, b.from = value, S.now
				planTrack(self)
			end,
		},
	})
	function V.loadAnimation(animator: any, animation: any): any
		if not I.isInstance(animation) or not animation:IsA("Animation") then
			error("Argument 1 missing or nil", 3)
		end
		local length, looped, markers = V.animation(animation.AnimationId)
		local track = I.make("AnimationTrack")
		animator._b = animator._b or {}
		track._b = {
			animator = animator,
			length = length or 0,
			markers = markers,
			playing = false,
			from = 0,
			at = 0,
			speed = 1,
			token = 0,
		}
		I.put(track, "Animation", animation)
		I.put(track, "Looped", looped == true)
		track.Name = animation.Name
		return track
	end
	A.define("Animator", {
		LoadAnimation = function(self, animation)
			return V.loadAnimation(self, animation)
		end,
		GetPlayingAnimationTracks = function(self)
			local list = {}
			for track in self._b or {} do
				if track._b.playing then
					table.insert(list, track)
				end
			end
			return list
		end,
	})

	-- ── what goes over a remote ─────────────────────────────────────────────

	--[[
		A copy of the arguments as the other side gets them. `sees(instance)` says whether an instance is there for
		it. Functions and threads become nil, metatables are gone, a table with an array in it loses its other keys,
		keys that are not strings become them.
	]]
	function V.wire(sees: (any) -> boolean, ...): ...any
		local function copy(value: any, above: { [any]: boolean }): any
			local kind = type(value)
			if kind == "function" or kind == "thread" then
				return nil
			end
			if kind ~= "table" then
				return value
			end
			local name = typeof(value)
			if name == "Instance" then
				return if sees(value) then value else nil
			elseif name ~= "table" then
				return value
			end
			if above[value] then
				error("tables cannot be cyclic", 0)
			end
			above[value] = true
			local out = {}
			if rawget(value, 1) ~= nil then
				for i, v in ipairs(value) do
					out[i] = copy(v, above)
				end
			else
				for key, v in next, value do
					local k = key
					if type(k) ~= "string" then
						k = if typeof(k) == "Instance" then "<Instance> (" .. k.Name .. ")" else tostring(k)
					end
					out[k] = copy(v, above)
				end
			end
			above[value] = nil
			return out
		end
		local n = select("#", ...)
		local args = { ... }
		for i = 1, n do
			args[i] = copy(args[i], {})
		end
		return table.unpack(args, 1, n)
	end
	--[[ About how many bytes the arguments take, for the limit of an UnreliableRemoteEvent. ]]
	function V.sizeOf(value: any): number
		local kind = typeof(value)
		if kind == "string" then
			return #value + 2
		elseif kind == "number" then
			return 9
		elseif kind == "boolean" or kind == "nil" then
			return 1
		elseif kind == "table" then
			local n = 2
			for key, v in value do
				n += (if type(key) == "string" then #key + 2 else 0) + V.sizeOf(v)
			end
			return n
		elseif kind == "CFrame" then
			return 20
		elseif kind == "Vector3" then
			return 13
		end
		return 8
	end

	return V
end
