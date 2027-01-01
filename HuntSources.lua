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

H.extra[2850]={[1418]={458,365,536,155,597,269,597,294}}
target(-2850,"Broken Tooth","Pet","Rare cat in Badlands. Target the beast to log a sighting.").hunter=true
outdoor(-2850,1418,2850,"Broken Tooth",37,37)
H.extra[5807]={[1412]={516,274}}
target(-5807,"The Rake","Pet","Rare cat in Mulgore. Target the beast to log a sighting.").hunter=true
outdoor(-5807,1412,5807,"The Rake",10,10)
H.extra[5828]={[1413]={620,333}}
target(-5828,"Humar the Pridelord","Pet","Rare cat in The Barrens. Target the beast to log a sighting.").hunter=true
outdoor(-5828,1413,5828,"Humar the Pridelord",23,23)
H.extra[5865]={[1413]={496,158}}
target(-5865,"Dishu","Pet","Rare cat in The Barrens. Target the beast to log a sighting.").hunter=true
outdoor(-5865,1413,5865,"Dishu",13,13)
H.extra[1132]={[1426]={335,438,341,426,342,418}}
target(-1132,"Timber","Pet","Rare wolf in Dun Morogh. Target the beast to log a sighting.").hunter=true
outdoor(-1132,1426,1132,"Timber",10,10)
H.extra[521]={[1431]={200,264,296,298,383,253,612,228,620,249,645,268,673,268,706,266}}
target(-521,"Lupos","Pet","Rare wolf in Duskwood. Target the beast to log a sighting.").hunter=true
outdoor(-521,1431,521,"Lupos",23,23)
H.extra[14222]={[1416]={302,721}}
target(-14222,"Araga","Pet","Rare cat in Alterac Mountains. Target the beast to log a sighting.").hunter=true
outdoor(-14222,1416,14222,"Araga",35,35)
H.extra[8211]={[1425]={119,537}}
target(-8211,"Old Cliff Jumper","Pet","Rare wolf in The Hinterlands. Target the beast to log a sighting.").hunter=true
outdoor(-8211,1425,8211,"Old Cliff Jumper",42,42)
H.extra[5356]={[1444]={802,396}}
target(-5356,"Snarler","Pet","Rare wolf in Feralas. Target the beast to log a sighting.").hunter=true
outdoor(-5356,1444,5356,"Snarler",42,42)
H.extra[10077]={[1428]={755,329,815,567,827,304,874,504}}
target(-10077,"Deathmaw","Pet","Rare wolf in Burning Steppes. Target the beast to log a sighting.").hunter=true
outdoor(-10077,1428,10077,"Deathmaw",53,53)
H.extra[3068]={[1412]={491,487}}
target(-3068,"Mazzranache","Pet","Rare tallstrider in Mulgore. Target the beast to log a sighting.").hunter=true
outdoor(-3068,1412,3068,"Mazzranache",9,9)
H.extra[10200]={[1452]={511,108}}
target(-10200,"Rak'shiri","Pet","Rare cat in Winterspring. Target the beast to log a sighting.").hunter=true
outdoor(-10200,1452,10200,"Rak'shiri",57,57)
H.extra[14228]={[1443]={613,289}}
target(-14228,"Giggler","Pet","Rare hyena in Desolace. Target the beast to log a sighting.").hunter=true
outdoor(-14228,1443,14228,"Giggler",34,34)
H.extra[10357]={[1420]={429,676}}
target(-10357,"Ressan the Needler","Pet","Rare bat in Tirisfal Glades. Target the beast to log a sighting.").hunter=true
outdoor(-10357,1420,10357,"Ressan the Needler",11,11)
H.extra[462]={[1436]={368,625,406,605,442,462,454,440,457,601,461,577,468,442,506,436,511,238,548,232,615,739,620,755,626,742,632,570,639,582,655,587}}
target(-462,"Vultros","Pet","Rare carrion bird in Westfall. Target the beast to log a sighting.").hunter=true
outdoor(-462,1436,462,"Vultros",26,26)
H.extra[2175]={[1439]={403,405}}
target(-2175,"Shadowclaw","Pet","Rare cat in Darkshore. Target the beast to log a sighting.").hunter=true
outdoor(-2175,1439,2175,"Shadowclaw",13,13)
H.extra[5937]={[1441]={706,729}}
target(-5937,"Vile Sting","Pet","Rare scorpid in Thousand Needles. Target the beast to log a sighting.").hunter=true
outdoor(-5937,1441,5937,"Vile Sting",35,35)
H.extra[8300]={[1419]={471,371,586,356,602,354,602,380,608,390,615,351,615,366}}
target(-8300,"Ravage","Pet","Rare hyena in Blasted Lands. Target the beast to log a sighting.").hunter=true
outdoor(-8300,1419,8300,"Ravage",51,51)
H.extra[14268]={[1432]={626,785,746,708,747,669,777,749}}
target(-14268,"Lord Condar","Pet","Rare carrion bird in Loch Modan. Target the beast to log a sighting.").hunter=true
outdoor(-14268,1432,14268,"Lord Condar",16,16)
H.extra[14280]={[1424]={860,399}}
target(-14280,"Big Samras","Pet","Rare bear in Hillsbrad Foothills. Target the beast to log a sighting.").hunter=true
outdoor(-14280,1424,14280,"Big Samras",27,27)
H.extra[8213]={[1425]={815,492}}
target(-8213,"Ironback","Pet","Rare turtle in The Hinterlands. Target the beast to log a sighting.").hunter=true
outdoor(-8213,1425,8213,"Ironback",51,51)

H.extra[471]={[1429]={621,480}}
target(-471,"Mother Fang","Pet","Elite spider in Elwynn Forest. Target the beast to log a sighting.").hunter=true
outdoor(-471,1429,471,"Mother Fang",10,10)
H.extra[574]={[1431]={864,476}}
target(-574,"Naraxis","Pet","Rare spider in Duskwood. Target the beast to log a sighting.").hunter=true
outdoor(-574,1431,574,"Naraxis",27,27)
H.extra[616]={[1433]={521,326,525,431,583,483}}
target(-616,"Chatter","Pet","Rare spider in Redridge Mountains. Target the beast to log a sighting.").hunter=true
outdoor(-616,1433,616,"Chatter",23,23)
H.extra[1112]={[1437]={473,592}}
target(-1112,"Leech Widow","Pet","Rare spider in Wetlands. Target the beast to log a sighting.").hunter=true
outdoor(-1112,1437,1112,"Leech Widow",24,24)
H.extra[1130]={[1426]={528,585,556,585,594,584,626,584}}
target(-1130,"Bjarn","Pet","Rare bear in Dun Morogh. Target the beast to log a sighting.").hunter=true
outdoor(-1130,1426,1130,"Bjarn",12,12)
H.extra[1140]={[1437]={699,292}}
target(-1140,"Razormaw Matriarch","Pet","Rare raptor in Wetlands. Target the beast to log a sighting.").hunter=true
outdoor(-1140,1437,1140,"Razormaw Matriarch",31,31)
H.extra[2172]={[1439]={348,873}}
target(-2172,"Strider Clutchmother","Pet","Rare tallstrider in Darkshore. Target the beast to log a sighting.").hunter=true
outdoor(-2172,1439,2172,"Strider Clutchmother",20,20)
H.extra[2476]={[1432]={589,311,603,396}}
target(-2476,"Large Loch Crocolisk","Pet","Rare crocolisk in Loch Modan. Target the beast to log a sighting.").hunter=true
outdoor(-2476,1432,2476,"Large Loch Crocolisk",22,22)
H.extra[2753]={[1418]={389,680,462,743,558,678}}
target(-2753,"Barnabus","Pet","Rare wolf in Badlands. Target the beast to log a sighting.").hunter=true
outdoor(-2753,1418,2753,"Barnabus",38,38)
H.extra[2931]={[1418]={345,537,354,665,561,617}}
target(-2931,"Zaricotl","Pet","Rare carrion bird in Badlands. Target the beast to log a sighting.").hunter=true
outdoor(-2931,1418,2931,"Zaricotl",55,55)
H.extra[3581]={[1453]={711,680,712,488}}
target(-3581,"Sewer Beast","Pet","Rare crocolisk in Stormwind City. Target the beast to log a sighting.").hunter=true
outdoor(-3581,1453,3581,"Sewer Beast",50,50)
H.extra[4380]={[1445]={312,204}}
target(-4380,"Darkmist Widow","Pet","Rare spider in Dustwallow Marsh. Target the beast to log a sighting.").hunter=true
outdoor(-4380,1445,4380,"Darkmist Widow",40,40)
target(-4425,"Blind Hunter","Pet","Razorfen Kraul - rare bat inside the dungeon. Level 32. Target it to log a sighting.").hunter=true
H.extra[5349]={[1444]={448,250}}
target(-5349,"Arash-ethis","Pet","Rare wind serpent in Feralas. Target the beast to log a sighting.").hunter=true
outdoor(-5349,1444,5349,"Arash-ethis",49,49)
H.extra[5352]={[1444]={595,594}}
target(-5352,"Old Grizzlegut","Pet","Rare bear in Feralas. Target the beast to log a sighting.").hunter=true
outdoor(-5352,1444,5352,"Old Grizzlegut",43,43)
H.extra[5823]={[1411]={365,497}}
target(-5823,"Death Flayer","Pet","Rare scorpid in Durotar. Target the beast to log a sighting.").hunter=true
outdoor(-5823,1411,5823,"Death Flayer",11,11)
H.extra[5829]={[1413]={412,222}}
target(-5829,"Snort the Heckler","Pet","Rare hyena in The Barrens. Target the beast to log a sighting.").hunter=true
outdoor(-5829,1413,5829,"Snort the Heckler",17,17)
H.extra[5834]={[1413]={448,641}}
target(-5834,"Azzere the Skyblade","Pet","Rare wind serpent in The Barrens. Target the beast to log a sighting.").hunter=true
outdoor(-5834,1413,5834,"Azzere the Skyblade",25,25)
H.extra[5842]={[1413]={596,83}}
target(-5842,"Takk the Leaper","Pet","Rare raptor in The Barrens. Target the beast to log a sighting.").hunter=true
outdoor(-5842,1413,5842,"Takk the Leaper",19,19)
H.extra[6585]={[1449]={685,127}}
target(-6585,"Uhk'loc","Pet","Rare gorilla in Un'Goro Crater. Target the beast to log a sighting.").hunter=true
outdoor(-6585,1449,6585,"Uhk'loc",53,53)
H.extra[8207]={[1446]={494,360}}
target(-8207,"Greater Firebird","Pet","Rare carrion bird in Tanaris. Target the beast to log a sighting.").hunter=true
outdoor(-8207,1446,8207,"Greater Firebird",46,46)
H.extra[8208]={[1446]={523,333}}
target(-8208,"Murderous Blisterpaw","Pet","Rare hyena in Tanaris. Target the beast to log a sighting.").hunter=true
outdoor(-8208,1446,8208,"Murderous Blisterpaw",43,43)
H.extra[8277]={[1427]={303,730,350,280,530,709,598,293,619,732}}
target(-8277,"Rekk'tilac","Pet","Rare spider in Searing Gorge. Target the beast to log a sighting.").hunter=true
outdoor(-8277,1427,8277,"Rekk'tilac",48,48)
H.extra[8299]={[1419]={602,376}}
target(-8299,"Spiteflayer","Pet","Rare carrion bird in Blasted Lands. Target the beast to log a sighting.").hunter=true
outdoor(-8299,1419,8299,"Spiteflayer",52,52)
H.extra[8301]={[1419]={476,357,540,357,609,354}}
target(-8301,"Clack the Reaver","Pet","Rare scorpid in Blasted Lands. Target the beast to log a sighting.").hunter=true
outdoor(-8301,1419,8301,"Clack the Reaver",53,53)
H.extra[8303]={[1419]={576,302}}
target(-8303,"Grunter","Pet","Rare boar in Blasted Lands. Target the beast to log a sighting.").hunter=true
outdoor(-8303,1419,8303,"Grunter",50,50)
H.extra[10359]={[1420]={882,514}}
target(-10359,"Sri'skulk","Pet","Rare spider in Tirisfal Glades. Target the beast to log a sighting.").hunter=true
outdoor(-10359,1420,10359,"Sri'skulk",13,13)
H.extra[10644]={[1440]={209,369,268,184}}
target(-10644,"Mist Howler","Pet","Rare wolf in Ashenvale. Target the beast to log a sighting.").hunter=true
outdoor(-10644,1440,10644,"Mist Howler",22,22)
H.extra[12037]={[1440]={834,485}}
target(-12037,"Ursol'lok","Pet","Rare bear in Ashenvale. Target the beast to log a sighting.").hunter=true
outdoor(-12037,1440,12037,"Ursol'lok",31,31)
H.extra[12431]={[1421]={595,76}}
target(-12431,"Gorefang","Pet","Rare wolf in Silverpine Forest. Target the beast to log a sighting.").hunter=true
outdoor(-12431,1421,12431,"Gorefang",13,13)
H.extra[12432]={[1421]={538,519}}
target(-12432,"Old Vicejaw","Pet","Rare bear in Silverpine Forest. Target the beast to log a sighting.").hunter=true
outdoor(-12432,1421,12432,"Old Vicejaw",14,14)
H.extra[12433]={[1421]={357,82}}
target(-12433,"Krethis Shadowspinner","Pet","Rare spider in Silverpine Forest. Target the beast to log a sighting.").hunter=true
outdoor(-12433,1421,12433,"Krethis Shadowspinner",15,15)
H.extra[14223]={[1416]={373,198}}
target(-14223,"Cranky Benj","Pet","Rare turtle in Alterac Mountains. Target the beast to log a sighting.").hunter=true
outdoor(-14223,1416,14223,"Cranky Benj",32,32)
H.extra[14232]={[1445]={473,184}}
target(-14232,"Dart","Pet","Rare raptor in Dustwallow Marsh. Target the beast to log a sighting.").hunter=true
outdoor(-14232,1445,14232,"Dart",38,38)
H.extra[14233]={[1445]={378,503,424,550,441,502,473,546,491,573}}
target(-14233,"Ripscale","Pet","Rare crocolisk in Dustwallow Marsh. Target the beast to log a sighting.").hunter=true
outdoor(-14233,1445,14233,"Ripscale",39,39)
H.extra[14234]={[1445]={520,629}}
target(-14234,"Hayoc","Pet","Rare wind serpent in Dustwallow Marsh. Target the beast to log a sighting.").hunter=true
outdoor(-14234,1445,14234,"Hayoc",41,41)
H.extra[14266]={[1432]={781,524}}
target(-14266,"Shanda the Spinner","Pet","Rare spider in Loch Modan. Target the beast to log a sighting.").hunter=true
outdoor(-14266,1432,14266,"Shanda the Spinner",19,19)
H.extra[14279]={[1424]={386,584}}
target(-14279,"Creepthess","Pet","Rare spider in Hillsbrad Foothills. Target the beast to log a sighting.").hunter=true
outdoor(-14279,1424,14279,"Creepthess",24,24)
H.extra[14339]={[1448]={479,748,483,782,500,771,562,893}}
target(-14339,"Death Howl","Pet","Rare wolf in Felwood. Target the beast to log a sighting.").hunter=true
outdoor(-14339,1448,14339,"Death Howl",49,49)
H.extra[14343]={[1448]={502,328}}
target(-14343,"Olm the Wise","Pet","Rare owl in Felwood. Target the beast to log a sighting.").hunter=true
outdoor(-14343,1448,14343,"Olm the Wise",52,52)
H.extra[14344]={[1448]={398,803,422,752,433,766,470,840}}
target(-14344,"Mongress","Pet","Rare bear in Felwood. Target the beast to log a sighting.").hunter=true
outdoor(-14344,1448,14344,"Mongress",50,50)
H.extra[14430]={[1438]={582,766}}
target(-14430,"Duskstalker","Pet","Rare cat in Teldrassil. Target the beast to log a sighting.").hunter=true
outdoor(-14430,1438,14430,"Duskstalker",9,9)
H.extra[14472]={[1451]={393,554}}
target(-14472,"Gretheer","Pet","Rare spider in Silithus. Target the beast to log a sighting.").hunter=true
outdoor(-14472,1451,14472,"Gretheer",57,57)
H.extra[14476]={[1451]={632,167}}
target(-14476,"Krellack","Pet","Rare scorpid in Silithus. Target the beast to log a sighting.").hunter=true
outdoor(-14476,1451,14476,"Krellack",56,56)
H.extra[14491]={[1434]={381,611}}
target(-14491,"Kurmokk","Pet","Rare gorilla in Stranglethorn Vale. Target the beast to log a sighting.").hunter=true
outdoor(-14491,1434,14491,"Kurmokk",42,42)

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
H.extra[5846]={[1427]={380,320,399,545,412,233,431,404,580,419}}
outdoor(252859,1427,5846,"Dark Iron Taskmaster",47,48)
target(252866,"Pattern: Blue Suede Gloves","Recipe","Felwood - Deadwood Warrior.")
H.extra[7153]={[1448]={484,914}}
outdoor(252866,1448,7153,"Deadwood Warrior",48,49)
target(252890,"Pattern: Blue Suede Hat","Recipe","Winterspring - Winterfall Den Watcher.")
H.extra[7440]={[1452]={303,363,305,369,306,356,416,426,670,345}}
outdoor(252890,1452,7440,"Winterfall Den Watcher",55,56)
target(7290,"Pattern: Red Whelp Gloves","Recipe","Dragonmaw Scouts in Wetlands. Wenna Silkbeard also sells this pattern.")
outdoor(7290,1437,2103,"Dragonmaw Scout",23,24)
target(1404,"Tidal Charm","Gear","Arathi Highlands - check underwater around the wrecks in Faldir's Cove.")
H.extra[2779]={[1417]={216,860,220,840,230,850,260,830}}
outdoor(1404,1417,2779,"Prince Nazjak",41,41)
target(5079,"Cold Basilisk Eye","Gear","Stranglethorn Vale - Cold Eye Basilisk.")
H.extra[690]={[1434]={288,388,365,412}}
outdoor(5079,1434,690,"Cold Eye Basilisk",39,40)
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
H.extra[4388]={[1445]={460,314,526,418,610,476}}
outdoor(13926,1445,4388,"Young Murk Thresher",39,41)
target(13422,"Stonescale Eel","Fishing","Azshara, Tanaris, Feralas - Coastal fishing. Compare catches per hour.")
target(6522,"Deviate Fish","Fishing","The Barrens - Check oasis fishing pools. Separate from the cooking recipe.")
target(2555,"Recipe: Swiftness Potion","Recipe","World drop. Narg in Elwynn and Uruson in Teldrassil are two reported sources among many.")
H.extra[79]={[1429]={409,775}}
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
    if t.hunter then
        t.source="Hunter Pet"
    elseif t.kind=="Pet" then
        t.source="Companion Pet"
    end
    if t.hunter and next(t.zones) then
        local level=t.zones[next(t.zones)][1][3]
        t.note="Level "..level.." - "..t.note
    end
    if t.kind=="Mount" or t.hunter or t.sourceID==2779 then t.personal=true end
    t.sweep=t.hunter or t.sourceID==2779
end
