# Glowey's Gear

**Gear advice for WoW: Forever, on its own or with Daylight UI. It scores gear for your spec, tells you what is an upgrade over what you wear and carry, and lists the best upgrades for sale on the Auction House by improvement per gold.**

By Glowey. A standalone addon that **integrates with Daylight UI** when it's installed: its pages sit in Daylight UI's options window, in its look, and ride in its profiles (not part of Daylight UI itself: report its bugs here, not to Daylight UI). Without Daylight UI, its settings are in the Glowey's Addons window (**/glowey**, or Options > AddOns). It is not affiliated with any other gear addon, and uses none of their code, data or scales.

---

## New in 1.11.2
- **Rogue Off-Hands:** Dual Wield Specialization counts 50% more off-hand damage a rank, as the game's own talent data says. It was counted as 25%.
- **Quest Rewards:** a gray (Poor) reward is no longer named as the best upgrade while **Include Poor Items** is off.
- **Unique Items:** two copies of one unique-equipped ring, trinket or one-hand weapon no longer count as worn together in a comparison.
- **Settings Pages:** on Daylight UI 3.0.1 and later, every Gear page shows again under Glowey's Gear.
- **Smaller Saved File:** links of rolled items take less room. Saved links from earlier versions are moved over at login.
- **Tours:** Start Tour or Retake Tour, pressed in a fight or behind another guide, starts the tour afterward, for ten minutes at most.

## What's in it

### Upgrades for Sale
- **The best upgrade on the Auction House for every gear slot**, with its price and how much better it is than what you own ("12% better", "Far Better" when a percent would be meaningless, or "Empty Slot" when you have nothing there). Select a slot to see up to ten alternatives.
- **Most per Gold or Biggest Gain:** rank by the most improvement for each gold spent, or by the biggest improvement within your max price. **Max Price per Item** keeps it within what you want to spend (gold, silver and copper: 1g 50s, 50s or 25c).
- **Reads the scan you already run:** the auctions Daylight UI's **Full scan** fetched, or the full scan of AuctionMaster, AHDB, Auctioneer, ForeverForge Auction, or Auctionator with its **Use alternate slower scan mode by default** option on (Auctionator's Advanced options; off at first); without one, **Scan the Auction House** goes through the weapon and armor pages itself. It keeps the gear list for each Auction House, so the window also works away from it.
- **Click an item** (or press A on a controller) to search it on the Buy page of Daylight UI's Auction House. **It never buys anything for you.**
- **Prices stay true after the scan.** Whenever you look at an item in the Auction House, its row gets the current price, and items that sold out drop off the list. **Check Prices** looks up everything shown, one item at a time.
- **Weapon pairs:** a main hand and an off hand that are the better buy together get one row, priced as a set.
- **Compare as you hover:** beside an item's tooltip, the piece it replaces (Equipped or In Bags) and the stat changes the swap makes.
- **Why? and Search** on every row: the Gear Advisor on it, or the item in the Auction House.
- **Window Placement:** **Snap** docks it flush against Daylight UI's Auction House window while that is open (or the game's own Auction House window, if that's the one you use), with a fold tab; **Floating** leaves it where it was dragged. Open it with `/gear`.

### Item tooltips
- **One Glowey's Gear row** on gear tooltips, in both of Daylight UI's tooltip looks: "12% better than Equipped", "No better than Equipped", "Fills the empty Finger slot", "Wearable at level 40" or "Train at Undercity · 1g" (the city whose weapon master teaches a weapon type not trained yet). Gray (Poor) items still compare, but are never suggested unless **Include Poor Items** is on. If you dual wield, a one-hand weapon is judged for the hand it helps most.
- Gear your class can't wear gets no row, and neither does what you already have on.

### Gear Advisor
- **A tab on the character window** showing why each upgrade is one, stat by stat, with the spec's weights. Without Daylight UI it opens as the character window's own page, as Reputation or Skills do.
- **Three looks:** Trading Cards (the two items face to face), Stat Chips (each change as a chip) and Classic RPG (a Status panel and a Stat Graph). Pick one with **Advisor Look** or the Look button.
- **Stats for Nerds** on each pick: every number, the stat table, the **Character Sheet** table (Health, Mana, Attack Power, crit, Armor, now and with the item) and **How It's Worked Out**.
- On a controller: X Stats for Nerds, Y Search Auction House, LB / RB the other choices for the slot.

### Bag slots
- **A green plus** in a corner of bag and bank slots that hold an upgrade, on Daylight UI's bags. **Bag Corner** moves it to the corner you like.
- **Missing Enchants** (off by default): a small mark on each character-window slot whose item can take an enchant and has none, on Daylight UI's character window or the game's. Which items can take one comes from the game's own data.
- **Best Gear in Bags** (off by default): a list beside the open bag of what to equip from it. Click a row to equip the item, out of combat; pointing at a row dims every other item in the bag. Works with Daylight UI's bags and the game's.

### Spec and Weights
- **Stat Weights Page:** a box for each stat; only the ones you change are yours, the rest keep following Glowey's recommendation.
- **Custom weights:** pick **Custom** in Spec for one full set of weights per class, with a box for every stat the game's items carry (Bonus Armor, weapon skills, creature bonuses, professions). **Based On** sets what unset stats follow.
- **Found from your talents:** the tree with the most points. Before your first talent point a Leveling profile is used. Or pick a spec yourself.
- **Upgrades are measured against the best you own** for that slot, worn or in your bags, so it never suggests buying something worse than what you already carry.
- **Smallest Gain to Show** (3% to start) leaves out upgrades too small to care about; **Best Armor Type Only** leaves out armor lighter than the heaviest your class wears.
- **Dual Wield talents count:** Dual Wield Specialization and Predator's Edge decide between a Two-Hand weapon and two One-Hand weapons.
- **Hit you do not need is not counted:** the game's own hit caps, with your hit added up from your gear and talents.
- **Quest rewards:** when a quest gives a choice, a chat line names the best reward for you.
- **Chat Alert:** one quiet line when the Auction House has a better buy for a slot than last time.

---

## What it needs

- Nothing else: **Daylight UI** 2.1 or later is optional.
- For the Upgrades for Sale list: **a Full scan in Daylight UI's Auction House**. Without it, a full scan by another Auction House addon, or the window's own **Scan the Auction House**.
- For the bag mark: Daylight UI's bags.

---

## About the numbers

Stat weights are **a starting point, not a final answer**, and can be wrong for your build. Level 60 weights for many specs are derived from the stat weight presets of the [WoWSims](https://wowsims.com) simulator for WoW: Forever ([github.com/wowsims/forever](https://github.com/wowsims/forever), MIT License, Copyright (c) 2022 wowsims team; the notice ships in `CREDITS.md`). The rest, and all weights below level 60, are our own.

---

## What it does not do yet

- **Weapon speed** counts only as a small preference for dual-wield rogues and Fury warriors; DPS decides.
- **Talents (besides Dual Wield), procs, Use effects, some Equip effects, set bonuses, enchants and gems** are not counted: an item is the sum of its plain stats. An item with an effect that is not counted says so on its tooltip, and has a * in the list.
- **Your bank and your other characters** do not count as owned: only what you wear and carry.
- No second spec to follow.
- **No mark on quest reward tiles:** the best reward is named in chat and on its tooltip.
- **The chat alert** speaks when the list is scored, which is while the Upgrades for Sale window is up.
- **Other gear addons:** only Polestar's own marks can be switched off for you. With Pawn, Forever Leveling BiS or CheapUpgrades, both show unless you switch theirs off in their options.
- Shown next to another gear addon's advice, the two can disagree: they use different weights.

---

## In your language
Glowey's Gear speaks German, French, Spanish, Russian, Korean and Simplified Chinese (machine drafts, corrections welcome; words the game already translates use the game's own wording).

---

## How to use it

- **Settings:** with Daylight UI, its options > **Plugins > Glowey's Gear** (Daylight UI before 3.0.1 with two or more of Glowey's addons: **Plugins > Glowey's > Gear**). Without it, the Glowey's Addons window: **/glowey**.
- **The list:** run a Full scan in Daylight UI's Auction House, then `/gear`.
- **Controller:** the window, the welcome and the tour work with a controller.
- **Newer Version Alert** (on by default): Gear shares its version number with Glowey's Gear in the guild and group through hidden addon messages, and says once in chat when a newer one is out. Off: nothing is sent or heard.
- **Help** on the settings page: **Retake Tour** and **What's New** (with **Start Tour** for the latest changes).

---

*Copyright (c) 2026 Glowey. All rights reserved. Free to download and play with. Stat weights derived from WoWSims are used under the MIT License.*
