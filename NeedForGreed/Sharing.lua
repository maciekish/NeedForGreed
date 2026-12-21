local _,G=...
local bus,me,ready
local channels={GUILD="shareGuild",PARTY="shareParty"}
local sent={GUILD={},PARTY={}}
local received,reporters={},{}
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
local function accept(body,sender)
    local name,code,stamp,tail=body:match("^([^:]+):(%a+):(%d+)(.*)$")
    local key,at=kinds[code],tonumber(stamp)
    if not key or not valid(name) or #stamp~=10 or at>time()+5 or at<1700000000 then return end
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
    if received[id]==value then return end
    local peer=NeedForGreedPeers[name] or {}
    local repeatReport=peer[key]==value
    if origin then
        local votes=peer[key.."Groups"] or {}
        if G.latest(votes[origin],value)~=value then return end
        votes[origin]=value
        peer[key.."Groups"]=votes
        NeedForGreedPeers[name]=peer
    end
    local changed=G.changeFlag(name,key,value,true)
    if not changed and not origin and not repeatReport then return end
    received[id]=value
    if changed then queue=nil end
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
    for row in body:gmatch("[^;]+") do accept(row,sender) end
    if count~=G.received then G.refreshSharing() end
end

-- Rebuild from first-hand records only. Keep independent groups separate,
-- while newest change per reason remains the active policy.
local function outgoing()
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
            local latest=peer[key]
            for _,value in pairs(votes) do latest=G.latest(latest,value) end
            for origin,value in pairs(votes) do
                -- Never redistribute superseded accusations after a clear.
                if value==latest or (value>0)==(latest>0) and origin~="" then
                    local code=value<0 and "un"..key or key
                    local body=name..":"..code..":"..math.abs(value)..(origin~="" and ":"..origin or "")
                    messages[#messages+1]={body=body,at=math.abs(value)}
                end
            end
        end
    end
    for name in pairs(G.reputations()) do add(name) end
    for name in pairs(NeedForGreedMarks) do add(name) end
    table.sort(messages,function(a,b)
        if a.at~=b.at then return a.at>b.at end
        return a.body<b.body
    end)
    return messages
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
                local ok,success,result=pcall(bus.send,"NFG","flag",route,table.concat(batch,";"))
                if ok and success then
                    for _,body in ipairs(batch) do sent[channel][body]=true end
                    more=true
                else
                    failed=true
                    issue((result==3 or result==8) and "Throttled" or result==11 and "Chat restricted" or "Send failed")
                end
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

function G.queueSharing()
    queue=nil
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
    G.configureSharing()
    refresh()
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
