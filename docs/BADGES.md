# The badges

There are nineteen. They are earned in the game, shown on a card, and kept in the
player's profile. A badge that you have uploaded to Roblox is given there as well.

## Where to paste an id

Upload the badge on the Creator Dashboard (your experience, then **Engagement**, then
**Badges**) and copy its id. Open `src/shared/Config/BadgeConfig.lua`, find the badge by its
name, put a comma after its sentence and the id behind it (as FIRST NIGHT has it), and
publish. Whoever has earned it already gets it on Roblox the next time they join, so nobody
misses one.

## All of them

| Badge | How to get it | A word more | Roblox id |
|---|---|---|---|
| FIRST NIGHT | Stay until the end of a round of Campaign, Classic or Versus, win or lose. | EVERY MAN does not count. A Versus half counts, as it does in the record. | 1992207145760223 |
| FIRST LIGHT | Win a round. | In any mode, EVERY MAN too. | not uploaded yet |
| ESCAPED ZOMBIEVILLE | Escape Zombieville in Campaign. |  | not uploaded yet |
| ESCAPED CLINTON | Escape Clinton in Campaign. |  | 3274350649891594 |
| ESCAPED CROSSROADS | Escape Crossroads in Campaign. |  | 3436652096546898 |
| ESCAPED THE BACKROOMS | Escape the Backrooms in Campaign. |  | 284668734480713 |
| ALPHA SURVIVOR | Play before Beta. | Everybody who plays now. | 2263056331576456 |
| LIGHTS ON | Turn a tower's light on. | Everybody on their feet in the ring as the light comes on for the first time. | not uploaded yet |
| LOOT ROOM | Open a loot room in Classic. | Everybody alive as it opens. | not uploaded yet |
| FOUND WALLY | Pick up Wally. | Whoever takes him off the floor. | not uploaded yet |
| LIFELINE | Get 25 teammates back up. | All rounds together. The same count as the title LIFELINE. | not uploaded yet |
| CLOSE WORK | 500 kills with a blade or a club. | All rounds together. | not uploaded yet |
| BIG GAME | Bring down 10 bosses. | All rounds together. The one who brings it down. | not uploaded yet |
| MY OWN GUN | Name a gun, paint it and hang a charm on it. | All three on the same gun at the same time. | not uploaded yet |
| SEVEN NIGHTS | Finish a week's three orders. | All three orders of one week. | not uploaded yet |
| LAST ONE STANDING | Win EVERY MAN FOR THEMSELVES. | A round shorter than three minutes is no win, as for XP. | not uploaded yet |
| ALL ALONE | Win a round alone. | Classic or Campaign, with nobody else in the round from start to end. | not uploaded yet |
| SURVIVED HARD | Win on HARD and be alive at the end. | Down but not dead is alive. | not uploaded yet |
| SURVIVED DEVIL | Win on DEVIL and be alive at the end. | Down but not dead is alive. | not uploaded yet |

## Good to know

- What somebody has done before this update counts: rounds, wins, escapes, revives, bosses,
  kills with a blade, finished weeks and their guns. They get all of it at once, on one card.
  A light tower, a loot room, Wally, a win alone and a win in EVERY MAN were never written
  down, so those have to be done once more.
- Until a picture is there (Roblox looks at every upload first) the badge shows its letter.
- Nothing is given on Roblox from Studio. To look at the cards in Studio, press Play, open
  the command bar on the server side and run
  `workspace:SetAttribute("FL_DebugTest", "Badge:Lifeline")`, or `"Badge:before"` for the
  card with everything on it. Nobody earns one by that.
- If the server's Output says that Roblox said no, the id belongs to another experience or
  the badge is switched off.
- ALPHA SURVIVOR stops on the day of Beta: `Out` in `src/shared/Config/BetaConfig.lua` is set to `true`, and
  `docs/BETA_DAY.md` has the whole day in order. Whoever has it keeps it. Whoever played before there were badges and
  comes back only after that day still gets it, so the badge stays enabled on Roblox.
