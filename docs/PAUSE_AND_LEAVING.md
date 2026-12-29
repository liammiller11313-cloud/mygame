# Pausing, and leaving a match

## The pause is real when you are alone

Roblox has no pause in a multiplayer game, and the pause menu has said so
honestly for a long time: *"pretending otherwise would be a lie told to one
player while three others fight."*

That is still true, and it quietly assumed a case Classic does not require.
`MinPlayersToStart` is 1 — solo is allowed and the Director scales down for it —
so you can be the only person in the server, and **a pause told to nobody is not
a lie**.

So the menu asks as it opens, and again whenever somebody comes or goes under it,
and the **server** decides, counting the players itself:

| | |
|---|---|
| Alone in the server, round running | Granted. The overlay says `PAUSED. YOU ARE ALONE IN THIS SERVER.` |
| Nobody else here whose game has loaded | Granted. The overlay says who it is waiting for: `PAUSED WHILE BEN LOADS IN.` |
| Anyone else present | Refused. The overlay says `THE ROUND IS STILL RUNNING.` |
| Down on the floor, not alone | `YOU ARE STILL ON THE FLOOR. THIS DOES NOT STOP ANYTHING.` |

There is no reply remote and there does not need to be one. The answer is the
`FL_Paused` attribute on Workspace, which every client watches anyway — a
refusal is simply the attribute not changing.

Leaving the match ends it, on the server, and whoever has left cannot ask for one. A round that stands still never looks
whether it is lost, so a pause nobody was in could hold a server for good.

### It lasts as long as anything of it is up

SETTINGS, HOW TO PLAY, BACKPACK, CAREER, RANKS and REQUISITIONS each take the place of
the list, and closing one, whichever way, brings the list back. CAREER and RANKS share a
row, because an eighth row does not fit on a phone held sideways. The round stays stopped
all through that, HOW TO PLAY opened from SETTINGS included; RESUME is what starts
it. It used to start as the list went, with the horde coming at somebody who was
reading SETTINGS. In company the list comes back in the same way and nothing is
stopped.

`PauseController` is the one place that asks for the pause and lets it go
(`setHold`, and `holdRound` for HOW TO PLAY). The round over, a death, the main menu
or a film ends it at once, list and all, whatever was up. A panel that was open
already when PAUSE was pressed is not drawn until the list goes.

### What actually stops

- **The horde.** InfectedService's loop stops, and every body stands where it is,
  legs and all. Burning stops with it, because the burn tick rides that loop — a
  player who paused while on fire should not come back to a corpse.
- **The Director.** Its clock freezes, so it resumes into the decision it was
  about to make rather than into a backlog of them.
- **The round.** The schedule is held still using the same push-`startedAt`-
  forward trick the ready gate has used since before pausing existed. No wave
  boundary, boss release or round end moves closer.
- **What you have running** (since alpha 80d). A turret, a shield, a walrus, an airstrike and
  the cold keep the time they had, a pipe bomb its fuse, a fire and a puddle theirs,
  and pills the health they lent. A Jockey on your back does not steer on.
- **You.** Nothing that is asked for in the round is done while it is paused. A client that
  goes on asking for more than five seconds without a rest has its pause ended
  (`GateRules.Paused`); the game itself asks for nothing behind the menu.

### What does not

**Ability cooldowns and other per-player timers.** They are between a player and
themselves, this is only reachable when that player is the only one here, and
the exploit — pausing to skip a cooldown — is cheating at solitaire. Freezing
them would mean a second clock in six more services for no gain anybody can feel.

**Physics.** A body mid-fall keeps falling. Anchoring the character on a pause
and unanchoring it after is a good way to drop somebody through the floor, and
the horde being frozen is what the pause was for.

### It ends itself

A **second player lifts the pause as their game finishes loading** — from that
moment the honest answer changed. (One whose game never says that it has counts
as loaded 45 seconds after they connect.) The pauser leaving lifts it too, and so
does the round ending under them.

It used to go as the second player connected, up to forty seconds earlier on a
tablet. That second player is mostly a friend whose connection dropped, and the
one who had paused to wait for them was killed behind the open menu while the
other was still looking at a loading screen.

Whoever had paused hears it, and reads under RESUME, in red: *Somebody is here now. The
round goes on!*

### HOW TO PLAY holds it too

The page behind the menu's second entry is a page to read, and somebody who reads it
is mostly new and often alone. So it asks for the pause again as it opens, by the
same rules, and lets go of it as it closes. In company the round goes on behind it, as
it does behind SETTINGS.

### Cutscenes, and a menu shut in a hurry

**The cutscene preview holds the solo pause while it plays.** It asks for the
same pause the menu does, and the server answers it the same way: granted alone,
refused in company. Alone, the horde, the Director and the round clock stand still
for the whole flight; in company the round carries on around you while it plays.
It plays on the replay key (`F8`, in Studio only), and by itself at round start
only with `CampaignConfig.Debug.PreviewCutscene` on (off as committed), and then
only for a player alone in the server.

**The pause menu does not open over a cutscene.** The cutscene is already holding
the pause, and closing the menu releases one unconditionally — a menu opened and
shut halfway through would hand the horde back to a player who cannot move.

**Nor do settings, the generator panel or the vault.** Settings refuses while a
cutscene runs however it is asked for — `O`, the pause menu's entry or the main
menu's — and `O` refuses before it touches anything else, so it never shuts a
pause menu that is holding the pause on its way. The generator panel and both of
the vault's pages, the keypad and the document reader, refuse too. Each would
draw over the shot, or sit open where nobody can see it once the cutscene has
lifted the game's screens, holding the cursor and a gamepad's focus. Nothing is
lost by the refusal: a generator panel the server deals mid-flight is dealt
again by pressing interact afterwards, and a clue found just before the
cutscene still counts, its page there to read again afterwards.

**A quick open and close never leaves the round frozen.** The server still
ignores a request *for* a pause that comes within 0.2 s of the same player's
last one, so a client cannot stop and start the horde at frame rate. Releases
are never held to that and do not count against it. They used to be, and
shutting the menu a moment after opening it had its release dropped: a solo
round stayed frozen with the menu shut and nothing left to lift it. A release is
always safe to honour, because all it can do is put the round back the way it
runs anyway, and only the player holding the pause can send one that does
anything.

## Leaving a match means it now

`RETURN TO MAIN MENU` takes you out of the round. It does not leave the server:
that is what the Roblox menu is for, and the mode cards on the main menu are
how you move servers here.

Two things were broken about it and both are fixed.

**It was a no-op on the results screen.** The whole handler sat behind an
`isRunning()` check, and `RoundState` is `TeamWipe` there — which is the state
you are most likely to leave from. Nothing happened, and then the next round
started and spawned everybody in the server, putting you back in a match with
the menu still fading off your screen.

**The next round spawned you anyway.** Leaving now sets `FL_LeftMatch` on the
player. It outlives the round, and round start skips anybody carrying it.

**Coming back is a decision too.** Picking a mode from the main menu clears the
flag. So does voting on the map of a round that is being counted down to: the
card comes up over the menu, and a vote on it says yes to that round. Nothing
else does.

**Leaving is final for the round.** Once the first wave has started, whoever
leaves a Classic or a Campaign round can come back to watch the rest of it and
no more, whether or not they leave the server too. A fresh body would be a heal,
and their spent lives back, for a trip to the menu. In the prep, with nothing
spent, there is nothing to gain, and they are let straight back in. (Versus
keeps rules of its own.)

**A lost round sends the team home, except whoever wants another.** The wipe's
poster is up for eight seconds (twenty after a Campaign) and then everybody is back
in the main menu. PLAY
AGAIN on it is a decision already made, so whoever has pressed it by then is left
alone, and the round they asked for starts. So is anybody who picked a mode while
the round ran and never got to play in it: they were told they are in the next
one.

**Leaving forfeits the round's end rewards.** Whoever still carries the flag
when a round ends gets none of its end-of-round money, XP or leaderboard share,
win or lose: the round's bonus, its wave bonus, the Victory and escape XP, its
quests. Before, anybody sitting in the menu was paid the whole round the others
won. Money for kills made before leaving was paid as they happened and stays.
Picking the mode again to watch the rest does not bring any of it back. Whoever
leaves in the prep and is let straight back in is paid like everybody else.

**The menu never covers somebody who is in the round.** A round spawns everybody
in the server, the ones still loading too, so a phone or a tablet can finish
loading into a round its player has been standing in for a minute. The menu used
to open over that body, with the controls off, until the first wave started; and
if the first wave had started already, nothing closed it at all. It opens now only
for somebody who is not in the round, and goes the moment they come into it,
whichever way that is: the round starting, a mode picked, a breather dropping them
in, the server letting them in by itself. The PLAY panel, whatever was open from the
row at the menu's foot, and the map vote's card go with it.

**And it stays for somebody who is not.** `LEAVE MATCH` always ends in the menu,
even pressed as the first wave starts. Whoever arrives after a round has begun
keeps the menu until they pick, and the shop or the career page they were reading
in it. (Whoever came by a party's code has picked already: see below.) The buying
panel, which opens by itself in the preparation time, leaves their menu alone too.
And the results of a round do not come down over a menu somebody has open: they
were not in it.

A round is never started when every player in the server has left one — it stays
in the lobby instead. Without that guard the round would load its map for nobody
and be lost three seconds into its prep. Nor is there a vote on the next map when
nobody is left in the match to play it: the countdown brings one of its own once
somebody has picked a mode.

### It asks first

LEAVE MATCH turns its own row into two: STAY on the left, under the finger that pressed it and with the controller's
light on it, and LEAVE on the right. Over them, in the place of the two rows there, stands what it costs:

| Where | What it says |
|---|---|
| Others stand | THE OTHERS GO ON. YOU GET NO XP AND NO BONUS FOR THIS ROUND, AND CANNOT COME BACK IN. |
| Alone, or nobody else on their feet | THE ROUND ENDS. NO XP AND NO BONUS FOR IT. |
| Out of lives in Classic or Campaign, and either side of VERSUS | as with others, without the part about coming back |
| The last two of EVERY MAN FOR THEMSELVES | THE ONE WHO STAYS WINS. (and the same after it) |

and always THE MONEY FROM YOUR KILLS IS YOURS. B, BACKSPACE, a press beside the list, or six seconds without an answer:
the list again, with the round where it was. LEAVE takes no press that began within 0.35 s of the question, so a double
tap on the old entry never leaves.

It is not asked where leaving costs nothing: with no round on, before the first wave with nothing spent, without a body
in the round yet, and in EVERY MAN FOR THEMSELVES in the calm before the fight or once out, when the share is paid at once.
Somebody out of lives in Classic or Campaign IS asked: the round pays them if they are still there at its end, and
nothing if they have gone. `UITheme.Pause` has the switches, `AskBeforeLeaving` and `AskWhenOut`, and the times. The server
decides as it always did.

## Coming in late, and coming back

Classic and Campaign take people in while they run. Nobody is put into the
middle of a wave, though: a stranger appearing with a starting pistol is a body
the Director has to press and the team has to cover.

| They pick the mode | What happens |
|---|---|
| Before the first wave | In at once, at full health |
| In a wave | They watch, `YOU JOIN IN 0:42`, and are in at the next breather, at full health |
| In a breather | In at once, at full health |
| In Campaign's finale | In as its next wave starts: it has no breathers |
| In the last wave of either | They watch. After a Classic round they are in the next one |

**A party's code is a pick.** Whoever types it wants to be where the party is, so
the table above holds for them as they arrive, without pressing anything, and
whatever mode START was once pressed for. Only in the last wave of a round do they
find the menu, and can pick the mode to watch the end of it. Between rounds they
start nothing: they go along with what the others pick.

**A lost signal is not a decision to leave.** Roblox does not say whether
somebody quit or was cut off, so both are treated alike. If they are back on the
same server while the round is still running, the server puts them back in it as
soon as their game has loaded, without a trip through the menu: at the next
breather, or at once if one is running. They come back with the lives they had
left, the falls they had taken, and 30 health. The rest of the team reads
`BEN has dropped out.` as they go, and that they are coming once they are back.

The same goes for somebody who went before the round had cost them anything,
while its map was loading or in the prep, and they have everything left: back
before the first wave they are in at once, after it at the next breather, at full
health. (A map loading is when a tablet is likeliest to close the game.)

The helicopter leaves none of them behind. In the last wave of Campaign's finale
there is no way onto the team left, so they watch it, and are stood up for the
escape with the dead. Back only once the film is running, they see the rest of it.

And the limits, which keep it from being worth doing on purpose:

- Out of lives is out. They can watch.
- Whoever drops out in a breather and is back before it ends waits for the next.
- Whoever died in Campaign's finale stays out of it until the escape, as a dead
  teammate who stayed does.
- LEAVE MATCH is final, before a dropped connection or after one.

And nothing is lost by it. What they had done in the round is still theirs: their
kills, their revives, how far their orders had got. They are on the results poster
with all of it, and paid for it, even when the round ends while they are still
waiting to be let in; their row says `WATCHING` then. If it ends while they are
gone, there is nobody to pay.

If the player who is left goes down while the other is gone, the round is lost
as ever. If both are gone, the server goes back to the lobby.

Nor does a round wait for its last survivor. If the only one on their feet drops
out while the other is dead, or back and waiting to be let in, it is lost in the
same three seconds.
