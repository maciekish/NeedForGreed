-- Optional cross-check: FOREVER_BIS_DIR=/path/to/ForeverLevelingBiS lua5.1 tests/native_matrix.lua
-- BiS can model effects, skills and profile choices we cannot inspect on a
-- peer. Report those differences separately, without treating nil as zero.
local fixture=assert(loadfile("tests/native_fixture.lua"))
local club="|cnIQ2:|Hitem:15226::::::::37:1485::1:1:12720::::::|h[Giant Club of the Owl]|h|r"
local metrics={self={},peer={}}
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
    if outcome=="match" or outcome=="unavailable" then return end
    -- Peers have less input. Missing estimates are allowed outside required
    -- cases, but not reversed verdicts or invented comparisons.
    local fail=required or outcome=="wrongSign" or outcome=="unexpected" or (who=="self" and got~=nil)
    if fail then failures=failures+1 end
    if fail or arg[1]=="--details" then
        print(label,who,outcome,"BiS:",want or "-", "NFG:",got or reason or "-")
    end
end

for _,class in ipairs({"HUNTER","DRUID","SHAMAN","PALADIN","MAGE","WARRIOR","ROGUE","PRIEST","WARLOCK"}) do
    local ns,cache,nfg,api,slots=fixture(class)
    local equipped,ids={}, {15226}
    for _,link in pairs(cache.gear) do equipped[tonumber(link:match("item:(%d+)"))]=true end
    for id,it in pairs(ns.Items) do
        local ilvl=it.itemLevel or 0
        if slots[it.slot] and not equipped[id] and ilvl>=30 and ilvl<=43 and (it.quality or 0)>=2
            and not (it.rand or it.classMask or it.raceMask or it.set or it.setId)
            and (it.stats or it.weapon) and it.reqLevel then
            ids[#ids+1]=id
        end
    end
    table.sort(ids)
    -- Explicit positive and negative controls: mace proficiency, leather
    -- proficiency and minimum level (35 on the Shaman, 37+ on the others).
    local cases={
        [15226]=class~="HUNTER" and class~="MAGE" and class~="WARLOCK" and class~="ROGUE",
        [274610]=class~="MAGE" and class~="PRIEST" and class~="WARLOCK" and cache.level>=37,
        [274614]=cache.level>=36,
    }
    if class=="HUNTER" then
        -- Off-hand replacement, moving the current sword, bow and gun vs crossbow.
        cases[3850],cases[7714],cases[3037],cases[3041]=true,true,true,true
    end
    if class=="PALADIN" then cases[867]=true end
    for _,id in ipairs(ids) do
        total=total+1
        local link=id==15226 and club or ns.ItemLink(id)
        local tip=ns.Tooltip.Verdict(id,link,ns.GetPlayer(),true)
        local gain,pending=api.GetGain(link)
        local base=tip and (tip.best or tip).base
        local want=gain and not pending and base and base>0 and not tip.empty and 100*gain/base or nil
        local item=ns.Items[id]
        local label=class.." #"..id.." "..item.name
        if item.reqSkill then label=label.." (requires skill "..item.reqSkill..")" end
        local required=cases[id]~=nil
        if required then
            -- A missing native comparison on a known eligible item isn't a successful test.
            assert((want~=nil)==cases[id],label..": unexpected BiS eligibility")
            cases[id]=nil
        end
        local own,_,why=nfg.estimate(link,cache,true)
        compare("self",label,want,own,why,required)
        local other,_,reason=nfg.estimate(link,cache,false)
        compare("peer",label,want,other,reason,required)
    end
    assert(not next(cases),class..": missing required test item")
end
for _,who in ipairs({"self","peer"}) do
    local parts={who}
    for _,key in ipairs({"match","unavailable","missing","unexpected","different","wrongSign"}) do
        parts[#parts+1]=key.."="..(metrics[who][key] or 0)
    end
    print(table.concat(parts," "))
end
assert(failures==0,failures.." native comparison regressions")
assert(total>=6000 and metrics.self.match>=3200 and metrics.peer.match>=2900,
    "native sample or number of successful comparisons unexpectedly small")
print(("PASS %d required checks; %d character/item pairs sampled"):format(checks,total))
