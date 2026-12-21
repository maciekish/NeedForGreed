local sim=dofile("tests/client.lua")
local events,received
local failure,log={},{}
function IsInGroup() return true end
function IsInGuild() return true end
function C_Timer.After(t,fn) events[#events+1]={at=sim.clock+t,fn=fn} end
local function advance(seconds)
    local stop=sim.clock+seconds
    while #events>0 do
        table.sort(events,function(a,b) return a.at<b.at end)
        if events[1].at>stop then break end
        local e=table.remove(events,1)
        sim.clock=e.at
        e.fn()
    end
    sim.clock=stop
end
sim.share={subscribe=function(_,_,fn) received=fn;return true end,
    send=function(_,_,to,body)
        local sent=log[to]
        sent[#sent+1]={at=sim.clock,body=body}
        return not failure[to],failure[to]
    end}
local function login()
    events,log={},{GUILD={},PARTY={}}
    sim.load()
end
local who="Rex-Realm"
local function mark(key,on)
    sim.G.setFlag({name=who,key=key,value=on})
end

failure.GUILD=8
login()
mark("ninja",false)
advance(12)
assert(#log.PARTY==1 and #log.GUILD==1 and sim.G.shareIssue=="Throttled")
mark("needy",false)
advance(12)
assert(#log.PARTY==2 and #log.GUILD==2 and sim.G.shareIssue=="Throttled")
assert(log.GUILD[2].at-log.GUILD[1].at==10)
advance(17)
assert(#log.GUILD==3 and log.GUILD[3].at-log.GUILD[2].at==20)
failure.PARTY=11
mark("pulling",false)
advance(24)
assert(#log.GUILD==3 and #log.PARTY==4)
assert(sim.G.shareErrors.PARTY=="Chat restricted" and sim.G.shareErrors.GUILD=="Throttled")
failure.PARTY=nil
advance(26)
assert(#log.GUILD==4 and log.GUILD[4].at-log.GUILD[3].at==40)
assert(not sim.G.shareErrors.PARTY and sim.G.shareErrors.GUILD)
advance(500)
for i,seconds in ipairs({10,20,40,80,160}) do
    assert(log.GUILD[i+1].at-log.GUILD[i].at==seconds)
end
assert(#log.GUILD==6,"bad retry cap")
advance(30)
assert(log.GUILD[7].at-log.GUILD[6].at==300)
failure.GUILD=nil
login()
assert(not sim.G.shareIssue and not next(sim.G.shareErrors))
advance(11)
assert(#log.GUILD==1 and #log.PARTY==1)
print("PASS separate retry clocks, both warnings, bounded exponential delays and reload reset")

-- Neither an incoming opposite decision nor an automatic verdict should
-- overrule our display or turn our private preference into extra votes.
local function peer(code)
    sim.clock=sim.clock+1
    received(who..":"..code..":"..sim.clock..":abcdef12:reporter","GUILD","Pal-Realm")
end
local function delivered(code)
    local revision=math.abs(NeedForGreedMarks[who].ninja)
    local expected=who..":"..code..":"..revision..":-:"..sim.G.reporterToken(UnitGUID("player"))
    for route,t in pairs(log) do
        local actual=0
        for _,m in ipairs(t) do
            for row in m.body:gmatch("[^;]+") do if row==expected then actual=actual+1 end end
        end
        assert(actual==1,route.." expected exactly one "..expected..", got "..actual)
    end
end
mark("ninja",false)
peer("ninja")
assert(not sim.G.playerFlags(who) and NeedForGreedPeers[who].ninja==sim.clock)
advance(15)
delivered("unninja")
mark("ninja",true)
assert(sim.G.visiblePeer(who).ninja,"manual flag hid peer source")
peer("unninja")
assert(sim.G.playerFlags(who) and NeedForGreedPeers[who].ninja==-sim.clock)
advance(77)
delivered("ninja")
login()
assert(sim.G.playerFlags(who) and not select(2,sim.G.playerFlags(who)))
local rows=sim.G.query({},"Players","rex",nil,nil,false,NeedForGreedPeers)
assert(#rows==1 and rows[1].name==who,"manual flag disappeared with shared-only player")
mark("ninja",false)
sim.G.verdicts={[who]={{ninja=sim.clock+3,ready=sim.clock,group=NeedForGreedMarks[who].ninjaOrigin}}}
assert(not sim.G.playerFlags(who))
advance(16)
delivered("unninja")
sim.clock=sim.clock+9*86400
assert(#sim.G.query({},"Players","rex",nil,nil,false,NeedForGreedPeers)==1,"cannot edit cleared stranger")
print("PASS local display wins without replacing received votes, blocking transmission or losing shared-only names")
local own=assert(NeedForGreedMarks[who].ninjaOrigin)
received(who..":ninja:"..sim.clock..":"..own,"GUILD","Relay-Realm")
local merged=sim.G.query({},"Players","rex",nil,nil,false,NeedForGreedPeers)
assert(#merged==1 and merged[1].manual,"manual stranger mislabeled as peer")
local marker=#log.PARTY
advance(180)
for i=marker+1,#log.PARTY do
    assert(not log.PARTY[i].body:find(who..":ninja:"..NeedForGreedPeers[who].ninja..":"..own,1,true),"manual clear reversed by a relayed copy")
end
print("PASS manual provenance and same-origin conflict on the relay lane")
