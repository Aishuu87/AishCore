# AishCore

## [v4.9.1](https://github.com/Aishuu87/AishCore/tree/v4.9.1) (2026-12-15)

### Tooltips
- Some fields didn't follow the client language and now adapt correctly.
- AishCore tooltips now show correctly for quest rewards (screen handled by DialogueUI).
- AishCore tooltips also show a 3D model preview of quest rewards.
- The /att command, which gave quick access to the tooltip edit mode, has been disabled.
- The "Auction House value (addons)" field now supports the values found by TradeSkillMaster, MakeSpace and Auctioneer.
- FIX: Profession specialization requirements were not shown (e.g. Elemental Leatherworking, Tribal, etc.).

### Chat
- FIX?: The chat should no longer visually cut off the last line.

### Aura Tracking
- ♾️The Weakened Soul debuff is now correctly sorted among debuffs, and its tracking works correctly. It only works for shields applied by the player.

## [v4.9](https://github.com/Aishuu87/AishCore/tree/v4.9) (2026-12-11)

### General
- A new alert shows when addons conflict with AishCore and offers to disable them.
- Custom cursors now show when a right-click performs an action, such as showing the recipes linked to crafting items, hiding buff alerts or setting up AishCore modules.
- The "Right-click: hide" and "Right-click: Settings" mentions have been removed.
- A cross now clears the text of the search bar.
- New Interface section: Chat, Health Bars, Cast Bars, AFK Screen, Taxi Mode. "Unit Frames" is gone.
- The addon now warns you in the chat when a new update is available on CurseForge/WoWUp.

### Tooltips
- New Tooltips page: appearance (background, border in the item quality or class color, fonts), position at the cursor, and hiding by tooltip type or in combat.
- New Tooltip Designer (/aishtooltip) to fully redesign item, spell and aura, unit and collection (mounts, toys, pets) tooltips:
  - reorder the fields, hide them, or place them in the header, body or footer;
  - set up each field separately (font, size, color, alignment, bullets, separators, columns);
  - live preview.
- Dedicated layout for recipes, with the crafted item and the list of reagents with their icons.
- Added information:
  - players: item level, specialization, Mythic+ rating, the target's mount with its rarity;
  - items: auction value;
  - spell and item IDs.
- The Alt key shows the original Blizzard tooltip.

### Priority Bar
- ♾️New option: Glow when ready
  - Right-click a spell in the bar preview to enable it.
  - A glow shows when the spell is available (off cooldown, enough resource, in range, and a charge available).
  - When several spells share the same slot of the bar, a glowing spell that becomes active moves to the front.
  - These changes emulate a primitive version of the Retail Priority Bar. On Forever, there are no procs or in-game rotation to rely on.
- ♾️Shaman: Fire Nova is greyed out if no fire totem is placed.
- ♾️Shaman: The "Glow when ready" option on Lightning Bolt only shows it when the player has 5 Maelstrom Weapon stacks (instant cast).
- 🌀Rogue: Shuriken Storm is now correctly suggested in the rotation while stealthed (and during Shadow Dance).

### Action Bars
- Page changes are now blocked and can no longer happen by accident.
- FIX: The green glows of equipped items didn't have the right size.
- FIX: Some textures were larger than the icon itself (trinket activation, highlight while assigning keybindings, new spell, etc.).
- FIX: Some texts could stay white even with the Themed Colors option enabled.
- FIX: The new paging could make the Priority Bar keybindings jump in some cases.
- FIX: Bar 1 now correctly switches to Prowl for Druids in Cat Form.
- New option: Flyout direction, to unfold some buttons in any direction instead of upward.
- FIX: Upward flyouts no longer showed if their direction had been changed before.
- New Paging section. It lets a bar switch to another one while CTRL, ALT or SHIFT is held. The switching bar keeps its keybindings, so the bar's keybindings + CTRL/ALT/SHIFT cast the spells of the switched bar.
- FIX: Auto attacks no longer have an unsightly white veil in their flashing animation.

### Chat
- New Chat module.
- Full reskin of the Blizzard chat: panel background or diffuse shadow behind each line, fonts, channel colors…
- Animations when messages arrive (smooth scrolling, lines appearing) and lines fading out over time, reappearing on hover.
- Timestamps in a column on the left of the chat.
- Vertical tabs with icons, tabs shown only on hover, glowing alert for new messages and whispers.
- Cleaned-up messages:
  - shortened channel names;
  - simplified loot, XP gains and zone changes;
  - clickable URLs.
- Player level and guild note shown after their name.
- Customizable input box (position at the top or bottom, background, border, cursor, fade).
- Message history kept from one session to the next, input history with the up / down arrows, and a chat copy window.
- Automatic tabs:
  - New tabs are created for each private conversation.
  - In these tabs, the channel is chosen automatically and the message is sent to the right person.
  - A Group tab can be created to gather all party, raid or instance (Retail) messages, without loot or other channel messages.
  - The input box "remembers" the channel used in each tab. For example, write in raid in the Raid tab, and in /s in the General tab.
- The chat copy popout now shows on top of all the other interface windows.
- FIX: Many small bugs in instances.
- FIX: The chat could sometimes be duplicated with the "Smooth scrolling" option.
- FIX: The timestamp could sometimes overflow the chat frame.
- FIX: The last chat lines could sometimes be shown cut off.
- FIX: Experience gains could be shown twice.
- New option to hide the "Changed Channel [3]" notifications.
- New option "Player level after the name" to show the player's level. It only shows when known (seen in a group, in the guild or in the friends list).
- New option "Guild note after the name" to show the guild note in parentheses when it is known.
- New background variant: "Diffuse shadow behind lines".
- The chat preview now reflects the channel color changes.
- Added our own Chat module.
- Currently in Beta, it is disabled by default. Test it knowing what you're getting into.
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
- FIX: The orbs could sometimes show the letter "A".
- FIX: Mouseover tooltips now only show on the orbs, not in a wide radius around them.
- ♾️Shaman: Maelstrom Weapon stacks can now be tracked like regular combo points. The orbs are now animated, and a new color option is available at 5 stacks.
- ♾️Shaman: The Maelstrom charge orbs only show if the shaman has the matching talent.
- Hovering the central circle while it is hidden no longer shows the tooltips of charges and secondary resources.
- ♾️Shaman: New Maelstrom Weapon stacks display as orbs.
- Coming soon: other classes will benefit from this new technique, previously impossible! Huge!
- ♾️Shaman: No need to enter combat once anymore to correctly see the Lightning/Water Shield charges.
- ♾️Shaman: Switching shields (Water/Lightning) during combat now correctly shows the remaining charges.

### Auras to Track
- ♾️Hunter: Frenzy now correctly tracks the buff on the pet instead of the player, and should now show up.
- ♾️Priest: The Weakened Soul debuff is now correctly tracked on the player (not on the target).

### Taxi Mode
- FIX: Tooltips now stay visible during the flight, especially the Group Finder ones that give more details on the queues.
- FIX: Delayed stops should be more reliable (the flight could stop earlier than planned).
- FIX: Stronger checkpoint detection, so delayed stops are less likely to happen too early.
- Missing buffs are disabled during the flight. The missing buff animations are hidden too.

### Camping HUD
- The HUD no longer shows when hovering an enemy campfire. It is now only detected when the player has both campfire buffs (nearby campfire and welcoming campfire).

### Dynamic Bars
- FIX: The "Injured or in combat" visibility could sometimes leave the bar shown without meeting these conditions.
- Drinks are no longer offered in "Food & drinks" when the player has no mana to restore.

### XP Bar
- ♾️The "Not shared with your Warband" mention no longer shows in the reputation tracking display.

### Missing buffs
- A new icon shows that the alert can be hidden with a right-click.
- FIX: Sharpening stones are now always suggested, even when poison is applied to your weapons.
- ♾️New alert for Find Treasure (Dwarf racial).
- FIX: Weapon enchants (Shaman, Rogue poisons, etc.) no longer hid correctly once the enchant was applied.
- FIX: Poisons and Sharpening Stones alerts now behave correctly.
- FIX: Find Treasure (Dwarf racial) is now suggested in addition to Find Herbs/Minerals, not instead of them.
- ♾️The Sleeping Bag alert is no longer suggested at level 60.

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
  - Many recipes (new on Forever) now correctly show their source.
  - The Merchant's Favor vendors (The Barrens / Redridge Mountains) now have their correct coordinates.
  - Left-click the source name to pin the tooltip, then right-click the other alternative sources to mark them on the map.
- The Command shortcuts option also enables the new /tt command, to whisper the player you are targeting.
- The minimap herb and ore display module is now completely disabled and should no longer show results in the search bar.
- Optimized the Dynamic Bars, which sometimes loaded too many items inefficiently.
- Optimized the caching of auras, missing buffs and action bar spells, especially during zone changes.
- Optimized the Camping HUD detection.
- Fixed a small memory leak caused by the merchant pages extension module.
- FIX: Found and fixed a bug that could sometimes send interface elements to the other side of the screen.
- AishCore elements can no longer be moved while the options are closed, and each element is automatically locked when you are not on its settings page.

### Fixes
- Improved performance when leaving combat (some occasional computation spikes could be felt at that exact moment).
- FIX: Lua errors from the Chat module in instances.
- FIX: Lua errors from the Well Fed Circle module in instances.
- 🌀FIX: The Group Finder icon (green eye) was hidden as soon as the Blizzard menu bar was hidden with AishCore. It shows correctly again.
- 🌀A new option "Queue eye size" sets the size of the eye.
- 🌀The eye icon can be dragged and moved.
- FIX: If the minimap was placed too low on the screen, the right-click menu opened in the top-right corner of the screen.
- The "Distant objects" option (Extras > Graphics rendering) was inverted: the lower the value, the more details. The slider is now reversed.
- Removed the ON/OFF button of Cooldowns Appearance, which had no use.
- 🌀Priest: Void Torrent is removed from the addon database on Retail (the spell no longer exists).
