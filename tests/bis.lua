-- Exercise the real scoring code through the party roster, including a full
-- Forever random-suffix link. The scan may come from an older SwicUI.
local me,other,mage="Iris-Forever","Ash-Forever","Mira-Forever"
local sim=dofile("tests/group.lua")({
    [me]={guid="Player-01",class="HUNTER"},[other]={guid="B",class="HUNTER"},
    [mage]={guid="C",class="MAGE",role="DAMAGER"}})
local boots="|cnIQ2:|Hitem:9856::::::::37:1485::1:1:12751:1:28:4522:::::|h[Archer's Boots of the Bandit]|h|r"
local worn="|cnIQ2:|Hitem:7751:8204:::::::37:1485::11:::::::|h[Vorrel's Boots]|h|r"
local profile={at=sim.clock,checked=sim.clock,level=37,class="HUNTER",gear={[8]=worn}}
local lines={}
DEFAULT_CHAT_FRAME={AddMessage=function(_,s) lines[#lines+1]=s end}
local function report()
    lines={}
    SlashCmdList.NEEDFORGREED("bis")
    return table.concat(lines,"\n")
end
assert(report():find("BiS"),"no diagnostic command")
C_Item.GetItemInfo=function(link) return link,link,2,36,31,"Armor","Leather",1,"INVTYPE_FEET" end
C_Item.GetItemInfoInstant=function(link) return 1,"Armor","Leather","INVTYPE_FEET",1,4,2 end
C_Item.GetItemStats=function(link)
    if link==boots then return {ITEM_MOD_AGILITY_SHORT=4,ITEM_MOD_STAMINA_SHORT=9,ITEM_MOD_ATTACK_POWER_SHORT=10,RESISTANCE0_NAME=71} end
    assert(link==worn)
    return {ITEM_MOD_AGILITY_SHORT=7,ITEM_MOD_STAMINA_SHORT=3,ITEM_MOD_SPIRIT_SHORT=7,RESISTANCE0_NAME=70}
end
C_TooltipInfo={GetHyperlink=function() return {lines={{leftText="Leather"}}} end}
ForeverLevelingBiS_API={version=9,GetWeights=function(class,spec,level)
    assert(level==37 and (spec=="beastmastery" or spec=="frost"))
    return {agi=2.48,sta=.25,spi=.93,atkpwr=1.05},{profile=false}
end}
sim.fresh("Player-01",profile)
sim.fresh("C",{at=sim.clock,level=37,tree=3,class="MAGE",gear={[8]=worn}})
local function roll(i)
    sim.links[i]=boots
    sim.fire("START_LOOT_ROLL",i)
    sim.flush()
    return sim.G.tooltipRoster(NeedForGreedDB[#NeedForGreedDB]).players
end
local p=roll(1)
assert(not p[me].gain and not p[other].gain and not p[mage].gain)
local out=report()
assert(out:find("9856") and out:find("no tree") and out:find("no snapshot") and out:find("armor"),out)
sim.clock=sim.clock+60
profile.at,profile.tree,profile.talents=sim.clock,1,"nodes 21/4/3"
sim.fresh("Player-01",profile)
sim.fresh("B",profile)
local expected=100*((4*2.48+9*.25+10*1.05)/(7*2.48+3*.25+7*.93)-1)
assert(math.abs(p[me].gain-expected)<.001 and p[me].gain==p[other].gain and p[mage].gain==nil)
out=report()
assert(out:find("21/4/3",1,true) and out:find("-8%",1,true) and not out:find("Ash"),out)
local tooltip={}
function GameTooltip:AddDoubleLine(a,b) tooltip[#tooltip+1]=a.." "..b end
local drawer=NeedForGreedPanel
drawer:Fire("OnUpdate",1)
local r=sim.wow.find(function(f) return f.data and f.data.key=="drop1" and f:GetParent()==drawer.viewport:GetScrollChild() end)
r:Fire("OnEnter")
assert(table.concat(tooltip):find("-8%",1,true))
local stats=C_Item.GetItemStats
C_Item.GetItemStats=function() return {} end
local slow=roll(2)
assert(not slow[me].gain)
C_Item.GetItemStats=stats
sim.flush()
assert(slow[me].gain==p[me].gain)
assert(#NeedForGreedPrefs.bisLog==2,"same-second drops shared diagnostics")
ForeverLevelingBiS_API.GetWeights=function() error("addon failed") end
for i=3,8 do sim.clock=sim.clock+10;roll(i) end
assert(report():find("API error") and #NeedForGreedPrefs.bisLog<=5)
print("PASS BiS boot comparison, stale snapshot recovery and bounded private diagnostics")

-- Two eligible hunters, an ineligible mage, a tie and an incomplete
-- inspection. Use the actual scheduler, subscriber, scorer and hover.
sim.inspect=nil
SwicUIInspectDB={}
local names={player="Iris",party1="Ash",party2="Mira",party3="Pip",party4="Jade"}
function GetNumGroupMembers() return 5 end
function UnitName(unit) return names[unit] end
function UnitGUID(unit) return unit=="player" and "Player-01" or "Z"..unit end
function UnitClass(unit) return "localized",unit=="party2" and "MAGE" or "HUNTER" end
function UnitLevel() return 37 end
function UnitGroupRolesAssigned() return "DAMAGER" end
function CanInspect() return true end
function GetInventoryItemID(_,slot) if slot==8 then return 7751 end end
function GetInventoryItemLink(_,slot) if slot==8 then return worn end end
local sent,target=0
function NotifyInspect(unit) sent=sent+1;target=unit end
Constants={TraitConsts={INSPECT_TRAIT_CONFIG_ID=-1}}
C_ClassTalents={GetActiveConfigID=function() return 7 end}
Enum.TraitCurrencyFlag={UseClassIcon=1,UseSpecIcon=2}
local xs={100,200,300,400,900,1000,1100,1200,1700,1800,1900,2000,102800}
C_Traits={
    HasValidInspectData=function() return true end,
    GetConfigInfo=function(id) assert(id==7 or id==-1); return {treeIDs={42}} end,
    GetGroupDisplayInfoByTreeID=function() return {{groupID=1},{groupID=2},{groupID=3}} end,
    GetGroupCurrencyInfo=function() return {} end,
    GetTreeNodes=function() return {7,2,3,1,4,5,6,8,9,10,11,12,13} end,
    GetNodeInfo=function(id,n)
        if id==-1 and target=="party4" and n==2 then return {currentRank=0} end
        local ranks={5,5,5,5,1,1,1,1,0,2,2,0,0}
        if id==-1 and target=="party3" then ranks={5,5,4,0,5,5,4,0,0,0,0,0,0} end
        return {posX=xs[n],currentRank=ranks[n]}
    end,
}
ForeverLevelingBiS_API.GetWeights=function(class,spec,level)
    assert(level==37 and spec==(class=="HUNTER" and "beastmastery" or "arcane"))
    return {agi=2.48,sta=.25,spi=.93,atkpwr=1.05},{profile=false}
end
sim.load()
if SwicUI.version=="1.9.2" then assert(not SwicUI.inspect);return end
assert(SwicUI.inspect)
sim.fire("GROUP_ROSTER_UPDATE")
for i=1,15 do
    sim.clock=sim.clock+1
    sim.flush()
    if target then sim.fire("INSPECT_READY",UnitGUID(target)); target=nil end
end
assert(sent==4)
local result=roll(19)
assert(not result[mage].gain and not result["Pip-Forever"].gain and not result["Jade-Forever"].gain)
if SwicUIInspectDB["Player-01"].talents then
    assert(result[me].gain==result[other].gain and math.abs(result[me].gain-expected)<.001)
    local log=report()
    assert(log:find("-8%",1,true) and log:find("tie") and log:find("incomplete") and log:find("armor"),log)
    print("PASS five-player inspection to comparison with incomplete group currency")
else
    assert(not result[me].gain and report():find("no tree"),"older library invented a tree")
end
