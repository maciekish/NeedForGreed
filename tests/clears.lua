local sim=dofile("tests/client.lua")
local callback,wire=nil,{}
sim.share={subscribe=function(_,_,cb) callback=cb;return true end,
    send=function(_,_,to,data) wire[(data:gsub(":%-:[%w_%-]+$",""))]=to;return true end}
function IsInGuild() return true end
local function flush()
    for i=1,8 do sim.flush() end
end
local function change(who,key,value)
    sim.G.setFlag({name=who,key=key,value=value})
    flush()
end
local now,who=sim.clock,"Sol-Forever"
sim.load()
local function peer(code,at,from)
    callback(who..":"..code..":"..at,"GUILD",from or "Pal-Forever")
end
peer("ninja",now-20)
peer("needy",now-18)
assert(sim.G.playerFlags(who))
change(who,"ninja",false)
assert(wire[who..":unninja:"..now]=="GUILD")
peer("ninja",now-1)
local red,amber=sim.G.playerFlags(who)
assert(not red and amber)
sim.clock=now+10
peer("ninja",now+1)
assert(not sim.G.playerFlags(who) and NeedForGreedPeers[who].ninja==now+1,"manual clear lost")
peer("unninja",now+2,"Sol-Forever")
assert(NeedForGreedPeers[who].ninja==now+1,"self-clear accepted")
peer("unninja",now+2)
peer("ninja",now+2)
assert(NeedForGreedPeers[who].ninja==-now-2,"clear must win ties")
peer("unneedy",now+3)
local visible=sim.G.visiblePeer(who)
assert(visible.wasninja==now+2 and visible.wasneedy==now+3 and not visible.ninja and not visible.needy)
callback("Unknown-Forever:unninja:"..now,"GUILD","Pal-Forever")
assert(not sim.G.visiblePeer("Unknown-Forever"))
peer("unninja",now+5)
assert(sim.G.visiblePeer(who).wasninja==now+2,"duplicate clear extended grace period")
sim.load()
peer("ninja",now+1)
assert(not sim.G.playerFlags(who))
change(who,"ninja",true)
peer("unninja",now+4)
assert(sim.G.playerFlags(who))
change(who,"ninja",false)
assert(not sim.G.playerFlags(who) and wire[who..":unninja:"..(now+11)])
local me="Iris-Forever"
change(me,"ninja",true)
change(me,"ninja",false)
assert(not NeedForGreedMarks[me])
local character="Fox"
function UnitName() return character end
function UnitGUID() return character end
sim.load()
change(me,"needy",true)
change(me,"needy",false)
assert(not NeedForGreedMarks[me] and not sim.G.canManage(me))
character="Major Flockup"
sim.load()
me=character.."-Forever"
assert(sim.G.canManage(me))
change(me,"ninja",true)
change(me,"ninja",false)
assert(wire[me..":unninja:"..(now+11)])
character="Zgonislaw Pudlowski"
sim.load()
assert(sim.G.canManage(character.."-Forever") and not sim.G.canManage("Fox-Forever"))
assert(sim.G.canManage("Iris-Elsewhere"))
local second=character.."-Forever"
change(second,"needy",true)
assert(select(2,sim.G.playerFlags(second)))
change(second,"needy",false)
assert(not select(2,sim.G.playerFlags(second)))
for _,source in ipairs({"Bob","Bob-Forever"}) do
    callback("Bob-Forever:ninja:"..now,"GUILD",source)
    callback("Bob-Forever:unneedy:"..now,"GUILD",source)
    assert(not NeedForGreedPeers["Bob-Forever"])
end
callback("Major Flockup-Forever:needy:"..now,"GUILD","Major Flockup-Forever")
assert(NeedForGreedPeers["Major Flockup-Forever"].needy==now)
callback("Major Flockup-Forever:unneedy:"..(now+1),"GUILD","Major Flockup-Forever")
assert(NeedForGreedPeers["Major Flockup-Forever"].needy==-now-1)
print("PASS shared clears, stale replays, ties, independent reasons, same-second actions, own alt guard and two test names")

local messages,played={},0
DEFAULT_CHAT_FRAME={AddMessage=function(_,msg,r,g,b) assert(r==1 and g<.4);messages[#messages+1]=msg end}
SOUNDKIT={RAID_WARNING=4}
function PlaySound(id) assert(id==4);played=played+1;return true,42 end
local member
function GetNumGroupMembers() return member and 2 or 0 end
function UnitName(u) if u=="player" then return character end return "Sol","Forever" end
function UnitGUID(u) if u=="player" then return character end return member end
local function roster(v) member=v;sim.fire("GROUP_ROSTER_UPDATE") end
sim.clock=now+11+7*86400-1
roster("id")
assert(#messages==1 and messages[1]:find("Previously flagged: ninja loot") and played==1)
roster(nil)
sim.clock=sim.clock+1
roster("id")
assert(#messages==1 and played==1 and not sim.G.visiblePeer(who))
print("PASS seven-day private prior warning, sound, expiry and clear without evidence")

local examples={"Zgonislaw Pudlowski","Major Flockup","Ninna Kitten","Reina Stormi","Gleli Lightoath","Glelo Lightoath"}
local control="Gleli Lightoathx-Forever"
local visit=987
NeedForGreedVisits[visit]={owner="alt",place=sim.zone,started=sim.clock-900,completed=sim.clock-400}
local last
for i=1,6 do
    local players={[control]={choice="Need",restricted=true}}
    for _,full in ipairs(examples) do
        players[full.."-Forever"]={choice="Need",restricted=i<=3}
    end
    last={autoEligible=true,at=sim.clock-800+i,visit=visit,place=sim.zone,owner="alt",players=players,
        winner=examples[i].."-Forever",unequipped=sim.clock-600}
    NeedForGreedDB[#NeedForGreedDB+1]=last
end
sim.G.changed()
NeedForGreedPrefs.enabled.frequentNeeds=true
for _,full in ipairs(examples) do
    local key=full.."-Forever"
    NeedForGreedCharacters[key]=full
    assert(sim.G.canManage(key) and not sim.G.testCharacter(full:match("^%S+").."-Forever"))
    assert(not sim.G.reputations()[key] and not sim.G.frequency(last,key))
    for _,drop in ipairs(NeedForGreedDB) do
        if drop.visit==visit then
            assert(not sim.G.needFlags(drop,key) and drop.players[key].choice=="Need")
        end
    end
    for reason in pairs(sim.G.reasonNames) do
        sim.G.setFlag({name=key,key=reason,value=true})
        assert(NeedForGreedMarks[key][reason]>0)
        sim.G.setFlag({name=key,key=reason,value=false})
        assert(NeedForGreedMarks[key][reason]<0)
    end
end
NeedForGreedCharacters[control]="alt"
assert(not sim.G.canManage(control) and sim.G.reputation(control) and sim.G.needFlags(last,control))
print("PASS six exact live-test names: manual actions allowed, no automatic flags, near-match protected")
character="Observer"
sim.clock=sim.clock+10
sim.load()
for _,full in ipairs(examples) do
    local key=full.."-Forever"
    assert(NeedForGreedMarks[key].manners<0,"lost manual clear")
    callback(key..":manners:"..sim.clock,"GUILD",key)
    assert(NeedForGreedPeers[key].manners==sim.clock)
    callback(key..":unmanners:"..(sim.clock+1),"GUILD",key)
    assert(NeedForGreedPeers[key].manners==-sim.clock-1)
end
sim.load()
for _,full in ipairs(examples) do
    assert(NeedForGreedPeers[full.."-Forever"].manners==-sim.clock-1,"lost peer revision")
end
print("PASS self-originated reports and clears from all six names survive reload")
