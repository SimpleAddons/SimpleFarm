local _, ns = ...
local journal, db, selected, comparison, zone, itemPage = nil, nil, nil, nil, nil, 1
local artMap, lastRoute, lastCount, lastComparison
local savedPage, mode = 1, 1
local preview
local WIDTH, HEIGHT = 520, 350
local zoom, panX, panY = 1, 0, 0
local options = {
    {key = "route", label = "Travel path", color = {.18, 1, .40}, default = true},
    {key = "comparison", label = "Comparison path", color = {.24, .69, 1}, default = true},
    {key = "player", label = "Current position", color = {1, .98, .84}, default = true},
    {key = "endpoints", label = "Start / end", color = {1, .92, .66}, default = true},
    {key = "gold", label = "Gold / coin loot", color = {1, .76, .12}, default = true, field = "gold", icon = "Interface\\Icons\\INV_Misc_Coin_02"},
    {key = "items", label = "Item loot", color = {.25, .88, 1}, default = true, field = "loot", icon = "Interface\\Icons\\INV_Misc_Bag_10"},
    {key = "herb", label = "Herbalism", color = {.48, 1, .18}, default = true, field = "herb", icon = 136065},
    {key = "ore", label = "Mining", color = {.85, .87, .88}, default = true, field = "ore", icon = 136248},
    {key = "skin", label = "Skinning", color = {.92, .52, .23}, default = true, field = "skin", icon = 134366},
    {key = "chest", label = "Treasure chests", color = {1, .67, .25}, default = true, field = "chest", icon = "Interface\\Icons\\INV_MISC_Lockbox_1"},
    {key = "kills", label = "Mob kills", color = {1, .24, .20}, default = true, field = "kills", icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"},
    {key = "hotspots", label = "Farming hotspots", color = {1, .70, .15}, default = true},
    {key = "grid", label = "Coordinate grid", color = {.60, .55, .44}, default = false},
}
local settingsOpen, routesOpen = false, false
local updateCanvasPosition

local function mapOptions()
    db.mapOptions = db.mapOptions or {}
    for _, opt in ipairs(options) do
        if db.mapOptions[opt.key] == nil then db.mapOptions[opt.key] = opt.default end
    end
    return db.mapOptions
end

local function currentRecord()
    if selected == db.session.id then
        if not db.session.started then
            for _, saved in ipairs(db.history) do if saved.id == selected then return saved end end
        end
        local s = ns.Summarize(db.session, GetTime())
        s.route, s.items, s.id = ns.Route(db.session), s.rows, db.session.id
        s.seconds, s.name = s.seconds, db.session.name
        for _, r in ipairs(db.history) do
            if r.id == selected then s.name = s.name or r.name; break end
        end
        return s
    end
    for _, record in ipairs(db.history) do if record.id == selected then return record end end
end

local function compareRecord()
    for _, record in ipairs(db.history) do if record.id == comparison then return record end end
end

local function savedRuns()
    return ns.SavedRouteList(db.history, db.session.id, db.session.started ~= nil, db.routeListSort, db.routeFavoritesOnly)
end

local function toggleFavorite(id)
    for _, record in ipairs(db.history) do
        if record.id == id then
            record.favorite = not record.favorite or nil
            ns.RefreshRouteJournal(true)
            return
        end
    end
end

local function selectRun(id)
    journal.nameBox:ClearFocus(); journal.nameBox:Hide()
    preview=nil
    selected, itemPage, zone = id, 1, nil
    zoom, panX, panY, artMap = 1, 0, 0, false
    if updateCanvasPosition then updateCanvasPosition() end
    if comparison == selected then comparison = nil end
    ns.RefreshRouteJournal(true)
end

local function selectComparison(id)
    if id == selected then return end
    if comparison == id then comparison = nil else comparison = id end
    ns.RefreshRouteJournal(true)
end

local function cycle(list, value, offset)
    if #list == 0 then return end
    for i, id in ipairs(list) do
        if id == value then return list[(i - 1 + offset) % #list + 1] end
    end
    return list[offset < 0 and #list or 1]
end

local function mapIDs(route, other)
    local seen, ids = {}, {}
    for _, source in ipairs({route or {}, other or {}}) do
        for id in pairs(source.zones or {}) do
            if not seen[id] then seen[id] = true; ids[#ids + 1] = id end
        end
    end
    table.sort(ids)
    return ids
end

local function safe(fn, ...)
    if not fn then return end
    local ok, value = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(value)) then return value end
end

local function powerOfTwo(n)
    local size = 16
    while size < n do size = size * 2 end
    return size
end

function ns.PaintZone(target,map,mapW,mapH)
    local canvas=target.canvas
    for _, tile in ipairs(canvas.tiles) do tile:Hide() end
    for _, tile in ipairs(canvas.overlays) do tile:Hide() end
    local layers = C_Map and map and safe(C_Map.GetMapArtLayers, map)
    local layer = layers and layers[1]
    local files = C_Map and map and safe(C_Map.GetMapArtLayerTextures, map, 1)
    if not layer or not files or #files == 0 then
        target.artStatus = map and "Map artwork unavailable · coordinate trail" or "Start farming to record a route"
        return
    end
    local w, h, tw, th = layer.layerWidth, layer.layerHeight, layer.tileWidth, layer.tileHeight
    if not w or not h or not tw or not th or w <= 0 or h <= 0 or tw <= 0 or th <= 0 then
        target.artStatus = "Coordinate trail"; return
    end

    local function place(pool, index, file, x, y, tileW, tileH, fullW, fullH, level)
        local tile = pool[index]
        if not tile then tile = canvas:CreateTexture(nil, "BACKGROUND", nil, level); pool[index] = tile end
        tile:ClearAllPoints(); tile:SetPoint("TOPLEFT", x / w * mapW, -y / h * mapH)
        tile:SetSize(tileW / w * mapW, tileH / h * mapH)
        tile:SetTexture(tonumber(file) or file)
        tile:SetTexCoord(0, tileW / fullW, 0, tileH / fullH)
        tile:SetVertexColor(1, 1, 1)
        tile:Show()
    end
    local cols = math.ceil(w / tw)
    for i, file in ipairs(files) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        local x, y = col * tw, row * th
        local tileW, tileH = math.min(tw, w - x), math.min(th, h - y)
        if tileW > 0 and tileH > 0 then place(canvas.tiles, i, file, x, y, tileW, tileH, tw, th, 1) end
    end
    -- Base tiles are parchment in outdoor zones. The complete zone artwork
    -- is made of the reveal pieces, including those not explored by the player.
    local artID = safe(C_Map.GetMapArtID, map)
    local pieces = artID and ns.FullMapOverlays and ns.FullMapOverlays[artID]
    local seen, count = {}, 0
    local function piece(key, data, x, y, pw, ph)
        if seen[key] or not pw or not ph or pw <= 0 or ph <= 0 then return end
        seen[key] = true
        local columns, rows = math.ceil(pw / tw), math.ceil(ph / th)
        for row = 0, rows - 1 do
            for col = 0, columns - 1 do
                local file = data[row * columns + col + 1]
                local tileW, tileH = math.min(tw, pw - col * tw), math.min(th, ph - row * th)
                if file and tileW > 0 and tileH > 0 then
                    count = count + 1
                    place(canvas.overlays, count, file, x + col * tw, y + row * th, tileW, tileH,
                        powerOfTwo(tileW), powerOfTwo(tileH), 2)
                end
            end
        end
    end
    local explored = C_MapExplorationInfo and safe(C_MapExplorationInfo.GetExploredMapTextures, map) or {}
    for _, info in ipairs(explored) do
        if not info.isShownByMouseOver and info.textureWidth and info.textureHeight and info.fileDataIDs then
            local x, y, pw, ph = info.offsetX, info.offsetY, info.textureWidth, info.textureHeight
            piece(pw .. ":" .. ph .. ":" .. x .. ":" .. y, info.fileDataIDs, x, y, pw, ph)
        end
    end
    for key, list in pairs(pieces or {}) do
        local pw, ph, x, y = key:match("^(%d+):(%d+):(%-?%d+):(%-?%d+)$")
        if pw then
            local data = {}
            for file in list:gmatch("%d+") do data[#data + 1] = tonumber(file) end
            piece(key, data, tonumber(x), tonumber(y), tonumber(pw), tonumber(ph))
        end
    end
    target.artStatus=nil
end

local function drawArt(map)
    if artMap == map then return end
    artMap = map
    ns.PaintZone(journal,map,WIDTH*zoom,HEIGHT*zoom)
end


updateCanvasPosition = function()
    local canvas = journal.canvas
    panX = math.max(0, math.min(WIDTH * (zoom - 1), panX))
    panY = math.max(0, math.min(HEIGHT * (zoom - 1), panY))
    canvas:ClearAllPoints(); canvas:SetPoint("TOPLEFT", journal.viewport, "TOPLEFT", -panX, panY)
    canvas:SetSize(WIDTH * zoom, HEIGHT * zoom)
    for i = 1, 9 do
        local v, h = canvas.grid[i * 2 - 1], canvas.grid[i * 2]
        v:ClearAllPoints(); v:SetPoint("TOPLEFT", i * WIDTH * zoom / 10, 0); v:SetSize(1, HEIGHT * zoom)
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", 0, -i * HEIGHT * zoom / 10); h:SetSize(WIDTH * zoom, 1)
    end
end

local function zoomMap(direction, cursor)
    local old = zoom
    zoom = math.max(1, math.min(5, zoom * (direction > 0 and 1.35 or 1 / 1.35)))
    if zoom == old then return end
    local x, y = WIDTH / 2, HEIGHT / 2
    if cursor then
        local left, top = journal.viewport:GetLeft(), journal.viewport:GetTop()
        local scale = journal.viewport:GetEffectiveScale()
        local gx, gy = GetCursorPosition()
        if left and top and scale and scale > 0 then
            x = math.max(0, math.min(WIDTH, gx / scale - left))
            y = math.max(0, math.min(HEIGHT, top - gy / scale))
        end
    end
    panX = (panX + x) / old * zoom - x
    panY = (panY + y) / old * zoom - y
    artMap = false
    updateCanvasPosition()
    ns.RefreshRouteJournal(true)
end

local function resetZoom()
    zoom, panX, panY, artMap = 1, 0, 0, false
    updateCanvasPosition()
    ns.RefreshRouteJournal(true)
end

local function pointMarker(canvas, i, p, r, g, b, size, offset)
    local dot = canvas.dots[i]
    if not dot then dot = canvas:CreateTexture(nil, "OVERLAY", nil, 4); canvas.dots[i] = dot end
    dot:ClearAllPoints(); dot:SetPoint("CENTER", canvas, "TOPLEFT", math.max(3, math.min(WIDTH * zoom - 3, p.x * WIDTH * zoom + (offset or 0))), -p.y * HEIGHT * zoom)
    dot:SetSize(size, size); dot:SetColorTexture(r, g, b, 1); dot:Show()
end

local function lineSegment(canvas, i, a, b, r, g, bl)
    if not canvas.CreateLine then return end
    local line = canvas.lines[i]
    if not line then line = canvas:CreateLine(nil, "ARTWORK", nil, 3); canvas.lines[i] = line end
    line:SetStartPoint("TOPLEFT", canvas, a.x * WIDTH * zoom, -a.y * HEIGHT * zoom)
    line:SetEndPoint("TOPLEFT", canvas, b.x * WIDTH * zoom, -b.y * HEIGHT * zoom)
    line:SetThickness(3); line:SetColorTexture(r, g, bl, .95); line:Show()
end

local function eventMarker(canvas, index, cluster, offset)
    local pin = canvas.markers[index]
    if not pin then
        pin = CreateFrame("Button", nil, canvas, "BackdropTemplate")
        pin:SetSize(21, 21)
        pin:SetFrameLevel(canvas:GetFrameLevel() + 3)
        pin:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
        pin:SetBackdropColor(.06, .04, .02, .95)
        pin.icon = pin:CreateTexture(nil, "ARTWORK"); pin.icon:SetPoint("TOPLEFT", 2, -2); pin.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        pin.icon:SetTexCoord(.07, .93, .07, .93)
        pin:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.data.opt.label, 1, .9, .65)
            GameTooltip:AddLine(self.data.opt.key == "gold" and ns.FarmUI.money(self.data.count) or tostring(self.data.count) .. " recorded", 1, 1, 1)
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pin:EnableMouseWheel(true)
        pin:SetScript("OnMouseWheel", function(_, delta) zoomMap(delta, true) end)
        canvas.markers[index] = pin
    end
    pin.data = cluster
    pin:ClearAllPoints(); pin:SetPoint("CENTER", canvas, "TOPLEFT", cluster.x + offset, -cluster.y)
    pin.icon:SetTexture(cluster.opt.icon)
    local r, g, b = unpack(cluster.opt.color)
    pin:SetBackdropBorderColor(r, g, b, 1)
    pin:Show()
end

local function showHotspot(canvas, index, cell)
    local region = canvas.hotspots[index]
    if not region then
        region = CreateFrame("Frame", nil, canvas, "BackdropTemplate")
        region:SetFrameLevel(canvas:GetFrameLevel() + 1)
        region:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
        region:EnableMouse(true); region:EnableMouseWheel(true)
        region.label = ns.FarmUI.font(region, 10, {1, .97, .86})
        region.label:SetPoint("TOPLEFT", 3, -2)
        region.label:SetShadowColor(0, 0, 0, 1); region.label:SetShadowOffset(1, -1)
        region:SetScript("OnEnter", function(self)
            local data = self.data
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Hotspot #" .. self.rank, 1, .82, .30)
            GameTooltip:AddLine("Known loot value: " .. ns.FarmUI.money(data.value), 1, 1, 1)
            GameTooltip:AddLine(data.loot .. " items  ·  " .. data.harvests .. " harvests", 1, 1, 1)
            GameTooltip:AddLine(data.kills .. " kills  ·  " .. data.chests .. " chests", .9, .9, .9)
            if data.loot > data.priced then GameTooltip:AddLine((data.loot - data.priced) .. " items without location-specific prices", .86, .76, .55) end
            GameTooltip:Show()
        end)
        region:SetScript("OnLeave", function() GameTooltip:Hide() end)
        region:SetScript("OnMouseWheel", function(_, delta) zoomMap(delta, true) end)
        region:SetScript("OnMouseDown", function(_, mouse)
            local handler = journal.viewport:GetScript("OnMouseDown")
            if handler then handler(journal.viewport, mouse) end
        end)
        region:SetScript("OnMouseUp", function(_, mouse)
            local handler = journal.viewport:GetScript("OnMouseUp")
            if handler then handler(journal.viewport, mouse) end
        end)
        canvas.hotspots[index] = region
    end
    region.data, region.rank = cell, index
    region:ClearAllPoints(); region:SetPoint("TOPLEFT", canvas, "TOPLEFT", cell.x * WIDTH * zoom, -cell.y * HEIGHT * zoom)
    region:SetSize(cell.size * WIDTH * zoom, cell.size * HEIGHT * zoom)
    local opacity = .12 + (6 - index) * .025
    region:SetBackdropColor(1, .66, .10, opacity)
    region:SetBackdropBorderColor(1, .77, .20, .7)
    region.label:SetText("#" .. index)
    region:Show()
end

local function drawRoutes(route, other, entries)
    local canvas, filters = journal.canvas, mapOptions()
    for _, line in ipairs(canvas.lines) do line:Hide() end
    for _, dot in ipairs(canvas.dots) do dot:Hide() end
    for _, pin in ipairs(canvas.markers) do pin:Hide() end
    for _, hotspot in ipairs(canvas.hotspots) do hotspot:Hide() end
    if filters.hotspots then
        for index, cell in ipairs(ns.RouteHotspots(route, entries, zone)) do showHotspot(canvas, index, cell) end
    end
    for _, grid in ipairs(canvas.grid) do grid:SetShown(filters.grid) end
    local lines, dots, cells = 0, 0, {}
    local function draw(source, r, g, b, path, markers)
        local prev, first, last
        for _, point in ipairs(source and source.points or {}) do
            if point.map == zone then
                first = first or point
                last = point
                if path then
                    if prev and prev.map == zone and not point.gap then
                        lines = lines + 1; lineSegment(canvas, lines, prev, point, r, g, b)
                    else
                        dots = dots + 1; pointMarker(canvas, dots, point, r, g, b, 3)
                    end
                end
                if markers then
                    local x, y = point.x * WIDTH * zoom, point.y * HEIGHT * zoom
                    local key = math.floor(x / 20) .. ":" .. math.floor(y / 20)
                    for _, opt in ipairs(options) do
                        local amount = opt.field and point[opt.field] or 0
                        if opt.field and filters[opt.key] and amount > 0 then
                            local cell = cells[key]
                            if not cell then cell = {}; cells[key] = cell end
                            local cluster = cell[opt.key]
                            if cluster then
                                cluster.count = cluster.count + amount
                            else
                                cell[opt.key] = {x = x, y = y, opt = opt, count = amount}
                            end
                        end
                    end
                end
            end
            prev = point
        end
        if markers and filters.endpoints and first then
            dots = dots + 1; pointMarker(canvas, dots, first, .95, .95, .60, 8)
            if last ~= first then
                dots = dots + 1; pointMarker(canvas, dots, last, 1, .60, .45, 8)
            end
        end
    end
    if filters.comparison then draw(other, .24, .69, 1, true, false) end
    draw(route, .18, 1, .40, filters.route, true)
    local count = 0
    for _, cell in pairs(cells) do
        local group = {}
        for _, opt in ipairs(options) do if cell[opt.key] then group[#group + 1] = cell[opt.key] end end
        for i, cluster in ipairs(group) do
            count = count + 1
            eventMarker(canvas, count, cluster, (i - (#group + 1) / 2) * 22)
        end
    end
end

local function updateMapLegend()
    local filters = mapOptions()
    local names = {}
    local labels = {route = "Green path", comparison = "Blue comparison", player = "White you", endpoints = "Start/end",
        gold = "Coins", items = "Bags", herb = "Herbs", ore = "Mining", skin = "Skinning", chest = "Chests", kills = "Skulls", hotspots = "Gold cells: hotspots"}
    for _, opt in ipairs(options) do
        if filters[opt.key] and labels[opt.key] then names[#names + 1] = labels[opt.key] end
        journal.optionButtons[opt.key]:SetText(filters[opt.key] and "On" or "Off")
        journal.optionButtons[opt.key].caption:SetTextColor(unpack(filters[opt.key] and {1,.94,.78} or {.83,.72,.52}))
    end
    journal.settingsLegend:SetText(#names > 0 and table.concat(names, " · ") or "Map markers hidden")
    journal.mapNote:SetText(journal.artStatus or "")
    journal.mapNote:SetShown(not settingsOpen and not routesOpen and journal.artStatus ~= nil)
end

local function stats(record)
    local UI = ns.FarmUI
    if not record then return "Choose a saved run to compare" end
    local distance = record.route and record.route.distance or 0
    return UI.timeText(record.seconds or 0) .. "  |  " .. UI.money(record.total or 0) .. " earned\n"
        .. UI.money(record.rate or 0) .. "/hr  |  " .. (record.quantity or 0) .. " items\n"
        .. (record.kills or 0) .. " kills  |  " .. ns.HarvestCount(record) .. " harvests\n"
        .. UI.whole(record.xp or 0) .. " XP  |  " .. (distance > 0 and string.format("%.0f yd", distance) or "—")
end

local function updatePlayerMarker()
    local canvas = journal.canvas
    canvas.playerMarker:Hide()
    canvas.playerShadow:Hide()
    if mode == 3 or settingsOpen or routesOpen or not mapOptions().player or not zone or not C_Map then return end
    local pos = safe(C_Map.GetPlayerMapPosition, zone, "player")
    if not pos or not pos.GetXY then return end
    local ok, x, y = pcall(pos.GetXY, pos)
    if not ok or (issecretvalue and (issecretvalue(x) or issecretvalue(y))) or type(x) ~= "number" or type(y) ~= "number"
        or x ~= x or y ~= y or x < 0 or y < 0 or x > 1 or y > 1 or (x == 0 and y == 0) then return end
    for _, marker in ipairs({canvas.playerShadow, canvas.playerMarker}) do
        marker:ClearAllPoints()
        marker:SetPoint("CENTER", canvas, "TOPLEFT", x * WIDTH * zoom, -y * HEIGHT * zoom)
        marker:Show()
    end
end

local function layoutRecordActions()
    local y = (settingsOpen or routesOpen) and -486 or -452
    local editing = journal.nameBox:IsShown()
    local x = editing and 34 or 108
    journal.newRoute:ClearAllPoints(); journal.newRoute:SetPoint("TOPLEFT", x, y)
    journal.stop:ClearAllPoints(); journal.stop:SetPoint("TOPLEFT", x + 126, y)
    journal.rename:ClearAllPoints(); journal.rename:SetPoint("TOPLEFT", x + 252, y)
    journal.nameBox:ClearAllPoints(); journal.nameBox:SetPoint("TOPLEFT", 412, y)
end

function ns.RefreshRouteJournal(force)
    if not journal or not journal:IsShown() then return end
    local rec = currentRecord()
    if not rec then selected = db.session.id; rec = currentRecord() end
    local other = compareRecord()
    if comparison and not other then comparison = nil end
    local route, otherRoute = rec.route, other and other.route
    local ids = mapIDs(route, otherRoute)
    if #ids == 0 and selected == db.session.id and C_Map then
        local playerZone = safe(C_Map.GetBestMapForUnit, "player")
        if type(playerZone) == "number" then ids[1] = playerZone end
    end
    if preview then
        zone=preview
        ids = {preview}
    elseif selected == db.session.id and C_Map then
        local here = safe(C_Map.GetBestMapForUnit,"player")
        if type(here)=="number" and (not zone or ns.Gathering.active) then
            zone = here
            if not (route and route.zones and route.zones[here]) then table.insert(ids,1,here) end
        end
    end
    local found, zoneIndex
    for index, id in ipairs(ids) do if id == zone then found, zoneIndex = true, index end end
    if not found then
        zone, zoneIndex = ids[1], 1
        zoom, panX, panY, artMap = 1, 0, 0, false
        updateCanvasPosition()
    end
    if not zone then artMap = false end
    drawArt(zone)
    ns.Explorer.attach(journal.canvas,zone)
    ns.Gathering.render(zone)
    local count = route and #route.points or 0
    if force or route ~= lastRoute or count ~= lastCount or otherRoute ~= lastComparison or journal.drawZone ~= zone or selected == db.session.id then
        drawRoutes(route, otherRoute, rec.items or rec.rows)
        lastRoute, lastCount, lastComparison, journal.drawZone = route, count, otherRoute, zone
    end
    updateMapLegend()
    updatePlayerMarker()
    local title = rec.name or rec.location or "Current farming session"
    local prefix = selected == db.session.id and db.session.started and "Recording" or rec.date and "Saved" or "Current"
    local mapHeading = rec.name and rec.location and rec.name ~= rec.location and title .. "  ·  " .. rec.location or title
    journal.run:SetText(mapHeading .. "  ·  " .. prefix)
    journal.selectedLabel:SetText("Selected: " .. title)
    journal.miniStatus:SetText(title .. "  ·  " .. prefix .. "  ·  " .. ns.FarmUI.timeText(rec.seconds or 0))
    local zoneName = zone and ((route and route.zones[zone]) or (otherRoute and otherRoute.zones[zone]) or ns.Gathering.zones[zone] or ("Map " .. zone)) or ""
    journal.zoneButton:SetShown((preview or #ids > 1) and not settingsOpen and not routesOpen)
    journal.zoneButton:SetText(preview and ("Back to route / "..zoneName) or "Zone: " .. zoneName .. " (" .. (zoneIndex or 1) .. "/" .. #ids .. ")")
    journal.primary:SetText(stats(rec))
    local UI = ns.FarmUI
    journal.secondary:SetText(other and ("Compared: " .. (other.name or other.location or "Saved run")
        .. "  ·  " .. UI.timeText(other.seconds or 0) .. "  ·  " .. UI.money(other.total or 0) .. "  ·  " .. UI.money(other.rate or 0) .. "/hr\n"
        .. (other.quantity or 0) .. " items  ·  " .. (other.kills or 0) .. " kills  ·  " .. ns.HarvestCount(other) .. " harvests  ·  " .. UI.whole(other.xp or 0) .. " XP  ·  "
        .. UI.whole(other.route and other.route.distance or 0) .. " yd") or "")
    journal.secondary:SetShown(mode == 1 and not settingsOpen and not routesOpen and other ~= nil)
    journal.delta:SetShown(mode == 1 and not settingsOpen and not routesOpen and other ~= nil)
    local difference = other and (rec.rate or 0) - (other.rate or 0)
    journal.delta:SetText(difference and ((difference >= 0 and "+" or "-") .. ns.FarmUI.money(math.abs(difference)) .. "/hr vs comparison") or "")
    journal.delta:SetTextColor(unpack(difference and difference < 0 and {.57, .12, .07} or ns.FarmUI.green))
    journal.compareClear:SetEnabled(other ~= nil)
    journal.compareClear:SetShown(other ~= nil)
    journal.stop:SetEnabled(db.session.started ~= nil)
    journal.current:SetEnabled(selected ~= db.session.id)
    journal.current:SetText((selected == db.session.id and "> " or "") .. (db.session.started and "Recording route" or "Current route"))
    journal.routeSort:SetText(db.routeListSort == "rate" and "Sort: Gold/hour" or "Sort: Recent")
    journal.favoriteFilter:SetText(db.routeFavoritesOnly and "Favorites only" or "All routes")
    local runs, ranks = savedRuns()
    local pages = math.max(1, math.ceil(#runs / #journal.savedRows))
    savedPage = math.max(1, math.min(savedPage, pages))
    journal.savedPages:SetText(savedPage .. " / " .. pages)
    journal.savedPrev:SetEnabled(savedPage > 1); journal.savedNext:SetEnabled(savedPage < pages)
    journal.savedPrev:SetShown(pages > 1); journal.savedNext:SetShown(pages > 1); journal.savedPages:SetShown(pages > 1)
    journal.savedEmpty:SetShown(#runs == 0)
    journal.savedEmpty:SetText(db.routeFavoritesOnly and "No favorites yet. Click a star to save one." or "Your saved runs will appear here.")
    for i, row in ipairs(journal.savedRows) do
        local run = runs[(savedPage - 1) * #journal.savedRows + i]
        row:SetShown(run ~= nil)
        if run then
            row.id = run.id
            local isSelected = run.id == selected
            row.highlight:SetShown(isSelected)
            local rank = ranks[run.id]
            local rankPrefix = db.routeListSort == "rate" and rank and ("#" .. rank .. "  ") or ""
            row.name:SetText(rankPrefix .. (run.name or run.location or "Farming run"))
            row.favorite.icon:SetDesaturated(not run.favorite)
            row.favorite.icon:SetAlpha(run.favorite and 1 or .48)
            row.outline:SetShown(isSelected)
            row.detail:SetText((isSelected and "Selected" or date("%b %d", run.date)) .. "  ·  " .. ns.FarmUI.timeText(run.seconds or 0) .. (db.routeListSort == "rate" and not rank and "  ·  Under 1 min" or ""))
            row.rate:SetText(ns.FarmUI.money(run.rate or 0) .. "/hr")
            row.compare:SetText(comparison == run.id and "On" or "Compare")
            row.compare:SetEnabled(run.id ~= selected)
        end
    end
    local saved = false
    for _, record in ipairs(db.history) do if record.id == selected then saved = true; break end end
    journal.rename:SetEnabled(saved or selected == db.session.id)
    journal.rename:SetText(journal.nameBox:IsShown() and "Save name" or "Name route")
    layoutRecordActions()
    journal.renameSaved:SetEnabled(saved or selected == db.session.id)
    journal.delete:SetEnabled(saved and (selected ~= db.session.id or not db.session.started))
    local rows = ns.SortRouteLoot(rec.items or rec.rows or {}, db.routeLootSort)
    journal.lootSort:SetText(db.routeLootSort == "rarity" and "Sort: Rarity" or "Sort: Value")
    local maxPage = math.max(1, math.ceil(#rows / #journal.items))
    itemPage = math.min(maxPage, math.max(1, itemPage))
    journal.itemPages:SetText(itemPage .. " / " .. maxPage)
    journal.itemPrev:SetEnabled(itemPage > 1); journal.itemNext:SetEnabled(itemPage < maxPage)
    journal.itemPrev:SetShown(maxPage > 1); journal.itemNext:SetShown(maxPage > 1); journal.itemPages:SetShown(maxPage > 1)
    for i, row in ipairs(journal.items) do
        local entry = rows[(itemPage - 1) * #journal.items + i]
        row:SetShown(entry ~= nil)
        if entry then
            row.icon:SetTexture(entry.icon or "Interface\\Icons\\INV_Misc_Bag_10")
            row.name:SetText(entry.name)
            row.name:SetTextColor(unpack(ns.FarmUI.qualities[entry.quality] or ns.FarmUI.ink))
            row.quantity:SetText(entry.quantity .. "x  " .. ns.FarmUI.money(entry.price and entry.price * entry.quantity))
        end
    end
    journal.empty:SetShown(#rows == 0)
end

local function deleteRoute(id)
    if ns.DeleteSavedRoute(id) then
        if comparison == id then comparison = nil end
        if selected == id then selectRun(db.session.id) else ns.RefreshRouteJournal(true) end
    end
end

local function applyMode()
    if mode ~= 1 then routesOpen = false end
    journal.full:SetShown(mode == 1)
    journal.mapPane:SetShown(mode ~= 3)
    journal.miniStatus:SetShown(mode == 3)
    journal.viewport:SetShown(not settingsOpen and not routesOpen)
    journal.zoomControls:SetShown(not settingsOpen and not routesOpen)
    journal.routesPane:SetShown(routesOpen)
    journal.settingsPane:SetShown(settingsOpen)
    journal.settingsButton:SetText(settingsOpen and "Map" or "Settings")
    journal.settingsButton:SetShown(mode ~= 3)
    journal.routesButton:SetText(routesOpen and "Map" or "Saved routes")
    journal.routesButton:SetShown(mode == 1)
    journal.explore:SetShown(mode == 1)
    journal.mapPane:ClearAllPoints()
    if mode == 1 then
        journal:SetSize(850, 550)
        journal.mapPane:SetPoint("TOPLEFT", 34, -94)
        journal.title:SetText("SimpleFarm  ·  Route Journal")
        journal.modeButton:SetText("Map only")
    elseif mode == 2 then
        journal:SetSize(590, settingsOpen and 477 or 445)
        journal.mapPane:SetPoint("TOPLEFT", 35, -61)
        journal.title:SetText("SimpleFarm  ·  Map")
        journal.modeButton:SetText("Minimize")
    else
        journal:SetSize(350, 112)
        journal.title:SetText("SimpleFarm")
        journal.modeButton:SetText("Expand")
    end
end

local function makeJournal()
    local UI = ns.FarmUI
    local chestIcon = (C_Item and safe(C_Item.GetItemIconByID, 4632)) or safe(GetItemIcon, 4632)
    if chestIcon then
        for _, opt in ipairs(options) do if opt.key == "chest" then opt.icon = chestIcon; break end end
    end
    journal = CreateFrame("Frame", "SimpleFarmRouteJournal", UIParent, "BackdropTemplate")
    journal:SetSize(850, 550); journal:SetPoint("CENTER"); journal:SetFrameStrata("DIALOG")
    journal:SetClampedToScreen(true); journal:SetMovable(true); journal:EnableMouse(true)
    journal:RegisterForDrag("LeftButton")
    journal:SetScript("OnDragStart", journal.StartMoving)
    journal:SetScript("OnDragStop", journal.StopMovingOrSizing)
    UI.style(journal)
    journal.title = UI.font(journal, 22); journal.title:SetPoint("TOPLEFT", 34, -26); journal.title:SetText("SimpleFarm  ·  Route Journal")
    local close = UI.headerButton(journal, "X", -30, function() journal:Hide() end)
    close:ClearAllPoints(); close:SetPoint("TOPRIGHT", -34, -25)
    journal.modeButton = UI.button(journal, "Map only", 86, 0, 0, function()
        mode = mode % 3 + 1
        journal.nameBox:ClearFocus(); journal.nameBox:Hide()
        if mode ~= 1 then routesOpen = false end
        applyMode()
        ns.RefreshRouteJournal(true)
    end)
    journal.modeButton:ClearAllPoints(); journal.modeButton:SetPoint("TOPRIGHT", -64, -25)
    journal.miniStatus = UI.font(journal, 12)
    journal.miniStatus:SetPoint("TOPLEFT", 35, -61); journal.miniStatus:SetSize(280, 23)
    journal.miniStatus:SetJustifyH("CENTER"); journal.miniStatus:SetWordWrap(false)
    local full = CreateFrame("Frame", nil, journal)
    full:SetAllPoints()
    journal.full = full
    local map = CreateFrame("Frame", nil, journal)
    map:SetSize(WIDTH, HEIGHT + 45); map:SetPoint("TOPLEFT", 34, -94)
    journal.mapPane = map
    journal.newRoute = UI.button(full, "New route", 120, 108, -452, function()
        selected = ns.StartNewRoute()
        comparison, zone, itemPage, savedPage = nil, nil, 1, 1
        routesOpen, settingsOpen = false, false; applyMode()
        selectRun(selected)
    end)
    journal.stop = UI.button(full, "Stop & save", 120, 234, -452, function()
        ns.StopRoute()
        routesOpen, settingsOpen = false, false; applyMode()
        selectRun(db.session.id)
    end)
    -- Saved routes is an on-demand pane that replaces the map, leaving the
    -- selected run results available in the right column.
    local routes = CreateFrame("Frame", nil, map)
    routes:SetSize(WIDTH, HEIGHT + 34); routes:SetPoint("TOPLEFT")
    journal.routesPane = routes
    UI.fill(routes)
    local savedTitle = UI.font(routes, 17)
    savedTitle:SetPoint("TOPLEFT", 13, -10); savedTitle:SetText("Saved routes")
    journal.current = UI.button(routes, "Current route", 164, 12, -37, function() selectRun(db.session.id) end)
    journal.routeSort = UI.button(routes, "Sort: Recent", 160, 183, -37, function()
        db.routeListSort = db.routeListSort == "rate" and "recent" or "rate"
        savedPage = 1; ns.RefreshRouteJournal()
    end)
    journal.favoriteFilter = UI.button(routes, "All routes", 160, 348, -37, function()
        db.routeFavoritesOnly = not db.routeFavoritesOnly
        savedPage = 1; ns.RefreshRouteJournal()
    end)
    journal.savedRows = {}
    for index = 1, 5 do
        local row = CreateFrame("Button", nil, routes)
        row:SetPoint("TOPLEFT", 12, -70 - (index - 1) * 44); row:SetSize(496, 41)
        UI.fill(row)
        row.highlight = row:CreateTexture(nil, "BACKGROUND", nil, 2)
        row.highlight:SetAllPoints(); row.highlight:SetColorTexture(.73, .37, .045, .48); row.highlight:Hide()
        row.outline = CreateFrame("Frame", nil, row, "BackdropTemplate")
        row.outline:SetAllPoints()
        row.outline:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2})
        row.outline:SetBackdropBorderColor(.97, .71, .25, 1)
        row.outline:EnableMouse(false); row.outline:Hide()
        row:RegisterForClicks("LeftButtonUp")
        row:SetScript("OnClick", function(self) if self.id then selectRun(self.id) end end)
        row.name = UI.font(row, 13)
        row.name:SetPoint("TOPLEFT", 39, -2); row.name:SetSize(280, 21); row.name:SetWordWrap(false)
        row.favorite = UI.button(row, "", 26, 7, -8, function() toggleFavorite(row.id) end)
        row.favorite.icon = row.favorite:CreateTexture(nil, "OVERLAY", nil, 6)
        row.favorite.icon:SetSize(17, 17); row.favorite.icon:SetPoint("CENTER")
        row.favorite.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
        row.favorite:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Toggle favorite"); GameTooltip:Show()
        end)
        row.favorite:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row.compare = UI.button(row, "Compare", 112, 376, -8, function() selectComparison(row.id) end)
        row.detail = UI.font(row, 10, UI.muted)
        row.detail:SetPoint("TOPLEFT", 39, -22); row.detail:SetSize(272, 15); row.detail:SetWordWrap(false)
        row.rate = UI.font(row, 11, UI.green)
        row.rate:SetPoint("TOPRIGHT", -128, -13); row.rate:SetSize(110, 15); row.rate:SetJustifyH("RIGHT"); row.rate:SetWordWrap(false)
        journal.savedRows[index] = row
    end
    journal.savedEmpty = UI.font(routes, 13, UI.muted)
    journal.savedEmpty:SetPoint("TOPLEFT", 18, -85); journal.savedEmpty:SetSize(480, 28)
    journal.savedEmpty:SetText("Your saved runs will appear here.")
    journal.savedPrev = UI.button(routes, "<", 30, 12, -293, function() savedPage = savedPage - 1; ns.RefreshRouteJournal() end)
    journal.savedNext = UI.button(routes, ">", 30, 478, -293, function() savedPage = savedPage + 1; ns.RefreshRouteJournal() end)
    journal.savedPages = UI.font(routes, 11)
    journal.savedPages:SetPoint("TOPLEFT", 225, -298); journal.savedPages:SetSize(70, 15); journal.savedPages:SetJustifyH("CENTER")
    StaticPopupDialogs["SIMPLEFARM_DELETE_ROUTE"] = {
        text = "Delete the saved farming route %s and its recorded results?",
        button1 = "Delete",
        button2 = "Cancel",
        OnAccept = function(_, id) deleteRoute(id) end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
    journal.selectedLabel = UI.font(routes, 11, UI.green)
    journal.selectedLabel:SetPoint("TOPLEFT", 160, -12); journal.selectedLabel:SetSize(345, 19); journal.selectedLabel:SetJustifyH("RIGHT"); journal.selectedLabel:SetWordWrap(false)
    journal.delete = UI.button(routes, "Delete selected route", 169, 339, -331, function()
        local record = currentRecord()
        if record and record.date and (record.id ~= db.session.id or not db.session.started) then
            StaticPopup_Show("SIMPLEFARM_DELETE_ROUTE", record.name or record.location or "Farming run", nil, record.id)
        end
    end)
    journal.run = UI.font(full, 13)
    journal.run:SetPoint("TOPLEFT", 34, -64); journal.run:SetSize(520, 22); journal.run:SetWordWrap(false); journal.run:SetJustifyH("CENTER")
    local function saveName(self)
        local id = self.routeID
        local text = self:GetText():match("^%s*(.-)%s*$")
        local name = text ~= "" and text or nil
        if id == db.session.id then db.session.name = name end
        for _, record in ipairs(db.history) do
            if record.id == id then record.name = name; break end
        end
        self:ClearFocus(); self:Hide(); self.routeID = nil
        ns.RefreshRouteJournal(true)
    end
    local function openName()
        local rec = currentRecord()
        if not rec then return end
        journal.nameBox.routeID = rec.id or selected
        journal.nameBox:SetText(rec.name or rec.location or "")
        journal.nameBox:Show(); journal.nameBox:SetFocus(); journal.nameBox:HighlightText()
        journal.rename:SetText("Save name"); layoutRecordActions()
    end
    journal.rename = UI.button(full, "Name route", 120, 360, -452, function()
        if journal.nameBox:IsShown() then saveName(journal.nameBox) else openName() end
    end)
    journal.nameBox = CreateFrame("EditBox", nil, full, "InputBoxTemplate")
    journal.nameBox:SetSize(142, 24); journal.nameBox:SetPoint("TOPLEFT", 412, -452)
    journal.nameBox:SetAutoFocus(false); journal.nameBox:SetMaxLetters(48)
    journal.nameBox:SetScript("OnEnterPressed", saveName)
    journal.nameBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus(); self:Hide(); self.routeID = nil
        ns.RefreshRouteJournal(true)
    end)
    journal.nameBox:Hide()
    journal.renameSaved = UI.button(routes, "Rename selected", 148, 12, -331, openName)
    local viewport = CreateFrame("Frame", nil, map)
    viewport:SetSize(WIDTH, HEIGHT); viewport:SetPoint("TOPLEFT", 0, 0)
    viewport:SetClipsChildren(true)
    viewport:EnableMouse(true); viewport:EnableMouseWheel(true)
    viewport:SetScript("OnMouseWheel", function(_, delta) zoomMap(delta, true) end)
    viewport:SetScript("OnMouseDown", function(self, button)
        if ns.Explorer.mark(zone, journal.canvas, button) then return end
        if button ~= "LeftButton" or zoom <= 1 then return end
        local startX, startY = GetCursorPosition()
        local originX, originY = panX, panY
        local scale = self:GetEffectiveScale()
        self:SetScript("OnUpdate", function(frame)
            if not IsMouseButtonDown("LeftButton") then frame:SetScript("OnUpdate", nil); return end
            local x, y = GetCursorPosition()
            panX, panY = originX - (x - startX) / scale, originY + (y - startY) / scale
            updateCanvasPosition()
        end)
    end)
    viewport:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    local canvas = CreateFrame("Frame", nil, viewport)
    canvas:SetSize(WIDTH, HEIGHT); canvas:SetPoint("TOPLEFT")
    canvas.tiles, canvas.overlays, canvas.lines, canvas.dots, canvas.grid, canvas.markers, canvas.hotspots = {}, {}, {}, {}, {}, {}, {}
    journal.viewport = viewport
    local base = canvas:CreateTexture(nil, "BACKGROUND"); base:SetAllPoints(); base:SetColorTexture(.095, .066, .046)
    for i = 1, 9 do
        local v = canvas:CreateTexture(nil, "BACKGROUND", nil, 3); v:SetSize(1, HEIGHT); v:SetPoint("TOPLEFT", i * WIDTH / 10, 0); v:SetColorTexture(.9,.88,.78,.13)
        local h = canvas:CreateTexture(nil, "BACKGROUND", nil, 3); h:SetSize(WIDTH, 1); h:SetPoint("TOPLEFT", 0, -i * HEIGHT / 10); h:SetColorTexture(.9,.88,.78,.13)
        canvas.grid[#canvas.grid + 1] = v; canvas.grid[#canvas.grid + 1] = h
    end
    canvas.playerShadow = canvas:CreateTexture(nil, "OVERLAY", nil, 5)
    canvas.playerShadow:SetSize(12, 12); canvas.playerShadow:SetColorTexture(.08, .05, .03, 1); canvas.playerShadow:SetRotation(math.pi / 4); canvas.playerShadow:Hide()
    canvas.playerMarker = canvas:CreateTexture(nil, "OVERLAY", nil, 6)
    canvas.playerMarker:SetSize(8, 8); canvas.playerMarker:SetColorTexture(1, .98, .84, 1); canvas.playerMarker:SetRotation(math.pi / 4); canvas.playerMarker:Hide()
    journal.canvas = canvas
    ns.Gathering.mount(viewport,canvas,function(id)
        preview,zone=id,id
        resetZoom()
    end)
    local zoomControls = CreateFrame("Frame", nil, map)
    zoomControls:SetSize(70, 24); zoomControls:SetPoint("BOTTOMRIGHT", viewport, "BOTTOMRIGHT", -8, 8)
    zoomControls:SetFrameLevel(viewport:GetFrameLevel() + 8)
    journal.zoomControls = zoomControls
    UI.button(zoomControls, "-", 32, 0, 0, function() zoomMap(-1, false) end)
    UI.button(zoomControls, "+", 32, 38, 0, function() zoomMap(1, false) end)
    journal.zoneButton = UI.button(map, "Zone", 250, 0, 0, function()
        if preview then preview,zone=nil,nil;resetZoom();return end
        local rec, other = currentRecord(), compareRecord()
        zone = cycle(mapIDs(rec.route, other and other.route), zone, 1)
        resetZoom()
    end)
    journal.zoneButton:ClearAllPoints()
    journal.zoneButton:SetPoint("TOPRIGHT", viewport, "TOPRIGHT", -8, -8)
    journal.zoneButton:SetFrameLevel(viewport:GetFrameLevel() + 8)
    journal.zoneButton:Hide()
    journal.mapNote = UI.font(map, 12, {1, .94, .78})
    journal.mapNote:SetPoint("CENTER", viewport, "CENTER"); journal.mapNote:SetSize(WIDTH - 30, 32)
    journal.mapNote:SetJustifyH("CENTER"); journal.mapNote:Hide()
    journal.settingsButton = UI.button(journal, "Settings", 86, 0, 0, function()
        settingsOpen = not settingsOpen
        routesOpen = false
        journal.nameBox:ClearFocus(); journal.nameBox:Hide()
        applyMode(); ns.RefreshRouteJournal(true)
    end)
    journal.settingsButton:ClearAllPoints(); journal.settingsButton:SetPoint("TOPRIGHT", -155, -25)
    journal.routesButton = UI.button(journal, "Saved routes", 112, 0, 0, function()
        routesOpen = not routesOpen
        settingsOpen = false
        journal.nameBox:ClearFocus(); journal.nameBox:Hide()
        applyMode(); ns.RefreshRouteJournal(true)
    end)
    journal.routesButton:ClearAllPoints(); journal.routesButton:SetPoint("TOPRIGHT", -246, -25)
    journal.explore = UI.button(journal, "Explorer", 88, 0, 0, function()
        settingsOpen,routesOpen=false,false
        applyMode()
        ns.Gathering.explore()
    end)
    journal.explore:ClearAllPoints()
    journal.explore:SetPoint("TOPRIGHT", -363, -25)
    local settings = CreateFrame("Frame", nil, map)
    settings:SetSize(WIDTH, HEIGHT + 34); settings:SetPoint("TOPLEFT")
    journal.settingsPane = settings
    UI.fill(settings)
    local heading = UI.font(settings, 17)
    heading:SetPoint("TOPLEFT", 14, -10); heading:SetText("Map settings")
    journal.optionButtons = {}
    for index, opt in ipairs(options) do
        local x = index <= 7 and 15 or 273
        local y = -40 - ((index - 1) % 7) * 27
        local swatch = settings:CreateTexture(nil, "ARTWORK")
        swatch:SetPoint("TOPLEFT", x, y - 5); swatch:SetSize(13, 13); if opt.icon then swatch:SetTexture(opt.icon) else swatch:SetColorTexture(opt.color[1], opt.color[2], opt.color[3], 1) end
        local label = UI.font(settings, 12)
        label:SetPoint("TOPLEFT", x + 19, y - 3); label:SetSize(132, 20); label:SetWordWrap(false); label:SetText(opt.label)
        journal.optionButtons[opt.key] = UI.button(settings, "", 58, x + 151, y, function()
            local filters = mapOptions(); filters[opt.key] = not filters[opt.key]
            ns.RefreshRouteJournal(true)
        end)
    end
    UI.button(settings, "Restore defaults", 130, 15, -227, function()
        db.mapOptions = nil; mapOptions(); ns.RefreshRouteJournal(true)
    end)
    local info = UI.font(settings, 10, UI.muted)
    info:SetPoint("TOPLEFT", 15, -262); info:SetSize(489, 78)
    info:SetJustifyV("TOP"); info:SetText("Scroll to zoom and drag to pan. Select Compare in Saved routes to overlay a previous run. Movement is recorded while farming. Hotspots rank recorded loot value, then activity. Distance is approximate. Gold/hour rankings require one minute.")
    journal.settingsLegend = UI.font(settings, 10, UI.muted)
    journal.settingsLegend:SetPoint("TOPLEFT", 15, -334); journal.settingsLegend:SetSize(489, 42); journal.settingsLegend:SetJustifyV("TOP")
    journal.primary = UI.font(full, 13); journal.primary:SetPoint("TOPLEFT", 573, -96); journal.primary:SetWidth(243); journal.primary:SetSpacing(5)
    journal.compareClear = UI.button(full, "Clear comparison", 243, 573, -505, function()
        comparison = nil; ns.RefreshRouteJournal(true)
    end)
    journal.secondary = UI.font(full, 12, UI.green); journal.secondary:SetPoint("TOPLEFT", 34, -480); journal.secondary:SetSize(520, 34); journal.secondary:SetJustifyH("CENTER"); journal.secondary:SetSpacing(2)
    journal.delta = UI.font(full, 11, UI.green); journal.delta:SetPoint("TOPLEFT", 34, -516); journal.delta:SetSize(520, 18); journal.delta:SetJustifyH("CENTER")
    local lootTitle = UI.font(full, 15); lootTitle:SetPoint("TOPLEFT", 573, -171); lootTitle:SetText("Run loot")
    journal.lootSort = UI.button(full, "Sort: Value", 108, 708, -166, function()
        db.routeLootSort = db.routeLootSort == "rarity" and "value" or "rarity"
        itemPage = 1
        ns.RefreshRouteJournal()
    end)
    journal.items = {}
    for index = 1, 12 do
        local row = CreateFrame("Frame", nil, full); row:SetPoint("TOPLEFT", 573, -192 - (index - 1) * 23); row:SetSize(243, 22); UI.fill(row)
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(19, 19); row.icon:SetPoint("LEFT", 3, 0)
        row.name = UI.font(row, 11); row.name:SetPoint("LEFT", 27, 0); row.name:SetWidth(115); row.name:SetWordWrap(false)
        row.quantity = UI.font(row, 10); row.quantity:SetPoint("RIGHT", -5, 0)
        journal.items[index] = row
    end
    journal.empty = UI.font(full, 12, UI.muted); journal.empty:SetPoint("TOPLEFT", 573, -193); journal.empty:SetText("No item details recorded.")
    journal.itemPrev = UI.button(full, "<", 30, 573, -476, function() itemPage = itemPage - 1; ns.RefreshRouteJournal() end)
    journal.itemNext = UI.button(full, ">", 30, 786, -476, function() itemPage = itemPage + 1; ns.RefreshRouteJournal() end)
    journal.itemPages = UI.font(full, 11); journal.itemPages:SetPoint("TOPLEFT", 669, -483)
    updateCanvasPosition()
    applyMode()
    journal:Hide()
    table.insert(UISpecialFrames, "SimpleFarmRouteJournal")
end

function ns.OpenRouteJournal(database, id, requestedMap)
    preview=requestedMap and ns.Gathering.maps[requestedMap] and requestedMap or nil
    db, selected, comparison, zone, itemPage, savedPage = database, id or database.session.id, nil, requestedMap, 1, 1
    if not journal then makeJournal() end
    mode, settingsOpen, routesOpen = 1, false, false
    zoom, panX, panY, artMap = 1, 0, 0, false; updateCanvasPosition(); applyMode()
    journal.nameBox:ClearFocus(); journal.nameBox:Hide()
    journal:Show()
    ns.RefreshRouteJournal(true)
end

-- Navigation preserves the selected run, zoom, comparison and preview.
function ns.ShowFarmMap()
    if journal then
        journal:Show()
        ns.RefreshRouteJournal(false)
    else
        ns.OpenRouteJournal(db)
    end
end

function ns.HideFarmMap()
    if journal then journal:Hide() end
end
