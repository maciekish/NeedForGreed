-- Integration test for the optional SwicUI inspection service. Public
-- builds without the service must still work with no inspection data.
local sim=dofile("tests/client.lua")
if not SwicUI.inspect then
    assert(sim.G.inspectFailed and sim.G.dependencyNotice():find("SwicUI"))
    local d={at=sim.clock,players={},owner=UnitGUID("player")}
    sim.G.watchRoll(d)
    assert(not d.check and next(sim.G.tooltipRoster(d).players)==nil)
    print("PASS older SwicUI falls back to the native roster")
    return
end
local size,range=4,false
function GetNumGroupMembers() return size end
function UnitName(u) return u=="player" and "Iris" or u=="party1" and "Fenn" or u end
function UnitGUID(u) return u=="player" and "A" or u=="party1" and "B" or u end
function UnitLevel() return 40 end
function CanInspect(u) return u=="party1" and range end
local itemID,loaded=951,true
function GetInventoryItemID(u,s) if s==1 then return itemID end end
function GetInventoryItemLink(u,s)
    if loaded and s==1 then return "|Hitem:"..itemID.."|h[Cap]|h" end
end
function C_Item.GetItemInfoInstant() return 950,"","","INVTYPE_HEAD",1,4,1 end
local calls={}
function NotifyInspect(unit) calls[#calls+1]=sim.clock end
sim.load()
local function advance(n)
    for _=1,n do sim.clock=sim.clock+1; sim.flush() end
end
local p={playerName="Fenn",playerGUID="B",playerClass="HUNTER",state=0,roll=81}
sim.drops[1]={winner=p,rollInfos={p},lootListKey=1,startTime=C_LootHistory.GetLootHistoryTime(),
    itemHyperlink="|cnIQ3:|Hitem:950|h[Helmet]|h|r"}
local initial=sim.clock
sim.fire("LOOT_HISTORY_UPDATE_DROP",1,1)
local d=NeedForGreedDB[1]
assert(d.check and d.check.due==initial+45)
range=true
advance(44)
assert(#calls==0 and not d.unequipped)
advance(1)
assert(#calls==1 and calls[1]==initial+45)
sim.fire("INSPECT_READY","different")
advance(59)
assert(not d.unequipped and #calls==1)
advance(1)
assert(#calls==2)
loaded=false
sim.fire("INSPECT_READY","B")
advance(4)
assert(not d.unequipped and not SwicUI.inspect.get("B"))
loaded=true
advance(56)
sim.fire("INSPECT_READY","B")
assert(d.unequipped and SwicUI.inspect.get("B").gear[1])
advance(1)
sim.load()
advance(58)
assert(#calls==3)
advance(1)
assert(#calls==4)
itemID=950
sim.fire("INSPECT_READY","B")
assert(d.equipped and not d.unequipped and not d.check)
print("PASS shared scanner integration, 45/60s, timeout, partial, confirmed mismatch, reload and equip")
