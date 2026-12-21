local link="|cff1eff00|Hitem:7431::::::1931:812342:37|h[Twilight Pants of the Channeler]|h|r"
local winner,me="Penny Cyllin-Forever","Iris-Forever"
local function record(at)
    return {at=at,owner="Player-01",place="Scarlet Monastery",link=link,players={}}
end
local function pair()
    local a,b = record(1797791000),record(1797790988)
    a.rollID,a.chatID = 5,"4242"
    a.players[me]={choice="Greed"}
    b.stamp="0:4242:840505033:7431"
    b.hasRoster=true
    b.winner,b.closedAt=winner,a.at+29
    b.players[me]={choice="Greed",roll=37}
    b.players[winner]={choice="Greed",roll=81}
    return a,b
end
local a,b=pair()
NeedForGreedDB={a,b}
local sim=dofile("tests/client.lua")
local function check(n)
    SlashCmdList.NEEDFORGREED("ledger")
    local count=0
    for _,f in ipairs(sim.wow.frames) do
        if f:IsVisible() and f.data and f.data.drop and f:GetParent()==NeedForGreedSettingsPanel.viewport:GetScrollChild() then count=count+1 end
    end
    assert(count==n,("expected %d drops, saw %d"):format(n,count))
end
check(1)
assert(#NeedForGreedDB==2 and NeedForGreedDB[1]==a and not a.winner and b.winner==winner)
sim.links[55]="|Hitem:9000|h[Other]|h"
sim.fire("START_LOOT_ROLL",55,60000)
assert(#NeedForGreedDB==3)
check(2)
sim.load()
check(2)
local function expect(n,...)
    NeedForGreedDB={...}
    sim.load()
    check(n)
end
a,b=pair()
b.rollID=6
expect(2,a,b)
a,b=pair()
a.stamp="23:2:1000:7431"
expect(2,a,b)
a,b=pair()
a.players[me].choice="Need"
expect(2,a,b)
a,b=pair()
a.owner="Player-02"
expect(2,a,b)
a,b=pair()
a.at=b.at-3600
expect(2,a,b)
a,b=pair()
a.place="Uldaman"
expect(2,a,b)
a,b=pair()
a.link=a.link:gsub("812342","888888")
expect(2,a,b)
a,b=pair()
local c=pair()
c.rollID=6
expect(3,a,c,b)
a,b=pair()
a.players={}
expect(1,a,b)
expect(1,b,a)
a.chatID="4243"
expect(2,a,b)
a.chatID=nil
b.at=a.at+1
expect(2,a,b)
a,b=pair()
a.chatID="4243"
b.at=a.at+1
expect(2,a,b)
a,b=pair()
b.chatID="4243"
expect(2,a,b)
a,b=pair()
local _,c2=pair()
expect(3,a,b,c2)
print("PASS non-destructive historical reconciliation, ambiguity, conflicts and saved follow-up rolls")
