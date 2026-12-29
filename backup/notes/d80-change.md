# change: what is different for somebody who played yesterday

**What can somebody who played yesterday not do today, or gets less of, or waits longer for, that nobody ordered?**
Nothing that an honest player would miss. Three things of theirs are gone, and all three were free gifts of a fault: on a phone, a Tool of
BRICKBATTLER'S PACK went on firing with an empty magazine (or on the floor, or in a reload) by a tap on the world; a turret went on shooting a
frozen horde behind the pause list; and a fifth invitation to the same person inside two minutes. Everything else that is less was ordered
(ten seconds between two lines off the wheel, no exclamation marks).

## How it was looked at

1. Every hunk of `diff -ru rel80c/src third/tree/src` (4,144 lines) and the new files that stand behind them were read.
2. **The same evening on both servers.** `change_yesterday` (somebody with twelve rounds behind them, in every mode) and `change_presses`
   (everything one can press, by the dice: guns, reload, shove, kits, pills, throws, pings, lines, requisitions, shop, loadout, abilities, READY,
   invitations, a code, pauses). The tape of all that the server sent to Ana was compared line by line, 80c against 80d.
3. **The same tape on both screens.** Ana's tape was played to the client of 80c and to that of 80d and everything drawn was compared, a look every
   two or four seconds. Somebody with twelve rounds (iphone14, 109 looks from the loading screen into wave 4): the strip in the menu, the exclamation
   marks, and -0 on the vote's clock; not one thing more. Somebody whose first round it is (iphone14 and pc1080, two evenings): those, the howl's words, and the badge's card after
   WALK instead of before it.

| Evening | What differs in what the server sent |
|---|---|
| Classic alone and Campaign alone, with a pause of 20 s, two waves | nothing |
| Classic for two, Campaign for two, three waves; VERSUS for four | nothing but the order within one frame, and single bullets of the bots after it |
| EVERY MAN for three, Campaign for four | the bots go in another order (a table by address in the engine), nothing in the game |
| everything pressed, two players, four evenings (Classic, Campaign, three maps, 220 to 390 s) | lines off the wheel that came sooner than ten seconds after the last (80c heard 8, 11; 80d 6, 6). Money, waves, kills, ammunition, every other answer: the same |
| everything pressed, alone, with pauses | the same, and what is meant to stand still in a pause: pills keep what they lent, and the claws near you are not all ready in the first moment after RESUME |

Wave 1, the gate, the breaks and the end came at the same tenth of a second in every pair. The first line of each kind comes a tenth of a second later (the filter is asked once).

## The list

"O" is ordered, "M" is a mend that can be named (by whom), "S" is small and not named anywhere before.

| What is different for them | Where | |
|---|---|---|
| a strip of paper about Beta in the menu's top bar; on a phone a press unfolds it | `LastCall`, `MainMenuController` | O |
| in a narrow window the film credit A CO-OP SURVIVAL SHOOTER makes room for that strip | `LastCall` | S, in the beta notes |
| no exclamation mark on the wheel, over the head and behind pings | `CalloutConfig` | O |
| ten seconds between two lines; the wheel opens dimmed and counts down (it was five in fifteen seconds, TOO MANY MESSAGES) | `CalloutConfig`, `CalloutWheel`, `SurvivorService` | O |
| a line Roblox's filter does not let through or answers late is not said, and they read why | `SurvivorService` | O, M (company) |
| the fifth invitation to the same person in two minutes: YOU HAVE ASKED THEM A LOT | `LobbyService` | O |
| more than eight presses at once on READY, a requisition or a code: the ninth waits 0.4 s | `Habits.mayAsk` | O |
| in a pause: pills, adrenaline, turret, shield, walrus, strike, fires, puddles, a pipe bomb, the cold on zombies keep their time; a Jockey does not steer on; the claws near you are not all ready at RESUME | `AbilityService`, `ProjectileService`, `SurvivorService`, `InfectedService` | M (pause); more, not less |
| in a pause: a turret does not shoot, nothing asked for in the round is done | `Habits.paused` | O (gates) |
| somebody comes in during a pause: a sound, and red words under RESUME | `PauseController` | M (pause) |
| a code or a switch typed under the pause list goes nowhere | `VaultController`, `GeneratorController` | M (pause) |
| a Classic Tool goes off by itself (a tap on the world, R2) only when FIRE would have fired it: not empty, not in a reload, not on the floor, not held by a special, not behind a page | `WeaponController.guardNativeTool` | M (the third part) |
| the howl's words ([THE HORDE, FAR OFF] AHEAD) come up to 6 s late instead of not at all, in every wave | `AudioConfig` | M (newcomer) |
| a vote's clock does not say -0 | `MapVoteController`, `DifficultyPage` | M (newcomer) |
| whoever comes while WHO IS HERE is open stands at its end until it is sorted again, not at its top | `PlayerListController` | S, better |
| a badge's card in the round waits for WALK, LOOK AROUND and SHOOT | `BadgeCard` | M (newcomer); whoever has ten kills has all three behind them and waits for nothing |
| whoever has never finished a round, alone: a large SKIP, 25 s at the gate (45), 8 s of prep (15), 2 s of quiet (8 to 12), THEY'RE COMING only on the card | `FirstRound`, `RoundService` | O; also somebody who played yesterday and left every round in the middle |
| the save is written once more, four seconds after an account's first visit | `BadgeService` | M (saves) |

Not one number of a gun, a zombie, a price, a pay, a wave or a difficulty is different. No button, sound or page went away. An 80c save is read as it was.

## Findings

None that wanted a mend. Nothing in `src` was changed here; the two scenarios are new.

## Left alone

- **EVERY MAN FOR THEMSELVES does not count as a round** (`lifetime.rounds`; it has `rivalRounds`). Whoever has only played that has PLAY NOW in the menu (80c as well), and since 80d the short clocks and the
  large SKIP in their first other round, and no strip about Beta. One rule for all of it is right; it takes nothing from them.
- In a pause abilities still get ready while turrets stand still. That is 80c's rule for the first half.
- When the filter is slow or down, HELP is not said and the reason is a small line. A cry the game itself makes (PINNED) goes out as ever.

## For tests/rig/README.md

| `change_yesterday` | somebody with twelve rounds behind them, for the tape (`tape=<file> of=Ana`), on this build and on an older one: the same but for what was meant to change (`mode= map= players= waves= pause=`) |
| `change_presses` | everything they press in an evening, by the dice, for the tape as well (`dice= players=1 many=`); and no line off the wheel is lost ten seconds after the last |

## In real Roblox

1. A phone with BRICKBATTLER'S PACK: empty the Slingshot, tap the world: nothing flies. Reload: a tap shoots at once.
2. The same phone, after getting up from the floor, after a death and in the next round: the first tap shoots.
