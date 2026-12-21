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
        self:Render(groups, {start=start, empty=L("No matching settings")})
    end
    return f
end
