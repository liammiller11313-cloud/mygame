--!strict
--[[
	GateRules — the numbers of what is noticed about messages (Security/Habits, Security/GateService). On the server
	only: a client that could read them would know how fast is just slow enough.

	Everything here only NOTICES. What a client may do is decided where it asks for it, as it always was, and these
	numbers can all be generous: whoever cheats does it all evening, and somebody whose line hangs does it for a moment.
]]

local GateRules = {
	--[[ Off, and nobody is noticed for anything here: the game asks, answers and refuses as in alpha 80c but for the
	     limits below that have a number of their own. ]]
	Enabled = true,

	--[[ A gun, a blade or a shove more often than it can. Every shot a client sends costs its gun's own delay (and the
	     time to draw it, when it is another gun than before), and the clock on the wall pays it back. `Ahead` is how
	     many seconds somebody may be in front of the clock: a line that hangs brings everything at once, and is in
	     front by as long as it hung. Whoever fires twice as fast as the gun is there after as many seconds of it.
	     (It was 8: a belt that is held down through ten seconds of a dead line is ten ahead when it comes.) ]]
	Shots = { Ahead = 12 },

	--[[ A shot from where the shooter is not. Their game says where the camera was, their body comes along a moment
	     later, so a shot from `Far` studs off is looked at again after `Wait` seconds: by then the body has come past
	     there, if it was true. BallisticsService refuses one from more than 18 studs away and always did. `Far` is
	     more than the camera ever stands behind a survivor. And one from where the body was in the last `Past` seconds
	     was only late: a line that hangs can bring the place before the shots. `Legs` is how fast one may have run where nobody saw it. ]]
	Stray = { Far = 12, Wait = 2.5, Look = 0.25, Past = 12, Legs = 35 },

	--[[ One strange thing is a bad moment. `Times` of the same kind, each in another second, within `Within` seconds
	     is a habit, and that is what is noted. ]]
	Again = { Times = 5, Within = 30 },

	--[[ A press on something from more than so many times the reach there is, and at least so many studs beyond it.
	     A single one is somebody whose body has not caught up with them. ]]
	Reach = { Share = 1.5, Beyond = 12 },

	--[[ A special somebody plays in VERSUS goes where their own game says that its ghost is, and MoveWatch looks at survivors.
	     Their legs fill a purse, `Slack` times what they can do for `Seconds` seconds and `Free` studs on top, and the way
	     they went is paid out of it. A line that hung for less than that is honest whatever it brings. ]]
	Played = { Slack = 1.4, Seconds = 6, Free = 20 },

	--[[ All messages of one client together, in each stretch of `Every` seconds. A held trigger is some twenty a
	     second, a turret or a walrus fifteen, and a line that hung for a quarter of a minute brings three hundred at
	     once. Nothing is refused for it. ]]
	Flood = { Every = 10, Most = 1200 },

	--[[ "I have bought this pass" is a word any client can say, and it has its weapon at once all the same, because
	     Roblox can be late with its own answer. So Roblox is asked again so many seconds later, each time only if it
	     said no the time before, and a no to the last of them is noted. Nothing is ever taken away for it. An answer
	     that does not come is no answer: it is asked for again `Retry` seconds later. An empty list asks nothing.

	     EMPTY UNTIL IT HAS BEEN TRIED. Everybody is asked about as they come in, so whoever buys has a no at Roblox
	     already, and Roblox remembers its answers. Its page says that a purchase in the game may be answered with no
	     because of that, and creators have seen it last until the player came back. Then everybody who pays would
	     stand in the book after twelve minutes and be counted under LOOKED LIKE CHEATING. To find out: buy a pass in
	     the published game with { 240, 720 } here, stay a quarter of an hour, and look at the name in WHO IS HERE. If
	     nothing stands there, the two numbers can stay. ]]
	Pass = { Ask = {} :: { number }, Retry = 90 },

	--[[ How many answers in words a client gets out of one button: `Burst` at once and `Every` second another. Past that
	     it is not answered any more, and nothing it asks for is done. No thumb gets there. 0 for Burst: no limit. ]]
	Answers = { Burst = 8, Every = 0.4 },

	--[[ A pause (Round/PauseService) is for somebody alone, and their own screen lets them do nothing in it. A changed one
	     went on: the horde stood still to be shot, and every kill was paid, counted and ranked. With `Refuse` nothing
	     that is asked for in the round is done while it is paused. And whoever goes on asking, in more than `Acts`
	     different seconds with never `Rest` of them between two, is not reading a menu, whatever they or a fault of
	     ours say: the pause is over then. A press now and then never ends one, over any number of minutes. ]]
	Paused = { Refuse = true, Acts = 5, Rest = 3 },

	--[[ An invitation to a party comes up over whatever the other one has open. NOT NOW, said twice, keeps somebody
	     off for a while (LobbyService), and whoever takes the invitation back before it is answered was never told no.
	     So one player asks another at most `Times` times within `Within` seconds. 0 for Times: as often as they like. ]]
	Invites = { Times = 4, Within = 120 },
}

return GateRules
