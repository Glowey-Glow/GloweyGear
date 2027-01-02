# Glowey's Gear

## 1.12.1
- Fixed: Gear Advisor in the game's character window: opened from Reputation, Skills, Currency or Statistics, that page's list no longer shows through it, nor the level line from the Character page.

## 1.12.0
- Tour: every character now sees sample gear, marked as a sample, in Upgrades for Sale, the Gear Advisor and Stats for Nerds. Before, those could be empty without a full Auction House scan. Nothing in the sample can be searched for or bought, and it is never saved.
- Tour: each card opens the window or settings page it talks about, whatever the settings, and puts everything back afterward.
- Tour: after it, the options open again on the page they were on (shared code: GloweyLib 1.7.3).
- /gear: with the list folded to its tab for want of room beside the Auction House, it now brings the list out. Before, only the tab showed.
- Fixed: Upgrades for Sale: a list folded away beside the Auction House stays folded after a tour, also with a /reload in the middle of one.

## 1.11.2
- Fixed: a rogue's Dual Wield Specialization counts 50% more off-hand damage a rank (100% at 2 of 2), as the game's own talent data says; it was counted as 25% a rank. Rogues with fewer ranks than the Combat weights assume now see off-hand weapons valued lower, and Assassination or Subtlety rogues with 2 of 2 see them valued higher.
- Settings path: the welcome and the tour name where the Spec setting is as Daylight UI's options window shows it, worked out when the text shows (Plugins > Glowey's Gear > Gear Advice on Daylight UI 3.0.1 and later); without Daylight UI, /glowey.
- Smaller saved file: a learned rolled-item link is now one entry with its day, and an old house list already merged into the ruleset's list is removed at the next login. Saved links from earlier versions are moved over at login. On one large account the file went from 6.5 MB to 4.8 MB.
- License and credits: Glowey's Gear is described as a standalone addon that integrates with Daylight UI when installed; the shared GloweyLib library and its license are named; references to files not in the download point to the GitHub repository.
- Fixed on Daylight UI 3.0.1 and later: every Gear settings page shows again in its own Glowey's Gear section (it showed one overview row, with an empty "Glowey's" entry beside it).
- Newer Version Alert: rewritten, with a new message format; releases before this one and this one no longer hear each other's version.
- The Mastercraft notice now reads "Mastercraft will not be supported." (shared code: GloweyLib 1.7.0).
- Fixed: a gray (Poor) quest reward is no longer named as the best upgrade while Include Poor Items is off.
- Fixed: two copies of one unique-equipped item (rings, trinkets, one-hand weapons) no longer count as worn together when an item is compared.
- Tooltips: the text widths kept for fitting the Gear Advice row are cleared past 500 entries, so they no longer pile up over a long session.
- Fixed: the welcome, What's New and first-time tours wait while Daylight UI's question box is up. Start Tour or Retake Tour, pressed in a fight or while another guide or that box is up, now starts the tour afterward, for ten minutes at most, and a chat line says it waits. Before, a tour asked for in a fight never came.
- Fixed: without Daylight UI, Open Settings on Gear's page in the game's options no longer gives "action blocked" in a fight (shared code: GloweyLib 1.7.2).

## 1.11.1
- Updates: the switch is now named Newer Version Alert, and once turned off it can be turned on again (it stayed off before).
- Welcome, tours and What's New: shown once what was in the way closes (a fight, Daylight UI's setup guide, another plugin's guide), with no check on a timer (shared code: GloweyLib 1.6.0).

## 1.11.0
- Updates: new Wait for Two Players switch (off by default). On, the newer-version notice waits until two different players have the newer version, so one player's test build never sets it off.
- Upgrades for Sale and Best Gear: the fold tab on the window's edge has a new look, a thin rim with Daylight UI's chevron (gray, the accent color on hover), flush with the window's edge.
- Tooltips: an item the game hadn't loaded yet no longer stays on "Retrieving item information"; the tooltip fills in as soon as the item arrives (sale list, Gear Advisor, Looks, Best Gear).
- Missing Enchants (Gear Advice page, Shows On; off by default): a small mark on each slot of the character window, Daylight UI's or the game's, whose item can take an enchant and has none. Pointing at the mark names the slot. Which items can take one comes from the game's own data: rings and trinkets never, a belt only for an Engineer at 250 (tinkers). With Daylight UI's own Missing Enchants on, its window shows its line instead.
- Daylight UI 3.0: the Home page's search finds Gear's settings while Glowey's plugins share the "Glowey's" entry, and picking one opens its page.

## 1.10.1

- Best Gear: the list is a flyout. The tab at the bag's corner slides it away and back out, and it stays the way it was left.
- Fixed: the list's round corners covered the edge of Daylight UI's bag. The list now tucks in behind it.

## 1.10.0

- Best Gear in Bags (Gear Advice page, Shows On; off by default): a list on the side of the open bag, Daylight UI's or the game's, with what to equip from the bags, one row an item. It picks the best for each slot and for the whole set: the best two rings and trinkets, and the better of a two-hander and a main hand with an off hand. Click to Equip: a click on a row equips that item, out of combat. Find in Bag: pointing at a row uses the bag's search to dim every other item. Both can be turned off. The tour shows the switch.
- Fixed: with two or more of the same item in the bags, its tooltip read "No better than Equipped" even when it was an upgrade, and the bag mark and the Gear Advisor left it out: each copy was compared with the other copies. Now five copies read the same as one.
- Fixed: the tooltip row says "Equipped" and now compares with what is equipped. With a better item in the bags, a piece better than the equipped one could read "12% worse than Equipped". The bag mark, Upgrades for Sale, the Gear Advisor and quest rewards still go by the best gear owned, worn or in the bags.

## 1.9.0

- Upgrades for Sale: Dock to the Auction House is now Window Placement (Gear Advice page, Upgrades for Sale), the same choice as Glowey's Recipes: Snap docks Upgrades for Sale beside the Auction House, as before; Floating leaves Gear's windows where they were dragged. Each profile keeps its old choice: docking off becomes Floating. The choice is kept with or without Daylight UI.
- Floating: Upgrades for Sale and the Gear Advisor's own window stay out of Daylight UI's window room, so other windows no longer slide them aside. Switching to Floating while Upgrades for Sale is docked puts it back at its own spot.
- Fixed: /gear and the window's X did nothing while the Auction House was open with docking off (now Floating) or with Daylight Mogul's Auction House window up.
- Tours: between two steps the dimmed screen no longer blocks clicks; a step that hits an error ends the tour instead of leaving the screen dimmed (GloweyLib v1.4.0).

## 1.8.1

- Tooltips: a weapon skill taught later reads "Train at level 20" (lowercase "level", like "Wearable at level 20"). In all six languages.
- Tooltips: a weapon master visited where the game's map shows no zone keeps the skills but no city, so the row never reads "Train at Kalimdor"; a later visit names the city. A master saved that way by 1.8.0 is not named until then.

## 1.8.0

- Tooltips: a comparison says "Equipped" instead of naming the slot: "27% worse than Equipped" (was "27% worse than the Back"), "Far better than Equipped", "No better than Equipped". An empty slot still reads "Fills the empty Finger slot". In all six languages.
- Tooltips: a weapon type the class can learn but the character hasn't names the city whose weapon master teaches it, with the fee when it fits ("Train at Undercity · 1g"), instead of "Needs an untrained weapon skill". A city on the same continent first, then the race's capital. Polearms before level 20 read "Train at Level 20"; with no master known, "Train at a Weapon Master".
- Tooltips: each weapon master's list and fees are recorded when their window opens, for the whole account.
- Gear Advice: gray (Poor) items are no longer suggested: not in Upgrades for Sale, the Gear Advisor, quest rewards, chat alerts or bag marks, and Gear's own scan skips them. Their tooltip row still compares them. Include Poor Items (Gear Advice page) brings them back.
- Upgrades for Sale: an item bought from the list leaves it at once and counts as owned while it waits in the mailbox; its slot then offers only what beats it, and the other ring or trinket slot keeps its pick. A failed or canceled purchase keeps the row.

## 1.7.0

- Gear Advisor in the game's character window (without Daylight UI): its side tab opens the advisor as the window's own page, as Reputation or Skills do, titled Gear Advisor. Another tab, its key or closing the window brings back the game's page. With the window folded, the list sits above the detail. Opened from elsewhere with the window shut, the character window opens on the Gear Advisor page (out of a fight). The window that docked beside it and moved aside for other windows is gone.
- Gear Advisor in its own window (in a fight, with the controller UI, or with the character tab off): never opens over Upgrades for Sale or another open window, and stays where it was dragged.
- Custom weights: Spec (Gear Advice page) has a new last choice, Custom. It scores gear with a full table of weights set on the Stat Weights page, one per class for every character of it, used everywhere gear is scored: tooltips, bag marks, Upgrades for Sale, the Gear Advisor, quest rewards and the chat alert.
- Stat Weights: Spec to Edit is now Weights to Edit, with Custom last. On Custom every stat has a box, always, under ten headings: Attributes, Physical, Spells, Regeneration, Weapons, Defense, Resistances, Weapon Skills, Creature Bonuses and Professions. Based On picks what unset stats follow (Auto, a spec, or None for 0); Clear Custom drops every number set. Each spec's own edits work as before.
- Stats read from items: Bonus Armor, Physical Damage, school piercings, Attack Power and Spell Damage against creature types, weapon skills and profession skills each count in Custom. No spec's own weights change.
- Stat Weights: a box only for stats some item in the game has, from the game's own item data. Gone: Jewelcrafting, Alchemy, Blacksmithing, Enchanting, Engineering, First Aid, Leatherworking and Tailoring Skill; Crossbows, Dual Wield, Guns, Maces, Staves, Thrown and Wands Skill; Arcane, Nature and Shadow Piercing; Attack Power vs Giants; Spell Damage vs Giants and Mechanical; Armor Penetration; Attack Power in Forms. A weight saved for one stays saved and changes nothing.
- Stat Weights: no box for stats only test items carry: Fire and Frost Spell Penetration, Health, Mana and Holy Resistance.
- Bonus Armor counts apart from Armor, with the game's own amounts: Green Iron Hauberk is Armor 238 and Bonus Armor 120, not Armor 358. Not set, Bonus Armor weighs the same as Armor, so scores stay the same until it is set. Gear Advisor: Stats for Nerds shows both rows; the Character Sheet table counts both in Armor.
- Scoring with Custom, the window, /gear and the Gear Advisor say "Custom weights"; a Custom with every weight at 0 says where to set them.
- Gear Advisor on Custom: a stat weighted 0 reads "Custom weight 0", not "No use to Custom". Stat Weights: Clear Custom sits in the Custom Stat Weights card, which says unset stats follow Based On.
- Saved data moves to version 3 once: a class with edits of a spec's weights gets a Custom Based On that spec, so picking Custom keeps the same advice.
- Stat Weights: Spell Penetration's slider goes up to 4.
- Weapon speed counts, a little: each weapon's speed comes from the game's own item data. Rogues prefer a main hand slower than usual for its weapon type and, except Assassination, an off hand faster than usual; Fury warriors a slower main hand. DPS still decides: 0.5 seconds slower than usual adds 5% of a rogue main hand's DPS worth, and a sword is never preferred over a dagger for being slower.
- Stat Weights: new Main Hand Speed and Off Hand Speed boxes (Weapons heading), on Custom too; 0 turns the preference off. Gear Advisor: Stats for Nerds shows a Main Hand Speed or Off Hand Speed row when it counts.
- Who can use what follows the game's own data: rogues can use one-handed axes and druids polearms; polearms count from level 20, when the game teaches them.
- Gear for other classes or races, from the game's own data, is never marked or offered: Premier Field Marshal's Beasthide Helmet (Druid only) no longer reads "Wearable at level 60" on other classes.
- Gear that needs a profession, from the game's current data: Digmaster 5000 (Mining 175), Mechbuilder's Overalls (Engineering 75) and Ravaged Fishing Pole (Fishing 50) wait for the skill.
- Gear Advisor: the Character Sheet table counts the item's own Armor, Dodge and Ranged Attack Power even when the spec doesn't weigh them (Armor showed +20 where the item took away 430).
- The "*" for a special effect the score leaves out: a resistance line no longer hides an Equip effect.
- Upgrades for Sale beside the Auction House: flush against the window, one shared border line, as tall as the window. With no room on either side it folds to its tab at the window's top corner; press the tab to show it on its own until there is room again. Glowey's Recipes' shop strip and profession window stand clear of it.
- Upgrades for Sale with Daylight UI: never docks over the quest tracker, the minimap, the info panel, the meter or the bags; it takes the other side or folds to its tab.
- Upgrades for Sale moves, fades and scales as one with the Auction House window. Gear no longer hooks any code of Daylight UI's or the game's windows (Auction House, character window, item comparison).
- Upgrades for Sale: percents and prices line up on one right edge, with or without the arrow. The line under the list no longer counts further listings of an item already in the list as "could not be read". The Max Spend note wraps instead of running past the window's edge.
- Upgrades for Sale: the button names in its sentences take the look's accent.
- "Raise it to" under an empty Upgrades for Sale names the cheapest price that shows a row, for Max Price per Item and Max Spend for All Slots.
- Max Spend for All Slots: every upgrade found counts, not only the 11 listed per slot. With Best Pick on Biggest Gain, a slot no longer drops out when a cheap upgrade fits.
- Upgrades for Sale and Gear Advisor: a price Check Prices or Search confirmed in the last day is no longer grayed out or called old under Prices Outdated.
- Scan the Auction House: every page of a category is read. It stopped after the third page, so big categories such as cloth cloaks were cut short.
- Scan the Auction House waits while another addon's scan (Glowey's Recipes' Full Scan) holds the Auction House, and says so when pressed.
- Auction House prices from a full-house list: a listing whose item link never came still sets the price of an item that never rolls, so an item no longer shows a higher price than its cheapest listing.
- Fixed: a house list saved before 1.6.x no longer says "14438 listings could not be read." Its unread count was wrong and is dropped; the next scan counts again.
- Gear Advice options, Shows On > Arrow in Glowey's Recipes: the upgrade arrow on Glowey's Recipes' recipe list has its own switch (it followed Recipes' Mark the Route Step). With Mark the Route Step off, the arrow starts off, once.
- What's New: after the update, the Custom weights, Bonus Armor, weapon speed and the Gear Advisor page are listed once.
- Tour: the options path says Glowey's > Gear when several of Glowey's plugins share one section.
- Overlaps With Other Addons: waits for a fight to end on the game's own signal instead of looking again every 3 seconds.
- Translations: shorter Advisor Look names (es, fr, ru) and Gear Advice page lines (de, es, fr, ru) so nothing is cut off.

## 1.6.0

- Gear Advisor: three looks, picked with Advisor Look (Gear Advice page, Shows On) or the Look button at the Gear Advisor's top right. Trading Cards (the default): the equipped item and the pick as two cards face to face, VS between, the winner's ribbon and Gear Score in your accent; a pair of weapons as two small cards, an empty slot as a dashed "Empty Head Slot" card. Stat Chips: equipped, an arrow and the pick on one line with the verdict chip, then each change as a chip (an arrow up in green or down in red, the number large, the stat in its color). Classic RPG: one Equip line ("Sash of Sorrow → Lesser Belt of the Spire", names in their quality's color), one Status panel ("STA 0 → 4" with a short bar per stat that changes) and a Stat Graph of what changes (the pick a shaded gem, the equipped item a dashed outline, a loss a dent with a red dot). Each look shows at most four stats on a card or five chips, gains first, every stat in its own color, a headline with the price and at most two lines. Drawn in Daylight UI's look through its API (or Glowey's own without it), and repainted when the look changes.
- Gear Advisor: Stats for Nerds on each pick shows every number (it was Show the Math / Full Details), with Back to the look at its top; a saved Full Details reads as Trading Cards. Search Auction House on an item for sale. On a controller in the Gear Advisor's own window: X Stats for Nerds, Y Search Auction House, LB / RB the other choices for the slot.
- Gear Advisor: a new Character Sheet table shows what the item changes on the character sheet, now and with it on (Health, Mana, Attack Power, Ranged Attack Power, Melee and Spell Crit Chance, Armor, and "about" for Dodge Chance and Mana Every 5 Seconds), worked out with the game's own sums; only rows that change show. How It's Worked Out reads: the highest contributor with its points and its share, the total points and the percent, then one sentence on what replacing gives and takes ("…: 25% better in all"). The stat table's headings are Equipped, New, Change, Value Each and Adds; Value Each shows two figures ("0.63", "2.1 per 100"); a stat the spec has no use for is dim with "No use to" and the spec; "Hit Cap" is "Too Much Hit"; the Total row shows only when it differs from Gain. The price sentence never says "0 points". "Prices Outdated" sits on a line above the item list instead of covering it.
- Dual Wield Specialization counts: a warrior's (Fury, 5% a rank) or rogue's (Combat, 25% a rank) Dual Wield Specialization and a hunter's Predator's Edge (10% a rank) are read from the talents, and an off-hand weapon is worth what its damage really is at that rank, so a Two-Hand weapon against two One-Hand weapons follows the talents. The Gear Advisor says so under How It's Worked Out when an off-hand weapon is compared ("Dual Wield Specialization (3 of 5): off-hand damage counts for 15% more."). A custom Off Hand Weapon DPS weight is used as set.
- Two-handed weapons are called Two-Hand everywhere, as their tooltip says, and measured against what they replace ("better than the Main Hand and Off Hand", or the Two-Hand held). The DPS row and sentences say Weapon DPS when a two-hander is involved.
- Max Price per Item and Max Spend for All Slots take gold, silver and copper: type 1g 50s 25c, 50s or 25c (a plain number is still gold). The boxes show coins, the - and + steps go down to 10 silver, and the options page has the same boxes in place of the sliders.
- Upgrades for Sale: every row has Why? (the Gear Advisor on it) and Search (the item in the Auction House; dimmed away from one) on its second line. A click on a slot row only opens or closes its choices; right-click still opens the Gear Advisor. On a controller A shows or hides choices, X is Why?, Y is Search. The line under the title keeps to who is scored and how old the list is; "No longer for sale" and "could not be read" sit under the list in the warning color, the picks' cost right above Max Spend for All Slots, "Checking prices" right above its Stop button.
- Plain words: gains read "12% better" (was "+12%") and "12% better than the Chest" on the tooltip row; worn gear is "Equipped" (the game's word), and no label says "your" ("Fills the empty Finger slot", "In Bags", "Custom Stat Weights"). The tooltip row is labeled "Glowey's Gear" (was "Gear Advice"), and sentences that name the addon say Glowey's Gear. "Run a full scan", "Checking items with random stats". Shorter text everywhere, setting and button names in the game's gold, in all six languages.
- Options: the "Other Addons" group is gone. Its two switches sit in Overlaps With Other Addons and name the addons loaded ("Use Bag Marks From Polestar", "Use Tooltip Advice From Polestar and Pawn"), shown only while another addon does the same; Ask Again is gone (the Overlaps Window button does that job). The question at login names the addon first ("Polestar also points out gear upgrades."), says where to change it later, and names each side of each switch. Overlaps rows end with one step naming their buttons, in gold. A newer version of Glowey's addons is one chat line for all of them.
- Fixed: opening Gear's options page with Daylight UI no longer ends in a "stack overflow" error (the Max Price per Item and Max Spend for All Slots rows called Daylight UI's row refresh, which called them again).
- What's New: after the update, Start Tour shows the Gear Advisor's looks, the Look picker, Stats for Nerds, Upgrades for Sale's Why? and Search, the gold, silver and copper boxes, and the Dual Wield talents. Every tour card's key point sits in a band under its words; the tooltip and Daylight UI full-scan cards name things as they now are.

## 1.5.0
- Under the hood, nothing to see: the Gear Advisor tab follows Daylight UI's character window (its header, its opening, and the switch between its window and the game's) through Daylight UI's plugin hooks (me.Hook) instead of hooksecurefunc on its functions.
- New: Overlaps With Other Addons. At login Glowey's addons look for your other addons that do the same job as one of theirs (for Gear: the addons its own question already knows, Polestar, Pawn, Forever Leveling BiS and CheapUpgrades, for upgrade marks on bags and upgrade advice on tooltips), that claim the same slash command (/gear), or that move or hide Upgrades for Sale or the Gear Advisor. One window lists them for every Glowey's addon you have, with "Use Glowey's Gear" and "Use Polestar", the picked one in your accent (the same choice as Gear's own question and the Leave ... to Them switches, so Polestar's switches are still taken and given back for each character), "Glowey's Gear Settings", "Polestar Settings" and Ignore. Gear's own question still asks as before. A note says so once at login, only when something new turns up since you last logged in; nothing is changed until you pick, and every pick can be changed back there. Open the window with /glowey overlaps (with Daylight UI also /dui overlaps), the Overlaps Window button on the Gear Advice page, or the button on each plugin's row under Glowey's in Daylight UI's options.
- Fixed: with Daylight UI 2.5.4, the comparison beside an Upgrades for Sale row, when it stands on Glowey's Gear's own tooltip (the game's two comparison tooltips both in use), has Daylight UI's look and lines again: it is placed before it is filled, so Daylight UI no longer takes it for an addon's hidden scanner tooltip.

## 1.4.1
- The Gear Advice row no longer runs past the tooltip's edge with Daylight UI's Card Width turned down: whether a verdict fits beside its label now follows that setting (it assumed the default width), and one that doesn't goes on a line of its own under the label.

## 1.4.0
- Gear Advice on a worse item says by how much: "12% worse than your Main Hand" in place of "No better than your Main Hand" (an item that scores the same still says No better).
- /gear in a fight right after logging in or a reload no longer shows "Interface action failed because of an AddOn". The list's scroll bar and the controller cursor no longer reach the game's controller code during a fight (it refuses addons then); they catch up as soon as the fight ends, and on a controller the cursor goes to the window if it's still open.
- Prices Outdated: when the Auction House scan is a day old or more, Upgrades for Sale and the Gear Advisor gray out the items for sale and show "Prices Outdated" over the list (the rows still open and right-click). A picked item's price line in the Gear Advisor says it may have changed.
- Fixed: under the game's secret-value rules, the comparison beside an Upgrades for Sale item no longer shows an error when a tooltip's position is hidden from addons (it goes on the right instead), and the Gear Advisor's side tab and docked window no longer error when the character window's size, layer or scale is hidden.
- Gear Advisor: a new tab on your character window that explains why each upgrade is one. The list holds Gear's picks: the best upgrade for sale for each slot (the same as Upgrades for Sale), a main hand and off hand that are better bought together, upgrades already in your bags, and the best reward of a quest you're turning in. Click one to see what it replaces (or that it fills an empty slot), every stat that changes with your spec's weight for it and what the change is worth, how the score and the percent are worked out, what it costs and the points each gold buys, its item level against yours, and how it binds. Hover an item for its tooltip with Gear's comparison beside it.
- With Daylight UI the tab sits in its character window's header after Statistics (named Advisor when the header has no room for Gear Advisor), and Escape and your character key close it as always; with the game's own character window it's a side tab under the game's, and the advisor opens docked flush beside the window where it fits (else on its own, never off screen or over another window). It works with a controller (A picks a row, LB / RB reach the tab, the right stick scrolls).
- Upgrades for Sale has a Gear Advisor button, and a right-click on any row (X on a controller) opens the advisor on that item, the other choices for a slot and the two hands of a pair included. /gear advisor opens it too.
- New option, Gear Advisor Tab (Gear Advice page, Shows On): off, the advisor opens in a window of its own instead of a tab.
- The Max Spend for All Slots and Max Price per Item boxes are now as wide as their "No Limit" text in every language, so it's never cut short.
- The Upgrades for Sale list is scored while the Gear Advisor shows it, so the advisor's picks fill in with that window closed. Nothing runs while neither is on screen.
- Translations: the Gear Advisor in all six languages.
- The Upgrades for Sale window says Prices Outdated (in the warning color, under the list's age) once the Auction House list saved for this house is 24 hours old or more, so you know to scan again. It's checked when the window opens or refreshes and when a scan is saved, never on a timer. This replaces the old "Stale:" in front of the list's age.
- Mastercraft is no longer supported (it was deemed predatory); if it's installed you'll be told once per login to remove it.
- With Daylight UI, the comparison beside an upgrade (in the Upgrades for Sale list, and on Glowey's Recipes' item tooltips) is now in the game's own comparison tooltips, so it has Daylight UI's tooltip look (Rich or Simple) instead of a plain box. When the game's own comparison (Shift) shows the same piece, only one shows; when it shows a different piece, Gear's goes on the other side.
- The tooltips of the Upgrades for Sale list open beside the window, never over it: to its right, else its left, below or above, wherever they fit on your screen at any UI scale, lined up with the row you point at. The comparison goes on the side away from the window.
- The Upgrades for Sale list's scroll bar can be dragged, or its track clicked to jump there; the mouse wheel still scrolls it.
- The Glowey's plugins settings window (without Daylight UI): its scroll bar can be dragged too.
- With AuctionDB and Glowey's Recipes installed too: Recipes and Gear no longer clear each other's Auction House busy flag for AuctionDB, so AuctionDB never sends a request in the middle of either one's scan (one of the two would go unanswered).
- Without Daylight UI's Auction House, the saved Auction House list is now kept for the Auction House itself (its region and rules, as Daylight UI and Glowey's Recipes name it), so every character there reads the same list. The list saved before for your realm and faction moves into it once, at your first login; nothing saved is deleted.
- At the Auction House, Gear no longer hears every item that loads: only while one of its own answers (a bag mark, a tooltip, a quest reward, your own gear) waits for an item's data.
- Translations: old lines no text uses any more are removed from the six language files.

## 1.3.2
- The comparison beside an upgrade (in the Upgrades for Sale list, and on Glowey's Recipes' item tooltips) no longer shows twice: when the game's own comparison (Shift, or Always Compare Items) shows the same piece, Gear's steps aside until it goes, also while you hold Shift and move from item to item. When the two compare different pieces (a weaker ring, a piece in your bags), both still show, one on each side.

## 1.3.1
- Translations: every text is now in all six languages (German, Spanish, French, Korean, Russian and Chinese), Max Spend for All Slots and what it says of your picks, and the Glowey's plugins window included.

## 1.3.0
- Max Spend for All Slots: a budget for the whole set of upgrades for sale. The picks fit it together, and it says what they cost of your budget, how many slots have an upgrade over it, and what to raise it to when nothing fits.
- Max Price per Item can be typed in, in gold, like Max Spend.
- With another of Glowey's plugins on, Gear's pages sit under one "Glowey's" entry on Daylight UI's options rail.

## 1.2.4
- At the Auction House, item data coming in no longer throws away every kept bag and tooltip answer once a second: only the ones still waiting are worked out.
- The welcome no longer keeps asking every 5 seconds for the whole session while Daylight UI is busy: it gives up after ten minutes and asks at the next login.

## 1.2.3
- Settings dropdowns no longer catch the click outside them: a click on a data text, an addon drawer or anything else closes the menu and reaches what you clicked the first time.
- An error in placing Upgrades for Sale beside the Auction House is caught, so the Auction House window's own moves and shows go on.
- After Escape closes a tour card, the card no longer keeps your keys to itself (it could stop movement keys in a later fight).
- BugSack reports now end with this addon's name and version on its own errors, so a report says which version it came from.

## 1.2.2
- Scan the Auction House is offered again with Auctionator (or another scanning addon) installed but switched off. Gear asked the addon list by your character's name, which this client answers for all characters, so a switched-off Auctionator still counted and Gear's own scan stayed hidden. It now counts only a scanning addon that is loaded (or one that loads on demand and is on for this character).
- Lighter: the comparison beside an item no longer re-places itself on every frame (it moves only when Shift or the game's own comparison changes it), the Upgrades for Sale window no longer checks the Auction House window's position every frame while it's open, and the login question no longer re-asks every 3 seconds forever while you're busy.
- Without Daylight UI's tooltips, the Gear Advice line looks up the tooltip's lines once instead of on every refresh.

## 1.2.1
- Other addons can show Gear's comparison beside their own item tooltips (GloweyGearAPI.Compare, API version 2): Glowey's Recipes uses it for the items you can craft.
- The comparison beside an item moves to the other side as soon as the game's own comparison appears or goes with Shift.

## 1.2.0
- Comparison tooltips in the Upgrades for Sale list. Hovering an item now shows, beside its tooltip, the piece Gear says it replaces, headed "Equipped" when you wear it or "In Your Bags" when it's carried, with the game's own list of the stat changes the swap makes. For rings and trinkets that is the weaker of your two; under Both Together, each hand's row compares with what that hand holds now. An item that fills an empty slot shows none. Holding Shift still shows the game's own comparison with what you have equipped; Gear's then moves to the other side so both can be read.
- Scan the Auction House now knows the Auction House addons that do a full scan of their own: AuctionMaster, Auction House DataBase (AHDB), Auctioneer and ForeverForge Auction, besides Daylight Mogul and Auctionator. While one of them is installed, its full scan is the way (Gear reads the list it fetches), as the game allows only one full scan in about fifteen minutes.
- Auctionator only counts when its own full scan is set to read the whole house at once (its "replicate scan" option). By default it scans another way that Gear can't read, so Gear's own scan is offered beside it again.
- TradeSkillMaster and Oribos Exchange never block Gear's scan: neither scans the whole house in game.
- With AHDB installed, Gear's scan tells it the Auction House is in use, so AHDB's own requests wait instead of being dropped.

## 1.1.1
- A list read more than a day ago says it's stale ("Stale: List read 30 h ago."), so you know to scan again: auctions run 12, 24 or 48 hours and most are posted for 24, so by then most of it has sold or run out.
- Smoother at the Auction House: Scan the Auction House reads each page of results over a few frames instead of all at once, moving the Max Price per Item or Smallest Gain to Show setting arranges the list once a frame (and not at all while the window is closed), and looting or sorting your bags no longer reads your gear again when no gear moved.
- An owned item whose stats the game never gives (such as a trinket with only a Use effect) is now read as having no stats, instead of being waited for while every item loaded at the Auction House read your bags again. Rolled links learned by the scan that the house hasn't sold in 30 days are dropped, so the saved file no longer grows without end.

## 1.1.0
- Blizzard Style: docked to the Auction House, the window's metal frame and title bar now sit flush against the Auction House window with the tops level, instead of overlapping it and riding above it.
- With Daylight UI installed, the Upgrades for Sale window follows it more closely: its colors and tooltips change with Daylight UI's look, on its own it takes Daylight UI's scale, other windows slide aside for it, its place is kept in your Daylight UI profile, and it fades and plays Daylight UI's window sounds as it opens and closes. Beside the Auction House it keeps that window's size and leaves Escape to it. Without Daylight UI it does the same in the look you picked in /glowey, with the game's window sounds.
- Set your own stat weights. A new Stat Weights page in Gear's options has a box for every stat your spec's weights use (Show Every Stat lists the rest too, such as resistances), starting on Glowey's recommendation. Type your number in a box, and gear is scored with it at once: the Upgrades for Sale list, tooltips, bag marks and quest rewards all follow. Hit, critical strike and the other percent stats are per 1%; armor, health and mana are per 100 points.
- Only the weights you change are yours. Every other weight keeps following Glowey's recommendation, for your level and in later versions when a weight is corrected. A weight you set is used at every level. Your weights are kept per class and spec for every character on the account, and Spec to Edit picks another spec of your class to edit without changing the one gear is scored for.
- Back to Glowey's recommendation whenever you like: the revert arrow beside a weight you changed puts that one back, Revert This Spec puts every weight of the spec back, and Revert Every Spec does it for every spec of every class (both ask first). A line at the top of the page names the weights that are yours.
- The weights are a compact grid of number boxes, two or three across as the window's width allows, so the page needs little scrolling. Type a number (0 or more, up to 4 decimals) and press Enter or click elsewhere to save it; Escape cancels the edit, and Tab moves to the next box (Shift+Tab goes back). Anything that isn't such a number is ignored and the box shows the weight again. Weights you set show in the accent color with a small revert arrow beside them; the others are plain. Hover a box to see Glowey's recommendation for it. With a controller and Daylight UI, the D-pad moves between the boxes, A picks one up, left and right change it, and A or B puts it down. Daylight UI before 2.2.5 keeps the sliders.
- /gear and the Upgrades for Sale window say "with your own stat weights" while some are in use, and /gear debug lists them. A change of your weights is not taken for a new best buy by the chat alert.
- Without Daylight UI: dropdown menus fit their words. Each menu is as wide as its longest choice, its rows are as tall as the font, and in Blizzard Style it keeps the game's own margins (8 at the sides and top, 15 at the foot), so the last choice no longer runs past the bottom edge. Menus are solid, so the setting underneath no longer shows through.
- Without Daylight UI: a dropdown on a settings page is wide enough for its longest choice.
- Without Daylight UI: sliders on the settings pages can be dragged and clicked again. They were made without taking the mouse, so none of them moved.
- Without Daylight UI: a slider can be dragged all the way. The page was drawn again on every step, which let go of the slider under the mouse; it now waits until the slider is let go.
- Blizzard Style: bars are the profession window's own (its skill bar's border and fill, 14 high), such as the Chance of Skill Up bar.
- The tour has a step on your own stat weights, and What's New lists this release.
- Blizzard Style: scroll bars are the game's own (its minimal scroll bar, with arrows at both ends): drag the thumb, click the track or the arrows, as in the game's windows.
- Works without Daylight UI. Daylight UI is no longer required: with it installed nothing changes, and without it the plugin runs on its own. Its settings are then in a Glowey's Plugins window (/glowey, or the game's Options > AddOns), shared by every Glowey plugin you have, with a General page for the accent color, window opacity and moving frames. Frames move with /glowey unlock (drag; right-click puts one back), and /glowey <command> stands in for /dui <command>.
- Your settings are kept either way: they are now also saved in the plugin's own saved variable, so taking Daylight UI out keeps them, and settings made without it are taken into Daylight UI when it comes back.
- Without Daylight UI: a Look choice on the General page of /glowey for every Glowey window: Glowey's own, Blizzard Style (Blizzard's own window frames from this client: the metal frame with its title bar and red close button, dialog borders, tooltip boxes, red buttons, edit boxes, check boxes, sliders, tabs and gold text), or Polestar's when Polestar is loaded. With Polestar, Polestar itself paints the windows in the look you picked in its settings, and they change when you change it there. And a minimap button: click it for the settings, right-click to move frames, drag it round the map. It also appears in the game's addon menu, and Minimap Icon on the General page hides it.
- Blizzard Style fits its borders to each window: a small box (Essentials' combat timer, the tabs) gets the tooltip's thin border instead of the dialog's, which overlapped itself there, and the border sits round the outside of a window so it never covers what's inside.
- Without Daylight UI: the Gear Advice row is written into the game's item tooltips, and the window docks to the game's Auction House window, read with Scan the Auction House. Bag slot marks need Daylight UI's bags, so Bag Slots and Bag Corner are left out without it.
- Controller navigation of the plugin's windows comes from Daylight UI's controller support, so it needs Daylight UI.
- Scan the Auction House (the button was Read the Auction House) now really scans. It used to ask the game for its whole-house list, which the game hands out once every 15 minutes for all addons of an account together and otherwise ignores without a word, so with another scanner about the button did nothing. Now it goes through every weapon and armor category of the Auction House, the same ones the game's own Auction House lists, page by page, at the pace the game allows (one request at a time, half a second apart at least, waiting whenever the game says it is busy). Everything else in the house (trade goods, consumables and the rest) is never asked for. A bar above the button shows how far it is, with the categories done and the items found, and the button stops it and goes on with it. Closing the Auction House pauses it, and it picks up from the category it was in. Items with a random roll ("of the Bear") are listed under their own roll: the game's sample link of the item says which, and for the few it doesn't, the scan searches that item at the end, under the game's limit of 100 searches a minute; rolls it learns are kept, so later scans need fewer. When it ends, the list is saved and the upgrades are scored as before. /gear debug says what the scan did.
- Beside the game's own Auction House window, a left click on an item in the upgrade list now puts its name in the Auction House's search bar and runs the search (switching to the Buy tab and letting go of a picked category first), as it already did in Daylight UI's Auction House. Until now it only said in chat what to type. The controller's Search works there too.
- Scan the Auction House is offered only when no other installed addon scans the whole house: with Daylight Mogul, Auctionator or AuctionLite on for your character the button is left out, as it already was beside Daylight UI's Auction House, and the window says to run a full scan in that addon. Gear reads the list any of them fetches.

## 1.0.6
- Other addons can ask Gear whether an item is an upgrade (GloweyGearAPI.Upgrade, and GloweyGearAPI.Watch to hear when the answers change). Glowey's Recipes 3.0.7 uses it to put an upgrade arrow on the recipes whose item would be one for you. Nothing changes in Gear's own window, tooltips or bag marks.

## 1.0.5
- The Gear Advice row shows on item tooltips without Daylight UI's tooltips too. Until now the row was handed to Daylight UI's Tooltip module, which only draws plugins' lines while it draws the tooltips itself: with that module switched off, or another addon styling the tooltips in its place, the row was gone. It is now written into the game's own tooltip in those cases, so the game's look or the other addon shows it. With Daylight UI's tooltips on, nothing changes.

## 1.0.4
- The window docks to the game's own Auction House window too. Until now it only docked to Daylight UI's Auction House, so a player who keeps the game's window (Daylight UI's Auction House switched off, or an addon built on the game's window) got it loose on the screen. It now sits flush against that window's right edge (the left one when the right has no room), follows it, and folds to its tab the same way. Daylight UI's window still comes first when it is the one in use.
- Beside the game's window a click on a row still says what to type in its search box: only Daylight UI's Buy page takes the search by itself.

## 1.0.3
- Gear that asks for a profession is no longer recommended to a character who lacks it. Engineering goggles, the fishing hats and poles, the blacksmith's and alchemist's trinkets and the like (72 items, from the game's own item table) are checked against your professions and your skill in them: one you can't equip is left out of the Auction House upgrades and gets no upgrade mark in your bags.
- Its tooltip says why instead: "Needs Engineering (150)".
- A profession's racial or worn skill bonus counts, as it does for the game.

## 1.0.2
- Fixed: the plugin's icon on Daylight UI's options rail did not show in 1.0.1 (a wrong file path).

## 1.0.1
- Glowey's Gear has its own icon: in the addon list, and on Daylight UI's options rail.

## 1.0.0
- First release. Glowey's Gear scores gear for your spec and compares it with what you wear and carry.
- Your spec is found from your talents (the tree with the most points); before your first talent point a Leveling profile is used. You can pick a spec yourself on the options page: Daylight UI options, Plugins, Gear.
- Stat weights for every class and talent tree, with their own values for leveling that change smoothly as you level. They are starting values: level 60 weights for many specs are based on the WoWSims simulator, the rest are our own.
- Options: Smallest Gain to Show, Only My Best Armor Type, Max Price per Item, and Best Pick (Most per Gold or Biggest Gain).
- **Upgrades for Sale:** a window with the best upgrade on the Auction House for each gear slot, with its price and how much better it is than what you own ("+12%", "Far Better" when a percent would mean nothing, or "Empty Slot"). Select a slot to see up to ten alternatives. Open it with `/gear` or the button beside Daylight UI's Auction House window.
- The list is ranked by improvement per gold (Most per Gold) or by the biggest improvement within your max price (Biggest Gain); Max Price and Best Pick can be changed right in the window.
- It reads the auctions Daylight UI's Full scan fetched, with no scan of its own, and keeps the gear list for each Auction House, so the window also works away from it. Where Daylight UI's Auction House is not in use, the window has its own scan button (the game allows one about every 15 minutes).
- Click an item (or press A on a controller) to search it on the Buy page of Daylight UI's Auction House. Glowey's Gear never buys anything for you.
- The window docks flush against Daylight UI's Auction House window while that is open, folds away from a tab, and stands on its own otherwise (Dock to the Auction House in the options).
- **Item tooltips:** one Gear Advice row on gear says how much better it is than your best for that slot ("+12% over your Chest"), that it is no better, that it fills an empty slot, or the level you can wear it at. Gear your class can't wear gets no row, and neither does what you have on.
- **Bag slots:** a green plus in a corner of bag and bank slots that hold an upgrade (Daylight UI's bags). Bag Corner in the options moves it, with no reload.
- A welcome on first launch and a short tour; Retake Tour and What's New are on the options page under Help.
- Works with a controller: the window, the tour and the welcome.
- Nothing is worked out in a fight: tooltips and bag slots show what was known before it, and catch up when it ends.
- English, German, Spanish, French, Korean, Russian and Simplified Chinese.
- If you can dual wield, a one-hand weapon is judged for the hand it helps most, and the row says which ("+8% over your Off Hand").
- An item with a Use, proc or Equip effect that cannot be counted says so on its tooltip ("Gear Advice does not count this item's special effect.") and has a * in the list.
- A percent is never inflated by a near-worthless item in the slot: it is measured against at least half a typical piece of your own gear, and beyond +200% it reads "Far better". A slot holding an item your spec gets nothing from is no longer called empty.
- Your spec choice is kept per character even though the game no longer gives realm names.
- `/gear debug` prints what the plugin knows (your spec and how it was found, stat names it does not know, what it read from the Auction House), for a bug report.
- **Prices stay true after the scan.** Whenever you look at an item in the Auction House, Upgrades for Sale learns what it costs now: a row moves to its new price, and an item that sold out drops off the list ("3 are no longer for sale."). Buying an auction yourself updates the row at once. A row's tooltip says when its price was last checked.
- **Check Prices:** a button in the window that looks up every item shown, one at a time, through Daylight UI's Auction House (Stop ends it). Clicking a row checks that item too.
- **Weapon pairs:** when a main hand and an off hand for sale are the better buy together (a one-hander and a shield against your two-hander, say), Upgrades for Sale shows them as one row, "Both Together", with the pair's gain and total price. It never suggests a pair you cannot hold.
- **Hit cap:** hit you do not need is not counted. The cap is the game's own (8% melee and ranged and 17% spells against raid bosses at level 60; 5% and 4% against targets of your level while leveling). Your hit is added up from the gear you wear and the hit the game reports beyond your gear (talents that raise melee, ranged or all spell hit; not enchants, set bonuses or talents for a single spell school). If you dual wield, hit past the cap still counts at half value up to 27% (24% while leveling), because it only helps normal swings.
- **Quest rewards:** when a quest lets you choose a reward, a chat line names the biggest upgrade for you (also when the rewards load a moment after the page; not again when you reopen the same page), and that reward's tooltip says so too. Vendor Value Hint (off to start) names the reward that sells for the most when none is an upgrade.
- **Chat Alert:** one quiet line when the Auction House has a better buy for a slot than last time. Never in a fight, never more than one a minute.
- **Other gear addons:** if Polestar, Pawn, Forever Leveling BiS or CheapUpgrades also points out upgrades where Gear Advice does, Glowey's Gear asks once who does it on bags and on tooltips. Gear Advice by default; you can change it back any time under Other Addons in the options. Another addon's own marks are only switched off while Gear Advice really shows in that place, and come back when it does not. An addon whose gear advice you have switched off yourself does not count: Gear Advice simply shows, and nothing is asked.
- A unique-equipped weapon is never suggested beside a copy of itself you already hold.
- A long Gear Advice verdict ("Needs a weapon skill you have not trained") goes on a line of its own under its label on the tooltip, so the label is never pushed out; short ones ("+12% over your Chest") stay beside it.
