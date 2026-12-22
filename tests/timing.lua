local sim=dofile("tests/client.lua")
local function fire(event,...) sim.fire(event,...); sim.flush(); sim.flush() end
local function enter(map,ghost)
    sim.kind,sim.zone,sim.map,sim.ghost=map and "party" or "none",map and "The Deadmines" or "Westfall",map,ghost
    fire("PLAYER_ENTERING_WORLD",false,false)
    return sim.G.currentVisit
end
local function after(n) sim.clock=sim.clock+n end
local function drop(i)
    sim.links[i]="|Hitem:"..i.."|h[Item]|h"
    fire("START_LOOT_ROLL",i)
    return NeedForGreedDB[#NeedForGreedDB]
end
local logs={}
local current
ForeverDungeonJournal_NS={RunLog={
    Current=function() return current end,Runs=function() return logs end}}
INSTANCE_RESET_SUCCESS="%s has been reset."
local start=sim.clock
local id=enter(36)
local v=NeedForGreedVisits[id]
after(35)
current={map=36,id=4,created=sim.clock,firstKill=sim.clock,kills={}}
logs[1]=current
fire("PARTY_KILL")
assert(v.firstKill==sim.clock)
after(60)
fire("ENCOUNTER_END",12,"Boss",0,0,0)
assert(not v.finalKill)
fire("BOSS_KILL",12,"Boss")
current=nil
enter(nil,true)
after(90)
current=logs[1]
assert(enter(36)==id)
current=nil
enter(nil)
after(540)
fire("CHAT_MSG_SYSTEM","The Deadmines could not be reset.")
sim.load()
current=logs[1]
assert(enter(36)==id)
after(150)
current.kills={{t=sim.clock,b="Captain",f=1}}
fire("BOSS_KILL",80,"Captain")
assert(v.finalKill==sim.clock and v.finalKill-v.firstKill==840)
after(80)
SlashCmdList.NEEDFORGREED("dungeons")
local function currentRow()
    return sim.wow.find(function(f) return f.data and f.data.key=="visit1" end).data
end
assert(currentRow().detail:find("00:14:00",1,true))
assert(currentRow().tip:find("DungeonJournal: first kill to final boss",1,true))
current=nil
enter(nil)
fire("CHAT_MSG_SYSTEM","The Deadmines has been reset.")
local nextID=enter(36)
assert(nextID~=id)
after(10)
current=logs[1]
fire("PARTY_KILL")
assert(not NeedForGreedVisits[nextID].firstKill)
assert(currentRow().tip:find("Zone timing",1,true))
ForeverDungeonJournal_NS.RunLog.Current=function() error("changed API") end
fire("PARTY_KILL")
ForeverDungeonJournal_NS={RunLog={Current=true,Runs=42}}
fire("BOSS_KILL",3,"Other")
ForeverDungeonJournal_NS=nil
local first=drop(1)
enter(nil)
after(200)
assert(enter(36)==nextID)
local second=drop(2)
enter(nil)
after(90)
assert(enter(36)==nextID)
fire("ENCOUNTER_END",3,"Other",0,0,1)
assert(sim.G.currentVisit~=nextID and second.visit==sim.G.currentVisit and first.visit==nextID)
local third=sim.G.currentVisit
enter(nil)
after(100)
fire("CHAT_MSG_SYSTEM","Something else has been reset.")
assert(enter(36)==third)
enter(nil)
INSTANCE_RESET_SUCCESS="%1$s wurde zurückgesetzt."
fire("CHAT_MSG_SYSTEM","The Deadmines wurde zurückgesetzt.")
assert(enter(36)~=third)
INSTANCE_RESET_SUCCESS=nil
local previous=sim.G.currentVisit
enter(nil)
after(1801)
assert(enter(36)~=previous,"stale outside visit reused")
local created=sim.clock
ForeverDungeonJournal_NS={RunLog={Current=function() return {id=7,map=36,created=created,
    firstKill=created,kills={},completed=false} end}}
fire("PARTY_KILL")
local v1=sim.G.currentVisit
NeedForGreedVisits[v1].serverStarted=nil -- legacy identified visit
after(60)
enter(nil)
after(5)
assert(enter(36)==v1)
after(10)
ForeverDungeonJournal_NS.RunLog.Current=function() return {id=8,map=36,created=sim.clock,
    firstKill=sim.clock,kills={},completed=true,finalKill=sim.clock} end
fire("BOSS_KILL",8)
assert(sim.G.currentVisit~=v1 and NeedForGreedVisits[sim.G.currentVisit].finalKill==sim.clock)
ForeverDungeonJournal_NS=nil
print("PASS guarded kill clock, repair, ghost, failed reset, repeat boss and localized reset confirmation")

-- A server/local offset can change across reload. The saved journal identity
-- proves this is the same visit even when the newly converted start predates it.
sim.owner="Player-01"
sim.kind,sim.zone,sim.map,sim.difficulty,sim.ghost="party","The Drowned City",2970,0,false
sim.clock=1797947677
GetServerTime=function() return 1797948019 end
NeedForGreedDB={}
NeedForGreedVisits={{owner=sim.owner,name="Iris-Forever",place=sim.zone,map=2970,difficulty=0,
    started=1797947207,firstKill=1797947501,logID=20,logCreated=1797947500}}
NeedForGreedPrefs.dungeon={place=sim.zone,map=2970,difficulty=0,first=1,started=1797947207,visit=1}
local run={map=2970,id=20,created=1797947500,firstKill=1797947500,firstTrash=1797947500,kills={}}
ForeverDungeonJournal_NS={RunLog={Current=function() return run end}}
sim.load()
assert(#NeedForGreedVisits==1 and sim.G.currentVisit==1,"reload duplicated matching visit")
assert(NeedForGreedVisits[1].firstKill==1797947158,"reload failed to restore server-clock elapsed time")
SlashCmdList.NEEDFORGREED("dungeons")
assert(currentRow().detail:find("00:08:39",1,true),currentRow().detail)
-- Exact identity, not a nearby timestamp or a reused numeric ID, grants the
-- clock-offset exception. A stale or malformed run must not overwrite a visit.
local restored=NeedForGreedVisits[1]
run={map=2970,id=20,created=1797947499,firstKill=1797947499,kills={}}
fire("PARTY_KILL")
assert(restored.logCreated==1797947500 and restored.firstKill==1797947158)
run={map=2970,id=20,created=1797947500,firstKill=1797947500,startedAt="bad",kills={}}
fire("PARTY_KILL")
assert(restored.firstKill==1797947158)
run={map=2970,id=20,created=1797947500,firstKill=1797947500,startedAt=1797947490,kills={}}
fire("PARTY_KILL")
assert(restored.firstKill==1797947158,"start predating run creation accepted")
-- FDJ Speed prefers startedAt, then firstTrash, then firstKill.
run={map=2970,id=20,created=1797947500,startedAt=1797947505,firstTrash=1797947510,
    firstKill=1797947515,kills={{t=1797947700,b="Final",f=1}},completed=true,finalKill=1797947750}
fire("PARTY_KILL")
assert(restored.firstKill==1797947163 and restored.finalKill==1797947358,
    "wrong FDJ start or marked final boss")

-- Do not attach an old journal from before a newly created visit, and save
-- the identity even when the previously persisted firstKill is unchanged.
NeedForGreedDB={}
NeedForGreedVisits={{owner=sim.owner,name="Iris-Forever",place=sim.zone,map=2970,difficulty=0,
    started=1797947600,serverStarted=1797947942,firstKill=1797947670}}
NeedForGreedPrefs.dungeon={place=sim.zone,map=2970,difficulty=0,first=1,started=1797947600,visit=1}
run={map=2970,id=31,created=1797947500,firstKill=1797947500,kills={}}
sim.load()
assert(not NeedForGreedVisits[1].logID and NeedForGreedVisits[1].firstKill==1797947670)
run={map=2970,id=32,created=1797948012,firstKill=1797948012,kills={}}
fire("PARTY_KILL")
assert(NeedForGreedVisits[1].logID==32 and NeedForGreedVisits[1].logCreated==1797948012)
print("PASS reload offset, identity guards, start priority and marked final boss")
-- Account-wide visits must never be updated from another character's journal.
local old=NeedForGreedVisits[1]
sim.owner="Player-02"
run={map=2970,id=32,created=1797948012,firstKill=1797948012,kills={}}
sim.load()
assert(sim.G.currentVisit~=1 and old.owner=="Player-01" and old.logID==32)
run={map=2970,id=33,created=1797948013,firstKill=1797948013,kills={}}
fire("PARTY_KILL")
assert(old.logID==32,"another character's visit was modified")

-- A shifted offset must not make a pre-entry journal look newer than the visit.
sim.owner="Player-01"
sim.clock=1797947919
GetServerTime=function() return 1797948019 end
NeedForGreedVisits={{owner=sim.owner,name="Iris-Forever",place=sim.zone,map=2970,difficulty=0,
    started=1797947600,serverStarted=1797947942}}
NeedForGreedPrefs.dungeon={place=sim.zone,map=2970,difficulty=0,first=1,started=1797947600,visit=1}
run={map=2970,id=55,created=1797947900,firstKill=1797947900,kills={}}
sim.load()
assert(not NeedForGreedVisits[1].logID,"old run attached after clock offset changed")
NeedForGreedVisits[1].serverStarted=nil
run={map=2970,id=56,created=1797948000,firstKill=1797948000,kills={}}
fire("PARTY_KILL")
assert(not NeedForGreedVisits[1].logID,"unidentified legacy visit guessed a run")
print("PASS changed-offset stale run and unidentified legacy fallback")
-- First observed journal after an unobserved exit/return is ambiguous: it
-- might be the first kill of the same run, so do not invent a split.
sim.clock=1797947919
NeedForGreedVisits={{owner=sim.owner,name="Iris-Forever",place=sim.zone,map=2970,difficulty=0,
    started=1797947600,serverStarted=1797947942}}
NeedForGreedPrefs.dungeon={place=sim.zone,map=2970,difficulty=0,first=1,started=1797947600,visit=1}
ForeverDungeonJournal_NS=nil
sim.load()
enter(nil)
after(1)
sim.kind,sim.zone,sim.map="party","The Drowned City",2970
fire("PLAYER_ENTERING_WORLD",false,false)
run={map=2970,id=57,created=1797948019,firstKill=1797948019,kills={}}
ForeverDungeonJournal_NS={RunLog={Current=function() return run end}}
fire("PARTY_KILL")
assert(sim.G.currentVisit==1 and #NeedForGreedVisits==1 and NeedForGreedVisits[1].logID==57)
print("PASS ambiguous first observation does not invent a reset")

-- Reproduce the reported row at 17:00:19. The Ledger has only seen 176
-- seconds, but FDJ restored a live run seen just before /reload.
sim.clock=1797947843
GetServerTime=function() return sim.clock end
NeedForGreedVisits={}
NeedForGreedPrefs.dungeon=nil
run={map=2970,id=20,created=1797947500,firstKill=1797947500,firstTrash=1797947500,
    lastSeen=1797947830,kills={{t=1797947697,b="Boss"}}}
sim.load()
fire("PLAYER_ENTERING_WORLD",false,true)
sim.clock=1797948019
SlashCmdList.NEEDFORGREED("dungeons")
assert(currentRow().detail:find("00:08:39",1,true),currentRow().detail)
assert(NeedForGreedVisits[1].started==1797947843,"FDJ duration changed loot attribution")
-- Do not resume the previous run on an ordinary zone-in, after a long
-- absence, or from a closed/outside run even on the same map.
for _,why in ipairs({"normal","old","closed","outside","other map"}) do
    NeedForGreedVisits={}
    NeedForGreedPrefs.dungeon=nil
    run.lastSeen=sim.clock-(why=="old" and 600 or 12)
    run.closed=why=="closed"
    run.outside=why=="outside" and {} or nil
    run.map=why=="other map" and 36 or 2970
    sim.load()
    fire("PLAYER_ENTERING_WORLD",false,why~="normal")
    assert(not NeedForGreedVisits[1].logID,why)
end
print("PASS 8:39 vs 2:56 and same-map reload exclusions")

-- First trash can be later than a boss. It must not turn an earlier
-- journal into a fresh run just because it falls inside the new visit.
NeedForGreedVisits={}
NeedForGreedPrefs.dungeon=nil
run={map=2970,id=61,created=sim.clock-300,firstKill=sim.clock-295,firstTrash=sim.clock,kills={}}
sim.load()
assert(not NeedForGreedVisits[1].logID,"old run with late trash attached on zone-in")
-- A pending return from the previous build only has a local timestamp.
local prior=NeedForGreedVisits[1]
prior.logID,prior.logCreated,prior.firstKill=61,sim.clock-300,sim.clock-295
after(80)
NeedForGreedPrefs.dungeon.back={at=sim.clock,left=sim.clock-30,first=1}
run={map=2970,id=62,created=sim.clock,firstKill=sim.clock,kills={}}
sim.load()
assert(sim.G.currentVisit==2 and prior.logID==61 and NeedForGreedVisits[2].logID==62,
    "pre-upgrade return kept previous run")
print("PASS first trash after entry and pre-upgrade pending returns")

-- A load screen showed difficulty 0 until /reload returned the real 1.
-- Both records still identify exactly the same DungeonJournal run.
ForeverDungeonJournal_NS=nil
sim.clock,sim.difficulty=1797951100,1
local me="Iris-Forever"
local a={owner=sim.owner,name=me,place=sim.zone,map=2970,difficulty=0,
    started=1797947207,firstKill=1797947501,logID=20,logCreated=1797947500,
    left=1797947843,bosses={[3474]=1797947697}}
local b={owner=sim.owner,name=me,place=sim.zone,map=2970,difficulty=1,
    started=1797947843,firstKill=1797947500,logID=20,logCreated=1797947500,
    bosses={[3475]=1797949212,[3476]=1797951078,[3511]=1797948830}}
local function restore()
    NeedForGreedVisits={a,b}
    NeedForGreedPrefs.dungeon={place=sim.zone,map=2970,difficulty=b.difficulty,first=3,started=b.started,visit=2}
    sim.load()
end
NeedForGreedDB={}
for i=1,3 do
    NeedForGreedDB[i]={at=i==3 and 1797949212 or 1797947697+i,owner=sim.owner,place=sim.zone,
        visit=i==3 and 2 or 1,link="|Hitem:"..i.."|h[Gem]|h",winner=me,autoEligible=true,
        players={[me]={choice="Need",roll=i}}}
end
restore()
local all=NeedForGreedDB
local seen=sim.G.visits(all,"drowned")
assert(#seen==1 and seen[1].id==2 and seen[1].count==3 and seen[1].started==a.started,
    "Drowned City split across reload")
SlashCmdList.NEEDFORGREED("dungeons")
assert(currentRow().detail:find("01:00:00",1,true) and currentRow().value=="Current",currentRow().detail)
for id=1,2 do
    local drops=sim.G.visitDrops(all,id,me)
    assert(#drops==3 and drops[1]==all[3] and drops[3]==all[1],"lost drops from a previous run link")
end
assert(all[1].visit==1 and all[3].visit==2 and a.left==b.started and a.bosses[3474] and not b.bosses[3474])
assert(not sim.G.frequency(all[3],me),"display repair invented a three-Need streak")
local wins,attempts=sim.G.dungeonNeeds(me)
assert(wins==3 and attempts==3,"drawer omitted the first half of the run")
for key,value in pairs({logID=21,logCreated=1797947499,map=33,difficulty=2,owner="Player-02",
    completed=a.left,finalKill=a.left,left=a.left-90}) do
    local old=a[key]
    a[key]=value
    restore()
    assert(#sim.G.visits(all,"")==2,key.." ignored")
    a[key]=old
end
-- If the saved suffix is the one with an unknown difficulty, filling it
-- from the client must not make the first half disappear.
a.difficulty,b.difficulty=1,0
restore()
assert(b.difficulty==1 and #sim.G.visits(all,"")==1,"lost link after resolving difficulty")
b.difficulty,b.left=0,sim.clock
local c={owner=sim.owner,place=sim.zone,map=2970,difficulty=1,started=b.left,logID=20,logCreated=1797947500}
NeedForGreedVisits[3]=c
assert(#sim.G.visits(all,"")==1 and #sim.G.visitDrops(all,3)==3,"1 to 0 to 1 split a visit")
c.difficulty=2
assert(#sim.G.visits(all,"")==3 and #sim.G.visitDrops(all,3)==0,"unknown bridged two known difficulties")
print("PASS joined historical visits, original links and isolated alert evidence")

-- A brief unknown must not erase the last positive difficulty or the
-- original loot boundary. A later *different* positive is a real change.
NeedForGreedVisits={a}
NeedForGreedDB={all[1],all[2]}
NeedForGreedPrefs.dungeon={place=sim.zone,map=2970,difficulty=0,first=1,started=a.started,visit=1}
a.left,a.difficulty=nil,0
sim.load()
assert(sim.G.currentVisit==1 and #NeedForGreedVisits==1 and a.difficulty==1,"0 to 1 split a visit")
sim.difficulty=0
fire("PLAYER_ENTERING_WORLD",false,true)
assert(sim.G.currentVisit==1 and NeedForGreedPrefs.dungeon.difficulty==1 and a.difficulty==1)
sim.difficulty=nil
fire("PLAYER_ENTERING_WORLD",false,true)
assert(sim.G.currentVisit==1 and a.difficulty==1,"lost known difficulty while loading")
sim.difficulty=1
NeedForGreedPrefs.dungeon.difficulty,a.difficulty=nil,nil
sim.load()
assert(sim.G.currentVisit==1 and a.difficulty==1,"nil to 1 split a visit")
sim.difficulty=2
fire("PLAYER_ENTERING_WORLD",false,false)
assert(sim.G.currentVisit==2 and #NeedForGreedVisits==2,"known difficulty change not separated")
print("PASS transient difficulty 0 and genuine difficulty change")
