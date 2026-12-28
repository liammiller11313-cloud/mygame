# How hard a night is

EASY, MEDIUM, HARD and DEVIL, in Classic and Campaign. The team votes on it before the round, once the
map is known. All numbers are in `Shared/Config/HardnessConfig.lua`, one row for each.

**MEDIUM is the game as it was in alpha 79z, to the last digit, for two players and more.** Every wave, gun
and price in the game was made for it, so whoever makes a wave harder makes it harder on all four.

| | EASY | MEDIUM | HARD | DEVIL | what it is |
|---|---|---|---|---|---|
| `infectedDamage` | 0.55 | 1 | 1.45 | 2.1 | what a hit costs you, from an infected or from the world (a fall, a fire that is not yours) |
| `friendlyFire` | 0.25 | 0.25 | 0.4 | 0.6 | how much of your own blast and your own fire you get. Friends cannot be hurt, on any of them |
| `populationScale` | 0.7 | 1 | 1.2 | 1.35 | how many Commons want to be up, what a wall is worth in bodies, a panic, a nest, the bonus goal |
| `specialInterval` | 1.4 | 1 | 0.85 | 0.7 | the wait for the next special |
| `specialHealth` | 0.8 | 1 | 1.15 | 1.3 | how much a special can take |
| `bossHealth` | 0.7 | 1 | 1.2 | 1.45 | how much a Tank, Witch, Metallic or Bacteria Monster can take. Fire goes with it |
| `supplies` | 1.35 | 1 | 0.8 | 0.55 | how many medkits, pills and throwables a restock lays out. Never none |
| `win` | 0.8 | 1 | 1.5 | 2.25 | what the win is worth, in Dollars and XP |
| `scrip` | 0 | 0 | 15 | 40 | Scrip on top of a win |

What does NOT change: the guns, what a Common can take, the clock, the waves themselves, the light towers and
their puzzles, and what a kill pays. Never more than 60 Commons are alive on any of them, for the sake of
the phones, so for a team of four HARD and DEVIL are longer walls and not bigger crowds.

VERSUS and EVERY MAN FOR THEMSELVES have no difficulty. There it is always MEDIUM.

## The vote

- Twelve seconds, after the vote for the map and before the round. Everybody in the match has one vote and can
  change it. When nobody who has not voted yet could change the result, two seconds are left.
- A tie goes to the easier one.
- Nobody voted: MEDIUM. But if nobody in the match is past level 4, EASY.
- Alone, the first press settles it.
- Alone, and it is your very first round: nobody is asked, it is EASY (`SOLO.md`, PLAY NOW).
- The countdown waits for the vote if it has to, and the time on the screen says so from the start. After a won
  round nobody waits longer than before: the next one still begins 50 seconds after the last.
- Whoever joins late plays what the others picked.

To look at one without a vote, in Studio, server's command bar: `workspace:SetAttribute("FL_DebugTest",
"Hard:Devil")`. It is for the next round only.

## What it pays

Only for a won round, only once, and to everybody who is alive at its end or got away on the helicopter.
Whoever is dead then gets the win everybody has always had. So does somebody who was in it for less than half
of its waves (`HardnessConfig.Stay`), or the last minute before a won DEVIL would be the best paid one in the game.

| a won Classic round | EASY | MEDIUM | HARD | DEVIL |
|---|---|---|---|---|
| Dollars for the win | 920 | 1,150 | 1,725 | 2,588 |
| the whole round, about | 1,905 | 2,352 | 3,071 | 4,051 |
| XP for the win | 320 | 400 | 600 | 900 |
| Scrip | 0 | 0 | 15 | 40 |

`scripts/economy.py` compares whole evenings, for a team that wins 9 of 10 rounds on EASY, 7 on MEDIUM, 4 to 5
on HARD and 1 in 4 on DEVIL: 87%, 100%, 111% and 116% of the Dollars. So a good team earns a little more on
DEVIL than on MEDIUM, a team that is not good enough for it earns less, and nobody buys the shop empty with it.
The script fails when somebody changes a number so that this is no longer true.

**PERSONAL DIFFICULTY** in the settings does not count on HARD and DEVIL, and says so there.

## One player alone

Somebody alone has had less of everything for a while (the first row of `GameModeConfig.Headcount`). What made it
unfair was not how much came but how: a special who holds you is a death sentence with nobody to shoot him off,
and he was often followed by the next one. That has rules of its own now, on every difficulty
(`GameModeConfig.Alone`, each with its reason):

| | before | now |
|---|---|---|
| specials at once | one, two in the last wave | one in any wave |
| from one special who holds you to the next | whenever the wave's clock said so: two or three times a round within 20 seconds, sometimes two at once | 45 seconds at least, and that goes for the Hunters some events send as well |
| tearing yourself free (six taps on SHOVE) | once in 90 seconds, for 25 health | once in 12 seconds, for 15 |
| waves 1 to 3 | from any side, up to 136 degrees apart | each from one side and from in front, with no fright on top |
| walls from behind after that | as often as for a team, five up at once | half as often, three up at once |
| the quiet at the head of a wave | 6 to 10 seconds | 8 to 12: a medkit takes five |
| a wall waits for you | under 52 health | under 64 health, for up to 10 seconds |
| medkits | by the dice | a restock puts one out first when none lies about |
| going down | the end of the round | Wally gets you up, if he is whole: twice on EASY, once on MEDIUM and HARD (`SOLO.md`) |

### Measured

Whole Classic rounds on the test engine's Zombieville, by simple bots: they shoot at what they see and hit with
about 45 of 100 shots, step back, walk out of acid, pick up medkits and tear themselves free. They do not know what
a Tank is. **They are no people**, and they are only good for comparing one line with the next.

| | rounds | won | the wave they got to, on average |
|---|---|---|---|
| one player, alpha 79z | 16 | 0 | 10.5 |
| one player, EASY | 35 | 15 | 14.1 |
| one player, MEDIUM | 16 | 4 | 11.8 |
| one player, HARD | 12 | 0 | 9.5 |
| one player, DEVIL | 12 | 0 | 7.4 |
| four, all with an M4A1, EASY | 8 | 4 | 15.0 |
| four, all with an M4A1, MEDIUM | 8 | 0 | 11.9 |
| four, worse shots with the first gun, EASY | 10 | 2 | 13.7 |
| the same four, MEDIUM | 10 | 0 | 11.0 |
| the same four, HARD | 10 | 0 | 8.1 |
| the same four, DEVIL | 8 | 0 | 6.0 |

The same with the test engine's own players (`tests/rig/bench.py`, Zombieville, skill 0.5; those who have never played
0.2 and with what the game does for newcomers, good ones 1). They aim about as well, are slower to understand what is going
on, step out of acid and fire, put work down to fight, and are given the light towers' puzzles for nothing. They nail no
boards and do none of the radio's jobs:

| | rounds | won | the wave they got to | went down, each |
|---|---|---|---|---|
| Classic, one player who has never played, EASY | 6 | 4 | 13.8 | 1.7 |
| Classic, one player, alpha 79z | 7 | 0 | 8.7 | 1.0 |
| Classic, one player, EASY | 7 | 5 | 14.3 | 1.6 |
| Classic, one player, MEDIUM | 7 | 2 | 13.0 | 1.7 |
| Classic, one player, HARD | 6 | 0 | 9.2 | 2.0 |
| Classic, three who have never played, EASY | 6 | 1 | 12.3 | 1.6 |
| Classic, four, alpha 79z | 7 | 0 | 10.4 | 1.6 |
| Classic, four, EASY | 7 | 4 | 14.4 | 1.2 |
| Classic, four, MEDIUM | 7 | 0 | 10.4 | 1.2 |
| Classic, four, HARD | 7 | 0 | 8.3 | 1.4 |
| Classic, four, DEVIL | 6 | 0 | 6.7 | 1.5 |
| Classic, four good ones, MEDIUM | 6 | 1 | 12.5 | 1.5 |
| Classic, four good ones, HARD | 6 | 0 | 11.0 | 2.0 |
| Classic, four good ones, DEVIL | 6 | 0 | 6.5 | 1.5 |
| Campaign, one player, alpha 79z | 6 | 0 | 4.8 | 1.0 |
| Campaign, one player, EASY | 6 | 6 | 7.2 | 0.2 |
| Campaign, one player, MEDIUM | 6 | 4 | 7.0 | 0.8 |
| Campaign, one player, HARD | 6 | 0 | 5.3 | 2.0 |
| Campaign, four who have never played, EASY | 6 | 6 | 8.0 | 0.4 |
| Campaign, four, alpha 79z | 6 | 3 | 7.8 | 1.0 |
| Campaign, four, EASY | 6 | 6 | 7.5 | 0.3 |
| Campaign, four, MEDIUM | 6 | 5 | 7.3 | 0.6 |
| Campaign, four, HARD | 6 | 0 | 7.5 | 1.1 |
| Campaign, four, DEVIL | 6 | 0 | 7.2 | 1.2 |
| Campaign, four good ones, HARD | 6 | 3 | 6.7 | 1.0 |
| Campaign, four good ones, DEVIL | 6 | 0 | 5.8 | 1.2 |

**Few rounds each**: four won out of seven can mean one in four as well as four in five. What can be said is this.

- MEDIUM for a team plays like alpha 79z, as it should: the same waves, about the same falls.
- Somebody alone never won in alpha 79z. On EASY that is more than half of the rounds now, on MEDIUM about one in three.
- What was aimed at, for average players: a team wins two in three on EASY, two in five on MEDIUM, one in six on HARD and one in
  twenty or less on DEVIL, and somebody alone about half on EASY. **EASY is there**, alone and for a team.
- In Classic, MEDIUM is harder than that for these players, who run far apart, nail nothing up and open no loot room. Good ones
  get to wave 12 to 15 on it and win now and then. HARD in Classic wants good players who stay together.
- In Campaign, EASY and MEDIUM come out easier than aimed at, because the towers' puzzles are given away here. A real team stands
  at a box for half a minute or more, with everything that comes in that time. Good players win HARD there about every other time.
- Nobody won DEVIL.

What it feels like is for people to say (`PLAYTEST_ALPHA_80A.md`, chapter 5). If MEDIUM in Classic is to be won more often, that
is a change to the waves and not to this table.

## To change something

One number in one row of `HardnessConfig`, then `python3 -I scripts/economy.py --check` and
`python3 -I scripts/audit.py`. MEDIUM's row stays 1 (the audit says so): to make the game itself harder or
easier, change the wave, the gun or the headcount instead. `HardnessConfig.Enabled = false` takes the vote and the
pay out, and every round is MEDIUM.
