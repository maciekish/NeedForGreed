local sim=dofile("tests/client.lua")
local drawer,book=NeedForGreedPanel,NeedForGreedSettingsPanel
local item="|Hitem:901|h[An exceptionally long name with far too many adjectives of the Bear]|h"
local function row(host,key)
    return sim.wow.find(function(f)
        return f.data and f.data.key==key and f:GetParent()==host.viewport:GetScrollChild()
    end)
end
local art={Need="Dice",Greed="Coin",Pass="Pass"}
local function check(r,need,greed,pass)
    if not need then
        for _,part in pairs(r.tallies or {}) do
            assert(not part.icon:IsVisible())
            for _,stroke in ipairs(part.strokes) do assert(not stroke.label:IsVisible()) end
        end
        return
    end
    assert(r.value:GetText()=="","expected live counts, got "..r.value:GetText())
    local t=assert(r.tallies)
    for kind,count in pairs({Need=need,Greed=greed,Pass=pass or 0}) do
        assert(t[kind],"no live "..kind.." count")
        local picture,label=t[kind].icon,t[kind].text
        assert(picture:IsVisible())
        if count==0 then
            assert(picture:GetAlpha()<.5)
            for _,stroke in ipairs(t[kind].strokes) do assert(not stroke.label:IsVisible()) end
        else
            assert(picture:GetAlpha()==1 and label:IsVisible() and label:GetText()==tostring(count))
        end
        assert(picture:GetTexture():find("UI-GroupLoot-"..art[kind].."-Up",1,true))
        assert(picture:GetWidth()>=32 and picture:GetTop()<=r:GetTop() and picture:GetBottom()>=r:GetBottom())
        if count>0 then
            assert(select(3,label:GetFont())=="OUTLINE" and #t[kind].strokes==9)
            for _,stroke in ipairs(t[kind].strokes) do
                local _,_,_,x,y=stroke.label:GetPoint()
                local pixels=math.max(math.abs(x),math.abs(y))*r:GetEffectiveScale()/PixelUtil.GetPixelToUIUnitFactor()
                assert(math.abs(pixels-(stroke.label==label and 0 or 2))<.001)
            end
            assert(label:GetUnboundedStringWidth()<=picture:GetWidth() and select(2,label:GetFont())>=14)
        end
        assert(r.name:GetLeft()+r.name:GetUnboundedStringWidth()<picture:GetLeft())
        assert(r.detail:GetLeft()+r.detail:GetUnboundedStringWidth()<picture:GetLeft())
    end
    assert(t.Need.icon:GetRight()<=t.Greed.icon:GetLeft() and t.Greed.icon:GetRight()<=t.Pass.icon:GetLeft() and t.Pass.icon:GetRight()<=r:GetRight())
end
local function chat(text)
    sim.fire("CHAT_MSG_LOOT",text)
    sim.flush()
end
sim.links[1]=item
sim.fire("START_LOOT_ROLL",1)
sim.flush()
assert(drawer:IsShown() and not drawer.bar:GetScript("OnUpdate"),"pending roll did not open quietly")
drawer:Fire("OnUpdate",1)
local first=row(drawer,"drop1")
check(first,0,0)
assert(first.tip:find("other players only",1,true),"missing explanation")
chat("Rex has selected Need for: "..item)
check(first,1,0)
chat("You have selected Need for: "..item)
chat("Rio has selected Greed for: "..item)
chat("Bramble passed on: "..item)
check(first,1,1,1)
chat("Need Roll - 99 for "..item.." by Rex")
check(first,1,1,1)
SlashCmdList.NEEDFORGREED("ledger")
check(row(book,"drop1"),1,1,1)
row(book,"drop1"):Click()
check(row(book,"drop0"),1,1,1)
-- No item backplates behind the three transparent roll symbols.
for i,name in ipairs(sim.G.order(NeedForGreedDB[1])) do
    local r=row(book,"roll"..i)
    local kind=NeedForGreedDB[1].players[name].choice
    assert(r.picture and r.picture:IsVisible() and r.picture:GetTexture():find("UI-GroupLoot-"..art[kind].."-Up",1,true))
    assert(not r.pictureBorder:IsShown(),"item backplate behind "..kind)
end
local roster={{playerName="Rex",state=0,roll=99},{isSelf=true,state=1},{playerName="Rio",state=0},
    {playerName="Bramble",state=5},{playerName="Ari",state=4},{playerName="Pip",state=2}}
local drop={lootListKey=101,startTime=C_LootHistory.GetLootHistoryTime(),itemHyperlink=item,rollInfos=roster}
sim.drops[1]=drop
local function snapshot()
    sim.fire("LOOT_HISTORY_UPDATE_DROP",1,1)
    sim.flush()
end
snapshot()
snapshot()
check(first,2,0,1)
check(row(book,"drop0"),2,0,1)
assert(#NeedForGreedDB==1 and not drawer.bar:GetScript("OnUpdate"))
drop.winner=roster[1]
snapshot()
assert(first.value:GetText()=="Rex")
local winnerRow=row(book,"roll1")
assert(winnerRow.picture:IsVisible() and not winnerRow.pictureBorder:IsShown())
roster[2].state=5
snapshot()
for i,name in ipairs(sim.G.order(NeedForGreedDB[1])) do
    if NeedForGreedDB[1].players[name].choice=="Pass" then
        local r=row(book,"roll"..i)
        assert(r.picture:GetTexture():find("Pass") and not r.pictureBorder:IsShown())
    end
end
check(first)
check(row(book,"drop0"))
book:Hide()
sim.links[2]="|Hitem:902|h[Branch]|h"
sim.fire("START_LOOT_ROLL",2)
sim.flush()
assert(row(drawer,"drop1")==first)
check(first,0,0)
chat("Iris has selected Greed for: "..sim.links[2])
check(first,0,0,0)
chat("Iris-Other has selected Greed for: "..sim.links[2])
check(first,0,1,0)
chat("Everyone passed on: "..sim.links[2])
assert(first.value:GetText()=="All passed")
check(first)
sim.links[3]="|Hitem:903|h[Helmet]|h"
sim.fire("START_LOOT_ROLL",3)
sim.flush()
chat("You passed on: "..sim.links[3])
check(first,0,0,0)
chat("Rio passed on: "..sim.links[3])
chat("Rio passed on: "..sim.links[3])
chat("Rex passed on: "..sim.links[3])
check(first,0,0,2)
for _,name in ipairs({"Anna","Beth","Cara","Dean","Eve","Fran","Greg","Hope","Izzy","Jess"}) do
    chat(name.." passed on: "..sim.links[3])
end
check(first,0,0,12)
chat("Everyone passed on: "..sim.links[3])
assert(first.value:GetText()=="All passed")
check(first)
SlashCmdList.NEEDFORGREED("ledger")
local reused=row(book,"drop2")
assert(reused==winnerRow and reused.pictureBorder:IsVisible(),"item lost its frame after pooled roll row")
print("PASS transparent Need, Greed and Pass choices, pending scores, corrected choices, duplicates, winners and reuse")
