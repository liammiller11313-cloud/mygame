# Playtest: the Service Record update

What to check in Studio after syncing. Turn on **Game Settings → Security →
Enable Studio Access to API Services** first. Without it the profile is
*degraded* (nothing saves) and you will see pending XP but no marks, no titles
and no NEW MARK, by design.

Two clients (Test → Clients and Servers → 2 players) cover most of it.

## In the round: the orders card

- [ ] From wave 1 on a fresh profile the card reads **LEVEL 1** with **+28 XP**
      in bright orange, and the figure climbs as you kill. A dim segment grows
      along the bar behind the solid fill.
- [ ] Around wave 3–4 of your first round, **LEVEL 2 AT ROUND END** shows for
      3 s with a strike sound; afterwards the header reads **LEVEL 1 +1**.
- [ ] Finish an order mid-round: its row reads **+300 XP · ◈ 40 PENDING**, then
      **DONE** in orange (not green, because it is not banked yet).
- [ ] First boss kill on a fresh profile: **FIRST BOSS · AT ROUND END** with a
      stamp sound. Check the **◆** symbol renders on a title line (not a box).
- [ ] A moment that lands as a wave ends **waits** for the WAVE CLEARED card to
      finish: you never hear two stamps a fifth of a second apart.
- [ ] Open pause, Backpack or Settings and cross a level: no sound and no
      moment; the numbers have updated when you close it.
- [ ] The wave-cleared tally reads like **14 KILLS  +$46  +84 XP  NO ONE DOWN**.
- [ ] At round end the award's XP is never less than the card's last figure.

## Teammate nametags

- [ ] In prep and breathers each teammate shows **level chip + name**, with
      their callsign or **◆ title** underneath. No tag over yourself.
- [ ] During a wave the tag shrinks to chip + name, fades out past about 50
      studs, and dims near your crosshair.
- [ ] A teammate who is down, hanging, pinned or dead loses their tag until
      revived. Standing right next to them hides it too.
- [ ] Settings → **NAMETAGS**: COMPACT hides the title; OFF removes all tags and
      brings Roblox's own names back.
- [ ] Versus: only your own side gets tags; as infected, nobody does.

## Level chips (the service tag)

- [ ] The chip changes shape as you level: **WICK** (dim outline) → **CANDLE**
      at 10 → **TORCH** (orange outline) at 25 → **LANTERN** (filled dim) at 50 →
      **BONFIRE** (solid orange) at 100 → **LIGHTHOUSE** (bar above) at 150 →
      **DAYBREAK** (bars above and below) at 200. To test quickly, set the
      `FL_Level` attribute on a player in Studio.
- [ ] RANKS rows for players in this server show the chip; at a narrow window
      nothing overlaps.

## CAREER

- [ ] Claim a tier with CAREER open: the row washes orange and pops, the pickup
      sound plays, and the footer says **TIER 01 · SURVIVOR — NOW WORN**. No
      reward card pops up behind the panel.
- [ ] Wearing an earned title, claim a callsign tier: the footer says
      **CLAIMED · TAP TO WEAR**, and your title stays on.
- [ ] Not enough Scrip: the button reads **TIER 14 · ◈ 12 SHORT**.
- [ ] Mid-round from pause: the banner shows **+N PENDING**; an order finished
      this round reads **DONE … PENDING** in dim text, not the banked orange.
- [ ] **SERVICE RECORD** toggle: eight ladders fill from empty, with
      **N OF 71 MARKS · M OF 12 TITLES**. Tap an earned title to wear it.
- [ ] After winning your first round the menu says **• NEW TITLE**. Opening
      CAREER then lands on the SERVICE RECORD (once DAILY and TIER READY are
      dealt with), and the marker clears. If you chose THE PASS this session,
      the toggle reads **SERVICE RECORD •** instead.
- [ ] Phone emulator (568×320 and 844×390): nothing overlaps, and the record
      list scrolls.

## The award card, the debrief and the menu

- [ ] Win a first round: the award caption becomes **NEW TITLE · ◆ FIRST LIGHT**.
- [ ] Crossing level 10 or 25: **PROMOTED · CANDLE** (or TORCH) on the detail line.
- [ ] Debrief rows show each player's chip before their name; somebody who
      left has none.
- [ ] Payout line 2 reads like **BALANCE $4,815 · THE M9 IS IN REACH**.
- [ ] Menu, top right: chip, your name in your accent colour, XP bar, career
      line (**STEADY HAND · TIER 12 · ◈ 40 TO GO**), wallet and the "saving for"
      line. On a phone it collapses to one row.

## Saving for something

- [ ] SHOP: an unaffordable gun offers **SAVE FOR IT · $3,500 SHORT**. Pin it:
      the row reads **SAVING**, and the menu follows it
      (**$1,200 TO THE M4A1 · ~1 ROUND**).
- [ ] Buy the pinned gun: **SAVED FOR IT · THE M4A1 IS YOURS**, and the pin clears.
- [ ] Pin, unpin and re-pin quickly, then rejoin: the last choice is kept.
- [ ] ABILITIES works the same way, and pinning one replaces a pinned gun.

## Report back

If anything overlaps, reads wrong, or a sound doubles, a screenshot and the
window size are all that is needed.
