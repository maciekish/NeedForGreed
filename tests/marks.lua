local sim=dofile("tests/client.lua")
local who="Pat-Forever"
NeedForGreedDB[1]={autoEligible=true,at=sim.clock,owner=UnitGUID("player"),place=sim.zone,visit=sim.G.currentVisit,
    link="|Hitem:10|h[Cap]|h",players={[who]={choice="Need",class="HUNTER"}},winner=who}
local book=NeedForGreedSettingsPanel
local function row(key)
    return sim.wow.find(function(f) return f.data and f.data.key==key and f:GetParent()==book.viewport:GetScrollChild() end)
end
local menu={}
local function show(anchor,build)
    menu={}
    build(anchor,{CreateTitle=function(_,name) assert(name==who) end,
        CreateButton=function(_,label,fn,data) menu[label]=function() fn(data) end end})
end
book.ui.contextMenu=show
SlashCmdList.NEEDFORGREED("ledger")
row("drop1"):Click("RightButton")
menu["Flag as ninja"]()
sim.flush()
assert(not row("drop1").data.flagged,"manual player flag tainted a clean roll")
NeedForGreedDB[1].players[who].restricted=true
sim.G.changed()
sim.flush()
assert(row("drop1").warning:IsShown())
row("drop1"):Click()
row("roll1"):Click("RightButton")
menu["Unflag ninja"]()
sim.flush()
assert(row("roll1").data.flagged,"unflagging a player erased evidence on a roll")
SlashCmdList.NEEDFORGREED("players")
row(who):Click("RightButton")
menu["Flag as needy"]()
sim.flush()
assert(NeedForGreedMarks[who].needy and NeedForGreedMarks[who].ninja<0)
sim.load()
assert(NeedForGreedMarks[who].needy)
book=NeedForGreedSettingsPanel
book.ui.contextMenu=show
SlashCmdList.NEEDFORGREED("players")
row(who):Click("RightButton")
menu["Unflag needy"]()
assert(NeedForGreedMarks[who].needy<0)
sim.clock=sim.clock+10
sim.flush()
local db=NeedForGreedDB
local older="Ally-Forever"
db[2]={at=sim.clock-30*86400,place="Castle",owner="alt",winner=older,
    players={[older]={choice="Greed"},[who]={choice="Pass"}},link="|Hitem:12|h[Ring]|h"}
db[3]={at=sim.clock-29*86400,place="Castle",owner="alt",winner=older,
    players={[older]={choice="Need"}},link=db[2].link}
local list=sim.G.query(db,"Players","")
assert(list[1].name==who and list[2].name==older,"last encounter, not most wins")
local search=sim.wow.find(function(f) return f.kind=="EditBox" end)
search:SetText("Cap")
row(who):Click()
assert(row("drop2") and search:GetText()=="","filtered out earlier rolls")
sim.wow.find(function(f) return f:IsVisible() and f.text=="‹  Back to Players" end):GetParent():Click()
assert(search:GetText()=="Cap")
search:SetText("")
NeedForGreedPrefs.enabled.frequentNeeds=true
NeedForGreedPeers[who]={needy=sim.clock}
sim.G.refreshSharing()
assert(not row(who).data.texture,"peer overrode a manual clear")
-- Use a player with no local preference for the peer and split-icon checks.
NeedForGreedMarks[who].needy=nil
sim.G.refreshSharing()
assert(row(who).data.texture:match("Frequent$") and row(who).tip:find("Peer report"))
row(who):Click("RightButton")
menu["Flag as ninja"]()
sim.flush()
local f=row(who)
assert(f.picture:IsVisible() and f.picture:GetTexture():match("Both$"))
assert(f.wifi:IsVisible() and not f.icon:IsShown() and (not f.warning or not f.warning:IsShown()))
row(who):Click("RightButton")
menu["Unflag needy"]()
sim.flush()
assert(f.picture:GetTexture():match("Warning$") and f.wifi:IsShown())
row(who):Click("RightButton")
menu["Unflag ninja"]()
sim.flush()
assert(not f.picture:IsShown() and f.icon:IsShown() and f.wifi:IsVisible(),"peer flag should respect local overrides")
print("PASS recent players, full account history, Back restores search, both icons and peer override")
print("PASS manual marks via winner, roll breakdown and Players, saved unflag and restore")
local stranger="Zero-Other"
local today=sim.clock
NeedForGreedPeers[stranger]={ninja=today}
NeedForGreedPeers["Anne-Other"]={needy=today-1}
sim.G.refreshSharing()
local shared=sim.wow.find(function(f) return f.sharedToggle and f:IsVisible() end)
assert(shared.check:IsShown() and NeedForGreedPrefs.enabled.showShared)
assert(row(who).data.shared and row(who).data.detail:find("Previously flagged"))
local remote=row(stranger)
assert(remote.data.shared and remote.data.value=="" and remote.data.texture:match("Warning$"))
assert(remote.iconButton.tip:find("ninja") and remote.iconButton.tip:find(date("!%Y-%m-%d",today),1,true))
assert(remote.wifi:IsVisible() and remote.picture:IsVisible() and not remote.pictureBorder:IsShown())
remote.iconButton:Fire("OnEnter")
assert(GameTooltip:GetOwner()==remote.iconButton and GameTooltip:IsShown())
remote.iconButton:Fire("OnLeave")
local peers=sim.G.query(db,"Players","",nil,nil,false,NeedForGreedPeers)
assert(#peers==4 and peers[1].name==who and peers[2].name==older and peers[3].name==stranger and peers[4].name=="Anne-Other")
assert(#sim.G.query(db,"Players","zero",nil,nil,false,NeedForGreedPeers)==1)
search:SetText("zero")
row(stranger):Click()
sim.wow.find(function(f) return f:IsVisible() and f.text=="No local rolls recorded." end)
sim.wow.find(function(f) return f:IsVisible() and f.text=="‹  Back to Players" end):GetParent():Click()
search:SetText("")
shared:Click()
assert(not shared.check:IsShown() and not row(who).data.shared)
assert(NeedForGreedPrefs.enabled.shareParty and NeedForGreedPrefs.enabled.shareGuild)
local function hidden()
    for _,r in ipairs(sim.wow.frames) do
        if r:IsVisible() and r.data then assert(not r.data.shared and r.data.player~=stranger) end
    end
end
hidden()
sim.load()
book=NeedForGreedSettingsPanel
SlashCmdList.NEEDFORGREED("players")
assert(NeedForGreedPrefs.enabled.showShared==false)
hidden()
sim.wow.find(function(f) return f.sharedToggle and f:IsVisible() end):Click()
assert(row(stranger).data.shared and row(who).data.shared)
print("PASS shared-only names, merged local histories, Wi-Fi hover, display setting, ordering and reload")
local current=sim.clock
sim.G.setFlag({name=who,key="ninja",value=true})
sim.clock=current+5
assert(sim.G.changeFlag(who,"ninja",-sim.clock,true))
sim.wow.find(function(f) return f.sharedToggle and f:IsVisible() end):Click()
sim.flush()
assert(row(who).data.texture:match("Warning$"),"peer clear changed the manual flag")
sim.G.setFlag({name=who,key="needy",value=true})
sim.G.setFlag({name=who,key="needy",value=false})
sim.flush()
assert(row(who).tip:find("Previously flagged"))
print("PASS display preferences never reverse a correction")
