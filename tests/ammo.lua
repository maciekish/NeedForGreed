-- A Hunter may not have the ammunition to switch ranged weapons mid-run.
local who="Fenn-Forever"
local party={[who]={class="HUNTER",guid="M"},["Iris-Forever"]={class="HUNTER",guid="Player-01"},
    ["Oak-Forever"]={class="WARRIOR",guid="W"},["Pip-Forever"]={class="PRIEST",guid="P"}}
local sim=dofile("tests/group.lua")(party)
local bow,crossbow,gun="item:1","item:2","item:3"
local types={[bow]=2,[crossbow]=18,[gun]=3,["item:4"]=3,["item:5"]=2}
local cold,protected
function C_Item.GetItemInfoInstant(link)
    if link==cold then return end
    local key=link:match("item:%d+")
    local sub=link==protected and sim.secret or types[key]
    if sub then return tonumber(key:match("%d+")),"","",sub==2 and "INVTYPE_RANGED" or "INVTYPE_RANGEDRIGHT",1,2,sub end
end
local function inspect(guid,weapon,age)
    local at=sim.clock-(age or 0)
    sim.fresh(guid,{gear={[18]=weapon},at=at,checked=at,class=guid=="W" and "WARRIOR" or "HUNTER"})
end
local function win(item,name)
    local n=#NeedForGreedDB+1
    name=name or who
    local m=party[name]
    local p={playerName=name:match("^[^-]+"),playerGUID=m.guid,playerClass=m.class,state=0,roll=82}
    sim.drops[n]={winner=p,rollInfos={p},lootListKey=n,startTime=C_LootHistory.GetLootHistoryTime(),
        itemHyperlink="|cnIQ3:|H"..item.."|h[Ranged "..n.."]|h|r"}
    sim.fire("LOOT_HISTORY_UPDATE_DROP",1,n)
    sim.flush()
    local d=assert(NeedForGreedDB[n])
    assert(d.winner==name and d.autoEligible and d.players[name].choice=="Need")
    return d
end
local function exempt(d)
    assert(not d.unequipped and not d.equipped and not d.check and not sim.G.needFlags(d,who),
        "cross-ammo Need win treated as a failure or a confirmed equip")
end
-- First inspection only after the deadline. Never flag or queue a retry.
local first=win(gun)
local token=assert(first.check)
sim.clock=sim.clock+45
inspect("M",bow)
exempt(first)
assert(not sim.requestsByToken[token])
sim.G.watchRoll(first)
exempt(first)
for _,pair in ipairs({{gun,bow},{gun,crossbow},{bow,gun},{crossbow,gun}}) do
    inspect("M",pair[1])
    local d=win(pair[2])
    exempt(d)
    sim.clock=sim.clock+46
    inspect("M",pair[2]==gun and "item:4" or "item:5")
    sim.G.watchRoll(d)
    exempt(d)
end
sim.load()
sim.G.watchRoll(first)
exempt(first)
-- Only completed runs can become shareable. Score the five exempt
-- drops as a finished run, then resume the fixture for the controls.
local visit=assert(NeedForGreedVisits[first.visit])
local completed=visit.completed
visit.completed,sim.G.verdicts=sim.clock,nil
local ninja,needy=sim.G.localChanges(who,"M",sim.clock+121)
assert(not ninja and needy,"ammo exemptions must only remove the non-equip verdict")
visit.completed,sim.G.verdicts=completed,nil
-- Correcting the winner must never transfer an exemption to someone else.
first.winner="Oak-Forever"
first.players[first.winner]={choice="Need",class="WARRIOR",guid="W"}
sim.G.watchRoll(first)
assert(first.check and first.check.guid=="W")
inspect("W",bow)
assert(first.unequipped,"Warrior was exempt")
-- Same ammo still requires the actual drop, even across a reload.
inspect("M",bow)
local same=win(crossbow)
assert(same.check)
sim.load()
sim.clock=sim.clock+45
inspect("M",bow)
assert(same.unequipped and sim.G.needFlags(same,who),"bow and crossbow both use arrows")
sim.clock=sim.clock+60
inspect("M",crossbow)
assert(same.equipped and not same.unequipped)
inspect("M",gun)
local bullets=win("item:4")
sim.clock=sim.clock+45
inspect("M",gun)
assert(bullets.unequipped,"gun to gun should still require equipping")
-- A stale roll-time snapshot is not proof. Retry unreadable slot data.
inspect("M",bow,3600)
local late=win(gun)
assert(late.check)
sim.clock=sim.clock+45
cold=crossbow
inspect("M",crossbow)
assert(late.check and not late.unequipped,"uncertain ammo was treated as a mismatch")
cold,protected=nil,crossbow
sim.clock=sim.clock+60
inspect("M",crossbow)
assert(late.check and not late.unequipped,"protected subclass was treated as a mismatch")
protected=nil
sim.clock=sim.clock+60
inspect("M",crossbow)
exempt(late)
assert(sim.G.frequency(late,who),"changed the frequent-Need rule")
-- An in-flight or overlapping inspection can land before the normal
-- deadline. Positive evidence counts, but a negative must still wait.
inspect("M",gun)
local early=win("item:4")
sim.clock=sim.clock+2
inspect("M",gun)
assert(early.check and not early.unequipped)
sim.clock=sim.clock+1
inspect("M",bow)
sim.clock=sim.clock+60
inspect("M",gun)
exempt(early)

-- A late native winner correction can omit both class and GUID.
local corrected=win("item:4","Oak-Forever")
local n=#NeedForGreedDB
local winner={playerName="Fenn",state=0,roll=81}
sim.drops[n].winner,sim.drops[n].rollInfos=winner,{winner}
sim.fire("LOOT_HISTORY_UPDATE_DROP",1,n)
sim.flush()
assert(corrected.winner==who and corrected.check.guid=="M")
sim.clock=sim.clock+45
sim.fresh("M",{gear={[18]=bow},at=sim.clock,checked=sim.clock})
sim.fire("LOOT_HISTORY_UPDATE_DROP",1,n)
sim.flush()
sim.clock=sim.clock+60
inspect("M",gun)
exempt(corrected)

-- A Hunter missing from the original rollInfos can have a recent
-- bow snapshot even if the next inspection shows a different gun.
for _,after in ipairs({false,true}) do
    inspect("M",after and gun or bow)
    local d=win("item:4","Oak-Forever")
    local index=#NeedForGreedDB
    sim.clock=sim.clock+1
    if after then inspect("M",bow) end
    sim.drops[index].winner,sim.drops[index].rollInfos=winner,{winner}
    sim.fire("LOOT_HISTORY_UPDATE_DROP",1,index)
    sim.flush()
    assert(d.winner==who)
    sim.clock=sim.clock+60
    inspect("M",gun)
    exempt(d)
end

-- Ambiguous identical drops can temporarily lose the winner when a
-- partial native snapshot supersedes a chat result.
local partial=win("item:4")
assert(partial.check)
partial.winner,partial.players=nil,{}
sim.G.watchRoll(partial)
sim.clock=sim.clock+45
inspect("M",bow)
assert(not partial.check and not partial.unequipped and not sim.G.inspectFailed)
print("PASS Hunter arrow/bullet swaps, same-ammo controls, unknowns, reload and corrected winner")
