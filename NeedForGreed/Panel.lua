local _, G = ...
local UI = SwicUI
local icon = "Interface\\AddOns\\NeedForGreed\\Dice"
local views, size = {"Ledger","Wins","Players"}, 30
local db, realm, panel, settings, c
local view, page, selected, person, returnPage = "Ledger", 1
local nav, search, prompt, clear, back, nextPage, prevPage, count, measure
local draw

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
local function fit(text,width,font)
    measure:SetFont(panel.theme.fonts.body,panel.theme.sizes[font],"")
    measure:SetText(text)
    if measure:GetUnboundedStringWidth() <= width then return text end
    repeat
        text = text:gsub("[^\128-\191][\128-\191]*$","")
        measure:SetText(text.."…")
    until text == "" or measure:GetUnboundedStringWidth() <= width
    return text.."…"
end

local function choice(p)
    return (p.choice or "Unknown")..(p.roll and "  "..p.roll or "")
end

local function info(d)
    local title, id = G.item(d)
    return title.."  #"..id.."\n"..date("%Y-%m-%d  %H:%M:%S",d.at).."\n"..d.place..
        (d.boss and d.boss ~= d.place and "\n"..d.boss or "")
end

local function itemRow(d,index)
    local label, id = G.item(d)
    local winner = d.winner
    local summary = d.allPassed and "All passed" or "Unresolved"
    if winner then summary = short(winner) end
    local tip = info(d)
    if winner then tip = tip.."\nWon by "..winner.."  ·  "..choice(d.players[winner]) end
    local line = date("%Y-%m-%d",d.at).."  ·  "..d.place
    if view == "Wins" and winner then
        line = choice(d.players[winner]).."  ·  "..line
    end
    if person then
        summary = G.outcome(d,person)
        if summary == "Lost" then summary = short(winner) end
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
        color=(person and person == winner or not person and winner) and c.mint or c.dim,
        texture=C_Item.GetItemIconByID(tonumber(id)) or icon, icon="I",
        tip=tip.."\n"..(selected and "Shift-click to link item" or "Click for all rolls  ·  Shift-click to link")}
end

local function rolls(d)
    local rows = {itemRow(d,0)}
    for i,name in ipairs(G.order(d)) do
        local p = d.players[name]
        local outcome = G.outcome(d,name)
        local won, pass = outcome == "Won", outcome == "Passed"
        local value, result = outcome, outcome
        if outcome == "Lost" then
            value = fit(short(d.winner),panel.theme.metrics.valueWidth-5,"value")
            result = "Won by "..d.winner
        end
        rows[#rows+1] = {key="roll"..i, label=name, name=fit(short(name),200,"name"),
            detail=choice(p), value=value, muted=pass, icon=won and "C" or pass and "" or "I",
            color=won and c.mint or pass and c.dim or c.gold, tip=choice(p).."  ·  "..result.."\n"..info(d)}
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

local function reset()
    panel:ResetScroll()
    search:ClearFocus()
end

local function selectView(key)
    reset()
    view, selected, person, page = key, nil, nil, 1
    draw()
end

local function click(row)
    if row.drop then
        if IsModifiedClick("CHATLINK") then
            HandleModifiedItemClick(row.drop.link)
        elseif not selected then
            reset()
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
    reset()
    if selected then selected = nil
    elseif person then person, page = nil, returnPage end
    draw()
end

local function changePage(button)
    reset()
    page = page+button.delta
    draw()
end

local function controls(top)
    local u, m = panel.ui, panel.theme.metrics
    local body, W = panel.body, m.width
    measure = body:CreateFontString(nil,"OVERLAY","GameFontNormal")
    measure:Hide()
    nav = u.place(CreateFrame("Frame",nil,body),0,top,W,80)
    for i,key in ipairs(views) do
        local b = u.button(nav,(i-1)*W/3,0,W/3,32,function() selectView(key) end)
        b.textLabel = u.label(b,0,0,W/3,32,"tab",c.dim,"CENTER",key)
        b.line = u.fill(b,16,30,W/3-32,2,c.gold)
        nav[key] = b
    end
    local bar = u.place(CreateFrame("Frame",nil,nav),0,32,W,46)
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
    help.tip = "Combine words: Iris need lost\nItem name or #ID, player, dungeon, boss, date\nRange: from:2026-12-01 to:2026-12-20\nWins searches winners. Players shows rates for matching rolls."
    search:SetScript("OnTextChanged",function()
        page = 1
        panel:ResetScroll()
        if panel:IsShown() then draw() end
    end)
    search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    search:SetScript("OnEscapePressed",function(self) self:ClearFocus(); self:SetText("") end)
    panel:HookScript("OnHide",function()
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

draw = function()
    local mode = person and "Ledger" or view
    local query = search:GetText()
    local rows, total, pages = {}, 0, 1
    if selected then
        rows = rolls(selected)
        total = #rows-1
    else
        local result = G.query(db,mode,query,person)
        total = #result
        pages = math.max(1,math.ceil(total/size))
        page = math.max(1,math.min(pages,page))
        for i=(page-1)*size+1,math.min(total,page*size) do
            rows[#rows+1] = mode == "Players" and stats(result[i]) or itemRow(result[i],i)
        end
    end
    panel:Restore()
    local subtitle = selected and (total.." participants") or person and short(person)
        or view=="Players" and "Win rates by player" or view=="Wins" and "Winner journal" or "Group loot journal"
    local top = panel:Layout(1,false,fit(subtitle,195,"subtitle"))
    panel:LayoutSearch(top,false)
    nav:SetShown(not selected and not person)
    for _,key in ipairs(views) do
        nav[key].line:SetShown(view == key)
        nav[key].textLabel:SetTextColor(unpack(view == key and c.gold or c.dim))
    end
    prompt:SetShown(query=="")
    clear:SetShown(query~="")
    back:SetShown(not not (selected or person))
    back.caption:SetText("‹  Back to "..(selected and person and short(person) or view))
    local noun = mode=="Players" and "player" or mode=="Wins" and "win" or "drop"
    count:SetText(pages>1 and ("Page "..page.." / "..pages) or
        (total.." "..noun..(total==1 and "" or "s")))
    prevPage:SetShown(page>1)
    nextPage:SetShown(page<pages)
    panel.foot:SetShown(not selected)
    local empty = query ~= "" and "Nothing matches this search." or mode=="Wins" and "No confirmed wins yet."
        or "Your first group roll will appear here."
    panel:Render({{key=mode,rows=rows}}, {start=top+(nav:IsShown() and 80 or 36),
        compact=not not selected, flat=true, wholeRows=true, empty=empty})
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
    prefs.enabled = prefs.enabled or {}
    prefs.enabled.drawer = false
    if prefs.enabled.minimap == nil then prefs.enabled.minimap = true end
    local _, class = UnitClass("player")
    if prefs.classTheme and UI.hasTheme(class) then
        prefs.theme = prefs.theme and prefs.theme:match(":art$") and UI.variants[class].id or class
    end
    local opts = {id="NeedForGreed", title="Need for Greed", tabs={"Ledger","Settings"},
        standalone=true, logo=logo, icon=icon, open=open, select=open, redraw=draw, click=click,
        minimapTip="Left-click: journal. Right-click: settings."}
    panel = UI.new(opts,prefs)
    c = panel.theme.colors
    controls(panel:Layout(1,false))
    settings = G.settings(prefs,panel,opts,class)
    SLASH_NEEDFORGREED1 = "/needforgreed"
    local used
    for key,value in pairs(_G) do
        if type(key)=="string" and key:match("^SLASH_") and type(value)=="string"
            and value:lower()=="/nfg" then used = true; break end
    end
    if not used then SLASH_NEEDFORGREED2 = "/nfg" end
    SlashCmdList.NEEDFORGREED = function(text)
        local cmd = (text or ""):lower():match("^%s*(.-)%s*$")
        open(({settings=2, players="Players", wins="Wins", ledger="Ledger"})[cmd])
    end
end
