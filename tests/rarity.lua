local sim = dofile("tests/client.lua")
local drawer, journal = NeedForGreedPanel, NeedForGreedSettingsPanel
local me = "Iris-Forever"
local function add(link)
    table.insert(NeedForGreedDB,{link=link,place="Uldaman",at=sim.clock,
        winner=me,players={[me]={choice="Need",roll=93}}})
end
local function row(host,key)
    return sim.wow.find(function(r)
        return r.data and r.data.key==key and r:GetParent()==host.viewport:GetScrollChild()
    end)
end
local function edge(host,label)
    local light = host.theme.id:match("^parchment")~=nil
    assert((select(3,label:GetFont())=="OUTLINE")==light,"wrong edge: "..label:GetText().." / "..host.theme.id)
end
local function check(host,key,r,g,b)
    local name = row(host,key).name
    local x,y,z,a = name:GetTextColor()
    assert(x==r and y==g and z==b and a==1, "wrong item color: "..name:GetText().." / "..host.theme.id)
    edge(host,name)
    if key=="drop0" then assert(row(host,key).value:GetText()=="")
    else edge(host,row(host,key).value) end
end
local function quality(host,key,q)
    check(host,key,C_Item.GetItemQualityColor(q))
end
local plain = "|Hitem:201::::::123|h[Uncached]|h"
local classic = "|cffa335ee|Hitem:202|h[Orb]|h|r"
local rare = "|cnIQ3:|Hitem:203::::::::36:1485::1:::::::|h[Amulet]|h|r"
local green = "|cnIQ2:|Hitem:204::::::::36:1485:::1:12729::::::|h[Buckler]|h|r"
add(plain)
add(classic)
add(rare)
NeedForGreedDB[3].winner = "Fenn-Forever"
NeedForGreedDB[3].players["Fenn-Forever"] = {choice="Need",roll=96,class="MAGE"}
add(green)
SlashCmdList.NEEDFORGREED()
drawer:Fire("OnUpdate",1)
quality(drawer,"drop1",2)
quality(drawer,"drop2",3)
check(drawer,"drop3",163/255,53/255,238/255)
assert(sim.G.parse("You won: "..classic).link==classic)
assert(sim.G.parse("You won: "..rare.."!").link==rare)
SlashCmdList.NEEDFORGREED("ledger")
local function neutral(host,key)
    local name = row(host,key).name
    local x,y,z = name:GetTextColor()
    local c = host.theme.colors.white
    assert(x==c[1] and y==c[2] and z==c[3] and select(3,name:GetFont())=="","recycled style")
end
neutral(journal,"drop4")
assert(sim.requests[201]==1 and not sim.requests[204])
sim.fire("ITEM_DATA_LOAD_RESULT",999,true)
sim.flush()
drawer:Fire("OnMouseWheel",-5)
drawer.body:Fire("OnUpdate",1)
quality(drawer,"drop2",3)
neutral(drawer,"drop4")
sim.quality[plain] = 0
sim.fire("ITEM_DATA_LOAD_RESULT",201,true)
sim.flush()
quality(drawer,"drop4",0)
quality(journal,"drop4",0)
assert(sim.requests[201]==1)
drawer:Fire("OnMouseWheel",5)
drawer.body:Fire("OnUpdate",1)
for _,theme in ipairs(SwicUI.themes) do
    for _,style in ipairs({"clean","art"}) do
        SlashCmdList.NEEDFORGREED("settings")
        sim.wow.find(function(f) return f.navKey=="Theme" end):Click()
        row(journal,theme.id)[style]:Click()
        quality(drawer,"drop1",2)
        quality(drawer,"drop2",3)
        SlashCmdList.NEEDFORGREED("ledger")
        quality(journal,"drop1",2)
        quality(journal,"drop2",3)
        check(journal,"drop3",163/255,53/255,238/255)
        row(journal,"drop2"):Click()
        quality(journal,"drop0",3)
        edge(journal,row(journal,"roll1").name)
        edge(journal,row(journal,"roll2").name)
        assert(row(journal,"roll2").value:GetText()=="")
        SlashCmdList.NEEDFORGREED("wins")
        quality(journal,"drop1",2)
        check(journal,"drop2",163/255,53/255,238/255)
        SlashCmdList.NEEDFORGREED("players")
        neutral(journal,me)
        assert(select(3,row(journal,me).value:GetFont())=="","winner outline on player stats")
        row(journal,me):Click()
        quality(journal,"drop1",2)
    end
end
print("PASS item quality in drawer, journal, roll details, wins and player history across all themes; cache and row reuse")
