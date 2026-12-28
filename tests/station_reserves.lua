-- Start with the refinery's 0.11 native backups and active managed limits.
local C=package.loaded.ffi.C
C.GetObjectIDCode=function(id) return id=="dream" and "LBT-256" or "ABC-000" end
station.name="HK Ore Refinery I"
station.availableproducts={"refinedmetals"}
station.pureresources={"ore","energycells"}
station.cargo={refinedmetals=26400,ore=98560,energycells=43228}
Helper.getContainerWareType=function(_,w) return w=="refinedmetals" and "product" or "resource" end
C.GetContainerWareIsSellable=function(_,w) return w=="ore" end
local capacity={ore=100000,refinedmetals=66570,energycells=60000}
function GetWareProductionLimit(_,w) return capacity[w] end
cfg={active=1,funds=0,build=0,sLBT256_price=2,sLBT256_sell=-1,
     sLBT256_w_ore_oldlimit=68960,sLBT256_w_refinedmetals_oldlimit=-1,
     sOTHER_w_ore_keep=72000}
limits={ore=68960,refinedmetals=6657}
local function row(label)
    for i,r in ipairs(screen.rows) do
        if r[1].label==label then return r,i end
    end
    error("missing row "..label)
end
local function field(w)
    local _,i=row(w)
    local r=screen.rows[i+1]
    assert(r[1].label=="   Sell all but")
    return r
end
local function enter(w,value)
    field(w)[2].handlers.onEditBoxDeactivated(nil,value)
end
menu.refreshInfoFrame()
bar.rows[1][1].handlers.onClick()
row("LBT-256   Manage")[1].handlers.onClick()
local _,i=row("energycells")
assert(screen.rows[i+1][1].label~="   Sell all but")
assert(field("ore")[2].label=="")
tick()
assert(limits.ore==68960 and limits.refinedmetals==6657)
enter("ore","35,000")
enter("refinedmetals","0")
assert(field("refinedmetals")[2].label=="0")
assert(cfg.sLBT256_w_ore_keep==35000 and cfg.sLBT256_w_refinedmetals_keep==0)
tick()
assert(limits.ore==35000 and limits.refinedmetals==0)
assert(rules.sellore==-1 and rules.sellrefinedmetals==-1 and cfg.sOTHER_w_ore_keep==72000)
local price=prices.refinedmetals
station.cargo.refinedmetals=56000
tick()
assert(prices.refinedmetals<price and limits.refinedmetals==0)
for _,bad in ipairs({"-1","1.5","35,00","5e4","2147483648","abc"}) do
    enter("ore",bad)
    assert(cfg.sLBT256_w_ore_keep==35000)
end
row("Station profile")[2].handlers.onDropDownConfirmed(nil,"3")
tick()
assert(limits.ore==35000 and limits.refinedmetals==0 and rules.sellore==-1)
station.cargo.ore=20000
tick()
assert(limits.ore==35000 and rules.sellore==42)
capacity.ore=18000
tick()
assert(limits.ore==18000 and cfg.sLBT256_w_ore_keep==35000)
capacity.ore=100000
tick()
assert(limits.ore==35000)
field("ore")[3].handlers.onClick()
enter("refinedmetals","")
tick()
assert(limits.ore==68960 and limits.refinedmetals==6657)
assert(not cfg.sLBT256_w_ore_keep and not cfg.sLBT256_w_refinedmetals_keep)
enter("ore","35 000")
enter("refinedmetals","0")
tick()
bar.rows[1][2].handlers.onClick()
bar.rows[1][3].handlers.onClick()
assert(cfg.active==0 and limits.ore==68960 and limits.refinedmetals==nil)
assert(cfg.sLBT256_w_ore_keep==35000 and cfg.sLBT256_w_refinedmetals_keep==0)
bar.rows[1][2].handlers.onClick()
tick()
assert(limits.ore==35000 and limits.refinedmetals==0)
print("PASS: LBT-256 reserves, zero, pricing, thresholds, reset, restore and allocation")
