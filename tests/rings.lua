-- Reproduce the live Knucklebone roll through inspection, scoring, tooltip
-- and saved history. BiS 1.22.0 API 9 scores captured with a level 37
-- dual-wield Marksmanship Hunter. Other characters use public weights only.
local me,other="Iris-Forever","Ash-Forever"
local group={[me]={guid="Player-01",class="HUNTER"},[other]={guid="B",class="PALADIN"},
    ["Fenn-Forever"]={guid="C",class="MAGE"},["Rex-Forever"]={guid="D",class="SHAMAN"},
    ["Leaf-Forever"]={guid="E",class="DRUID"}}
local sim=dofile("tests/group.lua")(group)
local link="|cnIQ3:|Hitem:274614::::::::37:1485::1::1:28:4522:::::|h[Knucklebone Ring]|h|r"
local hunter={at=sim.clock,level=37,tree=2,class="HUNTER",gear={[11]="item:1156",[12]="item:6748",[17]="item:7683"}}
local function rings(class,tree,level,a,b)
    return {at=sim.clock,level=level,tree=tree,class=class,gear={[11]="item:"..a,[12]="item:"..b}}
end
local tank=rings("PALADIN",2,41,6414,273032)
local mage=rings("MAGE",3,37,6750,15467)
local druid=rings("DRUID",3,37,279845,273031)
local shaman=rings("SHAMAN",2,35,6414,9588)
shaman.gear[16]="item:123"
local stats={
    [274614]={STAMINA=7},[1156]={AGILITY=2,INTELLECT=6},[6748]={AGILITY=5,SPIRIT=5},
    [6414]={ATTACK_POWER=6,STAMINA=8},[273032]={STRENGTH=5,SPIRIT=6},
    [6750]={INTELLECT=5,SPELL_POWER=6},[15467]={SPIRIT=4,STAMINA=4},
    [279845]={SPIRIT=5,SPELL_HEALING_DONE=11},[273031]={INTELLECT=6,SPIRIT=6,SPELL_HEALING_DONE=9},
}
local cold,category=true,false
local function id(s) return tonumber(s:match("item:(%d+)")) end
function UnitLevel() return 37 end
function GetInventoryItemLink(_,slot) return hunter.gear[slot] end
C_Item.GetItemInfo=function(s)
    if cold and s==link then return end
    return s,s,3,41,s==link and 36 or 1,"Armor","Misc",1,"INVTYPE_FINGER"
end
C_Item.GetItemInfoInstant=function(s)
    if id(s)==7683 then return 7683,nil,nil,"INVTYPE_WEAPON",1,2,13 end
    if id(s)==123 then return 123,nil,nil,"INVTYPE_2HWEAPON",1,2,1 end
    return id(s),nil,nil,"INVTYPE_FINGER",1,4,0
end
C_Item.GetItemStats=function(s)
    local t={}
    for k,v in pairs(stats[id(s)]) do t["ITEM_MOD_"..k.."_SHORT"]=v end
    return t
end
ITEM_UNIQUE="Unique"
ITEM_UNIQUE_EQUIPPABLE="Unique-Equipped"
C_TooltipInfo={GetHyperlink=function(s)
    local lines={{leftText=s}}
    if id(s)==274614 or id(s)==1156 or id(s)==273032 or id(s)==273031 then
        lines[2]={leftText=category and "Unique-Equipped: Test (1)" or "Unique"}
    end
    if s==link then lines[3]={leftText="Equip: +2 Weapon Damage."} end
    return {lines=lines}
end}
local scores={[1156]=15.16,[6748]=14.75,[274614]=8.6034042553192}
local calls=0
ForeverLevelingBiS_API={version=9,GetWeights=function(class)
    local info=class=="HUNTER" and {profile=true,source="Test build"} or {}
    return {sta=1,str=1,spi=1,int=1,agi=1,splheal=1,dps=class=="PALADIN" and 2.4 or 0},info
end,GetSpecLines=function() return {{spec="marksmanship",setup="dualwield",compare="worn",weights="Test build"}} end,
GetGain=function(s) calls=calls+1;assert(s==link);return scores[274614]-scores[6748] end,
ScoreItem=function(s) return assert(scores[id(s)]) end}
sim.fresh("Player-01",hunter)
sim.fresh("B",tank)
sim.fresh("C",mage)
sim.fresh("D",shaman)
sim.fresh("E",druid)
sim.links[1]=link
sim.fire("START_LOOT_ROLL",1)
sim.fire("CHAT_MSG_LOOT","Iris has selected Greed for: "..link)
sim.fire("CHAT_MSG_LOOT","Ash has selected Greed for: "..link)
local d=NeedForGreedDB[1]
local G=sim.G
assert(not d.players[me].gain)
cold=false
sim.flush()
local p=G.tooltipRoster(d).players
assert(G.percent(p[me])=="-42%","Unique ring: native comparison missing or wrong baseline")
assert(G.percent(p[other])=="+13%","weapon damage or equipped Unique ring lost")
assert(G.percent(p["Fenn-Forever"])=="+40%" and G.percent(p["Leaf-Forever"])=="-56%")
assert(not p["Rex-Forever"].gain and calls==1,"level restriction or personal score leaked")
local lines={}
function GameTooltip:AddDoubleLine(l,r) lines[#lines+1]=l.." "..r end
NeedForGreedPanel:Fire("OnUpdate",1)
local row=sim.wow.find(function(r) return r.data and r.data.key=="drop1" and r:GetParent()==NeedForGreedPanel.viewport:GetScrollChild() end)
row:Fire("OnEnter")
local tip=table.concat(lines,"\n")
assert(#lines==5 and tip:find("-42%",1,true) and tip:find("+13%",1,true) and not tip:find("~"),tip)
sim.fire("CHAT_MSG_LOOT","Iris won: "..link)
assert(d.frozen and G.percent(d.players[me])=="-42%" and G.percent(d.players[other])=="+13%")
assert(not d.players["Fenn-Forever"],"an undecided player leaked into the saved roll")
assert(G.percent({gain=G.estimate(link,hunter,true,true)})=="-42%")
local a,b=hunter.gear[11],hunter.gear[12]
hunter.gear[11],hunter.gear[12]=b,a
assert(G.percent({gain=G.estimate(link,hunter,true)})=="-42%")
hunter.gear[12]=nil
assert(not G.estimate(link,hunter,true),"empty slot has no denominator")
hunter.gear[12]=link
assert(not G.estimate(link,hunter,true),"already worn Unique ring")
hunter.gear[11],hunter.gear[12]=a,b
local native=ForeverLevelingBiS_API.GetGain
ForeverLevelingBiS_API.GetGain=function(s) return s==b and scores[6748]-scores[1156] or 0 end
assert(G.percent({gain=G.estimate(b,hunter,true)})=="-3%","non-Unique second copy replaces the other ring")
assert(not G.estimate(a,hunter,true),"Unique copy must not become zero")
assert(not G.estimate(b,hunter,true,true),"later equipment is not a historical baseline")
ForeverLevelingBiS_API.GetGain=native
category=true
assert(not G.estimate(link,tank,false),"unresolved category conflict")
category=false
tank.gear[11]=link
assert(not G.estimate(link,tank,false),"cannot wear a second Unique")
tank.gear[11]="item:6414"
-- Non-Unique copy in slot 11 can displace the unrelated Unique ring
-- in slot 12. A metadata-only change cannot turn it into a new variant.
assert(G.estimate(tank.gear[11],tank,false),"missed a legal peer second copy")
local copy="|Hitem:6414::::::::37:1485::1:1:12718::::::|h[Same Ring]|h"
tank.gear[11]=copy
local enchanted="|Hitem:6414:88:::::::40:1485::1:1:12718::::::|h[Same Ring]|h"
assert(not G.estimate(enchanted,tank,false,true),"rebuilt from the same ring")
local different="|Hitem:6414::::::::37:1485::1:1:12719::::::|h[Other Ring]|h"
tank.gear[12]="item:9588"
stats[9588]={STAMINA=10}
assert(G.estimate(different,tank,false,true)==0,"distinct bonus was forced to the other slot")
local orig=ForeverLevelingBiS_API.GetGain
ForeverLevelingBiS_API.GetGain=function() return nil,true end
local value,loading=G.estimate(link,hunter,true)
assert(not value and loading)
ForeverLevelingBiS_API.GetGain=function() return nil,false end
assert(not G.estimate(link,hunter,true),"BiS declined this ring")
ForeverLevelingBiS_API.GetGain=orig
print("PASS Knucklebone Ring: five-player hover, settled roll, Unique, level, pending, two baselines and history")
