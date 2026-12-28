# Playtest: alpha 79z, five new puzzles at the light towers, and every tower harder than the last

A small version in front of alpha 80, for what the owner asked for: more kinds of puzzles in Campaign, and harder with every tower that is lit. Nothing else
in the game has changed since alpha 79y. **What has no tick yet in `docs/PLAYTEST_ALPHA_79Y.md` is looked at on this build as well.**

Tick a box when it behaves. When one does not, write down what you saw, the map, the device, and the yellow or red lines of the Output.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the build line ends in **alpha79z**, and the client's line says **92/92 controllers loaded**.
- [ ] **Nothing has to be imported.** The Output has no red line, in the menu and in one round of Campaign.

## 1. What is new

A Campaign round used to have the same puzzles in the same order: the fuse, the code, the switches. Now every round deals other ones, never the same one twice in a
round, and never the same one first in two rounds running. Some you walk for, some you do on a board at the tower's box, and every round has both.

| Puzzle | The box says | What you do |
|---|---|---|
| Fuse | `NO FUSE` | as before: find it, carry it back, connect the wires |
| **Fuel** (new) | `CANS 0 / 2` | carry the red gas cans to the box and **hold** to pour them in |
| **Key** (new) | `NEEDS KEY` | one zombie has a key over his head. Kill him, take it, unlock the box |
| Code | `LOCKED` | as before: find the note, type the code |
| Switches | `SWITCH FAULT` | as before: find the tag, throw them in its order |
| Wiring | `WIRING FAULT` | the three boards that were only at towers 4 and 5 before: match the wires, add up the volts, line up the dials |
| **Signal** (new) | `NO SIGNAL` | four lamps light up one after another. Press them in the same order |
| **Radio** (new) | `OFF THE AIR` | turn the knob until the wave is clean, and lock it |
| **Cord** (new) | `ENGINE OFF` | hold the cord, and let go while the needle is in the green |

**Harder with every tower.** Tower 1 is level 1, and every tower that is lit puts the next one a level up, to 5 at most:

| | Level 1 | Level 3 | Level 5 |
|---|---|---|---|
| Fuse | 4 x 3 tiles | 5 x 3 | 5 x 4 |
| Fuel | 1 can | 2 cans | 3 cans (never more than 2 for somebody alone) |
| Key | he has twice a zombie's health | three times, and two more stay round him | five times, and four round him |
| Code | 3 digits | 4 digits | 5 digits, and the note is torn in two halves that lie in different places |
| Switches | 4 | 5 | 6 |

**A clean job** pays at every puzzle now and not only at the fuse: without a wrong try the tower begins with 30% of its bar, and everybody gets $50.

## 2. One after another, alone (about 15 minutes)

In a Campaign round in Studio, in the **server's** command bar, `workspace:SetAttribute("FL_DebugTest", "Puzzle:Fuel:3")` puts that puzzle at that level on the tower
that is waiting, and on every one after it, until `Puzzle:off`. The names: `Fuse`, `Fuel`, `Key`, `Code`, `Switches`, `WireMatch`, `VoltageMatch`, `PhaseAlign`,
`Echo` (the signal), `Dial` (the radio) and `Crank` (the cord).
Without a number it is as hard as it would have been. `Calm:on` keeps the zombies away meanwhile.

- [ ] **Fuel, level 3.** Both cans stand on the ground in amber circles, not in the air and not in a wall. Take one: it hangs at your hip and teammates see it. Hold at the box: 2.5
      seconds. Let go half way and hold again: it goes on from there. The box counts `CANS 1 / 2`.
- [ ] **Key, level 3.** He walks about in an amber circle with the key over his head and an outline round him. Can you pick him out of a crowd? Kill him: the key lies there. Take
      it, put it in.
- [ ] **Key**: does he stay near his circle, and does he fight like a zombie? Is he too tough at level 5?
- [ ] **Signal, level 1 and 5.** It plays, then you press. Is it slow enough to follow? Does each lamp have a sound of its own?
- [ ] **Radio, level 1 and 5.** The wave gets clean where the station is. On a phone: does the knob follow the finger?
- [ ] **Cord, level 1 and 5.** Hold, let go in the green. Is the green too narrow at level 5?
- [ ] **Code, level 5.** Two halves in two circles. The card says `HALF THE CODE, FIND THE OTHER HALF` after the first.
- [ ] **Switches, level 5.** Six of them, with the order over them, large enough to read.
- [ ] **Close a board half done and open it again:** what was right is still there.
- [ ] A **wrong try** says so at once, and the tower goes on. No puzzle locks a tower for good: a board nobody gets done lets the tower through four minutes after it was first opened.
- [ ] `Models:ladder` stands all the new things in a row to be looked at: the cans, the key and the boxes.

## 3. Whole rounds

- [ ] **Alone, one round to the helicopter.** Three towers, three different puzzles, each harder than the last. How long did the whole round take? Was one of them too much with
      zombies around?
- [ ] **With friends.** Two of you fetch cans at the same time. One reads one half of the code and one the other. One is at the board and the others hold the crowd off.
- [ ] Somebody goes down with a can or the key: it lies there in a small circle, and anybody can pick it up.
- [ ] Somebody leaves with it: the same.
- [ ] A second round right after the first: other puzzles, and another first one.
- [ ] **Backrooms**: the same puzzles, with its own words.
- [ ] A tower that went out and is lit again asks for nothing a second time.

## 4. On a phone and an iPad

- [ ] iPhone 14, iPad 9, iPad 10: every board fits, every button can be hit with a thumb, and **CLOSE** is larger than it was.
- [ ] After a **wrong code** the code is there again as soon as you type the next digit.
- [ ] Turn the phone with a board open: nothing on it is lost.
- [ ] While pouring, the thumb stays on the button and the camera does not turn.

## 5. If it is too much

- [ ] Too hard, too easy, too long? Say which puzzle and which level. Every number is in `src/shared/Config/CampaignConfig.lua` under `TowerPuzzles.Ladder`, and
      `Ladder.Enabled = false` brings back the old three in the old order.

It has only been played in a stand-in for Roblox so far. What nobody can judge there: how the pouring feels, how easily the one with the key is seen in a crowd, the sounds, and
whether the last tower is fun or too much.
