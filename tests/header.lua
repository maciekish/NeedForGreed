-- Integration check for SwicUI builds supporting SetProgress({hideProgress=true}).
local sim=dofile("tests/client.lua")
local me,other = "Iris-Forever","Fenn-Forever"
for i=1,10 do
    NeedForGreedDB[i]={link="|cnIQ3:|Hitem:"..i.."|h[Ring]|h|r",place=sim.zone,owner=UnitGUID("player"),at=sim.clock,
        players={[me]={choice="Need",roll=i<=3 and 98 or 17},[other]={choice="Need",roll=65}},
        winner=i<=3 and me or other}
end

local function check(panel)
    local bar,mint=panel.bar,panel.theme.colors.mint
    local journal=assert(bar.journalButton)
    local gear=sim.wow.find(function(b) return b:GetParent()==bar and b.tip=="Settings" end)
    local art=sim.wow.find(function(o) return o:GetParent()==journal and o.texture and o.texture:find("Journal") end)
    assert(art:IsVisible() and art:GetWidth()==22)
    assert(journal:IsVisible() and journal.tip=="Open journal")
    assert(not panel:IsShown() or not panel.foot:IsShown())
    if bar.side then
        assert(bar.progressButton:GetBottom()>=journal:GetTop() and journal:GetBottom()>=gear:GetTop())
    else
        assert(bar.progressButton:GetRight()<=journal:GetLeft() and journal:GetRight()<=gear:GetLeft())
    end
    local labels={}
    for _,f in ipairs(sim.wow.frames) do
        local parent=f:GetParent()
        if parent and (parent==bar or parent:GetParent()==bar) and f:IsVisible() then
            if f.kind=="FontString" then labels[f:GetText()]=true end
            local color=f.color
            if f.kind=="Texture" and f.layer=="OVERLAY" and color then
                assert(color[1]~=mint[1] or color[2]~=mint[2] or color[3]~=mint[3],"visible progress meter")
            end
        end
    end
    assert(bar.progressButton:IsVisible() and bar.progressButton.tip:find("Need wins") and bar.progressButton.tip:find(sim.zone))
    assert(bar.side and labels["3"] and labels["10"] or not bar.side and labels["3 / 10"])
end
for _,dock in ipairs({"BOTTOM","TOP","LEFT","RIGHT","CENTER"}) do
    NeedForGreedPrefs={drawerAnchor=dock,drawerDock=dock,drawerX=0,drawerY=0,theme="HUNTER"}
    NeedForGreedVisits={{owner=UnitGUID("player"),name=me,place=sim.zone,started=sim.clock}}
    for _,d in ipairs(NeedForGreedDB) do d.visit=1 end
    NeedForGreedPrefs.dungeon={visit=1,place=sim.zone,first=1,started=sim.clock}
    sim.load()
    local panel=NeedForGreedPanel
    for _,theme in ipairs(SwicUI.themes) do
        for _,id in ipairs({theme.id,SwicUI.variants[theme.id].id}) do
            assert(panel:SetTheme(id))
            check(panel)
            SlashCmdList.NEEDFORGREED()
            panel:Fire("OnUpdate",1)
            check(panel)
            sim.G.changed()
            sim.flush()
            check(panel)
            SlashCmdList.NEEDFORGREED()
            panel:Fire("OnUpdate",1)
            check(panel)
        end
    end
    sim.kind="none"
    sim.fire("PLAYER_ENTERING_WORLD",false,false)
    sim.flush()
    assert(not panel.bar.progressButton:IsVisible())
    panel.bar.journalButton:Click()
    assert(NeedForGreedSettingsPanel:IsShown() and not panel:IsShown())
    NeedForGreedSettingsPanel:Hide()
    for _,f in ipairs(sim.wow.frames) do
        local parent=f:GetParent()
        if parent and (parent==panel.bar or parent:GetParent()==panel.bar) and f:IsVisible() then
            assert(not (f.kind=="FontString" and (f:GetText() or ""):find("%d")),"visible empty dungeon counter: "..(f.text or ""))
        end
    end
    INSTANCE_RESET_SUCCESS="%s has been reset."
    sim.fire("CHAT_MSG_SYSTEM",sim.zone.." has been reset.")
    sim.kind="party"
    sim.fire("PLAYER_ENTERING_WORLD",false,false)
    sim.flush()
    local zeros=0
    for _,f in ipairs(sim.wow.frames) do
        local parent=f:GetParent()
        if parent and (parent==panel.bar or parent:GetParent()==panel.bar) and f:IsVisible()
            and (f.text=="0 / 0" or f.text=="0") then zeros=zeros+1 end
    end
    assert(zeros==(panel.bar.side and 2 or 1),"new run did not reset to zero")
    assert(panel.bar.progressButton:IsVisible(),"0 / 0 should still open the journal")
    panel.bar.progressButton:Click()
    assert(NeedForGreedSettingsPanel:IsShown())
    NeedForGreedSettingsPanel:Hide()
end
print("PASS clickable 3/10 without progress on all themes and docks, expanded, refreshed and collapsed")
