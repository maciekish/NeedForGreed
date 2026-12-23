-- Run with FOREVER_BIS_DIR pointing to a local Forever Leveling BiS installation.
local ns,cache,nfg,api=assert(loadfile("tests/native_fixture.lua"))("HUNTER")
local function compare(itemID,profile)
    local link="|cnIQ3:|Hitem:"..itemID.."::::::::"..cache.level..":1485::1::1:28:4522:::::|h["..ns.Items[itemID].name.."]|h|r"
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
compare(274615,"default")
compare(274603,"default")

-- BiS stores Marksmanship profiles under twohand even for dual wielders.
-- Exercise the real selected-profile path, not only the stock weights.
local wp=ns.WeightProfiles
wp.New("HUNTER","marksmanship",37,"twohand","Test build")
local _,info=api.GetWeights("HUNTER","marksmanship",37,"dualwield")
assert(info.profile and info.source==api.GetSpecLines()[1].weights)
compare(274614,"custom")
compare(274615,"custom")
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

-- These builds invert the verdict of their parent talent tree.
local fixture=assert(loadfile("tests/native_fixture.lua"))
ns,cache,nfg,api=fixture("HUNTER",{tree=3,spec="survivalmelee"})
compare(14588,"melee Survival")
ns,cache,nfg,api=fixture("PALADIN",{tree=3,spec="shockadin",setup="twohand",gear={[16]=12252,[17]=false}})
compare(4550,"Shockadin")
ns,cache,nfg,api=fixture("HUNTER",{level=60,spec="marksmanshippvp"})
compare(278272,"Marksmanship PvP")
compare(18676,"Marksmanship PvP")

-- A new random suffix can replace the same ID, unlike an identical copy.
local function variant(id,bonus,shared)
    local bonuses=shared and ("2:12345:"..bonus) or ("1:"..bonus)
    return ("|cnIQ2:|Hitem:%d::::::::37:1485::1:%s::::::|h[Variant %d]|h|r"):format(id,bonuses,bonus)
end
for _,test in ipairs({{11972,12719,12718},{11972,12718,12719},{9461,13012,13013},{11972,12719,12718,true}}) do
    local id,old,new,shared=unpack(test)
    ns,cache,nfg,api=fixture("HUNTER",{gear={[11]=id},links={[11]=variant(id,old,shared)}})
    local link=variant(id,new,shared)
    local tip=ns.Tooltip.Verdict(id,link,ns.GetPlayer(),true)
    local expected=100*tip.delta/tip.best.base
    for _,historical in ipairs({false,true}) do
        local own=nfg.estimate(link,cache,true,historical)
        local peer=nfg.estimate(link,cache,false,historical)
        assert(own and math.abs(own-expected)<.001,"variant: wrong personal slot")
        if not ns.Items[id].unique then
            assert(peer and math.abs(peer-expected)<.001,"variant: wrong peer slot")
        end
    end
    print(("PASS BiS %d: %d to %d, %.2f%%"):format(id,old,new,expected))
end

-- No two-handed Protection verdict exists, but individual BiS item
-- scores still provide an independent reference under shield weights.
for _,class in ipairs({"PALADIN","WARRIOR"}) do
    ns,cache,nfg,api=fixture(class,{level=42,tree=class=="PALADIN" and 2 or 3,
        spec="protection",setup="shield",gear={[16]=7721,[17]=7726}})
    local sword=ns.ItemLink(287005)
    assert(not api.GetGain(sword))
    local base=api.ScoreItem(cache.gear[16])+api.ScoreItem(cache.gear[17],true)
    local expected=100*(api.ScoreItem(sword)/base-1)
    for _,owner in ipairs({false,true}) do
        for _,saved in ipairs({false,true}) do
            local gain,pending,why,approx=nfg.estimate(sword,cache,owner,saved)
            assert(gain and approx and not pending and math.abs(gain-expected)<.0001,
                class..": expected "..expected..", got "..tostring(gain or why))
        end
    end
    print(("PASS %s Protection: %.2f%% from three independent BiS scores"):format(class,expected))
    cache.level=36
    assert(not nfg.estimate(sword,cache,false),"under-level Protection estimate")
end
