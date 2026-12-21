-- Test the host/service boundary, also against older SwicUI releases.
local function start(group)
    local sim=dofile("tests/client.lua")
    local callbacks,requests,cache={},{},{}
    sim.inspect={
        subscribe=function(f) callbacks[1]=f end,
        get=function(guid) return cache[guid] end,
        members=function()
            local copy={}
            for name,v in pairs(group) do
                copy[name]={guid=v.guid,role=v.role,class=v.class}
            end
            return copy
        end,
        request=function(token,guid,due) requests[token]={guid=guid,due=due} end,
        cancel=function(token) requests[token]=nil end,
    }
    function GetNumGroupMembers()
        local n=0
        for _ in pairs(group) do n=n+1 end
        return n>1 and n or 0
    end
    C_EventUtils={IsEventValid=function() return true end}
    function sim.fresh(guid,c)
        if c then cache[guid]=c end
        callbacks[1](guid,c)
        sim.flush()
    end
    sim.requestsByToken=requests
    sim.load()
    return sim
end
return start
