local _, G = ...
local UI = SwicUI
local pages = {{key="General", name="General"}, {key="Theme", name="Theme"}}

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
                    key=key, label=auto and "Match my class" or theme.name, search=theme.name,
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

function G.settings(db, host, opts, class)
    local showMinimap = host.ui.minimap(db, opts.open)
    local f, selected
    local pos = db.settingsPosition or {anchor="CENTER", x=0, y=0}
    db.settingsPosition = pos
    pos.enabled, pos.scalePercent, pos.theme = {drawer=false}, db.scalePercent, host.theme.id

    local function draw()
        local general = {key="General", name="General", rows={
            {key="minimap", label="Minimap button", detail="Right-click for settings", on=db.enabled.minimap},
        }}
        local themes = {key="Theme", name="Theme", children=themeGroups(db, host.theme.id, class)}
        local start, query = f:LayoutSearch(f:Layout(2, false, "Settings"), true)
        local search = query ~= ""
        f:Navigation(pages, not search and selected or nil)
        local groups = search and {general, themes} or selected == "Theme" and themes.children or {general}
        f:Render(groups, {start=start, flat=not search and selected ~= "Theme", empty="No matching settings"})
    end
    local function selectPage(page)
        f:ResetSearch()
        f:ResetScroll()
        selected = page
        f:Show()
        draw()
    end
    local function click(row, _, artistic)
        if row.preview then
            db.classTheme = row.key == "auto"
            local id = (artistic and row.variant or row.preview).id
            host:SetTheme(id)
            f:SetTheme(id)
        else
            db.enabled.minimap = not row.on
            showMinimap(db.enabled.minimap)
            draw()
        end
    end
    local function open() selectPage("General") end
    f = UI.new({
        id="NeedForGreedSettings", title=opts.title, tabs=opts.tabs, logo=opts.logo,
        open=open, select=open, redraw=draw, sidebar=selectPage, click=click,
        scaleChanged=function(n) db.scalePercent=n; host:Resize() end,
    }, pos)
    return open
end
