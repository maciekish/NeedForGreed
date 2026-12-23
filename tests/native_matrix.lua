-- Optional cross-check: FOREVER_BIS_DIR=/path/to/ForeverLevelingBiS lua5.1 tests/native_matrix.lua
-- BiS can model effects, skills and profile choices we cannot inspect on a
-- peer. Report those differences separately, without treating nil as zero.
local fixture=assert(loadfile("tests/native_fixture.lua"))
local club="|cnIQ2:|Hitem:15226::::::::37:1485::1:1:12720::::::|h[Giant Club of the Owl]|h|r"
local metrics={self={},peer={}}
local expectedSlots,covered={},{}
local failures,checks,total=0,0,0
local function sign(n) return n==0 and 0 or n<0 and -1 or 1 end
local function compare(who,label,want,got,reason,required)
    local outcome
    if not want then outcome=got and "unexpected" or "unavailable"
    elseif not got then outcome="missing"
    elseif math.abs(got-want)<.0001 then outcome="match"
    elseif sign(got)~=sign(want) then outcome="wrongSign"
    else outcome="different" end
    local counts=metrics[who]
    counts[outcome]=(counts[outcome] or 0)+1
    if required then checks=checks+1 end
    if outcome=="match" then return true end
    if outcome=="unavailable" then return end
    -- Peers have less input. Missing estimates are allowed outside required
    -- cases, but not reversed verdicts or invented comparisons.
    local fail=required or outcome=="wrongSign" or outcome=="unexpected" or who=="self"
    if fail then failures=failures+1 end
    if fail or arg[1]=="--details" then
        print(label,who,outcome,"BiS:",want or "-", "NFG:",got or reason or "-")
    end
end

local function sample(class,trinkets)
    local ns,cache,nfg,api,slots=fixture(class,trinkets and {level=60})
    local equipped,ids={},trinkets and {} or {15226}
    for _,link in pairs(cache.gear) do equipped[tonumber(link:match("item:(%d+)"))]=true end
    for id,it in pairs(ns.Items) do
        local ilvl=it.itemLevel or 0
        -- Derive the coverage obligation from BiS, not the fixture's map:
        -- filtering unknown locations here silently skipped all trinkets.
        if it.slot and not expectedSlots[it.slot] then
            expectedSlots[it.slot]=assert(slots[it.slot],"Unmapped inventory type "..it.slot)
        end
        if trinkets then
            if it.slot==12 then ids[#ids+1]=id end
        elseif it.slot and not equipped[id] and ilvl>=30 and ilvl<=43 and (it.quality or 0)>=2
            and not (it.rand or it.classMask or it.raceMask or it.set or it.setId)
            and (it.stats or it.weapon) and it.reqLevel then
            ids[#ids+1]=id
        end
    end
    table.sort(ids)
    -- Explicit positive and negative controls: mace proficiency, leather
    -- proficiency and minimum level (35 on the Shaman, 37+ on the others).
    local cases=trinkets and {} or {
        [15226]=class~="HUNTER" and class~="MAGE" and class~="WARLOCK" and class~="ROGUE",
        [274610]=class~="MAGE" and class~="PRIEST" and class~="WARLOCK" and cache.level>=37,
        [274614]=cache.level>=36,
        [274615]=true, -- Heart of the Primeval, zero score over a positive baseline
    }
    if not trinkets and class=="HUNTER" then
        -- Off-hand replacement, moving the current sword, bow and gun vs crossbow.
        cases[3850],cases[7714],cases[3037],cases[3041]=true,true,true,true
    end
    if not trinkets and class=="PALADIN" then cases[867],cases[287005]=true,true end
    for _,id in ipairs(ids) do
        total=total+1
        local link=id==15226 and club or ns.ItemLink(id)
        local tip=ns.Tooltip.Verdict(id,link,ns.GetPlayer(),true)
        local gain,pending=api.GetGain(link)
        local base=tip and (tip.best or tip).base
        local want=gain and not pending and base and base>0 and not tip.empty and 100*gain/base or nil
        local item=ns.Items[id]
        local label=class.." L"..cache.level.." #"..id.." "..item.name
        if item.reqSkill then label=label.." (requires skill "..item.reqSkill..")" end
        -- This fixture's Paladin is Protection. BiS rates the items,
        -- but not the swap. Compute an independent three-score oracle.
        local estimate=class=="PALADIN" and item.slot==17 and item.class==2 and
            ({[1]=true,[5]=true,[6]=true,[8]=true})[item.subclass] and not item.reqSkill
            and item.reqLevel<=cache.level and not want
        if estimate then
            local pair=api.ScoreItem(cache.gear[16])+api.ScoreItem(cache.gear[17],true)
            want=100*(api.ScoreItem(link)/pair-1)
        end
        local required=cases[id]~=nil
        if required then
            -- A missing native comparison on a known eligible item isn't a successful test.
            assert((want~=nil)==cases[id],label..": unexpected BiS eligibility")
            cases[id]=nil
        end
        local own,_,why,marked=nfg.estimate(link,cache,true)
        if own then assert(not not marked==not not estimate,label..": wrong personal estimate marker") end
        compare("self",label,want,own,why,required)
        local other,_,reason,peerMark=nfg.estimate(link,cache,false)
        if other then assert(not not peerMark==not not estimate,label..": wrong peer estimate marker") end
        if compare("peer",label,want,other,reason,required) then covered[item.slot]=true end
    end
    assert(not next(cases),class..": missing required test item")
    return #ids
end

local trinketCount
for _,class in ipairs({"HUNTER","DRUID","SHAMAN","PALADIN","MAGE","WARRIOR","ROGUE","PRIEST","WARLOCK"}) do
    sample(class,false)
    local count=sample(class,true)
    assert(count>=193 and (not trinketCount or trinketCount==count))
    trinketCount=count
end
print(("Checked %d trinkets for each of nine classes at level 60"):format(trinketCount))

-- Most relics have no raw stats, and none with a usable baseline appear
-- in the leveling sample. Compare the real effects as the player only.
for _,test in ipairs({{"DRUID",22398,272429},{"SHAMAN",22395,272432},{"PALADIN",272434,279247}}) do
    local class,old,id=unpack(test)
    local ns,cache,nfg=fixture(class,{level=60,gear={[18]=old}})
    local link=ns.ItemLink(id)
    local tip=ns.Tooltip.Verdict(id,link,ns.GetPlayer(),true)
    assert(tip.base>0 and tip.delta>0,class..": expected relic upgrade")
    local value,_,reason=nfg.estimate(link,cache,true)
    if compare("self",class.." #"..id,100*tip.delta/tip.base,value,reason,true) then
        covered[ns.Items[id].slot]=true
    end
    assert(not nfg.estimate(link,cache,false),"invented peer relic effect")
    total=total+1
end
-- Every inventory type needs an exact positive-baseline comparison,
-- not just an ineligible sample or a row with no number on either side.
local locations=0
for slot,name in pairs(expectedSlots) do
    assert(covered[slot],"No successful comparison for "..name)
    locations=locations+1
end
for _,who in ipairs({"self","peer"}) do
    local parts={who}
    for _,key in ipairs({"match","unavailable","missing","unexpected","different","wrongSign"}) do
        parts[#parts+1]=key.."="..(metrics[who][key] or 0)
    end
    print(table.concat(parts," "))
end
assert(failures==0,failures.." native comparison regressions")
assert(total>=12000 and metrics.self.match>=7000 and metrics.peer.match>=6500,
    "native sample or number of successful comparisons unexpectedly small")
print(("PASS %d required checks; %d character/item pairs across %d inventory types"):format(checks,total,locations))
