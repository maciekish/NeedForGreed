local messages,sounds,stopped={},{},{}
local callback
EventRegistry={RegisterCallback=function(_,event,fn) assert(event=="SetItemRef"); callback=fn end}
DEFAULT_CHAT_FRAME={AddMessage=function(_,text,r,g,b)
    assert(r==1 and g<.4 and b<.4)
    messages[#messages+1]=text
end}
SOUNDKIT={RAID_WARNING=1,RAID_BOSS_EMOTE_WARNING=2,READY_CHECK=3,MAP_PING=4,ALARM_CLOCK_WARNING_1=5,PVP_THROUGH_QUEUE=6}
function PlaySound(id) sounds[#sounds+1]=id; return true,id+10 end
function StopSound(id) stopped[#stopped+1]=id end
local sim=dofile("tests/client.lua")
local past="Sol-Other"
local function add(visit,choice)
    local d={autoEligible=true,link="|Hitem:123|h[Gem]|h",place="Castle",owner="AnotherCharacter",at=sim.clock-9999999+visit,
        visit=visit,players={[past]={guid="S",choice=choice}}}
    table.insert(NeedForGreedDB,d)
    NeedForGreedVisits[visit]={started=d.at-1,place=d.place,owner=d.owner}
    return d
end
local first=add(2,"Need")
first.restricted,first.players[past].restricted=true,true
local second=add(2,"Need")
second.players[past].restricted=true
local third=add(2,"Need")
for i=1,3 do add(2,"Pass") end
NeedForGreedVisits[2].completed=sim.clock-1000
local last=add(3,"Pass")
local extra=add(3,"Greed")
extra.players={}
local other=add(4,"Greed")
other.players[past].guid="different"
local units={}
function UnitGUID(u) return u=="player" and "Player-01" or units[u] end
function UnitName(u)
    if u=="player" then return "Iris" end
    return "Sol",units[u]=="F" and "Forever" or "Other"
end
function GetNumGroupMembers() return units.party1 and 2 or 0 end
sim.load()
local function roster(guid)
    units.party1=guid
    sim.fire("GROUP_ROSTER_UPDATE")
    sim.flush()
end
local function row(key)
    return sim.wow.find(function(r) return r.data and r.data.key==key and r:GetParent()==NeedForGreedSettingsPanel.viewport:GetScrollChild() end)
end
roster("F")
roster("imposter")
assert(#messages==0)
roster("S")
roster("S")
assert(#messages==1 and messages[1]:find("Sol%-Other") and messages[1]:find("ninja") and sounds[1]==1)
local link=assert(messages[1]:match("|H([^|]+)|h"))
callback(nil,"item:42")
callback(nil,"addon:NeedForGreed:9999")
assert(not NeedForGreedSettingsPanel:IsShown())
callback(nil,link)
assert(row("drop1").data.drop==last)
for _,f in ipairs(sim.wow.frames) do
    if f:IsVisible() and f.data and f:GetParent()==NeedForGreedSettingsPanel.viewport:GetScrollChild() then
        assert(f.data.drop~=extra and f.data.drop~=other)
    end
end
sim.load()
roster("S")
assert(#messages==1,"reload in same party announced")
SlashCmdList.NEEDFORGREED("settings")
assert(row("groupAlerts").data.on)
row("groupAlerts"):Click()
roster(nil)
roster("S")
assert(#messages==1)
row("groupAlerts"):Click()
row("boss"):Click()
assert(sounds[2]==2 and #messages==1)
row("off"):Click()
assert(stopped[1]==12 and #sounds==2 and NeedForGreedPrefs.sound=="off")
first.players[past].restricted=nil
sim.G.changed()
roster(nil)
roster("S")
assert(#messages==2 and messages[2]:find("Frequent Need rolls") and #sounds==2)
row("ready"):Click()
assert(sounds[3]==3)
first.players[past].choice="Pass"
sim.G.changed()
roster(nil)
roster("S")
assert(#messages==2,"corrected roll survived")
first.players[past].choice="Need"
first.winner=past
first.unequipped=sim.clock-9999998
NeedForGreedVisits[2]=nil
first.visit=false
last.visit=false
NeedForGreedMarks[past]={ninja=sim.clock}
sim.G.changed()
roster(nil)
roster("S")
assert(#messages==3 and not messages[3]:find("|H") and sounds[4]==3)
print("PASS permanent account history, one local join alert, identity, sound, mute, link, no-run fallback and corrections")
