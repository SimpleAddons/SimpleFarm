-- Source-specific hunts. Negative keys are NPCs and never enter the item API.
local _,ns=...
local H=ns.Hunts
local function target(id,name,kind,note)
    local t={name=name,kind=kind,note=note,zones={},example=""}
    H.items[id]=t
    return t
end

local function source(id,label,npc,place)
    local t=H.items[id]
    t.source=label
    t.sourceID=npc
    if place then t.note=place end
end

local function outdoor(id,z,npc,name,lo,hi)
    local t=H.items[id]
    local pack=t.zones[z] or {}
    t.zones[z]=pack
    pack[#pack+1]={npc,name,lo,hi}
end



H.extra[5846]={[1427]={380,320,399,545,412,233,431,404,580,419}}
H.extra[7153]={[1448]={484,914}}
H.extra[7440]={[1452]={303,363,305,369,306,356,416,426,670,345}}
H.extra[2779]={[1417]={216,860,220,840,230,850,260,830}}
H.extra[690]={[1434]={288,388,365,412}}
H.extra[4388]={[1445]={460,314,526,418,610,476}}
H.extra[79]={[1429]={409,775}}
target(8350,"The 1 Ring","Fishing","Open water in Stormwind, Orgrimmar, Ironforge, Darnassus, Undercity, The Barrens or Loch Modan. No specific pool required.")
target(6360,"Steelscale Crushfish","Fishing","Wetlands open water. Additional Classic reports include Hillsbrad Foothills and Ashenvale.")
target(19808,"Rockhide Strongfish","Fishing","Stranglethorn Vale - Fish Schools of Tastyfish during the fishing contest.")
target(19805,"Keefer's Angelfish","Fishing","Stranglethorn Vale - Fish Schools of Tastyfish during the fishing contest.")
target(19806,"Dezian Queenfish","Fishing","Stranglethorn Vale - Fish Schools of Tastyfish during the fishing contest.")
target(252886,"Pattern: Blue Suede Belt","Recipe","Azshara - Spitelash Battlemaster.")
outdoor(252886,1447,7885,"Spitelash Battlemaster",53,54)
target(250980,"Recipe: Superior Spellblasting Potion","Recipe","Azshara - Spitelash Screamer.")
outdoor(250980,1447,6193,"Spitelash Screamer",47,48)
target(252859,"Pattern: Blue Suede Shoes","Recipe","Searing Gorge - Dark Iron Taskmaster.")
outdoor(252859,1427,5846,"Dark Iron Taskmaster",47,48)
target(252866,"Pattern: Blue Suede Gloves","Recipe","Felwood - Deadwood Warrior.")
outdoor(252866,1448,7153,"Deadwood Warrior",48,49)
target(252890,"Pattern: Blue Suede Hat","Recipe","Winterspring - Winterfall Den Watcher.")
outdoor(252890,1452,7440,"Winterfall Den Watcher",55,56)
target(7290,"Pattern: Red Whelp Gloves","Recipe","Dragonmaw Scouts in Wetlands. Wenna Silkbeard also sells this pattern.")
outdoor(7290,1437,2103,"Dragonmaw Scout",23,24)
target(1404,"Tidal Charm","Gear","Arathi Highlands - check underwater around the wrecks in Faldir's Cove.")
outdoor(1404,1417,2779,"Prince Nazjak",41,41)
target(5079,"Cold Basilisk Eye","Gear","Stranglethorn Vale - Cold Eye Basilisk.")
outdoor(5079,1434,690,"Cold Eye Basilisk",39,40)
-- Companion loot uses positive item IDs, never the hunter NPC records.
target(8490,"Cat Carrier (Siamese)","Pet","The Deadmines - kill Cookie on the ship for a chance at the Siamese.")
source(8490,"Boss: Cookie",645)
local function inside(id,zone,low,high)
    local t=H.items[id]
    t.instance,t.minLevel,t.maxLevel=zone,low,high
end
inside(8490,1436,20,20)
inside(8492,1436,19,20)
H.items[8492].bosses={[657]=true}
H.items[8491].note="Farm Dalaran guards and casters near Dalaran. They are friendly to Alliance players. Look for the Black Tabby on the neutral AH too."
H.items[8492].note="The Deadmines - clear Defias Pirates on the way to the ship."
H.items[8494].note="Search the Bloodsail ships and camps south of Booty Bay in Stranglethorn Vale."
H.items[8498].note="Hunt Dreaming Whelps in the Swamp of Sorrows."
H.items[8499].note="Farm Red, Flamesnorting and Crimson Whelps in the Wetlands."
H.items[10822].note="Farm Scalding Whelps in the Badlands or Searing Whelps in Dustwallow Marsh."
target(268503,"Tiny Azure Whelpling","Pet","Search near Mazthoril in Winterspring. Watch for elite dragons while farming the whelps.")
outdoor(268503,1452,10659,"Cobalt Whelp",54,55)
outdoor(268503,1452,10660,"Cobalt Broodling",55,56)
outdoor(268503,1452,10661,"Spell Eater",54,56)
H.extra[10659]={[1452]={546,530,578,517}}
H.extra[10660]={[1452]={578,517}}
H.extra[10661]={[1452]={563,510}}

target(20769,"Disgusting Oozeling","Pet","Felwood - Tainted and Vile Oozes can drop Oozing Bags. Open each bag for a chance at the pet.")
outdoor(20769,1448,7092,"Tainted Ooze",51,52)
outdoor(20769,1448,7093,"Vile Ooze",53,53)
target(1935,"Assassin's Blade","Gear","Shadowfang Keep - Lupine Horror and Shadowfang Darksoul.")
target(1974,"Mindthrust Bracers","Gear","Shadowfang Keep - Lupine Horror and Shadowfang Darksoul.")
target(9429,"Miner's Hat of the Deep","Gear","Uldaman - Stonevault Brawlers and Stone Stewards.")
target(9423,"The Jackhammer","Gear","Uldaman - Shadowforge Ambushers and Stonevault Brawlers.")
target(19258,"Ace of Warlords","Material","Dire Maul North")
target(19276,"Ace of Portals","Material","Scholomance")
target(19227,"Ace of Beasts","Material","Upper Blackrock Spire")
target(19268,"Ace of Elementals","Material","Multiple bosses: Hydrospawn in Dire Maul East, Lord Incendius in Blackrock Depths and elemental invasion bosses.")
target(13335,"Deathcharger's Reins","Mount","Stratholme")
target(19902,"Swift Zulian Tiger","Mount","Zul'Gurub")
target(19872,"Swift Razzashi Raptor","Mount","Zul'Gurub")
target(7070,"Elemental Water","Material","Arathi Highlands and Stranglethorn Vale. Other sources also exist.")
outdoor(7070,1417,2761,"Cresting Exile",38,39)
target(13926,"Golden Pearl","Material","Dustwallow Marsh - loot Big-mouth Clams from Young Murk Threshers. Open them for a chance at a pearl.")
outdoor(13926,1445,4388,"Young Murk Thresher",39,41)
target(13422,"Stonescale Eel","Fishing","Azshara, Tanaris, Feralas - Coastal fishing. Compare catches per hour.")
target(6522,"Deviate Fish","Fishing","The Barrens - Check oasis fishing pools. Separate from the cooking recipe.")
target(2555,"Recipe: Swiftness Potion","Recipe","World drop. Narg in Elwynn and Uruson in Teldrassil are two reported sources among many.")
outdoor(2555,1429,79,"Narg the Taskmaster",10,10)
outdoor(7070,1434,691,"Lesser Water Elemental",36,37)
outdoor(2555,1438,14428,"Uruson",7,7)
source(1404,"Named rare: Prince Nazjak",2779)
source(12838,"Dungeon rare: Bannok Grimaxe",9596,"Lower Blackrock Spire")
H.items[20769].container=20768
H.items[13926].container=7973
H.items[13422].pool=75
H.items[6522].pool=73
H.items[13422].waters={[1447]=true,[1446]=true,[1444]=true,[1434]=true}
H.items[6522].waters={[1413]=true}
H.items[8350].waters={[1453]=true,[1454]=true,[1455]=true,[1457]=true,[1458]=true,[1432]=true,[1413]=true}
H.items[6360].waters={[1437]=true,[1424]=true,[1440]=true}
for _,id in ipairs({19808,19805,19806}) do H.items[id].waters={[1434]=true} end
H.items[19268].bosses={[9017]=true,[13280]=true,[14457]=true,[14454]=true,[14464]=true,[14461]=true}
-- Dungeon trash drops have multiple sources. Count only the listed examples.
H.items[1935].bosses={[3863]=true,[3855]=true}
H.items[1974].bosses={[3863]=true,[3855]=true}
H.items[9423].bosses={[7091]=true,[4855]=true}
H.items[9429].bosses={[4855]=true,[4860]=true}
H.items[19268].example="Princess Tempestria / Baron Charr / Avalanchion / The Windreaver"


source(19258,"Boss: King Gordok",11501)
source(19276,"Boss: Darkmaster Gandling",1853)
source(19227,"Boss: The Beast",10430)
source(13335,"Boss: Baron Rivendare",10440)
source(19902,"Boss: High Priest Thekal",14509)
source(19872,"Boss: Bloodlord Mandokir",11382)
source(13519,"Boss: General Drakkisath",10363)
source(13520,"Boss: Balnazzar",10840)
source(13521,"Boss: Ras Frostwhisper",10508)
source(13522,"Boss: Gyth",10339)
source(11207,"Dungeon rare: Pyromancer Loregrain",9024)
local dungeonMobs={
    [15733]=5226,[15749]=9259,[15773]=10499,[15775]=9260,[16255]=10469,
    [16254]=10499,[16248]=10398,[16247]=10317,[15781]=8903,[8492]=657,
    [15777]=10425,[15776]=11582,[15768]=10406,[16244]=9198,[15770]=8898,
}
for id,npc in pairs(dungeonMobs) do H.items[id].bosses={[npc]=true} end

for _,t in pairs(H.items) do
    if t.kind=="Pet" then
        t.source="Companion Pet"
        t.example=t.example.." / pet drop companion"
        if t.sourceID then t.example=t.example.." / Cookie" end
    end
    if t.kind=="Mount" or t.sourceID==2779 then t.personal=true end
    t.sweep=t.sourceID==2779
end
