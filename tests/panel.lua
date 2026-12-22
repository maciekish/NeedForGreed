NeedForGreedPrefs = {classTheme=true,enabled={minimap=false},scalePercent=85,x=35,y=37}
local sim = dofile("tests/client.lua")
local wow, main, settings, prefs = sim.wow, NeedForGreedPanel, NeedForGreedSettingsPanel, NeedForGreedPrefs
local function label(text)
    for _,f in ipairs(wow.frames) do
        if f:IsVisible() and f.text==text then return f end
    end
end
local function button(text) assert(label(text),text):GetParent():Click() end
local function row(key) return wow.find(function(f) return f.data and f.data.key==key end) end
local function tab(name) wow.find(function(f) return f.navKey==name end):Click() end
local slash = SlashCmdList.NEEDFORGREED
assert(SLASH_NEEDFORGREED1=="/needforgreed" and SLASH_NEEDFORGREED2=="/nfg")
slash()
assert(label("Your first group roll will appear here.") and not label("Scale"))
assert(main:GetScale()==.85 and main:IsShown() and not NeedForGreedMinimapButton:IsShown())
main:Fire("OnUpdate",1)
assert(main.bar:IsShown() and not label("Ledger") and not label("Scale"))
assert(not main.foot:IsShown() and not label("Open journal  ›"))
wow.find(function(f) return f:GetParent()==main.bar and f.tip=="Open journal" end):Click()
assert(settings:IsShown() and label("Ledger") and not label("Scale"))
local search = wow.find(function(f) return f.kind=="EditBox" end)
search:SetText("a")
assert(label("Nothing matches this search."))
search:Fire("OnEscapePressed")
assert(search:GetText()=="")
button("Wins")
assert(label("No confirmed wins yet."))
local link="|Hitem:5194::::::::60:|h[Taskmaster Axe]|h"
sim.fire("CHAT_MSG_LOOT","You have selected Need for: "..link)
sim.fire("CHAT_MSG_LOOT","Rex has selected Greed for: "..link)
sim.fire("CHAT_MSG_LOOT","You won: "..link)
sim.flush()
main:Hide()
assert(label("Taskmaster Axe") and label("Won") and not label("Iris"))
assert(row("drop1").data.detail:find("Need",1,true))
button("Taskmaster Axe")
assert(label("Won") and not label("Lost") and label("2 participants"))
assert(row("roll2").value:GetText()=="" and row("roll2").tip:find("You won",1,true))
local first = NeedForGreedDB[1]
local other = "Valérianna-SomeVeryLongRealm"
first.players[other],first.winner = first.players["Iris-Forever"],other
first.players["Iris-Forever"] = nil
first.players["Pip-Forever"] = {choice="Pass"}
sim.G.changed()
sim.flush()
assert(row("roll1").value:GetText()=="Won" and row("roll3").value:GetText()=="Passed")
assert(row("roll2").value:GetText()=="" and row("roll2").tip:find(other,1,true))
first.players["Iris-Forever"],first.winner = first.players[other],"Iris-Forever"
first.players[other],first.players["Pip-Forever"] = nil,nil
sim.G.changed()
sim.flush()
sim.shift=true
button("Taskmaster Axe")
assert(sim.linked==link)
sim.shift=false
button("‹  Back to Wins")
button("Players")
assert(label("Both  100%") and label("Need  100%    Greed  —"))
assert(row("Iris-Forever").tip:match("1 / 1"))
button("Rex")
assert(row("drop1").value:GetText()=="You" and not label("Lost") and label("‹  Back to Players"))
assert(#sim.G.query(NeedForGreedDB,"Ledger","rex lost")==1)
button("Taskmaster Axe")
button("‹  Back to Rex")
button("‹  Back to Players")
button("Ledger")
search:SetText("axe rex")
assert(label("Taskmaster Axe"))
search:SetFocus()
search:Fire("OnEnterPressed")
assert(not search:HasFocus())
wow.find(function(f) return f.text=="X" and f:GetParent():GetWidth()==32 end):GetParent():Click()
assert(search:GetText()=="" and search:HasFocus())
print("PASS empty, live refresh, tabs, drop and player drill-down, shift-link, text search")
for i=1,62 do
    table.insert(NeedForGreedDB,{link="|Hitem:1206:|h[Épée enchantée de la garde impériale "..i.."]|h",place="Maraudon",
        at=sim.clock+i,winner="Iris-Forever",players={["Iris-Forever"]={choice="Greed",roll=94}}})
end
slash("ledger")
assert(label("63 drops  ·  Page 1 / 3") and not label("‹  Prev"))
button("Next  ›")
button("Next  ›")
assert(label("63 drops  ·  Page 3 / 3") and not label("Next  ›") and label("Taskmaster Axe"))
button("‹  Prev")
assert(label("63 drops  ·  Page 2 / 3") and not label("Taskmaster Axe"))
search:SetText("taskmaster")
assert(label("Taskmaster Axe") and not label("Next  ›"))
slash()
main:Fire("OnUpdate",1)
wow.find(function(f) return f.tip=="Settings" end):Click()
assert(settings:IsShown() and label("Scale") and main:IsShown())
if main.bar.hoverDriver then
    assert(row("expandOnHover").data.on)
    row("expandOnHover"):Click()
    assert(prefs.enabled.expandOnHover==false and not row("expandOnHover").data.on)
    row("expandOnHover"):Click()
    assert(prefs.enabled.expandOnHover)
end
row("minimap"):Click()
assert(NeedForGreedMinimapButton:IsShown())
local slider=wow.find(function(f) return f:GetScript("OnMouseDown") and f:GetWidth()>100 end)
wow.mouse(slider:GetRight()*slider:GetEffectiveScale(),0,true)
slider:Fire("OnMouseDown","LeftButton")
slider:Fire("OnMouseUp","LeftButton")
assert(prefs.scalePercent==125 and main:GetScale()==1.25 and settings:GetScale()==1.25)
slider:Fire("OnMouseDown","RightButton")
assert(main:GetScale()==.75 and settings:GetScale()==.75 and prefs.x==35 and prefs.settingsPosition.anchor=="CENTER")
tab("Theme")
if SwicUI.bindThemes then
    assert(not row("themeSync").data.on)
    row("parchment").clean:Click()
    row("themeSync"):Click()
    row("auto").art:Click()
    assert(row("themeSync").data.on and row("auto").data.on)
    assert(prefs.theme=="parchment" and settings.theme.id=="HUNTER:art" and main.theme.id=="HUNTER:art")
    row("themeSync"):Click()
    assert(not row("themeSync").data.on and settings.theme.id=="parchment" and main.theme.id=="parchment")
end
local total=0
for _,theme in ipairs(SwicUI.themes) do
    for _,art in ipairs({false,true}) do
        local card=row(theme.id)
        local target=art and card.art or card.clean
        target:Click()
        local id=art and SwicUI.variants[theme.id].id or theme.id
        assert(prefs.theme==id and main.theme.id==id and settings.theme.id==id)
        assert(card.selection:IsShown()==not art and card.art.selection:IsShown()==art)
        total=total+1
    end
end
assert(total==32)
local box=wow.find(function(f) return f.kind=="EditBox" and f~=search end)
box:SetText("parchment")
assert(row("parchment").art:IsShown())
box:SetText("nothinghere")
assert(label("No matching settings"))
box:SetText("")
row("auto").art:Click()
assert(prefs.theme=="HUNTER:art" and prefs.classTheme)
settings:Hide()
NeedForGreedMinimapButton:Click("LeftButton")
main:Fire("OnUpdate",1)
assert(not main:IsShown())
assert(search:GetText()=="" and not search:HasFocus())
NeedForGreedMinimapButton:Click("RightButton")
assert(settings:IsShown() and not main:IsShown())
sim.class="MAGE"
sim.load()
assert(NeedForGreedPanel.theme.id=="MAGE:art" and NeedForGreedMinimapButton:IsShown() and #NeedForGreedDB==63)
SlashCmdList.NEEDFORGREED("settings")
assert(NeedForGreedSettingsPanel:IsShown() and not NeedForGreedPanel:IsShown())
print("PASS pagination, minimap, scale, independent placement, searchable settings, all 32 theme choices, reload")
SLASH_NEEDFORGREED2,SLASH_OTHER1 = nil,"/NFG"
sim.load()
assert(SLASH_NEEDFORGREED2==nil and SLASH_NEEDFORGREED1=="/needforgreed")
