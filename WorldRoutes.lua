-- The game map owns the canvas. This addon only manages a mouse-transparent child.
local _,ns=...
local E=ns.Explorer
local layer,visible,enabled
local function clear()
    if layer then layer:Hide() end
    visible=nil
end

-- A stitched world view may use a different zone as its underlying map.
-- Project the zone rectangle once. All route geometry stays zone-relative.
local function zoneRect(api,zone,host)
    if zone==host then return 0,0,1,1 end
    if not (api.WorldFromMap and api.MapFromWorld) then return end
    local function project(x,y)
        local u,v=api.WorldFromMap(zone,x,y)
        if not u or not v then return end
        return api.MapFromWorld(host,u,v)
    end
    local left,top=project(0,0)
    local right,bottom=project(1,1)
    if left and top and right and bottom and right>left and bottom>top then
        return left,top,right-left,bottom-top
    end
end

local function repaint(canvas,map,run,w,h,scale,x0,y0,level)
    if not layer then
        layer=CreateFrame("Frame",nil,canvas)
        layer:EnableMouse(false)
        layer.lines,layer.stops,layer.clouds,layer.sightings={},{},{},{}
    elseif layer:GetParent()~=canvas then
        layer:Hide()
        layer:SetParent(canvas)
    end
    layer:SetFrameLevel(level)
    layer:ClearAllPoints()
    layer:SetPoint("TOPLEFT",canvas,"TOPLEFT",x0,-y0)
    layer:SetSize(w,h)
    for _,set in ipairs({layer.lines,layer.stops,layer.clouds,layer.sightings}) do
        for _,thing in ipairs(set) do thing:Hide() end
    end
    for i,spot in ipairs(run.sightings or {}) do
        local mark=layer.sightings[i] or layer:CreateTexture(nil,"ARTWORK")
        layer.sightings[i]=mark
        mark:ClearAllPoints()
        mark:SetPoint("CENTER",layer,"TOPLEFT",spot.x*w,-spot.y*h)
        mark:SetSize(6/scale,6/scale)
        mark:SetColorTexture(.16,.94,1,.97)
        mark:Show()
    end
    local path=run.path
    local polygon=run.heat and {} or nil
    for i,p in ipairs(path) do
        local x,y=p.x*w,p.y*h
        if polygon then polygon[i]={x=x,y=y} end
        local q=path[i%#path+1]
        if run.showRoute~=false and #path>1 and (#path>2 or i==1) and layer.CreateLine and (p.x~=q.x or p.y~=q.y) then
            local line=layer.lines[i] or layer:CreateLine(nil,"ARTWORK")
            layer.lines[i]=line
            line:SetThickness(2.5/scale)
            line:SetColorTexture(1,.74,.09,.95)
            line:SetStartPoint("TOPLEFT",layer,x,-y)
            line:SetEndPoint("TOPLEFT",layer,q.x*w,-q.y*h)
            line:Show()
        end
        if run.cloud then
            local glow=layer.clouds[i] or layer:CreateTexture(nil,"ARTWORK",nil,-1)
            layer.clouds[i]=glow
            glow:ClearAllPoints()
            glow:SetPoint("CENTER",layer,"TOPLEFT",x,-y)
            glow:SetTexture("Interface\\AddOns\\SimpleFarm\\Media\\ExplorerAura.tga")
            local size=(32+math.min(38,(p.qty or 1)*4))/scale
            glow:SetSize(size,size)
            glow:SetVertexColor(1,.28,.02,run.cloud/100)
            glow:Show()
        end
        if run.showRoute~=false or #path==1 then
            local stop=layer.stops[i]
            if not stop then
                stop=CreateFrame("Frame",nil,layer)
                layer.stops[i]=stop
                stop:EnableMouse(false)
                local edge=stop:CreateTexture(nil,"BACKGROUND")
                edge:SetAllPoints()
                edge:SetColorTexture(.08,.045,.02,1)
                stop.face=stop:CreateTexture(nil,"ARTWORK")
                stop.face:SetPoint("TOPLEFT",1.5,-1.5)
                stop.face:SetPoint("BOTTOMRIGHT",-1.5,1.5)
                stop.num=stop:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
                stop.num:SetPoint("CENTER")
                stop.num:SetTextColor(.08,.04,0)
                stop.num:SetShadowOffset(0,0)
            end
            local nextStop=not run.preview and i==run.index
            stop:SetScale(1/scale)
            stop:SetSize(nextStop and 21 or 17,nextStop and 21 or 17)
            stop:ClearAllPoints()
            stop:SetPoint("CENTER",layer,"TOPLEFT",x*scale,-y*scale)
            if nextStop then stop.face:SetColorTexture(.35,1,.4,1)
            else stop.face:SetColorTexture(1,.77,.1,1) end
            stop.num:SetText(#path==1 and "X" or i)
            stop:Show()
        end
    end
    E.shadeCamp(layer,polygon,run.intensity)
    layer:Show()
    visible={run=run,map=map,w=w,h=h,scale=scale,x0=x0,y0=y0,level=level,index=run.index,heat=run.heat,
        intensity=run.intensity,route=run.showRoute,cloud=run.cloud,sightings=run.sightings}
end

-- Called from the existing Explorer map watcher, including when the planner is hidden.
function E.worldRoute()
    local mapFrame=WorldMapFrame
    local run=E.guide or E.routePreview
    if not enabled or not run or not mapFrame or not mapFrame:IsShown()
        or not mapFrame.GetCanvas or not mapFrame.GetMapID then
        clear()
        return false
    end
    local map=mapFrame:GetMapID()
    if not map or (issecretvalue and issecretvalue(map)) then
        clear()
        return false
    end
    local canvas=mapFrame:GetCanvas()
    if not canvas then clear();return false end
    local w,h=canvas:GetWidth(),canvas:GetHeight()
    if w<=0 or h<=0 then clear();return false end
    local left,top=0,0
    local level=canvas:GetFrameLevel()+6
    local api=OpenMapAPI
    if api and api.IsStitched and api.IsStitched() then
        local x,y,dx,dy=zoneRect(api,run.map,map)
        if not x then clear();return false end
        left,top=x*w,y*h
        w,h=w*dx,h*dy
        -- OpenMap paints terrain above ordinary map children, even when
        -- the host matches the farm. Keep our layer above that artwork.
        local art=api.ArtTopLevel and api.ArtTopLevel()
        if art then level=math.max(level,art+3) end
    elseif map~=run.map then
        clear()
        return false
    end
    local scale=canvas:GetEffectiveScale()/UIParent:GetEffectiveScale()
    if scale<=0 then clear();return false end
    if not visible or visible.run~=run or visible.map~=map or visible.w~=w or visible.h~=h
        or visible.x0~=left or visible.y0~=top or visible.level~=level
        or visible.index~=run.index or visible.scale~=scale or layer:GetParent()~=canvas or layer:GetFrameLevel()~=level
        or visible.heat~=run.heat or visible.intensity~=run.intensity
        or visible.route~=run.showRoute or visible.cloud~=run.cloud or visible.sightings~=run.sightings then
        repaint(canvas,map,run,w,h,scale,left,top,level)
    end
    return true
end

function E.setWorldRoutes(on)
    enabled=on
    E.worldRoute()
end
