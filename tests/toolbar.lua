local sim=dofile("tests/client.lua")
local who="Pip-Forever"
NeedForGreedDB[1]={visit=sim.G.currentVisit,place=sim.zone,at=sim.clock,owner=UnitGUID("player"),
    link="|Hitem:11|h[Cap]|h",players={[who]={choice="Need",roll=77}},winner=who}
local p=NeedForGreedSettingsPanel
local function find(test) return sim.wow.find(test) end
local function row(key)
    return find(function(o) return o.data and o.data.key==key and o:GetParent()==p.viewport.child end)
end
local open=SlashCmdList.NEEDFORGREED
open("players")
local shared=find(function(o) return o.sharedToggle end)
local box=shared:GetParent()
local bar=box:GetParent()
local clip=bar:GetParent()
local function tick(t)
    p.viewport:Fire("OnUpdate",t)
    clip:Fire("OnUpdate",t)
end
local function back()
    return find(function(o) return o.text and o.text:find("‹  Back to",1,true) end):GetParent()
end
tick(1)
box:SetText("Pip")
row(who):Click()
local b=back()
assert(clip.clip and clip:GetHeight()==44 and b:GetParent()==clip,"toolbar needs its own clipping region")
tick(.04)
assert(bar:IsVisible() and shared:IsVisible() and bar:GetTop()>clip:GetTop())
assert(b:GetTop()<clip:GetTop() and b:GetTop()>clip:GetBottom())
assert(shared.mouse==false and box.mouse==false)
tick(1)
assert(not bar:IsVisible() and b:IsVisible() and not clip:GetScript("OnUpdate"))
row("drop1"):Click()
assert(row("drop0") and not clip:GetScript("OnUpdate"),"nested Back should stay still")
back():Click()
back():Click()
tick(.05)
assert(box:GetText()=="Pip")
assert(bar:GetTop()>clip:GetTop())
tick(1)
assert(not b:IsShown() and bar:IsVisible() and shared.mouse~=false and not clip:GetScript("OnUpdate"))
row(who):Click()
tick(.03)
open("settings")
assert(not clip:IsVisible() and not clip:GetScript("OnUpdate"))
open("ledger")
local prompt=find(function(o) return o:GetParent()==box and o.kind=="FontString" and o:GetWidth()==p.theme.metrics.width-102 end)
box:SetText("Cap")
row("drop1"):Click()
assert(box:GetText()=="Cap" and not prompt:IsShown(),"searched drop drew its query twice")
tick(.05)
p:Hide()
assert(not clip:GetScript("OnUpdate"))
open("ledger")
assert(box:IsVisible() and not b:IsShown() and box:GetText()=="")
local cvar=C_CVar
C_CVar={GetCVarBool=function(key) return key=="reducedMotion" end}
row("drop1"):Click()
assert(b:IsVisible() and not bar:IsShown() and not clip:GetScript("OnUpdate"),"reduced motion")
back():Click()
assert(box:IsVisible() and not b:IsShown() and not clip:GetScript("OnUpdate"))
C_CVar=cvar
print("PASS toolbar clips search, Shared and Back; restores query, handles nested and interrupted transitions")
