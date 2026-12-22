-- Optional integration test with the installed Forever Leveling BiS v1.22.0.
-- Supply only the addon folder, not SavedVariables. Load its actual weights,
-- item data, comparison API and tooltip verdict in an isolated Lua process.
local root=assert(os.getenv("FOREVER_BIS_DIR"),"Set FOREVER_BIS_DIR to the addon folder").."/"
local ns, main, nfg = {}, "ForeverLevelingBiS", {}
local gear = {[10]=4107,[11]=1156,[12]=6748,[16]=16886,[17]=7683}
local frames = {}
function CreateFrame()
    local f = {}
    function f:RegisterEvent() end
    function f:RegisterUnitEvent() end
    function f:SetScript(script,func) self[script]=func end
    frames[#frames+1] = f
    return f
end
function UnitName() return "Iris" end
function GetUnitName() return "Iris Frost" end
function GetRealmName() return "Forever" end
function UnitLevel() return 37 end
function UnitClass() return "Hunter","HUNTER",3 end
function UnitRace() return "Night Elf","NightElf",4 end
function UnitFactionGroup() return "Alliance" end
function GetTime() return 123456 end
function GetLocale() return "enUS" end
function GetInventoryItemID(_,slot) return gear[slot] end
function GetInventoryItemLink(_,slot) if gear[slot] then return ns.ItemLink(gear[slot]) end end
function wipe(t) for k in pairs(t) do t[k]=nil end;return t end
function issecretvalue() return false end
function geterrorhandler() return error end
bit={band=function(a,b) local out=0;for i=0,31 do local p=2^i;if math.floor(a/p)%2==1 and math.floor(b/p)%2==1 then out=out+p end end;return out end}
time=os.time
date=os.date
DEFAULT_CHAT_FRAME={AddMessage=function() end}
local function id(link) return type(link)=="number" and link or tonumber(link:match("item:(%d+)")) end
local locs = {[10]="INVTYPE_HAND",[11]="INVTYPE_FINGER",[13]="INVTYPE_WEAPON",[21]="INVTYPE_WEAPONMAINHAND"}
C_Item={}
function C_Item.GetItemInfo(link)
    local it=assert(ns.Items[id(link)],link)
    local ref="|Hitem:"..id(link).."::::::::37:1485:::::::::|h["..it.name.."]|h"
    return it.name,ref,it.quality,it.itemLevel,it.reqLevel,nil,nil,1,locs[it.slot],nil,nil,it.class,math.max(0,it.subclass)
end
function C_Item.GetItemInfoInstant(link)
    local it=assert(ns.Items[id(link)],link)
    return id(link),nil,nil,locs[it.slot],nil,it.class,math.max(0,it.subclass)
end
function C_Item.IsItemDataCachedByID() return true end
function C_Item.GetItemStats(link)
    local result={}
    local keys={agi="AGILITY",sta="STAMINA",int="INTELLECT",spi="SPIRIT",atkpwr="ATTACK_POWER"}
    for k,v in pairs(ns.Items[id(link)].stats or {}) do
        if keys[k] then result["ITEM_MOD_"..keys[k].."_SHORT"]=v end
    end
    return result
end
function C_Item.GetItemSpell() end
ITEM_UNIQUE="Unique"
ITEM_UNIQUE_EQUIPPABLE="Unique-Equipped"
C_TooltipInfo={GetHyperlink=function(link)
    local it=ns.Items[id(link)]
    local lines = {{leftText=it.name}}
    if it.unique then lines[#lines+1]={leftText=ITEM_UNIQUE} end
    if it.stats.wpndmg then lines[#lines+1]={leftText="+"..it.stats.wpndmg.." Weapon Damage"} end
    return {lines=lines}
end}
local include=true
for line in io.lines(root..main..".toc") do
    local file = line:gsub("\\","/"):match("^([^ ]+%.lua)%s*$")
    if file and not file:match("^Libs/") then
        if file=="Inspect.lua" then include=false end
        if include or file=="Tooltip.lua" or file=="API.lua" then
            assert(loadfile(root..file))(main,ns)
        end
    end
end
local hunter = {class="HUNTER",level=37,spec="marksmanship",weapons={["HUNTER:marksmanship"]="dualwield"}}
ForeverLevelingBiSDB={chars={["Iris Frost-Forever"]=hunter}}
frames[1]:OnEvent("ADDON_LOADED",main)
frames[1]:OnEvent("PLAYER_LOGIN")
local api = ForeverLevelingBiS_API
local lines=api.GetSpecLines()
assert(lines[1].spec=="marksmanship" and lines[1].setup=="dualwield" and lines[1].compare=="worn")
local cache={class="HUNTER",level=37,tree=2,gear={}}
for slot in pairs(gear) do cache.gear[slot]=GetInventoryItemLink("player",slot) end
assert(loadfile("NeedForGreed/Weights.lua"))("NeedForGreed",nfg)
local function compare(itemID,profile)
    local link="|cnIQ3:|Hitem:"..itemID.."::::::::37:1485::1::1:28:4522:::::|h["..ns.Items[itemID].name.."]|h|r"
    local tip=ns.Tooltip.Verdict(itemID,link,ns.GetPlayer(),true)
    local expected=100*tip.delta/(tip.best or tip).base
    for _,historical in ipairs({false,true}) do
        local value,waiting,reason=nfg.estimate(link,cache,true,historical)
        assert(not waiting and value and math.abs(value-expected)<1e-7,
            itemID..": expected "..expected..", got "..tostring(value or reason))
    end
    print(("PASS BiS %s %s: live and saved %.2f%% match the native tooltip"):format(profile,ns.Items[itemID].name,expected))
end
compare(274614,"default")
compare(274603,"default")

-- BiS stores Marksmanship profiles under twohand even for dual wielders.
-- Exercise the real selected-profile path, not only the stock weights.
local wp=ns.WeightProfiles
wp.New("HUNTER","marksmanship",37,"twohand","Test build")
local _,info=api.GetWeights("HUNTER","marksmanship",37,"dualwield")
assert(info.profile and info.source==api.GetSpecLines()[1].weights)
compare(274614,"custom")
compare(274603,"custom")
compare(274610,"custom")
compare(274598,"custom")
assert(not nfg.estimate(ns.ItemLink(274614),cache,false),"personal profile applied to a peer")

-- A second copy of a non-Unique ring competes with the other slot.
local another=ns.ItemLink(6748)
local second=ns.Tooltip.Verdict(6748,another,ns.GetPlayer(),true)
assert(second.copy and second.best)
local gain=nfg.estimate(another,cache,true)
assert(gain and math.abs(gain-100*second.delta/second.best.base)<1e-7,"second Monkey Ring")
assert(not nfg.estimate(ns.ItemLink(1156),cache,true),"duplicate Unique ring")
print("PASS legal second copy and duplicate Unique ring")
