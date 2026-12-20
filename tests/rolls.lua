local sim = dofile("tests/client.lua")
local G, db = sim.G, NeedForGreedDB
local function item(id,name) return "|cff0070dd|Hitem:"..id.."::::::::60:|h["..name.."]|h|r" end
local axe,gem = item(5194,"Taskmaster Axe"),item(1206,"Moss Agate")
local function chat(text) sim.fire("CHAT_MSG_LOOT",text) end
local iris, rex, sol = "Iris-Forever", "Rex-Forever", "Sol-Other"
chat("You receive loot: "..gem)
chat("loot")
chat(sim.secret)
assert(#db==0)
sim.links[1] = axe
sim.fire("START_LOOT_ROLL",1)
sim.fire("START_LOOT_ROLL",1)
chat("You have selected Need for: "..axe)
chat("|Hplayer:Rex:42|h[Rex]|h has selected Greed for: "..axe)
chat("Sol-Other automatically passed on: "..axe.." because he cannot loot that item.")
chat("Need Roll - 76 for "..axe.." by Iris")
chat("Greed Roll - 98 for "..axe.." by Rex")
sim.zone="Stormwind"
chat("You won: "..axe)
assert(#db==1 and db[1].place=="The Deadmines" and db[1].winner==iris)
assert(db[1].players[iris].roll==76 and db[1].players[rex].roll==98)
assert(G.outcome(db[1],sol)=="Passed" and G.outcome(db[1],rex)=="Lost")
assert(G.order(db[1])[1]==iris and G.order(db[1])[3]==sol)
assert(#G.query(db,"Wins","taskmaster iris",nil)==1 and #G.query(db,"Wins","rex",nil)==0)
assert(#G.query(db,"Ledger","rex need",nil)==0 and #G.query(db,"Ledger","rex greed lost #5194",nil)==1)
assert(#G.query(db,"Ledger","[.*",nil)==0)
assert(#G.query(db,"Ledger","from:2020-01-01 to:2029-12-31",nil)==1)
assert(#G.query(db,"Ledger","from:2030-01-01",nil)==0)
print("PASS chat, player links, realm names, roll numbers, dungeon at start, same-player filters")
sim.clock=sim.clock+20
sim.kind="none"
chat("You passed on: "..gem)
chat("Rex passed on: "..gem)
chat("Everyone passed on: "..gem)
assert(#db==2 and db[2].allPassed and db[2].place=="Westfall")
sim.clock=sim.clock+10
sim.kind=nil
chat("Iris has selected Greed for: "..gem)
chat("Rex won with Greed (90): "..gem)
assert(#db==3 and db[3].winner==rex and db[3].players[rex].roll==90)
sim.clock=sim.clock+10
chat("You have selected Need for: "..gem)
chat("Rex has selected Need for: "..gem)
chat("Rex won: "..gem)
sim.clock=sim.clock+10
chat("You have selected Need for: "..gem)
assert(G.outcome(db[5],iris)=="Unresolved")
local s = G.query(db,"Players","iris")[1]
assert(s.Need.n==2 and s.Need.wins==1 and s.Greed.n==1 and s.Greed.wins==0 and s.passes==1)
assert(G.rate(s.Need)=="50%" and G.rate(s.Greed)=="0%" and G.rate(s.both)=="33%")
assert(G.rate(G.query(db,"Players","sol")[1].both)=="—")
assert(#G.query(db,"Players","")==3 and #G.query(db,"Wins","")==3)
print("PASS all passed, no-spam win, unresolved, denominators and weighted 1/3 combined rate")
sim.clock=sim.clock+300
sim.zone="The Deadmines"
sim.links[2],sim.links[3]=axe,axe
sim.fire("START_LOOT_ROLL",2)
sim.fire("START_LOOT_ROLL",3)
local function roll(name,state,n) return {playerName=name,state=state,roll=n} end
local a,b=roll("Iris",1,74),roll("Rex",0,74)
sim.drops[1]={lootListKey=1,itemHyperlink=axe,startTime=C_LootHistory.GetLootHistoryTime(),
    rollInfos={a,b,roll("Dan",3,96),roll("Ann",4),roll("Joe",5)},currentLeader=b,isTied=true}
sim.drops[2]={lootListKey=2,itemHyperlink=axe,startTime=C_LootHistory.GetLootHistoryTime(),
    rollInfos={roll("Rex",5)},allPassed=true}
sim.fire("LOOT_HISTORY_UPDATE_ENCOUNTER",111)
assert(#db==7 and not db[6].winner and db[7].allPassed)
assert(db[6].players[iris].choice=="Need" and not db[6].players["Ann-Forever"].choice)
assert(G.order(db[6])[1]==iris)
a.isWinner=true
sim.drops[1].winner=a
sim.fire("LOOT_HISTORY_UPDATE_DROP",111,1)
sim.flush()
assert(#db==7 and db[6].winner==iris and db[6].boss=="Edwin VanCleef")
assert(#G.query(db,"Wins","vancleef")==1)
sim.load()
sim.fire("LOOT_HISTORY_UPDATE_DROP",111,1)
assert(#db==7 and db[6].winner==iris)
sim.fire("LOOT_HISTORY_CLEAR_HISTORY")
assert(#db==7)
sim.fire("LOOT_HISTORY_UPDATE_DROP",222,3)
sim.drops[3]={lootListKey=3,itemHyperlink=gem,startTime=C_LootHistory.GetLootHistoryTime(),
    rollInfos={roll(sim.secret,0,14),roll("Rex",3,28),roll("Joe",3,44)},winner=roll("Joe",3,44)}
sim.flush()
assert(#db==8 and #G.order(db[8])==2 and db[8].players[rex].roll==28)
print("PASS native snapshots, identical drops, off-spec, no-roll, tie, cache retry, reload and privacy")
LOOT_ROLL_NEED="|HlootHistory:%d|h[Beute]|h: %2$s für %1$s"
LOOT_ROLL_WON="%2$s wurde gewonnen von %1$s"
sim.load()
local event=sim.G.parse("|HlootHistory:33|h[Beute]|h: "..axe.." für Clara")
assert(event.name=="Clara" and event.choice=="Need" and event.history=="33" and not event.roll)
assert(sim.G.parse(axe.." wurde gewonnen von Clara").name=="Clara")
print("PASS reordered localized formats and history link IDs")
