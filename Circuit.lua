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

-- Even/odd scanline fill in display coordinates. Inset the ends of each
-- strip so the shading stays inside the loop, including concave corners.
function E.shadeCamp(parent,vertices,intensity,rx,ry)
    local strips=parent.campBands or {}
    parent.campBands=strips
    local border=parent.campBorder or {}
    parent.campBorder=border
    for _,line in ipairs(border) do line:Hide() end
    local used=0
    local function done()
        for i=used+1,#strips do strips[i]:Hide() end
        return used
    end
    if not vertices or #vertices<3 then return done() end
    local top,bottom=math.huge,-math.huge
    local cuts={}
    for _,pt in ipairs(vertices) do
        top=math.min(top,pt.y)
        bottom=math.max(bottom,pt.y)
        cuts[#cuts+1]=pt.y
    end
    if ry then top,bottom=math.max(top,-ry*.94),math.min(bottom,ry*.94) end
    if bottom<=top then return done() end
    -- The planner clips its children. Keep the circular minimap fill clipped separately.
    if not rx and parent.CreateLine then
        for i,p in ipairs(vertices) do
            local q=vertices[i%#vertices+1]
            local line=border[i] or parent:CreateLine(nil,"ARTWORK",nil,-2)
            border[i]=line
            line:SetStartPoint("TOPLEFT",parent,p.x,-p.y)
            line:SetEndPoint("TOPLEFT",parent,q.x,-q.y)
            line:SetThickness(2)
            line:SetColorTexture(1,.73,.08,1)
            line:Show()
        end
    end
    local step=math.max(ry and 2 or 1.5,(bottom-top)/(ry and 72 or 196))
    for y=top,bottom,step do cuts[#cuts+1]=y end
    cuts[#cuts+1]=bottom
    table.sort(cuts)
    local edges={}
    for i,p in ipairs(vertices) do
        local q=vertices[i%#vertices+1]
        if p.y>q.y then p,q=q,p end
        if q.y>p.y then
            edges[#edges+1]={x=p.x,y=p.y,last=q.y,slope=(q.x-p.x)/(q.y-p.y)}
        end
    end
    for k=2,#cuts do
        local y1,y2=cuts[k-1],cuts[k]
        if y1>=top and y2<=bottom and y2-y1>.01 then
            local y=(y1+y2)*.5
            local hits={}
            for _,e in ipairs(edges) do
                if y>=e.y and y<e.last then
                    e.at=e.x+(y-e.y)*e.slope
                    hits[#hits+1]=e
                end
            end
            table.sort(hits,function(a,b) return a.at<b.at end)
            local bound=rx and rx*math.sqrt(math.max(0,.94^2-(math.max(math.abs(y1),math.abs(y2))/ry)^2)) or math.huge
            for i=1,#hits-1,2 do
                local a,b=hits[i],hits[i+1]
                local x1=math.max(-bound,a.at+math.abs(a.slope)*(y2-y1)*.5)
                local x2=math.min(bound,b.at-math.abs(b.slope)*(y2-y1)*.5)
                if x2-x1>.05 then
                    used=used+1
                    local strip=strips[used] or parent:CreateTexture(nil,"ARTWORK",nil,-3)
                    strips[used]=strip
                    strip:ClearAllPoints()
                    strip:SetPoint("TOPLEFT",parent,rx and "CENTER" or "TOPLEFT",x1,-y1)
                    strip:SetSize(x2-x1,y2-y1)
                    if strip.SetSnapToPixelGrid then strip:SetSnapToPixelGrid(false) end
                    if strip.SetTexelSnappingBias then strip:SetTexelSnappingBias(0) end
                    strip:SetColorTexture(1,.32,.025,.19+.0034*(intensity or 50))
                    strip:Show()
                end
            end
        end
    end
    return done()
end

local preview
local function drawMini()
    local active=guide or preview
    if not showMini or not active or not Minimap or not Minimap:IsShown() then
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
    local x,y=position(active.map)
    if not x then mini:Hide();return end
    local w,h=size(active.map)
    local hasScale=w~=nil
    if not w then
        local z=ns.Gathering.maps[active.map]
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
    local angle=(rotate and safe(GetPlayerFacing)) or 0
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
    for _,dot in ipairs(mini.trail) do dot:Hide() end
    if mini.marker then mini.marker:Hide() end
    if active.heat and hasScale then
        local polygon={}
        for _,p in ipairs(active.path) do
            local px,py=project(p)
            polygon[#polygon+1]={x=px*rw,y=-py*rh}
        end
        E.shadeCamp(mini,polygon,active.intensity,rw,rh)
    elseif mini.campBands then E.shadeCamp(mini) end
    local tx,ty=project(active.path[active.index])
    local distance=math.sqrt(tx*tx+ty*ty)
    local count=math.floor(math.min(.84,distance)*math.min(rw,rh)/8)
    if active.showRoute~=false and (not active.preview or distance>.95) then
        for i=1,count do
            local dot=mini.trail[i] or mini:CreateTexture(nil,"ARTWORK")
            mini.trail[i]=dot
            dot:SetSize(4,4)
            dot:SetColorTexture(1,.82,.21,1)
            dot:ClearAllPoints()
            dot:SetPoint("CENTER",mini,tx/distance*i*8,ty/distance*i*8)
            dot:Show()
        end
    end
    for i,p in ipairs(active.path) do
        local j=i%#active.path+1
        local ax,ay=project(p)
        local bx,by=project(active.path[j])
        local x1,y1,x2,y2=clip(ax,ay,bx,by)
        if #active.path>1 and active.showRoute~=false and x1 and hasScale and mini.CreateLine then
            local line=mini.lines[i] or mini:CreateLine(nil,"ARTWORK")
            mini.lines[i]=line
            line:SetThickness(j==active.index and 3 or 2)
            line:SetColorTexture(1,.78,.12,.96)
            line:SetStartPoint("CENTER",mini,x1*rw,y1*rh)
            line:SetEndPoint("CENTER",mini,x2*rw,y2*rh)
            line:Show()
        end
        if not active.preview or not active.heat then
            local d=math.sqrt(ax*ax+ay*ay)
            if d<.9 or ((not active.preview or #active.path==1) and i==active.index) then
                local dot=mini.dots[i] or mini:CreateTexture(nil,"OVERLAY")
                mini.dots[i]=dot
                local factor=d>.88 and .88/d or 1
                dot:ClearAllPoints()
                dot:SetPoint("CENTER",mini,ax*rw*factor,ay*rh*factor)
                local nextStop=(not active.preview or #active.path==1) and i==active.index
                dot:SetSize(nextStop and 15 or 6,nextStop and 15 or 6)
                dot:SetColorTexture(nextStop and .26 or 1,1,nextStop and .25 or .65,1)
                dot:Show()
            end
        end
    end
    if active.preview then mini:Show();return end
    if not mini.marker then
        mini.marker=mini:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        mini.marker:SetTextColor(0,.11,.02)
    end
    mini.marker:ClearAllPoints()
    mini.marker:SetPoint("CENTER",mini.dots[active.index],"CENTER")
    mini.marker:SetText(active.index)
    mini.marker:Show()
    mini:Show()
end

-- Previewing a camp does not advance route stops or start a session.
local previewClock
function E.previewRoute(row,opacity,showRoute,cloud,sightings)
    if row and (not row.path or #row.path==0 or (#row.path<2 and not row.smallCamp)) then row=nil end
    if not row and not preview then return end
    preview=row and {preview=true,showRoute=showRoute,heat=opacity~=nil,index=1,path=row.path,
        map=row.zone or row.path[1].map,intensity=opacity,cloud=cloud,sightings=sightings} or nil
    E.routePreview=preview
    if E.worldRoute and WorldMapFrame and WorldMapFrame:IsShown() then E.worldRoute() end
    if not previewClock and preview then
        previewClock=CreateFrame("Frame",nil,UIParent)
        local elapsed=0
        previewClock:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            if elapsed>=.23 then elapsed=0;drawMini() end
        end)
    end
    if previewClock then previewClock:SetShown(preview~=nil and showMini and not guide) end
    drawMini()
end

function E.minimap(on)
    showMini=on
    if previewClock then previewClock:SetShown(preview~=nil and on and not guide) end
    drawMini()
end

local function sync()
    if ns.Planner and ns.Planner.refreshGuideButtons then ns.Planner.refreshGuideButtons() end
    drawMini()
    if E.repaint then E.repaint() end
end
function E.endGuide()
    if preview then E.previewRoute(nil) end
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
function E.startGuide(cells, byValue, reverse, manual, heat)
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
    if preview then E.previewRoute(nil) end
    guide={original=cells,path=path,index=1,laps=0,start=GetTime(),map=path[1].map,heat=heat~=nil,intensity=heat}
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
