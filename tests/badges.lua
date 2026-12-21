local sim=dofile("tests/client.lua")
local me,other="Iris-Forever","Fenn-Forever"
local function add(choice,winner)
    local db=NeedForGreedDB
    local i=#db+1
    db[i]={place=sim.zone,at=sim.clock,owner=UnitGUID("player"),
        link="|Hitem:"..i.."|h[Item "..i.."]|h",winner=winner,
        players={[me]={choice="Greed"},[other]={choice="Need"}}}
    if winner then db[i].players[winner].choice=choice end
    sim.G.changed()
    sim.flush()
    return db[i]
end
local function check(host,key,mark)
    local r=sim.wow.find(function(f)
        return f.data and f.data.key==key and f:GetParent()==host.viewport:GetScrollChild()
    end)
    local badge=r.pictureBadge or r.lootBadge
    if mark then
        assert(badge and badge:IsVisible(),"missing "..mark.." for "..key)
        assert(badge:GetTexture()=="Interface\\Buttons\\UI-GroupLoot-"..mark.."-Up")
        assert(badge:GetRight()<r.name:GetLeft() and badge:GetBottom()>r:GetBottom())
        assert(badge:GetRight()>=r.picture:GetRight() and badge:GetBottom()<=r.picture:GetBottom())
        r.iconButton:Fire("OnEnter")
        assert(GameTooltip.hyperlink==r.data.drop.link)
        r.iconButton:Fire("OnLeave")
    else
        assert(not badge or not badge:IsVisible(),"stale badge")
    end
    return r
end
local drawer,book=NeedForGreedPanel,NeedForGreedSettingsPanel
add(nil)
add("Greed",me)
local d=add("Need",other)
SlashCmdList.NEEDFORGREED()
drawer:Fire("OnUpdate",1)
local r=check(drawer,"drop1","Dice")
check(drawer,"drop2","Coin")
check(drawer,"drop3")
SlashCmdList.NEEDFORGREED("ledger")
check(book,"drop1","Dice").iconButton:Click()
check(book,"drop0","Dice")
check(book,"roll1")
SlashCmdList.NEEDFORGREED("wins")
check(book,"drop2","Coin")
SlashCmdList.NEEDFORGREED("players")
check(book,me):Click()
check(book,"drop1","Dice")
d.players[other].choice="Greed"
sim.G.changed()
sim.flush()
assert(check(drawer,"drop1","Coin")==r)
for _,choice in ipairs({"Pass","Transmog",false}) do
    d.players[other].choice=choice or nil
    sim.G.changed()
    sim.flush()
    check(drawer,"drop1")
end
d.winner,d.allPassed=nil,true
sim.G.changed()
sim.flush()
check(drawer,"drop1")
add("Need",me)
drawer:Fire("OnMouseWheel",-3)
drawer.body:Fire("OnUpdate",1)
check(drawer,"drop2")
check(drawer,"drop3","Coin")
print("PASS winning choice icons, row reuse, tooltip, history, all passed and unknown rolls")
