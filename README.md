# SimpleFarm

**Pick a farm, follow a loop, and see what you brought home.** SimpleFarm is a standalone farming planner and session tracker for World of Warcraft Forever. It works from your first run and uses your own results to help you choose where to go next.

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
- Open **Routes** for saved loops, the current trail and recorded runs. Use **+ Fav** to keep a copy of a trail.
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
