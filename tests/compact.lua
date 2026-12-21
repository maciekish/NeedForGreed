local sim = dofile("tests/client.lua")
local panel, db = NeedForGreedPanel, NeedForGreedDB
local height = panel.theme.metrics.rowHeight
local function visible(test)
    for _,f in ipairs(sim.wow.frames) do
        if f:IsVisible() and test(f) then return f end
    end
end
local function click(text)
    assert(visible(function(f) return f.text==text end),text):GetParent():Click()
end
local function add(i)
    db[#db+1] = {at=sim.clock+i,place=sim.zone,owner=UnitGUID("player"),link="|Hitem:"..i.."|h[Drop "..i.."]|h",
        winner="Iris-Forever",players={["Iris-Forever"]={choice="Need",roll=95}}}
    sim.G.changed()
    sim.flush()
end
local function window(first,last)
    local count=0
    for _,f in ipairs(sim.wow.frames) do
        if f:IsVisible() and f.data and f.data.drop and f:GetParent()==panel.viewport:GetScrollChild() and
            f:GetBottom()<panel.viewport:GetTop()-.01 and f:GetTop()>panel.viewport:GetBottom()+.01 then
            local i=tonumber(sim.G.item(f.data.drop):match("%d+"))
            assert(i<=first and i>=last, "wrong drop: "..i)
            local bottom=NeedForGreedPrefs.drawerDock=="TOP" and first or last
            assert(f.separator:IsShown()==(i~=bottom),"extra or missing divider at drop "..i)
            count=count+1
        end
    end
    assert(count==first-last+1 and panel.viewport:GetHeight()==count*height,"wrong row count")
end
local function tick(dt)
    panel:Fire("OnUpdate",dt)
    panel.body:Fire("OnUpdate",dt)
end
local function wheel(delta)
    panel:Fire("OnMouseWheel",delta)
end
add(1)
SlashCmdList.NEEDFORGREED()
tick(.4)
window(1,1)
local one = panel:GetHeight()
add(2)
assert(panel:GetHeight()==one and panel:GetScript("OnUpdate"),"new row snapped into place")
tick(.08)
local middle = panel:GetHeight()
assert(middle>one and middle<one+height)
add(3)
assert(math.abs(panel:GetHeight()-middle)<.01,"interrupted animation jumped")
tick(.3)
assert(panel:GetHeight()==one+2*height and not panel:GetScript("OnUpdate"))
for i=4,15 do add(i) end
window(15,13)
assert(not panel:GetScript("OnUpdate"),"equal-height refresh animates")
local vp=panel.viewport
wheel(-1)
assert(vp:GetVerticalScroll()==0,"wheel input jumped")
tick(.016)
local start=vp:GetVerticalScroll()
assert(start>0 and start<height,"expected a partial pixel offset")
tick(.016)
assert(vp:GetVerticalScroll()>start)
tick(.6)
local rest=vp:GetVerticalScroll()
assert(visible(function(f) return f.data and f.data.key=="drop3" end).separator:IsShown(),
    "missing separator between the third and fourth rows")
assert(rest>start and rest<height and not panel.body:GetScript("OnUpdate"),"snapped to a whole row")
wheel(-1)
tick(.01)
local down=vp:GetVerticalScroll()
wheel(1)
tick(.01)
assert(vp:GetVerticalScroll()<down,"reversal continued in the wrong direction")
for _=1,24 do wheel(-1) end
tick(.6)
window(8,6)
local book = NeedForGreedSettingsPanel
assert(panel.bar.expanded and visible(function(f) return f.text=="15 / 15" end))
assert(not panel.foot:IsShown() and not visible(function(f) return f.tip=="Jump to latest" end))
sim.shift=true
click("Drop 6")
assert(sim.linked==db[6].link and not book:IsShown())
sim.shift=false
click("Drop 6")
assert(book:IsShown() and book:GetWidth()>panel:GetWidth() and book:GetHeight()==578)
assert(visible(function(f) return f.data and f.data.key=="drop0" and f.data.drop==db[6] end))
click("‹  Back to Ledger")
assert(book.viewport:GetHeight()==height*10)
assert(visible(function(f) return f.data and f.data.drop==db[1] end))
window(8,6)
wheel(1)
tick(.05)
assert(vp:GetVerticalScroll()>0 and vp:GetVerticalScroll()<height)
tick(1)
for _=1,24 do wheel(1) end
tick(1)
window(15,13)
local box=visible(function(f) return f.kind=="EditBox" end)
box:SetText("#2")
assert(visible(function(f) return f.data and f.data.drop==db[2] end))
book:Hide()
assert(box:GetText()=="" and not box:HasFocus())
panel.bar.progressButton:Click()
assert(book:IsShown() and box:IsVisible())
book:Hide()
assert(#db==15 and sim.G.lifetime(db,"Iris-Forever",{})[1].both.n==15)
print("PASS independent tracker, fractional wheel, reversal, 3 visible, 10 recent, full journal and animated resize")

local screen=UIParent:GetHeight()
UIParent:SetHeight(230)
NeedForGreedPrefs.scalePercent=125
panel:Resize()
tick(.5)
for _=1,30 do wheel(-1) end
tick(.6)
local f=assert(visible(function(row) return row.data and row.data.drop==db[6] end),"missing oldest row")
assert(f:GetBottom()>=vp:GetBottom()-.01 and f:GetTop()<=vp:GetTop()+.01,"oldest drop is clipped")
UIParent:SetHeight(screen)
NeedForGreedPrefs.scalePercent=75
panel:Resize()
tick(.5)
window(8,6)
print("PASS short-screen scroll limits and resize back to three rows")

for _,dock in ipairs({"LEFT","RIGHT","TOP","BOTTOM","CENTER"}) do
    local prefs = NeedForGreedPrefs
    prefs.drawerDock,prefs.drawerAnchor,prefs.drawerX,prefs.drawerY=dock,dock,0,0
    sim.load()
    panel=NeedForGreedPanel
    local bar=panel.bar
    local side=dock=="LEFT" or dock=="RIGHT"
    -- Released SwicUI versions ignore hideProgress. Check the request
    -- here; tests/header.lua verifies the rendered result on newer builds.
    local setProgress=panel.SetProgress
    function panel:SetProgress(state,expanded)
        assert(state.hideProgress and state.total==15 and state.missing==0)
        return setProgress(self,state,expanded)
    end
    assert(bar:IsShown() and not panel:IsShown() and not bar.expanded)
    local journal=sim.wow.find(function(b) return b:GetParent()==bar and b.tip=="Open journal" end)
    journal:Click()
    assert(NeedForGreedSettingsPanel:IsShown() and not panel:IsShown() and not bar.expanded)
    NeedForGreedSettingsPanel:Hide()
    assert(side and bar.side==dock or not side and not bar.side and bar:GetHeight()==42)
    local toggle=sim.wow.find(function(b) return b:GetParent()==bar and b.kind=="Button" and not b.tip end)
    toggle:Click()
    tick(.08)
    assert(bar.expanded and panel:IsShown() and (side and panel:GetWidth()<384 or not side and panel:GetHeight()<3*height))
    toggle:Click()
    tick(.04)
    assert(panel:IsClosing())
    toggle:Click()
    tick(.5)
    assert(panel:IsShown() and not panel:IsClosing() and panel:GetWidth()==384 and panel:GetHeight()==3*height)
    if dock=="BOTTOM" then assert(bar.growsUp) end
    window(15,13)
    toggle:Click()
    sim.G.changed()
    sim.flush()
    tick(.5)
    assert(not panel:IsShown() and bar:IsShown() and not bar.expanded)
    panel.SetProgress=setProgress
    assert(bar.progressButton:IsVisible())
    bar.progressButton:Click()
    assert(NeedForGreedSettingsPanel:IsShown())
    NeedForGreedSettingsPanel:Hide()
end
print("PASS shared Preflight drawer, four edges and floating, toggle, interruption and collapsed updates")
SlashCmdList.NEEDFORGREED()
tick(1)
SlashCmdList.NEEDFORGREED()
tick(.1)
panel:Fire("OnEvent","UI_SCALE_CHANGED")
assert(not panel:IsShown() and not panel.bar.expanded,"resizing reopened a closing drawer")
db[#db+1]={at=sim.clock,link="|Hitem:888|h[Roll]|h",place="Caverns",players={}}
SlashCmdList.NEEDFORGREED()
tick(1)
SlashCmdList.NEEDFORGREED("settings")
sim.wow.find(function(f) return f.navKey=="Theme" end):Click()
sim.wow.find(function(f) return f.data and f.data.key=="parchment" end).clean:Click()
local value=sim.wow.find(function(f) return f.data and f.data.drop==db[#db] end).value
local r,g,b=value:GetTextColor()
local dim=panel.theme.colors.dim
assert(r==dim[1] and g==dim[2] and b==dim[3],"stale tracker color")
print("PASS interrupted collapse during resize and live palette change")

sim.load(true)
panel=NeedForGreedPanel
local bar=panel.bar
local shortcut=sim.wow.find(function(b) return b:GetParent()==bar and b.tip=="Open journal" end)
assert(not bar.journalButton and not panel:IsShown())
for _,dock in ipairs({"LEFT","TOP","RIGHT","BOTTOM"}) do
    NeedForGreedPrefs.drawerAnchor,NeedForGreedPrefs.drawerDock=dock,dock
    panel:Resize()
    assert(shortcut:IsVisible() and shortcut:GetLeft()>=bar:GetLeft() and shortcut:GetRight()<=bar:GetRight())
    if bar.side then assert(shortcut:GetBottom()>bar.progressButton:GetTop())
    else assert(shortcut:GetLeft()==bar.progressButton:GetLeft()) end
    shortcut:Click()
    assert(NeedForGreedSettingsPanel:IsShown() and not panel:IsShown())
    NeedForGreedSettingsPanel:Hide()
end
print("PASS legacy book follows dock changes while collapsed")
if SwicUI.hasTheme("fms") then
    assert(panel:SetTheme("fms"))
    assert(shortcut:GetLeft()>=bar.progressButton:GetRight(),"instrument book covers the left-aligned count")
    assert(panel:SetTheme("HUNTER"))
    assert(shortcut:GetLeft()==bar.progressButton:GetLeft())
end

-- A top dock flips the visual order and wheel direction, not the drop IDs.
local function dockTest(dock,edge)
    NeedForGreedPrefs={drawerAnchor=dock,drawerDock=dock,drawerX=0,drawerY=0}
    sim.load()
    panel=NeedForGreedPanel
    SlashCmdList.NEEDFORGREED()
    tick(1)
    local vp=panel.viewport
    local function sequence()
        local order={}
        for _,r in ipairs(sim.wow.frames) do
            if r:IsVisible() and r.data and r.data.drop and r:GetParent()==vp:GetScrollChild()
                and r:GetBottom()<vp:GetTop()-.01 and r:GetTop()>vp:GetBottom()+.01 then
                order[#order+1]=r
            end
        end
        table.sort(order,function(a,b) return a:GetTop()>b:GetTop() end)
        local keys={}
        for i,r in ipairs(order) do keys[i]=r.data.key end
        return table.concat(keys," ")
    end
    assert(sequence()==edge,dock..": "..sequence())
    if dock=="TOP" then
        for i=1,20 do wheel(1) end
        tick(1)
        assert(sequence()=="drop10 drop9 drop8",sequence())
        for i=1,20 do wheel(-1) end
        tick(1)
        assert(sequence()==edge)
        for _,nextDock in ipairs({"BOTTOM","TOP","LEFT","TOP"}) do
            NeedForGreedPrefs.drawerAnchor,NeedForGreedPrefs.drawerDock=nextDock,nextDock
            panel:Resize()
            tick(1)
            assert(sequence()==(nextDock=="TOP" and edge or "drop1 drop2 drop3"),nextDock..": "..sequence())
        end
    end
end
for _,edge in ipairs({"LEFT","RIGHT","BOTTOM","CENTER","TOP"}) do
    dockTest(edge,edge=="TOP" and "drop3 drop2 drop1" or "drop1 drop2 drop3")
end
print("PASS latest outer edge and reverse scrollback on the top dock")
