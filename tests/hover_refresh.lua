local sim=dofile("tests/client.lua")
local who="Joe-Forever"
local drop={at=sim.clock,owner=UnitGUID("player"),place=sim.zone,visit=sim.G.currentVisit,
    link="|Hitem:10|h[Cap]|h",players={[who]={choice="Need",class="HUNTER"}},winner=who}
NeedForGreedDB[1]=drop
local p=NeedForGreedSettingsPanel
local function hover(tab,key,icon)
    SlashCmdList.NEEDFORGREED(tab)
    p.viewport:Fire("OnUpdate",1)
    local r=sim.wow.find(function(o) return o.data and o.data.key==key and o:GetParent()==p.viewport.child end)
    local target=icon and r.iconButton or r
    function target:IsMouseOver() return true end
    target:Fire("OnEnter")
    assert(GameTooltip:IsShown() and GameTooltip:GetOwner()==target)
    return target
end
local r=hover("dungeons","visit1")
local timer=sim.wow.find(function(o) return o:GetHeight()==44 and o:GetScript("OnUpdate") end)
sim.clock=sim.clock+1
timer:Fire("OnUpdate",1)
assert(GameTooltip:IsShown() and GameTooltip:GetOwner()==r,"lost visit tooltip on timer tick")
r:Fire("OnLeave")
r=hover("players",who)
sim.G.refreshSharing()
assert(GameTooltip:IsShown() and GameTooltip:GetOwner()==r,"lost player tooltip on sharing refresh")
r:Fire("OnLeave")
r=hover("ledger","drop1",true)
sim.G.changed()
sim.flush()
assert(GameTooltip:IsShown() and GameTooltip:GetOwner()==r and GameTooltip.hyperlink==drop.link)
NeedForGreedDB[2]={at=sim.clock,place=sim.zone,link="|Hitem:11|h[New]|h",players={}}
sim.G.changed()
sim.flush()
assert(not GameTooltip:IsShown(),"recycled icon resurrected a different tooltip")
print("PASS visit, player and item-icon tooltip refresh; no stale tooltip on reuse")
