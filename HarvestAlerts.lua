local _, ns = ...
local db, glow, probe, lastAlert, lastAlertAt
local palette = {
    herb = { .26, 1, .42, "Herbalism", 136065 },
    ore = { .25, .63, 1, "Mining", 136248 },
    skin = { 1, .73, .25, "Skinning", 134366 },
}
local cursorTypes = {}
local nameplates = {}
local function readable(value)
    return not (issecretvalue and issecretvalue(value))
end

local function safe(fn, ...)
    if not fn then return end
    local ok, value = pcall(fn, ...)
    if ok and readable(value) then return value end
end
local function classifyCursor(value)
    if not readable(value) then return end
    if type(value) == "number" then
        local info = cursorTypes[value]
        if info then return info.kind, info.blocked end
    elseif type(value) == "string" then
        local lower = value:lower()
        local blocked = lower:find("unable", 1, true) ~= nil
        if lower:find("gather", 1, true) or lower:find("herbalism", 1, true) then return "herb", blocked end
        if lower:find("mine", 1, true) then return "ore", blocked end
        if lower:find("skin", 1, true) then return "skin", blocked end
    end
end

local function prepareCursorIDs()
    for key, names in pairs({ herb = { "GatherHerbs" }, ore = { "Mine" }, skin = { "Skin", "Skinning", "SkinningKnife" } }) do
        for _, name in ipairs(names) do
            for _, prefix in ipairs({ "", "Unable" }) do
                local path = "Interface\\Cursor\\" .. prefix .. name
                local id = safe(GetFileIDFromPath, path) or safe(GetFileIDFromPath, path .. ".blp")
                if type(id) == "number" and id > 0 then cursorTypes[id] = { kind = key, blocked = prefix ~= "" } end
            end
        end
    end
end

local function skinTooltip(unit)
    if not safe(UnitIsDead, unit) or not C_TooltipInfo then return false end
    local data = safe(C_TooltipInfo.GetUnit, unit)
    if type(data) ~= "table" or not readable(data.lines) then return false end
    for _, line in ipairs(data.lines or {}) do
        local text = line.leftText
        if readable(text) and type(text) == "string" then
            local lower = text:lower()
            if lower:find("skinnable", 1, true) or (type(SKINNABLE) == "string" and lower:find(SKINNABLE:lower(), 1, true)) then return true end
        end
    end
    return false
end

local function identify(unit)
    local kind, blocked
    if SetUnitCursorTexture then
        probe:SetTexture(nil)
        pcall(SetUnitCursorTexture, probe, unit, nil, true, false)
        kind, blocked = classifyCursor(safe(probe.GetTexture, probe))
        if not kind then kind, blocked = classifyCursor(safe(probe.GetAtlas, probe)) end
    end
    if not kind and skinTooltip(unit) then kind = "skin" end
    if not kind then return end
    local range = safe(UnitIsInInteractRange, unit)
    local ready = not blocked and (range == true or (range == nil and blocked == false))
    return kind, ready, safe(UnitName, unit) or palette[kind][4], safe(UnitGUID, unit)
end

local function resolveTarget()
    local kind, ready, name, guid = identify("softinteract")
    local plate = safe(C_NamePlate and C_NamePlate.GetNamePlateForUnit, "softinteract")
    if plate and kind then return kind, ready, name, plate, guid end
    -- Forever can expose the selected object as nameplateN while its softinteract
    -- token cannot be read. Resolve the visible plate before classifying its cursor.
    local matches, candidate = 0, nil
    local function consider(unit, frame)
        if not frame or not safe(frame.IsShown, frame) then return end
        local matchesSoft = (plate and frame == plate) or safe(UnitIsUnit, unit, "softinteract")
            or (guid and safe(UnitGUID, unit) == guid)
        local isObject = safe(UnitIsGameObject, unit)
        if not matchesSoft and not isObject then return end
        local k, r, n, id = identify(unit)
        if not k then return end
        if matchesSoft then return { k, r, n, frame, id } end
        if not kind or (k == kind and (name == n or name == palette[kind][4])) then
            matches = matches + 1
            candidate = { k, r, n, frame, id }
        end
    end
    local visited = {}
    for unit in pairs(nameplates) do
        visited[unit] = true
        local result = consider(unit, safe(C_NamePlate and C_NamePlate.GetNamePlateForUnit, unit))
        if result then return unpack(result) end
    end
    -- A reload can leave existing nameplates without a fresh ADDED event.
    for _, frame in ipairs(safe(C_NamePlate and C_NamePlate.GetNamePlates) or {}) do
        local unit = frame.namePlateUnitToken or (frame.UnitFrame and frame.UnitFrame.unit)
        if readable(unit) and type(unit) == "string" and not visited[unit] then
            local result = consider(unit, frame)
            if result then return unpack(result) end
        end
    end
    if matches == 1 then return unpack(candidate) end
    return kind, ready, name, plate, guid
end

local function font(parent, size, r, g, b)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "OUTLINE")
    text:SetTextColor(r or 1, g or 1, b or 1)
    text:SetJustifyH("LEFT")
    return text
end
local function lightTexture(file, layer, blend)
    local texture = glow:CreateTexture(nil, layer)
    texture:SetTexture("Interface\\AddOns\\SimpleFarm\\Media\\" .. file .. ".tga")
    texture:SetBlendMode(blend or "ADD")
    texture:SetPoint("CENTER")
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
    return texture
end

local function buildGlow()
    probe = UIParent:CreateTexture(nil, "BACKGROUND")
    probe:Hide()
    glow = CreateFrame("Frame", nil, UIParent)
    glow:SetSize(1, 1)
    glow:SetFrameStrata("HIGH")
    glow:EnableMouse(false)
    if glow.SetIgnoreParentAlpha then glow:SetIgnoreParentAlpha(true) end
    glow.shade = lightTexture("NodeAura", "BACKGROUND", "BLEND")
    glow.outer = lightTexture("NodeAura", "BACKGROUND")
    glow.ring = lightTexture("NodeHalo", "ARTWORK")
    glow.wave = lightTexture("NodeHalo", "ARTWORK")
    glow.core = lightTexture("NodeAura", "ARTWORK")
    glow.sparks = {}
    for index = 1, 6 do glow.sparks[index] = lightTexture("NodeSpark", "OVERLAY") end
    glow.icon = glow:CreateTexture(nil, "ARTWORK")
    glow.icon:SetSize(21, 21)
    glow.icon:SetPoint("CENTER", 0, 83)
    glow.icon:SetTexCoord(.07, .93, .07, .93)
    glow.name = font(glow, 13, 1, 1, 1)
    glow.name:SetPoint("BOTTOM", glow, "CENTER", 0, 56)
    glow.name:SetJustifyH("CENTER")
    glow.hint = font(glow, 10, .92, .94, .98)
    glow.hint:SetPoint("TOP", glow, "CENTER", 0, -62)
    glow.hint:SetJustifyH("CENTER")
    glow:SetScript("OnUpdate", function(self)
        if not self.color or not self.worldAnchor then return end
        local now = GetTime()
        local age = math.max(0, now - self.appeared)
        local arrive = math.min(1, age / .25)
        local breath = .5 + .5 * math.sin(now * (self.ready and 5 or 2.8))
        local strength = (self.ready and (.83 + .17 * breath) or .5) * arrive
        local r, g, b = self.color[1], self.color[2], self.color[3]
        local scale = self.ready and (1 + .08 * breath) or .90
        self.shade:SetSize(188 * scale, 168 * scale)
        self.shade:SetVertexColor(0, 0, 0, .32 * arrive)
        self.outer:SetSize(185 * scale, 160 * scale)
        self.outer:SetVertexColor(r, g, b, strength)
        self.ring:SetSize(171 * scale, 145 * scale)
        self.ring:SetVertexColor(r, g, b, strength * .85)
        self.core:SetSize(104 * scale, 98 * scale)
        self.core:SetVertexColor(.45 + r * .55, .45 + g * .55, .45 + b * .55, strength * .8)
        local wave = (age / (self.ready and 1.5 or 2.7)) % 1
        local waveSize = 106 + wave * 125
        self.wave:SetSize(waveSize, waveSize * .86)
        self.wave:SetVertexColor(r, g, b, (1 - wave) * strength * .65)
        for index, spark in ipairs(self.sparks) do
            local progress = (now * (self.ready and .58 or .34) + index / 6) % 1
            local angle = index * math.pi * 2 / 6 + now * .57
            local radius = 38 + progress * 36
            spark:ClearAllPoints()
            spark:SetPoint("CENTER", self, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius * .8 + progress * 14)
            spark:SetSize(16 + 12 * math.sin(progress * math.pi), 16 + 12 * math.sin(progress * math.pi))
            spark:SetVertexColor(.5 + .5 * r, .5 + .5 * g, .5 + .5 * b, strength * math.sin(progress * math.pi))
        end
    end)
    glow:Hide()
    prepareCursorIDs()
end

local function playReadySound()
    if not safe(PlaySoundFile, "Interface\\AddOns\\SimpleFarm\\Media\\Gather.ogg", "Master") then
        safe(PlaySound, SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE or 879, "Master")
    end
end
local function refreshTarget()
    local kind, ready, name, plate, guid = resolveTarget()
    -- Let SimpleHarvest handle each effect it already provides.
    local other = SimpleHarvestDB
    local shared = other and other[kind]
    local sound = db.sound and not (shared and other.sound)
    local highlight = db.glow and not (shared and other.glow)
    if not kind then
        if lastAlertAt and GetTime() - lastAlertAt > 1 then lastAlert = nil end
        glow:Hide()
        return
    end
    local alertKey = guid or (kind .. ":" .. name)
    if ready then
        if sound and alertKey ~= lastAlert then
            lastAlert = alertKey
            playReadySound()
        end
        lastAlertAt = GetTime()
    end
    if not highlight then
        glow:Hide()
        return
    end
    local color = palette[kind]
    local worldAnchor = plate and safe(plate.IsShown, plate) and plate or nil
    if glow.worldAnchor ~= worldAnchor or not glow:IsShown() or glow.color ~= color or glow.ready ~= ready then
        glow.appeared = GetTime()
    end
    if glow.worldAnchor ~= worldAnchor or not glow:IsShown() then
        glow:ClearAllPoints()
        if worldAnchor then
            -- The game's object nameplate is above the node. Lower the aura to
            -- the ground-level/plant model and inherit its moving world anchor.
            local attached = pcall(glow.SetParent, glow, worldAnchor)
            local level = safe(worldAnchor.GetFrameLevel, worldAnchor)
            if attached and type(level) == "number" then glow:SetFrameLevel(math.max(0, level - 1)) end
            if not attached then glow:SetParent(UIParent) end
            glow:SetPoint("CENTER", worldAnchor, "CENTER", 0, -43)
        else
            glow:SetParent(UIParent)
            glow:SetPoint("CENTER", UIParent, "CENTER", 0, 100)
        end
    end
    glow.worldAnchor, glow.color, glow.ready = worldAnchor, color, ready
    local layers = { glow.shade, glow.outer, glow.ring, glow.wave, glow.core }
    for _, layer in ipairs(layers) do layer:SetShown(worldAnchor ~= nil) end
    for _, spark in ipairs(glow.sparks) do spark:SetShown(worldAnchor ~= nil) end
    if worldAnchor then
        glow.icon:ClearAllPoints()
        glow.icon:SetPoint("CENTER", glow, "CENTER", 0, 83)
        glow.name:ClearAllPoints()
        glow.name:SetPoint("BOTTOM", glow, "CENTER", 0, 56)
        glow.hint:ClearAllPoints()
        glow.hint:SetPoint("TOP", glow, "CENTER", 0, -62)
    else
        glow.icon:ClearAllPoints()
        glow.icon:SetPoint("CENTER", glow, "CENTER", 0, 20)
        glow.name:ClearAllPoints()
        glow.name:SetPoint("TOP", glow, "CENTER", 0, 1)
        glow.hint:ClearAllPoints()
        glow.hint:SetPoint("TOP", glow, "CENTER", 0, -17)
    end
    glow.icon:SetTexture(color[5])
    glow.icon:SetAlpha(ready and 1 or .45)
    glow.name:SetText(name)
    glow.name:SetTextColor(color[1], color[2], color[3])
    glow.hint:SetText(ready and "Ready to harvest" or "Approach to harvest")
    glow:Show()
end

function ns.SetHarvestAlerts(options)
    db = options
    if not glow then
        if not db.glow and not db.sound then return end
        buildGlow()
        local timer = CreateFrame("Frame")
        local elapsed = 0
        timer:SetScript("OnUpdate", function(_, dt)
            if not db.glow and not db.sound then return end
            elapsed = elapsed + dt
            if elapsed >= .15 then
                elapsed = 0
                refreshTarget()
            end
        end)
        timer:RegisterEvent("NAME_PLATE_UNIT_ADDED")
        timer:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
        timer:SetScript("OnEvent", function(_, event, unit)
            if readable(unit) and type(unit) == "string" then
                nameplates[unit] = event == "NAME_PLATE_UNIT_ADDED" or nil
            end
        end)
    end
    if not db.glow then glow:Hide() end
    if not db.sound then lastAlert = nil end
end
