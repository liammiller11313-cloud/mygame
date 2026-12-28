# buttons (package E): lines for the documents

## docs/ARCHITECTURE.md

### the table of switches (UITheme)

| `UITheme.Panel.PressEverywhere` | true | every button made by `Widgets.button` goes dark while it is held and is never silent; off, each has only what its own screen gives it (alpha 79z) |

`UITheme.Panel.PressSheet` (0.62) is how much of a held button is still seen through the dark.

### the row of `UI/Widgets.lua`, one more sentence

EVERY BUTTON ANSWERS: a button of `Widgets.button` lays a dark sheet over itself while it is held (a Frame `PressSheet` inside the button, not Active, destroyed when the finger lifts, slides off or scrolls the list) and makes the menu's tick when a press was followed by no other sound. `Widgets.press` puts another look in the sheet's place, `Widgets.downOn(button, piece)` says which piece of it the sheet covers (or a child named `Plate` in a clear button), `Widgets.still(button)` leaves the sheet away, `Widgets.silent(button)` the tick, and `Widgets.heard(cue)` plays a better sound than the tick with the switch on.

### the row of `UI/UiSound.lua`, one more sentence

`UiSound.since()` says how many seconds ago anything was heard, which is how a button knows that its press was silent.

### the row of `UI/FuseBoard.lua`, one more sentence

On a touch screen every tile has a clear button `Over<n>` above the wires, because a finger is given to what lies on top.

### the row of `UI/Gunsmith/Glass.lua`, one more sentence

What lies in the drawer or hangs on the board answers by its paper tag, which goes half clear while it is held.

## docs/LOOK.md, under "A sheet nobody sees"

  Two boards of the light towers and generators had the same fault up to alpha79z: the wires of the fuse board and the
  arrows between the dials of ALIGN EVERY DIAL each hung in a clear sheet over what has to be pressed.
  `tests/rig/scenes/buttons_every.luau` fails on every button that something of its own screen lies over.

## docs/LOOK.md, where buttons are described

- **Every button answers.** Make it with `Widgets.button` and it goes dark under the finger and ticks by itself. A round
  or rotated piece drawn in a clear button is named `Plate`, or named with `Widgets.downOn`, or the dark is a square.

## tests/rig/README.md, the table of scenes

| `buttons_every` | opens every page of the game, holds and presses every button on it: each has to show it, to stop showing it when the finger slides off, to sound, and to be reachable. `only=Shop,Board*`, `list=1`, `shots=1`. In a tree with the switch off it fails nothing and lists what does not answer |
| `buttons_pages` | the list of pages for it, not a scene of its own: a new page is one `add(...)` there; what is in the Registry with open, close and isOpen is found without it |

## README.md, the version list

- Every button in the game now goes dark while you hold it and makes a sound.
- On phones and tablets the fuse wires and the four dials of a light tower can be pressed.

## docs/LOOK.md, the same place, one more sentence

  The hand that shows how a board is worked hangs inside the button it points at (`BoardSigns.hand`, `on`), for the same
  reason: over it from outside, it took the very press it was asking for.
