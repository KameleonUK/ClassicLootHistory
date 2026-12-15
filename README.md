This is a back ported loot roll history tracker from the modern Classic client.
https://github.com/KameleonUK/ClassicLootHistory

This addon requires ClassicAPI by Brues, it will not work without it!
https://github.com/brues-code/ClassicAPI

  <img width="234" height="281" alt="image" src="https://github.com/user-attachments/assets/a4d2ebbc-a465-49bf-91f6-0fdc67bfe13b" />


  <img width="234" height="287" alt="image" src="https://github.com/user-attachments/assets/405846ca-22c8-49ae-8b88-0653e287e6d8" />

## Using it

- `/loot` opens and closes the window. `/loot options` opens its settings, `/loot clear` clears the history.
- Click `+` on an item to see everyone's vote and roll. A tick marks the winner.
- **Shift-click** an item with the chat box open to link it with a summary of who won, their roll and roll type.
- **Ctrl-click** a wearable item to try it on in the dressing room.
- **Hold shift** while hovering an item to compare it with what you have equipped.
- Clicking the loot icon at the top left asks before clearing the list.

The shift and ctrl clicks follow the game's modified-click settings (chat link, dress up, compare items).

## Settings

Game Menu > AddOn Options > **Classic Loot History**:

- **Open automatically for bind-on-pickup rolls** (on by default): when a roll starts on a BoP item, the window
  opens with that roll expanded, so you can watch the votes and rolls come in.
- **Rolls to keep** (default 10) and **Minutes to keep older rolls** (default 10): the newest rolls up to the
  first number are always kept; older ones past it are removed once they are older than the minutes.
- **Clear loot history** and **Reset window position** buttons.

The history itself lives in ClassicAPI: it survives `/reload` and is empty after a logout.

## ClassicAPI edition

From 1.1 the addon is gated for ClassicAPI with two TOC files. With ClassicAPI installed,
`ClassicLootHistory_ClassicAPI.toc` loads; on a client without it, `ClassicLootHistory.toc` only prints a
message that ClassicAPI is needed. If the installed ClassicAPI is too old to have every function the addon
uses, the addon stays switched off and says which ones are missing.

Do not rename the addon folder: the textures are loaded from `Interface\AddOns\ClassicLootHistory`.

## Version history

**1.1**
- Gated for ClassicAPI (`_ClassicAPI.toc` plus a stub TOC, startup check); title fixed and marked
  "Requires Classic API".
- Updated for ClassicAPI's reworked loot history: expanded rows and winner glows no longer reset whenever a
  new roll starts.
- Items with a random suffix ("of the Monkey") keep it in the list, in chat links and in tooltips.
- New: auto-open for bind-on-pickup rolls, configurable history length, an AddOn Options page,
  `/loot options` and `/loot clear`.
- New: ctrl-click to try items on, shift-hover to compare with equipped gear.
- The scroll bar now reaches the last row after the window is reopened.
- The addon's English strings no longer overwrite game strings of the same name.

**1.0**
- First release: the Loot Rolls window backported onto ClassicAPI's `C_LootHistory`.
