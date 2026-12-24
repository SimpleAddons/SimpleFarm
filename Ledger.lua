local _, ns = ...

function ns.NewSession(id, now)
    return { id = id, created = now, elapsed = 0, kills = 0, gold = 0, xp = 0, harvests = 0, items = {}, locations = {} }
end

function ns.Elapsed(session, now)
    return session.elapsed + (session.started and math.max(0, now - session.started) or 0)
end

function ns.AddItem(session, key, item, quantity)
    local entry = session.items[key]
    if not entry then
        entry = { id = item.id, link = item.link, name = item.name, quantity = 0, largestStack = 0 }
        session.items[key] = entry
    end
    entry.key = key
    entry.quantity = entry.quantity + quantity
    entry.largestStack = math.max(entry.largestStack, quantity)
    return entry
end

function ns.HarvestCount(session)
    if session.harvests ~= nil then return session.harvests end
    local total = 0
    for _, point in ipairs(session.route and session.route.points or {}) do
        total = total + (point.herb or 0) + (point.ore or 0) + (point.skin or 0)
    end
    return total
end

function ns.Summarize(session, now)
    local summary = {
        seconds = ns.Elapsed(session, now), gold = session.gold, kills = session.kills,
        xp = session.xp, harvests = ns.HarvestCount(session), quantity = 0, value = 0, unknown = 0,
        market = 0, vendor = 0, bestDrop = 0, rows = {}, materials = {}, rareItems = 0,
    }
    for _, entry in pairs(session.items) do
        local value = (entry.price or 0) * entry.quantity
        summary.quantity = summary.quantity + entry.quantity
        if entry.material then summary.materials[entry.material] = (summary.materials[entry.material] or 0) + entry.quantity end
        if (entry.quality or 0) >= 3 then summary.rareItems = summary.rareItems + entry.quantity end
        summary.value = summary.value + value
        if entry.price == nil then summary.unknown = summary.unknown + entry.quantity end
        if entry.source == "market" then summary.market = summary.market + entry.quantity end
        if entry.source == "vendor" then summary.vendor = summary.vendor + entry.quantity end
        local drop = (entry.price or 0) * entry.largestStack
        if drop > summary.bestDrop then
            summary.bestDrop, summary.bestItem = drop, entry.name
        end
        summary.rows[#summary.rows + 1] = entry
    end
    table.sort(summary.rows, function(a, b)
        local av, bv = (a.price or 0) * a.quantity, (b.price or 0) * b.quantity
        if av == bv then return a.name < b.name end
        return av > bv
    end)
    summary.total = summary.gold + summary.value
    summary.rate = summary.seconds > 0 and summary.total * 3600 / summary.seconds or 0
    summary.xpRate = summary.seconds > 0 and summary.xp * 3600 / summary.seconds or 0
    summary.harvestRate = summary.seconds > 0 and summary.harvests * 3600 / summary.seconds or 0
    local location, duration, count = nil, -1, 0
    for name, seconds in pairs(session.locations) do
        count = count + 1
        if seconds > duration then location, duration = name, seconds end
    end
    summary.location = location or session.location or "Unknown location"
    summary.mixed = count > 1
    return summary
end

-- History keeps a snapshot of the value and duration at the end of a session.
-- Resuming the same session replaces its previous snapshot.
function ns.Archive(db, session, now, ended)
    local summary = ns.Summarize(session, now)
    if summary.seconds <= 0 and summary.quantity == 0 and summary.gold == 0 and summary.kills == 0 and summary.xp == 0 and summary.harvests == 0 and #ns.Route(session).points == 0 then return end
    local record = {
        id = session.id, name = session.name, date = ended, location = summary.location, mixed = summary.mixed,
        seconds = summary.seconds, gold = summary.gold, loot = summary.value,
        total = summary.total, rate = summary.rate, kills = summary.kills, xp = summary.xp,
        harvests = summary.harvests, quantity = summary.quantity, bestDrop = summary.bestDrop, bestItem = summary.bestItem,
        route = ns.RouteSnapshot(session), items = ns.RouteItems(summary.rows),
    }
    for index, old in ipairs(db.history) do
        if old.id == record.id then record.name = record.name or old.name; record.favorite = old.favorite; table.remove(db.history, index); break end
    end
    table.insert(db.history, 1, record)
    -- Keep favorites until the player removes them; cap ordinary saved runs.
    local ordinary = 0
    for _, old in ipairs(db.history) do if not old.favorite then ordinary = ordinary + 1 end end
    for index = #db.history, 1, -1 do
        if ordinary <= 50 then break end
        if not db.history[index].favorite then
            table.remove(db.history, index)
            ordinary = ordinary - 1
        end
    end
    for key, value in pairs({ total = record.total, rate = record.rate, harvests = record.harvests, bestDrop = record.bestDrop, kills = record.kills }) do
        -- Exclude very short sessions from hourly personal records.
        if key ~= "rate" or record.seconds >= 60 then
            local old = db.records[key]
            if not old or value > old.value then
                db.records[key] = { value = value, location = record.location, date = ended, item = record.bestItem }
            end
        end
    end
end


function ns.SavedRouteList(history, currentID, running, sortBy, favoritesOnly)
    local list, ranked, ranks = {}, {}, {}
    for _, record in ipairs(history) do
        if record.id ~= currentID or not running then
            if (record.seconds or 0) >= 60 then ranked[#ranked + 1] = record end
            if not favoritesOnly or record.favorite then list[#list + 1] = record end
        end
    end
    local function recent(a, b)
        if (a.date or 0) ~= (b.date or 0) then return (a.date or 0) > (b.date or 0) end
        return a.id > b.id
    end
    local function byRate(a, b)
        if (a.rate or 0) ~= (b.rate or 0) then return (a.rate or 0) > (b.rate or 0) end
        return recent(a, b)
    end
    table.sort(ranked, byRate)
    for index, record in ipairs(ranked) do ranks[record.id] = index end
    table.sort(list, function(a, b)
        if sortBy == "rate" then
            if ranks[a.id] and ranks[b.id] then return ranks[a.id] < ranks[b.id] end
            if ranks[a.id] or ranks[b.id] then return ranks[a.id] ~= nil end
        end
        return recent(a, b)
    end)
    return list, ranks
end
