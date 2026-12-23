local _, G = ...

-- The API exposes weights, not a way to score another player's gear. These
-- estimates cover ordinary stat gear and comparable weapons: trinket effects,
-- set bonuses, talents/racials and capped stats cannot be inferred reliably.
local specs = {
    WARRIOR={"arms","fury","protection"}, PALADIN={"holy","protection","retribution"},
    HUNTER={"beastmastery","marksmanship","survival"}, ROGUE={"assassination","combat","subtlety"},
    PRIEST={"discipline","holy","shadow"}, SHAMAN={"elemental","enhancement","restoration"},
    MAGE={"arcane","fire","frost"}, WARLOCK={"affliction","demonology","destruction"},
    DRUID={"balance",false,"restoration"},
}
local slots = {
    INVTYPE_HEAD={1}, INVTYPE_NECK={2}, INVTYPE_SHOULDER={3}, INVTYPE_CHEST={5}, INVTYPE_ROBE={5},
    INVTYPE_WAIST={6}, INVTYPE_LEGS={7}, INVTYPE_FEET={8}, INVTYPE_WRIST={9}, INVTYPE_HAND={10},
    INVTYPE_FINGER={11,12}, INVTYPE_TRINKET={13,14}, INVTYPE_CLOAK={15},
    INVTYPE_WEAPON={16,17}, INVTYPE_WEAPONMAINHAND={16}, INVTYPE_WEAPONOFFHAND={17},
    INVTYPE_SHIELD={17}, INVTYPE_HOLDABLE={17},
    INVTYPE_2HWEAPON={16}, INVTYPE_RANGED={18}, INVTYPE_RANGEDRIGHT={18}, INVTYPE_THROWN={18}, INVTYPE_RELIC={18},
}
-- Scoring and the post-win equipment check must use the same slots.
G.equipmentSlots=slots
G.relicOwners={[7]="PALADIN",[8]="DRUID",[9]="SHAMAN"}
local armor = { WARRIOR=4, PALADIN=4, HUNTER=3, SHAMAN=3, ROGUE=2, DRUID=2, PRIEST=1, MAGE=1, WARLOCK=1 }
local stats = {
    ITEM_MOD_STRENGTH_SHORT="str", ITEM_MOD_AGILITY_SHORT="agi", ITEM_MOD_STAMINA_SHORT="sta",
    ITEM_MOD_INTELLECT_SHORT="int", ITEM_MOD_SPIRIT_SHORT="spi", RESISTANCE0_NAME="armor",
    RESISTANCE2_NAME="firres", RESISTANCE3_NAME="natres", RESISTANCE4_NAME="frores",
    RESISTANCE5_NAME="shares", RESISTANCE6_NAME="arcres",
    ITEM_MOD_ATTACK_POWER_SHORT="atkpwr", ITEM_MOD_RANGED_ATTACK_POWER_SHORT="rgdatkpwr",
    ITEM_MOD_FERAL_ATTACK_POWER_SHORT="feratkpwr", ITEM_MOD_MELEE_ATTACK_POWER_SHORT="feratkpwr",
    ITEM_MOD_SPELL_POWER_SHORT="splpwr", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT="spldmg",
    ITEM_MOD_SPELL_HEALING_DONE_SHORT="splheal", ITEM_MOD_SPELL_PENETRATION_SHORT="splpen",
    ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT="arcsplpwr", ITEM_MOD_FIRE_DAMAGE_DONE_SHORT="firsplpwr",
    ITEM_MOD_FROST_DAMAGE_DONE_SHORT="frosplpwr", ITEM_MOD_HOLY_DAMAGE_DONE_SHORT="holsplpwr",
    ITEM_MOD_NATURE_DAMAGE_DONE_SHORT="natsplpwr", ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT="shasplpwr",
    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT="defrtng", ITEM_MOD_BLOCK_VALUE_SHORT="block",
    ITEM_MOD_MANA_REGENERATION_SHORT="manargn", ITEM_MOD_POWER_REGEN0_SHORT="manargn",
    ITEM_MOD_HEALTH_REGEN_SHORT="healthrgn",
}
local percentages = {
    ITEM_MOD_HIT_RATING_SHORT={"hitPct",10}, ITEM_MOD_CRIT_RATING_SHORT={"critPct",14},
    ITEM_MOD_EXPERTISE_RATING_SHORT={"expPct",10}, ITEM_MOD_HASTE_RATING_SHORT={"hastePct",10},
    ITEM_MOD_DODGE_RATING_SHORT={"dodgePct",12}, ITEM_MOD_PARRY_RATING_SHORT={"parryPct",15},
    ITEM_MOD_BLOCK_RATING_SHORT={"blockPct",5},
}
local function known(v)
    return not (issecretvalue and issecretvalue(v))
end
local function number(v)
    return known(v) and type(v)=="number" and v==v and v~=math.huge and v~=-math.huge
end
local function clean(v, kind)
    return known(v) and type(v)==kind
end

-- Inspect the public tooltip for class restrictions and unique-equipped items.
-- If tooltip data is unavailable, do not claim the item is wearable.
local function eligible(link, class, checkUnique, distinct, scoring)
    if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
    local tip = C_TooltipInfo.GetHyperlink(link)
    if not clean(tip,"table") or not clean(tip.lines,"table") or #tip.lines==0 then return nil,true end
    local template = ITEM_CLASSES_ALLOWED or "Classes: %s"
    local prefix = clean(template,"string") and template:match("^(.-)%%s")
    if not prefix or prefix=="" or (checkUnique and not clean(ITEM_UNIQUE,"string")) then return nil end
    local types=Enum and Enum.TooltipDataLineType
    local requirements=Enum and Enum.TooltipDataUsageRequirementType
    for _, line in ipairs(tip.lines) do
        if not clean(line,"table") then return nil end
        if types and types.NestedBlock and line.type==types.NestedBlock then break end
        if scoring and types and requirements and requirements.Skill and line.type==types.UsageRequirement
            and line.requirementType==requirements.Skill then return nil end
        if not line.leftText and TooltipUtil and TooltipUtil.SurfaceArgs then TooltipUtil.SurfaceArgs(line) end
        local text = line.leftText
        if text~=nil and not clean(text,"string") then return nil end
        if text then
            text=text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
            if prefix and text:sub(1,#prefix)==prefix then
                local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]
                local female = LOCALIZED_CLASS_NAMES_FEMALE and LOCALIZED_CLASS_NAMES_FEMALE[class]
                local list = text:sub(#prefix+1):gsub("，",","):gsub("、",",")
                if not (name or female) or list=="" then return nil end
                local found=false
                for entry in (list..","):gmatch("%s*(.-)%s*,") do
                    local recognized=false
                    for _,names in pairs({LOCALIZED_CLASS_NAMES_MALE,LOCALIZED_CLASS_NAMES_FEMALE}) do
                        for _,label in pairs(names) do if entry==label then recognized=true; break end end
                    end
                    if not recognized then return nil end
                    if entry==name or entry==female then found=true end
                end
                if not found then return false end
            end
            -- Unique only rules out a copy of the same item. A named
            -- limit category can still conflict across different item IDs.
            if checkUnique and ((ITEM_UNIQUE_EQUIPPABLE and text:find(ITEM_UNIQUE_EQUIPPABLE,1,true)) or
                text:sub(1,#ITEM_UNIQUE)==ITEM_UNIQUE) then
                if not distinct or text~=ITEM_UNIQUE and text~=ITEM_UNIQUE_EQUIPPABLE then return false end
            end
        end
    end
    return true,false,tip.lines
end

function G.classLocked(link,class)
    local ok,allowed=pcall(eligible,link,class,false)
    return ok and allowed==false
end

-- Forever can expose flat weapon damage as an equip effect only. The
-- BiS 1.22 item data lists +2 on Knucklebone; do not count it twice.
local damageEffects={[274614]=2}
-- BiS 1.22 models these equipment effects as additional stats, which
-- GetItemStats doesn't include. Never substitute an owner's personal score.
local effects={
    [7730]={["SHAMAN:enhancement"]={atkpwr=55.9}}, -- Cobalt Crusher
    [7726]={["PALADIN:protection"]={spldmg=8.6},["WARRIOR:protection"]={atkpwr=8.7}}, -- Aegis
    [867]={["PALADIN:protection"]={spldmg=21.5},["HUNTER:marksmanship"]={rgdatkpwr=24.7},
        ["SHAMAN:enhancement"]={atkpwr=27.2}}, -- Gloves of Holy Might
}

-- Shield block on the base item is a separate line. GetItemStats only
-- returns extra block from stat bonuses.
local function shieldBlock(lines)
    local template=SHIELD_BLOCK_TEMPLATE or "%s Block"
    local pattern=template:gsub("([%^%$%(%)%.%[%]%*%+%-%?])","%%%1"):gsub("%%[sd]","(%%d+)")
    for _,line in ipairs(lines) do
        if Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.NestedBlock
            and line.type==Enum.TooltipDataLineType.NestedBlock then break end
        if not line.leftText and TooltipUtil and TooltipUtil.SurfaceArgs then TooltipUtil.SurfaceArgs(line) end
        if clean(line.leftText,"string") then
            local value=tonumber(line.leftText:match("^"..pattern.."$"))
            if value then return value end
        end
    end
end

local function passiveStat(text,raw,damage)
    local n=tonumber(text:match("%d+"))
    if not n or n==0 then return false end
    if damage==n then return true end
    for key,v in pairs(raw) do
        local pct=percentages[key]
        if pct and v==n*pct[2] then return true end
        if stats[key] and key~="RESISTANCE0_NAME" and n==v then return true end
    end
end
local function weaponDamage(w,class,spec)
    local form=class=="DRUID" and (spec=="feral" and 1 or spec=="bear" and 2.5)
    local value=(w.dps or 0)/(form or w.speedRef or 2.4)+(w.ohDps or 0)/(w.ohSpeedRef or 2.4)
    if class~="MAGE" and class~="PRIEST" and class~="WARLOCK" then
        value=value+(w.rangedDps or 0)/(w.rangedSpeedRef or 2.8)
    end
    return value
end

local function item(link, class, level, weights, info, hand, spec, distinct)
    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    local getStats = C_Item and C_Item.GetItemStats or GetItemStats
    local instant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not (getInfo and getStats and instant) then return nil end
    local name, _, _, _, required, _, _, _, loc = getInfo(link)
    if not known(name) or not known(required) or not known(loc) then return nil end
    if not name then return nil,true end
    if not clean(loc,"string") or not number(required) then return nil,false,"item info" end
    if required>level then return nil,false,"level too low" end
    local group=slots[loc]
    if not group then return nil,false,"unsupported slot" end
    local _, _, _, _, _, classID, subclass = instant(link)
    if not number(classID) or not number(subclass) then return nil end
    local weapon=classID==2
    local id=tonumber(link:match("item:(%d+)") or "")
    local effect=effects[id] and effects[id][class..":"..spec]
    -- Protection has no two-handed proc weights. Count the weapon's
    -- stats, not an on-hit bonus from a damage or healing build.
    local tankWeapon=spec=="protection" and loc=="INVTYPE_2HWEAPON" and hand==16
    local unknownSpell
    if id==867 and not effect then return nil,false,"unsupported effect" end
    -- Some on-use items expose their spell before the tooltip is complete.
    if weapon or loc=="INVTYPE_TRINKET" then
        local getSpell=C_Item and C_Item.GetItemSpell or GetItemSpell
        if type(getSpell)=="function" then
            local spell=getSpell(link)
            if not known(spell) then return nil,false,"unsupported equipment effect" end
            unknownSpell=spell~=nil and not effect
            if unknownSpell and not tankWeapon then return nil,false,"unsupported equipment effect" end
        elseif weapon then return nil end
    end
    if weapon then
        if not hand or (hand~=16 and hand~=17 and hand~=18) then return nil end
        local enchant=link:match("item:%d+:(%d+)")
        if enchant and tonumber(enchant)~=0 then return nil end
    elseif classID==4 and loc=="INVTYPE_RELIC" then
        if hand~=18 or G.relicOwners[subclass]~=class then return nil,false,"relic not usable" end
    elseif classID==4 then
        if hand==16 or hand==18 or hand==17 and loc~="INVTYPE_SHIELD" and loc~="INVTYPE_HOLDABLE" then return nil end
        local max=armor[class]
        if not max then return nil end
        if level<40 and (class=="WARRIOR" or class=="PALADIN" or class=="HUNTER" or class=="SHAMAN") then max=max-1 end
        if loc=="INVTYPE_SHIELD" then
            if class~="PALADIN" and class~="WARRIOR" and class~="SHAMAN" then return nil,false,"shield not usable" end
        elseif not group[2] and loc~="INVTYPE_NECK" and loc~="INVTYPE_CLOAK" and subclass~=0 and (subclass<1 or subclass>max) then return nil,false,"armor not usable" end
    else return nil end
    local ok, loading,lines=eligible(link,class,group[2] or weapon,distinct,true)
    if not ok then return nil,loading,not loading and "tooltip or restriction" end
    local raw=getStats(link)
    if not clean(raw,"table") or not next(raw) then return nil,true end
    local score,damage,uncertainty=0,damageEffects[id],0
    for key,value in pairs(raw) do
        if not clean(key,"string") or not number(value) then return nil end
        local pct=percentages[key]
        if weapon and key=="ITEM_MOD_DAMAGE_PER_SECOND_SHORT" then
            -- Priced together with speed below.
        elseif key=="ITEM_MOD_WEAPON_DAMAGE_SHORT" or key=="ITEM_MOD_DAMAGE_SHORT" then
            damage=value
        elseif pct then
            if value~=0 and ((pct[1]=="hitPct" and info.hitCaps) or (pct[1]=="expPct" and info.expertiseCaps)) then return nil end
            local weight=weights[pct[1]] or 0
            if not number(weight) then return nil end
            score=score+value/pct[2]*weight
        elseif stats[key] then
            if key=="ITEM_MOD_SPELL_PENETRATION_SHORT" and value~=0 and info.hitCaps then return nil end
            local weight=weights[stats[key]] or 0
            if key=="RESISTANCE0_NAME" then
                -- Jewelry and weapons have no base armor. For body armor
                -- GetItemStats merges both; don't let the split flip a verdict.
                if weapon or group[2] or loc=="INVTYPE_NECK" then
                    weight=weights.armorbonus or 0
                else
                    uncertainty=value*((weights.armorbonus or 0)-weight)
                end
            end
            if not number(weight) then return nil end
            score=score+value*weight
        else
            -- Unknown stats may represent a real effect; do not price them as zero.
            return nil,false,"unsupported stat "..(key:match("^%u[%u_0-9]*$") or "?")
        end
    end
    if damage then score=score+damage*weaponDamage(weights,class,spec) end
    if effect then
        for key,v in pairs(effect) do score=score+v*(weights[key] or 0) end
    end
    if loc=="INVTYPE_SHIELD" and (weights.block or 0)~=0 then
        local block=shieldBlock(lines)
        if not block then return nil,true,"shield data pending" end
        score=score+block*weights.block
    end
    local speed
    local types=Enum and Enum.TooltipDataLineType
    for _,line in ipairs(lines) do
        if types and types.NestedBlock and line.type==types.NestedBlock then break end
        local left,right=line.leftText,line.rightText
        if left then
            local use,equip,proc=ITEM_SPELL_TRIGGER_ONUSE,ITEM_SPELL_TRIGGER_ONEQUIP,ITEM_SPELL_TRIGGER_ONPROC
            local onHit=proc and left:find(proc,1,true)
            if tankWeapon and onHit then unknownSpell=false end
            if use and left:find(use,1,true) or onHit and not effect and not tankWeapon
                or equip and left:find(equip,1,true) and not effect and not passiveStat(left,raw,damage) then
                return nil,false,"unsupported equipment effect"
            end
        end
        if weapon and right~=nil and not clean(right,"string") then return nil end
        if weapon and left and right and left:find("%d") then
            local whole,frac=right:match("(%d+)[%.,](%d+)%s*$")
            local n=whole and tonumber(whole.."."..frac)
            if n and n>0 and n<10 then
                if speed then return nil end
                speed=n
            end
        end
    end
    if unknownSpell then return nil,true,"weapon effect pending" end
    if weapon then
        local dps=raw.ITEM_MOD_DAMAGE_PER_SECOND_SHORT
        if not number(dps) or dps<=0 then return nil end
        if not speed then return nil end
        local key=hand==18 and "rangedSpeed" or hand==17 and "ohSpeed" or "speed"
        local dpsKey=hand==18 and "rangedDps" or hand==17 and "ohDps" or "dps"
        local dw=weights[dpsKey]
        if dw==nil and hand==17 then
            local main=weights.dps or 0
            if not number(main) then return nil end
            dw=main*0.5
        end
        dw=dw or 0
        local sw=weights[key] or 0
        local ref=weights[key.."Ref"] or (hand==18 and 2.8 or loc=="INVTYPE_2HWEAPON" and 3.3 or 2.4)
        if not number(dw) or not number(sw) or not number(ref) or ref<=0 then return nil end
        local delta=speed-ref
        local side=delta<0 and "Fast" or "Slow"
        local a,b,c=weights[key..side.."A"],weights[key..side.."B"],weights[key..side.."C"]
        local speedScore=delta*10*sw
        if a~=nil or b~=nil or c~=nil then
            if not number(a) or not number(b) or not number(c) then return nil end
            local x=math.abs(delta)/0.4
            if x<=1 then speedScore=x*a
            elseif x<=2 then speedScore=a+(x-1)*(b-a)
            else speedScore=b+(x-2)*(c-b) end
        end
        local typeKey=(subclass==15 and (hand==17 and "ohDagger" or hand==16 and "dagger")) or
            (hand==17 and (subclass==0 or subclass==7) and "ohAxeSword") or
            (hand==16 and subclass==8 and "thSword") or
            (hand==16 and (subclass==1 or subclass==6) and "thAxe")
        local typeScore=typeKey and (weights[typeKey] or 0) or 0
        if not number(typeScore) then return nil end
        score=score+math.max(0,dps*dw+speedScore+typeScore)
    end
    return {score=score,slots=group,loc=loc,uncertainty=uncertainty}
end

local function wornChange(api,link,oldLink,offLink)
    local gain,wait=api.GetGain(link)
    if wait then return nil,true end
    if not number(gain) then return nil,false,"no worn comparison" end
    local base,waitBase=api.ScoreItem(oldLink)
    if waitBase then return nil,true end
    -- A weapon gain may include moving the main hand to the off hand.
    -- BiS expresses that gain relative to the whole equipped pair.
    if offLink then
        local off,pending=api.ScoreItem(offLink,true)
        if pending then return nil,true end
        if not number(off) or not number(base) then return nil,false,"no off-hand score" end
        base=base+off
    end
    if number(base) and base>0 then return 100*gain/base end
    return nil,false,"no worn comparison"
end

-- A random-suffix ring can share its ID with a different roll.
-- Require distinct bonus IDs AND names; enchant, level, context and
-- unique-instance fields alone do not make another variant.
local function differentVariant(a,b)
    local name=a:match("|h%[(.-)%]|h")
    local other=b:match("|h%[(.-)%]|h")
    if not name or not other or name==other then return false end
    local bonuses={{},{}}
    for i,link in ipairs({a,b}) do
        local fields={}
        for part in (link:match("item:([%d:%-]+)")..":"):gmatch("([^:]*):") do
            fields[#fields+1]=tonumber(part) or 0
        end
        local count=fields[13] or 0
        if count<1 or count>#fields-13 then return false end
        for j=14,13+count do
            if fields[j]<=0 then return false end
            bonuses[i][fields[j]]=true
        end
    end
    -- Each link must have a bonus the other lacks. The two variants
    -- may still share unrelated bonuses, in any order.
    for id in pairs(bonuses[1]) do
        if bonuses[2][id] then bonuses[1][id],bonuses[2][id]=nil,nil end
    end
    return next(bonuses[1])~=nil and next(bonuses[2])~=nil
end

-- BiS may choose either ring or trinket. Verify which equipped score actually
-- accounts for the reported gain; don't guess for caps or set changes.
local function pairedChange(api,link,a,b)
    local gain,waiting=api.GetGain(link)
    if waiting then return nil,true end
    if not number(gain) then return nil,false,"no worn comparison" end
    local score,wait=api.ScoreItem(link)
    if wait then return nil,true end
    if not number(score) then return nil,false,"no item score" end
    for _,old in ipairs({a,b}) do
        local base,pending=api.ScoreItem(old)
        if pending then return nil,true end
        if number(base) and base>0 and math.abs(score-gain-base)<.001 then return 100*gain/base end
    end
    return nil,false,"ambiguous paired comparison"
end

-- BiS computes personal gains from live equipment. Use that same
-- baseline even when a weapon was swapped since the last snapshot.
local function equipped(cache,isSelf,slot)
    if isSelf and type(GetInventoryItemLink)=="function" then
        return GetInventoryItemLink("player",slot)
    end
    return cache.gear[slot]
end

-- A main-hand change can replace a two-hander or leave the other
-- hand in place. BiS divides the gain by the whole previous pair.
local function compareHands(link,cache,spec,setup,loc,subclass,weights,info,main,off,nativeGain)
    local class,level=cache.class,cache.level
    if not clean(main,"string") then return nil,false,"missing main hand" end
    local id=link:match("item:(%d+)")
    local first=main:match("item:(%d+)")
    local second=off and off:match("item:(%d+)")
    local distinct=id and first and id~=first and (not off or second and id~=second)
    local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    local _,_,_,oldLoc,_,kind,oldSub=instant(main)
    if not clean(oldLoc,"string") or not number(kind) then return nil,true end
    if kind~=2 then return nil,false,"unsupported main hand" end
    local two=loc=="INVTYPE_2HWEAPON"
    local oldTwo=oldLoc=="INVTYPE_2HWEAPON"
    local offOnly=loc=="INVTYPE_WEAPONOFFHAND" or loc=="INVTYPE_SHIELD" or loc=="INVTYPE_HOLDABLE"
    if oldTwo and off or not oldTwo and offOnly and not off then return nil,false,"no off-hand comparison" end
    if offOnly and (spec=="arms" or spec=="retribution" or spec=="fury" and loc~="INVTYPE_WEAPONOFFHAND") then
        return nil,false,"not a comparable off hand"
    end
    if loc=="INVTYPE_HOLDABLE" and
        (class=="HUNTER" or class=="WARRIOR" or class=="ROGUE" or spec=="protection") then
        return nil,false,"not a comparable weapon setup"
    end
    if loc=="INVTYPE_WEAPONOFFHAND" and setup~="dualwield" then return nil,false,"not dual wielding" end
    local allowed=G.weaponAllowed(class,subclass)
    if loc~="INVTYPE_SHIELD" and loc~="INVTYPE_HOLDABLE"
        and (allowed==false or not allowed and oldSub~=subclass) then
        return nil,false,"weapon proficiency"
    end
    -- Protection only has shield weights. Keep those weights for all
    -- three items instead of switching to an unrelated damage build.
    if two~=oldTwo and not (two and spec=="protection") then
        -- Use the candidate setup for BOTH weapons, never a mix of
        -- shield and two-hand weights. Do not invent a companion item.
        local target="twohand"
        if not two then
            if spec=="enhancement" or spec=="protection" then target="shield"
            elseif class=="HUNTER" or spec=="fury" then target="dualwield"
            else target="held" end
        end
        if target~=setup then
            weights,info=ForeverLevelingBiS_API.GetWeights(class,spec,level,target)
            if not clean(weights,"table") or not next(weights) or not clean(info,"table") or info.profile then
                return nil,false,"no public setup weights"
            end
        end
    end
    local current,wait,why=item(main,class,level,weights,info,16,spec,distinct)
    if not current then return nil,wait,why or "unsupported equipped item" end
    local base=current.score
    local other
    if off then
        other,wait,why=item(off,class,level,weights,info,17,spec,distinct)
        if not other then return nil,wait,why or "unsupported off hand" end
        base=base+other.score
    end
    if base<=0 then return nil,false,"no comparable baseline" end
    if nativeGain then return 100*nativeGain/base end
    -- BiS's default Rogue comparisons prefer daggers in specific hands.
    -- These are not proficiency restrictions and must not create icons.
    local daggerMain=level>=18 and (spec=="assassination" or spec=="subtlety")
    local daggerOff=level>=40 and spec=="assassination"
    local gain
    if not offOnly and (not daggerMain or subclass==15) then
        local proposal
        proposal,wait,why=item(link,class,level,weights,info,16,spec,distinct)
        if not proposal then return nil,wait,why or "unsupported drop" end
        gain=proposal.score-(two and base or current.score)
        if not two and other and setup=="dualwield" and oldLoc=="INVTYPE_WEAPON" and main~=link
            and (not daggerOff or oldSub==15) then
            -- The current main hand can also displace a weaker off hand.
            local moved=item(main,class,level,weights,info,17,spec,distinct)
            if moved then gain=gain+math.max(0,moved.score-other.score) end
        end
    end
    if (offOnly or other and loc=="INVTYPE_WEAPON" and setup=="dualwield") and (not daggerOff or subclass==15) then
        local proposal
        proposal,wait,why=item(link,class,level,weights,info,17,spec,distinct)
        if not proposal then return nil,wait,why or "unsupported drop" end
        local delta=proposal.score-(oldTwo and base or other.score)
        if not gain or delta>gain then gain=delta end
    end
    if gain then return 100*gain/base end
    return nil,false,"not a comparable weapon setup"
end

local function estimate(link, cache, isSelf, historical)
    local api=ForeverLevelingBiS_API
    if not clean(api,"table") or not number(api.version) or api.version<8 or type(api.GetWeights)~="function" then return nil,false,"BiS API unavailable" end
    if not clean(link,"string") or not clean(cache,"table") or not clean(cache.class,"string") or
        not number(cache.level) or cache.level<1 or not number(cache.tree) or cache.tree%1~=0 or
        not clean(cache.gear,"table") then return nil,false,"no tree or equipment" end
    local tree=specs[cache.class]
    local spec=tree and tree[cache.tree]
    if cache.class=="DRUID" and cache.tree==2 then
        if cache.role=="TANK" then spec="bear" elseif cache.role=="DAMAGER" then spec="feral" end
    end
    if not spec then return nil,false,"ambiguous spec" end
    -- BiS can share a profile across setups, but its worn comparison
    -- still depends on which weapons the character is using.
    local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not instant then return nil end
    local live=isSelf and not historical
    local off=equipped(cache,live,17)
    local setup,shield="twohand",false
    if clean(off,"string") then
        local _,_,_,offLoc,_,offClass=instant(off)
        if not clean(offLoc,"string") then return nil,true end
        shield=offLoc=="INVTYPE_SHIELD"
        if offLoc=="INVTYPE_WEAPON" or offLoc=="INVTYPE_WEAPONOFFHAND" then
            if not number(offClass) or offClass~=2 then return nil,true end
            setup="dualwield"
        elseif offLoc=="INVTYPE_SHIELD" or offLoc=="INVTYPE_HOLDABLE" then
            -- BiS calls both items "held" for casters, even a shield.
            setup=(spec=="protection" or spec=="enhancement") and "shield" or "held"
        end
    elseif spec=="fury" or spec=="enhancement" then
        local main=equipped(cache,live,16)
        if not clean(main,"string") then return nil end
        local _,_,_,mainLoc=instant(main)
        if not clean(mainLoc,"string") then return nil,true end
        if mainLoc~="INVTYPE_2HWEAPON" then return nil end
    end
    -- Determine which equipped slots are needed before scoring.
    local getInfo=C_Item and C_Item.GetItemInfo or GetItemInfo
    if not getInfo then return nil end
    local name=getInfo(link)
    if not known(name) then return nil end
    if not name then return nil,true end
    local _,_,_,loc,_,classID,subclass=instant(link)
    if not number(classID) or not number(subclass) then return nil end
    if not clean(loc,"string") then return nil,true end
    local group=slots[loc]
    if not group then return nil,false,"unsupported slot" end
    if historical then
        -- A later scan may already include the won item. Comparing it
        -- against itself would manufacture a zero, not recover a score.
        local id=link:match("item:(%d+)")
        for _,slot in ipairs(group) do
            local old=cache.gear[slot]
            if id and clean(old,"string") and old:match("item:(%d+)")==id
                and not differentVariant(link,old) then return nil end
        end
        -- GetGain reads the live character. Never mix its gain with a
        -- different saved denominator or weapon setup.
        if isSelf then
            isSelf=type(GetInventoryItemLink)=="function" and UnitLevel("player")==cache.level
                and equipped(cache,true,16)==cache.gear[16] and equipped(cache,true,17)==cache.gear[17]
            for _,slot in ipairs(group) do
                if equipped(cache,true,slot)~=cache.gear[slot] then isSelf=false end
            end
        end
    end
    -- Only the owner's matching main line identifies a particular build.
    -- Other characters' talent trees never reveal PvP or custom choices.
    local line
    local selected=spec
    if isSelf and type(api.GetGain)=="function" and type(api.ScoreItem)=="function" and type(api.GetSpecLines)=="function" then
        local lines=api.GetSpecLines()
        line=clean(lines,"table") and lines[1]
        if not clean(line,"table") or line.compare~="worn" or line.setup and line.setup~=setup then
            line=nil
        elseif line.spec~=spec and clean(line.spec,"string") then
            local build=type(api.GetBuild)=="function" and api.GetBuild(cache.class,line.spec)
            if (clean(build,"table") and build.parent==spec and number(build.fromLevel) and cache.level>=build.fromLevel)
                or (spec=="survival" and line.spec=="survivalmelee") then
                selected=line.spec
            end
        end
    end
    -- Supplying setup avoids the API defaulting to the owner's selected setup.
    local weights,info=api.GetWeights(cache.class,selected,cache.level,setup)
    if not clean(weights,"table") or not clean(info,"table") or not next(weights) then
        G.weightsFailed=true
        return nil,false,"weights unavailable"
    end
    local worn=line and line.spec==selected and
        (not info.profile or clean(info.source,"string") and line.weights==info.source)
    if info.profile and not worn then return nil,false,"no matching personal profile" end
    if spec=="protection" and loc=="INVTYPE_2HWEAPON" then
        if not shield or classID~=2 or not G.weaponAllowed(cache.class,subclass) then
            return nil,false,"no comparable shield setup"
        end
        local main=equipped(cache,live,16)
        local gain,pending,why=compareHands(link,cache,spec,setup,loc,subclass,weights,info,main,off)
        return gain,pending,why,gain and true
    end
    local distinct
    if loc=="INVTYPE_FINGER" or loc=="INVTYPE_TRINKET" then
        local a,b=equipped(cache,live,group[1]),equipped(cache,live,group[2])
        if not clean(a,"string") or not clean(b,"string") then return nil,false,"empty or unreadable slot" end
        local id=link:match("item:(%d+)")
        local left,right=a:match("item:(%d+)"),b:match("item:(%d+)")
        local sameLeft=id and id==left and not differentVariant(link,a)
        local sameRight=id and id==right and not differentVariant(link,b)
        distinct=id and left and right and id~=left and id~=right
        if sameLeft or sameRight then
            -- A legal second copy can only replace the other slot.
            -- BiS also reports zero for an illegal Unique copy.
            if sameLeft and sameRight then return nil,false,"both slots already worn" end
            local allowed,pending=eligible(link,cache.class,true)
            if not allowed then return nil,pending,"item already worn" end
            if worn then return pairedChange(api,link,sameLeft and b or a) end
            group={sameLeft and group[2] or group[1]}
            distinct=left and right and left~=right
        elseif worn then return pairedChange(api,link,a,b) end
    elseif worn then
        -- GetGain checks wearability and chooses the best legal placement.
        -- Do not run the limited peer stat parser over a personal profile.
        local hands=group[1]==16 or group[1]==17
        local old=equipped(cache,live,hands and 16 or group[1])
        if not clean(old,"string") then return nil,false,"empty or unreadable slot" end
        if not hands then return wornChange(api,link,old) end
        -- BiS switches weight sets to judge these swaps, but ScoreItem
        -- only exposes the current setup's denominator.
        if (spec=="enhancement" or spec=="fury") and (loc=="INVTYPE_2HWEAPON")~=(setup=="twohand") then
            if info.profile or selected~=spec then return nil,false,"different weapon setup" end
            local gain,pending=api.GetGain(link)
            if pending or not number(gain) then return nil,pending,"no worn comparison" end
            return compareHands(link,cache,spec,setup,loc,subclass,weights,info,old,off,gain)
        end
        if not clean(off,"string") then
            if not known(off) or off~=nil then return nil,false,"unreadable off hand" end
            if group[1]==17 then
                local _,_,_,oldLoc=instant(old)
                if not clean(oldLoc,"string") then return nil,true end
                if oldLoc~="INVTYPE_2HWEAPON" then return nil,false,"empty off hand" end
            end
        end
        return wornChange(api,link,old,off)
    elseif group[1]==16 or group[1]==17 then
        return compareHands(link,cache,spec,setup,loc,subclass,weights,info,cache.gear[16],cache.gear[17])
    end
    if loc=="INVTYPE_THROWN" and cache.class=="HUNTER" then return nil,false,"unsupported ranged setup" end
    local candidate,best
    for _,slot in ipairs(group) do
        local old=equipped(cache,live,slot)
        if clean(old,"string") then
            local oldName=getInfo(old)
            if not known(oldName) then return nil end
            if not oldName then return nil,true end
            local _,_,_,oldLoc,_,oldClass,oldSubclass=instant(old)
            if not clean(oldLoc,"string") or not number(oldClass) or not number(oldSubclass) then return nil,true end
            local ranged=slot==18 and oldClass==2 and slots[oldLoc] and slots[oldLoc][1]==18
                and (oldSubclass==subclass or G.weaponAllowed(cache.class,subclass))
            if classID~=2 or ranged then
                if ranged then
                    local id,other=link:match("item:(%d+)"),old:match("item:(%d+)")
                    distinct=id and other and id~=other
                end
                local proposed,wait,why=item(link,cache.class,cache.level,weights,info,slot,spec,distinct)
                if not proposed then return nil,wait,why or not wait and "unsupported drop" end
                local current,oldWait,oldWhy=item(old,cache.class,cache.level,weights,info,slot,spec,distinct)
                if not current then return nil,oldWait,oldWhy or not oldWait and "unsupported equipped item" end
                if not ranged and current.loc~=proposed.loc and not (proposed.slots[1]==5 and current.slots[1]==5) then return nil end
                if current.uncertainty~=0 or proposed.uncertainty~=0 then
                    local delta=proposed.score-current.score
                    local minimum=delta+math.min(0,proposed.uncertainty)-math.max(0,current.uncertainty)
                    local maximum=delta+math.max(0,proposed.uncertainty)-math.min(0,current.uncertainty)
                    if minimum<=0 and maximum>=0 then return nil,false,"ambiguous armor bonus" end
                end
                -- Never skip a zero-score slot in favor of replacing the
                -- stronger item: the best swap then has no percentage base.
                if current.score<=0 then return nil,false,"no comparable baseline" end
                if not best or proposed.score-current.score>candidate.score-best then
                    candidate,best=proposed,current.score
                end
            end
        elseif classID~=2 then return nil,false,"empty or unreadable slot" end
    end
    if not candidate or not number(best) or not number(candidate.score) then return nil,false,"no comparable baseline" end
    return 100*(candidate.score-best)/best
end

-- Protected values and partially loaded client data must never break tooltips.
function G.estimate(link, cache, isSelf, historical)
    local ok,value,loading,reason,approx=pcall(estimate,link,cache,isSelf,historical)
    if ok then return value,loading,reason,approx end
    G.weightsFailed=true
    return nil,false,"BiS or item API error"
end
