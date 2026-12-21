local sim=dofile("tests/client.lua")
local function enter(place,kind,ghost)
    sim.zone,sim.kind,sim.ghost=place,kind or "party",ghost
    sim.fire("PLAYER_ENTERING_WORLD",false,false)
    sim.flush()
end
local function drop(id)
    sim.links[id]="|Hitem:"..id.."|h[Gem "..id.."]|h"
    sim.fire("START_LOOT_ROLL",id)
    sim.flush()
end
local function row(key)
    return sim.wow.find(function(f)
        return f.data and f.data.key==key and f:GetParent()==NeedForGreedSettingsPanel.viewport:GetScrollChild()
    end)
end
local db=NeedForGreedDB
local name=sim.zone
drop(1)
local first=db[1]
sim.clock=sim.clock+5
enter("Westfall","none",true)
enter(name)
sim.load()
drop(2)
assert(first.visit and db[2].visit==first.visit and #NeedForGreedVisits==1)
-- Loot history can arrive in a different order than the underlying drops.
first.at=sim.clock+2
sim.clock=sim.clock+20
enter("Westfall","none")
INSTANCE_RESET_SUCCESS="%s has been reset."
sim.fire("CHAT_MSG_SYSTEM",name.." has been reset.")
INSTANCE_RESET_SUCCESS=nil
enter(name)
drop(3)
assert(db[3].visit~=first.visit and #NeedForGreedVisits==2)
enter("The Stockade")
assert(#NeedForGreedVisits==3)
sim.load()
assert(#NeedForGreedVisits==3)
SlashCmdList.NEEDFORGREED("dungeons")
assert(row("visit1").data.name=="The Stockade" and row("visit1").data.value=="Current")
assert(row("visit2").data.name==name and row("visit2").data.value=="1 drop")
row("visit3"):Click()
assert(row("drop1").data.drop==first and row("drop2").data.drop==db[2])
row("drop1"):Click()
assert(row("drop0").data.drop==first)
local function back()
    sim.wow.find(function(f) return f.text and f.text:find("Back to",1,true) end):GetParent():Click()
end
back()
assert(row("drop2").data.drop==db[2])
back()
row("visit1"):Click()
drop(4)
assert(row("drop1").data.drop==db[4])
back()
enter("Westfall","none")
drop(5)
assert(not db[5].visit)
local legacy={place=name,at=sim.clock-6000,link="|Hitem:601|h[Older]|h",players={}}
db[#db+1]=legacy
sim.load()
SlashCmdList.NEEDFORGREED("dungeons")
assert(row("visit4").data.name==name and row("visit4").data.detail:find("Earlier",1,true))
row("visit4"):Click()
assert(row("drop1").data.drop==legacy)
print("PASS dungeon visit order, re-entry, corpse run, reload, empty runs, live refresh, nested back and legacy loot")

-- Unclassified historical zones stay searchable, not listed as dungeons.
db[#db+1]={place="Outdoors",at=sim.clock-6000,link=legacy.link,players={}}
assert(#sim.G.visits(db,"Outdoors")==0)
C_EventUtils={IsEventValid=function(event) return event=="LFG_COMPLETION_REWARD" end}
sim.load()
sim.clock=sim.clock+300
enter("Uldaman")
local id=sim.G.currentVisit
local start=sim.clock
SlashCmdList.NEEDFORGREED("dungeons")
local bar=sim.wow.find(function(b)
    return b:IsVisible() and b.scripts.OnUpdate and b:GetHeight()==44
end)
sim.clock=start+3832
bar:Fire("OnUpdate",1)
local target=date("%Y-%m-%d  %H:%M",start)..date(" - %H:%M",sim.clock).."  ·  01:03:52"
assert(row("visit1").data.detail==target,row("visit1").data.detail)
sim.fire("LFG_COMPLETION_REWARD")
sim.clock=sim.clock+5
sim.fire("LFG_COMPLETION_REWARD")
enter("The Stockade")
assert(NeedForGreedVisits[id].completed==start+3832)
assert(row("visit2").data.detail==target)
local key=23
sim.drops[key]={lootListKey=key,itemHyperlink="|Hitem:880|h[Late]|h",
    startTime=C_LootHistory.GetLootHistoryTime()-15000,allPassed=true}
sim.fire("LOOT_HISTORY_UPDATE_DROP",12,key)
assert(db[#db].place=="Uldaman" and db[#db].visit==id)
assert(#sim.G.visitDrops(db,sim.G.currentVisit)==0)
sim.clock=sim.clock+77
enter("Westfall","none")
assert(row("visit1").data.detail:find("00:01:17",1,true))
C_EventUtils=nil
print("PASS late loot, current clock, completed and exit times, unknown older zones")

-- Keep a late native result in the instance during a corpse run.
sim.clock=sim.clock+1000
sim.map=99999 -- mock map, not a client ID
enter("The Drowned City")
local city=sim.G.currentVisit
sim.clock=sim.clock+25
enter("Westfall","none",true)
sim.drops[35]={lootListKey=35,itemHyperlink="|Hitem:880|h[Late]|h",
    startTime=C_LootHistory.GetLootHistoryTime()-6500,allPassed=true}
sim.fire("LOOT_HISTORY_UPDATE_DROP",12,35)
sim.flush()
assert(db[#db].visit==city and db[#db].place=="The Drowned City","lost loot while returning")
enter("The Drowned City")
local stamp=date("%Y-%m-%d",sim.clock)
local list=sim.G.visits(db,"from:"..stamp.." to:"..stamp.." drowned iris")
assert(#list==1 and list[1].id==city)
assert(row("visit1").data.texture:find("DrownedCity",1,true))
sim.clock=sim.clock+86400
enter("Westfall","none")
local ended=date("%m-%d %H:%M",sim.clock)
assert(row("visit1").data.detail:find(ended,1,true))
sim.map=36
enter("Les Mortemines")
assert(row("visit1").data.texture:find("DEADMINES",1,true))
assert(row("visit2").data.texture:find("DrownedCity",1,true))
print("PASS portraits, corpse-run snapshots, compound range searches and overnight dates")
assert(sim.G.portrait("Une autre langue",99999):find("DrownedCity",1,true))
assert(sim.G.portrait("Uncharted",12345):find("LFGICON-DUNGEON",1,true))
