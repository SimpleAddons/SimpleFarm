local addon, ns = ...
local db, panel, settings, mini
local events = CreateFrame("Frame")
local refresh, applyLayout
local view, page = "Session", 1
local lastXP, lastLocation, lastTick
local pending, recentLines, lineOrder = {}, {}, {}
local MEDIA = "Interface\\AddOns\\SimpleFarm\\Media\\"
local GOLD = {1,.81,.35}
local GREEN = {.68,1,.27}
local MUTED = {.79,.74,.65}
local WHITE = {1,.953,.855}
local CREAM = {1,.91,.59}
local qualities = {
    [0] = {.76,.74,.69}, [1] = WHITE, [2] = GREEN,
    [3] = {.50,.77,1}, [4] = {.83,.60,1}, [5] = {1,.6,.24},
}
local itemAPI = C_Item or {}
local metrics = {
    {key = "total", label = "Estimated earnings", color = GOLD, default = true},
    {key = "rate", label = "Estimated gold/hour", color = GREEN, default = true},
    {key = "gold", label = "Raw gold looted", color = GOLD, default = true},
    {key = "loot", label = "Estimated loot value", color = GOLD, default = true},
    {key = "kills", label = "Mobs killed", default = true},
    {key = "items", label = "Items looted", default = true},
    {key = "xp", label = "XP earned", default = true},
    {key = "harvests", label = "Harvests", default = true},
    {key = "xpRate", label = "XP/hour"},
    {key = "harvestRate", label = "Harvests/hour"},
    {key = "herbs", label = "Herbs collected"},
    {key = "metals", label = "Ore / metal / stone"},
    {key = "leather", label = "Leather & hides"},
    {key = "cloth", label = "Cloth collected"},
    {key = "cooking", label = "Cooking materials"},
    {key = "elemental", label = "Elemental materials"},
    {key = "enchanting", label = "Enchanting materials"},
    {key = "gems", label = "Gems & jewelcrafting"},
    {key = "rareItems", label = "Rare+ items looted"},
}

local function metricDefaults()
    local result = {}
    for _, option in ipairs(metrics) do result[option.key] = option.default == true end
    return result
end

local function readable(value)
    return not (issecretvalue and issecretvalue(value))
end

local function safe(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok and readable(value) then return value end
end

local spellIDs = {
    [2366] = "herb", [2368] = "herb", [3570] = "herb", [11993] = "herb",
    [2575] = "ore", [2576] = "ore", [3564] = "ore", [10248] = "ore",
    [8613] = "skin", [8617] = "skin", [8618] = "skin", [10768] = "skin",
}
local spellNames = { ["herb gathering"] = "herb", herbalism = "herb", mining = "ore", skinning = "skin" }
local function spellName(id)
    if C_Spell and C_Spell.GetSpellName then return safe(C_Spell.GetSpellName, id) end
    return safe(GetSpellInfo, id)
end

local function prepareHarvestSpells()
    for id, kind in pairs(spellIDs) do
        local name = spellName(id)
        if type(name) == "string" then spellNames[name:lower()] = kind end
    end
end

local function harvestKind(spellID)
    if not readable(spellID) or type(spellID) ~= "number" then return end
    local name = spellName(spellID)
    return spellIDs[spellID] or (type(name) == "string" and spellNames[name:lower()])
end


local lastHarvestGUID
local function recordHarvest(unit, guid, spellID)
    if not readable(unit) or unit ~= "player" then return end
    local kind = harvestKind(spellID)
    if not kind then return end
    if readable(guid) and type(guid) == "string" then
        if lastHarvestGUID == guid then return end
        lastHarvestGUID = guid
    end
    db.session.harvests = ns.HarvestCount(db.session) + 1
    ns.SampleRoute(db.session, GetTime(), false, nil, nil, nil, kind)
    ns.Explorer.harvest(db.session,kind)
end

-- Known classic treasure chest game-object IDs. Only confirmed looted slots count.
local chestIDs = {
    [2843]=true, [2849]=true, [2850]=true, [2852]=true, [2855]=true, [2857]=true,
    [3715]=true, [4096]=true, [4149]=true, [105578]=true, [105579]=true, [105581]=true,
    [106318]=true, [106319]=true, [111095]=true, [153451]=true, [153453]=true, [153454]=true,
}
local chestSlots, seenChests, chestSession = {}, {}, nil

local function captureChestSlots()
    if chestSession ~= db.session then
        chestSlots, seenChests, chestSession = {}, {}, db.session
    end
    for slot = 1, safe(GetNumLootItems) or 0 do
        local guid = safe(GetLootSourceInfo, slot)
        local id = type(guid) == "string" and tonumber(guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
        if id and chestIDs[id] then chestSlots[slot] = guid end
    end
end

local function lootChestSlot(slot)
    local guid = chestSlots[slot]
    if not guid or chestSession ~= db.session or seenChests[guid] then return end
    seenChests[guid] = true
    ns.SampleRoute(db.session, GetTime(), false, nil, nil, nil, "chest")
end

local function numeric(value)
    if readable(value) and type(value) == "number" and value >= 0 then return value end
end

local function stamp()
    return safe(GetServerTime) or time()
end

local function money(value)
    if value == nil then return "-" end
    value = math.max(0, math.floor(value + .5))
    local g, s, c = math.floor(value / 10000), math.floor(value / 100) % 100, value % 100
    if g > 0 then return string.format("%dg %02ds %02dc", g, s, c) end
    if s > 0 then return string.format("%ds %02dc", s, c) end
    return c .. "c"
end

local function timeText(seconds)
    return string.format("%02d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds / 60) % 60, math.floor(seconds) % 60)
end

local function whole(value)
    return tostring(math.floor(value + .5))
end

local function location()
    local zone = safe(GetRealZoneText) or safe(GetZoneText) or "Unknown location"
    local sub = safe(GetSubZoneText)
    if type(sub) == "string" and sub ~= "" and sub ~= zone then return zone .. " / " .. sub end
    return zone
end

-- Parse only Blizzard's localized self-loot formats. Do not count another
-- player's drops, purchases, crafted items or ordinary money balance changes.
local function formatPattern(format, anchored)
    if type(format) ~= "string" then return end
    local parts, args, cursor = {anchored and "^" or ""}, {}, 1
    while cursor <= #format do
        local first, last, position, kind = format:find("%%(%d+)%$([sd])", cursor)
        local pf, pl, pk = format:find("%%([sd])", cursor)
        if pf and (not first or pf < first) then first, last, position, kind = pf, pl, nil, pk end
        local literal = format:sub(cursor, first and first - 1 or #format)
        parts[#parts + 1] = literal:gsub("([^%w])", "%%%1")
        if not first then break end
        args[#args + 1] = tonumber(position) or (#args + 1)
        parts[#parts + 1] = kind == "d" and "(%d+)" or "(.-)"
        cursor = last + 1
    end
    parts[#parts + 1] = anchored and "$" or ""
    return { pattern = table.concat(parts), args = args }
end

local function matchFormat(message, entry)
    local captures = {message:match(entry.pattern)}
    if #captures == 0 then return end
    local fields = {}
    for index, argument in ipairs(entry.args) do fields[argument] = captures[index] end
    return fields
end

local lootPatterns, moneyPatterns, coinPatterns = {}, {}, {}
local function buildPatterns()
    for _, key in ipairs({"LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_SELF"}) do
        local pattern = formatPattern(_G[key], true)
        if pattern then lootPatterns[#lootPatterns + 1] = pattern end
    end
    for _, key in ipairs({"YOU_LOOT_MONEY_GUILD", "LOOT_MONEY_SPLIT_GUILD", "YOU_LOOT_MONEY", "LOOT_MONEY_SPLIT"}) do
        local pattern = formatPattern(_G[key], true)
        if pattern then moneyPatterns[#moneyPatterns + 1] = pattern end
    end
    for _, coin in ipairs({{"GOLD_AMOUNT", 10000, "Gold"}, {"SILVER_AMOUNT", 100, "Silver"}, {"COPPER_AMOUNT", 1, "Copper"}}) do
        local pattern = formatPattern(_G[coin[1]], false)
        local symbol = _G[coin[1] .. "_SYMBOL"]
        if type(symbol) == "string" and symbol ~= "" then symbol = symbol:gsub("([^%w])", "%%%1") else symbol = nil end
        coinPatterns[#coinPatterns + 1] = {pattern = pattern and pattern.pattern, symbol = symbol, multiplier = coin[2], name = coin[3]}
    end
end

local function lootMoney(message)
    if not readable(message) or type(message) ~= "string" then return 0 end
    for _, pattern in ipairs(moneyPatterns) do
        local fields = matchFormat(message, pattern)
        local coins = fields and fields[1]
        if coins then
            coins = coins:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            local total = 0
            for _, coin in ipairs(coinPatterns) do
                local amount = coin.pattern and tonumber(coins:match(coin.pattern))
                if not amount then amount = tonumber(coins:match("(%d+)%s*|T[^|]-UI%-" .. coin.name .. "Icon[^|]-|t")) end
                if not amount and coin.symbol then amount = tonumber(coins:match("(%d+)%s*" .. coin.symbol)) end
                total = total + (amount or 0) * coin.multiplier
            end
            return total
        end
    end
    return 0
end

local function lootItem(message)
    if not readable(message) or type(message) ~= "string" then return end
    for _, pattern in ipairs(lootPatterns) do
        local fields = matchFormat(message, pattern)
        local link = fields and fields[1]
        local id = link and tonumber(link:match("|Hitem:(%d+)"))
        if id then
            local quantity = math.max(1, tonumber(fields[2]) or 1)
            local payload = link:match("|H(item:[^|]+)|h") or ("item:" .. id)
            return payload, {id = id, link = link, name = link:match("|h%[(.-)%]|h") or ("Item #" .. id)}, quantity
        end
    end
end

local function uniqueLine(line)
    if not numeric(line) or line == 0 then return true end
    if recentLines[line] then return false end
    recentLines[line] = true
    lineOrder[#lineOrder + 1] = line
    if #lineOrder > 128 then recentLines[table.remove(lineOrder, 1)] = nil end
    return true
end

local materialSubclasses = {[4] = "gems", [5] = "cloth", [6] = "leather",
    [7] = "metals", [8] = "cooking", [9] = "herbs", [10] = "elemental", [12] = "enchanting"}

local function itemDetails(entry)
    local info = itemAPI.GetItemInfo or GetItemInfo
    if not info then return false end
    local ok, name, itemLink, quality, _, _, _, _, _, _, icon, vendor, classID, subClassID, binding = pcall(info, entry.link or entry.id)
    if not ok or not readable(name) or type(name) ~= "string" then return false end
    entry.name = name
    entry.quality = numeric(quality) or entry.quality
    if readable(icon) then entry.icon = icon end
    vendor, classID, subClassID, binding = numeric(vendor), numeric(classID), numeric(subClassID), numeric(binding)
    if classID == nil or subClassID == nil then
        local instant = itemAPI.GetItemInfoInstant or GetItemInfoInstant
        if instant then
            local success, _, _, _, _, _, cls, sub = pcall(instant, entry.id)
            if success then classID = classID or numeric(cls); subClassID = subClassID or numeric(sub) end
        end
    end
    if classID == 7 then entry.material = materialSubclasses[subClassID]
    elseif classID == 3 then entry.material = "gems"
    elseif classID ~= nil then entry.material = nil end
    entry.canScan = binding ~= 1 and classID ~= 12
    local market = entry.canScan and ns.Market.price(entry.id)
    entry.price, entry.source = nil, nil
    if market and market > 0 and market >= (vendor or 0) then
        entry.price, entry.source = market, "market"
    elseif vendor then
        entry.price, entry.source = vendor, "vendor"
    end
    return entry.price ~= nil
end

local function queueItem(key, entry)
    pending[key] = {session = db.session, entry = entry}
    if itemAPI.RequestLoadItemDataByID then pcall(itemAPI.RequestLoadItemDataByID, entry.id) end
end

local function receiveLoot(message, line)
    local key, item, quantity = lootItem(message)
    if not key or not uniqueLine(line) then return end
    local session = db.session
    ns.Hunts.loot(item.id,quantity)
    local entry = ns.AddItem(session, key, item, quantity)
    ns.SampleRoute(session, GetTime(), false, quantity, nil, nil, nil, key)
    if not itemDetails(entry) then queueItem(key, entry) end
    -- Fishing loot must have a confirmed fishing loot window.
    local point = session.route and session.route.points[#session.route.points]
    if ns.Explorer.fishingUntil and GetTime() <= ns.Explorer.fishingUntil and point and not session.route.gap then
        point.fish = (point.fish or 0) + quantity
        ns.Explorer.harvest(session,"fish")
        point.fishLoot = point.fishLoot or {}
        point.fishLoot[key] = (point.fishLoot[key] or 0) + quantity
    end
end

local function refreshSavedSnapshot()
    if db.session.started then return end
    for _, record in ipairs(db.history) do
        if record.id == db.session.id then
            ns.Archive(db, db.session, GetTime(), record.date)
            return
        end
    end
end

local function resolveItems(id)
    local changed = false
    for key, record in pairs(pending) do
        if (not id or record.entry.id == id) and itemDetails(record.entry) then
            pending[key] = nil
            if record.session == db.session then changed = true end
        end
    end
    if changed then refreshSavedSnapshot() end
end

-- Revalue the current run from saved scans and vendor data.
local function refreshItemPrices()
    ns.Explorer.dirty=true
    local changed = false
    for key, entry in pairs(db.session.items) do
        local price, source, material = entry.price, entry.source, entry.material
        if itemDetails(entry) then
            pending[key] = nil
            if price ~= entry.price or source ~= entry.source or material ~= entry.material then changed = true end
        elseif not pending[key] then queueItem(key, entry) end
    end
    if changed then refreshSavedSnapshot() end
end

local function xpSnapshot()
    local level, xp, limit = numeric(safe(UnitLevel, "player")), numeric(safe(UnitXP, "player")), numeric(safe(UnitXPMax, "player"))
    if level and xp and limit then return {level = level, xp = xp, limit = limit} end
end

ns.LevelSnapshot=xpSnapshot
local function updateXP()
    local snapshot = xpSnapshot()
    if not snapshot then return end
    if db.session.started and lastXP then
        local gained = 0
        if snapshot.level == lastXP.level then
            -- During a level transition XP can reset before the level changes.
            if snapshot.xp < lastXP.xp then return end
            gained = snapshot.xp - lastXP.xp
        elseif snapshot.level == lastXP.level + 1 then
            gained = math.max(0, lastXP.limit - lastXP.xp) + snapshot.xp
        end
        db.session.xp = db.session.xp + gained
    end
    lastXP = snapshot
end

local function updateLocation(now)
    local current = location()
    local session = db.session
    if session.started then
        if lastTick and lastLocation then
            session.locations[lastLocation] = (session.locations[lastLocation] or 0) + math.max(0, now - lastTick)
        end
        session.locations[current] = session.locations[current] or 0
        session.location = current
    end
    lastLocation, lastTick = current, now
end

local function stop()
    local session = db.session
    if not session.started then return end
    updateXP()
    refreshItemPrices()
    local now = GetTime()
    updateLocation(now)
    ns.SampleRoute(session, now, true)
    ns.Route(session).gap = true
    session.elapsed = ns.Elapsed(session, now)
    session.started = nil
    ns.Archive(db, session, now, stamp())
    ns.Explorer.dirty=true
end

local function start()
    db.session.started = GetTime()
    lastXP, lastLocation, lastTick = xpSnapshot(), location(), GetTime()
    db.session.location = lastLocation
    ns.Route(db.session).gap = true
    ns.SampleRoute(db.session, GetTime(), true)
end

local function toggleSession()
    if db.session.started then
        stop()
        ns.Planner.routes(db)
    else
        start()
    end
    refresh()
end

local function reset(startNew, openFinished)
    local running = db.session.started ~= nil
    local finishedID = db.session.id
    stop()
    ns.Archive(db, db.session, GetTime(), stamp())
    db.nextID = db.nextID + 1
    db.session = ns.NewSession(db.nextID, stamp())
    pending = {}
    if running or startNew == true then start() end
    page = 1
    refresh()
    if openFinished ~= false then
        for _, record in ipairs(db.history) do
            if record.id == finishedID then ns.Planner.routes(db,finishedID); break end
        end
    end
    return db.session.id
end

function ns.StartNewRoute()
    return reset(true, false)
end

function ns.StopRoute()
    stop()
    refresh()
end

function ns.DeleteSavedRoute(id)
    if id == db.session.id and db.session.started then return false end
    for index, record in ipairs(db.history) do
        if record.id == id then
            table.remove(db.history, index)
            ns.Explorer.dirty=true
            if id == db.session.id then
                db.nextID = db.nextID + 1
                db.session = ns.NewSession(db.nextID, stamp())
                pending = {}
            end
            refresh()
            return true
        end
    end
    return false
end

local function font(parent, size, color)
    local label = parent:CreateFontString(nil, "OVERLAY")
    if label:SetFont(MEDIA .. "PT_Serif-Web-Bold.ttf", size, "") == false then label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "") end
    label:SetDrawLayer("OVERLAY", 7)
    label:SetTextColor(unpack(color or WHITE))
    label:SetJustifyH("LEFT")
    label:SetJustifyV("MIDDLE")
    return label
end

local function style(frame)
    return ns.FarmTrim.panel(frame,true)
end
local fill=ns.FarmTrim.inset
local paintButton=ns.FarmTrim.button

local function button(parent, title, width, x, y, handler)
    local control = CreateFrame("Button", nil, parent)
    control:SetSize(width, 24)
    control:SetPoint("TOPLEFT", x, y)
    local left = control:CreateTexture(nil, "BACKGROUND")
    left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(8); left:SetTexCoord(0, .045, 0, 1)
    local right = control:CreateTexture(nil, "BACKGROUND")
    right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT"); right:SetWidth(8); right:SetTexCoord(.955, 1, 0, 1)
    local middle = control:CreateTexture(nil, "BACKGROUND")
    middle:SetPoint("TOPLEFT", left, "TOPRIGHT"); middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    middle:SetTexCoord(.045, .955, 0, 1)
    control.skin = {left, middle, right}
    control.caption = font(control, 12, CREAM)
    control.caption:SetPoint("CENTER"); control.caption:SetJustifyH("CENTER"); control.caption:SetSize(width - 6, 20)
    control.caption:SetWordWrap(false)
    function control:SetText(text)
        self.caption:SetText(text)
        self.caption:Show()
        paintButton(self)
    end
    control:SetText(title)
    control:SetScript("OnClick", handler)
    control:SetScript("OnEnter", function(self) self.hovered = true; paintButton(self) end)
    control:SetScript("OnLeave", function(self) self.hovered = nil; paintButton(self) end)
    control:SetScript("OnEnable", paintButton); control:SetScript("OnDisable", paintButton)
    paintButton(control)
    return control
end

local function headerButton(parent, title, x, handler)
    local control = button(parent, title, 24, 0, 0, handler)
    control:ClearAllPoints()
    control:SetPoint("TOPRIGHT", x, -15)
    control.caption:SetFont(MEDIA .. "PT_Serif-Web-Bold.ttf", 16, "")
    return control
end

ns.FarmUI = {font = font, style = style, fill = fill, button = button, headerButton = headerButton,
    money = money, timeText = timeText, whole = whole, ink = WHITE, green = GREEN, muted = MUTED, gold = GOLD, qualities = qualities}
local function metric(parent, key, title, x, y, width, color)
    local card = CreateFrame("Frame", nil, parent)
    card:SetPoint("TOPLEFT", x, y)
    card:SetSize(width, 43)
    fill(card)
    local label = font(card, 10, MUTED)
    label:SetPoint("TOPLEFT", 8, -4)
    label:SetSize(width - 16, 14)
    label:SetJustifyH("CENTER")
    label:SetText(title)
    local value = font(card, 15, color or WHITE)
    value:SetPoint("TOPLEFT", 8, -19)
    value:SetSize(width - 16, 20)
    value:SetJustifyH("CENTER")
    value:SetText("0")
    value:Show()
    parent[key] = value
    return card
end

local function pageInfo(count, rows)
    local maxPage = math.max(1, math.ceil(count / rows))
    page = math.max(1, math.min(page, maxPage))
    panel.pagination:SetText(page .. " / " .. maxPage)
    panel.prev:SetEnabled(page > 1)
    panel.next:SetEnabled(page < maxPage)
end

local function selectView(name)
    view, page = name, 1
    applyLayout()
    refresh()
end

local function layoutMetrics()
    local session = panel.views.Session
    local count = 0
    for _, option in ipairs(metrics) do
        local card = session.metricCards[option.key]
        local visible = db.metrics[option.key] == true
        card:SetShown(visible)
        if visible then
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", (count % 2) * 193, -24 - math.floor(count / 2) * 46)
            count = count + 1
        end
    end
    session.emptyMetrics:SetShown(count == 0)
    local rows = math.max(1, math.ceil(count / 2))
    local bottom = 24 + rows * 46
    session.pricing:ClearAllPoints(); session.pricing:SetPoint("TOPLEFT", 3, -bottom - 4)
    panel.start:ClearAllPoints(); panel.start:SetPoint("TOPLEFT", 0, -bottom - 25)
    session.reset:ClearAllPoints(); session.reset:SetPoint("TOPLEFT", 126, -bottom - 25)
    session.route:ClearAllPoints(); session.route:SetPoint("TOPLEFT", 260, -bottom - 25)
    session:SetHeight(bottom + 50)
    return 82 + bottom + 25 + 24 + 20
end

applyLayout = function()
    local height = layoutMetrics()
    panel:SetSize(430, db.compact and 167 or view == "Session" and height or 397)
    panel.minimize:SetText(db.compact and "+" or "-")
    panel.tabs:SetShown(not db.compact)
    for name, frame in pairs(panel.views) do frame:SetShown(not db.compact and view == name) end
    panel.compactView:SetShown(db.compact)
end

refresh = function()
    if not panel or not db then return end
    local session, now = db.session, GetTime()
    local summary = ns.Summarize(session, now)
    local active = session.started ~= nil
    panel.status:update(summary.seconds,active)
    panel.start:SetText(active and "Stop" or "Start")
    panel.compactStart:SetText(active and "Stop" or "Start")
    for name, tab in pairs(panel.tabButtons) do
        local enabled = name ~= view
        if tab:IsEnabled() ~= enabled then tab:SetEnabled(enabled) end
        tab:SetText(name)
    end
    local values = {
        total = money(summary.total), rate = money(summary.rate), gold = money(summary.gold),
        loot = money(summary.value), kills = whole(summary.kills), items = whole(summary.quantity),
        xp = whole(summary.xp), harvests = whole(summary.harvests), xpRate = whole(summary.xpRate),
        harvestRate = whole(summary.harvestRate), rareItems = whole(summary.rareItems),
        herbs = whole(summary.materials.herbs or 0), metals = whole(summary.materials.metals or 0),
        leather = whole(summary.materials.leather or 0), cloth = whole(summary.materials.cloth or 0),
        cooking = whole(summary.materials.cooking or 0), elemental = whole(summary.materials.elemental or 0),
        enchanting = whole(summary.materials.enchanting or 0), gems = whole(summary.materials.gems or 0),
    }
    for key, value in pairs(values) do
        if panel.views.Session[key] then
            panel.views.Session[key]:SetText(value)
            panel.views.Session[key]:Show()
        end
        if panel.compactView[key] then
            panel.compactView[key]:SetText(value)
            panel.compactView[key]:Show()
        end
    end
    local sessionView = panel.views.Session
    sessionView.location:SetText(active and location() or (session.location or location()))
    local pricing = summary.market > 0 and "AH scans + vendor estimates" or "Vendor estimates - Scan at the AH from Loot"
    if summary.unknown > 0 then pricing = pricing .. "  |  " .. summary.unknown .. " unpriced" end
    sessionView.pricing:SetText(pricing)
    if view == "Loot" then
        pageInfo(#summary.rows, #panel.lootRows)
        for index, row in ipairs(panel.lootRows) do
            local item = summary.rows[(page - 1) * #panel.lootRows + index]
            row.entry = item
            row:SetShown(item ~= nil)
            if item then
                row.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_Bag_10")
                row.name:SetText(item.name)
                row.name:SetTextColor(unpack(qualities[item.quality] or WHITE))
                row.qty:SetText(whole(item.quantity))
                row.each:SetText(money(item.price))
                row.total:SetText(item.price and money(item.quantity * item.price) or "-")
            end
        end
        panel.views.Loot.empty:SetShown(#summary.rows == 0)
    elseif view == "History" then
        pageInfo(#db.history, #panel.historyRows)
        for index, row in ipairs(panel.historyRows) do
            local record = db.history[(page - 1) * #panel.historyRows + index]
            row:SetShown(record ~= nil)
            if record then
                row.recordID = record.id
                row.name:SetText(record.name or (record.location .. (record.mixed and " +" or "")))
                row.detail:SetText(date("%b %d", record.date) .. "  |  " .. timeText(record.seconds) .. "  |  " .. record.kills .. " kills")
                row.value:SetText(money(record.total))
                row.rate:SetText(money(record.rate) .. "/hr")
            end
        end
        panel.views.History.empty:SetShown(#db.history == 0)
    elseif view == "Records" then
        for _, record in ipairs(panel.recordRows) do
            local best = db.records[record.key]
            record.value:SetText(best and (record.currency and money(best.value) or whole(best.value)) or "-")
            local detail = best and (record.key == "bestDrop" and best.item or best.location)
            record.detail:SetText(detail or "Record a farming session")
        end
    end
    local paginated = view == "Loot" or view == "History"
    panel.scan:SetShown(view == "Loot")
    panel.scanStatus:SetShown(view == "Loot")
    panel.pages:SetShown(not db.compact and paginated)
end

local function buildSettings()
    settings = CreateFrame("Frame", "SimpleFarmSettings", UIParent, "BackdropTemplate")
    settings:SetSize(455, 456)
    settings:SetPoint("CENTER", panel, "CENTER")
    settings:SetFrameStrata("DIALOG")
    settings:SetFrameLevel(panel:GetFrameLevel() + 20)
    settings:SetClampedToScreen(true)
    settings:EnableMouse(true)
    style(settings)
    local title = font(settings, 21, WHITE)
    title:SetPoint("TOPLEFT", 25, -19); title:SetText("SimpleFarm settings")
    headerButton(settings, "X", -22, function() settings:Hide() end)
    local subtitle = font(settings, 12, MUTED)
    subtitle:SetPoint("TOPLEFT", 25, -49); subtitle:SetText("Choose the stats shown on your session dashboard.")
    settings.checks = {}
    local function updateChecks()
        for key, control in pairs(settings.checks) do
            local checked = control.values[key] == true
            control:SetChecked(checked)
            control.mark:SetShown(checked)
        end
    end
    local function checkbox(option, values, col, y)
        local control = CreateFrame("CheckButton", nil, settings)
        control:SetSize(198, 26)
        control:SetPoint("TOPLEFT", 25 + col * 204, y)
        local box = control:CreateTexture(nil, "BACKGROUND")
        box:SetSize(18, 18); box:SetPoint("LEFT", 2, 0); box:SetColorTexture(.33, .21, .10, 1)
        local interior = control:CreateTexture(nil, "ARTWORK")
        interior:SetSize(14, 14); interior:SetPoint("CENTER", box, "CENTER"); interior:SetColorTexture(.92, .80, .57, 1)
        control.mark = control:CreateTexture(nil, "OVERLAY")
        control.mark:SetSize(18, 18); control.mark:SetPoint("CENTER", box, "CENTER")
        control.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        control.mark:SetVertexColor(.16, .42, .09)
        local label = font(control, 12, WHITE)
        label:SetPoint("LEFT", 26, 0); label:SetSize(171, 20); label:SetWordWrap(false); label:SetText(option.label)
        control:SetScript("OnClick", function(self)
            values[option.key] = self:GetChecked() and true or false
            self.mark:SetShown(values[option.key])
            if values == db.harvestAlerts then ns.SetHarvestAlerts(values); return end
            applyLayout(); refresh()
        end)
        control.values = values
        settings.checks[option.key] = control
    end
    for index, option in ipairs(metrics) do
        checkbox(option, db.metrics, (index - 1) % 2, -74 - math.floor((index - 1) / 2) * 27)
    end
    local alerts = font(settings, 14, WHITE)
    alerts:SetPoint("TOPLEFT", 25, -351)
    alerts:SetText("Harvest alerts")
    checkbox({key="glow", label="Glow on gathering targets"}, db.harvestAlerts, 0, -371)
    checkbox({key="sound", label="Ding when in range"}, db.harvestAlerts, 1, -371)
    button(settings, "Restore defaults", 143, 25, -415, function()
        for _, option in ipairs(metrics) do db.metrics[option.key] = option.default == true end
        db.harvestAlerts.glow, db.harvestAlerts.sound = true, true
        ns.SetHarvestAlerts(db.harvestAlerts)
        updateChecks(); applyLayout(); refresh()
    end)
    button(settings, "Done", 143, 286, -415, function() settings:Hide() end)
    settings:SetScript("OnShow", updateChecks)
    settings:Hide()
    table.insert(UISpecialFrames, "SimpleFarmSettings")
end

local function buildPanel()
    panel = CreateFrame("Frame", "SimpleFarmPanel", UIParent, "BackdropTemplate")
    panel:SetPoint("CENTER", UIParent, "CENTER", db.x or 300, db.y or 0)
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        local cx, cy = UIParent:GetCenter()
        if x and y and cx and cy then db.x, db.y = x - cx, y - cy end
    end)
    style(panel)
    local title = font(panel, 21, WHITE)
    title:SetPoint("TOPLEFT", 25, -17)
    title:SetText("SimpleFarm")
    panel.status = ns.FarmTrim.clock(panel,-105,15,false)
    headerButton(panel, "X", -18, function() panel:Hide() end)
    panel.minimize = headerButton(panel, "-", -45, function() db.compact = not db.compact; applyLayout(); refresh() end)
    local gear = headerButton(panel, "", -72, function()
        if settings:IsShown() then settings:Hide()
        else view, page, db.compact = "Session", 1, false; applyLayout(); refresh(); settings:Show() end
    end)
    local gearIcon = gear:CreateTexture(nil, "OVERLAY", nil, 6)
    gearIcon:SetSize(16, 16); gearIcon:SetPoint("CENTER"); gearIcon:SetTexture(MEDIA .. "Gear")
    panel.tabs = CreateFrame("Frame", nil, panel)
    panel.tabs:SetAllPoints()
    panel.views, panel.tabButtons = {}, {}
    for index, name in ipairs({"Session", "Loot", "History", "Records"}) do
        panel.tabButtons[name] = button(panel.tabs, name, 73, 24 + (index - 1) * 77, -48, function() selectView(name) end)
        local body = CreateFrame("Frame", nil, panel)
        body:SetPoint("TOPLEFT", 24, -82)
        body:SetSize(382, 250)
        panel.views[name] = body
    end

    button(panel.tabs, "Explore", 74, 332, -48, function() panel:Hide();ns.Planner.open(db) end)
    local session = panel.views.Session
    session.location = font(session, 12, GOLD)
    session.location:SetPoint("TOPLEFT", 2, -3)
    session.location:SetWidth(380)
    session.location:SetWordWrap(false)
    session.metricCards = {}
    for _, option in ipairs(metrics) do
        session.metricCards[option.key] = metric(session, option.key, option.label, 0, -24, 189, option.color)
    end
    session.emptyMetrics = font(session, 12, MUTED)
    session.emptyMetrics:SetPoint("TOPLEFT", 4, -33); session.emptyMetrics:SetSize(374, 28)
    session.emptyMetrics:SetJustifyH("CENTER"); session.emptyMetrics:SetText("Choose your dashboard metrics in Settings.")
    session.pricing = font(session, 10, MUTED)
    session.pricing:SetWidth(380); session.pricing:SetWordWrap(false)
    panel.start = button(session, "Start", 120, 0, -263, toggleSession)
    session.reset = button(session, "Save & reset", 128, 126, -263, function() reset() end)
    session.route = button(session, "Route map", 122, 260, -263, function() ns.Planner.open(db) end)

    local loot = panel.views.Loot
    for _, column in ipairs({{"Item", 32}, {"Qty", 209}, {"Each", 249}, {"Est. total", 323}}) do
        local heading = font(loot, 10, MUTED)
        heading:SetPoint("TOPLEFT", column[2], -4)
        heading:SetText(column[1])
    end
    panel.lootRows = {}
    for index = 1, 7 do
        local row = CreateFrame("Frame", nil, loot)
        row:SetPoint("TOPLEFT", 0, -21 - (index - 1) * 34)
        row:SetSize(382, 31)
        fill(row, index % 2 == 0 and {.055, .075, .095, 1} or nil)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(25, 25); row.icon:SetPoint("LEFT", 4, 0)
        row.name = font(row, 11, WHITE); row.name:SetPoint("LEFT", 35, 0); row.name:SetWidth(164); row.name:SetWordWrap(false)
        row.qty = font(row, 11, WHITE); row.qty:SetPoint("RIGHT", row, "LEFT", 230, 0); row.qty:SetJustifyH("RIGHT")
        row.each = font(row, 10, MUTED); row.each:SetPoint("RIGHT", row, "LEFT", 303, 0); row.each:SetJustifyH("RIGHT")
        row.total = font(row, 11, GOLD); row.total:SetPoint("RIGHT", -6, 0); row.total:SetJustifyH("RIGHT")
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
            if not self.entry then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.entry.link then pcall(GameTooltip.SetHyperlink, GameTooltip, self.entry.link) end
            GameTooltip:AddLine(self.entry.source == "market" and ns.Market.details(self.entry.id, money) or self.entry.source == "vendor" and "Vendor value" or "Price unavailable", 1, .78, .3)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        panel.lootRows[index] = row
    end
    loot.empty = font(loot, 13, MUTED); loot.empty:SetPoint("CENTER"); loot.empty:SetText("Start a session and collect loot.")

    local history = panel.views.History
    local historyLabel = font(history, 10, MUTED); historyLabel:SetPoint("TOPLEFT", 3, -3)
    historyLabel:SetText("Last 50 sessions  |  Click a run to open its map")
    panel.historyRows = {}
    for index = 1, 5 do
        local row = CreateFrame("Frame", nil, history)
        ns.FarmTrim.highlight(row)
        row:SetPoint("TOPLEFT", 0, -21 - (index - 1) * 48)
        row:SetSize(382, 45)
        fill(row)
        row.name = font(row, 12, WHITE); row.name:SetPoint("TOPLEFT", 8, -5); row.name:SetWidth(250); row.name:SetWordWrap(false)
        row.detail = font(row, 10, MUTED); row.detail:SetPoint("BOTTOMLEFT", 8, 7)
        row.value = font(row, 13, GOLD); row.value:SetPoint("TOPRIGHT", -8, -5)
        row.rate = font(row, 10, GREEN); row.rate:SetPoint("BOTTOMRIGHT", -8, 7)
        row:EnableMouse(true)
        row:SetScript("OnMouseUp", function(self, mouse) if mouse == "LeftButton" and self.recordID then ns.Planner.routes(db,self.recordID) end end)
        panel.historyRows[index] = row
    end
    history.empty = font(history, 13, MUTED); history.empty:SetPoint("CENTER"); history.empty:SetText("Stop a session to save your results.")

    panel.pages = CreateFrame("Frame", nil, panel)
    panel.pages:SetPoint("TOPLEFT", 24, -348); panel.pages:SetSize(382, 25)
    panel.prev = button(panel.pages, "<", 34, 0, 0, function() page = page - 1; refresh() end)
    panel.next = button(panel.pages, ">", 34, 95, 0, function() page = page + 1; refresh() end)
    panel.pagination = font(panel.pages, 11, MUTED); panel.pagination:SetPoint("CENTER", panel.pages, "LEFT", 65, 0)

    local records = panel.views.Records
    panel.scan = button(panel.pages, "Scan loot", 112, 270, 0, function()
        refreshItemPrices()
        local ids, seen = {}, {}
        for _, entry in pairs(db.session.items) do
            if entry.id and entry.canScan ~= false and not seen[entry.id] then
                seen[entry.id] = true
                ids[#ids+1] = entry.id
            end
        end
        ns.Market.scan(ids, function()
            refreshItemPrices()
            refresh()
        end)
    end)
    panel.scanStatus = font(panel.pages, 10, MUTED)
    panel.scanStatus:SetPoint("LEFT", 134, 0)
    panel.scanStatus:SetWidth(134)
    panel.scanStatus:SetWordWrap(false)
    ns.Market.bindProgress(panel.scan, panel.scanStatus, "Scan loot")

    panel.recordRows = {}
    for index, info in ipairs({
        {"total", "Most earned in a session", true}, {"rate", "Best estimated gold/hour", true},
        {"bestDrop", "Most valuable drop", true}, {"kills", "Most mobs killed"}, {"harvests", "Most harvests"},
    }) do
        local row = CreateFrame("Frame", nil, records)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 50); row:SetSize(382, 46); fill(row)
        local heading = font(row, 12, WHITE); heading:SetPoint("TOPLEFT", 8, -6); heading:SetText(info[2])
        row.detail = font(row, 10, MUTED); row.detail:SetPoint("BOTTOMLEFT", 8, 7); row.detail:SetWidth(242); row.detail:SetWordWrap(false)
        row.value = font(row, 15, GOLD); row.value:SetPoint("RIGHT", -8, 0)
        row.key, row.currency = info[1], info[3]
        panel.recordRows[index] = row
    end
    local recordsNote = font(records, 10, MUTED); recordsNote:SetPoint("TOPLEFT", 2, -255)
    recordsNote:SetText("Hourly records require sessions of at least 1 minute.")

    local compact = CreateFrame("Frame", nil, panel)
    compact:SetPoint("TOPLEFT", 24, -48); compact:SetSize(382, 104); panel.compactView = compact
    metric(compact, "total", "Estimated earnings", 0, 0, 189, GOLD)
    metric(compact, "rate", "Estimated gold/hour", 193, 0, 189, GREEN)
    local tally=CreateFrame("Frame",nil,compact)
    tally:SetPoint("TOPLEFT",0,-46)
    tally:SetSize(382,23)
    fill(tally)
    local function counter(key,text,icon,x)
        if x>0 then
            local divider=tally:CreateTexture(nil,"BORDER")
            divider:SetSize(1,15)
            divider:SetPoint("LEFT",x,0)
            divider:SetColorTexture(.64,.44,.21,.85)
        end
        local symbol=tally:CreateTexture(nil,"ARTWORK")
        symbol:SetPoint("LEFT",x+7,0)
        symbol:SetSize(15,15)
        symbol:SetTexture(icon)
        symbol:SetTexCoord(.085,.915,.085,.915)
        local name=font(tally,10,MUTED)
        name:SetPoint("LEFT",x+26,0)
        name:SetText(text)
        local number=font(tally,12,WHITE)
        number:SetPoint("LEFT",x+75,0)
        number:SetSize(45,18)
        number:SetJustifyH("RIGHT")
        number:SetWordWrap(false)
        compact[key]=number
    end
    counter("harvests","Harvests",134400,0)
    counter("kills","Kills",132355,127)
    counter("items","Items",133633,254)
    panel.compactStart = button(compact, "Start", 120, 0, -72, toggleSession)
    button(compact, "Save & reset", 128, 126, -72, function() reset() end)
    button(compact, "Route map", 122, 260, -72, function() ns.Planner.open(db) end)
    ns.Hunts.attach(panel)
    buildSettings()
    panel:SetScript("OnShow", refresh)
    panel:SetScript("OnHide", function() settings:Hide() end)
    table.insert(UISpecialFrames, "SimpleFarmPanel")
    applyLayout()
    panel:Hide()
end

function ns.FarmSessionToggle()
    if db.session.started then stop() else start() end
    refresh()
end

function ns.FarmTracker()
    db.compact=true
    applyLayout()
    panel:Show()
    refresh()
end

function ns.FarmOptions()
    view,page,db.compact="Session",1,false
    applyLayout()
    panel:Show()
    refresh()
    settings:Show()
end

local function togglePanel()
    if not db then return end
    if settings:IsShown() then settings:Hide() end
    panel:Hide()
    ns.Planner.toggle(db)
end

local function buildMinimap()
    if not Minimap then return end
    mini = CreateFrame("Button", nil, Minimap)
    mini:SetSize(30, 30)
    mini:SetFrameStrata("MEDIUM")
    mini:RegisterForClicks("LeftButtonUp")
    mini:RegisterForDrag("LeftButton")
    local icon = mini:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
    icon:SetSize(20, 20); icon:SetPoint("CENTER")
    local ring = mini:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder"); ring:SetAllPoints()
    local function position()
        local angle = math.rad(db.minimapAngle or 220)
        mini:ClearAllPoints()
        mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * (Minimap:GetWidth() / 2 + 3), math.sin(angle) * (Minimap:GetHeight() / 2 + 3))
    end
    mini:SetScript("OnClick", togglePanel)
    mini:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local x, y = GetCursorPosition()
            local cx, cy = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            if cx and cy and scale and scale > 0 then
                db.minimapAngle = math.deg(math.atan2(y / scale - cy, x / scale - cx))
                position()
            end
        end)
    end)
    mini:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    mini:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText("SimpleFarm")
        GameTooltip:AddLine("Click to open farming stats. Drag to move.", .8, .8, .8); GameTooltip:Show()
    end)
    mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
    position()
end

local clock, priceClock = 0, 0
events:SetScript("OnUpdate", function(_, elapsed)
    if not db then return end
    clock = clock + elapsed
    if clock < 1 then return end
    ns.Hunts.tick(clock)
    priceClock = priceClock + clock
    clock = 0
    if priceClock >= 30 then
        priceClock = 0
        if db.session.started or panel:IsShown() or ns.Planner.visible() then refreshItemPrices() end
    end
    if db.session.started then updateXP(); updateLocation(GetTime()); ns.SampleRoute(db.session, GetTime(), false) end
    if ns.RefreshRouteJournal then ns.RefreshRouteJournal() end
    if next(pending) then resolveItems() end
    if panel:IsShown() then refresh() end
end)

events:SetScript("OnEvent", function(self, event, ...)
    local a, b = ...
    if event == "ADDON_LOADED" then
        if a ~= addon then return end
        SimpleFarmDB = SimpleFarmDB or {}
        db = SimpleFarmDB
        ns.Market.init(db)
        ns.Hunts.init(db)
        ns.Explorer.init(db)
        ns.Gathering.init(db)
        db.history, db.records = db.history or {}, db.records or {}
        db.nextID = db.nextID or 1
        db.session = db.session or ns.NewSession(db.nextID, stamp())
        db.session.started = nil
        db.session.harvests = ns.HarvestCount(db.session)
        for _, record in ipairs(db.history) do
            local count = ns.HarvestCount(record)
            record.harvests = count
            if count > 0 and (not db.records.harvests or count > db.records.harvests.value) then
                db.records.harvests = {value = count, location = record.location, date = record.date}
            end
        end
        ns.Route(db.session).gap = true
        db.compact = db.compact == true
        if type(db.metrics) ~= "table" then db.metrics = metricDefaults() end
        for _, option in ipairs(metrics) do
            if db.metrics[option.key] == nil then db.metrics[option.key] = option.default == true end
        end
        if type(db.harvestAlerts) ~= "table" then db.harvestAlerts = {} end
        if db.harvestAlerts.glow == nil then db.harvestAlerts.glow = true end
        if db.harvestAlerts.sound == nil then db.harvestAlerts.sound = true end
        ns.SetHarvestAlerts(db.harvestAlerts)
        buildPatterns()
        prepareHarvestSpells()
        buildPanel()
        buildMinimap()
        refreshItemPrices()
        lastXP = xpSnapshot()
        self:UnregisterEvent("ADDON_LOADED")
        print("|cffadf56cSimpleFarm|r Type /sfarm to open your farming tracker.")
    elseif not db then return
    elseif event == "PLAYER_LOGOUT" then stop()
    elseif event == "PLAYER_ENTERING_WORLD" then lastXP = xpSnapshot(); updateLocation(GetTime()); if db.session.started then ns.Route(db.session).gap = true; ns.SampleRoute(db.session, GetTime(), true) end
    elseif event == "ITEM_DATA_LOAD_RESULT" or event == "GET_ITEM_INFO_RECEIVED" then
        local id = numeric(a)
        if id then
            if ns.Hunts.itemLoaded and b~=false then ns.Hunts.itemLoaded(id) end
            resolveItems(id)
            refresh()
        end
    elseif event == "AUCTION_HOUSE_CLOSED" then refreshItemPrices(); refresh()
    elseif event == "PLAYER_XP_UPDATE" or event == "PLAYER_LEVEL_UP" then
        updateXP(); refresh()
    elseif db.session.started then
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            local spell=select(3,...)
            if readable(a) and readable(spell) then ns.Hunts.cast(a,spell) end
            recordHarvest(...)
        elseif event == "PLAYER_TARGET_CHANGED" then
            local guid=safe(UnitGUID,"target")
            if readable(guid) then ns.Hunts.sighting(guid) end
        elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
            ns.Explorer.fishingUntil = safe(IsFishingLoot) and (GetTime()+2) or nil
            captureChestSlots()
        elseif event == "LOOT_SLOT_CLEARED" and numeric(a) then lootChestSlot(a)
        elseif event == "LOOT_CLOSED" then
            chestSlots = {}
            if ns.Explorer.fishingUntil then ns.Explorer.fishingUntil = GetTime()+.35 end
        elseif event == "CHAT_MSG_LOOT" then receiveLoot(a, select(11, ...))
        elseif event == "CHAT_MSG_MONEY" then
            local gained = lootMoney(a)
            if gained > 0 and uniqueLine(select(11, ...)) then
                db.session.gold = db.session.gold + gained
                ns.SampleRoute(db.session, GetTime(), false, nil, gained)
            end
        elseif event == "PARTY_KILL" then
            if readable(a) and readable(b) and type(a) == "string" and type(b) == "string"
                and (b:match("^Creature%-") or b:match("^Vehicle%-"))
                and (a == safe(UnitGUID, "player") or a == safe(UnitGUID, "pet")) then
                db.session.kills = db.session.kills + 1
                ns.SampleRoute(db.session, GetTime(), false, nil, nil, 1)
                ns.Hunts.kill(b)
                ns.Explorer.kill(db.session, b)
            end
        elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED_INDOORS" then
            updateLocation(GetTime())
        end
        refresh()
    end
end)

events:RegisterEvent("ADDON_LOADED")
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT", "AUCTION_HOUSE_CLOSED", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PARTY_KILL", "PLAYER_TARGET_CHANGED",
    "CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "ITEM_DATA_LOAD_RESULT", "GET_ITEM_INFO_RECEIVED", "UNIT_SPELLCAST_SUCCEEDED", "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED",
    "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS"}) do
    pcall(events.RegisterEvent, events, event)
end

SLASH_SIMPLEFARM1 = "/simplefarm"
SLASH_SIMPLEFARM2 = "/sfarm"
SlashCmdList.SIMPLEFARM = function(input)
    if db and (input == "explore" or input == "explorer") then ns.Explorer.open()
    elseif db and (input=="level" or input=="leveling") then ns.Planner.open(db,"level")
    elseif db and input == "map" then ns.Planner.open(db)
    elseif db and input == "session" then ns.Planner.open(db,true)
    elseif db and input == "tracker" then ns.FarmTracker()
    elseif db and input == "routes" then ns.Planner.routes(db)
    elseif panel then togglePanel() end
end
