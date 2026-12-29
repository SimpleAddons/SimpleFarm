local _,ns=...
local g=ns.Gathering
local labels={herb="Herbs",ore="Mining",fish="Fishing",chest="Chests",drop="Drops"}
local icons={herb=134400,ore=134566,fish=136245,chest=132594}
local current,view,canvas,switchZone,updateControls
local layers={}
local pins,panel,results,page,worldMode,section,target={},nil,{},1
local lastWidth,lastZone,dirty=nil,nil,true

function g.sources(item)
    local rows,seen={},{}
    local function add(data,observed)
        for id,rate,drops,kills in (data[item] or ""):gmatch("(%d+):([%d.]+):?(%d*):?(%d*)") do
            local key=tonumber(id)
            if not seen[key] then
                seen[key]=true
                local mob=g.mobs[key]
                local note=observed and ("Forever "..drops.."/"..kills) or "Classic estimate"
                rows[#rows+1]={mob=mob,id=key,rate=tonumber(rate),observed=observed,
                    label=mob[1].."  "..rate.."%  ("..note..")"}
            end
        end
    end
    add(g.observed,true)
    add(g.classic,false)
    table.sort(rows,function(a,b)
        if a.observed~=b.observed then return a.observed end
        return a.rate>b.rate
    end)
    return rows
end

local function tooltip(pin)
    local p=pin.data
    GameTooltip:SetOwner(pin,"ANCHOR_RIGHT")
    GameTooltip:SetText(p.details and g.items[layers.drop] or g.types[p.key][1])
    GameTooltip:AddLine(("%.1f, %.1f"):format(p.x*100,p.y*100),1,.84,.32)
    if p.details then
        for _,line in pairs(p.details) do GameTooltip:AddLine(line,1,1,1,true) end
        GameTooltip:AddLine(p.count.." mapped clusters nearby",1,.8,.4)
    else
        GameTooltip:AddLine("Possible spawn",1,.85,.5)
    end
    GameTooltip:Show()
end

local function newPin()
    local pin=CreateFrame("Frame",nil,canvas)
    pin:SetFrameLevel(canvas:GetFrameLevel()+3)
    pin.icon=pin:CreateTexture(nil,"ARTWORK")
    pin.icon:SetAllPoints()
    pin.icon:SetTexCoord(.07,.93,.07,.93)
    pin:EnableMouse(true)
    if pin.SetMouseClickEnabled then pin:SetMouseClickEnabled(false) end
    pin:SetScript("OnEnter",tooltip)
    pin:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return pin
end

function g.render(zone)
    if not canvas then return end
    current=zone
    local w,h=canvas:GetWidth(),canvas:GetHeight()
    if not dirty and lastZone==zone and lastWidth==w then return end
    dirty,lastZone,lastWidth=false,zone,w
    for _,pin in ipairs(pins) do pin:Hide() end
    local points=g.collect(zone,layers)
    for i,p in ipairs(points) do
        local pin=pins[i] or newPin()
        pins[i]=pin
        pin.data=p
        pin:ClearAllPoints()
        pin:SetPoint("CENTER",canvas,"TOPLEFT",p.x*w,-p.y*h)
        if p.details then
            pin:SetSize(38,38)
            pin.icon:SetTexture("Interface\\AddOns\\SimpleFarm\\Media\\ExplorerAura.tga")
            pin.icon:SetVertexColor(1,math.max(.07,.68-p.count*.13),.04,math.min(.95,.48+.12*p.count))
        else
            local info=g.types[p.key]
            local size=#points>240 and 12 or 16
            pin:SetSize(size,size)
            pin.icon:SetTexture((info[3] and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(info[3])) or icons[info[2]])
            pin.icon:SetVertexColor(1,1,1,1)
        end
        pin:Show()
    end
    updateControls()
end

local function choose(k,id,map)
    if panel then panel:Hide() end
    if worldMode then
        if map and map~=WorldMapFrame:GetMapID() then WorldMapFrame:SetMapID(map) end
        if k then g.select(k,id) end
    else
        if k then layers[k]=id or true end
        dirty=true
        g.active=next(layers)
        if map then switchZone(map) else g.render(current) end
    end
end

-- Build each zone's membership once, outside the search keystroke loop.
local localItems={}
local function itemsHere(id)
    if not id then return {} end
    if localItems[id] then return localItems[id] end
    local set={}
    for _,db in ipairs({g.observed,g.classic}) do
        for item,entries in pairs(db) do
            if not set[item] then
                for mob in (","..entries):gmatch(",(%d+):") do
                    if g.mobs[tonumber(mob)][id] then set[item]=true;break end
                end
            end
        end
    end
    localItems[id]=set
    return set
end

local function rows()
    local text=panel.search:GetText():lower()
    local id=panel.zone
    results={}
    local function add(label,value,localZone,detail)
        if label:lower():find(text,1,true) or tostring(value)==text then
            results[#results+1]={label=label,value=value,near=localZone,detail=detail}
        end
    end
    if section=="drop" then
        local here=itemsHere(id)
        for item,label in pairs(g.items) do
            if label:lower():find(text,1,true) or tostring(item)==text then
                local near=here[item] or false
                add(label,item,near,near and "Here" or "Zones")
            end
        end
    elseif section=="sources" then
        local areas={}
        for _,s in ipairs(g.sources(target)) do
            for z in pairs(s.mob) do
                if g.zones[z] and not areas[z] then areas[z]=s end
            end
        end
        for z,s in pairs(areas) do add(g.zones[z],z,z==id,s.label) end
    elseif section=="zones" then
        for z,name in pairs(g.zones) do add(name,z,z==id) end
    elseif section then
        local _,names=g.forMap(id,section)
        for _,v in ipairs(names) do add(v.label,v.key,true,v.count.." spots") end
    end
    table.sort(results,function(a,b)
        if a.near~=b.near then return a.near end
        return a.label<b.label
    end)
end

local function paint()
    local pages=math.max(1,math.ceil(#results/7))
    page=math.max(1,math.min(pages,page))
    for i,b in ipairs(panel.buttons) do
        local row=results[(page-1)*7+i]
        b.row=row
        b:SetShown(row~=nil)
        if row then b:SetText(row.label..(row.detail and "  /  "..row.detail or "")) end
    end
    panel.page:SetText(#results==0 and "No matches" or page.." / "..pages)
    panel.prev:SetEnabled(page>1)
    panel.next:SetEnabled(page<pages)
end

local function open(s)
    section,page=s,1
    panel.search:SetText("")
    panel.search:ClearFocus()
    panel.title:SetText(s=="sources" and g.items[target] or s=="zones" and "Choose zone" or labels[s] or "Overlays")
    panel.all:SetShown(s~="zones")
    panel.all:SetText(s=="sources" and "Back" or s=="drop" and "Search" or "All types")
    panel.note:SetText(s=="sources" and "Best mapped source per zone. Hover for details." or
        s=="drop" and "Search item name or ID. Local drops appear first." or
        s=="fish" and "Fishing pools and wreckage" or "Known locations in this zone")
    rows()
    paint()
end

local function pick(b)
    local v=b.row.value
    if section=="drop" then target=v;open("sources")
    elseif section=="sources" then choose("drop",target,v)
    elseif section=="zones" then choose(nil,nil,v)
    else choose(section,v) end
end

local function build()
    local ui=ns.FarmUI
    panel=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
    panel:SetSize(370,332)
    panel:SetFrameStrata("DIALOG")
    panel:EnableMouse(true)
    panel:EnableMouseWheel(true)
    ui.style(panel)
    panel.title=ui.font(panel,14,{.12,.06,.02})
    panel.title:SetPoint("TOPLEFT",18,-15)
    panel.title:SetSize(274,20)
    panel.title:SetJustifyH("LEFT")
    ui.button(panel,"Map",52,300,-12,function() panel:Hide() end)
    panel.search=CreateFrame("EditBox",nil,panel,"InputBoxTemplate")
    panel.search:SetSize(226,24)
    panel.search:SetPoint("TOPLEFT",25,-44)
    panel.search:SetAutoFocus(false)
    panel.search:SetScript("OnEscapePressed",function() panel:Hide() end)
    panel.search:SetScript("OnTextChanged",function(_,user) if user then page=1;rows();paint() end end)
    panel.all=ui.button(panel,"All types",94,258,-44,function()
        if section=="sources" then open("drop")
        elseif section=="drop" then panel.search:SetFocus()
        else choose(section) end
    end)
    panel.note=ui.font(panel,12,{.12,.06,.02})
    panel.note:SetPoint("TOPLEFT",19,-73)
    panel.buttons={}
    for i=1,7 do
        local b=ui.button(panel,"",334,18,-94-(i-1)*27,pick)
        panel.buttons[i]=b
        b:HookScript("OnEnter",function(self)
            local row=self.row
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(row.label)
            if section=="sources" then
                for _,s in ipairs(g.sources(target)) do
                    if s.mob[row.value] then GameTooltip:AddLine(s.label,1,.88,.5,true) end
                end
                GameTooltip:AddLine("Heat shows mapped mob density.",1,1,1)
            end
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave",function() GameTooltip:Hide() end)
    end
    panel.prev=ui.button(panel,"<",42,18,-288,function() page=page-1;paint() end)
    panel.next=ui.button(panel,">",42,310,-288,function() page=page+1;paint() end)
    panel.page=ui.font(panel,12,{.12,.06,.02})
    panel.page:SetPoint("TOP",0,-294)
    panel:SetScript("OnMouseWheel",function(_,step) page=page-step;paint() end)
    panel:SetScript("OnHide",function() panel.search:ClearFocus() end)
end

function g.guide(parent,id,world,s)
    if not panel then build() end
    if panel:IsShown() then panel:Hide() end
    worldMode=world
    panel.zone=id
    panel:SetParent(parent)
    panel:SetFrameStrata("DIALOG")
    panel:ClearAllPoints()
    panel:SetPoint("CENTER",parent)
    panel:SetClampedToScreen(true)
    panel:SetFrameLevel(parent:GetFrameLevel()+100)
    open(s or "drop")
    panel:Show()
    if section=="drop" then panel.search:SetFocus() end
end

-- Both maps use the same controls. Each layer holds either true (all) or a filter ID.
local order={"herb","ore","fish","chest","drop"}
function g.collect(zone,layers)
    local points={}
    for _,k in ipairs(order) do
        local v=layers[k]
        if v then
            local list=k=="drop" and g.dropPoints(zone,v) or g.forMap(zone,k,v~=true and v or nil)
            for _,p in ipairs(list) do points[#points+1]=p end
        end
    end
    return points
end

function g.controls(parent,layers,zoneID,world,changed)
    local ui=ns.FarmUI
    local tray=CreateFrame("Frame",nil,parent)
    tray:SetSize(236,world and 220 or 275)
    tray:SetPoint("TOPLEFT",8,-37)
    tray:SetFrameLevel(parent:GetFrameLevel()+20)
    ui.style(tray)
    tray:EnableMouse(true)
    tray:Hide()
    local checks,filters,remembered={},{},{}
    local function hide()
        tray:Hide()
        if panel and panel:GetParent()==(world and WorldMapFrame or parent) then panel:Hide() end
    end
    local function guide(k)
        tray:Hide()
        g.guide(world and WorldMapFrame or parent,zoneID(),world,k)
    end
    local function toggle()
        if tray:IsShown() then hide() else
            if panel then panel:Hide() end
            tray:Show()
        end
    end
    local trigger=ui.button(parent,"Overlays",112,8,-8,toggle)
    trigger:SetFrameLevel(parent:GetFrameLevel()+12)
    local gear=ui.button(parent,"",26,0,0,toggle)
    gear:ClearAllPoints()
    gear:SetPoint("LEFT",trigger,"RIGHT",2,0)
    gear:SetFrameLevel(trigger:GetFrameLevel())
    local texture=gear:CreateTexture(nil,"OVERLAY")
    texture:SetSize(16,16)
    texture:SetPoint("CENTER")
    texture:SetTexture("Interface\\AddOns\\SimpleFarm\\Media\\Gear")
    for i,k in ipairs(order) do
        local y=-13-(i-1)*31
        local check=CreateFrame("CheckButton",nil,tray,"UICheckButtonTemplate")
        check:SetSize(27,27)
        check:SetPoint("TOPLEFT",11,y)
        check:SetHitRectInsets(0,-68,0,0)
        local label=ui.font(tray,12,ui.ink)
        label:SetPoint("LEFT",check,"RIGHT",2,0)
        label:SetText(labels[k])
        check:SetScript("OnClick",function(self)
            if self:GetChecked() then
                if k=="drop" and not remembered[k] then self:SetChecked(false);guide(k);return end
                layers[k]=remembered[k] or true
            else
                remembered[k]=layers[k]
                layers[k]=nil
            end
            changed()
        end)
        checks[k]=check
        filters[k]=ui.button(tray,"All",113,111,y-2,function() guide(k) end)
        filters[k]:HookScript("OnEnter",function(self)
            local v=remembered[k]
            local title=k=="drop" and g.items[v] or g.types[v] and g.types[v][1]
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(title or labels[k])
            GameTooltip:AddLine(k=="drop" and "Choose an item to see its farming spots." or "Choose one type or show them all.",1,.9,.65,true)
            GameTooltip:Show()
        end)
        filters[k]:HookScript("OnLeave",function() GameTooltip:Hide() end)
    end
    ui.button(tray,"Zones",98,13,-176,function() guide("zones") end)
    ui.button(tray,"Clear all",105,116,-176,function()
        for k in pairs(layers) do layers[k]=nil end
        remembered={}
        changed()
    end)
    if not world then
        ui.button(tray,"My history",203,13,-205,function()
            hide()
            ns.Explorer.history()
        end)
        ui.button(tray,"Back to map",203,13,-235,hide)
        function g.explore()
            if panel then panel:Hide() end
            tray:Show()
        end
        g.dismiss=hide
    end
    parent:HookScript("OnHide",hide)
    local function update()
        local count=0
        for _,k in ipairs(order) do
            local v=layers[k]
            checks[k]:SetChecked(v~=nil)
            if v then count=count+1 end
            if v then remembered[k]=v end
            local id=remembered[k]
            local name=k=="drop" and g.items[id] or g.types[id] and g.types[id][1]
            filters[k].layerActive=v~=nil
            filters[k]:SetText(name or (k=="drop" and "Find item" or "All types"))
        end
        trigger:SetText(count==0 and "Overlays" or "Overlays ("..count..")")
    end
    update()
    return update,tray,trigger
end

function g.mount(parent,chart,change)
    view,canvas,switchZone=parent,chart,change
    updateControls=g.controls(parent,layers,function() return current end,false,function()
        dirty=true
        g.active=next(layers)
        g.render(current)
    end)
end
