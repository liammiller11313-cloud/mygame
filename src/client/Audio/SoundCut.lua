--!strict
--[[
	SoundCut — the end of a recording that is longer than its moment.

	A row that AudioConfig calls `trimmed` says how many seconds of its sample are the cue, and
	how many of those fade out. AudioService cuts what the server plays, and WorldSoundController
	what it relays. This cuts the two kinds of sound a client plays for itself, out of a pool:
	the gun in your hands (Weapon/WeaponController) and the interface (UI/UiSound). Until there
	were recordings that needed it, neither did.

	    SoundCut.set(sound, definition, speed)   -- before every Play, trimmed or not

	A pooled Sound that is used again is a new sound: whatever was going to end the last one is
	forgotten here, or the tail of one shot would cut off the shot after it. For the same reason it is
	here that a Sound gets the filter of a `dull` row, or is rid of the last one's (Audio/Dull), and
	begins where its row says (Util/SoundStart).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SoundStart = require(ReplicatedStorage:WaitForChild("Shared").Util.SoundStart)

local Dull = require(script.Parent.Dull)

local SoundCut = {}

type Turn = { count: number, fade: Tween? }

-- By Sound, and gone with it: whoever plays them keeps them.
local turns: { [Sound]: Turn } = setmetatable({} :: any, { __mode = "k" })

function SoundCut.set(sound: Sound, definition: any, speed: number)
	Dull.set(sound, definition.dull == true)
	SoundStart.set(sound, definition.from)
	local turn = turns[sound]
	if not turn then
		turn = { count = 0 }
		turns[sound] = turn
	end
	turn.count += 1
	if turn.fade then
		turn.fade:Cancel()
		turn.fade = nil
	end

	local length = definition.length
	if typeof(length) ~= "number" or length <= 0 then
		return
	end
	-- Both are seconds of the sample, as AudioService counts them, and the sample runs at `speed`.
	local fade = math.clamp(definition.fadeOut or 0, 0, length)
	local rate = math.max(speed, 0.01)
	local mine = turn.count
	task.delay((length - fade) / rate, function()
		if turn.count ~= mine or not sound.Parent then
			return
		end
		if fade > 0 then
			local tween = TweenService:Create(
				sound,
				TweenInfo.new(fade / rate, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Volume = 0 }
			)
			turn.fade = tween
			tween:Play()
			tween.Completed:Wait()
			if turn.count ~= mine then
				return
			end
			turn.fade = nil
		end
		sound:Stop()
	end)
end

return SoundCut
