local _, ns = ...
local LIMIT = 2400

local function valid(v)
    return not (issecretvalue and issecretvalue(v)) and type(v) == "number" and v == v
end

local function call(fn, ...)
    if type(fn) ~= "function" then return end
    local result = {pcall(fn, ...)}
    if result[1] then return unpack(result, 2) end
end

function ns.Route(session)
    session.route = session.route or { points = {}, zones = {}, distance = 0 }
    return session.route
end

local function addLoot(point, key, quantity)
    if not key or not quantity or quantity <= 0 then return end
    point.lootItems = point.lootItems or {}
    point.lootItems[key] = (point.lootItems[key] or 0) + quantity
end

function ns.SampleRoute(session, now, force, loot, gold, kill, harvest, lootKey)
    local route = ns.Route(session)
    if loot or kill or gold or harvest then ns.Explorer.dirty=true end
    if not C_Map then return end
    local map = call(C_Map.GetBestMapForUnit, "player")
    local pos = valid(map) and call(C_Map.GetPlayerMapPosition, map, "player")
    local x, y
    if pos and pos.GetXY then x, y = call(pos.GetXY, pos) end
    if not valid(x) or not valid(y) or x < 0 or x > 1 or y < 0 or y > 1 or (x == 0 and y == 0) then
        route.gap = true
        return
    end
    local prev = route.points[#route.points]
    local elapsed = ns.Elapsed(session, now)
    local discontinuity = route.gap or not prev or prev.map ~= map
    local dx, dy = prev and x - prev.x or 0, prev and y - prev.y or 0
    local movement = math.sqrt(dx * dx + dy * dy)
    if prev and ((route.lastSample and elapsed - route.lastSample > 18) or movement > .16) then discontinuity = true end
    route.lastSample = elapsed
    if not route.zones[map] then
        local info = call(C_Map.GetMapInfo, map)
        route.zones[map] = info and info.name or ("Map " .. map)
    end
    if not discontinuity and movement < .0015 then
        if loot or gold or kill or harvest then
            prev.loot = (prev.loot or 0) + (loot or 0)
            addLoot(prev, lootKey, loot)
            prev.gold = (prev.gold or 0) + (gold or 0)
            prev.kills = (prev.kills or 0) + (kill or 0)
            if harvest then prev[harvest] = (prev[harvest] or 0) + 1 end
        end
        if not force or movement == 0 then return end
        loot, gold, kill, harvest, lootKey = nil, nil, nil, nil, nil
    end
    if prev and not discontinuity then
        local w, h = call(C_Map.GetMapWorldSize, map)
        if valid(w) and valid(h) and w > 0 and h > 0 then
            route.distance = route.distance + math.sqrt((dx * w)^2 + (dy * h)^2)
        end
    end
    -- Compact long runs by thinning every other ordinary sample while retaining
    -- zone transitions and loot markers. Keep a hard bound even for very long runs.
    if #route.points >= LIMIT then
        local reduced = {}
        for i, point in ipairs(route.points) do
            if i == 1 or i == #route.points or i % 2 == 0 or point.gap then
                reduced[#reduced + 1] = point
            else
                local prior = reduced[#reduced]
                if prior and prior.map == point.map then
                    prior.loot = (prior.loot or 0) + (point.loot or 0)
                    for key, quantity in pairs(point.lootItems or {}) do addLoot(prior, key, quantity) end
                    prior.gold = (prior.gold or 0) + (point.gold or 0)
                    prior.kills = (prior.kills or 0) + (point.kills or 0)
                    prior.fish = (prior.fish or 0) + (point.fish or 0)
                    for _,field in ipairs({"enemies","fishLoot"}) do
                        if point[field] then
                            prior[field]=prior[field] or {}
                            for key,n in pairs(point[field]) do prior[field][key]=(prior[field][key] or 0)+n end
                        end
                    end
                    if point.ranks then
                        prior.ranks=prior.ranks or {}
                        for key,rank in pairs(point.ranks) do prior.ranks[key]=math.min(rank,prior.ranks[key] or rank) end
                    end
                    if point.minLevel then
                        prior.minLevel=math.min(prior.minLevel or point.minLevel,point.minLevel)
                        prior.maxLevel=math.max(prior.maxLevel or point.maxLevel,point.maxLevel)
                    end
                    for _, kind in ipairs({"herb", "ore", "skin", "chest"}) do
                        prior[kind] = (prior[kind] or 0) + (point[kind] or 0)
                    end
                end
            end
        end
        route.points = reduced
        if #route.points >= LIMIT then
            table.remove(route.points, 1)
            route.points[1].gap = true
        end
        route.thinned = true
    end
    local point = {map = map, x = x, y = y, t = elapsed, gap = discontinuity or nil,
        loot = loot, gold = gold, kills = kill}
    if harvest then point[harvest] = 1 end
    addLoot(point, lootKey, loot)
    route.points[#route.points + 1] = point
    route.gap = nil
end

function ns.RouteSnapshot(session)
    local route = ns.Route(session)
    local copy = { points = {}, zones = {}, distance = route.distance, thinned = route.thinned }
    for map, name in pairs(route.zones) do copy.zones[map] = name end
    for i, point in ipairs(route.points) do
        local p = {}
        for k, v in pairs(point) do
            if k == "lootItems" or k == "enemies" or k == "fishLoot" or k == "ranks" then
                p[k] = {}
                for key, quantity in pairs(v) do p[k][key] = quantity end
            else p[k] = v end
        end
        copy.points[i] = p
    end
    return copy
end

function ns.RouteItems(rows)
    local items = {}
    for i, entry in ipairs(rows) do
        items[i] = {key = entry.key, name = entry.name, id = entry.id, link = entry.link, icon = entry.icon,
            quantity = entry.quantity, price = entry.price, quality = entry.quality, source = entry.source,
            material = entry.material, canScan = entry.canScan}
    end
    return items
end


function ns.SortRouteLoot(source, sortBy)
    local rows = {}
    for index, entry in ipairs(source) do rows[index] = entry end
    table.sort(rows, function(a, b)
        local aq, bq = a.quality or -1, b.quality or -1
        local av, bv = (a.price or 0) * (a.quantity or 0), (b.price or 0) * (b.quantity or 0)
        if sortBy == "rarity" and aq ~= bq then return aq > bq end
        if av ~= bv then return av > bv end
        if aq ~= bq then return aq > bq end
        if a.name ~= b.name then return (a.name or "") < (b.name or "") end
        if a.id ~= b.id then return (a.id or 0) < (b.id or 0) end
        return (a.link or "") < (b.link or "")
    end)
    return rows
end


-- Aggregate observed yield in fixed 5% map cells. Older paths retain their
-- event counts; item value is included only where a recorded item key exists.
function ns.RouteHotspots(route, entries, mapID)
    local prices, cells, result = {}, {}, {}
    for _, entry in ipairs(entries or {}) do
        if entry.key and entry.price ~= nil then prices[entry.key] = entry.price end
    end
    for _, point in ipairs(route and route.points or {}) do
        if point.map == mapID then
            local loot, gold, kills = point.loot or 0, point.gold or 0, point.kills or 0
            local harvests = (point.herb or 0) + (point.ore or 0) + (point.skin or 0)
            local chests = point.chest or 0
            if loot + gold + kills + harvests + chests > 0 then
                local col = math.min(19, math.floor(point.x * 20))
                local row = math.min(19, math.floor(point.y * 20))
                local key = row * 20 + col
                local cell = cells[key]
                if not cell then
                    cell = {x = col / 20, y = row / 20, size = .05, value = 0, loot = 0, gold = 0,
                        harvests = 0, kills = 0, chests = 0, priced = 0, key = key}
                    cells[key] = cell; result[#result + 1] = cell
                end
                cell.loot, cell.gold = cell.loot + loot, cell.gold + gold
                cell.kills, cell.harvests, cell.chests = cell.kills + kills, cell.harvests + harvests, cell.chests + chests
                cell.value = cell.value + gold
                for itemKey, quantity in pairs(point.lootItems or {}) do
                    if prices[itemKey] ~= nil then
                        cell.value = cell.value + quantity * prices[itemKey]
                        cell.priced = cell.priced + quantity
                    end
                end
            end
        end
    end
    table.sort(result, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        local aa = a.loot + a.harvests + a.kills + a.chests
        local ba = b.loot + b.harvests + b.kills + b.chests
        if aa ~= ba then return aa > ba end
        return a.key < b.key
    end)
    while #result > 5 do table.remove(result) end
    return result
end
