"""Offline only. Exercise the TOC against sibling SwicUI/Preflight checkouts."""
import sys
from pathlib import Path
from PIL import Image
sys.path.insert(0,str(Path('../Preflight/tools').resolve()))
import preview
from preview import LuaRuntime, measure, render

out = Path(sys.argv[1])
out.mkdir(exist_ok=True, parents=True)
original=preview.asset
def resolve(path):
    if path == r'Interface\AddOns\NeedForGreed\Dice':
        return Path('NeedForGreed/Dice')
    return original(path)
preview.asset=resolve
lua=LuaRuntime(unpack_returned_tuples=True)
lua.globals().measure=measure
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
local items = {'Emberstone Staff','Smite’s Mighty Hammer','Cookie’s Stirring Rod','Cape of the Brotherhood',
    'Blackened Defias Armor','Cruel Barb','Taskmaster Axe','Gold-flecked Gloves','Corsair’s Overshirt',
    'Thief’s Blade','Buzz Saw','Lavishly Jeweled Ring'}
local drops = {}
for i,title in ipairs(items) do
    local d={at=1797794000-300*i,place='The Deadmines',players={},link='|Hitem:'..(5100+i)..'|h['..title..']|h'}
    local winner = i==2 and 1 or i%5+1
    local winType = i%3==0 and 'Greed' or 'Need'
    for j,name in ipairs(names) do
        local choice=j==winner and winType or (j+i)%3==0 and 'Pass' or winType=='Need' and j%2==0 and 'Need' or 'Greed'
        d.players[name..'-Forever']={class=({'HUNTER','MAGE','DRUID','ROGUE','WARRIOR'})[j],choice=choice,roll=choice~='Pass' and (winner==j and 95 or (j*12+i)%85) or nil}
    end
    d.winner=names[winner]..'-Forever'
    table.insert(drops,1,d)
end
function scene(theme,view,zoom)
    NeedForGreedDB = (view=='empty' or view=='new') and {} or drops
    NeedForGreedPrefs = {theme=theme,enabled={drawer=false,minimap=false},scalePercent=75}
    if view=='Lifetime' or view=='picker' then
        NeedForGreedPrefs.favorites={'Fenn-Forever','Dusk-Forever'}
    end
    sim.load()
    UIParent:SetScale(zoom*PixelUtil.GetPixelToUIUnitFactor()/.75)
    Minimap:Hide()
    if view=='General' or view=='Theme' then
        SlashCmdList.NEEDFORGREED("settings")
        local f=NeedForGreedSettingsPanel
        f:Resize()
        f.body:Fire("OnUpdate",1)
        sim.wow.find(function(b) return b.navKey==view end):Click()
        if view=='Theme' then
            local sel=sim.wow.find(function(b) return b.data and b.data.preview and b.data.on end)
            local gap=f.viewport:GetBottom()-sel:GetBottom()
            if gap>0 then f:Fire("OnMouseWheel",-math.ceil(gap/sel:GetHeight())) end
        end
    else
        SlashCmdList.NEEDFORGREED((view=='new' or view=='picker') and 'lifetime' or view)
        if view=='picker' then
            sim.wow.find(function(b) return b.text=='Edit favorites  ·  2/2' end):GetParent():Click()
        end
        NeedForGreedPanel:Resize()
        if view=='rolls' then
            sim.wow.find(function(b) return b.data and b.data.key=='drop1' end):Click()
        elseif view=='Wins' then
            sim.wow.find(function(b) return b.kind=='EditBox' end):SetText('Fenn')
        end
    end
    NeedForGreedPanel:Fire("OnUpdate",1)
    return sim.wow.frames
end
""")
themes=[t.id for t in lua.globals().SwicUI.themes.values()]
themes += [t+':art' for t in themes]
if 'quick' in sys.argv:
    themes=['HUNTER:art','parchment']
warnings=[]
for k,views in enumerate([('Ledger','rolls','Wins'),('Players','empty'),('General','Theme'),('Lifetime','new','picker')]):
    w,h=(216,265) if k!=2 else (246,238)
    columns=4
    sheet=Image.new('RGB',(w*columns,h*((len(themes)+columns-1)//columns)*len(views)),'#263141')
    for i,theme in enumerate(themes):
        for j,view in enumerate(views):
            zoom = 2 if theme in ('HUNTER:art','parchment') else 1
            flags=set()
            im=render(lua.globals().scene(theme,view,zoom),zoom,flags,view)
            if flags:
                warnings.append((theme,view,sorted(flags)))
            im.save(out/(theme.replace(':','-')+'-'+view+'.jpg'),quality=93)
            im.thumbnail((w-4,h-4))
            sheet.paste(im,((i%columns)*w+(w-im.width)//2,((i//columns)*len(views)+j)*h+(h-im.height)//2))
    sheet.thumbnail((1260,2000))
    sheet.save(out/('sheet%d.jpg'%k),quality=90)
print('Rendered',len(themes)*10,'layouts;',len(warnings),'with overflow:',warnings[:8])
if warnings: sys.exit(1)
