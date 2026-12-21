local sim=dofile("tests/client.lua")
local function view(key)
    SlashCmdList.NEEDFORGREED(key)
    return sim.wow.find(function(f)
        return f.data and f.data.key=="dependencies" and f:IsVisible()
    end)
end
local function notice()
    for _,f in ipairs(sim.wow.frames) do
        if f.data and f.data.key=="dependencies" and f:IsVisible() then return f.data end
    end
end
SlashCmdList.NEEDFORGREED("ledger")
assert(not notice())
local first=view("settings")
assert(first.data.detail:find("DungeonJournal") and first.data.tip:find("Forever Leveling BiS"))
SlashCmdList.NEEDFORGREED("ledger")
SlashCmdList.NEEDFORGREED("settings")
assert(not notice(),"warning repeated")
sim.inspect={subscribe=function() end,get=function() end,members=function() return {} end,request=function() end,cancel=function() end}
ForeverDungeonJournal_NS={RunLog={Current=function() return nil end}}
ForeverLevelingBiS_API={version=9,GetWeights=function() return {} end}
sim.load()
SlashCmdList.NEEDFORGREED("settings")
assert(not notice(),"ordinary missing data isn't a dependency failure")
ForeverDungeonJournal_NS.RunLog.Current=function() error("unsupported version") end
sim.fire("PARTY_KILL")
sim.flush()
SlashCmdList.NEEDFORGREED("ledger")
local failure=view("settings")
assert(failure.data.detail:find("DungeonJournal") and not failure.data.detail:find("BiS"))
ForeverDungeonJournal_NS={RunLog=false}
ForeverLevelingBiS_API={version="nope"}
sim.load()
local both=view("settings")
assert(both.data.detail:find("DungeonJournal") and both.data.tip:find("Forever Leveling BiS"))
print("PASS optional dependency fallbacks and one notice per session, only in settings")
