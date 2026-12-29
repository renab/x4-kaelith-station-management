-- More than five sellable wares, each with a reserve and market floor.
station.availableproducts={}
station.pureresources={}
station.cargo={}
for i=1,13 do
    local w=string.format("product%02d",i)
    table.insert(station.availableproducts,1,w)
    station.cargo[w]=60
end
Helper.getContainerWareType=function() return "product" end
cfg={active=1,funds=0,build=0,sRUY820_price=6,sRUY820_w_product01_keep=23}
local function find(label)
    for i,r in ipairs(screen.rows) do
        if r[1].label==label then return r,i end
    end
end
local function nav() return assert(find("Previous wares")) end
local function field(w,offset)
    local _,i=find(w)
    assert(i,w)
    local row=screen.rows[i+offset]
    assert(row[1].label==(offset==1 and "   Sell all but" or "   Min sale (Cr)"))
    return row
end
local function enter(w,offset,value)
    field(w,offset)[2].handlers.onEditBoxDeactivated(nil,value)
end
menu.refreshInfoFrame()
bar.rows[1][1].handlers.onClick()
find("RUY-820   Manage")[1].handlers.onClick()
assert(field("product01",1)[2].label=="23" and not find("product05"))
nav()[5].handlers.onClick()
enter("product06",1,"37")
enter("product06",2,"42")
assert(field("product06",1)[2].label=="37" and field("product06",2)[2].label=="42")
assert(cfg.sRUY820_w_product06_keep==37 and cfg.sRUY820_w_product06_floor==42)
nav()[2].handlers.onDropDownConfirmed(nil,"4")
enter("product13",1,"0")
tick()
assert(limits.product01==23 and limits.product06==37 and limits.product13==0)
nav()[1].handlers.onClick()
assert(find("product09"))
nav()[1].handlers.onClick()
field("product06",1)[3].handlers.onClick()
assert(cfg.sRUY820_w_product06_keep==nil and cfg.sRUY820_w_product06_floor==42)
assert(cfg.sRUY820_w_product01_keep==23 and cfg.sRUY820_w_product13_keep==0)
station.availableproducts={"product01"}
menu.refreshInfoFrame()
assert(not find("Previous wares") and field("product01",1)[2].label=="23")
print("PASS: 13 competitive wares, late edits, clearing, page changes and off-page reserves")
