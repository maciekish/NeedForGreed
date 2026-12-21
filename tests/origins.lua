local sim=dofile("tests/client.lua")
local packets,callback={}
local me="Iris-Forever"
local who="Rex-Forever"
LE_PARTY_CATEGORY_HOME=1
LE_PARTY_CATEGORY_INSTANCE=2
local party=true
function IsInGroup(cat) return cat==1 and party end
function IsInGuild() return true end
function UnitName(u) if u=="player" then return "Iris" end return "Rex","Forever" end
function GetNumGroupMembers() return party and 2 or 0 end
function UnitGUID(u) return u=="player" and "Player-01" or "R" end
sim.share={subscribe=function(_,_,cb) callback=cb;return true end,
    send=function(_,_,to,data) assert(#data<=200);packets[#packets+1]={at=sim.clock,to=to,data=data};return true end}
sim.load()
local original="Party-1234-000001234567"
sim.fire("GROUP_FORMED",1,original)
sim.fire("GROUP_JOINED",1,original)
local first=sim.G.partyToken()
assert(first and first:match("^[%w_-]+$") and #first==8)
sim.fire("CHAT_MSG_LOOT","Rex has selected Need for: |Hitem:5194|h[Axe]|h")
assert(NeedForGreedDB[1].partyToken==first)
local function mark(value)
    sim.G.setFlag({name=who,key="ninja",value=value})
    sim.clock=sim.clock+61
    sim.flush()
end
mark(true)
assert(packets[1].data:find(first,1,true) and not packets[1].data:find(original,1,true))
sim.fire("GROUP_LEFT",1,original)
assert(not sim.G.partyToken())
sim.fire("GROUP_JOINED",1,"Party-9876-000001234567")
local second=sim.G.partyToken()
assert(second~=first and NeedForGreedDB[1].partyToken==first)
mark(true)
local reporter=assert(packets[1].data:match(":"..first:gsub("%-","%%-")..":([%w_%-]+)$"))
assert(#reporter==8 and not packets[1].data:find(UnitGUID("player"),1,true))
local function received(token,at,code,source)
    callback("Ash-Other:"..(code or "ninja")..":"..at..":"..token..":"..(source or "reporter"),"PARTY","Pal-Other")
end
local now=sim.clock
received(first,now)
received(first,now)
received(second,now-1)
received("bogus",now)
local peer=NeedForGreedPeers["Ash-Other"]
local votes=peer.ninjaGroups
assert(votes[first..":reporter"]==now and votes[second..":reporter"]==now-1 and sim.G.received==2)
assert(sim.G.reporters==1 and not sim.G.independent(votes,false))
callback("Legacy-Forever:needy:"..now..":"..first,"PARTY","Pal-Other")
assert(NeedForGreedPeers["Legacy-Forever"] and sim.G.reporters==1)
assert(not sim.G.independent(NeedForGreedPeers["Legacy-Forever"].needyGroups,false))
received(first,now,nil,"another1")
assert(sim.G.reporters==2 and sim.G.independent(votes,false))
assert(not sim.G.independent({[first..":reporter"]=now,[first..":another1"]=now},false))
received(first,now+1,"unninja")
assert(votes[first..":reporter"]==-now-1 and not sim.G.independent(votes,true))
received(second,now+2,"unninja","another1")
assert(sim.G.independent(votes,true))
assert(not sim.G.independent({["-:reporter"]=now,[second..":another1"]=now},false))
SlashCmdList.NEEDFORGREED("settings")
local row=sim.wow.find(function(r) return r.data and r.data.key=="reporters" end)
assert(row.data.value=="2" and row.data.label=="Unique reporters")
assert(not sim.G.playerFlags("Ash-Other"),"two-group threshold must remain off")
sim.fire("GROUP_JOINED",1,sim.secret)
assert(not sim.G.partyToken())
local after,delayed=C_Timer.After,{}
function C_Timer.After(delay,fn)
    if delay>=3000 then delayed[#delayed+1]={delay=delay,fn=fn}
    else after(delay,fn) end
end
packets={}
sim.load()
assert(not sim.G.partyToken() and NeedForGreedDB[1].partyToken==first)
assert(NeedForGreedPeers["Ash-Other"].ninjaGroups[first..":reporter"]==-now-1)
assert(sim.G.reporters==0 and sim.G.received==0)
local function pump(n,seconds)
    for i=1,n do sim.clock=sim.clock+seconds;sim.flush() end
end
pump(5,5)
assert(#packets==2)
assert(packets[1].data:find(first,1,true) and packets[1].data:find(second,1,true))
assert(not packets[1].data:find("Ash",1,true),"relayed report")
assert(packets[1].data:find(reporter,1,true),"original reporter lost")
local total=#packets
for i=1,25 do sim.fire("GROUP_ROSTER_UPDATE") end
pump(5,5)
assert(#packets==total,"stable roster caused flood")
assert(#delayed==1 and delayed[1].delay>=3300 and delayed[1].delay<=3900)
sim.clock=sim.clock+delayed[1].delay
delayed[1].fn()
pump(5,5)
sim.flushSlow()
assert(#delayed==2)
assert(#packets>total,"no refresh when idle")
print("PASS scoped group IDs, original party retention, per-group corrections, no fast relay, idle refresh")
-- Flood test with deterministic simulated time, not wall-clock sleeps.
local events={}
function C_Timer.After(seconds,fn)
    events[#events+1]={at=sim.clock+seconds,fn=fn}
end
local function advance(seconds)
    local untilTime=sim.clock+seconds
    while #events>0 do
        table.sort(events,function(a,b) return a.at<b.at end)
        if events[1].at>untilTime then break end
        local event=table.remove(events,1)
        sim.clock=event.at
        event.fn()
    end
    sim.clock=untilTime
end
for i=1,120 do
    local name="Flood"..string.char(65+math.floor(i/26),65+i%26).."-Other"
    NeedForGreedMarks[name]={ninja=sim.clock-i-61}
end
packets={}
sim.load()
advance(30)
assert(#packets==12,"backlog burst not capped")
-- Force the hourly refresh to overlap a nonempty queue.
for i,e in ipairs(events) do
    if e.at>=sim.clock+3000 then table.remove(events,i); e.fn(); break end
end
local last,seen={},{}
sim.G.setFlag({name=who,key="needy",value=false})
advance(300)
for _,m in ipairs(packets) do
    assert(not last[m.to] or m.at-last[m.to]>=3,"unpaced send")
    last[m.to]=m.at
    for body in m.data:gmatch("[^;]+") do
        local key=m.to..body
        assert(not seen[key],"duplicate packet")
        seen[key]=true
    end
end
assert(packets[13].data:find("Rex%-Forever:unneedy:"),"fresh data starved")
local total=0
for key in pairs(seen) do if key:find("Flood") then total=total+1 end end
assert(total==240,"backlog did not drain: "..total)
print("PASS burst cap, recovery, priority and fair backlog delivery on both channels")
