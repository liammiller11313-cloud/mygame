# Playing alone

Three things for whoever has no friend online tonight, since alpha 80a. What makes the waves themselves fairer for one
player (specials, walls, quiet, medkits) is older and stands in `DIFFICULTY.md`, "One player alone".

## 1. Wally gets you up

Alone, going down used to be the end of the round. Now, if you carry Wally the Night-Light and he is not broken, he
does what a friend would have done: five seconds, and you stand again with a revive's health. On a ledge he pulls you up.

| | EASY | MEDIUM | HARD | DEVIL |
|---|---|---|---|---|
| times in a round | 2 | 1 | 1 | never |

- Only with nobody else in the round, and only in Classic and Campaign. As soon as a second one plays, it is the
  friend's job. A friend who comes while he is at it can take over where he is.
- He has to be whole. A smashed Wally helps nobody, and he says so when it happens.
- When you stand up, everything within 10 studs stumbles as from a shove, or you would stand up into the crowd that put
  you down. A boss does not.
- Something that hits you while you lie there can still kill you. A special that grabs you ends it.
- A long PAUSE stops his clock and yours.
- A second fall counts as a second fall: the next one after that kills, as with a friend.
- It is no revive in anybody's statistics and pays nothing.

The first time somebody alone carries him, a tip says so: WALLY GETS YOU UP / IF YOU GO DOWN ALONE. KEEP HIM SAFE.

**To change it:** `WallyConfig.Alone`. `Enabled = false` takes all of it out. `Clear = 0` takes the stumble out: that is
the first thing to go if MEDIUM alone is ever won by more than about one in two.

### Measured

Twelve whole Classic rounds each on the test engine's Zombieville, one bot, the same twelve seeds before and after. They
are no people (`DIFFICULTY.md`), and only good for comparing the lines with each other. The bot starts with the first gun and nothing bought, so it does worse than
the ones in `DIFFICULTY.md`.

| | won before | won with him | wave before | wave with him |
|---|---|---|---|---|
| EASY | 0 of 12 | 6 of 12 | 9.3 | 13.2 |
| MEDIUM | 0 of 12 | 0 of 12 | 5.0 | 7.8 |

So on EASY he is the difference between a first evening that ends in wave 9 and one that is won. On MEDIUM he gives
three more waves and no win that was not there before: the stumble stays.

## 2. Orders that can be done alone

GET 4 TEAMMATES BACK ON THEIR FEET (daily) and the same with 10 (weekly) could not be done by somebody without
teammates. Now **every two waves alone count as one**. The target stays what it is, and real revives still count on top.

- CAREER says it under both: ALONE: EVERY 2 WAVES COUNT AS ONE. The card in the round says REVIVE 4 OR WAVE 8 while you
  are alone.
- The waves that count are those that began with nobody else in the round. A friend who joins takes nothing away and
  adds nothing. After that the round counts no more waves, even when the friend goes again.
- Paid at the round's end, with everything else, once.

How it works: `Round/AloneBook` writes the wave into `FL_AloneWave`, and `ProgressionConfig.deltaAlone` turns it into the
number, for the pay and for the screens alike. To give another order the same: `alonePer` in its row. Without that line
an order is as before.

## 3. PLAY NOW

Somebody who has never finished a round sees PLAY NOW with STRAIGHT INTO A ROUND under it. **One press asks for a
round.** The smaller ALL MODES beside it is the old way.

- Which round: the one that is running or being counted down on this server, if it is Classic or Campaign and somebody is
  in it. Else Campaign. The poster beside the button names the mode that one press would start.
- A party invitation and a friend's pick go first, with the words they always had.
- Then the map is asked for. How hard it is to be is not: alone, a first round is EASY. If somebody joins before it
  starts, both are asked.
- Wally's first card has PLAY NOW as the bright button and SHOW ME AROUND FIRST as the quiet one. Whoever presses PLAY NOW
  is offered the tour after that round, for the same money.
- What the round waits for before wave 1 is less for somebody new and alone, and where new players stop is counted: both in
  `FIRST_STEPS.md`.
- As long as the profile has not come, or could not be read, PLAY is PLAY.

**To change it:** `TourConfig.PlayNow = false`, and PLAY, the card and the vote are as they were. The words are in
`TourConfig.Now`.

**In Studio** a profile is only read with API access on (Game Settings, Security). Without it the game cannot know whether
it is a first round, and PLAY stays PLAY.
