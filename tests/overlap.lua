local sim = dofile("tests/client.lua")
local db, G = NeedForGreedDB,sim.G
local function link(id) return "|Hitem:"..id.."::::::::60:|h[Test drop]|h" end
local function winner(name,choice)
    return {playerName=name,state=choice,roll=68,isWinner=true}
end
local function drop(key,id,person)
    return {lootListKey=key,itemHyperlink=link(id),startTime=C_LootHistory.GetLootHistoryTime(),
        rollInfos={person},winner=person}
end
local rex,sol = winner("Rex",3),winner("Sol",0)
for i=1,2 do
    sim.links[i]=link(1)
    sim.fire("START_LOOT_ROLL",i)
end
sim.fire("CHAT_MSG_LOOT","Rex has selected Greed for: "..link(1))
sim.fire("CHAT_MSG_LOOT","Sol has selected Need for: "..link(1))
sim.drops[2],sim.drops[1]=drop(2,1,sol),drop(1,1,rex)
sim.fire("LOOT_HISTORY_UPDATE_DROP",20,2)
sim.fire("LOOT_HISTORY_UPDATE_DROP",20,1)
assert(#db==2 and #G.order(db[1])==1 and #G.order(db[2])==1,"leaked participant across identical drops")
sim.fire("CHAT_MSG_LOOT","Sol has selected Need for: "..link(1))
sim.fire("CHAT_MSG_LOOT","Rex won: "..link(1))
sim.fire("CHAT_MSG_LOOT","Sol won: "..link(1))
local stats=G.query(db,"Players","rex")[1]
assert(#db==2 and stats.both.n==1 and stats.both.wins==1 and #G.query(db,"Players","sol lost")==0)
print("PASS reversed identical native drops and late announcements")
sim.fire("START_LOOT_ROLL",3)
sim.flush()
sim.flush()
sim.zone="Westfall"
sim.links[3]=link(2)
sim.flush()
assert(#db==3 and db[3].place=="The Deadmines","delayed START_LOOT_ROLL lost or attributed to wrong zone")
sim.fire("LOOT_HISTORY_UPDATE_DROP",23,4)
sim.flush()
sim.flush()
sim.drops[4]=drop(4,3,rex)
sim.flush()
assert(#db==4 and db[4].winner=="Rex-Forever","delayed native cache lost")
sim.fire("START_LOOT_ROLL",5)
for i=1,10 do sim.flush() end
sim.links[5]=link(4)
sim.flush()
assert(#db==4,"item link retry must be bounded")
print("PASS delayed start and history caches, bounded retry, original zone")
