local _,G=...
local recent={}
local words={
    "sorry","entschuldigung","entschuldige","entschuldigt","tut mir leid",
    "lo siento","perdón","perdon","disculpa","disculpen","disculpas",
    "désolé","désolée","desole","desolee","pardon",
    "przepraszam","sorki","desculpa","desculpe","desculpem","perdão",
    "извини","извините","извиняюсь","прости","простите","сорри",
}

local questions={
    "can i","may i","could i","kann ich","darf ich","könnte ich","koennte ich",
    "puedo","podría","podria","puis je","je peux","je pourrais","est ce que je peux",
    "czy mogę","czy moge","mogę","moge","posso","eu poderia",
    "можно","могу я","я могу","можно мне",
}

local pendingQuestions={
    "do you mind","would you mind","anyone mind","does anyone mind",
    "stört es dich","stört es euch","stört dich","stört euch","was dagegen","etwas dagegen",
    "te importa","os importa","les importa","te molesta","les molesta","os molesta",
    "ça te dérange","ça vous dérange","ca te derange","ca vous derange","ça dérange",
    "masz coś przeciwko","macie coś przeciwko","masz coś przeciw","macie coś przeciw",
    "macie cos przeciwko","masz cos przeciwko","komuś przeszkadza","wam przeszkadza",
    "se importa","se importam","te incomoda","vocês se importam","você se importa",
    "не против","не возражаете","не возражаешь","никто не против",
}

local function matches(msg,phrases)
    for _,word in ipairs(phrases) do
        if msg:find(" "..word.." ",1,true) then return true end
    end
end

local function close(name,guid,at)
    local a=recent[name]
    return a and (not guid or a.guid==guid) and math.abs(a.at-at)<=60
end

function G.checkNeed(d,name,p)
    if p.choice~="Need" or p.excused or d.owner~=UnitGUID("player") then return end
    local asked=d.asked and d.asked[name]
    if asked and (not p.guid or asked==p.guid) then p.excused=true;return end
    if not recent[name] then return end
    if close(name,p.guid,p.choiceAt or d.at) or p.restrictedAt and close(name,p.guid,p.restrictedAt)
        or d.winner==name and type(d.unequipped)=="number" and close(name,p.guid,d.unequipped) then
        p.excused=true
    end
end

function G.excusedRun(v,name,guid,at)
    if v.excused and v.excused[name] and v.excused[name]>=at then return true end
    if v.owner==UnitGUID("player") and close(name,guid,at) then
        v.excused=v.excused or {}
        v.excused[name]=at
        return true
    end
end

local function listen(_,event,text,author,_,_,_,_,_,_,_,_,_,guid)
    if issecretvalue and (issecretvalue(text) or issecretvalue(author) or issecretvalue(guid)) then return end
    if type(text)~="string" or type(author)~="string" then return end
    local msg=" "..G.lower(text):gsub("¿"," "):gsub("¡"," "):gsub("[%p%s]+"," "):gsub("…"," "):gsub("—"," ").." "
    local sorry,asking=matches(msg,words),matches(msg,questions)
    local pending=matches(msg,pendingQuestions)
    if not sorry and not asking and not pending then return end
    if event:find("INSTANCE_CHAT",1,true) and select(2,IsInInstance())~="party" then return end
    local who,realm=author:match("^([^-]+)%-(.+)$")
    local name=who and who.."-"..realm:gsub("%s","") or author.."-"..GetNormalizedRealmName()
    for id,member in pairs(G.groupMembers()) do
        if member==name and (not guid or guid==id) then
            if asking or pending then G.permission(name,id,pending) end
            if not sorry then return end
            local now=time()
            for key,a in pairs(recent) do if a.at<now-60 then recent[key]=nil end end
            recent[name]={at=now,guid=id}
            for _,d in ipairs(G.history) do
                if d.players[name] then G.checkNeed(d,name,d.players[name]) end
            end
            G.changed()
            G.reputations()
            G.queueSharing()
            return
        end
    end
end

function G.startApologies()
    local f=CreateFrame("Frame")
    for _,channel in ipairs({"PARTY","PARTY_LEADER","INSTANCE_CHAT","INSTANCE_CHAT_LEADER"}) do
        f:RegisterEvent("CHAT_MSG_"..channel)
    end
    f:SetScript("OnEvent",listen)
end
