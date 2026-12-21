local _, G = ...

-- Keys are the English UI strings, never translated item names or saved IDs.
G.translations = {}
G.languages = {
    {"enUS", "English"}, {"deDE", "Deutsch"}, {"esES", "Español"},
    {"frFR", "Français"}, {"plPL", "Polski"}, {"ptBR", "Português (BR)"},
    {"ruRU", "Русский"},
}

local current = {}
local aliases = {enGB="enUS", esMX="esES", ptPT="ptBR"}
function G.setLanguage(code)
    local locale = code or GetLocale()
    locale = aliases[locale] or locale
    current = G.translations[locale] or {}
    G.locale = G.translations[locale] and locale or "enUS"
end

function G.L(key, ...)
    local text = current[key] or key
    if select("#", ...) > 0 then return string.format(text, ...) end
    return text
end
