# Playing with a friend

How to get somebody else into the game, and what to do when something is off. It is
written for two people on the published game, one on a computer and one on an iPad.
More people work the same way.

Playing in Studio is not the same thing: only the published game has two real
devices, a real connection and saves that last.

## A few days before

Roblox has its own checks on who may open a game, and they are the one thing that can
stop the evening completely. So do this early, on any version.

1. **Publish.** Studio, File > Publish to Roblox, over the same game.
2. **Invite.** Studio, File > Invite early testers, pick your friend, press Invite.
   They have to be your Roblox friend already. Roblox may ask you for an age check
   first, and it only lets you invite people of a similar age, or trusted friends.
3. **Have them open the game once**, and tell you when they see the main menu. If
   Roblox refuses them, the message it shows says why. It is about the account or the
   game's content questions, not about the game.
4. **Let them join you.** The Join button on your profile only shows if your account
   allows it: Settings > Privacy & content restrictions > Visibility, where showing
   your current experience has to include friends.

An early tester sees a "preview" mark on the screen. That is Roblox's, not a fault.

## On the day

1. **Get the new version.** `git pull --ff-only`, connect Rojo, press Play once in
   Studio and check the Output for `FADING LIGHT — build` and the version you expect,
   with 0 failed. Press Stop, then File > Publish to Roblox.
2. **Clear out the old servers**, or one of you can land on the last version. Creator
   Dashboard > the game > Configurations > Server management > Restart Servers > only
   the outdated ones.
3. **Eight at most.** Configurations > Places > the start place > Access: Maximum
   Visitor Count 8. The game is built for eight.
4. **Open the game from the Roblox app**, not from Studio, and stay on the main menu.
   F9 > Log > Server shows the same `build` line: check it once more. On a Mac that is
   often fn + F9, or type `/console` in the chat.
5. **Your friend opens your profile and presses Join.** Not Play on the game's page,
   which can put them on another server.
6. **Wait until they say they can see the main menu.** The number of players goes up
   as soon as they connect, while their tablet is still loading.

## Starting a round together

The quick way is a party, and it is on the main menu itself:

1. Beside your face it says INVITE and your friend's name. Press it. They get a card at
   the top of their screen, whatever they have open: JOIN. Both of you now see both faces,
   and the one who invited has a small crown.
2. READY UP is a word between you, a green tick on your face. It starts nothing.
3. The one with the crown presses PLAY and picks a mode. That is a pick for the whole
   party: everybody in it who is in the menu goes along, without pressing anything.
4. After a lost round, and after any Campaign round, you are all back in the menu. The one
   with the crown picks again, and the others come along again. PLAY AGAIN on the results
   screen is the same as picking the mode. After a Classic win the next round starts by
   itself.

A pick takes nobody out of a round, and nobody who has used LEAVE MATCH: they stay in the
menu, however long ago it was, until they press PLAY and a mode, vote on the map, say READY
UP or JOIN a party. RETURN TO LOBBY after a round is not leaving. Whoever picks something for themselves is let be until the next round. The x on a face, on the PARTY page,
takes somebody out of the party; LEAVE PARTY is there for everybody else.

Without a party each of you picks for yourself. As soon as one has, PLAY says so to the
other: ANA PICKED CAMPAIGN, PLAY TO GO TOO, or on a phone just ANA IS IN. The map card may
lie over it, and a vote on that is as good. The countdown does not wait. Whoever does
neither is left out, and can still pick the mode once the round has begun.

Versus needs four people. With two it starts Classic instead, and says so.

## A server of your own

A party takes you to a server where nobody else comes in, with a code that works all
evening.

1. Press the faces on the main menu: that is the PARTY page. Pick the mode there.
2. INVITE stands beside everybody who is in the same server, and the other one presses
   JOIN on the card. Somebody in another server types the code (PLAY, JOIN CODE), which
   brings them to you and into your party. A Roblox friend who is not in the game at all:
   INVITE FRIENDS WHO ARE NOT HERE opens Roblox's own window, and whoever comes by it is
   in your party as they arrive.
3. Whoever has the crown presses START. You both move, and the round starts there by
   itself. If the move does not work for one of you, START can be pressed again; if the
   other one has already gone, the code is typed in and JOIN takes you after them.

The code is six letters and digits. In your own server everybody can read it, on the
PARTY page and in the pause menu. Somebody whose game has closed, or a friend who comes
later, types it under PLAY, JOIN CODE, and that is all they press: they are in the round
you are playing, whichever mode you have changed to since, or go along with what you
pick next. It works for at least an hour after the last of you has gone.

Join on a profile does not lead into a server like this, only the code does. And while
you are in a party, or in a server of your own, picking another mode never sends one of
you away to strangers.

## If one of you is late, or drops out

Nobody has to wait for a whole round. In Classic and in Campaign:

| What happened | What to do |
|---|---|
| You arrive before the first wave, or in a break | Pick the same mode. You are in at once |
| You arrive in the middle of a wave | Pick the same mode. You watch, with a countdown, and join at the next break |
| The connection drops, or the game closes | Join again from your friend's profile, or by the party's code. You are put back by yourself at the next break, with the lives you had left and 50 health |
| The same before the first wave, or while the map loads | Join again the same way. You are put back by yourself as soon as your game has loaded, or at the next break if a wave has begun by then, at full health |
| The same in a Campaign finale, which has no breaks | Join again the same way. You are put back as its next wave starts. In the last wave you watch, and stand with the others again when the helicopter comes |
| You were out of lives when it dropped | You watch, and play in the next round |
| You used LEAVE MATCH after the first wave had begun | That is final for the round. You can watch, and play in the next one |

Coming back only works on the same server, so use Join on the profile, not Play on
the game's page. In a server of your own it is the code instead: your friend can read
it out from the pause menu.

Whoever is left behind can wait: with nobody else in the server the pause menu really
stops the game, and it stays stopped until the friend's game has loaded.

## If one of you cannot hear or see something

On the device that is missing it, open the Roblox menu > Settings > Developer Console
> Open, and look for lines starting `[SoundCheck]`, `[ImageCheck]` or
`[AnimationCache]`. Each names an asset this game may not use. Give the game
permission: Creator Dashboard > the game > Configurations > Permissions > Enter asset
IDs, paste the numbers, Add, Save.

## If the menu says OFFLINE

`OFFLINE · NOT SAVED THIS SESSION` means Roblox would not hand over that player's save.
The real one is safe, and nothing earned now is kept. Leave, wait two minutes and
come back.

## If avatars look wrong

Roblox builds newer avatars on a new kind of joint. The game handles both kinds, and
if yours still looks wrong, there is a switch: in Studio, StarterPlayer >
AvatarJointUpgrade > Disabled, then publish. Roblox takes that switch away on
18 February 2027.
