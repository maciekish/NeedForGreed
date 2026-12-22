local _, G = ...
local UI, L = SwicUI, G.L
local sounds = {
    {"raid","Raid warning","RAID_WARNING"}, {"boss","Boss warning","RAID_BOSS_EMOTE_WARNING"},
    {"ready","Ready check","READY_CHECK"}, {"ping","Map ping","MAP_PING"},
    {"alarm","Alarm clock","ALARM_CLOCK_WARNING_1"}, {"queue","PvP queue","PVP_THROUGH_QUEUE"},
    {"off","Off"},
}
local preview
function G.playAlert(test)
    if preview then StopSound(preview); preview=nil end
    for _,s in ipairs(sounds) do
        if s[1]==NeedForGreedPrefs.sound and s[3] and SOUNDKIT and SOUNDKIT[s[3]] then
            local played,id=PlaySound(SOUNDKIT[s[3]])
            if test and played then preview=id end
            return
        end
    end
end
local pages = {
    {key="Ledger", name="Ledger"}, {key="Wins", name="Wins"},
    {key="Players", name="Players"}, {key="Lifetime", name="Lifetime"},
    {key="Dungeons", name="Dungeons"},
    {key="General", name="General", divider=true}, {key="Theme", name="Theme"},
}

local function themeGroups(follow, active, class)
    local byID, groups = {}, {}
    for _, theme in ipairs(UI.themes) do byID[theme.id] = theme end
    local function section(name, ids)
        local rows = {}
        for _, key in ipairs(ids) do
            local auto = key == "auto"
            local theme = byID[auto and class or key]
            if theme then
                local variant = UI.variants[theme.id]
                local match = auto == (follow == true and byID[class] ~= nil)
                local art = match and active == variant.id
                rows[#rows+1] = {
                    key=key, label=auto and L("Match my class") or L(theme.name), search=theme.name.." "..L(theme.name),
                    preview=theme, variant=variant, variantOn=art, value="",
                    on=art or (match and active == theme.id),
                }
            end
        end
        groups[#groups+1] = {key="Theme:"..name, name=name, rows=rows}
    end
    section("General", {"default","citadel","ember","parchment"})
    section("Faction", {"alliance","horde"})
    section("Class", {"auto","DRUID","HUNTER","MAGE","PALADIN","PRIEST","ROGUE","SHAMAN","WARLOCK","WARRIOR"})
    section("Festive", {"winter"})
    return groups
end

-- Aggregate fallback information once per UI session, never from a roll
-- or a loot tooltip. An empty log or an unsupported item isn't a failure.
function G.dependencyNotice()
    local missing={}
    if G.inspectFailed then missing[#missing+1]="SwicUI: Inspect" end
    local journal=ForeverDungeonJournal_NS
    local log=type(journal)=="table" and journal.RunLog
    if G.timingFailed or type(log)~="table" or type(log.Current)~="function" then
        missing[#missing+1]="DungeonJournal"
    end
    local api=ForeverLevelingBiS_API
    if G.weightsFailed or type(api)~="table" or type(api.version)~="number" or api.version<8 or type(api.GetWeights)~="function" then
        missing[#missing+1]="Forever Leveling BiS"
    end
    if #missing>0 then return table.concat(missing,"  ·  ") end
end

-- Journal and settings share one independently placed, screen-clamped window.
function G.settings(db, host, opts, class, book)
    db.sound=db.sound or "raid"
    local showMinimap = host.ui.minimap(db, opts.open)
    local pos = db.settingsPosition or {anchor="CENTER", x=0, y=0}
    db.settingsPosition = pos
    pos.enabled, pos.scalePercent, pos.theme = {drawer=false}, db.scalePercent, host.theme.id
    local f, sync
    local function updateCounter() host:UpdateCounter(host.bar.expanded) end
    local function applyLanguage(code,initial)
        db.language = code
        G.setLanguage(code)
        if initial then return end
        updateCounter()
        if host:IsShown() and not host:IsClosing() then host:Refresh() end
        if f:IsShown() then book.redraw() end
    end
    local pickLanguage = UI.bindLanguage and UI.bindLanguage(opts.id,db.language,applyLanguage) or applyLanguage
    local function click(row, group, artistic)
        if row.language then
            f:ResetScroll()
            f:ResetSearch()
            pickLanguage(row.code)
        elseif row.key=="themeSync" then
            sync:Toggle()
        elseif row.preview then
            local id = (artistic and row.variant or row.preview).id
            if sync then return sync:Pick(id,row.key=="auto") end
            db.classTheme = row.key == "auto"
            host:SetTheme(id)
            updateCounter()
            f:SetTheme(id)
        elseif row.sound then
            db.sound=row.key
            G.playAlert(true)
            book.redraw()
        elseif row.toggle then
            db.enabled[row.key] = not row.on
            if row.key=="shareGuild" or row.key=="shareParty" then G.configureSharing() end
            if host:IsShown() and not host:IsClosing() then host:Refresh() end
            book.redraw()
        elseif row.key=="minimap" then
            db.enabled.minimap = not row.on
            showMinimap(db.enabled.minimap)
            book.redraw()
        else
            book.click(row)
        end
    end
    f = UI.new({
        id="NeedForGreedSettings", title=opts.title, translate=L, tabs=opts.tabs, logo=opts.logo,
        open=opts.open, select=opts.open, redraw=book.redraw, sidebar=book.select,
        click=click, iconClick=opts.iconClick,
        scaleChanged=function(n) db.scalePercent=n; host:Resize() end,
    }, pos)
    local warned,notice
    function f:CheckDependencies(key)
        notice=nil
        if warned or key~="General" and key~="Theme" then return end
        local ok,names=pcall(G.dependencyNotice)
        if not ok then names="DungeonJournal  ·  Forever Leveling BiS" end
        if names then
            warned=true
            local brief=names:gsub("SwicUI: Inspect","SwicUI"):gsub("Forever Leveling BiS","BiS")
            notice={key="dependencies",names=names,detail=brief,value="",icon="I"}
        end
    end
    function f:ShowSection(key, subtitle)
        local settings = key=="General" or key=="Theme"
        local start, query = self:LayoutSearch(self:Layout(2,false,subtitle),settings)
        self:Navigation(pages,query=="" and key or nil)
        self.foot:SetShown(settings)
        if not settings then return start end
        local general = {key="General", name="General", rows={
            {key="minimap", label=L("Minimap button"), detail=L("Left-click for tracker, right-click for settings"), on=db.enabled.minimap},
        }}
        local function toggle(key,label,detail)
            general.rows[#general.rows+1]={key=key,toggle=true,label=L(label),detail=L(detail),on=db.enabled[key]}
        end
        if host.ClaimDrawer then
            toggle("expandOnHover","Expand on hover","Point at the drawer header")
            general.rows[#general.rows].on = db.enabled.expandOnHover~=false
        end
        toggle("needWarnings","Red Need warnings","Unusable or not equipped")
        toggle("frequentNeeds","Frequent Need rolls","3 in a row or >50% after 6 rolls")
        toggle("groupAlerts","Group alerts","Private warning on rejoining")
        toggle("shareGuild","Guild sharing","Relay flags, clears and short IDs")
        toggle("shareParty","Party sharing","Relay flags, clears and short IDs")
        general.rows[#general.rows+1]={key="received",label=L("Reports received"),detail=L("Since login or reload"),
            icon="I",value=tostring(G.received)}
        general.rows[#general.rows+1]={key="reporters",label=L("Unique reporters"),detail=L("Since login or reload"),
            icon="I",value=tostring(G.reporters)}
        if G.shareIssue then
            local errors=G.shareErrors
            for _,route in ipairs({"GUILD","PARTY"}) do
                if errors[route] then
                    general.rows[#general.rows+1]={key="shareWarning"..route,label=L("Sharing warning"),
                        icon="I",detail=L(route=="PARTY" and "Party sharing" or "Guild sharing").." · "..L(errors[route]),
                        value="",color=host.theme.colors.amber}
                end
            end
            if not next(errors) then
                general.rows[#general.rows+1]={key="shareWarning",label=L("Sharing warning"),
                    icon="I",detail=L(G.shareIssue),value="",color=host.theme.colors.amber}
            end
        end
        local audio={key="Warning sound",name="Warning sound",rows={}}
        for _,s in ipairs(sounds) do
            local on=db.sound==s[1]
            audio.rows[#audio.rows+1]={key=s[1],label=L(s[2]),sound=true,on=on,icon=on and "C" or "0",
                value="",tip=L("Select and preview")}
        end
        local languages = {key="Language",name="Language",rows={}}
        local function language(code,name)
            local chosen = db.language==code
            table.insert(languages.rows,{key=code or "autoLanguage",language=true,code=code,
                label=name,detail=code or G.locale,value="",on=chosen,icon=chosen and "C" or "0"})
        end
        language(nil,L("Automatic"))
        for _,lang in ipairs(G.languages) do language(lang[1],lang[2]) end
        local follow = db.classTheme
        if sync then follow=sync.follow end
        local themes = {key="Theme", name="Theme", children=themeGroups(follow, host.theme.id, class)}
        if sync then table.insert(themes.children[1].rows,1,sync:Row()) end
        local groups = query~="" and {general,audio,languages,themes} or key=="Theme" and themes.children or {general,audio,languages}
        if notice then
            notice.label=L("Optional add-ons unavailable")
            notice.tip=notice.names.."\n"..L("Using zone times or hiding unavailable upgrades.")
            if key=="Theme" and query=="" then
                table.insert(groups,1,{key="Status",name="General",rows={notice}})
            else table.insert(general.rows,1,notice) end
        end
        self:Render(groups, {start=start, empty=L("No matching settings")})
    end
    if UI.bindThemes then
        sync=UI.bindThemes(host,f,db,class,updateCounter)
    end
    return f
end
