local _, G = ...
local api = C_LootHistory
local db, owner, realm, dungeon
local classes = {}
local active, native, observed = {}, {}, {}
local waiting,requests = {},{}

function G.permission(name,guid,pendingOnly)
    local open=false
    for d in pairs(waiting) do
        if not d.closedAt and not d.winner and not d.allPassed and time()-d.at<=240 then
            open=true
            local p=d.players[name]
            if not p or not p.choice and not p.roll and (not p.guid or p.guid==guid) then
                d.asked=d.asked or {}
                d.asked[name]=guid
            end
        end
    end
    if not open and not pendingOnly then requests[name]={guid=guid,at=time(),visit=G.currentVisit} end
end

local function known(v)
    if not (issecretvalue and issecretvalue(v)) then return v end
end

-- The group count includes self. Being in a raid group outdoors is
-- different from being inside a raid instance.
function G.autoContext()
    local kind=known(select(2,GetInstanceInfo()))
    local count=known(GetNumGroupMembers())
    return (kind=="party" or kind=="raid") and type(count)=="number" and count>=4
end

-- Only trust continuous, observed eligibility. Loot history can backfill
-- old rolls, and item links may become available after the group changes.
local window
local function rollContext()
    local visit=G.currentVisit
    if not visit or not G.autoContext() then
        window=nil
        return {visit=visit}
    end
    if not window or window.visit~=visit then
        window={visit=visit,since=api and api.GetLootHistoryTime and known(api.GetLootHistoryTime())}
    end
    return window
end

local function updateEligibility()
    rollContext()
    local changed
    for d in pairs(waiting) do
        if d.autoEligible and (not window or d.visit~=G.currentVisit) then
            d.autoEligible=false
            changed=true
        end
    end
    if changed then G.changed() end
end

local function fullName(name)
    if not name or name == "" then return end
    local character,home = name:match("^([^-]+)%-(.*)$")
    if home then return character.."-"..home:gsub("%s","") end
    return name.."-"..realm
end

-- The native loot roster can report a short self name and chat the
-- first name plus surname. Never fold arbitrary players by first name.
local me, aliases
local function foldSelf(d)
    if d.owner~=owner then return end
    local mine=d.players[me]
    for name,p in pairs(d.players) do
        if aliases[name] and name~=me and not p.foreign and (not mine or
            ((not mine.choice or not p.choice or mine.choice==p.choice) and
            (not mine.roll or not p.roll or mine.roll==p.roll) and
            (not mine.class or not p.class or mine.class==p.class))) then
            d.selfAliases=d.selfAliases or {}
            d.selfAliases[name]=p
            mine=mine or {}
            mine.class,mine.choice,mine.roll=mine.class or p.class,mine.choice or p.choice,mine.roll or p.roll
            d.players[me],d.players[name]=mine,nil
            if d.winner==name then d.winner=me end
        end
    end
end

local function identifySelf()
    local short=UnitName("player")
    me,aliases=fullName(short),{}
    local prefs=NeedForGreedPrefs
    if prefs and prefs.selfOwner==owner and prefs.selfAlias then aliases[prefs.selfAlias]=true end
    local evidence={}
    local prefix=short.." "
    local class=select(2,UnitClass("player"))
    -- Require repeated matches across distinct drops for old data without
    -- GUIDs. A single tied score must never merge two characters.
    for _,d in ipairs(NeedForGreedDB) do
        local mine=d.owner==owner and d.players[me]
        if d.owner==owner and d.selfAliases then
            for name in pairs(d.selfAliases) do aliases[name]=true end
        end
        if mine and mine.roll and mine.class==class then
            for name,p in pairs(d.players) do
                if not p.class and not p.foreign and name:sub(1,#prefix)==prefix and name:match("%-(.*)$")==realm
                    and p.choice==mine.choice and p.roll==mine.roll then
                    if evidence[name] and evidence[name]~=mine.roll then aliases[name]=true end
                    evidence[name]=mine.roll
                end
            end
        end
    end
    -- Only identity evidence from this account, never a peer's alt list.
    NeedForGreedCharacters=NeedForGreedCharacters or {}
    local own=NeedForGreedCharacters
    own[me]=owner
    for name in pairs(aliases) do own[name]=owner end
    for _,v in pairs(NeedForGreedVisits) do
        if v.name and v.owner then own[v.name]=v.owner end
    end
    if next(aliases) then
        for _,d in ipairs(NeedForGreedDB) do foldSelf(d) end
    end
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

local function newDrop(link, at, visit, context)
    local d = {at=at, visit=visit or false, owner=owner, place=location(), link=link, players={}}
    d.autoEligible=context~=nil and context==window and visit==G.currentVisit and G.autoContext()
    if at>=time()-30 then
        d.partyToken=G.partyToken()
        for name,a in pairs(requests) do
            if a.visit==G.currentVisit and time()-a.at<=60 then
                d.asked=d.asked or {}
                d.asked[name]=a.guid
            end
            requests[name]=nil
        end
    end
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

local function selectDrop(link, field, at, event, place, key, result, visit, context)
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
        best = newDrop(link,at,visit,context)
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
    if choice and (authoritative or not p.choice) and choice~=p.choice then
        p.choice,p.choiceAt,p.excused=choice,time(),nil
    end
    if roll and roll > 0 and (authoritative or not p.roll) then p.roll = roll end
end

-- Only live events hold the drawer open. Never count old unfinished ledger
-- rows, and don't reopen a manually dismissed roll for each new vote.
local function notify(d,resolved)
    local event
    if not resolved and d.autoEligible and (d.visit~=G.currentVisit or not G.autoContext()) then
        d.autoEligible=false
    end
    G.watchRoll(d)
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
    if d.winner or d.allPassed then G.queueSharing() end
end

local function chat(text)
    local e = text and G.parse(text)
    if not e then return end
    e.name = fullName(e.name)
    if aliases[e.name] then e.name=me end
    -- A chat vote alone does not tell us when the roll began.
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
    local name=fullName(known(p.playerName))
    local guid=known(p.playerGUID)
    if known(p.isSelf) or (guid and guid==owner) then
        if name and name~=me then
            aliases[name]=true
            NeedForGreedCharacters[name]=owner
            NeedForGreedPrefs.selfAlias,NeedForGreedPrefs.selfOwner=name,owner
        end
        return me
    end
    if not guid and aliases[name] then return me end
    return name
end

local function participant(d, p)
    if not p then return end
    local name = participantName(p)
    updatePlayer(d, name, choices[known(p.state)], known(p.roll), true, known(p.playerClass))
    if name and known(p.playerGUID) then
        d.players[name].guid=p.playerGUID
        if name~=me then d.players[name].foreign=true end
    end
end

local function snapshot(encounter, drop, boss, place, context)
    local visit=context.visit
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
        -- Compare native milliseconds, not the rounded ledger timestamp.
        local verified=context.since and start>=context.since and context
        d, overlap = selectDrop(link,"stamp",at,nil,place,tostring(key),winner or known(drop.allPassed),visit,verified)
        if not verified and not d.closedAt then d.autoEligible=false end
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
        -- The roster may have identified the winner as self after the
        -- independent winner field was decoded.
        if winner and aliases[winner] and not d.players[winner] then winner=me end
        d.winner, d.allPassed = winner, not winner or nil
        d.closedAt = d.closedAt or time()
    end
    foldSelf(d)
    notify(d,resolved)
    return true
end

local function scan(encounter, key, _, place, context)
    local info = api.GetInfoForEncounter(encounter)
    local boss = info and known(info.encounterName)
    if key then
        return snapshot(encounter,api.GetSortedInfoForDrop(encounter,key),boss,place,context)
    end
    local drops = api.GetSortedDropsForEncounter(encounter) or {}
    local ready = #drops > 0
    for _, drop in ipairs(drops) do
        if not snapshot(encounter,drop,boss,place,context) then ready = false end
    end
    return ready
end

local function start(id, _, at, place, context)
    local link = known(GetLootRollItemLink(id))
    if not itemID(link) then return end
    for _, d in ipairs(active) do
        if d.rollID==id and sameItem(d.link,link) and (not d.closedAt or at-d.closedAt<=30) then
            return true
        end
    end
    local d = selectDrop(link,"rollID",at,nil,place,nil,nil,context.visit,context)
    d.rollID = id
    notify(d,d.closedAt or d.winner or d.allPassed)
    return true
end

-- Cold item links can outlive one frame. Do not replay a stale callback
-- after a history clear, or poll indefinitely when the roll has gone away.
local delays = {.25,.5,1,2,4}
local function capture(read, id, key, at, place, attempt, context)
    if read(id,key,at,place,context) or not delays[attempt] then return end
    local generation = native
    C_Timer.After(delays[attempt],function()
        if generation == native then capture(read,id,key,at,place,attempt+1,context) end
    end)
end

-- DungeonJournal 3.0.14 exposes RunLog.Current/Runs. Never hook its
-- functions, mutate its data, or assume a later release kept this shape.
-- Its finalKill can mean *all* required encounters; prefer the marked boss.
local resumedVisit
local function readTiming(v)
    local api = ForeverDungeonJournal_NS.RunLog
    local run = api.Current()
    if not run and v.logID and type(api.Runs)=="function" then
        for _,r in ipairs(api.Runs()) do
            if r.id==v.logID and r.created==v.logCreated then run=r; break end
        end
    end
    if type(run)~="table" or run.test or type(run.map)~="number" or run.map~=v.map
        or type(run.created)~="number" or run.created<=0 or type(run.id)~="number"
        or run.id<=0 or run.id~=run.id or run.id==math.huge or type(run.kills)~="table" then return end
    local skew = GetServerTime and time()-GetServerTime() or 0
    local first = run.startedAt or run.firstTrash or run.firstKill
    local same = v.logID==run.id and v.logCreated==run.created
    -- A fresh local visit can start later than an active journal on /reload.
    -- FDJ records lastSeen as the UI leaves the world. Only the live, recently
    -- saved run can supply a missing origin; never move the loot boundary.
    local resumed = v==resumedVisit and not v.logID and not v.left and not v.completed
        and not run.completed and not run.closed and not run.outside and not run.endedAt
        and type(run.lastSeen)=="number" and type(first)=="number" and run.lastSeen>=first
        and run.lastSeen<=time()-skew+2 and time()-skew-run.lastSeen<=90
    local boundary = v.serverStarted
    if not same and v.logID and dungeon and dungeon.back and v==NeedForGreedVisits[G.currentVisit] then
        boundary = dungeon.back.serverAt
    end
    if run.created~=run.created or run.created+skew>time()+2 or type(first)~="number"
        or first~=first or first<=0 or first<run.created-2 or first+skew>time()+2
        or (not same and not resumed and (type(boundary)~="number" or boundary~=boundary
            or boundary<=0 or boundary+skew>time()+2 or run.created<boundary or first<boundary)) then return end
    local last
    for i=#run.kills,1,-1 do
        local k=run.kills[i]
        if (k.f==1 or k.f==true) and k.b and not k.r and not k.p then last=k.t; break end
    end
    if not last and run.completed==true then last=run.finalKill end
    if last and (type(last)~="number" or last<first or last~=last or last+skew>time()+2) then return end
    return run.id,run.created,first+skew,last and last+skew,first,first~=run.firstKill
end

local function splitReturn(v)
    local back = dungeon.back
    if not back then return end
    local before = dungeon.visit
    v.left = back.left
    local id = #NeedForGreedVisits+1
    NeedForGreedVisits[id] = {owner=owner,name=v.name,place=v.place,started=back.at,serverStarted=back.serverAt,map=v.map,difficulty=v.difficulty}
    dungeon.first,dungeon.started,dungeon.visit,dungeon.back = back.first,back.at,id,nil
    G.currentVisit = id
    for i=dungeon.first,#NeedForGreedDB do
        local d = NeedForGreedDB[i]
        if d.visit==before and d.owner==owner and d.at>=back.at then d.visit=id end
    end
    G.changed()
    return NeedForGreedVisits[id]
end

local function syncTiming(v)
    if not v or v.owner~=owner or not ForeverDungeonJournal_NS or v.finalKill then return end
    local ok,id,created,first,last,serverFirst,customStart = pcall(readTiming,v)
    if not ok then G.timingFailed=true; return end
    if not id then return end
    if v.logID and (v.logID~=id or v.logCreated~=created) then
        if not dungeon or not dungeon.back or type(dungeon.back.serverAt)~="number"
            or serverFirst<dungeon.back.serverAt or v~=NeedForGreedVisits[G.currentVisit] then return end
        v = splitReturn(v)
    end
    v.journalStart=customStart or nil
    if v.logID==id and v.logCreated==created and v.firstKill==first and v.finalKill==last then return end
    v.logID,v.logCreated,v.firstKill,v.finalKill = id,created,first,last
    if last then G.endChecks() end
    G.changed()
end

local pendingSync
local function afterJournal()
    if not ForeverDungeonJournal_NS or pendingSync or not G.currentVisit then return end
    local v=NeedForGreedVisits[G.currentVisit]
    pendingSync=true
    -- Let other addons receive the same event first, including late XP.
    C_Timer.After(.45,function()
        pendingSync=nil
        if v==NeedForGreedVisits[G.currentVisit] then syncTiming(v) end
    end)
end

local function onBoss(id)
    local v=NeedForGreedVisits[G.currentVisit]
    if not v or not id or id<=0 then return end
    v.bosses=v.bosses or {}
    if dungeon.back and v.bosses[id] and v.bosses[id]<dungeon.back.at then
        v=splitReturn(v)
        v.bosses={}
    end
    v.bosses[id]=time()
    afterJournal()
end

local function resetMessage(text)
    local saved = NeedForGreedPrefs.dungeon
    if dungeon or not saved or type(text)~="string" or type(INSTANCE_RESET_SUCCESS)~="string" then return end
    -- Only a successful localized message, never a button press or failure.
    local fmt = INSTANCE_RESET_SUCCESS:gsub("%%1%$s","%%s")
    if fmt:find("%s",1,true) and text==fmt:gsub("%%s",(saved.place:gsub("%%","%%%%"))) then
        NeedForGreedPrefs.dungeon=nil
    end
end

-- GetInstanceInfo identifies the map, not a particular visit. Keep the
-- first raw ledger index per character across /reload and corpse runs.
local function enterWorld(reload)
    local place, kind, difficulty, _, _, _, _, map = GetInstanceInfo()
    local prefs = NeedForGreedPrefs
    local previous = prefs.dungeon and NeedForGreedVisits[prefs.dungeon.visit]
    if dungeon then syncTiming(previous) end
    dungeon, G.currentVisit, resumedVisit = nil, nil, nil
    if (kind=="party" or kind=="raid") and place and place~="" then
        dungeon = prefs.dungeon
        local newDungeon
        if previous and previous.left and not previous.ghostAt and
            (previous.completed or previous.finalKill or time()-previous.left>30*60) then dungeon=nil end
        -- Forever can report nil or 0 while loading the instance. Learn a
        -- positive difficulty without splitting a run, and never forget it.
        local prior = dungeon and dungeon.difficulty
        if not dungeon or dungeon.place~=place or dungeon.map~=map
            or prior and prior>0 and difficulty and difficulty>0 and prior~=difficulty then
            dungeon = {place=place,map=map,difficulty=difficulty,first=#NeedForGreedDB+1,started=time()}
            prefs.dungeon = dungeon
            newDungeon = true
        end
        local visits = NeedForGreedVisits
        local record = visits[dungeon.visit]
        if not record or record.owner~=owner or record.started~=dungeon.started or record.place~=place then
            dungeon.visit = #visits+1
            visits[dungeon.visit] = {owner=owner, name=fullName(UnitName("player")),place=place,
                started=dungeon.started, serverStarted=newDungeon and (GetServerTime and GetServerTime() or time()) or nil,
                map=map, difficulty=difficulty}
            -- Upgrade the one pre-visit run with a known first index.
            for i=dungeon.first,#NeedForGreedDB do
                local d = NeedForGreedDB[i]
                if d.visit==nil and d.place==place and d.owner==owner and d.at>=dungeon.started then
                    d.visit = dungeon.visit
                end
            end
        end
        local activeVisit=visits[dungeon.visit]
        if difficulty and difficulty>0 then
            dungeon.difficulty,activeVisit.difficulty=difficulty,difficulty
        end
        -- Before server boundaries were recorded, returns had only a
        -- local timestamp. Convert it once, retaining the old loot index.
        local back=dungeon.back
        if back and not back.serverAt and type(back.at)=="number" then
            back.serverAt=back.at+(GetServerTime and GetServerTime()-time() or 0)
        end
        if activeVisit.left and not activeVisit.ghostAt and not dungeon.back then
            dungeon.back = {at=time(),serverAt=GetServerTime and GetServerTime() or time(),
                left=activeVisit.left,first=#NeedForGreedDB+1}
        end
        activeVisit.left, activeVisit.ghostAt = nil,nil
        G.currentVisit = dungeon.visit
        if reload then resumedVisit=activeVisit end
        afterJournal()
    elseif previous and previous.owner==owner then
        if UnitIsGhost("player") then previous.ghostAt = previous.ghostAt or time()
        else previous.left=previous.left or time() end
    else
        prefs.dungeon=nil
    end
    if previous and previous.owner==owner and (not prefs.dungeon or NeedForGreedVisits[prefs.dungeon.visit]~=previous) then
        previous.left = previous.left or time()
    end
    if reload then
        local here = location()
        for _,d in ipairs(active) do
            if d.place==here and not (d.winner or d.allPassed or d.closedAt) then
                waiting[d] = true
            end
        end
    end
    if previous and previous.left and not previous.completed and not previous.finalKill then
        local left=previous.left
        C_Timer.After(math.max(1,left+1801-time()),function()
            if previous.left==left and time()-left>1800 then
                G.verdicts=nil
                G.queueSharing()
            end
        end)
    end
    window=nil
    updateEligibility()
    G.endChecks()
    G.changed(reload and next(waiting) and "pending")
end

function G.dungeonNeeds(me)
    local wins, attempts = 0, 0
    if not dungeon then return wins, attempts end
    local first=G.visitSpan(dungeon.visit)
    local start=first==dungeon.visit and dungeon.first or 1
    for i=start,#NeedForGreedDB do
        local d = NeedForGreedDB[i]
        local p = d.players[me]
        local here=d.at>=dungeon.started and (d.visit==nil or d.visit==dungeon.visit)
            or type(d.visit)=="number" and d.visit>=first and d.visit<dungeon.visit
        if here and d.owner==owner and d.place==dungeon.place
            and d.winner and p and p.choice=="Need" then
            attempts = attempts+1
            if d.winner==me then wins = wins+1 end
        end
    end
    return wins, attempts, dungeon.place
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent",function(self,event,a,b,_,__,success)
    if event == "PLAYER_LOGIN" then
        NeedForGreedDB = NeedForGreedDB or {}
        NeedForGreedVisits = NeedForGreedVisits or {}
        owner, realm = UnitGUID("player"), GetNormalizedRealmName()
        identifySelf()
        G.startRoster(owner)
        db = journal(NeedForGreedDB)
        G.prepareChat()
        -- Restore recent matching keys after /reload, but never let a
        -- different character's open roll consume this character's events.
        local cutoff = time()-240
        for _, d in ipairs(db) do
            for name,p in pairs(d.players) do
                if p.class then classes[name] = p.class end
            end
            if d.owner == owner and d.at >= cutoff then
                -- A reload leaves a gap in our observation of the group.
                if not d.closedAt and not d.winner and not d.allPassed then d.autoEligible=false end
                active[#active+1] = d
                if d.stamp then native[d.stamp] = d end
            end
        end
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("GROUP_ROSTER_UPDATE")
        self:RegisterEvent("START_LOOT_ROLL")
        if C_EventUtils and C_EventUtils.IsEventValid and C_EventUtils.IsEventValid("LFG_COMPLETION_REWARD") then
            self:RegisterEvent("LFG_COMPLETION_REWARD")
        end
        self:RegisterEvent("CHAT_MSG_LOOT")
        for _,key in ipairs({"CHAT_MSG_SYSTEM","PARTY_KILL","UNIT_DIED","BOSS_KILL","ENCOUNTER_END","CHAT_MSG_COMBAT_XP_GAIN"}) do
            pcall(self.RegisterEvent,self,key)
        end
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
    elseif event=="GROUP_ROSTER_UPDATE" then updateEligibility()
    elseif event=="CHAT_MSG_SYSTEM" then resetMessage(known(a))
    elseif event=="PARTY_KILL" or event=="UNIT_DIED" or event=="CHAT_MSG_COMBAT_XP_GAIN" then afterJournal()
    elseif event=="BOSS_KILL" or event=="ENCOUNTER_END" then
        if event=="BOSS_KILL" or known(success)==1 or known(success)==true then onBoss(tonumber(known(a))) end
    elseif event == "LFG_COMPLETION_REWARD" then
        local v = NeedForGreedVisits[G.currentVisit]
        if v and not v.completed then v.completed=time(); G.endChecks(); G.changed(); G.queueSharing() end
    elseif event == "CHAT_MSG_LOOT" then chat(known(a))
    elseif event == "START_LOOT_ROLL" then capture(start,a,nil,time(),location(),1,rollContext())
    elseif event == "LOOT_HISTORY_CLEAR_HISTORY" then
        -- Invalidate outstanding retries but retain identities for replays.
        native = {}
        for _,d in ipairs(active) do
            if d.stamp then native[d.stamp] = d end
        end
    else
        local key = event == "LOOT_HISTORY_UPDATE_DROP" and b or nil
        capture(scan,a,key,time(),location(),1,rollContext())
    end
end)
