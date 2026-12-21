-- Integration check for SwicUI builds supporting SetProgress({hideProgress=true}).
local sim=dofile("tests/client.lua")
local me,other = "Iris-Forever","Fenn-Forever"
for i=1,10 do
    NeedForGreedDB[i]={link="|cnIQ3:|Hitem:"..i.."|h[Ring]|h|r",place="Uldaman",at=sim.clock,
        players={[me]={choice="Need",roll=i<=3 and 98 or 17},[other]={choice="Need",roll=65}},
        winner=i<=3 and me or other}
end

local function check(panel)
    local bar,mint=panel.bar,panel.theme.colors.mint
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
    assert(bar.progressButton:IsVisible() and bar.progressButton.tip:find("wins"))
    assert(bar.side and labels["3"] and labels["10"] or not bar.side and labels["3 / 10"])
end
for _,dock in ipairs({"BOTTOM","TOP","LEFT","RIGHT","CENTER"}) do
    NeedForGreedPrefs={drawerAnchor=dock,drawerDock=dock,drawerX=0,drawerY=0,theme="HUNTER"}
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
end
print("PASS clickable 3/10 without progress on all themes and docks, expanded, refreshed and collapsed")
