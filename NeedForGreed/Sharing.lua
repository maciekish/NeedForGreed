local _,G=...
local bus,me,ready
local channels={GUILD="shareGuild",PARTY="shareParty"}
local sent={GUILD={},PARTY={}}
local received,reporters={},{}
local backlog
local pending,queue,retries=nil,nil,0
G.received,G.reporters=0,0

local function issue(key)
    if G.shareIssue~=key then
        G.shareIssue=key
        G.refreshSharing()
    end
end

local function enabled(channel)
    return NeedForGreedPrefs.enabled[channels[channel=="INSTANCE_CHAT" and "PARTY" or channel]]
end

function G.partyChannel()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        if not IsInRaid(LE_PARTY_CATEGORY_INSTANCE) and select(2,IsInInstance())=="party" then return "INSTANCE_CHAT" end
    elseif not IsInGroup or IsInGroup(LE_PARTY_CATEGORY_HOME) and not IsInRaid(LE_PARTY_CATEGORY_HOME) then
        return "PARTY"
    end
end

local function target(channel)
    if channel=="GUILD" then return IsInGuild and IsInGuild() and channel end
    if IsInGroup then return G.partyChannel() end
end

-- Names may include surnames and non-ASCII letters. Never store chat
-- escapes, unqualified identities, arbitrary reasons or future dates.
local function valid(name)
    if not name or #name>96 then return false end
    local ascii=name:gsub("[\194-\223][\128-\191]","a"):gsub("[\224-\239][\128-\191][\128-\191]","a")
    if ascii:find("[\128-\255]") or name:find("\226[\128-\129]") then return false end
    return name:match("^[%a\128-\255][%a\128-\255 ']*%-[%w\128-\255][%w'\128-\255%-]*$")
end

-- A compact, non-secret correlation key. Never send the GUID or names of
-- bystanders. No group event (including after /reload) means no vote ID.
local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local groups={}
local function token(guid)
    if issecretvalue and issecretvalue(guid) or type(guid)~="string" or #guid<8 then return end
    local a,b=17,47
    for i=1,#guid do
        a=(a*257+guid:byte(i))%16777213
        b=(b*263+guid:byte(i))%16777199
    end
    local n,result=a*16777216+b,""
    for i=1,8 do
        local pos=n%64+1
        result=result..alphabet:sub(pos,pos)
        n=math.floor(n/64)
    end
    return result
end

function G.reporterToken(guid)
    return token(guid)
end

function G.origin(group,guid)
    local reporter=G.reporterToken(guid)
    if reporter or group then return (group or "-")..":"..(reporter or "-") end
end

-- Read-only readiness check, deliberately not used to gate warnings yet.
-- A pair must differ on both axes; unknown values are never votes.
function G.independent(votes,clear)
    local group,reporter,otherGroup,otherReporter
    for id,value in pairs(votes) do
        local a,b=id:match("^([%w_%-]+):([%w_%-]+)$")
        if a and #a==8 and #b==8 and (value<0)==clear then
            if not group then group,reporter=a,b
            elseif a~=group and b~=reporter then return true
            elseif a~=group then otherGroup=true
            elseif b~=reporter then otherReporter=true end
        end
    end
    return otherGroup and otherReporter or false
end

function G.partyToken()
    local route=G.partyChannel()
    if route=="INSTANCE_CHAT" then return groups[LE_PARTY_CATEGORY_INSTANCE] end
    if route=="PARTY" then return groups[LE_PARTY_CATEGORY_HOME or 1] end
end

local kinds={ninja="ninja",needy="needy",unninja="ninja",unneedy="needy"}
local function accept(body,sender,channel)
    local name,code,stamp,tail=body:match("^([^:]+):(%a+):(%d+)(.*)$")
    local key,at=kinds[code],tonumber(stamp)
    if not key or not valid(name) or #stamp~=10 or at>time()+5 or at<G.flagCutoff then return end
    local group,reporter=tail:match("^:([%w_%-]+):([%w_%-]+)$")
    -- Early development records had only the party suffix.
    if not group and tail~="" then group,reporter=tail:match("^:([%w_%-]+)$"),"-" end
    if tail~="" and (not group or group~="-" and #group~=8 or reporter~="-" and #reporter~=8) then return end
    local origin=group and tail:sub(2)
    local clear=code~=key
    if clear and not G.testCharacter(name) then
        if sender==name or sender==name:match("^([^-]+)") then return end
    end
    local value=clear and -at or at
    local id=name..":"..key..tail
    -- Do not bounce a copy straight back to the channel we heard it on.
    sent[channel][body]=true
    if received[id]==value then return end
    local peer=NeedForGreedPeers[name] or {}
    local repeatReport=peer[key]==value
    local saved=repeatReport and not origin
    if origin then
        local mark=NeedForGreedMarks[name]
        local own=mark and mark[key.."Groups"]
        if own and own[origin]==value then return end
        for _,record in ipairs(G.reputations()[name] or {}) do
            if record.group==origin and record[key]==value then return end
        end
        local votes=peer[key.."Groups"] or {}
        if G.latest(votes[origin],value)~=value then return end
        -- One slot per subject, reason and origin. The signed timestamp
        -- identifies the revision, even after a reload or a different hop.
        saved=votes[origin]==value
        if not saved then
            votes[origin]=value
            peer[key.."Groups"]=votes
            NeedForGreedPeers[name]=peer
        end
    end
    local changed=not saved and G.changeFlag(name,key,value,true)
    if not changed and not origin and not repeatReport then return end
    received[id]=value
    if not saved then G.invalidateSharing() end
    G.received=G.received+1
    if reporter and reporter~="-" and not reporters[reporter] then
        reporters[reporter]=true
        G.reporters=G.reporters+1
    end
    if not clear and changed then G.receivedFlag(name) end
end

local function receive(body,channel,sender)
    if not enabled(channel) or sender==me or sender==UnitName("player") then return end
    local count=G.received
    for row in body:gmatch("[^;]+") do accept(row,sender,channel=="INSTANCE_CHAT" and "PARTY" or channel) end
    if count~=G.received then G.refreshSharing() end
end

-- Recent first-hand changes get priority. A separate stable order
-- carries older and relayed revisions, never a new date or sender ID.
local function outgoing(relay)
    local messages,seen={},{}
    local now=time()
    local function add(name)
        if seen[name] or not G.canManage(name) or not valid(name) then return end
        seen[name]=true
        local peer=NeedForGreedPeers[name] or {}
        local mark=NeedForGreedMarks[name] or {}
        for _,key in ipairs({"ninja","needy"}) do
            local votes={}
            for _,record in ipairs(G.reputations()[name] or {}) do
                if record.ready<=now and record[key] then
                    local id=record.group or ""
                    votes[id]=G.latest(votes[id],record[key])
                end
            end
            for id,value in pairs(mark[key.."Groups"] or {}) do votes[id]=G.latest(votes[id],value) end
            local id=mark[key.."Origin"] or ""
            votes[id]=G.latest(votes[id],mark[key])
            if relay then
                local found=false
                for pair,value in pairs(peer[key.."Groups"] or {}) do
                    votes[pair]=G.latest(votes[pair],value)
                    if value==peer[key] then found=true end
                end
                if not found then votes[""]=G.latest(votes[""],peer[key]) end
            end
            local latest=peer[key]
            for _,value in pairs(votes) do latest=G.latest(latest,value) end
            for origin,value in pairs(votes) do
                -- Never redistribute superseded accusations after a clear.
                if (relay or math.abs(value)>=now-3600)
                    and (value==latest or (value>0)==(latest>0) and origin~="") then
                    local code=value<0 and "un"..key or key
                    local body=name..":"..code..":"..math.abs(value)..(origin~="" and ":"..origin or "")
                    messages[#messages+1]={body=body,at=math.abs(value),id=name..":"..key..":"..origin}
                end
            end
        end
    end
    for name in pairs(G.reputations()) do add(name) end
    for name in pairs(NeedForGreedMarks) do add(name) end
    if relay then
        for name in pairs(NeedForGreedPeers) do add(name) end
    end
    table.sort(messages,function(a,b)
        if relay then return a.id<b.id end
        if a.at~=b.at then return a.at>b.at end
        return a.body<b.body
    end)
    return messages
end

local function transmit(channel,route,batch)
    local ok,success,result=pcall(bus.send,"NFG","flag",route,table.concat(batch,";"))
    if ok and success then
        for _,body in ipairs(batch) do sent[channel][body]=true end
        return true
    end
    issue((result==3 or result==8) and "Throttled" or result==11 and "Chat restricted" or "Send failed")
end

-- A cursor is a stable sort key, not an array offset. Removal of the
-- previous row or insertion behind it cannot skip the next row. Revisit
-- earlier keys on wrap. Advance only when the API accepted the batch.
local function page(channel,route)
    backlog=backlog or outgoing(true)
    local cursor=NeedForGreedRelay[channel] or ""
    local batch,bytes,last={},0
    for _,record in ipairs(backlog) do
        if record.id>cursor and not sent[channel][record.body] then
            if bytes+#record.body>200 or #batch==4 then break end
            batch[#batch+1]=record.body
            bytes=bytes+#record.body+1
            last=record.id
        end
    end
    if not last then
        NeedForGreedRelay[channel]=nil
    elseif transmit(channel,route,batch) then
        NeedForGreedRelay[channel]=last
        return true
    else return false end
end

local function relay()
    local failed,sentAny=false,false
    if ready and not pending then
        for channel in pairs(channels) do
            local route=enabled(channel) and target(channel)
            if route then
                local success=page(channel,route)
                if success==false then failed=true elseif success then sentAny=true end
            end
        end
        if sentAny and not failed then issue(nil) end
    end
    C_Timer.After(failed and 90 or math.random(22,32),relay)
end

-- Coalesce updates. At most 200 bytes per route every 3 seconds, then
-- pause for a minute after 6 batches. Preserve progress across new events.
local burst=0
local function flush()
    pending=nil
    local more,failed=false,false
    for channel in pairs(channels) do
        local route=enabled(channel) and target(channel)
        if route then
            queue=queue or outgoing()
            local batch,bytes={},0
            for _,record in ipairs(queue) do
                local body=record.body
                if not sent[channel][body] then
                    if bytes+#body>200 then break end
                    batch[#batch+1]=body
                    bytes=bytes+#body+1
                end
            end
            if #batch>0 then
                if transmit(channel,route,batch) then more=true else failed=true end
            end
        end
    end
    if failed then retries=retries+1 else retries=0 end
    if not failed and more then issue(nil) end
    if more then burst=burst+1 end
    if more or failed and retries<=3 then
        local delay=failed and math.min(120,10*2^(retries-1)) or 3
        if burst>=6 then delay=math.max(60,delay);burst=0 end
        pending=true
        C_Timer.After(delay,flush)
    else burst=0 end
end

function G.invalidateSharing()
    queue,backlog=nil,nil
end

function G.queueSharing()
    G.invalidateSharing()
    if ready and not pending and (enabled("PARTY") or enabled("GUILD")) then
        pending,retries=true,0
        C_Timer.After(math.random(4,10),flush)
    end
end

local wakeAt
function G.settleSharing(at)
    if wakeAt and wakeAt<=at then return end
    wakeAt=at
    C_Timer.After(math.max(1,at-time()),function()
        if wakeAt~=at then return end
        wakeAt=nil
        G.verdicts=nil
        G.queueSharing()
    end)
end

function G.configureSharing()
    if not enabled("PARTY") and not enabled("GUILD") then return end
    if not ready then
        if not bus or type(bus.send)~="function" then return issue("Update SwicUI") end
        local ok,registered=pcall(bus.subscribe,"NFG","flag",receive)
        if not ok or not registered then return issue("Channel unavailable") end
        ready=true
    end
    G.queueSharing()
end

local lastParty
function G.newParty()
    -- Joins often generate several events within a few seconds.
    if not lastParty or time()-lastParty>=15 then
        sent.PARTY={}
        lastParty=time()
    end
    G.queueSharing()
end

local function refresh()
    -- An hourly refresh must never restart an unfinished backlog.
    if not pending then sent.GUILD,sent.PARTY={},{} end
    G.queueSharing()
    local delay=math.random(3300,3900)
    C_Timer.After(delay,refresh)
end

function G.startSharing(name)
    me,bus=name,SwicUI.share
    NeedForGreedRelay=NeedForGreedRelay or {}
    G.configureSharing()
    refresh()
    C_Timer.After(math.random(32,42),relay)
    local f=CreateFrame("Frame")
    for _,event in ipairs({"GROUP_FORMED","GROUP_JOINED","GROUP_LEFT","PLAYER_GUILD_UPDATE"}) do
        f:RegisterEvent(event)
    end
    f:SetScript("OnEvent",function(_,event,category,guid)
        if event=="PLAYER_GUILD_UPDATE" then
            if not target("GUILD") then sent.GUILD={} end
            G.queueSharing()
            return
        end
        local id=category or LE_PARTY_CATEGORY_HOME or 1
        if event=="GROUP_LEFT" then
            groups[id],lastParty=nil,nil
            return
        end
        local group=token(guid)
        if group and group~=groups[id] then lastParty=nil end
        groups[id]=group
        G.newParty()
    end)
end
