local _,G=...
local L=G.L

-- Only the loot keys are populated by the verdict engine. Conduct
-- reports have no automatic source and never change individual rolls.
G.conduct={"manners","pulling","quitting"}
G.reasonNames={ninja="Prior ninja-loot flag",needy="Frequent Need rolls",
    manners="Bad manners",pulling="Butt pulling",quitting="Rage quitting"}

-- Full character names only. The exception affects automatic warnings
-- and the self-action guard, not roll history or manual reports.
local testCharacters={
    ["Zgonislaw Pudlowski"]=true,["Major Flockup"]=true,["Ninna Kitten"]=true,
    ["Reina Stormi"]=true,["Gleli Lightoath"]=true,["Glelo Lightoath"]=true,
}
function G.testCharacter(name)
    return testCharacters[name:match("^([^-]+)%-") or name]
end

-- The account ledger is permanent. Derive the index from the reconciled
-- drops, not the seven-day gear cache or a second, stale blacklist.
local function index()
    if G.needRuns then return G.needRuns end
    local runs={}
    for _,drop in ipairs(G.history) do
        if drop.visit then
            local run=runs[drop.visit] or {}
            runs[drop.visit]=run
            run[#run+1]=drop
        end
    end
    G.needRuns=runs
    return runs
end

local function stats(run)
    if run.stats then return run.stats end
    run.stats={}
    local ordered=G.visitDrops(run,run[1].visit)
    -- Keep excluded drops in sequence to break streaks, but never
    -- include them in a player's evidence or majority denominator.
    local total=0
    for _,d in ipairs(ordered) do if d.autoEligible then total=total+1 end end
    local group=ordered[1].partyToken
    for i=#ordered,1,-1 do
        local d=ordered[i]
        if d.partyToken~=group then group=nil end
        for who,p in pairs(d.players) do
            if d.autoEligible and p.choice and not G.testCharacter(who) then
                local s=run.stats[who] or {count=0,total=total,results=0,red=0}
                run.stats[who]=s
                if p.guid and s.guid and p.guid~=s.guid then s.ambiguous=true end
                s.guid=s.guid or p.guid
                s.results=s.results+1
                s.trigger=math.max(s.trigger or 0,p.choiceAt or d.at,p.restrictedAt or 0,
                    d.winner==who and tonumber(d.unequipped) or 0)
                if p.choice=="Need" then s.count=s.count+1 end
                if p.choice=="Need" and not p.excused then
                    s.eligible=(s.eligible or 0)+1
                    s.last=d.at
                    s[d]=(s[ordered[i+1]] or 0)+1
                    if s[d]>=3 then s.streak=d.at end
                    if p.restricted or d.winner==who and d.unequipped then
                        s.red=s.red+1
                        s.finding=d.at
                    end
                end
            end
        end
    end
    run.partyToken=group
    return run.stats
end

local function majority(s)
    return s.results>=6 and 2*(s.eligible or 0)>s.total
end

function G.frequency(d,name)
    if not d.autoEligible or not d.visit then return end
    local run=index()[d.visit]
    local s=run and stats(run)[name]
    if s and not s.ambiguous and s[d] and (s[d]>=3 or majority(s)) then return s,s[d] end
end

local week=7*86400

-- Subtract calendar months, clamping the date at the end of shorter
-- months (e.g. August 31 -> February 28/29). Never erase actual rolls.
function G.purgeFlags()
    local now=time()
    local t=date("*t",now)
    t.month=t.month-6
    if t.month<1 then t.year,t.month=t.year-1,t.month+12 end
    local last=date("*t",time({year=t.year,month=t.month+1,day=1,hour=12})-86400)
    t.day,t.isdst=math.min(t.day,last.day),nil
    local cutoff=time(t)
    G.flagCutoff=cutoff
    G.verdicts=nil
    for _,db in ipairs({NeedForGreedMarks,NeedForGreedPeers}) do
        for name,row in pairs(db) do
            for key in pairs(G.reasonNames) do
                if math.abs(row[key] or 0)<cutoff then
                    row[key],row[key.."Origin"]=nil,nil
                end
                if (row["was"..key] or 0)<=now-week then row["was"..key]=nil end
                local votes=row[key.."Groups"]
                if votes then
                    for id,value in pairs(votes) do
                        if math.abs(value)<cutoff then votes[id]=nil end
                    end
                    if not next(votes) then row[key.."Groups"]=nil end
                end
            end
            if not next(row) then db[name]=nil end
        end
    end
end

-- Keep individual warnings immediate. Only a finished visit establishes a
-- lasting judgement. Re-evaluate on corrections instead of latching a flag.
function G.reputations()
    if G.verdicts then return G.verdicts end
    local verdicts={}
    local now=time()
    for id,run in pairs(index()) do
        local v=NeedForGreedVisits[id]
        if v and (v.completed or v.finalKill or v.left and not v.ghostAt and time()-v.left>1800) then
            -- The last boss can die before its loot has been rolled.
            -- Give final results time to reconcile before publishing them.
            local ready=math.max(v.completed or 0,v.finalKill or 0)
            for _,drop in ipairs(run) do ready=math.max(ready,drop.at) end
            ready=ready+120
            if ready>now then G.settleSharing(ready) end
            for name,s in pairs(stats(run)) do
                if not s.ambiguous then
                    local ninja=majority(s) and s.last or s.red>=2 and s.finding
                    if ninja and ninja<G.flagCutoff then ninja=nil end
                    local needy=s.streak and s.streak>=G.flagCutoff and s.streak or nil
                    local trigger=math.max(s.trigger,v.completed or 0,v.finalKill or 0,
                        not v.completed and not v.finalKill and v.left and v.left+1801 or 0)
                    if (ninja or needy) and not G.excusedRun(v,name,s.guid,trigger) then
                        local publish=math.max(ready,trigger+61)
                        if publish>now then G.settleSharing(publish) end
                        local records=verdicts[name] or {}
                        verdicts[name]=records
                        records[#records+1]={guid=s.guid,ninja=ninja or nil,needy=needy,ready=publish,group=G.origin(run.partyToken,v.owner)}
                    end
                end
            end
        end
    end
    G.verdicts=verdicts
    return verdicts
end

-- Positive timestamps set a reason, negative timestamps clear it. Keep
-- clears until their cutoff to suppress stale replays. A clear wins an exact tie.
function G.latest(a,b)
    if not a then return b end
    if not b then return a end
    if math.abs(a)==math.abs(b) then return math.min(a,b) end
    return math.abs(a)>math.abs(b) and a or b
end

local function active(stamp)
    if stamp and stamp>0 then return stamp end
end

function G.localChanges(name,id,publishAt)
    local red,amber
    for _,record in ipairs(G.reputations()[name] or {}) do
        if (not publishAt or record.ready<=publishAt) and (not id or not record.guid or record.guid==id) then
            if record.ninja and (not red or red<record.ninja) then red=record.ninja end
            if record.needy and (not amber or amber<record.needy) then amber=record.needy end
        end
    end
    local mark=NeedForGreedMarks[name] or {}
    return G.latest(red,mark.ninja),G.latest(amber,mark.needy)
end

function G.reputation(name,id)
    local red,amber=G.localChanges(name,id)
    return active(red),active(amber)
end

function G.needFlags(d,name)
    local p=d.players[name]
    if not d.autoEligible or not p or p.choice~="Need" or p.excused or G.testCharacter(name) then return end
    local enabled=NeedForGreedPrefs.enabled
    local red=enabled.needWarnings and (p.restricted or d.winner==name and d.unequipped)
    if enabled.frequentNeeds then
        local stats,streak=G.frequency(d,name)
        return red,stats,stats,streak
    end
    return red
end

-- Resolve names against the GUID where recorded; never combine two
-- characters because their short names happen to match.
local function plain(v)
    if not (issecretvalue and issecretvalue(v)) then return v end
end

function G.groupMembers()
    local members={}
    local raid,count=IsInRaid(),GetNumGroupMembers()
    local me=plain(UnitGUID("player"))
    for i=1,count-(raid and 0 or 1) do
        local unit=(raid and "raid" or "party")..i
        local id=plain(UnitGUID(unit))
        local who,home=UnitName(unit)
        who,home=plain(who),plain(home)
        if id and id~=me and who and who~="" and who~=UNKNOWNOBJECT then
            home=home and home~="" and home:gsub("%s","") or GetNormalizedRealmName()
            members[id]=who.."-"..home
        end
    end
    return members
end

local links={}
local function runLink(d,name)
    local v=NeedForGreedVisits[d.visit]
    if not v or not EventRegistry then return "" end
    links[#links+1]={id=d.visit,name=name}
    return (" |cffffd166|Haddon:NeedForGreed:%d|h[%s · %s]|h|r"):format(#links,v.place,date("%Y-%m-%d",v.started))
end

local function openLink(_,link)
    if type(plain(link))~="string" then return end
    local target=links[tonumber(link:match("^addon:NeedForGreed:(%d+)$"))]
    if target and NeedForGreedVisits[target.id] then G.openRun(target.id,target.name) end
end

local function lastVisit(id,name)
    local last
    for _,d in ipairs(G.history) do
        local p=d.players[name]
        if d.visit and NeedForGreedVisits[d.visit] and p and (not p.guid or p.guid==id)
            and (not last or last.at<d.at) then last=d end
    end
    return last
end

local function change(name,key,id)
    local localValue
    if key=="ninja" or key=="needy" then
        local red,amber=G.localChanges(name,id)
        if key=="ninja" then localValue=red else localValue=amber end
    end
    local peer=NeedForGreedPeers[name] or {}
    local mark=NeedForGreedMarks[name] or {}
    return G.latest(localValue or mark[key],peer[key])
end

-- Preserve the warning for seven days only when an actual flag was known.
-- An unsolicited clear, or a repeat of one, cannot start a new warning.
local function previous(name,key,stamp)
    if not stamp or stamp>=0 then return end
    local marks=NeedForGreedMarks[name]
    local was=marks and marks["was"..key]
    if was and time()<was+week then return was end
end

-- A manual choice overrides only this account's view. The dated
-- revisions used to resolve and relay shared reports remain separate.
local function status(name,key,id)
    local mark=NeedForGreedMarks[name] or {}
    local peer=NeedForGreedPeers[name] or {}
    local value=mark[key] or change(name,key,id)
    return active(value),not mark[key] and value==peer[key] and active(value),previous(name,key,value)
end

function G.playerFlags(name,id)
    local red,reported,wasRed=status(name,"ninja",id)
    local amber,shared,wasAmber=status(name,"needy",id)
    return red,amber,reported,shared,wasRed,wasAmber
end

function G.conductText(name,include)
    local reasons,flagged={},false
    for _,key in ipairs(G.conduct) do
        local at,shared,was=status(name,key)
        if at and (not shared or include) then
            flagged=true
            reasons[#reasons+1]=(shared and L("Peer report")..": " or "")..L(G.reasonNames[key])
        elseif was and (include or (NeedForGreedMarks[name] or {})[key]) then
            reasons[#reasons+1]=L("Previously flagged: %s",L(G.reasonNames[key]))
        end
    end
    if #reasons>0 then return table.concat(reasons,", "),flagged end
end

function G.visiblePeer(name)
    local peer=NeedForGreedPeers[name]
    if not peer then return end
    local mark=NeedForGreedMarks[name] or {}
    local visible={}
    for key in pairs(G.reasonNames) do
        if peer[key] then
            local _,shared,was=status(name,key)
            if active(mark[key]) then shared=active(peer[key]) end
            if shared then visible[key]=shared end
            if was then visible["was"..key]=was end
        end
    end
    if next(visible) then return visible end
end

function G.canManage(name)
    return not NeedForGreedCharacters[name] or G.testCharacter(name)
end

function G.changeFlag(name,key,value,remote)
    local old=change(name,key)
    if old==value or G.latest(old,value)~=value then return false end
    local mark=NeedForGreedMarks[name] or {}
    if value<0 and active(old) then
        mark["was"..key]=-value
        NeedForGreedMarks[name]=mark
    end
    if remote then
        local peer=NeedForGreedPeers[name] or {}
        peer[key]=value
        NeedForGreedPeers[name]=peer
    else
        mark[key]=value
        NeedForGreedMarks[name]=mark
    end
    return true
end

function G.setFlag(action)
    local name,key=action.name,action.key
    if not G.canManage(name) or not G.reasonNames[key] then return end
    local old=change(name,key)
    local stamp=math.max(time(),math.abs(old or 0)+1)
    local value=action.value and stamp or -stamp
    if G.changeFlag(name,key,value,false) then
        local mark=NeedForGreedMarks[name]
        local group=G.partyToken()
        if group then
            local member=name==UnitName("player").."-"..GetNormalizedRealmName()
            for _,who in pairs(G.groupMembers()) do if who==name then member=true end end
            if not member then group=nil end
        end
        local origin=G.origin(group,UnitGUID("player"))
        mark[key.."Origin"]=origin
        if origin then
            local votes=mark[key.."Groups"] or {}
            votes[origin]=value
            mark[key.."Groups"]=votes
        end
        G.changed()
        G.queueSharing()
    end
end

function G.flagMenu(anchor,name,create)
    if not G.canManage(name) then return end
    local red,amber=G.playerFlags(name)
    local menu=create or MenuUtil.CreateContextMenu
    menu(anchor,function(_,root)
        root:CreateTitle(name)
        root:CreateButton(L(red and "Unflag ninja" or "Flag as ninja"),G.setFlag,{name=name,key="ninja",value=not red})
        root:CreateButton(L(amber and "Unflag needy" or "Flag as needy"),G.setFlag,{name=name,key="needy",value=not amber})
        for _,key in ipairs(G.conduct) do
            local flagged=status(name,key)
            root:CreateButton(L(flagged and "Clear: %s" or "Report: %s",L(G.reasonNames[key])),
                G.setFlag,{name=name,key=key,value=not flagged})
        end
    end)
end

local function prior(id,name)
    local red,amber,reported,shared,wasRed,wasAmber=G.playerFlags(name,id)
    local peer=reported or not red and shared
    local reason=red and L("Prior ninja-loot flag") or amber and L("Frequent Need rolls")
    if not reason then reason=wasRed and L("Previously flagged: ninja loot") or wasAmber and L("Previously flagged: frequent Need") end
    if peer then reason=L("Peer report")..": "..reason.." ("..date("!%Y-%m-%d",peer)..")" end
    local conduct=G.conductText(name,true)
    if conduct then reason=reason and reason.."; "..conduct or conduct end
    if not reason then return end
    local last=lastVisit(id,name)
    local link=last and runLink(last,name) or ""
    DEFAULT_CHAT_FRAME:AddMessage("Need for Greed: "..L("%s joined",name).." — "..reason..link,1,.23,.18)
    return true
end

function G.startAlerts()
    if EventRegistry then EventRegistry:RegisterCallback("SetItemRef",openLink,G) end
    local before=G.groupMembers()
    local alerted={}
    -- A party sync can arrive just after the roster update. Warn once for
    -- the membership, never for an unchanged report replayed on reload.
    function G.receivedFlag(name)
        if not NeedForGreedPrefs.enabled.groupAlerts or not DEFAULT_CHAT_FRAME then return end
        for id,who in pairs(before) do
            if who==name and not alerted[id] and prior(id,name) then
                alerted[id]=true
                G.playAlert()
                return
            end
        end
    end
    local f=CreateFrame("Frame")
    f:RegisterEvent("GROUP_ROSTER_UPDATE")
    f:SetScript("OnEvent",function()
        local now=G.groupMembers()
        local alert=false
        if NeedForGreedPrefs.enabled.groupAlerts and DEFAULT_CHAT_FRAME then
            for id,name in pairs(now) do
                if not before[id] and prior(id,name) then alerted[id],alert=true,true end
            end
        end
        for id in pairs(now) do
            if not before[id] then G.newParty();break end
        end
        for id in pairs(alerted) do if not now[id] then alerted[id]=nil end end
        before=now
        if alert then G.playAlert() end
    end)
end
