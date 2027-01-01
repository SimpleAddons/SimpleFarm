# SimpleFarm

**Pick a farm, follow a loop, and see what you brought home.** SimpleFarm is a standalone farming planner and session tracker for World of Warcraft Forever. It works from your first run and uses your own results to help you choose where to go next.

## SimpleFarm v0.7.3

- Press **M** to follow a preview or active route on the WoW zone map. **World: On** controls this overlay separately from the minimap. Numbered stops, heat maps and hunter sightings work with the standard map and OpenMap's stitched view.
- **Rare Drops > Pet** opens on nine companion drops. Choose **Hunter rares**, **All hunters** or **Hunter elites** to switch lists. Search by name, family, zone or NPC ID.
- Click a mapped hunter beast to open its search map. Cyan marks reported locations. Gold numbers suggest a search order. A single location gets an X. Check Beast Lore to confirm tameability.
- Outdoor locations are mapped for 607 of 690 hunter entries. The guide includes Matriarch Bristlefur in Elwynn Forest. Database-only entries can lack confirmed live spawns.

- Choose **Mount** for Deathcharger's Reins and the two Zul'Gurub mounts. Select an entry for the boss and instance. Use **Track hunt** to record credited kills and loot.
- Choose **Fishing** for The 1 Ring, contest fish and other catches. Preview schools for Deviate Fish and Stonescale Eel. Open-water catches list reported waters.
- Search loops connect reported locations. A single location gets a pin. Check terrain and current spawns as you go.
- Track Oozing Bags or Big-mouth Clams separately from the pet or pearl inside. See Drop-Sources.txt for data sources and tracking limits.
- Preview camps with heat maps or spawn pins. Start a loop where there are enough mapped stops. Your current zone comes first, then camps rank by spawn density. Drop odds vary.
- Open **Map > AH value > Scan full AH** at the Auction House to compare priced farm targets in one scan. Watch the progress bar, filter by category and choose **Plan farm**. Route totals assume one item per priced stop before fees.
- Right-click a numbered stop in Edit mode to delete it. **Undo last** removes the newest stop. **Clear map** ends navigation and removes overlays while preserving saved routes.
- Find saved loops under **History > Routes**. Favorites stays on the main bar.
- Item names use rarity colors. Rare Drops now uses a separate item tooltip to avoid a crash with Auctionator.

## Where should I grind at my level?

Type **/sfarm level** to see recommended hunting areas for levels 1 to 60. Pick **Easier**, **Near level** or **Higher** to match your pace. Each card shows the zone, target mob, level range and coordinates. Your current zone gets first consideration.

- **Heat map** shows the hunting area in amber. Hover to see the target, or turn on **Show route** to see the loop.
- **Start loop** starts recording and guides you between stops. Turn on **Mini** to follow along on your minimap.
- **Compare your runs** with XP per hour, kills per hour, XP remaining and estimated time to level. Save a separate run for each camp. Runs with at least five minutes, one kill and positive XP qualify for your personal rankings.

The map uses recorded spawn locations. Check terrain and competition when you arrive. XP includes quests and rested bonuses earned during your session.

## Get a heads-up while gathering

Open **Settings > Harvest alerts** to choose a glow, a ding or both. Herbs glow green, ore glows blue and skinnable creatures glow gold. The ding sounds when a detected target is in range. Both options start enabled, and you can switch them off independently.

## First farm in a minute

1. Type `/sfarm` or `/simplefarm` and open **Map**.
2. Click **Find a farm** for a suggestion, or click the button under **Farm target** to search for a material, item ID, recipe or drop. Try Black Lotus or Silk Cloth.
3. Choose a recommended zone. Hover over numbered stops, pins and route lines to inspect them. Use **+** and **-** to zoom, then drag to pan.
4. Click **Start route**. The compact tracker records your run. With **Mini: On**, the minimap shows the nearby loop and a green dotted line toward your next stop once you reach the zone.
5. Click **Stop route** on the planner to finish navigation and recording. Open **History** to review a run, or **Routes** to load its trail.

## Which route should I use?

- **Efficient** favors dense clusters and shorter travel. Choose a target such as Mithril Ore when you want more of one material.
- **Gold** focuses on coins looted in the field. It compares recorded coin loot per hour in zones with kills and at least a minute of tracked time. Until you have a sample, it uses mapped concentrations of cloth-dropping enemies to suggest camps. A density estimate tells you where to look. It cannot tell you how many mobs are alive or how many other players are there.
- **AH value** compares potential resale value. Open the Auction House, choose a target, then click **AH value** and **Scan at AH**. SimpleFarm uses its own recent price observations and falls back to vendor prices when available. The sample loop assumes one item per priced stop. Check **Session** for your recorded results.
- **Mixed** includes nearby herbs and ore. To give both equal priority, clear the target with the **X** beside its name, then choose **Mixed**.
- **Custom** lets you edit a loop. Click the map to add a stop and right-click to undo. Use **Forward** or **Reverse** to change direction before saving.

## Level a profession

Click **Level profession**, choose **Herbalism**, **Mining**, **Skinning** or **Fishing**, enter your current skill from 1 to 300, and click **Build leveling route**. Enter your new rank as you progress.

Herbalism and Mining focus on recently unlocked nodes. Skinning points you to mapped beasts near your skill range. Fishing recommends waters by skill and shows known pools. Open-water catches can also help you level.

## Make the map yours

Toggle target spots, herbs, ore, fishing pools, treasure, hotspots and the route independently. Adjust heat intensity or hide the overlays and follow just the numbered path. Use **Current zone** to stay nearby, or **All zones** to compare destinations.

For rare drops, hover over a stop to see possible enemies and the available drop data. Forever observations and Classic estimates are labeled separately. Markers show known locations. Direct lines between stops may cross difficult terrain, so edit the loop to suit your character.

## Keep the routes you like

- Click **Favorite** beside **Forward** to save a suggested or edited loop. Open **Favorites** to load it again.
- Open **History > Routes** for saved loops, the current trail and recorded runs. Use **+ Fav** to keep a copy of a trail.
- Click **Rename**, enter a name such as *Winterspring - Black Lotus*, and press Enter. To remove one trail, click **Delete** and then **Confirm**. Earnings stay in History.

## Track a session without a route

Open **Session** and click **Resume** to record while exploring freely. Use the compact tracker to monitor the timer, harvests, kills and items. The red dot shows when recording is active. Use **Settings** to choose your tracker metrics.

The session dashboard shows loot quantities, coin, estimated loot value, value per hour, kills, harvests, XP and lap progress. **History** lets you search previous runs, compare results, and review hotspots and drops. Item values are estimates until the items sell. Unpriced items are flagged.

## Commands

| Command | Opens |
| --- | --- |
| `/sfarm` or `/simplefarm` | Toggle SimpleFarm |
| `/sfarm map` | Farming planner |
| `/sfarm session` | Current session |
| `/sfarm tracker` | Compact tracker |
| `/sfarm routes` | Saved loops and recorded trails |

## Installation

Install through CurseForge or extract the ZIP so `Interface/AddOns/SimpleFarm/SimpleFarm.toc` is directly inside the SimpleFarm folder. Restart the client after installing or updating. Session and route data are saved per character.

[Source on GitHub](https://github.com/SimpleAddons/SimpleFarm) | [Follow SimpleAddons on X](https://x.com/scruffycitytv) | [Support on Ko-fi](https://ko-fi.com/simpleaddons)

## Data and credits

SimpleFarm includes local gathering, creature, fishing and loot references. Coverage varies by zone and server build. See [atlas sources](https://github.com/SimpleAddons/SimpleFarm/blob/main/Atlas-Notices.txt), [gathering credits](https://github.com/SimpleAddons/SimpleFarm/blob/main/Gathering-Notices.txt), [map credits](https://github.com/SimpleAddons/SimpleFarm/blob/main/OpenMap-MIT.txt) and [font license](https://github.com/SimpleAddons/SimpleFarm/blob/main/Media/PT-Serif-OFL.txt) for source and licensing details.
