local _, G = ...
local UI = SwicUI
local icon = "Interface\\AddOns\\NeedForGreed\\Dice"
local views, size = {"Ledger","Wins","Players","Lifetime"}, 30
local visible, recent = 3, 10
local db, realm, panel, settings, c
local view, page, selected, person, returnPage = "Ledger", 1
local nav, search, prompt, clear, back, nextPage, prevPage, count, measure
local me, favorites, editing
local winGold = {1,.82,0}
local bold = UI.media.."Faces\\caudex.ttf"
local journalBar, manage, picker, filter, hint
local draw, results
local position, target, limit, totalItems = 0, 0, 0, 0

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
local function fit(text,width,font,suffix)
    local theme = panel.theme
    suffix = suffix or ""
    local units = PixelUtil.GetNearestPixelSize(theme.sizes[font],measure:GetEffectiveScale(),1)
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
    return (p.choice or "Unknown")..(p.roll and "  "..p.roll or "")
end

local function info(d)
    local title, id = G.item(d)
    return title.."  #"..id.."\n"..date("%Y-%m-%d  %H:%M:%S",d.at).."\n"..d.place..
        (d.boss and d.boss ~= d.place and "\n"..d.boss or "")
end

local function winnerColor(d)
    if d.winner==me then return winGold end
    local token = d.players[d.winner].class or G.classOf(d.winner)
    local color = RAID_CLASS_COLORS[token]
    return color and {color.r,color.g,color.b} or c.white
end

local function wonBy(d)
    return d.winner==me and "You won" or "Won by "..d.winner
end

local function itemRow(d,index)
    local label, id = G.item(d)
    local winner = d.winner
    local summary = d.allPassed and "All passed" or "Unresolved"
    local color, personal = c.dim, winner==me
    if winner then
        summary = personal and "Won" or short(winner)
        color = winnerColor(d)
    end
    local tip = info(d)
    if winner then tip = tip.."\n"..wonBy(d).."  ·  "..choice(d.players[winner]) end
    local line = date("%Y-%m-%d",d.at).."  ·  "..d.place
    if view == "Wins" and winner then
        line = choice(d.players[winner]).."  ·  "..line
    end
    if person then
        summary = G.outcome(d,person)
        if summary == "Lost" then
            summary = personal and "You" or short(winner)
            personal = false
        elseif summary ~= "Won" then
            personal, color = false, c.dim
        end
        line = choice(d.players[person]).."  ·  "..line
    end
    if selected then line = date("%Y-%m-%d  %H:%M",d.at).."  ·  "..d.place end
    -- Standalone SwicUI rows let short readouts return space to the label.
    local m = panel.theme.metrics
    local value = fit(summary,m.valueWidth-5,"value")
    local reserved = math.max(46,math.ceil(measure:GetUnboundedStringWidth())+4)
    local room = m.width-m.padding-m.rowText-reserved-12
    return {key="drop"..index, drop=d, label=label, name=fit(label,room,"name"),
        detail=fit(line,room,"detail"), value=value,
        color=color, personal=personal, iconTip=label,
        texture=C_Item.GetItemIconByID(tonumber(id)) or icon, icon="I",
        tip=tip.."\n"..(selected and "Shift-click to link item" or "Click for all rolls  ·  Shift-click to link")}
end

local function rolls(d)
    local rows = {itemRow(d,0)}
    local color = d.winner and winnerColor(d)
    for i,name in ipairs(G.order(d)) do
        local p = d.players[name]
        local outcome = G.outcome(d,name)
        local won, pass = outcome == "Won", outcome == "Passed"
        local value, result = outcome, outcome
        if outcome == "Lost" then
            value = fit(d.winner==me and "You" or short(d.winner),panel.theme.metrics.valueWidth-5,"value")
            result = wonBy(d)
        end
        local title = name==me and "You" or short(name)
        rows[#rows+1] = {key="roll"..i, label=name==me and "You" or name, name=fit(title,200,"name"),
            personal=won and name==me, winnerName=won and color,
            detail=choice(p), value=value, muted=pass, icon=won and "C" or pass and "" or "I",
            color=(won or outcome=="Lost") and color or pass and c.dim or c.gold, tip=choice(p).."  ·  "..result.."\n"..info(d)}
    end
    return rows
end

local function breakdown(label,s)
    return ("%s    %d / %d    %s"):format(label,s.wins,s.n,G.rate(s))
end

local function stats(s)
    local tip = table.concat({breakdown("Need",s.Need),breakdown("Greed",s.Greed),
        breakdown("Combined",s.both),"Passes    "..s.passes,"Only decided Need and Greed count.",
        "Click for this player's ledger."},"\n")
    return {key=s.name, player=s.name, label=s.name, name=fit(short(s.name),200,"name"),
        detail="Need  "..G.rate(s.Need).."    Greed  "..G.rate(s.Greed),
        value="Both  "..G.rate(s.both), icon="I", color=s.both.wins>0 and c.mint or c.dim, tip=tip}
end

local function lifetimeGroups()
    local groups = {}
    for i,s in ipairs(G.lifetime(db,me,favorites)) do
        local combined = ("  ·  Both  %dW / %dL  ·  %s"):format(
            s.both.wins,s.both.n-s.both.wins,G.rate(s.both))
        local name = short(s.name)..(i==1 and " (You)" or "")
        local title = fit(name,325,"group",combined)
        local rows = {}
        for j,key in ipairs({"Need","Greed"}) do
            local counter = s[key]
            local wins, losses = counter.wins, counter.n-counter.wins
            local detail = wins..(wins==1 and " win" or " wins").."  ·  "..
                losses..(losses==1 and " loss" or " losses")
            rows[j] = {key=s.name..":"..key, label=key, detail=detail, value=G.rate(counter),
                icon="I", color=counter.n==0 and c.dim or c.mint,
                tip=s.name.."\n"..breakdown(key,counter).."\nPasses and unresolved rolls excluded."}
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
        value=pinned and "Remove" or full and "Full" or "Add", muted=full,
        icon=pinned and "C" or "I", color=pinned and c.mint or full and c.dim or c.gold,
        tip=full and "Remove a favorite to free a slot." or pinned and "Remove from Lifetime." or "Add to Lifetime."}
end

local function stopWheel(keep)
    panel.body:SetScript("OnUpdate",nil)
    if not keep then position = 0 end
    target = position
end

local function reset(keep)
    stopWheel(keep)
    panel:ResetScroll()
    search:ClearFocus()
    filter:ClearFocus()
end

local function selectView(key)
    reset()
    view, selected, person, page, editing = key, nil, nil, 1, false
    draw()
end

local function click(row)
    if row.candidate then
        local index = favoriteIndex(row.candidate)
        if index then table.remove(favorites,index)
        elseif #favorites < 2 then favorites[#favorites+1] = row.candidate end
        draw()
    elseif row.drop then
        if IsModifiedClick("CHATLINK") then
            HandleModifiedItemClick(row.drop.link)
        elseif not selected then
            reset(true)
            selected = row.drop
            draw()
        end
    elseif row.player then
        reset()
        person, returnPage, page = row.player, page, 1
        draw()
    end
end

local function goBack()
    reset(selected)
    if selected then selected = nil
    elseif person then person, page = nil, returnPage end
    draw()
end

local function items()
    return not selected and (person or view=="Ledger" or view=="Wins")
end

-- Recycle one clipped row as we cross each edge. Keep the final three
-- rows bound even on a short screen so resizing cannot strand the last.
local function base()
    return math.min(math.floor(position),math.max(0,totalItems-visible))
end

local function offset()
    panel.viewport:SetVerticalScroll((position-base())*panel.theme.metrics.rowHeight)
    if limit>0 then
        local span = math.ceil(totalItems-limit)
        local first = math.min(totalItems-span,math.floor(position+.5))+1
        count:SetText(first.."–"..(first+span-1).." of "..totalItems)
        prevPage:SetShown(position>0)
        nextPage:SetShown(position<limit)
    end
end

local function changePage(button)
    reset(true)
    if items() then
        position = math.max(0,math.min(limit,position+button.delta*visible))
        target = position
    else
        page = page+button.delta
    end
    draw()
end

local function controls(top)
    local u, m = panel.ui, panel.theme.metrics
    local body, W = panel.body, m.width
    local scroll = panel:GetScript("OnMouseWheel")
    -- Fractional deltas, frame-rate-independent easing and immediate
    -- reversal. The body clock leaves SwicUI's window slide independent.
    local function step(_,dt)
        local old = base()
        position = target+(position-target)*math.exp(-22*dt)
        if math.abs(target-position)<.003 then
            position = target
            body:SetScript("OnUpdate",nil)
        end
        if old~=base() then draw(true) else offset() end
    end
    panel:SetScript("OnMouseWheel",function(self,delta)
        if not items() then return scroll(self,delta) end
        if (target-position)*delta>0 then target = position end
        target = math.max(0,math.min(limit,target-delta*.6))
        if position~=target then body:SetScript("OnUpdate",step) end
    end)
    measure = body:CreateFontString(nil,"OVERLAY","GameFontNormal")
    measure:Hide()
    nav = u.place(CreateFrame("Frame",nil,body),0,top,W,80)
    local width = W/#views
    for i,key in ipairs(views) do
        local b = u.button(nav,(i-1)*width,0,width,32,function() selectView(key) end)
        b.textLabel = u.label(b,0,0,width,32,"tab",c.dim,"CENTER",key)
        b.line = u.fill(b,16,30,width-32,2,c.gold)
        nav[key] = b
    end
    local bar = u.place(CreateFrame("Frame",nil,nav),0,32,W,46)
    journalBar = bar
    search = u.input(bar,14,W-62,false)
    search:SetMaxLetters(128)
    search:SetTextInsets(9,32,0,0)
    prompt = u.label(search,9,0,W-102,30,"input",c.dim,"LEFT","Item, player, dungeon, YYYY-MM-DD…")
    clear = u.button(bar,W-80,8,32,30,function()
        search:SetText("")
        search:SetFocus()
    end)
    u.symbol(clear,"X",6,5,20,20,"clear",c.dim)
    local help = u.button(bar,W-44,8,30,30)
    u.symbol(help,"I",3,3,24,24,"status",c.gold)
    help.title = "Search this journal"
    help.tip = "Scroll the latest 10. Search all recorded rolls.\nCombine words: Iris need lost\nItem name or #ID, player, dungeon, boss, date\nRange: from:2026-12-01 to:2026-12-20\nWins searches winners. Players shows rates for matching rolls."
    search:SetScript("OnTextChanged",function()
        stopWheel()
        page = 1
        panel:ResetScroll()
        if panel:IsShown() then draw() end
    end)
    search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    search:SetScript("OnEscapePressed",function(self) self:ClearFocus(); self:SetText("") end)
    local function togglePicker()
        reset()
        editing, page = not editing, 1
        filter:SetText("")
        draw()
    end
    manage = u.button(nav,0,32,W,46,togglePicker)
    manage.caption = u.label(manage,0,0,W,46,"tab",c.gold,"CENTER")
    picker = u.place(CreateFrame("Frame",nil,nav),0,32,W,46)
    filter = u.input(picker,14,W-96,false)
    filter:SetMaxLetters(64)
    hint = u.label(filter,9,0,W-114,30,"input",c.dim,"LEFT","Find player or realm…")
    filter:SetScript("OnTextChanged",function()
        if not editing then return end
        page = 1
        panel:ResetScroll()
        draw()
    end)
    filter:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    filter:SetScript("OnEscapePressed",togglePicker)
    local done = u.button(picker,W-78,8,68,30,togglePicker)
    u.label(done,0,0,68,30,"tab",c.gold,"CENTER","Done")
    panel:HookScript("OnHide",function()
        stopWheel()
        filter:ClearFocus()
        search:ClearFocus()
        search:SetText("")
    end)
    back = u.button(body,0,top,W,36,goBack)
    back.caption = u.label(back,16,0,W-32,36,"tab",c.gold)
    prevPage = u.button(panel.foot,0,0,102,38,changePage)
    nextPage = u.button(panel.foot,W-102,0,102,38,changePage)
    prevPage.delta, nextPage.delta = -1, 1
    u.label(prevPage,0,0,102,38,"tab",c.gold,"CENTER","‹  Prev")
    u.label(nextPage,0,0,102,38,"tab",c.gold,"CENTER","Next  ›")
    count = u.label(panel.foot,102,0,W-204,38,"footer",c.dim,"CENTER")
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

-- Only customize this window's pooled SwicUI rows. Restore the regular
-- face before the next layout measures a different winner in that slot.
local highlighted = {}
local function dressRows()
    for _,r in ipairs({panel.viewport:GetScrollChild():GetChildren()}) do
        local data = r.data
        if data and r.value and r:IsShown() then
            if data.drop then r.iconButton:SetScript("OnEnter",hoverItem) end
            if data.winnerName then r.name:SetTextColor(unpack(data.winnerName)) end
            if data.personal then
                highlighted[r.value] = {r.value:GetFont()}
                local size = PixelUtil.GetNearestPixelSize(14,r:GetEffectiveScale(),1)
                r.value:SetFont(bold,size,"")
            end
        end
    end
end

draw = function(reuse)
    local mode = person and "Ledger" or view
    local lifetime = mode == "Lifetime" and not editing
    local query = editing and filter:GetText() or search:GetText()
    local rows, total, pages = {}, 0, 1
    local before = panel:IsShown() and panel:GetHeight()
    if lifetime then
        total = 1+#favorites
    elseif selected then
        rows = rolls(selected)
        total = #rows-1
    else
        local result = reuse==true and results or editing and G.candidates(db,me,favorites,query)
            or G.query(db,mode,query,person)
        total = #result
        local first, last
        if items() then
            if query=="" then total = math.min(total,recent) end
            results, totalItems = result, total
            first = base()+1
            last = math.min(total,first+visible)
        else
            pages = math.max(1,math.ceil(total/size))
            page = math.max(1,math.min(pages,page))
            first, last = (page-1)*size+1, math.min(total,page*size)
        end
        for i=first,last do
            if editing then rows[#rows+1] = favoriteRow(result[i])
            elseif mode == "Players" then rows[#rows+1] = stats(result[i])
            else rows[#rows+1] = itemRow(result[i],i) end
        end
    end
    panel:Restore()
    local subtitle = lifetime and "Lifetime wins and losses" or editing and ("Favorites  ·  "..#favorites.."/2")
        or selected and (total.." participants") or person and short(person)
        or view=="Players" and "Win rates by player" or view=="Wins" and "Winner journal" or "Group loot journal"
    local top = panel:Layout(1,false,fit(subtitle,195,"subtitle"))
    panel:LayoutSearch(top,false)
    nav:SetShown(not selected and not person)
    for _,key in ipairs(views) do
        nav[key].line:SetShown(view == key)
        nav[key].textLabel:SetTextColor(unpack(view == key and c.gold or c.dim))
    end
    journalBar:SetShown(mode~="Lifetime")
    manage:SetShown(lifetime)
    manage.caption:SetText("Edit favorites  ·  "..#favorites.."/2")
    picker:SetShown(editing)
    hint:SetShown(query=="")
    prompt:SetShown(query=="")
    clear:SetShown(query~="")
    back:SetShown(not not (selected or person))
    back.caption:SetText("‹  Back to "..(selected and person and short(person) or view))
    local noun = (mode=="Players" or editing) and "player" or mode=="Wins" and "win" or "drop"
    count:SetText(pages>1 and ("Page "..page.." / "..pages) or
        (total.." "..noun..(total==1 and "" or "s")))
    prevPage:SetShown(page>1)
    nextPage:SetShown(page<pages)
    panel.foot:SetShown(not selected and not lifetime)
    local empty = query ~= "" and "Nothing matches this search." or mode=="Wins" and "No confirmed wins yet."
        or "Your first group roll will appear here."
    if editing then empty = query=="" and "No other players recorded yet." or "No matching players." end
    local groups = lifetime and lifetimeGroups() or {{key=mode,rows=rows}}
    for label,font in pairs(highlighted) do
        if label:GetFont()==bold then label:SetFont(unpack(font)) end
        highlighted[label] = nil
    end
    panel:Render(groups, {start=top+(nav:IsShown() and 80 or 36),
        compact=lifetime or not not selected, flat=not lifetime, wholeRows=true, empty=empty})
    if items() or selected then dressRows() end
    if items() then
        local height = visible*panel.theme.metrics.rowHeight
        local extra = panel.viewport:GetHeight()-height
        if extra>0 then
            panel.viewport:SetHeight(height)
            panel:SetHeight(panel:GetHeight()-extra)
        end
        limit = math.max(0,total-panel.viewport:GetHeight()/panel.theme.metrics.rowHeight)
        position, target = math.min(limit,position), math.min(limit,target)
        offset()
    end
    local after = panel:GetHeight()
    if before and before~=after then
        -- Slide from the actual on-screen height even during rapid edits.
        -- Let the viewport follow the footer when there is room for it.
        local chrome = after-panel.viewport:GetHeight()
        panel:Slide(before,after,before>chrome and before<after and {} or nil)
    end
end

local queued
function G.changed()
    if queued or not panel:IsShown() then return end
    queued = true
    C_Timer.After(.15,function()
        queued = nil
        if panel:IsShown() then draw() end
    end)
end

local function open(index)
    if index == 2 then settings()
    elseif not index and panel:IsShown() then panel:Hide()
    else
        selectView(type(index)=="string" and index or "Ledger")
        panel:Show()
    end
end

function G.login(history,home)
    db, realm = history,home
    NeedForGreedPrefs = NeedForGreedPrefs or {classTheme=true}
    local prefs = NeedForGreedPrefs
    me = UnitName("player").."-"..realm
    prefs.favorites = prefs.favorites or {}
    favorites = prefs.favorites
    prefs.enabled = prefs.enabled or {}
    prefs.enabled.drawer = false
    if prefs.enabled.minimap == nil then prefs.enabled.minimap = true end
    local _, class = UnitClass("player")
    if prefs.classTheme and UI.hasTheme(class) then
        prefs.theme = prefs.theme and prefs.theme:match(":art$") and UI.variants[class].id or class
    end
    local opts = {id="NeedForGreed", title="Need for Greed", tabs={"Ledger","Settings"},
        standalone=true, logo=logo, icon=icon, open=open, select=open, redraw=draw, click=click, iconClick=showItem,
        minimapTip="Left-click: journal. Right-click: settings."}
    panel = UI.new(opts,prefs)
    c = panel.theme.colors
    controls(panel:Layout(1,false))
    settings = G.settings(prefs,panel,opts,class)
    -- SwicUI registers floating windows by default. Opt out only our two
    -- frames; Escape still belongs to focused edit boxes and the game.
    for i=#UISpecialFrames,1,-1 do
        local key = UISpecialFrames[i]
        if key=="NeedForGreedPanel" or key=="NeedForGreedSettingsPanel" then
            table.remove(UISpecialFrames,i)
        end
    end
    SLASH_NEEDFORGREED1 = "/needforgreed"
    local used
    for key,value in pairs(_G) do
        if type(key)=="string" and key:match("^SLASH_") and type(value)=="string"
            and value:lower()=="/nfg" then used = true; break end
    end
    if not used then SLASH_NEEDFORGREED2 = "/nfg" end
    SlashCmdList.NEEDFORGREED = function(text)
        local cmd = (text or ""):lower():match("^%s*(.-)%s*$")
        open(({settings=2, players="Players", lifetime="Lifetime", wins="Wins", ledger="Ledger"})[cmd])
    end
end
