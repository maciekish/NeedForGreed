local sim=dofile("tests/client.lua")
local me,other="Iris-Forever","Iris-Other"
local db=NeedForGreedDB
local function add(t,choice)
    local d={autoEligible=true,at=sim.clock+t,place=sim.zone,visit=sim.G.currentVisit,owner=UnitGUID("player"),
        link="|Hitem:204|h[Gloves]|h",players={[other]={choice=choice,class="MAGE"}}}
    db[#db+1]=d
    return d
end
local function row(host,key)
    return sim.wow.find(function(r)
        return r.data and r.data.key==key and r:GetParent()==host.viewport:GetScrollChild()
    end)
end
local function setting(key)
    return row(NeedForGreedSettingsPanel,key)
end
local function latest()
    sim.G.changed()
    sim.flush()
    return row(NeedForGreedPanel,"drop1")
end
local function tip(r)
    local lines={}
    function GameTooltip:AddDoubleLine(a,b) lines[#lines+1]=a.."  "..b end
    function GameTooltip:AddLine(a) lines[#lines+1]=a end
    r:Fire("OnEnter")
    r:Fire("OnLeave")
    return table.concat(lines,"\n")
end
local function icon(r,expected)
    if not expected then assert(not r.warning or not r.warning:IsShown(),"unexpected icon");return end
    assert(r.warning and r.warning:IsVisible() and r.warning.mark:GetTexture():match(expected.."$"),"expected "..expected)
end
local old=add(-10,"Need")
old.visit=99
add(1,"Pass")
local second=add(2,"Need")
second.winner=other
SlashCmdList.NEEDFORGREED()
NeedForGreedPanel:Fire("OnUpdate",1)
SlashCmdList.NEEDFORGREED("settings")
assert(setting("needWarnings").data.on and not setting("frequentNeeds").data.on)
setting("frequentNeeds"):Click()
icon(latest(),nil) -- exactly half
local third=add(3,"Need")
assert(not tip(latest()):find("Frequent"),"2/3 is not six results")
-- Late older results count in the run, not just the visible page.
local older={add(-3,"Need"),add(-2,"Pass"),add(-1,"Need")}
for i=1,3 do table.insert(db,2,table.remove(db)) end
local text=tip(latest())
assert(text:find("Frequent Need rolls") and text:find("4/6",1,true) and text:find("67%",1,true) and text:find("2 in a row"),text)
older[2].players[other].choice=nil
assert(not tip(latest()):find("Frequent"),"missing vote counted toward six")
older[2].players[other].choice="Pass"
icon(latest(),nil) -- pending
third.winner=other
icon(latest(),"Frequent")
third.winner=me
third.players[me]={class="HUNTER",choice="Greed"}
icon(latest(),nil) -- losing player only
assert(tip(latest()):find("Frequent:0|t Iris%-Other"))
third.winner=other
third.restricted,third.players[other].restricted=true,true
icon(latest(),"Warning")
assert(tip(latest()):find("Warning:0|t Iris%-Other"))
setting("needWarnings"):Click()
icon(latest(),"Frequent")
assert(not tip(latest()):find("Warning:") and not tip(latest()):find("Class cannot"))
-- Earlier results are complete, not open rolls interrupted by a reload.
for _,d in ipairs(db) do d.closedAt=d.at end
sim.load()
SlashCmdList.NEEDFORGREED("settings")
assert(not setting("needWarnings").data.on and setting("frequentNeeds").data.on)
SlashCmdList.NEEDFORGREED()
NeedForGreedPanel:Fire("OnUpdate",1)
icon(latest(),"Frequent")
setting("frequentNeeds"):Click()
icon(latest(),nil)
assert(not tip(latest()):find("Frequent"))
setting("needWarnings"):Click()
icon(latest(),"Warning")
third.restricted,third.players[other].restricted=nil,nil
icon(latest(),nil)
setting("frequentNeeds"):Click()
-- Missing choices, a different realm, and a pass break the streak.
for _,d in ipairs(older) do d.visit=99 end
add(4,"Pass")
add(5,nil).players[me]={choice="Need"}
add(6,"Greed")
add(7,"Pass")
add(8,"Pass")
add(9,"Need")
local middle=add(10,"Need")
local last=add(11,"Need")
last.winner=other
icon(latest(),"Frequent")
text=tip(latest())
assert(text:find("5/11",1,true) and text:find("45%",1,true) and text:find("3 in a row"),text)
middle.players[other].choice="Pass"
icon(latest(),nil)
middle.players[other].choice="Need"
middle.at=sim.clock+8
icon(latest(),"Frequent") -- same second, ledger index breaks the tie
last.visit=false
icon(latest(),nil)
last.visit=nil
icon(latest(),nil)
print("PASS dungeon Need streaks, strict majority, both toggles, reload, corrections and red priority")
