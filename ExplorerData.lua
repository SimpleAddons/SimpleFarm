local _, ns = ...
local E = {}
ns.Explorer = E

E.groups = {
    {"herb","Herbs",.25,.97,.25}, {"ore","Mining",1,.71,.13},
    {"skin","Skinning",.93,.44,.13}, {"fish","Fishing",.22,.81,1},
    {"cloth","Cloth",.98,.92,.67}, {"leather","Leather",.79,.49,.23},
    {"elemental","Elementals",.43,.46,1}, {"chest","Treasure",1,.86,.12},
    {"kills","Kills",1,.26,.19}, {"rare","Rare+ loot",.84,.38,1},
    {"recipes","Recipes",1,.46,.75}, {"other","Other loot",.65,.82,.82},
}
E.byKey = {}
for _, group in ipairs(E.groups) do E.byKey[group[1]] = group end
local materials = {herbs="herb", metals="ore", elemental="elemental", leather="leather", cloth="cloth"}
local subclasses = {[5]="cloth",[6]="leather",[7]="ore",[9]="herb",[10]="elemental"}
local function safe(fn,...)
    if not fn then return end
    local ok, v = pcall(fn,...)
    if ok and not (issecretvalue and issecretvalue(v)) then return v end
end

-- Keep names only for creatures whose unit token was visible to this client.
local seen, order = {}, {}
local function observe(unit)
    local guid = safe(UnitGUID,unit)
    if type(guid) ~= "string" or not guid:match("^Creature%-") then return end
    local name = safe(UnitName,unit)
    if type(name) ~= "string" or seen[guid] then return end
    local level = safe(UnitLevel,unit)
    seen[guid] = {name=name, level=type(level)=="number" and level>0 and level or nil}
    order[#order+1] = guid
    if #order>80 then seen[table.remove(order,1)] = nil end
end
local watcher = CreateFrame("Frame")
watcher:SetScript("OnEvent",function(_,event,token)
    if event=="PLAYER_TARGET_CHANGED" then observe("target")
    elseif event=="UPDATE_MOUSEOVER_UNIT" then observe("mouseover")
    elseif event=="NAME_PLATE_UNIT_ADDED" then observe(token) end
end)
for _,event in ipairs({"PLAYER_TARGET_CHANGED","UPDATE_MOUSEOVER_UNIT","NAME_PLATE_UNIT_ADDED"}) do
    pcall(watcher.RegisterEvent,watcher,event)
end
function E.kill(session, guid)
    observe("target")
    local mob = seen[guid]
    if not mob then return end
    session.grindKills=session.grindKills or {}
    session.grindKills[mob.name]=(session.grindKills[mob.name] or 0)+1
    local route = session.route
    if not route or route.gap then return end
    local p = route.points[#route.points]
    if not p or not p.kills or p.kills==0 then return end
    p.enemies = p.enemies or {}
    p.enemies[mob.name] = (p.enemies[mob.name] or 0)+1
    if mob.level then
        p.minLevel = math.min(p.minLevel or mob.level,mob.level)
        p.maxLevel = math.max(p.maxLevel or mob.level,mob.level)
    end
end
local function classify(entry)
    local kind = materials[entry.material]
    local api = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if api and entry.id then
        local ok, _, _, _, _, _, class, sub = pcall(api,entry.id)
        if ok and not (issecretvalue and (issecretvalue(class) or issecretvalue(sub))) then
            if class == 9 then return "recipes" end
            if class == 7 then kind = kind or subclasses[sub] end
        end
    end
    return kind or "other"
end
local function itemValue(entry)
    local price = entry.id and ns.Market and ns.Market.price(entry.id)
    if price and price>0 and entry.canScan~=false then return math.max(price,entry.source=="vendor" and entry.price or 0),true end
    return entry.price or 0,false
end
local function collect(database)
    local runs, used = {}, {}
    local live = database.session
    if live and live.started then
        local summary = ns.Summarize(live,GetTime())
        runs[1]={id=live.id, route=live.route, items=summary.rows, seconds=summary.seconds, name=live.name,
            date="Live", location=summary.location, gold=summary.gold, kills=summary.kills}
        used[live.id] = true
    end
    for _, run in ipairs(database.history) do
        if not used[run.id] then runs[#runs+1]=run; used[run.id]=true end
    end
    return runs
end
local function zoneName(map, route)
    local info = C_Map and safe(C_Map.GetMapInfo,map)
    return (route.zones and route.zones[map]) or (info and info.name) or ("Map "..map)
end
local function addEvent(index, run, p, kind, label, qty, value, icon, id, priced)
    local zone = index.maps[p.map]
    local key = kind..":"..(id or label)
    local group = zone[key]
    if not group then
        group={map=p.map,zone=index.zones[p.map],kind=kind,label=label,id=id,icon=icon,
            qty=0, value=0, visits=0, count=0, cells={}, runs={}, priceHits=0}
        zone[key]=group
        index.groups[#index.groups+1]=group
    end
    group.qty=group.qty+qty
    group.value=group.value+value
    group.count=group.count+1
    if priced then group.priceHits=group.priceHits+1 end
    if not group.runs[run.id] then
        group.runs[run.id]=run
        group.visits=group.visits+1
    end
    local keyXY = math.floor(p.x*32)*33+math.floor(p.y*32)
    local cell = group.cells[keyXY]
    if not cell then
        cell={map=p.map,x=p.x,y=p.y,qty=0,samples=0,value=0,kind=kind,label=label,zone=group.zone,
            id=id, icon=icon, enemies={}, loot={}, best=run}
        group.cells[keyXY]=cell
    end
    cell.runs=cell.runs or {}
    cell.runs[run.id]=true
    if id and run.seconds>=60 then
        cell.results=cell.results or {}
        local stat=cell.results[run.id] or {qty=0,value=0}
        stat.qty,stat.value=stat.qty+qty,stat.value+value
        cell.results[run.id]=stat
    end
    if p.ranks and p.ranks[kind] then
        cell.rank=math.min(cell.rank or p.ranks[kind],p.ranks[kind])
    end
    cell.qty,cell.samples,cell.value=cell.qty+qty,cell.samples+1,cell.value+value
    if (run.seconds>=60 and cell.best.seconds<60) or (run.seconds>=60 and run.rate>cell.best.rate) then cell.best=run end
    if p.minLevel then
        cell.minLevel=math.min(cell.minLevel or p.minLevel,p.minLevel)
        cell.maxLevel=math.max(cell.maxLevel or p.maxLevel,p.maxLevel)
    end
    for mob,n in pairs(p.enemies or {}) do cell.enemies[mob]=(cell.enemies[mob] or 0)+n end
    for item,n in pairs(p.lootItems or {}) do
        local entry=run.lookup[item]
        if entry then cell.loot[entry.name]=(cell.loot[entry.name] or 0)+n end
    end
end

-- These are observed player ranks, never assumed server skill requirements.
local skillTypes={[182]="herb",[186]="ore",[393]="skin",[356]="fish"}
local function readRank(kind)
    if GetProfessions and GetProfessionInfo then
        local ok, first, second, _, fishing=pcall(GetProfessions)
        if ok then
            for _,slot in pairs({first,second,fishing}) do
                local valid,_,_,value,_,_,_,line=pcall(GetProfessionInfo,slot)
                if valid and not (issecretvalue and (issecretvalue(line) or issecretvalue(value))) and skillTypes[line]==kind and type(value)=="number" then return value end
            end
        end
    end
    local n=safe(GetNumSkillLines)
    if n and GetSkillLineInfo then
        local keys={herbalism="herb",mining="ore",skinning="skin",fishing="fish"}
        for i=1,n do
            local ok,name,_,_,value=pcall(GetSkillLineInfo,i)
            if ok and type(name)=="string" and keys[name:lower()]==kind and type(value)=="number" then return value end
        end
    end
end

function E.harvest(session,kind)
    local route=session.route
    local point=route and not route.gap and route.points[#route.points]
    if not point then return end
    local value=readRank(kind)
    if value and value>0 then
        point.ranks=point.ranks or {}
        point.ranks[kind]=math.min(value,point.ranks[kind] or value)
    end
end

function E.build(database)
    local index={maps={},zones={},groups={},runs={},recent={},unknown=0}
    for _,saved in ipairs(collect(database)) do
        local route=saved.route
        local run={id=saved.id,name=saved.name or saved.location or "Run",date=saved.date or "",
            seconds=saved.seconds or 0, value=saved.gold or 0,qty=0,kills=saved.kills or 0,lookup={},market=0,missing=0}
        for _,entry in pairs(saved.items or {}) do
            local price,priced=itemValue(entry)
            local count=entry.quantity or 0
            run.qty=run.qty+count
            run.value=run.value+price*count
            if priced then run.market=run.market+count end
            if price==0 then run.missing=run.missing+count end
            if entry.key then
                run.lookup[entry.key]={name=entry.name or ("Item #"..tostring(entry.id)),price=price,
                    icon=entry.icon,id=entry.id,quality=entry.quality or 0,kind=classify(entry),priced=priced}
            end
        end
        run.rate=run.seconds>0 and run.value*3600/run.seconds or 0
        index.recent[#index.recent+1]=run
        if run.seconds>=60 then index.runs[#index.runs+1]=run end
        for _,p in ipairs(route and route.points or {}) do
            if p.map and p.x and p.y then
                if not index.maps[p.map] then index.maps[p.map]={};index.zones[p.map]=zoneName(p.map,route) end
                for _,kind in ipairs({"herb","ore","skin","chest","kills","fish"}) do
                    local n=p[kind] or 0
                    if n>0 then addEvent(index,run,p,kind,E.byKey[kind][2].." activity",n,0) end
                end
                for key,n in pairs(p.lootItems or {}) do
                    local e=run.lookup[key]
                    if e and n>0 then
                        local kind=p.fishLoot and p.fishLoot[key] and "fish" or e.kind
                        addEvent(index,run,p,kind,e.name,n,n*e.price,e.icon,e.id,e.priced)
                        if e.quality>=3 and e.quality<=5 and e.kind~="recipes" then addEvent(index,run,p,"rare",e.name,n,n*e.price,e.icon,e.id,e.priced) end
                    else index.unknown=index.unknown+1 end
                end
            end
        end
    end
    table.sort(index.runs,function(a,b) return a.rate>b.rate end)
    return index
end

function E.find(index, filters, query, map, level, skill)
    local rows={}
    query=query:lower()
    for _,g in ipairs(index.groups) do
        if filters[g.kind] and (not map or map==g.map) then
            local match=query=="" or g.label:lower():find(query,1,true) or tostring(g.id)==query or g.zone:lower():find(query,1,true)
            local row={group=g,cells={},qty=0,value=0}
            for _,cell in pairs(g.cells) do
                local named=match
                if not named then
                    for mob in pairs(cell.enemies) do if mob:lower():find(query,1,true) then named=true;break end end
                end
                if named and (not level or (cell.maxLevel and cell.maxLevel<=level))
                    and (not skill or (cell.rank and cell.rank<=skill)) then
                    row.cells[#row.cells+1]=cell
                    row.qty=row.qty+cell.qty
                    row.value=row.value+cell.value
                end
            end
            if #row.cells>0 then
                table.sort(row.cells,function(a,b) return a.qty>b.qty end)
                rows[#rows+1]=row
            end
        end
    end
    table.sort(rows,function(a,b)
        if a.qty~=b.qty then return a.qty>b.qty end
        return a.group.label..a.group.zone < b.group.label..b.group.zone
    end)
    return rows
end

-- A run contributes its full duration once, even when the same material is
-- looted in many cells. Never extrapolate one small drop to a whole hour.
function E.picks(index, matches)
    local durations, picks = {}, {}
    for _,run in ipairs(index.runs) do durations[run.id]=run.seconds end
    for _,row in ipairs(matches) do
        local time, count, units, amount, seen=0,0,0,0,{}
        if row.group.id and row.group.kind~="rare" then
            local cells={}
            for _,cell in ipairs(row.cells) do
                if cell.results then
                    for id,stats in pairs(cell.results) do
                        if durations[id] then
                            if not seen[id] then
                                time=time+durations[id];count=count+1;seen[id]=true
                            end
                            units=units+stats.qty
                            amount=amount+stats.value
                        end
                    end
                end
                cells[#cells+1]=cell
            end
            if time>=60 and amount>0 then
                picks[#picks+1]={group=row.group,cells=cells,qty=units,value=amount,seconds=time,
                    rate=amount*3600/time,unitsHour=units*3600/time,visits=count}
            end
        end
    end
    table.sort(picks,function(a,b) return a.rate>b.rate end)
    return picks
end
