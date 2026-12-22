local _, G = ...
local fold = {}
local capitals = "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯÀÁÂÃÄÅĄÆÇĆÈÉÊËĘÍÎÏŁŃÑÓÔÕÖŚÙÚÛÜŹŻŒ"
local small = "абвгдеёжзийклмнопрстуфхцчшщъыьэюяàáâãäåąæçćèéêëęíîïłńñóôõöśùúûüźżœ"
local nextLetter = small:gmatch("..")
for letter in capitals:gmatch("..") do fold[letter] = nextLetter() end
local function lower(text)
    -- Lua 5.1 lower only folds ASCII on some clients.
    return ((strlower or string.lower)(text):gsub("[\194-\223][\128-\191]",fold))
end

G.lower=lower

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
    if not s.last or d.at>s.last then s.last,s.guid=d.at,p.guid end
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
    if a.last ~= b.last then return (a.last or 0) > (b.last or 0) end
    if a.reported ~= b.reported then return a.reported > b.reported end
    return a.name < b.name
end

-- A multiword search must match the same participant: "Iris need lost"
-- must not match Iris passing while another player's Need lost.
local function parse(query)
    local terms, first, last, itemID = {}, "", "9999-12-31"
    for word in lower(query):gmatch("%S+") do
        local op, day = word:match("^(%a+):(%d%d%d%d%-%d%d%-%d%d)$")
        if op == "from" then first = day
        elseif op == "to" then last = day
        elseif word:match("^#%d+$") then itemID = word:sub(2)
        else terms[#terms+1] = word end
    end
    return terms, first, last, itemID
end

function G.query(db, view, query, person, today, reverse, peers)
    local terms, first, last, itemID = parse(query)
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
                    d.allPassed and "all passed "..G.L("All passed") or ""}," "))
                found = matches(base,terms)
            end
            if view == "Players" or not found then
                for name,p in pairs(d.players) do
                    if (not person or name == person) and (view ~= "Wins" or name == d.winner) then
                        if #terms == 0 or matches(base.." "..lower(name.." "..(p.choice or "").." "..
                            G.outcome(d,name).." "..G.L(p.choice or "").." "..G.L(G.outcome(d,name)).." "..(p.roll or "")),terms) then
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
        -- A report contains no roll history. It can match a name but
        -- never satisfy a drop, date or item filter or change the rates.
        if peers and not today and not itemID and first=="" and last=="9999-12-31" then
            for name in pairs(peers) do
                local peer=G.visiblePeer(name)
                if peer and not totals[name] and matches(lower(name),terms) then
                    local s=blank(name)
                    for _,at in pairs(peer) do s.reported=math.max(s.reported or 0,at) end
                    totals[name]=s
                end
            end
        end
        -- Keep a manually flagged stranger manageable even after a
        -- shared clear or when the Shared filter is off.
        if not today and not itemID and first=="" and last=="9999-12-31" then
            for name,mark in pairs(NeedForGreedMarks or {}) do
                local at=0
                for key in pairs(G.reasonNames) do at=math.max(at,math.abs(mark[key] or 0)) end
                if at>0 and (not totals[name] or totals[name].reported) and matches(lower(name),terms) then
                    local s=totals[name] or blank(name)
                    s.reported,s.manual=at,true
                    totals[name]=s
                end
            end
        end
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

-- The client ships square LFG portraits. Map IDs work across languages;
-- English names also classify older records that predate map capture.
local portraits = {
    [33]="SHADOWFANGKEEP", [34]="STORMWINDSTOCKADES", [36]="DEADMINES",
    [43]="WAILINGCAVERNS", [47]="RAZORFENKRAUL", [48]="BLACKFATHOMDEEPS",
    [70]="ULDAMAN", [90]="GNOMEREGAN", [109]="SUNKENTEMPLE", [129]="RAZORFENDOWNS",
    [189]="SCARLETMONASTERY", [209]="ZULFARAK", [229]="BLACKROCKSPIRE",
    [230]="BLACKROCKDEPTHS", [289]="SCHOLOMANCE", [329]="STRATHOLME",
    [349]="MARAUDON", [389]="RAGEFIRECHASM", [429]="DIREMAUL",
}
local byPlace = {["The Deadmines"]=36,["The Stockade"]=34,["The Stockades"]=34,
    ["The Temple of Atal'Hakkar"]=109,["The Drowned City"]="city",
    ["Die versunkene Stadt"]="city", ["La Ciudad Sumergida"]="city", ["La cité engloutie"]="city",
    ["Zatopione Miasto"]="city", ["A Cidade Afogada"]="city", ["Затонувший город"]="city"}
for map,art in pairs(portraits) do byPlace[art]=map end

-- Learn the map even when the game adds new dungeons between builds.
local drowned = {}
local function dungeonMap(place)
    return byPlace[place] or byPlace[place:upper():gsub("[^A-Z]","")]
end

function G.portrait(place,map)
    local key = dungeonMap(place)
    if key=="city" or drowned[map] then return "Interface\\AddOns\\NeedForGreed\\DrownedCity" end
    return "Interface\\LFGFrame\\LFGICON-"..(portraits[map] or portraits[key] or "DUNGEON")
end

-- Older builds split a run when the difficulty finished loading. Require
-- both an exact handoff and the same DungeonJournal identity. Keep the
-- original visit IDs intact for links, automatic warnings and sharing.
local function continues(a,b)
    return a and b and a.left and a.left==b.started and not a.completed and not a.finalKill
        and a.owner and a.owner==b.owner and a.map and a.map==b.map and a.place==b.place
        and type(a.logID)=="number" and a.logID>0 and a.logID==b.logID
        and type(a.logCreated)=="number" and a.logCreated>0 and a.logCreated==b.logCreated
end

function G.visitSpan(id)
    local visits=NeedForGreedVisits
    local first,last=id,id
    while continues(visits[first-1],visits[first]) do first=first-1 end
    while continues(visits[last],visits[last+1]) do last=last+1 end
    -- An unknown difficulty cannot bridge two different known modes.
    local difficulty
    for i=first,last do
        local mode=visits[i].difficulty
        if mode and mode>0 then
            if difficulty and difficulty~=mode then return id,id end
            difficulty=mode
        end
    end
    return first,last
end

-- Keep an index of visits, not a second copy of the loot. Before visit IDs
-- were recorded the only reliable grouping is by location, never by a gap
-- in drop times. A false ID denotes a known non-dungeon drop.
function G.visits(db,query,today)
    local list, byID, places = {}, {}, {}
    local terms, first, last = parse(query)
    local function add(id,place,started,name)
        local entry = {id=id,place=place,started=started,name=name,count=0}
        byID[id] = entry
        local day = date("%Y-%m-%d",started)
        if (not today or day==today) and day>=first and day<=last
            and matches(lower(place.." "..day.." "..(name or "")),terms) then
            list[#list+1] = entry
        end
        return entry
    end
    local i=#NeedForGreedVisits
    while i>0 do
        local v = NeedForGreedVisits[i]
        if v.map and byPlace[v.place]=="city" then drowned[v.map]=true end
        places[v.place] = true
        local firstID=G.visitSpan(i)
        local entry=add(i,v.place,NeedForGreedVisits[firstID].started,v.name)
        for id=firstID,i-1 do byID[id]=entry end
        i=firstID-1
    end
    for i=#db,1,-1 do
        local d = db[i]
        local entry = byID[d.visit]
        -- A legacy zone name alone does not prove this was a dungeon.
        if d.visit==nil and (places[d.place] or dungeonMap(d.place)) then entry = byID[d.place] or add(d.place,d.place,d.at) end
        if entry then entry.count = entry.count+1 end
    end
    for i,v in ipairs(list) do
        if v.id==G.currentVisit then table.remove(list,i); table.insert(list,1,v); break end
    end
    return list
end

function G.visitDrops(db,id,player)
    local list, order = {}, {}
    local first,last
    if NeedForGreedVisits[id] then first,last=G.visitSpan(id) end
    for i,d in ipairs(db) do
        local match=d.visit==id or (d.visit==nil and d.place==id)
            or first and type(d.visit)=="number" and d.visit>=first and d.visit<=last
        if match and (not player or d.players[player]) then
            list[#list+1], order[d] = d, i
        end
    end
    table.sort(list,function(a,b)
        if a.at==b.at then return order[a]>order[b] end
        return a.at>b.at
    end)
    return list
end
