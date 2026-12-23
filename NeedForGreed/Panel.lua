local _, G = ...
local UI, L = SwicUI, G.L
local icon = "Interface\\AddOns\\NeedForGreed\\Dice"
local warningIcon = "Interface\\AddOns\\NeedForGreed\\Warning"
local frequentIcon = "Interface\\AddOns\\NeedForGreed\\Frequent"
local function warningTag(icon)
    return "|T"..icon..":0|t "
end
local function indicator(d,name)
    local red,amber,stats,streak=G.needFlags(d,name)
    return red and warningIcon or amber and frequentIcon,stats,streak
end
local warningGap = 3
local size = 30
local db, realm, tracker, panel, c, measure
local me, favorites, bookArt
local visit
local view, page, person, selected, editing = "Ledger", 1
local stack, results, today, mine, reverse = {}
local toolbar, bar, search, prompt, clear, help, back, manage, picker, filter, hint, shared
local sidebar, footer, count, nextPage, prevPage
local draw, open, selectView, refreshing
local wheel
local winGold = {1,.82,0}
local bold = UI.media.."Faces\\caudex.ttf"
local function logo(parent,x,y,n)
    local badge = parent:CreateTexture(nil,"ARTWORK")
    badge:SetPoint("TOPLEFT",x,-y)
    badge:SetSize(n,n)
    badge:SetTexture(icon)
end

local function short(name)
    local who, home = name:match("^([^-]+)%-(.*)$")
    return home == realm and who or name
end

-- Fit proportional fonts at the actual scale; never split a UTF-8 character.
local function fit(text,width,font,suffix,host)
    local theme = (host or panel).theme
    suffix = suffix or ""
    local units = PixelUtil.GetNearestPixelSize(theme.sizes[font],(host or panel):GetEffectiveScale(),1)
    measure:SetFont(theme.fonts[font] or theme.fonts.body,units,"")
    measure:SetText(text..suffix)
    if measure:GetUnboundedStringWidth() <= width then return text..suffix end
    repeat
        text = text:gsub("[^\128-\191][\128-\191]*$","")
        measure:SetText(text.."…"..suffix)
    until text == "" or measure:GetUnboundedStringWidth() <= width
    return text.."…"..suffix
end

local function choice(p)
    return L(p.choice or "Unknown")..(p.roll and "  "..p.roll or "")
end

local function details(d)
    return date("%Y-%m-%d  %H:%M:%S",d.at).."\n"..d.place..
        (d.boss and d.boss ~= d.place and "\n"..d.boss or "")
end

local function info(d)
    local title, id = G.item(d)
    return title.."  #"..id.."\n"..details(d)
end

local function classColor(d,name)
    local token = (d.players[name] and d.players[name].class) or G.classOf(name)
    if not token and name==me then token = select(2,UnitClass("player")) end
    return RAID_CLASS_COLORS[token]
end

local function winnerColor(d)
    if d.winner==me then return winGold end
    local color = classColor(d,d.winner)
    return color and {color.r,color.g,color.b} or c.white
end

local function wonBy(d)
    return d.winner==me and L("You won") or L("Won by %s",d.winner)
end

-- Saved links can carry a named quality (Forever), an ARGB color or
-- just the item payload. Only request missing data for rendered rows.
local pending = {}
local loads = CreateFrame("Frame")
loads:RegisterEvent("ITEM_DATA_LOAD_RESULT")
loads:SetScript("OnEvent",function(_,_,id,success)
    if not pending[id] then return end
    pending[id] = nil
    if success then G.changed() end
end)

local function itemColor(link)
    local quality = tonumber(link:match("^|cnIQ([0-8]):|Hitem:"))
    if not quality then
        local r,g,b = link:match("^|c%x%x(%x%x)(%x%x)(%x%x)|Hitem:")
        if r then return tonumber(r,16)/255,tonumber(g,16)/255,tonumber(b,16)/255 end
        quality = C_Item.GetItemQualityByID(link)
    end
    if quality then
        local r,g,b = C_Item.GetItemQualityColor(quality)
        return r,g,b
    end
    local id = tonumber(link:match("|Hitem:(%d+)"))
    if id and not pending[id] and not C_Item.IsItemDataCachedByID(id) then
        pending[id] = true
        C_Item.RequestLoadItemDataByID(id)
    end
end

local rollIcons = {
    Need="Interface\\Buttons\\UI-GroupLoot-Dice-Up",
    Greed="Interface\\Buttons\\UI-GroupLoot-Coin-Up",
    Pass="Interface\\Buttons\\UI-GroupLoot-Pass-Up",
}

local tallySize, tallyGap = 40, 3
local function itemRow(d,index,compact)
    local label, id = G.item(d)
    local winner = d.winner
    local summary = d.allPassed and L("All passed") or "Unresolved"
    local color, personal = c.dim, winner==me
    if winner then
        summary = personal and L("Won") or short(winner)
        color = winnerColor(d)
    end
    local line = date("%Y-%m-%d",d.at).."  ·  "..d.place
    if visit and not compact and not person then
        local source=visit.player and choice(d.players[visit.player]) or d.boss or d.place
        line = date("%H:%M:%S",d.at).."  ·  "..source
    elseif compact then
        line = date("%H:%M",d.at).."  ·  "..d.place
    elseif winner and not person then
        line = choice(d.players[winner]).."  ·  "..line
    end
    if person and not compact then
        summary = G.outcome(d,person)
        if summary == "Lost" then
            summary = personal and L("You") or short(winner)
            personal = false
        elseif summary ~= "Won" then
            personal, color = false, c.dim
        end
        line = choice(d.players[person]).."  ·  "..line
    end
    if selected and not compact then
        line = date("%Y-%m-%d  %H:%M",d.at).."  ·  "..d.place
        if winner and not personal then summary,color="",c.dim end
    end
    -- Standalone SwicUI rows let short readouts return space to the label.
    local host = compact and tracker or panel
    local m = host.theme.metrics
    local pending
    if summary=="Unresolved" and not winner and not d.allPassed then
        pending = {Need=0,Greed=0,Pass=0}
        for name,p in pairs(d.players) do
            if name~=me and pending[p.choice] then pending[p.choice] = pending[p.choice]+1 end
        end
        summary = ""
    end
    if person and not compact and summary==G.outcome(d,person) then summary = L(summary) end
    -- Long companion names can borrow space from the item text.
    local limit = winner and not personal and math.max(m.valueWidth,math.floor(m.width*.41)) or m.valueWidth
    local value = fit(summary,limit-5,"value",nil,host)
    local reserved = math.max(46,math.ceil(measure:GetUnboundedStringWidth())+4)
    if personal then reserved = m.valueWidth end
    if pending then reserved = 3*tallySize + 2*tallyGap end
    local room = (compact or pending) and m.width-m.padding-m.rowText-reserved-12 or m.width-180
    local player = winner and d.players[winner]
    -- A different player's incompatible Need belongs only to that player.
    local flagged = player and color~=c.dim and indicator(d,winner)
    if flagged then
        local height = PixelUtil.GetNearestPixelSize(personal and 14 or host.theme.sizes.value,host:GetEffectiveScale(),1)
        room = math.min(room,m.width-m.padding-m.rowText-reserved-12-height-warningGap)
    end
    local winningChoice = player and player.choice
    return {key="drop"..index, drop=d, flagged=flagged, pending=pending, label=label,
        name=fit(label,room,"name",nil,host),
        detail=fit(line,room,"detail",nil,host), value=value,
        color=color, personal=personal, winnerValue=winner and color~=c.dim, iconTip=label,
        badgeTexture=winningChoice~="Pass" and rollIcons[winningChoice],
        textHeightIcon=true, texture=C_Item.GetItemIconByID(tonumber(id)) or icon, icon="I",
        tip="#"..id.."  ·  "..details(d)..
            (pending and "\n"..L("Counts show other players only. Your roll is excluded.") or ""),
        hint=GetNumGroupMembers()>1 and L("Shift-click: party report  ·  Shift-click icon: link")
            or not compact and selected and L("Shift-click to link item") or L("Click for all rolls  ·  Shift-click to link")}
end

local function visitRow(v,index)
    local current = v.id==G.currentVisit
    local record = NeedForGreedVisits[v.id]
    local when = L("Earlier drops")
    if record then
        local stop = record.finalKill or record.completed or record.left or (current and time())
        local start = record.firstKill and (record.finalKill or (current and not record.left and not record.completed))
            and record.firstKill or v.started
        when = date("%Y-%m-%d  %H:%M",start)
        if stop then
            local elapsed = math.max(0,stop-start)
            local overnight = date("%Y-%m-%d",stop)~=date("%Y-%m-%d",start)
            when = when..date(overnight and " - %m-%d %H:%M" or " - %H:%M",stop)..("  ·  %02d:%02d:%02d"):format(
                math.floor(elapsed/3600),math.floor(elapsed/60)%60,elapsed%60)
        end
    end
    local total = L(v.count==1 and "%d drop" or "%d drops",v.count)
    local source = record and (record.journalStart and (record.finalKill or current and not record.completed) and "DungeonJournal"
        or record.finalKill and L("DungeonJournal: first kill to final boss")
        or current and record.firstKill and not record.completed and L("DungeonJournal: since first kill")
        or L("Zone timing")) or nil
    return {key="visit"..index,visit=v,label=v.place,name=fit(v.place,256,"name"),detail=fit(when,280,"detail"),
        value=current and L("Current") or total,color=current and c.mint or c.white,
        textHeightIcon=true, texture=G.portrait(v.place,record and record.map),tip=(v.name and short(v.name).."  ·  " or "")..when.."  ·  "..total.."\n"..(source and source.."\n" or "")..L("Open chronological loot history.").."  ·  "..L("Newest first")}
end

local function rolls(d)
    local rows = {itemRow(d,0)}
    local color = d.winner and winnerColor(d)
    for i,name in ipairs(G.order(d)) do
        local p = d.players[name]
        local outcome = G.outcome(d,name)
        local won, pass = outcome == "Won", outcome == "Passed"
        local result = outcome=="Lost" and wonBy(d) or L(outcome)
        local value = outcome=="Lost" and "" or L(outcome)
        local class = classColor(d,name)
        local title = name==me and L("You") or short(name)
        rows[#rows+1] = {key="roll"..i, participant=name, flagged=indicator(d,name), rollDrop=d, score=p.roll, label=name==me and L("You") or name, name=fit(title,200,"name"),
            personal=won and name==me, winnerName=class and {class.r,class.g,class.b}, winnerValue=won,
            detail=choice(p), value=value, muted=pass, texture=rollIcons[p.choice], icon=won and "C" or "",
            color=won and color or c.dim, tip=choice(p).."  ·  "..result.."\n"..info(d).."\n"..L("Click for player history.")}
    end
    return rows
end

local function breakdown(label,s)
    return ("%s    %d / %d    %s"):format(L(label),s.wins,s.n,G.rate(s))
end

local function stats(s)
    local tip = table.concat({breakdown("Need",s.Need),breakdown("Greed",s.Greed),
        breakdown("Combined",s.both),L("Passes").."    "..s.passes,L("Only decided Need and Greed count."),
        L("Click for this player's ledger.")},"\n")
    local include=NeedForGreedPrefs.enabled.showShared
    local peer=include and G.visiblePeer(s.name)
    local red,amber,reported,frequent,wasRed,wasAmber=G.playerFlags(s.name,s.guid)
    -- Hiding peer evidence is a display filter, not a rollback of clears.
    if not include and (reported or frequent) then
        local localRed,localAmber=G.reputation(s.name,s.guid)
        if reported then red,reported=localRed,nil end
        if frequent then amber,frequent=localAmber,nil end
    end
    local details
    if peer then
        details=L("Peer report")
        if peer.ninja then details=details.."\n"..L("Prior ninja-loot flag").." · "..date("!%Y-%m-%d",peer.ninja) end
        if peer.needy then details=details.."\n"..L("Frequent Need rolls").." · "..date("!%Y-%m-%d",peer.needy) end
        for _,key in ipairs(G.conduct) do
            local at=peer[key] or peer["was"..key]
            if at then
                local reason=L(G.reasonNames[key])
                if not peer[key] then reason=L("Previously flagged: %s",reason) end
                details=details.."\n"..reason.." · "..date("!%Y-%m-%d",at)
            end
        end
    end
    local past=wasRed and L("Previously flagged: ninja loot") or wasAmber and L("Previously flagged: frequent Need")
    if past and details then details=details.."\n"..past.." · "..date("!%Y-%m-%d",wasRed or wasAmber) end
    if s.reported then tip=L("No local rolls recorded.") end
    red=red and NeedForGreedPrefs.enabled.needWarnings
    amber=amber and NeedForGreedPrefs.enabled.frequentNeeds
    if red then tip=tip.."\n"..(reported and L("Peer report")..": " or "")..L("Prior ninja-loot flag") end
    if amber then tip=tip.."\n"..(frequent and L("Peer report")..": " or "")..L("Frequent Need rolls") end
    if past then tip=tip.."\n"..past end
    local conduct,flagged=G.conductText(s.name,include)
    if conduct then tip=tip.."\n"..conduct end
    if G.canManage(s.name) then tip=tip.."\n"..L("Right-click to manage flags.") end
    local mark=red and amber and "Interface\\AddOns\\NeedForGreed\\Both"
        or red and warningIcon or (amber or flagged) and frequentIcon
    return {key=s.name, player=s.name, label=s.name, texture=mark, name=fit(short(s.name),200,"name"),
        shared=peer, iconTip=details or mark and tip,
        detail=not red and not amber and past or s.manual and L("No local rolls recorded.") or s.reported and (L("Peer report").."  ·  "..date("!%Y-%m-%d",s.reported))
            or L("Need").."  "..G.rate(s.Need).."    "..L("Greed").."  "..G.rate(s.Greed),
        value=s.reported and "" or L("Both").."  "..G.rate(s.both), icon="I", color=s.both.wins>0 and c.mint or c.dim, tip=tip}
end

local function lifetimeGroups()
    local groups = {}
    for i,s in ipairs(G.lifetime(db,me,favorites)) do
        local combined = "  ·  "..L("Both  %dW / %dL  ·  %s",
            s.both.wins,s.both.n-s.both.wins,G.rate(s.both))
        local name = short(s.name)..(i==1 and " ("..L("You")..")" or "")
        local title = fit(name,380,"group",combined)
        local rows = {}
        for j,key in ipairs({"Need","Greed"}) do
            local counter = s[key]
            local wins, losses = counter.wins, counter.n-counter.wins
            local detail = L(wins==1 and "%d win" or "%d wins",wins).."  ·  "..
                L(losses==1 and "%d loss" or "%d losses",losses)
            rows[j] = {key=s.name..":"..key, player=s.name, score=counter.n>0 and 100*wins/counter.n or nil, label=L(key), detail=detail, value=G.rate(counter),
                icon="I", color=counter.n==0 and c.dim or c.mint,
                tip=s.name.."\n"..breakdown(key,counter).."\n"..L("Passes and unresolved rolls excluded. Click for player history.")}
        end
        groups[i] = {key=s.name,name=title,rows=rows}
    end
    return groups
end

local function favoriteIndex(name)
    for i,saved in ipairs(favorites) do
        if saved == name then return i end
    end
end

local function favoriteRow(name)
    local pinned = favoriteIndex(name)
    local full = not pinned and #favorites>=2
    return {key=name, candidate=name, label=name, name=fit(short(name),200,"name"),
        value=pinned and L("Remove") or full and L("Full") or L("Add"), muted=full,
        icon=pinned and "C" or "I", color=pinned and c.mint or full and c.dim or c.gold,
        tip=full and L("Remove a favorite to free a slot.") or pinned and L("Remove from Lifetime.") or L("Add to Lifetime.")}
end

local function showItem(data,button)
    if not data or not data.drop then return end
    GameTooltip:SetOwner(button,"ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(data.drop.link)
    GameTooltip:Show()
end

local function hoverItem(button)
    showItem(button:GetParent().data,button)
end

-- SwicUI draws the item heading first. Add native columns only on hover,
-- reading the current drop rather than the one that first used this row.
local roles={TANK="Tank",HEALER="Healer",DAMAGER="DPS"}
local function roller(name,p,won,mark,blocked,comparable)
    local who=name==me and L("You") or short(name)
    if mark then who=warningTag(mark)..who end
    local role=roles[p.role]
    if role then who="|A:UI-LFG-RoleIcon-"..role.."-Micro:15:15|a "..who end
    if won then who=who.."  |cffffd140"..L("Won").."|r" end
    if blocked then return who.."  |T"..rollIcons.Pass..":0|t" end
    local percent=G.percent(p)
    if percent then
        local tint=math.abs(p.gain)<.5 and "b4bdc8" or p.gain>0 and "63e69e" or "ff837c"
        who=who.."  |cff"..tint..percent.."|r"
    elseif comparable then
        who=who.."  |cffb4bdc8—|r"
    end
    return who
end

local function rollTooltip(row)
    row.normalEnter(row)
    local data=row.data
    local d=data and data.drop
    if not d or GameTooltip:GetOwner()~=row then return end
    local roster=G.tooltipRoster(d)
    local names=G.order(roster,true)
    GameTooltip:AddLine(" ")
    if d.allPassed then GameTooltip:AddLine(L("All passed"),1,.82,0)
    elseif #names==0 then GameTooltip:AddLine(L("No rolls reported yet."),.75,.75,.75) end
    local columns=#names>20 and {}
    local frequent,restricted,unequipped,rebuilt,twoHandEstimate
    local comparable=ForeverLevelingBiS_API and G.possibleSlots(d.link)
    for i,name in ipairs(names) do
        local p=roster.players[name]
        local class=RAID_CLASS_COLORS[p.class] or classColor(d,name)
        local won,pass=name==d.winner,p.choice=="Pass"
        local mark,stats,streak=indicator(d,name)
        local blocked=G.cannotEquip(d.link,p)
        local who=roller(name,p,won,mark,blocked,comparable)
        if not blocked and p.gain and not p.restricted then
            rebuilt=rebuilt or p.rebuilt
            twoHandEstimate=twoHandEstimate or p.twoHandEstimate
        end
        if mark==warningIcon then
            if p.restricted then restricted=true
            elseif won and d.unequipped then unequipped=true end
        end
        if stats then
            frequent=frequent or {}
            frequent[#frequent+1]={name==me and L("You") or short(name),
                L("%d/%d (%d%%)  ·  %d in a row",stats.count,stats.total,math.floor(100*stats.count/stats.total+.5),streak)}
        end
        local result=L(p.choice or (roster~=d and "Undecided" or "Unknown"))
        if p.roll and not pass then result=result.."    "..p.roll end
        local shade=pass and .65 or not p.choice and .72 or 1
        local r,g,b=class and class.r or 1,class and class.g or 1,class and class.b or 1
        if columns then
            columns[i]=("|cff%02x%02x%02x%s|r  |cff%s%s|r"):format(r*255,g*255,b*255,who,
                shade==1 and "ffffff" or "aaaaaa",result)
        else
            GameTooltip:AddDoubleLine(who,result,r,g,b,shade,won and .82 or shade,won and .25 or shade)
        end
    end
    if columns then
        local half=math.ceil(#columns/2)
        for i=1,half do GameTooltip:AddDoubleLine(columns[i],columns[i+half] or " ") end
    end
    GameTooltip:AddLine(" ")
    if restricted then GameTooltip:AddLine(warningTag(warningIcon)..L("Class cannot equip this item."),1,.36,.3) end
    if twoHandEstimate then GameTooltip:AddLine(L("~ Protection estimate: two-hander vs. weapon and shield."),.72,.76,.82,true) end
    if rebuilt then GameTooltip:AddLine(L("~ Recalculated with cached gear, not necessarily gear worn at the time."),.72,.76,.82,true) end
    if unequipped then
        GameTooltip:AddLine(warningTag(warningIcon)..L("Not equipped at %s.",date("%H:%M:%S",d.unequipped)),1,.36,.3)
    end
    if frequent then
        GameTooltip:AddLine(warningTag(frequentIcon)..L("Frequent Need rolls"),1,.75,.1)
        for _,line in ipairs(frequent) do
            GameTooltip:AddDoubleLine(line[1],line[2],1,.85,.5,1,.85,.5)
        end
    end
    GameTooltip:AddLine(data.hint,.72,.76,.82)
    GameTooltip:Show()
end

-- Only customize this window's pooled SwicUI rows. Restore the regular
-- face before the next layout measures a different winner in that slot.
local function undress(host)
    for label,font in pairs(host.styledValues) do
        local face,_,flags = label:GetFont()
        if face==bold or face==UI.media.."Inter.ttf" or flags=="OUTLINE" then label:SetFont(unpack(font)) end
        host.styledValues[label] = nil
    end
    -- Render hides the pooled rows (and their tooltip) before reuse.
    local owner = GameTooltip:IsShown() and GameTooltip:GetOwner()
    local row = owner and (owner.journalRow or owner)
    if row and row.menuHost==host and row.data then
        local data=row.data
        return owner,data.drop or data.player or data.visit and data.visit.id
    end
end

-- Crop the transparent padding below Blizzard's buttons so each count
-- sits on the face of its icon. The row keeps its normal mouse target.
local function tally(row,kind,x,height)
    local image = row:CreateTexture(nil,"ARTWORK")
    image:SetTexture(rollIcons[kind])
    image:SetTexCoord(0,1,0,height/32)
    image:SetSize(tallySize,tallySize*height/32)
    image:SetPoint("CENTER",row,"RIGHT",-x,0)
    -- A one-pixel native outline plus two physical pixels of black ink.
    -- Reuse all strokes; fractional UI scales must not thin the contour.
    local strokes = {}
    for dx=-1,1 do
        for dy=-1,1 do
            if dx~=0 or dy~=0 then
                local edge = row:CreateFontString(nil,"OVERLAY")
                edge:SetDrawLayer("OVERLAY",-1)
                edge:SetTextColor(0,0,0)
                strokes[#strokes+1] = {label=edge,x=dx,y=dy}
            end
        end
    end
    local text = row:CreateFontString(nil,"OVERLAY")
    text:SetTextColor(1,1,1)
    strokes[#strokes+1] = {label=text,x=0,y=0}
    for _,stroke in ipairs(strokes) do
        stroke.label:SetSize(tallySize,tallySize)
        stroke.label:SetJustifyH("CENTER")
        stroke.label:SetJustifyV("MIDDLE")
    end
    return {icon=image,text=text,strokes=strokes}
end

local function showChoices(r,counts,padding)
    if not r.tallies then
        if not counts then return end
        local x = padding+tallySize/2
        local step = tallySize+tallyGap
        r.tallies = {
            Need=tally(r,"Need",x+2*step,29),
            Greed=tally(r,"Greed",x+step,25),
            Pass=tally(r,"Pass",x,32),
        }
    end
    local shift = 2*PixelUtil.GetPixelToUIUnitFactor()/r:GetEffectiveScale()
    for kind,part in pairs(r.tallies) do
        local n = counts and counts[kind]
        if n then part.icon:SetAlpha(n==0 and .38 or 1) end
        part.icon:SetShown(n~=nil)
        for _,stroke in ipairs(part.strokes) do
            local text = stroke.label
            if n and n>0 then
                local size = PixelUtil.GetNearestPixelSize(n<10 and 21 or 17,r:GetEffectiveScale(),1)
                text:SetPoint("CENTER",part.icon,"CENTER",stroke.x*shift,stroke.y*shift)
                text:SetFont(bold,size,"OUTLINE")
                text:SetText(tostring(n))
            end
            text:SetShown(n and n>0 or false)
        end
    end
end

-- One brief pulse per new finding, never per refresh or scroll.
local shown={[warningIcon]=setmetatable({},{__mode="k"}),[frequentIcon]=setmetatable({},{__mode="k"})}
local function pulse(f,elapsed)
    f.age=f.age+elapsed
    local t=math.min(1,f.age/.55)
    local wave=math.sin(math.pi*t)
    f:SetAlpha(1-.24*wave)
    local size=f:GetWidth()*(1+.22*wave)
    f.mark:SetSize(size,size)
    if t==1 then f:SetScript("OnUpdate",nil) end
end
local function warning(r,data)
    local f=r.warning
    local mark=data.flagged
    if not mark then
        if f then f:Hide(); f:SetScript("OnUpdate",nil); f.drop=nil end
        return
    end
    if not f then
        f=CreateFrame("Frame",nil,r)
        r.warning=f
        f.mark=f:CreateTexture(nil,"OVERLAY")
        f.mark:SetPoint("CENTER",f,"CENTER",0,0)
    end
    local d=data.drop or data.rollDrop
    f.mark:SetTexture(mark)
    local label=data.participant and r.name or r.value
    local _,height=label:GetFont()
    f:SetSize(height,height)
    f.mark:SetSize(height,height)
    local inset=height+warningGap
    -- The result is right-aligned; player names are left-aligned.
    -- SwicUI restores the label's original anchors on every paint.
    if label==r.name then
        local point,parent,anchor,x,y=label:GetPoint()
        label:SetPoint(point,parent,anchor,x+inset,y)
        label:SetWidth(label:GetWidth()-inset)
        f:SetPoint("RIGHT",label,"LEFT",-warningGap,0)
    else
        f:SetPoint("RIGHT",label,"RIGHT",-label:GetUnboundedStringWidth()-warningGap,0)
    end
    if f.drop~=d then
        f:SetScript("OnUpdate",nil)
        f:SetAlpha(1)
        f.drop=d
    end
    f:Show()
    if not shown[mark][d] then
        shown[mark][d]=true
        if time()-(d.unequipped or d.at)<240 then
            f.age=0
            f:SetScript("OnUpdate",pulse)
        end
    end
end

local function rowClick(self,button)
    local data=self.data
    if not data then return end
    if button=="LeftButton" then return self.menuHost.options.click(data,self.groupKey) end
    if button~="RightButton" then return end
    local name=data.participant or data.player or data.candidate or data.drop and data.winnerValue and data.drop.winner
    if name then G.flagMenu(self.menuHost,name,self.menuHost.ui.contextMenu) end
end

local function iconClick(self,button)
    local row=self:GetParent()
    local data=row.data
    if data and (data.player or data.participant) then
        if GameTooltip:GetOwner()==self then GameTooltip:Hide() end
        rowClick(row,button)
    elseif button=="LeftButton" or button=="RightButton" then
        G.artworkClick(self,button)
    end
end

-- Timer ticks and incoming reports recycle the list. Handle physical
-- presses before the row can disappear; keep OnClick for Button:Click().
-- Settings and other controls retain their normal release behavior.
local function bindButton(b,press,handler)
    if b.press==press then return end
    b.press=press
    b:SetScript("OnClick",handler)
    if press then
        b:RegisterForClicks()
        b:SetScript("OnMouseDown",handler)
    else
        b:SetScript("OnMouseDown",nil)
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    end
end

local function journalWheel(control)
    control:EnableMouseWheel(true)
    control:SetScript("OnMouseWheel",wheel)
end

local function dressRows(panel,snapshot,hovered,identity)
    -- Preserve WoW's colors. Bright links, gold and class names need a
    -- thin dark edge on light backgrounds, not a different shade.
    local bg = panel.theme.colors.night
    local light = bg[1]+bg[2]+bg[3]>1.5
    for _,r in ipairs(snapshot and {snapshot} or {panel.viewport:GetScrollChild():GetChildren()}) do
        local data = r.data
        if data and r.value and r:IsShown() then
            if not r.menuHost and not snapshot and panel~=tracker then
                journalWheel(r)
                if r.iconButton then journalWheel(r.iconButton) end
            end
            r.menuHost=panel
            local press=not not (data.visit or data.player or data.participant or data.candidate or data.drop)
            bindButton(r,press,rowClick)
            local icon=r.iconButton
            if icon then
                if not icon.originalClick then
                    icon.journalRow=r
                    icon.originalClick=icon:GetScript("OnClick")
                    icon.normalEnter=icon:GetScript("OnEnter")
                end
                bindButton(icon,press,iconClick)
                icon:SetScript("OnEnter",data.drop and hoverItem or icon.normalEnter)
            end
            -- Compatibility for published SwicUI builds without textHeightIcon.
            if data.textHeightIcon and r.picture and not UI.textHeightIcon then
                local x = panel.theme.metrics.rowIcon-2
                r.pictureBorder:SetPoint("TOPLEFT",x,-6.5)
                r.pictureBorder:SetSize(28,28)
                r.picture:SetPoint("TOPLEFT",x+1,-7.5)
                r.picture:SetSize(26,26)
                r.iconButton:SetPoint("TOPLEFT",x,-6.5)
                r.iconButton:SetSize(28,28)
            end
            -- Roll buttons are transparent, not square item portraits.
            -- SwicUI restores the border on the next paint of a pooled row.
            if (data.participant or data.player) and r.pictureBorder then r.pictureBorder:Hide() end
            if r.picture and (data.player or r.playerArt) then
                local m=panel.theme.metrics
                local crop=data.player and 0 or m.imageCrop
                r.picture:SetTexCoord(crop,1-crop,crop,1-crop)
                r.playerArt=data.player
                if data.player then
                    r.picture:SetSize(18,18)
                    r.picture:SetPoint("TOPLEFT",m.rowIcon+(m.rowIconSize-18)/2,-(m.rowHeight-18)/2)
                end
            end
            if data.player and r.iconButton then
                if data.shared then
                    local m=panel.theme.metrics
                    r.iconButton:SetSize(34,34)
                    r.iconButton:SetPoint("TOPLEFT",m.rowIcon+(m.rowIconSize-34)/2,-(m.rowHeight-34)/2)
                end
            end
            if data.shared then
                if not r.wifi then
                    r.wifi=r.iconButton:CreateTexture(nil,"OVERLAY")
                    r.wifi:SetTexture("Interface\\AddOns\\NeedForGreed\\Shared")
                    r.wifi:SetSize(15,15)
                    r.wifi:SetPoint("CENTER",r.iconButton,"CENTER",9,-10)
                end
                r.wifi:SetVertexColor(unpack(c.gold))
                r.wifi:Show()
            elseif r.wifi then r.wifi:Hide() end
            showChoices(r,data.pending,panel.theme.metrics.padding)
            if data.score and data.score>0 then
                if not r.meter then r.meter = panel.ui.fill(r,46,39,1,2,c.mint) end
                r.meter:SetWidth(math.max(1,224*math.min(data.score,100)/100))
                r.meter:Show()
            elseif r.meter then r.meter:Hide() end
            -- Released SwicUI versions predate row badges. Use their icon
            -- button as the parent so non-item rows also hide the texture.
            if data.badgeTexture and not r.pictureBadge and not r.lootBadge then
                r.lootBadge = r.iconButton:CreateTexture(nil,"OVERLAY")
                r.lootBadge:SetSize(17,17)
                r.lootBadge:SetPoint("CENTER",r.iconButton,"CENTER",9,-10)
            end
            if r.lootBadge then
                if data.badgeTexture then r.lootBadge:SetTexture(data.badgeTexture) end
                r.lootBadge:SetShown(not not data.badgeTexture)
            end
            local red,green,blue
            if data.drop then
                if not r.normalEnter then
                    r.normalEnter = r:GetScript("OnEnter")
                    r:SetScript("OnEnter",rollTooltip)
                end
                red,green,blue = itemColor(data.drop.link)
            elseif data.winnerName and data.winnerName~=c.white then
                red,green,blue = unpack(data.winnerName)
            end
            if red then
                r.name:SetTextColor(red,green,blue)
                if light then
                    local face,size = r.name:GetFont()
                    r.name:SetFont(face,size,"OUTLINE")
                end
            end
            if data.personal or (light and data.winnerValue and data.color~=c.white) then
                local face,size,flags = r.value:GetFont()
                panel.styledValues[r.value] = {face,size,flags}
                if data.personal then
                    face = G.locale=="ruRU" and UI.media.."Inter.ttf" or bold
                    size = PixelUtil.GetNearestPixelSize(14,r:GetEffectiveScale(),1)
                end
                r.value:SetFont(face,size,light and "OUTLINE" or "")
            end
            if data.winnerValue then
                -- The list measured its default column before styling.
                local width = math.ceil(r.value:GetUnboundedStringWidth())+4
                if width>r.value:GetWidth() then
                    r.value:SetPoint("TOPLEFT",r:GetWidth()-panel.theme.metrics.padding-1-width,0)
                    r.value:SetWidth(width)
                end
            end
            warning(r,data)
            if identity and (hovered==r or hovered==icon) and hovered:IsVisible()
                and identity==(data.drop or data.player or data.visit and data.visit.id)
                and hovered:IsMouseOver() then
                hovered:GetScript("OnEnter")(hovered)
            end
        end
    end
end

-- Recycle the fourth, clipped row while the first three slide. The
-- tracker's clock never shares state with the archive or its scroll bar.
local function journalIcon(button)
    bookArt = button:CreateTexture(nil,"ARTWORK")
    bookArt:SetSize(22,22)
    bookArt:SetPoint("CENTER",button,"CENTER",0,0)
    bookArt:SetTexture("Interface\\AddOns\\NeedForGreed\\Journal")
end

local function trackerControls()
    local u, m = tracker.ui, tracker.theme.metrics
    local body = tracker.body
    local position, target, limit, total = 0, 0, 0, 0
    local function stop()
        body:SetScript("OnUpdate",nil)
        position, target = 0, 0
    end
    -- Older SwicUI releases have no dedicated action slot.
    -- Anchor a small pair of pages to the unused end of their count slot.
    local bar = tracker.bar
    local book = bar.journalButton
    if not book then
        book = u.button(bar,0,0,26,26,tracker.options.journalClick)
        book.tip = L("Open journal")
        book:SetFrameLevel(bar.progressButton:GetFrameLevel()+1)
        tracker.options.journalIcon(book)
        local function place()
            book:ClearAllPoints()
            if bar.side then book:SetPoint("BOTTOM",bar.progressButton,"TOP",0,2)
            elseif tracker.theme.housing then book:SetPoint("LEFT",bar.progressButton,"RIGHT",0,0)
            else book:SetPoint("LEFT",bar.progressButton,"LEFT",0,0) end
        end
        bar:HookScript("OnSizeChanged",place)
        place()
    end
    local function topDock()
        local prefs = NeedForGreedPrefs
        return (prefs.drawerDock or prefs.drawerAnchor or ""):match("^TOP")~=nil
    end
    local function base()
        return math.min(math.floor(position),math.max(0,total-3))
    end
    local function offset()
        local viewport = tracker.viewport
        local scroll = (position-base())*m.rowHeight
        if topDock() then
            scroll = math.max(0,viewport:GetScrollChild():GetHeight()-viewport:GetHeight()-scroll)
        end
        viewport:SetVerticalScroll(scroll)
        -- The fourth row is a scrolling buffer, not another visible row.
        local bottom = math.min(scroll+viewport:GetHeight(),viewport:GetScrollChild():GetHeight())
        for _,row in ipairs({viewport:GetScrollChild():GetChildren()}) do
            if row.separator and row:IsShown() then row.separator:SetShown(row.bottom<bottom-2) end
        end
    end
    -- The frame and scroll child already animate independently. Only the
    -- header ticks during a temporary opening, using an absolute deadline.
    local duration = 60
    local automatic, deadline, lastSecond, nextPaint
    local function countdown(left)
        if tracker.bar.SetMeter then
            tracker.bar:SetMeter(left/duration)
        elseif lastSecond~=math.ceil(left) then
            -- Older SwicUI builds couple the meter to the displayed count.
            lastSecond = math.ceil(left)
            tracker:SetProgress({total=duration,missing=duration-lastSecond,
                progressTip=L("Seconds until the drawer closes. Click for the full journal.")},true)
        end
    end
    function tracker:CancelCountdown()
        automatic = nil
        if not deadline then return end
        deadline, lastSecond = nil, nil
        self.bar:SetScript("OnUpdate",nil)
        self:UpdateCounter(false)
    end
    local function tick()
        local now = GetTime()
        if tracker:IsClosing() then
            tracker:CancelCountdown()
        elseif now>=deadline then
            tracker:CancelCountdown()
            tracker:Slide(tracker:GetHeight(),0)
        elseif now>=nextPaint then
            nextPaint = now+.05
            countdown(deadline-now)
        end
    end
    function tracker:RollChanged(event)
        if not self:IsShown() or self:IsClosing() then
            open(1)
            automatic = true
        elseif self.ClaimDrawer and self:ClaimDrawer() then
            automatic = true
        elseif not automatic then return end
        if event=="pending" then
            if deadline then
                self:CancelCountdown()
                self:UpdateCounter(true)
                automatic = true
            end
            return
        end
        local now = GetTime()
        deadline, nextPaint = now+duration, now+.05
        self.bar:SetScript("OnUpdate",tick)
        countdown(duration)
    end
    function tracker:UpdateCounter(expanded)
        if bookArt then bookArt:SetVertexColor(unpack(c.white)) end
        book.tip = L("Open journal")
        if deadline and not self.bar.SetMeter then return end
        local wins, attempts, place = G.dungeonNeeds(me)
        local visible = place and (attempts>0 or self.bar.SetMeter)
        local tip = visible and (place.."\n"..L("Your Need wins / decided Need rolls this run. Click for the full journal.")) or nil
        self:SetProgress({total=attempts,missing=attempts-wins,hideProgress=true,
            showEmpty=place~=nil,progressTip=tip},expanded)
        if not self.bar.SetMeter and self.bar.ratio>0 then
            -- On 1.9.x Place repaints the ratio without replacing the text.
            self.bar.ratio = 0
            self.bar:Place()
        end
        if deadline then countdown(math.max(0,deadline-GetTime())) end
    end
    function tracker:Refresh()
        local before = self:IsShown() and self:GetHeight()
        local transition = self:Restore()
        total = math.min(#db,10)
        local rows = {}
        local first, last, step = base()+1, math.min(total,base()+4), 1
        if topDock() then first,last,step = last,first,-1 end
        for i=first,last,step do
            rows[#rows+1] = itemRow(db[#db-i+1],i,true)
        end
        local start = self:Layout(1,true)
        self:LayoutSearch(start,false)
        local hovered,identity = undress(self)
        self:Render({{key="Recent",rows=rows}}, {start=start, compact=true, flat=true, wholeRows=true,
            empty=L("Your first group roll will appear here.")})
        dressRows(self,nil,hovered,identity)
        local extra = self.viewport:GetHeight()-3*m.rowHeight
        if extra>0 then
            self.viewport:SetHeight(3*m.rowHeight)
            self:SetHeight(self:GetHeight()-extra)
        end
        limit = math.max(0,total-self.viewport:GetHeight()/m.rowHeight)
        position, target = math.min(limit,position), math.min(limit,target)
        offset()
        local after = self:GetHeight()
        if transition then self:Reveal(transition)
        elseif before and before~=after then
            local chrome = after-self.viewport:GetHeight()
            self:Slide(before,after,before>chrome and before<after and {} or nil)
        end
    end
    function tracker.step(_,dt)
        local old = base()
        position = target+(position-target)*math.exp(-22*dt)
        if math.abs(target-position)<.003 then
            position = target
            body:SetScript("OnUpdate",nil)
        end
        if old~=base() then tracker:Refresh() else offset() end
    end
    tracker:SetScript("OnMouseWheel",function(_,delta)
        if topDock() then delta = -delta end
        if (target-position)*delta>0 then target = position end
        target = math.max(0,math.min(limit,target-delta*.6))
        if target~=position then body:SetScript("OnUpdate",tracker.step) end
    end)
    tracker:HookScript("OnHide",function()
        stop()
        tracker:CancelCountdown()
        tracker:UpdateCounter(false)
    end)
end

local function reset()
    panel:ResetScroll()
    search:ClearFocus()
    filter:ClearFocus()
end

local function setQuery(text)
    refreshing = true
    search.journalQuery=text
    if search:GetText()~=text then search:SetText(text) end
    panel:ResetSearch()
    refreshing = false
end

-- Keep the exact list context, including scroll offset, through nested
-- drop -> player -> drop navigation. The history is local to this window.
local function push()
    stack[#stack+1] = {view=view, visit=visit, page=page, selected=selected, person=person,
        query=search:GetText(), today=today, mine=mine, reverse=reverse,
        offset=panel.viewport:GetVerticalScroll()}
    reset()
end

local function goBack()
    local last = table.remove(stack)
    reset()
    visit = last.visit
    view, page, selected, person = last.view, last.page, last.selected, last.person
    today, mine, reverse = last.today, last.mine, last.reverse
    setQuery(last.query)
    draw(last.offset)
    if not UI.pageMotion then wheel(panel,-last.offset/panel.theme.metrics.rowHeight) end
end

selectView = function(key)
    reset()
    panel:CheckDependencies(key)
    visit = nil
    stack, view, page, selected, person, editing = {}, key, 1, nil, nil, false
    today, mine, reverse = false, false, false
    setQuery(search:GetText())
    draw()
end

local function favorite(name)
    local index = favoriteIndex(name)
    if index then table.remove(favorites,index)
    elseif #favorites<2 and name~=me then favorites[#favorites+1]=name end
    draw()
end

local function click(row)
    if row.visit then
        push()
        visit, page, today = row.visit, 1, false
        setQuery("")
        draw()
    elseif row.candidate then
        favorite(row.candidate)
    elseif row.drop then
        if not G.modifiedRoll(row) and not selected then
            push()
            selected = row.drop
            draw()
        end
    elseif row.player or row.participant then
        push()
        setQuery("")
        today = false
        person, selected, page, mine, reverse = row.player or row.participant, nil, 1, false, false
        draw()
    end
end

local function togglePicker()
    reset()
    editing, page = not editing, 1
    filter:SetText("")
    draw()
end

local function changePage(button)
    reset()
    if selected then
        selected = results[button.index]
        page = math.ceil(button.index/size)
        stack[#stack].page, stack[#stack].offset = page, ((button.index-1)%size)*panel.theme.metrics.rowHeight
    else
        page = page+button.delta
    end
    draw()
end

local function option(button)
    local key = button.key
    if key=="pin" then return favorite(person) end
    if key=="item" then
        push()
        local _, id = G.item(selected)
        setQuery("#"..id)
        visit = nil
        view, person, selected = "Ledger", nil, nil
        today, mine, reverse = false, false, false
    elseif key=="winner" then
        return click({participant=selected.winner})
    elseif key=="shared" then
        local enabled=NeedForGreedPrefs.enabled
        enabled.showShared=not enabled.showShared
    elseif key=="today" then today = not today
    elseif key=="mine" then mine = not mine
    elseif key=="reverse" then reverse = not reverse end
    reset()
    page = 1
    draw()
end

-- The search field (including its Shared switch), favorites and Back
-- share one clipped slot. Never leave hidden buttons over the new page.
local function finishToolbar()
    toolbar:SetScript("OnUpdate",nil)
    if toolbar.outgoing then
        toolbar.outgoing:Hide()
        for _,control in ipairs(toolbar.outgoing.controls) do control:EnableMouse(true) end
        toolbar.outgoing=nil
    end
    if toolbar.current then toolbar.current:SetPoint("TOPLEFT",0,0) end
end

local function slideToolbar(self,elapsed)
    self.age=math.min(1,self.age+elapsed/.2)
    local remaining=(1-self.age)^3
    local height=self.current==back and self:GetHeight() or -self:GetHeight()
    self.outgoing:SetPoint("TOPLEFT",0,height*(1-remaining))
    self.current:SetPoint("TOPLEFT",0,-height*remaining)
    if self.age==1 then finishToolbar() end
end

local function toolbarMotion()
    if UI.pageMotion then return panel.viewport:GetScript("OnUpdate") end
    -- Older SwicUI builds have no page animation to follow.
    if not (C_CVar and C_CVar.GetCVarBool) then return true end
    local ok,reduced=pcall(C_CVar.GetCVarBool,"reducedMotion")
    return not (ok and reduced)
end

local function showToolbar(target)
    if target==toolbar.current then return end
    finishToolbar()
    local previous=toolbar.current
    toolbar.current=target
    toolbar:SetShown(target~=nil)
    if target then target:Show() end
    if not previous then return end
    if target and (previous==back or target==back) and panel:IsVisible()
        and toolbarMotion() then
        toolbar.age,toolbar.outgoing=0,previous
        for _,control in ipairs(previous.controls) do control:EnableMouse(false) end
        slideToolbar(toolbar,0)
        toolbar:SetScript("OnUpdate",slideToolbar)
    else
        previous:Hide()
    end
end

local function controls()
    local u, m = panel.ui, panel.theme.metrics
    local body, W, top = panel.body, m.width, m.settingsHeader+m.progress
    wheel = panel:GetScript("OnMouseWheel")
    journalWheel(panel.viewport)
    measure = body:CreateFontString(nil,"OVERLAY","GameFontNormal")
    measure:Hide()
    toolbar = u.place(CreateFrame("Frame",nil,body),0,top,W,44)
    toolbar:SetClipsChildren(true)
    toolbar:Hide()
    bar = u.place(CreateFrame("Frame",nil,toolbar),0,0,W,44)
    search = u.input(bar,14,W-62,false)
    search:SetMaxLetters(128)
    shared=u.button(search,W-166,0,104,30,option)
    shared.key,shared.sharedToggle="shared",true
    u.fill(shared,0,4,1,22,c.edge)
    u.fill(shared,8,7,16,16,c.gold)
    u.fill(shared,9,8,14,14,c.night,"BORDER")
    shared.check=u.symbol(shared,"C",9,8,14,14,14,c.gold)
    shared.caption=u.label(shared,28,0,74,30,"input",c.white)
    prompt = u.label(search,9,0,W-102,30,"input",c.dim,"LEFT","Item, player, dungeon, date or #ID…")
    clear = u.button(bar,W-80,8,32,30,function()
        search:SetText("")
        search:SetFocus()
    end)
    u.symbol(clear,"X",6,5,20,20,"clear",c.dim)
    help = u.button(bar,W-44,8,30,30)
    u.symbol(help,"I",3,3,24,24,"status",c.gold)
    -- SetText and edit-box layout changes can notify on a later frame.
    -- Only a changed query should throw away the page and scroll offset.
    local function queryChanged(self)
        local query=self:GetText()
        if self.journalQuery==query then return end
        self.journalQuery=query
        if refreshing or not panel:IsShown() or not self:IsVisible() then return end
        page = 1
        panel:ResetScroll()
        draw()
    end
    search.journalQuery=""
    search:SetScript("OnTextChanged",queryChanged)
    search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    search:SetScript("OnEscapePressed",function(self) self:ClearFocus(); self:SetText("") end)
    manage = u.button(toolbar,0,0,W,44,togglePicker)
    manage.caption = u.label(manage,0,0,W,44,"tab",c.gold,"CENTER")
    picker = u.place(CreateFrame("Frame",nil,toolbar),0,0,W,44)
    filter = u.input(picker,14,W-96,false)
    filter:SetMaxLetters(64)
    hint = u.label(filter,9,0,W-114,30,"input",c.dim,"LEFT","Find player or realm…")
    filter.journalQuery=""
    filter:SetScript("OnTextChanged",queryChanged)
    filter:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    filter:SetScript("OnEscapePressed",togglePicker)
    local done = u.button(picker,W-78,8,68,30,togglePicker)
    picker.done = u.label(done,0,0,68,30,"tab",c.gold,"CENTER")
    back = u.button(toolbar,0,0,W,44,goBack)
    back.caption = u.label(back,16,0,W-32,44,"tab",c.gold)
    bar.controls, picker.controls = {search,shared,clear,help}, {filter,done}
    back.controls, manage.controls = {back}, {manage}
    for _,control in ipairs({bar,back,picker,manage}) do control:Hide() end
    footer = u.place(CreateFrame("Frame",nil,body),0,m.settingsHeight-m.footerHeight,W,m.footerHeight)
    u.fill(footer,0,0,W,1,c.edge)
    prevPage = u.button(footer,0,0,102,38,changePage)
    nextPage = u.button(footer,W-102,0,102,38,changePage)
    prevPage.delta, nextPage.delta = -1, 1
    prevPage.caption = u.label(prevPage,0,0,102,38,"tab",c.gold,"CENTER")
    nextPage.caption = u.label(nextPage,0,0,102,38,"tab",c.gold,"CENTER")
    count = u.label(footer,102,0,W-204,38,"footer",c.dim,"CENTER")

    sidebar = u.place(CreateFrame("Frame",nil,body),-m.sidebarWidth,top+7*m.navHeight+28,m.sidebarWidth-1,218)
    u.fill(sidebar,16,0,160,1,c.edge)
    sidebar.title = u.label(sidebar,16,8,160,24,"tab",c.gold)
    for i=1,3 do
        local y = 29+(i-1)*28
        u.fill(sidebar,16,y+22,160,3,c.edge)
        local b = u.button(sidebar,12,114+(i-1)*34,168,30,option)
        u.fill(b,0,0,168,30,c.field)
        b.caption = u.label(b,8,0,152,30,"tab",c.white,"CENTER")
        sidebar[i] = {key=u.label(sidebar,16,y,80,20,"footer",c.dim),
            value=u.label(sidebar,94,y,82,20,"footer",c.white,"RIGHT"),
            line=u.fill(sidebar,16,y+22,160,3,i==3 and c.gold or c.mint,"ARTWORK"),button=b}
    end
    panel:HookScript("OnHide",function()
        showToolbar(nil)
        reset()
        setQuery("")
        stack, results, selected, person, editing = {}, nil, nil, nil, false
    end)
end

local function action(i,key,text,on,tip)
    local b = sidebar[i].button
    b.key, b.tip = key, L(tip)
    b.caption:SetText(L(text))
    b.caption:SetTextColor(unpack(on and c.gold or c.white))
    b:Show()
end

local function meter(i,key,value,ratio)
    local line = sidebar[i]
    line.key:SetText(L(key))
    line.value:SetText(value)
    line.line:SetShown(ratio>0)
    line.line:SetWidth(math.max(1,160*ratio))
    line.button:Hide()
end

local function summary(lifetime)
    if selected then
        sidebar.title:SetText(L("Roll breakdown"))
        local totals, n = {Need=0,Greed=0,Pass=0}, 0
        for _,p in pairs(selected.players) do
            n = n+1
            if totals[p.choice] then totals[p.choice] = totals[p.choice]+1 end
        end
        for i,k in ipairs({"Need","Greed","Pass"}) do
            meter(i,k,totals[k].." / "..n,totals[k]/math.max(1,n))
        end
        action(1,"item","Item history",false,"See every drop with this item ID.")
        if selected.winner then action(2,"winner","Winner history",false,wonBy(selected)) end
        return
    end
    local s = G.lifetime(db,person or me,{})[1]
    sidebar.title:SetText(person and person~=me and fit(short(person),156,"tab") or L("Your lifetime"))
    for i,k in ipairs({"Need","Greed","both"}) do
        local v = s[k]
        meter(i,i==3 and "Combined" or k,G.rate(v),v.wins/math.max(1,v.n))
    end
    if lifetime or editing then return end
    if visit and not person then return end
    action(1,"today",today and "Today only" or "All dates",today,"Switch between today and all dates.")
    if person and person~=me then
        local pinned = favoriteIndex(person)
        action(2,"pin",pinned and "Remove favorite" or #favorites<2 and "Add favorite" or "Favorites full",
            pinned,#favorites>=2 and not pinned and "Free a slot in Lifetime." or "Manage this player in Lifetime.")
    elseif not person and view=="Ledger" then
        action(2,"mine",mine and "My rolls" or "All players",mine,
            "Switch between your character and everyone.")
    end
    if person or (view~="Players" and view~="Dungeons") then
        action(not person and view=="Wins" and 2 or 3,"reverse",reverse and "Oldest first" or "Newest first",reverse,"Reverse the order of drops.")
    end
end

draw = function(scroll)
    if refreshing then return end
    local settings = view=="General" or view=="Theme"
    local mode = person and "Ledger" or view
    local visits = mode=="Dungeons" and not visit
    local lifetime = mode=="Lifetime" and not editing and not selected
    local active = NeedForGreedVisits[G.currentVisit]
    if visits and active and not active.completed and not active.finalKill then
        local second = time()
        bar:SetScript("OnUpdate",function()
            if time()~=second then draw() end
        end)
    else
        bar:SetScript("OnUpdate",nil)
    end
    local query = editing and filter:GetText() or search:GetText()
    local rows, total, pages, index = {}, 0, 1
    local players=mode=="Players"
    if #stack==0 then
        local reserve=players and 104 or 0
        shared:SetShown(players)
        shared.check:SetShown(NeedForGreedPrefs.enabled.showShared)
        shared.caption:SetText(L("Shared"))
        shared.tip=L("Show reports from other players. Does not change sharing or alerts.")
        if search.reserve~=reserve then
            search.reserve=reserve
            search:SetTextInsets(9,32+reserve,0,0)
            clear:SetPoint("TOPLEFT",panel.theme.metrics.width-80-reserve,-8)
            prompt:SetWidth(panel.theme.metrics.width-102-reserve)
        end
        prompt:SetText(L(players and "Find player or realm…" or visits and "Dungeon, date or character…" or "Item, player, dungeon, date or #ID…"))
        help.title = L("Search the entire journal")
        help.tip = table.concat({L("Combine words: Iris need lost"),L("Item name or #ID, player, dungeon, boss, date"),
            L("Range: from:2026-12-01 to:2026-12-20"),L("Wins shows your character only. Players uses matching rolls.")},"\n")
        if visits then help.tip = L("Dungeon, date or character…").."\n"..L("Range: from:2026-12-01 to:2026-12-20") end
        prompt:SetShown(query=="")
        clear:SetShown(query~="")
    elseif toolbar.current==bar and query=="" and stack[1].query~="" then
        prompt:SetText(stack[1].query)
        prompt:Show()
    end
    hint:SetText(L("Find player or realm…"))
    picker.done:SetText(L("Done"))
    prevPage.caption:SetText(L("‹  Prev"))
    nextPage.caption:SetText(L("Next  ›"))
    local hovered,identity = undress(panel)
    panel:Restore()
    sidebar:SetShown(not settings)
    footer:SetShown(not settings)
    if settings then
        showToolbar(nil)
        panel:ShowSection(view,L("Settings"))
        dressRows(panel)
        return
    end
    if lifetime then
        total = 1+#favorites
    else
        results = visits and G.visits(db,query,today and date("%Y-%m-%d",time()))
            or mode=="Dungeons" and G.visitDrops(db,visit.id,visit.player)
            or editing and G.candidates(db,me,favorites,query)
            or G.query(db,mode,query,person or (mode=="Wins" or mine) and me,today and date("%Y-%m-%d",time()),reverse,
                players and NeedForGreedPrefs.enabled.showShared and NeedForGreedPeers)
        total = #results
        pages = math.max(1,math.ceil(total/size))
        page = math.max(1,math.min(pages,page))
        if selected then
            rows = rolls(selected)
            for i,d in ipairs(results) do if d==selected then index=i; break end end
        else
            for i=(page-1)*size+1,math.min(total,page*size) do
                if visits then rows[#rows+1] = visitRow(results[i],i)
                elseif editing then rows[#rows+1] = favoriteRow(results[i])
                elseif mode=="Players" then rows[#rows+1] = stats(results[i])
                else rows[#rows+1] = itemRow(results[i],i) end
            end
        end
    end
    local subtitle = lifetime and L("Lifetime wins and losses") or editing and (L("Favorites").."  ·  "..#favorites.."/2")
        or selected and L("%d participants",#rows-1) or person and short(person)
        or visits and L("Dungeon visits") or visit and (visit.player and short(visit.player).."  ·  "..visit.place or visit.place)
        or #stack>0 and L("Item history  ·  %s",query)
        or view=="Players" and L("Win rates by player") or view=="Wins" and L("Your wins") or L("Group loot journal")
    local top = panel:ShowSection(view,fit(subtitle,420,"subtitle"))
    summary(lifetime)
    manage.caption:SetText(L("Edit favorites").."  ·  "..#favorites.."/2")
    hint:SetShown(query=="")
    local last = stack[#stack]
    if last then
        local label = last.selected and L("rolls") or last.person and short(last.person) or last.visit and last.visit.place or L(last.view)
        back.caption:SetText(fit(L("‹  Back to %s",label),410,"tab"))
    end
    local noun = (mode=="Players" or editing) and "player" or mode=="Wins" and "win" or "drop"
    local caption = L("%d "..noun..(total==1 and "" or "s"),total)
    if visits then caption = L("Dungeon visits").."  ·  "..total end
    if selected then
        caption = index and L("Drop %d of %d",index,total) or L("Roll details")
    elseif lifetime then caption = L("All recorded rolls")
    elseif pages>1 then caption = caption.."  ·  "..L("Page %d / %d",page,pages) end
    count:SetText(fit(caption,count:GetWidth(),"footer"))
    prevPage.index, nextPage.index = (index or 1)-1, (index or total)+1
    prevPage:SetShown(selected and prevPage.index>0 or not selected and page>1)
    nextPage:SetShown(selected and nextPage.index<=total or not selected and page<pages)
    local empty = (query~="" or today or mine) and L("Nothing matches this search.") or mode=="Wins" and L("No confirmed wins yet.")
        or L("Your first group roll will appear here.")
    if mode=="Dungeons" and query=="" and not today then empty = visits and L("No dungeon visits yet.") or L("No drops this visit.") end
    if person and query=="" and not today then empty=L("No local rolls recorded.") end
    if editing then empty = query=="" and L("No other players recorded yet.") or L("No matching players.") end
    local groups = lifetime and lifetimeGroups() or {{key=mode,rows=rows}}
    panel:Render(groups,{start=top+44,flat=not lifetime,empty=empty,depth=#stack,scroll=scroll})
    showToolbar(#stack>0 and back or lifetime and manage or editing and picker or bar)
    dressRows(panel,nil,hovered,identity)
end

local queued
function G.refreshSharing()
    if panel and panel:IsShown() and (view=="General" or view=="Players" and not person) then draw() end
end

function G.changed(event)
    G.needRuns,G.verdicts=nil,nil
    G.invalidateSharing()
    if event then tracker:RollChanged(event) end
    if queued then return end
    queued = true
    C_Timer.After(.15,function()
        queued = nil
        local expanded = tracker:IsShown() and not tracker:IsClosing()
        tracker:UpdateCounter(expanded)
        if expanded then tracker:Refresh() end
        if panel:IsShown() and view~="General" and view~="Theme" then draw() end
    end)
end

open = function(index,peeking)
    if index==2 or type(index)=="string" then
        selectView(index==2 and "General" or index)
        panel:Show()
        if panel.Raise then panel:Raise() end
        return
    end
    if not peeking and tracker.ClaimDrawer and tracker:ClaimDrawer() then return end
    tracker:CancelCountdown()
    if tracker:IsShown() and not tracker:IsClosing() then
        tracker:Slide(tracker:GetHeight(),0)
    else
        local closed = not tracker:IsShown()
        tracker:UpdateCounter(true)
        tracker:Refresh()
        tracker:Show()
        if closed then tracker:Slide(0,tracker:GetHeight()) end
    end
end

function G.openRun(id,name)
    open("Dungeons")
    click({visit={id=id,player=name,place=NeedForGreedVisits[id].place}})
end

local function inspect(row)
    if G.modifiedRoll(row) then return end
    setQuery("")
    open("Ledger")
    click(row)
end

function G.login(history,home)
    db, realm = history,home
    G.history=history
    NeedForGreedPrefs = NeedForGreedPrefs or {classTheme=true}
    local prefs = NeedForGreedPrefs
    me = UnitName("player").."-"..realm
    prefs.favorites = prefs.favorites or {}
    favorites = prefs.favorites
    prefs.enabled = prefs.enabled or {}
    -- Old versions forced false; the tracker now always uses SwicUI's bar.
    prefs.enabled.drawer = true
    if prefs.enabled.needWarnings==nil then prefs.enabled.needWarnings=true end
    if prefs.enabled.frequentNeeds==nil then prefs.enabled.frequentNeeds=false end
    if prefs.enabled.showShared==nil then prefs.enabled.showShared=true end
    if prefs.enabled.groupAlerts==nil then prefs.enabled.groupAlerts=true end
    if prefs.enabled.minimap == nil then prefs.enabled.minimap = true end
    local _, class = UnitClass("player")
    if prefs.classTheme and UI.hasTheme(class) then
        prefs.theme = prefs.theme and prefs.theme:match(":art$") and UI.variants[class].id or class
    end
    G.setLanguage(prefs.language)
    if prefs.enabled.shareParty==nil then prefs.enabled.shareParty=true end
    if prefs.enabled.shareGuild==nil then prefs.enabled.shareGuild=true end
    NeedForGreedMarks=NeedForGreedMarks or {}
    NeedForGreedPeers=NeedForGreedPeers or {}
    G.purgeFlags()
    G.startAlerts()
    G.startApologies()
    G.startSharing(me)
    local function journal() open("Ledger") end
    local opts = {id="NeedForGreed", translate=L, title="Need for Greed", brand="Need for Greed", tabs={"Ledger","Settings"},
        standalone=true, sideDrawers=true, hoverExpand=true, logo=logo, icon=icon, open=open, select=open,
        drawerBackground=UI.media.."Skies\\citadel",
        redraw=function()
            if bookArt then bookArt:SetVertexColor(unpack(c.white)) end
            if tracker.bar.expanded then tracker:Refresh() else tracker:Hide() end
        end,
        journalClick=journal, journalIcon=journalIcon, progressClick=journal, click=inspect, iconClick=showItem,
        minimapTip="Left-click: toggle tracker. Right-click: settings."}
    tracker = UI.new(opts,prefs)
    panel = G.settings(prefs,tracker,opts,class,{redraw=draw,click=click,select=selectView})
    panel.paintSnapshot=dressRows
    tracker.styledValues, panel.styledValues = {}, {}
    c = tracker.theme.colors
    controls()
    trackerControls()
    tracker:UpdateCounter(false)
    SLASH_NEEDFORGREED1 = "/needforgreed"
    local used
    for key,value in pairs(_G) do
        if type(key)=="string" and key:match("^SLASH_") and type(value)=="string"
            and value:lower()=="/nfg" then used = true; break end
    end
    if not used then SLASH_NEEDFORGREED2 = "/nfg" end
    SlashCmdList.NEEDFORGREED = function(text)
        local cmd = (text or ""):lower():match("^%s*(.-)%s*$")
        if cmd=="bis" then return G.bisReport() end
        open(({settings=2, players="Players", lifetime="Lifetime", dungeons="Dungeons", wins="Wins", ledger="Ledger", journal="Ledger"})[cmd])
    end
end
