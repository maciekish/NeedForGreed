-- Optional integration test with the installed Forever Leveling BiS v1.22.0.
-- Supply only the addon folder, not SavedVariables. Load its actual weights,
-- item data, comparison API and tooltip verdict in an isolated Lua process.
local root=assert(os.getenv("FOREVER_BIS_DIR"),"Set FOREVER_BIS_DIR to the addon folder").."/"
local ns, main, nfg = {}, "ForeverLevelingBiS", {}
local class=...
-- Synthetic characters: class ID, level, talent tree, BiS spec and setup,
-- race, then waist, gloves, rings, main hand, off hand, ranged.
local profiles={
    HUNTER={3,37,2,"marksmanship","dualwield","Skyborne",96,6421,4107,1156,6748,16886,7683,274293},
    DRUID={11,37,3,"restoration","twohand","Tauren",6,4258,5966,279845,273031,271767},
    SHAMAN={7,35,2,"enhancement","twohand","Tauren",6,6421,4107,6414,9588,7730},
    PALADIN={2,41,2,"protection","shield","Scourge",5,4717,1988,6414,273032,7721,7726},
    MAGE={8,37,3,"frost","twohand","Scourge",5,6418,4040,6750,15467,7713,false,5214},
    WARRIOR={1,41,1,"arms","twohand","Tauren",6,6421,4107,6414,9588,12252,false,3037},
    ROGUE={4,41,1,"assassination","dualwield","Scourge",5,6421,4107,6414,9588,7714,776,3037},
    PRIEST={5,41,3,"shadow","twohand","Scourge",5,6418,4040,6750,15467,7713,false,5214},
    WARLOCK={9,41,2,"demonology","twohand","Scourge",5,6418,4040,6750,15467,7713,false,5214},
}
local classID,level,tree,spec,setup,race,raceID,waist,hands,left,right,mainHand,off,ranged=unpack(profiles[class])
local gear={[6]=waist,[10]=hands,[11]=left,[12]=right,[16]=mainHand,[17]=off or nil,[18]=ranged}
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
function UnitLevel() return level end
function UnitClass() return class,class,classID end
function UnitRace() return race,race,raceID end
function UnitFactionGroup() return "Horde" end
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
local locs={
    [6]="INVTYPE_WAIST",[10]="INVTYPE_HAND",[11]="INVTYPE_FINGER",[13]="INVTYPE_WEAPON",
    [14]="INVTYPE_SHIELD",[15]="INVTYPE_RANGED",[17]="INVTYPE_2HWEAPON",[21]="INVTYPE_WEAPONMAINHAND",
    [22]="INVTYPE_WEAPONOFFHAND",[23]="INVTYPE_HOLDABLE",[25]="INVTYPE_THROWN",[26]="INVTYPE_RANGEDRIGHT",
}
C_Item={}
function C_Item.GetItemInfo(link)
    local it=assert(ns.Items[id(link)],link)
    local ref="|Hitem:"..id(link).."::::::::"..level..":1485:::::::::|h["..it.name.."]|h"
    return it.name,ref,it.quality,it.itemLevel,it.reqLevel,nil,nil,1,locs[it.slot],nil,nil,it.class,math.max(0,it.subclass)
end
function C_Item.GetItemInfoInstant(link)
    local it=assert(ns.Items[id(link)],link)
    return id(link),nil,nil,locs[it.slot],nil,it.class,math.max(0,it.subclass)
end
function C_Item.IsItemDataCachedByID() return true end
-- Project external BiS data into the client's *raw* stats and representative
-- tooltip lines. No API gains, weights or precomputed item scores are mocked.
local stats={
    agi="AGILITY",sta="STAMINA",int="INTELLECT",spi="SPIRIT",str="STRENGTH",atkpwr="ATTACK_POWER",
    rgdatkpwr="RANGED_ATTACK_POWER",defrtng="DEFENSE_SKILL_RATING",splpen="SPELL_PENETRATION",
    spldmg="SPELL_DAMAGE_DONE",splheal="SPELL_HEALING_DONE",splpwr="SPELL_POWER",
    firsplpwr="FIRE_DAMAGE_DONE",frosplpwr="FROST_DAMAGE_DONE",arcsplpwr="ARCANE_DAMAGE_DONE",
    natsplpwr="NATURE_DAMAGE_DONE",shasplpwr="SHADOW_DAMAGE_DONE",holsplpwr="HOLY_DAMAGE_DONE",
    manargn="MANA_REGENERATION",healthrgn="HEALTH_REGEN",critPct="CRIT_RATING",hitPct="HIT_RATING",
    blockPct="BLOCK_RATING",dodgePct="DODGE_RATING",expPct="EXPERTISE_RATING",
}
local rating={critPct=14,hitPct=10,blockPct=5,dodgePct=12,expPct=10}
function C_Item.GetItemStats(link)
    local it=ns.Items[id(link)]
    if it.rand then it=assert(ns.SuffixedItem(it,ns.LinkSuffix(link,it))) end
    local result={ITEM_MOD_DAMAGE_PER_SECOND_SHORT=it.weapon and it.weapon.dps}
    if it.slot~=14 and it.stats then result.ITEM_MOD_BLOCK_VALUE_SHORT=it.stats.block end
    for k,v in pairs(it.stats or {}) do
        if k=="armor" or k=="armorbonus" then result.RESISTANCE0_NAME=(result.RESISTANCE0_NAME or 0)+v end
        if stats[k] then result["ITEM_MOD_"..stats[k].."_SHORT"]=v*(rating[k] or 1) end
    end
    return result
end
function C_Item.GetItemSpell() end
Enum={TooltipDataLineType={UsageRequirement=43},TooltipDataUsageRequirementType={Skill=4}}
ITEM_UNIQUE,ITEM_UNIQUE_EQUIPPABLE="Unique","Unique-Equipped"
ITEM_SPELL_TRIGGER_ONPROC,ITEM_SPELL_TRIGGER_ONEQUIP,ITEM_SPELL_TRIGGER_ONUSE="Chance on hit:","Equip:","Use:"
C_TooltipInfo={GetHyperlink=function(link)
    local it=ns.Items[id(link)]
    local s,w,lines=it.stats or {},it.weapon,{}
    local function add(text,right) lines[#lines+1]={leftText=text,rightText=right} end
    add(it.name)
    if it.unique then add(ITEM_UNIQUE) end
    if it.reqSkill then
        add("Requires skill "..it.reqSkill)
        lines[#lines].type,lines[#lines].requirementType=43,4
    end
    if it.reqLevel>0 then add("Requires Level "..it.reqLevel) end
    if w then add(w.min.." - "..w.max.." Damage",("Speed %.2f"):format(w.speed)) end
    if it.slot==14 and s.block then add(s.block.." Block") end
    if s.wpndmg then add("+"..s.wpndmg.." Weapon Damage") end
    if s.critPct then add("Equip: Improves your chance to get a critical strike by "..s.critPct.."%.") end
    if s.atkpwr then add("Equip: +"..s.atkpwr.." Attack Power.") end
    if s.splheal then add("Equip: Increased healing by "..s.splheal..".") end
    if s.splpwr then add("Equip: Increased spell power by "..s.splpwr..".") end
    if w and ns.ItemEffects[id(link)] then add("Chance on hit: Special effect.") end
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
local character={class=class,level=level,spec=spec,weapons={[class..":"..spec]=setup}}
ForeverLevelingBiSDB={chars={["Iris Frost-Forever"]=character}}
frames[1]:OnEvent("ADDON_LOADED",main)
frames[1]:OnEvent("PLAYER_LOGIN")
local api=ForeverLevelingBiS_API
local line=api.GetSpecLines()[1]
assert(line.spec==spec and line.setup==setup and line.compare=="worn")
local cache={class=class,level=level,tree=tree,gear={}}
for slot in pairs(gear) do cache.gear[slot]=GetInventoryItemLink("player",slot) end
assert(loadfile("NeedForGreed/Roster.lua"))("NeedForGreed",nfg)
assert(loadfile("NeedForGreed/Weights.lua"))("NeedForGreed",nfg)
return ns,cache,nfg,api,locs
