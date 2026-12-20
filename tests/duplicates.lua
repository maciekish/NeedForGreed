local sim = dofile("tests/client.lua")
local db = NeedForGreedDB
sim.zone = "Scarlet Monastery"
local pants = "|cff1eff00|Hitem:7431::::::1931:812342:37|h[Twilight Pants of the Channeler]|h|r"
local penny = {playerName="Penny Cyllin",state=3,roll=81,isWinner=true}
local iris = {playerName="Iris",state=3,roll=37}
local function snapshot(key,start,link,who)
    sim.drops[key]={lootListKey=key,itemHyperlink=link or pants,startTime=start,
        rollInfos={iris,who or penny},winner=who or penny}
    sim.fire("LOOT_HISTORY_UPDATE_DROP",23,key)
end
local function send(text) sim.fire("CHAT_MSG_LOOT",text) end
local function start(id,link)
    sim.links[id]=link or pants
    sim.fire("START_LOOT_ROLL",id,60000)
end
local function now() return C_LootHistory.GetLootHistoryTime() end
start(8)
send("Iris has selected Greed for: "..pants)
local stamp=now()
sim.clock=sim.clock+16
snapshot(1,stamp)
assert(#db==1 and db[1].winner=="Penny Cyllin-Forever","delayed history created a duplicate")
sim.fire("LOOT_HISTORY_CLEAR_HISTORY")
snapshot(1,stamp)
sim.clock=sim.clock+6
send("Greed Roll - 37 for "..pants.." by Iris")
send("Penny Cyllin won: "..pants)
assert(#db==1,"late announcement or history replay logged a second drop")
start(8)
assert(#db==1,"repeated start after completion")
assert(sim.G.lifetime(db,"Iris-Forever",{})[1].Greed.n==1)
sim.load()
snapshot(1,stamp)
assert(#db==1,"snapshot after reload")
print("PASS one start, delayed native result, late chat, history clear and reload")

start(9)
send("Penny Cyllin won: "..pants)
assert(not db[2].winner,"late winner on a previous roll closed the next one")
sim.clock=sim.clock+1
snapshot(2,now(),pants,{playerName="Iris",state=3,roll=97,isWinner=true})
assert(#db==2 and db[1].rollID==8 and db[2].rollID==9 and db[2].winner=="Iris-Forever")
sim.clock=sim.clock+301
start(10)
local other=pants:gsub("1931:812342","1931:725123")
snapshot(3,now(),other)
assert(#db==4 and not db[3].winner,"different physical items merged")
sim.clock=sim.clock+300
start(11)
start(12)
local when=now()
sim.clock=sim.clock+12
snapshot(4,when)
snapshot(5,when)
assert(#db==6 and db[5].winner and db[6].winner,"concurrent identical drops collapsed or doubled")
print("PASS genuine repeat, different random item instances and overlapping identical rolls")

sim.clock=sim.clock+300
start(13)
send("Penny Cyllin has selected Greed for: "..pants)
send("Greed Roll - 81 for "..pants.." by Penny Cyllin")
send("Penny Cyllin won: "..pants)
assert(#db==7 and db[7].winner=="Penny Cyllin-Forever" and db[7].players[db[7].winner].roll==81)
print("PASS companion names with spaces in native and localized loot messages")

-- Forever emits chat history IDs equal to the native lootListKey. The
-- history clock is in milliseconds; the journal uses wall-clock seconds.
LOOT_ROLL_GREED_SELF="|HlootHistory:%d|h[Loot]|h: You have selected Greed for: %s"
sim.load()
local function choose(key)
    send("|HlootHistory:"..key.."|h[Loot]|h: You have selected Greed for: "..pants)
end
sim.clock=sim.clock+301
start(14)
choose(2001)
local t=sim.clock
snapshot(2001,now()-12)
assert(#db==8 and db[8].winner and db[8].at==t,"12 ms drift split a single roll")
sim.clock=sim.clock+301
start(15)
choose(2002)
local before=now()
sim.clock=sim.clock+29
snapshot(2002,before)
assert(#db==9 and db[9].winner,"late snapshot ignored or split")
sim.clock=sim.clock+301
start(16)
choose(2003)
start(17)
choose(2004)
local second={playerName="Bramble",state=3,isWinner=true,roll=73}
snapshot(2004,now()-14,pants,second)
snapshot(2003,now()-11)
assert(#db==11 and db[10].winner=="Penny Cyllin-Forever" and db[11].winner=="Bramble-Forever",
    "reversed history results mixed up identical rolls")
sim.clock=sim.clock+301
snapshot(2005,now()-240001)
assert(#db==11,"expired encounter was recorded")
snapshot(2006,now()-14)
choose(2006)
start(18)
assert(#db==12 and db[12].rollID==18 and db[12].at==sim.clock,"native-first duplicate or bad time units")
sim.clock=sim.clock+301
start(19)
choose(2007)
sim.clock=sim.clock+9
snapshot(2007,now())
assert(#db==13 and db[13].winner,"shared history ID must override time heuristic")
print("PASS millisecond loot clock and exact history keys, either order and reversed identical rolls")

sim.clock=sim.clock+301
snapshot(2008,now()-12000)
start(20)
assert(#db==14 and db[14].rollID==20,"native-first result with a 12-second age doubled")
sim.clock=sim.clock+3
start(21)
send("Penny Cyllin has selected Greed for: "..pants)
send("Penny Cyllin won: "..pants)
assert(#db==15 and db[15].winner=="Penny Cyllin-Forever","real consecutive winner was ignored")
print("PASS native-first delayed roll and a consecutive win by the same player")
