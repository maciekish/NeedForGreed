local _,G=...
local L=G.L
local popup="NEEDFORGREED_PARTY_REPORT"

-- The preview is the immutable payload. Never switch recipients or
-- recalculate the report while waiting for a player to accept it.
local function party()
    if IsInRaid() or GetNumGroupMembers()<2 or GetNumGroupMembers()>5 then return end
    local channel=G.partyChannel()
    if not channel then return end
    local ids={}
    for id in pairs(G.groupMembers()) do ids[#ids+1]=id end
    if #ids~=GetNumGroupMembers()-1 then return end
    table.sort(ids)
    return channel..":"..table.concat(ids,":"),channel
end

local function notice()
    DEFAULT_CHAT_FRAME:AddMessage("Need for Greed: "..L("Party report stopped. Check your group."),1,.6,.25)
end

local function send(_,report)
    if not report or report.used then return end
    report.used=true
    local current,channel=party()
    if not C_ChatInfo or current~=report.party then return notice() end
    for _,line in ipairs(report.lines) do
        if not pcall(C_ChatInfo.SendChatMessage,line,channel) then return notice() end
    end
end

function G.percent(p)
    if type(p.gain)~="number" or p.restricted then return end
    local n=math.floor(math.abs(p.gain)+.5)
    local sign=n==0 and "" or p.gain>0 and "+" or "-"
    return ((p.rebuilt or p.twoHandEstimate) and "~" or "")..sign..n.."%"
end

function G.report(d)
    local group=party()
    if not group or not C_ChatInfo or not C_ChatInfo.SendChatMessage then return notice() end
    local roster=G.tooltipRoster(d)
    local names=G.order(roster,true)
    if #names==0 or #names>5 then return notice() end
    local rows={("NFG [%s] — %s"):format(G.item(d),L("Player / BiS / Roll"))}
    for _,name in ipairs(names) do
        local p=roster.players[name]
        local result=L(p.choice or (roster~=d and "Undecided" or "Unknown"))
        if p.roll and p.choice~="Pass" then result=result.." "..p.roll end
        if d.winner==name then result=result.." ("..L("Won")..")" end
        local who,realm=name:match("^([^-]+)%-(.+)$")
        local score=not G.cannotEquip(d.link,p) and G.percent(p)
        rows[#rows+1]=table.concat({realm==GetNormalizedRealmName() and who or name,score or "—",result}," / ")
    end
    for _,line in ipairs(rows) do
        if #line>255 or line:find("[%c|]") then return notice() end
    end
    StaticPopupDialogs[popup]={text=L("Send to party chat?").."\n\n%s",button1=SEND or L("Send"),
        button2=CANCEL or L("Cancel"),OnAccept=send,timeout=30,whileDead=true,hideOnEscape=true}
    if not StaticPopup_Show(popup,table.concat(rows,"\n"),nil,{lines=rows,party=group}) then notice() end
end

function G.modifiedRoll(data)
    if IsShiftKeyDown and IsShiftKeyDown() and GetNumGroupMembers()>1 then
        G.report(data.drop)
    elseif IsModifiedClick("CHATLINK") then
        HandleModifiedItemClick(data.drop.link)
    else return false end
    return true
end

-- SwicUI normally routes both button and row to the same handler.
function G.artworkClick(self,button)
    local data=self:GetParent().data
    if button=="LeftButton" and data and data.drop and IsModifiedClick("CHATLINK") then
        HandleModifiedItemClick(data.drop.link)
    else self.originalClick(self,button) end
end
