local _, G = ...
local lower = strlower or string.lower

function G.item(d)
    local id = d.link:match("|Hitem:(%d+)")
    return d.link:match("|h%[(.-)%]|h") or ("Item #"..id), id
end

function G.outcome(d, name)
    local p = d.players[name]
    if name == d.winner then return "Won" end
    if p.choice == "Pass" then return "Passed" end
    if d.winner and p.choice then return "Lost" end
    return "Unresolved"
end

local function matches(text, words)
    for _, word in ipairs(words) do
        if not text:find(word,1,true) then return false end
    end
    return true
end

local function blank(name)
    return {name=name, Need={wins=0,n=0}, Greed={wins=0,n=0}, both={wins=0,n=0}, passes=0}
end

local function tally(totals,name,d,p)
    local s = totals[name]
    if not s then
        s = blank(name)
        totals[name] = s
    end
    if p.choice == "Pass" then s.passes = s.passes+1 end
    if not d.winner or (p.choice ~= "Need" and p.choice ~= "Greed") then return end
    local category = s[p.choice]
    category.n, s.both.n = category.n+1, s.both.n+1
    if d.winner == name then
        category.wins, s.both.wins = category.wins+1, s.both.wins+1
    end
end

-- Keep the pinned order, even for a character with no decided rolls.
-- Read only the three relevant names, without applying journal filters.
function G.lifetime(db,me,favorites)
    local names = {me,unpack(favorites)}
    local totals, list = {}, {}
    for i,name in ipairs(names) do
        list[i] = blank(name)
        totals[name] = list[i]
    end
    for _,d in ipairs(db) do
        for _,name in ipairs(names) do
            local p = d.players[name]
            if p then tally(totals,name,d,p) end
        end
    end
    return list
end

function G.candidates(db,me,favorites,query)
    local seen, names = {[me]=true}, {}
    query = lower(query):match("^%s*(.-)%s*$")
    local function include(name)
        if seen[name] then return end
        seen[name] = true
        if lower(name):find(query,1,true) then names[#names+1] = name end
    end
    for _,name in ipairs(favorites) do include(name) end
    for _,d in ipairs(db) do
        for name in pairs(d.players) do include(name) end
    end
    table.sort(names)
    return names
end

local function rank(a,b)
    if a.both.wins ~= b.both.wins then return a.both.wins > b.both.wins end
    if a.both.n ~= b.both.n then return a.both.n > b.both.n end
    return a.name < b.name
end

-- A multiword search must match the same participant: "Iris need lost"
-- must not match Iris passing while another player's Need lost.
function G.query(db, view, query, person, today, reverse)
    local terms, first, last, itemID = {}, "", "9999-12-31"
    for word in lower(query):gmatch("%S+") do
        local op, day = word:match("^(%a+):(%d%d%d%d%-%d%d%-%d%d)$")
        if op == "from" then first = day
        elseif op == "to" then last = day
        elseif word:match("^#%d+$") then itemID = word:sub(2)
        else terms[#terms+1] = word end
    end
    local list, totals = {}, {}
    for i=reverse and 1 or #db,reverse and #db or 1,reverse and 1 or -1 do
        local d = db[i]
        local day = date("%Y-%m-%d",d.at)
        if day >= first and day <= last and (not today or day==today) and
            (not itemID or itemID==select(2,G.item(d))) and
            (view ~= "Wins" or (d.winner and (not person or d.winner==person))) and
            (not person or d.players[person]) then
            local base, found = "", #terms == 0
            if not found then
                local item, id = G.item(d)
                base = lower(table.concat({item,"#"..id,d.place,d.boss or "",day,date("%d %b %Y %H:%M",d.at),
                    d.allPassed and "all passed" or ""}," "))
                found = matches(base,terms)
            end
            if view == "Players" or not found then
                for name,p in pairs(d.players) do
                    if (not person or name == person) and (view ~= "Wins" or name == d.winner) then
                        if #terms == 0 or matches(base.." "..lower(name.." "..(p.choice or "").." "..
                            G.outcome(d,name).." "..(p.roll or "")),terms) then
                            if view == "Players" then tally(totals,name,d,p)
                            else found = true; break end
                        end
                    end
                end
            end
            if view ~= "Players" and found then list[#list+1] = d end
        end
    end
    if view == "Players" then
        for _, s in pairs(totals) do list[#list+1] = s end
        table.sort(list,rank)
    end
    return list
end

local priority = {Need=1,Transmog=2,Greed=3,Disenchant=4,Pass=5}
function G.order(d,byScore)
    local names = {}
    for name in pairs(d.players) do names[#names+1] = name end
    table.sort(names,function(a,b)
        local x,y = d.players[a],d.players[b]
        if byScore then
            -- A higher Greed roll can lose to Need. Sort by the reported
            -- score, retaining the actual winner as the first tie-breaker.
            local left = x.choice=="Pass" and -1 or x.roll or 0
            local right = y.choice=="Pass" and -1 or y.roll or 0
            if left~=right then return left>right end
        end
        if a == d.winner or b == d.winner then return a ~= b and a == d.winner end
        local u,v = priority[x.choice] or 6, priority[y.choice] or 6
        if u ~= v then return u < v end
        if x.roll ~= y.roll then return (x.roll or 0) > (y.roll or 0) end
        return a < b
    end)
    return names
end

function G.rate(s)
    if s.n == 0 then return "—" end
    return ("%d%%"):format(math.floor(s.wins*100/s.n+.5))
end
