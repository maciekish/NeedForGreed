local _, G = ...
local UI, L = SwicUI, G.L
local pages = {
    {key="Ledger", name="Ledger"}, {key="Wins", name="Wins"},
    {key="Players", name="Players"}, {key="Lifetime", name="Lifetime"},
    {key="Dungeons", name="Dungeons"},
    {key="General", name="General", divider=true}, {key="Theme", name="Theme"},
}

local function themeGroups(db, active, class)
    local byID, groups = {}, {}
    for _, theme in ipairs(UI.themes) do byID[theme.id] = theme end
    local function section(name, ids)
        local rows = {}
        for _, key in ipairs(ids) do
            local auto = key == "auto"
            local theme = byID[auto and class or key]
            if theme then
                local variant = UI.variants[theme.id]
                local match = auto == (db.classTheme == true and byID[class] ~= nil)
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
    local showMinimap = host.ui.minimap(db, opts.open)
    local pos = db.settingsPosition or {anchor="CENTER", x=0, y=0}
    db.settingsPosition = pos
    pos.enabled, pos.scalePercent, pos.theme = {drawer=false}, db.scalePercent, host.theme.id
    local f
    local function click(row, group, artistic)
        if row.language then
            db.language = row.code
            G.setLanguage(db.language)
            f:ResetScroll()
            f:ResetSearch()
            host:UpdateCounter(host.bar.expanded)
            if host:IsShown() and not host:IsClosing() then host:Refresh() end
            book.redraw()
        elseif row.preview then
            db.classTheme = row.key == "auto"
            local id = (artistic and row.variant or row.preview).id
            host:SetTheme(id)
            host:UpdateCounter(host.bar.expanded)
            f:SetTheme(id)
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
            notice={key="dependencies",label=L("Optional add-ons unavailable"),detail=brief,
                value="",icon="I",tip=names.."\n"..L("Using zone times or hiding unavailable upgrades.")}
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
        local languages = {key="Language",name="Language",rows={}}
        local function language(code,name)
            local chosen = db.language==code
            table.insert(languages.rows,{key=code or "autoLanguage",language=true,code=code,
                label=name,detail=code or G.locale,value="",on=chosen,icon=chosen and "C" or "0"})
        end
        language(nil,L("Automatic"))
        for _,lang in ipairs(G.languages) do language(lang[1],lang[2]) end
        local themes = {key="Theme", name="Theme", children=themeGroups(db, host.theme.id, class)}
        local groups = query~="" and {general, languages, themes} or key=="Theme" and themes.children or {general,languages}
        if notice then
            if key=="Theme" and query=="" then
                table.insert(groups,1,{key="Status",name="General",rows={notice}})
            else table.insert(general.rows,1,notice) end
        end
        self:Render(groups, {start=start, empty=L("No matching settings")})
    end
    return f
end
