# Playtest: the UI motion pass and destruction

What to check in Studio for everything from "Build destruction physics"
(`3af2d8f`) to the second round of UI review fixes, and for the settings screen's
view, volumes, crosshair and saved choices. None of it has been run in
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
  - three red road flares (black caps, white labels) stand on the ground over
    the middle of the pad, bound with black tape into a tripod about waist high,
    neither floating nor sunk, on a dark burnt patch that fades out unevenly,
    with no rings in it;
  - each of the three burns at its top end, sparks spit off them, and red smoke
    climbs out of the middle;
  - the red pillar grows out of the fire itself, with no gap and no flat end,
    and its edges are soft all the way up: no hard sides and no upright stripes,
    close up at night as well;
  - the ground round the flare glows red;
  - you can walk through the flare, and shots go through it;
  - on a pad under an awning or a balcony, the flare is on the ground, not
    on the awning.
- [ ] Look at the ground round it, from close up and from the far side of the
      map, on desktop and on a phone:
  - the red circle is truly round, with no corners and no straight sides, and
    has a thinner line, short ticks and a faint glow inside its band;
  - EVAC is written in it, in the half your team came from, the right way up as
    you run in;
  - twelve glowing red light sticks stand along the band, each on the ground
    (fewer where there is no floor near the circle's level);
  - none of it flickers against the ground as you move, and a wall or a body in
    front of it hides it.
- [ ] Something lying on the pad does not lift the flare. Before the flare is
      lit, leave a gun, Wally or a turret lying on the middle of the pad it
      will use. With the `LastLight` switch (`RANDOM_EVENTS.md`, *Studio test
      switches*), run it once to see which pad it picks (the Output gives the
      flare's position), put the thing there once that run has ended, and run
      it again from the same spot until it picks that pad again: it picks at
      random among the pads 80-320 studs from the team. The flare still stands
      and the circle still lies on the floor, through whatever is on the pad,
      not up on top of it.
- [ ] The flare is never inside a landed supply crate. Run `SupplyDrop` until one
      lands on a pad 80-320 studs off, then `LastLight` a few times while it is
      out: the flare picks another pad. (On a map where that is the only pad it
      can use, it still goes up there.)
- [ ] From where you stand when the flare is lit (80-320 studs off), on
      desktop and on a phone:
  - the pillar reads clearly from there: narrow and bright over the flare,
    widening as it fades higher up, red by day as well as at night;
  - the light sticks show round it. The red band lies flat on the ground, so
    beyond about 150 studs it is a faint line at the most; it comes up as you
    get closer, without a pop.
- [ ] The red circle, about 28 studs across, lies on the ground round the flare
      from the moment it is lit. Walk slowly out across its band, then back in:
  - IN THE LIGHT stays lit while you stand on the band, and goes off as the
    middle of your character passes the band's outer edge (the game measures
    from your character's centre, not your feet; allow a fifth of a second);
  - walking back in, it lights again as the middle of your character reaches
    that edge;
  - at 10 s the searchlight's pool of white light on the ground is about as
    wide as the band. Up in the dark, off to one side of the red pillar, hangs a
    small bright lamp with a glare round it, and a soft white shaft slants down
    out of it toward the pad, with no hard edges and no strips in it. It fades
    out over your head (about 17 studs up), never reaching the ground: from
    anywhere in the circle no flat white or red sheet stands across the ground,
    the zombies or your view;
  - stand right on the flare and turn round: the red pillar, the flames and the
    smoke fade away round you instead of filling the screen, and come back as
    you step a few studs off it;
  - the circle, the sticks, the flare and the searchlight are all gone when the
    round ends.
- [ ] Stand outside the band, about 20 studs from the flare and facing it, with
      zombies about: the ground round the flare is lit red, and nothing else is.
      On Zombieville that red has straight edges, because it is the road the
      flare is lighting (the alpha61 tester found it by hiding the map's parts
      one at a time). It is not a sheet and not a bug. A pale panel behind the
      gun in a screenshot a script took is the player's own body, which only
      shows while something other than the game holds the camera.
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

## Crossroads' beacons

- [ ] Light one beacon of the four. Real flames stand on it, out of the top of
      the bowl and about as wide as it, with embers and a little smoke, and a
      soft orange column rises straight up out of them, orange by day too, not a
      square glowing box round the top of the beacon.
- [ ] From the far corner of the map at night you can still tell which of the
      four are burning.
- [ ] It burns until the round is over, and a lit one offers no LIGHT. When the
      next round starts on the same map, the flames, the column and the light on
      the ground are gone, and lighting it brings them back.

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
- [ ] Turn to face them: the square slides off the ring and stands over their
      body, through walls, and pales while your crosshair is on it.
- [ ] They die while you carry a defibrillator: after the flatline, DEAD and the
      distance over the body, until you put it down or bring them back.
- [ ] Get a teammate up. The same seconds count down on your prompt, on their
      card (NAME IS REVIVING YOU · 3), on their panel and on their beacon, and a
      hit on either of you puts HELP! and WAITING FOR HELP back at once.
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

## Settings and sound

Changes from one visit to the next need *Studio Access to API Services* on (Game
Settings > Security); without it the line under the rows says CHANGES LAST UNTIL
YOU LEAVE THE GAME, and that is right.

- [ ] Hold a `+` on a slider: it steps once as you let go of a short press, and
      goes on by itself after about a third of a second. It stops when you let go,
      and when you slide off the button.
- [ ] On an iPad, put a finger on a `+` and drag the list instead: the list moves
      and the number does not. Then the same with the finger held still for half a
      second first: it steps, and stops as soon as the list moves.
- [ ] On an iPad CONTROLS has no key rows, no MOUSE SENSITIVITY and no TOGGLE
      SPRINT. Leave the panel open and press a key on a keyboard, or a button on a
      controller: the rows change to that device's, once, and the panel stays put.
- [ ] FIELD OF VIEW at 60 and at 90, with a pistol, a rifle and the shotgun: the
      gun sits in the corner it sits in at 70, at about the same size (a wide view draws
      a long one a little longer), and no gap opens at the wrists or the sleeves. Aim: it
      zooms by as much as it does at 70, and the gun itself may look about a quarter
      smaller at 90 than it does at 70.
- [ ] LOOK SENSITIVITY at its lowest and its highest, on the iPad: look straight up
      and straight down and hold it there, then turn right round twice. Nothing
      sticks, jumps or drifts. While somebody is firing, the kick still comes back.
      Then the same length of swipe slowly and as fast as you can: the view ends in
      the same place.
- [ ] Sit in a turret, on each device: the camera pulls back behind the gun at once,
      and you can see where it points. On the iPad with LOOK SENSITIVITY away from
      1.00 it turns as fast as you do on foot, also with a wall close behind you, and
      the wall stays a wall while you turn.
- [ ] AIM SENSITIVITY at its lowest: slower down the sights with the mouse, the
      thumb and a controller, and the same as ever from the hip.
- [ ] REDUCE MOTION on, SCREEN SHAKE on: gunfire, a blast and a Tank's blow do not
      move the view at all.
- [ ] Hold sprint against a wall, and hold it with your stamina gone: the view does
      not widen. Run: it does. With TOGGLE SPRINT on it stays wide while you run.
- [ ] CROSSHAIR: each row changes the picture on both grounds as you press, and the
      real one once the panel closes. A kill still flashes red and a headshot kill
      gold, whatever the colour. On a phone the picture stays where it is while the
      rows under it scroll.
- [ ] On a computer, SETTINGS, CONTROLS, pick MELEE and press W: the row says WALKING
      HAS IT and MELEE keeps its key. O, P, `/` and Backspace are refused the same
      way.
- [ ] Two players in one round, and listen. At the default volumes nothing is louder
      or quieter than it was. Then on one device only:
  - SOUND EFFECTS at 0: zombies, both guns, bullet hits and the siren go; the music,
    the generators' hum and the bed between waves stay. The other player still
    hears all of it.
  - AMBIENCE at 0: the bed between waves, the hum of a generator or a light tower
    and thunder go, and every growl stays.
  - MUSIC at 0: no drums in a wave, and the quiet bed still between them.
  - MASTER at 0: silence.
- [ ] One player presses LEAVE MATCH while still alive and the other fights on: the
      fight and its drums are faint behind the main menu from the first second, the
      menu's own sounds are not, no siren goes off there and no stamp as a wave ends,
      and all of it is at full volume again the moment the menu closes.
- [ ] Lose a round, and press RETURN TO LOBBY while its last cue still plays: the cue
      goes on over the menu, as loud as it was.
- [ ] Change a volume, FIELD OF VIEW, the crosshair's colour and one key, the last two
      quickly, and leave the game as soon as the panel is closed. Come back: all four
      are as you left them. RESET DEFAULTS asks for a second press. Give it one, leave
      and come back: everything is as it shipped, the key too, and CROUCH is on both
      L CTRL and C.

## Known and deliberate

These look odd but are on purpose or are known limits. Please don't report
them as bugs:

- Windows and barricades count as part of the walls, so they take every blast
  in reach. A rocket into the brickwork between two windows blows out both.
- Opening a panel plays two UI sounds: page, then confirm.
- A pinned player can still get a SAVED credit that is not quite earned. If
  one teammate shoves you free while another kills the same kind of special
  far away in the same half second, it reads as a save. Ruling that out needs
  a new field from the server.
- LAST TEN's zero is silent whenever the map vote's card is up, even when the
  vote has already settled.
