local sim=dofile("tests/client.lua")
local me,alias,other="Iris-Forever","Iris Azure-Forever","Iris Azure-Other"
local db=NeedForGreedDB
local function old(i,score,aliasScore,full)
    local d={place=sim.zone,at=sim.clock,owner=UnitGUID("player"),winner=full or alias,
        link="|Hitem:"..i.."|h[Gem]|h",players={
            [me]={choice="Need",roll=score,class="HUNTER"},
            [full or alias]={choice="Need",roll=aliasScore},
            [other]={choice="Need",roll=score,class="HUNTER"}}}
    db[#db+1]=d
    return d
end
local cloak=old(1,18,18)
local conflict=old(2,33,11)
old(3,99,99)
local tie=old(4,42,42,"Iris Blue-Forever")
sim.load()
assert(cloak.winner==me and not cloak.players[alias] and cloak.players[other])
assert(conflict.players[alias] and tie.players["Iris Blue-Forever"])
assert(#sim.G.order(cloak,true)==2)
local id=7
local d={lootListKey=id,itemHyperlink="|Hitem:7|h[New]|h",startTime=C_LootHistory.GetLootHistoryTime(),
    rollInfos={{playerGUID=UnitGUID("player"),playerName="Iris Azure",playerClass="HUNTER",state=0,roll=91},
        {playerGUID="Different",playerName="Iris Blue",playerClass="HUNTER",state=0,roll=91}}}
sim.drops[id]=d
sim.fire("LOOT_HISTORY_UPDATE_DROP",1,id)
sim.fire("CHAT_MSG_LOOT","Iris Azure has selected Need for: "..d.itemHyperlink)
assert(db[#db].players[me] and not db[#db].players[alias] and db[#db].players["Iris Blue-Forever"])
sim.flush()
print("PASS surname, repeated matching self scores, realm, tied third party and explicit identity")
-- A separately delivered winner may lack the self GUID present in the roster.
local reload=dofile("tests/client.lua")
local s=reload
local name="Iris Azure"
s.drops[77]={lootListKey=77,itemHyperlink="|Hitem:77|h[New]|h",startTime=C_LootHistory.GetLootHistoryTime(),
    winner={playerName=name},rollInfos={{playerGUID=UnitGUID("player"),playerName=name,playerClass="HUNTER",state=0,roll=96}}}
s.fire("LOOT_HISTORY_UPDATE_DROP",1,77)
s.flush()
local saved=NeedForGreedDB[#NeedForGreedDB]
assert(saved.winner==me and saved.players[saved.winner])
SlashCmdList.NEEDFORGREED("wins")
s.load()
s.fire("CHAT_MSG_LOOT","Iris Azure has selected Need for: |Hitem:303|h[Later]|h")
assert(NeedForGreedDB[#NeedForGreedDB].players[me],"lost identity across reload")
