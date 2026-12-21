local _, G = ...
local api = C_LootHistory
local db, owner, realm, dungeon
local classes = {}
local active, native, observed = {}, {}, {}
local waiting = {}
local function known(v)
    if not (issecretvalue and issecretvalue(v)) then return v end
end

local function fullName(name)
    if not name or name == "" then return end
    local character,home = name:match("^([^-]+)%-(.*)$")
    if home then return character.."-"..home:gsub("%s","") end
    return name.."-"..realm
end

-- Older journals have no class. Reuse a class observed for this exact
-- name and realm, or look up a current party/raid member without guessing.
function G.classOf(name)
    if classes[name] then return classes[name] end
    local prefix = IsInRaid() and "raid" or "party"
    for i=1,GetNumGroupMembers() do
        local unit = prefix..i
        local who,home = UnitName(unit)
        who,home = known(who),known(home)
        if who and fullName(home and home~="" and who.."-"..home or who)==name then
            local class = known(select(2,UnitClass(unit)))
            if class and RAID_CLASS_COLORS[class] then classes[name] = class end
            return classes[name]
        end
    end
end

local function location()
    local place, kind = GetInstanceInfo()
    if kind == "none" or not place or place == "" then place = GetRealZoneText() end
    return place or "Unknown zone"
end

local function newDrop(link, at, visit)
    local d = {at=at, visit=visit or false, owner=owner, place=location(), link=link, players={}}
    db[#db+1] = d
    if db ~= NeedForGreedDB then NeedForGreedDB[#NeedForGreedDB+1] = d end
    active[#active+1] = d
    return d
end

-- Keep persistent history out of the hot path. Never interpret expiry,
-- CANCEL_LOOT_ROLL or the current leader as a result.
local function prune(now)
    for i=#active,1,-1 do
        if active[i].at + 240 < now then
            observed[active[i]], waiting[active[i]] = nil, nil
            table.remove(active,i)
        end
    end
end

local function itemID(link)
    return link and link:match("|Hitem:(%d+)")
end

-- The same item link can have different viewer levels or color codes.
-- Compare random suffix and unique ID where both sources supply them.
local function variant(link)
    local suffix,uid = link:match("|Hitem:%d+:[^:|]*:[^:|]*:[^:|]*:[^:|]*:[^:|]*:([%-0-9]*):([%-0-9]*)")
    return tonumber(suffix) or 0,tonumber(uid) or 0
end

local function sameItem(a,b)
    if itemID(a) ~= itemID(b) then return false end
    local x,id = variant(a)
    local y,other = variant(b)
    return (x==0 or y==0 or x==y) and (id==0 or other==0 or id==other)
end

-- The ID in a lootHistory chat link is the native lootListKey, not
-- START_LOOT_ROLL's rollID. Older saves store it inside the stamp.
local function historyKey(d)
    return d.stamp and d.stamp:match("^[^:]+:([^:]+):") or d.chatID
end

-- Affected saves contain an unfinished roll/chat row and a complete
-- history row. Only hide a redundant subset, never delete raw records.
local function fragment(open,done)
    if open.stamp or open.winner or open.allPassed or not open.chatID then return false end
    if not done.stamp or not (done.winner or done.allPassed) then return false end
    if done.chatID and done.chatID~=open.chatID then return false end
    if not open.owner or open.owner~=done.owner or open.place~=done.place then return false end
    if open.visit~=done.visit then return false end
    if math.abs(open.at-done.at)>240 or not sameItem(open.link,done.link) then return false end
    if open.rollID and done.rollID and open.rollID~=done.rollID then return false end
    for name,p in pairs(open.players) do
        local q = done.players[name]
        if not q or (p.choice and p.choice~=q.choice) or (p.roll and p.roll~=q.roll) then return false end
    end
    return true
end

local function journal(saved)
    local byKey, hidden = {}, {}
    for _,d in ipairs(saved) do
        local key = historyKey(d)
        if key then
            local group = byKey[key] or {}
            byKey[key] = group
            group[#group+1] = d
        end
    end
    for _,group in pairs(byKey) do
        -- Leave ambiguous or reused IDs alone.
        if #group==2 then
            local a,b = group[1],group[2]
            if a.stamp then a,b = b,a end
            if fragment(a,b) then hidden[a] = true end
        end
    end
    if not next(hidden) then return saved end
    local list = {}
    for _,d in ipairs(saved) do
        if not hidden[d] then list[#list+1] = d end
    end
    return list
end

local function corroborates(d,e,p)
    if e.action=="win" then return d.winner==e.name end
    if e.action=="all" then return d.allPassed end
    return d.hasRoster and p and p.choice==e.choice and (not e.roll or e.roll==p.roll)
end

local function selectDrop(link, field, at, event, place, key, result, visit)
    if not itemID(link) then return end
    local best, score, copies = nil, nil, 0
    for _, d in ipairs(active) do
        local other = historyKey(d)
        local same = key and key==other
        -- A cached native result can precede START in the same frame.
        local initial = field=="rollID" and observed[d]==at and d.place==place
        if (event or d.visit==nil or d.visit==(visit or false))
            and (same or not key or not other) and sameItem(d.link,link)
            and (same or initial or math.abs(d.at-at)<=(event and 240 or 5)) then
            if same and (event or not d[field]) then return d,false end
            copies = copies+1
            local ok = not d[field]
            local weight = d.link:match("|Hitem:([^|]+)") == link:match("|Hitem:([^|]+)") and 2 or 0
            if event then
                local p = d.players[event.name]
                local closed = d.winner or d.allPassed
                ok = true
                -- Prefer corroboration over filling a blank on a different copy.
                if d.hasRoster and p and (not event.choice or event.choice == p.choice) then
                    weight = weight+12
                end
                if closed then
                    local elapsed = d.closedAt and at-d.closedAt or math.huge
                    local confirmed = elapsed<=30 and corroborates(d,event,p)
                    ok = (elapsed<=2 or confirmed)
                        and (event.action == "win" and d.winner == event.name
                          or event.action == "all" and d.allPassed
                          or event.action == "number" or event.action == "choice")
                    -- A fresh choice belongs to an open copy. A late
                    -- winner should not close a second, still empty roll.
                    weight = weight + (confirmed and event.action~="choice" and 16 or -16)
                elseif event.action=="win" and p and p.choice and p.choice~="Pass" then
                    weight = weight+32
                end
                if p then
                    if event.action == "choice" then weight = weight-4
                    elseif not event.choice or p.choice == event.choice then weight = weight+3 end
                    if event.action == "number" and p.roll then weight = weight-5 end
                end
            elseif field=="stamp" and (d.winner or d.allPassed) then
                -- Reconcile the same chat result first. Otherwise prefer
                -- an open copy over replacing a different confirmed winner.
                weight = weight + ((d.winner or d.allPassed)==result and 8 or -8)
            end
            if ok and (not score or weight > score) then best, score = d, weight end
        end
    end
    if not best then
        best = newDrop(link,at,visit)
        if place then best.place = place end
    end
    return best, copies > 1
end

local function updatePlayer(d, name, choice, roll, authoritative, class)
    if not name then return end
    local p = d.players[name] or {}
    d.players[name] = p
    if class and RAID_CLASS_COLORS[class] then
        p.class, classes[name] = class, class
    end
    if choice and (authoritative or not p.choice) then p.choice = choice end
    if roll and roll > 0 and (authoritative or not p.roll) then p.roll = roll end
end

-- Only live events hold the drawer open. Never count old unfinished ledger
-- rows, and don't reopen a manually dismissed roll for each new vote.
local function notify(d,resolved)
    local event
    if not resolved then
        if d.winner or d.allPassed then
            waiting[d] = nil
            event = next(waiting) and "pending" or "finished"
        elseif not waiting[d] then
            waiting[d] = true
            event = "pending"
        end
    end
    G.changed(event)
end

local function chat(text)
    local e = text and G.parse(text)
    if not e then return end
    e.name = fullName(e.name)
    local d, overlap = selectDrop(e.link, "chatID", time(), e, nil, e.history, nil, G.currentVisit)
    if not d then return end
    if d.hasRoster and (overlap or d.winner or d.allPassed) then return end
    d.chatID = e.history or d.chatID
    updatePlayer(d, e.name, e.choice, e.roll, false, e.name and G.classOf(e.name))
    local resolved = d.closedAt or d.winner or d.allPassed
    if not d.winner and not d.allPassed then
        if e.action == "win" then d.winner = e.name
        elseif e.action == "all" then d.allPassed = true end
        if d.winner or d.allPassed then d.closedAt = d.closedAt or time() end
    end
    notify(d,resolved)
end

local states = Enum.EncounterLootDropRollState
local choices = states and {
    [states.NeedMainSpec]="Need", [states.NeedOffSpec]="Need",
    [states.Greed]="Greed", [states.Pass]="Pass", [states.Transmog]="Transmog",
} or {}

local function participantName(p)
    if not p then return end
    if known(p.isSelf) then return fullName(UnitName("player")) end
    return fullName(known(p.playerName))
end

local function participant(d, p)
    if not p then return end
    local name = participantName(p)
    updatePlayer(d, name, choices[known(p.state)], known(p.roll), true, known(p.playerClass))
end

local function snapshot(encounter, drop, boss, place, visit)
    if not drop then return end
    local link, start, key = known(drop.itemHyperlink), known(drop.startTime), known(drop.lootListKey)
    if not itemID(link) or not start or not key then return end
    local stamp = table.concat({encounter,key,start,itemID(link)},":")
    local roster, won = known(drop.rollInfos) or {}, known(drop.winner)
    local winner = participantName(won)
    if not winner then
        for _,person in ipairs(roster) do
            if known(person.isWinner) then winner = participantName(person) end
        end
    end
    local d, overlap = native[stamp]
    if not d then
        -- Both history timestamps are milliseconds; time() is seconds.
        local age = math.max(0,api.GetLootHistoryTime()-start)/1000
        -- Ignore expired encounters first encountered after zoning or login.
        if age > 240 then return true end
        local at = time()-math.floor(age)
        -- Late snapshots can arrive on the far side of a loading screen.
        -- Match the actual entry/exit interval, not the delivery zone.
        if not visit or NeedForGreedVisits[visit].started>at then
            local beforeEntry = visit~=nil
            visit = nil
            for i=#NeedForGreedVisits,1,-1 do
                local v = NeedForGreedVisits[i]
                if v.owner==owner and v.started<=at then
                    local outside = v.left or v.ghostAt
                    if outside and outside>=at then visit,place = i,v.place end
                    break
                end
            end
            if not visit and beforeEntry then place = "Unknown zone" end
        end
        d, overlap = selectDrop(link,"stamp",at,nil,place,tostring(key),winner or known(drop.allPassed),visit)
        if not d.rollID then observed[d] = time() end
        d.link, d.stamp = link, stamp
        native[stamp] = d
    end
    local resolved = d.closedAt or d.winner or d.allPassed
    if overlap then
        -- A rollID is not a lootListKey. Rebuild ambiguous chat data from
        -- the roster, but keep closedAt even while the snapshot is partial:
        -- the final roster must not announce the same result twice.
        d.players, d.chatID, d.winner, d.allPassed = {}, nil, nil, nil
    end
    d.boss = boss or d.boss
    if #roster > 0 then d.hasRoster = true end
    for _, person in ipairs(roster) do participant(d,person) end
    participant(d,won)
    if winner or known(drop.allPassed) then
        d.winner, d.allPassed = winner, not winner or nil
        d.closedAt = d.closedAt or time()
    end
    notify(d,resolved)
    return true
end

local function scan(encounter, key, _, place, visit)
    local info = api.GetInfoForEncounter(encounter)
    local boss = info and known(info.encounterName)
    if key then
        return snapshot(encounter,api.GetSortedInfoForDrop(encounter,key),boss,place,visit)
    end
    local drops = api.GetSortedDropsForEncounter(encounter) or {}
    local ready = #drops > 0
    for _, drop in ipairs(drops) do
        if not snapshot(encounter,drop,boss,place,visit) then ready = false end
    end
    return ready
end

local function start(id, _, at, place, visit)
    local link = known(GetLootRollItemLink(id))
    if not itemID(link) then return end
    for _, d in ipairs(active) do
        if d.rollID==id and sameItem(d.link,link) and (not d.closedAt or at-d.closedAt<=30) then
            return true
        end
    end
    local d = selectDrop(link,"rollID",at,nil,place,nil,nil,visit)
    d.rollID = id
    notify(d,d.closedAt or d.winner or d.allPassed)
    return true
end

-- Cold item links can outlive one frame. Do not replay a stale callback
-- after a history clear, or poll indefinitely when the roll has gone away.
local delays = {.25,.5,1,2,4}
local function capture(read, id, key, at, place, attempt, visit)
    if read(id,key,at,place,visit) or not delays[attempt] then return end
    local generation = native
    C_Timer.After(delays[attempt],function()
        if generation == native then capture(read,id,key,at,place,attempt+1,visit) end
    end)
end

-- GetInstanceInfo identifies the map, not a particular visit. Keep the
-- first raw ledger index per character across /reload and corpse runs.
local function enterWorld(reload)
    local place, kind, difficulty, _, _, _, _, map = GetInstanceInfo()
    local prefs = NeedForGreedPrefs
    local previous = prefs.dungeon and NeedForGreedVisits[prefs.dungeon.visit]
    dungeon, G.currentVisit = nil, nil
    if kind=="party" and place and place~="" then
        dungeon = prefs.dungeon
        if not dungeon or dungeon.place~=place or dungeon.map~=map or dungeon.difficulty~=difficulty then
            dungeon = {place=place,map=map,difficulty=difficulty,first=#NeedForGreedDB+1,started=time()}
            prefs.dungeon = dungeon
        end
        local visits = NeedForGreedVisits
        local record = visits[dungeon.visit]
        if not record or record.owner~=owner or record.started~=dungeon.started or record.place~=place then
            dungeon.visit = #visits+1
            visits[dungeon.visit] = {owner=owner, name=fullName(UnitName("player")),place=place,
                started=dungeon.started, map=map, difficulty=difficulty}
            -- Upgrade the one pre-visit run with a known first index.
            for i=dungeon.first,#NeedForGreedDB do
                local d = NeedForGreedDB[i]
                if d.visit==nil and d.place==place and d.owner==owner and d.at>=dungeon.started then
                    d.visit = dungeon.visit
                end
            end
        end
        visits[dungeon.visit].ghostAt = nil
        G.currentVisit = dungeon.visit
    elseif not UnitIsGhost("player") then
        prefs.dungeon = nil
    elseif previous and previous.owner==owner then
        previous.ghostAt = previous.ghostAt or time()
    end
    if previous and previous.owner==owner and (not prefs.dungeon or NeedForGreedVisits[prefs.dungeon.visit]~=previous) then
        previous.left = time()
    end
    if reload then
        local here = location()
        for _,d in ipairs(active) do
            if d.place==here and not (d.winner or d.allPassed or d.closedAt) then
                waiting[d] = true
            end
        end
    end
    G.changed(reload and next(waiting) and "pending")
end

function G.dungeonNeeds(me)
    local wins, attempts = 0, 0
    if not dungeon then return wins, attempts end
    for i=dungeon.first,#NeedForGreedDB do
        local d = NeedForGreedDB[i]
        local p = d.players[me]
        if d.owner==owner and d.place==dungeon.place and d.at>=dungeon.started and (d.visit==nil or d.visit==dungeon.visit)
            and d.winner and p and p.choice=="Need" then
            attempts = attempts+1
            if d.winner==me then wins = wins+1 end
        end
    end
    return wins, attempts, dungeon.place
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent",function(self,event,a,b)
    if event == "PLAYER_LOGIN" then
        NeedForGreedDB = NeedForGreedDB or {}
        NeedForGreedVisits = NeedForGreedVisits or {}
        db = journal(NeedForGreedDB)
        owner, realm = UnitGUID("player"), GetNormalizedRealmName()
        G.prepareChat()
        -- Restore recent matching keys after /reload, but never let a
        -- different character's open roll consume this character's events.
        local cutoff = time()-240
        for _, d in ipairs(db) do
            for name,p in pairs(d.players) do
                if p.class then classes[name] = p.class end
            end
            if d.owner == owner and d.at >= cutoff then
                active[#active+1] = d
                if d.stamp then native[d.stamp] = d end
            end
        end
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("START_LOOT_ROLL")
        if C_EventUtils and C_EventUtils.IsEventValid and C_EventUtils.IsEventValid("LFG_COMPLETION_REWARD") then
            self:RegisterEvent("LFG_COMPLETION_REWARD")
        end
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
    if event == "PLAYER_ENTERING_WORLD" then enterWorld(b)
    elseif event == "LFG_COMPLETION_REWARD" then
        local v = NeedForGreedVisits[G.currentVisit]
        if v and not v.completed then v.completed=time(); G.changed() end
    elseif event == "CHAT_MSG_LOOT" then chat(known(a))
    elseif event == "START_LOOT_ROLL" then capture(start,a,nil,time(),location(),1,G.currentVisit)
    elseif event == "LOOT_HISTORY_CLEAR_HISTORY" then
        -- Invalidate outstanding retries but retain identities for replays.
        native = {}
        for _,d in ipairs(active) do
            if d.stamp then native[d.stamp] = d end
        end
    else
        local key = event == "LOOT_HISTORY_UPDATE_DROP" and b or nil
        capture(scan,a,key,time(),location(),1,G.currentVisit)
    end
end)
