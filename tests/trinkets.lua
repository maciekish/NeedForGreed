-- Heart of the Primeval: two scored pairs, a Unique duplicate, a zero
-- baseline and an empty slot. The Hunter uses the personal worn API.
local me,druid,mage,tank,shaman="Iris-Forever","Leaf-Forever","Fenn-Forever","Ash-Forever","Rex-Forever"
local group={[me]={class="HUNTER",guid="Player-01"},[druid]={class="DRUID",guid="D"},
    [mage]={class="MAGE",guid="M"},[tank]={class="PALADIN",guid="P"},[shaman]={class="SHAMAN",guid="S"}}
local sim=dofile("tests/group.lua")(group)
local heart="|cnIQ3:|Hitem:274615::::::::37:1485::1::1:28:4522:::::|h[Heart of the Primeval]|h|r"
local a,b,zero="item:273643","item:274152","item:5079"
local function gear(name,tree,first,second)
    local m=group[name]
    local c={level=37,class=m.class,tree=tree,at=sim.clock,gear={[13]=first,[14]=second}}
    sim.fresh(m.guid,c)
    return c
end
local hunter=gear(me,2,a,b)
local leaf=gear(druid,3,b,a)
gear(mage,3,a,heart)
gear(tank,2,zero,a)
gear(shaman,3,a,nil)
local cold=true
function UnitLevel() return 37 end
function GetInventoryItemLink(_,slot) return hunter.gear[slot] end
local function id(link) return tonumber(link:match("item:(%d+)")) end
local relic,oldRelic="item:279247","item:249397"
local function loc(link)
    if link==relic or link==oldRelic then return "INVTYPE_RELIC",7 end
    return "INVTYPE_TRINKET",0
end
function C_Item.GetItemInfo(link)
    if cold and link==heart then return end
    return link,link,3,40,35,"Armor","Misc",1,loc(link)
end
function C_Item.GetItemInfoInstant(link)
    local slot,sub=loc(link)
    return id(link),nil,nil,slot,1,4,sub
end
local raw={[a]={ITEM_MOD_MANA_REGENERATION_SHORT=2},[b]={ITEM_MOD_SPIRIT_SHORT=6},
    [heart]={RESISTANCE4_NAME=18},[zero]={RESISTANCE4_NAME=9},
    [relic]={ITEM_MOD_BLOCK_VALUE_SHORT=30},[oldRelic]={ITEM_MOD_BLOCK_VALUE_SHORT=20}}
function C_Item.GetItemStats(link) return raw[link] end
ITEM_UNIQUE,ITEM_UNIQUE_EQUIPPABLE,ITEM_SPELL_TRIGGER_ONUSE="Unique","Unique-Equipped","Use:"
local effect
C_TooltipInfo={GetHyperlink=function(link)
    return {lines={{leftText=link},{leftText="Unique"},link==effect and {leftText="Use: Special effect."} or nil}}
end}
local scores={[heart]=0,[a]=3.14,[b]=2.82}
local api={version=9}
ForeverLevelingBiS_API=api
function api.GetWeights(class)
    if class=="HUNTER" then return {spi=.47,manargn=1.57},{profile=true,source="Test"} end
    return {spi=1.65,manargn=4.05,block=1},{}
end
function api.GetSpecLines() return {{compare="worn",spec="marksmanship",setup="twohand",weights="Test"}} end
function api.ScoreItem(link) return scores[link] end
function api.GetGain(link) return scores[link]-math.min(scores[a],scores[b]) end
sim.links[1]=heart
sim.fire("START_LOOT_ROLL",1)
local drop=NeedForGreedDB[1]
local function hover(saved)
    local lines={}
    function GameTooltip:AddDoubleLine(left,right) lines[#lines+1]=left.."   "..right end
    NeedForGreedPanel:Fire("OnUpdate",1)
    local row=sim.wow.find(function(r)
        return r.data and r.data.key=="drop1" and r:GetParent()==NeedForGreedPanel.viewport:GetScrollChild()
    end)
    row:Fire("OnEnter")
    local tip=table.concat(lines,"\n")
    local players=sim.G.tooltipRoster(drop).players
    local expected=saved and "~-100%" or "-100%"
    for _,name in ipairs({me,druid}) do assert(sim.G.percent(players[name])==expected,tip) end
    for _,name in ipairs({mage,tank,shaman}) do assert(players[name].gain==nil,name.." false baseline: "..tip) end
    assert(#lines==5 and select(2,tip:gsub("—",""))==3 and select(2,tip:gsub("%-100%%",""))==2,tip)
    assert(not tip:find("UI-GroupLoot-Pass",1,true),tip)
end
assert(not sim.G.tooltipRoster(drop).players[me].gain)
cold=false
sim.flush()
hover(false)
for name in pairs(group) do
    sim.fire("CHAT_MSG_LOOT",name:match("^[^-]+").." has selected Greed for: "..heart)
end
sim.fire("CHAT_MSG_LOOT","Fenn won: "..heart)
sim.flush()
assert(drop.frozen and drop.players[me].gain==-100)
for _,p in pairs(drop.players) do p.gain=nil end
sim.load()
sim.flush()
SlashCmdList.NEEDFORGREED()
hover(true)
local G=sim.G
hunter.gear[13],hunter.gear[14]=b,a
scores[heart]=4.23
assert(G.percent({gain=G.estimate(heart,hunter,true)})=="+50%")
scores[heart]=scores[b]
assert(G.estimate(heart,hunter,true)==0)
hunter.gear[14]=heart
assert(not G.estimate(heart,hunter,true),"Unique copy")
assert(not G.estimate(heart,hunter,true,true),"backfill against a later copy")
hunter.gear[14]=nil
assert(not G.estimate(heart,hunter,true),"empty slot")
effect=a
assert(not G.estimate(heart,leaf,false),"unknown equipped effect")
effect=nil
function C_Item.GetItemSpell(link) if link==heart then return "Unpriced ability" end end
assert(not G.estimate(heart,leaf,false),"unloaded Use line is not proof of passive stats")
C_Item.GetItemSpell=nil
raw[heart]={ITEM_MOD_SPIRIT_SHORT=9}
assert(G.percent({gain=G.estimate(heart,leaf,false)})=="+83%")
local paladin={level=60,tree=2,gear={[18]=oldRelic},class="PALADIN"}
assert(G.estimate(relic,paladin,false)==50,"relic stat comparison")
paladin.class="DRUID"
assert(not G.estimate(relic,paladin,false) and G.cannotEquip(relic,paladin))
print("PASS trinkets and relics: live, saved, two slots, zero, empty, duplicate, effect and restrictions")
