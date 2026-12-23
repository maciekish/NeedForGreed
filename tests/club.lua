-- Saved 15226:12720 drop. Spell bonuses, DPS and profile weights use
-- Forever Leveling BiS 1.22.0. Cross-check against its own tooltip offline.
local h,m,d,s,p="Iris-Forever","Fenn-Forever","Leaf-Forever","Rex-Forever","Ash-Forever"
local group={[h]={class="HUNTER",guid="Player-01"},[m]={class="MAGE",guid="M"},
    [d]={class="DRUID",guid="D"},[s]={class="SHAMAN",guid="S"},[p]={class="PALADIN",guid="P"}}
local sim=dofile("tests/group.lua")(group)
local G=sim.G
local link="|cnIQ2:|Hitem:15226::::::::37:1485::1:1:12720::::::|h[Giant Club of the Owl]|h|r"
local function gear(name,tree,level,main,off)
    local member=group[name]
    local snapshot={class=member.class,tree=tree,at=sim.clock,level=level,gear={[16]="item:"..main,[17]=off and "item:"..off}}
    sim.fresh(member.guid,snapshot)
    return snapshot
end
local druid=gear(d,3,37,271767)
local shaman=gear(s,2,35,7730)
local paladin=gear(p,2,41,7721,7726)
gear(h,2,37,16886,7683)
gear(m,3,37,7713)
local items={
    [15226]={"WEAPONMAINHAND",4,19.74,1.90,{INTELLECT=4,SPIRIT=4}},
    [271767]={"2HWEAPON",10,20.77,2.60,{STAMINA=12,MANA_REGENERATION=5,SPELL_DAMAGE_DONE=22,SPELL_HEALING_DONE=67},"Equip: Increased healing by 67."},
    [7730]={"2HWEAPON",5,28.91,3.20,{},"Chance on hit: Frost damage."},
    [7721]={"WEAPONMAINHAND",4,19.81,2.70,{SPIRIT=8,STAMINA=7,SPELL_DAMAGE_DONE=31,SPELL_HEALING_DONE=94},"Equip: Increased healing by 94."},
    [7726]={"SHIELD",6,nil,nil,{STAMINA=8,STRENGTH=7},"23 Block"},
    [7713]={"2HWEAPON",10,25.74,3.40,{}},[16886]={"WEAPON",7,20.37,2.70,{}},[7683]={"WEAPON",13,21.88,1.60,{}},
}
local function data(l) return items[tonumber(l:match("item:(%d+)"))] end
function C_Item.GetItemInfo(l)
    return l,l,2,37,l==link and 32 or 1,nil,nil,1,"INVTYPE_"..data(l)[1]
end
function C_Item.GetItemInfoInstant(l)
    local i=data(l)
    return tonumber(l:match("item:(%d+)")),nil,nil,"INVTYPE_"..i[1],1,i[1]=="SHIELD" and 4 or 2,i[2]
end
function C_Item.GetItemSpell() end
function C_Item.GetItemStats(l)
    local i=data(l)
    local t={ITEM_MOD_DAMAGE_PER_SECOND_SHORT=i[3],RESISTANCE0_NAME=i[1]=="SHIELD" and 1548 or nil}
    for k,v in pairs(i[5]) do t["ITEM_MOD_"..k.."_SHORT"]=v end
    return t
end
ITEM_UNIQUE,ITEM_SPELL_TRIGGER_ONEQUIP,ITEM_SPELL_TRIGGER_ONPROC="Unique","Equip:","Chance on hit:"
C_TooltipInfo={GetHyperlink=function(l)
    local i=data(l)
    local lines={{leftText=l},{leftText=i[6]}}
    if i[4] then lines[3]={leftText="26 - 49 Damage",rightText=("Speed %.2f"):format(i[4])} end
    return {lines=lines}
end}
local weights={
    DRUID={int=.63,spi=1.65,sta=.24,manargn=4.05,splheal=1},
    SHAMAN={dps=14.13,speed=6.45,speedRef=2.49,atkpwr=1,int=2.93,spi=.95},
    PALADIN={dps=2.08,speed=-1.86,speedRef=1.9,spldmg=1,splheal=.02,int=1.17,spi=.06,sta=1.07,armor=.04,str=.36,block=.06}
}
ForeverLevelingBiS_API={version=9,GetWeights=function(class,spec,level,setup)
    if class=="SHAMAN" and setup~="shield" then return {dps=14.05},{} end
    return weights[class] or {int=1},{}
end}
sim.links[1]=link
sim.fire("START_LOOT_ROLL",1)
sim.flush()
local drop=NeedForGreedDB[1]
local lines={}
local function hover(index)
    lines={}
    function GameTooltip:AddDoubleLine(left,right) lines[#lines+1]=left.."   "..right end
    NeedForGreedPanel:Fire("OnUpdate",1)
    local row=sim.wow.find(function(r) return r.data and r.data.drop==NeedForGreedDB[index or 1] and r:GetParent()==NeedForGreedPanel.viewport:GetScrollChild() end)
    row:Fire("OnEnter")
    return table.concat(lines,"\n")
end
local function check(saved)
    local tip=hover()
    local roster=G.tooltipRoster(drop).players
    local mark="|TInterface\\Buttons\\UI-GroupLoot-Pass-Up:0|t"
    for name,expected in pairs({[d]=-89.88128259,[s]=-49.74626284,[p]=-14.11583246}) do
        assert(roster[name].gain and math.abs(roster[name].gain-expected)<.001,name..": "..tip)
        assert(tip:find((saved and "~" or "")..math.ceil(expected-.5).."%",1,true),tip)
    end
    local count=0
    for _,line in ipairs(lines) do
        if line:find(mark,1,true) then
            assert((line:find("You") or line:find("Fenn")) and not line:find("%%"),line)
            count=count+1
        end
    end
    assert(#lines==5 and count==2 and not roster[h].gain and not roster[m].gain,tip)
end
check(false)
for _,name in ipairs({h,m,d,s,p}) do
    sim.fire("CHAT_MSG_LOOT",name:match("^[^-]+").." has selected Greed for: "..link)
end
sim.fire("CHAT_MSG_LOOT","Leaf won: "..link)
sim.flush()
for _,player in pairs(drop.players) do player.gain=nil end
sim.load()
G=sim.G
sim.flush()
SlashCmdList.NEEDFORGREED()
check(true)
assert(drop.winner==d and not drop.restricted and not drop.players[h].restricted)
drop.players[h].gain=30
assert(not hover():find("+30%",1,true) and drop.players[h].gain==30)
local old=druid.level
druid.level=30
local n,_,why=G.estimate(link,druid,false)
assert(not n and why=="level too low" and not G.cannotEquip(link,druid))
druid.level=old
local current=items[271767]
items[271767]=nil
assert(not G.estimate(link,druid,false) and not G.cannotEquip(link,druid))
items[271767]=current
local orig=ForeverLevelingBiS_API.GetWeights
ForeverLevelingBiS_API.GetWeights=function() return weights.SHAMAN,{profile=true} end
assert(not G.estimate(link,shaman,false),"private weights applied to peer")
ForeverLevelingBiS_API.GetWeights=orig
print("PASS Giant Club: three native comparisons and two eligibility icons live and on reload")

-- Protection has no native two-hand recommendation. Score the sword
-- against both hands under one set of tank weights, even before a vote.
local sword="|cnIQ3:|Hitem:287005::::::::38:1485:::::::::|h[Sword of Dismemberment]|h|r"
items[287005]={"2HWEAPON",8,37.3,3.70,{},"Chance on hit: Special effect."}
paladin.level=42
-- An effect can load before its tooltip identifies an on-hit proc.
function C_Item.GetItemSpell(l) if l==sword then return "Weapon effect" end end
local proc=items[287005][6]
items[287005][6]=nil
local unknown,pending=G.estimate(sword,paladin,false)
assert(not unknown and pending,"retry an unidentified two-hand spell")
ITEM_SPELL_TRIGGER_ONUSE="Use:"
items[287005][6]="Use: An unknown ability."
assert(not G.estimate(sword,paladin,false),"unknown use effect")
items[287005][6]=proc
sim.links[2]=sword
sim.fire("START_LOOT_ROLL",2)
sim.flush()
local roll=assert(NeedForGreedDB[2])
local function checkSword()
    local tip=hover(2)
    local tank=sim.G.tooltipRoster(roll).players[p]
    assert(tank and sim.G.percent(tank)=="~-71%" and tip:find("~-71%",1,true),tip)
    assert(not tank.restricted and not roll.restricted)
    assert(not sim.G.tooltipRoster(roll).players[m].gain)
end
checkSword()
assert(not sim.G.tooltipRoster(roll).players[p].choice)
sim.fire("CHAT_MSG_LOOT","Fenn has selected Greed for: "..sword)
sim.fire("CHAT_MSG_LOOT","Ash has selected Greed for: "..sword)
sim.fire("CHAT_MSG_LOOT","Ash won: "..sword)
sim.flush()
checkSword()
assert(roll.players[p].gain and not roll.players[p].rebuilt)
roll.players[p].gain,roll.players[p].twoHandEstimate=nil,nil
sim.load()
sim.flush()
SlashCmdList.NEEDFORGREED()
checkSword()
assert(roll.players[p].rebuilt)
paladin.gear[17]=nil
assert(not sim.G.estimate(sword,paladin,false),"missing shield was priced as zero")
paladin.gear[17]="item:7726"
items[287005][2]=10
assert(not sim.G.estimate(sword,paladin,false),"Paladins cannot use staves")
items[287005][2]=8
print("PASS Protection sword estimate: undecided, final, after reload, missing shield and proficiency")
