# AishCore

## [v4.8.14](https://github.com/Aishuu87/AishCore/tree/v4.8.14) (2026-12-02)

### Chat
- FIX: Many small bugs in instances.

### Action Bars
- Page changes are now blocked and can no longer happen by accident.

## [v4.8.13](https://github.com/Aishuu87/AishCore/tree/v4.8.13) (2026-12-01)

### Fixes
- FIX: Lua errors from the Chat module in instances.
- FIX: Lua errors from the Well Fed Circle module in instances.

## [v4.8.12](https://github.com/Aishuu87/AishCore/tree/v4.8.12) (2026-12-01)

### General
- A new alert shows when addons conflict with AishCore and offers to disable them.

### Unlearned Recipes
- Many recipes (new on Forever) now correctly show their source.
- The Merchant's Favor vendors (The Barrens / Redridge Mountains) now have their correct coordinates.
- Left-click the source name to pin the tooltip, then right-click the other alternative sources to mark them on the map.

### Central Circle
- FIX: The orbs could sometimes show the letter "A".
- FIX: Mouseover tooltips now only show on the orbs, not in a wide radius around them.

### Chat
- FIX: The chat could sometimes be duplicated with the "Smooth scrolling" option.
- FIX: The timestamp could sometimes overflow the chat frame.

## [v4.8.11](https://github.com/Aishuu87/AishCore/tree/v4.8.11) (2026-12-01)

### Unlearned Recipes
- Many recipes (new on Forever) now correctly show their source.

### Fixes
- 🌀FIX: The Group Finder icon (green eye) was hidden as soon as the Blizzard menu bar was hidden with AishCore. It shows correctly again.
- 🌀A new option "Queue eye size" sets the size of the eye.
- 🌀The eye icon can be dragged and moved.
- FIX: If the minimap was placed too low on the screen, the right-click menu opened in the top-right corner of the screen.
- The "Distant objects" option (Extras > Graphics rendering) was inverted: the lower the value, the more details. The slider is now reversed.

## [v4.8.10](https://github.com/Aishuu87/AishCore/tree/v4.8.10) (2026-11-30)

### Fixes
- Improved performance when opening the profession window with the "Unlearned Recipes" filter.

## [v4.8.9](https://github.com/Aishuu87/AishCore/tree/v4.8.9) (2026-11-30)

### General
- Custom cursors now show when a right-click performs an action, such as showing the recipes linked to crafting items, hiding buff alerts or setting up AishCore modules.
- The "Right-click: hide" and "Right-click: Settings" mentions have been removed.
- A cross now clears the text of the search bar.

### Action Bars
- FIX: The green glows of equipped items didn't have the right size.

### Chat
- FIX: The last chat lines could sometimes be shown cut off.
- FIX: Experience gains could be shown twice.
- New option to hide the "Changed Channel [3]" notifications.
- New option "Player level after the name" to show the player's level. It only shows when known (seen in a group, in the guild or in the friends list).
- New option "Guild note after the name" to show the guild note in parentheses when it is known.
- New background variant: "Diffuse shadow behind lines".
- The chat preview now reflects the channel color changes.

### Central Circle
- ♾️Shaman: Maelstrom Weapon stacks can now be tracked like regular combo points. The orbs are now animated, and a new color option is available at 5 stacks.
- ♾️Shaman: The Maelstrom charge orbs only show if the shaman has the matching talent.
- Hovering the central circle while it is hidden no longer shows the tooltips of charges and secondary resources.

### Taxi Mode
- FIX: Tooltips now stay visible during the flight, especially the Group Finder ones that give more details on the queues.

### Dynamic Bars
- FIX: The "Injured or in combat" visibility could sometimes leave the bar shown without meeting these conditions.

### 3D Animations
- ♾️Auras and spells with no match in Blizzard's CDM have been removed.
- Each line now shows its rank in grey after the name, for example "Tremor Totem (Rank 3)".

### QoL
- New "Unlearned Recipes" feature:
  - A new option in the filters of the profession window shows all the recipes you don't have yet.
  - Each unlearned recipe shows in grey, followed by the skill level required to learn it, in red if you don't have the required skill yet.
  - Each recipe shows the zone and the NPC / enemy / vendor / profession trainer to get it from.
  - Hovering the NPC shows more tooltips with the cost of the recipe and the required reputation.
  - Hovering the enemy shows the drop chance and the other enemies that can also drop the recipe.
  - Hovering a profession trainer shows the required rank and all the other trainers able to teach the recipe, with their location.
  - An instance icon comes before each dungeon or raid name.
  - A sword icon comes before each enemy to kill to get the recipe.
  - The mouse cursor changes when a click can place a map marker on the location of the source.

### Fixes
- Removed the ON/OFF button of Cooldowns Appearance, which had no use.
- 🌀Priest: Void Torrent is removed from the addon database on Retail (the spell no longer exists).

## [v4.8.8](https://github.com/Aishuu87/AishCore/tree/v4.8.8) (2026-11-29)

### Central Circle
- ♾️Shaman: No need to enter combat once anymore to correctly see the Lightning/Water Shield charges.
- ♾️Shaman: Switching shields (Water/Lightning) during combat now correctly shows the remaining charges.

### Dynamic Bars
- Drinks are no longer offered in "Food & drinks" when the player has no mana to restore.

### Fixes
- FIX: Found and fixed a bug that could sometimes send interface elements to the other side of the screen.
- AishCore elements can no longer be moved while the options are closed, and each element is automatically locked when you are not on its settings page.

## [v4.8.7](https://github.com/Aishuu87/AishCore/tree/v4.8.7) (2026-11-28)

### General
- The addon now warns you in the chat when a new update is available on CurseForge/WoWUp.

### Action Bars
- FIX: Auto attacks no longer have an unsightly white veil in their flashing animation.

### Chat
- Settings, sections and buttons reorganized.
- FIX: Item icons now stay correctly displayed when changing the line spacing.
- FIX: Icons now appear more smoothly when new lines come in.
- FIX: The "What happened to me?" tab of the Combat Log had disappeared.
- FIX: When copying chat text, the selection is now correctly aligned with what it actually selects.
- FIX: The chat copy window could show nothing in the General tab.
- FIX: Text no longer flickers when scrolling down while already at the bottom of the chat.
- New "Input box" section: move the input box to the top of the chat, show a typing cursor, add a fade in/out, and change its look (border and background).
- New "History" section: saves the last messages of a session to find them again after a UI reload or in a later session. The number of saved lines is adjustable.
- New option (> Tabs): "No flashing in custom tabs" turns off the unread-message flashing in personal tabs.
- New option (> Tabs): "No icons in tab names" turns off the tab icons.
- URLs are now clickable and open a small window to copy/paste the web link.
- New option (> Cleaned-up messages): "Zone changes" filters zone changes, which can be very numerous in some cases. A slider sets the refresh delay.
- While the input box is hidden, it no longer catches the mouseover (it could block the mouseover on the XP Bar, for example).

### Central Circle
- ♾️Shaman: No need to enter combat once anymore to correctly see the Lightning/Water Shield charges

### Taxi Mode
- FIX: Stronger checkpoint detection, so delayed stops are less likely to happen too early.

### Camping HUD
- The HUD no longer shows when hovering an enemy campfire. It is now only detected when the player has both campfire buffs (nearby campfire and welcoming campfire).

### XP Bar
- ♾️The "Not shared with your Warband" mention no longer shows in the reputation tracking display.

### Missing buffs
- ♾️The Sleeping Bag alert is no longer suggested at level 60.

### Fixes
- The minimap herb and ore display module is now completely disabled and should no longer show results in the search bar.
- Optimized the Dynamic Bars, which sometimes loaded too many items inefficiently.
- Optimized the caching of auras, missing buffs and action bar spells, especially during zone changes.
- Optimized the Camping HUD detection.
- Fixed a small memory leak caused by the merchant pages extension module.

## [v4.8.6](https://github.com/Aishuu87/AishCore/tree/v4.8.6) (2026-11-28)

### Action Bars
- New Paging section. It lets a bar switch to another one while CTRL, ALT or SHIFT is held. The switching bar keeps its keybindings, so the bar's keybindings + CTRL/ALT/SHIFT cast the spells of the switched bar.

### Auras to Track
- Hunter: Frenzy now correctly tracks the buff on the pet instead of the player, and should now show up (wrong spellID before)

## [v4.8.5](https://github.com/Aishuu87/AishCore/tree/v4.8.5) (2026-11-28)

### General
- New **Interface** section: Chat, Health Bars, Cast Bars, AFK Screen, Taxi Mode. "Unit Frames" is gone.

### Chat
- Added our own Chat module.
- Currently in Beta, it is disabled by default. Test it knowing what you're getting into.

### Central Circle
- ♾️Shaman: New Maelstrom Weapon stacks display as orbs
- *Coming soon: other classes will benefit from this new technique, previously impossible! Huge!*

### Auras to Track
- ♾️Hunter: Frenzy now correctly tracks the buff on the pet instead of the player, and should now show up.

### Missing buffs
- FIX: Find Treasure (Dwarf racial) is now suggested in addition to Find Herbs/Minerals, not instead of them

### QoL
- The Command shortcuts option also enables the new `/tt` command, to whisper the player you are targeting.

## [v4.8.4](https://github.com/Aishuu87/AishCore/tree/v4.8.4) (2026-11-26)

### Action Bars
- FIX: Upward flyouts no longer showed if their direction had been changed before

### Missing buffs
- FIX: Poisons and Sharpening Stones alerts now behave correctly

### Taxi Mode
- FIX: Delayed stops should be more reliable (the flight could stop earlier than planned)

## [v4.8.3](https://github.com/Aishuu87/AishCore/tree/v4.8.3) (2026-11-26)

### Action Bars
- New option: Flyout direction, to unfold some buttons in any direction instead of upward

### Missing buffs
- ♾️New alert for Find Treasure (Dwarf racial)
- FIX: Weapon enchants (Shaman, Rogue poisons, etc.) no longer hid correctly once the enchant was applied

## [v4.8.2](https://github.com/Aishuu87/AishCore/tree/v4.8.2) (2026-11-26)

### Action Bars
- FIX: The new paging could make the Priority Bar keybindings jump in some cases
- FIX: Bar 1 now correctly switches to Prowl for Druids in Cat Form

### Missing buffs
- FIX: Sharpening stones are now always suggested, even when poison is applied to your weapons

## [v4.8.1](https://github.com/Aishuu87/AishCore/tree/v4.8.1) (2026-11-25)

### Action Bars
- FIX: Some textures were larger than the icon itself (trinket activation, highlight while assigning keybindings, new spell, etc.)
- FIX: Some texts could stay white even with the Themed Colors option enabled

## [v4.8.0](https://github.com/Aishuu87/AishCore/tree/v4.8.0) (2026-11-25)

### General
- ✨Clickable module outlines are now more subtle, use their Themed Colors and light up on hover. A reminder tells you that a right-click opens the settings of the selected element
- When an element is unlocked, you can now click it and move it with the arrow keys. SHIFT+Arrows moves it 10 px at a time. (Coming soon: a real, more complete Unlock Mode)
- The "New" badges now show on the left of the module list, so the module names stay vertically aligned
- ✨New "Fx" icons give direct access to the options to add, edit or delete the animations linked to auras or missing buffs
- ✨Clickable sections give quick access to the options to add, edit or delete the animations linked to their modules (Out-of-Combat Health Circle, Well Fed Circle, Camping, Central Circle)
- Minor patch notes (vX.X.X) are now merged into the next major patch notes (vX.X). E.g. v4.6.1, v4.6.2 and v4.6.3 are merged into v4.7, and removed from the list once v4.7 is released

### Action Bars ✨New!
- Created the Action Bars module, in the Combat category
- It covers the 8 Blizzard action bars and their paging (stances, forms, Skyriding)
- The bars can also use the Themed Colors of your spec or stance
- Display fades can be set up easily
- A hover tolerance can also be added around the bars
- Glows can be customized, with as many choices as for the Priority Bar
- Also handles the Totem, Stance and Pet bars
- The Totem bar opens its flyouts by simply hovering the arrows, with a light animation
- The Visibility & opacity section offers 3 modes for a simpler setup:
  - Normal mode: shows the bars at full opacity when you are injured, in combat, have a target, are on a flying mount or hover them. The "idle" opacity can be adjusted
  - Discreet mode: only shows the bars on mouseover
  - Advanced mode: a new conditions section opens and lets you choose how the bars behave
- Bars can be gathered into Groups to create "super bars":
  - The visibility of all the bars of a group is linked. E.g. hovering one bar shows the other bars of the group at the same time
  - Settings changed on one bar of the group apply to all the other bars (font, colors, etc.)
  - Groups can be renamed

### Themed Colors
- New option for Druids: "Form Mode" colors the interface based on your shapeshift form rather than your specialization

### QoL
- ✨Added an option to set the opacity of party and raid frames out of combat (Party and raid frames opacity)
- FIX: The buff bar did not show again on hover when its out-of-combat opacity was set to 0
- ✨Added the Distant terrain, Distant buildings, Horizon distance, Shadow resolution, Water ripples and Sun shafts options
- Added sliders for the Graphics rendering options
- The Totem bar is now handled in the Action Bars
- ✨Right-clicking a crafting reagent in your bags opens the matching profession and automatically filters the recipes craftable with that item (Right-click reagents in bags)
- ✨New option (on by default) to show the total duration of a crafting queue (Total Craft Time). The bar still fills item by item

### Taxi Mode
- FIX: Early landings at later stops now work correctly
- Flight durations have been reworked and should be calculated more accurately. If a flight doesn't have the right duration the first time, the addon should "learn" it for the next trips
- FIX: Pets shown in the party frames should now also hide during the flight
- An option switches the Elapsed time to remaining time (Show remaining time). The remaining time also adapts to early landings at stops when needed
- FIX: Group invites and the ready check window now stay visible in Taxi Mode
- ♾️FIX: "Rives Claires" is now capitalized

### XP Bar
- FIX: The Mail, Plate Mail, Parry, Dual Wield and Lockpicking skills could stay listed in the skills to buy even when the player already knew them
- Hover information now stays displayed a little longer after the cursor leaves
- ♾️Rogue: Mutilate is no longer listed in the "next skills" outside the Assassination spec

### Well Fed Circle
- When the player eats and drinks at the same time, a second small circle shows the drink's duration

### Central Circle
- ♾️Shaman: Added support for Water Shield (Charges)
- Hovering the mana text now shows the player's exact mana value

### Unit Frames
- ✨The Top Target and Target Auras are now gathered in the same "Health Bars" module, and share the same settings interface
- FIX: The Top Target resource bar was no longer working
- Added options to show the unit's Resource Bar
- Target Auras (Top Target) can now be moved by drag and drop (while the settings panel is open)
- The X and Y position sliders of Target Auras now accept much larger values
- ✨Added a new customizable icon for units in PvP mode (PvP Mode)
- Added a customizable option for the Top Target PvP marker
- An option lets you swap the decorative shapes for the icon in PvP mode (Replace decorative shapes in PvP mode)
- ✨Added a new option to show a glow when the player can dispel the debuff (Highlight dispellable debuffs)
- The Glow also shows on the player's and pet's Out-of-Combat Health Circles
- FIX: The glow should no longer show on neutral and enemy targets
- The level on the target, focus, target of target and Top Target health bars now uses the same colors as Platynator:
  - Gray: the target no longer grants experience
  - Green: the target is 3 to 8 levels below you
  - Yellow: -2 to +2
  - Orange: +3 and +4
  - Red: +5 and ??
- New options in the Health Bars (and Top Target) color the level, the name and the bar by difficulty
- New options in the Health Bars (and Top Target) color the level, the name and the bar by reaction (hostile, friendly, neutral)
- Reaction and difficulty colors can be customized

### Priority Bar
- FIX: Victory Rush stays grayed out in the Priority Bar until the Victorious buff is active

### 3D Animations
- Deleting a custom tag is now much easier: the cross on the right of the tag deletes it, after a confirmation message
- Right-clicking an asset in the library lets you add it to a new tag

### Dynamic Bars
- Added the other usable equipment to the "Trinkets" category. Some armor pieces work the same way (helm, etc.)
- ♾️FIX: The Greater Healthstone was not recognized
- 🌀FIX: Better detection of Profession knowledge items (thanks TheDooft!)

### Camping HUD
- ✨Added tracking of the time needed to get the Well Rested buffs (Sleeping Bag)
- This tracking is shown as a green bar on the Camping HUD
- The Sleeping Bag bar can show at the same time as the time needed to gain the camp buffs
- Well Rested stacks show at the bottom of the diamond by default
- ♾️FIX: Some cases where the Sleeping Bag HUD did not start (some villages)
- ♾️Added the Campfire Kit to the list of camping items
- ♾️FIX: Higher items that can replace lower ones (Tanning Rack > Camp Tent) now show their real names in the buff tooltips
- ♾️FIX: Sleeping Bag detection is now much more reliable (Blizzard added a "buff" for this specific condition)

### Fishing ✨New!
- New "Fishing" page in the HUD category
- When a fishing pole is equipped, only the Well Rested (Sleeping Bag) alert is offered
- Fishing accessories are offered in the Missing buffs alerts. A dedicated column enables or disables specific lures
- FIX: Missing buffs alerts also offered fishing gear that cannot be used at your current Fishing skill
- The "Double right-click: fish" option moved to the new Fishing section
- An option lowers music and ambience volumes while fishing. Volume returns to normal after an adjustable fade duration
- Added an option to set a shortcut key to cast your line and reel it in (Cast / reel in shortcut)
- Added an option to enable background sound while fishing. Once you stop fishing, background sound goes back to its original behavior
- An adjustable bubble shows the lure duration, and hovering it shows the lure's information
- The bubble also shows your Fishing skill and the total of the applied bonuses
- The bubble can float like a fishing bobber
- The buff bubble shows when you have usable lures in your bags, with a "+" inside
- Hovering the buff bubble shows every available and usable lure in your bags, including the one already applied, so you can refresh the buff
- When you start moving, a round button re-equips the weapons you had before the fishing pole

### Auras to Track
- A tracked aura without a duration now shows a full bar instead of an empty one
- Circle Bars now show at the same time as the Central Circle. Previously, they only showed in combat
- 🌀Rogue: Circle Bars shifted when using Shadow Dance
- ♾️Shaman: Added support for Strength of Earth Totem (Rank 4)
- ♾️Warlock: Demonic Brand is now treated as a debuff, and its tracking should work properly
- ♾️Mage: Arcane Blast is now treated as a debuff, and its tracking should work properly
- Hunter: Aspects can now be tracked correctly
- ♾️Hunter: Added tracking for Summon Hawk (treated as a Totem)
- ♾️Hunter: Summon Hawk correctly shows several bars when several hawks are summoned (thanks Lex!)
- Reworked the look of totems: position, bar height, timer
- ♾️Shaman: All totems are now colored
- ♾️Shaman: Totems without a cooldown have been removed from the utility CDs (shown at the bottom of the screen, normally meant for spells on cooldown)
- A new technique finally shows whether the player is in range of their totems, in combat too. Out-of-range totems are desaturated. In instances, the distance to your totems still cannot always be known
- Hovering the icons or bars of tracked auras shows them at 100% opacity
- Totem bars are now "pixel perfect" (all the same size, and display correctly even when very thin)

### Missing buffs
- The Sleeping Bag alert now shows first, and even shows in rested areas when the "Ignore in rested areas" option is enabled
- The Sleeping Bag alert no longer shows when your Sleeping Bag is on cooldown and you are not in a group (to borrow one)
- 🌀FIX: The Soulstone alert no longer shows while the spell is on cooldown
- ♾️Added the Soul Link alert. It only shows when you have a demon summoned
- ♾️Added an independent duration threshold for the following buffs:
  - Well Rested
  - Thorns (Druid)
  - Inner Fire (Priest)
- ♾️Shaman: Added Water Shield to the missing buff alerts
- Right-clicking to hide an alert now only hides the first alert, the next ones show one after another
- Water Breathing and Swim Speed elixirs are now only suggested while the player is swimming
- Cat's Eye elixirs (stealth detection) are no longer suggested as regular elixirs
- Noggenfogger Elixir is no longer suggested by the Missing buffs alerts

### Fixes
- FIX: Revenge, Overpower, Riposte, Counterattack and Mongoose Bite showed as available in the Priority Bar even though the spells did not meet their usability conditions
- FIX: Some disabled modules could block mouse clicks even when hidden
- FIX: Errors related to some tooltip reading conditions when leaving combat
- FIX: The tracking menu now opens on the minimap, even when the minimap has been moved
- FIX: Performance optimization when shapeshifting (Druid) and entering Stealth (Rogue), which could sometimes cause slowdowns
- ♾️Shaman: Water Shield / Lightning Shield charges now show correctly during the first fight after a UI reload
- Optimized the minimap tooltips, which could cause slowdowns when hovering repeatedly
- Support for Questie, which added dozens of fake entries to the Addon Compartment

## [v4.7.6](https://github.com/Aishuu87/AishCore/tree/v4.7.6) (2026-11-22)

### Well Fed Circle
- When the player eats and drinks at the same time, a second small circle shows the drink's duration

### Unit Frames
- The Glow now also shows on the player's and pet's Out-of-Combat Health Circles

### Camping HUD
- ♾️FIX: Sleeping Bag detection is now much more reliable (Blizzard added a "buff" for this specific condition)

### Tracked Auras
- ♾️Shaman: Added support for Strength of Earth Totem (Rank 4)
- A new technique finally shows whether the player is in range of their totems, **in combat** too. In instances, the distance to your totems still cannot always be known.
- ♾️Hunter: Added tracking for Summon Hawk (treated as a Totem)
- ♾️Warlock: Demonic Brand is now treated as a debuff, and its tracking should work properly
- ♾️Mage: Arcane Blast is now treated as a debuff, and its tracking should work properly

### Missing buffs
- Right-clicking to hide an alert now only hides the first alert, the next ones show one after another
- Water Breathing and Swim Speed elixirs are now only suggested while the player is swimming
- Cat's Eye elixirs (stealth detection) are no longer suggested as regular elixirs

### QoL
- Added sliders for the Graphics rendering options
- Added the Distant terrain, Distant buildings, Horizon distance, Shadow resolution, Water ripples and Sun shafts options

## [v4.7.5](https://github.com/Aishuu87/AishCore/tree/v4.7.5) (2026-11-18)

### Unit Frames
- FIX: The dispellable debuff glow should no longer show on neutral and enemy targets

### Fishing
- FIX: Missing buffs alerts also offered fishing gear that cannot be used at your current Fishing skill
- Added an option to set a shortcut key to cast your line and reel it in (Cast / reel in shortcut)
- The buff bubble now shows when you have usable lures in your bags, with a "+" inside
- Hovering the buff bubble shows every available and usable lure in your bags, including the one already applied, so you can refresh the buff

### 3D Animations
- Deleting a custom tag is now much easier: the cross on the right of the tag deletes it, after a confirmation message
- Right-clicking an asset in the library lets you add it to a new tag

## [v4.7.4](https://github.com/Aishuu87/AishCore/tree/v4.7.4) (2026-11-17)

### Central Circle
- ♾️Shaman: Added support for Water Shield (Charges)
- Hovering the mana text now shows the player's exact mana value

### Unit Frames
- Added a new option to show a glow when the player can dispel the debuff (Highlight dispellable debuffs)
- The level on the target, focus, target of target and Top Target health bars now uses the same colors as Platynator:
  - Gray: the target no longer grants experience
  - Green: the target is 3 to 8 levels below you
  - Yellow: -2 to +2
  - Orange: +3 and +4
  - Red: +5 and ??
- New options in the Health Bars (and Top Target) color the level, the name and the bar by difficulty (Difficulty color)
- New options in the Health Bars (and Top Target) color the level, the name and the bar by reaction: hostile, friendly, neutral (Reaction color)
- Reaction and difficulty colors can be customized

### Camping HUD
- ♾️FIX: Some cases where the Sleeping Bag HUD did not start (some villages)
- ♾️Added the Campfire Kit to the list of camping items
- ♾️FIX: Higher items that can replace lower ones (Tanning Rack > Camp Tent) now show their real names in the buff tooltips

### Dynamic Bars
- ♾️FIX: The Greater Healthstone was not recognized
- 🌀FIX: Better detection of Profession knowledge items (*thanks TheDooft!*)

### Priority Bar
- FIX: Victory Rush now stays grayed out in the Priority Bar until the Victorious buff is active (for good this time?)

### Fishing
- New "Fishing" page in the HUD category
- When a fishing pole is equipped, only the Well Rested (Sleeping Bag) alert is offered
- Fishing accessories are offered in the Missing buffs alerts. A dedicated column enables or disables specific lures
- An adjustable bubble shows the lure duration, and hovering it shows the lure's information
- The bubble also shows your Fishing skill and the total of the applied bonuses
- The bubble can float like a fishing bobber
- When you start moving, a round button re-equips the weapons you had before the fishing pole
- The "Double right-click: fish" option moved to the new Fishing section
- An option lowers music and ambience volumes while fishing. Volume returns to normal after an adjustable fade duration

### Auras to Track
- 🌀Rogue: Circle Bars shifted when using Shadow Dance

### Missing buffs
- ♾️Shaman: Added Water Shield to the missing buff alerts

### Fixes
- FIX: Performance optimization when shapeshifting (Druid) and entering Stealth (Rogue), which could sometimes cause slowdowns

## [v4.7.3](https://github.com/Aishuu87/AishCore/tree/v4.7.3) (2026-11-16)

### XP Bar
- Hover information now stays displayed a little longer after the cursor leaves

### Auras to Track
- Hunter: Aspects can now be tracked correctly
- A tracked aura without a duration now shows a full bar instead of an empty one
- Circle Bars now show at the same time as the Central Circle. Previously, they only showed in combat

### Taxi Mode
- An option switches the Elapsed time to remaining time (Show remaining time). The remaining time also adapts to early landings at stops when needed
- FIX: Group invites and the ready check window now stay visible in Taxi Mode

### Camping HUD
- Added tracking of the time needed to get the Well Rested buffs (Sleeping Bag)
- This tracking is shown as a green bar on the Camping HUD
- The Sleeping Bag bar can show at the same time as the time needed to gain the camp buffs
- Well Rested stacks show at the bottom of the diamond by default
- ♾️FIX: "Rives Claires" is now capitalized

### Dynamic Bars
- Added the other usable equipment to the former "Equipped trinkets" category, now "Usable equipment". Some armor pieces work the same way (helm, etc.)

### Missing buffs
- The Sleeping Bag alert no longer shows when your Sleeping Bag is on cooldown and you are not in a group (to borrow one)
- 🌀FIX: The Soulstone alert no longer shows while the spell is on cooldown
- ♾️Added the Soul Link alert. It only shows when you have a demon summoned
- ♾️Added an independent duration threshold for the following buffs:
  - Well Rested
  - Thorns (Druid)
  - Inner Fire (Priest)

### Fixes
- FIX: The tracking menu now opens on the minimap, even when the minimap has been moved

## [v4.7.2](https://github.com/Aishuu87/AishCore/tree/v4.7.2) (2026-11-15)

### XP Bar
- FIX: The Mail, Plate Mail, Parry, Dual Wield and Lockpicking skills could stay listed in the skills to buy even when the player already knew them

### Unit Frames
- Added a new customizable icon for units in PvP mode (PvP Mode)
- An option lets you swap the decorative shapes for the icon in PvP mode (Replace decorative shapes in PvP mode)

### Taxi Mode
- FIX: Pets shown in the party frames should now also hide during the flight

### Auras to Track
- Hovering the icons or bars of tracked auras shows them at 100% opacity (in all "Modes" this time)

### QoL
- Added an option to set the opacity of party and raid frames out of combat (Party and raid frames opacity)
- FIX: The buff bar did not show again on hover when its out-of-combat opacity was set to 0 (Player buffs zone opacity)

### Fixes
- FIX: Errors related to some tooltip reading conditions when leaving combat

## [v4.7.1](https://github.com/Aishuu87/AishCore/tree/v4.7.1) (2026-11-14)

### Unit Frames
- FIX: The Top Target resource bar was no longer working
- Added options to show the unit's Resource Bar
- Target Auras (Top Target) can now be moved by drag and drop (while the settings panel is open)
- The X and Y position sliders of Target Auras now accept much larger values

### Taxi Mode
- FIX: Early landings at later stops now work correctly
- Flight durations have been reworked and should be calculated more accurately. If a flight doesn't have the right duration the first time, the addon should "learn" it for the next trips

### Auras to Track
- Hovering the icons or bars of tracked auras shows them at 100% opacity
- Totem bars are now "pixel perfect" (all the same size, and display correctly even when very thin)
- Added an option to desaturate totems when they are out of range (Desaturate Out of Range). **Warning**, this feature unfortunately cannot work in combat (locked by the game)

### Missing buffs
- The Cozy Sleeping Bag alert now shows first, and even shows in rested areas when the "Ignore in rested areas" option is enabled

### Fixes
- FIX: Revenge, Overpower, Riposte, Counterattack and Mongoose Bite showed as available in the Priority Bar even though the spells did not meet their usability conditions
- FIX: Some disabled modules could block mouse clicks even when hidden

## [v4.7.0](https://github.com/Aishuu87/AishCore/tree/v4.7.0) (2026-11-13)

### General
- The /aishsetup command gives a bit more information in the chat
- ✨The search bar shows several suggestions as you type
- ✨Clicking a suggestion takes you to the exact section of the settings, and highlights the searched term

### Themed Colors
- ✨New! A "Stance Mode" option is now available for Warriors. It colors the interface based on your stance, rather than your character's specialization

### QoL
- ✨New! Added 2 checkboxes on the map: Quests to turn in and Quests in progress. These options show your quests on every map level, without having to track them, whatever the zoom level. Normally, your quests only show their pin at zoom level 3
- ✨New! Added a new option to show when new spell ranks are available (New spell ranks). Clicking the arrow icon automatically updates the lower rank on your action bars
- Blizzard no longer allows placing resource icons on the minimap
- Replacing the old feature that showed the icons on the gold dots, the icons now appear in the tooltips
- Added an option to hide the Totem Bar or reveal it on hover
- The Blizzard raid manager panel can now be hidden (still available on hover). (Extras > QoL > Interface)
- Bars 4, 5 and 9 can now behave like bars 1, 2 and 3 in "Show Bars" profiles. (Extras > Integration > EllesmereUI Action Bars)
- The pet bar can now behave like bars 1, 2 and 3 in "Show Bars" profiles. (Extras > Integration > EllesmereUI Action Bars)
- ✨New! When a profession recipe needs a crafted reagent, that reagent now has a small arrow (Craftable reagents). Hover it to see the reagents it needs. Right-click opens its recipe in the profession window

### Taxi Mode ✨New!
- Shows the flight duration
- Shows the departure name and its zone, the intermediate stops, and the destination and its zone
- Under each stop, the estimated arrival time
- Each stop can be clicked to land there (also works with later stops, not only the next one)
- The duration text only shows from 8 sec (to avoid overlapping texts)
- A small sound can be played when arriving at destination
- Also works on Midnight
- Added many color settings. Every element can use the Themed Colors
- Added a glow setting for the current position, with a pulse animation
- Flight durations have been adjusted and take the Frequent Flyer Heritage talent into account (20% faster flights)

### XP Bar
- Holding SHIFT, the XP Bar now shows the total XP granted by all the quests in your quest log
- The AishCore XP Bar now stays shown while talking to an NPC (on top of the DialogueUI skin)
- ♾️Shaman: Reincarnation no longer shows in the skills to train, even once unlocked
- ♾️FIX: Not all weapon skills were displayed
- Adjusted the textures and the level position of the XP Bar when it is aligned to the left or right edge
- FIX: The XP Bar info text was shown too low on new AishCore profiles
- FIX: The level in the XP Bar could stop showing in some conditions

### Central Circle
- The orbs now move so they are no longer covered by the Elite decoration when it is shown
- Orbs already placed at the bottom of the circle stay there
- Shaman: added the Secondary Resource text for Lightning Shield and Water Shield charges
- ✨New! Added a Mana Regen section
- This section tracks the 5-second rule (shows the 5 seconds needed after a spell before mana regeneration starts), and can also show the regeneration state (active or not)
- The 5-second rule can be shown with a simple bar, an arc, or with the decorative dots at the bottom of the circle
- 2 modes are available for the decorative dots: 2 steps or 4 steps
    - In 2 steps, 2 dots show at 2.5 s, then the 2 others at 5 s
    - In 4 steps, 1 dot shows every second
    - In both cases, when all the dots are shown, you are regenerating
- Active regeneration can be shown with a glow, or with a simple dot
- A Pulse animation can be enabled for the active regeneration glows
- ♾️Druid: Rage did not show in Bear Form
- ♾️Druid: Mana can be shown in the secondary resource circle in Bear or Cat Form
- ♾️Druid: the Central Circle now follows shapeshifts in combat (caster, cat, bear): rage, energy or mana
- ♾️Druid: combo points show in Cat Form

### Unit Frames
- Reaction colors (Hostile, Neutral, Friendly) can now be customized (General tab)
- Added an option to the Top Target to show health as a percentage rather than a value
- FIX: The option to show the level on the health bar was grayed out

### Out-of-Combat Circles
- ✨Added an out-of-combat health circle for the pet (Pet Health Circle), with its own settings

### Camping HUD
- Added the Cozy Sleeping Bag to the camp items
- Added the Pouch of Violet Dust to the camp items
- Camp items now show a cooldown swipe on their icon while on cooldown
- FIX: Food could wrongly show among the camp items
- FIX: The Camping HUD no longer shows when you are dead

### Cast Bars
- New "Hide Blizzard cast bar" option on the player bar, on by default. It hides the original Blizzard cast bar

### Dynamic Bars
- Dynamic bars hidden in combat now show on mouseover
- FIX: Locked chests no longer show in the Dynamic Bars as Openable items

### Menu Bar
- Added the Appearances option
- Added the Pet Journal option
- Added the Toy Box option
- Added the Group Finder option
- Added shortcuts on the Collections icon:
    - Shift + click: mounts
    - Ctrl + click: pets
    - Alt + click: Toy Box
    - Ctrl + Alt + click: Appearances
- Added the Equipment Manager option. Shortcuts let you switch from one set to another
- FIX: Equipment can now be changed in combat (weapon slots only)
- Shaman: Astral Recall shows on hover of the Hearthstone icon while holding SHIFT, and can be cast with a click
- Astral Recall also works on Midnight

### Missing buffs
- ✨The Elixirs alert now stays shown while other elixirs can still be used. A new option ("One elixir is enough") hides the alert as soon as at least one elixir is applied
- ✨After 15 sec, the alert reminds you that it can be hidden with a right-click
- New option to hide buff reminders in Travel Form or Ghost Wolf (Ignore in Travel Form / Ghost Wolf)
- ✨Added the Well Rested alert. It is suggested for refresh like a regular spell buff (controlled by the threshold)
- Talent Points and Heritage Points alerts are now suggested even in Ghost Wolf / Travel Form
- Battle Shout has been removed from the available alerts (not working for now)
- Consumables now have their own section
- Consumable alerts have a new option to only enable them in instances (raids / dungeons / BGs)
- FIX: Water Breathing elixirs are no longer treated as regular elixirs, and are only suggested while underwater
- ♾️FIX: Sharpening Stones are suggested again for Rogues who have unlocked their poison skills
- ♾️FIX: Talent Points and Heritage Points alerts now show even in rest areas
- ♾️Missing buffs alerts no longer show when a stronger buff is already applied (campfire, scroll, etc.)
- ♾️FIX: The Heritage Points alert could sometimes show for no reason
- ♾️Druid: Omen of Clarity is no longer part of the Missing buffs alerts
- FIX: Some Missing buffs alerts stayed shown in Battlegrounds

### Movement Buffs
- Added a customizable text for buffs with stacks

### Fixes
- ♾️Reversed fill direction of the pet and player health bars
- ♾️Addon Compartment settings
- ♾️Font settings for the level-up gains
- ♾️Slight offset of the Priority Bar, which was not perfectly aligned (1px, literally unplayable!)
- The slider values of elements being moved (in Unlock mode) now update during the move
- Mouse button keybinds shown on the Priority Bar and the Rotation Button Module now read "MX" rather than "Mouse Button X"
- FIX: The Priority Bar edit mode now closes when entering combat with the spellbook open
- ♾️The Rotation Button Module is now disabled on Forever
- ♾️FIX: blocked action error (SpellStopCasting) when opening AishCore from the WoW options
- ♾️Mulgore: Bloodhoof Village was not considered a safe zone, it now is
- ♾️FIX: The Platynator integration no longer worked (font change)
- ♾️Gamepad: fixed the SetPreferredGamepadInteractTarget error that forced gamepad players to reload the UI regularly. In gamepad mode:
    - the AFK Screen no longer closes windows nor hides the interface the same way
    - the Menu Bar and the "Bags full" alert open windows through the Blizzard buttons
- Simplified Chinese: the AishUI setup window and several other texts showed squares. They now use a font that has the Chinese characters
- FIX: Quest icons on the map no longer disappear when clicked
- Added an "Unlock" button in the Well Fed Circle preview
- The Well Fed Circle shows a preview when its settings page is open
- FIX: The Well Fed Circle can be moved again
- FIX: The Cooldown Manager notification could stay shown even after a UI reload and/or after clicking "Don't ask for this spec"
- ♾️FIX: 3D animations appeared very dark in instances
- FIX: Creating and editing Tags in the Model Library showed the windows in the background
- ♾️FIX: Many auras were not tracked in combat
- FIX: The aura list could contain unrelated spells in the Totems section
- ♾️FIX: Debuffs could no longer be tracked correctly (especially those from spells without a cooldown, such as Immolate or Corruption)
- ♾️FIX: Debuff tracking could sometimes fail to show on pull in the Circle Bars and Free Bars
- ♾️FIX: Potential errors in debuff tracking (not sure, hard to test)

## [v4.6.16](https://github.com/Aishuu87/AishCore/tree/v4.6.16) (2026-11-11)

### QoL
- Added 2 checkboxes on the map: Quests to turn in and Quests in progress. These options show your quests on every map level, without having to track them, whatever the zoom level. Normally, your quests only show their pin at zoom level 3.

### Taxi Mode
- The duration text only shows from 8 sec (to avoid overlapping texts)
- A small sound can be played when arriving at destination (Arrival sound)

### Menu Bar
- Shaman: Astral Recall shows on hover of the Hearthstone icon while holding SHIFT, and can be cast with a click

### Central Circle
- Shaman: added the Secondary Resource text for Lightning Shield and Water Shield charges
- Added a Mana Regen section
- This section tracks the 5-second rule (shows the 5 seconds needed after a spell before mana regeneration starts), and can also show the regeneration state (active or not)
- The 5-second rule can be shown with a simple bar, an arc, or with the decorative dots at the bottom of the circle
- 2 modes are available for the decorative dots: 2 steps or 4 steps
    - In 2 steps, 2 dots show at 2.5 s, then the 2 others at 5 s
    - In 4 steps, 1 dot shows every second
    - In both cases, when all the dots are shown, you are regenerating
- Active regeneration can be shown with a glow (Text backdrop glow), or with a simple dot (Regen indicator)
- A Pulse animation can be enabled for the active regeneration glows

### Camping HUD
- Added the Cozy Sleeping Bag to the camp items
- Camp items now show a cooldown swipe on their icon while on cooldown

### Missing buffs
- Added the Well Rested alert. It is suggested for refresh like a regular spell buff (controlled by the threshold)
- Talent Points and Heritage Points alerts are now suggested even in Ghost Wolf / Travel Form
- Battle Shout has been removed from the available alerts (not working)
- Consumables now have their own column (Consumables)
- Consumable alerts can be limited to instances (raids / dungeons / BGs) (Only in instances)

### Fixes
- ♾️FIX: Omen of Clarity is no longer part of the Missing buffs alerts
- FIX: The option to show the level on the health bar was grayed out
- ♾️Druid: Omen of Clarity has been removed from the Missing buffs alerts
- ♾️FIX: Potential errors in debuff tracking (not sure, hard to test)

## [v4.6.15](https://github.com/Aishuu87/AishCore/tree/v4.6.15) (2026-11-10)

### Fixes
- ♾️FIX: Debuffs could no longer be tracked correctly (especially those from spells without a cooldown, such as Immolate or Corruption)
- ♾️FIX: Debuff tracking could sometimes fail to show on pull in the Circle Bars and Free Bars

## [v4.6.14](https://github.com/Aishuu87/AishCore/tree/v4.6.14) (2026-11-10)

### Taxi Mode
- Shows the flight duration
- Shows the departure name and its zone, the intermediate stops, and the destination and its zone
- Under each stop, the estimated arrival time
- Each stop can be clicked to land there (also works with later stops, not only the next one)

### XP Bar
- Holding SHIFT, the XP Bar now shows the total XP granted by all the quests in your quest log
- The AishCore XP Bar now stays shown while talking to an NPC

### Missing buffs
- New option to hide buff reminders in Travel Form or Ghost Wolf (Ignore in Travel Form / Ghost Wolf)

### Fixes
- FIX: Locked chests no longer show in the Dynamic Bars as Openable items
- ♾️FIX: 3D animations appeared very dark in instances
- ♾️FIX: Many auras were not tracked in combat
- FIX: The aura list could contain unrelated spells in the Totems section

## [v4.6.13](https://github.com/Aishuu87/AishCore/tree/v4.6.13) (2026-11-08)

### Taxi Mode
- Added the Taxi Mode (flight timer). This is a beta version, enable it at your own risk!

### Fixes
- FIX: The level in the XP Bar could stop showing in some conditions
- FIX: Some Missing Buffs alerts could still be suggested while a stronger buff was applied
- FIX: The Camping HUD no longer shows when you are dead
- FIX: Creating and editing Tags in the Model Library showed the windows in the background
- FIX: The Cooldown Manager notification could stay shown even after a UI reload and/or after clicking "Don't ask for this spec"

## [v4.6.12](https://github.com/Aishuu87/AishCore/tree/v4.6.12) (2026-11-08)

### Central Circle
- The orbs (combo points, essence, chi, etc.) now move so they are no longer covered by the Elite Dragons when they are shown
- Orbs already placed at the bottom of the circle stay there

### Fixes
- FIX: The level in the XP Bar could stop showing in some conditions

## [v4.6.11](https://github.com/Aishuu87/AishCore/tree/v4.6.11) (2026-11-07)

### QoL
- Blizzard no longer allows placing resource icons on the minimap. To make up for it, the icons are still shown, but you now have to hover the gold dots on the minimap yourself
- Replacing the old feature that showed the icons on the gold dots, the icons now appear in the tooltips
- The Blizzard raid manager panel can now be hidden (still available on hover). (Extras > QoL > Interface)

### EllesmereUI Action Bars
- Bars 4, 5 and 9 can now behave like bars 1, 2 and 3 in "Show Bars" profiles. (Extras > Integration > EllesmereUI Action Bars)
- The pet bar can now behave like bars 1, 2 and 3 in "Show Bars" profiles. (Extras > Integration > EllesmereUI Action Bars)

### Fixes
- FIX: Errors when entering dungeons (some of them at least)

## [v4.6.10](https://github.com/Aishuu87/AishCore/tree/v4.6.10) (2026-11-07)

### Camping HUD
- Added the Pouch of Violet Dust to the camping items

### Fixes
- FIX: The XP Bar info text was shown too low on new AishCore profiles
- FIX: The Priority Bar edit mode now closes when entering combat with the spellbook open

## [v4.6.9](https://github.com/Aishuu87/AishCore/tree/v4.6.9) (2026-11-07)

### QoL
- Added a new option to show when new spell ranks are available (New spell ranks). Clicking the arrow icon automatically updates the lower rank on your action bars

### Fixes
- Added an "Unlock" button in the Well Fed Circle preview
- The Well Fed Circle shows a preview when its settings page is open
- FIX: The Well Fed Circle can be moved again

## [v4.6.8](https://github.com/Aishuu87/AishCore/tree/v4.6.8) (2026-11-06)

### Fixes
- Missing buffs: the alert now hides once the buff or elixir is applied (it stayed shown when bags were nearly full)

## [v4.6.7](https://github.com/Aishuu87/AishCore/tree/v4.6.7) (2026-11-06)

### Dynamic Bars
- Dynamic bars hidden in combat now show on mouseover

### Menu Bar
- Added the Appearances option
- Added the Pet Journal option
- Added the Toy Box option
- Added the Group Finder option
- Added shortcuts on the Collections icon:
  - Shift + click: mounts
  - Ctrl + click: pets
  - Alt + click: Toy Box
  - Ctrl + Alt + click: Appearances
- Added the Equipment Manager option. Shortcuts let you switch from one set to another

### Missing buffs
- The Elixirs alert now stays shown while other elixirs can still be used. A new option, "One elixir is enough", hides the alert as soon as at least one elixir is applied

### Fixes
- [Forever] Missing buffs: the missing Elixir alert no longer shows when a stronger buff is already active

## [v4.6.6](https://github.com/Aishuu87/AishCore/tree/v4.6.6) (2026-11-06)

### Fixes
- Gamepad: the wider merchant window is now disabled in gamepad mode (it caused the SetPreferredGamepadInteractTarget blocked action error)
- [Forever] Resource Circle: leaving and re-entering a Druid form during combat now updates the circle and the mana text

## [v4.6.5](https://github.com/Aishuu87/AishCore/tree/v4.6.5) (2026-11-06)

### Cast Bars
- Added a "Hide Blizzard cast bar" option (player bar, on by default)

### Missing buffs
- Added a "One elixir is enough" option

### Fixes
- Gamepad: fixed the blocked action error (SetPreferredGamepadInteractTarget) that forced reloads
- Simplified Chinese: the AishUI setup window and several texts showed squares instead of characters
- [Forever] Resource Circle: shapeshifting in combat now updates the resource (rage / energy / mana)
- [Forever] Resource Circle: Cat Form now shows combo points

## [v4.6.4](https://github.com/Aishuu87/AishCore/tree/v4.6.4) (2026-11-05)

### Resource Circle
- [Druid] Added an option to show your mana as the secondary resource text in Cat / Bear Form

### Missing buffs
- After 15 s, a hint reminds you that right-click hides the alert

### Fixes
- [Forever] Missing buffs: no longer suggests a buff the server would refuse because a more powerful spell is already active (scroll, campfire bonus...)
- [Forever] Resource Circle: Bear / Cat Form showed mana instead of rage / energy

## [v4.6.3](https://github.com/Aishuu87/AishCore/tree/v4.6.3) (2026-11-05)

### Movement Buffs
- Added a customizable Stack text for buffs with stacks

### QoL
- Added an option to hide the Totem Bar or reveal it on hover

### Fixes
- [Forever] The Rotation Button Module is now disabled
- [Forever] FIX: blocked action error (SpellStopCasting) when opening AishCore from the WoW options
- [Forever] Mulgore: Bloodhoof Village was not considered a safe zone
- [Forever] FIX: the Platynator integration no longer worked (font change)
- [Forever] FIX: not all weapon skills were displayed

## [v4.6.2](https://github.com/Aishuu87/AishCore/tree/v4.6.2) (2026-11-05)

- Rotation Button Module and Priority Bar: mouse button keybinds now use a short form (Ctrl + Mouse Button 4 shows CM4)
- [Forever] The Rotation Button Module is disabled
- FIX: blocked action error (SpellStopCasting) when opening AishCore from the WoW options

## [v4.6](https://github.com/Aishuu87/AishCore/tree/v4.6) (2026-11-04)

### Settings panel
- New button to enable/disable each module, right next to the page title
- When a module is disabled, the rest of its page is inactive and grayed out
- The Modules page can now enable/disable QoL settings
- Profiles can now export/import/copy the features recently added to AishCore, and they are organized the same way as the Modules page
- Improved sliders: easier to handle, in your current spec's theme color, and better aligned with the other settings
- Slider min/max values are only shown while you use the slider
- While the settings panel is minimized, elements are no longer interactive, so you can better see how they behave outside the settings
- Many changes to page structures: settings elements have more consistent sizes, are grouped by feature, and were renamed to make more sense

### General
- Added Simplified Chinese localization (zhCN)

### [Forever] Camping HUD
- New Camping module
- A diamond appears when you are near a campfire
- Left-clicking the diamond makes you sit down
- Right-clicking unpacks your camp gear and shows shortcuts for the 5 professions and up to 6 camp objects ready to be added to the site
- Quickly hovering the objects placed around the fire "scans" the buffs they will grant after 1 minute spent sitting
- Buffs are shown above the diamond (up to 10), and hovering their icons shows their details
- A loading bar fills around the diamond. Once full (1 minute), a summary of the buffs you earned is shown above the diamond

### Missing buffs
- Missing buff alerts are no longer offered in safe zones, like villages or small towns. If the village is hostile to your faction, the alerts are still shown
- Missing buff alerts now show the quality of the suggested consumables
- Missing buff alerts can be hidden with a right-click until the next zone or condition refresh
- New options to separate the missing aura alerts for Paladins (some players don't want the Crusader Aura alerts, for example)
- Added Elixir reminders to Missing buffs
- [Forever] Missing buff alerts for poisons now work correctly
- [Forever] New threshold for how long before expiring you are reminded to refresh your poisons
- [Forever] New alert with a threshold, warning you when your poison stock is about to run out
- When several consumable alert icons are shown, each icon gets the same animation set in 3D Animations
- Food buff animations are centered when several consumables are offered to click
- Missing buff alerts no longer remind you to reapply consumable buffs early: they wait until their enhancements have fully expired
- Hunter: the alert now correctly offers "REVIVE PET" when the pet is dead, including after an interrupted resurrection or the player's death
- Hunter: the pet alert can be clicked in combat (Revive and Call)
- Warlock: the pet alert can be clicked in combat, with a choice of demon

### Unit Frames
- The Unit Frames page has been completely rebuilt:
  - A preview box lets you see the bar
  - Each bar has its own settings
  - Right-clicking an element directly opens its settings section
  - Previews of the Central Circle, Priority Bar and Cast Bars (target and player) can be toggled
- New Layout option with 3 choices:
  - Free: position the bar independently
  - Parenting: link its position to another bar. Moving one moves the other, as a single group
  - Symmetry: link bars together and move them symmetrically, with the mirror axis at the center of the screen
- New settings for:
  - Bar background color
  - HP frame: shape (round, diamond, square), color, position, anchor
  - Decorative Shapes: shape (round, diamond, square, chevrons, and combinations of several), anchor (left/right/both sides), quantity
  - The player name can be "Always shown"
- New shadow option under the unit name, with adjustable size and opacity
- New Fill direction option (left to right, right to left, top to bottom, bottom to top)
- New Box width setting, to set a maximum displayed length for the unit name

### Cast Bars
- The Cast Bar: Player and Cast Bar: Target modules are now grouped in the same "Cast Bars" category
- This new page has a preview, and a selector switches between the settings of each bar
- Added Cast Bar: Focus
- New anchor and position options for the spell name and the cast time
- Right-clicking an element goes directly to its section
- The preview now cycles through 3 spells to show the different colors and channel displays: Fireball / Frostbolt / Drain Life
- Cast bars are now delayed when you get hit (pushback)
- New options to show and adjust the spell icon on cast bars (player and target)

### XP Bar
- Reorganized the XP Bar settings page
- Many new XP Bar settings (size, orientation, layout, etc.)
- New Rested XP display

### Priority Bar
- New Preview section at the top of the page
  - Clicking a slot lists all the spells assigned to it, and lets you add a new spell (green "+")
  - Drag and drop a spell to move it to another slot, or to change its priority within the slot
  - Dragging a spell outside a slot removes it from the Priority Bar
  - Right-clicking a spell shows 3 options: change the glow color (left), remove the spell (right), set the spell as "Stealth" (top, Rogues and Druids only)
- New option to set a spell as "Stealth"
- A spell set as "Stealth" is only shown while stealthed. A small purple marker in the top left corner of the icon flags it

### Stealth Mode
- New Visibility options for the player health, target health, Central Circle and Priority Bar while in Stealth Mode
- Example configuration:
  - The player health bar shows as soon as you are outside a rest area/village
  - The target health bar always shows when you are stealthed (and have a target)
  - The Central Circle shows when you are in a group, in an instance, in a PvP zone or any other contested zone
  - The Priority Bar shows as soon as your target can be attacked

### Central Circle
- New display for the options and settings of the 2 circles
- Right-clicking an element of the circles opens its settings
- New option to flip the Elite Dragon

### Out-of-Combat Circles
- New display for the options and settings of the 2 circles
- Left-clicking one of the circles opens its settings
- Right-clicking an element of a circle opens its settings
- The Well Fed Circle now has its own dedicated section, with a preview built into the page

### Cooldowns Appearance
- The "Essential CDs" and "Utility CDs" modules are now grouped in this new category
- Reworked settings page with a preview of the CDs
- Right-clicking an element goes directly to its section

### Addon Compartment
- New customizable Addon Compartment
- Many settings to change the size, the icon layout (list, grid) and the minimap anchor
- An addon list lets you exclude some addons or mark them as favorites
- The Favorites list can then be set up independently from the main list

### QoL
- New option: double right-click to cast your fishing rod ([Forever]), or Ctrl + double right-click on Retail
- New options to change the font of Baganator sections and categories (Extras > Integration)

### Menu Bar
- The Hearthstone button now shows your Hearthstone's destination
- The Hearthstone button shows the remaining cooldown when your Hearthstone is not available

### Fixes
- Added an AishCore logo in the Addon list
- FIX: Thunder Focus Tea was not tracked correctly
- FIX: Tigereye Brew removed from buff tracking (the aura is a passive and its bar stayed on screen permanently)
- FIX: Some feasts were not covered by the Well Fed Circle (Harandar Celebration, Royal Roast, etc.)
- FIX: When disabled, the player cast bar could still show up on an interrupted cast
- FIX: When disabled, unit frames could still get in the way of clicks as if they were still interactive
- FIX: The cast bar now correctly shows the delay when you get hit while casting
- FIX: The sharpening stone alert only shows if you have a bladed weapon equipped
- FIX: The clock text could appear offset on the Menu Bar
- FIX: The Top Target HP text could have the wrong font when the character loaded
- FIX: The EllesmereUI profile and module setup runs correctly again after a new AishUI installation
- [Forever] FIX: Sharpening stones were not offered to Rogues. They are now, until they learn Poisons
- [Forever] FIX: Tin veins did not show their icon on the minimap
- [Forever] FIX: Added Form of the Moonstalker to the effects that trigger Stealth Mode
- [Forever] FIX: Retribution Aura is now offered in Missing buffs on Forever
- FIX: Lua error when the Location module was disabled
- FIX: The buyback icon could show on top of the repair icons
- FIX: Buyback pages did not show sold items
- FIX: The customizable Priority Bar no longer shows when opening the spellbook in combat
- FIX: Some spells could not be dragged from the spellbook to the Priority Bar (Apex talent in particular)
- FIX: The Priority Bar could stay interactive even when hidden
- FIX: Combo points around the out-of-combat circle were displayed erratically
- FIX: Some conditions when leaving stealth could cause a position bug on the player health bar

## [v4.5.1](https://github.com/Aishuu87/AishCore/tree/v4.5.1) (2026-10-18)

- [Forever] FIX: Lua error from MemTrace.lua ("attempt to index a secret string value")

## [v4.5](https://github.com/Aishuu87/AishCore/tree/v4.5) (2026-10-18)

- New general optimization pass on the addon, about 30-35% faster

### Settings panel
- Subtle textured backgrounds in the settings panel, with a parchment-style border
- New Minimize button: clicking it collapses the panel
- New icons flagging every new category, and every new section inside another module
- The new feature icons can be hidden or shown by clicking the text to the right of the logo
  - New features cover the last 2 major patches (the current version and the one before it). Minor patches (e.g. 4.2.2) are not counted
  - New features stop being new after a month. "Hide new features" is then turned on automatically
  - Clicking "Show new features" brings back the new features of the last 2 versions at any time
- Scrolling in a window now moves smoothly instead of abruptly jumping up or down
- Clicking a page title expands/collapses all its sections at once
- Double-clicking a section expands/collapses all the other sections at once too

### Central Circle
- [Forever] Dual-wield support for the auto-attack Swing Timer
- [Forever] New option to track ranged auto-attacks only
- [Forever] New option to ignore the off-hand and track only the main-hand weapon when dual-wielding
- [Forever] In "Bar" mode, Left/Right fills create a second bar, while Mirror fills send the main hand and off-hand to either side of a single bar
- New option to show a dragon decoration (Elite Dragons) when the target is elite, rare, rare elite or a world boss

### XP Bar
- The "Next Level" info now uses the XP Bar colors
- Holding SHIFT also shows your active quests and the XP they give (Retail only)
- On Retail, the next level shows the next 6 unlockable spells, with their level
- [Forever] New abilities show a "+" icon, while upgrades of abilities you already know show a "^" chevron
- [Forever] Polearms training at level 20 added for the relevant classes
- [Forever] Shows the city where you can find the Weapon Masters to learn your weapon skills
- New Level Up notification:
  - It shows your stat gains
  - It shows the newly unlocked abilities
  - Its display can be adjusted in the AishCore options
  - An option waits for the end of combat before showing it

### Unit Frames
- New, more complete visibility system
  - The "Options per role" option sets different conditions depending on the spec you play
  - New visibility conditions: "Friendly target / Attackable target", "In a group", "In an instance"
  - When "Always" is checked, only "Hide when mounted" / "Hide in rest areas" can still decide whether the health bars are shown
  - This visibility system will be adapted to other modules in a future update

### Missing buffs
- New "General" category:
  - If you carry sharpening stones or oils, an alert offers to apply one to your weapon
  - If you carry food that gives a buff, an alert offers to eat it
  - If you carry flasks, an alert can also be shown
- New "Talent Points & Heritage" category: when you have points to spend, clicking the alert opens the matching panel
- New "Bags Full" alert, warning when your bags are full or almost full. A threshold sets when it shows up
- New "Find Herbs/Minerals" alert when your character has the profession but no gathering tracking active
- Sections and alerts reorganized
- Crusader Aura is suggested while mounted, even with "Ignore while mounted" on
- In combat with no aura, or with Crusader Aura, Concentration Aura and Devotion Aura are suggested (clicks are disabled in combat: you can't just click their icon)

### Movement Buffs
- This new module shows your movement and speed buffs as simple bars
- It can be shown independently from the regular "Auras to Track"
- [Forever] The Tauren racial "Plainsrunning" is supported too

### Dynamic Bars
- [Forever] FIX: sharpening stones were not detected correctly
- New whitelist to add specific items that escaped the Dynamic Bars detection or don't fit any category
- New "Teleports" category
- New "Scrolls" category
- New "Gadgets" category

### QoL
- New checkbox to easily turn on quest auto turn-in
- New option to hide the red error messages in the middle of the screen (Not enough mana, You can't do that yet, etc.)
- New option to reveal the fog of war (undiscovered areas) on your map
- New option to set a target as your focus with Ctrl + click

### 3D Animations
- New "Random" option that plays one of the listed FX at random when the spell / aura triggers

### Fixes & Misc
- Many auras reclassified into their proper Buff/Debuff/Totem category
- Scrollbar added to dropdown menus (fonts, textures, etc.)
- New options to set the Cast Bar text color
- Drinks are now supported by the Well Fed Circle
- Herb and ore icons on the minimap optimized: the feature no longer uses any performance when neither tracking is active
- [Forever] The Menu Bar did not open the First Aid page correctly with Ctrl+Alt+click on the Professions icon
- Previews in menus now use a background image
- Element placement is now pixel perfect, and small objects render much sharper
- [Forever] The Outlaw spec has been renamed "Combat"
- [Forever] Fire and Frost specs correctly show mana in the Central Circle
- [Forever] Removed the Warrior "Ignore Pain" secondary resource circle, which doesn't exist in this version of the game
- FIX: secondary professions are named correctly in the tooltip of the Menu Bar Professions button
- FIX: heal prediction no longer worked with the new fill types of the Out-of-Combat Health Circle
- FIX: heal prediction was not shown in the Out-of-Combat Health Circle with a radial fill
- [Forever] FIX: the Cast Bar correctly shows "Opening" instead of "Opening - No text"
- FIX: custom textures (SharedMedia_MyMedia) were not picked up
- FIX: the bandage cooldown keeps showing correctly when entering combat

## [v4.4.2](https://github.com/Aishuu87/AishCore/tree/v4.4.2) (2026-10-14)

- Full patch notes are now published with each release (4.4 notes included below)

## [v4.4.1](https://github.com/Aishuu87/AishCore/tree/v4.4.1) (2026-10-14)

- Updated for WoW 12.1.5 (Interface 120105)

## [v4.4](https://github.com/Aishuu87/AishCore/tree/v4.4) (2026-10-14)

### Modules
- On the Modules page, every AishCore element reveals its position and hitbox.
- Hovering an element shows its name at its top left corner
- Right-clicking an element now opens its own settings section (not just the module page)
- Hovering an element's name in the Modules window highlights it on screen
- The Location and AFK Screen modules are now in the EXTRAS section

### Central Circle
- New rendering engine for the resource arc: slightly lighter (barely noticeable, but still), and above all much smoother and fluid when values change!
- Secondary resource arcs get the same improvement, and some buffs can finally be shown as radial (Mana Tea, Consecration, Ironfur and more).
- The Central Circle is now animated while the settings panel is open
- External orbs too
- Runes are no exception, and now recharge radially.
- Arc settings renamed to be easier to understand.
- Arc settings are much finer and 1000 times more precise (literally)
- The secondary resource arc gets all the new settings too
- FIX: some secondary resource circles were not previewed while the settings panel was open
- New color settings for the Central Circle (background, main text and resource arc)
- [Forever] New secondary resource text for Hunter ammunition
  - "Normal / Warning / Critical" thresholds let you set several quantity levels, each with its own color
  - Low thresholds cannot go above high thresholds, and vice versa
  - If the Normal and Critical thresholds are equal, the Warning threshold is ignored
- [Forever] New auto-attack swing timer
  - Shown as a simple bar or as an arc
  - Both are configured separately (color, position, size, fill direction, etc.)
  - Melee and ranged attacks are both supported

### Out-of-Combat Circles
- Settings panels reorganized
- Several fill modes for each circle
- Both circles get the same radial improvements as the Central Circle
- Unit frames now hide while you edit the Out-of-Combat Circles settings
- The Out-of-Combat Circles are now animated

### Well Fed Circle
- New section in Out-of-Combat Circles > Well Fed Circle
- A fully configurable circle shows up while you eat or drink
- If the food can give a buff, the circle changes color and an animation tells you when Well Fed is applied
- The bonus stats given by the buff can be shown right next to the buff icon

### Priority Bar
- New feature that also highlights procs and important buffs on your spells. Handy for tanks and healers who have no real "rotation"
- These highlights can be styled separately from the rotation assistant ones
- An option enables these highlights only in Healer and Tank specs
- [Forever] Unlearned spells are no longer shown in the Priority Bar, but can still be configured

### XP Bar
- Hovering your level shows what the next level brings: health, resource, stats, and the new abilities from your class trainer.
- Hold SHIFT while hovering your level to see the XP from quests ready to turn in
- [Forever] Hold ALT while hovering your level to see the abilities you can train (unlocked but not learned)
- [Forever] Abilities to train and upcoming abilities also include Pet (Hunter) and Demon (Warlock) abilities
- [Forever] All upcoming abilities and their cost up to level 60 are now known by the addon.
- Stat gains can't be known in advance: we need data from a full level 1 to 60 journey for each class. If you'd like to help gather it and improve the addon, contact Aishuu on Discord!

### Stealth Mode
- New optional setting in Themed Colors for Rogues and Druids: when checked, a new color scheme applies while the player is stealthed.
- New "Stealth Mode" module in the EXTRAS section. It sets up a vignette that darkens the screen while you blend into the shadows. It should adapt to ultra wide resolutions, but I have no way to test it!

### Themed Colors
- Slight changes to pet health bar colors (Hunter and Warlock)
- 2 new "Conditions: Stealth" color sets for Druid and Rogue

### Unit Frames
- New settings to change the health bar colors (background and fill)
- Second texture selector for the background (it only applied to the bar foreground before)
- New option to show the target's level
- Just like the Top Target bar, the target level changes color with its difficulty
- New option to show the player's first and last name when hovering their bar
- Smooth show / hide animation for the player cast bar
- 3 new spark settings (the tip of the cast bar): texture (line, dot, spark, star), color and size

### [Forever] Pet Happiness
- New pet happiness indicator. It turns Green, Yellow or Red when the pet is Happy, Content or Unhappy
- New alert (can be turned off) when your pet is Unhappy (in the Missing buffs module)
- Hovering the pet frame reveals its level and loyalty rank

### Menu Bar
- New "Menu Bar" module (EXTRAS).
- This Menu Bar is fully customizable.
- Add, reorder and remove shortcuts right in the AishCore editor
- Some shortcuts like Professions, Talents or Volume have extra features with click + key combinations.
- For example, the Professions shortcut:
  - Left click: professions window, as before.
  - Shift + click: profession 1.
  - Ctrl + click: profession 2.
  - Alt + click: Cooking.
  - Shift + Ctrl + click: Fishing.
  - Ctrl + Alt + click: Archaeology.
- Colors can follow the Themed Colors of your specialization.

### QOL
- New option to open the tracking menu by right-clicking the minimap
- New option to show herb and ore icons instead of the usual gold dot

### Misc & Fixes
- The AishCore / AishUI logo is 30% bigger (no, you're not crazy)
- [Forever] The family name is now shown on the AFK Screen
- [Forever] FIX: the "Summon pet" alert could show even though no pet had been tamed
- [Forever] FIX: orb animations could fail to show when leaving Stealth
- FIX: the XP Bar level badge could stay stuck on the previous level.
- FIX: cinematics during character creation made both AishCore reload alerts show up at once
- FIX: the click tolerance zone on unit frames is now disabled in some cases to avoid getting stuck: Vehicle, Pet Battle, Possession, Override bar (mini games, etc.)
- FIX: the Rogue Subtlety spec was wrongly named in French
- FIX: "Logos" 3D animation combos could not be right-clicked to copy / paste animations
- FIX: the XP bar texture was slightly enlarged to fill the full screen width
- FIX: opening a dropdown (e.g. font selection) near a window edge no longer cuts the menu
- FIX: aura tracking in Icon List mode now displays correctly with the "Dual icon" layout
- FIX: Icon List icons are no longer stretched
- FIX: aura tracking bars used the base class color, ignoring Themed Colors
- FIX: some buff tracking icon texts could cause missing font errors
- New Glow settings for every aura tracking display "Mode", to customize each mode separately.
- The bar previews in the Dynamic Bars section stay pinned at the top of the window, so you can easily see your changes
