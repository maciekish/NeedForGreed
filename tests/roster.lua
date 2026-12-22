local me,one,two="Iris-Forever","Flint-Forever","Flint-FarAway"
local group={[me]={class="HUNTER",guid="Player-01"},[one]={class="MAGE",guid="B"},
    [two]={class="DRUID",role="HEALER",guid="C"},["Milo-Forever"]={class="ROGUE",guid="D"}}
local sim=dofile("tests/group.lua")(group)
local tooltip,lines=GameTooltip,{}
local text=tooltip.SetText
function tooltip:SetText(...) lines={}; text(self,...) end
function tooltip:AddDoubleLine(a,b) lines[#lines+1]=a.."   "..b end
local function hover()
    local drawer=NeedForGreedPanel
    drawer:Fire("OnUpdate",1)
    local r=sim.wow.find(function(f) return f.data and f.data.key=="drop1" and f:GetParent()==drawer.viewport:GetScrollChild() end)
    function r:IsMouseOver() return true end
    r:Fire("OnEnter")
    return table.concat(lines,"\n")
end
local function start(i)
    sim.links[i]="|cnIQ3:|Hitem:"..(820+i).."|h[Headpiece]|h|r"
    sim.fire("START_LOOT_ROLL",i)
    sim.flush()
    return NeedForGreedDB[#NeedForGreedDB]
end
local d=start(1)
local all=hover()
assert(#lines==4 and all:find("Flint%-FarAway") and all:find("You") and all:find("Milo") and all:find("Undecided"),all)
assert(next(d.players)==nil)
local function chat(line) sim.fire("CHAT_MSG_LOOT",line..sim.links[1]);sim.flush() end
chat("Milo passed on: ")
chat("Flint has selected Need for: ")
assert(#lines==4 and lines[1]:find("Need") and lines[4]:find("Pass"))
local cold=true
function sim.G.estimate(_,profile)
    if cold then cold=false;return nil,true end
    return profile.gain
end
local function profile(gain) return {checked=sim.clock,at=sim.clock,gear={},spec="Frost",tree=3,class="MAGE",gain=gain} end
sim.fresh("B",profile(15.5))
sim.flush()
assert(lines[1]:find("DPS") and not lines[1]:find("Frost") and lines[1]:find("Need") and lines[1]:find("+16%",1,true),lines[1])
local healer=profile(-5)
healer.class="DRUID"
sim.fresh("C",healer)
all=hover()
assert(all:find("Healer") and all:find("-5%",1,true) and not all:find("~"))
chat("Flint won: ")
assert(#lines==2 and lines[1]:find("DPS") and lines[1]:find("Won"))
assert(not d.players[two] and not d.players[me])
sim.clock=sim.clock+120
sim.fresh("B",profile(-20))
assert(d.players[one].gain==15.5 and hover():find("+16%",1,true))
for k in pairs(group) do if k~=me then group[k]=nil end end
for i=2,40 do group["Member"..i.."-Forever"]={class="MAGE",guid="R"..i} end
sim.fire("GROUP_ROSTER_UPDATE")
start(4)
local names=hover()
assert(#lines==20 and names:find("You"))
for i=2,40 do assert(names:find("Member"..i.."%f[%D]")) end
-- A roll can vanish without a result. Release its reservations even
-- without another roster change or a successful inspection.
local reserved=0
for token,r in pairs(sim.requestsByToken) do
    assert(r.guid~="Player-01" and r.due==sim.clock)
    reserved=reserved+1
end
assert(reserved==39)
sim.clock=sim.clock+241
sim.flushSlow()
assert(not next(sim.requestsByToken))
sim.inspect.request=function() error("unavailable") end
local unavailable=start(6)
assert(sim.G.inspectFailed and sim.G.tooltipRoster(unavailable).players[me])
sim.G.inspectFailed=nil
sim.inspect.members=function() error("incompatible service") end
start(5)
assert(sim.G.inspectFailed and hover()=="")
print("PASS full roster, primary role, signed gain, cold retry, history freeze and 40-player raid")
