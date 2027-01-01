local _,ns=...
local H,g,P=ns.Hunts,ns.Gathering,ns.Planner
local db,tracker,refresh,lastKill
local function stats(id)
    local h=db.hunts[id]
    if not h then
        h={kills=0,seconds=0,loot=0}
        db.hunts[id]=h
    end
    return h
end

function H.attach(parent)
    local hud=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    hud:SetSize(420,50)
    hud:SetPoint("TOP",parent,"BOTTOM",0,-1)
    ns.FarmUI.style(hud)
    tracker=ns.FarmUI.font(hud,12,ns.FarmUI.gold)
    tracker:SetPoint("CENTER")
    tracker:SetWidth(394)
    tracker:SetWordWrap(true)
    hud:SetShown(db.huntID~=nil)
    H.tick(0)
end

function H.init(data)
    db=data
    db.hunts=db.hunts or {}
    if not H.items[db.huntID] then db.huntID=nil end
    for id,item in pairs(H.items) do
        item.id=id
        item.search=((item.source or "").." "..item.name.." "..math.abs(id).." "..item.example.." "..item.note):lower()
        item.enemies={}
        if item.sourceID then item.enemies[item.sourceID]=true end
        for npc in pairs(item.bosses or {}) do item.enemies[npc]=true end
        for z in pairs(item.waters or {}) do item.search=item.search.." "..(g.zones[z] or ""):lower() end
        for zone,pack in pairs(item.zones) do
            for _,mob in ipairs(pack) do
                item.enemies[mob[1]]=true
                local unit=H.extra[mob[1]] or g.mobs[mob[1]]
                if unit and unit[zone] then
                    item.search=item.search.." "..(g.zones[zone] or ""):lower().." "..mob[2]:lower()
                end
            end
        end
    end
end

local function current()
    return db and db.session and db.session.started and H.items[db.huntID]
end

function H.sighting(guid)
    local item=current()
    if not item or not item.hunter or type(guid)~="string" then return end
    local npc=tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    local h=stats(item.id)
    if npc==-item.id and h.lastSeen~=guid then
        h.seen=(h.seen or 0)+1
        h.lastSeen=guid
    end
end

function H.cast(unit,spell)
    local item=current()
    if item and item.kind=="Fishing" and unit=="player" and
        (spell==7620 or spell==7731 or spell==7732 or spell==18248) then
        local h=stats(item.id)
        h.casts=(h.casts or 0)+1
    end
end

function H.kill(guid)
    local item=H.items[db.huntID]
    if not item or not db.session.started then return end
    if type(guid)~="string" then return end
    local id=tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    if id and not item.hunter and item.enemies[id] and lastKill~=guid then
        lastKill=guid
        local h=stats(item.id)
        h.kills=h.kills+1
    end
end

function H.loot(id,n)
    local item=current()
    if not item then return end
    if item.container and id==item.container then
        local h=stats(item.id)
        h.bags=(h.bags or 0)+n
    end
    if id and id==db.huntID then
        local h=stats(id)
        h.loot=h.loot+n
    end
end

local function status(id)
    local h=db.hunts[id] or {kills=0,loot=0,seconds=0}
    local item=H.items[id]
    local timer=("   /   %dh %02dm"):format(math.floor(h.seconds/3600),math.floor(h.seconds/60)%60)
    if item.hunter then return ("%d sightings"):format(h.seen or 0)..timer end
    if item.kind=="Fishing" then return ("%d casts   /   %d caught"):format(h.casts or 0,h.loot)..timer end
    local bags=item.container and (" / %d containers"):format(h.bags or 0) or ""
    if not next(item.enemies) then return ("%d looted"):format(h.loot)..timer end
    local label=(item.sourceID or item.bosses and item.id==19268) and "attempts" or "kills"
    return ("%d %s%s / %d loot"):format(h.kills,label,bags,h.loot)..timer
end

function H.tick(dt)
    local id=db.huntID
    if not id then return end
    local h=stats(id)
    if db.session.started then h.seconds=h.seconds+dt end
    if tracker then tracker:SetText((db.session.started and "" or "Paused  /  ")..H.items[id].name.."\n"..status(id)) end
end

function H.goal(id,low,high,zone)
    local item=H.items[id]
    if not item then return end
    -- Reuse the leveling camp planner without imposing a player-level cutoff.
    local t={kind="grind",level=1,key="hunt:"..id,keys={},zones={},name=item.name,notes=item.note,hunt=id,sweep=item.sweep,pool=item.pool}
    if item.pool then
        for z in pairs(item.waters) do
            if not zone or zone==z then t.zones[z]={} end
        end
    end
    for z,pack in pairs(item.zones) do
        if g.maps[z] and (not zone or zone==z) then
            local rows={}
            for _,a in ipairs(pack) do
                local mob=H.extra[a[1]] or g.mobs[a[1]]
                if mob and mob[z] and (not low or a[3]>=low and a[4]<=high) then
                    -- Use the database name even when the gathering atlas only has coordinates.
                    local unit={[1]=a[2],[z]=mob[z]}
                    rows[#rows+1]={mob=unit,id=a[1],label=a[2].." / Lv "..a[3].."-"..a[4],min=a[3],max=a[4]}
                    t.keys[a[1]]=true
                end
            end
            if #rows>0 then t.zones[z]=rows end
        end
    end
    return t
end

function H.build(F,box,label,button,active,icon,here,open)
    local ui=ns.FarmUI
    local v=F.dropView
    local left=box(v,0,0,584,514)
    local right=box(v,592,0,420,514)
    local low,high=0,60
    local query,kind,page,minimum,localOnly="", "All",1,0,false
    local selected,goal,spots,first=nil,nil,{},1
    local rows,cards,filters={},{},{}
    local function field(x,w,n)
        local f=CreateFrame("EditBox",nil,left)
        f:SetPoint("TOPLEFT",x,-16)
        f:SetSize(w,26)
        ui.fill(f)
        f:SetAutoFocus(false)
        f:SetTextInsets(6,6,0,0)
        f:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",13,"")
        f:SetMaxLetters(n)
        f:SetScript("OnEnterPressed",f.ClearFocus)
        f:SetScript("OnEscapePressed",f.ClearFocus)
        return f
    end
    local search=field(15,235,64)
    local prompt=label(search,6,4,222,12,ui.muted)
    prompt:SetText("Item, enemy, zone or ID")
    label(left,261,20,48,12):SetText("Min g")
    local price=field(309,62,7)
    price:SetNumeric(true)
    local scope=button(left,"My zone",107,379,17,function() localOnly=not localOnly;selected=nil;page=1;refresh() end)
    local resetLevels
    button(left,"Reset",73,493,17,function()
        kind,localOnly,minimum,page="All",false,0,1
        resetLevels();price:SetText("")
        search:SetText("")
        refresh()
    end)
    for i,key in ipairs({"All","Epic","Recipe","Gear","Pet","Mount","Fishing","Material"}) do
        filters[key]=button(left,key,66,15+(i-1)*69,51,function() kind=key;page=1;refresh() end)
    end
    label(left,18,85,165,12,ui.gold):SetText("Farm target")
    label(left,186,85,72,12,ui.muted):SetText("Mob level")
    local function levelField(x,default,change)
        local b=field(x,49,2)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT",left,x,-81)
        b:SetNumeric(true)
        b:SetText(tostring(default))
        b:SetScript("OnTextChanged",function(self)
            change(tonumber(self:GetText()) or default);selected=nil
            page=1;refresh()
        end)
        return b
    end
    local lo=levelField(263,0,function(n) low=n end)
    local hi=levelField(324,60,function(n) high=n end)
    label(left,315,85,10,12):SetText("-")
    resetLevels=function() lo:SetText("0");hi:SetText("60") end
    label(left,425,85,150,12,ui.gold):SetText("AH estimate / unit")
    local function wrap(x,y,w,h,size,color)
        local t=label(right,x,y,w,size,color)
        t:SetHeight(h)
        t:SetWordWrap(true)
        t:SetJustifyV("TOP")
        return t
    end
    local title=wrap(16,14,388,46,18,ui.gold)
    local desc=wrap(16,63,388,55,12,ui.ink)
    local notes=wrap(16,120,389,52,12,ui.muted)
    local count=label(right,17,177,385,14,ui.gold)
    local progress=wrap(17,400,386,46,13,ui.green)
    local function updateProgress()
        if not selected then return end
        local name=db.huntID==selected.id and (db.session.started and "Tracking" or "Paused") or "Saved"
        progress:SetText(name.."    /    "..status(selected.id))
    end
    local track=button(right,"Track hunt",187,15,455,function()
        if not selected then return end
        if db.huntID==selected.id and db.session.started then db.huntID=nil
        else db.huntID=selected.id end
        if db.huntID and not db.session.started then ns.FarmSessionToggle() end
        H.tick(0)
        tracker:GetParent():SetShown(db.huntID~=nil)
        refresh()
    end)
    local scan=button(right,"Check AH",184,218,455,function()
        if ns.Market.scanning() then
            ns.Market.scan({},refresh)
        elseif selected and not selected.personal then
            ns.Market.scan({selected.id},refresh)
        end
    end)
    local scanText=label(right,15,485,389,12,ui.gold)
    scanText:SetJustifyH("CENTER")
    ns.Market.bindProgress(scan,scanText,"Check AH")
    local function preview(row,start)
        if not row or (start and row.smallCamp) then return end
        if start then
            db.huntID=selected.id
            tracker:GetParent():Show()
            H.tick(0)
        end
        open(goal,spots,row,start)
    end
    for i=1,3 do
        local card=box(right,14,203+(i-1)*54,392,51)
        local row={frame=card}
        cards[i]=row
        row.zone=label(card,10,4,215,13,ui.gold)
        row.mob=label(card,10,21,212,11)
        row.map=button(card,"Heat map",78,226,13,function() preview(row.data,false) end)
        row.loop=button(card,"Start loop",78,308,13,function() preview(row.data,true) end)
    end
    local prev=button(right,"<",41,15,368,function() first=first-3;refresh() end)
    local more=button(right,">",41,362,368,function() first=first+3;refresh() end)
    local zonePage=label(right,75,371,266,12)
    zonePage:SetJustifyH("CENTER")
    -- Auctionator prices the shared GameTooltip on Forever. Keep this item preview separate.
    local itemTooltip=CreateFrame("GameTooltip","SimpleFarmRareDropTooltip",UIParent,"GameTooltipTemplate")
    itemTooltip:Hide()
    local function itemTip(row)
        if not row.item then return end
        if row.item.hunter then
            itemTooltip:SetOwner(row.b,"ANCHOR_RIGHT")
            itemTooltip:SetText(row.item.name.." - Hunter Pet")
            itemTooltip:AddLine(row.item.note,1,1,1,true)
            itemTooltip:Show()
            return
        end
        itemTooltip:SetOwner(row.b,"ANCHOR_RIGHT")
        if itemTooltip.SetItemByID then
            itemTooltip:SetItemByID(row.item.id)
        else
            itemTooltip:SetHyperlink("item:"..row.item.id)
        end
        itemTooltip:Show()
    end
    local function paintItem(row)
        local item=row.item
        if not item then return end
        if item.hunter then
            row.icon:SetTexture("Interface\\Icons\\Ability_Hunter_BeastCall")
            row.title:SetText(item.name.."  /  Hunter Pet")
            row.title:SetTextColor(.36,.86,1)
            if selected==item then title:SetTextColor(.36,.86,1) end
            if itemTooltip:IsOwned(row.b) then itemTip(row) end
            return
        end
        local info=C_Item and C_Item.GetItemInfo or GetItemInfo
        local name,quality,texture
        if info then
            local itemName,_,rarity,_,_,_,_,_,_,itemIcon=info(item.id)
            name,quality,texture=itemName,rarity,itemIcon
        end
        if not texture and C_Item and C_Item.GetItemIconByID then
            texture=C_Item.GetItemIconByID(item.id)
        end
        row.icon:SetTexture(texture or 134400)
        row.title:SetText((name or item.name)..(item.source and ("  /  "..item.source) or ""))
        local color=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
        local r,g,b
        if color then
            r,g,b=color.r,color.g,color.b
        elseif quality and C_Item and C_Item.GetItemQualityColor then
            r,g,b=C_Item.GetItemQualityColor(quality)
        elseif quality and GetItemQualityColor then
            r,g,b=GetItemQualityColor(quality)
        end
        if not r then r,g,b=unpack(ui.qualities[quality] or ui.ink) end
        row.title:SetTextColor(r,g,b)
        if selected==item then title:SetTextColor(r,g,b) end
        if itemTooltip:IsOwned(row.b) then itemTip(row) end
    end
    function H.itemLoaded(id)
        if not v:IsShown() then return end
        for _,row in ipairs(rows) do
            if row.item and row.item.id==id then paintItem(row) end
        end
    end
    local function details()
        if not selected then
            title:SetTextColor(unpack(ui.gold))
            title:SetText("No matches")
            desc:SetText("Try a different search or lower the minimum price.")
            notes:SetText("");count:SetText("");progress:SetText("")
        else
            title:SetText(selected.name..(selected.hunter and "  /  Hunter Pet" or ""))
            desc:SetText(selected.note~="" and selected.note or "Your zone comes first, then camps with the most mapped spawn locations.")
            if selected.source then
                notes:SetText(selected.source..(selected.sweep and #spots>0 and not spots[1].smallCamp and "\nSearch loop links reported sightings. Check each pin for terrain and movement." or ""))
            elseif selected.bosses and selected.example~="" then
                notes:SetText("Recorded sources: "..selected.example)
            elseif selected.kind=="Fishing" then
                notes:SetText(selected.pool and "Pins show possible schools. Check for active pools before casting." or "Fish the listed waters. Tracking counts casts and target loot.")
            else
                notes:SetText(#spots>0 and "Spawn density measures mapped locations, not drop chance. Check terrain and elites before pulling." or (selected.example~="" and "Reported targets: "..selected.example or ""))
            end
            count:SetText(#spots>0 and (selected.pool and "Fishing areas" or selected.sweep and "Search locations" or "Recommended camps") or "Source guide")
            updateProgress()
        end
        track:SetEnabled(selected~=nil)
        scan:SetEnabled(ns.Market.scanning() or (selected~=nil and not selected.personal))
        local tracking=selected and db.huntID==selected.id
        active(track,tracking,tracking and (db.session.started and "Stop tracking" or "Resume hunt") or "Track hunt")
        first=math.min(math.max(1,first),1+3*math.floor(math.max(0,#spots-1)/3))
        for i,c in ipairs(cards) do
            local r=spots[first+i-1]
            c.data=r
            c.frame:SetShown(r~=nil)
            if r then
                c.map:SetText(r.smallCamp and "Pins" or goal.pool and "Pools" or goal.sweep and "Search" or "Heat map")
                c.loop:SetEnabled(not r.smallCamp)
                c.mob:SetHeight(28)
                c.mob:SetWordWrap(true)
                c.zone:SetText(r.name)
                local level=goal.pool and "" or " / Lv "..r.range
                c.mob:SetText(("%s%s  /  %.1f, %.1f"):format(r.prey,level,r.focus.x*100,r.focus.y*100))
            end
        end
        prev:SetEnabled(first>1)
        more:SetEnabled(first+3<=#spots)
        zonePage:SetText(#spots>0 and math.ceil(first/3).." / "..math.ceil(#spots/3) or "")
    end
    local function choose(item)
        selected=item
        first=1
        goal=item and H.goal(item.id,low,high,localOnly and here() or nil)
        spots=goal and P.rank(goal,{mode="efficient",stops=8},here()) or {}
        for i,r in ipairs(spots) do r.index=i end
    end
    for i=1,8 do
        local row={}
        rows[i]=row
        local b=button(left,"",551,15,107+(i-1)*42,function() choose(row.item);refresh() end)
        b:SetHeight(40)
        row.b=b
        row.icon=icon(b,134400,6,5,30)
        row.title=label(b,44,2,352,13,ui.ink)
        row.title:SetWordWrap(true);row.title:SetHeight(36)
        row.value=label(b,400,10,141,12,ui.gold)
        row.value:SetJustifyH("RIGHT")
        b:HookScript("OnEnter",function() itemTip(row) end)
        local function hideTip()
            if itemTooltip:IsOwned(b) then itemTooltip:Hide() end
        end
        b:HookScript("OnLeave",hideTip)
        b:HookScript("OnHide",hideTip)
    end
    local back=button(left,"<",50,17,456,function() page=page-1;refresh() end)
    local nextPage=button(left,">",50,515,456,function() page=page+1;refresh() end)
    local pageInfo=label(left,80,459,424,12)
    pageInfo:SetJustifyH("CENTER")
    label(left,16,488,555,11,ui.muted):SetText("Min g filters priced items. Clear it to see unpriced drops. Check AH for a quote.")
    refresh=function()
        local items={}
        local z=here()
        local function matches(item)
            if item.waters then return not localOnly or item.waters[z] end
            if not localOnly and low==0 and high==60 then return true end
            for zone,pack in pairs(item.zones) do
                if (not localOnly or z==zone) and g.maps[zone] then
                    for _,m in ipairs(pack) do if m[3]>=low and m[4]<=high then return true end end
                end
            end
            return false
        end
        for id,item in pairs(H.items) do
            if (kind=="All" or kind==item.kind) and matches(item)
                and (query=="" or item.search:find(query,1,true)) then
                local value
                if not item.personal then value=ns.Market.price(id) end
                if minimum==0 or (value and value>=minimum*10000) then
                    items[#items+1]={item=item,price=value}
                end
            end
        end
        table.sort(items,function(a,b)
            if a.price~=b.price then return (a.price or 0)>(b.price or 0) end
            return a.item.name<b.item.name
        end)
        local pages=math.max(1,math.ceil(#items/8))
        page=math.max(1,math.min(pages,page))
        local start=(page-1)*8
        local keep=false
        for i,row in ipairs(rows) do
            local entry=items[start+i]
            row.item=entry and entry.item
            row.b:SetShown(entry~=nil)
            if entry then
                if selected==entry.item then keep=true end
                row.value:SetText(entry.item.personal and "Not traded" or entry.price and ui.money(entry.price) or "No price yet")
            end
        end
        if not keep then choose(items[start+1] and items[start+1].item) end
        for _,row in ipairs(rows) do paintItem(row) end
        for _,row in ipairs(rows) do active(row.b,row.item and row.item==selected,"") end
        for key,b in pairs(filters) do active(b,kind==key,key) end
        active(scope,localOnly,"My zone")
        pageInfo:SetText(#items.." targets    /    Page "..page.." of "..pages)
        back:SetEnabled(page>1);nextPage:SetEnabled(page<pages)
        details()
    end
    search:SetScript("OnTextChanged",function(self)
        query=self:GetText():lower()
        prompt:SetShown(query=="");page=1;refresh()
    end)
    price:SetScript("OnTextChanged",function(self) minimum=tonumber(self:GetText()) or 0;page=1;refresh() end)
    v:SetScript("OnShow",function() selected=nil;refresh() end)
    F.dropTick=function()
        if selected then
            local on=db.huntID==selected.id
            track:SetText(on and (db.session.started and "Stop tracking" or "Resume hunt") or "Track hunt")
        end
        updateProgress()
    end
end
