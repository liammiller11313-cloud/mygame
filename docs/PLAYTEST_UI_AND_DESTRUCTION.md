# Playtest: the UI motion pass and destruction

What to check in Studio for everything from "Build destruction physics"
(`3af2d8f`) to the second round of UI review fixes. None of it has been run in
Studio yet. Before landing, it was checked by reading the code, by
`scripts/check.sh`, and by Python ports of the timing and layout maths. What
is left are the things only the engine can show: what it looks like, how it
feels, and a few API behaviours the docs do not pin down.

Tick a box when it behaves. When one does not, note the screen size and what
you saw.

## Before you start

- Sync with Rojo and press Play. Boot must print no errors on the server or the
  client.
- Use three sizes:
  - a normal desktop window;
  - a short one, about 540 px tall (Device Emulator 1170 × 540, or drag the
    window);
  - a phone (Device Emulator, landscape, e.g. 844 × 390).

## Destruction

See `DESTRUCTION.md` for the rules and how to make things breakable.

- [ ] Shoot a window: any thin, upright Glass part, e.g. 6 × 4 × 0.3. It
      shatters, glass flies, and the shot carries on into whatever is behind
      it. You can see and shoot through the hole, but nobody can walk or jump
      through it.
- [ ] These never break: skylights, glass floors, display cases and huge glass
      walls.
- [ ] Throw a pipe bomb into a furnished room. Check that:
  - every window in reach blows out;
  - loose props fly across the room, and pass through people rather than
    hitting them;
  - barricade planks fly away from the blast. This needs a map with a
    `Barricades` folder, and none of the shipped maps has one, so do it on a
    test folder (the next check);
  - furniture in the next room, behind a wall, stays put.
- [ ] Barricades, on a test folder. In Edit mode, in `ServerStorage > Maps`,
      open the model of the map you will play (Clinton, say) and add a Folder
      named `Barricades` anywhere inside it. In it, put a few Parts with
      Anchored and CanCollide on, such as planks 5 × 0.6 × 0.5 (150 health
      each), boarding one doorway from knee to head height with no gaps,
      with at least one plank across it at waist height (2-3 studs up).
      Press Play. When the round starts, the
      Output says
      `[BarricadeService] armed N barricade(s) in Clinton (everything in the "Barricades" folder)`.
      Throw a pipe bomb at them: it breaks every plank within its 34-stud
      reach, and the planks fly away from the blast. Board it again (stop
      and Play) and stand in line with the doorway behind it: Commons that
      reach it stop and claw the planks down. The horde only claws at a
      barricade on the straight line between its middle and yours, within
      9 studs, so stand where that line crosses the boards. Delete the
      folder afterwards, or
      close the place without saving, so it does not ship.
- [ ] Tag a crate `FL_Destructible`, or put it in a folder called
      `Destructibles`. Two shotgun blasts break it, and a Model breaks as a
      whole.
- [ ] Ram it: a charging Charger damages a destructible and keeps charging if
      the hit breaks it. A Tank that has stopped pathing walks through one.
- [ ] Puzzle and item parts never break, even inside a tagged destructible.
      That covers keypads, clues, generators, ammo crates and pickups. The
      Output names the part that blocked the break, once.
- [ ] A molotov's fire breaks nothing.
- [ ] At the next round the Output prints
      `[DestructionService] put back N broken part(s) and M thrown prop(s) in <map>`,
      and every window, crate and prop is back where it was.
- [ ] A big blast on a phone causes no hitch. Debris is pooled, and scaled down
      by device and effect quality.

## The finale (Last Light)

- [ ] When the flare is lit, go to the pad:
  - a red road flare (a stick about 1.3 studs long, black cap, glowing tip)
    lies on the ground there, neither floating nor sunk, with its tip over
    the middle of the pad;
  - sparks spit from the tip under a small flame, and the smoke rises from
    the tip;
  - the red pillar rises from just over the flame, about a stud above the
    tip, not from the tip itself;
  - the ground round the flare glows red;
  - you can walk through the flare, and shots go through it;
  - on a pad under an awning or a balcony, the flare is on the ground, not
    on the awning.
- [ ] Something lying on the pad does not lift the flare. Before the flare is
      lit, leave a gun, Wally or a turret lying on the middle of the pad it
      will use. With the `LastLight` switch (`RANDOM_EVENTS.md`, *Studio test
      switches*), run it once to see which pad it picks (the Output gives the
      flare's position), put the thing there once that run has ended, and run
      it again from the same spot until it picks that pad again: it picks at
      random among the pads 80-320 studs from the team. The flare and the band
      still lie on the floor, through whatever is on the pad, not up on top
      of it.
- [ ] From where you stand when the flare is lit (80-320 studs off), on
      desktop and on a phone:
  - the red band on the ground shows wherever you can see the ground it lies
    on, and does not pop in as you get closer;
  - the pillar reads clearly from there: narrow and bright over the flare,
    widening as it fades higher up.
- [ ] A flat red band, about 28 studs across, lies on the ground round the
      flare from the moment it is lit. Walk slowly out across it, then back in:
  - IN THE LIGHT stays lit while you stand on the band, and goes off as the
    middle of your character passes the band's outer edge (the game measures
    from your character's centre, not your feet; allow a fifth of a second);
  - walking back in, it lights again as the middle of your character reaches
    that edge;
  - at 10 s the searchlight's pool of white light on the ground is about as
    wide as the band, and its visible shaft comes down out of the dark and
    fades out over your head (about 17 studs up), never reaching the ground:
    from anywhere in the circle no flat white or red sheet stands across the
    ground, the zombies or your view;
  - stand right on the flare and turn round: the red pillar fades away round
    you instead of filling the screen, and comes back as you step a few studs
    off it;
  - the band, the flare and the searchlight are all gone when the round ends.
- [ ] Stand outside the band, about 20 studs from the flare and facing it, with
      zombies about: no large red see-through shape with straight edges lies
      across the ground or the zombies, and no pale panel sits behind your gun.
      This one is not explained yet. If it shows, stay where you are, turn
      slowly to see whether it keeps to its patch of ground or moves with your
      view, then run the steps in `studio-scripts/RedShapeProbe.lua` in the
      Client command bar, one at a time, and say after which one it went.
- [ ] On desktop and on a phone, face the flare in the last 40 s:
  - the EVAC arrow and its caption fade as they reach the countdown;
  - they come back once you turn about 30° away;
  - wobbling the mouse at the edge causes no flicker.
- [ ] The arrow's launch at 40 s leaves the crosshair visible, then fades as it
      reaches the countdown.
- [ ] Stand on a roof or balcony more than 10 studs over the pad and inside its
      circle across the ground:
  - there is no arrow;
  - the bottom of the ring reads `EVAC  BELOW 18m`, or `ABOVE` when the pad is
    over you;
  - when you drop down, the caption clears on the same step that IN THE LIGHT
    lights.
- [ ] Finish the last generator, fuse or beacon inside the final 40 s. The
      arrow stays on EVAC until the bell. It also comes down on a map change or
      a return to the lobby mid-finale.
- [ ] **Design call:** while you walk to the loot room in a breather, the arrow
      now also fades as it crosses the NEXT WAVE IN countdown. Check that this
      reads well; it can be limited to EVAC.
- [ ] **Judge:** in a window 645–675 px tall, standing in the light with a boss
      card up, the IN THE LIGHT brackets can overlap the card's line strip by a
      few pixels.

## Bosses and hits

- [ ] Short window or phone, with a breather or finale countdown up: spawn a
      Tank.
  - No card covers the countdown.
  - There is no sting and no camera kick.
  - The boss bar lights about 2.5 s later.
- [ ] Bring up a Tank card mid-wave, then let a countdown appear. The card
      vanishes on that frame.
- [ ] On desktop, a boss card during a breather still shows in its strip while
      the countdown is up.
- [ ] Spawn two Tanks at once. Each gets its own damage number.
  - Kill one with an automatic and swing straight onto the other. The number
    moves to the living Tank at once, and the kill's number drifts off with
    its pop.
  - Swing between two living Tanks instead: the old number stays up for about
    half a second before it follows. That delay is deliberate, because it is
    what keeps a shotgun blast spread across both Tanks from jumping the
    number back and forth.
  - Fire a penetrating rifle through the front Tank into the rear one: the
    front Tank's number keeps counting, and the rear one shows its own.
- [ ] On a phone, a boss arrival darkens only the top edge of the screen.
      Nothing pulses over the thumbstick or the bottom-right buttons.
- [ ] Get downed mid-streak, with 3+ kills.
  - THE RUN rail vanishes on the frame YOU ARE DOWN appears.
  - It stays down while you shoot from the ground, even though the kill cue
    keeps climbing.
  - If you are revived within 2.5 s of a kill made on the floor, your next
    kill raises the rail at that count.
  - Repeat while pinned and while hanging from a ledge.
  - Die with a molotov still burning: there is no rail over YOU ARE DEAD.
- [ ] Bleed bars on a teammate's panel:
  - a Common's swipe only takes a chunk;
  - a Charger flashes the border;
  - a Tank jolts the panel;
  - on RELAXED, the same attackers read the same way.
- [ ] In the MicroProfiler, nothing new costs per frame in HudController or
      HitmarkerController.

## Versus

- [ ] As the infected side (a ghost, or picking a class), a Director Tank gives
      no card, sting, edge pulse or kick. Survivors get the full card. After
      the half-time swap, the next boss follows the new sides.
- [ ] As the infected side at a breather you see only WAVE N, CLEARED and the
      spark: no kills, no money and no verdict. Survivors still get the tally.
- [ ] Join a match in progress on the infected side: no LIFELINE beacons and no
      TeammateDown sound when survivors go down. On the survivor side you get
      beacons for your own side only.
- [ ] **The bug this batch fixed:** play a Classic round on the same server
      after a Versus match.
  - Everybody gets the Tank card, the full wave report and LIFELINE beacons.
  - No class picker pops up when someone joins or leaves.

## LIFELINE

- [ ] A teammate goes down behind you. Their beacon square pops and breathes
      about its own centre, while the cross, the revive bar and the Left/Right
      caption hold still.
- [ ] Stand about 6 studs from a downed teammate behind you and strafe back and
      forth across that line. The beacon fades once and does not pop back until
      you are past about 7 studs.
- [ ] Get pinned, and have a teammate kill the special. SAVED / BY NAME arrives
      about half a second after you stand. If you go down again inside that
      half second, there is no stamp.
- [ ] Kill a Hunter, a Jockey or a pummelling Charger off a teammate: SAVED
      every time.
- [ ] With two Hunters up, shove a teammate free of one while you kill the
      other 12+ studs away: no SAVED.

## Menus and the debrief

- [ ] Cold boot: the title's first bulb flick lands after the splash's black has
      mostly lifted.
  - A click on the menu during the lift finishes the intro at once.
  - The click that skips the splash does not finish the intro.
- [ ] On a fresh server, open the idle map vote over the menu.
  - There is no TubeStrike or Slam under the card.
  - The bulb stays dark.
  - The intro starts when you close the card.
- [ ] Let the lobby countdown reach zero with the vote card up.
  - The chip ticks 10 → 1 and flashes at 0.
  - There is no Slam.
  - The lights do not go out under the card.
- [ ] Gamepad on PLAY: the orange focus outline grows with PLAY's focus, and
      the brackets sit exactly on its stroke while pressed. If the engine does
      not redraw the outline, the brackets sit about 11 px outside it at the
      ends. Report that if you see it.
- [ ] Mouse and touch: click or tap PLAY 1–5 px inside either end. It fires
      every time and still visibly presses.
- [ ] End a victory round while mashing A on a pad.
  - Presses in the first ~0.35 s do not skip the debrief.
  - After a skip, PLAY AGAIN and RETURN show at once but ignore A for about
    0.25 s.
  - Focus lands on PLAY AGAIN after you let go.
  - With a mouse or on touch, a click in that hold does nothing.
- [ ] CAREER: press CLAIM TODAY. When the server answers:
  - today's pip punches and flashes once;
  - the Pickup sound plays once;
  - the button reads CLAIMED.
- [ ] Settings: with Roblox's own Reduced Motion on, REDUCE MOTION shows ON, and
      RESET DEFAULTS keeps it ON. Check this in a live client, because Studio
      always reports Roblox's setting as off.

## Known and deliberate

These look odd but are on purpose or are known limits. Please don't report
them as bugs:

- Windows and barricades count as part of the walls, so they take every blast
  in reach. A rocket into the brickwork between two windows blows out both.
- Opening a panel plays two UI sounds: page, then confirm.
- On phones, the IN THE LIGHT box overlaps the top stack during the finale.
- A pinned player can still get a SAVED credit that is not quite earned. If
  one teammate shoves you free while another kills the same kind of special
  far away in the same half second, it reads as a save. Ruling that out needs
  a new field from the server.
- LAST TEN's zero is silent whenever the map vote's card is up, even when the
  vote has already settled.
