local sim = dofile("tests/client.lua")
local wow = sim.wow
local function escape()
    local focused = GetCurrentKeyBoardFocus()
    if focused then focused:Fire("OnEscapePressed"); return end
    for _,key in ipairs(UISpecialFrames) do
        local f = _G[key]
        if f and f:IsShown() then f:Hide() end
    end
end
local other=CreateFrame("Frame","OtherAddonPanel",UIParent)
table.insert(UISpecialFrames,"OtherAddonPanel")
SlashCmdList.NEEDFORGREED()
NeedForGreedPanel:Fire("OnUpdate",1)
SlashCmdList.NEEDFORGREED("ledger")
local main, settings = NeedForGreedPanel, NeedForGreedSettingsPanel
local search = wow.find(function(f) return f.kind=="EditBox" end)
search:SetText("twilight")
search:SetFocus()
escape()
assert(main:IsShown() and not search:HasFocus() and search:GetText()=="")
SlashCmdList.NEEDFORGREED("settings")
assert(main:IsShown() and settings:IsShown())
escape()
assert(main:IsShown() and not settings:IsShown(),"Escape must close settings but leave the drawer")
assert(not other:IsShown(),"Escape must still work on other addons")
SlashCmdList.NEEDFORGREED("ledger")
escape()
assert(not settings:IsShown() and main:IsShown())
SlashCmdList.NEEDFORGREED()
main:Fire("OnUpdate",1)
assert(not main:IsShown(),"manual close stopped working")
SlashCmdList.NEEDFORGREED("lifetime")
escape()
assert(not settings:IsShown() and not main:IsShown())
if main.bar.hoverDriver then
    function main.bar:IsMouseOver() return true end
    main.bar:Fire("OnEnter")
    main.bar.hoverDriver:Fire("OnUpdate",.2)
    assert(main:IsPeeking())
    SlashCmdList.NEEDFORGREED()
    assert(main:IsShown() and not main:IsPeeking() and not main:IsClosing())
    SlashCmdList.NEEDFORGREED()
    main:Fire("OnUpdate",1)
    assert(not main:IsShown())
end
print("PASS Escape closes the journal and settings, respects focused search and keeps the drawer")
