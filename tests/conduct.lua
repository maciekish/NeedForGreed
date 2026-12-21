local sim=dofile("tests/client.lua")
local messages,wire,callback,member={},{},nil,nil
function IsInGuild() return true end
function UnitGUID(u) return u=="player" and "Player-01" or member end
function UnitName(u) if u=="player" then return "Iris" end return "Rex","Realm" end
function GetNumGroupMembers() return member and 2 or 0 end
DEFAULT_CHAT_FRAME={AddMessage=function(_,text) messages[#messages+1]=text end}
sim.share={subscribe=function(_,_,fn) callback=fn;return true end,
    send=function(_,_,route,msg)
        assert(route=="GUILD" and #msg<=200)
        for body in msg:gmatch("[^;]+") do wire[body]=true end
        return true
    end}
sim.load()
local name="Rex-Realm"
local keys={"manners","pulling","quitting"}
local labels={"Bad manners","Butt pulling","Rage quitting"}
local function join()
    member="Player-Rex"
    sim.fire("GROUP_ROSTER_UPDATE")
    member=nil
    sim.fire("GROUP_ROSTER_UPDATE")
end
local function menu()
    local options={}
    sim.G.flagMenu({},name,function(_,build)
        build({},{CreateTitle=function() end,CreateButton=function(_,label,fn,arg)
            options[label]=function() fn(arg) end
        end})
    end)
    return options
end
join()
assert(not sim.G.conductText(name,true) and not NeedForGreedMarks[name] and #messages==0)
local day=sim.clock
local function flush() for i=1,6 do sim.flush() end end
for i,key in ipairs(keys) do
    menu()["Report: "..labels[i]]()
    flush()
    assert(not next(wire))
end
sim.clock=sim.clock+61
sim.flushSlow()
flush()
for _,key in ipairs(keys) do
    assert(wire[name..":"..key..":"..day..":-:"..sim.G.reporterToken(UnitGUID("player"))])
end
assert(not sim.G.playerFlags(name),"conduct must not create loot flags")
join()
for _,label in ipairs(labels) do assert(messages[1]:find(label,1,true)) end
sim.load()
sim.clock=sim.clock+5
for i,key in ipairs(keys) do
    menu()["Clear: "..labels[i]]()
    flush()
    assert(wire[name..":un"..key..":"..sim.clock..":-:"..sim.G.reporterToken(UnitGUID("player"))])
end
local text,on=sim.G.conductText(name,true)
assert(text:find("Previously flagged") and not on)
sim.clock=sim.clock+7*86400
assert(not sim.G.conductText(name,true))
local other="Bob-Realm"
local function incoming(key,id,at)
    local body=other..":"..key..":"..at..":"..id
    callback(body,"GUILD","Guy-Realm")
    callback(body,"GUILD","Tim-Realm")
end
for i,key in ipairs(keys) do
    local id="groupone:reporter"
    incoming(key,id,sim.clock-2)
    assert(sim.G.visiblePeer(other)[key] and sim.G.conductText(other,true):find(labels[i],1,true))
    assert(not sim.G.conductText(other,false))
    local votes=NeedForGreedPeers[other][key.."Groups"]
    assert(not sim.G.independent(votes,false))
    incoming(key,"grouptwo:another1",sim.clock-2)
    assert(sim.G.independent(votes,false))
    incoming("un"..key,id,sim.clock-1)
    incoming("un"..key,"grouptwo:another1",sim.clock)
    assert(sim.G.independent(votes,true) and sim.G.visiblePeer(other)["was"..key])
end
assert(sim.G.received==12 and sim.G.reporters==2)
SlashCmdList.NEEDFORGREED("players")
local function row()
    return sim.wow.find(function(r) return r.data and r.data.player==other and r:IsVisible() end)
end
assert(row().wifi:IsVisible() and not row().data.texture and row().tip:find("Previously flagged"))
incoming("pulling","groupone:reporter",sim.clock+1)
assert(row().data.texture:find("Frequent") and row().iconButton.tip:find("Butt pulling"))
print("PASS three manual-only reasons, private alerts, independent clears, source IDs and Wi-Fi details")
