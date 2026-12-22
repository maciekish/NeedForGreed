local G={}
assert(loadfile("NeedForGreed/Roster.lua"))("NeedForGreed",G)
assert(loadfile("NeedForGreed/Weights.lua"))("NeedForGreed",G)
-- Keep both inspection and scoring wired to every Forever equipment
-- location, even on CI runners without the optional BiS item database.
for loc,expected in pairs({
    HEAD="1",NECK="2",SHOULDER="3",CHEST="5",ROBE="5",WAIST="6",LEGS="7",FEET="8",
    WRIST="9",HAND="10",FINGER="11,12",TRINKET="13,14",CLOAK="15",WEAPON="16,17",
    WEAPONMAINHAND="16",WEAPONOFFHAND="17",SHIELD="17",HOLDABLE="17",["2HWEAPON"]="16",
    RANGED="18",RANGEDRIGHT="18",THROWN="18",RELIC="18",
}) do
    C_Item={GetItemInfoInstant=function() return nil,nil,nil,"INVTYPE_"..loc end}
    assert(table.concat(assert(G.possibleSlots("drop"),loc),",")==expected,loc)
end
ITEM_CLASSES_ALLOWED="Classes: %s"
ITEM_UNIQUE_EQUIPPABLE="Unique-Equipped"
ITEM_UNIQUE="Unique"
LOCALIZED_CLASS_NAMES_MALE={MAGE="Mage",WARRIOR="Warrior"}
LOCALIZED_CLASS_NAMES_FEMALE=LOCALIZED_CLASS_NAMES_MALE
local items={
    old={loc="INVTYPE_HEAD",sub=1,stats={ITEM_MOD_INTELLECT_SHORT=10}},
    new={loc="INVTYPE_HEAD",sub=1,stats={ITEM_MOD_INTELLECT_SHORT=15}},
    worse={loc="INVTYPE_HEAD",sub=1,stats={ITEM_MOD_INTELLECT_SHORT=5}},
    ring1={loc="INVTYPE_FINGER",sub=0,stats={ITEM_MOD_INTELLECT_SHORT=10}},
    ring2={loc="INVTYPE_FINGER",sub=0,stats={ITEM_MOD_INTELLECT_SHORT=20}},
    ring3={loc="INVTYPE_FINGER",sub=0,stats={ITEM_MOD_INTELLECT_SHORT=15}},
    hit={loc="INVTYPE_HEAD",sub=1,stats={ITEM_MOD_HIT_RATING_SHORT=10}},
    plate={loc="INVTYPE_HEAD",sub=4,stats={ITEM_MOD_INTELLECT_SHORT=15}},
}
C_Item={
    GetItemInfo=function(link) local i=items[link]; if not i then return nil end; return link,link,2,1,i.level or 1,"Armor","",1,i.loc end,
    GetItemInfoInstant=function(link) local i=items[link]; return 1,"Armor","",i.loc,1,i.classID or 4,i.sub end,
    GetItemStats=function(link) return items[link].stats end,
    GetItemSpell=function(link) return items[link].spell end,
}
C_TooltipInfo={GetHyperlink=function(link) return {lines=items[link].lines or {{leftText="Item"}}} end}
local info={profile=false}
ForeverLevelingBiS_API={version=8,GetWeights=function(class,spec,level,setup)
    assert(class=="MAGE" and spec=="frost" and level==40 and setup=="twohand")
    return {int=2,hitPct=10},info
end}
local cache={class="MAGE",tree=3,level=40,gear={[1]="old",[11]="ring1",[12]="ring2"}}
local function check(link,expected)
    local value,wait=G.estimate(link,cache,false)
    assert(value==expected and not wait,link..": "..tostring(value))
end
check("new",50); check("worse",-50); check("ring3",50); check("plate",nil)
info.hitCaps={{cap=17}}; check("hit",nil); info.hitCaps=nil
info.profile=true; check("new",nil); info.profile=false
items.new.stats.ITEM_MOD_UNKNOWN_SHORT=1; check("new",nil); items.new.stats.ITEM_MOD_UNKNOWN_SHORT=nil
items.new.lines={{leftText="Classes: Warrior"}}; check("new",nil)
items.new.lines={{leftText="Classes: Mage"}}; check("new",50)
Enum={TooltipDataLineType={UsageRequirement=43},TooltipDataUsageRequirementType={Skill=4}}
items.new.lines={{type=43,requirementType=4,leftText="Requires Engineering"}}
check("new",nil)
assert(not G.classLocked("new","MAGE"))
ITEM_SPELL_TRIGGER_ONUSE="Use:"
items.new.lines={{leftText="Use: Restores 15 health."}}
check("new",nil)
items.new.lines=nil
items.new.level=41; check("new",nil); items.new.level=nil
-- A missing armorbonus weight means zero. Merged armor may make a
-- small downgrade look like an upgrade if all of it is counted as base.
local beforeArmor=ForeverLevelingBiS_API.GetWeights
ForeverLevelingBiS_API.GetWeights=function() return {int=1,armor=.01},{} end
items.old.stats.RESISTANCE0_NAME=65
items.new.stats={ITEM_MOD_INTELLECT_SHORT=9,RESISTANCE0_NAME=180}
local comparison,_,reason=G.estimate("new",cache,false)
assert(not comparison and reason=="ambiguous armor bonus")
items.old.stats.RESISTANCE0_NAME=nil
items.new.stats={ITEM_MOD_INTELLECT_SHORT=15}
ForeverLevelingBiS_API.GetWeights=beforeArmor
items.new.stats.ITEM_MOD_INTELLECT_SHORT=200; check("new",1900); items.new.stats.ITEM_MOD_INTELLECT_SHORT=15
cache.tree=2; local previous=ForeverLevelingBiS_API.GetWeights; ForeverLevelingBiS_API.GetWeights=function() error("broken API") end
assert(G.estimate("new",cache,false)==nil); ForeverLevelingBiS_API.GetWeights=previous; cache.tree=3
items.ring3.lines={{leftText="Unique-Equipped"}}; check("ring3",nil)
local value,loading=G.estimate("unloaded",cache,false); assert(value==nil and loading==true)
local old=cache.gear[1]; cache.gear[1]="unloaded"; value,loading=G.estimate("new",cache,false); assert(value==nil and loading==true); cache.gear[1]=old
ForeverLevelingBiS_API.GetSpecLines=function() return {{compare="worn",spec="frost"}} end
ForeverLevelingBiS_API.GetGain=function() return 30 end
ForeverLevelingBiS_API.ScoreItem=function() return 20 end
assert(G.estimate("new",cache,true)==150)
info.profile=true; assert(G.estimate("new",cache,true)==nil); info.profile=false
ForeverLevelingBiS_API.GetSpecLines=function() return {{compare="set",spec="frost"}} end
assert(G.estimate("new",cache,true)==50)
ForeverLevelingBiS_API.GetSpecLines=function() return {{compare="worn",spec="fire"}} end
assert(G.estimate("new",cache,true)==50)
ForeverLevelingBiS_API.GetSpecLines=function() return {{compare="worn",spec="frost"}} end
ForeverLevelingBiS_API.GetGain=function() return nil,false end
assert(G.estimate("new",cache,true)==nil,"BiS declined the comparison")
ForeverLevelingBiS_API.GetGain=function() return nil,true end
value,loading=G.estimate("new",cache,true); assert(value==nil and loading==true)
ForeverLevelingBiS_API=nil; assert(G.estimate("new",cache,false)==nil)
ForeverLevelingBiS_API={version=7}; assert(G.estimate("new",cache,false)==nil)
-- Public weights are selected only from the inspected primary talent tree.
items.new.lines=nil
local calls={}
ForeverLevelingBiS_API={version=9,GetWeights=function(class,spec,level,setup)
    calls[#calls+1]={class,spec,level,setup}
    return {int=2,dps=2,speed=1,ohDps=1,ohSpeed=2,rangedDps=3,rangedSpeed=1,
        speedFastA=-2,speedFastB=-6,speedFastC=-12,dagger=3}, {profile=false}
end}
cache.class="HUNTER"; cache.tree=3
assert(G.estimate("new",cache,false)==50 and calls[#calls][2]=="survival")
cache.class="DRUID"; cache.tree=2
assert(G.estimate("new",cache,false)==nil)
cache.role="TANK"; assert(G.estimate("new",cache,false)==50 and calls[#calls][2]=="bear")
cache.role="DAMAGER"; assert(G.estimate("new",cache,false)==50 and calls[#calls][2]=="feral")
cache.role=nil; cache.class="MAGE"; cache.tree=3

local function weapon(dps,speed,sub,loc)
    return {classID=2,sub=sub or 15,loc=loc or "INVTYPE_WEAPONMAINHAND",
        stats={ITEM_MOD_DAMAGE_PER_SECOND_SHORT=dps},
        lines={{leftText="10 - 20 Damage",rightText="Speed "..speed}}}
end
items.blade=weapon(10,"2.00")
items.up=weapon(15,"1.60")
cache.gear[16]="blade"
-- old 20-2+3=21, new 30-6+3=27
local gain=G.estimate("up",cache,false)
assert(math.abs(gain-100*6/21)<1e-9)
items.up.sub=4; assert(G.estimate("up",cache,false)==nil); items.up.sub=15
items.up.lines[2]={leftText="Unique"}
items["item:42"],items["item:41"]=items.up,items.blade
cache.gear[16]="item:41"
assert(G.estimate("item:42",cache,false)==gain)
items.up.lines[2]={leftText="Unique-Equipped: Example (1)"}
assert(not G.estimate("item:42",cache,false))
items.up.lines[2]=nil
cache.gear[16]="blade"
items.up.spell="Proc"; assert(G.estimate("up",cache,false)==nil); items.up.spell=nil
ITEM_SPELL_TRIGGER_ONPROC="Chance on hit:"
items.up.lines[2]={leftText="Chance on hit: Fire damage"}; assert(G.estimate("up",cache,false)==nil)
items.up.lines[2]=nil
items.up.lines={{leftText="Damage"}}; assert(G.estimate("up",cache,false)==nil)
items.up.lines={{leftText="10 - 20 Damage",rightText="Speed 1,60"}}
items.up.stats.ITEM_MOD_UNKNOWN_SHORT=1; assert(G.estimate("up",cache,false)==nil); items.up.stats.ITEM_MOD_UNKNOWN_SHORT=nil
C_Item.GetItemSpell=nil; assert(G.estimate("up",cache,false)==nil)
C_Item.GetItemSpell=function(link) return items[link].spell end
cache.class="ROGUE"
items.off=weapon(10,"2.40",15,"INVTYPE_WEAPONOFFHAND")
items.offup=weapon(20,"2.80",15,"INVTYPE_WEAPONOFFHAND")
cache.gear[17]="off"
-- 18 gained over the equipped pair: 21 main hand plus 10 off hand.
assert(math.abs(G.estimate("offup",cache,false)-100*18/31)<1e-8)
-- A generic weapon can replace either hand; choose the larger score gain,
-- not the larger percentage from a smaller off-hand baseline.
items.mainGeneric=weapon(10,"2.40",15,"INVTYPE_WEAPON")
items.offGeneric=weapon(10,"2.40",15,"INVTYPE_WEAPON")
items.genericUp=weapon(15,"2.40",15,"INVTYPE_WEAPON")
cache.gear[16]="mainGeneric"; cache.gear[17]="offGeneric"
assert(math.abs(G.estimate("genericUp",cache,false)-100*10/33)<1e-8)
-- A stronger generic main hand can replace a weaker off hand when
-- the new weapon goes in the main hand: -2 at main, +5 at off.
items.offGeneric.stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT=5
items.rearrange=weapon(9,"2.40",15,"INVTYPE_WEAPONMAINHAND")
assert(math.abs(G.estimate("rearrange",cache,false)-100*3/28)<1e-8)
items.offGeneric.stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT=10
-- Spec preferences affect the simulated hand, not the class restriction.
items.sword=weapon(15,"2.40",7,"INVTYPE_WEAPON")
items.mainSword=weapon(15,"2.40",7)
cache.tree,cache.level=1,17
assert(G.estimate("mainSword",cache,false))
cache.level=18
assert(not G.estimate("mainSword",cache,false) and not G.cannotEquip("mainSword",cache))
cache.level=39
assert(math.abs(G.estimate("sword",cache,false)-100*5/33)<1e-8)
cache.level=40
assert(not G.estimate("sword",cache,false))
cache.tree=3
assert(math.abs(G.estimate("sword",cache,false)-100*5/33)<1e-8)
items.guard={loc="INVTYPE_SHIELD",sub=6,stats={ITEM_MOD_INTELLECT_SHORT=8}}
items.pole=weapon(16,"3.30",6,"INVTYPE_2HWEAPON")
local arms={class="WARRIOR",level=41,tree=1,gear={[16]="pole"}}
assert(not G.estimate("guard",arms,false) and not G.cannotEquip("guard",arms))
arms.class,arms.tree="PALADIN",3
assert(not G.estimate("guard",arms,false) and not G.cannotEquip("guard",arms))
cache.class="HUNTER"
items.bow=weapon(10,"2.80",2,"INVTYPE_RANGED")
items.bowup=weapon(20,"3.20",2,"INVTYPE_RANGED")
cache.gear[18]="bow"
assert(math.abs(G.estimate("bowup",cache,false)-100*34/30)<1e-8)
items.crossbow=weapon(10,"2.80",18,"INVTYPE_RANGEDRIGHT")
cache.gear[18]="crossbow"
assert(math.abs(G.estimate("bowup",cache,false)-100*34/30)<1e-8)
items.up.lines[1].rightText={}; assert(G.estimate("up",cache,false)==nil)
local secret={}; issecretvalue=function(v) return v==secret end
items.up.lines[1].rightText=secret; assert(G.estimate("up",cache,false)==nil)
issecretvalue=nil
ForeverLevelingBiS_API.GetWeights=function() return {dps=2,speedFastA=-1},{} end
items.up.lines[1].rightText="Speed 1.60"; assert(G.estimate("up",cache,false)==nil)
print("weights: ok")

-- The Hunter has a custom profile shared by both setups. A main-hand
-- sword can replace a generic one-hand sword, even with an on-hit effect.
local saber="item:274603"
local outlaw="item:16886"
local fist="item:7683"
items[saber]=weapon(27.5,"2.40",7,"INVTYPE_WEAPONMAINHAND")
items[saber].lines[2]={leftText="Chance on hit: Frost damage"}
items[outlaw]=weapon(20.37,"2.70",7,"INVTYPE_WEAPON")
items[fist]=weapon(21.88,"1.60",13,"INVTYPE_WEAPON")
local hunter={class="HUNTER",level=37,tree=2,gear={[16]=outlaw,[17]=fist,[1]="old"}}
local line={spec="marksmanship",setup="dualwield",compare="worn",weights="Ranged"}
local setupSeen,scored
local api=ForeverLevelingBiS_API
api.GetSpecLines=function() return {line} end
api.GetWeights=function(_,spec,level,setup)
    assert(spec=="marksmanship" and level==37)
    setupSeen=setup
    return {int=2},{profile=true,source="Ranged"}
end
api.GetGain=function(link)
    if link==saber then return -4 end
    return 10
end
api.ScoreItem=function(link,off)
    if off then assert(link==fist);return 10 end
    if link==outlaw then scored=true; return 40 end
    assert(link=="old")
    return 20
end
assert(G.estimate("new",hunter,true)==50 and setupSeen=="dualwield","wrong Hunter setup")
assert(G.estimate(saber,hunter,true)==-8 and scored,"include off-hand score in worn pair")
assert(G.estimate("genericUp",hunter,true)==20,"custom profile: one-handed weapon")
assert(G.estimate("offup",hunter,true)==20,"custom profile: off-hand upgrade")
items.new.stats.ITEM_MOD_UNKNOWN_SHORT=5
assert(G.estimate("new",hunter,true)==50,"custom profile: use BiS for effects outside public weights")
items.new.stats.ITEM_MOD_UNKNOWN_SHORT=nil
scored=false
assert(G.estimate(saber,hunter,false)==nil and not scored,"owner score leaked to another Hunter")
line.weights="Other"
assert(G.estimate(saber,hunter,true)==nil and not scored,"different custom profile")
line.weights="Ranged"
line.compare="set"
assert(G.estimate(saber,hunter,true)==nil and not scored)
line.compare="worn";line.spec="survival"
assert(G.estimate(saber,hunter,true)==nil and not scored)
line.spec="marksmanship";line.setup="twohand"
assert(G.estimate(saber,hunter,true)==nil and not scored)
line.setup="dualwield"
local previousLink=GetInventoryItemLink
function GetInventoryItemLink(unit,slot)
    assert(unit=="player")
    if slot==16 then return "mainGeneric" end
    if slot==17 then return fist end
end
local previousScore=api.ScoreItem
api.ScoreItem=function(link,off)
    if off then assert(link==fist);return 12 end
    assert(link=="mainGeneric");return 20
end
assert(G.estimate(saber,hunter,true)==-12.5,"stale main-hand denominator")
assert(hunter.gear[16]==outlaw,"must not change shared snapshot")
api.ScoreItem=previousScore
GetInventoryItemLink=previousLink
api.GetGain=function() return nil,true end
local score,pending=G.estimate(saber,hunter,true)
assert(score==nil and pending)
api.GetGain=function() return nil,false end
assert(G.estimate(saber,hunter,true)==nil)
api.GetGain=function() error("changed API") end
assert(G.estimate(saber,hunter,true)==nil)
print("PASS Hunter profile isolation and main-hand comparison using native worn gain")

-- A selected profile is personal, even for a teammate with the same build.
items.shield={loc="INVTYPE_SHIELD",sub=6}
items.focus={loc="INVTYPE_HOLDABLE",sub=0}
api.GetGain=function() return 10 end
api.GetWeights=function(class,spec,level,setup)
    setupSeen=setup
    return {int=2},{profile=true,source="Test"}
end
for _,case in ipairs({
    {"ROGUE",2,"combat",fist,"dualwield"},
    {"WARRIOR",2,"fury",fist,"dualwield"},
    {"WARRIOR",3,"protection","shield","shield"},
    {"PALADIN",2,"protection","shield","shield"},
    {"PALADIN",1,"holy","shield","held"},
    {"SHAMAN",2,"enhancement","shield","shield"},
    {"MAGE",3,"frost","focus","held"},
}) do
    local class,tree,spec,off,setup=unpack(case)
    local c={class=class,level=37,tree=tree,gear={[1]="old",[16]=outlaw,[17]=off}}
    line={spec=spec,setup=setup,compare="worn",weights="Test"}
    assert(G.estimate("new",c,true)==50 and setupSeen==setup,class.." "..spec.." "..setup)
    assert(not G.estimate("new",c,false),"leaked personal weights")
end
items.newShield={loc="INVTYPE_SHIELD",sub=6}
items.newFocus={loc="INVTYPE_HOLDABLE",sub=0}
api.ScoreItem=function(link,off)
    if off then assert(link=="shield" or link=="focus");return 10 end
    assert(link==outlaw);return 40
end
local mage={class="MAGE",tree=3,level=37,gear={[16]=outlaw,[17]="focus"}}
assert(G.estimate("newFocus",mage,true)==20)
assert(not G.estimate("newFocus",mage,false))
line.spec,line.setup="protection","shield"
local paladin={class="PALADIN",tree=2,level=37,gear={[16]=outlaw,[17]="shield"}}
assert(G.estimate("newShield",paladin,true)==20)
paladin.gear[17]=nil
assert(not G.estimate("newShield",paladin,true))
items.staff=weapon(28,"3.20",10,"INVTYPE_2HWEAPON")
mage.gear[16],mage.gear[17]="staff",nil
line.spec,line.setup="frost","twohand"
api.ScoreItem=function(link) assert(link=="staff");return 40 end
assert(G.estimate("newFocus",mage,true)==25,"off-hand replacement removes the staff")
-- BiS evaluates a two-hander under the other setup's weights. Its
-- public API only exposes the equipped score under the current setup.
items.twohand=weapon(28,"3.20",5,"INVTYPE_2HWEAPON")
line.spec="enhancement"
local shaman={class="SHAMAN",tree=2,level=37,gear={[16]=outlaw,[17]="shield"}}
assert(not G.estimate("twohand",shaman,true),"mixed shield and two-hand weights")
line.spec,line.setup="fury","dualwield"
local fury={class="WARRIOR",tree=2,level=37,gear={[16]=outlaw,[17]=fist}}
api.ScoreItem=function() return 20 end
assert(not G.estimate("twohand",fury,true),"mixed dual-wield and two-hand weights")
line.setup="twohand"
fury.gear[16],fury.gear[17]="twohand",nil
assert(not G.estimate("genericUp",fury,true),"mixed two-hand and one-hand weights")
print("PASS selected profiles across dual wield, shields and held off-hands")
