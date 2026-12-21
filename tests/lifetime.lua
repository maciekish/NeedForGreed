-- Start from an existing installation with no saved favorites.
NeedForGreedPrefs={theme="parchment",enabled={minimap=false}}
local sim=dofile("tests/client.lua")
local db, prefs = NeedForGreedDB, NeedForGreedPrefs
local me, rex, alt, pip = "Iris-Forever", "Rex-Forever", "Rex-Other", "Pip-Forever"
local function visible(test)
    for _, f in ipairs(sim.wow.frames) do if f:IsVisible() and test(f) then return f end end
end
local function label(text) return visible(function(f) return f.text==text end) end
local function click(text) assert(label(text),text):GetParent():Click() end
local function row(key)
    return visible(function(f) return f.data and f.data.key==key end)
end
local function box() return visible(function(f) return f.kind=="EditBox" end) end
local function add(winner, mine, theirs, other)
    db[#db+1]={at=sim.clock-86400*#db,place="Deadmines",link="|Hitem:5194|h[Axe]|h",winner=winner,
        players={[me]={choice=mine},[rex]={choice=theirs},[alt]={choice=other},[pip]={choice="Pass"}}}
end
SlashCmdList.NEEDFORGREED("lifetime")
assert(not box() and label("Edit favorites  ·  0/2"))
assert(row(me..":Need").data.value=="—" and row(me..":Greed").data.detail=="0 wins  ·  0 losses")
click("Edit favorites  ·  0/2")
assert(label("No other players recorded yet."))
click("Done")
add(me,"Need","Greed","Pass")
add(rex,"Need","Need","Greed")
add(alt,"Greed","Greed","Greed")
add(rex,"Pass","Need","Pass")
add(nil,"Need","Need","Greed")
sim.G.changed()
sim.flush()
assert(row(me..":Need").data.detail=="1 win  ·  1 loss" and row(me..":Need").data.value=="50%")
assert(row(me..":Greed").data.detail=="0 wins  ·  1 loss" and row(me..":Greed").data.value=="0%")
assert(label("Iris (You)  ·  Both  1W / 2L  ·  33%"))
click("Ledger")
box():SetText("from:2050-01-01")
assert(label("Nothing matches this search."))
click("Lifetime")
assert(not box() and row(me..":Need").data.value=="50%")
click("Edit favorites  ·  0/2")
local query=box()
assert(query:GetText()=="" and not row(me))
query:SetFocus()
query:SetText("REX")
query:Fire("OnEnterPressed")
assert(not query:HasFocus())
assert(row(rex) and row(alt) and not row(pip))
row(rex):Click()
assert(row(rex).data.value=="Remove" and row(alt).data.value=="Add")
row(alt):Click()
query:SetText("")
row(pip):Click()
assert(row(pip).data.value=="Full" and #prefs.favorites==2)
assert(prefs.favorites[1]==rex and prefs.favorites[2]==alt)
click("Done")
assert(row(rex..":Need").data.detail=="2 wins  ·  0 losses")
assert(row(rex..":Greed").data.detail=="0 wins  ·  2 losses")
assert(row(alt..":Greed").data.value=="50%" and row(alt..":Need").data.value=="—")
assert(not row(pip..":Need") and row(me..":Need"))
click("Ledger")
assert(box():GetText()=="from:2050-01-01")
sim.load()
SlashCmdList.NEEDFORGREED("lifetime")
assert(row(alt..":Need") and row(rex..":Greed") and row(me..":Need") and not box())
click("Edit favorites  ·  2/2")
row(rex):Click()
row(pip):Click()
click("Done")
assert(not row(rex..":Need") and row(pip..":Greed").data.value=="—")
assert(prefs.favorites[1]==alt and prefs.favorites[2]==pip and #db==5)
assert(prefs.theme=="parchment" and prefs.enabled.minimap==false)
print("PASS lifetime W/L, filters, account history, realms, self, removal, limit, reload and zero attempts")
for i=1,40 do db[1].players["Player"..i.."-Forever"]={choice="Pass"} end
click("Edit favorites  ·  2/2")
assert(label("43 players  ·  Page 1 / 2"))
click("Next  ›")
assert(label("43 players  ·  Page 2 / 2"))
box():SetText("not a name")
assert(label("No matching players.") and not label("43 players  ·  Page 2 / 2"))
box():SetText("Rex-Other")
assert(row(alt) and not row(rex))
box():Fire("OnEscapePressed")
assert(not box() and row(alt..":Greed"))
click("Edit favorites  ·  2/2")
assert(box():GetText()=="")
click("Players")
assert(not label("Done") and label("Win rates by player"))
print("PASS favorite search, pagination, keyboard and view switching")
-- A long realm name must trim before the combined W/L, using the actual
-- artistic group font rather than the body font.
local long = "Valériannaxx-SchattenläuferDesNordens"
prefs.theme="HUNTER:art"
prefs.favorites={long}
sim.load()
local frame=getmetatable(UIParent).__index
local width=frame.GetUnboundedStringWidth
local measured=false
function frame:GetUnboundedStringWidth()
    if self.text:find("Both  0W / 0L",1,true) then
        assert(self.font==NeedForGreedSettingsPanel.theme.fonts.group,"wrong Lifetime header font")
        measured=true
    end
    return width(self)
end
SlashCmdList.NEEDFORGREED("lifetime")
frame.GetUnboundedStringWidth=width
local heading=visible(function(f) return f.section==long end)
assert(measured and heading.titleText:GetText():find("…  ·  Both  0W / 0L",1,true))
assert(row(long..":Need").tip:find(long,1,true))
print("PASS long realm names preserve totals in the active header font")
heading:Click()
NeedForGreedSettingsPanel.viewport:Fire("OnUpdate",1)
assert(not row(long..":Need") and row(me..":Greed"))
heading:Click()
NeedForGreedSettingsPanel.viewport:Fire("OnUpdate",1)
assert(row(long..":Need").value:GetText()=="—")
-- Character preferences change independently; the account ledger stays put.
NeedForGreedPrefs = nil
function UnitName() return "Rex" end
sim.load()
SlashCmdList.NEEDFORGREED("lifetime")
assert(row(rex..":Need").data.value=="100%" and not row(me..":Need"))
assert(#NeedForGreedPrefs.favorites==0 and #prefs.favorites==1)
print("PASS collapse/reopen and separate characters on the same account")
