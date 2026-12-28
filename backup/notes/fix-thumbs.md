# For the documents: what a thumb presses, and cards that come by themselves

**docs/ARCHITECTURE.md, the table of the client's files**

| `UI/FreeSpot.lua` | none | where a card that comes by itself may lie on the page that is open: `find(gui, width, tall, top)` looks at every button and every word that is on, and answers with the place that takes the least away. Never the way out (`Back`, `Close`, `Resume`), never Roblox's two buttons, never the lobby's clock. Asked when a card comes and when another page opens. Used by an invitation to a party (phones) and by IN YOUR INVENTORY (phones and tablets). |

**docs/ARCHITECTURE.md, where Widgets is described**

`Widgets.reach(button, up, down, left?, right?)` makes the part that is pressed larger than what is drawn: the button grows and its own padding keeps everything on it where it was. Only on screens with touch. `Widgets.face(button)` is the drawn plate for a button whose own color would grow with it. `Widgets.closeReach` does it for the CLOSE of a panel, up over the panel's edge. A new button on a phone needs 56 reference pixels either way (`UITheme.Panel.Thumb`), drawn or not.

**docs/ARCHITECTURE.md, where SafeArea is described**

Roblox's bar is read in one place, `SafeArea.read()`. Its answer counts from the corner inside the notch, on every device. It asks `GuiService:GetInsetArea` for the bar and takes the notch off itself, so it does not matter whether `TopbarInset` counts from the glass or from inside the notch. Nobody subtracts `SafeArea.edges()` from it any more. If that call is missing, or its width does not fit, `TopbarInset` is taken as it is.

**Switches**

| Where | What | Off |
|---|---|---|
| `UITheme.Panel.Thumb` | how large a finger's target is at least, in reference pixels: 56 | 0: as large as it is drawn |
| `UITheme.Panel.StepAside` | cards that come by themselves look for a free place on a touched screen | false: at the top in the middle, and the invitation on a phone has two lines again |

**Numbers that are said elsewhere**

- IN YOUR INVENTORY stays 4 seconds, not 6, on every device.
- The pause button on a phone takes a press on 45 x 45 points and is drawn 30 large, as before.
- NAME at the workbench: a second press within 0.6 seconds of the first leaves the keys there.

**docs/GUNSMITH.md, "Keys"**: "Under a finger the first press on NAME brings the keys, and pressing it twice does not take them away."

**Added after the check (UI/FreeSpot.lua, UI/MenuParty.lua)**

- FreeSpot also keeps a card off the other cards that are on (`FL_PartyInvite`, `FL_InventoryNote`, `FL_BadgeCard`). A new card that comes by itself goes into the list `CARDS` there.
- Each new invitation or line of the party looks for its place anew, also on the same page. A page that opens while the invitation is still coming down ends that movement.
- `tests/rig/README.md` has a line for the scene `fix_thumbs_cards` (run with boot=0).
- The name of the picked loadout is pressed on 42 points that end above the middle of its card, so a press in the middle of the card brings no keyboard (LoadoutController).
