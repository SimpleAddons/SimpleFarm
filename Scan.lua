local _, ns = ...
local market = ns.Market
local AH = C_AuctionHouse
-- One outstanding search at a time. Ignore replies for unrelated items.
local frame = CreateFrame("Frame")
local open, queue, index, key, deadline, nextQuery, hits, update
local house
local controls = {}
local checked, missed, lastSecond, status

-- All three scan buttons control the same AH queue.
local function report(busy, message, percent)
    status = message
    for _, view in ipairs(controls) do
        view.button:SetText(busy and "Stop scan" or view.caption)
        view.status:SetText(message)
        view.bar:SetShown(percent ~= nil)
        if percent then view.bar:SetValue(percent) end
    end
end

function market.bindProgress(button, label, caption)
    local bar = CreateFrame("StatusBar", nil, button)
    bar:SetPoint("BOTTOMLEFT", 5, 2)
    bar:SetPoint("BOTTOMRIGHT", -5, 2)
    bar:SetHeight(3)
    bar:SetMinMaxValues(0, 100)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetStatusBarColor(1, .72, .12)
    bar:Hide()
    controls[#controls+1] = {button=button, status=label, caption=caption, bar=bar}
    if queue then report(true, status, math.floor(100*checked/#queue)) end
end

function market.scanning() return queue~=nil or house~=nil end

function market.scanStatus()
    return status
end

local function finish(message)
    local total = #queue
    local percent = math.floor(100*checked/total)
    local done = update
    queue, key, update = nil, nil, nil
    frame:SetScript("OnUpdate", nil)
    if not message then
        message = missed>0 and ("Missed %d/%d"):format(missed,total) or ("Priced %d/%d"):format(hits,total)
    end
    report(false, ("%d%%  %s"):format(percent,message), percent)
    done()
end

local function progress(t)
    local elapsed = math.max(0, math.floor(t - (deadline - 18)))
    if lastSecond == elapsed then return end
    lastSecond = elapsed
    local percent = math.floor(100*checked/#queue)
    local phase = key and "Waiting" or "Queued"
    report(true, ("%d%%  %d/%d  %s %ds"):format(percent, checked,#queue,phase,elapsed),percent)
end

local function advance(failed)
    if failed then missed = missed + 1 end
    key = nil
    index = index + 1
    if index > #queue then return finish() end
    local now = GetTime()
    deadline = now + 18
    lastSecond = nil
    progress(now)
end

local function tick()
    local t = GetTime()
    if t >= deadline then return advance(true) end
    progress(t)
    if key or t < nextQuery or InCombatLockdown() then return end
    nextQuery = t + .5
    if AH.IsThrottledMessageSystemReady and not AH.IsThrottledMessageSystemReady() then return end
    key = AH.MakeItemKey(queue[index])
    nextQuery = t + 3
    if not key or not pcall(AH.SendSearchQuery, key, {}, true) then return advance(true) end
    lastSecond = nil
    if queue then progress(t) end
end

-- The full-house request shares the client throttle with other addons.
-- Keep the previous snapshot readable until the entire replacement is ready.
local function stopHouse(reason)
    local callback=house.callback
    house=nil
    frame:SetScript("OnUpdate",nil)
    report(false,reason,reason:find("^100") and 100 or nil)
    callback()
end

local function plain(value)
    if not (issecretvalue and issecretvalue(value)) then return value end
end

local function readListing(i)
    local _,_,qty,_,_,_,_,_,_,buyout,_,_,_,seller,fullName,sold,id,_,auctionID=AH.GetReplicateItemInfo(i)
    qty,buyout,id=plain(qty),plain(buyout),plain(id)
    if not buyout or not qty then return false end
    if qty<=0 or buyout<=0 or plain(sold)==1 then return true end
    if house.owned[plain(auctionID)] or (house.player and
        (plain(seller)==house.player or plain(fullName)==house.full)) then return true end
    if not id or id<=0 then
        local link=AH.GetReplicateItemLink and plain(AH.GetReplicateItemLink(i))
        id=link and tonumber(link:match("item:(%d+)"))
    end
    if not id or id<=0 then return false end
    local entry=house.items[id]
    if not entry then
        entry={qty=0,levels={}}
        house.items[id]=entry
        house.ids[#house.ids+1]=id
    end
    local unit=math.max(1,math.floor(buyout/qty+.5))
    entry.qty=entry.qty+qty
    entry.levels[unit]=(entry.levels[unit] or 0)+qty
    return true
end

local function fullTick()
    local t=GetTime()
    if t>=house.deadline then return stopHouse("Scan timed out") end
    if not house.total then
        local sec=math.floor(t-house.start)
        if sec~=house.second then
            house.second=sec
            report(true,("0%%  Waiting %ds"):format(sec),0)
        end
        return
    end
    if house.read<house.total then
        if AH.GetNumReplicateItems()~=house.total then return stopHouse("Listings changed") end
        for i=house.read,math.min(house.read+349,house.total-1) do
            local ok,valid=pcall(readListing,i)
            if not ok or not valid then house.missed=house.missed+1 end
            house.read=i+1
        end
        local pct=math.floor(90*house.read/house.total)
        local msg=("%d%%  Reading AH"):format(pct)
        report(true,msg,pct)
        house.label:SetText(("%d%%   /   %d of %d listings read"):format(pct,house.read,house.total))
        return
    end
    local count=#house.ids
    if count==0 then return stopHouse("No usable buyouts") end
    for i=house.prepared+1,math.min(house.prepared+80,count) do
        local id=house.ids[i]
        local row=house.items[id]
        house.items[id]=market.summarize(row.levels,row.qty,house.at,house.missed>0)
        house.prepared=i
    end
    if house.prepared<count then
        local pct=90+math.floor(10*house.prepared/count)
        report(true,("%d%%  Pricing"):format(pct),pct)
        return
    end
    market.publishHouse(house.items,house.at,house.total,house.missed)
    stopHouse("100%  Scan complete")
end

function market.scanHouse(label,callback)
    if queue then return finish("Stopped") end
    if house then return stopHouse("Stopped") end
    if not open and not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then
        return report(false,"Open the Auction House")
    end
    if not AH or not AH.ReplicateItems or not AH.GetNumReplicateItems or not AH.GetReplicateItemInfo then
        return report(false,"Full scan unavailable")
    end
    if InCombatLockdown() then return report(false,"Scan after combat") end
    local remaining=market.cooldown()
    if remaining>0 then
        return report(false,("Cooldown %d:%02d"):format(math.floor(remaining/60),remaining%60))
    end
    local name,realm
    if UnitFullName then name,realm=UnitFullName("player") elseif UnitName then name=UnitName("player") end
    local start=GetTime()
    house={start=start,deadline=start+60,callback=callback,label=label,items={},ids={},owned={},
        player=name,full=name and (name.."-"..(realm or GetRealmName() or "")),read=0,prepared=0,missed=0}
    if AH.GetNumOwnedAuctions and AH.GetOwnedAuctionInfo then
        for i=1,AH.GetNumOwnedAuctions() do
            local row=AH.GetOwnedAuctionInfo(i)
            if row and plain(row.auctionID) then house.owned[row.auctionID]=true end
        end
    end
    frame:SetScript("OnUpdate",fullTick)
    report(true,"0%  Waiting for AH",0)
    local ok,sent=pcall(AH.ReplicateItems)
    if not ok or sent==false then return stopHouse("Scan request failed") end
    market.requested()
end

function market.scan(ids, callback)
    if house then return stopHouse("Stopped") end
    if queue then return finish("Stopped") end
    local function reject(reason)
        report(false, reason)
    end
    if not open and not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then
        return reject("Open the Auction House")
    end
    if not AH or not AH.SendSearchQuery or not AH.MakeItemKey then return reject("AH search unavailable") end
    if #ids == 0 then return reject("No items to scan") end
    queue, update, index, hits = ids, callback, 0, 0
    checked, missed = 0, 0
    nextQuery = math.max(nextQuery or 0, GetTime())
    advance()
    frame:SetScript("OnUpdate", tick)
end

frame:SetScript("OnEvent", function(_, event, value)
    if event == "AUCTION_HOUSE_SHOW" then open = true; return end
    if event == "AUCTION_HOUSE_CLOSED" or event == "PLAYER_REGEN_DISABLED" then
        if event == "AUCTION_HOUSE_CLOSED" then open = false end
        if house then stopHouse("Stopped") end
        if queue then finish("Stopped") end
        return
    end
    if event=="REPLICATE_ITEM_LIST_UPDATE" then
        if house and not house.total then
            local total=AH.GetNumReplicateItems()
            if not total or total<1 then return stopHouse("Empty response") end
            house.total,house.at,house.deadline=total,GetServerTime and GetServerTime() or time(),GetTime()+180
        end
        return
    end
    if not key then return end
    local commodity = event == "COMMODITY_SEARCH_RESULTS_UPDATED"
    if commodity then
        if value ~= key.itemID then return end
    elseif not value or value.itemID ~= key.itemID or (value.itemSuffix or 0) ~= (key.itemSuffix or 0)
        or (value.battlePetSpeciesID or 0) ~= (key.battlePetSpeciesID or 0)
        or ((key.itemLevel or 0) ~= 0 and value.itemLevel ~= key.itemLevel) then return end
    local result = market.record(key, commodity)
    if result == nil then return advance(true) end
    checked = checked + 1
    if result then hits = hits + 1 end
    advance()
end)
for _, event in ipairs({"REPLICATE_ITEM_LIST_UPDATE", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "PLAYER_REGEN_DISABLED",
    "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED"}) do
    if event~="REPLICATE_ITEM_LIST_UPDATE" or (AH and AH.ReplicateItems) then frame:RegisterEvent(event) end
end
