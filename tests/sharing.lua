local sim=dofile("tests/client.lua")
local class="Sol-Other"
local peers,packets,channel={},{}
local guild,party=true,true
function IsInGuild() return guild end
function IsInGroup() return party end
local result=0
local units={}
local messages={}
function UnitGUID(unit) return unit=="player" and "Player-01" or units[unit] end
function UnitName(unit) return unit=="player" and "Iris" or "Pip","Forever" end
function GetNumGroupMembers() return units.party1 and 2 or 0 end
DEFAULT_CHAT_FRAME={AddMessage=function(_,msg) messages[#messages+1]=msg end}
local bus={
    subscribe=function(scope,topic,callback)
        assert(scope=="NFG" and topic=="flag")
        peers.receive=callback
        return true
    end,
    send=function(scope,topic,to,body)
        assert(scope=="NFG" and topic=="flag")
        packets[#packets+1]={to,body}
        return result==0,result
    end
}
local d={autoEligible=true,owner=UnitGUID("player"),at=sim.clock-1000,place=sim.zone,visit=2,
    link="|Hitem:120|h[Plate]|h",players={[class]={class="MAGE",choice="Need",restricted=true}},winner=class,restricted=true}
NeedForGreedDB[1]=d
NeedForGreedDB[2]={autoEligible=true,owner=d.owner,place=d.place,visit=2,at=d.at-1,link=d.link,winner=class,
    players={[class]={choice="Need",restricted=true}}}
NeedForGreedVisits[2]={started=d.at,place=d.place,owner=d.owner,completed=d.at+1}
sim.share=bus
sim.load()
local function setting(key)
    return sim.wow.find(function(r) return r.data and r.data.key==key and r:GetParent()==NeedForGreedSettingsPanel.viewport:GetScrollChild() end)
end
local function flush()
    for i=1,6 do sim.clock=sim.clock+2;sim.flush() end
end
flush()
assert(#packets==2)
local day=d.at
assert(packets[1][2]=="Sol-Other:ninja:"..day..":-:"..sim.G.reporterToken(d.owner) and packets[2][2]==packets[1][2] and packets[1][1]~=packets[2][1])
SlashCmdList.NEEDFORGREED("settings")
assert(setting("shareGuild").data.on and setting("shareParty").data.on)
local function receive(text,via,sender) peers.receive(text,via or "GUILD",sender or "Pal-Other") end
local good="Pip-Forever:needy:"..day
receive(good,"GUILD","Iris-Forever")
receive(good,"WHISPER")
receive("Pip:bad:"..day)
receive("|Hplayer|h-Forever:needy:"..day)
receive("\255-Forever:ninja:"..day)
receive("Pip-Forever:needy:"..(day+2000))
assert(sim.G.received==0)
units.party1="pip"
sim.fire("GROUP_ROSTER_UPDATE")
receive(good)
receive(good,"PARTY")
assert(#messages==1 and messages[1]:find("Peer report"))
receive("Pip-Forever:needy:"..(day-1))
assert(#messages==1)
flush()
assert(sim.G.received==1 and setting("received").data.value=="1")
assert(#packets==3 and NeedForGreedPeers["Pip-Forever"].needy==day)
sim.fire("GROUP_JOINED")
sim.fire("PLAYER_GUILD_UPDATE")
flush()
assert(#packets==3 and packets[3][1]=="PARTY" and packets[3][2]==packets[1][2])
sim.fire("GROUP_JOINED",1,"Party-1234-45678")
flush()
assert(#packets==4 and packets[4][1]=="PARTY")
setting("shareGuild"):Click()
receive("Pip-Forever:ninja:"..day)
assert(sim.G.received==1)
result=3
sim.G.setFlag({name="Pat-Other",key="ninja",value=true})
sim.clock=sim.clock+61
flush()
assert(setting("shareWarningPARTY").data.detail:find("Throttled"))
assert(packets[#packets][1]=="PARTY")
result=0
sim.clock=sim.clock+90
sim.flushSlow()
sim.G.queueSharing()
flush()
assert(not sim.G.shareIssue,"successful retry did not clear warning")
sim.G.setFlag({name="Pat-Other",key="needy",value=true})
sim.clock=sim.clock+61
flush()
assert(packets[#packets][2]:find("Pat%-Other:needy:"),"second flag dropped")
LE_PARTY_CATEGORY_INSTANCE=2
function IsInGroup(category) return category==2 end
function IsInInstance() return true,"party" end
sim.fire("GROUP_JOINED")
flush()
assert(packets[#packets][1]=="INSTANCE_CHAT")
setting("shareParty"):Click()
local n=#packets
flush()
assert(n==#packets)
sim.load()
assert(sim.G.received==0 and not sim.G.shareIssue and NeedForGreedPeers["Pip-Forever"].needy)
assert(not NeedForGreedPrefs.enabled.shareGuild and not NeedForGreedPrefs.enabled.shareParty)
sim.share={subscribe=function() error("unsupported") end,send=bus.send}
sim.load()
SlashCmdList.NEEDFORGREED("settings")
setting("shareParty"):Click()
assert(sim.G.shareIssue)
print("PASS sharing defaults, compact report fields, no immediate relaying, rejection, dedup, opt-out, issue notice and session reset")
