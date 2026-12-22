local sim=dofile("tests/client.lua")
function GetNumGroupMembers() return 4 end
local function test(class,category,sub,flag,kind)
    local i=#NeedForGreedDB+1
    function C_Item.GetItemInfoInstant() return i,"","","INVTYPE_CHEST",1,category,sub end
    local p={playerName="Test",playerClass=class,state=kind or 0}
    sim.drops[i]={rollInfos={p},lootListKey=i,startTime=C_LootHistory.GetLootHistoryTime(),
        itemHyperlink="|cnIQ3:|Hitem:"..i.."|h[Gear]|h|r"}
    local function snapshot()
        sim.fire("LOOT_HISTORY_UPDATE_DROP",1,i)
        sim.flush()
        return NeedForGreedDB[i]
    end
    local d=snapshot()
    assert(not not d.restricted==flag and not not d.players["Test-Forever"].restricted==flag)
    p.state=5
    assert(not snapshot().restricted,"pass kept warning")
end
test("PRIEST",4,4,true)
test("PRIEST",4,1,false)
test("PRIEST",4,4,false,3)
test("PRIEST",2,3,true)
test("HUNTER",2,3,false)
test("PALADIN",4,4,false)
test("SHAMAN",4,6,false)
test("ROGUE",4,6,true)
test("ROGUE",2,3,false)
test("DRUID",2,6,false)
test("DRUID",2,99,false)
test("MAGE",7,3,false)
test(nil,4,4,false)
ITEM_CLASSES_ALLOWED="Klasy: %s"
LOCALIZED_CLASS_NAMES_MALE={PRIEST="Kapłan",MAGE="Mag",WARLOCK="Czarnoksiężnik"}
local allowed="Mag, Czarnoksiężnik"
C_TooltipInfo={GetHyperlink=function() return {lines={{leftText="Klasy: "..allowed}}} end}
test("PRIEST",4,1,true)
test("MAGE",4,1,false)
allowed="Mag, nieznana"
test("PRIEST",4,1,false)
Enum.TooltipDataLineType={NestedBlock=19}
C_TooltipInfo.GetHyperlink=function()
    return {lines={{leftText="Gear"},{type=19},{leftText="Klasy: Kapłan"}}}
end
test("MAGE",4,1,false)
C_TooltipInfo.GetHyperlink=function() error("missing") end
test("PRIEST",4,1,false)
print("PASS class-only Need restrictions, trainable gear, unknown data and corrections")
