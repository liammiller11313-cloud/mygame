# little: four name cards and eight charms (SEASON P5, P13)

## docs/ARCHITECTURE.md
- The row of `UI/NameCard.lua`: "the thirteen name cards of `LookConfig`" becomes "the seventeen name cards of `LookConfig` (the plain one, twelve to buy or earn, and the four of THE LONG NIGHT)".
- Where `Util/PartBlocks` and `Util/SmithPieces` are described, add: "A charm that glows has a `Glow` point. On it `SmithPieces.Wide` says how wide the shine round it is (0: none, only the light) and `SmithPieces.Tone` its color; without them it is the light bulb's. The small light itself is made on the client only (`GunParts`), so it is on the gun in one's own hands and on the bench and not on everybody's."

## docs/GUNSMITH.md, under the table of the charms
- Eight more belong to THE LONG NIGHT and lie under its lamps: MATCHBOX, CANDLE, CASSETTE, LITTLE FLASHLIGHT, OLD KEY, LITTLE TV, STREET LAMP, SLEEPY WALLY. They are built out of blocks (`Util/PartBlocks`), and no file has to be imported for them. Four of them glow: CANDLE, LITTLE FLASHLIGHT, LITTLE TV, STREET LAMP.
- While the season goes on they hang on the bench to the left of the others, on a computer; on phones and tablets they are in the drawer only.
- A new charm out of blocks stays inside 0.14 to either side, 0.125 to the front and back and 0.42 down, and its largest block is at the cord: the seats on the guns were measured for that. `tests/rig/scenarios/little_charms.luau` checks it on all 31 guns.

## For the tester (Studio)
- Put each of the eight on the M4A1, the M249, the Sawn-Off and the M9 (the test switch `Smith:on`, or the bench): at the hip and aimed. It must never be over the gun's name nor in an arm.
- Do the CANDLE, the FLASHLIGHT, the TV and the STREET LAMP glow a little and not blind? Does the shine round the candle's flame look like light and not like a ball?
- Shoot and run with the STREET LAMP and the CANDLE: they swing with their foot heavy.
- The four cards in the player list and in INVENTORY, on a phone and on a computer.
