-- Roqoo 130111.327. MD publishes whole credits from 43.52 and 103.82.
local C=package.loaded.ffi.C
C.GetObjectIDCode=function(id) return id=="dream" and "LBT-256" or "ABC-000" end
station.availableproducts={"refinedmetals"}
station.pureresources={"ore","energycells"}
station.cargo={ore=97950,refinedmetals=40656,energycells=52677}
local capacity={ore=100000,refinedmetals=66570,energycells=60000}
function GetWareProductionLimit(_,w) return capacity[w] end
function GetWareData(w)
    if w=="ore" then return w,43,58 end
    if w=="refinedmetals" then return w,89,207 end
    return w,10,20
end
Helper.getContainerWareType=function(_,w) return w=="refinedmetals" and "product" or "resource" end
C.GetContainerWareIsSellable=function(_,w) return w=="ore" end
local book={["$stamp"]=130111,["$sLBT256_w_ore_"]=43,["$sLBT256_w_refinedmetals_"]=103}
function GetNPCBlackboard(_,key)
    if key=="$KaelithMarket_v1" then return book end
    return cfg
end
local requested=false
function AddUITriggeredEvent(screen,control)
    assert(screen=="KaelithStations" and control=="ReviewNow")
    requested=true
end
cfg={active=1,funds=0,build=0,sLBT256_price=2,sLBT256_sell=-1,
     sLBT256_surplus=40,sLBT256_w_ore_sell=-3,sLBT256_w_ore_keep=35000,
     sLBT256_w_refinedmetals_keep=0,sLBT256_w_ore_price=4,sLBT256_w_refinedmetals_price=4}
local function row(label)
    for i,r in ipairs(screen.rows) do
        if r[1].label==label then return r,i end
    end
    error("missing row "..label)
end
local function minrow(w)
    local _,i=row(w)
    assert(screen.rows[i+2][1].label=="   Min sale (Cr)")
    return screen.rows[i+2]
end
tick()
assert(prices.ore==45 and prices.refinedmetals==127)
menu.refreshInfoFrame()
bar.rows[1][1].handlers.onClick()
row("LBT-256   Manage")[1].handlers.onClick()
for _,w in ipairs({"ore","refinedmetals"}) do row(w)[3].handlers.onDropDownConfirmed(nil,"6") end
assert(cfg.market==1)
bar.rows[1][3].handlers.onClick()
assert(requested)
tick()
assert(prices.ore==43 and prices.refinedmetals==103)
assert(limits.ore==35000 and limits.refinedmetals==0)
local function enter(v) minrow("refinedmetals")[2].handlers.onEditBoxDeactivated(nil,v) end
enter("110")
enter("12.5")
enter("208")
enter("88")
tick()
assert(prices.refinedmetals==110)
minrow("refinedmetals")[3].handlers.onClick()
tick()
assert(prices.refinedmetals==103)
book["$sLBT256_w_refinedmetals_"]=0
tick()
local base=prices.refinedmetals
tick()
assert(prices.refinedmetals==base)
book["$stamp"]=130411
tick()
assert(prices.refinedmetals==base-6)
book["$stamp"]=140000
tick()
assert(prices.refinedmetals==89)
station.cargo.refinedmetals=30000
tick()
assert(prices.refinedmetals>base)
book["$sLBT256_w_refinedmetals_"]=156
tick()
assert(prices.refinedmetals==156)
-- In 0.13 a fresh timestamp could arrive with no ware keys. Simulate
-- loading that save, then receiving a new automatic scan with physical stock.
book={["$stamp"]=134887}
menu.refreshInfoFrame()
assert(minrow("ore")[4].label:find("Station not scanned"))
book["$sLBT256_scan"]=1
menu.refreshInfoFrame()
assert(minrow("ore")[4].label:find("Check manager"))
book["$sLBT256_scan"]=2
book["$sLBT256_w_ore_nosale"]=1
book["$sLBT256_w_refinedmetals_"]=0
menu.refreshInfoFrame()
assert(minrow("ore")[4].label:find("No sell offer"))
assert(minrow("refinedmetals")[4].label:find("No external bid"))
station.cargo.ore,station.cargo.refinedmetals=99810,57552
book={["$stamp"]=134933,["$sLBT256_scan"]=2,["$sLBT256_w_ore_"]=43,["$sLBT256_w_refinedmetals_"]=107}
tick()
menu.refreshInfoFrame()
assert(minrow("refinedmetals")[4].label:find("Best bid 107 Cr"))
assert(prices.ore==43 and prices.refinedmetals==107)
assert(limits.ore==35000 and limits.refinedmetals==0)
assert(cfg.sLBT256_w_ore_keep==35000 and cfg.sLBT256_w_refinedmetals_keep==0)
print("PASS: timestamp-only save recovery, diagnostics, new bids and retained reserves")
book={}
tick()
assert(prices.refinedmetals~=156)
station.cargo.ore=35001
tick()
assert(rules.sellore==42 and limits.ore==35000 and limits.refinedmetals==0)
for _,w in ipairs({"ore","refinedmetals"}) do row(w)[3].handlers.onDropDownConfirmed(nil,"4") end
tick()
assert(not cfg.market and limits.ore==35000 and limits.refinedmetals==0)
print("PASS: Roqoo competitive quotes, minimums, no bids, stock reset, missing data and reserves")
