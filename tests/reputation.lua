local sim=dofile("tests/client.lua")
local db=NeedForGreedDB
local name="James-Other"
local function drop(run,choice,red)
    local v=NeedForGreedVisits[run] or {owner="alt",started=sim.clock-1000,completed=sim.clock,place=sim.zone}
    NeedForGreedVisits[run]=v
    local d={autoEligible=true,at=v.started+#db,visit=run,players={[name]={choice=choice,restricted=red,guid="J"}},winner=name,owner="alt",place=v.place}
    db[#db+1]=d
    return d
end
local function read()
    sim.G.changed()
    return sim.G.reputation(name,"J")
end
local one=drop(2,"Need",true)
drop(2,"Pass")
drop(3,"Need",true)
drop(3,"Greed")
assert(not read(),"combined across visits")
assert(sim.G.needFlags(one,name),"first potential roll still red")
local two=drop(2,"Need")
drop(2,"Pass")
two.unequipped=sim.clock
assert(read()==two.at,"two distinct findings in the same run")
two.equipped,two.unequipped=true,nil
assert(not read(),"late equip did not retract")
local third=drop(4,"Need")
drop(4,"Greed")
local endRoll=drop(4,"Need")
local v=NeedForGreedVisits[4]
v.completed=nil
assert(not read(),"temporary lead became a permanent flag")
v.completed=sim.clock
assert(not read(),"short run became permanent")
drop(4,"Greed")
drop(4,"Need")
local six=drop(4,"Need")
assert(read()==six.at,"4/6 not recorded")
assert(not sim.G.localChanges(name,"J",sim.clock),"published before final rolls settled")
assert(sim.G.localChanges(name,"J",sim.clock+121)==six.at)
six.players[name].choice="Pass"
sim.clock=sim.clock+121
sim.flushSlow()
sim.flush()
assert(not read(),"3/6 is not a majority")
assert(not sim.G.localChanges(name,"J",sim.clock),"sent despite late correction")
six.players[name].choice=nil
assert(not read(),"missing vote counted")
six.players[name].choice="Pass"
for i=1,4 do drop(5,"Pass") end
for i=1,3 do drop(5,"Need") end
local red,amber=read()
assert(not red and amber,"streak-only flag must stay amber")
assert(not sim.G.reputation(name,"wrong"),"wrong player identity")
print("PASS two separate findings per run, threshold vs transient estimates, interrupted runs and late corrections")
