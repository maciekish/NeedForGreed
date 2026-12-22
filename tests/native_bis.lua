-- Run with FOREVER_BIS_DIR pointing to a local Forever Leveling BiS installation.
local ns,cache,nfg,api=assert(loadfile("tests/native_fixture.lua"))("HUNTER")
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
