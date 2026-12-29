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
function P.resolve(key)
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
        local main=(goal.kind=="drop" or goal.kind=="skin") and p.details or info and info[2]==goal.kind and (not goal.keys or goal.keys[p.key])
        if goal==blank and info then main=info[2]=="ore" or info[2]=="herb" end
        if main or (mode=="mixed" and not goal.skill and info and (info[2]=="herb" or info[2]=="ore")) then
            local key=math.floor(p.x*21)*32+math.floor(p.y*14)
            local cell=grid[key]
            if not cell then
                cell={map=zone,zone=g.zones[zone],x=p.x,y=p.y,qty=0,value=0,weight=0,label=goal.name}
                pool[#pool+1]=cell
                grid[key]=cell
            end
            local item=info and info[3] or goal.id
            local v=prices[item]
            if mode=="market" and v==nil and item then v=price(item) or 0;prices[item]=v end
            v=v or 0
            local weight=1
            if p.details and mode~="field" and goal.kind~="skin" then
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
                if not best or c<cost then best,cost=p,c end
            end
        end
        if not best then break end
        best.used=true
        path[#path+1]=best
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
            local amount,source=P.quote(p.item or goal.id)
            if amount then
                quotes=quotes+1
                value=value+amount
                if source=="AH" then auction=auction+1 end
            end
        end
        if quotes>0 then score=value/(300+distance+60*#path) end
    end
    if not bounds then score=score*.7 end
    if #path<2 then score=0 end
    return {zone=zone,path=path,value=value,quotes=quotes,auction=auction,count=total,spots=spots,yards=bounds and distance,score=score,priced=priced}
end

function P.rank(goal,opts,here,database)
    if opts.mode=="gold" and database then return P.wildRoutes(database,opts,here) end
    if goal==blank and opts.mode~="mixed" then return {} end
    local list,prices={}, {rates={}}
    local allowed={}
    if goal.kind=="skin" then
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
            local points
            if goal.kind=="skin" then
                points=g.enemyPoints(z,goal.zones[z])
                for _,p in ipairs(points) do p.label=p.details[next(p.details)] end
            elseif goal.kind=="fish" and goal.skill then
                local base=g.fishBase[z]
                points=base and base<=goal.skill and g.forMap(z,"fish") or {}
            else
                points=goal==blank and {} or goal.kind=="drop" and g.dropPoints(z,goal.id) or g.forMap(z,goal.kind)
            end
            if opts.mode=="mixed" and not goal.skill then
                for _,k in ipairs({"ore","herb"}) do
                    if k~=goal.kind then
                        for _,p in ipairs(g.forMap(z,k)) do points[#points+1]=p end
                    end
                end
            end
            local row=circuit(z,points,goal,opts.mode,opts.stops,prices)
            if row then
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
