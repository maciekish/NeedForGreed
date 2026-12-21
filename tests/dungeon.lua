local sim=dofile("tests/client.lua")
local me="Iris-Forever"
local function check(expected)
    sim.flush()
    local bar=NeedForGreedPanel.bar
    local got
    for _,f in ipairs(sim.wow.frames) do
        if f:IsVisible() and f:GetParent()==bar and f.kind=="FontString" and f.text and f.text:find("%d+ / %d+") then
            got=f.text
        end
    end
    if not expected and sim.kind=="party" and bar.SetMeter then expected="0 / 0" end
    assert(got==expected,"expected "..tostring(expected)..", got "..tostring(got))
    assert(bar.progressButton:IsVisible()==(expected~=nil))
    if expected then
        local tip=bar.progressButton.tip
        assert(tip:find("Need") and tip:find(sim.zone,1,true))
    end
end
local function enter(zone,kind)
    sim.zone,sim.kind=zone,kind or "party"
    sim.fire("PLAYER_ENTERING_WORLD",false,false)
end
local id=0
local function roll(choice,winner)
    id=id+1
    local link="|Hitem:"..id.."|h[Drop]|h"
    sim.links[id]=link
    sim.fire("START_LOOT_ROLL",id)
    sim.fire("CHAT_MSG_LOOT","Iris has selected "..choice.." for: "..link)
    if winner then sim.fire("CHAT_MSG_LOOT",winner.." won: "..link) end
    return link
end
SlashCmdList.NEEDFORGREED()
roll("Need","Iris")
roll("Need","Rex")
roll("Greed","Iris")
local pending=roll("Need")
sim.fire("CHAT_MSG_LOOT","You passed on: |Hitem:900|h[Gem]|h")
sim.fire("CHAT_MSG_LOOT","Rex won: |Hitem:900|h[Gem]|h")
check("1 / 2")
for i=1,11 do roll("Need","Rex") end
check("1 / 13")
sim.load()
check("1 / 13")
SlashCmdList.NEEDFORGREED()
sim.fire("CHAT_MSG_LOOT","Iris won: "..pending)
check("2 / 14")
if NeedForGreedPanel.bar.SetMeter then assert(NeedForGreedPanel.bar.ratio==0) end
enter("Uldaman")
check(nil)
roll("Need","Rex")
check("0 / 1")
enter("Westfall","none")
check(nil)
roll("Need","Iris")
check(nil)
enter("The Deadmines")
check(nil)
roll("Need","Iris")
check("1 / 1")
sim.fire("PLAYER_ENTERING_WORLD",false,false)
check("1 / 1")
assert(sim.G.lifetime(NeedForGreedDB,me,{})[1].Need.n==17)
sim.ghost=true
enter("Westfall","none")
check(nil)
sim.ghost=false
enter("The Deadmines")
check("1 / 1")
local prior=roll("Need")
enter("Uldaman")
sim.fire("CHAT_MSG_LOOT","Iris won: "..prior)
check(nil)
roll("Need","Iris")
check("1 / 1")
sim.map=77
enter("Uldaman")
check(nil)
roll("Need","Rex")
check("0 / 1")
sim.difficulty=2
enter("Uldaman")
check(nil)
roll("Need","Iris")
check("1 / 1")
sim.owner="Player-02"
sim.load()
check(nil)
print("PASS character Need wins per dungeon, pending results, reload, re-entry and unlimited history")
