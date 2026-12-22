local sim=dofile("tests/client.lua")
local received,events,packets,fail
local guild,party=true,true
function IsInGroup() return party end
function IsInGuild() return guild end
function C_Timer.After(t,fn) events[#events+1]={at=sim.clock+t,fn=fn} end
local function advance(seconds)
    local stop=sim.clock+seconds
    while #events>0 do
        table.sort(events,function(a,b) return a.at<b.at end)
        if events[1].at>stop then break end
        local event=table.remove(events,1)
        sim.clock=event.at
        event.fn()
    end
    sim.clock=stop
end
sim.share={subscribe=function(_,_,fn) received=fn;return true end,
    send=function(_,_,to,body)
        assert(#body<=200 and select(2,body:gsub(";",""))<=3)
        packets[#packets+1]={at=sim.clock,body=body,to=to}
        if fail==to then return false,3 end
        return true
    end}
local function login()
    events,packets={},{}
    sim.load()
end
local function count(t)
    local n=0
    for _ in pairs(t) do n=n+1 end
    return n
end

-- Roll evidence stays available, but no longer establishes a reputation.
sim.clock=os.time({year=2028,month=8,day=31,hour=12})
local cutoff=os.time({year=2028,month=2,day=29,hour=12})
local old=cutoff-1
local origin="groupone:reporter"
local who="Ash-Forever"
NeedForGreedMarks[who]={ninja=old,ninjaOrigin=origin,ninjaGroups={[origin]=old},wasninja=old}
NeedForGreedPeers[who]={needy=-old,needyGroups={[origin]=-old},ninja=cutoff,ninjaGroups={[origin]=cutoff}}
NeedForGreedVisits[2]={started=old-20,place=sim.zone,owner="Player-01",completed=old}
for i=1,3 do
    NeedForGreedDB[i]={autoEligible=true,at=old-3+i,visit=2,owner="Player-01",place=sim.zone,
        link="|Hitem:120|h[Plate]|h",players={["Old-Forever"]={choice="Need",restricted=true}}}
end
login()
assert(sim.G.flagCutoff==cutoff and not NeedForGreedMarks[who] and count(NeedForGreedPeers[who])==2)
assert(sim.G.playerFlags(who)==cutoff and not sim.G.playerFlags("Old-Forever") and #NeedForGreedDB==3)
received("Old-Forever:ninja:"..old..":"..origin,"GUILD","Bob")
assert(not NeedForGreedPeers["Old-Forever"])
sim.clock=sim.clock+1
login()
assert(not NeedForGreedPeers[who])

local stamp=sim.clock-5000
local function report(at,code)
    return who..":"..(code or "ninja")..":"..at..":"..origin
end
received(report(stamp),"GUILD","Bob")
received(report(stamp),"GUILD","Sam")
assert(sim.G.received==1 and sim.G.reporters==1)
advance(43)
assert(#packets==1 and packets[1].to=="PARTY" and packets[1].body==report(stamp))
login()
local votes=NeedForGreedPeers[who].ninjaGroups
received(report(stamp),"GUILD","Tim")
received(report(stamp),"GUILD","Bob")
received(report(stamp-1),"PARTY","Bob")
assert(count(votes)==1 and votes[origin]==stamp and sim.G.received==1)
received(report(stamp+1,"unninja"),"PARTY","Sam")
received(report(stamp+1,"unninja"),"PARTY","Sam")
assert(count(votes)==1 and votes[origin]==-stamp-1 and sim.G.received==2 and sim.G.reporters==1)
advance(80)
assert(#packets==1 and packets[1].to=="GUILD" and packets[1].body==report(stamp+1,"unninja"))
assert(not sim.G.playerFlags(who))
print("PASS leap-month purge, archived rolls, cross-channel relay, attributed clears and duplicate revisions")

local function name(i)
    return "Test"..string.char(65+math.floor(i/676),65+math.floor(i/26)%26,65+i%26).."-Realm"
end
NeedForGreedPeers,NeedForGreedRelay={},{}
for i=1,1000 do
    local db=i%2==0 and NeedForGreedPeers or NeedForGreedMarks
    db[name(i)]={ninja=stamp,ninjaGroups={[origin]=stamp},ninjaOrigin=origin}
end
fail="PARTY"
login()
advance(43)
assert(#packets==2 and sim.G.shareIssue=="Throttled")
assert(NeedForGreedRelay.GUILD and not NeedForGreedRelay.PARTY)
fail=nil
guild=false
advance(32)
assert(#packets==3 and packets[3].to=="PARTY" and not sim.G.shareIssue)
local first=packets[3].body
assert(first==packets[1].body and first==packets[2].body)
local cursor=NeedForGreedRelay.PARTY
assert(cursor==NeedForGreedRelay.GUILD)
login()
party=false
advance(90)
assert(#packets==0 and NeedForGreedRelay.PARTY==cursor)
party=true
sim.fire("GROUP_JOINED",1,"Party-Another")
-- The 4–10s priority wake can overlap the next periodic tick. Wait
-- for the first eligible tick, not an arbitrary number of packets in 40s.
for _=1,43 do
    advance(1)
    if #packets>0 then break end
end
assert(#packets==1 and packets[1].body~=first and NeedForGreedRelay.GUILD==cursor)
NeedForGreedPrefs.enabled.shareParty=false
advance(60)
assert(#packets==1)
NeedForGreedPrefs.enabled.shareParty=true
advance(12000)
local seen,previous={},nil
local function check(batch)
    for body in batch:gmatch("[^;]+") do
        assert(not seen[body],"repeated before wrap")
        seen[body]=true
    end
end
check(first)
for _,packet in ipairs(packets) do
    assert(packet.to=="PARTY" and (not previous or packet.at-previous>=22))
    previous=packet.at
    check(packet.body)
    if count(seen)==1000 then break end
end
assert(count(seen)==1000)
for i=1,1000 do assert(seen[name(i)..":ninja:"..stamp..":"..origin]) end
print("PASS 1000 records, paced batches, per-route cursors, throttle recovery, reload, party changes and opt-out")

-- Completion and late corrections must invalidate an already built page.
NeedForGreedMarks,NeedForGreedPeers,NeedForGreedRelay={},{},{}
local function run(id,name,finished)
    NeedForGreedVisits[id]={started=sim.clock-6000,place=sim.zone,owner="Player-01",completed=finished}
    for i=1,2 do
        NeedForGreedDB[#NeedForGreedDB+1]={autoEligible=true,at=sim.clock-5000+i,visit=id,owner="Player-01",place=sim.zone,
            link="|Hitem:120|h[Plate]|h",players={[name]={choice="Need",restricted=true}}}
    end
    return NeedForGreedDB[#NeedForGreedDB]
end
for i=1,4 do NeedForGreedMarks[name(i)]={ninja=sim.clock-5000} end
local late=run(101,"Zulu-Realm",sim.clock-4000)
run(102,"Will-Realm")
login()
advance(43)
assert(#packets==1 and not packets[1].body:find("Zulu"))
late.players["Zulu-Realm"].restricted=nil
NeedForGreedVisits[102].completed=sim.clock-4000
sim.G.changed()
advance(65)
assert(#packets==2 and packets[2].body:find("Will%-Realm:ninja:") and not packets[2].body:find("Zulu"))
print("PASS queued reputation refresh on completion and correction")
