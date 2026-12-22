local sim=dofile("tests/client.lua")
local book=NeedForGreedSettingsPanel
local me, mage="Iris-Forever","Fenn-Forever"
local function row(key)
    return sim.wow.find(function(r)
        return r.data and r.data.key==key and r:GetParent()==book.viewport:GetScrollChild()
    end)
end
local function button(text)
    sim.wow.find(function(f) return f.text==text end):GetParent():Click()
end
local function back(text)
    button("‹  Back to "..text)
end
local function add(id,winner)
    local d={visit=sim.G.currentVisit,place=sim.zone,at=sim.clock+id,owner=UnitGUID("player"),
        winner=winner,link="|cnIQ3:|Hitem:"..id.."|h[Item "..id.."]|h|r",
        players={[me]={choice="Need",roll=winner==me and 93 or 18,class="HUNTER"},
           [mage]={choice="Need",roll=winner==mage and 99 or 34,class="MAGE"},
           ["Bea-Forever"]={choice="Greed",roll=58,class="ROGUE"}}}
    table.insert(NeedForGreedDB,d)
    return d
end
local mine,other=add(301,me),add(302,mage)
local function check(d)
    assert(row("drop0").data.drop==d)
    assert(row("roll1").data.participant==d.winner and row("roll1").value:GetText()=="Won")
    for i=2,3 do
        local r=row("roll"..i)
        assert(r.data.participant~=d.winner and r.value:GetText()=="" and r.data.detail:find("%d"))
    end
end
local menu=SlashCmdList.NEEDFORGREED
for _,view in ipairs({"Ledger","Wins","Dungeons","Players","Lifetime"}) do
    menu(view)
    if view=="Dungeons" then row("visit1"):Click()
    elseif view=="Players" then row(mage):Click()
    elseif view=="Lifetime" then row(me..":Need"):Click() end
    local expected=view=="Wins" and mine or other
    assert(row("drop1").data.drop==expected,view)
    row("drop1"):Click()
    if SwicUI.pageMotion then
        assert(row("drop0"):GetLeft()>book.viewport:GetLeft())
        book.viewport:Fire("OnUpdate",.25)
        assert(not book.viewport:GetScript("OnUpdate"))
    end
    check(expected)
    local target=row("roll2").data.participant
    row("roll2"):Click()
    assert(row("drop1").data.drop.players[target])
    back("rolls")
    if SwicUI.pageMotion then
        assert(row("drop0"):GetLeft()<book.viewport:GetLeft())
        book.viewport:Fire("OnUpdate",.25)
    end
    check(expected)
    button("Item history")
    assert(row("drop1").data.drop==expected and row("drop1").data.name=="Item "..sim.G.item(expected):match("%d+"))
    back("rolls")
    check(expected)
    button("Winner history")
    assert(row("drop1").data.drop.players[expected.winner])
    back("rolls")
    check(expected)
    local b=sim.wow.find(function(o) return o.text and o.text:find("‹  Back to",1,true) end)
    b:GetParent():Click()
    assert(row("drop1").data.drop==expected,view)
end
menu("settings")
row("plPL"):Click()
assert(sim.G.locale=="plPL")
row("enUS"):Click()
sim.wow.find(function(b) return b.navKey=="Theme" end):Click()
row("parchment").clean:Click()
assert(book.theme.id=="parchment")
print("PASS seven tabs: list, visit, personal win, player, lifetime, settings, themes, nested history and back")
