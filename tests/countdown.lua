local sim=dofile("tests/client.lua")
local function link(id) return "|cnIQ3:|Hitem:"..id.."|h[Ring "..id.."]|h|r" end
local function chat(text) sim.fire("CHAT_MSG_LOOT",text) end
local function native(id,done)
    local d=sim.drops[id] or {lootListKey=id,startTime=C_LootHistory.GetLootHistoryTime(),itemHyperlink=link(id)}
    sim.drops[id]=d
    if done then d.winner={playerName="Iris",state=0,roll=91} end
    sim.fire("LOOT_HISTORY_UPDATE_DROP",1,id)
    sim.flush()
end
local function step(seconds)
    sim.clock=sim.clock+seconds
    local p=NeedForGreedPanel
    p:Fire("OnUpdate",seconds)
    p.bar:Fire("OnUpdate",seconds)
end
local function ratio(fraction)
    local p=NeedForGreedPanel
    assert(p:IsShown() and not p:IsClosing() and p.bar.expanded,"expected an expanded drawer")
    assert(math.abs(p.bar.ratio-fraction)<.0001,"wrong countdown: "..p.bar.ratio)
end
local function closed()
    local p=NeedForGreedPanel
    assert(not p:IsShown() and not p.bar.expanded and not p.bar:GetScript("OnUpdate"))
end
local function toggle()
    sim.wow.find(function(b) return b:GetParent()==NeedForGreedPanel.bar and b.kind=="Button" and not b.tip end):Click()
end

local drawer=NeedForGreedPanel
if drawer.bar.hoverDriver then
    function drawer.bar:IsMouseOver() return true end
    drawer.bar:Fire("OnEnter")
    drawer.bar.hoverDriver:Fire("OnUpdate",.2)
    assert(drawer:IsPeeking() and drawer:IsShown())
end
sim.links[1]=link(1)
sim.fire("START_LOOT_ROLL",1)
if drawer.bar.hoverDriver then
    assert(not drawer:IsPeeking() and not drawer.bar.hoverDriver:GetScript("OnUpdate"))
end
chat("You have selected Need for: "..link(1))
chat("Need Roll - 91 for "..link(1).." by Iris")
native(1,false)
local function waiting()
    local p=NeedForGreedPanel
    assert(p:IsShown() and not p:IsClosing() and p.bar.expanded,"pending roll must open the drawer")
    assert(not p.bar:GetScript("OnUpdate"),"timer running while waiting")
    if p.bar.SetMeter then assert(p.bar.ratio==0,"countdown visible during roll") end
end
waiting()
step(65)
waiting()
native(1,true)
ratio(1)
step(30)
ratio(.5)
native(1,true)
sim.fire("LOOT_HISTORY_UPDATE_ENCOUNTER",1)
sim.flush()
ratio(.5)
step(29)
ratio(1/60)
step(1)
assert(NeedForGreedPanel:IsClosing())
step(.3)
closed()
native(1,true)
closed()
sim.load()
native(1,true)
closed()

-- A pending choice suspends the close, even at the last second. Only the
-- final follow-up result starts the next minute. Replays are inert.
native(41,false)
waiting()
native(42,false)
sim.load()
sim.fire("PLAYER_ENTERING_WORLD",false,true)
sim.flush()
waiting()
native(41,true)
step(75)
waiting()
native(42,true)
ratio(1)
step(59)
chat("Rex has selected Need for: "..link(43))
sim.flush()
waiting()
step(5)
waiting()
chat("Everyone passed on: "..link(43))
sim.flush()
ratio(1)
step(60)
step(.4)
closed()
native(44,false)
waiting()
toggle()
step(.4)
native(44,false)
closed()
toggle()
step(.4)
native(44,true)
step(61)
assert(NeedForGreedPanel:IsShown() and not NeedForGreedPanel.bar:GetScript("OnUpdate"))
toggle()
step(.4)
closed()

-- Coalesced chat updates should open once. Only a different result resets the deadline.
chat("You have selected Need for: "..link(2))
chat("You won: "..link(2))
sim.flush()
ratio(1)
step(1)
chat("You won: "..link(2))
sim.flush()
ratio(59/60)
native(2,true)
ratio(59/60)
step(29)
chat("Everyone passed on: "..link(3))
sim.flush()
ratio(1)
step(30)
ratio(.5)
SlashCmdList.NEEDFORGREED("journal")
step(30)
step(.3)
closed()
assert(NeedForGreedSettingsPanel:IsShown(),"closing the drawer closed the journal")
NeedForGreedSettingsPanel:Hide()

for _,dock in ipairs({"LEFT","RIGHT","BOTTOM","TOP","CENTER"}) do
    NeedForGreedDB={}
    sim.drops={}
    NeedForGreedPrefs={drawerAnchor=dock,drawerDock=dock,drawerX=0,drawerY=0,theme="HUNTER"}
    sim.load()
    local p=NeedForGreedPanel
    local id=10
    native(id,true)
    step(15)
    ratio(.75)
    step(15)
    ratio(.5)
    p:Resize()
    p:SetTheme("parchment:art")
    ratio(.5)
    if p.bar.SetMeter then
        sim.wow.find(function(f) return f.text==(p.bar.side and "1" or "1 / 1") end)
    end
    step(29)
    toggle()
    assert(p:IsClosing())
    toggle()
    step(61)
    assert(p:IsShown() and not p:IsClosing() and not p.bar:GetScript("OnUpdate"),"stale timeout closed manual reopen")
    if p.bar.SetMeter then assert(p.bar.ratio==0) end
    native(id+1,true)
    step(61)
    assert(p:IsShown() and not p:IsClosing() and not p.bar:GetScript("OnUpdate"),"timed a manual drawer")
    SlashCmdList.NEEDFORGREED()
    step(.4)
    closed()
    native(id+2,true)
    ratio(1)
    toggle()
    step(.05)
    step(.35)
    closed()
    native(id+2,true)
    closed()
    native(id+3,true)
    step(60)
    assert(p:IsClosing())
    step(.08)
    native(id+4,true)
    ratio(1)
    step(60)
    step(.3)
    closed()
end
-- The countdown must not own the list's scroll animation or another window.
local p=NeedForGreedPanel
for i=20,26 do native(i,true) end
step(1)
p:Fire("OnMouseWheel",-1)
p.body:Fire("OnUpdate",.4)
assert(p.viewport:GetVerticalScroll()>0)
step(29)
ratio(.5)
sim.wow.find(function(b) return b:GetParent()==p.bar and b.tip=="Open journal" end):Click()
assert(NeedForGreedSettingsPanel:IsShown())
step(1)
ratio(29/60)
SlashCmdList.NEEDFORGREED()
step(.4)
closed()
SlashCmdList.NEEDFORGREED()
step(65)
assert(p:IsShown() and not p:IsClosing() and not p.bar:GetScript("OnUpdate"))

-- A second chat notification with no native data is still the same result.
NeedForGreedDB={}
sim.drops={}
sim.load()
chat("Rex won: "..link(81))
sim.flush()
step(10)
chat("Rex won: "..link(81))
sim.flush()
assert(#NeedForGreedDB==1,"duplicate announcement created another result")
ratio(50/60)

-- Identical drops: the first native winner is for the other open roll.
NeedForGreedDB={}
sim.drops={}
sim.load()
local item,start=link(77),C_LootHistory.GetLootHistoryTime()
for id=91,92 do
    sim.links[id]=item
    sim.fire("START_LOOT_ROLL",id)
end
chat("Rex won: "..item)
sim.flush()
step(10)
sim.drops[1]={lootListKey=101,startTime=start,itemHyperlink=item,winner={playerName="Iris",state=0,roll=85}}
native(1,false)
assert(#NeedForGreedDB==2 and NeedForGreedDB[1].winner=="Rex-Forever"
    and NeedForGreedDB[2].winner=="Iris-Forever","second result replaced the first winner")
ratio(1)
step(10)
sim.drops[2]={lootListKey=102,startTime=start,itemHyperlink=item,rollInfos={{playerName="Rex",isWinner=true}}}
native(2,false)
ratio(50/60)


-- Both winners were already announced before either native roster was ready.
NeedForGreedDB={}
sim.drops={}
sim.load()
item,start=link(78),C_LootHistory.GetLootHistoryTime()
for id=93,94 do
    sim.links[id]=item
    sim.fire("START_LOOT_ROLL",id)
end
chat("Rex won: "..item)
chat("Iris won: "..item)
sim.flush()
assert(#NeedForGreedDB==2 and NeedForGreedDB[1].winner and NeedForGreedDB[2].winner)
step(10)
sim.drops[1]={lootListKey=103,startTime=start,itemHyperlink=item}
native(1,false)
step(10)
sim.drops[1].winner={playerName="Rex",state=3,roll=76}
native(1,false)
ratio(40/60)

print("PASS 60s result drawer, reset, replay, manual override, journal isolation and all dock positions")
