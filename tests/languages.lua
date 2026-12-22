local sim=dofile("tests/client.lua")
local function row(key)
    return sim.wow.find(function(f) return f.data and f.data.key==key end)
end
local function label(name)
    return sim.wow.find(function(f) return f:IsVisible() and f.text==name end)
end
local G=sim.G
for code,pack in pairs(G.translations) do
    for key in pairs(G.translations.deDE) do
        local function spec(text)
            local t={}
            for part in text:gmatch("%%[ds]") do t[#t+1]=part end
            return table.concat(t)
        end
        assert(pack[key] and pack[key]~="" and spec(pack[key])==spec(key),code..": "..key)
    end
end
local menu=SlashCmdList.NEEDFORGREED
menu("settings")
if SwicUI.bindLanguage then
    local observed
    local selectLanguage=SwicUI.bindLanguage("AnotherAddon",nil,function(code) observed=code end)
    selectLanguage("deDE")
    assert(row("deDE").data.on and G.locale=="deDE")
    label(G.L("Dungeons"))
    assert(row("dependencies").data.label==G.L("Optional add-ons unavailable"))
    row("plPL"):Click()
    assert(observed=="plPL")
    table.insert(NeedForGreedDB,{at=sim.clock,place=sim.zone,link="|Hitem:123|h[Item]|h",players={}})
    menu("ledger")
    row("drop1"):Click()
    selectLanguage("frFR")
    label(G.L("‹  Back to %s",G.L("Ledger")))
    assert(row("drop0").data.drop==NeedForGreedDB[1])
    table.remove(NeedForGreedDB)
    menu("settings")
    selectLanguage(nil)
    assert(row("autoLanguage").data.on and G.locale=="enUS")
end
for _,lang in ipairs(G.languages) do
    row(lang[1]):Click()
    assert(G.locale==lang[1] and NeedForGreedPrefs.language==lang[1])
    label(G.L("Dungeons"))
    label(G.L("Language"))
    menu("ledger")
    label(G.L("Your first group roll will appear here."))
    menu("settings")
end
function GetLocale() return "esMX" end
row("autoLanguage"):Click()
assert(not NeedForGreedPrefs.language and G.locale=="esES")
sim.load()
assert(sim.G.locale=="esES")
for k,v in pairs({ptPT="ptBR",enGB="enUS",zhCN="enUS"}) do
    sim.G.setLanguage(k)
    assert(sim.G.locale==v)
end
print("PASS seven live languages, matching format strings, automatic locale, aliases and fallback")
sim.G.setLanguage("ruRU")
local sample={{at=sim.clock,link="|Hitem:321|h[ŁÓDŹ]|h",place="Крепость",players={Iris={choice="Need"}}}}
assert(#sim.G.query(sample,"Ledger","мне нужно крепость łódź")==1)
sample[1].allPassed=true
assert(#sim.G.query(sample,"Ledger","ВСЕ ОТКАЗАЛИСЬ")==1)
