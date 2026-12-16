# AishCore

## [v4.9.2](https://github.com/Aishuu87/AishCore/tree/v4.9.2) (2026-12-16)

### Tooltips
- When the cursor leaves, a grace delay now prevents quick in/out flickering on units or objects, making the display much more pleasant and easier to read.
- Custom tooltips now show correctly when hovering a party or raid frame.
- Hero Talents now show their rank and their respective descriptions correctly.
- Spells no longer show the "Cast time" mention when they are Passive or Instant.
- Additional information from other addons now shows in dedicated boxes. Reminder: its visibility can be set in Tooltips > Visibility.
- FIX: When quickly moving over units, the tooltip could sometimes show in the Blizzard format or overlap with AishCore's.

### Graphics rendering
- Added 3 new Specific settings options:
  - Raids: every instance of 10 players and more, battlegrounds included
  - Instances: dungeons, scenarios, delves and PvP arenas
  - Capitals: Stormwind, Undercity, Shattrath, Silvermoon, Valdrakken…
- When a specific setting is checked, a new slider shows under the Base one and only applies in that situation.
- Settings now show in 2 centered columns with a fixed width.
- Added a frames per second counter at the top right of this page.
- Under the counter, a reminder shows which situation the player is currently in.

### Fixes
- FIX: A harmless Lua error could happen after loading screens.
