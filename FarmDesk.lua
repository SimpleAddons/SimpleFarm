local _,ns=...
local P,g,E=ns.Planner,ns.Gathering,ns.Explorer
local F,db,cfg,ui,goal,results,chosen,here
local materialPage,zonePage,lootPage=1,1,1
local matches={}
local gold={1,.81,.35}
local cream={1,.953,.855}
local dim={.86,.81,.72}
local green={.68,1,.27}
local modes={{"efficient","Efficient"},{"gold","Gold"},{"market","AH value"},{"mixed","Mixed"},{"custom","Custom"}}
local function box(parent,x,y,w,h)
    local b=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    b:SetSize(w,h)
    b:SetPoint("TOPLEFT",x,-y)
    ns.FarmTrim.panel(b,parent==UIParent or parent==F and w>=360)
    return b
end
local function label(parent,x,y,w,size,color)
    local t=ui.font(parent,size,color or cream)
    t:SetPoint("TOPLEFT",x,-y)
    t:SetSize(w,size+6)
    t:SetWordWrap(false)
    t:SetJustifyH("LEFT")
    return t
end
local function button(parent,text,w,x,y,fn)
    return ui.button(parent,text,w,x,-y,fn)
end
local function active(b,on,text)
    b.layerActive=on
    b:SetText(text)
end
local function money(v)
    return ui.money(math.floor(v+.5))
end
local function currentMap()
    if not C_Map or not C_Map.GetBestMapForUnit then return end
    local ok,id=pcall(C_Map.GetBestMapForUnit,"player")
    if ok and not (issecretvalue and issecretvalue(id)) then return id end
end
local function showOther(fn)
    F:Hide()
    fn()
end
local function icon(parent,id,x,y,size)
    local tex=parent:CreateTexture(nil,"ARTWORK")
    tex:SetSize(size,size)
    tex:SetPoint("TOPLEFT",x,-y)
    tex:SetTexture(id)
    tex:SetTexCoord(.07,.93,.07,.93)
    return tex
end
local function itemIcon(id)
    if id and C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(id) end
end
local fallback={herb=134400,ore=134566,fish=136245,chest=132594,drop=132355}
local function hover(self)
    if not self.note then return end
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    GameTooltip:SetText(self.note)
    if self.detail then GameTooltip:AddLine(self.detail,1,.87,.58,true) end
    GameTooltip:Show()
end
local function hint(b)
    b:HookScript("OnEnter",hover)
    b:HookScript("OnLeave",function() GameTooltip:Hide() end)
end

local function chartHover(chart)
    if not chosen or not F.viewport:IsMouseOver() or F.plus:IsMouseOver() or F.minus:IsMouseOver() or not chart:IsMouseOver() then
        if GameTooltip:IsOwned(chart) then GameTooltip:Hide() end
        return
    end
    local left,top=chart:GetLeft(),chart:GetTop()
    if not left or not top then return end
    local scale=chart:GetEffectiveScale()
    local x,y=GetCursorPosition()
    x,y=x/scale-left,top-y/scale
    local title,detail,dist=nil,nil,85
    if F.player:IsShown() then
        local px,py=F.player:GetCenter()
        if px and (px-left-x)^2+(top-py-y)^2<75 then title="Your position";dist=0 end
    end
    for i=1,chart.visiblePins do
        local pin=chart.pins[i]
        local d=(x-pin.px)^2+(y-pin.py)^2
        if d<dist then title,detail,dist=pin.note,pin.detail,d end
    end
    local w,h=chart:GetWidth(),chart:GetHeight()
    for i,p in ipairs(chosen.path) do
        if chosen.camp and not cfg.route then break end
        local dx,dy=x-p.x*w,y-p.y*h
        local d=dx*dx+dy*dy
        if cfg.route and not chosen.smallCamp and d<144 then
            title,detail="Stop "..i.."  /  "..p.label,chart.steps[i].detail
            break
        end
        if not title and (not chosen.camp or chosen.smallCamp) and cfg.heat and not cfg.clean and d<(20+math.min(24,(p.qty or 1)*2))^2 then
            title,detail=p.label,(p.qty or 1).." mapped spots near stop "..i
        end
    end
    if not title and chosen.camp and cfg.heat and not cfg.clean then
        local inCamp=false
        for i,p in ipairs(chosen.path) do
            local q=chosen.path[i%#chosen.path+1]
            if (p.y*h>y)~=(q.y*h>y) and x<w*(p.x+(q.x-p.x)*(y/h-p.y)/(q.y-p.y)) then inCamp=not inCamp end
        end
        if inCamp then
            title=chosen.prey.."  /  Level "..chosen.range
            detail=("%.1f, %.1f   /   Hunting area"):format(x*100/w,y*100/h)
        end
    end
    if not title and (cfg.route) then
        for i,p in ipairs(chosen.path) do
            local j=i%#chosen.path+1
            local q=chosen.path[j]
            local dx,dy=(q.x-p.x)*w,(q.y-p.y)*h
            local u,v=x-p.x*w,y-p.y*h
            local t=(u*dx+v*dy)/math.max(.001,dx*dx+dy*dy)
            if t>=0 and t<=1 and (u-t*dx)^2+(v-t*dy)^2<18 then
                title,detail="Route segment "..i.." to "..j,p.label.." to "..q.label
                break
            end
        end
    end
    if not title then
        if GameTooltip:IsOwned(chart) then GameTooltip:Hide() end
        return
    end
    GameTooltip:SetOwner(chart,"ANCHOR_CURSOR")
    GameTooltip:SetText(title)
    if detail then GameTooltip:AddLine(detail,1,.86,.56,true) end
    GameTooltip:Show()
end

-- Keep the art and every overlay in one coordinate system. Only the
-- viewport clips the zoomed map, so icons and stop labels keep their size.
local function panMap(x,y)
    local chart,view=F.canvas,F.viewport
    chart.panX=math.max(0,math.min(x,chart:GetWidth()-view:GetWidth()))
    chart.panY=math.max(0,math.min(y,chart:GetHeight()-view:GetHeight()))
    chart:ClearAllPoints()
    chart:SetPoint("TOPLEFT",view,"TOPLEFT",-chart.panX,chart.panY)
end

-- The planner and minimap use exactly the same ordered boundary.
local function campArea(chart,r,w,h)
    local polygon={}
    for i,p in ipairs(r.path) do polygon[i]={x=p.x*w,y=p.y*h} end
    E.shadeCamp(chart,polygon,cfg.intensity)
end

local function renderMap()
    local chart=F.canvas
    local r=chosen
    local zone=r and r.zone or here
    if r and r.camp and F.centerCamp~=r then
        F.centerCamp=r
        chart.drag=nil
        local vw,vh=F.viewport:GetWidth(),F.viewport:GetHeight()
        chart.zoom=r.searchZoom or 3
        chart:SetSize(vw*chart.zoom,vh*chart.zoom)
        panMap(r.focus.x*vw*chart.zoom-vw/2,r.focus.y*vh*chart.zoom-vh/2)
    elseif F.zone~=zone then
        chart.zoom=1
        chart:SetSize(F.viewport:GetWidth(),F.viewport:GetHeight())
        panMap(0,0)
        chart.drag=nil
    end
    F.plus:SetEnabled(chart.zoom<4)
    F.minus:SetEnabled(chart.zoom>1)
    local w,h=chart:GetWidth(),chart:GetHeight()
    if F.zone~=zone or F.artZoom~=chart.zoom then
        F.artZoom=chart.zoom
        F.zone=zone
        ns.PaintZone(F,zone,w,h)
    end
    if not r or not r.camp then F.centerCamp=nil end
    if chart.campBands and not (r and r.camp and cfg.heat and not cfg.clean) then E.shadeCamp(chart) end
    if F.player then F.player:Hide() end
    F.zoneTitle:SetText(r and r.name or g.zones[zone] or "Choose a destination")
    F.mapTitle:SetText("")
    for _,group in ipairs({chart.pins,chart.lines,chart.steps,chart.glows}) do
        for _,v in ipairs(group) do v:Hide() end
    end
    if r and r.camp then
        F.mapTitle:SetText(((goal.pool and "School" or goal.sweep and "Search center" or "Camp center").."   %.1f, %.1f"):format(r.focus.x*100,r.focus.y*100))
        if cfg.heat and not cfg.clean and not r.smallCamp and not goal.sweep and not goal.pool then campArea(chart,r,w,h) end
    end
    local heat=r and r.camp and not goal.sweep and not goal.pool and not r.smallCamp and cfg.heat and not cfg.clean
    local cloud=r and cfg.heat and not cfg.clean and not goal.hunter and
        (not goal.level or r.smallCamp or goal.sweep or goal.pool) and cfg.intensity or nil
    local sightings=r and goal.hunter and cfg.layers.target and not cfg.clean and r.camp or nil
    if E.guide and r and E.guide.original==r.path then
        E.guide.cloud=cloud
        E.guide.sightings=sightings
        E.guide.heat=heat
        E.guide.intensity=cfg.intensity
        E.previewRoute(nil)
    elseif not E.guide and r and (cfg.route or heat or goal.sweep or cloud) then
        E.previewRoute(r,heat and cfg.intensity or nil,cfg.route or goal.sweep and r.smallCamp,cloud,sightings)
    else
        E.previewRoute(nil)
    end
    chart.visiblePins=0
    local n=0
    local layers=cfg.layers
    if not F.blankMap and not cfg.clean and not (r and r.camp) then
        local enabled={}
        local onlyTarget=layers.target and goal.keys and not layers[goal.kind]
        for k,v in pairs(layers) do if v then enabled[k]=true end end
        if layers.drop then
            enabled.drop=goal.kind=="drop" and goal.id or nil
        end
        if layers.target and goal.kind~="none" and goal.kind~="wild" then
            enabled.target=nil
            if goal.level then enabled.grind=nil
            elseif goal.kind=="skin" then enabled.skin=nil
            elseif goal.kind=="drop" then enabled.drop=goal.id
            elseif not enabled[goal.kind] and goal.keys then
                enabled[goal.kind]=true
            else enabled[goal.kind]=true end
        end
        local pins=goal.level and {} or g.collect(zone,enabled)
        if goal.kind=="skin" and layers.target then
            for _,p in ipairs(g.enemyPoints(zone,goal.zones[zone] or {})) do
                p.label=p.details[next(p.details)]
                pins[#pins+1]=p
            end
        end
        if r and r.field and layers.target then
            for _,step in ipairs(r.path) do pins[#pins+1]=step end
        end
        for _,p in ipairs(pins) do
            if not (p.key and onlyTarget and g.types[p.key][2]==goal.kind and not goal.keys[p.key]) then
                n=n+1
                local pin=chart.pins[n] or icon(chart,134400,0,0,14)
                chart.pins[n]=pin
                pin:ClearAllPoints()
                pin:SetPoint("CENTER",chart,"TOPLEFT",p.x*w,-p.y*h)
                local info=g.types[p.key]
                pin:SetTexture(info and (itemIcon(info[3]) or fallback[info[2]]) or "Interface\\AddOns\\SimpleFarm\\Media\\ExplorerAura.tga")
                pin:SetSize(info and 14 or 38,info and 14 or 38)
                if info then pin:SetVertexColor(1,1,1,1) else pin:SetVertexColor(1,.2,.02,.72) end
                pin:SetAlpha(1)
                pin.px,pin.py=p.x*w,p.y*h
                pin.note=p.label or (info and info[1]) or goal.name
                if P.skill[p.key] then pin.note=pin.note.."  /  "..P.skill[p.key] end
                pin.detail=("%.1f, %.1f"):format(p.x*100,p.y*100)
                for _,v in pairs(p.details or {}) do pin.detail=pin.detail.."\n"..v end
                chart.visiblePins=n
                pin:Show()
            end
        end
    end
    if not r then return end
    local path=r.path
    if goal.hunter and r.camp and cfg.layers.target and not cfg.clean then
        -- Draw the actual records even when the route is limited to eight stops.
        for i,spot in ipairs(r.camp) do
            local pin=chart.pins[i] or icon(chart,134400,0,0,8)
            chart.pins[i]=pin
            pin:ClearAllPoints()
            pin:SetPoint("CENTER",chart,"TOPLEFT",spot.x*w,-spot.y*h)
            pin:SetSize(8,8)
            pin:SetColorTexture(.16,.94,1,1)
            pin:SetVertexColor(1,1,1,1)
            pin:SetAlpha(1)
            pin.px,pin.py=spot.x*w,spot.y*h
            pin.note=goal.name
            pin.detail=("%.1f, %.1f  /  Reported sighting"):format(spot.x*100,spot.y*100)
            pin:Show()
            chart.visiblePins=i
        end
    end
    for i,p in ipairs(path) do
        local q=path[i%#path+1]
        if cfg.route and not r.smallCamp and #path>1 and (#path>2 or i==1) then
            local line=chart.lines[i] or chart:CreateLine(nil,"OVERLAY")
            chart.lines[i]=line
            line:SetThickness(3)
            line:SetColorTexture(1,.76,.08,.96)
            line:SetStartPoint("TOPLEFT",chart,p.x*w,-p.y*h)
            line:SetEndPoint("TOPLEFT",chart,q.x*w,-q.y*h)
            line:Show()
        end
        if cfg.heat and not cfg.clean and not goal.hunter and (not goal.level or r.smallCamp or goal.sweep or goal.pool) then
            local glow=chart.glows[i] or icon(chart,"Interface\\AddOns\\SimpleFarm\\Media\\ExplorerAura.tga",0,0,60)
            chart.glows[i]=glow
            glow:ClearAllPoints()
            glow:SetPoint("CENTER",chart,"TOPLEFT",p.x*w,-p.y*h)
            local size=40+math.min(48,(p.qty or 1)*4)
            glow:SetSize(size,size)
            glow:SetVertexColor(1,.24,.03,cfg.intensity/100)
            glow:Show()
        end
        if (cfg.route and not r.smallCamp) or (goal.sweep and r.smallCamp and not cfg.clean) then
            local step=chart.steps[i]
            if not step then
                step=CreateFrame("Frame",nil,chart)
                step:SetSize(22,22)
                local badge=step:CreateTexture(nil,"ARTWORK")
                badge:SetAllPoints()

                badge:SetColorTexture(.1,.05,.01,1)
                local face=step:CreateTexture(nil,"ARTWORK",nil,1)
                face:SetPoint("TOPLEFT",2,-2)
                face:SetPoint("BOTTOMRIGHT",-2,2)
                face:SetColorTexture(1,.74,.1,1)
                step.num=ui.font(step,12,{.08,.04,.01})
                step.num:SetPoint("CENTER")
                step:EnableMouse(true)
                step:SetScript("OnEnter",hover)
                step:SetScript("OnLeave",function() GameTooltip:Hide() end)
                chart.steps[i]=step
            end
            step:ClearAllPoints()
            step:SetPoint("CENTER",chart,"TOPLEFT",p.x*w,-p.y*h)
            step.num:SetText(goal.sweep and r.smallCamp and "X" or i)
            step.note=goal.hunter and goal.name.."  /  Search spot" or p.label
            step.detail=("%.1f, %.1f    /    %d mapped spots"):format(p.x*100,p.y*100,p.qty or 1)
            if goal.hunter then
                step.detail=("%.1f, %.1f  /  Reported location"):format(p.x*100,p.y*100)
            elseif p.details then
                for _,v in pairs(p.details) do step.detail=step.detail.."\n"..v end
            end
            step:Show()
        end
    end
end

local function updateStats()
    local s=ns.Summarize(db.session,GetTime())
    if goal and goal.id then
        local units=0
        for _,item in ipairs(s.rows) do
            if item.id==goal.id then units=units+item.quantity end
        end
        F.goalStats:SetText(goal.name.."   x"..units)
    else
        F.goalStats:SetText(goal and goal.name or "Free farming")
    end
    local guide=E.guide
    F.time:update(s.seconds,db.session.started~=nil)
    F.stats[1]:SetText(money(s.total))
    F.stats[2]:SetText(money(s.rate))
    F.stats[3]:SetText(s.quantity)
    F.stats[4]:SetText(s.kills)
    F.stats[5]:SetText(s.harvests)
    F.stats[6]:SetText(s.xp)
    F.session:SetText(db.session.started and "Pause" or "Resume")
    F.progress:SetText(guide and ("Lap %d     Stop %d of %d"):format(guide.laps+1,guide.index,#guide.path) or "Free farming")
    F.bar:SetValue(guide and (guide.index-1)/#guide.path or 0)
    F.endGuide:SetShown(guide~=nil)
    F.unpriced:SetText(s.unknown>0 and s.unknown.." items without a price" or "Coin and estimated loot value")
    local total=0
    for _,it in ipairs(s.rows) do total=total+it.quantity end
    lootPage=math.min(lootPage,math.max(1,math.ceil(#s.rows/7)))
    F.lootPage:SetText(lootPage.." / "..math.max(1,math.ceil(#s.rows/7)))
    for i,row in ipairs(F.loot) do
        local it=s.rows[(lootPage-1)*7+i]
        row:SetShown(it~=nil)
        if it then
            row.icon:SetTexture(it.icon or itemIcon(it.id) or 134400)
            row.title:SetText(it.name or ("Item "..(it.id or "?")))
            row.count:SetText("x"..it.quantity)
            row.progress:SetValue(it.quantity/math.max(1,total))
            row.value:SetText(it.price and money(it.quantity*it.price) or "Unpriced")
        end
    end
    F.empty:SetShown(#s.rows==0)
end

local function showTab(session)
    local drops=session=="drops"
    F.dropView:SetShown(drops)
    active(F.dropTab,drops,"Rare Drops")
    local leveling=session=="level"
    F.levelView:SetShown(leveling)
    F.sessionView:SetShown(session==true)
    F.planning:SetShown(not session)
    active(F.mapTab,not session,"Map")
    active(F.runTab,session==true,"Session")
    active(F.levelTab,leveling,"Leveling")
    if leveling then F.levelTick() elseif session then updateStats() end
end

local editing=false
local function setEdit(on)
    editing=on
    if on then cfg.route=true;F.layers.route:SetChecked(true) end
    F.edit:SetText(on and "Done" or "Edit")
    F.modeNote:SetText(on and "Left-click to add. Right-click a stop to delete it. Right-click empty space to undo." or "Ready to follow or save.")
end

local function savedLoop(row)
    if not row or #row.path<2 then return end
    for _,plan in ipairs(db.farmPlans) do
        if plan.zone==row.zone and (plan.key or "record")==goal.key
            and (plan.reverse or false)==(cfg.reverse or false) and #plan.points==#row.path then
            local same=true
            for i,p in ipairs(row.path) do
                local q=plan.points[i]
                if math.abs(p.x-q.x)>.00001 or math.abs(p.y-q.y)>.00001 then same=false;break end
            end
            if same then return plan end
        end
    end
end

local function updateFavorite()
    local saved=savedLoop(chosen)
    F.save:SetText(saved and "Saved" or "Favorite")
    F.save:SetEnabled(chosen and not chosen.smallCamp and #chosen.path>=2 and not saved or false)
end

function P.refreshGuideButtons()
    if not F or not F.stopRoute then return end
    F.stopRoute:SetEnabled(E.guide~=nil)
end

local function showZone(row)
    chosen=row
    if row and not row.manual then F.blankMap=nil end
    F.clean:SetText((F.blankMap or cfg.clean) and "Show overlays" or "Hide overlays")
    for _,b in ipairs(F.areas) do
        if b.row then
            active(b,b.row==row,b.row.name..(b.row.here and "  *" or ""))
        end
    end
    local path=row and row.path or {}
    F.start:SetEnabled(#path>=2 and not row.smallCamp)
    P.refreshGuideButtons()
    updateFavorite()
    F.edit:SetEnabled(row~=nil)
    F.undo:SetEnabled(row~=nil and #path>0)
    local lines={"","","","","",""}
    if row then
        local rate,units,runs=P.history(db,row.zone,goal)
        if row.manual then
            lines[1]=#path==1 and "1 custom stop" or #path.." custom stops"
        else
            lines[1]=#path.." stops   /   "..row.count.." mapped spots"
        end
        lines[2]=row.yards and ("~%d yd straight-line loop"):format(row.yards) or "Distance unavailable"
        lines[3]=row.here and "In your current zone" or "Travel to "..row.name
        lines[4]=rate and (money(rate).."/hr  •  "..runs.." past runs") or "No matching run history"
        lines[5]=units and goal.id and ("%.1f items/hr in your runs"):format(units) or ""
        if goal.kind=="drop" and cfg.mode~="market" then
            for _,s in ipairs(g.sources(goal.id)) do
                if s.mob[row.zone] then
                    lines[5]=s.mob[1].."  •  "..s.rate.."%"
                    lines[6]=s.observed and "Forever observations" or "Classic estimate"
                    break
                end
            end
        elseif cfg.mode=="market" and row.quotes then
            lines[5]=row.quotes>0 and money(row.value).." / sample loop" or "No cached prices"
            lines[6]=row.quotes>0 and row.auction.." of "..#path.." stops priced on AH" or "Open AH value to scan"
        else lines[6]="Possible spawns" end
    else lines[1]="No mapped locations";lines[2]="Try another target or zone." end
    if row and row.fishing then
        lines[5]="Zone fishing rank: "..row.fishing
        lines[6]="Reliable casts near "..row.comfort
    elseif row and goal.kind=="skin" then
        lines[5]="Skinning rank "..goal.skill
        lines[6]="Mapped beast locations"
    end
    if row and row.camp then
        lines[1]=row.prey
        lines[2]="Level "..row.range.."   /   "..#row.camp.." cells"
        lines[4]=row.smallCamp and "Small camp: check pins." or "Check for players and elites."
        lines[5],lines[6]="",""
    end
    if row and goal.hunt then
        lines[4]=row.smallCamp and "Small camp: spawn pins only" or "Mapped spawns, check terrain."
        lines[5]="Reported source, odds unknown"
    end
    if row and (goal.sweep or goal.pool) then
        lines[2]=#row.camp..(goal.pool and " school locations" or " sighting areas")
        lines[4]=row.smallCamp and "Check the marked spot" or "Suggested search loop"
        lines[5]=goal.pool and "Check for active pools" or "Check terrain between pins"
        if goal.hunter then
            lines[2]=#row.camp.." reported locations"
            lines[4]=row.smallCamp and "Check the marked spot" or "Suggested search loop"
            lines[5]=("Center: %.1f, %.1f"):format(row.focus.x*100,row.focus.y*100)
        end
    end
    if row and row.field then
        lines[1]=#path.." stops  /  "..(row.personal and "Your trail" or "Enemy camps")
        lines[4]=row.cashRate and (money(row.cashRate).."/hr looted") or "No measured gold/hr yet"
        lines[5]=row.kills.." kills  /  "..math.floor(row.seconds/60).." min tracked"
        lines[6]=row.personal and "Your kill and loot spots" or "Mapped enemy density"
    end
    for i,t in ipairs(F.details) do t:SetText(lines[i]) end
    F.emptyMap:SetText(goal.kind=="none" and cfg.mode~="mixed" and "Choose a target or select Mixed for herbs and ore." or "No route here. Try a different zone or target.")
    F.emptyMap:SetShown(not row and not F.blankMap)
    F.edit.note="Edit stops"
    F.edit.detail="Left-click to add. Right-click a numbered stop to delete it or empty space to undo."
    F.start.note="Start route"
    F.start.detail="A loop needs at least two stops. You can hide all layers and still follow it."
    renderMap()
end

local function showPage(index)
    local pages=math.max(1,math.ceil(#results/4))
    zonePage=math.min(pages,math.max(1,index))
    F.page:SetText(zonePage.." / "..pages)
    for i,b in ipairs(F.areas) do
        local r=results[(zonePage-1)*4+i]
        b.row=r
        b:SetShown(r~=nil)
        b.sub:SetShown(r~=nil)
        if r then
            b.note=r.name
            b.detail=r.camp and r.prey.."   /   Level "..r.range or r.count.." mapped locations. Ranked by density and loop length."
            b.sub:SetText(r.camp and (r.range.."  /  "..r.prey) or r.field and (r.cashRate and money(r.cashRate).."/hr looted" or "Enemy density estimate") or cfg.mode=="market" and r.value and r.value>0 and money(r.value).." / sample loop" or cfg.mode=="market" and "No AH price" or (r.here and "Nearby  •  " or "")..#r.path.." stops  /  "..r.spots.." spots")
        end
    end
    local y=42+math.min(4,math.max(0,#results-(zonePage-1)*4))*49
    local function place(t,x,top)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT",F.zonePanel,x,-top)
    end
    place(F.prevZone,16,y)
    place(F.nextZone,177,y)
    place(F.page,63,y+2)
    place(F.detailTitle,14,y+41)
    for i,t in ipairs(F.details) do place(t,15,y+72+(i-1)*24) end
    showZone(results[(zonePage-1)*4+1])
end

local function targetControl()
    local empty=goal.kind=="none"
    F.target:SetText(empty and "Choose target  >" or goal.hunt and "Rare drop  >" or goal.name.."  >")
    F.target.note=goal.name
    F.target.detail=goal.notes or "Click to search materials, recipes and loot."
    F.clearTarget:SetShown(not empty)
    F.layers.target:SetEnabled(not empty)
    F.layers.target:SetChecked(not empty and cfg.layers.target or false)
    F.category:SetText(empty and (cfg.mode=="mixed" and "Herbs + ore" or "No target selected")
        or goal.hunt and "Rare drop" or goal.level and "Mob grinding" or goal.skill and "Leveling   /   "..goal.skill or P.professions[goal.kind])
end

local function rank(key,prefer)
    F.blankMap=nil
    if editing then setEdit(false) end
    if goal and goal.level and not (key or ""):match("^grind:") and F.beforeLevel then
        cfg.route,cfg.heat,cfg.clean,cfg.layers.target=unpack(F.beforeLevel,1,4)
        F.layers.route:SetChecked(cfg.route)
        F.layers.heat:SetChecked(cfg.heat)
        F.clean:SetText(cfg.clean and "Show overlays" or "Hide overlays")
        F.beforeLevel=nil
    end
    if cfg.mode=="gold" and key~="wild" then cfg.mode="efficient" end
    goal=P.resolve(key)
    if key~="wild" then cfg.target=goal.key end
    here=currentMap()
    targetControl()
    results=P.rank(goal,cfg,here,db)
    local index=1
    for i,r in ipairs(results) do
        if r.zone==prefer then index=i end
    end
    for _,pair in ipairs(modes) do active(F.modes[pair[1]],cfg.mode==pair[1],pair[2]) end
    F.count:SetText("Up to "..cfg.stops.." stops")
    F.scope:SetText(cfg.localOnly and "Current zone" or "All zones")
    F.modeNote:SetText(cfg.mode=="custom" and "Click Edit to add stops, right-click to undo. Save your route with Favorite." or cfg.mode=="market" and "AH value compares one item per stop. Reopen it to scan or change targets." or
        cfg.mode=="mixed" and "Target plus nearby herbs and ore. Check your gathering skills." or
        "Dense stops and short loops rank first. Lines show direct bearings. Adjust for terrain.")
    if goal.kind=="wild" then
        F.category:SetText("Looted coins")
        F.modeNote:SetText("Gold ranks your coin loot per hour. Unmeasured zones use mapped cloth-dropping enemies as a camp density estimate.")
    elseif goal.kind=="none" and cfg.mode~="market" then
        F.modeNote:SetText(cfg.mode=="mixed" and "Farming herbs and ore together. Choose a target to prioritize one material." or "Choose a farm target or select Mixed to farm herbs and ore together.")
    elseif goal.skill then F.modeNote:SetText("Leveling: "..goal.notes) end
    showPage(math.ceil(index/4))
    if results[index] and index%4~=1 then showZone(results[index]) end
end

local function find()
    local query=F.input:GetText():lower()
    matches={}
    for _,t in ipairs(P.catalog) do
        if (not F.type or t.kind==F.type) and (query=="" or t.query:find(query,1,true)) then
            matches[#matches+1]=t
        end
    end
    materialPage=math.min(math.max(1,materialPage),math.max(1,math.ceil(#matches/9)))
    for i,b in ipairs(F.matches) do
        local t=matches[(materialPage-1)*9+i]
        b.target=t
        b:SetShown(t~=nil)
        if t then
            b:SetText(t.name)
            b.icon:SetTexture(itemIcon(t.id) or fallback[t.kind])
            b.note=t.name
            b.detail=P.professions[t.kind]
        end
    end
    F.pages:SetText(#matches==0 and "No matches" or materialPage.." / "..math.ceil(#matches/9))
end

local function buildSession()
    local v=F.sessionView
    local header=box(v,0,0,1012,65)
    icon(header,134566,17,12,40)
    label(header,71,13,410,25,gold):SetText("Farming Session")
    F.time=ns.FarmTrim.clock(header,-25,20,true)
    F.stats={}
    for i,title in ipairs({"Session value","Gold / hour","Items","Enemies killed","Harvests","XP gained"}) do
        local cell=box(v,(i-1)*169,71,166,83)
        label(cell,14,12,142,13,dim):SetText(title)
        F.stats[i]=label(cell,14,36,140,20,i==2 and green or gold)
    end
    local loot=box(v,0,161,670,351)
    label(loot,18,12,264,18,gold):SetText("Loot breakdown")
    F.unpriced=label(loot,302,17,350,11,dim)
    F.unpriced:SetJustifyH("RIGHT")
    F.empty=label(loot,50,143,574,15,dim)
    F.empty:SetText("Gather a resource or loot an enemy to see your first drop.")
    F.loot={}
    for i=1,7 do
        local b=CreateFrame("Frame",nil,loot)
        b:SetPoint("TOPLEFT",18,-42-(i-1)*38)
        b:SetSize(630,36)
        b.icon=icon(b,134400,0,3,29)
        b.title=label(b,38,6,227,13)
        b.count=label(b,269,7,61,12,gold)
        b.progress=CreateFrame("StatusBar",nil,b)
        b.progress:SetSize(145,10)
        b.progress:SetPoint("TOPLEFT",333,-13)
        b.progress:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        b.progress:SetStatusBarColor(.95,.61,.08)
        b.progress:SetMinMaxValues(0,1)
        b.value=label(b,481,5,147,14,gold)
        b.value:SetJustifyH("RIGHT")
        F.loot[i]=b
    end
    button(loot,"<",32,255,313,function() lootPage=math.max(1,lootPage-1);updateStats() end)
    F.lootPage=label(loot,291,315,87,13)
    F.lootPage:SetJustifyH("CENTER")
    button(loot,">",32,381,313,function() lootPage=lootPage+1;updateStats() end)
    local route=box(v,676,161,336,351)
    label(route,19,13,302,19,gold):SetText("Route progress")
    F.goalStats=label(route,19,36,301,12,dim)
    F.progress=label(route,19,57,301,16)
    F.bar=CreateFrame("StatusBar",nil,route)
    F.bar:SetSize(296,14)
    F.bar:SetPoint("TOPLEFT",20,-91)
    F.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    F.bar:SetStatusBarColor(.96,.61,.08)
    F.bar:SetMinMaxValues(0,1)
    F.endGuide=button(route,"End navigation",296,20,118,function() E.endGuide();updateStats() end)
    F.session=button(route,"Resume",144,20,173,function() ns.FarmSessionToggle();updateStats() end)
    button(route,"New run",144,172,173,function() ns.StartNewRoute();updateStats() end)
    button(route,"Compact tracker",296,20,211,function() showOther(ns.FarmTracker) end)
    button(route,"Session settings",296,20,249,function() showOther(ns.FarmOptions) end)
    button(route,"Back to map",296,20,301,function() showTab(false) end)
end

local function save()
    if not chosen or chosen.smallCamp or #chosen.path<2 then return end
    local copy={}
    for i,p in ipairs(chosen.path) do copy[i]={x=p.x,y=p.y,label=p.label} end
    if savedLoop(chosen) then return end
    local prefix=goal.kind=="record" and "Trail" or editing and "Custom" or "Preset"
    local name=prefix.." - "..(g.zones[chosen.zone] or chosen.name)
    table.insert(db.farmPlans,1,{name=name,zone=chosen.zone,key=goal.key,points=copy,
        target=goal.kind~="record" and goal.name or nil,reverse=cfg.reverse or false})
    updateFavorite()
end

-- Leveling uses active session time. XP includes quest and rested gains.
local function buildLeveling()
    local v=F.levelView
    local target,style,first,spots,loaded=nil,"normal",1,{},nil
    local function number(x) return tostring(math.floor(x+.5)) end
    local function duration(seconds)
        local minutes=math.ceil(seconds/60)
        return math.floor(minutes/60).."h "..(minutes%60).."m"
    end
    local head=box(v,0,0,1012,87)
    icon(head,132333,16,16,51)
    local title=label(head,82,10,280,20,gold)
    local progress=label(head,82,40,268,12,cream)
    local bar=CreateFrame("StatusBar",nil,head)
    bar:SetPoint("TOPLEFT",82,-63)
    bar:SetSize(254,9)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetMinMaxValues(0,1)
    bar:SetStatusBarColor(.94,.62,.18)
    local bg=bar:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints();bg:SetColorTexture(.19,.13,.07)
    local values={}
    for i,text in ipairs({"XP / hour","Kills / hour","XP to level","Time to level"}) do
        local x=361+(i-1)*160
        label(head,x,15,148,13,dim):SetText(text)
        values[i]=label(head,x,37,148,21,i==1 and green or gold)
    end
    local camps=box(v,0,95,664,418)
    label(camps,17,11,315,18,gold):SetText("Recommended hunting areas")
    local levelText=label(camps,337,13,110,14,gold)
    local function adjust(n)
        target=n and math.min(60,math.max(1,target+n)) or nil
        loaded=nil
        F.levelTick()
    end
    button(camps,"-",30,450,12,function() adjust(-1) end)
    button(camps,"+",30,484,12,function() adjust(1) end)
    button(camps,"My level",115,526,12,function() adjust() end)
    local toggles={}
    for i,option in ipairs({{"easy","Easier"},{"normal","Near level"},{"hard","Higher"}}) do
        toggles[i]=button(camps,option[2],106,17+(i-1)*110,48,function()
            style=option[1]
            loaded=nil
            F.levelTick()
        end)
    end
    local bandText=label(camps,355,49,287,12,dim)
    local list={}
    local function pastRates()
        local best={}
        for _,r in ipairs(db.history or {}) do
            if r.id~=db.session.id and (r.seconds or 0)>=300 and (r.kills or 0)>0 and (r.xp or 0)>0
                and r.location and not r.mixed then
                local rate=r.xp*3600/r.seconds
                best[r.location]=math.max(best[r.location] or 0,rate)
            end
        end
        return best
    end
    local function viewSpot(r,loop,hunt,choices)
        if not r then return end
        if hunt then loop=loop and not r.smallCamp end
        if editing then setEdit(false) end
        if cfg.mode=="gold" or cfg.mode=="mixed" then cfg.mode="efficient" end
        F.beforeLevel=F.beforeLevel or {cfg.route,cfg.heat,cfg.clean,cfg.layers.target}
        goal=hunt or F.grindGoal
        results=choices or spots
        F.count:SetText("Up to 8 stops")
        F.scope:SetText("All zones")
        here=currentMap()
        targetControl()
        F.layers.target:SetChecked(true)
        cfg.layers.target=true
        cfg.minimap=true
        P.updateMini()
        cfg.heat=true
        cfg.route=loop or (hunt and (hunt.sweep or hunt.pool) and not r.smallCamp) or false
        cfg.clean=false
        F.layers.heat:SetChecked(true)
        F.layers.route:SetChecked(cfg.route)
        F.clean:SetText("Hide overlays")
        for _,pair in ipairs(modes) do active(F.modes[pair[1]],pair[1]==cfg.mode,pair[2]) end
        if hunt and hunt.hunter then
            F.modeNote:SetText(hunt.name..(r.smallCamp and "  /  X marks the sighting" or "  /  Gold: search loop   Cyan: sightings"))
        elseif hunt then
            F.modeNote:SetText(hunt.name..(r.smallCamp and "   /   Spawn pins only" or ""))
        else
            F.modeNote:SetText("Amber shows the hunting area. Turn on Show route to see the loop.")
        end
        F.centerCamp=nil
        showTab(false)
        showPage(math.ceil(r.index/4))
        showZone(r)
        if loop then F.beginLoop() end
    end
    F.openHunt=function(hunt,choices,row,loop)
        viewSpot(row,loop,hunt,choices)
    end
    for i=1,5 do
        local y=84+(i-1)*53
        local card=box(camps,12,y,640,51)
        local r={}
        list[i]=r
        r.name=label(card,12,4,268,14,gold)
        r.mob=label(card,12,24,282,11,cream)
        r.density=label(card,296,4,135,12,green)
        r.coords=label(card,296,24,137,11,dim)
        r.map=button(card,"Heat map",94,435,13,function() viewSpot(r.data,false) end)
        r.loop=button(card,"Start loop",94,535,13,function() viewSpot(r.data,true) end)
        hint(r.map);hint(r.loop)
        r.map.primary=true;r.map:SetText("Heat map")
        r.frame=card
    end
    local empty=label(camps,24,171,586,15,dim)
    empty:SetText("No mapped camps in this range. Try another level or difficulty.")
    local prev=button(camps,"<",36,18,357,function() first=first-5;F.levelTick() end)
    local count=label(camps,60,358,83,12,cream)
    count:SetJustifyH("CENTER")
    local nextPage=button(camps,">",36,149,357,function() first=first+5;F.levelTick() end)
    label(camps,199,359,444,11,dim):SetText("Your zone first, then clusters with the most mapped spots.")
    label(camps,18,388,632,11,dim):SetText("Mapped spawns only. Verify enemy levels, elite status and competition before pulling.")
    local side=box(v,672,95,340,418)
    label(side,16,12,302,18,gold):SetText("Grinding session")
    local summary=label(side,16,41,309,12,cream)
    local actions=button(side,"Resume",149,16,68,function() ns.FarmSessionToggle();F.levelTick() end)
    button(side,"New run",149,173,68,function() ns.StartNewRoute();F.levelTick() end)
    label(side,16,106,300,15,gold):SetText("Most killed this run")
    local targets,history={},{}
    for i=1,4 do
        targets[i]=label(side,16,130+(i-1)*21,305,12,cream)
    end
    label(side,16,210,309,15,gold):SetText("Best runs by XP / hour")
    for i=1,3 do
        local row={}
        history[i]=row
        local y=231+(i-1)*41
        row.title=label(side,16,y,225,12,cream)
        row.title:SetHeight(40)
        row.title:SetWordWrap(true)
        row.title:SetJustifyV("MIDDLE")
        row.open=button(side,"Route",78,245,y+8,function()
            if row.run then P.routes(db,row.run.id) end
        end)
    end
    local note=label(side,16,357,308,11,dim)
    note:SetHeight(57);note:SetWordWrap(true)
    note:SetText("Runs need 5 minutes, kills and XP. Rates include all XP earned while recording, including quests and rested bonuses.")
    function F.levelTick()
        local snap=ns.LevelSnapshot()
        local level=snap and snap.level or F.lastLevel or 1
        local limit=snap and snap.limit or 0
        local xp=snap and snap.xp or 0
        local left=math.max(0,limit-xp)
        local run=db.session
        local secs=ns.Elapsed(run,GetTime())
        local rate=secs>0 and run.xp*3600/secs or 0
        title:SetText("Level "..level.."    /    "..(run.started and "Recording" or "Paused"))
        progress:SetText(limit>0 and ("%d / %d XP    (%.1f%%)"):format(xp,limit,100*xp/limit) or "XP bar unavailable")
        bar:SetValue(limit>0 and xp/limit or 0)
        values[1]:SetText(number(rate))
        values[2]:SetText(secs>0 and number(run.kills*3600/secs) or "-")
        values[3]:SetText(limit>0 and left or "-")
        values[4]:SetText(rate>0 and limit>0 and duration(left*3600/rate) or "-")
        summary:SetText(("%d min   /   %d kills   /   %d XP"):format(secs/60,run.kills,run.xp))
        actions:SetText(run.started and "Pause" or "Resume")
        local kills,historyRows={},{}
        for name,n in pairs(run.grindKills or {}) do kills[#kills+1]={name=name,n=n} end
        table.sort(kills,function(a,b) return a.n>b.n or a.n==b.n and a.name<b.name end)
        for i,t in ipairs(targets) do
            local mob=kills[i]
            t:SetText(mob and mob.n.." x "..mob.name or i==1 and "Target enemies to log kills." or "")
        end
        for _,r in ipairs(db.history or {}) do
            if r.id~=run.id and (r.seconds or 0)>=300 and (r.kills or 0)>0 and (r.xp or 0)>0 then
                historyRows[#historyRows+1]=r
            end
        end
        table.sort(historyRows,function(a,b) return a.xp*b.seconds>b.xp*a.seconds end)
        for i,row in ipairs(history) do
            local r=historyRows[i]
            row.run=r
            row.title:SetText(r and number(r.xp*3600/r.seconds).."  /  "..(r.location or "Run") or i==1 and "Save a run to compare areas." or "")
            row.open:SetShown(r and r.route and r.route.points and #r.route.points>=2 or false)
        end
        local auto=math.min(60,math.max(1,level))
        if not target or (F.lastLevel and F.lastLevel~=level and target==F.lastLevel) then target=auto end
        F.lastLevel=level
        local zone=currentMap()
        local key=target..":"..style..":"..tostring(zone)
        if loaded~=key then
            loaded=key
            first=1
            F.grindGoal=P.grindGoal(target,style,UnitFactionGroup("player"))
            spots=P.rank(F.grindGoal,{mode="efficient",stops=8},zone)
            for i,r in ipairs(spots) do r.index=i end
        end
        for i,bt in ipairs(toggles) do active(bt,style==({"easy","normal","hard"})[i],({"Easier","Near level","Higher"})[i]) end
        levelText:SetText("Level "..target)
        bandText:SetText("Enemy levels "..F.grindGoal.low.." - "..F.grindGoal.high)
        count:SetText(math.ceil(first/5).." / "..math.max(1,math.ceil(#spots/5)))
        prev:SetEnabled(first>1);nextPage:SetEnabled(first+4<#spots)
        empty:SetShown(#spots==0)
        local rates=pastRates()
        for i,row in ipairs(list) do
            local r=spots[first+i-1]
            row.data=r
            row.frame:SetShown(r~=nil)
            if r then
                row.name:SetText(r.name..(r.here and "  * Here" or ""))
                row.mob:SetText(r.prey.."   /   Lv "..r.range)
                row.density:SetText(rates[r.name] and number(rates[r.name]).." XP/h *" or #r.camp.." spawn cells")
                row.map.note=r.name.."   /   "..r.prey
                row.map.detail=#r.camp.." mapped spawn cells. "..(rates[r.name] and "* Your best XP/hour for this zone, all runs of 5+ minutes with kills and XP." or "Heat shows recorded locations, not live spawns.")
                row.loop.note="Follow the loop"
                row.loop.detail=#r.path.." stops. Starts recording if paused. Travel to this zone and check terrain first."
                row.coords:SetText(("%.1f, %.1f"):format(r.focus.x*100,r.focus.y*100))
            end
        end
    end
end

local function build()
    ui=ns.FarmUI
    F=box(UIParent,0,0,1052,608)
    F:ClearAllPoints()
    F:SetPoint("CENTER")
    F:SetFrameStrata("HIGH")
    F:SetClampedToScreen(true)
    _G.SimpleFarmPlanner=F
    table.insert(UISpecialFrames,"SimpleFarmPlanner")
    F:EnableMouse(true)
    F:SetMovable(true)
    F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart",F.StartMoving)
    F:SetScript("OnDragStop",F.StopMovingOrSizing)
    local top=box(F,7,6,1038,61)
    local brand=icon(top,"Interface\\AddOns\\SimpleFarm\\Media\\SimpleAddons",13,9,42)
    brand:SetTexCoord(.115,.915,.09,.89)
    label(top,66,10,206,25,gold):SetText("SimpleFarm")
    label(top,68,37,199,12,dim):SetText("Farming Intelligence")
    F.mapTab=button(top,"Map",52,243,18,function() showTab(false) end)
    F.runTab=button(top,"Session",69,299,18,function() showTab(true) end)
    F.levelTab=button(top,"Leveling",75,372,18,function() showTab("level") end)
    F.dropTab=button(top,"Rare Drops",91,451,18,function() showTab("drops") end)
    button(top,"Favorites",79,546,18,function() F.library.browse(true) end)
    button(top,"History",68,629,18,function() showOther(function() E.history(function() P.open(db) end) end) end)
    F.mini=button(top,"Mini route",78,701,18,function() cfg.minimap=not cfg.minimap;P.updateMini() end)
    F.mini.statusToggle=true
    F.world=button(top,"World: On",78,783,18,function()
        cfg.worldRoutes=not cfg.worldRoutes
        P.updateMini()
    end)
    F.world.statusToggle=true
    F.world.note="World map (M)"
    F.world.detail="Show the active route or preview on the matching zone map, including resource hotspots and hunting areas."
    button(top,"Settings",68,865,18,function() showOther(ns.FarmOptions) end)
    button(top,"_",32,937,18,function() showOther(ns.FarmTracker) end)
    button(top,"X",35,974,18,function() F:Hide() end)
    F.planning=CreateFrame("Frame",nil,F)
    F.planning:SetSize(1012,514)
    F.planning:SetPoint("TOPLEFT",20,-76)
    F.sessionView=CreateFrame("Frame",nil,F)
    F.sessionView:SetAllPoints(F.planning)
    F.levelView=CreateFrame("Frame",nil,F)
    F.levelView:SetAllPoints(F.planning)
    F.dropView=CreateFrame("Frame",nil,F)
    F.dropView:SetAllPoints(F.planning)
    F.dropView:Hide()
    buildLeveling()
    ns.Hunts.build(F,box,label,button,active,icon,currentMap,F.openHunt)
    buildSession()

    local v=F.planning
    local left=box(v,0,0,198,514)
    label(left,14,12,170,16,gold):SetText("Farm target")
    local function blankRoute(zone)
        if not zone then
            F.modeNote:SetText("Choose a zone before placing stops.")
            return
        end
        cfg.mode="custom"
        results={{zone=zone,name=g.zones[zone] or "Custom route",count=0,spots=0,path={},manual=true}}
        for _,pair in ipairs(modes) do active(F.modes[pair[1]],pair[1]=="custom",pair[2]) end
        setEdit(true)
        showPage(1)
    end
    local function clearMap()
        local zone=chosen and chosen.zone or F.zone or currentMap()
        local custom=cfg.mode=="custom" or editing
        E.endGuide()
        cfg.mode=custom and "custom" or "efficient"
        rank("none")
        here=zone
        F.blankMap=true
        if custom and zone then
            blankRoute(zone)
        else
            showZone(nil)
            F.modeNote:SetText("Map cleared. Select Custom to place stops, or choose a farm target.")
        end
    end
    local function clearTarget()
        F.search:Hide()
        rank("none",chosen and chosen.zone)
    end
    F.clearTarget=button(left,"X",26,159,41,clearTarget)
    F.clearTarget.note="Clear target"
    F.clearTarget.detail="Remove the selected item or profession. Mixed can plan for both herbs and ore."
    hint(F.clearTarget)
    F.target=button(left,"Choose item",142,13,41,function()
        F.type=nil;F.search:Show();F.input:SetText("");find();F.input:SetFocus()
    end)
    hint(F.target)
    F.category=label(left,16,70,170,12,dim)
    F.scope=button(left,"All zones",172,13,99,function() cfg.localOnly=not cfg.localOnly;rank(goal.key) end)
    F.count=button(left,"Stops",172,13,128,function()
        cfg.stops=cfg.stops==8 and 12 or cfg.stops==12 and 20 or cfg.stops==20 and 30 or 8
        rank(goal.key,chosen and chosen.zone)
    end)
    label(left,14,168,171,16,gold):SetText("Map layers")
    F.layers={}
    local function check(key,title,y)
        local b=CreateFrame("CheckButton",nil,left,"UICheckButtonTemplate")
        b:SetSize(26,26)
        b:SetPoint("TOPLEFT",12,-y)
        b:SetHitRectInsets(0,-144,0,0)
        local t=label(left,42,y+3,142,13)
        t:SetText(title)
        local overlay=key~="route" and key~="heat"
        local src=overlay and cfg.layers or cfg
        b:SetChecked(src[key])
        b:SetScript("OnClick",function(self)
            src[key]=self:GetChecked() and true or false
            if overlay and src[key] then cfg.clean=false;F.blankMap=nil end
            F.clean:SetText(cfg.clean and "Show overlays" or "Hide overlays")
            renderMap()
        end)
        F.layers[key]=b
    end
    check("target","Target spots",193)
    check("herb","Herbalism",219)
    check("ore","Mining",245)
    check("fish","Fishing pools",271)
    check("chest","Treasure",297)
    check("heat","Heat map",323)
    check("route","Show route",349)
    F.opacity=button(left,"",172,13,386,function()
        cfg.intensity=cfg.intensity%100+25
        F.opacity:SetText("Heat   "..cfg.intensity.."%");renderMap()
    end)
    F.opacity:SetText("Heat   "..cfg.intensity.."%")
    F.clean=button(left,"",172,13,419,function()
        if F.blankMap then F.blankMap=nil;cfg.clean=false else cfg.clean=not cfg.clean end
        F.clean:SetText(cfg.clean and "Show overlays" or "Hide overlays")
        renderMap()
    end)
    F.clean:SetText(cfg.clean and "Show overlays" or "Hide overlays")
    F.wipe=button(left,"Clear map",83,13,448,clearMap)
    F.wipe.note="Clear map"
    F.wipe.detail="Remove the displayed stops and overlays and end navigation. Saved routes and session totals are kept."
    hint(F.wipe)
    F.undo=button(left,"Undo last",83,102,448,function()
        if not chosen or #chosen.path==0 then return end
        if not editing then setEdit(true) end
        F.removeStop(#chosen.path)
    end)
    button(left,"Find a farm",172,13,477,function() F.suggest:Show() end)

    F.modes={}
    for i,pair in ipairs(modes) do
        local key=pair[1]
        F.modes[key]=button(v,pair[2],110,206+(i-1)*114,1,function()
            if key=="custom" and not chosen then
                blankRoute(F.zone or currentMap())
                return
            end
            cfg.mode=key
            local k=key=="gold" and "wild" or goal.kind=="wild" and cfg.target or goal.key
            rank(k,key~="market" and key~="gold" and chosen and chosen.zone or nil)
            if key=="market" then F.openGold() end
            if key=="custom" and chosen then setEdit(true);renderMap() end
        end)
    end
    F.zoneTitle=label(v,211,27,553,16,gold)
    F.zoneTitle:SetJustifyH("CENTER")
    F.modeNote=label(v,211,48,553,12,dim)
    F.modeNote:SetHeight(31);F.modeNote:SetWordWrap(true);F.modeNote:SetJustifyH("CENTER")
    local surround=box(v,205,81,565,375)
    local viewport=CreateFrame("Frame",nil,surround)
    viewport:SetPoint("TOPLEFT",6,-6)
    viewport:SetSize(553,363)
    viewport:SetClipsChildren(true)
    local chart=CreateFrame("Frame",nil,viewport)
    F.viewport,F.canvas=viewport,chart
    chart:SetSize(553,363)
    chart.zoom=1
    panMap(0,0)
    local function zoomBy(factor)
        local old=chart.zoom
        local zoom=math.min(4,math.max(1,old*factor))
        if zoom==old then return end
        local w,h=viewport:GetWidth(),viewport:GetHeight()
        local ratio=zoom/old
        chart.zoom=zoom
        chart.drag=nil
        chart:SetSize(w*zoom,h*zoom)
        panMap((chart.panX+w/2)*ratio-w/2,(chart.panY+h/2)*ratio-h/2)
        renderMap()
    end
    F.plus=button(viewport,"+",30,514,9,function() zoomBy(1.5) end)
    F.minus=button(viewport,"-",30,514,36,function() zoomBy(1/1.5) end)
    for _,b in ipairs({F.plus,F.minus}) do
        b:SetFrameLevel(chart:GetFrameLevel()+15)
        b.caption:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",17,"")
        b.detail="Drag the enlarged map to pan. Use the middle button while editing."
        hint(b)
    end
    F.plus.note="Zoom in"
    F.minus.note="Zoom out"
    chart:SetClipsChildren(true)
    chart.tiles,chart.overlays,chart.pins,chart.glows,chart.lines,chart.steps={},{},{},{},{},{}
    local base=chart:CreateTexture(nil,"BACKGROUND",nil,-8)
    base:SetAllPoints()
    base:SetTexture("Interface\\AddOns\\SimpleFarm\\Media\\Parchment")
    F.mapTitle=label(v,211,458,553,15,gold)
    F.mapTitle:SetJustifyH("CENTER")
    F.player=CreateFrame("Frame",nil,chart)
    F.player:SetSize(19,19)
    F.player:SetFrameLevel(chart:GetFrameLevel()+7)
    F.player:EnableMouse(false)
    F.arrow=icon(F.player,"Interface\\Minimap\\MinimapArrow",0,0,19)
    F.player:Hide()
    F.emptyMap=label(viewport,23,155,508,16,{.12,.07,.02})
    F.emptyMap:SetText("No route here. Search for another material or choose All zones.")
    chart:EnableMouse(true)
    local hoverTime=0
    chart:SetScript("OnUpdate",function(self,dt)
        if self.drag then
            local x,y=GetCursorPosition()
            local scale=self:GetEffectiveScale()
            panMap(self.drag.x-x/scale,self.drag.y+y/scale)
            return
        end
        hoverTime=hoverTime+dt
        if hoverTime>=.07 then hoverTime=0;chartHover(self) end
    end)
    chart:SetScript("OnLeave",function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    chart:SetScript("OnMouseUp",function(self) self.drag=nil end)
    chart:SetScript("OnHide",function(self) self.drag=nil end)
    local function changedStops()
        if E.guide then E.endGuide() end
        chosen.yards=nil
        chosen.value,chosen.quotes,chosen.auction=nil,nil,nil
        chosen.smallCamp=nil
        chosen.camp=nil
        chosen.manual=true
        if #chosen.path==0 then F.blankMap=true end
        showZone(chosen)
    end
    function F.removeStop(i)
        if not chosen or not chosen.path[i] then return end
        table.remove(chosen.path,i)
        changedStops()
    end
    chart:SetScript("OnMouseDown",function(self,click)
        if self.zoom>1 and (click=="MiddleButton" or (not editing and click=="LeftButton")) then
            local x,y=GetCursorPosition()
            local scale=self:GetEffectiveScale()
            self.drag={x=self.panX+x/scale,y=self.panY-y/scale}
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
            return
        end
        if click=="MiddleButton" or not editing or not chosen then return end
        local x,y=GetCursorPosition()
        local scale=chart:GetEffectiveScale()
        x,y=(x/scale-chart:GetLeft())/chart:GetWidth(),(chart:GetTop()-y/scale)/chart:GetHeight()
        if x<0 or x>1 or y<0 or y>1 then return end
        if click=="RightButton" then
            local closest,best=nil,15*15
            for i,p in ipairs(chosen.path) do
                local dist=((x-p.x)*chart:GetWidth())^2+((y-p.y)*chart:GetHeight())^2
                if dist<=best then closest,best=i,dist end
            end
            F.removeStop(closest or #chosen.path)
        elseif click=="LeftButton" and #chosen.path<30 then
            table.insert(chosen.path,{x=x,y=y,label=goal.kind=="none" and "Custom stop" or goal.name,map=chosen.zone,zone=chosen.name})
            changedStops()
        end
    end)
    F.edit=button(v,"Edit",74,425,484,function()
        setEdit(not editing)
        renderMap()
    end)
    F.save=button(v,"Favorite",103,317,484,save)
    function F.beginLoop()
        if not chosen or #chosen.path<2 then return end
        if not db.session.started then ns.FarmSessionToggle() end
        if not cfg.minimap then cfg.minimap=true;P.updateMini() end
        local heat=chosen.camp and not goal.hunter and not goal.pool and not goal.sweep and cfg.heat and not cfg.clean
        E.startGuide(chosen.path,false,cfg.reverse,true,heat and cfg.intensity or nil)
        if E.guide and E.guide.original==chosen.path then
            E.guide.sightings=goal.hunter and cfg.layers.target and not cfg.clean and chosen.camp or nil
            if cfg.heat and not cfg.clean and not goal.hunter and (not chosen.camp or goal.pool or goal.sweep) then
                E.guide.cloud=cfg.intensity
            end
            showOther(ns.FarmTracker)
        end
    end
    F.start=button(v,"Start route",130,504,484,F.beginLoop)
    F.start.primary=true;F.start:SetText("Start route")
    F.stopRoute=button(v,"Stop route",130,639,484,function()
        if not E.guide then return end
        E.endGuide()
        ns.StopRoute()
        P.refreshGuideButtons()
    end)
    F.stopRoute.note="Stop route"
    F.stopRoute.detail="End navigation and stop recording this session."
    hint(F.stopRoute)
    F.reverse=button(v,"",101,211,484,function()
        cfg.reverse=not cfg.reverse
        updateFavorite()
        F.reverse:SetText(cfg.reverse and "Reverse" or "Forward")
    end)
    F.reverse:SetText(cfg.reverse and "Reverse" or "Forward")

    local right=box(v,776,0,236,514)
    F.zonePanel=right
    label(right,13,11,211,16,gold):SetText("Recommended zones")
    F.areas={}
    for i=1,4 do
        local b=button(right,"",208,14,42+(i-1)*49,function(self) showZone(self.row) end)
        hint(b)
        b.sub=label(right,18,68+(i-1)*49,206,12,dim)
        F.areas[i]=b
    end
    F.prevZone=button(right,"<",42,16,239,function() showPage(zonePage-1) end)
    F.page=label(right,63,241,110,12)
    F.page:SetJustifyH("CENTER")
    F.nextZone=button(right,">",42,177,239,function() showPage(zonePage+1) end)
    F.detailTitle=label(right,14,280,208,16,gold)
    F.detailTitle:SetText("Route details")
    F.details={}
    for i=1,6 do F.details[i]=label(right,15,311+(i-1)*24,206,12,i==4 and green or cream) end
    F.levelButton=button(right,"Level profession",208,14,472,function() end)

    local function popup(title,w,h)
        local p=box(F,0,0,w,h)
        p:ClearAllPoints()
        p:SetPoint("CENTER")
        p:SetFrameLevel(F:GetFrameLevel()+90)
        p:EnableMouse(true)
        p:Hide()
        label(p,20,16,w-74,18,gold):SetText(title)
        button(p,"X",26,w-47,14,function() p:Hide() end)
        return p
    end
    F.skills=popup("Profession leveling",376,306)
    local skill=F.skills
    local profession="herb"
    local herb,ore,skin,fish,note
    local function selectSkill(k)
        profession=k
        active(herb,k=="herb","Herbalism")
        active(ore,k=="ore","Mining")
        active(skin,k=="skin","Skinning")
        active(fish,k=="fish","Fishing")
        if k=="skin" then
            note:SetText("Choose beasts near your skill rank. Kill and loot each beast before skinning it.")
        elseif k=="fish" then
            note:SetText("Fishing routes favor easier waters. Open-water catches also count toward leveling.")
        else
            note:SetText("Focus on recently unlocked nodes. Enter your new rank as you level up.")
        end
    end
    herb=button(skill,"Herbalism",162,22,54,function() selectSkill("herb") end)
    ore=button(skill,"Mining",162,192,54,function() selectSkill("ore") end)
    skin=button(skill,"Skinning",162,22,84,function() selectSkill("skin") end)
    fish=button(skill,"Fishing",162,192,84,function() selectSkill("fish") end)
    label(skill,23,130,194,14,cream):SetText("Current skill rank")
    local input=CreateFrame("EditBox",nil,skill,"InputBoxTemplate")
    input:SetSize(90,26)
    input:SetPoint("TOPLEFT",245,-126)
    input:SetAutoFocus(false)
    input:SetNumeric(true)
    input:SetMaxLetters(3)
    note=label(skill,23,167,330,12,dim)
    note:SetHeight(64)
    note:SetWordWrap(true)
    local function calculate()
        local n=tonumber(input:GetText())
        if not n or n%1~=0 or n<1 or n>300 then note:SetText("Enter your current rank from 1 through 300.");return end
        local t=P.levelGoal(profession,n)
        if not next(t.keys) then note:SetText("No matching nodes at this rank.");return end
        cfg.lastRank=n
        cfg.mode="efficient"
        cfg.localOnly=false
        cfg.layers.target=true
        F.layers.target:SetChecked(true)
        cfg.clean=false
        F.clean:SetText("Hide overlays")
        skill:Hide()
        rank(t.key)
    end
    button(skill,"Build leveling route",332,22,248,calculate)
    input:SetScript("OnEnterPressed",calculate)
    input:SetScript("OnEscapePressed",function() skill:Hide() end)
    skill:SetScript("OnHide",function() input:ClearFocus() end)
    F.levelButton:SetScript("OnClick",function()
        skill:Show()
        selectSkill((goal.kind=="ore" or goal.kind=="skin" or goal.kind=="fish") and goal.kind or "herb")
        input:SetText(tostring(goal.skill or cfg.lastRank or ""))
        input:SetFocus()
        input:HighlightText()
    end)

    F.gold=popup("Auction House  /  Farm prices",602,492)
    local ah=F.gold
    local market=ns.Market
    local group,offset="All",0
    local groups={All="All",ore="Mining",herb="Herbs",fish="Fishing",drop="Drops"}
    local tabs,rows={},{}
    local info=label(ah,23,51,560,12,cream)
    local summary=label(ah,23,75,559,12,dim)
    for i,k in ipairs({"All","ore","herb","fish","drop"}) do
        tabs[k]=button(ah,groups[k],107,23+(i-1)*112,103,function()
            group=k
            offset=0
            F.refreshGold()
        end)
    end
    label(ah,29,139,307,12,gold):SetText("Farm target")
    label(ah,348,139,128,12,gold):SetText("AH price each")
    label(ah,485,139,92,12,gold):SetText("Route")
    for i=1,6 do
        local y=163+(i-1)*32
        local r={}
        rows[i]=r
        r.name=label(ah,29,y,303,12)
        r.price=label(ah,348,y,132,12,green)
        r.pick=button(ah,"Plan farm",99,478,y-4,function()
            if not r.target then return end
            cfg.mode="market"
            cfg.localOnly=false
            rank(r.target.key)
            if results[1] then
                ah:Hide()
                showPage(1)
            else
                ah.status:SetText("No mapped loop for this item. Pick another target.")
            end
        end)
        hint(r.pick)
    end
    local empty=label(ah,24,222,554,13,cream)
    empty:SetJustifyH("CENTER")
    local prev=button(ah,"<",46,23,355,function() offset=offset-6;F.refreshGold() end)
    local nextPage=button(ah,">",46,530,355,function() offset=offset+6;F.refreshGold() end)
    local page=label(ah,77,357,443,12)
    page:SetJustifyH("CENTER")
    label(ah,23,387,561,12,dim):SetText("Prices use typical asks per unit. Route totals assume one item per priced stop.")
    local timer=label(ah,23,407,560,12,cream)
    local function showCooldown()
        local n=market.cooldown()
        timer:SetText(n>0 and ("Next full scan in %d:%02d"):format(math.floor(n/60),n%60)
            or "Open the Auction House to scan all items. You can plan routes anywhere.")
    end
    ah.status=label(ah,23,430,355,13,gold)
    ah.status:SetHeight(42)
    ah.status:SetWordWrap(true)
    ah.scan=button(ah,"Scan full AH",177,400,436,function()
        market.scanHouse(ah.status,function()
            offset=0
            if cfg.mode=="market" and not editing then rank(goal.key) end
            F.refreshGold()
        end)
    end)
    market.bindProgress(ah.scan,ah.status,"Scan full AH")
    function F.refreshGold()
        local prices,seen={},{}
        for _,t in ipairs(P.catalog) do
            if t.id and t.id>0 and not seen[t.id] and (group=="All" or group==t.kind) then
                local amount=market.price(t.id)
                if amount and amount>0 then
                    seen[t.id]=true
                    prices[#prices+1]={target=t,value=amount}
                end
            end
        end
        table.sort(prices,function(a,b)
            if a.value==b.value then return a.target.name<b.target.name end
            return a.value>b.value
        end)
        for key,b in pairs(tabs) do active(b,group==key,groups[key]) end
        local last=market.lastHouse()
        local now=GetServerTime and GetServerTime() or time()
        info:SetText(last and ("Last full scan   /   %d listings   /   %d items priced   /   %d min ago"):format(
            last.total,last.count,math.max(0,math.floor((now-last.at)/60))) or "Open the Auction House and click Scan full AH. Your farm target does not limit the scan.")
        summary:SetText(last and last.missed>0 and ("%d unreadable listings. Earlier quotes kept where needed."):format(last.missed)
            or "Choose a material or drop to see its best mapped routes. Higher unit prices appear first.")
        offset=math.max(0,math.min(offset,math.floor(math.max(0,#prices-1)/6)*6))
        for i,r in ipairs(rows) do
            local entry=prices[offset+i]
            r.target=entry and entry.target
            r.pick:SetShown(entry~=nil)
            r.name:SetText(entry and entry.target.name or "")
            r.price:SetText(entry and money(entry.value) or "")
            if entry then
                r.pick.note=entry.target.name
                r.pick.detail=market.details(entry.target.id,money)
                r.name:SetWordWrap(true)
                r.name:SetHeight(31)
            end
        end
        empty:SetText(last and "No priced farm targets in this category." or "Scan the Auction House to compare farm targets.")
        empty:SetShown(#prices==0)
        prev:SetEnabled(offset>0)
        nextPage:SetEnabled(offset+6<#prices)
        page:SetText(("%d farm targets   /   Page %d of %d"):format(#prices,offset/6+1,math.max(1,math.ceil(#prices/6))))
    end
    function F.openGold()
        F.refreshGold()
        showCooldown()
        ah.status:SetText(market.scanStatus() or "Scans all buyouts. Full scans have a 15-minute cooldown.")
        ah:Show()
    end
    F.search=popup("Choose a farm target",456,451)
    local search=F.search
    F.input=CreateFrame("EditBox",nil,search,"InputBoxTemplate")
    F.input:SetSize(292,26)
    button(search,"Clear target",104,330,53,clearTarget)
    F.input:SetPoint("TOPLEFT",28,-52)
    F.input:SetAutoFocus(false)
    F.input:SetScript("OnEscapePressed",function() search:Hide() end)
    F.input:SetScript("OnTextChanged",function() materialPage=1;find() end)
    F.input:SetScript("OnEnterPressed",function() if matches[1] then rank(matches[1].key);search:Hide() end end)
    search:SetScript("OnHide",function() F.input:ClearFocus() end)
    for i,k in ipairs({"all","herb","ore","fish","chest","drop"}) do
        button(search,({"All","Herbs","Ore","Fish","Chests","Drops"})[i],67,20+(i-1)*70,88,function()
            F.type=k~="all" and k or nil
            materialPage=1
            find()
        end)
    end
    label(search,23,119,412,12,dim):SetText("Search for a material, recipe, drop or item ID")
    F.matches={}
    for i=1,9 do
        local b=button(search,"",412,22,146+(i-1)*28,function(self)
            search:Hide();rank(self.target.key)
        end)
        b.icon=icon(b,134400,6,3,18)
        b.caption:SetWidth(352)
        hint(b)
        F.matches[i]=b
    end
    F.pages=label(search,153,407,150,13)
    F.pages:SetJustifyH("CENTER")
    button(search,"<",42,23,405,function() materialPage=materialPage-1;find() end)
    button(search,">",42,391,405,function() materialPage=materialPage+1;find() end)
    search:EnableMouseWheel(true)
    search:SetScript("OnMouseWheel",function(_,d) materialPage=materialPage-d;find() end)

    F.suggest=popup("What should I farm?",418,343)
    local suggest=F.suggest
    label(suggest,21,49,376,13,dim):SetText("Pick an activity and preview its strongest loop.")
    for i,choice in ipairs({{"ore","Mining","Best concentration of ore"},
        {"herb","Herbalism","Dense gathering circuits"},{"fish","Fishing","Schools and floating wreckage"},
        {"chest","Treasure","Chest clusters"},{"drop:4306","Cloth","Silk Cloth from mapped enemies"}}) do
        local y=83+(i-1)*42
        button(suggest,choice[2],126,20,y,function()
            if cfg.mode~="market" then cfg.mode="efficient" end
            suggest:Hide()
            local t=P.suggest(choice[1],cfg,currentMap())
            rank(t.key)
        end)
        label(suggest,154,y+3,248,12,dim):SetText(choice[3])
    end
    button(suggest,"Best recorded run",372,21,299,function()
        local best
        for _,run in ipairs(db.history) do
            if run.seconds>=60 and run.route and run.route.points and #run.route.points>=2 and (not best or run.rate>best.rate) then best=run end
        end
        if best then suggest:Hide();P.routes(db,best.id)
        else suggest:Hide();showTab(true);F.empty:SetText("Record a run of at least a minute to compare your farms.") end
    end)

    F.library=popup("History  /  Routes",646,414)
    local lib=F.library
    local offset=0
    local favoritesOnly=false
    local pendingDelete
    lib.rows={}
    lib:SetScript("OnUpdate",function()
        if pendingDelete and GetTime()>pendingDelete.expires then lib.update() end
    end)
    lib.hint=label(lib,22,82,606,12,dim)
    local allTab,favTab
    function lib.browse(favorites)
        favoritesOnly=favorites==true
        offset=0
        lib:Show()
        lib.update()
    end
    allTab=button(lib,"All routes",142,21,48,function() lib.browse(false) end)
    favTab=button(lib,"Favorites",143,169,48,function() lib.browse(true) end)
    button(lib,"Run history",124,318,48,function()
        lib:Hide()
        showOther(function() E.history(function() P.open(db) end) end)
    end)
    local rename=CreateFrame("EditBox",nil,lib,"InputBoxTemplate")
    rename:SetSize(350,24)
    rename:SetPoint("TOPLEFT",31,-366)
    rename:SetAutoFocus(false)
    rename:SetMaxLetters(42)
    local editingRoute
    local function commitName()
        local name=rename:GetText():match("^%s*(.-)%s*$")
        if not editingRoute or name=="" then return end
        editingRoute.name=name
        if editingRoute.slot then
            db.farmPlans[editingRoute.slot].name=name
        else
            editingRoute.first.farmName=name
        end
        lib.update()
    end
    lib.apply=button(lib,"Save name",109,393,366,commitName)
    lib.cancel=button(lib,"Cancel",110,510,366,function() lib.update() end)
    rename:SetScript("OnEnterPressed",commitName)
    rename:SetScript("OnEscapePressed",function() lib.update() end)
    local function renameMode(route)
        editingRoute=route
        rename:SetShown(route~=nil)
        lib.apply:SetShown(route~=nil)
        lib.cancel:SetShown(route~=nil)
        lib.prev:SetShown(not route)
        lib.next:SetShown(not route)
        lib.page:SetShown(not route)
        if route then
            pendingDelete=nil
            rename:SetText(route.name)
            rename:SetFocus();rename:HighlightText()
            lib.hint:SetText("Enter a route name below and press Enter to save.")
        else rename:ClearFocus() end
    end
    local routes={}
    lib:SetScript("OnHide",function() pendingDelete=nil;rename:ClearFocus() end)
    local function addRun(run,title)
        local leg
        local number=0
        for _,p in ipairs(run.route and run.route.points or {}) do
            if not leg or p.gap or p.map~=leg.zone then
                number=number+1
                leg={points={},first=p,name=p.farmName or (title.."  #"..number),zone=p.map,id=run.id}
            end
            if g.maps[p.map] and p.x and p.y then
                leg.points[#leg.points+1]=p
                if #leg.points==2 and not leg.first.farmRemoved then routes[#routes+1]=leg end
            end
        end
    end
    function lib.update(runID,map)
        pendingDelete=nil
        renameMode(nil)
        active(allTab,not favoritesOnly,"All routes")
        active(favTab,favoritesOnly,"Favorites")
        routes={}
        for i,saved in ipairs(db.farmPlans) do
            routes[#routes+1]={name=saved.name,zone=saved.zone,key=saved.key,points=saved.points,slot=i,target=saved.target,reverse=saved.reverse}
        end
        if not favoritesOnly or runID then
            addRun(db.session,"Current trail")
            for _,run in ipairs(db.history) do
                if run.id~=db.session.id then
                    local stamp=tonumber(run.date)
                    local title=run.name or (stamp and date("%b %d, %H:%M",stamp)) or run.date or "Recorded run"
                    addRun(run,title)
                end
            end
        end
        if runID then
            local longest=0
            for i,r in ipairs(routes) do
                if r.id==runID and (not map or r.zone==map) and #r.points>longest then
                    offset=i-1
                    longest=#r.points
                end
            end
            if longest>0 then
                lib.rows[1]:GetScript("OnClick")(lib.rows[1])
                return
            end
        end
        offset=math.max(0,math.min(offset,math.floor(math.max(0,#routes-1)/8)*8))
        lib.page:SetText((math.floor(offset/8)+1).." / "..math.max(1,math.ceil(#routes/8)))
        lib.prev:SetEnabled(offset>0)
        lib.next:SetEnabled(offset+8<#routes)
        lib.hint:SetText(#routes==0 and "Click Favorite below the map to save a loop." or
            favoritesOnly and "Select a favorite to load it on the map." or "Select a route to preview it. Use + Fav to keep a copy of a recorded trail.")
        for i,b in ipairs(lib.rows) do
            local saved=routes[i+offset]
            b:SetShown(saved~=nil)
            b.remove:SetShown(saved~=nil)
            b.rename:SetShown(saved~=nil)
            b.star:SetShown(saved~=nil)
            if saved then
                b.remove:SetText("Delete")
                b.star:SetText(saved.slot and "Saved" or "+ Fav")
                b.star:SetEnabled(not saved.slot)
                local zoneName=g.zones[saved.zone] or "Unknown zone"
                local suffix=saved.slot and saved.name:find(zoneName,1,true) and saved.target or zoneName
                if suffix==zoneName and saved.name:find(zoneName,1,true) then suffix=nil end
                b:SetText(saved.name..(suffix and "  /  "..suffix or ""))
            end
        end
    end
    for i=1,8 do
        local b=button(lib,"",372,21,111+(i-1)*30,function()
            local saved=routes[i+offset]
            if not saved then return end
            lib:Hide();showTab(false)
            if editing then setEdit(false) end
            goal=saved.key and P.resolve(saved.key) or {key="record",name=saved.name,kind="record"}
            if saved.slot and saved.reverse~=nil then
                cfg.reverse=saved.reverse
                F.reverse:SetText(cfg.reverse and "Reverse" or "Forward")
            end
            targetControl()
            F.target.note=goal.name
            F.category:SetText(saved.slot and "Favorite route" or "Recorded trail")
            F.target.detail="Choose another farm target."
            local path={}
            local n=math.min(#saved.points,30)
            for j=1,n do
                local p=saved.points[1+math.floor((j-1)*(#saved.points-1)/(n-1))]
                path[j]={map=saved.zone,zone=g.zones[saved.zone],x=p.x,y=p.y,label=p.label or ("Trail point "..j)}
            end
            results={{zone=saved.zone,name=g.zones[saved.zone],count=#saved.points,spots=#saved.points,path=path}}
            cfg.route=true;F.layers.route:SetChecked(true)
            showPage(1)
            F.modeNote:SetText(saved.slot and "Favorite route loaded. Edit the numbered stops or start the loop." or "Recorded trail sampled to 30 stops or fewer. The final leg closes the loop.")
        end)
        local y=111+(i-1)*30
        b.rename=button(lib,"Rename",80,464,y,function()
            local route=routes[i+offset]
            lib.update()
            renameMode(route)
        end)
        b.star=button(lib,"+ Fav",62,398,y,function()
            local route=routes[i+offset]
            if not route or route.slot then return end
            local points={}
            for j,p in ipairs(route.points) do points[j]={x=p.x,y=p.y,label=p.label} end
            table.insert(db.farmPlans,1,{name=route.name,zone=route.zone,points=points})
            lib.browse(true)
        end)
        b.remove=button(lib,"Delete",76,549,y,function(self)
            local route=routes[i+offset]
            if not route then return end
            if pendingDelete==route and GetTime()<=route.expires then
                if route.slot then
                    table.remove(db.farmPlans,route.slot)
                    updateFavorite()
                else
                    -- Retain the run totals and drop samples in History.
                    route.first.farmRemoved=true
                end
                lib.update()
                return
            end
            renameMode(nil)
            for _,row in ipairs(lib.rows) do row.remove:SetText("Delete") end
            pendingDelete=route
            route.expires=GetTime()+5
            self:SetText("Confirm")
            lib.hint:SetText("Confirm deletion of "..route.name..". Session earnings stay in History.")
        end)
        lib.rows[i]=b
    end
    lib.page=label(lib,267,369,122,13,cream)
    lib.page:SetJustifyH("CENTER")
    lib.prev=button(lib,"<",62,22,366,function() offset=offset-8;lib.update() end)
    lib.next=button(lib,">",62,560,366,function() offset=offset+8;lib.update() end)
    hint(F.start);hint(F.edit)
    F:SetScript("OnHide",function() skill:Hide();ah:Hide(); search:Hide();lib:Hide();suggest:Hide() end)
    F:SetScript("OnMouseWheel",function(_,d)
        if lib:IsShown() then
            if not editingRoute then offset=offset-d*8;lib.update() end
        elseif v:IsShown() and not search:IsShown() and not suggest:IsShown() then showPage(zonePage-d) end
    end)
    F:EnableMouseWheel(true)
    local t=0
    F:SetScript("OnUpdate",function(_,dt)
        t=t+dt
        if t<1 then return end
        t=0
        if ah:IsShown() then showCooldown() end
        if F.dropView:IsShown() then F.dropTick()
        elseif F.levelView:IsShown() then F.levelTick()
        elseif F.sessionView:IsShown() then updateStats()
        else
            F.player:Hide()
            if F.zone and F.zone==currentMap() and C_Map.GetPlayerMapPosition then
                local ok,pos=pcall(C_Map.GetPlayerMapPosition,F.zone,"player")
                if ok and pos and not (issecretvalue and issecretvalue(pos)) then
                    local readable,x,y=pcall(pos.GetXY,pos)
                    if readable and x and y and not (issecretvalue and (issecretvalue(x) or issecretvalue(y))) then
                        F.player:ClearAllPoints()
                        F.player:SetPoint("CENTER",chart,"TOPLEFT",x*chart:GetWidth(),-y*chart:GetHeight())
                        F.player:Show()
                        local facing=GetPlayerFacing and GetPlayerFacing()
                        if facing and not (issecretvalue and issecretvalue(facing)) then F.arrow:SetRotation(facing) end
                    end
                end
            end
        end
    end)
    F:Hide()
end

function P.open(database,session)
    if not database then return end
    db=database
    db.farmPlans=db.farmPlans or {}
    db.farmPreferences=db.farmPreferences or {target="ore",mode="efficient",stops=12,route=true,heat=true,intensity=50,layers={}}
    cfg=db.farmPreferences
    if cfg.minimap==nil then cfg.minimap=true end
    if cfg.worldRoutes==nil then cfg.worldRoutes=true end
    if not F then build() end
    F.library:Hide()
    P.updateMini()
    F:SetScale(math.min(1,UIParent:GetWidth()/1080,UIParent:GetHeight()/640))
    F:Show()
    if not goal or (not E.guide and goal.kind~="record" and not goal.level and (currentMap()~=here or cfg.mode=="gold")) then
        rank(cfg.mode=="gold" and "wild" or cfg.target)
    end
    showTab(session or false)
end
function P.toggle(database)
    if F and F:IsShown() then F:Hide() else P.open(database) end
end

function P.visible() return F and F:IsShown() end

function P.updateMini()
    if not F then return end
    active(F.mini,cfg.minimap,cfg.minimap and "Mini: On" or "Mini: Off")
    active(F.world,cfg.worldRoutes,cfg.worldRoutes and "World: On" or "World: Off")
    if E.setWorldRoutes then E.setWorldRoutes(cfg.worldRoutes) end
    if E.minimap then E.minimap(cfg.minimap) end
end

function P.routes(database,runID,map)
    P.open(database)
    if runID then F.library:Show();F.library.update(runID,map) else F.library.browse(false) end
end
