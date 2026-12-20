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
    db[#db+1] = {at=sim.clock+i,place="Uldaman",link="|Hitem:"..i.."|h[Drop "..i.."]|h",
        winner="Iris-Forever",players={["Iris-Forever"]={choice="Need",roll=95}}}
    sim.G.changed()
    sim.flush()
end
local function window(first,last)
    local count=0
    for _,f in ipairs(sim.wow.frames) do
        if f:IsVisible() and f.data and f.data.drop and
            f:GetBottom()<panel.viewport:GetTop()-.01 and f:GetTop()>panel.viewport:GetBottom()+.01 then
            local i=tonumber(sim.G.item(f.data.drop):match("%d+"))
            assert(i<=first and i>=last, "wrong drop: "..i)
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
SlashCmdList.NEEDFORGREED("ledger")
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
click("Drop 6")
tick(.3)
click("‹  Back to Ledger")
tick(.3)
window(8,6)
wheel(1)
tick(.05)
assert(vp:GetVerticalScroll()>0 and vp:GetVerticalScroll()<height)
assert(vp:GetHeight()==3*height)
local box=visible(function(f) return f.kind=="EditBox" end)
box:SetText("#2")
assert(not panel.body:GetScript("OnUpdate") and vp:GetVerticalScroll()==0)
tick(.08)
assert(panel:GetHeight()>one and panel:GetHeight()<one+2*height,"shrink did not animate")
tick(.3)
window(2,2)
box:SetText("Uldaman")
tick(.3)
for _=1,30 do wheel(-1) end
tick(.6)
window(3,1)
box:SetText("")
tick(.3)
window(15,13)
click("Wins")
tick(.3)
window(15,13)
for _=1,24 do wheel(-1) end
tick(.6)
window(8,6)
assert(#db==15 and sim.G.lifetime(db,"Iris-Forever",{})[1].both.n==15)
click("Ledger")
box:SetText("#2")
tick(.04)
panel:Hide()
assert(not panel:GetScript("OnUpdate"))
SlashCmdList.NEEDFORGREED()
window(15,13)
print("PASS smooth fractional wheel, reversal, 3 visible, 10 recent, all-time search and stats, scroll, back, animated resize and interruption")

-- A short screen at maximum scale can fit less than three rows.
local screen=UIParent:GetHeight()
UIParent:SetHeight(400)
NeedForGreedPrefs.scalePercent=125
panel:Resize()
tick(.5)
local function checkBottom(i)
    for _=1,30 do wheel(-1) end
    tick(.6)
    local f=assert(visible(function(row) return row.data and row.data.drop==db[i] end),"missing oldest row")
    assert(f:GetBottom()>=vp:GetBottom()-.01 and f:GetTop()<=vp:GetTop()+.01,
        "oldest matching result is clipped")
end
checkBottom(6)
box:SetText("Uldaman")
tick(.5)
checkBottom(1)
UIParent:SetHeight(screen)
NeedForGreedPrefs.scalePercent=75
panel:Resize()
tick(.5)
window(3,1)
print("PASS short-screen scroll limits, filtered archive and resize back to three rows")
