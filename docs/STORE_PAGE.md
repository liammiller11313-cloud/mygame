# The Roblox page and the ads

What to put on the game's page on Roblox, ready to paste, and what goes with the six
pictures. The words for the modes are the owner's own, and the menu's cards say the same
(`MODE_ENTRIES` in `src/client/UI/MainMenuController.lua`). Everything here is in the game
today. When the game changes, change this with it.

## The description

Creator Dashboard, this experience, **Configure → Basic Settings → Description**. Roblox
takes 1,000 characters, line breaks counted. This is 961.

```text
The light is fading and the zombies are coming. Stay together, and stay in the light.

CAMPAIGN
Work together to light the towers and escape in a helicopter.

CLASSIC
Survive to the last wave and loot the loot rooms.

EVERY MAN FOR THEMSELVES
Classic, but you also have to survive the other players. Last one standing wins.

VERSUS
Half of you are the infected. Then you swap sides.

- 4 maps: Zombieville, Clinton, Crossroads and the Backrooms
- The Backrooms has a Campaign of its own: find the way out
- 15 waves of zombies, special infected and bosses
- More than 30 guns, bought with the money you earn by playing
- A gunsmith's workbench for parts, paint and charms
- Wally, a walrus night-light. Find him and get him through the round

Up to 8 players. Campaign and Classic work alone, Every Man needs 2 and Versus needs 4.
Play on a computer, a tablet or a phone. Controllers work too.

This game is in alpha, so it still changes. Tell us what you find!
```

## The line under the name

For an ad, a group post or wherever there is room for one line:

> A zombie shooter for you and your friends. Stay in the light.

## The six pictures

One to four words on each, in capitals, off the edges and off the faces.

| Picture | Words |
|---|---|
| Classic, the loot room | LOOT THE ROOM |
| Classic, the last wave | THE LAST WAVE |
| Versus | HALF ARE INFECTED |
| Campaign | LIGHT. HOLD. ESCAPE. |
| Every Man for Themselves | LAST ONE STANDING |
| The mode menu | FOUR WAYS TO PLAY |

- **Take the mode menu again before it goes on an ad.** The one there is was taken before
  the cards had these words, and the picture of Zombieville beside them had a red cross on
  a roof.
- **Campaign**: look at the helicopter from close up. The red cross has to be gone from it.
- The first picture is the one most people see. Campaign or the last wave: people, light
  and danger in one look.
- Three of them can be the cards' own pictures in the menu as well: see *Mode card
  pictures* in `docs/ASSET_WISHLIST.md`. Those are the pictures **without** words on them.

## What must never be on an ad

- **A red cross on white or on anything light.** It belongs to the Red Cross, and the law
  protects it. The red crescent, the red crystal and a white cross on red are no better. A
  white cross on **green** is the sign for first aid, and free.
- **Brands and logos.** The restaurant on the Clinton map is one: turn the camera away from
  its sign. The same for a drink, a shop, a car's badge or a logo on somebody's shirt.
- **Another player's avatar** whom you have not asked. Your own, your friends' if they say
  yes, or the game's own models.
- **More blood than the game has.** It is for teenagers: bodies stay whole and there is a
  little blood. No wounds from close up, nobody in pieces.
- **Anything that is not in the game**: a map, a gun or a zombie that is only planned, or a
  number of players it does not take.
- Prices, "free", "best", or another game's name.

Roblox has rules of its own for ads and looks at each one before it runs. Read them on the
day you book: they change.

## While the ads run

**The evening before**: publish the version that has been tested, and no other. A new version in the middle of an ad is a
new risk, also a small one. If one has to go out all the same, see *A new version* below.

**Look now and then** at Creator Hub, this game, **Monitoring → Error Report**. It shows the red and yellow lines of every
player's game and of every server, nearly at once, and can be narrowed to a device or to what is new since a version. One
line with a number that climbs is worth sending; a handful of different ones is ordinary.

**If something is badly wrong:**

1. **Pause the ad** in Ads Manager first. It costs nothing to wait an hour.
2. **Go back to the version before**: Creator Hub, this game, **Configure → Places**, the place, **Version History**, *Restore*
   beside the last good one. That alone gives it to nobody: open the place in Studio and **publish** it.
3. **Restart the servers**: Creator Hub, this game, **Configure → Server Management**, choose the place, **Restart Servers**. Without that,
   whoever is in a server of the bad version stays in it.
4. Send Claude the line out of the Error Report, or a picture, and what the players were doing.

**A new version** while people play: publish, then **Restart Servers** with *only servers with outdated versions* left on
and **Delay server restart** at 20 minutes or more. New players go to new servers meanwhile, and a round of Classic is
over in seventeen.

Roblox renames these pages now and then. Its own help:
[Version History](https://create.roblox.com/docs/projects/version-history),
[updating a game](https://create.roblox.com/docs/projects/update-games),
[Error Report](https://create.roblox.com/docs/production/analytics/error-report).
