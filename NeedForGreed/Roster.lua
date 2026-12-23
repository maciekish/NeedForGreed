local _,G=...
local scan,owner
local live={}
-- Static maximum proficiencies, not current skills or preferred armor.
-- Unknown classes and subclasses must never be treated as restricted.
local armor={WARRIOR=4,PALADIN=4,HUNTER=3,SHAMAN=3,ROGUE=2,DRUID=2,PRIEST=1,MAGE=1,WARLOCK=1}
local weapons={
    WARRIOR={0,1,2,3,4,5,6,7,8,10,13,15,16,18},PALADIN={0,1,4,5,6,7,8},
    HUNTER={0,1,2,3,6,7,8,10,13,15,16,18},ROGUE={0,2,3,4,7,13,15,16,18},
    PRIEST={4,10,15,19},SHAMAN={0,1,4,5,10,13,15},MAGE={7,10,15,19},
    WARLOCK={7,10,15,19},DRUID={4,5,6,10,13,15},
}
local knownWeapons={}
for _,list in pairs(weapons) do for _,id in ipairs(list) do knownWeapons[id]=true end end
local function plain(v)
    if not (issecretvalue and issecretvalue(v)) then return v end
end
function G.weaponAllowed(class,sub)
    if not weapons[class] or not knownWeapons[sub] then return nil end
    for _,id in ipairs(weapons[class]) do if id==sub then return true end end
    return false
end
local function incompatible(class,category,sub,loc)
    if not armor[class] or not loc or loc=="" or not sub then return false end
    if category==4 then
        if sub==6 then return class~="PALADIN" and class~="WARRIOR" and class~="SHAMAN" end
        return sub>=1 and sub<=4 and sub>armor[class]
    end
    if category==2 then return G.weaponAllowed(class,sub)==false end
    return false
end

-- Presentation only: a missing comparison, an off-spec recommendation or
-- an unmet level requirement is not evidence that the player cannot equip.
local function requirement(text,template)
    local prefix=template and template:match("^(.-)%%s$")
    if prefix and prefix~="" and text:sub(1,#prefix)==prefix then
        return text:sub(#prefix+1):gsub("，",","):gsub("、",",")
    end
end

-- Reuse the last tooltip for every participant, including 40-player raids.
-- Never cache an unavailable tooltip, or persist a localized restriction.
local lastLink,lastAt,lastLocks
local function locks(link)
    if lastLink==link and lastAt==time() then return lastLocks end
    local tip=C_TooltipInfo and C_TooltipInfo.GetHyperlink(link)
    if not tip or not tip.lines or #tip.lines==0 then return end
    local info={}
    local kind=Enum and Enum.TooltipDataUsageRequirementType
    local types=Enum and Enum.TooltipDataLineType
    for _,line in ipairs(tip.lines) do
        if types and types.NestedBlock and line.type==types.NestedBlock then break end
        if not line.leftText and TooltipUtil and TooltipUtil.SurfaceArgs then TooltipUtil.SurfaceArgs(line) end
        local text=plain(line.leftText)
        if type(text)=="string" then
            text=text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
            info.classes=info.classes or requirement(text,ITEM_CLASSES_ALLOWED)
            info.races=info.races or requirement(text,ITEM_RACES_ALLOWED)
            if types and kind and kind.Specialization and line.type==types.UsageRequirement
                and line.requirementType==kind.Specialization then
                info.specs=requirement(text,ITEM_REQ_SPECIALIZATION)
            end
        end
    end
    lastLink,lastAt,lastLocks=link,time(),info
    return info
end

local function excludes(list,known,key)
    local allowed={}
    for label in (list..","):gmatch("%s*(.-)%s*,") do
        local id=known[label]
        if not id then return false end
        allowed[id]=true
    end
    -- Faction-wide lists sometimes omit the corresponding Skyborne.
    if key==95 and allowed[1] and allowed[3] and allowed[4] and allowed[7] then return false end
    if key==96 and allowed[2] and allowed[5] and allowed[6] and allowed[8] then return false end
    return not allowed[key]
end

local function specLocked(list,p)
    -- Forever exposes one class specialization containing three talent tabs.
    -- Compare only if both the recorded and required tabs are recognizable.
    for i=1,GetNumClasses() do
        local _,class,id=GetClassInfo(i)
        if class==p.class then
            local spec=C_SpecializationInfo.GetSpecializationInfo(1,false,false,nil,nil,nil,id)
            local tree=spec and C_ClassTalents.GetTraitTreeForSpec(spec)
            local groups=tree and C_Traits.GetGroupDisplayInfoByTreeID(tree)
            if not groups or #groups~=3 then return false end
            local known={}
            for _,g in ipairs(groups) do known[g.displayName]=g.displayName end
            return known[p.spec] and excludes(list,known,p.spec)
        end
    end
end

local function blocked(link,p)
    local lookup=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not lookup then return end
    local _,_,_,loc,_,category,sub=lookup(link)
    if not plain(loc) or loc=="" then return end
    if incompatible(p.class,plain(category),plain(sub),loc) then return true end
    if loc=="INVTYPE_RELIC" and plain(category)==4 and armor[p.class] and G.relicOwners[plain(sub)] then
        return G.relicOwners[sub]~=p.class
    end
    if loc=="INVTYPE_WEAPONOFFHAND" and plain(category)==2 and armor[p.class]
        and p.class~="HUNTER" and p.class~="ROGUE" and p.class~="WARRIOR" then return true end
    local info=locks(link)
    if not info then return end
    if info.classes and armor[p.class] then
        local known={}
        for _,names in pairs({LOCALIZED_CLASS_NAMES_MALE,LOCALIZED_CLASS_NAMES_FEMALE}) do
            for class,name in pairs(names) do known[name]=class end
        end
        if excludes(info.classes,known,p.class) then return true end
    end
    if info.races and p.raceID and C_CreatureInfo and C_CreatureInfo.GetRaceInfo then
        local known={}
        for _,id in ipairs({1,2,3,4,5,6,7,8,95,96}) do
            local race=C_CreatureInfo.GetRaceInfo(id)
            if race and race.raceName then known[race.raceName]=id end
        end
        local own=C_CreatureInfo.GetRaceInfo(p.raceID)
        if own and known[own.raceName]==p.raceID and excludes(info.races,known,p.raceID) then return true end
    end
    return info.specs and p.specVerified and p.spec and specLocked(info.specs,p)
end

function G.cannotEquip(link,p)
    if p.restricted then return true end
    local ok,result=pcall(blocked,link,p)
    return ok and result==true
end

local function restrictions(d)
    local lookup=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not lookup then return end
    local _,_,_,loc,_,category,sub=lookup(d.link)
    local denied={}
    d.restricted=nil
    for _,p in pairs(d.players) do
        local class=p.class
        if p.choice=="Need" and armor[class] and denied[class]==nil then
            denied[class]=incompatible(class,plain(category),plain(sub),plain(loc)) or
                (plain(loc) and loc~="" and G.classLocked(d.link,class))
        end
        p.restricted=p.choice=="Need" and denied[class] or nil
        p.restrictedAt=p.restricted and (p.restrictedAt or time()) or nil
        if p.restricted then d.restricted=true; p.gain=nil end
    end
end
local function members()
    if scan then
        local ok,group=pcall(scan.members)
        if ok and type(group)=="table" then return group end
        G.inspectFailed=true
    end
    return {}
end

local roles={WARRIOR={[3]="TANK"},PALADIN={"HEALER","TANK"},PRIEST={"HEALER","HEALER"},
    SHAMAN={[3]="HEALER"},DRUID={[3]="HEALER"}}
local function roleOf(member,c)
    if member.role then return member.role end
    if not c or not c.tree or c.class=="DRUID" and c.tree==2 then return end
    return (roles[c.class] and roles[c.class][c.tree]) or "DAMAGER"
end

-- Roll-time facts are small and immutable once the drop settles. Never
-- attach an entire equipment set or an unconfirmed voter to saved history.
local function match(d,name,group)
    local p=d.players[name]
    if p and p.guid then
        for _,m in pairs(group) do if m.guid==p.guid then return m end end
        return
    end
    return group[name]
end

-- Keep at most five roll summaries on this character. No player names,
-- GUIDs, item links or chat are saved here or sent through sharing.
local function startTrace(d,group)
    local log=NeedForGreedPrefs.bisLog or {}
    NeedForGreedPrefs.bisLog=log
    local lines={}
    log[#log+1]={at=d.at,id=d.link:match("item:(%d+)"),lines=lines}
    if #log>5 then table.remove(log,1) end
    for _,m in pairs(group) do
        m.trace,m.line=lines,#lines+1
        lines[m.line]="no snapshot"
    end
end

local function trace(m,c,reason)
    local detail=m.guid==owner and "You " or ""
    detail=detail..(m.class or "?")
    if c then detail=detail.." "..(c.talents or (c.tree and "tree "..c.tree or "no tree")) end
    m.trace[m.line]=detail..": "..(G.percent(m) or reason or "no comparison")
end

function G.bisReport()
    local api=ForeverLevelingBiS_API
    local version=type(api)=="table" and type(api.version)=="number" and api.version
    local log=NeedForGreedPrefs.bisLog
    local entry=log and log[#log]
    local status=entry and ("#"..(entry.id or "?").."  "..date("%H:%M:%S",entry.at)) or "no rolls recorded"
    DEFAULT_CHAT_FRAME:AddMessage("NFG BiS · "..(version and "API "..version or "unavailable").." · "
        ..(scan and status or "inspection unavailable"))
    if entry then
        for _,line in ipairs(entry.lines) do DEFAULT_CHAT_FRAME:AddMessage(line) end
    end
end

local function validGain(n)
    return type(n)=="number" and n==n and math.abs(n)<100000
end

-- Bows and crossbows share arrows. A gun requires bullets. Keep a
-- missing or protected item read distinct from a known non-ammo item.
local ammo={[2]="arrows",[18]="arrows",[3]="bullets"}
local function ammunition(link)
    local lookup=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not lookup or not plain(link) or type(link)~="string" then return end
    local ok,_,_,_,loc,_,kind,sub=pcall(lookup,link)
    if not ok or not plain(loc) or loc=="" then return end
    if loc~="INVTYPE_RANGED" and loc~="INVTYPE_RANGEDRIGHT" then return false end
    if not plain(kind) or not plain(sub) then return end
    return kind==2 and ammo[sub] or false
end

local function ammoSwap(link,gear)
    local wanted=ammunition(link)
    if not wanted then return wanted end
    local current=ammunition(gear and gear[18])
    return current and current~=wanted
end

local function recentSwap(d,class,c)
    return type(c)=="table" and type(c.at)=="number" and c.at>=d.at-60 and c.at<=time()
        and (class or c.class)=="HUNTER" and (not c.class or c.class=="HUNTER") and ammoSwap(d.link,c.gear)
end

local function record(d,name,m)
    local ok,c=pcall(scan.get,m.guid)
    if not ok then G.inspectFailed=true; trace(m,nil,"inspect API error"); return end
    local p=d.players[name] or m
    p.guid=p.guid or m.guid
    p.class=p.class or m.class
    p.role=m.role or p.role
    if not m.raceID and m.unit and m.guid and UnitRace and plain(UnitGUID(m.unit))==m.guid then
        local read,_,_,id=pcall(UnitRace,m.unit)
        if read and plain(id) and type(id)=="number" and id>0 then m.raceID=id end
    end
    p.raceID=p.raceID or m.raceID
    if type(c)~="table" or type(c.at)~="number" or c.class and p.class and c.class~=p.class then
        trace(m,nil,"no snapshot")
        return
    end
    p.role=roleOf(m,c)
    -- A days-old primary tree can estimate a score, not prove a spec lock.
    p.spec=c.spec
    p.specVerified=c.spec and c.at>=d.at-60 and c.at<=time() or nil
    if m.seen~=c.at then
        m.seen,m.gain,m.twoHandEstimate=c.at,nil,nil
        -- Remember a recent roll-time swap even if the Hunter changes
        -- weapons before the winner check. Never save an equipment link.
        if d.autoEligible and recentSwap(d,p.class,c) then
            m.ammoSwap=m.guid
        end
        if G.estimate then
            local ok,n,loading,reason,approx=pcall(G.estimate,d.link,c,m.guid==owner)
            if ok and validGain(n) then
                m.gain,m.twoHandEstimate=n,approx
            elseif ok and loading and (m.attempt or 0)<3 then
                m.attempt=(m.attempt or 0)+1
                C_Timer.After(m.attempt,function()
                    if live[d] and not d.closedAt then
                        m.seen=nil
                        record(d,name,m)
                        G.changed()
                    end
                end)
            end
            if G.cannotEquip(d.link,p) then
                m.gain,m.twoHandEstimate=nil,nil
                reason=reason and "cannot equip: "..reason or "cannot equip"
            end
            trace(m,c,not ok and "estimate error" or reason or loading and "item data pending")
        end
    end
    p.gain,p.rebuilt,p.ammoSwap=m.gain,nil,m.ammoSwap
    p.twoHandEstimate=m.twoHandEstimate
end

local function refresh(d,group)
    for name,m in pairs(group) do
        if not d.players[name] then record(d,name,m) end
    end
    for name in pairs(d.players) do
        local m=match(d,name,group)
        if m then record(d,name,m) end
    end
end

-- Only a successful, post-deadline inspection is evidence. If a plausible
-- slot was unreadable, or we can't identify the variant, leave it unknown.
function G.possibleSlots(link)
    local lookup=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not lookup then return end
    local ok,_,_,_,loc=pcall(lookup,link)
    if ok then return G.equipmentSlots[plain(loc)] end
end

-- Prioritize stale gear once per character across overlapping rolls.
-- SwicUI owns range checks, combat pauses, retries and the shared cooldown.
-- Use separate tokens so closing a roll never cancels a winner check.
local priority={}
local function cancelPriority(guid)
    local token=priority[guid]
    if token then
        priority[guid]=nil
        pcall(scan.cancel,token)
    end
end

local function release(d)
    live[d]=nil
    for guid,token in pairs(priority) do
        token[d]=nil
        if not next(token) then cancelPriority(guid) end
    end
end

local function reserve(guid,token,due)
    if pcall(scan.request,token,guid,due) then priority[guid]=token
    else G.inspectFailed=true end
end

local function prioritize(d,group)
    local now=time()
    for _,m in pairs(group) do
        local guid=m.guid
        if guid and guid~=owner then
            local token=priority[guid]
            if token then token[d]=true
            else reserve(guid,{[d]=true},now) end
        end
    end
    -- An abandoned roll may never receive a result or another update.
    C_Timer.After(241-(now-d.at),function() if live[d] then release(d) end end)
end

local watches={}
local function stop(d)
    if d.check and scan then pcall(scan.cancel,d.check) end
    watches[d],d.check=nil,nil
end
local function finished(d)
    if not d.autoEligible or not G.autoContext() then return true end
    local v=d.visit and NeedForGreedVisits[d.visit]
    local visit=NeedForGreedPrefs and NeedForGreedPrefs.dungeon
    return v and (v.completed or v.finalKill or not visit or visit.visit~=d.visit)
end
local function trim(group)
    local present={}
    for _,m in pairs(group) do present[m.guid]=true end
    for guid in pairs(priority) do if not present[guid] then cancelPriority(guid) end end
    for d in pairs(watches) do
        if not present[d.check.guid] or finished(d) then d.checkEnded=true; stop(d) end
    end
end
function G.endChecks()
    G.queueSharing()
    for d in pairs(watches) do if finished(d) then stop(d) end end
end

local function monitor(d,group)
    local p=d.winner and d.players[d.winner]
    if d.checkWinner and (d.checkWinner~=d.winner or not p or p.choice~="Need"
        or p.guid and d.check and p.guid~=d.check.guid) then
        stop(d)
        d.checkWinner,d.equipped,d.unequipped=nil,nil,nil
    end
    if not p or p.choice~="Need" or p.restricted or d.equipped or d.checkEnded or finished(d) then stop(d); return end
    if p.ammoSwap and p.ammoSwap==p.guid then stop(d); return end
    if not d.check then
        local m=match(d,d.winner,group or members())
        if not m or not d.closedAt or not G.possibleSlots(d.link) then return end
        -- A corrected winner may arrive after the roster was frozen.
        p.guid,p.class=m.guid,p.class or m.class
        if not group and (not p.class or p.class=="HUNTER") then
            local ok,c=pcall(scan.get,m.guid)
            if ok and recentSwap(d,p.class,c) then p.ammoSwap=m.guid; return end
        end
        d.checkWinner=d.winner
        d.check={guid=m.guid,due=d.closedAt+45}
    end
    watches[d]=true
    if not pcall(scan.request,d.check,d.check.guid,d.check.due) then G.inspectFailed=true end
end
local function suffix(link)
    return tonumber(link:match("item:%d+:[^:|]*:[^:|]*:[^:|]*:[^:|]*:[^:|]*:([%-0-9]+)")) or 0
end
local function equipped(link,gear)
    local id=link:match("item:(%d+)")
    local slotsToCheck=G.possibleSlots(link)
    if not id or not slotsToCheck then return end
    local uncertain=false
    for _,slot in ipairs(slotsToCheck) do
        local worn=gear[slot]
        local other=worn and worn:match("item:(%d+)")
        if not other then uncertain=true
        elseif other==id then
            local a,b=suffix(link),suffix(worn)
            if a==b then return true end
            if a==0 or b==0 then uncertain=true end
        end
    end
    if not uncertain then return false end
end
local function confirm(guid,sent,gear,class)
    local changed
    for d in pairs(watches) do
        local check=d.check
        local p=d.players[d.winner]
        if not p or d.winner~=d.checkWinner or finished(d) then stop(d)
        elseif check.guid==guid then
            -- An inspection for another roll can prove the ammo change
            -- early. Only a post-deadline read can prove a failure.
            local swap=false
            if not d.unequipped and (p.class or class)=="HUNTER" and sent>=d.at-60 then
                swap=ammoSwap(d.link,gear)
            end
            if swap then
                p.guid,p.ammoSwap=guid,guid
                stop(d)
            elseif sent>=check.due then
                local worn=equipped(d.link,gear)
                if worn then
                    d.unequipped,d.equipped=nil,time()
                    stop(d)
                    changed=true
                else
                    -- Unknown ammunition needs another read, not a warning.
                    if worn==false and swap==false and not d.unequipped then
                        d.unequipped=time()
                        G.checkNeed(d,d.winner,p)
                        changed=true
                    end
                    check.due=sent+60
                    pcall(scan.request,check,check.guid,check.due)
                end
            end
        end
    end
    if changed then G.changed() end
end

local function watch(d)
    for old in pairs(live) do if time()-old.at>240 then release(old) end end
    local group=live[d]
    local first=not group
    if first and scan and not d.frozen and d.owner==owner and time()-d.at<12 and GetNumGroupMembers()>0 then
        group=members()
        live[d]=group
        startTrace(d,group)
    end
    if group then
        refresh(d,group)
        if first and not (d.winner or d.allPassed or d.closedAt) then prioritize(d,group) end
    end
    if d.autoEligible then restrictions(d) end
    if d.winner or d.allPassed then
        if group then release(d); d.frozen=true end
        -- A later native snapshot may supply (or correct) the winning
        -- choice. Reuse the original deadline without re-scoring the drop.
        if scan and (group or d.checkWinner or d.frozen and d.closedAt and time()-d.closedAt<240) then
            monitor(d,group)
        end
    end
end

function G.watchRoll(d)
    if not pcall(watch,d) then G.inspectFailed=true end
    for name,p in pairs(d.players) do G.checkNeed(d,name,p) end
end

-- Historical rolls have no equipment links. Only use a GUID-matched
-- snapshot, never the current party, and mark the result as reconstructed.
local function recover(d,name,p)
    if p.gain~=nil or G.cannotEquip(d.link,p) then return end
    local guid=p.guid
    if not guid and d.owner==owner and not p.foreign and NeedForGreedCharacters[name]==owner then
        guid=owner
    end
    if not guid then return end
    local ok,c=pcall(scan.get,guid)
    if not ok or type(c)~="table" or type(c.at)~="number" or (p.class and p.class~=c.class)
        or (p.spec and c.spec~=p.spec) then return end
    local n,loading,_,approx=G.estimate(d.link,c,guid==owner,true)
    if validGain(n) then
        p.gain,p.rebuilt,p.twoHandEstimate=n,true,approx
        return true
    end
    return false,loading
end

-- Tooltips can refresh every second. Coalesce cold-item retries across
-- readers and avoid repeating unsupported comparisons on each repaint.
local nextTry=setmetatable({},{__mode="k"})
local function backfill(d,attempt)
    if not scan or not ForeverLevelingBiS_API or live[d] or not (d.winner or d.allPassed) then return end
    if (attempt or 0)==0 and (nextTry[d] or 0)>time() then return end
    local changed,pending
    for name,p in pairs(d.players) do
        local filled,loading=recover(d,name,p)
        changed,pending=changed or filled,pending or loading
    end
    nextTry[d]=time()+15
    if pending and (attempt or 0)<3 then
        local retry=(attempt or 0)+1
        C_Timer.After(retry,function() backfill(d,retry) end)
    end
    if changed and attempt then G.changed() end
end

function G.tooltipRoster(d)
    local group=live[d]
    if not group then backfill(d) end
    if not group or time()-d.at>240 then return d end
    local players,seen={},{}
    for name,p in pairs(d.players) do
        players[name]=p
        local m=match(d,name,group)
        if m then seen[m]=true end
    end
    for name,m in pairs(group) do
        if not players[name] and not seen[m] then players[name]=m end
    end
    return {players=players}
end

local function update(guid)
    local changed
    for d,group in pairs(live) do
        if time()-d.at>240 then release(d)
        else
            for _,m in pairs(group) do
                if m.guid==guid then
                    refresh(d,group)
                    changed=true
                    break
                end
            end
        end
    end
    if changed then G.changed() end
end

local function inspected(guid,record)
    if type(record)~="table" or type(record.gear)~="table" or type(record.checked)~="number" then return end
    update(guid)
    -- SwicUI consumes a reservation on success. Reuse its token if a
    -- roll is still open when the next refresh becomes due.
    if priority[guid] then reserve(guid,priority[guid],record.checked+60) end
    confirm(guid,record.checked,record.gear,record.class)
end

function G.startRoster(guid)
    owner=guid
    local api=SwicUI.inspect
    if type(api)~="table" or type(api.get)~="function" or type(api.members)~="function"
        or type(api.request)~="function" or type(api.cancel)~="function"
        or not pcall(api.subscribe,inspected) then
        G.inspectFailed=true
        return
    end
    scan=api
    -- Warm the ten drawer entries one at a time. Older history is lazy:
    -- don't load thousands of items from the server at every login.
    local i=#NeedForGreedDB
    local stopAt=math.max(0,i-10)
    local function warm()
        if i<=stopAt or not ForeverLevelingBiS_API or InCombatLockdown() then return end
        local d=NeedForGreedDB[i]
        if d then backfill(d,0) end
        i=i-1
        if i>stopAt then C_Timer.After(.3,warm) end
    end
    if i>0 then C_Timer.After(1,warm) end
    for _,d in ipairs(NeedForGreedDB) do
        if d.owner==owner and d.check then pcall(monitor,d,{}) end
    end
    local f=CreateFrame("Frame")
    f:RegisterEvent("GROUP_ROSTER_UPDATE")
    f:SetScript("OnEvent",function()
        if next(watches) or next(priority) then trim(members()) end
    end)
end
