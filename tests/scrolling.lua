local sim=dofile("tests/client.lua")
local who="Pip-Forever"
for i=1,64 do
    NeedForGreedDB[i]={at=sim.clock-i,place=sim.zone,owner=UnitGUID("player"),visit=sim.G.currentVisit,
        link="|Hitem:"..i.."|h[Gem "..i.."]|h",winner="Iris-Forever",players={[who]={choice="Need",roll=76},["Iris-Forever"]={choice="Need",roll=91}}}
end
local p=NeedForGreedSettingsPanel
local v=p.viewport
local function row(key)
    return sim.wow.find(function(o) return o.data and o.data.key==key and o:GetParent()==v.child end)
end
local function button(text)
    sim.wow.find(function(o) return o.text==text end):GetParent():Click()
end
local function settle()
    v:Fire("OnUpdate",.3)
    p.body:Fire("OnUpdate",.3)
end
local function drag()
    local track=sim.wow.find(function(o)
        return o:GetParent()==p.body and o:GetWidth()==p.theme.metrics.track and o:GetScript("OnMouseDown")
    end)
    assert(track.mouse and track:GetTop()<=v:GetTop() and track:GetBottom()>=v:GetBottom())
    for _,r in ipairs({v.child:GetChildren()}) do
        if r.data and r:IsVisible() then
            assert(track:GetFrameLevel()>r:GetFrameLevel(),"row intercepts thumb presses")
        end
    end
    local function cursor(pos) sim.wow.mouse(0,(track:GetTop()-pos)*track:GetEffectiveScale(),true) end
    cursor(5)
    track:Fire("OnMouseDown","LeftButton")
    cursor(95)
    track:Fire("OnUpdate",.03)
    local midway=v:GetVerticalScroll()
    assert(midway>0)
    sim.G.changed()
    sim.flush()
    assert(track:IsVisible() and track:GetScript("OnUpdate") and v:GetVerticalScroll()==midway)
    cursor(245)
    track:Fire("OnUpdate",.03)
    assert(v:GetVerticalScroll()>midway,"drag interrupted by refresh")
    track:Fire("OnMouseUp","LeftButton")
    sim.wow.mouse(0,0,false)
    assert(not track:GetScript("OnUpdate"))
end
local open=SlashCmdList.NEEDFORGREED
open("ledger")
local box=sim.wow.find(function(o) return o.kind=="EditBox" and o:GetWidth()==p.theme.metrics.width-62 end)
local function check()
    settle()
    for _,action in ipairs({"wheel","drag"}) do
        p:Fire("OnMouseWheel",100)
        assert(v:GetVerticalScroll()==0)
        if action=="wheel" then p:Fire("OnMouseWheel",-4) else drag() end
        local scrolled=v:GetVerticalScroll()
        assert(scrolled>0,action)
        sim.G.changed()
        sim.flush()
        -- Client edit notifications can arrive after SetText or changes to
        -- text insets, including while an old search box is hidden.
        box:Fire("OnTextChanged",false)
        assert(v:GetVerticalScroll()==scrolled,action.." reset without a search edit")
    end
end
check()
for _,control in ipairs({v,row("drop18"),row("drop18").iconButton}) do
    p:Fire("OnMouseWheel",100)
    control:Fire("OnMouseWheel",-1)
    assert(v:GetVerticalScroll()==p.theme.metrics.rowHeight,"wheel over child control")
end
button("Next  ›")
check()
assert(row("drop31"))
local pos=v:GetVerticalScroll()
row("drop50"):Click()
settle()
button("‹  Back to Ledger")
settle()
box:Fire("OnTextChanged",false)
assert(row("drop31") and v:GetVerticalScroll()==pos)
box:SetText("#2")
assert(v:GetVerticalScroll()==0 and row("drop1").data.drop==NeedForGreedDB[2])
box:SetText("")
open("dungeons")
settle()
row("visit1"):Click()
check()
open("wins")
check()
open("players")
settle()
row(who):Click()
check()
print("PASS wheel and thumb across ledger pages, search, Back, dungeon, Wins and player history")
