-- Drive the real shared scheduler; count actual server requests separately
-- from the host's priority requests. No DungeonJournal or BiS dependency.
local sim=dofile("tests/client.lua")
if not SwicUI.inspect then return end
local count,near,worn=0,false,700
local sent={}
function GetNumGroupMembers() return count end
function UnitName(unit) return unit=="player" and "Iris" or "Ash" end
function UnitGUID(unit) return unit=="player" and "Player-01" or "B" end
function UnitLevel() return 40 end
function CanInspect(unit) return unit=="party1" and near end
function GetInventoryItemID(_,slot) if slot==1 then return worn end end
function GetInventoryItemLink(_,slot) if slot==1 then return "|Hitem:"..worn.."|h[Cap]|h" end end
function NotifyInspect(unit)
    assert(unit=="party1")
    assert(not sent[#sent] or sim.clock-sent[#sent]>=60,"repeated inspection within a minute")
    sent[#sent+1]=sim.clock
end
local function advance(n)
    for i=1,n do sim.clock=sim.clock+1; sim.flush() end
end
local function roll(i)
    sim.links[i]="|Hitem:"..(800+i).."|h[Helmet]|h"
    sim.fire("START_LOOT_ROLL",i)
    return NeedForGreedDB[#NeedForGreedDB]
end
local function gain(d)
    return sim.G.tooltipRoster(d).players["Ash-Forever"].gain
end
local function close(d)
    sim.fire("CHAT_MSG_LOOT","Ash has selected Greed for: "..d.link)
    sim.fire("CHAT_MSG_LOOT","Ash won: "..d.link)
    assert(d.winner=="Ash-Forever")
end

sim.kind="none"
SwicUIInspectDB={}
sim.load()
function sim.G.estimate(link,profile)
    return tonumber(link:match("item:(%d+)"))-tonumber(profile.gear[1]:match("item:(%d+)"))
end
count=2
sim.fire("GROUP_ROSTER_UPDATE")
advance(5)
assert(#sent==0)
near=true
advance(1)
assert(#sent==1,"did not inspect a new member before entering the dungeon")
sim.fire("INSPECT_READY","B")
assert(SwicUI.inspect.get("B").gear[1]:find("item:700"))
near=false
sim.kind="party"
sim.fire("PLAYER_ENTERING_WORLD",false,false)
local cached=roll(1)
assert(gain(cached)==101,"lost the out-of-range snapshot")
close(cached)
local scanner=SwicUI.inspect
-- A later reservation (e.g. a post-win check) blocks ordinary polling.
-- An open roll needs the stale gear refreshed now, not at that deadline.
local later={}
scanner.request(later,"B",sim.clock+100)
advance(61)
local requests,original,tokens=0,scanner.request,{}
function scanner.request(token,guid,due)
    if guid=="B" and not tokens[token] then
        tokens[token]=true
        requests=requests+1
    end
    return original(token,guid,due)
end
near=true
local a,b,c=roll(2),roll(3),roll(4)
assert(gain(a)==102 and gain(b)==103 and gain(c)==104)
advance(1)
assert(#sent==2,"open rolls did not prioritize an eligible inspection")
assert(requests==1,"overlapping rolls need only one priority request per player")
worn=791
sim.fire("INSPECT_READY","B")
assert(gain(a)==11 and gain(b)==12 and gain(c)==13,"a live roll missed the shared update")
assert(gain(cached)==101,"closed roll was re-scored")
local fresh=roll(5)
assert(gain(fresh)==14 and requests==1)
advance(59)
assert(#sent==2)
advance(1)
assert(#sent==3,"the later check should still run once the cooldown expires")
sim.fire("INSPECT_READY","B")
close(a); close(b); close(c); close(fresh)
print("PASS pre-dungeon range polling, one refresh for three rolls, frozen history and later inspection")

-- Two active rolls share the reservation; neither voting nor closing one
-- should drop it. Closing the last must leave any other subscriber alone.
near=false
advance(60)
local other={}
original(other,"B",sim.clock+35)
local x,y=roll(6),roll(7)
sim.fire("CHAT_MSG_LOOT","Ash has selected Greed for: "..x.link)
assert(requests==2)
close(x)
near=true
advance(1)
assert(#sent==4)
sim.fire("INSPECT_READY","B")
close(y)
near=false
advance(60)
original(other,"B",sim.clock+35)
local z=roll(8)
close(z)
near=true
advance(5)
assert(requests==3 and #sent==4,"closed priority overrode a later inspection")
advance(30)
assert(#sent==5)
sim.fire("INSPECT_READY","B")

-- A departing character cannot leave a priority request behind.
near=false
advance(60)
roll(9)
assert(requests==4)
count=0
sim.fire("GROUP_ROSTER_UPDATE")
count=2
sim.fire("GROUP_ROSTER_UPDATE")
local abandoned=roll(10)
assert(requests==5)
sim.clock=sim.clock+241
sim.flushSlow()
original(other,"B",sim.clock+30)
near=true
advance(4)
assert(#sent==5 and not sim.G.tooltipRoster(abandoned).players["Ash-Forever"])
-- A new roll can request again. A manual inspection and combat both pause it.
InspectFrame={IsShown=function() return true end}
local final=roll(11)
advance(3)
assert(requests==6 and #sent==5)
InspectFrame=nil
function InCombatLockdown() return true end
advance(3)
assert(#sent==5)
function InCombatLockdown() return false end
advance(1)
assert(#sent==6)
sim.fire("INSPECT_READY","B")
assert(gain(final)==20)
print("PASS shared priority cleanup, group changes, timeout, manual inspection and combat")
close(final)

-- A roll that opens just before the cooldown ends must not wait for a
-- later gear check. Keep that priority if the roll stays open another minute.
original(other,"B",sim.clock+150)
advance(59)
local boundary=roll(12)
assert(#sent==6 and gain(boundary)==21)
advance(1)
assert(#sent==7,"a snapshot became stale during the roll but didn't refresh")
worn=800
sim.fire("INSPECT_READY","B")
assert(gain(boundary)==12)
advance(59)
assert(#sent==7)
advance(1)
assert(#sent==8,"ongoing roll lost priority")
sim.fire("INSPECT_READY","B")
close(boundary)
print("PASS eligibility during a roll, sustained refresh and 60-second minimum")

-- In a full party a burst of three drops should produce four staggered
-- reads, not twelve. One teammate doesn't come into range until later.
count=5
local seen,last={},sent[#sent]
function UnitName(unit) return unit=="player" and "Iris" or unit end
function UnitGUID(unit) return unit=="player" and "Player-01" or "new-"..unit end
function CanInspect(unit) return unit~="party4" or near end
function NotifyInspect(unit)
    assert(unit~="player" and not seen[unit] and CanInspect(unit))
    assert(not last or sim.clock-last>=3,"burst of server requests")
    last,seen[unit]=sim.clock,true
end
near=false
sim.fire("GROUP_ROSTER_UPDATE")
local first=roll(13)
advance(1)
roll(14)
advance(1)
roll(15)
assert(not next(seen),"group change bypassed global spacing")
advance(1)
assert(seen.party1)
sim.fire("INSPECT_READY",UnitGUID("party1"))
advance(3)
assert(seen.party1 and seen.party2)
sim.fire("INSPECT_READY",UnitGUID("party2"))
advance(3)
assert(seen.party3 and not seen.party4)
sim.fire("INSPECT_READY",UnitGUID("party3"))
advance(5)
assert(not seen.party4)
near=true
advance(1)
assert(seen.party4)
sim.fire("INSPECT_READY",UnitGUID("party4"))
advance(35)
for i=1,4 do assert(sim.G.tooltipRoster(first).players["party"..i.."-Forever"].gain==13) end
print("PASS full party, staggered server requests, three drops and delayed range")
