local _, ns = ...
local E=ns.Explorer
local data, pane, index, selected, page, zone, tab, order, level, search
local chart, plotted, stamp, worldCanvas, worldMap, worldWidth = nil, nil, 0
local layers={}
local editing
local function pathFor(map)
    if not map or not data then return end
    return data.explorer.paths[map]
end
local function manualCells(map)
    local list={}
    for i,p in ipairs(pathFor(map) or {}) do
        list[i]={x=p.x,y=p.y,map=map,kind="chest",label="Stop "..i,zone=index and index.zones[map] or ("Map "..map),
            qty=1,value=0,samples=1,enemies={},loot={},manual=true}
    end
    return list
end
local skill
local function theme() return ns.FarmUI end
local function money(v) return theme().money(v) end
local function position(cell) return ("%.1f, %.1f"):format(cell.x*100,cell.y*100) end
local function tip(b)
    local cell=b.cell
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    GameTooltip:SetText(cell.label)
    GameTooltip:AddLine(cell.zone.."   "..position(cell))
    GameTooltip:AddLine(E.byKey[cell.kind][2].."  x"..cell.qty.."  /  "..cell.samples.." records",1,.83,.4)
    if cell.minLevel then GameTooltip:AddLine("Observed levels: "..cell.minLevel.."-"..cell.maxLevel) end
    if cell.value>0 then GameTooltip:AddLine("Estimated value: "..money(cell.value)) end
    if cell.rank then GameTooltip:AddLine("Recorded profession skill: "..cell.rank) end
    local function list(values,title)
        local names={}
        for name,count in pairs(values) do names[#names+1]=name.." x"..count end
        table.sort(names)
        if #names>0 then GameTooltip:AddLine(title..table.concat(names,", ",1,math.min(4,#names)),1,.94,.75,true) end
    end
    list(cell.enemies,"Kills nearby: ")
    list(cell.loot,"Loot nearby: ")
    GameTooltip:AddLine("Player location. Nearby drops can have different sources.",.8,.8,.8,true)
    GameTooltip:Show()
end
local function hideLayer(layer)
    if not layer then return end
    for _,b in ipairs(layer.buttons) do b:Hide() end
    for _,line in ipairs(layer.lines) do line:Hide() end
end
local icons={herb=134400,ore=134566,skin=134366,kills=132355,chest=132594,fish=136245}
local function makePin(parent)
    local b=CreateFrame("Button",nil,parent)
    b.bg=b:CreateTexture(nil,"BACKGROUND");b.bg:SetAllPoints()
    b.icon=b:CreateTexture(nil,"ARTWORK")
    b.icon:SetPoint("CENTER");b.icon:SetSize(13,13)
    b.icon:SetTexCoord(.08,.92,.08,.92)
    b.heat=b:CreateTexture(nil,"BACKGROUND",nil,-1)
    b.heat:SetPoint("CENTER")
    b.heat:SetTexture("Interface\\AddOns\\SimpleFarm\\Media\\ExplorerAura.tga")
    b:SetScript("OnEnter",tip)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnClick",function(self,button)
        if self:GetParent()==chart and E.mark(self.cell.map,chart,button) then return end
        if button=="LeftButton" then E.inspect(self.cell) end
    end)
    return b
end
local function paint(parent,map)
    if not parent then return end
    local layer=layers[parent] or {buttons={},lines={}}
    layers[parent]=layer
    hideLayer(layer)
    if not data or not map or not data.explorer.enabled then return end
    local w,h=parent:GetWidth(),parent:GetHeight()
    if w<=0 or h<=0 then return end
    local guide=E.guide
    local path=guide and guide.map==map and guide.path[1] and guide.path[1].kind and guide.path
    if editing==map then path=manualCells(map) end
    local cells=path or (selected and selected.group and selected.group.map==map and selected.cells)
        or (plotted and plotted[map]) or {}
    for i=1,math.min(160,#cells) do
        local cell=cells[i]
        local pin=layer.buttons[i] or makePin(parent)
        layer.buttons[i]=pin
        local g=E.byKey[cell.kind]
        local active=path and guide and guide.map==map and guide.index==i
        pin.cell=cell
        pin:ClearAllPoints()
        pin:SetPoint("CENTER",parent,"TOPLEFT",w*cell.x,-h*cell.y)
        pin.bg:SetColorTexture(g[3],g[4],g[5],1)
        pin.icon:SetTexture(cell.icon or icons[cell.kind] or 134400)
        local size=active and 56 or math.min(65,22+math.sqrt(cell.qty)*5)
        pin.heat:SetSize(size,size)
        pin.heat:SetVertexColor(active and 1 or g[3],active and 1 or g[4],active and .7 or g[5],.87)
        pin.heat:SetShown(active or data.explorer.heat)
        pin:SetSize(active and 24 or 17,active and 24 or 17)
        pin:SetAlpha(path and not active and .72 or 1)
        pin:Show()
        if path and #path>1 then
            local dest=path[i%#path+1]
            local line=layer.lines[i] or parent:CreateLine(nil,"OVERLAY")
            layer.lines[i]=line
            line:SetThickness(2)
            line:SetColorTexture(1,.78,.17,.9)
            line:SetStartPoint("TOPLEFT",parent,cell.x*w,-cell.y*h)
            line:SetEndPoint("TOPLEFT",parent,dest.x*w,-dest.y*h)
            line:Show()
        end
    end
end
local function native()
    -- The selected search takes priority over historical icons. Both work
    -- independently of the gathering layer and the journal's saved settings.
    if E.worldRoute() or not data or (data.gathering and data.gathering.kind) or not data.explorer.world or not data.explorer.enabled or not WorldMapFrame
        or not WorldMapFrame:IsShown() or not WorldMapFrame.GetCanvas then
        if worldCanvas then hideLayer(layers[worldCanvas]);worldCanvas=nil;worldMap=nil end
        return
    end
    local canvas=WorldMapFrame:GetCanvas()
    if not WorldMapFrame.GetMapID then return end
    local map=WorldMapFrame:GetMapID()
    if not canvas or (issecretvalue and issecretvalue(map)) or not map then
        if worldCanvas then hideLayer(layers[worldCanvas]);worldMap=nil end
        return
    end
    if worldCanvas~=canvas or map~=worldMap or worldWidth~=canvas:GetWidth() then
        if worldCanvas and worldCanvas~=canvas then hideLayer(layers[worldCanvas]) end
        worldCanvas,worldMap,worldWidth=canvas,map,canvas:GetWidth()
        paint(canvas,map)
    end
end
function E.attach(canvas,map)
    if not data or not canvas then return end
    if chart~=canvas or E.shownMap~=map or E.size~=canvas:GetWidth() or E.changed then
        chart,E.shownMap,E.size,E.changed=canvas,map,canvas:GetWidth(),false
        paint(canvas,map)
    end
end
function E.repaint()
    E.changed=true
    if chart and chart:IsVisible() then E.attach(chart,E.shownMap) end
    worldWidth=nil
    native()
end
local function openRoute(run,map)
    pane.returnToMap=false
    pane.onReturn=nil
    pane:Hide()
    ns.Planner.routes(data,run.id,map)
end

local function refresh()
    if not pane or not index then return end
    local cfg=data.explorer
    local query=search:GetText():lower()
    local matches=E.find(index,cfg.layers,query,zone,level,skill)
    local list,allowed={},{}
    plotted={}
    for _,row in ipairs(matches) do
        local id=row.group.map
        local cells=plotted[id] or {}
        plotted[id]=cells
        for _,cell in ipairs(row.cells) do
            cells[#cells+1]=cell
            for runID in pairs(cell.runs) do allowed[runID]=true end
            if tab=="Hotspots" then list[#list+1]={group=row.group,cells={cell},qty=cell.qty,value=cell.value} end
        end
        if tab=="Materials" then list[#list+1]=row end
    end
    if tab=="Runs" then
        for _,run in ipairs(index.recent or index.runs) do
            if (not zone and not level and not skill and query=="" and cfg.all) or allowed[run.id] then list[#list+1]=run end
        end
    elseif tab=="Picks" then
        list=E.picks(index,matches)
    elseif tab=="Guides" then
        for _,guide in ipairs(E.guides) do
            if query=="" or (guide[1].." "..guide[2].." "..guide[3]):lower():find(query,1,true) then list[#list+1]=guide end
        end
    elseif order=="Value" then
        table.sort(list,function(a,b) return a.value>b.value end)
    elseif tab=="Hotspots" then table.sort(list,function(a,b) return a.qty>b.qty end) end
    local max=math.max(1,math.ceil(#list/8))
    page=math.min(max,math.max(1,page))
    pane.page:SetText(page.." / "..max)
    pane.prev:SetEnabled(page>1);pane.next:SetEnabled(page<max)
    pane.map:SetText(zone and index.zones[zone] or "All maps")
    pane.map:SetEnabled(tab~="Guides")
    pane.filters:SetEnabled(tab~="Guides")
    pane.filters:SetText((level or skill or not cfg.all) and "Filtered" or "Filters")
    if tab=="Guides" then pane.options:Hide() end
    pane.mode:SetText((tab=="Runs" or tab=="Picks") and "Gold/hr" or tab=="Guides" and "Classic" or order)
    pane.mode:SetEnabled(tab=="Materials" or tab=="Hotspots")
    for key,b in pairs(pane.tabs) do b.layerActive=key==tab;b:SetEnabled(key~=tab) end
    for key,b in pairs(pane.layers) do
        b.layerActive=cfg.layers[key]
        b:SetText(E.byKey[key][2])
    end
    pane.world:SetText(cfg.world and "World map: On" or "World map: Off")
    pane.heat:SetText(cfg.heat and "Heat: On" or "Heat: Off")
    pane.reset:SetText(cfg.all and "Clear layers" or "All layers")
    pane.follow:SetText(E.guide and "Stop" or "Follow")
    pane.follow:SetEnabled(E.guide~=nil or tab~="Guides")
    pane.switch:SetText(cfg.enabled and "Pins: On" or "Pins: Off")
    pane.title:SetText(tab=="Picks" and "What to farm  /  estimated material value per hour" or tab=="Runs" and "Saved sessions" or
        tab=="Guides" and "Classic leads  /  Forever rates unverified" or
        #list.." matches  /  "..(order=="Value" and "Estimated value" or "Personal observations"))
    pane.rateHeader:SetText((tab=="Runs" or tab=="Picks") and "ESTIMATED GOLD / HOUR" or tab=="Guides" and "TYPE" or order=="Value" and "VALUE" or "QUANTITY")
    pane.empty:SetShown(#list==0)
    pane.empty:SetText(tab=="Runs" and #list==0 and #data.history==0 and "Save your first farming session to see its route and earnings here." or #index.groups==0 and "Record a run to see your own farming spots here. Try the Starter guide for locations." or "No matches. Clear the search, level cap or layer filters.")
    for i,b in ipairs(pane.rows) do
        local row=list[(page-1)*8+i]
        b:SetShown(row~=nil)
        b.row=row
        if row then
            b.mark:SetTexture(row.group and row.cells and row.cells[1] and row.cells[1].icon or tab=="Runs" and 134327 or tab=="Guides" and 133740 or 134566)
            if tab=="Runs" then
                b.title:SetText(row.name)
                b.info:SetText(("%s  /  %s  /  %d items  /  %d kills"):format(row.date,theme().timeText(row.seconds),row.qty,row.kills))
                b.value:SetText(row.seconds<60 and "Under 1 min" or money(row.rate).."/hr")
            elseif tab=="Picks" then
                b.title:SetText(row.group.label)
                b.info:SetText(("%s   /   %.1f units per hour   /   %d runs"):format(row.group.zone,row.unitsHour,row.visits))
                b.value:SetText(money(row.rate).."/hr")
            elseif tab=="Guides" then
                b.title:SetText(row[1]);b.info:SetText(row[2]);b.value:SetText(row[3])
            else
                local g,cell=row.group,row.cells[1]
                b.title:SetText(g.label)
                b.info:SetText(g.zone.."  /  "..(tab=="Hotspots" and position(cell) or #row.cells.." spots").."  /  "..g.visits.." runs")
                b.value:SetText(order=="Value" and money(row.value) or ("x"..row.qty))
            end
        end
    end
    pane.summary:SetText(E.guide and "Following "..#E.guide.path.." stops. Use Stop route on the map." or
        selected and selected.group and ("Follow: "..selected.group.label.." / "..selected.group.zone..". Clear to mix.") or
        tab=="Picks" and "Only runs yielding the item, using their entire duration." or
        tab=="Runs" and "Select a saved run to view its trail on the map." or
        tab=="Guides" and "Click a lead to search your recorded maps." or "Click a row to highlight spots. Hover a pin for details.")
    pane.bottom:SetText("Alt-click the map to draw a path. Shift-click Follow to reverse it.")
    E.repaint()
end

function E.inspect(cell)
    if not cell or cell.manual then return end
    local map, run = cell.map, cell.best
    if run then openRoute(run,map) end
end

local function clearSelection()
    page,selected=1,nil
end
local function pick(row)
    if tab=="Guides" then
        tab="Materials"
        zone,level,skill=nil,nil,nil
        for k in pairs(E.byKey) do data.explorer.layers[k]=true end
        data.explorer.all=true
        pane.skill:SetText("")
        pane.level:SetText("")
        clearSelection()
        search:SetText(row[1])
        refresh()
        if not plotted or not next(plotted) then print("SimpleFarm: Search your own records for "..row[1]..". Starter lead: "..row[2].." - "..row[3]) end
    elseif tab=="Runs" then openRoute(row,nil)
    else
        selected=row
        data.explorer.enabled=true
        E.repaint()
        openRoute(row.cells[1].best,row.group.map)
    end
end
local function build()
    local ui=theme()
    pane=CreateFrame("Frame","SimpleFarmExplorer",UIParent,"BackdropTemplate")
    pane:SetSize(850,600)
    pane:SetFrameStrata("FULLSCREEN_DIALOG")
    pane:SetPoint("CENTER")
    pane:SetClampedToScreen(true)
    pane:SetMovable(true); pane:EnableMouse(true); pane:RegisterForDrag("LeftButton")
    pane:SetScript("OnDragStart",pane.StartMoving)
    pane:SetScript("OnDragStop",pane.StopMovingOrSizing)
    ui.style(pane)
    table.insert(UISpecialFrames,"SimpleFarmExplorer")
    local function text(parent,x,y,w,size,color)
        local f=ui.font(parent,size or 12,color or ui.ink)
        f:SetPoint("TOPLEFT",x,-y); f:SetWidth(w);f:SetJustifyH("LEFT");f:SetWordWrap(false)
        return f
    end
    ui.button(pane,"Back to map",115,404,-26,function() pane:Hide() end)
    local crest=pane:CreateTexture(nil,"ARTWORK")
    crest:SetSize(34,34)
    crest:SetPoint("TOPLEFT",31,-21)
    crest:SetTexture(134566)
    crest:SetTexCoord(.07,.93,.07,.93)
    text(pane,78,18,296,22,ui.gold):SetText("Farm history")
    text(pane,79,44,316,11,ui.muted):SetText("SimpleFarm    /    Recorded sessions")
    ui.button(pane,"Routes",87,525,-26,function()
        pane:Hide()
        ns.Planner.routes(data)
    end)
    pane.switch=ui.button(pane,"Layers",143,618,-26,function()
        data.explorer.enabled=not data.explorer.enabled
        refresh()
    end)
    ui.button(pane,"X",34,783,-26,function() pane:Hide() end)
    pane.tabs={}
    for i,key in ipairs({"Materials","Hotspots","Picks","Runs","Guides"}) do
        local names={Materials="Items",Picks="Best farms",Runs="Saved runs",Guides="Starter guide"}
        pane.tabs[key]=ui.button(pane,names[key] or key,153,31+(i-1)*159,-71,function()
            tab=key;clearSelection();refresh()
        end)
    end
    local filters=CreateFrame("Frame",nil,pane,"BackdropTemplate")
    pane.options=filters
    filters:SetSize(344,302)
    filters:SetPoint("TOPRIGHT",-32,-138)
    filters:SetFrameLevel(pane:GetFrameLevel()+40)
    filters:EnableMouse(true)
    ui.style(filters)
    filters:Hide()
    text(filters,20,17,214,16):SetText("Recorded layers")
    ui.button(filters,"Done",72,252,-14,function() filters:Hide() end)
    pane.filters=ui.button(pane,"Filters",106,525,-108,function() filters:SetShown(not filters:IsShown()) end)
    local function field(x,y,w,n,parent)
        local box=CreateFrame("EditBox",nil,parent or pane,"BackdropTemplate")
        box:SetPoint("TOPLEFT",x,-y);box:SetSize(w,24);ui.fill(box)
        box:SetAutoFocus(false);box:SetTextInsets(6,6,0,0)
        box:SetFont("Interface\\AddOns\\SimpleFarm\\Media\\PT_Serif-Web-Bold.ttf",12,"")
        box:SetTextColor(unpack(ui.ink))
        box:SetMaxLetters(n)
        box:SetScript("OnEnterPressed",box.ClearFocus)
        box:SetScript("OnEscapePressed",box.ClearFocus)
        return box
    end
    search=field(31,108,303,44)
    local prompt=text(search,7,5,288,11,ui.muted)
    prompt:SetText("Material, zone or enemy...")
    search:SetScript("OnTextChanged",function(self)
        prompt:SetShown(self:GetText()=="")
        clearSelection();refresh()
    end)
    pane.map=ui.button(pane,"All maps",177,342,-108,function()
        local ids={}
        for id in pairs(index.zones) do ids[#ids+1]=id end
        table.sort(ids,function(a,b) return index.zones[a]<index.zones[b] end)
        local nextID=ids[1]
        if zone then
            nextID=nil
            for i,id in ipairs(ids) do if id==zone then nextID=ids[i+1];break end end
        end
        zone=nextID
        clearSelection();refresh()
    end)
    text(filters,20,220,94,11):SetText("Max level")
    pane.level=field(115,215,44,3,filters)
    pane.level:SetNumeric(true)
    pane.level:SetScript("OnTextChanged",function(self)
        level=tonumber(self:GetText())
        clearSelection();refresh()
    end)
    pane.mode=ui.button(pane,"Quantity",96,637,-108,function()
        order=order=="Quantity" and "Value" or "Quantity"
        clearSelection();refresh()
    end)
    ui.button(pane,"Reset",78,739,-108,function()
        level,zone,skill=nil,nil,nil
        pane.skill:SetText("")
        clearSelection()
        for key in pairs(E.byKey) do data.explorer.layers[key]=true end
        data.explorer.all=true
        pane.level:SetText("");search:SetText("");refresh()
    end)
    pane.layers={}
    for i,g in ipairs(E.groups) do
        local key=g[1]
        pane.layers[key]=ui.button(filters,g[2],148,20+((i-1)%2)*155,-46-math.floor((i-1)/2)*27,function()
            local cfg=data.explorer
            cfg.layers[key]=not cfg.layers[key]
            cfg.all=true
            for k in pairs(E.byKey) do if not cfg.layers[k] then cfg.all=false end end
            clearSelection();refresh()
        end)
    end
    pane.reset=ui.button(filters,"All layers",301,20,-250,function()
        local cfg=data.explorer
        cfg.all=not cfg.all
        for k in pairs(E.byKey) do cfg.layers[k]=cfg.all end
        clearSelection();refresh()
    end)
    pane.title=text(pane,34,150,522,15,ui.gold)
    pane.rateHeader=text(pane,561,154,244,11,ui.muted)
    pane.rateHeader:SetJustifyH("RIGHT")
    pane.rows={}
    for i=1,8 do
        local row=CreateFrame("Button",nil,pane,"BackdropTemplate")
        row:SetPoint("TOPLEFT",31,-174-(i-1)*40);row:SetSize(786,38)
        local background=ui.fill(row)
        if i%2==0 then background:SetColorTexture(.114,.085,.065,1) end
        ns.FarmTrim.highlight(row)
        local mark=row:CreateTexture(nil,"ARTWORK")
        mark:SetSize(25,25)
        mark:SetPoint("LEFT",11,0)
        mark:SetTexCoord(.08,.92,.08,.92)
        row.mark=mark
        row.title=text(row,48,2,512,14)
        row.info=text(row,48,20,542,11,ui.muted)
        row.value=text(row,581,8,190,15,ui.green)
        row.value:SetJustifyH("RIGHT")
        row:SetScript("OnClick",function(self) pick(self.row) end)
        row:SetScript("OnEnter",function(self)
            local v=self.row
            if v.group then
                self.cell=v.cells[1]
                tip(self)
                GameTooltip:AddLine("Click to highlight "..#v.cells.." spot(s) on your map.",1,1,1)
            else
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                if tab=="Runs" then
                    GameTooltip:SetText(v.name)
                    GameTooltip:AddLine("Estimated value: "..money(v.value))
                    GameTooltip:AddLine(v.market.." AH-priced units, "..v.missing.." unpriced")
                    GameTooltip:AddLine("Click to open the saved route.")
                else
                    GameTooltip:SetText(v[1]);GameTooltip:AddLine(v[2]);GameTooltip:AddLine(v[3])
                    GameTooltip:AddLine("Classic example only. Click to check your own maps.",1,.8,.3,true)
                end
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave",function() GameTooltip:Hide() end)
        pane.rows[i]=row
    end
    pane.empty=text(pane,125,256,600,15,ui.muted)
    pane.empty:SetJustifyH("CENTER")
    pane.empty:SetWordWrap(true)
    pane.empty:SetHeight(108)
    pane.prev=ui.button(pane,"<",32,31,-502,function() page=page-1;refresh() end)
    pane.page=text(pane,68,507,65,11);pane.page:SetJustifyH("CENTER")
    pane.next=ui.button(pane,">",32,137,-502,function() page=page+1;refresh() end)
    pane.heat=ui.button(pane,"Heat",119,277,-502,function() data.explorer.heat=not data.explorer.heat;refresh() end)
    pane.world=ui.button(pane,"World map",150,403,-502,function() data.explorer.world=not data.explorer.world; if data.explorer.world then data.explorer.enabled=true end; refresh() end)
    ui.button(pane,"My path",120,560,-502,function()
        local map=zone or (C_Map and C_Map.GetBestMapForUnit("player"))
        if not map or not pathFor(map) or #pathFor(map)<2 then
            print("SimpleFarm: On the Route Journal map, Alt-left-click to save stops and Alt-right-click to undo. Choose two or more stops in the same zone.")
            return
        end
        data.explorer.enabled=true
        E.startGuide(manualCells(map),false,IsShiftKeyDown(),true)
        refresh()
    end)
    pane.follow=ui.button(pane,"Follow",131,686,-502,function()
        if E.guide then E.endGuide();refresh();return end
        local map=zone or (selected and selected.group and selected.group.map)
        if not map and C_Map then map=C_Map.GetBestMapForUnit("player") end
        if not map or not plotted[map] or #plotted[map]==0 then
            print("SimpleFarm: Pick a recorded map or material before starting a circuit.")
            return
        end
        data.explorer.enabled=true
        local choices=selected and selected.group and selected.group.map==map and selected.cells or plotted[map]
        E.startGuide(choices,order=="Value",IsShiftKeyDown())
        refresh()
    end)
    pane.summary=text(pane,34,541,777,12,ui.muted)
    text(filters,175,220,84,11):SetText("Min skill")
    pane.skill=field(271,215,48,3,filters)
    pane.skill:SetNumeric(true)
    pane.skill:SetScript("OnTextChanged",function(self)
        skill=tonumber(self:GetText())
        clearSelection();refresh()
    end)
    pane.bottom=text(pane,34,563,777,11,ui.muted)
    pane:EnableMouseWheel(true)
    pane:SetScript("OnMouseWheel",function(_,delta) if not filters:IsShown() then page=page-delta;refresh() end end)
    pane:SetScript("OnHide",function()
        filters:Hide()
        search:ClearFocus();pane.level:ClearFocus();pane.skill:ClearFocus()
        if pane.returnToMap then
            pane.returnToMap=false
            local callback=pane.onReturn or ns.ShowFarmMap
            pane.onReturn=nil
            callback()
        end
    end)
end

function E.mark(map,canvas,button)
    if not data or not map or not canvas or not IsAltKeyDown() or (button~="LeftButton" and button~="RightButton") then return false end
    if E.guide then E.endGuide() end
    local cfg=data.explorer
    local points=cfg.paths[map] or {}
    local px,py=GetCursorPosition()
    local left,top,scale=canvas:GetLeft(),canvas:GetTop(),canvas:GetEffectiveScale()
    if not left or not top or not px or not py then return true end
    local x,y=(px/scale-left)/canvas:GetWidth(),(top-py/scale)/canvas:GetHeight()
    if x<0 or y<0 or x>1 or y>1 then return true end
    if button=="RightButton" then
        if #points>0 then table.remove(points) end
    elseif #points>=30 then
        print("SimpleFarm: 30 stops maximum. Alt-right-click to undo.")
        return true
    else
        local last=points[#points]
        if last and (last.x-x)^2+(last.y-y)^2<.00004 then return true end
        points[#points+1]={x=x,y=y}
    end
    cfg.paths[map]=#points>0 and points or nil
    cfg.enabled=true
    editing=#points>0 and map or nil
    E.repaint()
    print("SimpleFarm: "..#points.." saved stops. Alt-right-click to undo. Explorer > My path to follow.")
    return true
end

function E.open()
    if not data then return end
    if pane then pane.returnToMap=false;pane.onReturn=nil;pane:Hide() end
    ns.OpenRouteJournal(data)
    ns.Gathering.explore()
end

function E.history(onReturn)
    if not data then return end
    editing=nil
    if not pane then build() end
    E.dirty=nil
    index=E.build(data)
    pane:SetScale(math.min(1,UIParent:GetWidth()/876,UIParent:GetHeight()/630))
    if zone and not index.maps[zone] then zone=nil end
    -- Keep the row just opened in the journal as the circuit target.
    if selected and selected.group then
        local old=selected.group
        selected=nil
        for _,match in ipairs(E.find(index,data.explorer.layers,search:GetText():lower(),zone,level,skill)) do
            if match.group.map==old.map and match.group.kind==old.kind and match.group.label==old.label then
                selected=match
                break
            end
        end
    end
    ns.HideFarmMap()
    if onReturn then
        pane.onReturn=onReturn
        tab="Runs"
        zone,level,skill=nil,nil,nil
        pane.level:SetText("")
        pane.skill:SetText("")
        clearSelection()
        search:SetText("")
    end
    pane.returnToMap=true
    pane:Show()
    refresh()
end

E.guides={
    {"Silk Cloth","Stranglethorn Vale  /  Kurzen humanoids","Cloth"},
    {"Silk Cloth","Arathi Highlands  /  Syndicate camps","Cloth"},
    {"Silk Cloth","Scarlet Monastery  /  dungeon pulls","Dungeon"},
    {"Wool Cloth","Wetlands  /  Dragonmaw orcs","Cloth"},
    {"Mageweave Cloth","Tanaris  /  Wastewander camps","Cloth"},
    {"Runecloth","Western Plaguelands  /  undead camps","Cloth"},
    {"Copper Ore","Durotar and Elwynn Forest  /  rocky ridges","Mining"},
    {"Iron Ore","Arathi Highlands  /  outer cliffs and caves","Mining"},
    {"Mithril Ore","The Hinterlands  /  mountain edges","Mining"},
    {"Dreamfoil","Azshara  /  inland hills","Herbalism"},
    {"Rugged Leather","Un'Goro Crater  /  devilsaurs and other beasts","Skinning"},
    {"Elemental Fire","Arathi Highlands  /  fire elementals","Elementals"},
}

function E.init(database)
    data=database
    editing=nil
    data.explorer=data.explorer or {enabled=false,world=false,heat=true,all=true,layers={}}
    local cfg=data.explorer
    cfg.paths=cfg.paths or {}
    for key in pairs(E.byKey) do if cfg.layers[key]==nil then cfg.layers[key]=true end end
    tab,page,order="Materials",1,"Quantity"
    local sinceRefresh=0
    local clock=CreateFrame("Frame")
    clock:SetScript("OnUpdate",function(_,dt)
        sinceRefresh=sinceRefresh+dt
        stamp=stamp+dt
        if stamp<.35 then return end
        stamp=0
        local worldVisible=cfg.world and not (data.gathering and data.gathering.kind) and WorldMapFrame and WorldMapFrame:IsShown()
        -- Refresh live observations in batches. Prices and route history are
        -- never rebuilt on each mouse movement or every journal update.
        if E.dirty and sinceRefresh>5 and (worldVisible or (pane and pane:IsShown()) or (chart and chart:IsVisible() and cfg.enabled)) then
            E.dirty=nil
            sinceRefresh=0
            index=E.build(data)
            if pane then
                if zone and not index.maps[zone] then zone=nil end
                if selected and not E.guide then
                    local old=selected.group
                    selected=nil
                    for _,row in ipairs(E.find(index,cfg.layers,search:GetText():lower(),zone,level,skill)) do
                        if old and row.group.map==old.map and row.group.kind==old.kind and row.group.label==old.label then
                            selected=row; break
                        end
                    end
                end
                refresh()
            else plotted=nil end
        end
        if worldVisible and not plotted then
            index=E.build(data)
            plotted={}
            for _,row in ipairs(E.find(index,cfg.layers,"")) do
                local map=row.group.map
                plotted[map]=plotted[map] or {}
                for _,cell in ipairs(row.cells) do plotted[map][#plotted[map]+1]=cell end
            end
        end
        native()
    end)
end
SLASH_SIMPLEFARMEXPLORE1="/sfexplore"
SlashCmdList.SIMPLEFARMEXPLORE=E.open
