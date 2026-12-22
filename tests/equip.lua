local group={["Fenn-Forever"]={guid="M",class="HUNTER"},["Iris-Forever"]={guid="Player-01",class="HUNTER"}}
group["Pip-Forever"]={guid="P",class="PRIEST"}
group["Ash-Forever"]={guid="A",class="MAGE"}
local sim=dofile("tests/group.lua")(group)
local link="|cnIQ3:|Hitem:910::::::12:81|h[Azure Cap]|h|r"
local other="|Hitem:911|h[Gem]|h"
local wearing="|Hitem:910::::::13:19|h[Another Cap]|h"
function C_Item.GetItemInfoInstant(l) return 910,"","",l==other and "" or "INVTYPE_HEAD",1,4,1 end
local function result(kind,which)
    local n=#NeedForGreedDB+1
    local player={playerName="Fenn",playerGUID="M",playerClass="HUNTER",state=kind,roll=81}
    sim.drops[n]={winner=player,rollInfos={player},lootListKey=n,startTime=C_LootHistory.GetLootHistoryTime(),itemHyperlink=which or link}
    sim.fire("LOOT_HISTORY_UPDATE_DROP",1,n)
    sim.flush()
    return NeedForGreedDB[n]
end
local function inspect(guid,gear)
    sim.fresh(guid,{gear=gear,checked=sim.clock,at=sim.clock})
end
local greed=result(3)
local need=result(0)
local opened=NeedForGreedPanel.bar:GetScript("OnUpdate")
local requests=sim.requestsByToken
assert(requests[need.check].due==sim.clock+45 and not greed.check)
sim.clock=sim.clock+44
inspect("M",{[1]=wearing})
assert(not need.unequipped)
sim.clock=sim.clock+1
inspect("Q",{[1]=wearing})
sim.fresh("M",nil)
assert(not need.unequipped)
inspect("M",{})
assert(not need.unequipped and requests[need.check].due==sim.clock+60)
sim.clock=sim.clock+60
inspect("M",{[1]=wearing})
assert(need.unequipped and not greed.unequipped)
assert(NeedForGreedPanel.bar:GetScript("OnUpdate")==opened)
local row=sim.wow.find(function(r) return r.data and r.data.key=="drop1" end)
assert(row.warning and row.warning:IsVisible() and row.warning:GetScript("OnUpdate"))
row.warning:Fire("OnUpdate",.15)
assert(row.warning:GetAlpha()<1)
row.warning:Fire("OnUpdate",.8)
assert(not row.warning:GetScript("OnUpdate") and row.warning:GetAlpha()==1)
sim.G.changed()
sim.flush()
assert(not row.warning:GetScript("OnUpdate"),"redraw replayed pulse")
sim.clock=sim.clock+60
inspect("M",{[1]="|Hitem:910:123:::::12:81|h[Enchanted Azure Cap]|h"})
assert(not need.unequipped and need.equipped and not row.warning:IsShown())
assert(not result(0,other).check,"not equippable")
local leave=result(0)
assert(leave.check)
group["Fenn-Forever"]=nil
sim.fire("GROUP_ROSTER_UPDATE")
assert(not leave.check)
group["Fenn-Forever"]={guid="M",class="HUNTER"}
sim.fire("GROUP_ROSTER_UPDATE")
local late=result(4)
assert(not late.check)
late.players[late.winner].choice="Need"
sim.G.watchRoll(late)
assert(late.check and requests[late.check].due==late.closedAt+45)
late.winner="Iris-Forever"
late.players[late.winner]={choice="Need",class="HUNTER"}
late.unequipped=sim.clock
sim.G.watchRoll(late)
assert(not late.unequipped and late.check.guid=="Player-01")
local shrinking=result(0)
assert(shrinking.check)
group["Pip-Forever"]=nil
sim.clock=sim.clock+45
inspect("M",{[1]=wearing})
assert(not shrinking.check and not shrinking.unequipped,"late inspect flagged a trio")
assert(not result(0).check,"started monitoring for a trio")
group["Pip-Forever"]={guid="P",class="PRIEST"}
sim.fire("GROUP_ROSTER_UPDATE")
local last=result(0)
assert(last.check)
sim.fire("LFG_COMPLETION_REWARD")
assert(not last.check)
print("PASS Need-only 45s, incomplete links, variant, pulse, later equip, leave and completion")
