local sim=dofile("tests/client.lua")
local db=NeedForGreedDB
local function row(key)
    return sim.wow.find(function(f) return f.data and f.data.key==key end)
end
local function color(text,r,g,b)
    local x,y,z=text:GetTextColor()
    assert(x==r and y==g and z==b, "wrong color for "..text:GetText())
end
local function win(key)
    local r=row(key)
    assert(r.value:GetText()=="Won" and r.value:GetFont():find("caudex.ttf",1,true))
    color(r.value,1,.82,0)
    assert(not r.tip:find("Iris",1,true))
    if r.data.drop then
        assert(r.picture:GetWidth()==26 and r:GetTop()-r.picture:GetTop()==7.5)
        assert(r.iconButton:GetWidth()==28 and r.iconButton:GetHeight()==28)
    end
end
local function drop(id,name,token)
    local person={playerName=name,playerClass=token,isWinner=true,roll=84,state=0}
    local link="|cff1eff00|Hitem:"..id.."::::::123:17:34|h[Sword "..id.."]|h|r"
    sim.drops[id]={lootListKey=id,startTime=C_LootHistory.GetLootHistoryTime(),itemHyperlink=link,
        rollInfos={person,{playerName="Ben",playerClass="DRUID",state=3}},winner={playerName=name}}
    sim.fire("LOOT_HISTORY_UPDATE_DROP",1,id)
    sim.flush()
    return link
end
local foreign=drop(1,"Iris-Other","MAGE")
local mine=drop(2,"Iris","HUNTER")
SlashCmdList.NEEDFORGREED("ledger")
win("drop1")
local other=row("drop2")
assert(other.value:GetText()=="Iris-Other" and db[1].players["Iris-Other"].class=="MAGE")
color(other.value,.25,.78,.92)
local b=assert(row("drop1").iconButton)
assert(b:IsVisible())
b:Fire("OnEnter")
assert(GameTooltip:IsShown() and GameTooltip:GetOwner()==b and GameTooltip.hyperlink==mine)
b:Fire("OnLeave")
assert(not GameTooltip:IsShown())
sim.shift=true
b:Click()
assert(sim.linked==mine)
sim.shift=false
b:Click()
win("drop0")
win("roll1")
assert(row("roll1").name:GetText()=="You" and row("roll2").value:GetText()=="You")
assert(not row("roll1").iconButton:IsShown())
row("drop0").iconButton:Fire("OnEnter")
assert(GameTooltip.hyperlink==mine)
SlashCmdList.NEEDFORGREED("wins")
win("drop1")
assert(not GameTooltip:IsShown())
for _,f in ipairs(sim.wow.frames) do
    if f:IsVisible() and f.data and f.data.drop and f:GetParent()==NeedForGreedSettingsPanel.viewport:GetScrollChild() then
        assert(f.data.drop.winner=="Iris-Forever","other realm leaked into Wins")
    end
end
SlashCmdList.NEEDFORGREED("ledger")
row("drop2").iconButton:Click()
color(row("drop0").value,.25,.78,.92)
color(row("roll1").name,.25,.78,.92)
color(row("roll2").value,.25,.78,.92)
assert(row("roll2").value:GetText()=="Iris-Other")
sim.load()
SlashCmdList.NEEDFORGREED("ledger")
color(row("drop2").value,.25,.78,.92)
local link=drop(3,"Dusk",sim.secret)
local fresh=row("drop1")
assert(fresh.value:GetText()=="Dusk" and not fresh.value:GetFont():find("caudex",1,true))
assert(not db[3].players["Dusk-Forever"].class)
fresh.iconButton:Fire("OnEnter")
assert(GameTooltip.hyperlink==link and GameTooltip.hyperlink~=mine)
GameTooltip:SetOwner(UIParent)
fresh.iconButton:Fire("OnLeave")
assert(GameTooltip:IsShown(),"hid someone else's tooltip")
GameTooltip:Hide()
win("drop2")
local player=UnitName
function UnitName(unit)
    if unit=="party1" then return "Dusk" end
    return player(unit)
end
function GetNumGroupMembers() return 2 end
function UnitClass(unit) return "Warrior","WARRIOR" end
SlashCmdList.NEEDFORGREED("ledger")
color(row("drop1").value,.78,.61,.43)
local ring="|Hitem:200|h[Ring]|h"
sim.fire("CHAT_MSG_LOOT","Dusk won: "..ring)
sim.flush()
assert(db[4].players["Dusk-Forever"].class=="WARRIOR")
color(row("drop1").value,.78,.61,.43)
assert(#sim.G.query(db,"Wins","Iris-Forever")==1)
print("PASS gold personal wins, realm-aware class colors, saved and live fallback, native item hover and link clicks")
