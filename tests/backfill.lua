-- Saved Saber roll: a main-hand weapon over a generic sword while dual
-- wielding. The inspection survived reload, the individual score did not.
local me,friend="Iris-Forever","Ash-Forever"
local owner="Player-01"
local sim=dofile("tests/group.lua")({[me]={guid=owner,class="HUNTER"},[friend]={guid="B",class="HUNTER"}})
local saber="|cnIQ3:|Hitem:274603::::::::37:1485::1::1:28:4522:::::|h[Dreadfrost Saber]|h|r"
local outlaw,fist="item:16886","item:7683"
local hunter={class="HUNTER",tree=2,spec="Marksmanship",level=37,at=sim.clock-60,gear={[16]=outlaw,[17]=fist}}
local self={class="HUNTER",spec=hunter.spec,guid=owner,roll=33,choice="Greed"}
local peer={class="HUNTER",spec=hunter.spec,guid="B",roll=32,choice="Greed"}
local known={guid="X",gain=0}
local d={at=sim.clock-314,closedAt=sim.clock-298,link=saber,place=sim.zone,owner=owner,frozen=true,
    winner=me,players={[me]=self,[friend]=peer,["Old-Forever"]=known}}
local worn=outlaw
function GetInventoryItemLink(_,slot) return slot==16 and worn or slot==17 and fist or nil end
function UnitLevel() return 37 end
local cold,calls=true,0
C_Item.GetItemInfo=function(link) if link~=saber or not cold then return link end end
C_Item.GetItemInfoInstant=function(link)
    return 1,"Weapon","Sword",link==saber and "INVTYPE_WEAPONMAINHAND" or "INVTYPE_WEAPON",1,2,7
end
ForeverLevelingBiS_API={version=9,GetWeights=function(_,spec,level,setup)
    assert(spec=="marksmanship" and level==37 and setup=="dualwield")
    return {agi=2},{}
end,GetSpecLines=function() return {{compare="worn",spec="marksmanship",setup="dualwield"}} end,
GetGain=function(link) calls=calls+1;assert(link==saber);return -8.79 end,
ScoreItem=function(link,off)
    if off then assert(link==fist);return 14.8656 end
    assert(link==outlaw);return 21.2088
end}
sim.fresh(owner,hunter)
sim.fresh("B",hunter)
NeedForGreedDB={d}
sim.load()
sim.flush()
assert(self.gain==nil)
cold=false
for i=1,4 do sim.clock=sim.clock+1;sim.flush() end
local expected=-8.79*100/(21.2088+14.8656)
assert(self.gain==expected,"missing historical Hunter score after delayed item load")
assert(sim.G.percent(self)=="~-24%" and sim.G.percent(known)=="0%")
assert(not peer.gain and calls==1 and not next(sim.requestsByToken),"never inspect or use personal gear for peers")
local text={}
function GameTooltip:AddDoubleLine(l,r) text[#text+1]=l.." "..r end
function GameTooltip:AddLine(s) text[#text+1]=s end
SlashCmdList.NEEDFORGREED("ledger")
local row=sim.wow.find(function(f)
    return f.data and f.data.key=="drop1" and f:GetParent()==NeedForGreedSettingsPanel.viewport:GetScrollChild()
end)
row:Fire("OnEnter")
local tip=table.concat(text,"\n")
assert(tip:find("~-24%",1,true) and tip:find("cached gear",1,true),tip)
sim.load()
assert(self.gain==expected and calls==1 and known.gain==0 and d.winner==me and d.frozen)
local function read(p,other)
    local drop={at=d.at,closedAt=d.closedAt,winner=me,owner=other or owner,players={[me]=p},link=saber}
    sim.G.tooltipRoster(drop)
    return p.gain
end
assert(read({})==expected,"legacy exact owner identity")
assert(not read({},"alt") and not read({foreign=true}) and not read({guid="absent"}))
assert(not read({guid=owner,spec="Survival"}) and not read({guid=owner,class="MAGE"}))
assert(not read({guid=owner,restricted=true}) and read({guid=owner,gain=0})==0)
assert(calls==2)
worn="item:9999"
assert(not read({guid=owner}) and calls==2,"never mix an old snapshot with a different live weapon")
worn=saber
hunter.gear[16]=saber
assert(not read({guid=owner}) and calls==2,"a drop already equipped is not a historical baseline")
hunter.gear[16],worn=outlaw,outlaw
local fresh={owner=owner,at=sim.clock,link=saber,players={[me]={guid=owner}}}
sim.G.tooltipRoster(fresh)
assert(not fresh.players[me].gain and calls==2,"did not freeze an undecided roll")

-- Late peer snapshot: calculate on demand without changing the winner
-- or rewriting a genuine zero. A broken scanner cannot break the ledger.
local boots="|Hitem:9856|h[Boots]|h"
local later={link=boots,at=d.at,closedAt=d.closedAt,owner=owner,winner=friend,players={[friend]=peer,[me]=known}}
C_Item.GetItemInfo=function(link) return link,link,2,36,31,"Armor","Leather",1,"INVTYPE_FEET" end
C_Item.GetItemInfoInstant=function(link) return 1,"Armor","Leather","INVTYPE_FEET",1,4,2 end
C_Item.GetItemStats=function(link) return {ITEM_MOD_AGILITY_SHORT=link==boots and 6 or 4} end
C_TooltipInfo={GetHyperlink=function() return {lines={{leftText="Leather"}}} end}
sim.fresh("B",{class="HUNTER",tree=2,spec=hunter.spec,level=37,at=sim.clock,gear={[8]="item:7751",[17]=fist}})
local instant=C_Item.GetItemInfoInstant
C_Item.GetItemInfoInstant=function(link)
    if link==fist then return 1,"Weapon","Fist","INVTYPE_WEAPON",1,2,13 end
    return instant(link)
end
sim.G.tooltipRoster(later)
assert(peer.gain==50 and sim.G.percent(peer)=="~+50%" and known.gain==0 and calls==2)
sim.inspect.get=function() error("offline") end
assert(not read({guid=owner}))
print("PASS saved Saber, delayed data, cached peer, legacy self, tooltip, swaps, zero and restricted scores")
