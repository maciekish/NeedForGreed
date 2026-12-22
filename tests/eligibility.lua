local sim=dofile("tests/client.lua")
local size=3
function GetNumGroupMembers() return size end
local who="Bramble-Forever"
function C_Item.GetItemInfoInstant() return 1,"","","INVTYPE_CHEST",1,4,4 end
local function enter(kind,n)
    sim.kind,sim.zone,size=kind,kind.."-"..n,n
    sim.clock=sim.clock+10
    sim.fire("PLAYER_ENTERING_WORLD",false,false)
    sim.flush()
end
local function roll(age)
    local i=#NeedForGreedDB+1
    local p={playerName="Bramble",playerClass="PRIEST",state=0}
    sim.drops[i]={rollInfos={p},winner=p,lootListKey=i,startTime=C_LootHistory.GetLootHistoryTime()-(age or 0)*1000,
        itemHyperlink="|cnIQ3:|Hitem:"..i.."|h[Plate]|h|r"}
    sim.fire("LOOT_HISTORY_UPDATE_DROP",1,i)
    sim.flush()
    local d=assert(NeedForGreedDB[i])
    assert(d.winner==who and d.players[who].choice=="Need","lost ledger data")
    return d
end
local function finish(d)
    if d.visit then NeedForGreedVisits[d.visit].completed=sim.clock end
    sim.G.changed()
    return sim.G.reputations()[who]
end
for _,case in ipairs({{"party",3},{"party",0},{"party",2},{"raid",3},{"none",5},{"pvp",10},{"arena",5},{"scenario",5}}) do
    enter(unpack(case))
    local d
    for i=1,6 do
        d=roll()
        assert(not sim.G.needFlags(d,who),case[1].." group of "..case[2].." produced a warning")
        assert(not sim.G.frequency(d,who))
    end
    assert(not finish(d),"ineligible visit created a player report")
end
enter("party",3)
sim.fire("START_LOOT_ROLL",999)
size=4
sim.fire("GROUP_ROSTER_UPDATE")
sim.links[999]="|cnIQ3:|Hitem:999|h[Cold link]|h|r"
sim.flush()
assert(NeedForGreedDB[#NeedForGreedDB].rollID==999 and not NeedForGreedDB[#NeedForGreedDB].autoEligible)
enter("party",3)
roll()
sim.clock=sim.clock+5
size=4
sim.fire("GROUP_ROSTER_UPDATE")
assert(not sim.G.needFlags(roll(3),who),"backfilled trio counted after a fourth joined")
local early=roll(.5)
local chatLink="|cnIQ3:|Hitem:601|h[Chat only]|h|r"
sim.fire("CHAT_MSG_LOOT",LOOT_ROLL_NEED:format("Bramble",chatLink))
local chat=NeedForGreedDB[#NeedForGreedDB]
sim.links[602]="|cnIQ3:|Hitem:602|h[Lost context]|h|r"
sim.fire("START_LOOT_ROLL",602)
local restored=NeedForGreedDB[#NeedForGreedDB]
assert(restored.autoEligible)
size=3
sim.load()
size=4
sim.fire("GROUP_ROSTER_UPDATE")
sim.fire("CHAT_MSG_LOOT",LOOT_ROLL_NEED:format("Bramble",sim.links[602]))
assert(not early.autoEligible and not chat.autoEligible and not restored.autoEligible,
    "unknown start treated as eligible: late="..tostring(early.autoEligible)..", chat="..tostring(chat.autoEligible)..", reload="..tostring(restored.autoEligible))
-- Even if START fired late, an older native start rules the roll out.
local key=#NeedForGreedDB+1
sim.links[800]="|cnIQ3:|Hitem:"..key.."|h[Plate]|h|r"
sim.fire("START_LOOT_ROLL",800)
local started=NeedForGreedDB[key]
assert(started.autoEligible)
local p={playerName="Bramble",playerClass="PRIEST",state=0}
sim.drops[key]={rollInfos={p},winner=p,lootListKey=key,startTime=C_LootHistory.GetLootHistoryTime()-500,
    itemHyperlink=sim.links[800]}
sim.fire("LOOT_HISTORY_UPDATE_DROP",1,key)
assert(started.winner==who and not sim.G.needFlags(started,who),"late START overrode native timestamp")
sim.links[600]="|cnIQ3:|Hitem:600|h[Pending]|h|r"
sim.fire("START_LOOT_ROLL",600)
local pending=NeedForGreedDB[#NeedForGreedDB]
assert(pending.autoEligible)
size=3
sim.fire("GROUP_ROSTER_UPDATE")
size=4
sim.fire("GROUP_ROSTER_UPDATE")
sim.fire("CHAT_MSG_LOOT",LOOT_ROLL_NEED:format("Bramble",sim.links[600]))
assert(not pending.autoEligible and pending.players[who].choice=="Need","re-enabled a trio roll")
local first=roll()
assert(sim.G.needFlags(first,who))
assert(not finish(first),"ineligible Need counted towards the two-finding rule")
enter("raid",4)
local a,b=roll(),roll()
assert(a.visit and a.visit==b.visit and sim.G.needFlags(a,who))
size=3
sim.fire("GROUP_ROSTER_UPDATE")
roll()
size=4
sim.fire("GROUP_ROSTER_UPDATE")
local c=roll()
assert(not sim.G.frequency(c,who),"trio failed to break streak")
roll()
local last=roll()
local stats=assert(sim.G.frequency(last,who))
assert(stats.total==5 and stats.results==5 and stats.count==5)
local records=assert(finish(last))
assert(records[1].ninja and records[1].needy)
enter("none",0)
assert(sim.G.needFlags(a,who),"valid historical evidence lost when leaving raid")
for _,d in ipairs(NeedForGreedDB) do d.autoEligible=nil end
sim.G.changed()
assert(not sim.G.needFlags(a,who) and not sim.G.reputations()[who],"unverified legacy roll produced a flag")
NeedForGreedMarks[who]={ninja=sim.clock}
assert(sim.G.localChanges(who)==sim.clock,"manual flag suppressed outside a dungeon")
print("PASS four players including self, true dungeon/raid only, backfill, mixed groups, legacy and manual")
