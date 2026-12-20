local _, G = ...
local api = C_LootHistory
local db, owner, realm
local active, native = {}, {}
local function known(v)
    if not (issecretvalue and issecretvalue(v)) then return v end
end

local function fullName(name)
    if not name or name == "" then return end
    if name:find("-",1,true) then return name:gsub("%s","") end
    return name.."-"..realm
end

local function location()
    local place, kind = GetInstanceInfo()
    if kind == "none" or not place or place == "" then place = GetRealZoneText() end
    return place or "Unknown zone"
end

local function newDrop(link, at)
    local d = {at=at, owner=owner, place=location(), link=link, players={}}
    db[#db+1] = d
    active[#active+1] = d
    return d
end

-- Keep persistent history out of the hot path. Never interpret expiry,
-- CANCEL_LOOT_ROLL or the current leader as a result.
local function prune(now)
    for i=#active,1,-1 do
        if active[i].at + 240 < now then table.remove(active,i) end
    end
end

local function itemID(link)
    return link and link:match("|Hitem:(%d+)")
end

local function selectDrop(link, field, at, event, place)
    local id = itemID(link)
    if not id then return end
    local best, score, copies = nil, nil, 0
    for _, d in ipairs(active) do
        if itemID(d.link) == id and math.abs(d.at-at) <= (event and 240 or 5) then
            copies = copies+1
            local ok = not d[field]
            local weight = d.link:match("|Hitem:([^|]+)") == link:match("|Hitem:([^|]+)") and 2 or 0
            if event then
                local p = d.players[event.name]
                local closed = d.winner or d.allPassed
                local same = event.history and d.chatID == event.history
                ok = not (event.history and d.chatID and not same)
                if same then weight = weight+8 end
                -- Prefer corroboration over filling a blank on a different copy.
                if d.hasRoster and p and (not event.choice or event.choice == p.choice) then
                    weight = weight+12
                end
                if closed then
                    ok = ok and (same or (d.closedAt and at-d.closedAt <= 2))
                        and (event.action == "win" and d.winner == event.name
                          or event.action == "all" and d.allPassed
                          or event.action == "number" or event.action == "choice")
                    weight = weight-1
                end
                if p then
                    if event.action == "choice" then weight = weight-4
                    elseif not event.choice or p.choice == event.choice then weight = weight+3 end
                    if event.action == "number" and p.roll then weight = weight-5 end
                end
            end
            if ok and (not score or weight > score) then best, score = d, weight end
        end
    end
    if not best then
        best = newDrop(link,at)
        if place then best.place = place end
    end
    return best, copies > 1
end

local function updatePlayer(d, name, choice, roll, authoritative)
    if not name then return end
    local p = d.players[name] or {}
    d.players[name] = p
    if choice and (authoritative or not p.choice) then p.choice = choice end
    if roll and roll > 0 and (authoritative or not p.roll) then p.roll = roll end
end

local function chat(text)
    local e = text and G.parse(text)
    if not e then return end
    e.name = fullName(e.name)
    local d, overlap = selectDrop(e.link, "chatID", time(), e)
    if not d then return end
    if d.hasRoster and (overlap or d.closedAt) then return end
    d.chatID = e.history or d.chatID
    updatePlayer(d, e.name, e.choice, e.roll)
    if not d.winner and not d.allPassed then
        if e.action == "win" then d.winner = e.name
        elseif e.action == "all" then d.allPassed = true end
        if d.winner or d.allPassed then d.closedAt = time() end
    end
    G.changed()
end

local states = Enum.EncounterLootDropRollState
local choices = states and {
    [states.NeedMainSpec]="Need", [states.NeedOffSpec]="Need",
    [states.Greed]="Greed", [states.Pass]="Pass", [states.Transmog]="Transmog",
} or {}

local function participant(d, p)
    if not p then return end
    local name = fullName(known(p.playerName))
    if known(p.isSelf) then name = fullName(UnitName("player")) end
    updatePlayer(d, name, choices[known(p.state)], known(p.roll), true)
    return name
end

local function snapshot(encounter, drop, boss, place)
    if not drop then return end
    local link, start, key = known(drop.itemHyperlink), known(drop.startTime), known(drop.lootListKey)
    if not itemID(link) or not start or not key then return end
    local stamp = table.concat({encounter,key,start,itemID(link)},":")
    local d = native[stamp]
    if not d then
        local age = math.max(0,api.GetLootHistoryTime()-start)
        -- Ignore expired encounters first encountered after zoning or login.
        if age > 240 then return true end
        local overlap
        d, overlap = selectDrop(link,"stamp",time()-math.floor(age),nil,place)
        -- A rollID is not a lootListKey. Anonymous chat about identical
        -- drops must not contaminate either authoritative roster.
        if overlap then
            d.players, d.chatID, d.winner, d.closedAt, d.allPassed = {}, nil, nil, nil, nil
        end
        d.link, d.stamp = link, stamp
        native[stamp] = d
    end
    d.boss = boss or d.boss
    local roster = known(drop.rollInfos) or {}
    if #roster > 0 then d.hasRoster = true end
    local winner
    for _, person in ipairs(roster) do
        local name = participant(d,person)
        if known(person.isWinner) then winner = name end
    end
    winner = participant(d,known(drop.winner)) or winner
    if winner or known(drop.allPassed) then
        d.winner, d.allPassed = winner, not winner or nil
        d.closedAt = d.closedAt or time()
    end
    G.changed()
    return true
end

local function scan(encounter, key, _, place)
    local info = api.GetInfoForEncounter(encounter)
    local boss = info and known(info.encounterName)
    if key then
        return snapshot(encounter,api.GetSortedInfoForDrop(encounter,key),boss,place)
    end
    local drops = api.GetSortedDropsForEncounter(encounter) or {}
    local ready = #drops > 0
    for _, drop in ipairs(drops) do
        if not snapshot(encounter,drop,boss,place) then ready = false end
    end
    return ready
end

local function start(id, _, at, place)
    for _, d in ipairs(active) do
        if d.rollID == id and not d.closedAt then return true end
    end
    local link = known(GetLootRollItemLink(id))
    if not itemID(link) then return end
    local d = selectDrop(link,"rollID",at,nil,place)
    d.rollID = id
    G.changed()
    return true
end

-- Cold item links can outlive one frame. Do not replay a stale callback
-- after a history clear, or poll indefinitely when the roll has gone away.
local delays = {.25,.5,1,2,4}
local function capture(read, id, key, at, place, attempt)
    if read(id,key,at,place) or not delays[attempt] then return end
    local generation = native
    C_Timer.After(delays[attempt],function()
        if generation == native then capture(read,id,key,at,place,attempt+1) end
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent",function(self,event,a,b)
    if event == "PLAYER_LOGIN" then
        NeedForGreedDB = NeedForGreedDB or {}
        db = NeedForGreedDB
        owner, realm = UnitGUID("player"), GetNormalizedRealmName()
        G.prepareChat()
        -- Restore recent matching keys after /reload, but never let a
        -- different character's open roll consume this character's events.
        local cutoff = time()-240
        for _, d in ipairs(db) do
            if d.owner == owner and d.at >= cutoff then
                active[#active+1] = d
                if d.stamp then native[d.stamp] = d end
            end
        end
        self:RegisterEvent("START_LOOT_ROLL")
        self:RegisterEvent("CHAT_MSG_LOOT")
        if api and states and api.GetSortedInfoForDrop and api.GetSortedDropsForEncounter
            and api.GetInfoForEncounter and api.GetLootHistoryTime then
            self:RegisterEvent("LOOT_HISTORY_UPDATE_DROP")
            self:RegisterEvent("LOOT_HISTORY_UPDATE_ENCOUNTER")
            self:RegisterEvent("LOOT_HISTORY_CLEAR_HISTORY")
        end
        G.login(db,realm)
        return
    end
    prune(time())
    if event == "CHAT_MSG_LOOT" then chat(known(a))
    elseif event == "START_LOOT_ROLL" then capture(start,a,nil,time(),location(),1)
    elseif event == "LOOT_HISTORY_CLEAR_HISTORY" then native = {}
    else
        local key = event == "LOOT_HISTORY_UPDATE_DROP" and b or nil
        capture(scan,a,key,time(),location(),1)
    end
end)
