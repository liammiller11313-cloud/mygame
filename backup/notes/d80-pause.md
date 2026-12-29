# pause: pausing alone (alpha 80d, the attack)

**Can an honest person's pause end without them pressing anything?** In two ways only, and neither is `gates`' rule:
somebody else's game finishes loading on that server (as in 80c, and right; it is said aloud now), or they die in it. The
only way to that: they lie on the floor already, Wally has no more help for them, and the round is lost in four seconds with
or without the menu; there they still bleed. The six seconds of `gates` are never reached by the real client: behind the list it
asks for nothing at all, whatever finger, key, stick or button stays down.
**Can they come out of it with something missing?** Until now yes, and in 80c as well: the health of pills, a fire, a pipe
bomb, a shield, a turret, a walrus. Not any more.

## The ten things looked for first

1. The six seconds are counted over the whole pause, and not in a row. **True.**
2. A held trigger, thumb or stick goes on sending. No.
3. A press refused in silence leaves a page waiting for ever. Only a code typed behind the list. **True, small.**
4. A shot refused in a pause leaves the magazine or the pattern of the shots wrong. No: the count is taken first.
5. The word for RESUME and the next shot overtake each other. No: remotes keep their order.
6. What `gates` made stand still runs out meanwhile. **True: turret, shield, walrus, and a strike in one blow.**
7. Something of a special goes on in the pause. **True: a Jockey steers on.**
8. The film, the READY gate and the short clock of a first round under a pause. Hold.
9. A page on top of the list gives the controls back under it. No.
10. Somebody joins, and whoever paused does not see it. **True on a phone and in SETTINGS.**

## Findings

| # | What | Who, how badly | In 80c? | Shown by | Mended |
|---|---|---|---|---|---|
| 1 | Under a Jockey the pause drags the survivor on in a straight line, for as long as the menu is up | alone, in any round with a Jockey: through the map, off a roof; in Roblox until a wall or a hole | yes | `pause_held` | `Jockey.onPaused` switches its mover off, `InfectedService:setPaused` says so |
| 2 | Turrets, shields, walruses stand still in a pause and their time runs out all the same | a turret ($1,600, one in five minutes) is gone after the pause and has done nothing in it (in 80c it shot on) | half | `pause_things` only=turret, shield, walrus | `waited` in each of them, `AbilityService` counts |
| 3 | A strike that was called before the pause comes down in one single blow after it | five blasts in one frame, on screen and in the ears | no, new | `pause_things` only=strike | the same |
| 4 | Pills and adrenaline run out in a pause | 49 lent health became 0 in two minutes of the menu; with 1 of their own they come back to die | yes | `pause_things` only=pills | `SurvivorService:_stepRecord` |
| 5 | A pipe bomb goes off, a fire and a drum's puddle burn down in a pause | the item is gone for nothing | yes | `pause_things` only=bomb | `ProjectileService:_step`, `_stepZones` |
| 6 | The pause ended after six stray presses in ALL of it, also ten minutes apart, though the comment says "going on and on" | nobody with today's client; anything we add later that asks once in a while | no, new | `pause_things` only=stray | `GateRules.Paused.Rest = 3`: a gap of three seconds begins the count anew |
| 7 | Somebody else's game loads and the pause is over: on a phone nothing says so, and in SETTINGS nothing anywhere | whoever paused in a public server, killed behind a page they took for a pause. Tomorrow strangers join all day | yes | `pause_guest` | a sound (`ObjectiveChange`), and under RESUME in red: "Somebody is here now. The round goes on!" |
| 8 | Keys type into a keypad or a switch board that lies unseen under the list | a code sent from there is not answered (tower) or answered wrongly (vault) | half | `pause_live` only="a keypad" | both listen only while they are drawn |
| 9 | The cold and a stagger on zombies run out in a pause, and every claw is ready in the first frame after it | alone, a CRYO FIELD for nothing | yes | `pause_things` only=cryo | `InfectedBrain:waited` |

`WalrusUntil`, which the walrus's own screen counts down to, is moved as RESUME is pressed; behind the menu it counts on.
The frost that is drawn on the ground after CRYO is each screen's own and still goes after its seconds; the slowness stays.

## What was tried and held

| What | How | Came of it |
|---|---|---|
| FIRE, AIM, SPRINT, a slide, USE, CROUCH, the wheel held down through the pause | `pause_live` on pc1080, real client and server | nothing is asked for behind the list, the pause holds, the next shot goes |
| a reload, a throw, a medkit begun before it | the same | run to their end in it, as in 80c; the gun loads and fires after it |
| R2, L2 held, both sticks off their middle | `pause_live` pcpad | the same |
| a finger that never leaves FIRE, AIM, CROUCH, RELOAD | `pause_live` iphone14 | the same |
| a turret's seat, a spot being picked | the same, all three | still in the seat; still picking |
| HOW TO PLAY, SETTINGS, REQUISITIONS, BACKPACK out of it | the same | the round stands still under them, the list comes back |
| a Hunter, Charger, Tongue, Tank, before and after they have you | `pause_held` | nothing hurts, moves or lets go; a throw lands |
| down with Wally | `alone_wally` | stands still |
| a cheat who shoots, swings, throws, solves on | `gates_pause`, both ways of signals | nothing for it, and the pause ends after 5 s without a rest |
| `Paused.Refuse = false` | `gates_off` | 80c's pause (abilities included) |
| the film | code: `CutsceneController:isRunning` covers the first film too, P does not open the list | no pause in it |
| P behind a hold of USE | code: CancelInteract, "leave" and a cancelled medkit are heard in a pause | nobody stays bound to a machine |

## Left alone, and why

- **The four Classic Tools on a controller.** In the menu our own bindings let R2 through (as in 80c), and Roblox gives it to a Tool in
  the hand: it may fire into the horde that stands still. It is not one of our remotes, so `gates` does not see it. The
  engine has none of the pack's scripts. Look at it in Roblox (below); if it is so, unequip the Tool while the list is up.
- **A slide in somebody else's pause** (`SlideTackle` is not refused): it shoves a zombie aside and never hurts one.
- Cooldowns run on in a pause, so whoever waits long enough has the next turret sooner. As in 80c, and PauseService says why.
- A rocket or a bottle in the air still comes down. It would hang there otherwise.
- With a stranger in the MENU of the same server there is no pause at all. That is 80c's rule (everybody whose game is up
  counts). It could be "everybody in the round"; then somebody pressing PLAY would have to end it. A question for the owner.
- Roblox itself disconnects whoever presses nothing for twenty minutes. No pause can last longer.

## For docs/ARCHITECTURE.md (at PauseService, and at AbilityService)

    What a survivor has running keeps its time in a pause: an ability's module may have `waited(seconds)`, called once as the round goes on
    (AbilityService); a special's may have `onPaused(model, paused)` for whatever moves by itself (a mover on the victim, InfectedService),
    and InfectedBrain:waited moves the brain's own deadlines. A new effect with a deadline on os.clock needs one of these.

## For docs/BACKLOG.md

    Strike "Throwables and rockets do not stand still in a pause": the pipe bomb, the fires and the puddles do now.
    ### A Classic Tool, a controller and the pause menu
    R2 in the menu may fire the Tool in the hand (Roblox does that, not our code). Try it; if so, put the Tool away while the list is up.

## For tests/rig/README.md

    | `pause_things` | what somebody alone has as they pause is what they have after it: pills, a bomb, a fire, a turret, a shield, a strike, the cold, a walrus (`only=`); and a stray press now and then does not end a pause |
    | `pause_held` | a pause while a Hunter, a Jockey, a Charger, a Tongue or a Tank has them or is coming |
    | `pause_live` (scene, boot=0) | the real client with the real server: a pause in the middle of everything, with the finger, key or stick still down (`only=`, `hold=`, `ping=`) |
    | `pause_guest` (scene, boot=0) | a pause that somebody else's game ends, and how whoever paused hears of it (`settings=1`: out of SETTINGS) |

## To try in real Roblox

1. Alone in Classic, a turret up, P, wait two minutes, RESUME: the turret is still there and shoots on for the rest of its 75 seconds.
2. A Jockey on your back, P: you stand where you are. RESUME: the ride goes on.
3. Controller, a Classic Tool (the rocket launcher) in the hand, View, then R2 with the list up: nothing may fly.
4. A phone, alone, pause, SETTINGS; a friend joins: a sound as they are in, and red words under RESUME behind SETTINGS.
5. Thumb on FIRE, the other thumb on PAUSE, wait ten seconds, RESUME, lift the thumb, press FIRE: it fires.
