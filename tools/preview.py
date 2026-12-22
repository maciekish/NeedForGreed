"""Offline only. Exercise the TOC against sibling SwicUI/Preflight checkouts."""
import os
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0,str((Path(os.getenv('PREFLIGHT_DIR','../Preflight'))/'tools').resolve()))
import preview
from preview import LuaRuntime, measure, render

out = Path(sys.argv[1])
out.mkdir(exist_ok=True, parents=True)
original=preview.asset
def resolve(path):
    if path == r'Interface\AddOns\NeedForGreed\Dice':
        return Path('NeedForGreed/Dice')
    if path == r"Interface\AddOns\NeedForGreed\Journal":
        return Path("NeedForGreed/Journal")
    if path == r"Interface\AddOns\NeedForGreed\DrownedCity":
        return Path("NeedForGreed/DrownedCity")
    if path == r"Interface\AddOns\NeedForGreed\Warning":
        return Path("NeedForGreed/Warning")
    if path == r"Interface\AddOns\NeedForGreed\Frequent":
        return Path("NeedForGreed/Frequent")
    if path == r"Interface\AddOns\NeedForGreed\Shared":
        return Path("NeedForGreed/Shared")
    if path == r"Interface\AddOns\NeedForGreed\Both":
        return Path("NeedForGreed/Both")
    return original(path)
preview.asset=resolve

# Native buttons come from the client, not the addon. Use the existing
# offline fixtures unless local exports of the native PNGs are available.
source=preview.texture_source
def texture_source(name):
    if isinstance(name,str) and name.startswith(r"Interface\Buttons\UI-GroupLoot-"):
        buttons=os.getenv("WOW_BUTTONS")
        if buttons:
            return Image.open(Path(buttons)/(name.split("\\")[-1]+".PNG"))
        if "Pass" in name:
            symbol=Image.new("RGBA",(32,32))
            draw=ImageDraw.Draw(symbol)
            draw.ellipse((3,3,28,28),outline="#e2201c",width=3)
            draw.line((7,7,24,24),fill="#e2201c",width=3)
            return symbol
        name=r"Interface\AddOns\NeedForGreed\Dice" if "Dice" in name else r"Interface\Icons\inv_misc_coin_01"
    if isinstance(name,str) and name.startswith(r"Interface\LFGFrame\LFGICON-"):
        folder=os.getenv("WOW_PORTRAITS")
        if folder:
            return Image.open(Path(folder)/(name.split("\\")[-1]+".PNG"))
        return Image.open(Path("NeedForGreed/DrownedCity.tga"))
    return source(name)
preview.texture_source=texture_source

# Approximate WoW's thin native OUTLINE at one output pixel.
plain_label = preview.label
def label(frame, size, zoom, alpha, warnings):
    text = plain_label(frame, size, zoom, alpha, warnings)
    if frame.flags != "OUTLINE":
        return text
    edge = Image.new("RGBA", size)
    edge.putalpha(text.getchannel("A").filter(ImageFilter.MaxFilter(3)))
    return Image.alpha_composite(edge, text)
preview.label = label

lua=LuaRuntime(unpack_returned_tuples=True)
lua.globals().measure=measure
lua.globals().locale=os.getenv("NFG_LOCALE","enUS")
lua.execute("""
sim = dofile('tests/client.lua')
local Frame = getmetatable(UIParent).__index
function Frame:SetDrawLayer(layer, order) self.layer, self.order = layer, order end
function Frame:SetJustifyH(align) self.align = align end
function Frame:SetTextInsets(...) self.insets = {...} end
function Frame:SetVertexColor(...) self.vertex = {...} end
function Frame:GetUnboundedStringWidth()
    return measure(self.font,self.fs,self.text,self:GetEffectiveScale()/PixelUtil.GetPixelToUIUnitFactor())
end
local names = {'Iris','Fenn','Dusk','Bramble','Pip'}
local items = {'Living Branch','Smite’s Mighty Hammer','Orb of Deception','VanCleef’s Medallion',
    'Scaled Cloak','Miner’s Revenge','Ironbound Strongbox','Nightseye','Twisted Staff',
    'Blacksmith’s Hammer','Shadow Orb','Royal Pendant'}
-- Representative icons from the renderer’s reviewed offline fixture.
local icons = {"inv_misc_branch_01","inv_hammer_20","inv_misc_orb_05","inv_jewelry_talisman_06",
    "inv_misc_monsterscales_08","inv_pick_02","inv_box_01","inv_misc_gem_amethyst_02"}
function C_Item.GetItemIconByID(id)
    return "Interface\\\\Icons\\\\"..icons[(id-5101)%#icons+1]
end
local qualities = {2,3,4,3,2,2,2,3,2,3,4,2}
local drops = {}
for i,title in ipairs(items) do
    assert(qualities[i]>=2,"Preview drops must be uncommon or better: "..title)
    local d={owner=UnitGUID('player'),at=1797794000-300*i,place='The Deadmines',players={},
        link='|cnIQ'..qualities[i]..':|Hitem:'..(5100+i)..'|h['..title..']|h|r'}
    local winner = i==2 and 1 or i%5+1
    local winType = i%3==0 and 'Greed' or 'Need'
    for j,name in ipairs(names) do
        local choice=j==winner and winType or (j+i)%3==0 and 'Pass' or winType=='Need' and j%2==0 and 'Need' or 'Greed'
        d.players[name..'-Forever']={class=({'HUNTER','MAGE','DRUID','ROGUE','WARRIOR'})[j],choice=choice,roll=choice~='Pass' and (winner==j and 99-i or (j*12+i)%85) or nil}
    end
    d.winner=names[winner]..'-Forever'
    table.insert(drops,1,d)
end
function scene(theme,view,zoom)
    NeedForGreedDB = (view=='empty' or view=='new') and {} or drops
    local function visit(place,age,duration)
        local started=sim.clock-age
        return {place=place,name="Iris-Forever",started=started,owner=UnitGUID("player"),
            left=duration and started+duration}
    end
    NeedForGreedVisits = {visit("Shadowfang Keep",176400,2663),visit("Blackfathom Deeps",88000,3331),
        visit("The Drowned City",7000,2829),visit("The Deadmines",2100)}
    for i,d in ipairs(drops) do
        d.autoEligible=true
        d.visit=i<=2 and 1 or i<=4 and 2 or i<=6 and 3 or 4
        local v=NeedForGreedVisits[d.visit]
        d.place,d.at=v.place,v.started+((i-1)%3+1)*300+(i>9 and 900 or 0)
    end
    if view=="bottom" or view=="top" then
        local sample={}
        for i,d in ipairs(drops) do sample[i]=d end
        local hunter="Willow Greenbough-Forever"
        for k=1,3 do
            local row={}
            for key,v in pairs(drops[13-k]) do row[key]=v end
            row.players={["Iris-Forever"]={class="HUNTER",choice=k==1 and "Pass" or k==2 and "Need" or "Greed",roll=k>1 and 39 or nil},
                [hunter]={class="HUNTER",choice=k==3 and "Greed" or "Need",roll=k>1 and 98-k or nil},
                ["Fenn-Forever"]={class="MAGE",choice="Greed",roll=k>1 and 61 or nil},
                ["Pip-Forever"]={class="WARRIOR",choice="Pass"},
                ["Dusk-Forever"]={class="DRUID",choice="Greed",roll=k>1 and 84 or nil}}
            row.winner=k>1 and hunter or nil
            if k==2 then row.unequipped=sim.clock end
            sample[13-k]=row
        end
        NeedForGreedDB=sample
    end
    NeedForGreedPrefs = {language=locale,theme=theme,enabled={drawer=false,minimap=false},scalePercent=75}
    NeedForGreedMarks,NeedForGreedPeers={},{}
    if view=='Players' then
        NeedForGreedPrefs.enabled.frequentNeeds=true
        local day=sim.clock
        NeedForGreedPeers={['Fenn-Forever']={ninja=day-86400},['Ash-Forever']={needy=day-172800}}
        NeedForGreedMarks={['Fenn-Forever']={ninja=sim.clock},['Bramble-Forever']={needy=sim.clock},
            ['Pip-Forever']={ninja=sim.clock,needy=sim.clock}}
    end
    NeedForGreedPrefs.dungeon={visit=4,place=sim.zone,first=7,started=NeedForGreedVisits[4].started}
    if view=='Lifetime' or view=='picker' then
        NeedForGreedPrefs.favorites={'Fenn-Forever','Dusk-Forever'}
    end
    local dock = ({left="LEFT",right="RIGHT",top="TOP",bottom="BOTTOM"})[view]
    if dock then
        NeedForGreedPrefs.drawerAnchor, NeedForGreedPrefs.drawerDock = dock,dock
        NeedForGreedPrefs.drawerX, NeedForGreedPrefs.drawerY = 0,0
    end
    sim.load()
    UIParent:SetScale(zoom*PixelUtil.GetPixelToUIUnitFactor()/.75)
    Minimap:Hide()
    local f=NeedForGreedSettingsPanel
    local tracker=NeedForGreedPanel
    tracker:Resize()
    if dock or view=='drawer' or view=='empty' or view=='bar' then
        if view~='bar' then SlashCmdList.NEEDFORGREED() end
        tracker:Fire("OnUpdate",1)
        tracker.bar:PointChevron(view~='bar',true)
    else
        tracker.bar:Hide()
        local cmd=({General='settings',Theme='settings',rolls='ledger',picker='lifetime',new='lifetime',visit='dungeons',player='players'})[view] or view
        SlashCmdList.NEEDFORGREED(cmd)
        f:Resize()
        f.body:Fire("OnUpdate",1)
        if view=='Theme' then
            sim.wow.find(function(b) return b.navKey==view end):Click()
            local sel=sim.wow.find(function(b) return b.data and b.data.preview and b.data.on end)
            local gap=f.viewport:GetBottom()-sel:GetBottom()
            if gap>0 then f:Fire("OnMouseWheel",-math.ceil(gap/sel:GetHeight())) end
        elseif view=='picker' then
            sim.wow.find(function(b) return b.text==sim.G.L('Edit favorites')..'  ·  2/2' end):GetParent():Click()
        elseif view=='visit' then
            sim.wow.find(function(b) return b.data and b.data.key=='visit1' end):Click()
        elseif view=='rolls' or view=='player' then
            local key=view=='rolls' and 'drop1' or 'Fenn-Forever'
            sim.wow.find(function(b) return b.data and b.data.key==key end):Click()
        end
        f.viewport:Fire("OnUpdate",.25)
        for _,frame in ipairs({f.body:GetChildren()}) do
            if frame.clip and frame:IsShown() then frame:Fire("OnUpdate",.25) end
        end
    end
    return sim.wow.frames
end
""")
themes=[t.id for t in lua.globals().SwicUI.themes.values()]
themes += [t+':art' for t in themes]
if 'quick' in sys.argv:
    themes=['default','HUNTER','HUNTER:art','parchment']
warnings=[]
count=0
for k,views in enumerate([('drawer','bar','empty'),('left','right','top','bottom'),
                          ('Ledger','rolls','Wins','Dungeons','visit'),('Players','player','General','Theme'),('Lifetime','new','picker')]):
    w,h=(282,184) if k<2 else (270,246)
    columns=4
    sheet=Image.new('RGB',(w*columns,h*((len(themes)+columns-1)//columns)*len(views)),'#263141')
    for i,theme in enumerate(themes):
        for j,view in enumerate(views):
            zoom = 2 if theme in ('default','HUNTER','HUNTER:art','parchment') else 1
            flags=set()
            count+=1
            im=render(lua.globals().scene(theme,view,zoom),zoom,flags,view)
            if flags:
                warnings.append((theme,view,sorted(flags)))
            im.save(out/(theme.replace(':','-')+'-'+view+'.jpg'),quality=93)
            im.thumbnail((w-4,h-4))
            sheet.paste(im,((i%columns)*w+(w-im.width)//2,((i//columns)*len(views)+j)*h+(h-im.height)//2))
    sheet.thumbnail((1260,2000))
    sheet.save(out/('sheet%d.jpg'%k),quality=90)
print('Rendered',count,'layouts;',len(warnings),'with overflow:',warnings[:8])
if warnings: sys.exit(1)
