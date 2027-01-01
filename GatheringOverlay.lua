-- Map-local gathering atlas. This layer is independent of journal sessions.
local _, ns = ...
local nodes=ns.Gathering
local db, bar, picker, host, mapID, canvas, progress, updateControls
local widgets,shown,points={},0,{}
local handles={herb="Herbs",ore="Mining",fish="Fishing",chest="Chests"}
local icons={herb=134400,ore=134566,fish=136245,chest=132594}
local colors={herb={.11,.86,.26},ore={1,.67,.12},fish={.23,.78,1},chest={1,.87,.18}}
local function invoke(fn,...)
    if not fn then return end
    local ok,value=pcall(fn,...)
    if ok and not (issecretvalue and issecretvalue(value)) then return value end
end

-- Reference maps are expressed in north/west yards. Solve the zone's actual
-- client basis so a different Forever crop does not shift an entire layer.
local function world(id,x,y)
    local continent,v=C_Map.GetWorldPosFromMapPos(id,CreateVector2D(x,y))
    if not v or (issecretvalue and (issecretvalue(v) or issecretvalue(continent))) then return end
    local north,west=v:GetXY()
    if issecretvalue and (issecretvalue(north) or issecretvalue(west)) then return end
    return continent,north,west
end
local function transform(id,bounds)
    if not bounds or not C_Map or not C_Map.GetWorldPosFromMapPos or not CreateVector2D then return end
    local c,a,b=world(id,0,0)
    local cx,d,e=world(id,1,0)
    local cy,f,g=world(id,0,1)
    if not a or not d or not f or c~=bounds[1] or cx~=c or cy~=c then return end
    local u,v,w,z=d-a,e-b,f-a,g-b
    local det=u*z-w*v
    if math.abs(det)<.0001 then return end
    return function(x,y)
        local n=bounds[3]+(bounds[5]-bounds[3])*y-a
        local west=bounds[2]+(bounds[4]-bounds[2])*x-b
        return (z*n-w*west)/det,(u*west-v*n)/det
    end
end
function nodes.forMap(id,kind,one)
    local zone=nodes.maps[id]
    local list, names = {},{}
    if not zone or not kind then return list,names end
    local success,convert=pcall(transform,id,zone.bounds)
    if not success then convert=nil end
    for k,coords in pairs(zone) do
        local info=nodes.types[k]
        if info and info[2]==kind then
            local n=0
            for _,packed in ipairs(coords) do
                local x,y=math.floor(packed/4096)/3599,(packed%4096)/3599
                if convert then x,y=convert(x,y) end
                if x>=0 and x<=1 and y>=0 and y<=1 then
                    n=n+1
                    if not one or one==k then list[#list+1]={x=x,y=y,key=k} end
                end
            end
            if n>0 then names[#names+1]={key=k,label=info[1],count=n} end
        end
    end
    table.sort(names,function(a,b)return a.label<b.label end)
    return list,names,zone.bounds and not convert
end

function nodes.dropPoints(id,item)
    if not item then return {} end
    return nodes.enemyPoints(id,nodes.sources(item))
end

function nodes.enemyPoints(id,sources)
    local result={}
    local zone=nodes.maps[id]
    if not zone then return result end
    local ok,convert=pcall(transform,id,zone.bounds)
    if not ok then convert=nil end
    local cells={}
    for _,source in ipairs(sources) do
        local coords=source.mob[id]
        if coords then
            for i=1,#coords,2 do
                local x,y=coords[i]/1000,coords[i+1]/1000
                -- Forever hunter sightings are already normalized to this client map.
                if convert and not source.native then x,y=convert(x,y) end
                if x>=0 and x<=1 and y>=0 and y<=1 then
                    local key=source.native and i or math.floor(x*38)*100+math.floor(y*26)
                    local p=cells[key]
                    if not p then
                        p={x=x,y=y,count=0,details={}}
                        cells[key]=p
                        result[#result+1]=p
                    end
                    p.count=p.count+1
                    p.details[source.id]=source.label
                end
            end
        end
    end
    return result
end

local function clear()
    for i=1,shown do widgets[i].icon:Hide();widgets[i].edge:Hide() end
    shown=0
    if GameTooltip and host and GameTooltip:IsOwned(host) then GameTooltip:Hide() end
end
local function iconFor(k)
    local info=nodes.types[k]
    if not info[3] then return icons[info[2]] end
    local icon=invoke(C_Item and C_Item.GetItemIconByID or GetItemIcon,info[3])
    if not icon and GetItemInfoInstant then icon=select(5,GetItemInfoInstant(info[3])) end
    return icon or icons[info[2]]
end
local function draw()
    clear()
    if not canvas or not db.kind then return end
    if not host or host:GetParent()~=canvas then
        if host then host:Hide() end
        host=CreateFrame("Frame",nil,canvas)
        host:SetAllPoints(canvas)
        host:EnableMouse(false)
        host:SetFrameLevel(canvas:GetFrameLevel()+6)
        widgets={}
    end
    local w,h=canvas:GetWidth(),canvas:GetHeight()
    if w<=0 or h<=0 then return end
    local scale=canvas:GetEffectiveScale()/UIParent:GetEffectiveScale()
    if scale<=0 then scale=1 end
    local size=(#points>490 and 12 or #points>230 and 14 or 16)/scale
    local textures={}
    for i,point in ipairs(points) do
        local pair=widgets[i]
        if not pair then
            pair={edge=host:CreateTexture(nil,"ARTWORK",nil,1),icon=host:CreateTexture(nil,"ARTWORK",nil,2)}
            widgets[i]=pair
            pair.icon:SetTexCoord(.07,.93,.07,.93)
            pair.icon:SetPoint("CENTER",pair.edge)
        end
        if point.details then
            pair.edge:ClearAllPoints()
            pair.edge:SetPoint("CENTER",host,"TOPLEFT",w*point.x,-h*point.y)
            pair.edge:SetSize(38/scale,38/scale)
            pair.edge:SetTexture("Interface\\AddOns\\SimpleFarm\\Media\\ExplorerAura.tga")
            pair.edge:SetVertexColor(1,math.max(.07,.68-point.count*.13),.04,math.min(.95,.48+.12*point.count))
            pair.edge:Show()
            pair.icon:Hide()
        else
        pair.edge:SetVertexColor(1,1,1,1)
        local key=point.key
        if not textures[key] then textures[key]=iconFor(key) end
        pair.edge:ClearAllPoints()
        pair.edge:SetPoint("CENTER",host,"TOPLEFT",w*point.x,-h*point.y)
        pair.edge:SetSize(size+2/scale,size+2/scale)
        local c=colors[nodes.types[key][2]]
        pair.edge:SetColorTexture(c[1],c[2],c[3],1)
        pair.icon:SetTexture(textures[key])
        pair.icon:SetSize(size,size)
        pair.edge:Show();pair.icon:Show()
        end
    end
    shown=#points
    host:Show()
end

local function refresh()
    if not bar then return end
    points=nodes.collect(mapID,db.layers)
    updateControls()
    draw()
    if ns.Explorer.repaint then ns.Explorer.repaint() end
end

function nodes.select(kind,item)
    if kind then
        db.layers[kind]=item or true
    else
        for k in pairs(db.layers) do db.layers[k]=nil end
    end
    db.kind=next(db.layers)
    refresh()
end

local function setup(map)
    local view=map.ScrollContainer or map
    bar=CreateFrame("Frame",nil,map)
    bar:SetSize(156,36)
    bar:SetFrameLevel(view:GetFrameLevel()+85)
    bar:SetPoint("TOPLEFT",view,"TOPLEFT",0,0)
    updateControls,picker=nodes.controls(bar,db.layers,function() return mapID end,true,function()
        db.kind=next(db.layers)
        refresh()
    end)
    map:HookScript("OnHide",function()
        picker:Hide()
        clear()
        mapID=nil
    end)
end

-- A texture pool keeps the map's drag and zoom behaviour even in dense zones.
-- Hit-test the nearest icon only while the cursor is over the visible map.
local last
local function hover(map)
    if shown==0 or not host or not map.ScrollContainer or not map.ScrollContainer:IsMouseOver()
        or picker:IsShown() or bar:IsMouseOver() then
        if host and GameTooltip:IsOwned(host) then GameTooltip:Hide() end
        last=nil
        return
    end
    local left,top=host:GetLeft(),host:GetTop()
    if not left or not top then return end
    local x,y=GetCursorPosition()
    local scale=host:GetEffectiveScale()
    local px,py=x/scale-left,top-y/scale
    local width,height=canvas:GetWidth(),canvas:GetHeight()
    local distance,nearest=(9*UIParent:GetEffectiveScale()/scale)^2
    for i,p in ipairs(points) do
        local d=(p.x*width-px)^2+(p.y*height-py)^2
        if d<distance then distance,nearest=d,p end
    end
    if not nearest then
        if GameTooltip:IsOwned(host) then GameTooltip:Hide() end
    elseif nearest~=last or not GameTooltip:IsOwned(host) then
        local info=nodes.types[nearest.key]
        GameTooltip:SetOwner(host,"ANCHOR_CURSOR")
        if nearest.details then
            GameTooltip:SetText(nodes.items[db.layers.drop])
            for _,line in pairs(nearest.details) do GameTooltip:AddLine(line,1,.9,.6,true) end
            GameTooltip:AddLine("Heat shows mapped mob density.",1,1,1)
        else
        GameTooltip:SetText(info[1])
        GameTooltip:AddLine(("%s   /   %.1f, %.1f"):format(handles[info[2]],nearest.x*100,nearest.y*100),1,.84,.35)
        GameTooltip:AddLine("Possible spawn  /  SimpleFarm",.82,.93,.82)
        end
        GameTooltip:Show()
    end
    last=nearest
end

function nodes.init(database)
    database.gathering=database.gathering or {}
    db=database.gathering
    if not db.layers then
        db.layers={}
        if handles[db.kind] then db.layers[db.kind]=true
        elseif db.kind=="drop" and nodes.items[db.item] then db.layers.drop=db.item end
    end
    if not nodes.items[db.layers.drop] then db.layers.drop=nil end
    db.kind,db.item=next(db.layers),nil
    local watcher=CreateFrame("Frame")
    local seconds,width,height,scale=0
    watcher:SetScript("OnUpdate",function(_,dt)
        seconds=seconds+dt
        if seconds<.12 then return end
        seconds=0
        local world=WorldMapFrame
        if not world or not world:IsShown() or not world.GetMapID or not world.GetCanvas then return end
        local map=world:GetMapID()
        if issecretvalue and issecretvalue(map) then clear();mapID=nil;return end
        local view=world:GetCanvas()
        if not view then return end
        if not bar then setup(world) end
        local vp=world.ScrollContainer or world
        if canvas~=view or mapID~=map then
            canvas,mapID=view,map
            width,height,scale=view:GetWidth(),view:GetHeight(),view:GetEffectiveScale()
            refresh()
        elseif db.kind and (width~=view:GetWidth() or height~=view:GetHeight() or scale~=view:GetEffectiveScale()) then
            width,height,scale=view:GetWidth(),view:GetHeight(),view:GetEffectiveScale()
            draw()
        end
        hover(world)
    end)
end
