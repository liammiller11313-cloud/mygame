# The day Beta goes out

For the owner. Go from top to bottom and tick as you go. Everything about the badge ALPHA SURVIVOR hangs on one word
in one file, `src/shared/Config/BetaConfig.lua`:

```lua
BetaConfig.Out = false     -- on the day: true
BetaConfig.At = nil        -- the day and hour, once it is certain
```

**Never publish `Out = true` before the day, not even for a minute.** The first time a player meets a Beta server the
game notes down who they were, new or from before, and that note stays for good. In Studio you may try it as often as
you like: there nobody is noted down.

## When the day is certain

Pick a Saturday: that is when most people play. THE LONG NIGHT ends on February 21, so a day before that has the
street behind it.

- [ ] Tell the day and the hour. `At` gets it, in universal time. Ten in the morning US Central time is 16 in winter:
      `BetaConfig.At = os.time({ year = 2027, month = 1, day = 30, hour = 16 })`
- [ ] Publish that version **at least two weeks before**. Until 14 days before, the strip at the top of the menu says
      BETA IS COMING. From then on it counts: BETA IN 14 DAYS, and on the last day LAST DAY OF
      ALPHA.
- [ ] If the day moves, change `At` and publish again. Nobody loses the badge early because a clock ran out: the badge
      ends with `Out`, and with nothing else.

## 14 days before

- [ ] Creator Hub, your game, **Publish settings > Manage Audience**: the game is open for Kids and Select. If it is not, the page
      says how many good players are still missing, and Beta day brings nobody under 16 (`docs/CREATOR_HUB.md`, number 1).
- [ ] Two to five wide pictures of your own are up (`docs/STORE_PAGE.md` says what Roblox allows on them).
- [ ] The event is made: Creator Hub, your game, **Engagement > Events & Updates > Create Event or Update**. Players can
      press NOTIFY ME on it, and Roblox tells them when it starts. The start is the hour of `At`. Set it to **public**.
- [ ] Free private servers are on.

## 7 days before

- [ ] `docs/TEST_EVENING.md` with a friend, on a real iPad and a real iPhone. Everything that matters is a yes.
- [ ] Look at the menu on each of them: the strip is there and says the right number of days. (To see any day in
      Studio, press Play and run this in the command bar on the server side:
      `workspace:SetAttribute("FL_DebugTest", "Beta:5")`. `Beta:1` is the last day, `Beta:off` puts it back.)

## The day before

- [ ] Publish the version that is Beta, tested, but **with `Out = false`**. So tomorrow only one word changes.
- [ ] Restart the servers (how is below).
- [ ] One round of every mode with friends.
- [ ] Creator Hub, your game, **Engagement > Badges**: ALPHA SURVIVOR is still **enabled**. Leave it on, tomorrow and
      after. Players who come back later still get it, and Roblox can only hand out a badge that is on.

## Beta day

Do these in this order, close to the hour in `At`.

- [ ] In `src/shared/Config/BetaConfig.lua`, `BetaConfig.Out = true`. Nothing else has to change in the code.
- [ ] Get that change into Studio the way you get every version (`git pull --ff-only`, connect Rojo). Press Play once: the corner of
      the main menu says **BETA**. If it still says 0.9 ALPHA the change is not in Studio yet, and publishing would
      change nothing. Press Stop.
- [ ] Publish to Roblox.
- [ ] Restart the servers at once: Creator Hub, your game, **Configurations > Server management**, select the place,
      **Restart Servers**, tick **Restart only servers with outdated versions**, then **Restart**. A server from before
      still gives ALPHA SURVIVOR to whoever comes for the first time, so the old ones have to go. If you give players a few
      minutes with **Delay server restart**, five are plenty.
- [ ] Join. The corner of the main menu says **BETA**, and the strip at the top is gone.
- [ ] INVENTORY, BADGES: you still have ALPHA SURVIVOR. INVENTORY, CARDS: ALPHA is still there.
- [ ] A brand-new account joins (one that has never been in the game). It has neither, and does not see them in its
      INVENTORY.
- [ ] If you can: an account that played before December 28 and has not been back since. It gets a card, BADGE EARNED,
      ALPHA SURVIVOR, and has the card ALPHA.
- [ ] The game's page: the description no longer says "in alpha" (`docs/STORE_PAGE.md` has the text for this day).
- [ ] The event has started.
- [ ] The ads go on.

## Days 1 to 3

- [ ] Only repairs, nothing new. If something breaks badly, stop the ads first.
- [ ] The errors that Creator Hub shows for your servers: nothing with `ProfileService` in it.

## Day 7

- [ ] Read the numbers together (Creator Hub, Analytics) and choose what comes next.

## If you have to go back

It is safe to publish yesterday's version again. Saves work both ways, and nobody loses anything.

- Whoever Beta had seen as a new player still does not get ALPHA SURVIVOR on the version of the day before.
- Whoever joins for the very first time while Alpha is back does get it, because then it is before Beta again.
- When you publish Beta a second time, everything goes on where it was.

Only do not go back further than alpha 80d. The versions 80a to 80c know nothing of Beta and give the badge to
everybody.

## Who has the badge afterwards

| Who | ALPHA SURVIVOR and the card ALPHA |
|---|---|
| played on any day since December 28 (alpha 80a) | has them, and keeps them |
| played before that and comes back only after Beta day | gets both on the first visit |
| came in once before December 28 and left without doing a thing | does not get them. The save has nothing in it |
| comes for the first time on Beta day or later | never gets them, and does not see them in INVENTORY |
| their save could not be read that evening | nothing is decided. It is asked again on the next visit |

What was noted down stands in the player's save as `beta`: `New`, `Empty`, `Had` or `Gave`. Whoever says they were
here before and has no badge can be looked up there.
