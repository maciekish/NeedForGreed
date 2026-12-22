local sim=dofile("tests/client.lua")
local who="Pat-Forever"
local drop={at=sim.clock,owner=UnitGUID("player"),place=sim.zone,visit=sim.G.currentVisit,
    link="|Hitem:10|h[Cap]|h",players={[who]={choice="Need",class="HUNTER"}},winner=who}
NeedForGreedDB[1]=drop
local book=NeedForGreedSettingsPanel
local function row(key)
    return sim.wow.find(function(f)
        return f.data and f.data.key==key and f:GetParent()==book.viewport:GetScrollChild()
    end)
end

-- Unlike Button:Click(), physical release doesn't activate a button
-- which has been hidden and recycled since the press.
local frame=getmetatable(book).__index
local register=frame.RegisterForClicks
function frame:RegisterForClicks(...)
    self.keys={}
    for _,k in ipairs({...}) do self.keys[k]=true end
end
local function press(r,key,refresh)
    local cancelled=false
    r:HookScript("OnHide",function() cancelled=true end)
    local keys=r.keys or {LeftButtonUp=true}
    r:Fire("OnEnter")
    r:Fire("OnMouseDown",key)
    if keys[key.."Down"] or keys.AnyDown then r:Fire("OnClick",key,true) end
    if refresh then refresh() end
    r:Fire("OnMouseUp",key)
    if not cancelled and (keys[key.."Up"] or keys.AnyUp) then r:Fire("OnClick",key,false) end
end
local function back()
    sim.wow.find(function(f) return f:IsVisible() and f.text and f.text:find("Back to",1,true) end):GetParent():Click()
end
SlashCmdList.NEEDFORGREED("dungeons")
local bar=sim.wow.find(function(b)
    return b:IsVisible() and b.scripts.OnUpdate and b:GetHeight()==44
end)
press(row("visit1"),"LeftButton",function()
    sim.clock=sim.clock+1
    bar:Fire("OnUpdate",1)
end)
assert(row("drop1") and row("drop1").data.drop==drop,"lost dungeon click across timer tick")
back()
assert(row("visit1"))
local menus,action=0
book.ui.contextMenu=function(anchor,build)
    assert(anchor==book,"menu anchored to recycled row")
    build(anchor,{CreateTitle=function(_,name) assert(name==who); menus=menus+1 end,CreateButton=function(_,label,fn,args)
        if label=="Flag as ninja" then action=function() fn(args) end end
    end})
end
SlashCmdList.NEEDFORGREED("players")
press(row(who),"RightButton",sim.G.refreshSharing)
assert(menus==1 and row(who),"lost right click across sharing refresh")
action()
sim.flush()
assert(NeedForGreedMarks[who].ninja>0)
press(row(who),"LeftButton",sim.G.refreshSharing)
assert(row("drop1") and row("drop1").data.drop==drop,"lost player click across sharing refresh")
back()
sim.G.refreshSharing()
local icon=row(who).iconButton
assert(icon:IsVisible())
press(icon,"RightButton")
assert(menus==2 and row(who),"right click on player badge did not open the flag menu")
press(icon,"LeftButton")
if SwicUI.pageMotion then
    local copy=sim.wow.find(function(b) return b.picture and b.name and not b.data and b.name:GetText()=="Pat" end)
    assert(copy.mouse==false and copy.iconButton.mouse==false and copy.picture:IsShown())
    book.viewport:Fire("OnUpdate",.25)
    assert(not copy:IsShown() and row("drop1").mouse)
end
assert(row("drop1") and row("drop1").data.drop==drop)
sim.shift=true
press(row("drop1").iconButton,"LeftButton",function() sim.G.changed(); sim.flush() end)
assert(sim.linked==drop.link and row("drop1"),"item icon lost its link action")
sim.shift=false
press(row("drop1").iconButton,"LeftButton")
assert(row("drop0"),"item icon did not open roll details")
SlashCmdList.NEEDFORGREED("lifetime")
sim.wow.find(function(f) return f.text=="Edit favorites  ·  0/2" end):GetParent():Click()
press(row(who),"LeftButton",function() sim.G.changed(); sim.flush() end)
assert(NeedForGreedPrefs.favorites[1]==who,"lost favorite selection during refresh")
frame.RegisterForClicks=register
print("PASS physical journal clicks, timer and sharing refreshes, player badges and back")
