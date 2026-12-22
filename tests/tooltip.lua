local sim=dofile("tests/client.lua")
local drawer,book=NeedForGreedPanel,NeedForGreedSettingsPanel
local me,other="Iris-Forever","Fenn-Other"
local d={place=sim.zone,owner=UnitGUID("player"),at=sim.clock,link="|Hitem:101|h[Sword]|h",winner=me,
    players={[me]={choice="Need",roll=66},[other]={choice="Greed",roll=98,class="MAGE"},
        ["Bramble-Forever"]={choice="Need",roll=66},["Ari-Forever"]={choice="Pass",class="DRUID"},
        ["Pip-Forever"]={choice="Need"},["Skye-Forever"]={choice="Greed",roll=8,class="ROGUE"}}}
local function add(drop)
    table.insert(NeedForGreedDB,drop)
    sim.G.changed()
    sim.flush()
end
local function row(host,key)
    return sim.wow.find(function(f) return f.data and f.data.key==key and f:GetParent()==host.viewport:GetScrollChild() end)
end
local lines={}
local tooltip=GameTooltip
local original=tooltip.SetText
function tooltip:SetText(text,...)
    lines={}
    original(self,text,...)
end
function tooltip:AddDoubleLine(left,right,...)
    lines[#lines+1]={left,right,...}
end
local classes={["Fenn-Other"]="MAGE",You="HUNTER",Ari="DRUID",Skye="ROGUE"}
local function check(i,name,choice,score)
    local l=assert(lines[i],"missing participant "..i)
    assert(l[1]:find(name,1,true) and l[2]:find(choice,1,true),l[1].." / "..l[2])
    local color=RAID_CLASS_COLORS[classes[name]] or {r=1,g=1,b=1}
    assert(l[3]==color.r and l[4]==color.g and l[5]==color.b,l[1])
    if score then assert(l[2]:match("(%d+)$")==tostring(score)) else assert(not l[2]:find("%d")) end
end
local function hover(host,key)
    local r=row(host,key)
    function r:IsMouseOver() return true end
    r:Fire("OnEnter")
    assert(tooltip:IsShown() and tooltip:GetOwner()==r)
    return r
end
add(d)
SlashCmdList.NEEDFORGREED()
drawer:Fire("OnUpdate",1)
local r=hover(drawer,"drop1")
assert(#lines==6,"expected every participant in the tooltip")
check(1,"Fenn-Other","Greed",98)
check(2,"You","Need",66)
check(3,"Bramble","Need",66)
check(4,"Skye","Greed",8)
check(5,"Pip","Need")
check(6,"Ari","Pass")
assert(not lines[1][1]:find("Won") and lines[2][1]:find("Won"))
assert(sim.G.order(d)[1]==me,"changed the winner-first journal breakdown")
d.players["Pip-Forever"].roll=99
sim.G.changed()
sim.flush()
check(1,"Pip","Need",99)
assert(#lines==6 and tooltip:IsShown())
r:Fire("OnLeave")
assert(not tooltip:IsShown())
r.iconButton:Fire("OnEnter")
assert(tooltip:GetOwner()==r.iconButton and tooltip.hyperlink==d.link)
r.iconButton:Fire("OnLeave")
for _,view in ipairs({"wins","ledger"}) do
    SlashCmdList.NEEDFORGREED(view)
    local item=hover(book,"drop1")
    check(1,"Pip","Need",99)
    item:Click()
    hover(book,"drop0")
    check(2,"Fenn-Other","Greed",98)
    hover(book,"roll1")
    assert(#lines==0,"tooltip leaked to a non-item row")
end
book:Hide()
local pending={place=sim.zone,at=sim.clock,link="|Hitem:102|h[Ring]|h",players={}}
add(pending)
hover(drawer,"drop1")
assert(#lines==0)
pending.players[other]={choice="Pass",class="MAGE"}
pending.allPassed=true
sim.G.changed()
sim.flush()
assert(#lines==1)
check(1,"Fenn-Other","Pass")
GameTooltip:SetOwner(UIParent)
sim.G.changed()
sim.flush()
assert(GameTooltip:GetOwner()==UIParent)
print("PASS individual roll tooltip, score order, ties, pass, missing, live updates and icon isolation")

-- A dungeon drill-down uses the exact same interactions as the drawer.
d.visit=sim.G.currentVisit
d.winner=other
SlashCmdList.NEEDFORGREED("dungeons")
row(book,"visit1"):Click()
local visitItem=hover(book,"drop1")
assert(visitItem.value:GetText()=="Fenn-Other" and visitItem.data.badgeTexture:find("Coin"))
local R,G,B=visitItem.value:GetTextColor()
assert(R==.25 and G==.78 and B==.92)
assert(#lines==6)
check(1,"Pip","Need",99)
visitItem:Fire("OnLeave")
visitItem.iconButton:Fire("OnEnter")
assert(tooltip:GetOwner()==visitItem.iconButton and tooltip.hyperlink==d.link)
visitItem.iconButton:Fire("OnLeave")
sim.wow.find(function(f) return f:IsVisible() and f.text=="‹  Back to Dungeons" end):GetParent():Click()
assert(row(book,"visit1"):IsVisible())
print("PASS dungeon drill-down, class, badge, full hover, item hover and back")

-- Only the displayed winner can own the result icon. Every offending
-- participant stays identifiable by name, even before a winner is known.
book:Hide()
local mark="|TInterface\\AddOns\\NeedForGreed\\Warning:"
local suspect={choice="Need",class="PRIEST",restricted=true,role="HEALER"}
local flagged={autoEligible=true,place=sim.zone,at=sim.clock,link="|Hitem:103|h[Plate]|h",restricted=true,
    players={[other]=suspect,["Pip-Forever"]={choice="Need",class="WARRIOR"}}}
add(flagged)
local function inspectWinner(expected)
    sim.G.changed()
    sim.flush()
    local item=hover(drawer,"drop1")
    assert(not not (item.warning and item.warning:IsShown())==expected,"wrong result warning")
    local found=false
    for _,line in ipairs(lines) do
        local text=line[1]
        if text:find(other,1,true) then
            found=true
            assert(text:find(mark,1,true) and text:find("|t "..other,1,true),text)
        else
            assert(not text:find(mark,1,true),text)
        end
        assert(not text:find("(!)",1,true),text)
    end
    assert(found)
    return item
end
inspectWinner(false)
flagged.winner="Pip-Forever"
inspectWinner(false)
flagged.winner=other
local item=inspectWinner(true)
local function checkIcon(icon,label,left)
    local _,size=label:GetFont()
    assert(icon:GetWidth()==size and icon:GetHeight()==size)
    assert(math.abs(icon:GetRight()+3-left)<.01)
    assert(math.abs(select(2,icon:GetCenter())-select(2,label:GetCenter()))<.01)
end
checkIcon(item.warning,item.value,item.value:GetRight()-item.value:GetUnboundedStringWidth())
item:Click()
local person=row(book,"roll1")
assert(person.data.participant==other and person.warning:IsShown())
checkIcon(person.warning,person.name,person.name:GetLeft())
assert(person.warning:GetLeft()>person.picture:GetRight())
assert(not row(book,"drop0").data.flagged,"item heading has no winner name")
print("PASS winner-only result icon, individual Need markers and player-name positioning")
