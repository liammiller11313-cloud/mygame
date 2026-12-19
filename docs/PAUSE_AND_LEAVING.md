# Pausing, and leaving a match

## The pause is real when you are alone

Roblox has no pause in a multiplayer game, and the pause menu has said so
honestly for a long time: *"pretending otherwise would be a lie told to one
player while three others fight."*

That is still true, and it quietly assumed a case Classic does not require.
`MinPlayersToStart` is 1 — solo is allowed and the Director scales down for it —
so you can be the only person in the server, and **a pause told to nobody is not
a lie**.

So the menu asks every time it opens and the **server** decides, counting the
players itself:

| | |
|---|---|
| Alone in the server, round running | Granted. The overlay says `PAUSED. YOU ARE ALONE IN THIS SERVER.` |
| Anyone else present | Refused. The overlay says `THE ROUND IS STILL RUNNING.` |
| Down on the floor, not alone | `YOU ARE STILL ON THE FLOOR. THIS DOES NOT STOP ANYTHING.` |

There is no reply remote and there does not need to be one. The answer is the
`FL_Paused` attribute on Workspace, which every client watches anyway — a
refusal is simply the attribute not changing.

### What actually stops

- **The horde.** InfectedService's loop stops. Burning stops with it, because
  the burn tick rides that loop — a player who paused while on fire should not
  come back to a corpse.
- **The Director.** Its clock freezes, so it resumes into the decision it was
  about to make rather than into a backlog of them.
- **The round.** The schedule is held still using the same push-`startedAt`-
  forward trick the ready gate has used since before pausing existed. No wave
  boundary, boss release or round end moves closer.

### What does not

**Ability cooldowns and other per-player timers.** They are between a player and
themselves, this is only reachable when that player is the only one here, and
the exploit — pausing to skip a cooldown — is cheating at solitaire. Freezing
them would mean a second clock in six more services for no gain anybody can feel.

**Physics.** A body mid-fall keeps falling. Anchoring the character on a pause
and unanchoring it after is a good way to drop somebody through the floor, and
the horde being frozen is what the pause was for.

### It ends itself

A **second player joining lifts the pause immediately** — from that moment the
honest answer changed. So does the pauser leaving, and the round ending under
them.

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
that is what the Roblox menu is for, and the mode entries on the main menu are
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
flag. Nothing else does.

**Leaving forfeits the round's end rewards.** Whoever still carries the flag
when a round ends gets none of its end-of-round money, XP or leaderboard share,
win or lose: the round's bonus, its wave bonus, the Victory and escape XP, its
quests. Before, anybody sitting in the menu was paid the whole round the others
won. Money for kills made before leaving was paid as they happened and stays.
Pick the mode again and you are back in, and paid at the end like everybody
else.

A round is never started when every player in the server has left one — it stays
in the lobby instead. Without that guard the round would have no survivors to
spawn, `sawLivingSurvivor` would never become true, the wipe check would read
that (correctly) as "the round has not begun yet", and the round would run its
full seventeen minutes with a Director sending waves at an empty map.
