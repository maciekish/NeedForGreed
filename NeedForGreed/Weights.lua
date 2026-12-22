local _, G = ...

-- The API exposes weights, not a way to score another player's gear. These
-- estimates cover ordinary stat gear and matching weapons only: trinket effects,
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
    INVTYPE_FINGER={11,12}, INVTYPE_CLOAK={15},
    INVTYPE_WEAPON={16,17}, INVTYPE_WEAPONMAINHAND={16}, INVTYPE_WEAPONOFFHAND={17},
    INVTYPE_2HWEAPON={16}, INVTYPE_RANGED={18}, INVTYPE_RANGEDRIGHT={18}, INVTYPE_THROWN={18},
}
local armor = { WARRIOR=4, PALADIN=4, HUNTER=3, SHAMAN=3, ROGUE=2, DRUID=2, PRIEST=1, MAGE=1, WARLOCK=1 }
local stats = {
    ITEM_MOD_STRENGTH_SHORT="str", ITEM_MOD_AGILITY_SHORT="agi", ITEM_MOD_STAMINA_SHORT="sta",
    ITEM_MOD_INTELLECT_SHORT="int", ITEM_MOD_SPIRIT_SHORT="spi", RESISTANCE0_NAME="armor",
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

-- Inspect the public tooltip for class restrictions and unique-equipped rings.
-- If tooltip data is unavailable, do not claim the item is wearable.
local function eligible(link, class, checkUnique, distinctRings)
    if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
    local tip = C_TooltipInfo.GetHyperlink(link)
    if not clean(tip,"table") or not clean(tip.lines,"table") or #tip.lines==0 then return nil,true end
    local template = ITEM_CLASSES_ALLOWED or "Classes: %s"
    local prefix = clean(template,"string") and template:match("^(.-)%%s")
    if not prefix or prefix=="" or (checkUnique and not clean(ITEM_UNIQUE,"string")) then return nil end
    for _, line in ipairs(tip.lines) do
        if not clean(line,"table") then return nil end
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
            -- Unique only rules out a copy of the same ring. A named
            -- limit category can still conflict across different item IDs.
            if checkUnique and ((ITEM_UNIQUE_EQUIPPABLE and text:find(ITEM_UNIQUE_EQUIPPABLE,1,true)) or
                text:sub(1,#ITEM_UNIQUE)==ITEM_UNIQUE) then
                if not distinctRings or text~=ITEM_UNIQUE and text~=ITEM_UNIQUE_EQUIPPABLE then return false end
            end
        end
    end
    return true
end

function G.classLocked(link,class)
    local ok,allowed=pcall(eligible,link,class,false)
    return ok and allowed==false
end

-- Forever can expose flat weapon damage as an equip effect only. The
-- BiS 1.22 item data lists +2 on Knucklebone; do not count it twice.
local damageEffects={[274614]=2}
local function weaponDamage(w,class,spec)
    local form=class=="DRUID" and (spec=="feral" and 1 or spec=="bear" and 2.5)
    local value=(w.dps or 0)/(form or w.speedRef or 2.4)+(w.ohDps or 0)/(w.ohSpeedRef or 2.4)
    if class~="MAGE" and class~="PRIEST" and class~="WARLOCK" then
        value=value+(w.rangedDps or 0)/(w.rangedSpeedRef or 2.8)
    end
    return value
end

local function item(link, class, level, weights, info, hand, spec, distinctRings)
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
    if weapon then
        if not hand or (hand~=16 and hand~=17 and hand~=18) then return nil end
        -- Equipped matching weapon proves proficiency, but procs, enchants and
        -- unknown spell effects cannot be reconstructed from stat weights.
        local getSpell=C_Item and C_Item.GetItemSpell or GetItemSpell
        if type(getSpell)~="function" then return nil end
        local spell=getSpell(link)
        if not known(spell) or spell~=nil then return nil end
        local enchant=link:match("item:%d+:(%d+)")
        if enchant and tonumber(enchant)~=0 then return nil end
    elseif classID==4 then
        if hand==16 or hand==17 or hand==18 then return nil end
        local max=armor[class]
        if not max then return nil end
        if level<40 and (class=="WARRIOR" or class=="PALADIN" or class=="HUNTER" or class=="SHAMAN") then max=max-1 end
        if loc~="INVTYPE_FINGER" and subclass~=0 and (subclass<1 or subclass>max) then return nil,false,"armor not usable" end
    else return nil end
    local ok, loading=eligible(link,class,loc=="INVTYPE_FINGER" or weapon,distinctRings)
    if not ok then return nil,loading,not loading and "tooltip or restriction" end
    local raw=getStats(link)
    if not clean(raw,"table") or not next(raw) then return nil,true end
    local score,damage=0,damageEffects[tonumber(link:match("item:(%d+)") or "")]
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
            if not number(weight) then return nil end
            score=score+value*weight
        elseif not key:match("^RESISTANCE[23456]_NAME$") then
            -- Unknown stats may represent a real effect; do not price them as zero.
            return nil,false,"unsupported stat "..(key:match("^%u[%u_0-9]*$") or "?")
        end
    end
    if damage then score=score+damage*weaponDamage(weights,class,spec) end
    if weapon then
        local dps=raw.ITEM_MOD_DAMAGE_PER_SECOND_SHORT
        if not number(dps) or dps<=0 then return nil end
        local tip=C_TooltipInfo.GetHyperlink(link)
        if not clean(tip,"table") or not clean(tip.lines,"table") then return nil,true end
        local speed
        for _,line in ipairs(tip.lines) do
            if not clean(line,"table") then return nil end
            if not line.leftText and TooltipUtil and TooltipUtil.SurfaceArgs then TooltipUtil.SurfaceArgs(line) end
            local left,right=line.leftText,line.rightText
            if (left~=nil and not clean(left,"string")) or (right~=nil and not clean(right,"string")) then return nil end
            if left then
                for _,trigger in ipairs({ITEM_SPELL_TRIGGER_ONUSE or "", ITEM_SPELL_TRIGGER_ONEQUIP or "", ITEM_SPELL_TRIGGER_ONPROC or ""}) do
                    if clean(trigger,"string") and trigger~="" and left:find(trigger,1,true) then return nil end
                end
            end
            if left and right and left:find("%d") then
                local whole,frac=right:match("(%d+)[%.,](%d+)%s*$")
                local n=whole and tonumber(whole.."."..frac)
                if n and n>0 and n<10 then
                    if speed then return nil end
                    speed=n
                end
            end
        end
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
    return {score=score,slots=group,loc=loc,weapon=weapon,subclass=subclass}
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

-- BiS may choose either ring. Verify which equipped score actually
-- accounts for the reported gain; don't guess for caps or set changes.
local function ringChange(api,link,a,b)
    local gain,waiting=api.GetGain(link)
    if waiting then return nil,true end
    if not number(gain) then return nil,false,"no worn comparison" end
    local score,wait=api.ScoreItem(link)
    if wait then return nil,true end
    if not number(score) then return nil,false,"no ring score" end
    for _,old in ipairs({a,b}) do
        local base,pending=api.ScoreItem(old)
        if pending then return nil,true end
        if number(base) and base>0 and math.abs(score-gain-base)<.001 then return 100*gain/base end
    end
    return nil,false,"ambiguous ring comparison"
end

-- BiS computes personal gains from live equipment. Use that same
-- baseline even when a weapon was swapped since the last snapshot.
local function equipped(cache,isSelf,slot)
    if isSelf and type(GetInventoryItemLink)=="function" then
        return GetInventoryItemLink("player",slot)
    end
    return cache.gear[slot]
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
    local setup="twohand"
    if (cache.class=="WARRIOR" and spec=="fury") or (cache.class=="SHAMAN" and spec=="enhancement") then
        local main=cache.gear[16]
        local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
        if not clean(main,"string") or not instant then return nil end
        local _,_,_,mainLoc=instant(main)
        if not clean(mainLoc,"string") then return nil,true end
        if mainLoc~="INVTYPE_2HWEAPON" then
            local off=cache.gear[17]
            if not clean(off,"string") then return nil end
            local _,_,_,offLoc=instant(off)
            if not clean(offLoc,"string") then return nil,true end
            if spec=="fury" and (offLoc=="INVTYPE_WEAPON" or offLoc=="INVTYPE_WEAPONOFFHAND") then
                setup="dualwield"
            elseif spec=="enhancement" and (offLoc=="INVTYPE_SHIELD" or offLoc=="INVTYPE_HOLDABLE") then
                setup="shield"
            else
                return nil
            end
        end
    end
    local live=isSelf and not historical
    local hunterOff=cache.class=="HUNTER" and equipped(cache,live,17)
    if clean(hunterOff,"string") then
        local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
        if not instant then return nil end
        local _,_,_,offLoc,_,offClass=instant(hunterOff)
        if not clean(offLoc,"string") or not number(offClass) then return nil,true end
        if offClass==2 and (offLoc=="INVTYPE_WEAPON" or offLoc=="INVTYPE_WEAPONOFFHAND") then
            setup="dualwield"
        end
    end
    -- Supplying setup avoids the API defaulting to the owner's selected setup.
    local weights,info=api.GetWeights(cache.class,spec,cache.level,setup)
    if not clean(weights,"table") or not clean(info,"table") or not next(weights) then
        G.weightsFailed=true
        return nil,false,"weights unavailable"
    end
    -- Determine the candidate's hand before scoring: generic one-hand weapons
    -- may replace either hand, but only an exactly matching type/location.
    local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not instant then return nil end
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
            if id and clean(old,"string") and old:match("item:(%d+)")==id then return nil end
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
    local worn
    if isSelf and (#group==1 or loc=="INVTYPE_FINGER") and type(api.GetGain)=="function" and type(api.ScoreItem)=="function" and type(api.GetSpecLines)=="function" then
        local lines=api.GetSpecLines()
        local line=clean(lines,"table") and lines[1]
        worn=clean(line,"table") and line.compare=="worn" and line.spec==spec and
            (line.setup==nil or line.setup==setup) and
            (not info.profile or clean(info.source,"string") and line.weights==info.source)
    end
    if info.profile and not worn then return nil,false,"custom weights" end
    local distinct
    if loc=="INVTYPE_FINGER" then
        local a,b=equipped(cache,live,11),equipped(cache,live,12)
        if not clean(a,"string") or not clean(b,"string") then return nil,false,"empty or unreadable slot" end
        local id=link:match("item:(%d+)")
        local left,right=a:match("item:(%d+)"),b:match("item:(%d+)")
        if id and (id==left or id==right) then
            -- A second non-Unique copy may replace the other ring, not
            -- itself. BiS reports zero even for an illegal Unique copy.
            if not worn or left==right then return nil,false,"ring already worn" end
            local allowed,pending=eligible(link,cache.class,true)
            if not allowed then return nil,pending,"ring already worn" end
            return ringChange(api,link,id==left and b or a)
        end
        distinct=id and left and right
        if worn then return ringChange(api,link,a,b) end
    end
    local candidate,best,oldLink
    for _,slot in ipairs(group) do
        local old=equipped(cache,live,slot)
        if clean(old,"string") then
            local oldName=getInfo(old)
            if not known(oldName) then return nil end
            if not oldName then return nil,true end
            local _,_,_,oldLoc,_,oldClass,oldSubclass=instant(old)
            if not clean(oldLoc,"string") or not number(oldClass) or not number(oldSubclass) then return nil,true end
            -- The native scorer knows procs and can compare a main-hand
            -- weapon with a generic one-hander in that slot. Never apply
            -- the owner's gain to a peer or a multi-slot replacement.
            if worn and classID==2 and oldClass==2 and loc=="INVTYPE_WEAPONMAINHAND"
                and (oldLoc==loc or oldLoc=="INVTYPE_WEAPON") then
                return wornChange(api,link,old,equipped(cache,live,17))
            end
            if classID~=2 or (oldClass==2 and oldSubclass==subclass and oldLoc==loc) then
                local proposed,wait,why=item(link,cache.class,cache.level,weights,info,slot,spec,distinct)
                if not proposed then return nil,wait,why or not wait and "unsupported drop" end
                local current,oldWait,oldWhy=item(old,cache.class,cache.level,weights,info,slot,spec,distinct)
                if not current then return nil,oldWait,oldWhy or not oldWait and "unsupported equipped item" end
                if current.loc~=proposed.loc and not (proposed.slots[1]==5 and current.slots[1]==5) then return nil end
                if current.score>0 and (not best or proposed.score-current.score>candidate.score-best) then
                    candidate,best,oldLink=proposed,current.score,old
                end
            end
        elseif classID~=2 then return nil,false,"empty or unreadable slot" end
    end
    if not candidate or not number(best) or not number(candidate.score) then return nil,false,"no comparable baseline" end
    if worn and not candidate.weapon then return wornChange(api,link,oldLink) end
    if best<=0 then return nil end
    return 100*(candidate.score-best)/best
end

-- Protected values and partially loaded client data must never break tooltips.
function G.estimate(link, cache, isSelf, historical)
    local ok,value,loading,reason=pcall(estimate,link,cache,isSelf,historical)
    if ok then return value,loading,reason end
    G.weightsFailed=true
    return nil,false,"BiS or item API error"
end
