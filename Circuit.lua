local _, ns = ...
local E = ns.Explorer
local ticker, guide
local function safe(fn,...)
    if not fn then return end
    local ok,v = pcall(fn,...)
    if ok and not (issecretvalue and issecretvalue(v)) then return v end
end

local function position(map)
    if not C_Map or safe(C_Map.GetBestMapForUnit,"player") ~= map then return end
    local pos = safe(C_Map.GetPlayerMapPosition,map,"player")
    if not pos or not pos.GetXY then return end
    local ok,x,y = pcall(pos.GetXY,pos)
    if not ok or (issecretvalue and (issecretvalue(x) or issecretvalue(y))) then return end
    if type(x)=="number" and type(y)=="number" and x>=0 and x<=1 and y>=0 and y<=1 and (x>0 or y>0) then return x,y end
end
local function size(map)
    if C_Map and C_Map.GetMapWorldSize then
        local ok,w,h=pcall(C_Map.GetMapWorldSize,map)
        if ok and not (issecretvalue and (issecretvalue(w) or issecretvalue(h)))
            and type(w)=="number" and type(h)=="number" and w>0 and h>0 then return w,h end
    end
end

-- Merge overlapping layers, then use a short nearest-neighbor circuit.
-- Value is a preference, not a promise of future spawns.
function E.plan(cells, x, y, byValue, reverse)
    if not cells[1] then return {} end
    local w,h=size(cells[1].map)
    w,h=w or 1.5,h or 1
    local pool, unique, path = {}, {}, {}
    for _,cell in ipairs(cells) do
        local key=math.floor(cell.x*32)*33+math.floor(cell.y*32)
        if not unique[key] then unique[key]=cell; pool[#pool+1]=cell
        elseif cell.value > unique[key].value then unique[key]=cell end
    end
    for i,cell in ipairs(pool) do pool[i]=unique[math.floor(cell.x*32)*33+math.floor(cell.y*32)] end
    x,y=x or pool[1].x,y or pool[1].y
    while #pool>0 and #path<30 do
        local best, score
        for i,p in ipairs(pool) do
            local dist=((p.x-x)*w)^2+((p.y-y)*h)^2
            if byValue then dist=dist/(1+math.log(1+p.value/100)) end
            if not best or dist<score then best,score=i,dist end
        end
        local p=table.remove(pool,best)
        path[#path+1]=p
        x,y=p.x,p.y
    end
    if reverse then
        for i=2,math.floor((#path+1)/2) do path[i],path[#path-i+2]=path[#path-i+2],path[i] end
    end
    return path
end

-- Draw only the part of each segment that is inside the minimap disc.
local mini,showMini
local function clip(ax,ay,bx,by)
    local x,y=bx-ax,by-ay
    local a=x*x+y*y
    if a<.000001 then return end
    local b=ax*x+ay*y
    local det=b*b-a*(ax*ax+ay*ay-.91)
    if det<=0 then return end
    local radius=math.sqrt(det)
    local lo,hi=math.max(0,(-b-radius)/a),math.min(1,(-b+radius)/a)
    if hi<=lo then return end
    return ax+lo*x,ay+lo*y,ax+hi*x,ay+hi*y
end

local function drawMini()
    if not showMini or not guide or not Minimap or not Minimap:IsShown() then
        if mini then mini:Hide() end
        return
    end
    if not mini then
        mini=CreateFrame("Frame",nil,Minimap)
        mini:SetAllPoints(Minimap)
        mini:SetFrameLevel(Minimap:GetFrameLevel()+12)
        mini:EnableMouse(false)
        mini.lines,mini.dots,mini.trail={},{},{}
    end
    local x,y=position(guide.map)
    if not x then mini:Hide();return end
    local w,h=size(guide.map)
    local hasScale=w~=nil
    if not w then
        local z=ns.Gathering.maps[guide.map]
        local b=z and z.bounds
        if b then w,h=math.abs(b[4]-b[2]),math.abs(b[5]-b[3]);hasScale=true end
    end
    local radius=safe(C_Minimap and C_Minimap.GetViewRadius)
    if not radius or radius<=0 then
        local zoom=safe(Minimap.GetZoom,Minimap) or 0
        radius=({233.33,200,166.67,133.33,100,66.67})[zoom+1]
    end
    if not radius then mini:Hide();return end
    local rotate=safe(GetCVar,"rotateMinimap")=="1"
    local angle=rotate and safe(GetPlayerFacing) or 0
    local c,s=math.cos(angle),math.sin(angle)
    local rw,rh=Minimap:GetWidth()/2,Minimap:GetHeight()/2
    if not w then
        -- With no zone size, only show the bearing at the edge.
        w,h=1.5,1
        radius=.00001
    end
    local function project(p)
        local dx,dy=(p.x-x)*w/radius,(y-p.y)*h/radius
        return dx*c+dy*s,dy*c-dx*s
    end
    for _,line in ipairs(mini.lines) do line:Hide() end
    for _,dot in ipairs(mini.dots) do dot:Hide() end
    -- A bearing is visible even when the entire loop lies outside the disc.
    local tx,ty=project(guide.path[guide.index])
    local dist=math.sqrt(tx*tx+ty*ty)
    local reach=math.min(.84,dist)
    local count=math.floor(reach*math.min(rw,rh)/8)
    for i=1,math.max(count,#mini.trail) do
        if i<=count then
            local dot=mini.trail[i] or mini:CreateTexture(nil,"ARTWORK")
            mini.trail[i]=dot
            dot:SetSize(4,4)
            dot:SetColorTexture(.22,1,.43,1)
            dot:ClearAllPoints()
            dot:SetPoint("CENTER",mini,tx/dist*i*8,ty/dist*i*8)
            dot:Show()
        else mini.trail[i]:Hide() end
    end
    for i,p in ipairs(guide.path) do
        local j=i%#guide.path+1
        local ax,ay=project(p)
        local bx,by=project(guide.path[j])
        local x1,y1,x2,y2=clip(ax,ay,bx,by)
        if x1 and hasScale and mini.CreateLine then
            local line=mini.lines[i] or mini:CreateLine(nil,"ARTWORK")
            mini.lines[i]=line
            line:SetThickness(j==guide.index and 3 or 2)
            line:SetColorTexture(1,.78,.12,.96)
            line:SetStartPoint("CENTER",mini,x1*rw,y1*rh)
            line:SetEndPoint("CENTER",mini,x2*rw,y2*rh)
            line:Show()
        end
        local d=math.sqrt(ax*ax+ay*ay)
        if d<.9 or i==guide.index then
            local dot=mini.dots[i] or mini:CreateTexture(nil,"OVERLAY")
            mini.dots[i]=dot
            local factor=d>.88 and .88/d or 1
            dot:ClearAllPoints()
            dot:SetPoint("CENTER",mini,ax*rw*factor,ay*rh*factor)
            local nextStop=i==guide.index
            dot:SetSize(nextStop and 15 or 6,nextStop and 15 or 6)
            dot:SetColorTexture(nextStop and .26 or 1,1,nextStop and .25 or .65,1)
            dot:Show()
        end
    end
    if not mini.marker then
        mini.marker=mini:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        mini.marker:SetTextColor(0,.11,.02)
    end
    mini.marker:ClearAllPoints()
    mini.marker:SetPoint("CENTER",mini.dots[guide.index],"CENTER")
    mini.marker:SetText(guide.index)
    mini:Show()
end

function E.minimap(on)
    showMini=on
    drawMini()
end

local function sync()
    if ns.Planner and ns.Planner.refreshGuideButtons then ns.Planner.refreshGuideButtons() end
    drawMini()
    if E.repaint then E.repaint() end
end
function E.endGuide()
    guide=nil
    E.guide=nil
    if ticker then ticker:Hide() end
    sync()
end
local function nextPoint(skip)
    if skip then guide.skipped=true end
    guide.index=guide.index+1
    if guide.index>#guide.path then
        guide.index=1
        if not skip and not guide.skipped then guide.laps=guide.laps+1 end
        if not skip and not guide.skipped then guide.last=GetTime()-guide.start end
        guide.skipped=nil
        guide.start=GetTime()
    end
    sync()
end
local function update()
    drawMini()
    local p=guide.path[guide.index]
    local x,y=position(p.map)
    if not x then return end
    local w,h=size(p.map)
    local dx,dy=(p.x-x)*(w or 1.5),(p.y-y)*(h or 1)
    local distance=math.sqrt(dx*dx+dy*dy)
    if distance < (w and 18 or .005) then
        if not guide.inside then guide.inside=true; nextPoint() end
    else guide.inside=false end
end
function E.startGuide(cells, byValue, reverse, manual)
    if not cells[1] then return end
    local x,y=position(cells[1].map)
    local path={}
    if manual then
        for i=1,#cells do path[i]=cells[reverse and (#cells-i+1) or i] end
    else path=E.plan(cells,x,y,byValue,reverse) end
    if #path<2 then
        print("SimpleFarm: Select at least two different hotspots on one map.")
        return
    end
    guide={path=path,index=1,laps=0,start=GetTime(),map=path[1].map}
    E.guide=guide
    -- Keep waypoint progression running when the planner and tracker are closed.
    if not ticker then
        ticker=CreateFrame("Frame",nil,UIParent)
        local elapsed=0
        ticker:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            if elapsed>.23 then elapsed=0;update() end
        end)
    end
    ticker:Show()
    update()
    sync()
end
