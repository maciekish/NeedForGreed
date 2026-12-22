local root = os.getenv("SWICUI_DIR") or "../SwicUI"
local wow = dofile(root.."/tests/wow.lua")
local F = getmetatable(UIParent).__index
local sim = {wow=wow, clock=1797794000, drops={}, links={}, zone="The Deadmines", secret={}}
local listeners, timers, slow
function F:IsMouseOver() return false end
function F:GetScrollChild() return self.child end
function F:GetChildren()
    local list = {}
    for _,frame in ipairs(wow.frames) do
        if frame.parent==self and frame.kind~="FontString" and frame.kind~="Texture" then
            list[#list+1]=frame
        end
    end
    return unpack(list)
end
function F:SetHyperlink(link) self.hyperlink = link end
function GetNumGroupMembers() return 0 end
function IsInRaid() return false end
RAID_CLASS_COLORS = {
    MAGE={r=.25,g=.78,b=.92}, DRUID={r=1,g=.49,b=.04}, WARRIOR={r=.78,g=.61,b=.43},
    PRIEST={r=1,g=1,b=1}, HUNTER={r=.67,g=.83,b=.45}, ROGUE={r=1,g=.96,b=.41}
}
function F:RegisterEvent(name)
    listeners[name]=listeners[name] or {}
    listeners[name][self]=true
end
function sim.fire(name,...)
    for frame in pairs(assert(listeners[name],name)) do frame:Fire("OnEvent",name,...) end
end
function sim.flush()
    local batch = timers
    timers = {}
    for _,fn in ipairs(batch) do fn() end
end
function sim.flushSlow()
    local batch=slow
    slow={}
    for _,fn in ipairs(batch) do fn() end
end
C_Timer = {}
function C_Timer.After(t,fn)
    -- The fast event replay advances short callbacks only. Long periodic
    -- resync is driven by an explicit clock in the transport tests.
    if t<20 then timers[#timers+1]=fn elseif t<3000 then slow[#slow+1]=fn end
end
C_Item = {}
local colors = {[0]="9d9d9d","ffffff","1eff00","0070dd","a335ee","ff8000","e6cc80","00ccff","00ccff"}
function C_Item.GetItemQualityColor(q)
    local hex = assert(colors[q])
    return tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255,hex
end
sim.quality,sim.requests = {},{}
function C_Item.GetItemQualityByID(link) return sim.quality[link] end
function C_Item.IsItemDataCachedByID(id) return sim.cached==id end
function C_Item.RequestLoadItemDataByID(id) sim.requests[id]=(sim.requests[id] or 0)+1 end
function C_Item.GetItemIconByID(id) return sim.texture end
function time(t) return t and os.time(t) or sim.clock end
function GetTime() return sim.clock end
date = os.date
function GetRealmName() return "Forever" end
function InCombatLockdown() return false end
function CanInspect() return false end
function UnitIsConnected() return true end
function UnitIsPlayer() return true end
function GetNormalizedRealmName() return "Forever" end
function UnitGUID() return sim.owner or "Player-01" end
function UnitName() return "Iris" end
function UnitClass() return "Hunter", sim.class or "HUNTER" end
function UnitIsGhost() return sim.ghost end
function GetInstanceInfo() return sim.zone,sim.kind or "party",sim.difficulty,nil,nil,nil,nil,sim.map end
function GetRealZoneText() return "Westfall" end
function issecretvalue(v) return v==sim.secret end
function GetLootRollItemLink(id) return sim.links[id] end
function IsModifiedClick() return sim.shift end
function HandleModifiedItemClick(link) sim.linked=link end
Enum = {EncounterLootDropRollState={NeedMainSpec=0,NeedOffSpec=1,Transmog=2,Greed=3,NoRoll=4,Pass=5}}
C_LootHistory = {}
function C_LootHistory.GetInfoForEncounter() return {encounterName="Edwin VanCleef"} end
function C_LootHistory.GetLootHistoryTime() return (sim.clock-1797793000)*1000 end
function C_LootHistory.GetSortedInfoForDrop(_,key) return sim.drops[key] end
function C_LootHistory.GetSortedDropsForEncounter() return sim.drops end
YOU="You"
LOOT_ROLL_NEED="%s has selected Need for: %s"
LOOT_ROLL_NEED_SELF="You have selected Need for: %s"
LOOT_ROLL_GREED="%s has selected Greed for: %s"
LOOT_ROLL_PASSED="%s passed on: %s"
LOOT_ROLL_PASSED_SELF="You passed on: %s"
LOOT_ROLL_PASSED_AUTO="%s automatically passed on: %s because he cannot loot that item."
LOOT_ROLL_ROLLED_NEED="Need Roll - %d for %s by %s"
LOOT_ROLL_ROLLED_GREED="Greed Roll - %d for %s by %s"
LOOT_ROLL_WON="%s won: %s"
LOOT_ROLL_YOU_WON="You won: %s"
LOOT_ROLL_WON_NO_SPAM_GREED="%s won with Greed (%d): %s"
LOOT_ROLL_ALL_PASSED="Everyone passed on: %s"
function sim.load(legacyDrawer)
    wow.reset()
    listeners,timers,slow,SlashCmdList={},{},{},{}
    wow.loadAddon(root.."/SwicUI","SwicUI")
    if legacyDrawer then
        -- Model the released library ignoring the newer drawer option.
        local create=SwicUI.new
        function SwicUI.new(opts,prefs)
            local action=opts.journalClick
            opts.journalClick=nil
            local frame=create(opts,prefs)
            opts.journalClick=action
            return frame
        end
    end
    if sim.share then SwicUI.share=sim.share end
    if sim.inspect then SwicUI.inspect=sim.inspect end
    sim.G=wow.loadAddon("NeedForGreed","NeedForGreed")
    sim.fire("PLAYER_LOGIN")
    sim.fire("PLAYER_ENTERING_WORLD",true,false)
    sim.flush()
end
sim.load()
return sim
