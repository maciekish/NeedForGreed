local sim=dofile("tests/client.lua")
local me, other = "Iris-Forever","Dusk-Other"
local db = NeedForGreedDB
for i=1,62 do
    local players = {[other]={choice="Need",roll=88}}
    if i%2==0 then players[me]={choice="Need",roll=91} end
    db[i]={at=sim.clock-(i>60 and 0 or 86400),place="Gnomeregan",
        link="|Hitem:"..i.."|h[Gem "..i.."]|h",players=players,winner=i%2==0 and me or other}
end
local function find(test)
    for _,f in ipairs(sim.wow.frames) do if f:IsVisible() and test(f) then return f end end
end
local function label(t) return find(function(f) return f.text==t end) end
local function click(t) assert(label(t),t):GetParent():Click() end
local function row(k) return find(function(f) return f.data and f.data.key==k end) end
local p = NeedForGreedSettingsPanel
SlashCmdList.NEEDFORGREED("journal")
assert(not NeedForGreedPanel:IsShown() and row("drop1").data.drop==db[62])
click("All dates")
assert(label("2 drops"))
click("All players")
assert(label("1 drop") and row("drop1").data.drop==db[62])
click("My rolls")
click("Today only")
click("Newest first")
assert(label("Oldest first") and row("drop1").data.drop==db[1])
p:Fire("OnMouseWheel",-6)
local pos=p.viewport:GetVerticalScroll()
assert(pos>0)
row("drop12"):Click()
assert(row("drop0").data.drop==db[12] and row("roll1").meter:IsShown())
click("Item history")
assert(label("1 drop") and row("drop1").data.drop==db[12])
click("‹  Back to rolls")
click("Winner history")
assert(label("31 drops  ·  Page 1 / 2"))
click("‹  Back to rolls")
row("roll2"):Click()
click("Add favorite")
assert(NeedForGreedPrefs.favorites[1]==other)
click("Remove favorite")
assert(#NeedForGreedPrefs.favorites==0)
click("‹  Back to rolls")
click("‹  Back to Ledger")
assert(p.viewport:GetVerticalScroll()==pos and label("Oldest first"))
row("drop30"):Click()
click("Next  ›")
assert(row("drop0").data.drop==db[31])
click("‹  Prev")
assert(row("drop0").data.drop==db[30])
click("Next  ›")
click("‹  Back to Ledger")
assert(row("drop31").data.drop==db[31] and p.viewport:GetVerticalScroll()==0)
click("Wins")
assert(not label("All players") and not label("My rolls"))
assert(row("drop1").data.drop==db[62] and row("drop2").data.drop==db[60])
assert(label("31 wins  ·  Page 1 / 2") and not row("drop2").meter:IsShown())
click("Ledger")
local box=find(function(f) return f.kind=="EditBox" end)
box:SetText("#1")
assert(label("1 drop") and row("drop1").data.drop==db[1])
click("Lifetime")
row(me..":Need"):Click()
assert(label("31 drops  ·  Page 1 / 2"))
click("‹  Back to Lifetime")
assert(row(me..":Greed"))
print("PASS full archive, today, mine, reverse order, item IDs, nested navigation, favorites and cross-page inspection")
