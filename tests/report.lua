local sim=dofile("tests/client.lua")
local me,friend="Iris-Forever","Pip-Forever"
local d={at=sim.clock,owner="Player-01",link="|Hitem:980|h[Blue Cap]|h",place=sim.zone,
    players={[me]={choice="Need",gain=7.6,class="HUNTER"},[friend]={choice="Pass",gain=-3.2,class="WARRIOR",twoHandEstimate=true},
        ["Fenn-Other"]={choice="Need",restricted=true},["Dusk-Forever"]={gain=0}}}
local guid,raid="X",false
function GetNumGroupMembers() return guid and 2 or 0 end
function UnitGUID(u) return u=="player" and "Player-01" or guid end
function IsInRaid() return raid end
function IsShiftKeyDown() return sim.shift end
local sent,preview,accept={},nil,nil
C_ChatInfo={SendChatMessage=function(line,channel)
    assert(channel=="PARTY" and #line<=255 and not line:find("[|\n]"))
    sent[#sent+1]=line
end}
StaticPopupDialogs={}
function StaticPopup_Show(key,text,_,data)
    local popup=assert(StaticPopupDialogs[key])
    assert(popup.button1 and popup.button2 and popup.hideOnEscape)
    preview=text
    accept=function() popup.OnAccept(nil,data) end
    return true
end
DEFAULT_CHAT_FRAME={AddMessage=function(_,msg) sim.notice=msg end}
table.insert(NeedForGreedDB,d)
sim.G.changed()
sim.flush()
SlashCmdList.NEEDFORGREED()
NeedForGreedPanel:Fire("OnUpdate",1)
local function row(host,key)
    return sim.wow.find(function(r) return r.data and r.data.key==key and r:GetParent()==host.viewport:GetScrollChild() end)
end
local drawer=row(NeedForGreedPanel,"drop1")
sim.shift=true
drawer.iconButton:Click()
assert(sim.linked==d.link and not preview)
sim.linked=nil
drawer:Click()
assert(preview and preview:find("Blue Cap") and preview:find("+8%",1,true) and preview:find("~-3%",1,true))
assert(not preview:find("Warning") and not preview:find("ninja") and not preview:find("You"))
assert(not sim.linked and #sent==0,"sent without confirmation")
guid="Y"
accept()
assert(#sent==0 and sim.notice)
drawer:Click()
local frozen=preview
d.winner=me
d.players[me].roll=92
accept()
assert(#sent==5 and frozen==table.concat(sent,"\n") and not frozen:find("92"))
accept()
assert(#sent==5)
SlashCmdList.NEEDFORGREED("ledger")
row(NeedForGreedSettingsPanel,"drop1"):Click()
assert(preview:find("Iris") and preview:find("92") and preview:find("Won") and preview:find("Pass"))
accept()
assert(#sent==10)
raid=true
preview=nil
drawer:Click()
assert(not preview and #sent==10)
raid=false
drawer:Click()
guid=nil
accept()
assert(#sent==10)
guid="P"
LE_PARTY_CATEGORY_INSTANCE=2
function IsInInstance() return true,"party" end
local instance=true
function IsInGroup(category) return (category==2)==instance end
drawer:Click()
instance=false
accept()
assert(#sent==10,"changed channel")
instance=true
C_ChatInfo.SendChatMessage=function(line,channel)
    assert(channel=="INSTANCE_CHAT")
    sent[#sent+1]=line
end
drawer:Click()
accept()
assert(#sent==15)
print("PASS confirmed party-only roll snapshots, no private markers, actual names, item-link shortcut and party changes")
