-- Match only the client's localized roll announcements, never generic
-- "receives loot" lines (trades and master loot aren't roll outcomes).
local _, G = ...
local formats = {}
local function compile(key, action, choice, self)
    local fmt = _G["LOOT_ROLL_"..key]
    if not fmt then return end
    local pieces, types, pos = {}, {}, 1
    while true do
        local first, last, kind = fmt:find("%%[0-9]*%$?([sd])", pos)
        local literal = fmt:sub(pos, first and first-1 or -1)
        pieces[#pieces+1] = literal:gsub("(%W)", "%%%1")
        if not first then break end
        types[#types+1] = literal:match("lootHistory:$") and "history" or kind
        pieces[#pieces+1] = kind == "d" and "(%d+)" or "(.+)"
        pos = last+1
    end
    formats[#formats+1] = {pattern="^"..table.concat(pieces).."$", types=types,
        action=action, choice=choice, self=self}
end

function G.prepareChat()
    -- Specific messages must precede generic "%s won: %s" and pass formats.
    compile("ALL_PASSED", "all")
    compile("PASSED_SELF_AUTO", "choice", "Pass", true)
    compile("PASSED_AUTO_FEMALE", "choice", "Pass")
    compile("PASSED_AUTO", "choice", "Pass")
    for _, pair in ipairs({{"NEED","Need"}, {"GREED","Greed"}, {"DISENCHANT","Disenchant"},
                           {"TRANSMOG","Transmog"}, {"PASSED","Pass"}}) do
        local key, choice = unpack(pair)
        compile(key.."_SELF", "choice", choice, true)
        compile(key, "choice", choice)
        if choice ~= "Pass" then
            local suffix = key == "DISENCHANT" and "DE" or key
            compile("ROLLED_"..suffix.."_ROLE_BONUS", "number", choice)
            compile("ROLLED_"..suffix, "number", choice)
            compile("YOU_WON_NO_SPAM_"..suffix, "win", choice, true)
            compile("WON_NO_SPAM_"..suffix, "win", choice)
        end
    end
    compile("YOU_WON", "win", nil, true)
    compile("WON", "win")
end

local function player(text)
    local name = text:match("|Hplayer:([^:|]+)") or text
    -- Forever companions may have spaces in a single character name.
    name = name:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    return name:match("^%s*%[?([^%[%]|%c]-)%]?%s*$")
end

local item = "|Hitem:[^|]+|h.-|h"
function G.parse(text)
    if not text:find("|Hitem:", 1, true) then return end
    for _, fmt in ipairs(formats) do
        local values = {text:match(fmt.pattern)}
        if #values > 0 then
            local e = {action=fmt.action, choice=fmt.choice}
            for i, value in ipairs(values) do
                local kind = fmt.types[i]
                if kind == "history" then e.history = value
                elseif kind == "d" then e.roll = e.roll or tonumber(value)
                elseif value:find("|Hitem:",1,true) then
                    e.link = value:match("|cnIQ%d+:"..item.."|r")
                        or value:match("|c%x%x%x%x%x%x%x%x"..item.."|r") or value:match(item)
                else e.name = player(value) end
            end
            if fmt.self or e.name == YOU then e.name = UnitName("player") end
            if e.link and (e.name or e.action == "all") then return e end
        end
    end
end
