local sim=dofile("tests/client.lua")
local who,id="Rex-Forever","Player-Rex"
function UnitName(u) if u=="player" then return "Iris" end return "Rex","Forever" end
function UnitGUID(u) return u=="player" and "Player-01" or id end
function IsInGroup() return true end
function IsInInstance() return true,"party" end
function GetNumGroupMembers() return 4 end
local sent,cb={}
sim.share={subscribe=function(_,_,fn) cb=fn;return true end,send=function(_,_,route,msg)
    sent[#sent+1]={at=sim.clock,body=msg}
    return true
end}
sim.load()
local function say(message,author,guid,channel)
    sim.fire(channel or "CHAT_MSG_PARTY",message,author or who,nil,nil,nil,nil,nil,nil,nil,nil,nil,guid or id)
end
local function add(at)
    local d={autoEligible=true,link="|Hitem:100|h[Chest]|h",at=at,visit=sim.G.currentVisit,owner=UnitGUID("player"),
        place=sim.zone,players={[who]={guid=id,choice="Need",restricted=true}}}
    NeedForGreedDB[#NeedForGreedDB+1]=d
    sim.G.checkNeed(d,who,d.players[who])
    sim.G.changed()
    return d
end
for _,word in ipairs({"sorry","Entschuldigung","lo siento","DÉSOLÉ","przepraszam","desculpa","ИЗВИНИТЕ"}) do
    sim.clock=sim.clock+121
    local old=add(sim.clock-61)
    local current=add(sim.clock-60)
    say("Oh, "..word.."! My mistake",nil,nil,"CHAT_MSG_PARTY_LEADER")
    assert(sim.G.needFlags(old,who) and not sim.G.needFlags(current,who),word)
    sim.clock=sim.clock+60
    assert(not sim.G.needFlags(add(sim.clock),who))
    sim.clock=sim.clock+1
    assert(sim.G.needFlags(add(sim.clock),who))
end
sim.clock=sim.clock+300
local item=add(sim.clock-120)
item.winner=who
item.players[who].restricted=nil
item.unequipped=sim.clock
say("sorry","Rex-Different")
say("sorry",who,"Player-Other")
say(sim.secret)
say("sorryish")
assert(sim.G.needFlags(item,who))
say("so sorry guys",nil,nil,"CHAT_MSG_INSTANCE_CHAT")
assert(not sim.G.needFlags(item,who))
sim.load()
assert(not sim.G.needFlags(item,who))
print("PASS localization, speaker identity, both time boundaries, delayed gear and reload")
local roll=0
local function start()
    roll=roll+1
    sim.links[roll]="|Hitem:"..(700+roll).."|h[Armor]|h"
    sim.fire("START_LOOT_ROLL",roll)
    return NeedForGreedDB[#NeedForGreedDB]
end
local function need(d)
    sim.fire("CHAT_MSG_LOOT","Rex has selected Need for: "..d.link)
    local p=assert(d.players[who])
    p.restricted=true
    sim.G.checkNeed(d,who,p)
end
for _,question in ipairs({"can I","MAY I","Darf ich","¿Puedo","Puis-je","Czy mogę","Posso","Можно мне"}) do
    sim.clock=sim.clock+245
    local one,two=start(),start()
    need(one)
    assert(sim.G.needFlags(one,who))
    say(question.."?",nil,nil,"CHAT_MSG_INSTANCE_CHAT_LEADER")
    need(two)
    assert(sim.G.needFlags(one,who) and not sim.G.needFlags(two,who),question)
    local nextDrop=start()
    need(nextDrop)
    sim.fire("CHAT_MSG_LOOT","Rex won: "..nextDrop.link)
    assert(nextDrop.winner==who)
    say(question.."?")
    assert(sim.G.needFlags(nextDrop,who),"closed roll altered")
end
print("PASS simultaneous open rolls, before and after choice, closed and subsequent rolls")
sim.clock=sim.clock+245
say("hey, can I?")
local upcoming=start()
need(upcoming)
assert(not sim.G.needFlags(upcoming,who))
local separate=start()
need(separate)
assert(sim.G.needFlags(separate,who))
sim.clock=sim.clock+245
say("may I?")
sim.clock=sim.clock+61
local late=start()
need(late)
assert(sim.G.needFlags(late,who))
for _,phrase in ipairs({"Do you mind","Stört es euch","¿Os importa","Ça vous dérange","Macie coś przeciwko","Vocês se importam","Вы не против"}) do
    sim.clock=sim.clock+245
    say(phrase.."?")
    local closed=start()
    need(closed)
    sim.fire("CHAT_MSG_LOOT","Rex won: "..closed.link)
    local chose=start()
    need(chose)
    local open=start()
    say(phrase.."?")
    need(open)
    assert(sim.G.needFlags(closed,who) and sim.G.needFlags(chose,who) and not sim.G.needFlags(open,who),phrase)
end
local now=sim.clock
local visit=991
local v={started=now-600,owner=UnitGUID("player"),place=sim.zone,completed=now}
NeedForGreedVisits[visit]=v
for i=1,3 do add(now-300+i).visit=visit end
sim.G.changed()
assert(sim.G.reputation(who))
sim.G.setFlag({name=who,key="manners",value=true})
sim.clock=now+60
say("sorry")
assert(not sim.G.reputation(who) and sim.G.conductText(who,true))
sim.load()
assert(not sim.G.reputation(who))
for _,p in ipairs(sent) do assert(not p.body:find("manners")) end
sim.clock=now+61
sim.flushSlow()
sim.G.queueSharing()
sim.flush()
assert(sent[#sent].body:find("manners") and sent[#sent].at>=now+61)
print("PASS settled automatic verdict, retained manual evidence, held positive sends")
