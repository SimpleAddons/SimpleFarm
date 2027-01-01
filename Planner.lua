local _,ns=...
local g=ns.Gathering
local P={catalog={},byKey={},layers={"herb","ore","fish","chest","drop"}}
ns.Planner=P
local function add(key,name,kind,id)
    local t={key=key,name=name,kind=kind,id=id}
    P.catalog[#P.catalog+1]=t
    P.byKey[key]=t
    t.query=(name.." "..(id or "")):lower()
end
local professions={skin="Skinning",herb="Herbalism",ore="Mining",fish="Fishing",chest="Treasure",drop="Mob drops"}
P.professions=professions
for _,k in ipairs({"herb","ore","fish","chest"}) do add(k,professions[k],k) end
local byItem={}
local function itemName(node)
    if node[2]=="ore" then
        local name=node[1]:gsub("^Ooze Covered ",""):gsub("^Small ",""):gsub("^Rich ","")
        name=name:gsub(" Vein$"," Ore"):gsub(" Deposit$"," Ore")
        return name
    end
    return node[1]
end
for key,t in pairs(g.types) do
    local id=t[3]
    local k=t[2]
    if id==0 then id=nil end
    local grouped=id and (k=="ore" or k=="herb")
    local code=k..":"..(grouped and id or key)
    if not P.byKey[code] then
        add(code,grouped and itemName(t) or t[1],k,id)
        P.byKey[code].keys={}
    end
    P.byKey[code].keys[key]=true
    P.byKey[code].query=P.byKey[code].query.." "..t[1]:lower()
    if grouped then byItem[id]=true end
end
for id,name in pairs(g.items) do
    if not byItem[id] then add("drop:"..id,name,"drop",id) end
end
table.sort(P.catalog,function(a,b) return a.name<b.name end)

-- Minimum gathering ranks from local profession reference facts.
P.skill={[1]=1,[2]=1,[3]=1,[4]=1,[5]=65,[6]=65,[7]=75,[8]=75,[9]=75,[11]=125,[12]=155,[13]=155,[15]=175,[16]=175,[17]=230,[18]=230,[19]=230,[21]=245,[23]=275,[24]=275,[28]=1,[29]=1,[30]=1,[32]=1,[33]=15,[34]=50,[35]=70,[36]=85,[37]=100,[38]=115,[39]=120,[40]=125,[42]=150,[43]=160,[44]=170,[45]=185,[46]=195,[48]=205,[49]=210,[50]=220,[51]=230,[52]=235,[53]=245,[54]=250,[57]=260,[58]=270,[59]=280,[60]=285,[61]=290,[62]=300}

-- Use the high end of a creature's level range so a camp still works
-- when its higher-level variants spawn.
local function skinRank(level)
    if level<10 then return 1 end
    if level<20 then return math.max(1,(level-10)*10) end
    return level*5
end

local function skinGoal(rank)
    local t={key="skill:skin:"..rank,kind="skin",skill=rank,keys={},zones={},
        name="Skinning "..rank,notes="Hunt mapped skinnable enemies close to your current rank."}
    local maxLevel=rank<100 and 10+math.floor(rank/10) or math.floor(rank/5)
    local minLevel=math.max(1,maxLevel-6)
    t.notes=("Skinning %d: hunt level %d-%d beasts. Kill and loot them before skinning."):format(rank,minLevel,maxLevel)
    for id,levels in pairs(g.skinLevels) do
        local mob=g.mobs[id]
        if mob and levels[2]<=maxLevel and levels[1]>=minLevel and skinRank(levels[2])<=rank then
            t.keys[id]=true
            local label=("%s  /  Level %d-%d  /  Skinning %d"):format(mob[1],levels[1],levels[2],skinRank(levels[2]))
            for z in pairs(mob) do
                if g.maps[z] then
                    local list=t.zones[z] or {}
                    t.zones[z]=list
                    list[#list+1]={mob=mob,id=id,label=label}
                end
            end
        end
    end
    return t
end

function P.levelGoal(profession,rank)
    if profession=="skin" then return skinGoal(rank) end
    if profession=="fish" then
        local keys={}
        for k,t in pairs(g.types) do if t[2]=="fish" then keys[k]=true end end
        return {kind="fish",key="skill:fish:"..rank,keys=keys,skill=rank,name="Fishing "..rank,
            notes="Fish in accessible waters. Pools are optional. Skill gains also come from successful open-water catches."}
    end
    local keys,names={},{}
    local newest=1
    for k,n in pairs(P.skill) do
        if g.types[k][2]==profession and n<=rank then newest=math.max(newest,n) end
    end
    local low=math.min(newest,rank-49)
    for k,minimum in pairs(P.skill) do
        if g.types[k][2]==profession and minimum<=rank and minimum>=low then
            keys[k]=true
            names[#names+1]=g.types[k][1].." ("..minimum..")"
        end
    end
    table.sort(names)
    return {kind=profession,keys=keys,key="skill:"..profession..":"..rank,
        name=P.professions[profession].." "..rank,skill=rank,notes=table.concat(names,", ")}
end

-- An explicit empty choice survives reloads without changing the default
-- profession for brand new characters.
local raw={key="wild",kind="wild",name="Raw gold"}
local blank={key="none",kind="none",name="Choose target"}
-- Classic camp suggestions matched to the local atlas. Zone constraints
-- prevent a mob's incidental appearances elsewhere from creating false camps.
-- Individual level bands are Classic estimates; each id must have local
-- coordinates in the specified zone. See Leveling-Notes.txt for references.
local camps={
    {1426,1,2,707}, {1426,3,4,706}, {1438,5,6,2006},
    {1420,6,7,1535}, {1411,8,9,3113}, {1411,9,10,3114},
    {1429,8,9,97,116}, {1413,11,12,3265}, {1413,12,13,3381,3266},
    {1437,20,21,1007}, {1437,21,22,1008}, {1431,23,24,202}, {1431,24,25,531},
    {1424,23,24,2266,faction="Horde"}, {1424,24,25,2267,faction="Horde"},
    {1424,26,27,2269,faction="Horde"},
    {1441,24,25,4094}, {1441,25,26,4093}, {1441,27,28,4095},
    {1424,30,31,2248}, {1424,31,32,2249}, {1424,32,33,2240}, {1424,33,34,2241},
    {1443,31,32,4634}, {1443,32,33,4632}, {1445,35,36,4358,4359},
    {1444,41,42,5253}, {1446,45,45,7805}, {1448,51,52,7092}, {1422,50,52,1791},
    {1452,54,55,7441}, {1452,57,58,7438}, {1452,56,57,7452},
    {1452,57,58,7453}, {1452,58,59,7454},
}
function P.grindGoal(level,style,faction)
    local t={key="grind:"..level..":"..style,kind="grind",level=level,keys={},zones={},
        name="Level "..level.." camps",notes="Darker clusters show more recorded spawns. Check pulls and terrain."}
    local lo=math.max(1,level-(style=="easy" and 4 or style=="hard" and 1 or 2))
    local hi=math.min(60,math.max(2,level+(style=="easy" and 0 or style=="hard" and 3 or 1)))
    if style=="hard" and level>=59 then lo=58 end
    t.low,t.high=lo,hi
    local function addMob(id,min,max,zone)
        local mob=g.mobs[id]
        if not mob or not mob[1] or mob[1]=="" or mob[1]=="The Abominable Greench" or min<lo or max>hi then return end
        for z,coords in pairs(mob) do
            if (not zone or zone==z) and g.maps[z] and type(coords)=="table" and #coords>=4 then
                local group=t.zones[z] or {}
                t.zones[z]=group
                group[#group+1]={mob=mob,id=id,label=mob[1].."  /  Lv "..min.."-"..max,min=min,max=max}
                t.keys[id]=true
            end
        end
    end
    local ids={}
    for id in pairs(g.skinLevels) do ids[#ids+1]=id end
    table.sort(ids)
    for _,id in ipairs(ids) do
        local range=g.skinLevels[id]
        addMob(id,range[1],range[2])
    end
    for _,camp in ipairs(camps) do
        if not camp.faction or camp.faction==faction then
            for i=4,#camp do
                if not g.skinLevels[camp[i]] then addMob(camp[i],camp[2],camp[3],camp[1]) end
            end
        end
    end
    for _,group in pairs(t.zones) do table.sort(group,function(a,b) return a.id<b.id end) end
    return t
end

-- Keep the loop within one dense pocket. Every waypoint is a mapped point.
local function grindCamp(points)
    local cells,best,score={},nil,0
    for _,p in ipairs(points) do
        local x,y=math.floor(p.x*15),math.floor(p.y*10)
        for i=x-1,x+1 do for j=y-1,y+1 do
            local k=i*100+j
            cells[k]=(cells[k] or 0)+math.min(p.count,4)
        end end
    end
    for _,p in ipairs(points) do
        local weight=cells[math.floor(p.x*15)*100+math.floor(p.y*10)]
        p.density=weight
        if weight>score or (weight==score and best and (p.x<best.x or p.x==best.x and p.y<best.y)) then score,best=weight,p end
    end
    local near={}
    if best then
        for _,p in ipairs(points) do
            if ((p.x-best.x)*1.5)^2+(p.y-best.y)^2<=.14^2 then near[#near+1]=p end
        end
    end
    return near,best
end

function P.resolve(key)
    local hunt=(key or ""):match("^hunt:(%-?%d+)$")
    if hunt then return ns.Hunts.goal(tonumber(hunt)) or blank end
    local lv,style=(key or ""):match("^grind:(%d+):(%a+)$")
    if lv then return P.grindGoal(tonumber(lv),style,UnitFactionGroup("player")) end
    if key=="wild" then return raw end
    if key=="none" then return blank end
    local k,n=(key or ""):match("^skill:(%a+):(%d+)$")
    if k then return P.levelGoal(k,tonumber(n)) end
    return P.byKey[key] or P.byKey.ore
end

function P.quote(id)
    if not id or id==0 then return end
    if ns.Market and ns.Market.price then
        local v=ns.Market.price(id)
        if v and v>0 then return v,"AH" end
    end
    local info=C_Item and C_Item.GetItemInfo or GetItemInfo
    if info then
        local ok,_,_,_,_,_,_,_,_,_,_,sell=pcall(info,id)
        if ok and type(sell)=="number" and sell>0 then return sell,"vendor" end
    end
end

local function price(id)
    return P.quote(id)
end
local function length(a,b,ratio)
    return math.sqrt(((a.x-b.x)*ratio)^2+(a.y-b.y)^2)
end

-- Collect nearby spawn alternatives into one stop. Dense cells are useful even
-- when the corresponding art layer has been turned off.
local function circuit(zone,points,goal,mode,limit,prices)
    local bounds=g.maps[zone].bounds
    local h=bounds and math.abs(bounds[5]-bounds[3]) or 3000
    local ratio=bounds and math.abs(bounds[4]-bounds[2])/h or 1.5
    local grid,pool={},{}
    local total,priced=0,0
    for _,p in ipairs(points) do
        local info=g.types[p.key]
        local main=(goal.kind=="drop" or (goal.kind=="skin" or goal.kind=="grind")) and p.details or info and info[2]==goal.kind and (not goal.keys or goal.keys[p.key])
        if goal==blank and info then main=info[2]=="ore" or info[2]=="herb" end
        if main or (mode=="mixed" and not goal.skill and info and (info[2]=="herb" or info[2]=="ore")) then
            -- Only combine very close sightings into one stop. Keep the raw pins for zoom.
            local key=goal.hunter and (math.floor(p.x*75)*100+math.floor(p.y*50))
                or math.floor(p.x*21)*32+math.floor(p.y*14)
            local cell=grid[key]
            if not cell then
                cell={map=zone,zone=g.zones[zone],x=p.x,y=p.y,qty=0,value=0,weight=0,label=goal.name}
                pool[#pool+1]=cell
                grid[key]=cell
            end
            local item=info and info[3] or goal.id
            local v=prices[item]
            if mode=="market" and v==nil and item then v=ns.Market.price(item) or 0;prices[item]=v end
            v=v or 0
            local weight=1
            if p.details and mode~="field" and goal.kind~="skin" and goal.kind~="grind" then
                weight=0
                for mob in pairs(p.details) do weight=math.max(weight,prices.rates[mob] or 0) end
            end
            if goal.skill and P.skill[p.key] then weight=weight*(1+(P.skill[p.key]-goal.skill+50)/25) end
            if main then
                total=total+1
                cell.main=true
                if v>0 then priced=priced+1 end
            end
            local bonus=mode=="market" and v>0 and (1+math.log(1+v/100)) or 1
            if mode=="field" then
                weight=math.log(1+(p.density or p.count or 1))+math.log(1+(p.coins or 0)/100)
            end
            cell.weight=cell.weight+weight*bonus
            cell.qty=cell.qty+1
            cell.value=cell.value+v*weight
            if not cell.best or weight*bonus>cell.best then
                cell.best=weight*bonus
                cell.x,cell.y=p.x,p.y
                cell.item=item
                cell.label=p.label or (info and info[1]) or goal.name
            end
        end
    end
    if total==0 then return end
    local first
    for _,p in ipairs(pool) do
        if p.main and (not first or p.weight>first.weight) then first=p end
    end
    local path={first}
    first.used=true
    while #path<limit do
        local best,cost
        for _,p in ipairs(pool) do
            if not p.used then
                local d=length(path[#path],p,ratio)+.24*length(first,p,ratio)
                local c=d/(1+math.sqrt(p.weight)*.32)
                if goal.hunter then
                    -- Cover separate reported areas before revisiting the same cluster.
                    local nearest=math.huge
                    for _,stop in ipairs(path) do
                        nearest=math.min(nearest,length(stop,p,ratio))
                    end
                    c=-nearest
                end
                if not best or c<cost then best,cost=p,c end
            end
        end
        if not best then break end
        best.used=true
        path[#path+1]=best
    end
    -- Order the scattered hunter stops before the usual crossing pass.
    if goal.hunter then
        for i=2,#path do
            local nearest=i
            for j=i+1,#path do
                if length(path[i-1],path[j],ratio)<length(path[i-1],path[nearest],ratio) then nearest=j end
            end
            path[i],path[nearest]=path[nearest],path[i]
        end
    end
    -- Shorten crossing legs, including the return to the first stop.
    for pass=1,4 do
        local improved=false
        for i=2,#path-1 do
            for j=i+1,#path do
                local a,b,c,d=path[i-1],path[i],path[j],path[j%#path+1]
                if length(a,c,ratio)+length(b,d,ratio)<length(a,b,ratio)+length(c,d,ratio)-.00001 then
                    local l,r=i,j
                    while l<r do path[l],path[r]=path[r],path[l];l=l+1;r=r-1 end
                    improved=true
                end
            end
        end
        if not improved then break end
    end
    -- Northern Stranglethorn: move the ridge stop to a mapped tiger
    -- location only after routing, so the rest of the circuit stays intact.
    if zone==1434 and goal.level and goal.level>=30 and goal.level<=31 then
        for _,step in ipairs(path) do
            if math.abs(step.x-.308)<.0001 and math.abs(step.y-.024)<.0001 then
                for _,spot in ipairs(points) do
                    if math.abs(spot.x-.310)<.0001 and math.abs(spot.y-.080)<.0001 then
                        step.x,step.y,step.label=spot.x,spot.y,spot.label
                        step.details=spot.details
                        break
                    end
                end
            end
        end
    end
    local distance,weight,spots=0,0,0
    for i,p in ipairs(path) do
        distance=distance+length(p,path[i%#path+1],ratio)*h
        weight=weight+p.weight
        spots=spots+p.qty
    end
    local score=weight/(300+distance+60*#path)
    score=score*math.min(1,#path/math.min(8,limit))
    local value,quotes,auction=0,0,0
    if mode=="market" then
        for _,p in ipairs(path) do
            local amount=ns.Market.price(p.item or goal.id)
            if amount then
                quotes=quotes+1
                value=value+amount
                auction=auction+1
            end
        end
        if quotes>0 then score=value/(300+distance+60*#path) end
    end
    if not bounds then score=score*.7 end
    if #path<2 then score=0 end
    return {zone=zone,path=path,value=value,quotes=quotes,auction=auction,count=total,spots=spots,yards=bounds and distance,score=score,priced=priced}
end

-- A line between two stops cannot enclose a hunting area.
local function hasArea(path)
    if #path<3 then return false end
    local area=0
    for i,p in ipairs(path) do
        local q=path[i%#path+1]
        area=area+p.x*q.y-p.y*q.x
    end
    return math.abs(area)>.000001
end

function P.rank(goal,opts,here,database)
    if opts.mode=="gold" and not goal.level and database then return P.wildRoutes(database,opts,here) end
    if goal==blank and opts.mode~="mixed" then return {} end
    local list,prices={}, {rates={}}
    local allowed={}
    if (goal.kind=="skin" or goal.kind=="grind") then
        allowed=goal.zones
    elseif goal.kind=="drop" then
        for _,s in ipairs(g.sources(goal.id)) do
            prices.rates[s.id]=s.rate/100
            for z in pairs(s.mob) do allowed[z]=true end
        end
    else
        for z in pairs(g.maps) do allowed[z]=true end
    end
    for z in pairs(allowed) do
        if z~=1414 and z~=1415 and g.maps[z] and (not opts.localOnly or z==here) then
            local points,focus
            if (goal.kind=="skin" or goal.kind=="grind") then
                points=g.enemyPoints(z,goal.zones[z])
                if goal.pool then
                    points=g.forMap(z,"fish",goal.pool)
                    for _,p in ipairs(points) do p.details={[goal.pool]=g.types[goal.pool][1]} end
                end
                if goal.sweep or goal.pool then
                    focus=points[1]
                elseif goal.level then
                    points,focus=grindCamp(points)
                end
                for _,p in ipairs(points) do p.label=p.details[next(p.details)] end
            elseif goal.kind=="fish" and goal.skill then
                local base=g.fishBase[z]
                points=base and base<=goal.skill and g.forMap(z,"fish") or {}
            else
                points=goal==blank and {} or goal.kind=="drop" and g.dropPoints(z,goal.id) or g.forMap(z,goal.kind)
            end
            if opts.mode=="mixed" and not goal.skill and not goal.level then
                for _,k in ipairs({"ore","herb"}) do
                    if k~=goal.kind then
                        for _,p in ipairs(g.forMap(z,k)) do points[#points+1]=p end
                    end
                end
            end
            local row=circuit(z,points,goal,opts.mode,opts.stops,prices)
            if row and goal.hunter then
                local left,right,top,bottom=1,0,1,0
                for _,p in ipairs(points) do
                    left,right=math.min(left,p.x),math.max(right,p.x)
                    top,bottom=math.min(top,p.y),math.max(bottom,p.y)
                end
                focus={x=(left+right)/2,y=(top+bottom)/2}
                row.searchZoom=math.max(1,math.min(4,.79/math.max(.01,right-left,bottom-top)))
            end
            if row and (goal.hunt or not goal.level or (hasArea(row.path) and #points>=4)) then
                if goal.sweep or goal.pool then
                    row.smallCamp=#row.path<2
                    row.prey=goal.pool and g.types[goal.pool][1] or goal.zones[z][1].mob[1]
                    row.range=goal.pool and "" or tostring(goal.zones[z][1].min)
                else
                    row.smallCamp=goal.hunt and (#points<4 or not hasArea(row.path))
                end
                if goal.level then
                    row.camp=points
                    row.focus=focus
                    row.score=#points
                    local targets={}
                    for _,p in ipairs(points) do
                        for id in pairs(p.details) do targets[id]=(targets[id] or 0)+1 end
                    end
                    local top=0
                    for _,source in ipairs(goal.zones[z]) do
                        if (targets[source.id] or 0)>top then
                            top=targets[source.id]
                            row.prey=source.mob[1]
                            row.range=source.min.."-"..source.max
                        end
                    end
                end
                row.name=g.zones[z]
                if goal.kind=="fish" and goal.skill then
                    row.fishing=math.max(1,g.fishBase[z])
                    row.comfort=math.max(1,g.fishBase[z]+95)
                    row.score=row.score*math.min(1,(goal.skill-g.fishBase[z]+5)/100)
                end
                row.here=z==here
                if row.here then row.score=row.score*1.08 end
                list[#list+1]=row
            end
        end
    end
    table.sort(list,function(a,b)
        if goal.level and a.here~=b.here then return a.here end
        if opts.mode=="market" and (a.quotes>0)~=(b.quotes>0) then return a.quotes>0 end
        if a.score==b.score then return a.name<b.name end
        return a.score>b.score
    end)
    return list
end

function P.history(db,zone,goal)
    local seconds,total,qty,runs=0,0,0,0
    for _,rec in ipairs(db.history) do
        if rec.route and rec.route.zones and rec.route.zones[zone] and not rec.mixed and rec.seconds>=60 then
            local n=0
            for _,it in pairs(rec.items or {}) do
                if goal.id and it.id==goal.id then n=n+it.quantity end
            end
            if n>0 or not goal.id then
                runs=runs+1
                seconds=seconds+rec.seconds
                total=total+rec.total
                qty=qty+n
            end
        end
    end
    if seconds>0 then return total*3600/seconds,qty*3600/seconds,runs end
end

-- Compare activities by mapped opportunities per loop, or by cached AH prices
-- when the player has enough market information to make that comparison.
function P.suggest(kind,opts,here)
    local best,score
    local prices={}
    for _,t in ipairs(P.catalog) do
        if t.kind==kind and t.keys and t.id then
            local value=1
            if opts.mode=="market" then
                if prices[t.id]==nil then prices[t.id]=price(t.id) or 0 end
                value=prices[t.id]
            end
            if value>0 then
                for z,m in pairs(g.maps) do
                    if z~=1414 and z~=1415 and (not opts.localOnly or z==here) then
                        local n=0
                        for k in pairs(t.keys) do n=n+#(m[k] or {}) end
                        local rating=n*value*(here==z and 1.08 or 1)
                        if n>=3 and (not score or rating>score) then best,score=t,rating end
                    end
                end
            end
        end
    end
    return best or P.byKey[kind]
end

-- Pool nearby positions by NPC, never by a guessed cash drop rate.
-- Cloth-bearing enemies give new players a set of outdoor camps to try.
local wildRows
local function camps()
    if wildRows then return wildRows end
    local byZone,seen={},{}
    for _,item in ipairs({2589,2592,4306,4338,14047}) do
        for _,s in ipairs(g.sources(item)) do
            if not seen[s.id] then
                seen[s.id]=true
                for z in pairs(s.mob) do
                    if g.maps[z] then
                        byZone[z]=byZone[z] or {}
                        byZone[z][#byZone[z]+1]={id=s.id,mob=s.mob,label=s.mob[1]}
                    end
                end
            end
        end
    end
    wildRows={}
    for z,sources in pairs(byZone) do
        local list=g.enemyPoints(z,sources)
        for _,p in ipairs(list) do
            p.label=next(p.details) and p.details[next(p.details)] or "Enemy camp"
        end
        wildRows[z]=list
    end
    return wildRows
end

-- Count coins and kills in the time actually sampled in each zone.
-- Skip discontinuities. A paused run may also have an archived snapshot.
local function fieldStats(database)
    local stats={}
    local function add(run)
        local prev
        for _,p in ipairs(run.route and run.route.points or {}) do
            if p.map and p.x and p.y then
                local st=stats[p.map] or {seconds=0,coin=0,kills=0,cells={}}
                stats[p.map]=st
                if prev and prev.map==p.map and not p.gap and p.t and prev.t then
                    st.seconds=st.seconds+math.max(0,p.t-prev.t)
                end
                local amount,kills=p.gold or 0,p.kills or 0
                st.coin=st.coin+amount
                st.kills=st.kills+kills
                if amount>0 or kills>0 then
                    local key=math.floor(p.x*21)*32+math.floor(p.y*14)
                    local cell=st.cells[key] or {x=p.x,y=p.y,coins=0,kills=0}
                    st.cells[key]=cell
                    cell.coins=cell.coins+amount
                    cell.kills=cell.kills+kills
                end
            end
            prev=p
        end
    end
    add(database.session)
    for _,run in ipairs(database.history) do if run.id~=database.session.id then add(run) end end
    return stats
end

function P.wildRoutes(database,opts,here)
    local samples=fieldStats(database)
    local list={}
    for z in pairs(g.maps) do
        if z~=1414 and z~=1415 and (not opts.localOnly or z==here) then
            local st=samples[z]
            local points={}
            if st and st.kills>0 then
                for _,cell in pairs(st.cells) do
                    local label=("Your trail: %d kills, %d copper"):format(cell.kills,cell.coins)
                    points[#points+1]={x=cell.x,y=cell.y,label=label,details={personal=label},
                        density=cell.kills,coins=cell.coins}
                end
            end
            local personal=#points>=2
            if not personal then points=camps()[z] or {} end
            local goal={name="Enemy camp",kind="drop"}
            local row=circuit(z,points,goal,"field",opts.stops,{rates={}})
            if row and #row.path>=2 then
                row.name=g.zones[z]
                if goal.kind=="fish" and goal.skill then
                    row.fishing=math.max(1,g.fishBase[z])
                    row.comfort=math.max(1,g.fishBase[z]+95)
                    row.score=row.score*math.min(1,(goal.skill-g.fishBase[z]+5)/100)
                end
                row.here=z==here
                row.field=true
                row.personal=personal
                row.seconds=st and st.seconds or 0
                row.coins=st and st.coin or 0
                row.kills=st and st.kills or 0
                if row.seconds>=60 and row.kills>0 then row.cashRate=row.coins*3600/row.seconds end
                list[#list+1]=row
            end
        end
    end
    table.sort(list,function(a,b)
        local av,bv=a.cashRate or -1,b.cashRate or -1
        if av~=bv then return av>bv end
        if a.score==b.score then return a.name<b.name end
        return a.score>b.score
    end)
    return list
end
