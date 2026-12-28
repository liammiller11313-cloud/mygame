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
- [ ] Finish an order mid-round: its row reads **+300 XP ◈ 40 PENDING**, then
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
- [ ] The name is the same colour on both screens, and the same as on their panel,
      outline and captions. It stays theirs when somebody else leaves, and when
      they drop out of a round and come back.
- [ ] Settings → **PLAYER COLORS** on COLORBLIND: teal and violet join the
      colours, and every name has its number in front (2 NAME).
- [ ] A teammate who has not touched anything for a minute reads **NAME · AFK**,
      and AFK on their panel. It goes with the first thing they touch. Writing in
      the chat counts as a touch.
- [ ] At the start of a round, one of two puts the tablet down before the cards
      come up and the other presses READY: the round goes on after about 25
      seconds, not 45. Sit there and only read instead: the same, and your cards
      stay up until wave 1.
- [ ] Versus: only your own side gets tags; as infected, nobody does.

## Level chips (the service tag)

- [ ] The chip changes shape as you level: **WICK** (dim outline) → **CANDLE**
      at 10 → **TORCH** (orange outline) at 25 → **LANTERN** (filled dim) at 50 →
      **BONFIRE** (solid orange) at 100 → **LIGHTHOUSE** (bar above) at 150 →
      **DAYBREAK** (bars above and below) at 200. To test quickly, set the
      `FL_Level` attribute on a player in Studio.
- [ ] RANKS rows for players in this server show the chip; at a narrow window
      nothing overlaps.

## Player cards

- [ ] In a round, open BACKPACK (**B**, or pause → BACKPACK): each teammate has
      their chip and callsign or **◆ title** beside their name, and under what
      they carry a line like **3 CAMPAIGNS WON · 14 MARKS · FAVORITE M4A1**.
      Somebody new has no line and a shorter row. To test quickly, set
      `FL_CampaignWins`, `FL_Marks` and `FL_FavouriteWeapon` (a weapon id) on a
      player in the Server view: the row changes while the panel is open.
- [ ] In the lobby, PLAY → PARTY: the chip is before the name of everybody you can
      invite, and their title behind it.

## CAREER

- [ ] Claim a tier with CAREER open: the row washes orange and pops, the pickup
      sound plays, and the footer says **TIER 01 · SURVIVOR — NOW WORN**. No
      reward card pops up behind the panel.
- [ ] Wearing an earned title, claim a callsign tier: the footer says
      **CLAIMED · PICK TO WEAR**, and your title stays on.
- [ ] Not enough Scrip: the button reads **TIER 14 · ◈ 12 SHORT**.
- [ ] Mid-round from pause: the banner shows **+N PENDING**; an order finished
      this round reads **DONE … PENDING** in dim text, not the banked orange.
- [ ] **SERVICE RECORD** toggle: **CAMPAIGNS ESCAPED**, **PERSONAL BESTS**,
      **LIFETIME**, **WEAPON MASTERY** and **EARNED TITLES**, with
      **N OF 145 MARKS · M OF 27 TITLES** over them and the bars filling from
      empty. A best with nothing in it yet is a dash. Tap an earned title to
      wear it. **HEAVY WEAPONS** is the RPG-7, the rockets, the Flamethrower, the
      Tesla Rifle and the FlintLock.
- [ ] The left column: the daily claim, three orders, **First match of the day**, **First win of the day**,
      then **THIS WEEK · ENDS IN n DAYS** and three more when you scroll. The
      caption over it says **TODAY · WEEKLY ORDERS BELOW**. In a week that earns a
      title (your first, fourth and twelfth finished one) the line goes on with **ALL
      3 EARN ◆ SEVEN NIGHTS**, until they are finished. Nothing of it is cut on the
      tablet.
- [ ] **CLAIM TODAY** says **+ DAILY DROP** beside the reward. Claim it: the
      footer reads like **4 DAY STREAK · $800 ◈ 18 · DAILY DROP +$300 BANKED**, and
      the card keeps **DAILY DROP +$300** until you close the screen.
- [ ] After winning your first round the menu says **• NEW TITLE**. Opening
      CAREER then lands on the SERVICE RECORD (once DAILY and TIER READY are
      dealt with), and the marker clears. If you chose THE PASS this session,
      the toggle reads **SERVICE RECORD •** instead.
- [ ] A new account, first round in Classic: a medkit and pills in the slots, and **A MEDKIT AND PILLS TO START WITH** once the
      wait for READY is over. Second and third round: pills. Fourth: nothing.
- [ ] That first round, lost: the award card says **FIRST MATCH +150**, and Wally's card in the menu **$750 FOR YOUR FIRST
      MATCH. SPEND IT, OR SAVE IT.** The second round says neither.
- [ ] **SERVICE RECORD** has WAVES SURVIVED, FURTHEST CAMPAIGN WAVE, LONGEST SURVIVED (a time), EVERY MAN MATCHES and EVERY MAN WINS.
- [ ] Phone emulator (568×320 and 844×390): nothing overlaps, and the record
      list scrolls.

## The award card, the debrief and the menu

- [ ] Win a first round: the award caption becomes **NEW TITLE · ◆ FIRST LIGHT**,
      and a row under the orders says **FIRST WIN +500**. The second win that day
      does not have it.
- [ ] Win with a Roblox friend (the published game only; Studio's pretend players
      are nobody's friends, and a private server counts everybody):
      **WITH A FRIEND +100** beside it, for both of you.
- [ ] Escape a Campaign: **NEW TITLE · ◆ ZOMBIEVILLE** (or the map's name), and the
      record's row for it says **BADGE EARNED**. Escape again, faster: **NEW
      RECORD · 21:40 ESCAPE**, the same time as TIME SURVIVED on the poster.
- [ ] Beat your best round: **NEW RECORD · BEST ROUND 3,146 XP**, the number on
      the same card. Your first round of all says nothing about records.
- [ ] On a phone the names stand under the XP while it counts, then the orders
      and the Scrip take their place. Nothing runs off the card.
- [ ] Crossing level 10 or 25: **PROMOTED · CANDLE** (or TORCH) on the detail line.
- [ ] Debrief rows show each player's chip before their name; somebody who
      left has none.
- [ ] Every survivor's row is stamped with one award: BODYGUARD, FIELD MEDIC,
      LIFESAVER, BOSS KILLER, BIGGEST THREAT, SHARPSHOOTER, HEADHUNTER, LIGHT KEEPER,
      IRON SKIN or STILL STANDING, and MADE IT or FELL FIGHTING for a round that
      earned none of them. Nobody wears one while somebody else did more of what it is
      for: BIGGEST THREAT is always the highest KILLS. After a Versus match only the
      second half's survivors have one.
- [ ] The XP card rests over the poster without touching the big word, on the
      computer and on the tablet, and no countdown is drawn across it. After a
      Classic win the countdown at the top of the screen goes while the card is
      up, and is back as soon as it has left.
- [ ] A friend with some kills closes the game in a wave and joins you again. When
      the round ends the poster has all their kills, before and after, and they
      are paid for all of it. If it ends while they are still waiting for their
      breather, their row says **WATCHING** where yours says STANDING.
- [ ] Payout line 2 reads like **BALANCE $4,815 · THE M9 IS IN REACH**.
- [ ] Menu, top right: chip, your name in your accent colour, XP bar, career
      line (**STEADY HAND · TIER 12 · ◈ 40 TO GO**), wallet and the "saving for"
      line. On a phone it collapses to one row.

## Counting

- [ ] Bring a dead teammate back with a defibrillator: REVIVES goes up by one.
- [ ] Pull the same friend up from the same ledge four times in a minute: it
      goes up by one, not four.
- [ ] Sit in the main menu for a whole round while a friend plays it: no award
      card, no money, and nothing moves on the record. Join late and play: both.
- [ ] Press **LEAVE MATCH** in a wave, pick the same mode again and watch to the
      end: the same as the menu, nothing. CAREER shows nothing as PENDING meanwhile.
- [ ] A friend with an order under way closes the game in a wave and joins you
      again: their orders card still has the count it had, before they are back on
      their feet.
- [ ] Set one alight with the Flare Gun and let it burn to death: once the round is
      over the kill is under **PISTOLS** and counts for the favorite weapon.
- [ ] Leave the game open past midnight UTC with CAREER up: the orders and
      **CLAIM TODAY** renew by themselves a few seconds later. In a round that
      runs past midnight the old orders stay, are paid at the end, and the new
      ones come after.

## Saving for something

- [ ] SHOP: an unaffordable gun offers **SAVE FOR IT**, with `$3,500 SHORT` over it. Pin it:
      its tag on the wall turns orange, and the menu follows it
      (**$1,200 TO THE M4A1 · ~1 ROUND**).
- [ ] Buy the pinned gun: **SAVED FOR IT · THE M4A1 IS YOURS**, and the pin clears.
- [ ] Pin, unpin and re-pin quickly, then rejoin: the last choice is kept.
- [ ] ABILITIES works the same way, and pinning one replaces a pinned gun.

## Report back

If anything overlaps, reads wrong, or a sound doubles, a screenshot and the
window size are all that is needed.
