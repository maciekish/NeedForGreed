-- A confirmed equipment restriction is independent of roll choice,
-- inspection, BiS availability, and the automatic warning policy.
local me,peer="Iris-Forever","Oak-Forever"
local sim=dofile("tests/group.lua")({[me]={guid="Player-01",class="HUNTER"},[peer]={guid="B",class="MAGE"}})
local G=sim.G
local mace="|Hitem:15226::::::::37:1485::1:1:12720::::::|h[Giant Club of the Owl]|h"
assert(G.weaponAllowed("HUNTER",4)==false and G.weaponAllowed("DRUID",4)==true)
assert(G.weaponAllowed("UNKNOWN",4)==nil and G.weaponAllowed("MAGE",99)==nil)
local cold,reads=false,0
function C_Item.GetItemInfoInstant(link)
    if cold then return end
    if link==mace then return 15226,"","","INVTYPE_WEAPONMAINHAND",1,2,4 end
    if link=="offhand" then return 4,"","","INVTYPE_WEAPONOFFHAND",1,2,15 end
    if link=="plate" then return 1,"","","INVTYPE_CHEST",1,4,4 end
    if link=="gem" then return 2,"","","",1,7,4 end
    if link=="totem" then return 22345,"","","INVTYPE_RELIC",1,4,9 end
    return 3,"","","INVTYPE_CHEST",1,4,1
end
assert(G.cannotEquip("totem",{class="MAGE"}))
assert(not G.cannotEquip("totem",{class="SHAMAN"}))
assert(not G.cannotEquip("totem",{class="UNKNOWN"}))
for _,class in ipairs({"HUNTER","MAGE"}) do
    for _,choice in ipairs({"Need","Greed","Pass"}) do
        assert(G.cannotEquip(mace,{class=class,choice=choice}))
    end
end
for _,class in ipairs({"DRUID","SHAMAN","PALADIN","UNKNOWN"}) do
    assert(not G.cannotEquip(mace,{class=class}))
end
assert(not G.cannotEquip(mace,{}) and not G.cannotEquip("gem",{class="MAGE"}))
assert(not G.cannotEquip("plate",{class="PALADIN",level=20}))
assert(G.cannotEquip("plate",{class="HUNTER"}))
assert(G.cannotEquip("offhand",{class="MAGE"}) and not G.cannotEquip("offhand",{class="ROGUE"}))
assert(not G.cannotEquip("offhand",{}))
cold=true
assert(not G.cannotEquip(mace,{class="HUNTER"}))
cold=false
local kind={RaceClass=0,Specialization=13,Skill=2}
Enum.TooltipDataLineType={UsageRequirement=43,NestedBlock=19}
Enum.TooltipDataUsageRequirementType=kind
ITEM_RACES_ALLOWED,ITEM_CLASSES_ALLOWED,ITEM_REQ_SPECIALIZATION="Races : %s","Classes : %s","Requiert : %s"
LOCALIZED_CLASS_NAMES_MALE={HUNTER="Chasseur",MAGE="Mage",DRUID="Druide"}
LOCALIZED_CLASS_NAMES_FEMALE={HUNTER="Chasseresse"}
local races={[1]="Humain",[2]="Orc",[3]="Nain",[4]="Elfe de la nuit",[7]="Gnome",[95]="Skyborne"}
C_CreatureInfo={GetRaceInfo=function(id) return races[id] and {raceName=races[id],raceID=id} end}
function GetNumClasses() return 1 end
function GetClassInfo(index) return "Mage","MAGE",8 end
C_SpecializationInfo={GetSpecializationInfo=function(index,_,_,_,_,_,id)
    assert(index==1 and id==8)
    return 1482,"Mage"
end}
C_ClassTalents={GetTraitTreeForSpec=function(id) return id==1482 and 55 end}
C_Traits={GetGroupDisplayInfoByTreeID=function(tree)
    assert(tree==55)
    return {{displayName="Arcanes"},{displayName="Feu"},{displayName="Givre"}}
end}
local labels={
    class="Classes : Chasseresse, Druide", race="Races : Humain, Elfe de la nuit",
    faction="Races : Humain, Nain, Elfe de la nuit, Gnome",
    bad="Races : Humain, ???", damaged=sim.secret,
    spec="Requiert : Feu", preference="Requiert : Feu",unknown="Requiert : Inconnue",
}
C_TooltipInfo={GetHyperlink=function(link)
    reads=reads+1
    if link=="broken" then error("tooltip not available") end
    if link=="nested" then return {lines={{type=19},{leftText=labels.class}}} end
    local t=link=="preference" and kind.Skill or (link=="spec" or link=="unknown") and kind.Specialization or kind.RaceClass
    return {lines={{type=43,requirementType=t,leftText=labels[link]}}}
end}
local mage={class="MAGE",spec="Givre",specVerified=true,raceID=2}
assert(G.cannotEquip("class",mage) and not G.cannotEquip("class",{class="HUNTER"}))
assert(G.cannotEquip("race",mage))
local n=reads
assert(not G.cannotEquip("race",{class="MAGE",raceID=4}))
assert(not G.cannotEquip("race",{class="MAGE"}) and reads==n,"reread tooltip for every player")
assert(not G.cannotEquip("faction",{class="MAGE",raceID=95}))
assert(G.cannotEquip("spec",mage))
assert(not G.cannotEquip("spec",{class="MAGE",spec="Feu",specVerified=true}))
assert(not G.cannotEquip("spec",{class="MAGE",spec="Frost",specVerified=true}),"unverified locale")
assert(not G.cannotEquip("spec",{class="MAGE",spec="Givre"}),"stale spec")
assert(not G.cannotEquip("spec",{class="MAGE"}))
for _,link in ipairs({"bad","damaged","preference","unknown","broken","nested"}) do
    assert(not G.cannotEquip(link,mage),link)
end
local get=sim.inspect.members
function sim.inspect.members()
    local roster=get()
    roster[peer].unit="party1"
    roster[me].unit="player"
    return roster
end
local valid=false
sim.fresh("B",{at=sim.clock-6*86400,spec="Givre",gear={},class="MAGE",tree=3})
function UnitGUID(unit) return unit=="party1" and (valid and "B" or "C") or "Player-01" end
function UnitRace(unit) return "Orc","Orc",2 end
sim.links[1]=mace
sim.fire("START_LOOT_ROLL",1)
local d=NeedForGreedDB[1]
assert(not G.cannotEquip("spec",G.tooltipRoster(d).players[peer]),"trusted old spec")
assert(not G.tooltipRoster(d).players[peer].raceID,"recycled party unit")
valid=true
sim.fresh("B",{at=sim.clock,spec="Givre",gear={},class="MAGE",tree=3})
sim.fire("CHAT_MSG_LOOT","Oak has selected Greed for: "..mace)
local voter=d.players[peer]
assert(G.cannotEquip("spec",voter),"fresh inspected tree")
assert(voter.raceID==2 and G.cannotEquip(d.link,voter))
assert(not voter.restricted and not d.restricted,"created loot warning on Greed")
sim.fire("CHAT_MSG_LOOT","Oak won: "..mace)
sim.load()
assert(G.cannotEquip("race",d.players[peer]),"missing saved race")
print("PASS verified weapon, class, race and spec exclusions; no warnings for Greed or incomplete reads")
