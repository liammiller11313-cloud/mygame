--[[
	services — what a player's machine has round the game's client: the devices in the hands, Roblox's own menus,
	the camera, sounds that are heard, tweens, pictures that are loaded.

	Every method here is one of Roblox's (A.define refuses any other). What the game calls and nobody wrote fails
	loudly and is listed at the end of a run.

	settings a scene or the command line can turn (E.options):
		reduced=1         GuiService.ReducedMotionEnabled
		assets=fail       pictures and sounds do not load
		vibrates=0        no HapticService
]]

return function(E)
	local T, A, S, I, Enum = E.T, E.A, E.S, E.I, E.Enum
	local Vector2, Vector3, CFrame = T.Vector2, T.Vector3, T.CFrame
	local ui, device, options = E.ui, E.device, E.options
	local put, raise = I.put, I.raise
	local task = S.task

	local function on(name: string): boolean
		return options[name] ~= nil and options[name] ~= "0"
	end

	-- ── time and frames ─────────────────────────────────────────────────────

	local bound = {}
	A.define("RunService", {
		BindToRenderStep = function(_, name: string, priority: number, f)
			table.insert(bound, { name = name, priority = priority, f = f })
			table.sort(bound, function(a, b)
				return a.priority < b.priority
			end)
		end,
		UnbindFromRenderStep = function(_, name: string)
			for i = #bound, 1, -1 do
				if bound[i].name == name then
					table.remove(bound, i)
				end
			end
		end,
	})
	E.bound = bound

	-- ── what is in the hands ────────────────────────────────────────────────

	local KEY, KIND = Enum.KeyCode, Enum.UserInputType
	A.define("UserInputService", {
		MouseIconEnabled = { default = true },
		MouseDeltaSensitivity = { default = 1 },
		IsKeyDown = function(_, key)
			return E.input.keys[key] ~= nil
		end,
		GetKeysPressed = function()
			local list = {}
			for _, press in E.input.keys do
				table.insert(list, press.object)
			end
			return list
		end,
		IsMouseButtonPressed = function(_, button)
			local held = E.input.held
			return held ~= nil and held.kind == button
		end,
		GetMouseButtonsPressed = function()
			local held = E.input.held
			return if held and not held.touch then { held.object } else {}
		end,
		GetMouseLocation = function()
			-- Counted from the corner of the camera's picture, the top bar with it.
			local at = E.input.mouse
			return Vector2.new(at.X, at.Y + device.topbar)
		end,
		GetMouseDelta = function()
			return E.input.moved or Vector2.zero
		end,
		GetLastInputType = function()
			return E.input.last
		end,
		GetFocusedTextBox = function()
			return E.input.focused
		end,
		GetConnectedGamepads = function()
			return if device.pad then { KIND.Gamepad1 } else {}
		end,
		GetNavigationGamepads = function()
			return if device.pad then { KIND.Gamepad1 } else {}
		end,
		GetGamepadConnected = function(_, pad)
			return device.pad and pad == KIND.Gamepad1
		end,
		IsGamepadButtonDown = function(_, _pad, key)
			return E.input.pad[key] ~= nil
		end,
		GetGamepadState = function()
			local list = {}
			for key in E.input.PADS do
				local press = E.input.pad[key]
				local stick = E.input["stick" .. key.Name]
				table.insert(
					list,
					if press
						then press.object
						else stick or E.make("InputObject", {
							KeyCode = key,
							UserInputType = KIND.Gamepad1,
							UserInputState = Enum.UserInputState.End,
						})
				)
			end
			return list
		end,
		GetSupportedGamepadKeyCodes = function()
			local list = {}
			for key in E.input.PADS do
				table.insert(list, key)
			end
			return list
		end,
		GamepadSupports = function(_, _pad, key)
			return E.input.PADS[key] == true
		end,
		GetStringForKeyCode = function(_, key)
			local letter = key.Value >= 33 and key.Value < 127
			return if letter then string.upper(string.char(key.Value)) else ""
		end,
		GetImageForKeyCode = function(_, key)
			return "rbxasset://textures/ui/Controls/" .. key.Name .. ".png"
		end,
		GetDeviceRotation = function()
			return nil, CFrame.new()
		end,
	})

	A.define("ContextActionService", {
		BindAction = function(_, name: string, f, button: boolean, ...)
			E.input.bind(name, f, button, 2000, { ... })
		end,
		BindActionAtPriority = function(_, name: string, f, button: boolean, priority: number, ...)
			E.input.bind(name, f, button, priority, { ... })
		end,
		UnbindAction = function(_, name: string)
			E.input.unbind(name)
		end,
		UnbindAllActions = function()
			table.clear(E.input.actions)
		end,
		GetAllBoundActionInfo = function()
			local out = {}
			for _, action in E.input.actions do
				out[action.name] = { inputTypes = action.inputs, priorityLevel = action.priority }
			end
			return out
		end,
	})

	-- ── Roblox's own part of the screen ─────────────────────────────────────

	local function insetRect(insets)
		local x, y, w, h = ui.area(insets)
		return T.Rect.new(x, y, x + w, y + h)
	end
	A.define("GuiService", {
		-- A service has no defaults in the list of classes; these are what a running game finds.
		GuiNavigationEnabled = { default = true },
		AutoSelectGuiEnabled = { default = true },
		CoreGuiNavigationEnabled = { default = true },
		TouchControlsEnabled = { default = true },
		PreferredTransparency = { default = 1 },
		GetGuiInset = function()
			return Vector2.new(0, device.topbar), Vector2.new(0, 0)
		end,
		GetInsetArea = function(_, insets)
			return insetRect(insets)
		end,
		IsTenFootInterface = function()
			return on("console")
		end,
		Select = function(_, parent)
			for _, each in E.input.selectable() do
				if each.object:IsDescendantOf(parent) then
					E.set(E.service("GuiService"), "SelectedObject", each.object)
					return
				end
			end
		end,
		GetEmotesMenuOpen = function()
			return false
		end,
		SetEmotesMenuOpen = function() end,
		GetGameplayPausedNotificationEnabled = function()
			return true
		end,
		SetGameplayPausedNotificationEnabled = function() end,
	})

	--[[ SetCore and its friends: Roblox throws for a name it does not have, and for the first frames of a client
	     for all of them, because its own scripts are not up yet. ]]
	E.core = { enabled = {}, set = {}, notices = {} }
	local CORES = {
		SendNotification = true,
		ChatMakeSystemMessage = true,
		TopbarEnabled = true,
		ResetButtonCallback = true,
		DevConsoleVisible = true,
		BadgesNotificationsActive = true,
		PointsNotificationsActive = true,
		AvatarContextMenuEnabled = true,
		PromptSendFriendRequest = true,
		PromptBlockPlayer = true,
		ChatActive = true,
		ChatWindowSize = true,
		ChatWindowPosition = true,
		ChatBarDisabled = true,
		VRLaserPointerMode = true,
		PlayerListVisible = false,
	}
	A.define("StarterGui", {
		SetCore = function(_, name: string, value)
			if not CORES[name] then
				error(
					string.format("SetCore: %s has not been registered by the CoreScripts", tostring(name)),
					2
				)
			end
			if S.now < 0.2 then
				error(string.format("SetCore: %s has not been registered by the CoreScripts", name), 2)
			end
			E.core.set[name] = value
			if name == "SendNotification" then
				if type(value) ~= "table" or value.Title == nil or value.Text == nil then
					error("SendNotification: Title and Text are needed", 2)
				end
				table.insert(E.core.notices, value)
			end
		end,
		GetCore = function(_, name: string)
			if not CORES[name] then
				error(
					string.format("GetCore: %s has not been registered by the CoreScripts", tostring(name)),
					2
				)
			end
			return E.core.set[name]
		end,
		SetCoreGuiEnabled = function(_, kind, value: boolean)
			E.core.enabled[kind.Name] = value
			if kind.Name == "All" then
				for _, each in Enum.CoreGuiType:GetEnumItems() do
					E.core.enabled[each.Name] = value
				end
			end
		end,
		GetCoreGuiEnabled = function(_, kind)
			return E.core.enabled[kind.Name] ~= false
		end,
	})

	A.define("Lighting", {
		-- Where the sun stands, from the clock alone: up at noon, down at midnight.
		GetSunDirection = function(self)
			local turn = (self.ClockTime - 6) / 12 * math.pi
			return Vector3.new(math.cos(turn), math.sin(turn), 0.3).Unit
		end,
		GetMoonDirection = function(self)
			local turn = (self.ClockTime - 6) / 12 * math.pi
			return -Vector3.new(math.cos(turn), math.sin(turn), 0.3).Unit
		end,
		GetMinutesAfterMidnight = function(self)
			return self.ClockTime * 60
		end,
	})
	A.define("HapticService", {
		IsVibrationSupported = function()
			return device.pad and options.vibrates ~= "0"
		end,
		IsMotorSupported = function()
			return device.pad and options.vibrates ~= "0"
		end,
		GetMotor = function(_, pad, motor)
			return (E.motors or {})[motor] or 0
		end,
		SetMotor = function(_, _pad, motor, value: number)
			E.motors = E.motors or {}
			E.motors[motor] = value
		end,
	})
	A.define("HapticEffect", {
		Play = function(self)
			raise(self, "Ended")
		end,
		Stop = function() end,
		SetWaveformKeys = function() end,
	})

	-- ── words ───────────────────────────────────────────────────────────────

	local function faceOf(font)
		return ui.text.face(
			string.match(font.Family, "([^/]+)%.json$") or font.Family,
			font.Weight.Value,
			font.Style.Value ~= 0
		)
	end
	A.define("TextService", {
		GetTextSize = function(_, words: string, size: number, font, frame)
			if type(words) ~= "string" or type(size) ~= "number" then
				error("GetTextSize: string, number, Font and Vector2 are needed", 2)
			end
			local face = if T.typeof(font) == "EnumItem"
				then T.Font.fromEnum(font)
				else error("GetTextSize wants an Enum.Font", 2)
			local set = ui.text.set({
				text = words,
				face = faceOf(face),
				size = size,
				width = if frame.X > 0 then frame.X else math.huge,
				wrapped = frame.X > 0,
			})
			return Vector2.new(math.ceil(set.width - 0.01), math.ceil(set.height - 0.01))
		end,
		GetTextBoundsAsync = function(_, params)
			task.wait()
			local width = params.Width
			local set = ui.text.set({
				text = params.Text,
				face = faceOf(params.Font),
				size = params.Size,
				rich = params.RichText,
				width = if width > 0 then width else math.huge,
				wrapped = width > 0,
			})
			return Vector2.new(math.ceil(set.width - 0.01), math.ceil(set.height - 0.01))
		end,
	})

	A.define("TextBox", {
		CaptureFocus = function(self)
			E.input.focus(self)
		end,
		ReleaseFocus = function(self, entered: boolean?)
			if E.input.focused == self then
				E.input.release(entered == true)
			end
		end,
		IsFocused = function(self)
			return E.input.focused == self
		end,
	})
	A.define("BasePlayerGui", {
		GetGuiObjectsAtPosition = function(_, x: number, y: number)
			local out = {}
			for _, screen in ui.screens() do
				local pile = ui.pile(screen)
				for i = #pile, 1, -1 do
					if ui.layout.over(pile[i], x, y) then
						table.insert(out, pile[i].object)
					end
				end
			end
			return out
		end,
	})

	-- ── the camera ──────────────────────────────────────────────────────────

	local function project(self, at): (number, number, number)
		local w, h = ui.viewport()
		local see = self._p.CFrame:PointToObjectSpace(at)
		local depth = -see.Z
		local half = math.tan(math.rad(self._p.FieldOfView) / 2)
		local down = if math.abs(depth) < 1e-6 then 1e-6 else depth
		return w / 2 + see.X / (down * half) * h / 2, h / 2 - see.Y / (down * half) * h / 2, depth
	end
	local function rayAt(self, x: number, y: number, depth: number)
		local w, h = ui.viewport()
		local half = math.tan(math.rad(self._p.FieldOfView) / 2)
		local frame = self._p.CFrame
		local way = frame:VectorToWorldSpace(
			Vector3.new((x - w / 2) / (h / 2) * half, -(y - h / 2) / (h / 2) * half, -1)
		).Unit
		return T.Ray.new(frame.Position + way * depth, way)
	end
	A.define("Camera", {
		NearPlaneZ = { default = -0.1 },
		WorldToViewportPoint = function(self, at)
			local x, y, depth = project(self, at)
			local w, h = ui.viewport()
			return Vector3.new(x, y, depth), depth > 0 and x >= 0 and y >= 0 and x <= w and y <= h
		end,
		WorldToScreenPoint = function(self, at)
			local x, y, depth = project(self, at)
			local w, h = ui.viewport()
			return Vector3.new(x, y - device.topbar, depth),
				depth > 0 and x >= 0 and y >= 0 and x <= w and y <= h
		end,
		ViewportPointToRay = function(self, x: number, y: number, depth: number?)
			return rayAt(self, x, y, depth or 0)
		end,
		ScreenPointToRay = function(self, x: number, y: number, depth: number?)
			return rayAt(self, x, y + device.topbar, depth or 0)
		end,
		GetRenderCFrame = function(self)
			return self._p.CFrame
		end,
		GetRoll = function()
			return 0
		end,
		GetPartsObscuringTarget = function()
			return {}
		end,
		ZoomToExtents = function() end,
	})
	-- Every camera has the size of the glass, a ViewportFrame's own one too as far as a script can see.
	local cameraClass = A.class("Camera")
	local before = cameraClass.made
	cameraClass.made = function(self)
		if before then
			before(self)
		end
		local w, h = ui.viewport()
		rawset(self._p, "ViewportSize", Vector2.new(w, h))
	end

	-- ── sounds ──────────────────────────────────────────────────────────────

	-- Playing over time is the core's (core/services.luau). Here is kept what was heard.
	E.heard = {} :: { any } -- { id, name, at }
	local fails = options.assets == "fail"
	local coreSound = A.methods.Sound
	local corePlay = coreSound.Play
	A.define("Sound", {
		Play = function(self)
			table.insert(E.heard, { id = self.SoundId, name = self._p.Name, at = S.now })
			if #E.heard > 2000 then
				table.remove(E.heard, 1)
			end
			corePlay(self)
		end,
		IsLoaded = {
			get = function(self)
				return self.SoundId ~= "" and not fails
			end,
		},
		TimeLength = {
			get = function(self)
				return if self.SoundId == "" or fails then 0 else E.V.soundLength(self.SoundId)
			end,
		},
	})
	A.define("SoundService", {
		PlayLocalSound = function(_, sound)
			sound:Play()
		end,
		SetListener = function(_, kind, value)
			E.listener = { kind, value }
		end,
		GetListener = function()
			local l = E.listener or { Enum.ListenerType.Camera }
			return l[1], l[2]
		end,
	})
	A.define("AudioPlayer", {
		Play = function(self)
			put(self, "IsPlaying", true)
		end,
		Stop = function(self)
			put(self, "IsPlaying", false)
		end,
	})
	A.define("AudioTextToSpeech", {
		Play = function(self)
			put(self, "IsPlaying", true)
			task.delay(1.5, function()
				if not self._dead then
					put(self, "IsPlaying", false)
					raise(self, "Ended")
				end
			end)
		end,
		LoadAsync = function(self)
			task.wait(0.2)
			if fails then
				return Enum.AssetFetchStatus.Failure
			end
			put(self, "TimeLength", 1.5)
			put(self, "IsLoaded", true)
			return Enum.AssetFetchStatus.Success
		end,
		Pause = function(self)
			put(self, "IsPlaying", false)
		end,
	})

	-- ── pictures and other things that are fetched ──────────────────────────

	A.define("ContentProvider", {
		PreloadAsync = function(_, list, f)
			task.wait(0.05)
			for _, each in list do
				if f then
					local ids = {}
					if type(each) == "string" then
						ids = { each }
					elseif T.typeof(each) == "Instance" then
						for _, name in { "Image", "SoundId", "Texture", "TextureId", "MeshId", "AnimationId" } do
							local member = each._c.members[name]
							if type(member) == "table" and member.prop and each[name] ~= "" then
								table.insert(ids, tostring(each[name]))
							end
						end
					end
					for _, id in ids do
						f(
							id,
							if fails or id == ""
								then Enum.AssetFetchStatus.Failure
								else Enum.AssetFetchStatus.Success
						)
					end
				end
			end
		end,
		GetAssetFetchStatus = function()
			return if fails then Enum.AssetFetchStatus.Failure else Enum.AssetFetchStatus.Success
		end,
	})
	A.define("ImageLabel", {
		IsLoaded = {
			get = function(self)
				return self._p.Image ~= "" and not fails
			end,
		},
	})
	A.define("ImageButton", {
		IsLoaded = {
			get = function(self)
				return self._p.Image ~= "" and not fails
			end,
		},
	})

	-- ── the rest of Roblox ──────────────────────────────────────────────────

	E.asked = {} :: { any } -- what the game opened of Roblox's own: purchases, invites
	E.teleportSettings = {}
	A.define("TeleportService", {
		SetTeleportSetting = function(_, name: string, value)
			E.teleportSettings[name] = value
		end,
		GetTeleportSetting = function(_, name: string)
			return E.teleportSettings[name]
		end,
		GetLocalPlayerTeleportData = function()
			return E.teleportData
		end,
		GetArrivingTeleportGui = function()
			return nil
		end,
		SetTeleportGui = function() end,
	})
	local function productInfo(_, id: number, kind)
		task.wait(if options.shop == "slow" then 10 else 0.1)
		if options.shop == "fail" then
			error("HTTP 500 (Internal Server Error)", 2)
		end
		return {
			Name = "Pass " .. id,
			PriceInRobux = if options.shop == "off" then nil else 199,
			IsForSale = options.shop ~= "off",
			AssetId = id,
			ProductId = id,
			Description = "",
			IconImageAssetId = 0,
			ProductType = if kind then kind.Name else "Asset",
		}
	end
	A.define("MarketplaceService", {
		GetProductInfoAsync = productInfo,
		GetProductInfo = productInfo,
		UserOwnsGamePassAsync = function(_, _user, pass: number)
			task.wait(0.1)
			return (E.passes or {})[pass] == true
		end,
		PromptGamePassPurchase = function(_, _player, id: number)
			table.insert(E.asked, { "pass", id })
		end,
		PromptProductPurchase = function(_, _player, id: number)
			table.insert(E.asked, { "product", id })
		end,
		PromptPurchase = function(_, _player, id: number)
			table.insert(E.asked, { "asset", id })
		end,
	})
	A.define("SocialService", {
		CanSendGameInviteAsync = function()
			task.wait(0.1)
			return options.invites ~= "0"
		end,
		PromptGameInvite = function(_, _player, invite)
			table.insert(E.asked, { "invite", invite })
		end,
	})

	-- ── one frame ───────────────────────────────────────────────────────────

	--[[ The order in which Roblox does a frame of a client: input, what is bound to the render step by priority,
	     RenderStepped, the screens are laid out and drawn, then the world and Heartbeat. ]]
	S.phases.input = function(dt)
		if E.beforeFrame then
			E.beforeFrame(dt)
		end
	end
	S.phases.preRender = function(dt)
		local run = E.service("RunService")
		for _, each in table.clone(bound) do
			S.call(each.f, dt)
		end
		raise(run, "PreRender", dt)
		raise(run, "RenderStepped", dt)
		S.drain()
		if ui.settle() then
			S.drain()
		end
		E.input.moved = nil
	end
	S.phases.preSimulation = function(dt)
		local run = E.service("RunService")
		raise(run, "PreAnimation", dt)
		E.V.preSimulation(run, dt)
	end
	S.phases.postSimulation = function(dt)
		E.V.postSimulation(E.service("RunService"), dt)
	end
	S.phases.heartbeat = function(dt)
		-- Tweens move here, so what they wrote is drawn with the next frame.
		E.V.stepTweens(dt)
		raise(E.service("RunService"), "Heartbeat", dt)
	end
end
