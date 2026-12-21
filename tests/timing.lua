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
